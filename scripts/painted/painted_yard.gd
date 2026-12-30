extends RefCounted
## The painted look for a fight (Duff, Dec 22, 2026: "Painted"; docs/painted-look.md). Holds the hand-built yard, the
## light that was baked for it, and the paint on everyone who stands in it. The rules never see any of this.
## No engine light and no shadow map: tools/painted/yard.py worked out what every lamp reaches, one number per group of
## lamps, so turning the north lamps off is one uniform and an old phone draws the same picture as a new one.

const CAST := "res://assets/painted/cast/"
const WARM := Vector3(1.45, 0.86, 0.42)
const COLD := Vector3(0.92, 1.12, 1.38)
const MOON_DIR := Vector3(0.45, 0.78, 0.43)
const LAMP_S := Vector3(-5.2, 4.55, 1.2)
const LAMP_N := Vector3(-5.2, 4.55, -6.6)
const LAMP_C := Vector3(5.4, 5.1, -4.4)

## The painted yards, by mission. `dir`: its folder in assets/painted and the end of its data/painted_*.json. `lit`: the lit thing
## at the north end that people there turn a side to. `halos`: [where, colour, size, goes out with the north lamps].
## `ground`: what the shader lays (0 gravel and tracks, 1 cobbles, 2 a paved road through setts), then its two stone colours.
const AMBER := Color(1.0, 0.70, 0.36)
const LAMP_HALOS := [[Vector3(-5.2, 4.62, 1.2), AMBER, 0.8, false], [Vector3(-5.2, 4.62, -6.6), AMBER, 0.8, true], [Vector3(5.4, 5.2, -4.4), Color(0.72, 0.87, 1.0), 1.0, true]]
const PLACES := {
	"signal_box": {"dir": "rail_yards", "lit": Vector3(0.5, 2.55, -6.75), "halos": [[Vector3(0.5, 2.4, -7.4), Color(1.0, 0.64, 0.32), 2.0, true]], "fence": true},
	"permit_office": {"dir": "permit_office", "lit": Vector3(-0.5, 1.6, -8.2), "ground": [1.0, Vector3(0.115, 0.108, 0.098), Vector3(0.082, 0.088, 0.096)],
		"halos": [[Vector3(-0.5, 1.5, -8.5), Color(1.0, 0.66, 0.34), 1.6, true], [Vector3(-1.0, 1.9, -2.2), AMBER, 1.0, false], [Vector3(-5.0, 1.9, -6.3), AMBER, 1.0, true], [Vector3(4.0, 1.9, -6.3), AMBER, 1.0, true]]},
	"lantern_march": {"dir": "lantern_march", "lit": Vector3(-0.5, 4.4, -9.8), "ground": [2.0, Vector3(0.112, 0.100, 0.106), Vector3(0.080, 0.080, 0.090)],
		"halos": [[Vector3(5.0, 1.9, 1.0), Color(1.0, 0.58, 0.26), 1.2, false], [Vector3(5.0, 1.9, -6.0), Color(1.0, 0.58, 0.26), 1.2, true], [Vector3(-0.5, 8.7, -14.2), Color(1.0, 0.80, 0.48), 2.6, true]]},
	"customs_shed": {"dir": "customs_shed", "lit": Vector3(-0.5, 1.6, -10.4), "ground": [2.0, Vector3(0.100, 0.104, 0.110), Vector3(0.070, 0.076, 0.086)],
		"halos": [[Vector3(-3.5, 1.15, 3.0), Color(1.0, 0.55, 0.22), 1.6, false], [Vector3(-1.22, 1.05, -10.4), Color(1.0, 0.93, 0.76), 1.5, false], [Vector3(0.22, 1.05, -10.4), Color(1.0, 0.93, 0.76), 1.5, false], [Vector3(2.0, 1.6, -10.0), AMBER, 1.2, true]]},
	"foundry_gate": {"dir": "foundry_gate", "lit": Vector3(-0.5, 1.6, -11.6), "ground": [1.0, Vector3(0.112, 0.100, 0.094), Vector3(0.076, 0.070, 0.070)],
		"halos": [[Vector3(-2.5, 1.15, 3.0), Color(1.0, 0.55, 0.22), 1.6, false], [Vector3(-1.45, 1.1, -12.3), Color(1.0, 0.46, 0.16), 1.7, true], [Vector3(0.45, 1.1, -12.3), Color(1.0, 0.46, 0.16), 1.7, true]]},
	"sanctuary": {"dir": "sanctuary", "lit": Vector3(-0.5, 1.6, -8.4), "ground": [1.0, Vector3(0.122, 0.116, 0.104), Vector3(0.088, 0.092, 0.094)],
		"halos": [[Vector3(-0.5, 1.6, -8.6), AMBER, 1.6, true], [Vector3(-0.5, 5.6, -9.4), AMBER, 1.6, true], [Vector3(-4.0, 1.1, -6.4), AMBER, 1.3, true], [Vector3(4.0, 1.1, -6.4), AMBER, 1.3, true],
			[Vector3(-6.0, 1.1, -1.4), AMBER, 1.3, false], [Vector3(5.0, 1.1, -1.4), AMBER, 1.3, false], [Vector3(-3.0, 1.1, 1.6), AMBER, 1.3, false]]},
	"garden_party": {"dir": "garden_party", "lit": Vector3(3.5, 1.4, -6.6), "ground": [3.0, Vector3(0.150, 0.138, 0.118), Vector3(0.122, 0.114, 0.100)],
		"halos": [[Vector3(3.5, 1.5, -6.9), Color(0.72, 0.86, 1.0), 1.4, true], [Vector3(-4.0, 1.5, -4.2), AMBER, 1.3, true], [Vector3(-5.0, 1.5, 2.9), AMBER, 1.3, false]]},
	"ledger_room": {"dir": "ledger_room", "lit": Vector3(-0.5, 1.5, -7.6), "ground": [3.0, Vector3(0.136, 0.122, 0.100), Vector3(0.092, 0.080, 0.070)], "indoors": true,
		"halos": [[Vector3(-0.5, 1.5, -8.1), AMBER, 1.3, true], [Vector3(-7.4, 2.8, -7.1), AMBER, 1.2, true], [Vector3(-7.4, 2.8, 0.4), AMBER, 1.2, false]]},
	"motor_pool": {"dir": "motor_pool", "lit": Vector3(0.5, 1.6, -8.4), "ground": [4.0, Vector3(0.104, 0.104, 0.104), Vector3(0.090, 0.090, 0.092)],
		"halos": [[Vector3(-4.0, 3.35, -10.6), AMBER, 1.6, true], [Vector3(0.0, 3.35, -10.6), AMBER, 1.6, true], [Vector3(4.0, 3.35, -10.6), AMBER, 1.6, true],
			[Vector3(-4.0, 2.1, -7.6), Color(0.36, 0.58, 1.0), 1.7, true], [Vector3(4.0, 2.1, -7.6), Color(0.36, 0.58, 1.0), 1.7, true]]},
	"dead_air": {"dir": "dead_air", "lit": Vector3(-0.5, 1.5, -7.6), "ground": [3.0, Vector3(0.086, 0.094, 0.112), Vector3(0.074, 0.082, 0.100)], "indoors": true,
		"halos": [[Vector3(-0.5, 4.9, -10.0), Color(1.0, 0.95, 0.82), 2.4, true], [Vector3(-6.9, 4.3, -11.0), Color(1.0, 0.26, 0.18), 1.5, true], [Vector3(6.4, 4.3, -11.0), Color(1.0, 0.26, 0.18), 1.5, true]]},
	"kell_gate": {"dir": "kell_gate", "lit": Vector3(-1.5, 1.6, -7.6), "ground": [4.0, Vector3(0.112, 0.112, 0.112), Vector3(0.092, 0.094, 0.098)],
		"halos": [[Vector3(-1.5, 1.6, -7.9), AMBER, 1.3, true], [Vector3(-7.6, 5.95, -9.9), Color(0.80, 0.92, 1.0), 2.4, true], [Vector3(7.6, 5.95, -9.9), Color(0.80, 0.92, 1.0), 2.4, true]]},
	"the_square": {"dir": "the_square", "lit": Vector3(0.0, 1.9, -10.0), "ground": [1.0, Vector3(0.122, 0.114, 0.104), Vector3(0.088, 0.090, 0.096)],
		"halos": [[Vector3(-4.0, 1.6, -10.6), AMBER, 2.0, true], [Vector3(0.0, 1.6, -10.4), AMBER, 2.0, true], [Vector3(4.0, 1.6, -10.6), AMBER, 2.0, true], [Vector3(-8.4, 1.9, -0.5), AMBER, 1.8, false], [Vector3(8.4, 1.9, 0.5), AMBER, 1.8, false]]},
}

