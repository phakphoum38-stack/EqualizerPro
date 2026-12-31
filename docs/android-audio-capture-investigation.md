# Android system-audio capture investigation

## Current implementation status

This branch adds an Android-only API capability probe. It reports whether the device runs Android 10 (API 29) or newer and explicitly reports `captureStarted: false`. It does **not** request MediaProjection consent, capture PCM, route samples through SoLoud, or claim that EQ is active. This is a capability check only; there is no MediaProjection consent flow or PCM streaming pipeline yet.

## Platform constraints

- Android Audio Playback Capture is available from Android 10 / API 29.
- The user must grant MediaProjection consent before capture can start.
- The source application must allow playback capture. A device/API-level check cannot determine that policy in advance.
- Capture must be stopped when consent is denied or revoked, the source becomes unavailable, or the app lifecycle ends.
- Captured audio must remain in memory only for this feature; this prototype must not record or persist it.
- YouTube is not promised as a capturable source. Premium offline downloads are not accessible to EqualizerPro and no capture restriction or DRM control may be bypassed. If the source app blocks capture, EqualizerPro must show an unsupported state without attempting a bypass.

## Other platform constraints

- **iOS:** third-party apps do not have a general public API to capture another app's playback and route it through a custom EQ. EqualizerPro can apply DSP to audio it plays itself, such as imported local files; it cannot promise system-wide EQ for YouTube, Apple Music, Spotify, or other apps.
- **Web:** a web page cannot automatically intercept audio from other apps or arbitrary browser tabs. The app can process only audio sources it owns and is permitted to access.
- **Android:** Audio Playback Capture is opt-in, requires user MediaProjection consent, and is subject to the source app's capture policy. It is not a universal system-wide EQ guarantee.

## Blocking engineering dependency

The existing Flutter audio path uses SoLoud to decode and process imported files. The repository does not yet expose a tested real-time PCM input/output bridge for external captured audio. A MediaProjection/AudioRecord implementation must not be presented as an EQ feature until captured PCM can pass through a streaming DSP path and produce audible, latency-bounded output without feedback or double playback.

## Required next validation

1. Add explicit MediaProjection consent flow.
2. Implement an AudioRecord capture session with revocation and lifecycle cleanup.
3. Establish a streaming PCM DSP interface (or prove a supported SoLoud stream API).
4. Test denial, revocation, source-app opt-out, interruption, latency, and resource cleanup.
5. Verify audibly on physical Android 10+ devices; emulator checks alone are insufficient.

## Capability probe boundary

The current probe reports Android API-level support only. It does not request MediaProjection consent, start a capture session, receive PCM, or apply EqualizerPro DSP to another app's audio. UI and release notes must keep this distinction explicit.

## User-visible status rule

Show separate states for platform capability, user consent and active capture. Never label a successful capability probe as recording or EQ processing; no captured PCM or DSP integration is included in this probe-only change.
