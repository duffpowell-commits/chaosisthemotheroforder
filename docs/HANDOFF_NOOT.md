# No One Owns Tomorrow: build handoff (branch claude/noot-full-44ld7r)

For any AI or person picking this build up. Newest milestone first. Scope: the locked "No One Owns Tomorrow:
Full Game Scope v1" (Duff, Dec 15, 2026). This is one side of a blind two-builder comparison: don't open the
other builder's branch or PR until both are labeled for review.

## The first weeks (Dec 31, 2026)
- Scenes: `dialogue/first_weeks.dlg`. Which one plays: `Story.week_scenes(s)`; seen ones are in `flags.talks` (missing = a save from before, no
  scenes). `game.gd _open_week` plays them before the page; SKIP finishes one. They must never `set` anything (a test checks).
- Notes: `Text.LESSONS` + `Text.note(s, id)`, which fills in the run's numbers and never more than `Rules.reading` gives away.
- Support on a page or note comes from `Rules.heard` / `Campaign.heard` (never from `sentiment` / `support` directly): exact when Confirmed,
  "~" and inside the heard word when Likely, `sure` only when Confirmed or the rally is already open.
  Not sure reads as heard: "They sound ready", "~65 of 100. Can't be sure.", and "sounds ready, can't be sure" in the note.
  `heard().old`: somebody listened, but it has gone stale. "That's old news. Listen again."; never the same words as a place nobody listened for.
- Empty week: `_end_week(sure)`. Scripts that mean to end one call `_end_week(true)`.
- Returning players: `game.gd knows_yards()` (`user://story.cfg`), the "The first weeks" row in `Screens.new_game`.
- Check: `tools/first_weeks_check.gd` -> `FIRST WEEKS PASS` (in CI; `-- --pics DIR` for pictures).

## How to check anything here
- `tools/test.sh` -> `TESTS PASS` (parse check, tests/run_tests.gd, run -> mission -> run flow).
- `for t in qol_check district_check opening_check card_touch_check sound_check; do godot --headless --path . --script tools/$t.gd; done`
  -> `QOL PASS`, `DISTRICTS PASS`, `OPENING PASS`, `CARD TOUCH PASS`, `SOUND PASS`. `sh tools/test_runner_selftest.sh` -> `RUNNER SELFTEST PASS`.
- Drawn Signal Box autoplay: `xvfb-run -a godot --path . --rendering-driver opengl3 res://scenes/tactical.tscn -- --autoplay --out /tmp/autoplay` (exit 0, ~6 min).
- Web build: `godot --headless --path . --export-release "Web" build/web/index.html` (needs the 4.8 `web_nothreads` templates).
- The APK comes from CI on the PR (no Android SDK in a cloud session; never make a signing key).

## Twelve districts, twelve pages (Dec 22, 2026)
Duff, Dec 22: "Build all twelve", from three mockups (Vig had scored the old planner 4 of 10: every district the same card,
mixed type). The dossier planner, the action picker and the zone cards are gone; everything between them and the rules is new.
- **The week now runs:** the city map (a poster of Port Varga: cream can be worked, red is free, dark red is held by force, slate is
  theirs) -> tap a place -> its own page -> tap a job -> "Who goes?" with everyone's face -> tap a face. Tap the job again to change
  or undo it. The map also lists everyone and what they're on, and holds the jobs that belong nowhere (scavenge, lay low, bolt hole).
  The six Rail Yards weeks open straight on that page, with a switch between the dormitories and the depot.
- **No rule moved.** The pages ask `Campaign.available_actions` / `targets` / `meetable` / `confessable` and hand the same plan entries to
  `_commit`. Rule test `test_every_job_is_on_a_page`: every job the rules allow is on exactly one page.
- **Code:** `scripts/ui/district_page.gd` (the parts every page shares, the sheet, the map), `district_looks.gd` (one function per
  district: its layout, what jobs are printed on, what counts support), `district_palette.gd` (inks), `ink.gd` (cut-paper shapes).
  Words: `Text.JOBS`, and one dry line per job per district in `data/district_words.json` (first drafts, for the writing lane).
