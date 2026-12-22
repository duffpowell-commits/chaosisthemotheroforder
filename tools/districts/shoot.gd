extends Node3D
## Photographs the twelve districts as posters (tools/districts/places.py builds them):
##   xvfb-run -a -s "-screen 0 2000x1000x24" godot --path . --rendering-driver opengl3 res://tools/districts/shoot.tscn -- /tmp/places OUT_DIR [id ...]
## Two pictures each: ID_theirs.png (their fences, cameras, banners and guards) and ID_free.png (your flags and your people).
const LOOK := preload("res://scripts/ui/district_palette.gd").PALETTE
const CLIPS := ["idle", "walk", "run", "sneak"]
## Where the camera stands; h pushes the subject sideways so the page's own panels don't cover it.
const CAM := {
	"rail_yards": {"at": Vector3(-1.4, 2.2, 6.6), "to": Vector3(-0.6, 4.4, -12), "fov": 56.0, "h": 2.2, "sun": Vector3(-38, -42, 0)},
	"saltmarket": {"at": Vector3(1.0, 2.5, 6.8), "to": Vector3(0.1, 2.35, -4), "fov": 52.0, "h": 1.6, "sun": Vector3(-46, -36, 0)},
	"lantern_row": {"at": Vector3(0.5, 1.7, 6.2), "to": Vector3(0.0, 4.2, -6), "fov": 58.0, "h": 0.0, "sun": Vector3(-40, 30, 0)},
	"harbor_gate": {"at": Vector3(-1.0, 3.2, 8.6), "to": Vector3(-1.4, 4.2, -8), "fov": 54.0, "h": 1.2, "sun": Vector3(-40, 38, 0)},
	"foundry_flats": {"at": Vector3(0.2, 2.6, 7.4), "to": Vector3(-0.4, 5.2, -8), "fov": 58.0, "h": 2.2, "sun": Vector3(-34, 40, 0)},
	"chapel_hill": {"at": Vector3(0.6, 2.2, 9.0), "to": Vector3(-0.6, 9.2, -14), "fov": 60.0, "h": 2.6, "sun": Vector3(-42, 34, 0)},
	"brightwater": {"at": Vector3(0.0, 2.9, 17.0), "to": Vector3(0.0, 3.35, 0), "fov": 44.0, "h": 0.0, "sun": Vector3(-52, -28, 0)},
	"exchange": {"at": Vector3(1.2, 2.0, 8.4), "to": Vector3(-1.6, 9.0, -12), "fov": 58.0, "h": 2.6, "sun": Vector3(-46, 36, 0)},
	"northgate": {"at": Vector3(-0.6, 3.4, 8.8), "to": Vector3(-1.4, 6.0, -14), "fov": 54.0, "h": 1.0, "sun": Vector3(-44, -34, 0)},
	"broadcast_hill": {"at": Vector3(0.4, 2.0, 7.6), "to": Vector3(-1.4, 12.4, -20), "fov": 62.0, "h": 2.4, "sun": Vector3(-30, 44, 0)},
	"kell": {"at": Vector3(-0.4, 2.0, 7.8), "to": Vector3(-1.4, 6.8, -12), "fov": 58.0, "h": 1.6, "sun": Vector3(-40, -36, 0)},
	"continuity_square": {"at": Vector3(0.0, 1.8, 9.0), "to": Vector3(0.0, 9.6, -14), "fov": 62.0, "h": 1.8, "sun": Vector3(-44, 36, 0)},
}
## who, where, which way (0 faces us), clip, seconds into it. "theirs" and "free" swap; "both" always stand there.
const PEOPLE := {
	"rail_yards": {"both": [["teodor", Vector3(-2.7, 0, 0.6), 160.0, "idle", 0.3]], "theirs": [["guard", Vector3(-0.2, 0, -2.6), 20.0, "idle", 0.2], ["guard", Vector3(2.4, 0, -5.4), -30.0, "walk", 0.3], ["mara", Vector3(-1.7, 0, 1.0), 200.0, "idle", 1.1]],
		"free": [["mara", Vector3(-1.5, 0, 0.3), 210.0, "idle", 1.1], ["kesh", Vector3(0.4, 0, -2.4), 30.0, "walk", 0.5], ["duff", Vector3(2.0, 0, -4.6), -10.0, "walk", 0.2], ["teodor", Vector3(-0.6, 0, -7.0), 0.0, "walk", 0.8], ["mara", Vector3(3.0, 0, -8.0), -20.0, "walk", 0.4]]},
	"saltmarket": {"both": [["mara", Vector3(-1.5, 0, 0.2), -80.0, "idle", 0.4], ["kesh", Vector3(1.35, 0, -2.6), 100.0, "idle", 1.0], ["teodor", Vector3(-0.7, 0, -6.0), 20.0, "walk", 0.5]], "theirs": [["guard", Vector3(0.35, 0, -3.6), 10.0, "walk", 0.2]],
		"free": [["duff", Vector3(0.2, 0, -3.8), 0.0, "walk", 0.2], ["mara", Vector3(0.9, 0, -8.0), 0.0, "walk", 0.7], ["kesh", Vector3(-1.4, 0, -9.5), 160.0, "walk", 0.3], ["teodor", Vector3(1.4, 0, -5.4), 80.0, "idle", 0.8]]},
	"lantern_row": {"both": [["mara", Vector3(-0.9, 0, -1.6), 150.0, "walk", 0.3], ["kesh", Vector3(-0.1, 0, -1.9), 170.0, "walk", 0.8]], "theirs": [["guard", Vector3(1.0, 0, -4.2), 0.0, "idle", 0.2], ["guard", Vector3(-0.6, 0, -9.0), 0.0, "idle", 0.9]],
		"free": [["duff", Vector3(1.1, 0, -3.6), 10.0, "walk", 0.4], ["teodor", Vector3(0.5, 0, -6.0), 0.0, "walk", 0.1], ["mara", Vector3(-0.8, 0, -7.0), 10.0, "walk", 0.6], ["kesh", Vector3(1.2, 0, -8.5), -10.0, "walk", 0.9]]},
	"harbor_gate": {"both": [["kesh", Vector3(-3.0, 0.5, 2.2), 150.0, "idle", 0.7]], "theirs": [["guard", Vector3(1.6, 0.5, 2.4), 10.0, "idle", 0.2], ["guard", Vector3(4.6, 0.5, 3.4), -30.0, "idle", 0.9]],
		"free": [["mara", Vector3(0.6, 0.5, 1.6), -20.0, "walk", 0.3], ["teodor", Vector3(1.9, 0.5, 0.6), 0.0, "walk", 0.6], ["duff", Vector3(-1.2, 0.5, 0.2), 30.0, "walk", 0.2], ["mara", Vector3(3.9, 0.5, 2.9), -40.0, "idle", 0.5]]},
	"foundry_flats": {"both": [["teodor", Vector3(-3.6, 0, 0.2), 170.0, "idle", 0.4], ["duff", Vector3(3.3, 0, -4.6), -90.0, "idle", 0.8]], "theirs": [["guard", Vector3(-0.4, 0, -2.0), 0.0, "idle", 0.2]],
		"free": [["mara", Vector3(-2.4, 0, -0.4), 200.0, "idle", 0.9], ["kesh", Vector3(-0.4, 0, -2.6), 0.0, "walk", 0.4], ["teodor", Vector3(1.2, 0, -3.0), 0.0, "walk", 0.1]]},
	"chapel_hill": {"both": [["mara", Vector3(2.2, 0, -1.8), 20.0, "idle", 0.5], ["teodor", Vector3(0.2, 0, -3.0), 100.0, "idle", 0.3], ["kesh", Vector3(-0.9, 0, -3.4), 100.0, "idle", 1.2], ["duff", Vector3(-2.0, 0.35, -4.9), 110.0, "idle", 0.8], ["mara", Vector3(-2.6, 1.7, -7.7), 180.0, "walk", 0.4]], "theirs": [["guard", Vector3(-4.7, 0, -2.0), 20.0, "idle", 0.2], ["guard", Vector3(-1.2, 5.0, -15.2), 0.0, "idle", 0.7]],
		"free": [["kesh", Vector3(-3.4, 0.9, -6.1), 10.0, "walk", 0.5], ["teodor", Vector3(-1.6, 3.0, -10.2), 0.0, "walk", 0.7], ["duff", Vector3(3.9, 0, -1.6), -30.0, "idle", 0.2]]},
	"brightwater": {"both": [], "theirs": [["guard", Vector3(-1.5, 0, 1.2), 0.0, "idle", 0.2], ["guard", Vector3(1.7, 0, 1.0), 0.0, "idle", 0.8]], "free": [["mara", Vector3(-0.7, 0, 1.6), 0.0, "walk", 0.3], ["kesh", Vector3(0.6, 0, 0.8), 0.0, "walk", 0.7], ["duff", Vector3(1.6, 0, 2.2), -10.0, "walk", 0.1], ["teodor", Vector3(-1.8, 0, 2.6), 10.0, "walk", 0.5]]},
	"exchange": {"both": [["kesh", Vector3(2.9, 0, 0.6), 190.0, "idle", 0.4]], "theirs": [["guard", Vector3(-2.2, 0, -3.4), 0.0, "idle", 0.2], ["guard", Vector3(-6.2, 0, -3.2), 10.0, "idle", 0.9]],
		"free": [["mara", Vector3(-1.4, 0, -2.6), 0.0, "walk", 0.3], ["duff", Vector3(-3.0, 0, -3.8), 0.0, "walk", 0.6], ["teodor", Vector3(-5.2, 0, -2.6), 20.0, "walk", 0.1], ["kesh", Vector3(0.6, 0, -4.4), 0.0, "walk", 0.8]]},
	"northgate": {"both": [], "theirs": [["guard", Vector3(1.0, 0, 0.6), 0.0, "idle", 0.2], ["guard", Vector3(2.6, 0, 0.2), 0.0, "idle", 0.7], ["guard", Vector3(4.2, 0, -0.2), 0.0, "idle", 1.2], ["guard", Vector3(5.8, 0, -0.6), 0.0, "idle", 0.4]],
		"free": [["mara", Vector3(0.6, 0, 0.4), 0.0, "walk", 0.3], ["duff", Vector3(1.6, 0, -1.4), 0.0, "walk", 0.6], ["teodor", Vector3(-3.6, 0, -1.2), 30.0, "idle", 0.4], ["kesh", Vector3(-5.6, 0, -4.4), 10.0, "walk", 0.8]]},
	"broadcast_hill": {"both": [["duff", Vector3(-1.4, 0, 1.4), 180.0, "idle", 0.3]], "theirs": [["guard", Vector3(1.0, 0, -2.4), 0.0, "idle", 0.2]], "free": [["kesh", Vector3(-0.3, 0, 0.9), 190.0, "idle", 0.9], ["mara", Vector3(0.9, 0, -2.2), 0.0, "walk", 0.4], ["teodor", Vector3(-3.0, 0, -1.4), 20.0, "walk", 0.7]]},
	"kell": {"both": [["mara", Vector3(-1.9, 0, 1.6), 175.0, "idle", 0.4], ["teodor", Vector3(-3.0, 0, 1.2), 170.0, "idle", 1.0]], "theirs": [["guard", Vector3(-5.6, 0, -9.6), 0.0, "idle", 0.2], ["guard", Vector3(-0.4, 0, -9.6), 0.0, "idle", 0.8]],
		"free": [["kesh", Vector3(-2.4, 0, -4.4), 0.0, "walk", 0.3], ["duff", Vector3(-3.8, 0, -6.6), 0.0, "walk", 0.6], ["mara", Vector3(-1.6, 0, -8.4), 0.0, "walk", 0.1], ["teodor", Vector3(-3.2, 0, -10.0), 0.0, "walk", 0.9]]},
	"continuity_square": {"both": [["duff", Vector3(-0.9, 0, 2.6), 180.0, "idle", 0.4]], "theirs": [["guard", Vector3(-3.4, 0, -4.8), 0.0, "idle", 0.2], ["guard", Vector3(-1.2, 0, -4.8), 0.0, "idle", 0.7], ["guard", Vector3(1.2, 0, -4.8), 0.0, "idle", 1.1], ["guard", Vector3(3.4, 0, -4.8), 0.0, "idle", 0.5]],
		"free": [["mara", Vector3(-2.0, 0, 1.4), 170.0, "idle", 0.9], ["kesh", Vector3(0.9, 0, 0.6), 185.0, "idle", 0.2], ["teodor", Vector3(2.4, 0, -0.8), 170.0, "idle", 0.6], ["mara", Vector3(-3.6, 0, -1.8), 180.0, "walk", 0.3], ["duff", Vector3(3.6, 0, -3.4), 190.0, "walk", 0.6], ["kesh", Vector3(-1.6, 0, -4.4), 180.0, "walk", 0.1], ["teodor", Vector3(1.0, 0, -5.6), 180.0, "walk", 0.8]]},
}
var brush: ImageTexture
var lib: AnimationLibrary
const SIZE := Vector2i(1920, 864)   # a long phone's shape; a shorter screen crops the sides


