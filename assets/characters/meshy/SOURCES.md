# Where the people's motions come from

Everybody in a fight stands on one 24-bone skeleton and shares the clips in `clips/`.

| clips | from | licence |
|---|---|---|
| idle, walk, run, sneak, crouch_walk, death | made with Meshy for our own cast, Nov 25, 2026 (`tools/extract_meshy_clips.gd`) | ours |
| stand, fire, reload, ready, crouch, kneel_work, use, talk, punch, swing, hit_chest, hit_head, dive | Quaternius, Universal Animation Library "Standard", quaternius.itch.io/universal-animation-library | CC0 (public domain) |
| throw, radio, knockback, get_up, shield, stagger, agree | Quaternius, Universal Animation Library 2 "Standard", quaternius.itch.io/universal-animation-library-2 | CC0 (public domain) |
| hands_up, wounded, limp | put together from the ones above | CC0 parts |

`tools/clips/retarget_ual.gd` puts the Quaternius ones on our skeleton and builds the last three. It needs `ual1_standard.glb` and
`ual2_standard.glb` (in the hunter repo, `assets/models/`); they are not in this repo because the game only needs the results.
