# Local audio library storage

## Native Android and iOS

- Imported MP3, WAV, OGG and FLAC bytes are copied into the app-private Application Support directory under `audio-library/`.
- SharedPreferences contains only a small JSON metadata index (track ID, display name, extension, byte size, SHA-256, import time and generated storage filename).
- SHA-256 is checked when reading; missing or modified files are shown as unavailable. Re-importing an identical file repairs a missing/corrupt stored copy.
- Removing a track removes its metadata entry and then its app-managed file.
- No audio bytes are uploaded by this feature. Analytics and crash-report attachments must not contain imported media bytes.
- The operating system removes app-private files when the app is uninstalled. Clearing app data also removes the library.

## Browser

The conditional browser adapter currently reports imported media as unsupported and does not write to browser storage. IndexedDB is a separate follow-up; do not claim cross-session Web persistence yet.

## Web follow-up

The native adapter in this PR intentionally leaves browser persistence to the separate IndexedDB implementation in PR #11.

## Validation still required

- The Studio library panel lists saved tracks, exposes unavailable-file state, and supports reorder and removal.
Automated tests use an in-memory storage adapter. CI must validate Android/iOS/Web builds, while physical Android and iPhone tests verify app restart recovery. Physical Android and iOS tests must verify app restart recovery, removal, low-storage errors, and behavior after app-data clearing before release.
