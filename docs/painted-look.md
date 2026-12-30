# The painted look: one page of art rules
Draft, Dec 22, 2026. Duff picked "Painted" for fights and story scenes on Dec 22, 12:04 AM CT. The city map and the menus stay poster. Everything else on this page is Claude's working rule until he OKs it. The first place built this way is the Signal Box yard.

## In one line
A rainy rail yard at night, painted by hand: matte brushwork, lamplight, solid shadow, no outlines.

## Light
1. Warm lamps are where people are, cold lamps are the regime's, the moon fills in the rest. Three colours of light and no more.
2. Shadows are solid shapes with a brushed edge. Near-black blue, never pure black, never a soft grey smudge.
3. **A face never goes white.** Bright spots are held down in the paint, and everyone gets a little light from the camera's side.
4. Freed districts will get warmer and fuller light, regime ones stay cold and dim. The light never hides a face or a side.

## Colour
| What | Colour |
|---|---|
| Movement red: rings, scarves, armbands, danger | `c8261c` |
| Regime blue: rings and tags only, never clothes | `6badff` |
| Wood, brick, rust | warm and worn: `8c6a47`, `7d4a3a`, `8a4630` |
| Containers | one strong colour each: teal `3f6f70`, red `b3261c`, ochre `b08a3e` |
| Lettering and chalk | cream `efe4c8` on black `121010` |

Big shapes carry the colour. The ground stays dull so people stand out.

## People
1. They are the same five models as before. Nobody was redesigned: the fight wears lighter copies (`tools/painted/cast.py`).
2. You should know who is who by outline and one colour: Teodor's white straps, your red scarf, Kesh's cap.
3. Guards are blue-grey with a cold edge, and each carries a torch. Its light on the ground is where he looks. It is not the whole rule: he also notices whoever is right behind him. Tap Sneak and red crosses mark each tile where a patrol would notice that person now. No faces: the helmet rule holds.
4. Behind a container a person is a flat shape, blue for theirs and red for ours, with their ring. It uses the shadow's light body.
5. A shadow is their own body laid on the ground, away from the nearest lamp.

## On the ground and on the screen
1. Where you can go is a chalk line round the area, with almost no fill. It lies under people's feet, never across them.
2. Nothing covers a guard: the camera steps back and the noise bar slides aside. No bars. Squad faces bottom left, what they can do bottom right, the goal and the noise along the top. EXIT is written at the nearest place along the south edge that crosses nobody's ring, and two tags side by side always have room between them (Vig, PR #62).
3. One lettering everywhere (Anton). A guard nobody can see gets no tag.

## Never
Outlines, hatching, grain, glow, or any filter over the picture. Photo textures. Meshy's shine. Lights the engine has to work out while you play.

## Two settings, one picture
Low is planned around an iPhone 11 in Safari. Measured in the Signal Box with 4 of yours and a full guard, whole squad in view (`Performance` counters, Dec 22):

| | High | Low | Limit, high / low |
|---|---|---|---|
| Triangles in a frame | 154,000 to 174,000 | 69,000 to 78,000 | 200,000 / 80,000 |
| Things drawn in the yard, a torch for each guard included | 67 | 58 | 80 / 60 |
| Buttons and lettering drawn on top | 113 | 108 | 130 / 120 |
| Pictures in memory, screen buffers included | browser 87 MB, Android 94 | browser 48 MB, Android 30 | 110 / 60 MB |
| One person | 9,000 triangles, 1024 px | 3,600, 512 px | 9,500 / 3,800 |
| Their shadow | about 900 | about 900 | 2,400 |
| The whole yard | one draw, up to 60,000 | one draw, up to 26,000 | same |
| 3D size, edge smoothing | 100%, 4x | 75%, 2x | |

Rule tests hold the yard and the cast to these. The same fight before this drew 2.9 million triangles, in 3,545 draws with 475 MB of pictures in the browser and 1,039 draws with 575 MB on Android.

