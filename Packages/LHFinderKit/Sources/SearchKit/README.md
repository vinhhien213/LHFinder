# SearchKit

Status: extracted from the MVP (`Tools.search`). Owner role: macos-engineer.

## Purpose
Find files by name and by the content of small text files. Read-only.

## Public contract
- `FileSearch.search(folder:query:) -> [URL]`: case- and diacritic-insensitive, with `đ` folded to `d` (so `duong` finds `Đường`, and the other way round); scans at most 5000 items, returns at most 200 results; reads content only for known text extensions under 1 MB; skips hidden files and package contents.

## Known debt (behavior fixes, separate commits)
- Runs synchronously on the caller's thread; the app calls it on the main thread.
- Directories are returned when their name matches.
- Content search folds the whole text of each file (up to 1 MB) in memory; fine at the current caps, slow if the caps grow.

## Tests
`Packages/LHFinderKit/Tests/SearchKitTests` (11 tests).