static var _probes := {}   # by folder

var place := {}
var data := {}       # this yard's probes

var low := false
var on := Vector2.ONE
var yard_mat: ShaderMaterial
var yard_node: MeshInstance3D
var ground_mat: ShaderMaterial
var people := {}          # Node3D -> {"kind", "skin": MeshInstance3D, "mat", "cast": ShaderMaterial, "at": Vector3}
var hand_parts: Array[MeshInstance3D] = []
var hand_batch := MultiMesh.new()
const HANDS := 64   # room for everyone's from the start: making room when reinforcements walk in hands the card a new, unfilled buffer mid-fight
var halos := []           # [Sprite3D, north?]
var _flash_tw: Tween


## Which missions have a painted yard. The map it was built on has to be the map the rules play on.
static func covers(mission_id: String) -> bool:
	return PLACES.has(mission_id) and FileAccess.file_exists("res://data/painted_%s.json" % PLACES[mission_id].dir)


static func probes(mission_id := "signal_box") -> Dictionary:
	var dir: String = PLACES[mission_id].dir
	if not _probes.has(dir):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/painted_%s.json" % dir))
		d["bytes"] = Marshalls.base64_to_raw(str(d.rows))
		_probes[dir] = d
	return _probes[dir]


func _dir() -> String:
	return "res://assets/painted/%s/" % place.dir


