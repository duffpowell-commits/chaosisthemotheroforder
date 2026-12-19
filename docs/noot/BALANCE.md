# No One Owns Tomorrow: the mission balance table (M6, Dec 16, 2026)

Scope definition: on standard, for each tactical mission, at least one squad member gets off the map alive in
60 to 70 percent of automated runs (300 runs or more per mission). Story and brutal are held to the scope
doc's proposed bands: 80 to 90 and 40 to 50.

How it was measured: `godot --headless --path . --script tools/mission_table.gd -- 300 all [seeds N]`. Each row is
300 fights played by the squad bot on the real rules, at the mission's reference squad and its own numbers for
that level (`Campaign.level`: guards, a chance of one more, police per wave). The numbers were tuned on the
fights seeded from 7001 (and four rows were then centred between that set and the 90001 set), so the third set,
seeded from 50001, is the only one the tuning never saw.

| mission | level | squad | guards | chance of one more | police per wave | someone out: tuned set (7001) | second set (90001) | unseen set (50001) | all 900 | objective met (7001) | our dead a fight (7001) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| signal_box | story | 3 | 4 | 10% | 0 | 85.7% | 87.0% | 85.3% | 86.0% | 97.0% | 0.53 |
| signal_box | standard | 3 | 4 | 70% | 0 | 63.7% | 67.3% | 67.3% | 66.1% | 77.7% | 1.43 |
| signal_box | brutal | 3 | 6 | 15% | 0 | 43.3% | 46.7% | 44.3% | 44.8% | 49.3% | 2.25 |
| permit_office | story | 4 | 3 | 24% | 0 | 86.7% | 86.3% | 81.3% | 84.8% | 94.3% | 0.80 |
| permit_office | standard | 4 | 3 | 57% | 0 | 64.7% | 64.3% | 60.3% | 63.1% | 83.0% | 1.68 |
| permit_office | brutal | 4 | 3 | 88% | 0 | 46.7% | 42.3% | 44.7% | 44.6% | 74.3% | 2.43 |
| lantern_march | story | 4 | 4 | 12% | 1 | 83.7% | 80.7% | 82.3% | 82.2% | 83.7% | 0.00 |
| lantern_march | standard | 4 | 4 | 79% | 1 | 63.0% | 69.0% | 64.7% | 65.6% | 63.0% | 0.00 |
| lantern_march | brutal | 4 | 4 | 31% | 2 | 44.0% | 47.7% | **51.0%** | 47.6% | 44.0% | 0.00 |
| customs_shed | story | 4 | 4 | 33% | 2 | 85.7% | 88.3% | 89.7% | 87.9% | 85.7% | 0.05 |
| customs_shed | standard | 4 | 4 | 0% | 4 | 65.0% | 70.0% | **70.3%** | 68.4% | 65.0% | 0.02 |
| customs_shed | brutal | 4 | 4 | 92% | 4 | 44.7% | 49.0% | 48.0% | 47.2% | 44.7% | 0.02 |
| foundry_gate | story | 5 | 5 | 0% | 3 | 86.3% | 87.7% | 87.7% | 87.2% | 86.3% | 0.16 |
| foundry_gate | standard | 5 | 5 | 55% | 3 | 63.3% | 70.0% | 64.0% | 65.8% | 63.3% | 0.39 |
| foundry_gate | brutal | 5 | 6 | 0% | 4 | 42.3% | **50.3%** | 46.0% | 46.2% | 42.3% | 0.41 |
| sanctuary | story | 5 | 6 | 20% | 0 | 82.7% | 89.0% | 85.0% | 85.6% | 83.3% | 1.05 |
| sanctuary | standard | 5 | 6 | 46% | 0 | 65.0% | 66.0% | 67.0% | 66.0% | 66.3% | 1.98 |
| sanctuary | brutal | 5 | 6 | 71% | 0 | 45.7% | 47.7% | 50.0% | 47.8% | 47.7% | 2.93 |
| garden_party | story | 5 | 6 | 10% | 0 | 83.0% | 85.3% | **79.0%** | 82.4% | 85.0% | 1.19 |
| garden_party | standard | 5 | 6 | 32% | 0 | 63.7% | 68.0% | 60.7% | 64.1% | 65.0% | 2.06 |
| garden_party | brutal | 5 | 6 | 51% | 0 | 45.7% | 47.0% | 44.3% | 45.7% | 46.7% | 2.84 |
| ledger_room | story | 5 | 6 | 23% | 0 | 86.0% | 86.3% | 87.7% | 86.7% | 87.3% | 0.92 |
| ledger_room | standard | 5 | 6 | 77% | 0 | 65.3% | 65.3% | 66.0% | 65.5% | 66.3% | 1.83 |
| ledger_room | brutal | 5 | 7 | 27% | 0 | 45.3% | 44.3% | **38.0%** | 42.5% | 46.0% | 2.56 |
| motor_pool | story | 5 | 4 | 11% | 0 | 83.7% | 84.7% | 84.3% | 84.2% | 89.3% | 1.65 |
| motor_pool | standard | 5 | 4 | 43% | 0 | 64.0% | 65.3% | 65.7% | 65.0% | 69.0% | 2.39 |
| motor_pool | brutal | 5 | 7 | 44% | 0 | 46.0% | 44.0% | 44.3% | 44.8% | 47.3% | 2.79 |
| dead_air | story | 6 | 6 | 42% | 0 | 85.3% | 87.3% | 88.0% | 86.9% | 86.0% | 1.10 |
| dead_air | standard | 6 | 7 | 0% | 0 | 65.0% | 68.7% | 66.3% | 66.7% | 65.7% | 2.16 |
| dead_air | brutal | 6 | 7 | 42% | 0 | **39.0%** | 45.0% | 40.0% | 41.3% | 40.0% | 3.72 |
| kell_gate | story | 6 | 6 | 18% | 0 | 84.3% | 90.0% | 87.7% | 87.3% | 85.3% | 1.51 |
| kell_gate | standard | 6 | 6 | 47% | 0 | 63.7% | 66.0% | 67.3% | 65.7% | 64.7% | 2.71 |
| kell_gate | brutal | 6 | 6 | 72% | 0 | 47.0% | 49.0% | **51.0%** | 49.0% | 48.3% | 3.64 |
| the_square | story | 6 | 6 | 5% | 1 | 83.7% | 83.0% | 84.7% | 83.8% | 83.7% | 0.00 |
| the_square | standard | 6 | 6 | 25% | 1 | 65.3% | 65.0% | **70.7%** | 67.0% | 65.3% | 0.00 |
| the_square | brutal | 6 | 6 | 66% | 1 | 45.0% | 43.7% | 45.0% | 44.6% | 45.0% | 0.00 |

