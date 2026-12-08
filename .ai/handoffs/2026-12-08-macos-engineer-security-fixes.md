# Handoff: security review fixes

Done (one commit each, 318 tests, make build OK): ZIP full-entry validation + symlink refusal + limits + cleanup; 7z block parsing + symlink refusal + limits; move deny list for system folders; FinderBridge without alias resolution; CutPasteMonitor async + AXSecureTextField + unknown focus = text input; paste destination shown in status; Preview cap 500.

Not verified: everything that needs a real Finder or permissions (Cut/Paste, Apple Events, Services, Quick Look). Symlink tests use real zip/7zz archives. The 100000-entry and 50 GB limits are constants without a test at full size (allEntries(maxCount:) is tested with a small cap).

Not re-reviewed by the security-reviewer after the fixes. Nothing pushed (owner said not yet).
Next: owner click-through; blockers in .ai/backlog.md (Quick Share, Drive, OneDrive, SFTP/FTP/SMB, Remote Connections are deferred).
