# Browser audio library

The Web storage adapter uses IndexedDB database `equalizer_pro_audio_library`, object store `audio`, and the generated storage filename as the key. Audio bytes are stored as a binary-safe list of byte values; the shared metadata index continues to store only filename, size, SHA-256, import time and storage key.

- Reads verify integrity in the shared `LocalAudioLibrary` service.
- Writes use a read/write transaction and complete before metadata is committed.
- Quota and transaction errors propagate to the controller, which displays an import error rather than adding an incomplete track.
- No audio bytes are sent to a backend or remote service.
- Browser private modes or policies that disable IndexedDB may reject writes; the UI must show that failure.

## Browser verification

Run the Web build and test in Chrome/Firefox/Safari:
1. Import an MP3/WAV/OGG/FLAC file.
2. Reload the page and verify the track is restored.
3. Play it and verify the local DSP path is used.
4. Reorder and remove the track, reload, and verify the change persists.
5. In a browser profile with storage disabled or quota exhausted, verify import fails without leaving a visible track.

Automated browser-runner validation is not configured in the current GitHub workflow; physical browser verification remains required.


## Transaction and quota behavior

Each file write/delete is completed inside an IndexedDB read-write transaction before the metadata layer proceeds. A request success event alone is not considered durable completion; the transaction completion event is awaited. Browser quota exhaustion, blocked storage, transaction abort, or disabled IndexedDB must surface as import failure. Browser integration tests and real-browser reload verification are still required before this adapter is promoted from draft.
