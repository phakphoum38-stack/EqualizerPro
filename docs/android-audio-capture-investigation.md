# Android playback capture investigation

## Current implementation

The Android-only prototype now:

- Requires Android 10 (API 29) or later.
- Requests the Android `RECORD_AUDIO` runtime permission and then the system MediaProjection consent UI.
- Runs capture in a foreground service with the required MediaProjection service type.
- Uses Android Audio Playback Capture for media and game usages only, respecting the source app's capture policy.
- Emits bounded 4 KiB PCM chunks through an in-memory EventChannel queue; chunks are not written to disk.
- Stops on explicit user request, MediaProjection revocation, service teardown, or capture errors.

## Important boundary

This is a **capture lifecycle prototype**, not a working system-wide equalizer. The PCM event stream is not yet connected to SoLoud's output/DSP path. Do not claim that YouTube, Spotify, or any other named app can be captured or equalized. The source app can disallow capture, in which case no usable audio is delivered. The next engineering gate is a bounded, low-latency PCM-to-DSP output bridge with loopback prevention and physical-device evidence.

## Validation

Automated tests cover platform guards, consent request dispatch, and stop dispatch. CI compilation is not proof that Android MediaProjection works on a physical device. Record device model, Android API level, source app, capture-policy outcome, and latency before enabling this feature for users.

Never bypass DRM, protected content, source-app policy, or YouTube controls.

## Consent lifecycle boundary

Capture can begin only after the Android system consent flow succeeds and the required runtime permission is granted. A successful consent/session lifecycle is not proof that captured PCM reaches the SoLoud DSP chain; that integration and physical-device evidence remain separate acceptance criteria.

## Lifecycle regression acceptance

Cover user cancellation, revoked consent, capture stop, app lifecycle changes, stream errors and disposal. Every terminal path must stop the capture session and release its projection/stream resources. Captured PCM-to-DSP routing remains a separate acceptance item.
