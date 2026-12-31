# AI provider proxy contract

EqualizerPro's Flutter client must not contain vendor API keys. Configure only a project-owned HTTPS proxy URL and model identifier using Dart defines:

- `EQUALIZER_AI_PROXY_URL`: HTTPS endpoint owned by the project.
- `EQUALIZER_AI_MODEL`: server-approved model alias.

The proxy owns provider selection, secret storage, quota/rate limiting, abuse controls, and provider-specific request translation. The client rejects proxy URLs with user-info, fragments, or query parameters to avoid embedding credentials in URLs. It accepts JSON `{model, input}` and returns `{output}`. The Flutter client sends no Authorization header and never receives vendor credentials.

No production endpoint is configured by this change. Until the project owner deploys and verifies the proxy, the Flutter app must continue to use its offline EQ guide. Until the backend proxy is deployed and reviewed, the UI must continue to identify its rule-based EQ guide as offline guidance rather than claiming live AI.

## Security and release boundary

The Flutter client accepts only an HTTPS project proxy URL (localhost HTTP is development-only). Provider credentials remain server-side; do not add API keys to Dart defines, app assets, logs, or mobile binaries. A configured endpoint is not evidence that a production proxy has been deployed or that a live model request has been verified.

## Production acceptance

The deployed proxy must enforce provider allowlists, request-size limits, authentication, rate limits and server-side secret storage. A URL configured in the app is not proof that these server controls or a live provider connection are deployed.
