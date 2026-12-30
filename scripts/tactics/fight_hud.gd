extends RefCounted
## The fight's own controls (painted look, Dec 22, 2026): no bars across the yard. Faces bottom left, what this person
## can do bottom right, the goal and the noise along the top edge, and the yard gets the rest of the screen.
## Built in code; scripts/tactics/tactical.gd decides what goes on them.

const Poster = preload("res://scripts/ui/poster.gd")
const ICON := "res://assets/ui/woodcut/icons/display/%s.png"
const FACE := "res://assets/painted/faces/%s.png"
const FACE_SIZE := Vector2(92, 104)
const TILE := Vector2(98, 100)


static func box(bg: Color, edge: Color, w := 3, skew := 0.0, pad := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(w)
	sb.skew = Vector2(skew, 0)
	sb.set_content_margin_all(pad)
	return sb


static func skin(b: Button, bg: Color, ink: Color, edge: Color, w := 4, skew := 0.0) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var c := bg
		if st == "pressed":
			c = bg.darkened(0.25)
		elif st == "disabled":
			c = Color(bg.lerp(Poster.BLACK, 0.45), 0.85)
		b.add_theme_stylebox_override(st, box(c, edge if st != "disabled" else Color(edge, 0.5), w, skew))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.55))
	b.add_theme_font_override("font", Poster.FONT)


static func words(t: String, size: int, c: Color, outline := 0) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", Poster.FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Poster.BLACK)
	return l


## Someone in the squad: their face, hearts over it, a square for each move they have left.
static func face(model: String, tint: Color, name: String, hearts: String, moves: int, note: String, chosen: bool, dim: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.name = "face_" + name.validate_node_name()
	b.custom_minimum_size = FACE_SIZE
	b.pressed.connect(cb)
	b.clip_contents = false
	skin(b, Poster.BLACK, Poster.CREAM, Poster.CREAM if chosen else Color(Poster.CREAM, 0.45), 4 if chosen else 2)
	var t := TextureRect.new()
	t.texture = load(FACE % (model if ResourceLoader.exists(FACE % model) else "kesh"))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["offset_left", "offset_top"]:
		t.set(side, 4)
	t.offset_right = -4
	t.offset_bottom = -26
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = Color(0.42, 0.44, 0.5) if dim else tint
	b.add_child(t)
	var n := words(note if note != "" else name.to_upper(), 18, Poster.CREAM if note == "" else Color("ff8d7d"))
	n.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	n.offset_top = -27
	n.offset_left = 7
	n.offset_right = -4
	n.offset_bottom = -1
	n.clip_text = true
	b.add_child(n)
	var h := Label.new()
	h.text = hearts
	h.add_theme_font_size_override("font_size", 23)
	h.add_theme_color_override("font_color", Color("ff5a48"))
	h.add_theme_color_override("font_outline_color", Poster.BLACK)
	h.add_theme_constant_override("outline_size", 8)
	h.position = Vector2(4, -30)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	if note == "":
		for i in 2:
			var p := Panel.new()
			p.add_theme_stylebox_override("panel", box(Poster.CREAM if i < moves else Color(Poster.BLACK, 0.7), Poster.BLACK if i < moves else Color(Poster.CREAM, 0.7), 2, 0, 0))
			p.size = Vector2(13, 13)
			p.position = Vector2(FACE_SIZE.x - 37 + i * 16, FACE_SIZE.y - 44)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(p)
	return b


## Something this person can do right now: a picture (or a sign) and a word.
static func act(label: String, picture: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.name = "act_" + label.validate_node_name()
	b.custom_minimum_size = TILE
	b.pressed.connect(cb)
	skin(b, Poster.CREAM, Poster.BLACK, Poster.RED if on else Poster.BLACK, 6 if on else 4)
	if ResourceLoader.exists(ICON % picture):
		var t := TextureRect.new()
		t.texture = load(ICON % picture)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = Vector2(18, 7)
		t.size = Vector2(62, 62)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
	else:
		var g := Label.new()
		g.text = picture
		g.add_theme_font_size_override("font_size", 42)
		g.add_theme_color_override("font_color", Poster.RED)
		g.position = Vector2(0, 4)
		g.size = Vector2(TILE.x, 62)
		g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(g)
	var l := words(label.to_upper(), 19 if label.length() <= 9 else 18, Poster.BLACK)
	l.position = Vector2(2, 69)
	l.size = Vector2(TILE.x - 4, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	b.add_child(l)
	return b


## Noise as something you can see filling up: ten marks, the last three red.
class NoiseBar extends Control:
	var value := 0
	var top := 10
	var alarm := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(370, 34)

	func _draw() -> void:
		var f := Poster.FONT
		draw_string_outline(f, Vector2(0, 26), "NOISE", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, Poster.BLACK)
		draw_string(f, Vector2(0, 26), "NOISE", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Poster.CREAM)
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		# Fill and outline the ten slanted marks in a single canvas batch.
		for i in top:
			var x := 66.0 + i * 30.0
			var r := PackedVector2Array([Vector2(x + 5, 4), Vector2(x + 28, 4), Vector2(x + 23, 30), Vector2(x, 30)])
			var ink := Color("ff5a48") if i >= top - 3 or alarm else Poster.CREAM
			var fill := ink if i < value or alarm else Color(Poster.BLACK, 0.78)
			var border := Poster.BLACK if i < value or alarm else Color(ink, 0.9)
			var start := points.size()
			points.append_array(r)
			for k in 4:
				colors.append(fill)
			for k in [0, 1, 2, 0, 2, 3]:
				indices.append(start + k)
			# Parallel strips with half-pixel antialiasing on both edges.
			for offset in [-1.5, -0.5, 0.5, 1.5]:
				for k in 4:
					var dy: float = offset if k >= 2 else -offset
					var dx: float = offset if k in [1, 2] else -offset
					points.append(r[k] + Vector2(dx - dy * 5.0 / 26.0, dy))
					colors.append(border if absf(offset) < 1.0 else Color(border, 0.0))
			for band in 3:
				var first := start + 4 + band * 4
				for k in 4:
					var a := first + k
					var b := first + (k + 1) % 4
					indices.append_array(PackedInt32Array([a, b, b + 4, a, b + 4, a + 4]))
		if not indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)


## A tapped guard's card, one slab a choice: the big line is what you'd do, the small ones are what it does and costs.
static func choice(title: String, notes: Array, red: bool, warn: bool, cb: Callable, width: float) -> Button:
	var b := Button.new()
	b.name = "aim_" + title.get_slice(" ", 0).validate_node_name()
	b.pressed.connect(cb)
	skin(b, Poster.RED if red else Poster.BLACK, Poster.CREAM, Poster.BLACK if red else Poster.CREAM, 4 if red else 2)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -10
	v.offset_top = 6
	v.offset_bottom = -6
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	b.add_child(v)
	v.add_child(words(title.to_upper(), 30 if red else 25, Poster.CREAM))
	var tall := 58.0 if red else 50.0
	var font := ThemeDB.fallback_font
	for n in notes:
		tall += -3.0 + 28.0 * maxf(1.0, ceilf(font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x / (width - 34.0)))
		var l := Label.new()
		l.text = str(n)
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color("ffe08a") if warn and n == notes[-1] else Color(Poster.CREAM, 0.92))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width - 26, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	b.custom_minimum_size = Vector2(width, maxf(64.0, tall))
	return b
