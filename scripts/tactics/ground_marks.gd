extends RefCounted
## Everything chalked on the ground of a fight, as real geometry lying on it, so bodies and cover hide it properly
## (it used to be drawn over the picture in 2D and painted across people). A faint second pass shows what is behind things.

static var _mats := {}


## `through`: how strongly it shows through whatever stands in front of it. The ground lines barely, somebody's ring clearly.
static func material(through := 0.12) -> ShaderMaterial:
	if not _mats.has(through):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/painted/marks.gdshader")
		m.set_shader_parameter("brush", load("res://assets/painted/brush.png"))
		var h := ShaderMaterial.new()
		h.shader = load("res://shaders/painted/marks_hidden.gdshader")
		h.set_shader_parameter("brush", load("res://assets/painted/brush.png"))
		h.set_shader_parameter("through", through)
		m.next_pass = h
		_mats[through] = m
	return _mats[through]


static func node(parent: Node3D, through := 0.12) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = material(through)
	parent.add_child(n)
	return n


## fills: Vector2i -> Color. lines: [from, to, colour, width] on the ground.
static func mesh(fills: Dictionary, lines: Array, height: Callable) -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for p: Vector2i in fills:
		var o := Vector3(p.x - 7.0, float(height.call(p)) + 0.022, p.y - 9.5)
		_quad(v, c, o, o + Vector3(1, 0, 0), o + Vector3(1, 0, 1), o + Vector3(0, 0, 1), fills[p])
	for l in lines:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var d := (b - a).normalized()
		var s := Vector3(-d.z, 0, d.x) * float(l[3]) * 0.5
		var e := d * float(l[3]) * 0.5
		_quad(v, c, a - e - s, b + e - s, b + e + s, a - e + s, l[2])
	return _surface(v, c)


## A ring under someone's feet with a wedge for the way they look (-Z, turned with the node).
static func ring(col: Color, wedge: bool, chosen: bool, segments := 28) -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var r1 := 0.45 if chosen else 0.42
	var r0 := r1 - (0.075 if chosen else 0.05)
	var n := segments
	for i in n:
		var a := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var b := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		_quad(v, c, a * r0, b * r0, b * r1, a * r1, col)
	if wedge:
		for q in [Vector3(0, 0, -0.76), Vector3(-0.21, 0, -0.43), Vector3(0.21, 0, -0.43)]:
			v.append(q)
			c.append(col)
	return _surface(v, c)


static func _quad(v: PackedVector3Array, c: PackedColorArray, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	for p in [p0, p1, p2, p0, p2, p3]:
		v.append(p)
		c.append(col)


static func _surface(v: PackedVector3Array, c: PackedColorArray) -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## One surface for the whole board per material. Keep each original local mesh as
## the visibility/transform source and only upload when a piece actually changes.
class Batch:
	var output: MeshInstance3D
	var previous := []

	func update(parts: Dictionary) -> void:
		var state := []
		for entry in parts.values():
			var part: MeshInstance3D = entry[0]
			if part.visible and part.mesh != null:
				state.append(part.mesh)
				state.append(part.transform)
		if state == previous:
			return
		previous = state
		output.visible = not state.is_empty()
		if not output.visible:
			return
		var vertices := PackedVector3Array()
		var colors := PackedColorArray()
		for i in range(0, state.size(), 2):
			var arrays: Array = state[i].surface_get_arrays(0)
			var pose: Transform3D = state[i + 1]
			vertices.append_array(pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			colors.append_array(arrays[Mesh.ARRAY_COLOR])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		var merged := ArrayMesh.new()
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		output.mesh = merged
