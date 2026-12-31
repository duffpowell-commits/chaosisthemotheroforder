# Chaos log

Design decisions and idea intake, newest first. Build progress lives in `tasks/todo.md`
and the CLAUDE.md handoff; this is the why behind them.


## 2026-12-31: the first weeks say why
Duff: "the first few weeks need a better tutorial and guidance on why things are necessary and etc, keep it story driven". Played as a new
player, nobody said who you are, what you want, why six weeks, or whose film it is. Now:
- **Mara and Kesh open each of the first weeks** with a short scene (`dialogue/first_weeks.dlg`, lines picked by Duff the same day: "Use these
  lines"), and one of them leaves a note on the page. One idea a week: feed people (1), the film (2), being looked for (3), what winning takes,
  with your own numbers (4), then two lines while the cameras go up (5, 6), and one scene for the first week in the city. The first shortcut,
  heat 5 and the last of the flour each get a word once.
- **What you did comes back**: the number of people Kesh counts goes up if somebody was fed and down if nobody was.
- **No rule changed.** A scene sets nothing (a test reads every one), so skipping them rolls the same dice.
- **END THE WEEK with nobody on a job asks first.** It sits where CONTINUE was a second before, and one tap too many spent a week in silence.
- **Returning players**: once this phone has been taught as far as week 3, New Game starts on "I know the yards" and offers "Walk me through it".
  New Game Plus still skips it all. A save from before this opens on its week, with a note and no scene.
- The report says what a job really did ("+10 support", less near 100).
- **How a place feels, when somebody only listened** (review of #65): the word is the rules' own Likely reading, still off by one one time in five
  (slice-spec 6). The number is about that ("~40 of 100") and stays inside the word, so a misheard word has a misheard number; it used to
  be the true one, rounded, which gave the mistake away. Nothing says "ready" unless it's Confirmed or the rally can already be called, and then
  the page and the note both do. Until then it reads as heard: "They sound ready", "~65 of 100. Can't be sure."
  It used to say "Listen again", but what was heard is never surer than Likely by the time you plan, so that sent people round in circles.
- **Old news isn't no news** (Vig, playing #65): listen in week 2, give nobody a job in week 3, and week 4 said nobody had ever listened. Now
  it says "That's old news. Listen again." and the note "old news, listen again"; still no number. Where nobody ever has, it says so.
- **One extra scene a week** (`flags.extra_week`): the first shortcut, heat 5 and the flour used to be able to play one after another.
- **A new visit to New Game forgets the last "Walk me through it"**, and New Game Plus is never taught, whatever it's asked for.

## 2026-12-30: everything done in a fight can be seen being done
Duff: "Do a combat animation review ... fix as needed, add them where needed". Every move was filmed from the game's own camera
(`tools/anim_film.gd`). What was wrong, and what it is now:
- **The police turn told its end first.** The rules settle the whole turn at once, and the screen showed the result: yours were down and
  "bleeding" before anybody had walked or fired. Now each policeman gets there, aims and fires in the order it happened, and people fall when hit.
- **Most actions had no motion**: subduing, persuading, throwing smoke or a flashbang, working the box, the lights, the fake call, first aid,
  getting back up, overwatch, the baton, being stunned, diving for cover, leaving. All of them have one.
- **Shots went off the moment you tapped**, side-on, with the flash floating beside the body. The gun comes up, points where its owner looks,
  and the flash, the smoke and a short streak come from the barrel. After three shots they reload (only to look at: nobody runs out).
- **Weapons**: pistols for yours, carbines for the police, a long rifle for the marksman, batons while a strike is still batons.
- **Surrender and hiding** both used the crouch-walk, frozen. Surrender is on the knees with hands up; near a low crate people keep their heads down.
- **Feet slid**: the sneak covered 0.4 m of ground for every 2.9 travelled, the wounded walk 0.4 for 4.8. Clips now play at the speed of the body.
- **Standing** had people bending and reaching about in a gunfight. They stand still now, not all breathing in step, and turn instead of snapping round.
**No rule changed**: `battle.gd` is untouched. `scripts/tactics/moves.gd` decides only what is seen, and `tools/moves_check.gd` plays three fights
through the screen and on the bare rules side by side: the same after every order, to the last dice roll. The regime's turn takes a little longer
to watch (each shot is aimed first, patrols walk their round instead of hurrying). Clips: `assets/characters/meshy/SOURCES.md`.

## 2026-12-30: everybody gets their own face and body, and the story pictures are painted
Eight portraits (GPT's, style locked by Duff Dec 27), eight fight faces, thirteen bodies, 18 story pictures and endings, the street behind the
menus and the raided room in the opening. With it: GPT's fixes so a saved game never replays or loses a talk, and recruiting says what it does.
How it's made: docs/painted-look.md.

## 2026-12-30: all twelve fights are painted
- **The last nine are in.** The Customs Gate and the Foundry Picket were painted on Dec 24. GPT painted all nine privately on Dec 25; its
  seven others are the ones here (Sanctuary, the Garden Party, the Ledger Room, the Motor Pool, Dead Air, Kell Gate, the Square), given
  their own lamps, floors and props. Its faster drawing of rings, torch beams, hands and name tags came with them.
- **The Ledger Room and Dead Air are indoors**: a reading hall and a TV studio, no rain. They looked like yards before.
- **The Square has its crowd.** The march is painted people under a banner, as on Lantern Row, and the city stands along both sides.
- **Hands don't remake their buffer** when reinforcements walk in: the likely cause of the black shapes Vig saw for one frame.

## 2026-12-24: a pinch is not an order
- **The map acts when one finger taps, not when any finger lands** (Vig: a pinch walked You across the yard, and a step can't be taken
  back). A pinch, two fingers together, a swipe, a long rest and a touch the phone takes back move nobody. A thumb resting on the glass
  still doesn't stop the other hand. Fingers on the buttons count too. Anything that changes the table while a finger is down (a walk, a
  card opening or closing, another person or tool picked) makes that finger's tap void, and a tap goes to the tile it landed on even
  if the view glides (Codex).
- **Putting a guard's reach away no longer walks somebody too.** Every touch also arrives as a click; the first put the reach away, the
  second was read as an order.

## 2026-12-24: two more painted fights, and room for the rest
- **The Permit Office and the Lantern Row March are painted** the way the Signal Box is: `tools/painted/places.py` builds each on its own
  map, `PaintedYard.PLACES` says which lamps and stones it has. Saltmarket: striped stalls, a fish van, a tin-roofed hall, the office
  with its lit records window. Lantern Row: student houses, paper lanterns, planted trees either side of the road, the union's columns.
- **The march is people now**, not pins: a knot of painted students behind a NAMES banner, carrying lanterns up the road. The crowd hid
  that banner from where you look (Vig), so the people at the back hold the word up too, leaning toward you.
- **Room:** the pole kit and the road barrier are slim copies (`tools/slim_models.gd`), 7.8 MB down to about half of one. The old
  street looks the same.
- **The fox no longer hangs in the air** outside the Signal Box: a player's first fight could spray it where no wall stood.
- **The fight keeps clear of the camera hole too:** the goal, the faces, the news, pause, END TURN, the action tiles, a guard's card and
  the names over people move in past it, the same on both sides, and again when the phone is turned round. The view steps back with them,
  so nobody who stood clear ends up under a button (Codex: about one squad layout in three did).
- **The opening's state TV fills a long phone** (Vig: black sides on 931e99b). The picture grows to reach every side, unstretched, and the
  raid sits in the set's own screen on every shape. The phone video after it stays narrow: it's a phone.
- **A riot shield is painted** on a painted street; engine light turned it to chalk.
- The baked light uses our own small ray tracer now (`tools/painted/rays.c`), so building a yard needs only numpy, pillow and gcc.

## 2026-12-24: shields face front
- **Riot shields and marksmen's rifles were on their backs.** The rules always counted a shield as in front of him; the picture had it behind.
  They now sit where he looks.

## 2026-12-24: the app has its own icon
- **Duff: "make the sun redder", then "Clearly red".** The cracked sun over the smoke from PR #40, with the sun recoloured to the
  movement's red. Cracks, smoke and ground are the pictures from that PR, pixel for pixel. Android only: plain, layered and
  one-colour versions in `assets/launcher/`.

## 2026-12-23: the other screens on long phones
- **No black bars on any screen.** The painted fight's change (stretch aspect "expand") already filled every screen; now it's checked:
  title, who are you, report, talk, act card, event, still, constitution, both endings and credits, on 16:9, a long phone and a tablet.
- **Clear of the camera hole.** Those screens put words 20 to 58 px from the side, under the hole on a phone held sideways. Words and
  buttons now start past it, on both sides (`DistrictPage.edge`). Pictures still run to the glass.
- **The whole hole** (Codex, Dec 24): the first version stopped at 90 units, and a 50 px hole on an 844 px phone is 92. Pages now keep clear of all
  of it, each side by its own depth on the district pages, and measure again when the window changes (`DistrictPage.holes`, `game.keep_clear`). Turning the phone round keeps its size and says nothing, so the page
  looks for the hole itself, a couple of times a second.
- **The title fits.** With LARGE text on a 16:9 screen the version line fell off the bottom; the name now shrinks to make room, and if a saved
  fight, seen endings and a save note are all there on HUGE text, the line under the name goes too. Fitted again when the phone changes shape.
- **Credits:** the TITLE button's word was cream on cream, and the last line began with a stray colon. Both fixed.
- **Check:** `_every_screen_fills` in `tools/qol_check.gd` (`-- wide` runs only that, in seconds).

## 2026-12-23: two fixes from Vig's play of the painted fight
- **The fox's tip covered the defeat heading.** Tips go when the result comes up now, and no new one starts over it.
- **Radio's Confirm ran its last line onto the button's edge** at 720x360. The button is tall enough for its words now.

## 2026-12-23: a dropped save no longer trips the browser's copy
- **Vig found it in Wildmade, and Chaos had it too.** A browser copies the saves to its own storage a moment after each write.
  If a save is removed in that moment, the copy fails and the old file stays until the next copy. In Chaos: pause a fight and
  tap "Quit and replan the week" at once, or give a job and take it back quickly.
- **What it cost:** Godot copies again after a removal, so it put itself right. Only a tab closed before that second copy
  brought back the fight you had left. No run save was lost in any test.
- **Built:** in a browser a dropped save is emptied, and an empty file counts as no save (`scripts/saved_file.gd`). Phones still
  remove the file. In a browser an older build's save stays where it is until a new run takes its place.
- **Codex's rounds made failed saves safe too.** Every save is written beside the old one, read back, and only then takes its
  place. A run, its plan and its fight stay together: if the week's result or a new run can't be saved, all three old files stay
  and Continue still works. The page, the pause menu and the title say so, and you stay where you are to try again.
- **A plan says whose it is.** If a new game went in but the old plan couldn't be cleared, week 1 of the new run took up the old
  run's jobs. A plan now carries its run, and Continue uses only its own. A plan saved by an older build isn't used, once.
- **One answer per job.** Giving a job wrote the plan twice when the run itself still had to go in, so a job could be kept after the
  page said it wasn't. The run and the plan are each written once now.
- **Checks:** `_saves_that_fail` in `tools/qol_check.gd`; `tools/web_save_check.js` fails on build 126 and passes now.

## 2026-11-30: iPhone web, the brief's Go (build 62)
- **Report:** iPhone 11 Safari, landscape, build 62. The game loads; tapping Go on the Signal Box brief doesn't close it.
- **Emulated (Playwright WebKit + Chromium, iPhone 11 landscape 800x364, touch):** one tap on Go closes the brief in both;
  so do portrait -> landscape, turning while the brief is up, and blur/focus. **Not reproduced.** Found instead: a fast
  triple tap closes the brief, then the extra taps walk You off (both engines). Renders `docs/renders/web/touch/`.
- **Built (PR #41, interface only):** cards act on the touch release, not only Godot's emulated click; once per card;
  a one-button card closes on a tap on its text (Go is ~88x28 pt there); map taps are ignored for 450 ms / 3 frames
  after a card closes. Check `tools/card_touch_check.gd` (CI); browser script `tools/web_card_check.js`.
- **Open:** acceptance on Duff's real iPhone. If Go still sticks there, suspects are WebGL context loss (frozen
  last frame) or Safari cancelling the touch; neither shows in emulation.

## 2026-11-26: the fox on the wall (studio mascot cameo)
- **Duff:** "For chaos, we'll make the mascot graffiti on the wall." First Forge take (red ring for a third eye) he sent
  back; he kept the redo with a real red third eye (dark mask, no earrings; earrings too small to read in-game anyway).
- **Built:** the fox is sprayed on a container in 35% of Signal Box fights, always in a player's first. Walking up to it
  logs a line and a one-time tip ("Somebody in this yard is on your side"). Flavour only, so the 60-70% target is untouched.
- **Why not the bin-noise idea:** Duff picked graffiti; a gameplay nudge can be added later if he wants one.

## 2026-11-26: the 8.5 pass (first-timer review 5.5, veteran 6.0)
- **Duff's rule:** before more rounds get built, plan to an 8.5 first-time-player review, OK it once, build it in one
  pass. He tapped "Build all 7", then said to skip the mock reviews and just build the fixes.
- **Built:** mission brief + Goal button + UPLOAD HERE / EXIT markers; fair stealth (`FIRST_CONTACT`: a guard on
  patrol when the regime turn began holds fire that turn, and the log says who he saw, how far and why;
  `_can_target`: no shots at a sneaking unit a guard can't see, alerted guards within `SEARCH_SIGHT` 4); the enemy turn
  plays one guard at a time with a "Regime turn" card; ♥♡ hearts; cover bars on the move range; one-time tips;
  Persuade shown out of range; Support meter on zone cards; Listen shows regime eyes the week after; dossier-style
  zone picker; Leave asks before abandoning the downed; bug sweep.
- **Balance:** first contact for every fresh guard pushed quiet 3 v 4 nobody-out 34% -> 17% (too easy). Guards that
  come running to a shout don't get the grace (only the spotter does): back to 34% (survival 66%, in target).

## 2026-11-26: White Flag step 1 built
- **Proposal** (prototype, 300 sims a case): nerve 3, drains from hits, partners down, flashbangs, the broadcast.
  With lights out draining too, quiet 3 v 4 survival went 66% -> 87% (lights out darkens the half of the yard nearly
  every guard stands in, so it drained them all at once). Without it survival stayed 66%.
- **Duff's call:** "Build it (lights don't drain)".
- **Result:** quiet 3 v 4 nobody out 34% (unchanged, in the 60-70% target), loud 5 v 4 airs 62% (was 60%).
  The sim bots don't play for nerve, so they break ~0.3 guards a fight; a player stacking flash + hit sees more.

## 2026-11-26: White Flag, Duff's four answers
- Standards list (items 1-7) finished: PR #14 merged, so White Flag's turn came up.
- **Prisoners:** a holding slot in the weekly plan that eats cash (later step).
- **Surrender:** its own stat; the 60-70% survival target stays "someone got out".
- **Execution:** no surrenders for 3 weeks, not the whole run (dirty options must stay tempting).
- **First build:** nerve + break (run/surrender) in the Signal Box only, prisoners as one report row.
  Duff OKs the proposal before any code (step by step).

## 2026-11-25: White Flag folded into Chaos (notes only)
- **Where it came from:** Duff asked for a scan of social media for game requests to start
  another game. Requests found on r/gamingsuggestions (Nov 2026): "Fps where enemies genuinely
  surrender", "Suggest me a game with a strong moral dilemma that is player resolved", a
  Fallout 4-style settlement builder "but good", and "Games where you run a shop and mostly stand around".
  These are single posts. They're signals, not market data.
- **Killed:** a wasteland pawn shop/settlement game. That lane is crowded on Steam (Doomsday
  Dealer, Outpost Simulator, Wasteland Shop Simulator and an Early Access last-shop-in-town game).
- **Pitched:** White Flag, a tactics game where nobody fights to the death. Nerve breaks, guards
  surrender, and every prisoner is a moral choice.
- **Duff's call:** don't start a sixth game repo. Fold it into Chaos, because it already says "enemies
  can surrender or defect" and pillar 1 is "Defections win revolutions". Then: "Let's just
  make notes." Nothing gets built now; it goes after the 7-item standards list.
- **Written:** `docs/white-flag-notes.md` (nerve/break rules, five prisoner choices as Ledger
  stamps, open questions, code touch points), a pointer in `docs/design.md`, a parked line in `QUEUE.md`.
- **Open for Duff:** the four questions at the bottom of the notes.
