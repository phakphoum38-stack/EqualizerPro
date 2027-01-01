# EqualizerPro YouTube metadata worker

This Cloudflare Worker proxies **metadata only** through the official YouTube Data API v3. It does not fetch media streams or download audio/video.

## Routes

- `GET /health`
- `GET /v1/youtube/search?q=artist%20song&maxResults=20&pageToken=...`
- `GET /v1/youtube/playlist-items?playlistId=PL...&maxResults=50&pageToken=...`

Both data routes return `items` containing `videoId`, `title`, `channelTitle`, `thumbnails`, and canonical `watchUrl`, plus `nextPageToken` when supplied by YouTube. Playlist import must continue paging until no token remains; clients should preserve valid partial results if a later page fails.

## Configure and deploy

1. Create two Cloudflare KV namespaces and replace both placeholder IDs in `wrangler.toml`.
2. Set the YouTube Data API key as a Worker secret (never as a `[vars]` value):

   ```sh
   npx wrangler secret put YOUTUBE_DATA_API_KEY
   ```

3. Set `ALLOWED_ORIGINS` to the exact deployed app origins, comma-separated. Add local development origins only in a separate development environment.
4. Install and validate:

   ```sh
   npm install
   npm run typecheck
   npm test
   npx wrangler deploy
   ```

5. Configure the Flutter app's server base URL to the deployed Worker URL. Do not place the API key in Flutter, GitHub Pages, or client-visible configuration.

## Security and operations

- Only GET and OPTIONS are accepted; CORS is restricted to configured origins.
- Query, playlist ID, page token, and page size are validated.
- A per-IP, one-minute 30-request KV counter is used as a basic abuse guard. KV counters are eventually consistent and are not a substitute for a strongly consistent rate limiter for high-volume production traffic.
- Successful metadata responses are cached for two minutes. Upstream quota exhaustion is surfaced as HTTP 429.
- Missing API credentials or KV bindings fail closed with a setup error.
- The Worker never returns the API key or upstream request URL.

## Policy boundary

This service only returns YouTube metadata. Playback remains in the official embedded player with its controls, attribution and ads. It does not scrape HTML, extract streams, download media, bypass DRM, suppress ads, or provide background audio playback.

## GitHub Actions deployment

A manual deployment workflow is available at **Actions → Deploy YouTube metadata Worker → Run workflow**.

Before running it:

1. Add repository Actions secrets `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`. The API token needs permission to deploy Workers and manage the configured KV namespaces.
2. Create the two KV namespaces and replace the placeholder IDs in `wrangler.toml`.
3. Set `YOUTUBE_DATA_API_KEY` directly as a Cloudflare Worker secret using `npx wrangler secret put YOUTUBE_DATA_API_KEY`. Keep this key out of GitHub Actions logs, Flutter builds and repository files.
4. Confirm `ALLOWED_ORIGINS` contains the exact production app origin.

The workflow deliberately does not upload the YouTube API key; it remains managed as a Cloudflare Worker secret. After deployment, verify `/health`, search, playlist pagination, quota handling and CORS from the deployed app origin.