func build(parent: Node3D, light: bool, mission_id := "signal_box") -> void:
	low = light
	place = PLACES[mission_id]
	# All hand props share a box and matte material. Follow their animated
	# attachments at pre-draw so idle and moving hands use the current pose.
	var hands := MultiMeshInstance3D.new()
	hand_batch.transform_format = MultiMesh.TRANSFORM_3D
	hand_batch.mesh = BoxMesh.new()
	_hand_room(HANDS)
	hands.multimesh = hand_batch
	hands.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var matte := StandardMaterial3D.new()
	matte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matte.albedo_color = Color(0.045, 0.045, 0.05)
	hands.material_override = matte
	parent.add_child(hands)
	RenderingServer.frame_pre_draw.connect(_sync_hands)
	hands.tree_exiting.connect(func(): RenderingServer.frame_pre_draw.disconnect(_sync_hands), CONNECT_ONE_SHOT)
	data = probes(mission_id)
	var brush: Texture2D = load("res://assets/painted/brush.png")
	yard_mat = ShaderMaterial.new()
	yard_mat.shader = load("res://shaders/painted/yard.gdshader")
	yard_mat.set_shader_parameter("brush", brush)
	var y := MeshInstance3D.new()
	y.name = "PaintedYard"
	y.mesh = load(_dir() + ("yard_low.res" if low else "yard_high.res"))
	y.material_override = yard_mat
	y.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(y)
	yard_node = y
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://shaders/painted/ground.gdshader")
	ground_mat.set_shader_parameter("brush", brush)
	ground_mat.set_shader_parameter("lamps_tex", load(_dir() + "ground_lamps.png"))
	ground_mat.set_shader_parameter("shade_tex", load(_dir() + "ground_shade.png"))
	if place.has("ground"):
		ground_mat.set_shader_parameter("paving", place.ground[0])
		ground_mat.set_shader_parameter("stone_a", place.ground[1])
		ground_mat.set_shader_parameter("stone_b", place.ground[2])
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	g.mesh = pm
	g.position = Vector3(3, 0, -8)
	g.material_override = ground_mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(g)
	if place.get("fence", false):
		_fence(parent)
	for h in LAMP_HALOS + place.halos:
		_halo(parent, h[0], h[1], h[2], h[3])