- **Type:** Anton for names, buttons and numbers, Open Sans for sentences, nothing else on these pages. Nothing you have to read is
  under 18 px at any TEXT SIZE. The typewriter face is still on the report, dialogue and event screens.
- **Pictures:** 24 posters (held by them / freed by you) plus the map, `assets/ui/districts`, 8.7 MB imported. To make room (the browser pack has to stay under 50 MB for older iPhones) the exports leave out the MakeHuman crowd, the covered car and the cardboard box: only the old street captures load them, never the game. Built in code from
  `tools/districts` (README there), no paid generation. Held by force is the "theirs" picture with their slate printed in our red.
- **Wide phones:** these pages fill the screen (4:3 to about 20:9) by changing the canvas, `DistrictPage.fit_canvas`; every other
  screen is still 1280x720 with bars.
- **Check:** `godot --headless --path . --script tools/district_check.gd` -> `DISTRICTS PASS` (about 70 s, in CI): every job given through its own button by touch, and every page, sheet and map on
  three screen shapes, three text sizes and four states; nothing out of reach, under 60 px, under 18 px or too long for its box; then the
  city by screen touch. `qol_check` (also in CI) plays weeks 1 to 3 through the new pages by touch.
- **To look at them:** `tools/districts/pages.gd` (options in its header).
- **Open:** eight of the wider cast and the volunteers have no portrait, so they show an initial. Recruits still wear the four painted
  faces. Report, dialogue and event screens keep the old paper look.

## Stuck week 1 and the first fight (Dec 22, 2026)
From the hands-on review of main 355fc1f. Both were on the only path a new player has, and no check walked it.
1. **END WEEK 1, 2 and 3 were off the bottom of the screen** on a new game with a cell of three: the lesson note plus
   the street photo made the page taller than the screen, and nothing scrolled. Now everything between the heading and
   END WEEK scrolls (`show_district`), so the button is always on the page. `tools/screen_fit.gd` asks of any screen
   "can a finger get to every button?"; `tools/qol_check.gd` (CI) starts a real new game, taps END WEEK 1 where it is
   drawn, and looks at every Rail Yards week, scenes with choices, the sheets and the fight at all three text sizes;
   `tools/campaign_ui_check.gd` asks it of every campaign screen (`-- --text 1` or `2` for bigger type).
   Vig's review found the check itself could be fooled: it passed any button in a list as long as the list showed, even
   with scrolling switched off. It now asks how far each list's scroll bar really goes and what clips the button, and
   `ScreenFit.cases()` holds nine pages built to fool it (five passed the old check wrongly, one failed it wrongly).
   `qol_check.gd` also plays weeks 1 to 3 and the first fight's brief by screen touch and swipe alone, from the title,
   at all three text sizes; with main's old `game.gd` it stops at END WEEK 1.
2. **The first fight ended most Standard runs in week 2.** Two causes, `tools/first_fight_sim.gd` measures both (300
   new games, the bot works week 1, then You, Mara and Kesh go in):

   | | guards | someone got out | the run ended there |
   |---|---|---|---|
   | story, before | 5.7 | 50.0% | 0% |
   | story, now | 4.1 | 86.0% | 0% |
   | standard, before | 6.3 | 32.7% | 85.3% |
   | standard, now | 4.7 | 69.7% | 0% |
   | brutal, unchanged | 7.5 | 4.8% | 97.6% |

   The balance table fights the Signal Box with its own guards (4 or 5); a real week 2 added one for every regime eye
   on the depot. Now the first fight of a new game (lessons on, not brutal) is the table's fight, and whoever is left
   behind is carried out hurt (`rescue`), You included. From the second fight on, eyes add guards and the dead stay dead.
   No fight rule or mission number moved: the table's Signal Box row is identical before and after (63.7% on seeds 7001).
- **Still open, for Duff:** eyes add guards on top of the table in every other mission too, so later fights in a real
  run are harder than 60 to 70 percent, and brutal's first fight is nearly unwinnable. The campaign bot hides it: it
  leaves You at home and waits for a bigger cell.

