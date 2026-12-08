# ProductivityKit

Status: started 2026-12-08 (Snippets). Owner role: macos-engineer.

## Purpose
Small everyday tools: saved text snippets, Keep Awake, Quick Controls.

## Public contract
- `SnippetStore(fileURL:)`: snippets in folders in one JSON file. `add`, `update`, `delete`, `matching(_:)` (case- and diacritic-insensitive, `đ` folded), `folders`, `importFile(_:into:)` (JSON array of `{title, text, folder}`, or text/markdown blocks separated by a `---` line, first line = title). A corrupt store throws `.unreadableStore` and is never overwritten.
- `KeepAwake`: `start(duration:onFinish:)` / `stop()` / `isActive` / `endsAt`. Holds two IOKit power assertions (system and display idle sleep); a duration ends by itself. Tests check the real system list with `pmset -g assertions`.
- `QuickControls(runner:)`: Dark Mode, mute, Dock auto-hide, desktop icons, each through a documented system command (`osascript`, `defaults`, `killall`) behind a `CommandRunning` protocol so tests check the exact command lines. Changing Dark Mode or mute may make macOS ask for Automation permission; Dock and Finder are restarted to apply their switches. Reads (`isDarkMode`, `isDockAutoHide`, ...) never change anything.

## Not built
The compact snippet menu at the text cursor (needs Accessibility, wave 3 in `.ai/backlog.md`).

## Tests
`Packages/LHFinderKit/Tests/ProductivityKitTests`.

- `WindowLayout` (halves, quarters, thirds, maximize, center) with pure `frame(in:current:)`; `WindowMover.place(_:)` moves the frontmost window of another app through Accessibility (throws `.notTrusted` without the permission). Reached from the menu bar; global shortcuts are not wired yet.
- `SnapZone.layout(at:in:)` : which layout a drop near an edge or corner means (nil in the middle). The app turns it on from the menu bar (`SnapAreas`: global mouse monitor, translucent overlay, then `WindowMover.place`); off by default.
