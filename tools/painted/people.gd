extends SceneTree
## The light bodies as plain numbers, for tools/painted/people.py:
##   godot --headless --path . --script tools/painted/people.gd -- WORKDIR && python3 tools/painted/people.py WORKDIR
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for w in ["duff", "mara", "kesh", "teodor"]:
		var n: Node3D = load("res://assets/painted/cast/%s.scn" % w).instantiate()
		var sk: Skeleton3D = n.get_node("Armature/Skeleton3D")
		var skin: Skin = sk.get_node("body").skin
		var names := []
		for i in skin.get_bind_count():
			var b := str(skin.get_bind_name(i))
			names.append(b if b != "" else sk.get_bone_name(skin.get_bind_bone(i)))
		for k in ["high", "low"]:
			var a: Array = load("res://assets/painted/cast/%s_%s.res" % [w, k]).surface_get_arrays(0)
			var d := {"names": names, "v": [], "n": [], "uv": [], "b": Array(a[Mesh.ARRAY_BONES]), "w": Array(a[Mesh.ARRAY_WEIGHTS]), "i": Array(a[Mesh.ARRAY_INDEX])}
			for x: Vector3 in a[Mesh.ARRAY_VERTEX]:
				d.v.append([x.x, x.y, x.z])
			for x: Vector3 in a[Mesh.ARRAY_NORMAL]:
				d.n.append([x.x, x.y, x.z])
			for x: Vector2 in a[Mesh.ARRAY_TEX_UV]:
				d.uv.append([x.x, x.y])
			FileAccess.open("%s/%s_%s.json" % [dir, w, k], FileAccess.WRITE).store_string(JSON.stringify(d))
		n.free()
	quit()
