# Owner decision log

Decisions made by the owner (a human). Agents must not reopen these without asking. Newest section last. If a decision is missing here and not in the code, it has not been made: ask.

## 2026-12-08

| # | decision | consequence for agents |
| --- | --- | --- |
| 1 | Name LHFinder, bundle id `com.lhfinder.app`, repo `vinhhien213/LHFinder` | extension ids are `com.lhfinder.app.<name>`; never rename without asking (renaming resets macOS permissions) |
| 2 | macOS 14 minimum | no macOS 15 only APIs without an availability check |
| 3 | Open source, MIT licence, no payments, no licence or trial | no payment code; features for licence/trial/auto-update are `skip` in `replica/features.csv` |
| 4 | No paid Apple Developer account; internal builds only | signed with the free Apple Development identity; no Developer ID, notarization, DMG or Sparkle for now |
| 5 | Cloudflare for the backend | one Worker + R2 + D1, used by `cf` CLI unless a `wrangler.toml` exists; only for Quick Share |
| 6 | Quick Share: self-hosted per user, built | owner delegated the design on 2026-12-09: Worker + R2 + D1 in `worker/`, client in `Connections`; deploying is a separate step that needs a Cloudflare login |
| 7 | Use 7-Zip, LAME and libwebp as helper binaries, and the `KeyboardShortcuts` library | ship their notices; no other dependency without asking |
| 8 | Keep the current folder structure (`App/`, `Extensions/`, `Packages/LHFinderKit/`); do not move to `src/modules/` | module = a SwiftPM target with its README and tests |
| 9 | Commit per function: one logical change per commit, each builds and passes `make check` | never bypass the hook (`--no-verify`); fix the cause |
| 10 | Commit and push only when the owner asks; show the diff first | stage nothing, commit nothing, push nothing on your own |
| 11 | CI runs again (push to main and pull requests). Earlier the same day the owner paused it, then reversed that. | the first run failed on an unsupported macOS runner; the label was changed to `macos-15` as an untested guess. Check the first run and fix the label if it fails again |
| 12 | Third-party skills in `.claude/skills/` are not published | they are git-ignored; do not add them |
| 13 | The repository stays private until the app is finished; make it public only when the owner says the app is complete | never change visibility; before going public re-check commit author email and `replica/recon.md` (it analyzes the original product) |
| 14 | Hand off work in written chunks so another session or AI can continue | see `.ai/team.md`; update `.ai/status.md` and write a handoff at the end of every chunk |
| 15 | Copy To / Move To contract approved (2026-12-08): name conflicts keep both (`name 2.ext`); a batch is all-or-nothing with rollback; the app shows a confirmation sheet before running a Finder request; two same-name folders count as a conflict (no merge yet) | contract in `Packages/LHFinderKit/Sources/FileOps/README.md`; tests first, then code |
| 16 | Cut/Paste uses real Cmd+X and Cmd+V in Finder. Cmd+V moves immediately (no sheet) but keeps both on name clashes, is all-or-nothing with rollback and is undoable from History. Cmd+C then Cmd+V stays Finder's own copy and paste. Expiry is 10 minutes and the Automation permission for Finder is approved | owner, 2026-12-08; contract in `docs/cut-paste-contract.md` |
