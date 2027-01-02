interface KVNamespace {
  get(key: string): Promise<string | null>;
  put(key: string, value: string, options?: { expirationTtl?: number }): Promise<void>;
}

export interface Env {
  YOUTUBE_DATA_API_KEY: string;
  ALLOWED_ORIGINS: string;
  RATE_LIMIT_KV: KVNamespace;
  RESPONSE_CACHE: KVNamespace;
}

type YouTubeThumbnail = { url: string; width?: number; height?: number };
type VideoItem = {
  videoId: string;
  title: string;
  channelTitle: string;
  publishedAt?: string;
  thumbnails: Record<string, YouTubeThumbnail>;
  watchUrl: string;
};

const JSON_HEADERS = { "content-type": "application/json; charset=utf-8" };
const VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;
const PLAYLIST_ID = /^[A-Za-z0-9_-]{10,80}$/;
const MAX_PAGE_TOKEN_LENGTH = 2048;

function json(data: unknown, status = 200, origin?: string): Response {
  const headers = new Headers(JSON_HEADERS);
  if (origin) {
    headers.set("access-control-allow-origin", origin);
    headers.set("vary", "Origin");
  }
  headers.set("cache-control", "no-store");
  return new Response(JSON.stringify(data), { status, headers });
}

function allowedOrigin(request: Request, env: Env): string | undefined {
  const origin = request.headers.get("origin");
  if (!origin) return "";
  const allowed = env.ALLOWED_ORIGINS.split(",").map((value) => value.trim()).filter(Boolean);
  return allowed.includes(origin) ? origin : undefined;
}

async function rateLimit(request: Request, env: Env): Promise<boolean> {
  const ip = request.headers.get("cf-connecting-ip") ?? "unknown";
  const window = Math.floor(Date.now() / 60_000);
  const key = `rl:${ip}:${window}`;
  const current = Number(await env.RATE_LIMIT_KV.get(key) ?? "0");
  if (current >= 30) return false;
  await env.RATE_LIMIT_KV.put(key, String(current + 1), { expirationTtl: 120 });
  return true;
}


async function cacheKey(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    'SHA-256',
    new TextEncoder().encode(value),
  );
  const hex = Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
  return `youtube:${hex}`;
}
async function cachedJson<T>(key: string, env: Env, load: () => Promise<T>): Promise<T> {
  const cached = await env.RESPONSE_CACHE.get(key);
  if (cached) {
    try {
      return JSON.parse(cached) as T;
    } catch {
      // A corrupt or stale cache entry must not take down a valid request.
    }
  }
  const value = await load();
  await env.RESPONSE_CACHE.put(key, JSON.stringify(value), { expirationTtl: 120 });
  return value;
}

async function youtubeGet<T>(path: string, params: Record<string, string>, env: Env): Promise<T> {
  const url = new URL(`https://www.googleapis.com/youtube/v3/${path}`);
  for (const [key, value] of Object.entries(params)) url.searchParams.set(key, value);
  url.searchParams.set("key", env.YOUTUBE_DATA_API_KEY);
  const response = await fetch(url, {
    headers: { accept: "application/json" },
    signal: AbortSignal.timeout(8_000),
  });
  let payload: {
    error?: { message?: string; errors?: Array<{ reason?: string }> };
  } & Record<string, unknown>;
  try {
    payload = await response.json() as typeof payload;
  } catch {
    throw Object.assign(new Error("invalidYouTubeResponse"), { status: 502 });
  }
  if (!response.ok) {
    const reason = payload.error?.errors?.[0]?.reason ?? "youtubeApiError";
    const status = reason === "quotaExceeded" || reason === "dailyLimitExceeded" ? 429 : 502;
    throw Object.assign(new Error(reason), { status });
  }
  return payload as T;
}