func _fence(parent: Node3D) -> void:
	var f := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(30, 1.75)
	f.mesh = qm
	f.position = Vector3(7.45, 1.55, -10)
	f.rotation_degrees.y = -90
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/painted/fence.gdshader")
	f.material_override = fm
	parent.add_child(f)


## GRAPHICS LOW, turned on or off in the middle of a fight: the lighter yard and lighter bodies. Same picture.
func set_low(light: bool) -> void:
	if light == low or yard_node == null:
		return
	low = light
	yard_node.mesh = load(_dir() + ("yard_low.res" if low else "yard_high.res"))
	if march != null:
		march.mesh = load(_dir() + ("march_low.res" if low else "march_high.res"))
	for n in people:
		if is_instance_valid(n):
			_weigh(people[n])


func _halo(parent: Node3D, at: Vector3, c: Color, size: float, north: bool) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(c, 0.42))
	g.set_color(1, Color(c, 0.0))
	g.add_point(0.35, Color(c, 0.11))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	var s := Sprite3D.new()
	s.texture = t
	s.pixel_size = size / 64.0
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.position = at
	parent.add_child(s)
	halos.append([s, north])


## Someone's light body (tools/painted/cast.py): the skeleton and clips of the Meshy one, a third of the triangles, one picture.
static func body(kind: String) -> Node3D:
	var n: Node3D = (load(CAST + kind + ".scn") as PackedScene).instantiate()
	n.set_meta("kind", kind)
	return n


## Paints someone the fight has just put in the yard (render_test.gd _meshy_person): their own colours, our light, and a
## second, rougher body that lies on the ground as their shadow.
## `look`: whose picture goes on that body (tools/painted/people.py); "" = its own.
func dress(n: Node3D, regime: bool, tint: Color, look := "") -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh is BoxMesh:   # the pistol
			mi.layers = 0
			hand_parts.append(mi)
	var b: Node3D = n.get_node("Body")
	var skin: MeshInstance3D = b.get_node("Armature/Skeleton3D/body")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/painted/person.gdshader")
	m.set_shader_parameter("brush", load("res://assets/painted/brush.png"))
	m.set_shader_parameter("tint", tint * (1.15 if regime else 0.95))
	m.set_shader_parameter("desat", 0.35 if regime else 0.0)
	m.set_shader_parameter("edge", 1.5 if regime else 0.55)
	m.set_shader_parameter("torch", 0.75 if regime else 0.0)
	skin.material_override = m
	var shade := MeshInstance3D.new()
	shade.name = "shade"
	shade.mesh = load(CAST + str(b.get_meta("kind")) + "_shadow.res")
	shade.skin = skin.skin
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := ShaderMaterial.new()
	c.shader = load("res://shaders/painted/cast.gdshader")
	shade.material_override = c
	shade.extra_cull_margin = 4.0   # it lies further out than the body it is made of
	skin.get_parent().add_child(shade)
	shade.skeleton = NodePath("..")
	# And a third time, flat blue or red, only where a container hides them: five guards have to be five guards.
	var ghost := MeshInstance3D.new()
	ghost.name = "ghost"
	ghost.mesh = shade.mesh
	ghost.skin = skin.skin
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gh := ShaderMaterial.new()
	gh.shader = load("res://shaders/painted/ghost.gdshader")
	gh.set_shader_parameter("side", Vector3(0.42, 0.68, 1.0) if regime else Vector3(0.93, 0.33, 0.24))
	ghost.material_override = gh
	skin.get_parent().add_child(ghost)
	ghost.skeleton = NodePath("..")
	people[n] = {"kind": str(b.get_meta("kind")), "face": look if look != "" else str(b.get_meta("kind")), "skin": skin, "mat": m, "cast": c, "at": Vector3.INF, "look": Vector3.ZERO}
	_weigh(people[n])


