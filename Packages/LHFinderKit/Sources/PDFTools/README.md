# PDFTools

Status: extracted from the MVP (`Tools.mergePDFs`). Owner role: macos-engineer.

## Purpose
PDF operations that always write new files and never touch the inputs.

## Public contract
- `PDFMerger.merge(_:to:) throws -> Int`: merges in input order, skips unreadable inputs, returns the page count; throws `PDFToolsError.noReadablePages` if nothing could be read or written.

## Contract: PDF tools (written 2026-12-08 for the "all must and should" backlog; each function is built test-first, in its own commit)
All functions write a new file and never modify or overwrite an input. Output names that exist get ` 2`, ` 3`... Page numbers are 1-based. Errors are `PDFToolsError` (typed, with a Vietnamese message).
- `PDFPageEditor.write(pages:from:to:)`: builds a PDF from the given page numbers in the given order (duplicates allowed). Covers reorder, delete pages and extract. Rejects an empty list or a number out of range before writing.
- `PDFSplitter.split(_:ranges:into:)`: one output per range, named `<name> pages 1-3.pdf`; `splitEveryPage` gives one file per page.
- `PDFImageBuilder.make(from:to:)`: one page per image, page size = image size at 72 dpi-equivalent points; unreadable images are skipped and counted; throws if none is readable.
- `BlankPageDetector.blankPages(in:)`: page numbers with no text and almost no ink (rendered small, near-white). Detects only; removing goes through `PDFPageEditor`.
- `PDFReducer.reduce(_:to:)`: re-saves with image recompression; verifies the result opens, has the same page count and is smaller, otherwise throws `.notSmaller` and keeps nothing. Returns before and after sizes.
- `PDFOCR.makeSearchable(_:to:)`: renders each page, recognizes text on device (Vision) and writes a PDF whose pages keep the picture and carry an invisible text layer. Returns the number of characters found.
Not planned yet: annotate, highlight, edit text, crop (need a UI contract first).

## Known limits
- Does not check that `output` is not one of the inputs; the caller picks a new file in a save panel.
- Runs on the caller's thread.

## Tests
`Packages/LHFinderKit/Tests/PDFToolsTests` (4 tests).
