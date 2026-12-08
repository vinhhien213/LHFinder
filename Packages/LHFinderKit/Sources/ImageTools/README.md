# ImageTools

Status: extracted from the MVP (`Tools.convertImages`). Owner role: macos-engineer.

## Purpose
Batch image export. Originals are never modified; outputs are new files in a folder the user picks.

## Public contract
- `ImageConverter.convert(_:to:format:maxDimension:quality:) throws -> Int`: scales down so the longest side is at most `maxDimension`, never enlarges; `format` "jpeg" or PNG; never overwrites (adds `-2`, `-3`...); unreadable files are skipped and not counted. Returns the number written.

## Known limits (debt)
- Takes `format` as a String and uses AppKit `NSImage`; the plan is a typed `ImageFormat` and ImageIO.
- Output names end with `-lhfinder`, then `-lhfinder-2`, ... when taken (the old `-finderlab` suffix was dropped; files already exported keep their old names).
- Runs on the caller's thread: the UI waits for large batches.
- Pixel size on a Retina display was not verified (tests run without a display).

## Tests
`Packages/LHFinderKit/Tests/ImageToolsTests` (8 tests).

## Formats
JPEG, PNG and HEIC (`ImageConverter.canWriteHEIC` tells whether this Mac has an encoder; HEIC input is read by AppKit). WebP is not supported: it needs the libwebp helper (decision 7), not yet added.

## Cull Photo
`CullSession(photos:)`: keep, reject, 0-5 stars, next/previous/jump, comparison partner, summary, `applyRejects(using:)` (the caller supplies the Trash; stops at the first failure and keeps untrashed photos in the session). Codable so a session can be saved. 10 tests.

- `ImageEditor.apply(_:to:output:)` with `ImageEdit` (rotateLeft, rotateRight, flipHorizontal, flipVertical, crop(rect in top-left pixels)): writes a new PNG or JPEG, refuses an existing output, never changes the input. The Preview screen offers rotate and flip, save a copy, or overwrite the original (old file to the Trash); crop and drawing are not in that UI yet (drawing lives in CaptureKit `Annotator`).
- `ImageConverter.convert(..., webpTool:)` writes WebP through the bundled `cwebp` (pass `HelperLocator.url(for: "cwebp")`); throws `ImageConvertError.helperMissing` when the tool is nil. WebP is arm64 only for now.
