extends SceneTree
## QoL step 1 check (Nov 25): focus-out saves the run and the half-made plan, Continue
## brings the plan back, back closes the picker then leaves to the title, and the fight
## pauses behind a menu on back / focus-out. Saves a render of the pause menu.
## xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/qol_check.gd

const RunState = preload("res://scripts/sim/run_state.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const ScreenFit = preload("res://tools/screen_fit.gd")
const Swipe = preload("res://scripts/swipe.gd")

var ok := true


var settings_done := false
var bug_done := false
var fight_done := false
var reach_done := false
var weeks_done := 0
var edges_done := false


func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


func _run() -> void:
	# An old build's save (no version field) is set aside, never loaded, never a crash (NOOT scope, Dec 15).
	var old := FileAccess.open("user://run.save", FileAccess.WRITE)
	old.store_string(JSON.stringify({"run_seed": 5, "week": 2, "cash": 4, "zones": {}, "teodor": {}}))
	old.close()
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	var g = current_scene
	expect(not g._has_save() and not FileAccess.file_exists("user://run.save")
		and FileAccess.file_exists("user://run.save.old") and g.on_title, "an old save is set aside, the title still opens")
	g._continue_run()   # a stray Continue on nothing lands on the title
	await _frames(2)
	expect(g.on_title, "Continue with no usable save stays on the title")
	var junk := FileAccess.open("user://run.save", FileAccess.WRITE)
	junk.store_string("not json {")
	junk.close()
	expect(not g._has_save(), "a broken save file is set aside too")
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	await _frames(2)
	var op: int = g.s.ready_operatives()[0]
	g.plan[op] = {"action": "lay_low", "op": op, "zone": "", "choice": ""}
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(FileAccess.file_exists(g.PLAN_PATH), "focus-out saves the half-made plan")
	# Back: picker open -> closes it; on the district -> title; on the title -> (would quit).
	g._pick_action(op)
	await _frames(2)
	g._go_back()
	await _frames(2)
	expect(g.overlay == null and not g.on_title, "back closes the action picker")
	g._go_back()
	await _frames(2)
	expect(g.on_title, "back from the district goes to the title")
	# Fresh scene, Continue: the plan comes back.
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	g = current_scene
	g._continue_run()
	await _frames(2)
	expect(g.plan.has(op) and g.plan[op].action == "lay_low", "Continue restores the plan")
	# A new run drops the old plan.
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	expect(not FileAccess.file_exists(g.PLAN_PATH) and g.plan.is_empty(), "new run clears the old plan")
	# The fight pauses on back, resumes on back, and pauses on focus-out.
	g._fight_now()
	await _frames(20)
	var t = current_scene
	t._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	expect(paused and t.pause_layer != null, "back pauses the fight")
	await _frames(3)
	if DisplayServer.get_name() != "headless":  # CI runs headless: no pixels to save
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://docs/renders/ui/7_paused.png"))
	t._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	expect(not paused and t.pause_layer == null, "back again resumes")
	t._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(3)
	expect(paused, "leaving the app pauses the fight")
	t._quit_fight()
	await _frames(6)
	expect(not paused and current_scene.scene_file_path.ends_with("game.tscn") and current_scene.on_title, "quit goes to the title")
	await _settings_checks()
	expect(settings_done, "settings checks ran to the end (a script error stops them early)")
	await _bug_checks()
	expect(bug_done, "bug report checks ran to the end")
	await _fight_save_checks()
	expect(fight_done, "mid-fight save checks ran to the end")
	await _swipe_lists()
	await _swipe_edges()
	expect(edges_done, "swipe edge checks ran to the end")
	await _desk_tap_checks()
	await _fit_cases()
	await _touch_first_weeks()
	await _reach_checks()
	expect(reach_done, "reach checks ran to the end")
	expect(weeks_done == 3, "the first three weeks were played by touch at every text size (%d of 3)" % weeks_done)
	print("QOL PASS" if ok else "QOL FAIL")
	quit(0 if ok else 1)


func _shot(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await _frames(4)
		root.get_viewport().get_texture().get_image().save_png(
			ProjectSettings.globalize_path("res://docs/renders/ui/" + name))


## QoL step 2: the settings sheet opens from the title, TEXT SIZE scales the run's text,
## LOW GRAPHICS cuts the fight's 3D cost, and the choices persist.
func _settings_checks() -> void:
	var st = root.get_node_or_null("Settings")
	expect(st != null, "Settings autoload is loaded")
	if st == null:
		return
	st.values = st.DEFAULTS.duplicate()
	var g = current_scene
	g.show_title()
	await _frames(2)
	var sheet = g.SettingsSheet.open(g, g.show_title)
	await _frames(2)
	expect(sheet.find_child("music", true, false) != null and sheet.find_child("done", true, false) != null, "settings sheet opens from the title")
	await _shot("8_settings.png")
	var tb: Button = sheet.find_child("text_size", true, false)
	tb.pressed.emit()
	tb.pressed.emit()
	await _frames(2)
	expect(int(st.get_value("text_size")) == 2, "TEXT SIZE steps to HUGE")
	expect(g._label("x", 20, Color.WHITE).get_theme_font_size("font_size") == 26, "HUGE text scales a 20 px label to 26")
	for c in g.get_children():
		if c is CanvasLayer and c.layer == 30:
			c.queue_free()
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	await _frames(3)
	await _shot("9_district_huge_text.png")
	st.set_value("text_size", 0)
	var cfg := ConfigFile.new()
	expect(cfg.load(st.PATH) == OK and int(cfg.get_value("settings", "text_size", -1)) == 0, "settings are saved to disk")
	st.set_value("low_graphics", true)
	g._fight_now()
	await _frames(20)
	var t = current_scene
	expect(is_equal_approx(t.get_viewport().scaling_3d_scale, 0.75) and not t.moon.shadow_enabled and t.rain.amount == 500, "LOW GRAPHICS: 75% 3D, no shadows, less rain")
	st.set_value("low_graphics", false)
	await _frames(2)
	expect(is_equal_approx(t.get_viewport().scaling_3d_scale, 1.0) and t.moon.shadow_enabled, "HIGH GRAPHICS comes back live")
	t._set_paused(true)
	await _frames(2)
	expect(t.pause_layer.find_child("*", true, false) != null, "pause menu still builds")
	t.SettingsSheet.open(t)
	await _frames(2)
	t._back()
	await _frames(2)
	expect(paused and t.pause_layer != null and not _sheet_open(t), "back in the fight closes the sheet, stays paused")
	t._quit_fight()
	await _frames(6)
	g = current_scene
	g.show_title()
	g.SettingsSheet.open(g, g.show_title)
	await _frames(2)
	g._go_back()
	await _frames(2)
	expect(g.on_title and not _sheet_open(g), "back on the title closes the sheet, doesn't quit")
	# A corrupt settings file falls back to safe values (gamma 0 would black the screen).
	var bad := ConfigFile.new()
	bad.set_value("settings", "gamma", "oops")
	bad.set_value("settings", "music", [1, 2])
	bad.set_value("settings", "low_graphics", "false")
	bad.set_value("settings", "text_size", 9)
	bad.save(st.PATH)
	st.load_settings()
	expect(st.get_value("gamma") == 1.0 and st.get_value("music") == 0.8 and st.get_value("low_graphics") == false and st.get_value("text_size") == 2, "corrupt settings file falls back safely")
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()
	settings_done = true


func _sheet_open(n: Node) -> bool:
	for c in n.get_children():
		if c is CanvasLayer and c.has_meta("sheet_close") and not c.is_queued_for_deletion():
			return true
	return false


## QoL step 3: REPORT A BUG from the settings sheet; the report carries the version and
## the scene's state (district and fight) without the tester typing it.
func _bug_checks() -> void:
	var g = current_scene
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	await _frames(2)
	var sheet = g.SettingsSheet.open(g, g.show_title)
	await _frames(2)
	var rb: Button = sheet.find_child("report_bug", true, false)
	expect(rb != null, "settings sheet has REPORT A BUG")
	if rb == null:
		return
	rb.pressed.emit()
	await _frames(2)
	var bug: CanvasLayer = null
	for c in g.get_children():
		if c is CanvasLayer and c.layer == 31:
			bug = c
	expect(bug != null and bug.find_child("note", true, false) != null and bug.find_child("send", true, false) != null and bug.find_child("copy", true, false) != null, "bug report opens with note, send, copy")
	if bug == null:
		return
	(bug.find_child("note", true, false) as TextEdit).text = "Shoot button did nothing"
	await _shot("10_bug_report.png")
	var BugReport = load("res://scripts/ui/bug_report.gd")
	var txt: String = BugReport.report_text("Shoot button did nothing", self)
	var Config = load("res://scripts/config.gd")
	expect(txt.begins_with("Shoot button did nothing") and txt.contains(Config.version_label()) and txt.contains("week 1") and txt.contains("screen district"), "report has the note, version and run state")
	var url: String = BugReport.issue_url(txt)
	expect(url.contains("/issues/new?labels=bug") and not url.contains(" "), "SEND makes an encoded GitHub issue link")
	expect(BugReport.issue_url(BugReport.report_text("é ".repeat(5000), self)).length() < 8000, "a huge note still makes a working link")
	g._go_back()
	await _frames(2)
	expect(not is_instance_valid(bug) or bug.is_queued_for_deletion(), "back closes the bug report first")
	expect(_sheet_open(g), "settings sheet is still under it")
	g._go_back()
	await _frames(2)
	expect(not _sheet_open(g) and is_instance_valid(g), "back again closes settings")
	expect(BugReport.report_text("", self).contains("came from district"), "from the title, the report says which run screen you left")
	g._fight_now()
	await _frames(20)
	var ftxt: String = BugReport.report_text("", self)
	expect(ftxt.contains("fight turn 1") and ftxt.contains("hp"), "fight reports carry turn and units")
	# Play stats (item 7 step 2): runs and fights are logged, leaving logs where, reports carry the summary.
	var stn: Node = root.get_node_or_null("Stats")
	expect(stn != null, "Stats autoload is there")
	if stn != null:
		stn._mark_running(stn.where_now())
		stn._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		var evs: Array = stn.events()
		var names := evs.slice(-6).map(func(e): return e.e)   # this check's own events: run_start ... fight_start, left
		expect(names.has("run_start") and names.has("fight_start") and evs[-2].e == "fight_start" and evs[-2].p.get("kind") == "fight now", "stats log runs and fights (%s)" % str(names))
		expect(evs[-1].e == "left" and str(evs[-1].p.at).begins_with("fight turn"), "leaving logs the screen (%s)" % str(evs[-1]))
		stn._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		expect(stn.events()[-1].e == "left" and stn.events().size() == evs.size(), "pause right after focus-out doesn't log twice")
		stn._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		expect(BugReport.report_text("", self).contains("stats: sessions"), "bug reports carry the stats summary")
	current_scene._quit_fight()
	await _frames(6)
	bug_done = true


## QoL step 4: a run's fight saves at each of your turns and on quit; Continue drops you back
## into it at that turn; finishing the fight or starting a new run clears it.
func _fight_save_checks() -> void:
	var FightSave = load("res://scripts/fight_save.gd")
	var g = current_scene
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	await _frames(2)
	expect(not FightSave.exists(), "a new run has no saved fight")
	var seed_now: int = g.s.run_seed
	Engine.set_meta("mission", {"state": g.s, "entries": [], "teodor_before": g.s.teodor.duplicate(true),
		"params": {"guards": 5, "legitimacy": 1, "seed": 4, "squad": [
			{"name": "You", "op": 0, "is_you": true}, {"name": "Mara", "op": 1, "is_you": false}]}})
	change_scene_to_file("res://scenes/tactical.tscn")
	await _frames(20)
	var t = current_scene
	expect(FightSave.exists(), "the fight saves as it starts")
	t._on_end_turn()
	await _frames(90)
	t.battle.units[0].hp = 1
	var want := var_to_str(t.battle.to_dict())
	expect(t.battle.turn == 2, "played into turn 2")
	t._set_paused(true)
	await _frames(2)
	expect(t.pause_layer.find_child("*", true, false) != null, "pause menu builds")
	t._quit_fight()
	await _frames(6)
	g = current_scene
	expect(g.on_title and _has_button(g, "CONTINUE FIGHT"), "the title offers CONTINUE FIGHT")
	await _shot("11_title_continue_fight.png")
	g._continue_run()
	await _frames(30)
	t = current_scene
	expect(t.scene_file_path.ends_with("tactical.tscn") and var_to_str(t.battle.to_dict()) == want, "Continue resumes the fight at the saved turn, hurt unit and all")
	await _shot("11_fight_resumed.png")
	# A stale save (another run's) is ignored and removed.
	expect(FightSave.load_for(seed_now + 1, 1).is_empty() and not FightSave.exists(), "another run's fight save is dropped")
	# A fight saved after it ended (squad down on the regime's turn, then the app was killed on
	# the result screen) resumes to its result panel, and Back to the week still works.
	for u in t.battle.units:
		if u.side == "us":
			u.hp = 0
			u.dead = true
	t._on_end_turn()
	await _frames(90)
	expect(t.battle.is_over() and t.result_panel.visible and FightSave.exists(), "an ended fight is saved with its result up")
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	current_scene._continue_run()
	await _frames(30)
	t = current_scene
	expect(t.scene_file_path.ends_with("tactical.tscn") and t.battle.is_over() and t.result_panel.visible, "resuming an ended fight shows its result, not an empty street")
	t._return_to_run(t.battle.mission_result())
	await _frames(10)
	expect(not FightSave.exists(), "finishing the fight clears the save")
	current_scene.get_tree().paused = false
	# "Quit and replan the week" (Duff, Nov 26): drops the saved fight; Continue replays the week
	# from planning with the same plan, and the diversion isn't paid twice.
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	g = current_scene
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	g.s.week = 2
	g.s.cash = 6
	g._save()
	var ready: Array = g.s.ready_operatives()
	g.plan = {ready[0]: {"action": "signal_box", "op": ready[0], "zone": "", "choice": ""},
		ready[1]: {"action": "diversion", "op": ready[1], "zone": "dorms", "choice": ""}}
	g._resolve(g.plan.values())  # the real launch path, no focus-out while planning
	await _frames(25)
	t = current_scene
	expect(t.scene_file_path.ends_with("tactical.tscn") and t.mission_meta.state.cash == 5, "a week with a diversion launches the Signal Box (cash 6 -> 5)")
	t._set_paused(true)
	await _frames(2)
	var rp: Button = t.pause_layer.find_child("replan", true, false)
	expect(rp != null and FightSave.exists(), "a run fight's pause menu offers Quit and replan the week")
	await _shot("12_pause_replan.png")
	if rp != null:
		rp.pressed.emit()
	await _frames(6)
	g = current_scene
	expect(not paused and not FightSave.exists() and g.on_title and _has_button(g, "CONTINUE"), "replan drops the saved fight; the title says CONTINUE")
	g._continue_run()
	await _frames(3)
	expect(g.where == "district" and g.s.week == 2 and g.s.cash == 6, "Continue replays week 2 from planning, diversion not paid")
	expect(g.plan.size() == 2 and g.plan.values().any(func(e): return e.action == "signal_box"), "the week's plan comes back")
	# Fight now (no run behind it) must never touch a run's saved fight.
	var RS = load("res://scripts/sim/run_state.gd")
	var keep = RS.create(5)
	Engine.set_meta("mission", {"params": {"guards": 5, "legitimacy": 1, "seed": 4, "squad": [
		{"name": "You", "op": 0, "is_you": true}]}})
	change_scene_to_file("res://scenes/tactical.tscn")
	await _frames(20)
	t = current_scene
	FightSave.save({"state": keep, "entries": [], "teodor_before": {}, "params": {}}, t.battle)
	t._return_to_run(t.battle.mission_result())
	await _frames(10)
	expect(FightSave.exists(), "finishing Fight now keeps the run's saved fight")
	FightSave.clear()
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	fight_done = true


func _has_button(n: Node, text: String) -> bool:
	for b in n.find_children("*", "Button", true, false):
		if b.text == text:
			return true
	return false


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = root.get_final_transform() * at
		mb.global_position = mb.position
		Input.parse_input_event(mb)
		Input.flush_buffered_events()
		await process_frame


## The check itself, on pages built to fool it (Vig, Dec 22: it passed a button cut off inside a list that can't scroll).
func _fit_cases() -> void:
	for c in ScreenFit.cases():
		root.add_child(c[1])
		await _frames(3)
		var said := ScreenFit.problems(c[1], Rect2(0, 0, 1280, 720))
		expect(said.is_empty() == c[2], "%s: %s" % [c[0], "reachable" if said.is_empty() else said[0]])
		c[1].queue_free()
		await _frames(1)


## A finger, not code: a screen touch where `at` is drawn, with the click Godot makes of it.
func _finger(at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = down
	t.position = root.get_final_transform() * at
	Input.parse_input_event(t)
	Input.flush_buffered_events()
	await process_frame


## Touches the button that says `text` (or is `b`). False if there is none, or a finger can't get to it as it is drawn:
## the point touched has to be on the canvas and inside every box that clips it.
func _touch(from: Node, text: String, b: BaseButton = null) -> bool:
	if b == null:
		b = _button(from, text)
	if b == null or b.disabled or not b.is_visible_in_tree():
		return false
	var at := b.get_global_rect().get_center()
	for i in range(12):
		if _shown(b).has_point(at):
			break
		# Under the fold: swipe the list it is in, like a thumb would.
		var list := ScreenFit._scroller(b)
		if list == null:
			return false
		var box := list.get_global_rect().intersection(root.get_visible_rect())
		var way := -1.0 if at.y > box.get_center().y else 1.0
		await _swipe(box.get_center() - Vector2(0, way * box.size.y * 0.3), way * box.size.y * 0.6)
		var now := b.get_global_rect().get_center()
		if now.is_equal_approx(at):
			return false   # it doesn't scroll any further
		at = now
	if not _shown(b).has_point(at):
		return false
	await _finger(at, true)
	await _finger(at, false)
	await _frames(3)
	return true


## The part of the screen this control can show in: the canvas, less whatever clips it.
func _shown(c: Control) -> Rect2:
	var view := root.get_visible_rect()
	var p := c.get_parent()
	while p != null:
		if p is Control and p.clip_contents:
			view = view.intersection(p.get_global_rect())
		p = p.get_parent()
	return view


func _swipe(from: Vector2, dy: float) -> void:
	await _finger(from, true)
	var steps := 8
	for i in range(1, steps + 1):
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = root.get_final_transform() * (from + Vector2(0, dy * i / steps))
		d.relative = root.get_final_transform().basis_xform(Vector2(0, dy / steps))
		Input.parse_input_event(d)
		Input.flush_buffered_events()
		await process_frame
	await _finger(from + Vector2(0, dy), false)
	await create_timer(0.5).timeout   # let it coast to a stop


## Vig, Dec 22: weeks 1 to 3 and the first fight's brief, start to finish by touch. Nothing here presses a button in
## code; the only thing it reads from the game is which screen it is on.
func _touch_first_weeks() -> void:
	var st = root.get_node("Settings")
	for size in range(st.TEXT_SCALES.size()):
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		for f in ["user://run.save", "user://plan.save", "user://fight.save"]:
			DirAccess.remove_absolute(f)
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(5)
		var g = current_scene
		var ok := await _touch(g, "NEW GAME") and await _touch(g, "BEGIN")
		await _frames(5)
		ok = ok and await _touch(g, "SKIP")
		ok = ok and await _touch_to(func(): return g.where == "district" and g.s.week == 1)
		expect(ok, "touch, text size %d: title, creator and opening to week 1" % size)
		ok = ok and await _touch(g, "END WEEK 1") and await _touch_to(func(): return g.where == "district" and g.s.week == 2)
		expect(ok, "touch, text size %d: END WEEK 1, then on to week 2" % size)
		# Week 2: You lead the Signal Box op. Its tile is one of the picker's, found by what is written on it.
		ok = ok and await _touch(g, "Assign a job")
		var tile := _tile(g, "Signal box op") if ok else null
		ok = ok and tile != null and await _touch(g, "", tile) and await _touch(g, "END WEEK 2")
		ok = ok and await _touch_to(func(): return current_scene.get("battle") != null)
		await _frames(12)
		var t = current_scene
		expect(ok and t.battle != null and t.battle.rescue and t.brief_panel != null, "touch, text size %d: the op planned, week 2 ended, and the first fight opens on its brief" % size)
		if not ok:
			continue
		var said: String = "\n".join(t.brief_panel.find_children("*", "Label", true, false).map(func(l): return l.text))
		var problems := ScreenFit.problems(t.brief_panel, root.get_visible_rect())
		expect(said.contains("This first time") and problems.is_empty(), "text size %d: the brief says nobody dies this time and its button can be reached %s" % [size, problems])
		ok = await _touch(t.brief_panel, "Go")
		await _frames(3)
		expect(ok and (t.brief_panel == null or not is_instance_valid(t.brief_panel) or t.brief_panel.is_queued_for_deletion() or not t.brief_panel.visible), "touch, text size %d: Go closes the brief" % size)
		# Everyone walks straight back out: they start on the south edge.
		for i in range(8):
			if t.battle.is_over():
				break
			await _touch(t, "Leave")
		ok = t.battle.is_over()
		await _frames(30)
		ok = ok and await _touch(t, "Back to the week")
		await _frames(8)
		g = current_scene
		ok = ok and await _touch_to(func(): return current_scene.where == "district" and current_scene.s.week == 3)
		expect(ok, "touch, text size %d: the squad leaves, and the run goes on to week 3" % size)
		g = current_scene
		ok = ok and await _touch(g, "END WEEK 3") and await _touch_to(func(): return g.where == "district" and g.s.week == 4)
		expect(ok, "touch, text size %d: END WEEK 3, then on to week 4" % size)
		if ok:
			weeks_done += 1
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()


## Touches its way through whatever is between two screens (scenes, choices, reports) until `there` says we arrived.
func _touch_to(there: Callable) -> bool:
	for i in range(60):
		await _frames(2)
		if there.call():
			return true
		var g = current_scene
		if g.get("screen") == null:
			return false
		var from: Node = g.overlay if g.get("overlay") != null else g.screen
		var went := false
		for words in ["CONTINUE", "PLAN WEEK", "TO THE"]:
			if await _touch(from, words):
				went = true
				break
		if not went:   # a choice: the last one offered
			var bs := from.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)
			if bs.is_empty():
				await _frames(4)
			elif not await _touch(from, "", bs[-1]):
				return false
	return false


func _tile(n: Node, text: String) -> Button:
	for l in n.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text.contains(text):
			var p := l.get_parent()
			while p != null and not (p is Button):
				p = p.get_parent()
			if p != null:
				return p
	return null


## Dec 22 (review): on a new game END WEEK 1 sat below the screen and nothing scrolled, so nobody could leave
## week 1. The other checks start with tutorial off and fire buttons in code, so they never saw it. This one starts
## a game the way a player does, ends week 1 with a tap where the button is drawn, then looks at every Rail Yards
## week, scene with choices, sheet and fight screen at each text size for a button nobody can get to.
func _reach_checks() -> void:
	var st = root.get_node("Settings")
	for size in range(st.TEXT_SCALES.size()):
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(5)
		var g = current_scene
		var bad: Array[String] = []
		var seen := 0
		await _reach(g, "title", bad)
		g.new_opts = {}
		g.Screens.new_game(g)
		await _reach(g, "creator", bad)
		g._new_run()   # as the creator's BEGIN does, lessons and all
		await _reach(g, "week 1", bad)
		expect(g.where == "district" and g.screen.find_child("lesson", true, false) != null, "a new game opens on week 1 with its lesson (text size %d)" % size)
		var end: Button = _button(g, "END WEEK 1")
		var there := end != null
		if there:
			await _click(end.get_global_rect().get_center())
			await _frames(3)
		expect(there and g.where != "district", "a tap on END WEEK 1 ends week 1 (text size %d, now %s)" % [size, g.where])
		# Every week of the yards: three free, one hurt, and a cell of six; then each of the pickers.
		for week in range(1, RunState.MAX_WEEKS + 1):
			for crew in [3, 6]:
				g.s.week = week
				g.s.phase = "yards"
				while g.s.operatives.size() < crew:
					g.s.operatives.append({"name": "Hand %d" % g.s.operatives.size(), "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false})
				g.s.operatives.resize(crew)
				g.s.operatives[crew - 1].out_weeks = week % 2
				g.plan = {}
				g.show_district()
				seen += 1
				await _reach(g, "week %d, cell of %d" % [week, crew], bad)
			g._pick_action(g.s.ready_operatives()[0])
			await _reach(g, "week %d, the action picker" % week, bad)
			g._close_overlay()
		# The scenes that ask the most, stopped on their choices.
		for node in ["talk_menu", "confess", "brisa_menu", "corvina_menu", "dream"]:
			g._play_scenes([{"node": node}], [], func(): pass)
			for i in range(30):
				if not g.screen.find_children("*", "Button", true, false).any(func(b): return b.text.contains("CONTINUE")):
					break
				g._dialogue_step()
				await _frames(1)
			await _reach(g, "scene " + node, bad)
		var sheet: CanvasLayer = g.SettingsSheet.open(g, g.show_title)
		await _reach(g, "settings", bad, sheet)
		sheet.find_child("report_bug", true, false).pressed.emit()
		await _frames(2)
		for c in g.get_children():
			if c is CanvasLayer and c.layer == 31:
				await _reach(g, "report a bug", bad, c)
		g._go_back()
		g._go_back()
		g._fight_now()
		await _frames(20)
		var t = current_scene
		await _reach(t, "fight, the brief", bad, t.brief_panel)
		t._close_card()
		await _reach(t, "fight", bad)
		t._set_paused(true)
		await _reach(t, "fight, paused", bad, t.pause_layer)
		t._quit_fight()
		await _frames(6)
		for line in bad:
			print("  out of reach: ", line)
		expect(seen == RunState.MAX_WEEKS * 2 and bad.is_empty(), "every button on those screens can be reached at text size %d (%d can't)" % [size, bad.size()])
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()
	reach_done = true


func _reach(scene: Node, name: String, bad: Array[String], from: Node = null) -> void:
	await _frames(3)
	if from == null:
		from = scene
		if scene.get("overlay") != null and scene.get("screen") != null:
			from = scene.overlay   # a sheet covers the page under it
		elif scene.get("screen") != null:
			from = scene.screen
	for p in ScreenFit.problems(from, root.get_visible_rect()):
		bad.append(name + ": " + p)


## The job list, swiped from wherever a finger lands (Dec 22: on a tester's iPhone it said "more below" and was right, but a
## swipe only took in the thin gaps between the cards, so See Teodor was out of reach). A swipe scrolls and presses
## nothing, See Teodor can be got to and tapped, and a tap that wobbles is still a tap.
func _swipe_lists() -> void:
	var st = root.get_node("Settings")
	for size in st.TEXT_SCALES.size():
		st.set_value("text_size", size)
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(4)
		var g = current_scene
		g.new_opts = {"tutorial": false}
		g._new_run()
		g.s.week = 3
		g.s.teodor.state = "met"
		g.show_district()
		await _frames(3)
		if size == 2:
			await _swipe_all(g, g.screen, "the week's page at HUGE")
		expect(await _touch(g, "Assign a job") and g.overlay != null, "text size %d: a tap opens the job list" % size)
		var lists: int = await _swipe_all(g, g.overlay, "text size %d: the job list" % size)
		expect(lists == 1, "text size %d: the job list runs past the screen" % size)
		var sc: ScrollContainer = g.overlay.find_children("*", "ScrollContainer", true, false)[0]
		sc.scroll_vertical = 0
		await _frames(2)
		await _swipe(sc.get_global_rect().position + sc.size * Vector2(0.25, 0.85), -sc.size.y * 0.7)
		if size > 0:
			await _swipe(sc.get_global_rect().position + sc.size * Vector2(0.25, 0.85), -sc.size.y * 0.7)
		var teodor := _tile(g.overlay, "See Teodor")
		var seen := teodor != null and _shown(teodor).has_point(teodor.get_global_rect().get_center())
		expect(seen, "text size %d: a thumb on the cards brings See Teodor up" % size)
		if not seen:
			continue
		var at := teodor.get_global_rect().get_center()
		await _finger(at, true)
		for i in 3:   # a thumb that wobbles six pixels
			var d := InputEventScreenDrag.new()
			d.position = root.get_final_transform() * (at + Vector2(0, -2.0 * (i + 1)))
			d.relative = root.get_final_transform().basis_xform(Vector2(0, -2))
			Input.parse_input_event(d)
			Input.flush_buffered_events()
			await process_frame
		await _finger(at + Vector2(0, -6), false)
		await _frames(3)
		expect(g.overlay == null and g.plan.size() == 1 and g.plan.values()[0].action == "see_teodor", "text size %d: a shaky tap on See Teodor sends someone (%s)" % [size, g.plan])
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()


## Codex, Dec 22 (review of #52): Teodor's card on the week's page listens for the finger lifting, not for a button press, so
## a swipe that began on it also turned its hint on. And the pages that rarely run past the screen (the week, its report,
## the endings) were never made to, so their swipes were never tried. Here they do.
func _swipe_edges() -> void:
	var st = root.get_node("Settings")
	for size in [0, 2]:
		st.set_value("text_size", size)
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(4)
		var g = current_scene
		g.new_opts = {"tutorial": false}
		g._new_run()
		await _frames(3)
		var sc := _too_long(g.teodor_tag)
		await _frames(3)
		expect(await _swipe_all(g, g.screen, "text size %d: the week's page" % size) >= 1, "text size %d: the week's page runs past the screen" % size)
		expect(g.teodor_hint == "", "text size %d: none of those swipes turned Teodor's hint on" % size)
		for case in [["a 60 px swipe up", [-60], 0, false], ["a 60 px swipe down", [60], 100, false], ["up 60 and back again", [-60, 60], 0, false],
				["a 20 px swipe", [-20], 0, false], ["a 13 px wobble", [-13], 0, true], ["a 10 px wobble", [-10], 0, true], ["a still tap", [], 0, true]]:
			g.teodor_hint = ""
			sc.scroll_vertical = 0
			await _frames(2)
			sc.scroll_vertical = mini(case[2], int(g.teodor_tag.get_global_rect().get_center().y - sc.get_global_rect().position.y) - 10)
			await _frames(2)
			var from := sc.scroll_vertical
			var most: int = await _drag(g.teodor_tag.get_global_rect().get_center(), case[1], sc)
			expect((g.teodor_hint != "") == case[3], "text size %d: %s on Teodor's card %s" % [size, case[0], "is a tap" if case[3] else "is not a tap"])
			expect((most > 0) != case[3], "text size %d: %s on Teodor's card moves the page %d px (from %d)" % [size, case[0], most, from])
		# The page starts to move past 14 px, and that is where a tap ends too: 14 is a tap, 16 is a swipe. And a second finger landing on the card doesn't turn the first one's swipe into a tap.
		for px in [14, 16]:
			g.teodor_hint = ""
			sc.scroll_vertical = 0
			await _frames(2)
			var went: int = await _drag(g.teodor_tag.get_global_rect().get_center(), [-px], sc)
			expect((g.teodor_hint != "") == (px == 14) and (went > 0) == (px == 16), "text size %d: %d px on the card %s" % [size, px, "is still a tap, and the page stays" if px == 14 else "is a swipe, and the page moves"])
		g.teodor_hint = ""
		sc.scroll_vertical = 0
		await _frames(2)
		var on_card: Vector2 = g.teodor_tag.get_global_rect().get_center()
		await _point(0, on_card, true)
		for i in 6:
			await _point(0, on_card + Vector2(0, -10.0 * (i + 1)), true, true)
		await _point(1, g.teodor_tag.get_global_rect().get_center() + Vector2(60, 0), true)
		await _point(0, on_card + Vector2(0, -60), false)
		expect(g.teodor_hint == "", "text size %d: a second finger on the card leaves the first finger's swipe a swipe" % size)
		await _point(1, g.teodor_tag.get_global_rect().get_center() + Vector2(60, 0), false, false, true)
		await create_timer(0.4).timeout
		expect(g.teodor_hint == "", "text size %d: a touch the phone takes back is not a tap" % size)
		sc.scroll_vertical = 0
		await _frames(2)
		await _finger(g.teodor_tag.get_global_rect().get_center(), true)
		await _finger(g.teodor_tag.get_global_rect().get_center(), false)
		expect(g.teodor_hint != "", "text size %d: and the next plain tap on the card still answers" % size)
		expect(await _touch(g, "END WEEK") and await _touch_to(func(): return g.where == "report"), "text size %d: on to the report" % size)
		for list in g.screen.find_children("*", "ScrollContainer", true, false):
			_too_long(list.get_child(0).get_child(0))
		await _frames(3)
		expect(await _swipe_all(g, g.screen, "text size %d: the report" % size) >= 1, "text size %d: the report runs past the screen" % size)
		g.show_title()
		await _frames(2)
		g.Screens.endings_seen(g)
		await _frames(3)
		# A list inside a sheet. The sheet itself fits, so only the list ever scrolls; two that both did would fight over the finger.
		expect(await _swipe_all(g, g.overlay, "text size %d: the endings" % size) == 1, "text size %d: the endings' list runs past its sheet, and the sheet fits the screen" % size)
	# A touch the phone takes back presses no button either. (That a browser tells the game so: tools/web_cancel_check.js.)
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	current_scene.new_opts = {"tutorial": false}
	current_scene._new_run()
	await _frames(3)
	var job := _button(current_scene, "Assign a job").get_global_rect().get_center()
	await _point(0, job, true)
	await _point(0, job, false, false, true)
	await _frames(3)
	expect(current_scene.overlay == null, "a touch the phone takes back leaves Assign a job unpressed")
	await _finger(job, true)
	await _finger(job, false)
	await _frames(3)
	expect(current_scene.overlay != null, "and a tap on it still opens the jobs")
	# Beside a small sheet a tap means Cancel; a touch taken back there means nothing.
	current_scene._overlay_box("Recruit where?")
	await _frames(3)
	await _point(0, Vector2(30, 360), true)
	await _point(0, Vector2(30, 360), false, false, true)
	await _frames(3)
	expect(current_scene.overlay != null, "a touch the phone takes back beside a sheet leaves it open")
	await _finger(Vector2(30, 360), true)
	await _finger(Vector2(30, 360), false)
	await _frames(3)
	expect(current_scene.overlay == null, "and a tap there still closes it")
	var lift := InputEventScreenTouch.new()
	lift.index = 3
	var click := InputEventMouseButton.new()
	click.device = InputEvent.DEVICE_ID_EMULATION
	expect(Swipe.lifted(lift) == 3 and Swipe.lifted(click) == -1 and Swipe.lifted(InputEventMouseButton.new()) == Swipe.NOT_A_LIFT and Swipe.lifted(InputEventScreenDrag.new()) == Swipe.NOT_A_LIFT, "only lifted fingers, and the clicks made out of them, are looked up")
	# The fight's own cards take a tap anywhere on them, as a touch or as the click made out of it.
	var fight = load("res://scripts/tactics/tactical.gd")
	var hits := [0]
	var card := Control.new()
	root.add_child(card)
	var watcher = fight.new()
	click.button_index = MOUSE_BUTTON_LEFT
	for taken in [true, false]:
		for ev in [click, lift]:
			ev.canceled = taken
			watcher._card_touch(ev, card, func(): hits[0] += 1, true)
		expect(hits[0] == (0 if taken else 2), "a touch %s on a fight's card %s" % (["the phone takes back", "presses nothing"] if taken else ["lifted", "presses it"]))
	watcher.free()
	card.queue_free()
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()
	edges_done = true


## One of several fingers: down, moved or up, or taken back by the phone.
func _point(index: int, at: Vector2, down: bool, moved := false, taken_back := false) -> void:
	var e: InputEvent
	if moved:
		e = InputEventScreenDrag.new()
	else:
		e = InputEventScreenTouch.new()
		e.pressed = down
		e.canceled = taken_back
	e.index = index
	e.position = root.get_final_transform() * at
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


## Makes the list something sits in longer than the screen, and hands that list back.
func _too_long(inside: Control) -> ScrollContainer:
	var p: Node = inside
	while not p.get_parent() is ScrollContainer:
		p = p.get_parent()
	var more := Control.new()
	more.custom_minimum_size = Vector2(10, 900)
	more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if p is VBoxContainer:
		p.add_child(more)
	else:
		p.custom_minimum_size.y = 1400
	return p.get_parent()


## One finger down, along each leg in turn, then up. Says how far the list moved at most.
func _drag(from: Vector2, legs: Array, sc: ScrollContainer) -> int:
	var began := sc.scroll_vertical
	var most := 0
	var at := from
	await _finger(at, true)
	for dy in legs:
		for i in 6:
			var d := InputEventScreenDrag.new()
			at.y += dy / 6.0
			d.position = root.get_final_transform() * at
			d.relative = root.get_final_transform().basis_xform(Vector2(0, dy / 6.0))
			Input.parse_input_event(d)
			Input.flush_buffered_events()
			await process_frame
			most = maxi(most, absi(sc.scroll_vertical - began))
	await _finger(at, false)
	await create_timer(0.4).timeout
	return maxi(most, absi(sc.scroll_vertical - began))


func _swipe_all(g, from: Node, what: String) -> int:
	var n := 0
	for sc: ScrollContainer in from.find_children("*", "ScrollContainer", true, false):
		var bar := sc.get_v_scroll_bar()
		if not sc.is_visible_in_tree() or bar.max_value - bar.page < 8.0:
			continue
		n += 1
		var box := sc.get_global_rect()
		var stuck: Array[String] = []
		var where: String = g.where
		var over = g.overlay
		var planned := JSON.stringify(g.plan)
		for fx in [0.12, 0.37, 0.63, 0.88]:
			for fy in [0.45, 0.65, 0.9]:
				sc.scroll_vertical = 0
				await _frames(2)
				var spot := box.position + box.size * Vector2(fx, fy)
				await _swipe(spot, -minf(140.0, box.size.y * 0.4))
				if not is_instance_valid(sc) or g.where != where or g.overlay != over or JSON.stringify(g.plan) != planned:
					expect(false, "%s: a swipe from %s pressed something" % [what, spot])
					return n
				if sc.scroll_vertical <= 0:
					stuck.append(str(Vector2i(spot)))
				sc.scroll_vertical = 100
				await _frames(2)
				var down := sc.scroll_vertical
				await _swipe(spot, minf(140.0, box.size.y * 0.4))
				if not is_instance_valid(sc) or g.where != where or g.overlay != over or JSON.stringify(g.plan) != planned:
					expect(false, "%s: a swipe down from %s pressed something" % [what, spot])
					return n
				if sc.scroll_vertical >= down:
					stuck.append(str(Vector2i(spot)) + " down")
		expect(stuck.is_empty(), "%s: a swipe scrolls from anywhere on it (stuck from %d of 12: %s)" % [what, stuck.size(), ", ".join(stuck)])
	return n


func _button(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.contains(text):
			return b
	return null


## Dec 1 (Blitzo, build 75): "Recruit where?" stayed open after a tap beside Cancel; the unmet Teodor card looked
## tappable and did nothing.
func _desk_tap_checks() -> void:
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	var g = current_scene
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	await _frames(3)
	var op: int = g.s.ready_operatives()[0]
	g._after_action(op, "recruit")
	await _frames(4)
	var sheet: Control = g.overlay.find_children("*", "ScrollContainer", true, false)[0]
	expect(sheet.get_global_rect().size.y < 400, "the zone sheet is only as tall as its choices (%d px)" % sheet.get_global_rect().size.y)
	await _click(Vector2(40, 650))
	await _frames(3)
	expect(g.overlay == null and g.plan.is_empty(), "a tap beside the zone sheet cancels it (nothing planned)")
	g._after_action(op, "recruit")
	await _frames(4)
	var cancel: Button = g.overlay.find_children("*", "Button", true, false).filter(func(b): return b.text == "Cancel")[0]
	await _click(cancel.get_global_rect().get_center())
	await _frames(3)
	expect(g.overlay == null, "Cancel closes the zone sheet")
	g.show_district()
	await _frames(3)
	expect(g.teodor_tag != null and g.teodor_tag.is_visible_in_tree(), "the desk shows Teodor's tag")
	await _click(g.teodor_tag.get_global_rect().get_center())
	await _frames(3)
	expect(g.teodor_hint != "", "tapping Teodor's tag before you've met him says how to meet him")
	# A planned job comes off the plan with its labelled Clear button (Blitzo, build 76).
	g.plan[op] = {"action": "recruit", "op": op, "zone": "dorms", "choice": ""}
	g.show_district()
	await _frames(3)
	var clears: Array = g.find_children("clear_job", "Button", true, false)
	expect(clears.size() == 1 and clears[0].text.contains("Clear"), "a planned job shows a labelled Clear button")
	if clears.size() == 1:
		await _click(clears[0].get_global_rect().get_center())
		await _frames(3)
	expect(g.plan.is_empty(), "tapping Clear takes the job off the plan")
