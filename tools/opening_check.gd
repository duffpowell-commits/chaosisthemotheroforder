extends SceneTree
## Opening check (Dec 1, 2026): "Two Cuts" runs 15-20 s, SKIP works from the first frame (button tap, Esc,
## Android back), the natural end lands on week 1's desk, the Anchor is the only regime voice, captions are big
## enough for a phone, and scripts that call _new_run() bare still skip it.
## godot --headless --path . --script tools/opening_check.gd -> OPENING PASS

const Opening = preload("res://scripts/ui/opening.gd")
var ok := true


func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = root.get_final_transform() * at
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()


func _run() -> void:
	# 1. The script itself.
	expect(Opening.LENGTH >= 15.0 and Opening.LENGTH <= 20.0, "runs %.1f s (15-20 s)" % Opening.LENGTH)
	var speakers := {}
	for l in Opening.LINES:
		speakers[l[2]] = true
		expect(l[1] <= Opening.LENGTH and l[0] < l[1], "caption '%s' fits the timeline" % l[3])
		expect((l[1] - l[0]) * 15.0 >= String(l[3]).length() * 0.9, "'%s' stays up long enough to read" % l[3])
	expect(speakers.keys() == ["ANCHOR", "VOICE"], "only the Anchor speaks for the regime; the other voice is the phone's")
	expect(Opening.line_at(2.0)[2] == "ANCHOR" and Opening.line_at(10.0)[2] == "VOICE", "state TV first, then the phone")
	expect(Opening.line_at(Opening.LINES[1][0] + 0.1)[3] == "No residents were harmed.", "the Anchor's line is intact")

	# 1b. Every picture it loads ships: the web build once showed a blank TV because the still sat under an
	#     export exclude pattern (assets/ui/woodcut/opening_*). Check against both presets' exclude filters.
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	for sec in ["preset.0", "preset.1"]:
		var pats: PackedStringArray = String(presets.get_value(sec, "exclude_filter", "")).split(",", false)
		for path in [Opening.TV_FRAME, Opening.TV_STILL, Opening.PHONE_STILL]:
			var rel: String = path.trim_prefix("res://")
			var hit := ""
			for pat in pats:
				if rel.match(pat.strip_edges()):
					hit = pat.strip_edges()
			expect(hit == "", "%s ships in %s (excluded by '%s')" % [rel, presets.get_value(sec, "name", sec), hit])

	# 2. Through the game: NEW RUN plays it, SKIP ends it on the desk.
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	var g = current_scene
	g._new_run(true)
	await _frames(3)
	expect(g.opening != null and g.where != "district", "NEW RUN plays the opening before the desk")
	expect(FileAccess.file_exists(g.SAVE_PATH), "the run is saved before the opening (leaving mid-way keeps it)")
	var o = g.opening
	var skip: Button = o.skip_btn
	expect(skip.is_visible_in_tree() and skip.get_global_rect().size.y >= 64, "SKIP shows from the first frame, full size")
	expect(o.caption_text.get_theme_font_size("font_size") >= 28, "captions are at least 28 px")
	_tap(skip.get_global_rect().get_center())
	await _frames(3)
	expect(g.opening == null and g.where == "dialogue week_1" and g.s.week == 1, "tapping SKIP lands on week 1's first scene")

	# 3. Android back skips it (doesn't drop to the title).
	g._new_run(true)
	await _frames(3)
	g._go_back()
	await _frames(3)
	expect(g.opening == null and g.where == "dialogue week_1", "back skips the opening to the first scene, not the title")

	# 4. Esc skips it (desktop browsers).
	g._new_run(true)
	await _frames(3)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await _frames(3)
	expect(g.opening == null and g.where == "dialogue week_1", "Esc skips the opening")

	# 5. Played to the end: each cut shows in turn, then the desk.
	g._new_run(true)
	await _frames(2)
	o = g.opening
	o.advance(3.0)
	expect(o.tv.visible and not o.phone.visible and o.caption_who.text == "ANCHOR", "at 3 s: state TV, the Anchor captioned")
	# On every shape of phone the broadcast reaches the glass on all sides, unstretched, and the raid sits in the set's own screen.
	for shape in [Vector2i(844, 390), Vector2i(1280, 960), Vector2i(1280, 720)]:
		root.size = shape
		await _frames(4)
		var glass := root.get_visible_rect()
		var pic: Rect2 = o.tv_set.get_global_rect()
		var raid: Rect2 = o.tv_still.get_global_rect()
		expect(pic.grow(1.0).encloses(glass) and absf(pic.size.x / pic.size.y - 16.0 / 9.0) < 0.01, "%dx%d: the state TV fills the screen (%s of %s)" % [shape.x, shape.y, pic, glass.size])
		expect(absf(raid.position.x - (pic.position.x + pic.size.x * 0.205)) < 1.0 and absf(raid.size.x - pic.size.x * 0.59) < 1.0, "%dx%d: and the raid sits in its screen" % [shape.x, shape.y])
	o.advance(7.0)
	expect(o.phone.visible and not o.tv.visible and o.caption_who.text == "VOICE", "at 10 s: the phone video")
	o.advance(6.5)
	expect(o.title_card.visible and not o.caption_box.visible, "at 16.5 s: the title card")
	o.advance(2.0)
	await _frames(3)
	expect(g.opening == null and g.where == "dialogue week_1", "the natural end lands on the first scene")

	# 6. Scripts and the Continue fallback call _new_run() bare: no opening.
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	await _frames(2)
	expect(g.opening == null and g.where == "district", "_new_run() without the flag goes straight to the desk")

	print("OPENING PASS" if ok else "OPENING FAIL")
	quit(0 if ok else 1)
