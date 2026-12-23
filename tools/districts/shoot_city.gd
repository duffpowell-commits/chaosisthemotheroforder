extends Node3D
## Photographs the city map four times: every district open, theirs and free, and a flat picture whose grey says which
## district each pixel belongs to. The game mixes the three by that one (shaders/district_map.gdshader), so any mix of
## free and held districts is drawn from the same four files. Also writes where each district's name plate goes.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/districts/shoot_city.tscn -- /tmp/places OUT_DIR
const SIZE := Vector2i(1920, 864)
var brush: ImageTexture


func _at(d: Dictionary) -> Vector3:
	return Vector3((d.pos[0] - 0.5) * 25.0, 0, (d.pos[1] - 0.5) * 17.0)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://tools/districts/brush.png"))
	im.generate_mipmaps()
	brush = ImageTexture.create_from_image(im)
	var ids: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/city.json")).districts
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("e9dcbd")
	vp.add_child(we)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(a[0] + "/city.glb", st)
	var n: Node3D = doc.generate_scene(st)
	vp.add_child(n)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 33
	cam.position = Vector3(-1.0, 18.5, 20.5)
	cam.look_at(Vector3(0.2, 0, 0.35))
	cam.h_offset = 3.45
	var sun := DirectionalLight3D.new()
	vp.add_child(sun)
	sun.rotation_degrees = Vector3(-42, -48, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 0.3
	var meshes: Array = n.find_children("*", "", true, false).filter(func(x): return x is MeshInstance3D)
	for state in ["open", "theirs", "free", "id"]:
		vp.msaa_3d = Viewport.MSAA_DISABLED if state == "id" else Viewport.MSAA_4X
		for mi: MeshInstance3D in meshes:
			var nm := str(mi.name)
			var land := nm == "land"
			var m := ShaderMaterial.new()
			m.shader = load("res://tools/districts/city.gdshader")
			m.set_shader_parameter("brush", brush)
			m.set_shader_parameter("map", true)
			m.set_shader_parameter("state", 3 if land else {"open": 0, "free": 1, "theirs": 2, "id": 0}[state])
			if nm.begins_with("flag_"):
				mi.visible = state in ["free", "id"]
			if state == "id":
				m.set_shader_parameter("flat_id", true)
				var idv := 0.0
				for i in ids.size():
					if nm.ends_with("_" + str(ids[i].id)):
						idv = (i + 1) / 13.0
				m.set_shader_parameter("idv", idv)
			elif not land:
				var o := ShaderMaterial.new()
				o.shader = load("res://tools/districts/ink.gdshader")
				o.set_shader_parameter("w", 0.022)
				m.next_pass = o
			mi.material_override = m
		if state == "id":
			we.environment.background_color = Color.BLACK
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/city_%s.png" % [a[1], state])
		print("shot city ", state)
	var plates := {}
	for d in ids:
		var q := cam.unproject_position(_at(d) + Vector3(0, 0, 1.95))
		plates[d.id] = [snappedf(q.x / SIZE.x, 0.0001), snappedf(q.y / SIZE.y, 0.0001)]
	print("PLATES ", JSON.stringify(plates))
	get_tree().quit()
