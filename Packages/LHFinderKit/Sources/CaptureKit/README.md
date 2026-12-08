# CaptureKit

Status: started (OCR only, extracted from the MVP `Tools.ocr`). Owner role: macos-engineer. Screenshot and recording are planned for milestone 3.

## Purpose
Capture and read the screen and images, on device.

## Public contract
- `TextRecognizer.recognize(_:) throws -> String`: Vision OCR; prefers vi-VT/vi-VN and en-US when the machine supports them; throws `CaptureKitError.cannotOpenImage` for a missing or non-image file.
- `Permission` (accessibility, screenRecording, camera, microphone) with `settingsURL`; `PermissionChecker(probe:)` with `status`, `snapshot`, `missing(for:)`. The default `SystemPermissionProbe` is read-only and never shows a system prompt.
- `MediaConverter.extractAudio(from:to:)` (any media to .m4a) and `compressVideo(_:to:quality:)` (MP4 at 1080p/720p/480p), async, system encoders. Errors in `MediaError`: an existing output is refused, a failed export leaves no partial file. Lives here until a MediaTools module is approved (new module needs a project.yml line).
- `ScreenCapture.mainDisplay()`, `windows()`, `window(id:)` (ScreenCaptureKit; throw `.permissionDenied` first without prompting); `ScreenshotFile.name(for:)` and `writePNG(_:to:)` (never overwrites). Capture itself is not covered by tests (needs the Screen Recording permission); naming and PNG writing are.
- `ScreenRecorder` (`start(to:)`, `stop()`): main display to MP4 (H.264; optional system audio via `systemAudio: true`; no microphone or webcam yet), needs Screen Recording; refuses an existing file; a recording with no frames is removed. Only the refusal paths are tested.
- `Annotator.render(_:_:)` draws `Annotation` marks (rectangle, highlight, blur as pixelation, arrow, text; top-left pixel coordinates) onto a copy of a `CGImage`. The app has a small editor (`AnnotateView`).
- `ScrollStitcher.stitch(_:)` joins frames taken while scrolling by finding the duplicated rows (at least 8) between consecutive frames; no overlap means the frame is appended. Same-width frames only. The app does manual capture: add frames, then stitch.
- `CompanionRecorder.start(microphone:webcam:)` / `stop()`: microphone (.m4a) and webcam (.mov) into separate files next to the screen video; asks for access only when started; never overwrites. Only the refusal paths are tested. The app is not sandboxed, so only the Info.plist usage strings (project.yml) are needed.

## Known debt (separate commits)
- Synchronous; the app calls it on the main thread.
- Uses AppKit (`NSImage`) to load the image.
- Vietnamese recognition quality is not verified by a test (only English text is).

## Tests
`Packages/LHFinderKit/Tests/CaptureKitTests` (3 tests; the OCR test renders text into a bitmap and needs no display).
