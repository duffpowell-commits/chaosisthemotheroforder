# One Night in Port Varga (AI Browser Game Jam 6)

The short game cut from No One Owns Tomorrow. Two jobs in one night, one choice between them, and a front page in the morning. About ten
minutes. It lives beside the full game and doesn't change it: its own first scene (`scenes/jam.tscn`), its own save
(`user://night.save`), its own name in the export (`tools/jam_web.sh`). The full game's title, saves and builds are as they were.

Theme, SHAPE UP: what you do tonight is the shape of the story tomorrow.

## How a night goes
1. **The signal box.** The painted first fight, kinder than the full game's: three or four guards, and nobody is lost. Whoever goes down starts the
   second job on one heart. One line of help at a time (`night.gd hint`).
2. **11:40 PM.** Leave the radio on (one patrol fewer, and Kesh stays with it) or switch it off (Kesh comes, so does everyone else).
3. **Plate Row.** Walk Halina, who sets the state paper's front page, from the print works over the canal and out. New rules:
   - She walks three tiles an action, never sneaks, never fights. Patrols notice her as late as they would a sneaker.
   - The plates cost whoever carries them one action a turn. Anyone beside her can take them.
   - A line of police comes down the street, one row after every turn, two once the alarm has gone. Nobody can stop it. Whoever it reaches is
     taken. The red ground is where that will be when you end the turn.
   - Water: nobody walks on it, everybody sees over it. The ways across are the bridge and the lock gate.
4. **Morning.** One of six front pages. If the plates got out, the page is Halina's; if not, it's the state's. The small print comes from who was hurt
   or left, the radio, the footage, guards killed or who changed sides.

## What's old and what's new
| Old (before the jam) | New (during it) |
|---|---|
| The fight rules, the squad's bodies and faces, guard AI | Job two: walking someone out, the plates, the line, the canal |
| The first job's goal and map | Plate Row, built and painted in code (`tools/painted/places.py`) |
| Sounds and music (`assets/audio/SOURCES.md`) | The painted look itself, the first yard included (from Dec 21) |
| Fonts, action icons | The choice, the six front pages, every line in `data/jam.json` |

## Borrowed, with licences
- Sound: CC0 recordings, each listed in `assets/audio/SOURCES.md`.
- Fonts: Special Elite (Apache 2.0), Anton (OFL 1.1). Godot Engine 4.8 (MIT).
- No Poly Haven texture or model is in this build: both places are made in code. Take that line off the page draft.

## Checks
- `godot --headless --path . --script tools/jam_check.gd` -> `JAM PASS`: two whole nights on the real scenes, closed and reopened at every step.
- `godot --headless --path . --script tools/jam_sim.gd -- 300`: how often each job works out for the squad bot.
- `tools/jam_web.sh OUTDIR`: the browser build. Then `tools/jam_browser_check.js` in a real browser: the result he has just seen is still
  there after the browser is killed on it, with normal, slow and stalled storage -> `JAM BROWSER PASS`.
- Rule tests: the last four in `tests/noot_tests.gd`.

## Balance (squad bot, 200 nights each, Dec 24)
| Job | Careful bot | Loud bot |
|---|---|---|
| One: footage out | 100% | 89% |
| Two, radio off: Halina out / nobody left | 89% / 33% | 100% / 39% |
| Two, radio on: Halina out / nobody left | 100% / 100% | 93% / 23% |

The bot isn't a stranger on a first try. People have to play it.

## Not done
- Nobody but the bot has played it. Not on a phone, not in Safari.
- The lines in `data/jam.json` haven't been checked by anyone else.
- Halina is Mara's body and face, tinted. She has no picture of her own.
