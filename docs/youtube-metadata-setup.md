# YouTube metadata search setup

The app searches YouTube through the app-owned metadata Worker. The YouTube Data API key must remain a Cloudflare Worker secret and must never be added to Flutter source, web assets, or build-time defines.

## Deployment order

1. Merge and deploy the secure Worker from PR #52.
2. Create the Worker KV namespaces and configure `YOUTUBE_DATA_API_KEY` as a Worker secret. Follow `server/youtube-metadata-worker/README.md`.
3. Set the exact app origin in the Worker `ALLOWED_ORIGINS` variable. For the GitHub Pages app, use the origin `https://phakphum12345.github.io` (no repository path).
4. Set the GitHub Actions repository variable `YOUTUBE_API_BASE_URL` to the deployed Worker origin (for example, `https://your-worker.workers.dev`). The Web Pages, Android, Windows, Linux, iOS and macOS workflows pass this variable to Flutter at build time. If it is unset, YouTube search stays disabled with a clear provider-not-configured message.
5. For a manual local build, pass the Worker base URL:

   ```sh
   flutter build web --release --base-href /EqualizerPro-player/ --dart-define=YOUTUBE_API_BASE_URL=https://YOUR-WORKER.workers.dev
   flutter build apk --release --dart-define=YOUTUBE_API_BASE_URL=https://YOUR-WORKER.workers.dev
   flutter build appbundle --release --dart-define=YOUTUBE_API_BASE_URL=https://YOUR-WORKER.workers.dev
   ```

6. Verify search, pagination, playlist URL import, duplicate handling and quota errors against the deployed Worker before enabling the feature in a production release.

## What is stored

Saved playlists persist YouTube video IDs, canonical watch URLs, titles, channel names and thumbnail URLs. They do not store or download audio/video media.

## Playback boundary

YouTube playback stays in the official visible embedded player, with its controls, attribution and ads. It pauses outside the foreground and is not routed through EqualizerPro DSP. Local/imported audio remains the separate background-capable DSP playback path.
