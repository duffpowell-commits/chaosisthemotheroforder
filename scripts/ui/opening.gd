extends Control
## "Two Cuts", the opening (Dec 1, 2026 prototype; outline in docs/narrative/chapter1_proposal.md).
## ~18 s, plays once when a New run starts, SKIP from the first frame (button, Esc; Android back via game.gd _go_back).
## Cut 1: Continuity News 24. The Anchor (the regime's only face in chapter 1) calls the dormitory raid a success.
## Cut 2: a phone video from inside: a pot on its side, the soup still steaming, someone saying the date.
## Placeholder art: the Anchor is the presenter at the woodcut desk and the pot + steam are drawn in code,
## both waiting for Duff's art OK. Nothing here changes gameplay or saves.

signal finished(skipped: bool)

const Sfx = preload("res://scripts/audio.gd")
const TV_FRAME := "res://assets/ui/woodcut/report_frame_cn24.png"
const TV_STILL := "res://assets/ui/opening/tv_raid.png"   # a copy: woodcut/opening_* is left out of exports
const PHONE_STILL := "res://assets/ui/opening/phone_raid.png"
const TYPE_FONT := preload("res://assets/fonts/SpecialElite-Regular.ttf")
const C_RED := Color("c8322a")
const C_CAPTION := Color("f2ece0")

const CUT_AT := 8.6          # state TV -> phone
const TITLE_AT := 16.0       # phone -> black title card
const LENGTH := 18.0         # total; 15-20 s by request
## [start, end, speaker, line]. Captions say who speaks; the Anchor is the only regime voice.
const LINES := [
	[0.9, 4.9, "ANCHOR", "Last night's operation in the Rail Yards was a complete success."],
	[5.0, 6.9, "ANCHOR", "No residents were harmed."],
	[7.0, 8.5, "ANCHOR", "Some soup was."],
	[9.3, 12.3, "VOICE", "It's the eleventh. It's the eleventh."],
	[12.5, 15.8, "VOICE", "Somebody remember it's the eleventh."],
]
const CHYRON := "TOMORROW: FAIR, MILD, ALREADY DECIDED   ·   CALM CONTINUES IN DISTRICT 7   ·   "

var t := 0.0
var done := false
var shake := true   # Settings SHAKE off = no handheld wobble, no white cut
var tv: Control
var tv_set: Control     # the picture itself: as big as it takes to reach every side of the glass, never stretched
var tv_still: TextureRect
var phone: Control
var title_card: Control
var caption_box: PanelContainer
var caption_who: Label
var caption_text: Label
var chyron: Label
var rec_label: Label
var phone_img: TextureRect
var steam: CPUParticles2D
var skip_btn: Button
var flash: ColorRect
var _cut_played := false
var _title_played := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var st = get_node_or_null("/root/Settings")
	if st != null and st.has_method("get_value"):
		shake = bool(st.get_value("shake"))
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_build_tv()
	_build_phone()
	_build_title()
	_build_caption()
	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	skip_btn = Button.new()
	skip_btn.name = "skip"
	skip_btn.text = "SKIP  ▶"
	skip_btn.add_theme_font_override("font", TYPE_FONT)
	skip_btn.add_theme_font_size_override("font_size", 26)
	skip_btn.custom_minimum_size = Vector2(176, 72)
	skip_btn.anchor_left = 1.0
	skip_btn.anchor_right = 1.0
	skip_btn.offset_top = 20
	skip_btn.offset_bottom = 92
	skip_btn.pressed.connect(skip)
	add_child(skip_btn)
	clear_hole()
	Sfx.music("")
	Sfx.bed("")
	Sfx.fx("static", -14.0)
	_apply(0.0)


## SKIP keeps out from under the camera hole. game.gd calls it again when the phone is turned round.
func clear_hole() -> void:
	var clear: float = load("res://scripts/ui/district_page.gd").edge(get_window(), 24.0)
	skip_btn.offset_left = -176 - clear
	skip_btn.offset_right = -clear


func _process(delta: float) -> void:
	if done:
		return
	advance(delta)


## Moves the opening on by `dt` seconds (tests call this directly).
func advance(dt: float) -> void:
	if done:
		return
	t += dt
	_apply(dt)
	if t >= LENGTH:
		_finish(false)


func skip() -> void:
	_finish(true)


func _finish(skipped: bool) -> void:
	if done:
		return
	done = true
	Sfx.bed("")
	finished.emit(skipped)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		skip()


## Which line is captioned at time `at` ([] if none). Public for tests.
static func line_at(at: float) -> Array:
	for l in LINES:
		if at >= l[0] and at < l[1]:
			return l
	return []


