# Handoff: milestone 0 closed, project standards set up

- Date: 2026-12-08
- From: macos-engineer   To: tech-lead
- Milestone / task: m0 foundation and signing spike
- Status: partly done (two manual checks pending)

## Goal
Convert the MVP to an Xcode project named LHFinder, extract shared code into `LHFinderKit`, and prove that signing with a free Apple Development identity supports an App Group, FinderSync and Quick Look.

## Done (with evidence)
- Xcode project generated from `project.yml`; unsigned and signed Debug builds succeed -- verified by `xcodebuild ... build` -> BUILD SUCCEEDED.
- `codesign --verify --deep --strict` passes for app and both extensions -- verified.
- App Group `<TEAMID>.com.lhfinder.app` works with no embedded provisioning profile: container created, `data/lhfinder.sqlite` written -- verified by listing the container and the sqlite file.
- FinderSync and Quick Look extensions registered (pluginkit); FinderSync process ran with no crash report -- verified.
- App drains the mailbox on a Darwin notification (simulated request file consumed) -- verified.
- `swift test` in the package: 11 tests, 0 failures -- verified.
- Committed as 730700e on `main` and pushed to the private repo `vinhhien213/LHFinder` -- verified by `gh repo view`.
- Project standards added (`.ai/`, `.claude/agents/`, secret scanner and pre-commit hook, CI workflow, docs skeleton). Secret scanner tested on a scratch repo (fake token, `.env`, private-key header all blocked; value never printed) -- verified.

## Not done / unknown
- NOT verified: a real Finder click ("Gui sang LHFinder" or toolbar button) makes the extension write a request that the app shows. Owner must click once. Until then the extension-to-app path is only proven from the app side.
- NOT verified: Quick Look renders a `.md` file.
- Unknown: whether signing without a paid account stays valid over weeks (no profile is embedded; certificate valid until 2027-12-02). TCC grants surviving rebuilds is untested (milestone 3).
- CI workflow (`.github/workflows/ci.yml`) has not run on GitHub yet.
- Debt: `App/AppState.swift` (362 lines) and `App/ContentView.swift` (446 lines) exceed the 300-line limit and hold image/PDF/search/OCR logic that belongs in modules.
- Debt: UI strings are hard-coded Vietnamese; localization scaffold (String Catalog) not started.

## Decisions waiting for the owner
1. Commit the new standards files? (nothing from this session is committed yet.)
2. Track `.claude/skills/` (third-party replica skills, MIT) in git, or keep them local?
3. Make the repo public later? Check first: commit author email is public, and `replica/recon.md` analyzes the original product.
4. Bundle id and name are settled (`com.lhfinder.app`, LHFinder). Quick Share model (self-hosted Worker) still needs confirmation; it is milestone 6.

## Files touched
- Added: `.ai/*`, `.claude/agents/*`, `CLAUDE.md`, `SECURITY.md`, `scripts/check-secrets.sh`, `.githooks/pre-commit`, `.github/*`, `.env.example`, `docs/prd.md`, `docs/api-spec.md`, module READMEs.
- Modified: `.gitignore`, `Makefile`, `README.md` (protected files: owner asked for these changes in this session).

## Risks and surprises
- A first version of the secret scanner failed open (BSD grep read `-----BEGIN` as an option). Fixed; any change to the scanner must re-run the scratch-repo test in the handoff above.
- macOS `grep` differs from GNU grep; test scripts on this Mac.

## Next steps (in order)
1. Owner does the two manual checks (Finder click, `.md` preview) and reports.
2. tech-lead writes the milestone 1 brief: FinderSync menu "Rename..." -> mailbox action `rename` -> app opens Batch Rename with those files -> history + undo.
3. macos-engineer / extension-engineer implement; qa-engineer adds tests for the mailbox action; security-reviewer checks that `paths` from the mailbox are validated.

## How to resume
- Read: `.ai/rules.md`, `.ai/architecture.md`, `replica/architecture.md` (milestone 1).
- Run: `make setup` (once), `make check`, `make build`.
- Start with: ask the owner for the result of the Finder click check.

## Sign-off
- qa-engineer: pending
- security-reviewer: pending (first review: mailbox input validation, in milestone 1)
- tech-lead: pending