## Review round 1: Codex on 68d8ea6, changes requested (Dec 16, 2026)
Three findings, all reproduced by a new test before anything was changed, all fixed in one commit.
1. **A played fight could lose its result.** `Campaign.finish_resolve` walked the week's jobs in queue order and
   returned as soon as the phase changed, so "seize the Square" queued ahead of an operation elsewhere opened the
   Republic and dropped the fight: its dead, its Ledger entries, even your own death. Now the fight's result lands
   first and exactly once, whatever the order (and a fight nobody played is played by the bot there, not skipped).
   Test: `test_a_played_fight_is_never_lost_to_the_order_of_the_jobs` (both orders, casualties, Ledger, You dying).
2. **The Square skipped the occupation rule.** Winning its march freed the district at any Support. Now the scope's
   rule holds there too: Ready (61) once the march's own Support has landed means free; anything less means you
   hold it as an occupier, with the occupation and coup entries and the Republic starting on less
   (`Campaign.final_op_takes`, `apply_mission`). The op picker states the rule on the takeover's card. The careful bot
   styles bring the Square to Ready first. Test: `test_the_square_taken_before_it_is_ready_is_an_occupation` (60 and
   61 after the march, the data's own starting Support, a lost march).
3. **The assigned operative could be left out.** With more than six ready, the first six on the roster deployed.
   `Campaign.squad_for` now seats You (if free), then the assignee, then the rest, in the yards and the city; the
   picker says who leads and that six go at most. Test:
   `test_the_operative_assigned_the_operation_is_always_in_the_squad` (rosters of ten, the fight's actual units, You
   busy, others busy, the Signal Box); the screen check fields the last operative on a roster of eight.
- Checks after the fixes: 119 tests; PLAYTHROUGH PASS at all three levels (docs/noot/BALANCE.md has the new whole-game
  numbers: the careful styles take longer now); CAMPAIGN UI PASS; the other checks PASS. The mission table was not
  re-run: no fight rule or mission number changed.
- Not re-verified: phone, browser, a human player (as before).

## M7. Candidate (Dec 16, 2026)
Every check below was run on the code of the M6 commit; this commit adds only this note. The PR stays a draft: not
merged, not released, not published, no jam entry.

**What plays:** title -> character creator (face, loss, class, level) -> the Two Cuts opening -> six weeks in the
Rail Yards that teach one idea a week -> the city planner over 12 districts in three acts -> one tactical operation a
district (broadcasts, break-ins, two strikes, two marches) -> rallies or seizures -> a coalition of six key people who
can be won by trust, leverage or a lie, who watch the Ledger, and who walk out or sell you -> event cards (seats,
foreign offers and their bills, the regime's moves, one card for each of the eight named volunteers) -> Kell and
Continuity Square -> the Republic: seven articles, up to seven visitors -> one of 11 endings that reads back the
Ledger, the people, the foreign paper and what the city remembers, with your people in faces or in visors -> credits
-> New Game Plus.

**Counts:** 12 districts, 12 tactical missions (8 "work the objective and get out" operations, two of them
broadcasts; 2 strikes; 2 marches), 17 named people (3 core, 6 key recruits, 8 cast) plus 40 volunteer names, 46 event cards with 117
answers, 7 articles with 22 options, 7 visitors, 14 Ledger methods and 12 marks, 11 endings, 472 lines of scene
dialogue in 159 scenes (plus the cards' and endings' text). A bot run on standard is 62 weeks and 13 fights.
**"About 20 hours" is not met.** My estimate for a first run is 5 to 7 hours; the other endings and New Game Plus
add replays, not new districts.

**Checks and where their output is:**
- `tools/test.sh` -> TESTS PASS, 116 tests.
- `tools/playthrough.gd -- 20 mix <level>` -> PLAYTHROUGH PASS at story, standard and brutal (docs/noot/BALANCE.md).
- `tools/mission_table.gd -- 300 all [seeds N]` -> the 60 to 70 table on three sets of fights (docs/noot/BALANCE.md).
- `tools/campaign_ui_check.gd` -> CAMPAIGN UI PASS (every screen, touch sizes, New Game Plus; pictures in
  docs/renders/noot/m1 to m6).
- `qol_check`, `opening_check`, `card_touch_check`, `sound_check`, `mission_flow_check`, `test_runner_selftest.sh` -> PASS.
- Drawn bot fights to the end, exit 0: Signal Box, The Customs Gate (strike), The Square (march), Dead Air.
- `tools/lite_bench.gd` -> normal against lite (docs/noot/BALANCE.md).
- Web export from this commit: pack 46.5 MB. APK: the `apk` artifact of CI's build on the PR's head.

**Left out, thin, or filled from a template (say this to anyone who plays it):**
- (Done Dec 22: the city is a drawn map now.)
- All twelve fights share the Rail Yards street model behind the grid, tinted per district. The maps differ.
- Six districts have no person of their own (Foundry Flats, The Exchange, Northgate, Broadcast Hill, Kell, the
  Square): they are a blurb, a mission and whatever cards land there.
- New people's faces and bodies are recoloured stand-ins of the four painted cast. No new art, models or sound.
- The six seat cards are one template with each ally's own words. Volunteers past the named eight are names only.
- Prisoners (White Flag) only matter to one card, The Exchange.
- Every line of story is a first draft for Duff and the writing lane; the voice guide's outline review was skipped by
  the scope doc's own rule for this build.
- CI runs the tests and builds the APK; it does not run the UI check, the playthrough or the table (the workflow
  files are not this build's to edit). Those were run by hand on this commit.

**Not verified:** nothing has been played on a real phone or by a person. The web build was not opened in a browser
this session. Frame rate on a phone is unknown; normal graphics is heavy (BALANCE.md). The balance is the bot's.

**What a reviewer should look at first:**
1. docs/noot/BALANCE.md, "What the numbers hide": the police jam at the Foundry Picket's gate, the eighth guard at
   Kell, the one-guard cliff on stealth maps. The table passes; these are why I wouldn't trust it blind.
2. The coalition rule (`Campaign._offend`, `shortcut`, `_coalition_strain`, `betray`): is strain legible enough from the
   report line and the planner word, and is 4 the right number?
3. `Campaign.decide_ending` against the new marks and visitors: The Doors and the three foreign visitors move
   stability and Corruption after the thresholds were set in M1.
4. `data/events.json`: 46 cards of free-form effects. The tests check every effect key and that every dirty answer
   leaves a mark; they don't check that every card's numbers are sensible.
5. The fight's top bar grew from 56 to 64 px (`TOP_H`) and the reflection probe is drawn once (`render_test.gd`):
   both touch every fight's picture.
6. The writing, as writing.

## M6. Replay, difficulty and phones (Dec 16, 2026)
- **Three levels, tuned per mission.** One guard more or less was far too coarse a step (brutal was 5 percent at the
  Garden Party and 0 at the Motor Pool). Each mission now carries its own numbers for story and brutal
  (data/missions.json `levels`, read by `Campaign.level`; standard stays on the mission itself). The city side of a
  level is unchanged (`Campaign.DIFF`: eyes, escalation, what you start with, bolt holes, whether You can die).
- **The table: docs/noot/BALANCE.md.** 36 rows (12 missions x 3 levels), 300 fights a row, on three sets of fights.
  On the set the numbers were tuned on: 35 of 36 in band, all 12 standard rows inside 60 to 70. Second set: 35 of
  36, all standard rows inside. Unseen set: 30 of 36, two standard rows at 70.3 and 70.7. All 900 fights a row: 36
  of 36. The document also says what the numbers hide: police jam at the Foundry Picket's gate (more of them is
  easier), the eighth guard at Kell helps you, several stealth maps fall off a cliff at one guard.
- **Whole game by bot, 20 seeds a level:** story 20 reach the constitution, standard 19, brutal 7 (6 captured, 7 run
  out of time). The bot now lies low at Heat 4 once its spare flat is gone (two standard runs were being captured in
  week 5 of the yards by walking into it).
- **New Game Plus** (was a first cut): a finished run leaves a stash, better ears and **the mirror**: the planner and
  the weekly report show what you are becoming in a word (`Campaign.hands`: clean / marked / compromised / theirs),
  which a first run hides until the ending. The creator says how last time ended, what the Ledger read and who you
  lost (`Screens.last_time`). More runs and endings add an old hand and a spare flat. The title gets ENDINGS: the ones
  you have seen by name and picture, the rest dark (`Screens.endings_seen`). Lessons are skipped on a second run.
- **Touch pass.** `tools/campaign_ui_check.gd` now measures every button on every screen it walks, the fight's HUD
  included: at least 60 px at 1280x720 (about 7 mm on a 6-inch phone held sideways) and no type under 18 px. It
  found two: Goal and Pause in the fight were 56 px tall (the top bar is 64 now). It also found the planner's
  resource strip running off the right edge with two-digit numbers; the strip dropped its "PORT VARGA" file line.
- **Lite mode numbers** (`tools/lite_bench.gd`, in BALANCE.md): heaviest fight, Dead Air, 14 units. Normal 670 ms a
  frame, 4023 draw calls, 3.93 million triangles; lite 153 ms, 1014 draw calls, 0.22 million. Software renderer: the
  milliseconds only compare the two modes. Normal was 1150 ms before one fix that doesn't change the picture (the
  reflection probe is drawn once, not every frame). Tried and taken back out: two-pass lamp shadows (the web renderer
  doesn't support them, and the phone's renderer can't be drawn in a cloud session to check the look).
- **Web build:** exported from this commit, pack 46.5 MB (CI fails at 50). **Not opened in a browser this session**
  (no browser could be installed on the build machine), so upright and sideways play rests on the unchanged
  `web/portrait_rotate.js`, its rule test and the checks made in M0.
- Checks: 116 tests (2 new: New Game Plus carries the last run and reaches an ending in every style; three levels
  change the fights and the city). CAMPAIGN UI PASS with the touch scan, the strip check, New Game Plus and the
  endings gallery. Drawn bot fights from start to finish: Signal Box, a strike, a march, a broadcast (exit 0).
  Pictures: docs/renders/noot/m6/.
- Not verified: nobody has played any of this on a real phone; frame rates on a phone; the web build in a browser.

## M5. Act 3, The Republic, and the endings (Dec 16, 2026)
- **Scenes** (`dialogue/act3.dlg`, drafts): `the_last_two` (after the Act 3 card), `kell_open` and `square_falls`
  (queued by the rules when Kell and the Square change hands, `Campaign._scene` / `take_scenes`; game.gd plays them
  after the week's stills), `republic_table` (the first session, before Article 1). Lines change with who is still
  with you, your loss, the Minister's deal, the balcony, visors.
- **Every answer in the Republic says what came of it**: each article option has an `after` line; an article that
  keeps or breaks a promise is answered by that recruit (`kept_line` / `broken_line`); when the coalition's footing
  shifts it is named in a word (`Campaign.stability_band`), never a number. Shown in a "What came of it" sheet.
- **Visitors between articles** can have `needs` and `effects` now. New: each foreign power comes to collect if you
  hold its paper (The Attaché's Pen, The Colonel Stays for Dinner, Three Chairs: honour it, open it up, or tear it
  up), and **The Doors**: your head of security asks to put the ministry's guards in visors.
- **The helmet rule turned on you** (`Campaign.visors`): on an ending marked `visors` (The New Continuity,
  Occupiers' Peace), or once you chose visors at The Doors, the ending draws your people as faceless tiles with no
  names ("N of them. You can't tell which is which."); otherwise their faces and names (`Screens.standing_row`).
- **The ending reads the run back** under its own words: THE LEDGER READS, THE PEOPLE (one line per key recruit by
  fate), WHAT YOU SIGNED (one per foreign power), THE CITY REMEMBERS (marks).
- Corruption stays hidden: fed by each Ledger method once and by every power kept in the articles; a test checks
  every hoard option raises it, every give option lowers it, and the word never reaches a report.
- Checks: 114 tests (6 new: what came of it; foreign powers collecting; Corruption's sources; visors; Act 3 scenes
  and when they play; every ending has art, words and a read-back). `tools/campaign_ui_check.gd` walks the Act 3
  card -> the_last_two -> Kell -> the Square -> the first session -> an article and its result -> every one of the
  11 ending screens (faces or visors checked on each) -> an ending reading people, paper and marks back. Pictures:
  docs/renders/noot/m5/. 20-seed playthrough PASS.
- Not done here: balance (the 60 to 70 table at three levels, early captures, runs that stall at ten districts),
  New Game Plus beyond its first cut, lite mode numbers, touch targets: all M6.

## M4. Act 2, The Coalition: districts 5 to 10 (Dec 16, 2026)
- **The coalition watches what you do.** Every key recruit has Ledger methods they won't stand for (cast.json
  `breaks_with`). Use one and each ally who objects gains strain (`Campaign.strain_of`, 0 solid .. `STRAIN_WALKS` 4
  gone): +2 when it first goes in the Ledger, +1 every time after (`Campaign.shortcut`), +1 for a refused seat. The
  report always says who heard and about what; the planner shows "uneasy" / "one more and they walk" beside them.
  **See someone** now also offers a sit-down with an uneasy ally (`<id>_sitdown` scene, strain -2).
- **Allies can betray you.** At 4 strain an ally walks out (`<id>_walked` scene; their district cools, their seat
  promise is void). One you hold leverage over doesn't walk: they sell the safehouse (their `_betrayal` scene). The
  older ways still stand (a lie found out after 4 weeks; leverage plus Heat 7).
- **You can betray them.** Event answers tagged `betray` give an ally up (`Campaign.betray`: gone, "sold", the Ledger
  files it under THE KNIFE, and everyone else at the table who minds knives notices): the Prosecutor's Offer (Reyk
  for a quiet month in Northgate), Whose Signature (Pryce-Hall's name on the dormitory order), the Minister's Car.
- **The ending reads all of it back** (`Campaign.ending_reads` = Ledger lines + one line per key recruit by what
  became of them, `Campaign.fate`: kept / broken / ally / walked / sold / betrayed / found_out / fell + one line per
  foreign power you signed with: held / reneged / paid + marks). Shown on the ending screen in M5.
- **Scenes** (`dialogue/act2.dlg`, drafts for the writing lane): Mother Corvina Dahl and Edmund Pryce-Hall with all
  three paths and every after-scene; the coalition's first meeting (after the Act 2 card; each ally at the table
  speaks); sit-down and walk-out scenes for all six key recruits.
- **Event deck: 46 cards (29 new)**, data only. Needs and effects grew (docs/DATA_FORMATS.md): cards can wait on a
  path, a promise, strings, a named member of the cast, an earlier answer (`chose`), a district's status. Kinds:
  `coalition` (the factions argue: Two Signatures and its Thursday, The Market Rate, Her Feed, The Minutes, Whose
  Signature, Recipes, The Balcony), `debt` (each foreign power sends the bill: pay, refuse, or tear it up), `regime`
  (The Kettle, Loyalty Week, The Water Bill, The Reward, The Other March, The Exchange, The Register, The
  Prosecutor's Offer, The Minister's Car), `cast` (one card for each of the eight named volunteers). Seats and
  follow-ups are dealt first; everything else by the run's dice, one card every other week at most.
- Bot: answers the new kinds by style (hard betrays, client pays the bills, clean sits down with anyone at 2 strain).
- Checks: 108 tests (8 new: Act 2 recruits reach all three paths; strain, sit-down, walk-out and sell-out; betrayal;
  an epilogue for every fate of every key recruit and each fate reachable by the rules; every foreign deal read
  back; every dirty / betray / renege answer in the deck leaves a line the ending reads; card conditions; Act 2 by
  bot on 8 seeds). `tools/campaign_ui_check.gd` now walks the Act 2 card -> the coalition scene -> a betrayal card
  -> a sit-down (screens in docs/renders/noot/m4/). 20-seed playthrough PASS (13 of 20 draft the constitution).
- How the content was written: a patch script kept outside the repo; `data/*.json` is the truth, edit it directly.
- Not done here: Act 3's own scenes and the ending screen's read-back (M5); the 60 to 70 table and the two
  early "captured in week 5" bot runs on standard (M6 balance).

## M3. Act 1, The Cell: districts 1 to 4 (Dec 16, 2026). First point where the two builds can be compared.
- **Poster look** (`scripts/ui/poster.gd`, Anton typeface, OFL): the title is a poster (sunburst, the woodcut
  print, block capitals, block buttons); every `_ink_button`, stamp and headline takes the poster ink and type; the
  planning desk keeps its paper layout (Duff's default for call 5); the fight HUD is black with a red rule and
  cream blocks; act cards, stills and endings are full-bleed art under a band.
- **Character creator** (`Screens.new_game`): your face (Duff is the default; three recoloured stand-ins), what you
  lost (five losses from the design doc: a small gift, a warmer home district, a line in some scenes), what you're
  good at (five classes), how hard they play. Every row has a default, so BEGIN works on the first tap.
- **The Rail Yards teach as you play**: `Campaign.TEACH` unlocks actions over weeks 1 to 3 and `Campaign.lesson`
  pins one short note over the assignments each week (`Text.LESSONS`); the city and each later act get one note.
  In fights: the brief card explains patrols, facing and whichever guard kinds are on that map.
- **Key recruits with scenes**: Brisa Okonjo (Saltmarket), Juno Castellan (Lantern Row) and Tomas Reyk (Harbor
  Gate) each have meet, talk (the menu sets trust / leverage / lie), three joined scenes, found out, betrayal and
  two confession scenes in `dialogue/act1.dlg` (drafts for the writing lane). `Story.city_pre_scenes` and
  `Story.city_post_beats` play them around the week, exactly as Teodor's play in the yards.
- **The wider cast**: Ilse, Dov, Renata, Sami, Oren, Lida, Pell, Yusra join through Recruit, each with a class and
  a story line on the report.
- **Ledger stamps on the weekly report** (`Screens.ledger_row`); Corruption stays hidden until the ending.
- **Story stills in game** (`Text.STILLS`, `Screens.play_stills`): the dock at night when you first meet Teodor, the
  strike, the broadcast, the wrong-door raid, the first look at the wider city, Kell opening.
- Checks: 100 tests (5 new: recruit scenes reach every path, lessons, a first-timer bot clears district 1 using
  only what it was taught, the creator, stills). `tools/campaign_ui_check.gd` now walks creator -> lesson -> a
  recruit's scene -> still -> report and saves 24 screens (docs/renders/noot/m3/, 1280x720). 20-seed playthrough
  PASS (13 of 20 draft the constitution).
- Not done here, and where it goes: Corvina's and Pryce-Hall's scenes (M4), the city as a drawn map rather than a
  list (not built; the list is the planner), portraits and models for new people are recoloured stand-ins.
- `tools/web_first_move.js` taps FIGHT NOW by pixel: updated to the poster title's position (160, 584).

## M2. Fights at full depth (Dec 15-16, 2026)
All of it is switched on by `Battle.deep`, which every real mission sets; bare test yards and the old skirmish keep
the M4 rules, so the older rule tests still mean what they meant.

- **Squad of six with classes** (`Unit.cls`, data/cast.json "classes"): talker (anyone but You needs the class to
  persuade; +15, one tile further), medic (stabilizes from 2 tiles, gets one person back up per mission), scout
  (sneaks 6 tiles, spotted from 1), shooter (+15 to hit), steward (3 HP, takes anyone down by hand from anywhere).
- **Regime kinds** (`Unit.kind`, per mission in data "kinds"): shield (-30 from the front, only taken by hand from
  behind or by a steward), marksman (+15, sees 2 further), officer (never breaks, steadies men within 4), rookie
  (nerve 2, always wavering). Counters: scout/steward > shield, shooter or smoke > marksman, shooter > officer,
  talker > rookie.
- **Facing** (`Unit.facing`): set by moving and firing. A patrol doesn't see behind his back unless you are next to
  him; a shot into someone's back is +15. The ring shows a wedge where a unit looks; tags show an arrow.
- **Height**: climbing onto high ground costs 2 steps; shooting up at it is -10; you see 2 further from it.
- **No hidden math**: `Battle.shot_parts` lists every modifier; the Shoot button prints them ("from behind +15").
- **Nonviolent missions** (`Battle.kind`): `hold` = the strike (man `hold_need` of the picket places at the end of
  your turn, `work_turns` turns running), `escort` = the march (it walks one stretch a turn while the road ahead
  is clear and one of yours is within 3; unanswered police pushing in break it). Police use batons (a hit takes a
  heart; at 0 you are dragged off: `cuffed`, counted as hurt, never dead). A takedown there costs the whole turn.
  One shot from your side (`shots_fired`, the Ledger's "first shot") and the rifles come out. A broken march
  arrests everyone of yours still on the street. Waves of police arrive every turn (`wave_n`, `wave_until`).
  Missions: The Customs Gate and The Foundry Picket (strikes), The Lantern Row March and The Square (marches),
  the Signal Box and Dead Air (broadcasts), six more "work the objective" operations.
- **The comic look** (history: the painted look replaced it, Duff, Dec 22, 2026, `docs/painted-look.md`. Fights whose yard
  isn't painted yet still run on it): `scripts/cel.gd` (toon-banded light on every surface, ink hulls on characters and props),
  `cel_steps` in the grade shader, flat road, brighter even light, the district's tint from data/city.json.
  Lite mode (GRAPHICS LOW) drops the ink hulls. A guard who comes over is respawned with a face (helmet off).
- **Bot**: `scripts/tactics/mission_bot.gd` plays all three kinds. `tools/mission_table.gd` balances stealth
  missions on guards + `extra_pct` and nonviolent ones on police waves (`tune` prints proposals).
- Checks: 95 tests (12 new: facing, rear shots, height, each class, each regime kind, helmet off, strike line,
  batons and first shot, march walking, march breaking, the bot on every kind). Drawn autoplay of each type:
  `xvfb-run -a godot --path . --rendering-driver opengl3 res://scenes/tactical.tscn -- --autoplay --mission <id> --out DIR`
  (frames + logs in docs/renders/noot/m2/). Old Signal Box autoplay still exits 0.
- First 150-run table (standard): 9 of 12 missions inside 60 to 70; foundry_gate, garden_party and motor_pool
  were adjusted after it and get their final numbers in M6 with the three difficulty levels.
- Honest notes: "someone gets off the map" at a strike or a march equals "the objective was met" almost exactly
  (nobody dies there; a lost march books everyone), so those rows read as the win rate. All twelve missions share
  the Rail Yards street model behind the grid, tinted per district: the maps differ, the scenery mostly doesn't.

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

## Bodies in a fight (Dec 30, 2026)
- `scripts/tactics/moves.gd` decides what is seen; `battle.gd` decides what happens, first and at once. `tactical.gd` calls the rule, then
  `moves` shows it: `hold()` keeps everybody drawn as they were, `aim` / `cue` / `after` play it, `struck` / `let_go` show the result.
- Never read `moves` from a rule, a save or the bot. Drawing code asks `moves.up/hp/ours(u)`, not `u.alive()`, or it gives the ending away.
- A new action: call the rule, `moves.cue(u, "clip")`, and put its effects in `moves.after(...)` (or `_then`, which also holds the buttons).
- A new clip: a row in `tools/clips/retarget_ual.gd` and its name in `MESHY_CLIPS` (`render_test.gd`); credit it in `assets/characters/meshy/SOURCES.md`.
- Check: `tools/moves_check.gd` -> `MOVES PASS` (in CI). Film: `tools/anim_film.gd` (its header says how; `close=9 at=you` for a close-up).
