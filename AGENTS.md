# Project Workflow

## Active game baseline

- Start game changes from the latest `origin/codex/b1-journey` or a descendant. Check the worktree, branch, HEAD and upstream before edits. The six-region game opens `scenes/Main.tscn` and runs combat through `scripts/campaign/ChapterRun.gd`. The current menu and window display `B1-Journey.2`.
- Older `master`, `codex/b1-pixel-art`, `codex/overdrive-charge` and `scripts/tests/fixtures/LegacyWaveMain.gd` describe wave builds. Port a requested behavior through the active chapter coordinator and verify it in a playable chapter. Never copy the old entry point over the journey.
- Run `scripts/tests/check_journey_baseline.ps1` before building. For a local playable delivery, use `verify_endless_package.ps1` followed by `install_verified_journey.ps1` and its `-VerifyInstalled` check. Launch `build/windows/B1-Journey/WastelandProtocol.exe` with its matching PCK. Update both launch aliases together. See [the version and delivery guide](docs/journey-b1.md).

## Git workflow

After completing and verifying a change, create a focused Git commit and push the current branch to `origin` automatically.

Before each push:

- Confirm the commit contains only completed, relevant work.
- Run the most relevant available verification and report failures honestly.
- Do not push secrets, credentials, generated local state, or unrelated in-progress edits.
- Do not change repository visibility, remotes, branch protection, or rewrite history without explicit user approval.
