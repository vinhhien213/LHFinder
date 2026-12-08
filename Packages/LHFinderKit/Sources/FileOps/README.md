# FileOps

Status: started in milestone 0. Owner role: macos-engineer.

## Purpose
File operations that change the file system, always safe and undoable.

## Public contract
- `RenamePair`, `BatchRename.preview(files:pattern:start:)` : pattern tokens `{n}` and `{name}`; `/` and `:` become `-`.
- `BatchRename.rename(_:)` : two-phase rename with rollback. Rejects duplicate destinations and existing files before moving anything. Returns the pairs that changed; undo = rename the reversed pairs.

## Planned
Copy To / Move To, archives (7-Zip helper), folder sync, duplicates, storage scan. Each needs a contract here before code.

## Rules
- Depends on nothing (and not on `Core` yet). Callers record operations in `Core.OperationHistory`.
- Never overwrite; never delete (Trash only); fail the whole batch before touching a file when a conflict is detectable.
- Do not add to a file past 300 lines; split by responsibility.

## Tests
`Packages/LHFinderKit/Tests/FileOpsTests` (6 tests: preview, swap, no overwrite, duplicate destinations, undo).
