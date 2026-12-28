extends Control
## The morning paper, laid on a table: masthead, one headline, a picture and the small print, all from what the night came to
## (night.gd headline, small_print). The state's page is grey and tidy. The one set from Halina's plates is the same paper in red.

const Poster = preload("res://scripts/ui/poster.gd")
const TYPE := preload("res://assets/fonts/SpecialElite-Regular.ttf")
const PAPER := Color("e6dfcc")
const INK := Color("1b1917")

var night
var buttons := VBoxContainer.new()   # jam.gd puts its buttons here, beside the paper


func _ready() -> void:
	var table := ColorRect.new()
	table.color = Color("231a14")
	table.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(table)
	buttons.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.grow_vertical = Control.GROW_DIRECTION_BOTH
	buttons.offset_right = -36
	buttons.add_theme_constant_override("separation", 14)
	add_child(buttons)
	var paper := _paper()
	paper.modulate.a = 0.0
	add_child(paper)
	resized.connect(_lay.bind(paper))
	await get_tree().process_frame   # the words have wrapped: now its height is known
	_lay(paper)
	paper.rotation = -0.5
	paper.modulate.a = 0.0
	paper.scale *= 1.5
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(paper, "rotation", -0.018, 0.45)
	tw.tween_property(paper, "modulate:a", 1.0, 0.2)
	tw.tween_property(paper, "scale", _fit(), 0.45)


const SHEET := Vector2(940, 690)


func _fit() -> Vector2:
	var tall := maxf(SHEET.y, (get_node("paper") as Control).size.y)
	var k := minf((size.y - 26.0) / tall, (size.x - 320.0) / SHEET.x)
	return Vector2(k, k)


func _lay(p: Control) -> void:
	p.size = SHEET   # the container grows past it if the words need more: then the whole sheet is drawn smaller
	p.pivot_offset = p.size / 2.0
	p.scale = _fit()
	p.position = Vector2((size.x - 290.0) / 2.0, size.y / 2.0) - p.size / 2.0


func _paper() -> Control:
	var ours: bool = night.two.get("load_out", false)
	var hot := Poster.RED if ours else INK
	var w: Dictionary = night.words("page")
	var mast: Dictionary = w.ours if ours else w.state
	var p := PanelContainer.new()
	p.name = "paper"
	p.size = SHEET
	p.custom_minimum_size = SHEET
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER if ours else PAPER.lerp(Color("cfd2d0"), 0.55)
	sb.set_content_margin_all(24)
	sb.content_margin_top = 12
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	v.add_child(_line(mast.name, 58, INK, Poster.FONT, true))
	v.add_child(_rule(3))
	var strip := HBoxContainer.new()
	strip.add_child(_line(mast.motto, 17, hot, TYPE))
	var d := _line(mast.date, 17, INK, TYPE)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(d)
	v.add_child(strip)
	v.add_child(_rule(1))
	var h: Array = night.headline()
	var head := _line(str(h[0]).to_upper(), 74 if str(h[0]).length() < 18 else 58, hot, Poster.FONT, true)
	head.name = "headline"
	v.add_child(head)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 20)
	v.add_child(mid)
	mid.add_child(_photo(ours))
	var sub := _line(h[1], 21, INK, TYPE)
	sub.name = "sub"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 8)
	side.add_child(sub)
	mid.add_child(side)
	if night.page() in ["all", "read"]:   # the names it promises
		var who := _line(w.names, 17, hot, TYPE)
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		side.add_child(who)
	v.add_child(_rule(2))
	var cols := HBoxContainer.new()
	cols.name = "small"
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	for row in night.small_print():
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 2)
		cols.add_child(c)
		var t := _line(str(row[0]).to_upper(), 24, hot, Poster.FONT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(t)
		var b := _line(row[1], 21, INK, TYPE)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(b)
	return p


func _photo(ours: bool) -> Control:
	var t := TextureRect.new()
	var which: String = {"all": "yard", "read": "row", "back": "row", "late": "row", "thanks": "row", "mourn": "yard"}[night.page()]
	if ResourceLoader.exists("res://assets/jam/%s.jpg" % which):
		t.texture = load("res://assets/jam/%s.jpg" % which)
	t.custom_minimum_size = Vector2(420, 224)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/jam/halftone.gdshader")
	m.set_shader_parameter("ink", INK)
	m.set_shader_parameter("paper", PAPER if ours else PAPER.lerp(Color("cfd2d0"), 0.55))
	t.material = m
	return t


func _line(t: String, s: int, c: Color, f: Font, centred := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("line_spacing", 0)
	if centred:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _rule(h: int) -> ColorRect:
	var r := ColorRect.new()
	r.color = INK
	r.custom_minimum_size = Vector2(0, h)
	return r