Bold = outside that level's band.

- Tuned set (7001): 35 of 36 rows inside their band; all 12 standard rows inside 60 to 70.
- Second set (90001): 35 of 36 inside; standard rows outside: none.
- Unseen set (50001): 30 of 36 inside; standard rows outside: customs_shed 70.3, the_square 70.7.
- All 900 fights a row: 36 of 36 inside.
- A row of 300 fights at 65 percent has a sampling error of about 2.8 points, so a band 5 points either side of
  the middle will lose a row or two on any fresh set of fights. That is what the unseen set shows.

## What the numbers hide (read before trusting the table)

- **The bot is the player.** The table says what the quiet squad bot does, at a reference squad. A person plays
  better in some fights and worse in others. Nobody has played these fights on a phone.
- **At a strike or a march "someone got out" is the same number as "the objective was met"** (nobody dies there; a
  lost march books everyone), so those rows are really the win rate.
- **More police is not always harder.** At the Foundry Picket, five or more police arriving a turn jam at the gate
  (the walls on the second row) and the strike gets easier: 55 percent with four a turn, 85 with five. Its brutal
  level therefore uses a sixth man on the first line and harder batons (`baton` 73) instead of more arrivals. The
  jam itself is not fixed.
- **At Kell the eighth guard helps you.** With seven guards someone gets out 28 percent of the time, with eight 71.
  The eighth patrol is a rookie who is always wavering; the bot talks him over and he opens the fight up. Brutal
  there stops at six plus a 72 percent chance of a seventh. Worth a look by whoever reviews the map.
- **Several stealth missions fall off a cliff at one guard.** At the Permit Office someone nearly always gets out
  past three guards and about one time in three past four (from the tuning runs). The levels differ only by the
  chance of that one more guard, so a given night is either comfortable or brutal; the percentage is the mix.
- In a run the regime's eyes on a district add guards, a decoy takes two away and Sorel's advisers one, on top of
  these numbers.

## The whole game by bot (20 seeds, four styles, `tools/playthrough.gd -- 20 mix <level>`)

| level | seeds that end | reach the constitution | weeks a run | fights a run | endings |
|---|---|---|---|---|---|
| story | 20 of 20 | 20 | 60.2 | 13.2 | The Twelve 8, The New Continuity 5, Under Management 5, The Open Republic 2 |
| standard | 20 of 20 | 18 | 65.4 | 13.1 | The Twelve 6, The New Continuity 5, Under Management 5, The Open Republic 2, The Window Closes 2 |
| brutal | 20 of 20 | 5 | 61.2 | 13.2 | The Window Closes 9, Captured 6, The New Continuity 3, Under Management 2 |

Re-run after review round 1 (Dec 16): the careful styles now bring the Square to Ready before the last march, because
winning it sooner makes you an occupier. That costs them weeks (standard was 61.6 weeks with 19 reaching the
constitution before the fix). The mission table above is unchanged by that round: no fight rule or mission number moved.

## Lite mode (`xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/lite_bench.gd`)

A cloud session draws with a software renderer, so the milliseconds only compare normal with lite on that
machine. Draw calls and triangles carry over to a phone. 90 frames each, at each fight's first turn.

| fight | units | normal: ms a frame | draw calls | triangles | lite: ms a frame | draw calls | triangles |
|---|---|---|---|---|---|---|---|
| dead_air | 14 | 669.8 | 4023 | 3933006 | 153.1 | 1014 | 220671 |
| the_square | 12 | 605.9 | 3872 | 3414558 | 140.1 | 1024 | 209037 |
| signal_box | 8 | 500.6 | 3418 | 2755507 | 121.7 | 884 | 141545 |

Before M6 the heaviest fight (Dead Air) took 1150 ms a frame in normal on the same machine. One change, not visible
in a side-by-side render: the street's reflection probe is drawn once instead of every frame (it was redrawing the
street six times a frame, for surfaces the comic look made matte). The counters above don't include the probe's
passes, which is why the draw calls and triangles read the same before and after.

Normal is still about eighteen times lite's triangles: shadows from the moon, the searchlight and three street lamps
(six passes each), plus the ink outlines. A slow phone wants GRAPHICS LOW. Not done, and worth doing with a phone in
hand: on the phone's renderer the lamps could cast two-pass shadows instead of six-pass ones. It was tried and taken
back out, because the web renderer doesn't support them and a cloud session can't draw the phone's renderer to check
the look. The real slow-phone check is Duff's.
