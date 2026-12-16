extends RefCounted
## The cel-shaded comic look (NOOT M2, scope: "full 3D models ... with a cel-shaded comic look").
## Every lit surface gets banded (toon) light and loses its shine; characters and props also get an
## ink outline (a black hull drawn behind the model, the classic comic trick). Works in the Mobile and
## Compatibility renderers, and costs one extra draw per outlined surface, so lite mode drops the outlines.

const INK := Color(0.035, 0.03, 0.04)
const WIDTH := 0.032   # metres the ink hull is pushed out: reads at the tactical camera's distance

static var _ink := {}


static func ink(width := WIDTH) -> StandardMaterial3D:
	if not _ink.has(width):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = INK
		m.cull_mode = BaseMaterial3D.CULL_FRONT
		m.grow = true
		m.grow_amount = width
		_ink[width] = m
	return _ink[width]


static func toon(m: StandardMaterial3D, outline: bool, width := WIDTH) -> StandardMaterial3D:
	var c: StandardMaterial3D = m if m.has_meta("cel") else m.duplicate()
	c.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	c.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	c.metallic = 0.0
	c.roughness = 1.0
	c.next_pass = ink(width) if outline else null
	c.set_meta("cel", true)
	return c


## Toon-shades every mesh under `root`. `outline`: ink hulls too (smooth-shaded models only: a hull
## splits at the hard edges of a box, so walls and crates are banded but not outlined).
static func apply(root: Node, outline := true, width := WIDTH) -> void:
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var boxy: bool = mi.mesh is BoxMesh or mi.mesh is QuadMesh or mi.mesh is PlaneMesh
		if mi.material_override is StandardMaterial3D:
			mi.material_override = toon(mi.material_override, outline and not boxy, width)
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				mi.set_surface_override_material(i, toon(m, outline and not boxy, width))


## Multiplies every surface's colour (recolouring a shared model for another character).
static func tint(root: Node, colour: Color) -> void:
	if colour == Color.WHITE:
		return
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m == null:
				continue
			var c: StandardMaterial3D = m.duplicate()
			c.albedo_color = c.albedo_color * colour
			mi.set_surface_override_material(i, c)
