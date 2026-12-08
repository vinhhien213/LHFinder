# MediaTools

Status: started. Owner role: macos-engineer. Depends on nothing but system frameworks (AVFoundation).

## Purpose
Audio and video conversion with the system encoders. Moved out of CaptureKit.

## Public contract
- `MediaConverter.extractAudio(from:to:)` (any media with audio to .m4a) and `compressVideo(_:to:quality:)` (MP4 at 1080p, 720p or 480p), both async.
- `MediaError`: `cannotOpen`, `noAudioTrack`, `outputExists` (an existing output is refused), `unsupported`, `exportFailed`. A failed export leaves no partial file.
- `VideoQuality`: high, medium, low.

## Tests
`Packages/LHFinderKit/Tests/MediaToolsTests` (5 tests; they build their own WAV and MP4 files).
