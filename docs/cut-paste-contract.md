# Contract draft: Cut and Paste files in Finder with Cmd+X / Cmd+V

Status: AGREED and CODED (unverified: needs the Accessibility and Automation permissions, granted by the owner). Earlier: PARTLY AGREED. Owner answers: (1) Cmd+V moves immediately, (2) Cmd+C / Cmd+V stays Finder's normal copy, (3) expiry and Automation permission: owner asked for an explanation first (see below). Only `Core.CutBuffer` is coded. The owner chose real Cmd+X / Cmd+V (not a context menu).

## Behaviour
1. **Cut (Cmd+X):** only when Finder is the frontmost app and focus is in a file list, icon or column view (not a text field such as rename or search). LHFinder reads Finder's selection and remembers it as a *cut set*. Finder itself does nothing with Cmd+X on files, so the key press is consumed only in this case. Otherwise the key passes through untouched.
2. **Paste (Cmd+V):** intercepted only while a cut set exists. The destination is the folder of the front Finder window (the Desktop if no window is open). **Owner decision: the move runs immediately, with no sheet** (this overrides "press Apply" of decision 15 for Cut/Paste only). It still uses the Move plan: same-name items keep both (`name 2.ext`), the batch is all-or-nothing with rollback, a folder moved into itself is refused, and the result is written to History so it can be undone from the History screen. With no cut set, Cmd+V passes through, so Finder's normal copy and paste is unchanged.
3. **Cancel:** the cut set is dropped after a successful Apply, after Esc in the sheet, after 10 minutes, when the app quits, or when Cmd+C is pressed in Finder (the new clipboard wins).
4. **Feedback:** the menu bar icon shows how many items are cut; the status line says "N items cut".

## Rules
- Items must exist, be absolute paths, and stay under the same checks as `MailboxValidator` (no symlink tricks, at most 500 items). A missing item at paste time is reported, not skipped silently.
- Paste into a folder that is one of the cut items, or inside one, is refused (same plan check as Move).
- Paths are never logged.

## Permissions (granted by the owner, never requested silently)
- **Accessibility:** a listen-and-filter event tap for Cmd+X and Cmd+V and a focus-role check. The tap must pass every other event through and be re-enabled if macOS disables it.
- **Automation (Apple Events to Finder):** read the selection and the front window's folder. Needs `NSAppleEventsUsageDescription` in `project.yml`. The app is not sandboxed, so no entitlement change.

## Pieces
- `Core.CutBuffer` (pure state machine: `cut(paths, now)`, `take(now)`, `clear`, expiry) with unit tests.
- App: `CutPasteMonitor` (event tap, Finder-frontmost check, focus-role check) and `FinderBridge` (selection and front-folder through Apple Events), both thin and not unit-testable; tested by hand.
- Reuses `AppState.openTransfer(kind: .move, ...)`; no new mailbox action and no change to the Finder extension.

## Owner answers
1. Immediate move on Cmd+V. 2. Cmd+C then Cmd+V stays Finder's own. 3. After the explanation: 10 minutes and the Automation permission approved.

## Open questions for the owner (original)
1. Is "nothing moves until Apply" acceptable for Cmd+V, or should a plain paste move immediately (faster, but breaks decision 15)?
2. Should Cmd+C then Cmd+V keep using Finder's normal copy (proposed), or also go through LHFinder's Copy sheet?
3. Is 10 minutes the right expiry?
4. Is it acceptable to ask for the Automation permission as well as Accessibility?
