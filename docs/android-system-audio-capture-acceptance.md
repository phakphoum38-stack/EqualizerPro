# Android system-audio EQ device acceptance

This checklist is the release evidence contract for Issues #34 and #15. Automated tests and a successful APK build do not prove that captured audio is audible or processed by the DSP.

## Scope and platform limits

- Validate only on Android devices and source apps that explicitly permit playback capture.
- Android playback capture is policy-controlled by the source app and audio usage. A successful MediaProjection consent flow does not guarantee that a source's PCM is capturable.
- YouTube must be tested as a separate source. If its playback is excluded by its capture policy or device configuration, report it as blocked; do not attempt stream extraction, DRM circumvention, root-only capture, or another bypass.
- iOS does not provide ordinary third-party apps with a supported API to capture another app's protected playback audio. EqualizerPro's local/imported audio EQ remains a separate supported path.
- Captured PCM must remain in memory only. Do not record, persist, upload, or log audio samples.

## Required device record

For every test run, record:

| Field | Evidence |
|---|---|
| Device | Manufacturer, model, Android version, build number |
| EqualizerPro | App version, commit SHA, APK SHA-256 |
| Source app | Name, version, and whether its developer permits playback capture |
| Permission | User consent granted/denied/revoked |
| Audio format | Input sample rate, channel count, encoding |
| DSP | Selected preset/band values and bypass state |
| Output | Route (speaker/wired/Bluetooth), audible result |
| Capture policy | Captured, blocked by source policy, or unsupported |
| Lifecycle | Screen off/on, app background/foreground, route change |
| Evidence | Screen recording/video, logcat excerpt with no audio payload, tester/date |

## Test matrix

- [ ] Fresh install: capture control is idle and no capture starts automatically.
- [ ] Consent granted: capture starts only after explicit user action and OS consent.
- [ ] Permitted source: PCM frames arrive; output is audible; changing a DSP band produces a repeatable measurable or audible change.
- [ ] Bypass/A-B: bypass returns to the expected unprocessed path without doubling or feedback.
- [ ] Denied permission: UI reports unavailable and no capture service/stream remains active.
- [ ] Revoked permission: capture stops promptly and releases projection, recorder, and DSP stream.
- [ ] Source disallows capture: UI reports blocked/no capturable audio; app remains stable.
- [ ] YouTube: record the actual result independently; do not infer support from another source app.
- [ ] Background/foreground and screen lock: lifecycle behavior is deterministic and no orphan service remains.
- [ ] Audio route change: no crash, runaway buffer, or stale stream.
- [ ] Repeated start/stop: no accumulating native resources or duplicate audio.
- [ ] Privacy: no audio file, network upload, sample logging, or persistent PCM buffer exists.

## Pass criteria

A device run passes only when a permitted source produces audible output through the EQ path, changing EQ settings measurably changes that output, bypass behaves correctly, and all denial/revocation/lifecycle cases stop cleanly. Attach the device record and evidence to the relevant PR/issue.

A compile, unit test, emulator run, or OS permission prompt alone is not a device acceptance pass.
