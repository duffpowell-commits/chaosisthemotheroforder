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
2. Nothing covers a guard: the camera steps back and the noise bar slides aside. No bars. Squad faces bottom left, what they can do bottom right, the goal and the noise along the top.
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


## The other eleven fights: how they fit (plan, Dec 23)
Measured on `c45bbd4`: the pack is 48.9 MB. The painted yard is 1.4 MB of it and the painted people 4.3, shared by every fight.
The old street costs 23: its models 10.0, its textures 3.4, its skies 1.0, its people 8.5. Only the unpainted fights use it.

1. **First, slim two models.** The power-pole kit holds 200,610 triangles, and most of it is spare parts; one pole and a lighter road
   barrier do the same job. Together they weigh 7.8 MB now and under 0.3 after. The pack drops to about 41.4.
2. **Then six fights, one at a time**, at about 1.4 MB each: the Permit Office, the Lantern Row March, the Customs Gate, the Foundry
   Picket, Sanctuary, the Garden Party. After the sixth the pack is about 49.6.
3. **Then the last five together**: the Ledger Room, the Motor Pool, Dead Air, Kell Gate, the Square. They go in with the old street
   taken out, because nothing uses it any more. The pack ends near 41 MB, smaller than today.

Nothing is split into a second download and nobody waits on a loading bar. Each fight is checked by eye in both renderers and by the
same limits as the first one (table above). If a fight comes out bigger than 1.4 MB, it moves to the last group.
