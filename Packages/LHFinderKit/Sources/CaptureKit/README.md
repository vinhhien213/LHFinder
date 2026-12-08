# CaptureKit

Status: started (OCR only, extracted from the MVP `Tools.ocr`). Owner role: macos-engineer. Screenshot and recording are planned for milestone 3.

## Purpose
Capture and read the screen and images, on device.

## Public contract
- `TextRecognizer.recognize(_:) throws -> String`: Vision OCR; prefers vi-VT/vi-VN and en-US when the machine supports them; throws `CaptureKitError.cannotOpenImage` for a missing or non-image file.
- `Permission` (accessibility, screenRecording, camera, microphone) with `settingsURL`; `PermissionChecker(probe:)` with `status`, `snapshot`, `missing(for:)`. The default `SystemPermissionProbe` is read-only and never shows a system prompt.

## Known debt (separate commits)
- Synchronous; the app calls it on the main thread.
- Uses AppKit (`NSImage`) to load the image.
- Vietnamese recognition quality is not verified by a test (only English text is).

## Tests
`Packages/LHFinderKit/Tests/CaptureKitTests` (3 tests; the OCR test renders text into a bitmap and needs no display).