## Making the next yard
1. `tools/painted/yard.py` builds the yard on the mission's own map and bakes what each lamp reaches; `pack.gd` saves a high and a low copy. A test fails if the map moves and the yard doesn't.
2. Every painted shader ends in `paint()`. Android and the browser read colour numbers differently, and without it a phone shows the yard washed-out grey.
3. Look at it in both renderers before showing it: `--rendering-method mobile` and `--rendering-method gl_compatibility`.
4. Watch the browser pack: with this yard and the twelve districts it is 48.9 MB, and CI stops at 50. The plan below makes the room.


## All twelve fights are painted (Dec 30)
Every fight has its own yard, on its own map. `PLACES` in `scripts/painted/painted_yard.gd` and `tools/painted/places.py` list them.

1. **Every place has its own light.** Each one needs at least one lamp that belongs there: ward tents that glow, a lit pool, reading lamps,
   searchlights, a wall of screens. A place lit only by the first yard's masts looks like the first yard.
2. **Indoors is indoors.** The Ledger Room and Dead Air say `"indoors": true`: no rain falls, and the floor is polished tiles.
3. **The ground is one of five** (`paving` in `ground.gdshader`): gravel and tracks, cobbles, a road through setts, tiles a metre square,
   big concrete slabs. A tile's joints run where one move ends and the next begins.
4. **Words on signs come from the fight's own brief** or name the place. Nothing new gets written on a wall.
5. **None may cost more than the Signal Box.** Same measurement for all twelve, 14 people in view, desktop renderer: the Signal Box draws
   221,758 triangles on High and 108,863 on Low; the nine new ones draw 142,000 to 208,000 and 73,000 to 104,000.
6. What everybody holds is drawn as one batch with room for 64 from the start. It never makes itself a new buffer in the middle of a fight.

The old street is only used by the test skirmish now.

The old comic street (`assets/polyhaven/`), its mannequin clips (`assets/animations/`) and the heavy models are left out of the
phone app and the browser copy (`export_presets.cfg`, `test_the_old_street_stays_home_and_no_fight_needs_it`): about 17 MB nothing
loaded any more. They stay in the repo for the skirmish renders and for rebuilding the cast. A fight without a yard of its own gets the Signal Box's.

## Everybody has their own face and body (Dec 30)
1. **Portraits** (`assets/portraits/<id>_cold.png`): all thirteen recruits have their own. Duff locked this style on Dec 27 ("They look good lock
   that style"). Brisa, Juno, Reyk, Corvina and Pryce-Hall were painted on Dec 30 out of the approved ones, in the same light and brushwork, and Duff
   picked them from a sheet the same day ("Yes, put them in"). A portrait with its owner's id in its name is shown in full colour; a borrowed one is tinted.
2. **Faces in a fight** (`assets/painted/faces/`): `tools/painted/faces.py` cuts them out of the portraits and gives them the first four's
   night, warm light and cold shadow. A recruit without one keeps the face of the body they borrow.
3. **Bodies** (`assets/painted/cast/<id>_high.png`, `_low.png`): thirteen recruits stand in the four light bodies, each with their own skin,
   hair and clothes (`tools/painted/people.py`). No new mesh and no new draw. Nobody but You has Duff's hands. A picture only fits the body it was
   painted for: `model` in `data/cast.json` has to be the `body` in `people.py` (a rule test checks). In the game: `docs/renders/painted/recruits_in_a_fight.jpg`. Sheet: `docs/renders/painted/recruits.jpg`.
4. **Story pictures, endings, the street behind the menus and the raided room** are repainted without outlines by `tools/painted/stills.py`,
   from the drawings at commit f5bb4f7. Sheet: `docs/renders/painted/story_pictures.jpg`.
5. **What stays a poster, on purpose:** the title, the city map and districts, the news and phone frames, the icons, and the state television
   shot in the opening. Duff picked "Painted" on Dec 22 with the map staying poster.
