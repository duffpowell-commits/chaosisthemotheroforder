# The district pages' pictures

Every district is a small 3D diorama built in code, photographed twice as a poster: once with the regime's fences, cameras and guards, once with your flags and your people. Nothing here ships (`tools/*` is out of every export); the game loads only `assets/ui/districts`.

| File | What it does |
|---|---|
| `kit.py`, `places.py` | Build the twelve places as meshes. A vertex colour is a role (paper, accent, ours, theirs), not a colour. |
| `shoot.gd` / `.tscn` | Photographs them with `place.gdshader`: one light, each district's inks from `scripts/ui/district_palette.gd`. |
| `city.py`, `shoot_city.gd` / `.tscn` | The city map: every district open, theirs, free, and one flat picture saying which district each pixel is. |
| `faces.py` | Cuts the painted portraits into one-ink woodcut heads. |
| `pack.py` | Photographs to `assets/ui/districts`. |
| `pages.gd` | Pictures of the finished pages, for looking at. |

Rebuild everything (needs numpy, pillow, trimesh, embreex; about two minutes):

```sh
python3 tools/districts/places.py /tmp/places && python3 tools/districts/city.py /tmp/places
xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/districts/shoot.tscn -- /tmp/places /tmp/shots
xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/districts/shoot_city.tscn -- /tmp/places /tmp/shots
python3 tools/districts/pack.py /tmp/shots && python3 tools/districts/faces.py
python3 tools/texture_policy.py && godot --headless --path . --import
```

If the city's camera moves, copy the `PLATES` line `shoot_city.gd` prints into `scripts/ui/district_page.gd`.