func _paint(k: Dictionary, ground: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://tools/districts/place.gdshader")
	m.set_shader_parameter("brush", brush)
	m.set_shader_parameter("ground", ground)
	for u in ["paper", "ink", "accent", "far", "glow"]:
		var c := Color(k[u])
		m.set_shader_parameter(u, Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("haze", k.haze)
	m.set_shader_parameter("lift", k.lift)
	if not ground:
		var o := ShaderMaterial.new()
		o.shader = load("res://tools/districts/ink.gdshader")
		o.set_shader_parameter("w", 0.014)
		o.set_shader_parameter("col", Color(k.ink))
		m.next_pass = o
	return m


func _person(par: Node3D, w: Array, k: Dictionary) -> void:
	if lib == null:
		lib = AnimationLibrary.new()
		for c in CLIPS:
			lib.add_animation(c, load("res://assets/characters/meshy/clips/%s.res" % c))
	var o := Node3D.new()
	par.add_child(o)
	o.position = w[1]
	o.rotation_degrees.y = w[2]
	var b: Node3D = load("res://assets/characters/meshy/%s.glb" % w[0]).instantiate()
	o.add_child(b)
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var s := mi.get_active_material(i) as StandardMaterial3D
			var m := _paint(k, false)
			m.set_shader_parameter("has_tex", true)
			m.set_shader_parameter("tex", s.albedo_texture)
			m.set_shader_parameter("regime", w[0] == "guard")
			if k.has("people"):
				var c := Color(k.people)
				m.set_shader_parameter("paper", Vector3(c.r, c.g, c.b))
			mi.set_surface_override_material(i, m)
	var ap: AnimationPlayer = b.find_children("*", "AnimationPlayer", true, false)[0]
	ap.add_animation_library("c", lib)
	ap.play("c/" + str(w[3]))
	ap.seek(w[4], true)
	ap.pause()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://tools/districts/brush.png"))
	im.generate_mipmaps()
	brush = ImageTexture.create_from_image(im)
	DirAccess.make_dir_recursive_absolute(a[1])
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	vp.add_child(we)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	vp.add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 0.3
	for id in (a.slice(2) if a.size() > 2 else CAM.keys()):
		var k: Dictionary = LOOK[id]
		var c: Dictionary = CAM[id]
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file("%s/%s.glb" % [a[0], id], st)
		var n: Node3D = doc.generate_scene(st)
		vp.add_child(n)
		for mi in n.find_children("*", "", true, false):
			if mi is MeshInstance3D:
				mi.material_override = _paint(k, str(mi.name).begins_with("ground"))
		we.environment.background_color = Color(k.sky)
		cam.position = c.at
		cam.look_at(c.to)
		cam.fov = c.fov
		cam.h_offset = c.h
		sun.rotation_degrees = c.sun
		for state in ["theirs", "free"]:
			var crowd := Node3D.new()
			vp.add_child(crowd)
			for w in PEOPLE[id].both + PEOPLE[id][state]:
				_person(crowd, w, k)
			for mi in n.find_children("*", "", true, false):
				if str(mi.name).begins_with("theirs"):
					mi.visible = state == "theirs"
				elif str(mi.name).begins_with("free"):
					mi.visible = state == "free"
			for i in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [a[1], id, state])
			crowd.queue_free()
		n.queue_free()
		print("shot ", id)
	get_tree().quit()
