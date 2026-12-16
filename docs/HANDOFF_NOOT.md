# No One Owns Tomorrow: build handoff (branch claude/noot-full-44ld7r)

For any AI or person picking this build up. Newest milestone first. Scope: the locked "No One Owns Tomorrow:
Full Game Scope v1" (Duff, Dec 15, 2026). This is one side of a blind two-builder comparison: don't open the
other builder's branch or PR until both are labeled for review.

## How to check anything here
- `tools/test.sh` -> `TESTS PASS` (parse check, tests/run_tests.gd, run -> mission -> run flow).
- `for t in qol_check opening_check card_touch_check sound_check; do godot --headless --path . --script tools/$t.gd; done`
  -> `QOL PASS`, `OPENING PASS`, `CARD TOUCH PASS`, `SOUND PASS`. `sh tools/test_runner_selftest.sh` -> `RUNNER SELFTEST PASS`.
- Drawn Signal Box autoplay: `xvfb-run -a godot --path . --rendering-driver opengl3 res://scenes/tactical.tscn -- --autoplay --out /tmp/autoplay` (exit 0, ~6 min).
- Web build: `godot --headless --path . --export-release "Web" build/web/index.html` (needs the 4.8 `web_nothreads` templates).
- The APK comes from CI on the PR (no Android SDK in a cloud session; never make a signing key).

## M0. Base (Dec 15, 2026)
- Branched from main at b5f55ac. Merged PR #45's head 036fe69 (Two Cuts opening, the dream, Teodor's joined scenes,
  Pause on web, the upright-iPhone touch fix, the test-runner fix). **Left out:** its edits to `CLAUDE.md` and
  `.github/workflows/build.yml`, and its new `.github/workflows/web_first_move.yml` (rule and workflow files are
  Duff's to change; listed in the PR).
- Because the workflow edit is left out, CI still stamps the Android label from `config/name` in project.godot. So
  `config/name` is now "No One Owns Tomorrow" (was kept as the old title in PR #45 to keep web/desktop save folders).
  Scope pick: old saves need not load. Package id, signing, repo name and web address are unchanged.
- Save format is version 2 (`RunState.SAVE_VERSION`, `FightSave.VERSION`). A run save from an older build, or a
  broken file, is renamed `run.save.old` the first time the title sees it; the title says so once. Checked in
  `tools/qol_check.gd`.
- Wording pass for the ordinary present-day city (no checkpoints, soldiers, curfew trucks or Emergency Order in
  player text): `scripts/ui/text.gd`, `scripts/sim/rules.gd`.
- Proof on this commit: tools/test.sh TESTS PASS (66 tests), QOL / OPENING / CARD TOUCH / SOUND PASS, runner
  self-test PASS, Signal Box autoplay exit 0 (43 frames, 10 turns, not stalled), local web export OK (pack 43.9 MB).

## M1 groundwork already in this commit
- `scripts/sim/data.gd` reads `data/*.json`. `data/missions.json` holds 12 mission maps (one per district);
  `Battle.create_mission({"mission": id, ...})` builds a fight from a definition (`Battle.create_from_def`).
  With no `mission` key the old hard-wired Signal Box is built, and a test proves the data-built Signal Box is the
  same fight, log for log.
- The squad bot moved from `tools/mission_sim.gd` to `scripts/tactics/mission_bot.gd` (the sim and the drawn
  autoplay both call it).
