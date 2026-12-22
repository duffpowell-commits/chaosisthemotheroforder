"""The painted fight's cast: the same Meshy people, rebuilt light. python3 tools/painted/cast.py WHO WORKDIR
Reads WORKDIR/WHO.json + the game's own colour map (tools/painted/cast.gd -- dump), writes WHO_high/low/shadow.json and
WHO_high.png / WHO_low.png. Needs Blender as a module (pip install bpy). No Meshy credits: this only thins what is there.
The new bodies get their own UVs and their colour is baked across, because Meshy's atlas is hundreds of tiny islands
and thinning straight on top of it smears faces."""
import os, sys, json, numpy as np, bpy

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

who, work = sys.argv[1], sys.argv[2]
SRC = {"guard": "assets/characters/meshy/guard_Image_0.jpg"}.get(who, "assets/characters/meshy/%s_texture_0.png" % who)
SIZES = {"high": (9000, 1024), "low": (3600, 512), "shadow": (900, 0)}
d = json.load(open(f"{work}/{who}.json"))
V = np.array(d["v"], float).reshape(-1, 3); UV = np.array(d["uv"], float).reshape(-1, 2)
B = np.array(d["b"], int).reshape(-1, 4); W = np.array(d["w"], float).reshape(-1, 4); I = np.array(d["i"], int).reshape(-1, 3)
I = I[:, ::-1]                                   # Godot winds clockwise, Blender the other way
HEAD, HANDS = d["head"], d["hands"]

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 1
sc.view_settings.view_transform = "Raw" if "Raw" in [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else "Standard"


def obj(name, verts, faces):
    m = bpy.data.meshes.new(name); m.from_pydata(verts.tolist(), [], faces.tolist()); m.update()
    o = bpy.data.objects.new(name, m); sc.collection.objects.link(o); return o


def only(*objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[-1]


# what we copy the colour from
src = obj("src", V, I); uvl = src.data.uv_layers.new(name="uv")
uvl.data.foreach_set("uv", np.column_stack([UV[I.reshape(-1), 0], 1 - UV[I.reshape(-1), 1]]).ravel())
img = bpy.data.images.load(os.path.join(ROOT, SRC)); img.colorspace_settings.name = "Non-Color"
mat = bpy.data.materials.new("src"); mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear()
t = nt.nodes.new("ShaderNodeTexImage"); t.image = img
e = nt.nodes.new("ShaderNodeEmission"); o = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(t.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], o.inputs[0]); src.data.materials.append(mat)

# one closed skin: points that sit in the same place are one point
key, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True)
F = inv.reshape(-1)[I]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]

for kind, (tris, tex) in SIZES.items():
    ob = obj(kind, V[first], F)
    for b in range(24): ob.vertex_groups.new(name=str(b))
    thin = ob.vertex_groups.new(name="thin")     # faces and hands keep more than cloth does
    for i, s in enumerate(first):
        keep = 0.0
        for b, w in zip(B[s], W[s]):
            if w > 0: ob.vertex_groups[int(b)].add([i], float(w), "ADD")
            if b in HEAD: keep += w
            if b in HANDS: keep += w * 0.4
        thin.add([i], float(np.clip(1.0 - 0.75 * keep, 0.05, 1.0)), "REPLACE")
    only(ob)
    mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = tris / len(F); mod.use_collapse_triangulate = True
    if kind != "shadow": mod.vertex_group = "thin"; mod.vertex_group_factor = 1.0
    bpy.ops.object.modifier_apply(modifier="d")
    me = ob.data
    for p in me.polygons: p.use_smooth = True
    if tex:
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=1.2, island_margin=0.003); bpy.ops.object.mode_set(mode="OBJECT")
        im = bpy.data.images.new(kind, tex, tex, alpha=False); im.colorspace_settings.name = "Non-Color"
        m2 = bpy.data.materials.new(kind); m2.use_nodes = True
        n = m2.node_tree.nodes.new("ShaderNodeTexImage"); n.image = im; m2.node_tree.nodes.active = n; me.materials.append(m2)
        only(src, ob)
        bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=0.012, max_ray_distance=0.03, margin=8, use_clear=True)
        im.filepath_raw = f"{work}/{who}_{kind}.png"; im.file_format = "PNG"; im.save()
    # out, one row per corner, equal corners shared
    me.calc_loop_triangles()
    uv = me.uv_layers.active.data if tex else None
    rows, seen, idx = [], {}, []
    for lt in me.loop_triangles:
        for li in reversed(lt.loops):
            vi = me.loops[li].vertex_index; u = tuple(round(x, 5) for x in uv[li].uv) if uv else (0.0, 0.0)
            k = (vi, u)
            if k not in seen:
                seen[k] = len(rows); v = me.vertices[vi]
                g = sorted(((x.weight, x.group) for x in v.groups if x.group < 24), reverse=True)[:4]
                s = sum(x[0] for x in g) or 1.0; g += [(0.0, 0)] * (4 - len(g))
                rows.append((list(v.co), list(v.normal), [u[0], 1 - u[1]], [x[1] for x in g], [x[0] / s for x in g]))
            idx.append(seen[k])
    json.dump({"v": [c for r in rows for c in r[0]], "n": [c for r in rows for c in r[1]], "uv": [c for r in rows for c in r[2]],
               "b": [c for r in rows for c in r[3]], "w": [c for r in rows for c in r[4]], "i": idx}, open(f"{work}/{who}_{kind}.json", "w"))
    print("CAST", who, kind, len(idx) // 3, "triangles", len(rows), "points", tex)
