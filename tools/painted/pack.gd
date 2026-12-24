extends SceneTree
## Turns what tools/painted/yard.py wrote in /tmp/painted into the files the game loads:
##   godot --headless --path . --script tools/painted/pack.gd
## assets/painted/rail_yards/yard_high.res, yard_low.res, ground_lamps.png, ground_shade.png and
## data/painted_rail_yards.json (how much of each lamp reaches a person on every half tile, and the map it was built on).

const OUT := "res://assets/painted/rail_yards/"


func _init() -> void:
	var map := []
	for tier in ["high", "low"]:
		var f := FileAccess.open("/tmp/painted/yard_%s.bin" % tier, FileAccess.READ)
		var head: Dictionary = JSON.parse_string(f.get_line())
		map = head.map
		var n := int(head.v)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f.get_buffer(n * 12))
		a[Mesh.ARRAY_NORMAL] = _v3(f.get_buffer(n * 12))
		var col := PackedColorArray()
		var raw := f.get_buffer(n * 4)
		for i in n:
			col.append(Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3]))
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
		a[Mesh.ARRAY_TEX_UV] = _v2(f.get_buffer(n * 8))
		a[Mesh.ARRAY_TEX_UV2] = _v2(f.get_buffer(n * 8))
		var idx := f.get_buffer(int(head.i) * 4).to_int32_array()
		# Godot's front faces wind clockwise.
		for i in range(0, idx.size(), 3):
			var t := idx[i + 1]
			idx[i + 1] = idx[i + 2]
			idx[i + 2] = t
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		print(tier, " ", ResourceSaver.save(m, OUT + "yard_%s.res" % tier, ResourceSaver.FLAG_COMPRESS), " ", n, " verts ", idx.size() / 3, " tris")
	for p in ["ground_lamps.png", "ground_shade.png"]:
		DirAccess.copy_absolute("/tmp/painted/" + p, ProjectSettings.globalize_path(OUT + p))
	var probes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/painted/probes.json"))
	probes.rows = Marshalls.raw_to_base64(PackedByteArray(probes.rows))
	probes["map"] = map
	var o := FileAccess.open("res://data/painted_rail_yards.json", FileAccess.WRITE)
	o.store_string(JSON.stringify(probes, " ") + "\n")
	o.close()
	quit()


static func _v3(b: PackedByteArray) -> PackedVector3Array:
	var f := b.to_float32_array()
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return out


static func _v2(b: PackedByteArray) -> PackedVector2Array:
	var f := b.to_float32_array()
	var out := PackedVector2Array()
	out.resize(f.size() / 2)
	for i in out.size():
		out[i] = Vector2(f[i * 2], f[i * 2 + 1])
	return out