function mapVideo(item: Record<string, any>): VideoItem | null {
  const videoId = item.id?.videoId ?? item.snippet?.resourceId?.videoId;
  if (typeof videoId !== "string" || !VIDEO_ID.test(videoId)) return null;
  const snippet = item.snippet ?? {};
  return {
    videoId,
    title: String(snippet.title ?? "Untitled video"),
    channelTitle: String(snippet.channelTitle ?? ""),
    ...(snippet.publishedAt ? { publishedAt: String(snippet.publishedAt) } : {}),
    thumbnails: snippet.thumbnails ?? {},
    watchUrl: `https://www.youtube.com/watch?v=${videoId}`,
  };
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const origin = allowedOrigin(request, env);
    if (origin === undefined) return json({ error: "origin_not_allowed" }, 403);
    if (request.method === "OPTIONS") {
      const headers = new Headers({
        "access-control-allow-methods": "GET, OPTIONS",
        "access-control-allow-headers": "content-type",
        "access-control-max-age": "86400",
        vary: "Origin",
      });
      if (origin) headers.set("access-control-allow-origin", origin);
      return new Response(null, { status: 204, headers });
    }
    if (request.method !== "GET") return json({ error: "method_not_allowed" }, 405, origin);
    const url = new URL(request.url);
    if (url.pathname === "/health") return json({ status: "ok" }, 200, origin);
    if (url.pathname !== "/v1/youtube/search" && url.pathname !== "/v1/youtube/playlist-items") {
      return json({ error: "not_found" }, 404, origin);
    }
    if (!env.YOUTUBE_DATA_API_KEY) return json({ error: "provider_not_configured" }, 503, origin);
    if (!env.RATE_LIMIT_KV || !env.RESPONSE_CACHE) {
      return json({ error: "service_not_configured" }, 503, origin);
    }
    try {
      if (!(await rateLimit(request, env))) {
        return json({ error: "rate_limited" }, 429, origin);
      }
    } catch {
      // Fail closed when the rate-limit store is unavailable.
      return json({ error: "rate_limit_unavailable", retryable: true }, 503, origin);
    }

    const maxResults = Math.min(50, Math.max(1, Number(url.searchParams.get("maxResults") ?? "20")));
    if (!Number.isInteger(maxResults)) return json({ error: "invalid_max_results" }, 400, origin);
    const pageToken = url.searchParams.get("pageToken") ?? "";
    // Google page tokens are opaque. Bound their size, but do not impose a
    // character set that could reject valid tokens returned by the API.
    if (pageToken.length > MAX_PAGE_TOKEN_LENGTH) {
      return json({ error: "invalid_page_token" }, 400, origin);
    }

    try {
      if (url.pathname === "/v1/youtube/search") {
        const query = (url.searchParams.get("q") ?? "").trim();
        if (query.length < 2 || query.length > 100) return json({ error: "invalid_query" }, 400, origin);
        const key = await cacheKey(`search:${query.toLowerCase()}:${maxResults}:${pageToken}`);
        const data = await cachedJson(key, env, async () => {
          const payload = await youtubeGet<{ items?: Array<Record<string, any>>; nextPageToken?: string }>(
            "search",
            { part: "snippet", type: "video", q: query, maxResults: String(maxResults), ...(pageToken ? { pageToken } : {}) },
            env,
          );
          return {
            items: (payload.items ?? []).map(mapVideo).filter((item): item is VideoItem => item !== null),
            ...(payload.nextPageToken ? { nextPageToken: payload.nextPageToken } : {}),
          };
        });
        return json(data, 200, origin);
      }

      const playlistId = (url.searchParams.get("playlistId") ?? "").trim();
      if (!PLAYLIST_ID.test(playlistId)) return json({ error: "invalid_playlist_id" }, 400, origin);
      const key = await cacheKey(`playlist:${playlistId}:${maxResults}:${pageToken}`);
      const data = await cachedJson(key, env, async () => {
        const payload = await youtubeGet<{ items?: Array<Record<string, any>>; nextPageToken?: string }>(
          "playlistItems",
          { part: "snippet,contentDetails", playlistId, maxResults: String(maxResults), ...(pageToken ? { pageToken } : {}) },
          env,
        );
        return {
          items: (payload.items ?? []).map(mapVideo).filter((item): item is VideoItem => item !== null),
          ...(payload.nextPageToken ? { nextPageToken: payload.nextPageToken } : {}),
        };
      });
      return json(data, 200, origin);
    } catch (error) {
      const status = Number((error as { status?: number }).status ?? 502);
      const reason = error instanceof Error ? error.message : "upstream_error";
      return json({ error: reason, retryable: status === 429 || status >= 500 }, status, origin);
    }
  },
};
