# PDFTools

Status: extracted from the MVP (`Tools.mergePDFs`). Owner role: macos-engineer.

## Purpose
PDF operations that always write new files and never touch the inputs.

## Public contract
- `PDFMerger.merge(_:to:) throws -> Int`: merges in input order, skips unreadable inputs, returns the page count; throws `PDFToolsError.noReadablePages` if nothing could be read or written.

## Planned
Split pages, remove blank pages, reduce size, OCR, protect, export images (see `replica/features.csv`, area pdf). Each needs a contract here first.

## Known limits
- Does not check that `output` is not one of the inputs; the caller picks a new file in a save panel.
- Runs on the caller's thread.

## Tests
`Packages/LHFinderKit/Tests/PDFToolsTests` (4 tests).
