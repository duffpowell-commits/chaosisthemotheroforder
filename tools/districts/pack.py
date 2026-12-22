#!/usr/bin/env python3
"""Turns the photographs from shoot.gd and shoot_city.gd into the game's files.
python3 tools/districts/pack.py SHOTS_DIR [name-prefix ...]   (numpy, pillow)"""
import glob
import os
import sys
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ui", "districts")
os.makedirs(OUT, exist_ok=True)
for p in sorted(glob.glob(sys.argv[1] + "/*.png")):
    n = os.path.basename(p)[:-4]
    if len(sys.argv) > 2 and not any(n.startswith(a) for a in sys.argv[2:]):
        continue
    if n == "city_id":   # thirteen greys (nothing, then the twelve districts): stored as the district's number times 20
        a = np.array(Image.open(p).convert("L"))
        u = np.unique(a)
        assert len(u) == 13, u
        Image.fromarray((np.searchsorted(u, a) * 20).astype("uint8")).save(OUT + "/city_id.png", optimize=True)
        continue
    im = Image.open(p).convert("RGB")
    assert im.size == (1920, 864), (n, im.size)
    im.save(f"{OUT}/{n}.webp", quality=88, method=4)
    print(n, os.path.getsize(f"{OUT}/{n}.webp") // 1024, "KB")
