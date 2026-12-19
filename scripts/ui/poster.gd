extends RefCounted
## The propaganda-poster look (NOOT M3; scope: "propaganda-poster style for the UI and menus").
## Three inks (red, black, cream), one heavy condensed face (Anton, OFL), hard block shadows, sunburst rays
## and stripe bands: a two-colour print job. The planning desk keeps its paper layout and takes this ink,
## colour and type. Everything here is drawn in code, so a later art pass can swap it for printed art.

const RED := Color("c8261c")
const BLACK := Color("121010")
const CREAM := Color("efe4c8")
const CREAM_DARK := Color("d9cba6")
const GOLD := Color("e0a528")
const FONT := preload("res://assets/fonts/Anton-Regular.ttf")


## A sunburst: rays from a point, alternating two inks. The backdrop of the title, act cards and endings.
class Rays extends Control:
	var a := Color("c8261c")
	var b := Color("a81d15")
	var centre := Vector2(0.5, 1.05)   # in fractions of the control; below the bottom edge by default
	var count := 28

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), a)
		var c := Vector2(size.x * centre.x, size.y * centre.y)
		var r := size.length() * 1.6
		for i in range(count):
			if i % 2 == 1:
				continue
			var a0 := TAU * i / count
			var a1 := TAU * (i + 1) / count
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r]), b)


## A band of diagonal stripes (the edge of a poster, a warning tape): two inks.
class Stripes extends Control:
	var a := Color("121010")
	var b := Color("e0a528")
	var step := 26.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), a)
		var x := -size.y
		while x < size.x + size.y:
			draw_colored_polygon(PackedVector2Array([Vector2(x, size.y), Vector2(x + size.y, 0), Vector2(x + size.y + step * 0.5, 0), Vector2(x + step * 0.5, size.y)]), b)
			x += step


static func rays(a := RED, b := Color("a81d15"), centre := Vector2(0.5, 1.05)) -> Control:
	var r := Rays.new()
	r.a = a
	r.b = b
	r.centre = centre
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	return r


static func stripes(height := 14.0, a := BLACK, b := GOLD) -> Control:
	var s := Stripes.new()
	s.a = a
	s.b = b
	s.custom_minimum_size = Vector2(0, height)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


## Poster lettering: Anton, capitals, with a hard offset shadow (a second pass of ink, slightly off register).
static func title(text: String, size: int, ink := CREAM, shadow := BLACK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_shadow_color", shadow)
	l.add_theme_constant_override("shadow_offset_x", maxi(2, size / 14))
	l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 14))
	l.add_theme_constant_override("line_spacing", -size / 8)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## A block of flat ink behind some lettering: the header of every screen.
static func band(text: String, size := 30, bg := BLACK, ink := CREAM) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 2
	sb.content_margin_bottom = 4
	sb.border_color = RED if bg != RED else BLACK
	sb.border_width_bottom = 5
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	p.add_child(l)
	return p


## Restyles a Button as a printed block: flat ink, heavy lettering, a hard shadow edge that the press removes.
static func button(b: Button, filled := true, size := 28) -> void:
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = RED if filled else CREAM
		if st == "hover" or st == "focus":
			sb.bg_color = sb.bg_color.lightened(0.08)
		if st == "disabled":
			sb.bg_color = Color(sb.bg_color.darkened(0.35), 0.75)
		sb.border_color = BLACK
		sb.set_border_width_all(3)
		var pressed: bool = st == "pressed"
		sb.border_width_bottom = 3 if pressed else 8
		sb.border_width_right = 3 if pressed else 8
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 8 if pressed else 4
		sb.content_margin_bottom = 4 if pressed else 8
		b.add_theme_stylebox_override(st, sb)
	var ink := CREAM if filled else BLACK
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.6))
	b.material = null


## A flat panel in one ink with a heavy edge, for cards that sit on a poster.
static func card(bg := CREAM, edge := BLACK) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(3)
	sb.border_width_bottom = 8
	sb.border_width_right = 8
	sb.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", sb)
	return p
