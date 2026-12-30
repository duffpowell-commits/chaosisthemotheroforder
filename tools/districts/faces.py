#!/usr/bin/env python3
"""Cuts the painted portraits into one-ink woodcut heads for the district pages (Dec 22, 2026): black is ink, the rest is
see-through, so a page prints them in its own ink on its own paper.  python3 tools/districts/faces.py  (numpy, pillow)"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
SRC = {  # name: (portrait, centre x, centre y, half width) in fractions of the picture
    "duff_neutral_warm": (.5, .30, .24), "mara_calm_warm": (.5, .30, .24), "kesh_suspicious_warm": (.5, .30, .24), "teodor_guarded_warm": (.5, .30, .24),
    "mara_worried_warm": (.5, .30, .24), "kesh_scared_warm": (.5, .30, .24), "teodor_betrayed_cold": (.5, .30, .24), "mara_calm_cold": (.5, .30, .24), "duff_tired_cold": (.5, .30, .24),
    "ilse_cold": (.50, .285, .27), "dov_cold": (.48, .28, .27), "renata_cold": (.51, .28, .27), "sami_cold": (.48, .275, .27), "oren_cold": (.44, .27, .26),
    "lida_cold": (.50, .275, .27), "pell_cold": (.49, .275, .27), "yusra_cold": (.49, .275, .27),
    "brisa_cold": (.50, .28, .27), "reyk_cold": (.48, .28, .27), "pryce_hall_cold": (.49, .30, .27),
    "juno_cold": (.51, .28, .29), "corvina_cold": (.53, .28, .28)}
N, OUT = 640, 192
def cut(name, box):
    im = Image.open(f"{ROOT}/assets/portraits/{name}.png").convert("RGB"); w, h = im.size; cx, cy, r = box; r *= w
    im = im.crop((int(cx*w-r), int(cy*h-r), int(cx*w+r), int(cy*h+r))).resize((N, N), Image.LANCZOS)
    a = np.asarray(im, float)/255; g = a@[.3, .59, .11]
    blur = lambda x, s: np.asarray(Image.fromarray((np.clip(x, 0, 1)*255).astype("uint8")).filter(ImageFilter.GaussianBlur(s)), float)/255
    g = blur(g, 2.2); lo, hi = np.percentile(g, [4, 97]); g = np.clip((g-lo)/(hi-lo), 0, 1)**.72
    d = g-blur(g, 34)                                   # features stand out from the light around them
    v = np.clip(g*.72+.16+d*1.5, 0, 1)
    y, x = np.mgrid[0:N, 0:N]; wob = 5*np.sin(x/37.)+4*np.sin(y/29.)
    t = np.abs(((y*.92+x*.38+wob)/13.5) % 1-.5)*2      # the cut lines: thick where it is dark, gone where it is light
    k = np.clip((t*.62+.12-v)/.10+.5, 0, 1); k = np.maximum(k, np.clip((.27-v)/.06+.5, 0, 1)); k *= np.clip((.80-v)/.05, 0, 1)
    ink = Image.fromarray((k*255).astype("uint8")).resize((OUT, OUT), Image.LANCZOS)
    o = Image.new("RGBA", (OUT, OUT), (255, 255, 255, 0)); o.putalpha(ink); return o
if __name__ == "__main__":   # names after it: only those
    os.makedirs(f"{ROOT}/assets/ui/districts/faces", exist_ok=True)
    for n, b in SRC.items():
        if sys.argv[1:] and n not in sys.argv[1:]: continue
        cut(n, b).save(f"{ROOT}/assets/ui/districts/faces/{n}.png", optimize=True)
