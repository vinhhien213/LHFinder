# SearchKit

Status: extracted from the MVP (`Tools.search`). Owner role: macos-engineer.

## Purpose
Find files by name and by the content of small text files. Read-only.

## Public contract
- `FileSearch.search(folder:query:) -> [URL]`: case-insensitive; scans at most 5000 items, returns at most 200 results; reads content only for known text extensions under 1 MB; skips hidden files and package contents.

## Known debt (behavior fixes, separate commits)
- Vietnamese `đ` is not folded to `d` (the architecture requires folding).
- Runs synchronously on the caller's thread; the app calls it on the main thread.
- Directories are returned when their name matches.
- The query is not diacritic-insensitive beyond what `localizedCaseInsensitiveContains` does.

## Tests
`Packages/LHFinderKit/Tests/SearchKitTests` (7 tests).