func _apply(dt: float) -> void:
	var in_tv := t < CUT_AT
	var in_phone := t >= CUT_AT and t < TITLE_AT
	tv.visible = in_tv
	phone.visible = in_phone
	title_card.visible = t >= TITLE_AT
	if in_phone and not _cut_played:
		_cut_played = true
		Sfx.fx("static", -6.0)
		Sfx.bed("rain_loop")
		if shake:
			flash.color.a = 0.85
	if t >= TITLE_AT and not _title_played:
		_title_played = true
		Sfx.bed("")
		Sfx.fx("paper", -8.0)
	flash.color.a = maxf(0.0, flash.color.a - dt * 6.0)
	# State TV: slow push-in on the broadcast still, chyron crawling under it.
	if in_tv:
		var z := 1.0 + 0.04 * clampf(t / CUT_AT, 0.0, 1.0)
		tv.scale = Vector2(z, z)
		tv.pivot_offset = tv.size * 0.5
		chyron.position.x = -fmod(t * 90.0, 900.0)
	# Phone: handheld wobble, a running REC clock, steam over the pot.
	if in_phone:
		var pt := t - CUT_AT
		var wob := Vector2(sin(pt * 7.3) * 4.0 + sin(pt * 13.1) * 2.0, cos(pt * 5.9) * 3.0) if shake else Vector2.ZERO
		phone.position = wob
		rec_label.text = "● REC  00:00:%02d   11 NOV" % (14 + int(pt))
		rec_label.modulate.a = 1.0 if fmod(pt, 1.0) < 0.6 else 0.35
	var l := line_at(t)
	caption_box.visible = not l.is_empty()
	if not l.is_empty():
		caption_who.text = l[2]
		caption_who.add_theme_color_override("font_color", C_RED if l[2] == "ANCHOR" else Color("9fb4c0"))
		caption_text.text = l[3]


func _fit_tv() -> void:
	var wide := maxf(tv.size.x, tv.size.y * 16.0 / 9.0)
	tv_set.size = Vector2(wide, wide * 9.0 / 16.0)
	tv_set.position = (tv.size - tv_set.size) / 2.0


func _build_tv() -> void:
	tv = Control.new()
	tv.set_anchors_preset(Control.PRESET_FULL_RECT)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tv)
	tv_set = Control.new()
	tv_set.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(tv_set)
	var frame := TextureRect.new()
	frame.texture = load(TV_FRAME)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv_set.add_child(frame)
	tv.resized.connect(_fit_tv)
	_fit_tv()
	# The broadcast sits in the frame's blank screen (same rectangle the weekly report uses).
	var screen := TextureRect.new()
	screen.texture = load(TV_STILL)
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	screen.clip_contents = true
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.anchor_left = 0.205
	screen.anchor_right = 0.795
	screen.anchor_top = 0.30
	screen.anchor_bottom = 0.75
	tv_set.add_child(screen)
	tv_still = screen
	var live := Label.new()
	live.text = " LIVE · DISTRICT 7 "
	live.add_theme_font_override("font", TYPE_FONT)
	live.add_theme_font_size_override("font_size", 22)
	live.add_theme_color_override("font_color", Color.WHITE)
	var live_bg := StyleBoxFlat.new()
	live_bg.bg_color = C_RED
	live.add_theme_stylebox_override("normal", live_bg)
	live.position = Vector2(12, 10)
	screen.add_child(live)
	var band := ColorRect.new()
	band.color = Color(0.05, 0.05, 0.08, 0.9)
	band.clip_contents = true
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 1.0
	band.anchor_bottom = 1.0
	band.offset_top = -40
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(band)
	chyron = Label.new()
	chyron.text = CHYRON + CHYRON + CHYRON
	chyron.add_theme_font_override("font", TYPE_FONT)
	chyron.add_theme_font_size_override("font_size", 22)
	chyron.add_theme_color_override("font_color", Color("f0d9a0"))
	chyron.position = Vector2(0, 6)
	band.add_child(chyron)


func _build_phone() -> void:
	phone = Control.new()
	phone.set_anchors_preset(Control.PRESET_FULL_RECT)
	phone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(phone)
	# A vertical phone video letterboxed into the landscape screen, the way it would air.
	var clip := Control.new()
	clip.clip_contents = true
	clip.anchor_left = 0.5
	clip.anchor_right = 0.5
	clip.anchor_top = 0.0
	clip.anchor_bottom = 1.0
	clip.offset_left = -205
	clip.offset_right = 205
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone.add_child(clip)
	phone_img = TextureRect.new()
	phone_img.texture = load(PHONE_STILL)
	phone_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	phone_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	phone_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	phone_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(phone_img)
	var pot := _PotDrawing.new()
	pot.set_anchors_preset(Control.PRESET_FULL_RECT)
	pot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(pot)
	steam = CPUParticles2D.new()
	steam.position = Vector2(205 + 18, 432)
	steam.amount = 26
	steam.lifetime = 2.6
	steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	steam.emission_rect_extents = Vector2(46, 6)
	steam.direction = Vector2(0.15, -1)
	steam.spread = 14.0
	steam.gravity = Vector2(6, -18)
	steam.initial_velocity_min = 16.0
	steam.initial_velocity_max = 34.0
	steam.scale_amount_min = 0.5
	steam.scale_amount_max = 1.2
	var puff := GradientTexture2D.new()   # soft round puff, not square pixels
	puff.width = 48
	puff.height = 48
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var pg := Gradient.new()
	pg.set_color(0, Color(1, 1, 1, 1))
	pg.set_color(1, Color(1, 1, 1, 0))
	puff.gradient = pg
	steam.texture = puff
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.9, 0.92, 0.95, 0.0))
	ramp.add_point(0.25, Color(0.9, 0.92, 0.95, 0.45))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.9, 0.92, 0.95, 0.0))
	steam.color_ramp = ramp
	clip.add_child(steam)
	var vignette := _Torchlight.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(vignette)
	rec_label = Label.new()
	rec_label.add_theme_font_size_override("font_size", 22)
	rec_label.add_theme_color_override("font_color", Color("ff4a3d"))
	rec_label.position = Vector2(16, 14)
	clip.add_child(rec_label)


