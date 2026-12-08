# PDFTools

Status: extracted from the MVP (`Tools.mergePDFs`). Owner role: macos-engineer.

## Purpose
PDF operations that always write new files and never touch the inputs.

## Public contract
- `PDFMerger.merge(_:to:) throws -> Int`: merges in input order, skips unreadable inputs, returns the page count; throws `PDFToolsError.noReadablePages` if nothing could be read or written.

## Contract: PDF tools (written 2026-12-08 for the "all must and should" backlog). Status: all six functions below are implemented and tested; no UI yet
All functions write a new file and never modify or overwrite an input. Output names that exist get ` 2`, ` 3`... Page numbers are 1-based. Errors are `PDFToolsError` (typed, with a Vietnamese message).
- `PDFPageEditor.write(pages:from:to:)`: builds a PDF from the given page numbers in the given order (duplicates allowed). Covers reorder, delete pages and extract. Rejects an empty list or a number out of range before writing.
- `PDFSplitter.split(_:ranges:into:)`: one output per range, named `<name> pages 1-3.pdf`; `splitEveryPage` gives one file per page.
- `PDFImageBuilder.make(from:to:)`: one page per image, page size = image size at 72 dpi-equivalent points; unreadable images are skipped and counted; throws if none is readable.
- `BlankPageDetector.blankPages(in:)`: page numbers with no text and almost no ink (rendered small, near-white). Detects only; removing goes through `PDFPageEditor`.
- `PDFReducer.reduce(_:to:)`: re-saves with image recompression; verifies the result opens, has the same page count and is smaller, otherwise throws `.notSmaller` and keeps nothing. Returns before and after sizes.
- `PDFOCR.makeSearchable(_:to:)`: renders each page at 2x (vector content becomes raster; rotation not handled), recognizes text on device (Vision) and writes a PDF whose pages keep the picture and carry an invisible text layer. Returns the number of characters found.
- `PageRanges.parse(_:pageCount:)` / `parseRanges`: reads typed page lists such as `1-3, 5, 8-10` (order kept, duplicates allowed, `5-3` descending); rejects unreadable text and pages outside the document. 7 tests.
Not planned yet: annotate, highlight, edit text, crop (need a UI contract first).

## Known limits
- `PDFMerger.merge` still does not check that `output` exists or is one of the inputs (the other functions refuse an existing output); fix pending.
- Runs on the caller's thread.

## Tests
`Packages/LHFinderKit/Tests/PDFToolsTests` (34 tests: merger 4, page editor 8, splitter 5, image builder 4, blank pages 4, reducer 5, OCR 4). Not verified: Vietnamese text in OCR, scans with noise or skew, rotated pages.

- `PDFMarkup.crop(_:to:pages:left:right:top:bottom:)` (margins in points, refuses margins that erase a page) and `PDFMarkup.highlight(_:in:to:)` (yellow highlight on every case- and diacritic-insensitive match; returns the count, writes nothing for 0). Both refuse an existing output.
