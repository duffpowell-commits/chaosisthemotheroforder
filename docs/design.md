# Chaos Is the Mother of Order — Design Doc

> Living document. Every locked decision lives here. Open questions at the bottom.

## Pitch

A grounded, grim strategy-RPG about organizing a revolution against a corrupt
modern police state — and then trying to govern without becoming the thing you
overthrew. The theme in one line: **the tools that win a revolution (secrecy,
central command, propaganda) are the same tools that build the next tyranny.**

## Locked decisions

| Area | Decision |
|---|---|
| Engine | Godot 4 |
| Setting | Fictional, present-day country. Current tech: phones, drones, social media, facial recognition |
| Tone | Grounded and grim. Death is permanent; compromises are moral, not cosmetic |
| Cast | Humans (anthropomorphic animals rejected: undercuts grim tone, costs more art, doesn't reduce "manual" risk) |
| Length | ~20 hours per run, built for replay via branching |
| Combat | Turn-based grid tactics: FFT (height, facing, jobs) × XCOM (cover, hit %, permadeath) |
| Squad | 6 per mission. Large recruitable cast (Suikoden-style) |
| Intel | Fuzzy information with certainty levels (rumor / likely / confirmed) |
| Endings | Multiple, graded by success/failure and choices |
| License | All rights reserved |

## What "fun" means here

The pull of building a better world, shadowed by how bad it could go.
Every major choice should show a glimpse of both outcomes. The vertical
slice passes if two runs of the first district, played differently, both
feel tense and end up visibly different.

## Design pillars

1. **Defections win revolutions.** Turning police, soldiers, and officials beats killing them. Main win path.
2. **Violence is available, tempting, and costly.** Every armed act feeds regime propaganda, scares off moderates, and costs Legitimacy.
3. **Nonviolence is dangerous, not passive.** Protests, extractions, and broadcast hijacks are tense set pieces with real risk.
4. **The regime is relentless.** Escalating crackdowns, ticking clocks, informants. No turtling.
5. **Winning is not the end.** Act 3 asks whether you rebuilt the wheel.

## Accuracy guardrail

Organizing, legitimacy, propaganda, logistics, and consequences are simulated
in depth. Weapons, sabotage, and evasion techniques stay abstract (a "Sabotage"
action, not a procedure). The game shows *why* and *at what cost*, never *how*.

## The world

- **Country:** a former democracy that slid into authoritarianism through
  "temporary" emergency powers, captured courts, and a security state that
  outgrew its leash.
- **Main map:** one capital city, ~12 districts. The countryside is supply lines
  (food, smuggling routes).
- **Outside world:** other cities act as foreign powers, each with its own
  agenda: aid with strings, sanctions on the regime, arms deals, quiet support
  for whichever side looks like winning. A diaspora sends cash and amplifies
  your media. **Late game: the revolution can spread** to other cities, which
  can become allies, rivals, or a new front.

## The protagonist (you)

- Fully customizable appearance, detailed enough to build yourself.
- Customizable backstory, **defined by loss** the player relates to: a denied
  healthcare claim that killed someone you loved, a loan default that took the
  house, a market crash that erased your savings, a family member disappeared
  by police, a job lost to a crony contract.
- Backstory affects which allies trust you at the start and opens unique dialogue.
- **Default protagonist preset = Duff** (the creator). The character creator
  must be deep enough to build him; everyone else builds themselves. Reference:
  - Fair skin with freckling, blue-gray eyes, reddish-blond stubble/short beard
  - Light-brown/strawberry-blond hair: long swept top, shaved undercut sides
  - Stretched lobes with picture plugs (owl), multiple spiked helix rings (gold and black)
  - Heavy tattoos: wolf with blue rose on the neck, skull with pink crystals
    on the chest, a geometric/mandala blackwork full sleeve on the left arm,
    illustrative pieces on the right arm, script across the stomach
  - Average build; dark jeans and black band tees as a default outfit
  - Reference photos are kept **out of the repo** (privacy)
- Creator requirements that fall out of this: undercut/swept hairstyles,
  stretched-ear and piercing slots, tattoo layers per body region (neck,
  chest, each arm, stomach), stubble and beard options.
- Skill tree split between **Voice** (persuasion, rallying, speeches) and
  **Hand** (tactics, sabotage, combat).
- **Capture or death ends your game**, but you still get an ending: the
  movement continues without you, shaped by what you built. **Martyrdom is
  an option, never the default.**

## Allies

- Large recruitable cast across factions (dockworkers' union, students,
  disgraced police captain, smugglers, a nervous minister, clergy, hackers,
  medics, journalists).
- How you recruit someone (favor, blackmail, shared enemy, principle) sets their loyalty profile.
- **Allies can betray you, and you can betray allies.**
- **Permadeath.** Fallen allies can become martyrs depending on their
  contribution and public standing; a martyr boosts sentiment, and the regime
  will try to smear them.

## Resources

| Resource | Used for | Comes from |
|---|---|---|
| Cash | bribes, weapons, safehouses | donors, smuggling, diaspora |
| Supplies | food and medicine for districts and people | farms, aid, depot raids |
| Parts | gear upgrades and research | scrapyards, engineers, theft |
| People | operatives, protest turnout | recruitment, sentiment |
| Legitimacy (soft) | allies, foreign support, defections | how *clean* you win |

## Strategic layer

- Weekly turns.
- Each district tracks regime control, sentiment, and **Heat** (how hard the
  regime hunts you there).
- The regime has a finite **Attention** budget. **Diversions** (riots, fake
  intel, decoy cells, leaks) pull its attention away from your real operation.
- **District conversion:** Hostile → Wary → Sympathetic → Ready.
  - You prep a district through aid, evidence of regime crimes, local allies, and broadcast hijacks.
  - **Taking a district before it's Ready makes you an occupier**: an
    insurgency against you, propaganda ammo for the regime, and the district
    stays cold.

## Propaganda war

- Both sides run media campaigns: state TV, news tickers, phone feeds, leaked video.
- The regime uses false flags and deepfakes of you.
- You choose: **verify** evidence (slow, credible) or **fabricate** it (fast, and devastating if exposed).

## Tactical combat

### Feel: XCOM meets Advance Wars (Duff, Nov 6)
XCOM gives the stakes; Advance Wars gives the clarity. Every combat feature
should pass both tests: *does it cost you something?* and *can you read it in
one glance on a phone?*

From **XCOM** (stakes):
- Cover, flanking and a visible hit % on every shot. Coin flips you sweat.
- Overwatch, fog of war, the noise meter and the alarm.
- Permadeath. Losses stay with the run.

From **Advance Wars** (clarity):
- **No hidden math.** Before you commit, the preview shows the hit %, what
  happens on a hit (down or wounded), and the noise it costs.
- **Show the threat.** Tap a guard to see where he can move and what he can
  shoot next turn. Tap a tile to see its cover.
- **Chunky, readable units.** Faction color and a ring under every unit; you
  can tell who's who from across the board. (This favours the pixel-sprite look.)
- **Snappy turns.** Short animations you can skip; the enemy turn plays fast.
- **Roles that counter each other** (later, after the jam): e.g. a medic, a
  talker, a shooter, so squad choice matters like unit choice in Advance Wars.

- Squad of 6, grid tactics with height, facing, cover, and hit chance.
- **Presentation:** FF-style dramatic camera on top of the grid (swoops on
  big moments, close-ups on abilities, anime cut-ins on defections). No ATB.
- **Noise meter:** loud actions raise the alarm; at the cap, reinforcements arrive.
- **Enemies can surrender or defect mid-mission.** Fleshed out as "White Flag"
  (nerve breaks, prisoner choices as Ledger stamps): `docs/white-flag-notes.md` (Duff, Nov 25; notes only).
- Mission types: rescues, extractions, broadcast hijacks, sabotage, protests
  (defend the crowd, spot the provocateur), and assassinations (rare, costly).

## The Ledger: the theme in every run (Duff, Nov 13)

The wheel can't wait for Act 3. From week 1, **every shortcut you take becomes
how the new order behaves after you win.**

- **Shortcuts are methods.** Each one is genuinely stronger in the moment than
  the clean option (tune so the dirty path wins a mission 10-20% more often).
  If the clean path is also the efficient one, there's no temptation and no theme.
- **Every method used goes in the Ledger.** It's visible: a row of woodcut stamps
  on the weekly report that fills up as you go. (Act 3's Corruption meter stays
  hidden; the slice shows its cards.)
- **The ending reads the Ledger.** Each ending gets one variant line per method
  used, then the final shot: the kid's wall with no poster, your poster, or your
  poster pasted over the old regime's.

| Method (slice) | Why it tempts | What it becomes after you win |
|---|---|---|
| Blackmail Teodor (Leverage) | He joins now and fights | Your security service runs on kompromat; a dock worker gets leaned on by your people |
| The lie about his brother | Fast trust, strike unlocked | State TV promises what it can't deliver |
| Fake radio call | Cheap, works | Your broadcast office fakes reports "for stability" |
| Killing guards | Clears the map | Ex-police are purged, not tried; their families are the next resistance |
| Lay low / secrecy | Heat drops | Your cabinet meets in secret, no minutes, no press |
| Fabricated evidence (later acts) | Fast sentiment | Deepfakes of your rivals |

Build cost is small: the run already tracks kills, legitimacy, Teodor's path and
which tools fired. It's a list, a report row, an end screen and writing.

### Helmets (Duff, Nov 13)
Faces are a rule, not just a look: **the movement shows faces, the regime never
does.** A guard who defects takes his helmet off on screen (the defection's one
camera beat). In a dark ending, your own operatives appear in the epilogue
wearing the visors. No text needed.

### Related tactical calls (proposed with the Ledger)
- **Defection is the strongest single action** (pillar 1). Each guard gets a
  visible lean toward defecting, shown with the intel certainty levels; clean
  actions push it, and a kill drops the lean of every guard who saw it.
- **Move range turns white/teal.** Blue belongs to the regime.
- **The 5th Signal Box guard** spawns only once a tool is used, so tools cost
  more than noise.

### Flow (slice)
- **Open on the dormitory raid footage**, not the plan screen: ~10 s of woodcut
  state TV calling it an anti-terror operation, then the phone video of what
  happened. Goal on the plan screen: get that footage on the district screens.
- **Week 1 has one forced choice with a shortcut in it** (Teodor: trust or
  leverage), so the Ledger gets its first entry early.
- **The weekly report is the showcase screen** (it repeats six times): state TV
  vs pirate radio, both woodcut, with the Ledger stamps.
- **Mission week:** a skippable ~3 s build-up, squad portraits slide in.
- **Epilogue in three beats, under 60 s:** state TV, the regraded street, the kid's wall.

## Act structure

1. **Act 1 — The Cell.** You decide everything. Small, hunted, desperate.
2. **Act 2 — The Coalition.** Factions demand seats. Foreign powers circle. The
   regime escalates. Your choices about violence and secrecy start compounding.
3. **Act 3 — The Republic (full playable act).** You draft a constitution
   article by article: economy, wealth distribution, courts, press, term
   limits, amnesty, and how power is split between the center and the
   districts. The economic system **emerges** from those choices (market,
   cooperative, social-democratic, or something new); it is never picked
   from a menu.

### The wheel: circle or break?

**Corruption** is a hidden, creeping meter in Act 3, fed by what you did to
win: secrecy, emergency powers you never gave back, purges, fabricated
propaganda, a personality cult around you.

You break the wheel by **giving power away**: an independent press that can
attack you, courts that can overrule you, term limits that push you out,
district autonomy that slows you down, truth commissions that expose your own
side's crimes. Each check costs control and comfort right when the new state
is fragile. The regime's remnants exploit every weakness.

- Hoard power → stable, efficient, and the wheel turns: you become the new regime.
- Give it away too fast → the republic collapses into chaos or a counter-coup.
- The good ending is the narrow path between, earned across all three acts.

The final scene: years later, a kid in a liberated district — is there a
poster of your face on the wall, or not?

## Dialogue

- **Conversation:** short, Hemingway/journalism style. Subtext over exposition.
  People in a police state talk around things.
- **Speeches:** longer, rhetorical set pieces. The player picks **topics and
  framing** (grief, anger, hope, unity, a specific grievance), and the crowd's
  makeup decides what lands.
- Choices express **intent and tone**, not "agree/disagree."
- Characters remember everything, including your lies.
- Authored in a branching format (Ink or Dialogic in Godot — TBD).

## Art direction

**Locked (after style board 01):**
- **Character style: OPEN.** Anime was tried and dropped. Next step is a
  real Godot render test to choose the look.
- **World grade: Direction A (Frontline).** The documentary-photo grade
  sits over the painted world: regime districts cold and dim, freed ones
  warm and full. No grain (painted look, Duff, Dec 22, 2026; `painted-look.md`).
- **Propaganda layer: Direction D (Woodcut).** Posters, state broadcasts,
  movement flyers, menus.

### Original exploration notes

- **References:** Final Fantasy Tactics, XCOM, Suikoden, Disco Elysium,
  Papers, Please, This War of Mine, Frostpunk, Blacksad, plus anti-war
  documentary photographers (James Nachtwey, Don McCullin, Robert Capa,
  Lynsey Addario).
- **Documentary-photo grade:** regime districts look like war photojournalism
  (near-monochrome, heavy grain, crushed blacks, harsh flash). Liberation
  brings color back into the world.
- Low-poly 3D seen from an isometric camera; mood carried by lighting.
- Regime districts: desaturated blue-gray, sodium lights, searchlights,
  drones, rain, wet asphalt, empty streets.
- Liberated districts: warm color grade, crowds, markets, murals over regime posters.
- Map-wide color grade driven by district control %.
- Diegetic propaganda UI (TV broadcasts, tickers, phone feeds).
- Painted character portraits for dialogue.

## Content limits (Rated M, 17+)

- Realism, never shock value.
- **Torture:** can appear on screen to a limited, non-gratuitous degree;
  each instance is decided case by case. Usually implied through aftermath.
- **Sexual violence:** never graphic and never on screen. Referenced only.
- **Harm to children:** never on screen. Off screen only, through consequences.
- Default approach for atrocity: the war-photographer lens of aftermath,
  survivors, and the people left behind.

## Player options

- Free saves **and** an optional ironman mode, chosen per run.
- Separate story and combat difficulty. The message is the point; any
  player should be able to reach it.
- English at launch; all text externalized for later localization.

## Production

- **Team:** Duff and Claude.
- **Budget:** $0 preferred, up to ~$100+ to do it right.
  - The first $100 is the Steam Direct fee (per game, recouped after $1,000 in sales).
  - Art for the slice: free CC0 low-poly packs (Kenney, Quaternius) plus
    custom shaders for the photo/color grade. Godot itself is free.
- **Price:** premium, one-time purchase, no microtransactions, no
  pay-to-skip. **$17.99** base, with regional pricing scaled to local
  income. **Free in the poorest countries.** Steam can't set a paid game to
  free in one region, so free copies go out as keys on request (or via a
  free itch.io build geo-limited to those regions); Steam regions get the
  lowest price Steam allows.

## Music

- **Protest-song soundtrack** in the spirit of Rage Against the Machine:
  anger aimed at systems, songs that frame violence as a cost and push
  toward a better future.
- **Mostly instrumental**, scored to the moment; vocal protest songs as
  key set pieces, added when we can make or license them.
- **Licensing reality:** major-label tracks (RATM included) are expensive
  and often unlicensable for an indie game. Plan: commission or write
  **original** protest songs in that spirit (not sound-alikes of specific
  tracks), plus licensed indie and public-domain protest songs.
- Music is diegetic where possible: songs spread district to district as
  sentiment rises; regime districts get state anthems and silence.

## Platforms

- **Primary:** Steam (Windows, Linux, Steam Deck).
- **Android:** a personal build first; Godot exports it directly.
- **Consoles:** stretch goal. Godot console exports go through a licensed
  porting partner (W4 Games, Lone Wolf Technology, etc.) under platform NDAs.
- **Input:** design for mouse, controller, and touch from day one.
  Turn-based combat makes all three workable; the UI needs big hit targets
  and no hover-only information.

## Open questions

- [ ] Dialogue tool: Ink vs. Dialogic
- [ ] Country, city, and regime names
