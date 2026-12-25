#!/bin/bash
# One Night in Port Varga (scripts/jam/), the browser build:  tools/jam_web.sh OUTDIR  -> OUTDIR/one-night-<sha>-web.zip + its SHA-256
# The same project with another front door: this copies the committed tree, gives the copy the short game's name (so its saves never
# meet the full game's) and first scene, leaves the campaign's pictures out of the pack, and exports. The full game's own files don't change.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; OUT="$(mkdir -p "$1" && cd "$1" && pwd)"; SHA="$(git -C "$ROOT" rev-parse --short=7 HEAD)"
TREE="$(mktemp -d)"; trap 'rm -rf "$TREE"' EXIT
git -C "$ROOT" archive HEAD | tar -xf - -C "$TREE"
[ -d "$ROOT/.godot" ] && cp -r "$ROOT/.godot" "$TREE/"
cd "$TREE"
python3 - <<'P'
import re
NAME = "One Night in Port Varga"
OUT = ["assets/polyhaven/*", "assets/animations/*", "assets/portraits/*", "assets/ui/story/*", "assets/ui/districts/*", "assets/ui/dossier/*", "assets/ui/opening/*",
    "assets/ui/woodcut/report_*", "assets/characters/meshy/*.glb", "assets/characters/meshy/*.png", "assets/characters/meshy/*.jpg", "assets/launcher/*",
    "assets/painted/permit_office/*", "assets/painted/lantern_march/*", "dialogue/*", "scenes/game.tscn", "scenes/render_test.tscn", "scenes/sprite_bake.tscn",
    "data/painted_permit_office.json", "data/painted_lantern_march.json"]
p = open("project.godot").read()
p, a = re.subn(r'config/name="[^"]*"', 'config/name="%s"' % NAME, p)
p, b = re.subn(r'run/main_scene="[^"]*"', 'run/main_scene="res://scenes/jam.tscn"', p)
e = open("export_presets.cfg").read()
at = e.index('name="Web"'); web, rest = e[:e.index("[preset.1]", at)], e[e.index("[preset.1]", at):]
web, c = re.subn(r'(exclude_filter="[^"]*)"', lambda m: m.group(1) + ", " + ", ".join(OUT) + '"', web)
web, d = re.subn(r"document\.title = '[^']*'", "document.title = '%s'" % NAME, web)
assert a == b == c == 1 and d >= 1, (a, b, c, d)
open("project.godot", "w").write(p); open("export_presets.cfg", "w").write(web + rest)
P
echo "$SHA one-night" > build.txt; echo "${BUILD:-1}" > build_code.txt; echo duffpowell-commits/chaosisthemotheroforder > repo.txt
timeout 300 godot --headless --path . --import >/dev/null 2>&1 || true
mkdir -p build/web; timeout 300 godot --headless --path . --export-release Web build/web/index.html > "$OUT/export.log" 2>&1 || { tail -20 "$OUT/export.log"; exit 1; }
! grep -E "SCRIPT ERROR|Parse Error" "$OUT/export.log" || exit 1
rm -rf "$OUT/web"; cp -r build/web "$OUT/web"
python3 - "$OUT" "$SHA" <<'P'
import hashlib, os, sys, zipfile
out, sha = sys.argv[1:]; f = "%s/one-night-%s-web.zip" % (out, sha); w = out + "/web"
with zipfile.ZipFile(f, "w", zipfile.ZIP_DEFLATED) as z:
    for n in sorted(os.listdir(w)): z.write(w + "/" + n, n)
print("pack %.1f MB, whole download %.1f MB zipped" % (os.path.getsize(w + "/index.pck") / 1e6, os.path.getsize(f) / 1e6))
print(hashlib.sha256(open(f, "rb").read()).hexdigest(), f)
P