func _hand_room(n: int) -> void:
	hand_batch.instance_count = n
	hand_batch.visible_instance_count = 0
	for i in n:
		hand_batch.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _sync_hands() -> void:
	if hand_parts.size() > hand_batch.instance_count:
		_hand_room(hand_parts.size() * 2)
	var count := 0
	for part in hand_parts:
		if is_instance_valid(part) and part.is_visible_in_tree():
			hand_batch.set_instance_transform(count, part.global_transform.scaled_local(part.mesh.size))
			count += 1
	hand_batch.visible_instance_count = count


## The heavier or the lighter body, and its picture.
func _weigh(e: Dictionary) -> void:
	var weight := "_low" if low else "_high"
	e.skin.mesh = load(CAST + e.kind + weight + ".res")
	e.mat.set_shader_parameter("tex", load(CAST + e.face + weight + ".png"))


## Every frame, for whoever moved: which lamps reach them here, and which way their shadow falls.
func light_people() -> void:
	for n in people.keys():
		if not is_instance_valid(n):
			people.erase(n)
			continue
		var p: Vector3 = n.global_position
		var look: Vector3 = -n.global_basis.z.normalized()
		if look != people[n].look:
			people[n].look = look
			people[n].mat.set_shader_parameter("look", look)
		if p.distance_squared_to(people[n].at) < 0.0004:
			continue
		people[n].at = p
		_light(people[n], p)


func _light(e: Dictionary, p: Vector3) -> void:
	var r := _reach_in(data, p)
	var chest := p + Vector3(0, 1.35, 0)
	# The north group is a lamp and a lit window: lean toward whichever is nearer.
	var a := LAMP_N - chest
	var b: Vector3 = place.lit - chest
	var north := (a.normalized() / maxf(a.length_squared(), 1.0) + b.normalized() * 0.5 / maxf(b.length_squared(), 1.0)).normalized()
	var south := (LAMP_S - chest).normalized()
	var cold := (LAMP_C - chest).normalized()
	var dir := MOON_DIR * (r.w * 0.45) + south * r.x * on.x * 1.5 + north * r.y * on.y * 1.4 + cold * r.z * on.y * 1.3 + Vector3(0, 0.05, 0)
	dir = dir.normalized()
	var m: ShaderMaterial = e.mat
	m.set_shader_parameter("dir_ws", south)
	m.set_shader_parameter("dir_wn", north)
	m.set_shader_parameter("dir_c", cold)
	m.set_shader_parameter("reach", Vector4(r.x * on.x, r.y * on.y, r.z * on.y, r.w))
	e.cast.set_shader_parameter("dir", dir)
	e.cast.set_shader_parameter("ground", p.y)


## How much of each lamp group reaches chest height at `p` (south, north, cold, moon), from the baked half-tile grid.
static func reach(p: Vector3) -> Vector4:
	return _reach_in(probes(), p)


static func _reach_in(d: Dictionary, p: Vector3) -> Vector4:
	var n := int(d.n)
	var by: PackedByteArray = d.bytes
	var gx := clampf((p.x - float(d.x0)) / float(d.step), 0.0, n - 1.001)
	var gz := clampf((p.z - float(d.z0)) / float(d.step), 0.0, n - 1.001)
	var x := int(gx)
	var z := int(gz)
	var out := Vector4.ZERO
	for c in [[x, z, (1.0 - gx + x) * (1.0 - gz + z)], [x + 1, z, (gx - x) * (1.0 - gz + z)], [x, z + 1, (1.0 - gx + x) * (gz - z)], [x + 1, z + 1, (gx - x) * (gz - z)]]:
		var i: int = (c[1] * n + c[0]) * 4
		out += Vector4(by[i], by[i + 1], by[i + 2], by[i + 3]) * (float(c[2]) * float(d.scale) / 255.0)
	return out


