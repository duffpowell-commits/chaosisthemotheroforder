# Data formats (No One Owns Tomorrow)

Everything a later art or writing pass swaps lives in `data/*.json` (read by `scripts/sim/data.gd`), `dialogue/*.dlg`
and `scripts/ui/text.gd`. Change the data, not the code. `tests/noot_tests.gd` checks the tables (floors from the scope
doc, every pointer resolves, every ending has its art).

| File | Holds |
|---|---|
| `data/city.json` | `districts[]`: `id, name, number, act (1-3), support, control, pos [x, y] (0-1, for the city map), theme, key (its key recruit), ops[] (mission ids), blurb, state_tv, free_line, cold_line, tint`. `acts`: title + line per act. |
| `data/missions.json` | `missions[]`: `id, name, district, kind, theme, brief, objective {noun, verb, start, done, marker, after}, map (14 rows of 14), spawns[[x, y]] (6), routes[[[x, y], ...]] (one per guard, at most 8), guards, extra, extra_pct, ref_squad, reward {control, support}, final`. |
| `data/cast.json` | `cast[]`: `id, name, short, cls, home, kind (core / key / cast), model, tint, portrait, line`; key recruits add `faction, trust {aid, expose, legit, max_kills, turned, free, no_ledger}, secret, lie, promise`, and (M4) `breaks_with[]` (Ledger methods they won't stand for), `walks` (the report line when they leave), `sold_line` (when you give them up), `epilogue {kept, broken, ally, walked, sold, betrayed, found_out, fell}` (the line the ending reads back), `kept_line` / `broken_line` (M5: what they say when an article keeps or breaks your promise to them). `volunteers[]` names. `classes`. |
| `data/ledger.json` | `methods[]`: `id, title (the stamp), stamp (woodcut file), corruption, tempts, becomes` (the line the ending reads back). `marks[]` (M4): `id, reads`: anything else the city remembers (an event answer's `mark` effect). |
| `data/powers.json` | `powers[]`: `id, name, who, envoy, deals[] {id, title, text, gives {cash, supplies, parts, legitimacy}, strings, effect}`, `epilogue {held, reneged, paid}` (M4: the ending's line for that power). |
| `data/events.json` | `events[]`: `id, kind (seat / coalition / offer / debt / regime / cast), act, needs, who, title, text, options[] {id, label, tag (clean / mid / dirty / betray / renege / promise / refuse), effects, result}`. Needs: `ally, not_ally, allies, taken, free, heat, phase, weeks_in_city, strings [power, n], promise [recruit, state], path [recruit, path], strained, operative (a cast id on the roster), ledger, no_ledger, chose [event, option], district [id, status], min_legit, max_legit, prisoners, act_only`. Effects: `cash, supplies, parts, legitimacy, heat, stability, corruption, prisoners, bolt_holes, turned, support_all, support_home [recruit, n], support [district, n], control [district, n], ledger, mark, promise [recruit, state], deal [power, deal], renege, strings [power, n], strain [recruit, n] (or a list of pairs), strain_all, betray, walks, out [operative, weeks], gone, joins`. Seats and follow-ups (`chose`) are dealt first; the rest by dice. |
| `data/constitution.json` | `articles[]`: `id, title, question, options[] {id, title, text, stability, corruption, give / hoard, keeps[], breaks[], econ, ledger, needs {power, strings}, after}` (`after`, M5: the line shown once it is chosen). `remnants[]`: visitors between articles (`after` = articles drafted; optional `needs`, same keys as an event card's): `options[] {id, label, tag, stability, corruption, ledger, effects (same keys as an event answer's), result}`. |
| `data/endings.json` | `endings[]`: `id, title, text, art, grade, tone, visors` (`visors`: your own people are drawn faceless on this ending; `Campaign.visors`). `credits[]`. Which ending a run gets is decided in `Campaign.decide_ending`. |

Mission map legend: `.` floor, `h` half cover, `F` full cover, `G` high ground, `B` the objective (worked from a tile
next to it), `J` the floodlight junction box. Row 0 is north (reinforcements); the squad leaves by the south row.

Story art shown in game lives in `assets/ui/story/` (1280x720 JPEG copies; `assets/art/` is excluded from exports).
After adding art run `python3 tools/texture_policy.py`, then `godot --headless --path . --import`.
