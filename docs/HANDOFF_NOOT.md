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

## M1. The spine: the whole campaign, thin (Dec 15, 2026)
What plays: NEW GAME (story / standard / brutal) -> Two Cuts -> the Rail Yards weeks exactly as before -> the city
planner over the other districts (4 in Act 1, 10 in Act 2, 12 in Act 3) -> an operation per district in the tactical
scene -> rallies or seizures -> Act cards -> event cards (coalition seats, foreign offers, the regime's moves) ->
taking Continuity Square -> the Republic (7 articles, 3 visits from the old order) -> one of 11 endings with its
art and the Ledger's lines -> credits -> New Game Plus (first cut).

- Rules: `scripts/sim/campaign.gd` (pure, over `RunState`). Phases `yards` (rules.gd untouched), `city`, `republic`,
  `over`. Content in `data/*.json` (docs/DATA_FORMATS.md). Bot: `scripts/sim/campaign_bot.gd` (styles clean, hard,
  client, giver). Fights inside bot runs are played by `scripts/tactics/mission_bot.gd` on the real rules.
- Screens: `scripts/ui/screens.gd` (static functions over game.gd's paper helpers); game.gd routes through
  `Campaign.*` and calls `Screens.route` once the yards weeks end.
- Saves: `RunState.to_json / from_json` (the RNG state is written as text; JSON rounded it before, so a loaded run
  rolled different dice). District loops that roll dice go in data order (JSON sorts keys).
- The first-run lessons (`Campaign.TEACH`): week 1 and 2 of the yards offer a few actions each. Scripted checks turn
  them off with `new_opts = {"tutorial": false}`.
- Checks: `tools/test.sh` (83 tests incl. `tests/noot_tests.gd`), `tools/campaign_ui_check.gd` -> `CAMPAIGN UI PASS`
  (`-- --pics docs/renders/noot/m1` under xvfb saves each screen), `tools/playthrough.gd -- 20 mix` ->
  `PLAYTHROUGH PASS`, `tools/mission_table.gd` (the 60 to 70 table; `tune` proposes guard counts).
- M1 numbers (20 seeds, mixed styles, standard): every seed reaches an ending; 15 of 20 draft the constitution;
  58.5 weeks and 12.4 fights a run; endings seen: open_republic, new_continuity, client_state, federation,
  window_closes, captured.
- Thin on purpose, to be deepened: all 12 missions are "work the objective, get out" on their own maps (strike,
  march, classes, facing and height are M2); mission guard counts are a rough tune (final table in M6); recruits
  join by rules with a report line (their scenes are M3/M4); the planner still wears the dossier look (poster pass M3).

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
