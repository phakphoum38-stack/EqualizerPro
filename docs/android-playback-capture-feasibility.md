# Android playback capture feasibility and device test plan

## What Android permits

Android playback capture is conditional. A source app must use an eligible audio usage (media, game, or unknown) and its effective capture policy must allow capture by all apps. The most restrictive manifest/player/runtime policy wins. A successful MediaProjection consent flow only authorizes the capture session; it does not prove that a particular source app exposes audio.

YouTube must therefore be treated as an unverified source until tested on a physical device. EqualizerPro must not attempt to bypass a source app's capture policy, DRM, or other protections.

## Current repository implementation

- `AudioCaptureForegroundService.kt` requests MediaProjection consent and creates an `AudioRecord` using `AudioPlaybackCaptureConfiguration`.
- `MainActivity.kt` owns the runtime permission and MediaProjection consent flow.
- `system_audio_capture.dart` exposes the native method/event channels.
- `SystemAudioEqBridge` (Issue #15 work) routes received PCM to the app's bounded SoLoud stream. UI lifecycle integration and device validation are still required.

## Physical-device test matrix

Record the exact device model, Android version/API level, YouTube app version, output route, and test date for every row.

| Source | Expected classification | Evidence |
|---|---|---|
| EqualizerPro local audio | Not a system-capture test; must remain on the normal DSP path | EQ on/off audible and measurable |
| Test app explicitly configured with `ALLOW_CAPTURE_BY_ALL` | Expected capturable | PCM activity, EQ on/off, latency, stop/revoke |
| YouTube app | Unknown until tested; may block capture | Consent result, PCM activity, truthful supported/blocked status |
| Another commercial media app | Unknown until tested | Same evidence; never infer from the test app |

## Required checks

1. User explicitly starts capture and sees the Android system consent UI.
2. Permission denial and projection revocation stop capture immediately.
3. Source-policy denial or silent capture is shown as unavailable/blocked, not as a successful EQ session.
4. PCM is routed only through the bounded DSP stream; captured data is never recorded or persisted.
5. Stop control terminates AudioRecord, the foreground service, the SoLoud voice, and the PCM stream.
6. No duplicate playback, feedback loop, unbounded queue growth, or sustained audio underrun.
7. Test speaker, wired, and Bluetooth output routes where the device supports them.

## Release gate

Do not claim “YouTube EQ works” until the YouTube row has physical-device evidence showing captured PCM and a repeatable EQ on/off difference. If YouTube blocks capture, retain the Video/Playlist feature and clearly state that EQ is unavailable for that external playback.
