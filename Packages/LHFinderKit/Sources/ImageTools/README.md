# ImageTools

Status: extracted from the MVP (`Tools.convertImages`). Owner role: macos-engineer.

## Purpose
Batch image export. Originals are never modified; outputs are new files in a folder the user picks.

## Public contract
- `ImageConverter.convert(_:to:format:maxDimension:quality:) throws -> Int`: scales down so the longest side is at most `maxDimension`, never enlarges; `format` "jpeg" or PNG; never overwrites (adds `-2`, `-3`...); unreadable files are skipped and not counted. Returns the number written.

## Known limits (debt)
- Takes `format` as a String and uses AppKit `NSImage`; the plan is a typed `ImageFormat` and ImageIO.
- Output name still ends with `-finderlab` (old project name).
- Runs on the caller's thread: the UI waits for large batches.
- Pixel size on a Retina display was not verified (tests run without a display).

## Tests
`Packages/LHFinderKit/Tests/ImageToolsTests` (6 tests).
