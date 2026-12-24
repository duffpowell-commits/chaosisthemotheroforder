# Style Guide

> The look of *Chaos Is the Mother of Order*, derived from the theme: a modern
> police state shot like war photojournalism, with color returning as people
> take their streets back. Every render and every screen gets checked against
> this page. UI values match the code (`game.gd`, `tactical.gd` color consts);
> faction ring colors are new and get added to the code in J1.

## 1. The idea in one line

**The regime is grey and faceless; the movement is the only warm color on the
street.** Light is a reward: regime streets are cold and underlit, freed ones warm.

The look is **painted** (Duff, Dec 22, 2026; docs changed on his yes, Dec 23). The working art rules are in
`painted-look.md`.

## 2. Three layers, three looks

| Layer | Look | Reference |
|---|---|---|
| **World** (streets, tactical map) | **Painted** 3D: matte brushwork, lamplight, solid shadow. No grain, no outlines, no filter over the screen. Regime districts cold and dim, freed ones warm and full. | `painted-look.md`; XCOM's night maps |
| **Propaganda** (posters, state TV, pirate radio, menus, the city map) | **Woodcut**: paper, ink, two or three flat colors, hand-cut type. | Soviet and Spanish Civil War posters; Papers, Please |
| **Units** (tactical) | **The 3D cast, painted**, lit so every face reads. Readable first (Advance Wars): faction color, ring under each unit, chunky silhouette, faces and Duff's tattoos visible at tactical zoom. The HD-2D sprites (Nov 11) are retired. | XCOM, Advance Wars |

## 3. Palette

**Factions (must never be confused):**
- Regime: cold blue-grey. Uniform `#1A1F2B`, visor glint `#6A8CB3`, ring `#4F7FBF`.
- Movement: red. Bandana/armband `#9E1A14`, ring `#E05A46` (`C_RED`, tactical).
- Neutral civilians: desaturated brown/olive, no ring.

**UI (from the code):**
| Name | Hex | Use |
|---|---|---|
| `C_BG` | `#0E1013` | screen background |
| `C_PANEL` | `#171A1F` | panels, HUD bars |
| `C_LINE` | `#2C3139` | dividers |
| `C_FG` | `#E7E3DA` | main text |
| `C_MUTED` | `#9B988F` | secondary text, disabled |
| `C_ACCENT` | `#E2713B` | selected unit, the one thing to look at |
| `C_RED` | `#C8372D` (UI) / `#E05A46` (map) | danger, alarm, damage |
| `C_GOOD` | `#6FA36B` | success, exits, defections |
| `C_PAPER` / `C_INK` | `#E9E0CC` / `#1B1714` | woodcut propaganda layer |

**Map overlays:** move range blue `rgba(77,158,255,0.32)`, sneak violet
`rgba(158,107,255,0.36)`, exit green `rgba(115,217,115,0.30)`.
Threat (tapped guard): map red, move zone `rgba(224,90,70,0.30)`, shoot zone
`rgba(224,90,70,0.08)`, his hit % beside each of ours. Never accent orange.
Team rings and tags are drawn in 2D above the grade (the grade drains 3D colour).

**Rules:**
- Accent orange means "your attention here." Use it once per screen.
- Red means danger or the movement. Never use it for decoration.
- In regime-held districts, everything except faction markers and UI stays
  near-grey. Liberation warms the grade, never the UI.

## 4. Type and touch
- One sans family for UI. Sizes: 18 body, 24 headers, 32+ titles and alerts.
- Woodcut screens use a heavy display face for headlines only.
- **Touch targets at least 48 px.** Nothing depends on hover.
- Text on the map always has an outline or a panel behind it.

## 5. Readability rules (the Advance Wars test)
1. **Every unit has a faction ring.** Units must read against crates, barrels
   and shadow at tactical zoom.
2. **Labels never stack.** When units bunch up, collapse names to pips or offset
   them. (Autoplay caught this on Nov 6.)
3. **Show the math before the commit:** hit %, outcome on hit, noise cost.
4. **Show the threat:** a tapped guard shows where he can move and shoot.
5. **The grade serves the board.** On the tactical map the grain and black
   crush are lighter than on the street renders.

## 6. Faces (helmet rule, Duff Nov 13)
- **The movement shows faces; the regime never does.** Regime: full helmet,
  visor down, always. Movement: faces visible (bandanas, caps, scarves fine).
- A defecting guard takes his helmet off on screen. In dark endings your own
  people wear the visors. See `design.md`, "Helmets".
- Most emotion still lives in the **dialogue portraits** and the writing.

## 7. Motion
- Moves 0.12 s per tile (0.2 sneaking). Enemy turn about 1.5 s in total,
  skippable.
- Big moments (defection, broadcast airing, a death) get one beat of camera
  push-in, never more than a second.

## 8. How renders get checked
Before a visual change merges: real engine renders in `docs/renders/`, the
autoplay GIF for tactical changes, and the independent design review checks
them against sections 3–5 of this page.

## 9. AI art: locked prompt templates (Duff, Nov 13)
Use the same text every time and swap only the bracket, so every character looks
like one artist drew it. Spend detail where the camera is close: portraits and
woodcut first, unit sprites last (at 128 px detail is wasted; silhouette and
faction colour matter).

**Unit sprites: RETIRED** (Dec 23, 2026). Units are the painted 3D cast; don't make new sprites from this. Portraits get
redone from the 3D cast later. Kept for history (two views per character, front 3/4 and back 3/4, same reference image or
seed):
> Full-body character, three-quarter front view, standing, arms held slightly
> away from the body, legs slightly apart, feet visible. [CHARACTER: age, build,
> clothes, one signature detail]. Painterly HD-2D game sprite style, clean dark
> outline, soft cel shading, light from upper left, muted grounded colours with
> one strong accent colour. Plain flat light-grey background, no shadow on the
> ground, no text, nothing held in the hands.

Why: arms away and empty hands make the cutout split clean (and dodge the
weapon filter; guns stay code-drawn). One light direction and outline weight keep
the cast one family. A flat background makes the cut trivial.

Faction rules inside [CHARACTER]:
- Movement: street clothes, one red item (bandana, armband, scarf). Face visible.
- Regime: dark blue-grey riot gear, full helmet, visor down. No face, ever.
- Civilians: olive and brown, no red, no blue.

**Dialogue portraits** (do the whole cast in one sitting from the same reference;
make a cold regime-district and a warm liberated version of the main cast):
> Chest-up portrait, three-quarter view, looking just off camera. [CHARACTER +
> one emotion]. Painterly oil style, visible brush strokes, dramatic single light
> source from the side, deep shadow on the far side of the face, desaturated
> background of a night street. Documentary mood, not glamour. No text.

**Woodcut** (reports, posters, title, endings; leave lettering blank and set the
text in-engine so it can be edited and localized):
> Woodcut print, [SUBJECT], thick carved black lines on cream paper, two flat
> colours only: [red #9E1A14 for the movement / blue-grey #1A1F2B for the
> regime], hand-cut lettering space left blank, 1930s protest poster composition.

Order when Chaos unpauses: regime guard sheet first (one sheet covers every
guard), then Mara/Kesh/Teodor, then portraits. Get full-res files out of Canva
(the connector only returns 200 px previews).
