extends SceneTree
## The painted fight's cast, in two halves round tools/painted/cast.py:
##   godot --headless --path . --script tools/painted/cast.gd -- dump WORKDIR     the Meshy bodies as plain numbers
##   for w in duff mara kesh teodor guard; do python3 tools/painted/cast.py $w WORKDIR; done
##   godot --headless --path . --script tools/painted/cast.gd -- pack WORKDIR     the light bodies into assets/painted/cast/
const WHO := ["duff", "mara", "kesh", "teodor", "guard"]
const OUT := "res://assets/painted/cast/"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(OUT)
	for w in WHO:
		if a[0] == "dump":
			_dump(w, a[1])
		else:
			_pack(w, a[1])
	quit()


func _body(w: String) -> Array:
	var n: Node3D = (load("res://assets/characters/meshy/%s.glb" % w) as PackedScene).instantiate()
	return [n, n.get_node("Armature/Skeleton3D"), n.get_node("Armature/Skeleton3D/char1")]


func _dump(w: String, dir: String) -> void:
	var b := _body(w)
	var mi: MeshInstance3D = b[2]
	var a := mi.mesh.surface_get_arrays(0)
	var d := {"v": [], "uv": [], "b": Array(a[Mesh.ARRAY_BONES]), "w": Array(a[Mesh.ARRAY_WEIGHTS]), "i": Array(a[Mesh.ARRAY_INDEX]), "head": [], "hands": []}
	for x: Vector3 in a[Mesh.ARRAY_VERTEX]:
		d.v.append_array([x.x, x.y, x.z])
	for x: Vector2 in a[Mesh.ARRAY_TEX_UV]:
		d.uv.append_array([x.x, x.y])
	for i in mi.skin.get_bind_count():   # weights point at binds, not bones
		var bone: String = mi.skin.get_bind_name(i)
		if bone == "":
			bone = b[1].get_bone_name(mi.skin.get_bind_bone(i))
		if "ead" in bone or "eck" in bone:
			d.head.append(i)
		elif "Hand" in bone:
			d.hands.append(i)
	FileAccess.open("%s/%s.json" % [dir, w], FileAccess.WRITE).store_string(JSON.stringify(d))
	print("DUMP ", w, " head ", d.head, " hands ", d.hands)
	b[0].free()


func _mesh(path: String) -> ArrayMesh:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in range(0, d.v.size(), 3):
		v.append(Vector3(d.v[i], d.v[i + 1], d.v[i + 2]))
		n.append(Vector3(d.n[i], d.n[i + 1], d.n[i + 2]))
	for i in range(0, d.uv.size(), 2):
		uv.append(Vector2(d.uv[i], d.uv[i + 1]))
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_BONES] = PackedInt32Array(d.b)
	a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(d.w)
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(d.i)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## The Meshy scene with its body swapped for ours: same skeleton, same skin, none of its textures.
func _pack(w: String, dir: String) -> void:
	for k in ["high", "low"]:
		DirAccess.copy_absolute("%s/%s_%s.png" % [dir, w, k], ProjectSettings.globalize_path(OUT + "%s_%s.png" % [w, k]))
		ResourceSaver.save(_mesh("%s/%s_%s.json" % [dir, w, k]), OUT + "%s_%s.res" % [w, k], ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(_mesh("%s/%s_shadow.json" % [dir, w]), OUT + "%s_shadow.res" % w, ResourceSaver.FLAG_COMPRESS)
	var b := _body(w)
	b[2].mesh = null
	for ap: AnimationPlayer in b[0].find_children("*", "AnimationPlayer", true, false):
		for l in ap.get_animation_library_list():
			ap.remove_animation_library(l)
	var skel: Skeleton3D = b[1]
	b[2].name = "body"
	b[2].skin = b[2].skin.duplicate()
	var out := _copy(b[0], null)
	var ps := PackedScene.new()
	ps.pack(out)
	ResourceSaver.save(ps, OUT + w + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("PACK ", w, " bones ", skel.get_bone_count(), " deps ", ResourceLoader.get_dependencies(OUT + w + ".scn"))


## A plain copy that doesn't inherit from the .glb (an inherited scene would still load every texture in it).
func _copy(n: Node, root: Node) -> Node:
	var c := n.duplicate(0)
	c.scene_file_path = ""
	_own(c, c)
	return c


func _own(n: Node, root: Node) -> void:
	for k in n.get_children():
		k.owner = root
		_own(k, root)