func _build_title() -> void:
	title_card = VBoxContainer.new()
	title_card.set_anchors_preset(Control.PRESET_CENTER)
	title_card.alignment = BoxContainer.ALIGNMENT_CENTER
	title_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_card)
	var t1 := Label.new()
	t1.text = "NO ONE OWNS TOMORROW"
	t1.add_theme_font_override("font", TYPE_FONT)
	t1.add_theme_font_size_override("font_size", 56)
	t1.add_theme_color_override("font_color", C_CAPTION)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_card.add_child(t1)
	var t2 := Label.new()
	t2.text = "CHAPTER ONE  ·  TWO CUTS"
	t2.add_theme_font_override("font", TYPE_FONT)
	t2.add_theme_font_size_override("font_size", 26)
	t2.add_theme_color_override("font_color", C_RED)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_card.add_child(t2)


func _build_caption() -> void:
	caption_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.78)
	sb.set_content_margin_all(14)
	caption_box.add_theme_stylebox_override("panel", sb)
	caption_box.anchor_left = 0.12
	caption_box.anchor_right = 0.88
	caption_box.anchor_top = 1.0
	caption_box.anchor_bottom = 1.0
	caption_box.offset_top = -150
	caption_box.offset_bottom = -28
	caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption_box)
	var col := VBoxContainer.new()
	caption_box.add_child(col)
	caption_who = Label.new()
	caption_who.add_theme_font_override("font", TYPE_FONT)
	caption_who.add_theme_font_size_override("font_size", 22)
	col.add_child(caption_who)
	caption_text = Label.new()
	caption_text.add_theme_font_size_override("font_size", 32)
	caption_text.add_theme_color_override("font_color", C_CAPTION)
	caption_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(caption_text)


## Placeholder (Duff's art OK pending): a pot on its side, the soup spilled toward the camera.
class _PotDrawing extends Control:
	func _draw() -> void:
		var c := Vector2(size.x * 0.5 + 10, size.y * 0.62)
		draw_colored_polygon(_ellipse(c + Vector2(-30, 26), Vector2(120, 22)), Color(0.78, 0.62, 0.36, 0.55))  # the soup
		draw_colored_polygon(_ellipse(c + Vector2(-70, 34), Vector2(40, 9)), Color(0.86, 0.72, 0.45, 0.5))
		var body := PackedVector2Array([c + Vector2(-8, -34), c + Vector2(78, -30), c + Vector2(84, 26), c + Vector2(-4, 30)])
		draw_colored_polygon(body, Color(0.16, 0.17, 0.19))
		draw_colored_polygon(_ellipse(c + Vector2(-6, -2), Vector2(14, 32)), Color(0.08, 0.08, 0.09))   # the open mouth
		draw_polyline(_ellipse(c + Vector2(-6, -2), Vector2(14, 32)), Color(0.55, 0.57, 0.6), 2.0, true)
		draw_line(c + Vector2(80, -6), c + Vector2(104, -10), Color(0.2, 0.2, 0.22), 6.0)   # handle

	static func _ellipse(at: Vector2, r: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(28):
			var a := TAU * i / 28.0
			pts.append(at + Vector2(cos(a) * r.x, sin(a) * r.y))
		return pts


## A torch beam: dark edges, a pale pool over the pot.
class _Torchlight extends Control:
	func _draw() -> void:
		var steps := 18
		for i in range(steps):
			var f := float(i) / steps
			var col := Color(0, 0, 0, 0.05)
			var inset := f * 160.0
			draw_rect(Rect2(Vector2(0, 0), Vector2(size.x, inset * 0.6)), col)
			draw_rect(Rect2(Vector2(0, size.y - inset * 0.25), Vector2(size.x, inset * 0.25)), col)
			draw_rect(Rect2(Vector2(0, 0), Vector2(inset * 0.5, size.y)), col)
			draw_rect(Rect2(Vector2(size.x - inset * 0.5, 0), Vector2(inset * 0.5, size.y)), col)
