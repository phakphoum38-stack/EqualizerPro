# iPhone audio validation

## Supported behavior

EqualizerPro's iPhone EQ applies to audio that EqualizerPro itself loads and plays through its SoLoud DSP chain. iOS does not provide third-party apps with a general public API to capture and modify another app's playback. YouTube, YouTube Music, Apple Music, Spotify and other external apps therefore remain outside this app's EQ signal path.

## Physical-device checklist

Record the exact iPhone model, iOS version, app build SHA and audio route for every run.

- [ ] Import an MP3, WAV, OGG or FLAC file and confirm the track is added to the local library.
- [ ] Play/pause/seek/stop and confirm the player state matches audible output.
- [ ] Toggle EQ bypass and confirm the processed local signal changes audibly without clipping or runaway gain.
- [ ] Change a band, bass boost, reverb and output gain during playback; confirm changes apply to the current signal.
- [ ] Connect wired headphones, Bluetooth headphones and the built-in speaker; confirm output follows the selected route.
- [ ] Disconnect headphones during playback; confirm playback pauses safely and no audio continues unexpectedly.
- [ ] Trigger an incoming call/Siri or another audio interruption; confirm playback pauses/ducks and resumes only according to the interruption policy.
- [ ] Background and foreground the app; confirm audio session and DSP resources are recovered without duplicate playback.
- [ ] Stop playback and close the app; confirm the audio engine and subscriptions are released.
- [ ] Verify that opening a YouTube playlist entry launches the official YouTube app and that EqualizerPro does not claim to EQ that external playback.

## Current code path

The controller configures `AudioSessionConfiguration.music()`, activates the audio session, initializes SoLoud, configures the DSP chain and listens for interruption and becoming-noisy events. This checklist is a required physical-device acceptance gate; source inspection and simulator builds alone do not prove audible EQ behavior.

## CI workflow boundary

Flutter PR validation runs the cross-platform analysis, tests and non-Apple builds. Native iOS and macOS packaging is handled by the dedicated post-merge/manual workflows; a skipped native job on a pull request is not physical-device acceptance evidence.

## Result template

- Device / iOS:
- Build commit:
- Output route:
- Local audio EQ audible: pass / fail
- Route and interruption recovery: pass / fail
- Resource cleanup: pass / fail
- Notes / reproduction:

## Platform limitation and evidence

iOS validation covers EqualizerPro's own local playback session, interruptions, route changes, backgrounding and cleanup. It must not claim system-wide EQ for YouTube, Spotify, or other apps. Simulator results do not replace physical iPhone and Bluetooth-route validation.