## Lights out: the north lamps, the cabin and the cold lamp go; the south lamp stays.
func north_lamps(lit: bool) -> void:
	var to := Vector2(1.0, 1.0 if lit else 0.04)
	if to == on:
		return
	on = to
	yard_mat.set_shader_parameter("on", on)
	ground_mat.set_shader_parameter("on", on)
	for h in halos:
		h[0].visible = lit or not h[1]
	for n in people:
		people[n].at = Vector3.INF


## A guard's torch: a pool of cold light on the ground in front of him, cut off where a container stands in the way.
## `clear` says whether light gets from him to a spot (tactical.gd asks the rules). Local to him, looking down -Z.
static func beam(at: Vector3, yaw: float, reach_m: float, spread: float, clear: Callable) -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var rays := 24
	var rings := [0.0, 0.35, 0.7, 1.0]
	var pts := []
	for i in rays + 1:
		var side := lerpf(-1.0, 1.0, float(i) / rays)
		var a := side * spread
		var dir := Vector3(-sin(a), 0, -cos(a))
		var far := 0.45
		while far < reach_m and clear.call(at + dir.rotated(Vector3.UP, yaw) * far):
			far += 0.15
		var ray := []
		for r: float in rings:
			var d: float = minf(r * reach_m, far)
			var k := lerpf(1.0, 0.30, smoothstep(0.30, 1.0, absf(side))) * (1.0 - smoothstep(0.80, 1.0, absf(side)))
			ray.append([dir * d, k * (1.0 - smoothstep(0.35, 1.0, d / reach_m)) + 0.10 * k * (1.0 if r < 1.0 else 0.0)])
		pts.append(ray)
	for i in rays:
		for r in rings.size() - 1:
			# A ray stopped by cover can end several rings at the same point.
			var a: Array = pts[i][r]
			var b: Array = pts[i][r + 1]
			var d: Array = pts[i + 1][r]
			var e: Array = pts[i + 1][r + 1]
			for tri in [[a, b, e], [e, d, a]]:
				if tri[0][0] == tri[1][0]:
					continue
				for q in tri:
					v.append(q[0])
					c.append(Color(0.36, 0.47, 0.63, q[1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func beam_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/painted/beam.gdshader")
	m.set_shader_parameter("brush", load("res://assets/painted/brush.png"))
	return m


## The head of the march (Lantern Row): a knot of painted students behind a banner, carrying their own light. Walks to where the
## rules say they are and turns the way they go. False on a yard with no march.
var march: MeshInstance3D
var march_mat: ShaderMaterial

func march_to(parent: Node3D, at: Vector3, _moving := false) -> bool:
	if not ResourceLoader.exists(_dir() + "march_high.res"):
		return false
	if march == null:
		march = MeshInstance3D.new()
		march.name = "March"
		march.mesh = load(_dir() + ("march_low.res" if low else "march_high.res"))
		march_mat = ShaderMaterial.new()
		march_mat.shader = load("res://shaders/painted/yard.gdshader")
		march_mat.set_shader_parameter("brush", load("res://assets/painted/brush.png"))
		march.material_override = march_mat
		march.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(march)
		march.position = at
	var way := at - march.position
	if way.length() > 0.01:
		var dt := march.get_process_delta_time()
		march.position += way.limit_length(1.8 * dt)
		march.rotation.y = lerp_angle(march.rotation.y, atan2(-way.x, -way.z), minf(1.0, 6.0 * dt))
	return true


func flash(node: Node, at: Vector3) -> void:
	if _flash_tw:
		_flash_tw.kill()
	_flash_tw = node.create_tween()
	_flash_tw.tween_method(_set_flash.bind(at), 1.0, 0.0, 0.22)


func _set_flash(v: float, at: Vector3) -> void:
	var f := Vector4(at.x, at.y, at.z, v)
	yard_mat.set_shader_parameter("flash", f)
	ground_mat.set_shader_parameter("flash", f)
	for n in people:
		people[n].mat.set_shader_parameter("flash", f)
