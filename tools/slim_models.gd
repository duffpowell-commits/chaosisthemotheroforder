extends SceneTree
## Lighter copies of the two heaviest street models, for the browser's 50 MB limit (docs/painted-look.md, "The other eleven
## fights"). The pole kit is 200,610 triangles and most of it is spare parts lying beside the poles; the barrier is 60,928 for a
## block of concrete. Keeps the three finished poles where they stood, thins what's left, and saves assets/polyhaven/slim/.
## godot --headless --path . --script tools/slim_models.gd

const JOBS := {"modular_electricity_poles": ["preset_", 0.12], "concrete_road_barrier": ["", 0.03]}


func _init() -> void:
	for m in JOBS:
		var root: Node3D = load("res://assets/polyhaven/models/%s/%s.gltf" % [m, m]).instantiate()
		var before := 0
		var after := 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			before += _tris(mi.mesh)
			if not str(mi.name).begins_with(JOBS[m][0]):
				mi.get_parent().remove_child(mi)
				mi.free()
				continue
			mi.mesh = _thin(mi.mesh, JOBS[m][1])
			after += _tris(mi.mesh)
		for n in root.find_children("*", "", true, false):
			n.owner = root
		var ps := PackedScene.new()
		ps.pack(root)
		var to := "res://assets/polyhaven/slim/%s.scn" % m
		ResourceSaver.save(ps, to, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles to %d, %d KB" % [m, before, after, FileAccess.get_size(to) / 1024])
		root.free()
	quit()


func _tris(mesh: Mesh) -> int:
	var n := 0
	for i in mesh.get_surface_count():
		n += mesh.surface_get_array_index_len(i) / 3
	return n


## The engine's own simplifier, the way it makes a model's far-away copies: the lightest one that keeps `share` of the triangles.
func _thin(mesh: Mesh, share: float) -> ArrayMesh:
	var im := ImporterMesh.new()
	for i in mesh.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i), [], {}, mesh.surface_get_material(i), "", 0)
	im.generate_lods(25, 60, [])
	var out := ArrayMesh.new()
	for i in im.get_surface_count():
		var a := im.get_surface_arrays(i)
		var pick: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var least := pick.size() * share
		for k in im.get_surface_lod_count(i):
			var lod := im.get_surface_lod_indices(i, k)
			if lod.size() >= least and lod.size() < pick.size():
				pick = lod
		# Only the corners still in use.
		var renum := {}
		var idx := PackedInt32Array()
		var keep := PackedInt32Array()
		for v in pick:
			if not renum.has(v):
				renum[v] = keep.size()
				keep.append(v)
			idx.append(renum[v])
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_INDEX] = idx
		for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]:
			if a[c] == null:
				continue
			var src = a[c]
			var dst = src.duplicate()
			var w := 4 if c == Mesh.ARRAY_TANGENT else 1
			dst.resize(keep.size() * w)
			for j in keep.size():
				for q in w:
					dst[j * w + q] = src[keep[j] * w + q]
			b[c] = dst
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		out.surface_set_material(out.get_surface_count() - 1, im.get_surface_material(i))
	return out
