# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**废土清剿协议 (Wasteland Protocol)** is a Windows 2D action roguelite built with **Godot 4.7 stable**. Six regions form a repeating journey. Each region includes two encounters, a fork offering supply, a specialization workshop or an extra risk encounter, a final preparation shop and a Boss. Death resets the local build. Journey coins and confirmed ordinary ability ranks carry over. B1 pixel layers use native 2D motion clocks and attack sockets. The main scene is `scenes/Main.tscn`.

Game design, plans, and most docs are written in **Chinese**. Code identifiers, signal names, and comments are in English.

## Current baseline

Use the latest `origin/codex/b1-journey` or its descendants and check `scripts/tests/check_journey_baseline.ps1` before edits and exports. `B1-Journey.2` is visible on the title screen and window. Older wave branches put combat in Main. Port their mechanics through ChapterRun and exercise the chapter entry in the exported PCK. The [local delivery instructions](docs/journey-b1.md) cover both launch paths and byte verification.

## Common Commands

Run the game: import `project.godot` in Godot 4.7, then `F5` (main scene) or `F6` (current scene). No build step.

Full strict test suite (from repo root):

```powershell
powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1
```

Fast gameplay-only loop: `powershell -ExecutionPolicy Bypass -File scripts/tests/run_tests.ps1 -Group gameplay` (also `-Group art`, `-Group python`).

Single test suite (headless):

```powershell
godot --headless --path . --script res://scripts/tests/DamageTest.gd --quit-after 120
```

If `godot` is not on `PATH`, set `GODOT_BIN` to the absolute path of the Godot 4.7 console executable; the strict runner also auto-discovers WinGet installs.

Pre-push checks (from `docs/testing.md`) — one script runs whitespace, paused-ownership, secret-scan, and the strict suite:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/tests/prepush.ps1
```

## Strict Test Contract

Each Godot suite in `scripts/tests/` runs as an isolated Godot process. A suite passes only if ALL of:

- exits within 120 s with exit code 0,
- emits exactly one `TEST PASS: <SuiteName> <positive-count>` marker,
- contains no `SCRIPT ERROR`, `ERROR:`, or `TEST FAIL:`,
- contains no ObjectDB / RID / "resources still in use" leak warnings.

Python art-pipeline suites (`scripts/tests/test_*.py` plus `validate_art_pipeline_skill.py`) run as isolated interpreter processes and must exit 0 with exactly one `Ran N tests` summary (`N >= 1`) and no `FAILED` line or `Traceback`. They need Python 3.10+ and Pillow; `PYTHON_BIN` overrides the interpreter.

When adding a Godot suite, register it in `$gameplayTests` or `$artTests` in `scripts/tests/run_tests.ps1` and honor the marker contract; new `test_*.py` files are discovered automatically. Use `TestSupport.stop_audio()` for fixtures that touch `AudioManager` to avoid leaking players.

## High-Level Architecture

- `scripts/Main.gd` opens the tent, loads the campaign session and launches chapters through `scripts/campaign/ChapterSceneRegistry.gd`.
- `scripts/campaign/ChapterRun.gd` handles a chapter, combat feedback, UI, checkpoints and scene exits. Only Main and ChapterRun own production tree pause writes. See `scripts/tests/check_pause_ownership.ps1`.
- `scripts/systems/ChapterEncounterDirector.gd` owns encounter, pickup, shop, route and Boss transitions. Region directors implement the chapter-specific encounters. Chapter definitions and scene references live in `scripts/campaign/ChapterRunDefinitions.gd`.
- `scripts/systems/UpgradeSystem.gd` owns upgrade choices, family levels, coins, evolution eligibility and settlement transactions. Offers are seeded per encounter and family. Keep free selection, paid purchases and inheritance distinct.
- `scripts/systems/CampaignSession.gd`, `CampaignJourney.gd` and `CampaignJourneyStore.gd` handle journey rules, pending rewards, file conflicts and explicit recovery. Use isolated paths for tests. Never silently replace an unreadable profile or import a temporary file as the live save.
- `scripts/systems/CombatFeedback.gd` (with `scripts/effects/CombatVfx.gd` and `CameraEffects.gd`) — bounded combat feedback: VFX, camera impact, and merged hit-stop requests capped at 35 ms per rolling 100 ms window.
- `scripts/systems/AudioManager.gd` — synthesizes one-shots via `AudioStreamGenerator` on a fixed pool of 16 voices plus one laser-loop player; imported tracks (e.g. the industrial BGM) are separate stream players. Tests must run with `--audio-driver Dummy` so Windows audio handles cannot outlive a headless suite.
- `scripts/components/DamageTypes.gd` — the canonical `StringName` constants for damage sources. Anything that deals damage should pass one of these; anything that reacts to damage should key off them.
- `scripts/components/HealthComponent.gd` — atomic health/shield bookkeeping, `can_accept_damage()`, and the post-hit invulnerability window used by `Player.take_damage`. Refused hits must not refresh invulnerability.
- `scripts/actors/Player.gd` — movement, primary fire (multi-line, inertial projectiles, grenades), dash sweep damage, drones with turning laser rays, arc pulse, spike traps, burn stacking, stealth, and the overdrive window. Dash melee sweeps are geometric (`_distance_to_segment`), not physics collision.
- `scripts/actors/Enemy.gd`, `scripts/campaign/RegionalEnemyFactory.gd` and the regional Boss scripts implement enemy behavior and damage. Preserve terrain contact and attack timing in runtime tests.
- `scripts/ui/GameUI.gd` and `ChapterRunUI.gd` compose the HUD and menus. The chapter UI keeps navigation active during pauses. Test both focus order and visible text after layout.

## Plan Status

The active source line is documented in `README.md`, `docs/journey-b1.md` and `docs/release/current-readiness.md`. August wave plans describe historical builds. Human playthroughs, minimum hardware and publication decisions have independent acceptance criteria.

High-conflict files include Player, ChapterRun, ChapterRunUI, UpgradeSystem, the journey scripts and the strict runner. Keep parallel working copies isolated.

## Working Agreements (from `AGENTS.md`)

- After a change is complete and verified, commit it as a focused commit and push the current branch to `origin`.
- Before each push: run the most relevant verification, report failures honestly, and never push secrets, generated `.godot/` state, `.worktrees/`, or unrelated `.superpowers/sdd` evidence files.
- Do not change repository visibility, remotes, branch protection, or rewrite history without explicit user approval.

## Performance Baseline

Read `docs/performance/campaign-endless-profile-contract-v1.md` for real-clock sampling. Keep other Godot loads idle during measurements. Fixed-step input runs verify mechanics only. Older wave stress fixtures remain regression coverage.
