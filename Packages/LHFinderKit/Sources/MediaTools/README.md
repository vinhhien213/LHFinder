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
- `VideoEditor.export(_:to:start:end:speed:codec:)` (trim, speed 0.25 to 8, H.264 or HEVC in an MP4) and `exportGIF(_:to:start:end:framesPerSecond:maxWidth:maxFrames:)` (at most 300 frames, scaled to `maxWidth`). Bad ranges throw `MediaError.invalidRange`; existing outputs are refused. No auto-zoom yet.
