# Data formats (No One Owns Tomorrow)

Everything a later art or writing pass swaps lives in `data/*.json` (read by `scripts/sim/data.gd`), `dialogue/*.dlg`
and `scripts/ui/text.gd`. Change the data, not the code. `tests/noot_tests.gd` checks the tables (floors from the scope
doc, every pointer resolves, every ending has its art).

| File | Holds |
|---|---|
| `data/city.json` | `districts[]`: `id, name, number, act (1-3), support, control, pos [x, y] (0-1, for the city map), theme, key (its key recruit), ops[] (mission ids), blurb, state_tv, free_line, cold_line, tint`. `acts`: title + line per act. |
| `data/missions.json` | `missions[]`: `id, name, district, kind, theme, brief, objective {noun, verb, start, done, marker, after}, map (14 rows of 14), spawns[[x, y]] (6), routes[[[x, y], ...]] (one per guard, at most 8), guards, extra, extra_pct, ref_squad, reward {control, support}, final`. |
| `data/cast.json` | `cast[]`: `id, name, short, cls, home, kind (core / key / cast), model, tint, portrait, line`; key recruits add `faction, trust {aid, expose, legit, max_kills, turned, free, no_ledger}, secret, lie, promise`. `volunteers[]` names. `classes`. |
| `data/ledger.json` | `methods[]`: `id, title (the stamp), stamp (woodcut file), corruption, tempts, becomes` (the line the ending reads back). |
| `data/powers.json` | `powers[]`: `id, name, who, envoy, deals[] {id, title, text, gives {cash, supplies, parts, legitimacy}, strings, effect}`. |
| `data/events.json` | `events[]`: `id, kind (seat / offer / regime), act, needs {ally, taken, heat, phase, weeks_in_city}, who, title, text, options[] {id, label, tag, effects, result}`. Effects: `cash, supplies, parts, legitimacy, heat, stability, corruption, support_all, support_home [recruit, n], ledger, promise [faction, state], deal [power, deal]`. |
| `data/constitution.json` | `articles[]`: `id, title, question, options[] {id, title, text, stability, corruption, give / hoard, keeps[], breaks[], econ, ledger, needs {power, strings}}`. `remnants[]`: events between articles (`after` = articles drafted). |
| `data/endings.json` | `endings[]`: `id, title, text, art, grade, tone, visors`. `credits[]`. Which ending a run gets is decided in `Campaign.decide_ending`. |

Mission map legend: `.` floor, `h` half cover, `F` full cover, `G` high ground, `B` the objective (worked from a tile
next to it), `J` the floodlight junction box. Row 0 is north (reinforcements); the squad leaves by the south row.

Story art shown in game lives in `assets/ui/story/` (1280x720 JPEG copies; `assets/art/` is excluded from exports).
After adding art run `python3 tools/texture_policy.py`, then `godot --headless --path . --import`.
