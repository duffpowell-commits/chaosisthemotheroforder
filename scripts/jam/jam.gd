extends Control
## The short game's screens around its two fights: the title, what a job came to, the choice at 11:40 and the morning's front page.
## The night itself is scripts/jam/night.gd, its words data/jam.json. Built in code in the poster look (scripts/ui/poster.gd).

const Night = preload("res://scripts/jam/night.gd")
const Keep = preload("res://scripts/jam/keep.gd")
const FrontPage = preload("res://scripts/jam/front_page.gd")
const Poster = preload("res://scripts/ui/poster.gd")
const FightHud = preload("res://scripts/tactics/fight_hud.gd")
const SettingsSheet = preload("res://scripts/ui/settings_sheet.gd")
const Sfx = preload("res://scripts/audio.gd")
const FIGHT := "res://scenes/tactical.tscn"
const PIC := "res://assets/jam/%s.jpg"

var night: Night
var where := ""          # for the play log: the screen the player is on
var page: Control


func _ready() -> void:
	_first_time()
	if Engine.has_meta("night"):
		night = Engine.get_meta("night")
		Engine.remove_meta("night")
		go_on()
	else:
		title()


## A phone's browser starts on the light picture; nobody has to find the setting to get a smooth game.
func _first_time() -> void:
	var st := get_node_or_null("/root/Settings")
	if st == null or FileAccess.file_exists("user://settings.cfg"):
		return
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		st.set_value("low_graphics", true)


## Shows the screen the night is at.
func go_on() -> void:
	match night.stage:
		"one", "two":
			_fight()
		"after_one":
			_after("after_one", "aired" if night.one.get("success", false) else "failed", _to_choice)
		"choice":
			_choice()
		"after_two":
			_after("after_two", "out" if night.two.get("success", false) else "taken", _to_page)
		"page":
			_page()


func _to_choice() -> void:
	night.stage = "choice"
	night.save()
	_choice()


func _to_page() -> void:
	night.stage = "page"
	night.save()
	_page()


func _fight() -> void:
	where = "job " + night.stage
	Engine.set_meta("mission", night.meta())
	get_tree().change_scene_to_file(FIGHT)


# ---------- building blocks ----------

func _clear(name: String) -> void:
	where = name
	print("night: ", name)   # tools/jam_browser_check.js reads it
	if page != null:
		page.queue_free()
	page = Control.new()
	page.name = name
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(page)


## A painted place filling the screen, dark on the side the words are on.
func _picture(which: String, shade := 0.86) -> void:
	var bg := ColorRect.new()
	bg.color = Poster.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(bg)
	if ResourceLoader.exists(PIC % which):
		var t := TextureRect.new()
		t.texture = load(PIC % which)
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(t)
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(Poster.BLACK, shade))
	g.gradient.set_color(1, Color(Poster.BLACK, 0.0))
	g.gradient.add_point(0.45, Color(Poster.BLACK, shade * 0.86))
	var s := TextureRect.new()
	s.texture = g
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(s)


func _column(wide: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 56
	v.offset_right = 56 + wide
	v.offset_top = 28
	v.offset_bottom = -28
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	page.add_child(v)
	return v


func _fs(n: int) -> int:
	var st := get_node_or_null("/root/Settings")
	return st.fs(n) if st != null else n


func _text(t: String, size := 24, c := Poster.CREAM) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", _fs(size))
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _button(t: String, cb: Callable, filled := true, wide := 300.0) -> Button:
	var b := Button.new()
	b.name = "b_" + t.validate_node_name()
	b.text = t.to_upper()
	b.custom_minimum_size = Vector2(wide, 72)
	Poster.button(b, filled, 28)
	b.pressed.connect(cb)
	return b


func _row(buttons: Array) -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 14)
	r.add_theme_constant_override("v_separation", 12)
	for b in buttons:
		r.add_child(b)
	return r


# ---------- the title ----------

