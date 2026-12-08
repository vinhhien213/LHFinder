# LHFinder: instructions for AI agents

Open-source Finder companion for macOS (Swift, SwiftUI, XcodeGen, SwiftPM). Read in this order before any work:

1. `.ai/rules.md` : rules, protected files, what you must never do on your own
2. `.ai/architecture.md` : layers, data flow, module rules
3. `.ai/team.md` : roles, workflow, handoffs
4. newest file in `.ai/handoffs/` : where the last session stopped
5. `replica/architecture.md` : the approved plan and milestones

Quick facts: macOS 14+, bundle id `com.lhfinder.app`, modules in `Packages/LHFinderKit`, app in `App/`, extensions in `Extensions/`. Commands: `make setup` (once), `make check`, `make build`, `make run`.

Never: push, `rm -rf`, auto-commit, print or commit secrets, edit protected files without asking (list in `.ai/rules.md`). Explain to the owner in Vietnamese; code, identifiers and code comments in English.
