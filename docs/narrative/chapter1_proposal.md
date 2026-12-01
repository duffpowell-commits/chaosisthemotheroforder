# Chapter 1 proposal: "Recipes" (for Duff's approval, NOT built)

Status (Dec 1): **prototype in the candidate branch, not approved.** Asked for: opening titled "Two Cuts", 15-20 s and
skippable; the Anchor as the regime's only visible face; the dream kept, brief and optional; Teodor's personal scenes.
Built: `scripts/ui/opening.gd` (18 s), `dialogue/chapter1.dlg` (dream), Teodor's `joined_*` scenes and after-beats in
`dialogue/teodor.dlg`. Not built: scenes 2-3 as written (soup line, crane-yard image), the brief line, the report
closers. Placeholder art (Anchor = woodcut desk presenter, pot + steam drawn in code) waits for Duff's art OK.
Original status: proposal only. Per `docs/NARRATIVE_VOICE.md` (PR #42) the
outline, cast, sample dialogue and motifs need Duff's OK before any `.dlg`, scene or UI work.
Canon kept: Rail Yards (Dormitories + Freight Depot), the dormitory raid footage, Teodor and his
brother in Kell, the Signal Box broadcast, Mara (medic, late 30s), Kesh (wiry, suspicious), the
Continuity Government / Continuity News 24 / Unbroken Radio, the Ledger, the helmet rule, the kid's
wall, the three-eyed fox as a rare cameo. No mechanics, saves, art or week structure change.
Everything below is original; nothing borrowed from any franchise.

## The idea in one line
A man who used to hand out soup finds out that in this country even a recipe is owned, and has to
decide whether the movement will own people too.

**Chapter question:** *Who gets to own tomorrow: the people who plan it, or the people who have to live in it?*

## Emotional arc (weeks 1-2 of the existing slice, then the Signal Box)
| Beat | Feeling | What the player does |
|---|---|---|
| Cold open | Disbelief | Watches the raid twice: state cut, then the phone cut. No input but "keep watching". |
| The soup line | Guilt, small warmth | Week 1 planning; Mara and Kesh argue the first order. |
| The crane yard | Respect, unease | Meets Teodor (existing `meet`). |
| The tea shack | Temptation | Trust / leverage / lie (existing `talk_menu`); first Ledger stamp. |
| The dream | Dread, black humour | Surreal interlude (new, ~40 s, skippable). |
| Signal Box | Fear, then nerve | The existing fight. |
| The broadcast | Release, doubt | Footage airs (or doesn't). The report reads the Ledger back to you. |

## Outline (7 scenes, each under ~90 s of reading)
1. **Cold open: "Two Cuts."** Continuity News 24, woodcut. The anchor, smiling, calls the dormitory
   raid "a successful anti-terror operation." A chyron reads *TOMORROW: FAIR, MILD, ALREADY DECIDED.*
   Hard cut to the phone video: shaky, vertical, a pot of soup knocked off a camp stove, steam in
   the flashlight beams. No gore; the war-photographer lens is the spilled pot and the shoes left behind.
   Last frame: the phone's owner whispering the date. Then black: **NO ONE OWNS TOMORROW.**
2. **The soup line (Dormitories).** Morning after. You ladle soup. Mara patches a kid's hand with tape;
   Kesh counts the faces who didn't come. Week 1 order is chosen here, framed as an argument, not a menu.
3. **Crane yard (Freight Depot).** Existing `meet`, unchanged. Adds one image: the cranes all parked
   pointing the same way, "like they're waiting for orders that already came."
4. **Tea shack.** Existing `talk` choices, unchanged text. New after-beat per choice (below).
5. **The dream: "The Late Shift."** Surreal interlude, plays the night before the Signal Box. You queue
   at a soup counter run by the Continuity anchor. Every bowl comes with a receipt. The queue is
   everyone you've met, wearing visors. The anchor reads your Ledger stamps as the weather. If no
   stamps yet, he reads tomorrow's forecast and it is blank. Wake on the rain.
6. **Signal Box.** Existing mission and brief. The brief gets one new line in the dossier voice (below).
7. **Morning report.** Existing report. New closing line per outcome; the kid's wall seen for the first
   time with an empty rectangle where a poster was torn off. The question isn't answered yet.

## Cast introductions (one line of action each, no exposition dumps)
- **You (Duff preset).** Soup runner (the backstory-of-loss pick from design.md stays the player's). Blunt, tired, funny when it's the only option.
  Intro: wiping a ladle on his jeans, telling Kesh "it's soup, not a manifesto." It becomes one.
- **Mara.** Medic, late 30s, armband with the white cross. Kind, hard eyes, keeps score in bandages.
  Intro: taping a kid's burnt hand, counting tape strips left before she says a word.
- **Kesh.** Wiry, young, suspicious of everyone including you. Funniest person in the room and the
  most scared. Intro: on a crate by the door, counting faces out loud, stopping at a number.
- **Teodor.** Night foreman. Unchanged canon. Brother in Kell for a four-page newsletter of recipes.
- **The Anchor (new, regime face).** Continuity News 24's presenter. Never named, never without the
  smile, never shown below the desk. Speaks only in forecasts. The only regime face the player sees
  in Chapter 1, which keeps the helmet rule intact (he is a screen, not a person).
- **The kid (new, background only).** Never speaks, never harmed, never on screen in danger. Owns the
  wall. Appears in scenes 2 and 7.

## Sample dialogue (house format; tone check, not final)
**Scene 1, the chyron and the phone cut**
```
> CONTINUITY NEWS 24. A man in a perfect tie smiles at you.
ANCHOR: Last night's operation in the Rail Yards was a complete success.
ANCHOR: No residents were harmed. Some soup was.
> Cut. A phone video. Steam in torchlight. Somebody's slipper in the frame, not moving.
VOICE: It's the eleventh. It's the eleventh. Somebody remember it's the eleventh.
```
**Scene 2, the soup line**
```
KESH: Forty-one yesterday. Thirty-three today.
YOU: Maybe eight people slept in.
KESH: Nobody sleeps in here. Sleeping in is for people with doors.
MARA: He's not wrong. Pass the tape.
YOU: It's soup, Kesh. It's not a manifesto.
MARA: They kicked it over on the news. It's a manifesto now.
```
**Scene 4, after-beats (one per existing choice, plays as you leave)**
```
# honest
> Teodor rinses the cup he never drank from. He leaves it upside down for you.
# blackmail
> He doesn't look up as you go. The kettle screams and he lets it.
# lie
> On the way out you pass the wall of manifests. Your name isn't on any of them. Yet.
# around
> The tea is still warm when you leave. You don't know what that means. Neither does he.
```
**Scene 5, the dream**
```
> A soup counter, very bright. The man behind it is wearing a perfect tie.
ANCHOR: Name?
YOU: You know my name.
ANCHOR: I know your forecast. Different thing.
> He hands you a bowl. Taped to it: a receipt.
ANCHOR: Soup, one. Promise to a man about his brother, one.
ANCHOR: Tomorrow: overcast, with a chance of you.
YOU: I didn't order the promise.
ANCHOR: Nobody orders it. Everybody pays for it.
> Behind you the queue is everyone you know. They're all wearing visors. They all smile like him.
```
(The receipt line reads the run: the lie, blackmail, nothing yet. Swap is data, not new writing.)

**Scene 6, brief (one added line under the existing goal)**
```
> The signal box was built to tell trains when to stop. Tonight it tells a city.
```
**Scene 7, report closers**
```
# aired
> The footage plays on every station screen. The kid watches it twice, like you did.
# not aired
> Morning. The screens show the forecast. Fair, mild. Nobody believes the weather now either.
```

## Recurring motifs (each one pays off; none is decoration)
| Motif | First seen | Pays off |
|---|---|---|
| **Recipes** (the brother's newsletter; the soup) | Ch1 cold open, Teodor | Act 3: the constitution is drafted "like a recipe: what goes in, who gets fed." Ending: the brother's newsletter reprinted, or banned again by you. |
| **Receipts** | The dream | Each Ledger stamp is a receipt. The ending hands you the full receipt roll. |
| **Forecasts / "tomorrow"** | The chyron | Regime speaks only in forecasts (the future as property). The movement speaks in dates (memory). The title lands when a district stops airing the forecast. |
| **Visors vs faces** | The dream queue | Existing helmet rule: defectors unmask; a dark ending puts visors on your people. |
| **Upside-down cup** | Honest after-beat | Teodor's trust sign. If he ever leaves it upright, something broke. |
| **The empty poster rectangle** | Report closer | The existing kid's-wall final shot; Ch1 plants the blank. |
| **The three-eyed fox** | Existing graffiti cameo only | Stays a rare cameo per `docs/MASCOT.md`. Not written into the story. |

## Continuity notes
- `dialogue/teodor.dlg` text is untouched; after-beats are new nodes reached after `-> END` paths.
- New speakers needed in `Text.SPEAKERS`: `ANCHOR`, `VOICE`. No new portraits: the Anchor appears in
  the existing Continuity News 24 woodcut frame (`_framed`); the dream reuses that frame plus the grade.
- The dream reads only existing run state (`choice`, `path`, tools used). Nothing new is saved.
- The dream is skippable and runs once per run. Fight now (title shortcut) skips scenes 1-5.
- Content limits held: raid shown as aftermath only, the kid never in danger, no torture.
- Accessibility: every line <= 2 lines on a 390 pt-wide phone at NORMAL text; no info carried by
  colour alone; dream has a SKIP chip from the first frame.

## What Duff picks (one tap each)
1. Chapter title: **"Recipes"** / "Two Cuts" / "The Late Shift".
2. The dream: **in** / cut.
3. The Anchor as the only regime face in Ch1: **yes** / also show a commander.
4. Cold open length: **~25 s** / ~10 s (design.md's original target).