func title() -> void:
	_clear("title")
	_picture("yard")
	Sfx.music("music_dossier")
	Sfx.bed("rain_loop")
	var w := Night.words("title")
	var v := _column(720)
	v.add_child(Poster.title("No One\nOwns\nTomorrow", 84))
	v.add_child(_row([Poster.band(w.band, 28, Poster.RED)]))
	v.add_child(_text(w.line, 22))
	var kept = Night.load_saved()
	var first := []
	if kept != null and kept.stage != "page":
		first = [_button(w.go_on, func(): night = kept; go_on()), _button(w.over, start, false, 200)]
	else:
		first = [_button(w.start, start)]
	v.add_child(_row(first))
	var small := [_button(w.settings, func(): SettingsSheet.open(self), false, 170), _button(w.credits, credits, false, 160)]
	small.append(_sound_button(w))
	v.add_child(_row(small))
	first[0].grab_focus.call_deferred()


func _sound_button(w: Dictionary) -> Button:
	var b := _button(w.sound_off if AudioServer.is_bus_mute(0) else w.sound_on, func(): pass, false, 200)
	b.pressed.connect(func():
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
		b.text = str(w.sound_off if AudioServer.is_bus_mute(0) else w.sound_on).to_upper())
	return b


func start() -> void:
	night = Night.new()
	night.seed_value = randi() % 100000
	night.save()
	go_on()


# ---------- between the jobs ----------

func _after(key: String, how: String, next: Callable) -> void:
	_clear(key)
	_picture("yard" if key == "after_one" else "row")
	Sfx.music("music_dossier")
	var w := Night.words(key)
	var v := _column(640)
	v.add_child(Poster.title(w[how].title, 72, Poster.CREAM, Poster.RED, true))
	var lines := []
	if key == "after_one":
		lines.append(w[how].body)
		if not night.one.get("hurt", []).is_empty():
			lines.append(w.hurt % _and(night.one.hurt))
	else:
		lines.append(w[how].plates if night.two.get("load_out", false) else w[how].no_plates)
		var left := night.left_names()
		lines.append(w.none_left if left.is_empty() else w.left % _and(left))
	v.add_child(_text("\n\n".join(lines), 25))
	v.add_child(_row([_button(w.button, next)]))


static func _and(l: Array) -> String:
	return str(l[0]) if l.size() == 1 else ", ".join(l.slice(0, -1)) + " and " + str(l[-1])


func _choice() -> void:
	_clear("choice")
	_picture("row", 0.92)
	var dim := ColorRect.new()   # words run right across this one
	dim.color = Color(Poster.BLACK, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(dim)
	Sfx.music("music_dossier")
	var w := Night.words("choice")
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 56
	v.offset_right = -56
	v.offset_top = 24
	v.offset_bottom = -24
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	page.add_child(v)
	v.add_child(Poster.title(w.title, 60, Poster.CREAM, Poster.RED))
	v.add_child(_text(w.body_aired if night.one.get("success", false) else w.body_failed, 25))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	for k in ["air", "dark"]:
		var c := Poster.card()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		var in_c := VBoxContainer.new()
		in_c.add_theme_constant_override("separation", 12)
		c.add_child(in_c)
		var t := _text(w[k].body, 23, Poster.BLACK)
		t.size_flags_vertical = Control.SIZE_EXPAND_FILL
		in_c.add_child(t)
		in_c.add_child(_button(w[k].title, _picked.bind(k), true, 0))


func _picked(k: String) -> void:
	night.pick(k)
	night.save()
	_fight()


# ---------- morning ----------

func _page() -> void:
	_clear("front page")
	Sfx.music("music_dossier")
	Sfx.bed("")
	var fp := FrontPage.new()
	fp.night = night
	fp.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(fp)
	var w := Night.words("page")
	fp.buttons.add_child(_button(w.again, start, true, 240))
	fp.buttons.add_child(_button(Night.words("title").credits, credits, false, 240))
	fp.buttons.add_child(_button(w.title, title, false, 240))
	Sfx.fx("paper")


func credits() -> void:
	_clear("credits")
	_picture("yard", 0.94)
	var v := _column(900)
	v.add_theme_constant_override("separation", 8)
	for r in Night.Data.table("jam").words.credits:
		if str(r[1]) == "":
			v.add_child(FightHud.words(str(r[0]).to_upper(), 34 if v.get_child_count() == 0 else 24, Poster.CREAM))
		else:
			v.add_child(_text("%s: %s" % [r[0], r[1]], 20))
	v.add_child(_row([_button(Night.words("page").title, title, true, 220)]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if SettingsSheet.close_open(self):
			return
		if where == "title":
			get_tree().quit()
		else:
			title()
