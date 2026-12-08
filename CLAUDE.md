# LHFinder: instructions for AI agents

Open-source Finder companion for macOS (Swift, SwiftUI, XcodeGen, SwiftPM). Read in this order before any work:

1. `.ai/status.md` : where the project is right now and what is verified
2. `.ai/decisions.md` : decisions the owner already made (do not reopen)
3. newest file in `.ai/handoffs/` : where the last session stopped
4. `.ai/rules.md` : rules, protected files, what you must never do on your own
5. `.ai/architecture.md` : layers, data flow, module rules
6. `.ai/team.md` : roles, workflow, handoffs
7. `replica/architecture.md` : the approved plan and milestones

At the end of every work chunk: write a handoff and update `.ai/status.md`.

Quick facts: macOS 14+, bundle id `com.lhfinder.app`, modules in `Packages/LHFinderKit`, app in `App/`, extensions in `Extensions/`. Commands: `make setup` (once), `make check`, `make build`, `make run`.

Never: push, `rm -rf`, auto-commit, print or commit secrets, edit protected files without asking (list in `.ai/rules.md`). Explain to the owner in Vietnamese; code, identifiers and code comments in English.
