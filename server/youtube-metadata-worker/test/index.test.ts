import { beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/index";

class MemoryKv {
  private readonly values = new Map<string, string>();
  async get(key: string) { return this.values.get(key) ?? null; }
  async put(key: string, value: string) { this.values.set(key, value); }
}

const env = {
  YOUTUBE_DATA_API_KEY: "test-key",
  ALLOWED_ORIGINS: "https://app.example.test",
  RATE_LIMIT_KV: new MemoryKv(),
  RESPONSE_CACHE: new MemoryKv(),
};

describe("YouTube metadata worker", () => {
  beforeEach(() => vi.restoreAllMocks());

  it("returns search metadata and preserves the next page token", async () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify({
      items: [{
        id: { videoId: "abcdefghijk" },
        snippet: {
          title: "Test track",
          channelTitle: "Test artist",
          thumbnails: { medium: { url: "https://img.example.test/thumb.jpg" } },
        },
      }],
      nextPageToken: "next_page",
    }), { status: 200 }));
    vi.stubGlobal("fetch", fetchMock);

    const response = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/search?q=test%20track", {
        headers: { origin: "https://app.example.test", "cf-connecting-ip": "192.0.2.1" },
      }),
      env as never,
    );
    const body = await response.json() as { items: Array<Record<string, unknown>>; nextPageToken: string };

    expect(response.status).toBe(200);
    expect(body.items[0]).toMatchObject({
      videoId: "abcdefghijk",
      title: "Test track",
      channelTitle: "Test artist",
      watchUrl: "https://www.youtube.com/watch?v=abcdefghijk",
    });
    expect(body.nextPageToken).toBe("next_page");
    expect(String(fetchMock.mock.calls[0]?.[0])).toContain("key=test-key");
  });

  it("rejects unapproved origins before contacting YouTube", async () => {
    const fetchMock = vi.fn();
    vi.stubGlobal("fetch", fetchMock);
    const response = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/search?q=hello", {
        headers: { origin: "https://evil.example.test" },
      }),
      env as never,
    );
    expect(response.status).toBe(403);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("validates search query and playlist identifiers", async () => {
    const shortQuery = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/search?q=x"),
      env as never,
    );
    const invalidPlaylist = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/playlist-items?playlistId=bad!"),
      env as never,
    );
    expect(shortQuery.status).toBe(400);
    expect(invalidPlaylist.status).toBe(400);
  });

  it("returns playlist video metadata and the next page token", async () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify({
      items: [{
        snippet: {
          title: "Playlist song",
          channelTitle: "Playlist artist",
          resourceId: { videoId: "abcdefghijk" },
        },
      }],
      nextPageToken: "playlist-next",
    }), { status: 200 }));
    vi.stubGlobal("fetch", fetchMock);

    const response = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/playlist-items?playlistId=PL1234567890&pageToken=page-1", {
        headers: { origin: "https://app.example.test", "cf-connecting-ip": "192.0.2.2" },
      }),
      env as never,
    );
    const body = await response.json() as { items: Array<Record<string, unknown>>; nextPageToken: string };

    expect(response.status).toBe(200);
    expect(body.items[0]).toMatchObject({
      videoId: "abcdefghijk",
      title: "Playlist song",
      channelTitle: "Playlist artist",
    });
    expect(body.nextPageToken).toBe("playlist-next");
    expect(String(fetchMock.mock.calls[0]?.[0])).toContain("playlistId=PL1234567890");
  });

  it("maps YouTube quota exhaustion to HTTP 429", async () => {
    vi.stubGlobal("fetch", vi.fn().mockResolvedValue(new Response(JSON.stringify({
      error: { errors: [{ reason: "quotaExceeded" }], message: "quota" },
    }), { status: 403 })));
    const response = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/search?q=hello"),
      env as never,
    );
    expect(response.status).toBe(429);
    expect(await response.json()).toMatchObject({ error: "quotaExceeded", retryable: true });
  });

  it("serves a cached response without spending another upstream request", async () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify({ items: [] }), { status: 200 }));
    vi.stubGlobal("fetch", fetchMock);
    const request = new Request("https://worker.example.test/v1/youtube/search?q=cached");
    await worker.fetch(request, env as never);
    await worker.fetch(request, env as never);
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it("accepts opaque Google page tokens containing URL-safe punctuation", async () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify({ items: [] }), { status: 200 }));
    vi.stubGlobal("fetch", fetchMock);
    const response = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/search?q=hello&pageToken=abc%2Bdef%2Fghi%3D", {
        headers: { origin: "https://app.example.test", "cf-connecting-ip": "192.0.2.3" },
      }),
      env as never,
    );
    expect(response.status).toBe(200);
    expect(String(fetchMock.mock.calls[0]?.[0])).toContain("pageToken=abc%2Bdef%2Fghi%3D");
  });

  it("fails closed when the rate-limit store is unavailable", async () => {
    const brokenEnv = {
      ...env,
      RATE_LIMIT_KV: {
        get: async () => { throw new Error("KV unavailable"); },
        put: async () => {},
      },
    };
    const response = await worker.fetch(
      new Request("https://worker.example.test/v1/youtube/search?q=hello", {
        headers: { origin: "https://app.example.test", "cf-connecting-ip": "192.0.2.4" },
      }),
      brokenEnv as never,
    );
    expect(response.status).toBe(503);
    expect(await response.json()).toMatchObject({ error: "rate_limit_unavailable", retryable: true });
  });
});
