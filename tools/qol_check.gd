extends SceneTree
## QoL step 1 check (Nov 25): focus-out saves the run and the half-made plan, Continue
## brings the plan back, back closes the picker then leaves to the title, and the fight
## pauses behind a menu on back / focus-out. Saves a render of the pause menu.
## xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/qol_check.gd

const RunState = preload("res://scripts/sim/run_state.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")
const ScreenFit = preload("res://tools/screen_fit.gd")
const Swipe = preload("res://scripts/swipe.gd")

var ok := true


var settings_done := false
var bug_done := false
var fight_done := false
var reach_done := false
var weeks_done := 0
var tips_done := false
var taken_done := false
var wide_done := false


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	(_only_saves if "saves" in only else _only_wide if "wide" in only else _run).call_deferred()


## `-- saves`: just the failed saves, in under a minute.
func _only_saves() -> void:
	await _saves_that_fail()
	expect(fails_done, "failed save checks ran to the end")
	print("SAVES PASS" if ok else "SAVES FAIL")
	quit(0 if ok else 1)


## `-- wide`: just the screen shapes, in seconds.
func _only_wide() -> void:
	await _every_screen_fills()
	expect(wide_done, "screen shape checks ran to the end")
	print("WIDE PASS" if ok else "WIDE FAIL")
	quit(0 if ok else 1)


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
	var page = g.screen.get_node("page")
	page.sheet(page.jobs[0])
	await _frames(2)
	expect(g.overlay != null, "a job opens the sheet that asks who goes")
	g._go_back()
	await _frames(2)
	expect(g.overlay == null and not g.on_title, "back closes the sheet")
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
	await _saves_that_fail()
	expect(fails_done, "failed save checks ran to the end")
	await _desk_tap_checks()
	await _fit_cases()
	await _plan_survives_a_dead_app()
	await _who_is_talking()
	await _swipe_lists()
	await _tips_uncover()
	await _cards_hold_the_floor()
	await _result_without_a_tip()
	await _confirm_holds_its_words()
	await _beside_the_box()
	expect(tips_done, "tip checks ran to the end")
	await _taken_back()
	expect(taken_done, "taken-back touch checks ran to the end")
	await _touch_first_weeks()
	await _reach_checks()
	expect(reach_done, "reach checks ran to the end")
	await _every_screen_fills()
	expect(wide_done, "screen shape checks ran to the end")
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
	var bodies: Array = t.world_root.find_children("body", "MeshInstance3D", true, false)
	var ghosts: Array = t.world_root.find_children("ghost", "MeshInstance3D", true, false)
	expect(bodies.size() == t.battle.units.size() and ghosts.size() == bodies.size(), "everybody in the painted yard has a shape for behind a container (%d of %d)" % [ghosts.size(), bodies.size()])
	expect(is_equal_approx(t.get_viewport().scaling_3d_scale, 0.75) and t.painted.low and t.painted.yard_node.mesh.resource_path.ends_with("yard_low.res") and t.rain.amount == 500, "LOW GRAPHICS: 75% 3D, the light yard, less rain")
	st.set_value("low_graphics", false)
	await _frames(2)
	expect(is_equal_approx(t.get_viewport().scaling_3d_scale, 1.0) and not t.painted.low and t.painted.yard_node.mesh.resource_path.ends_with("yard_high.res"), "HIGH GRAPHICS comes back live")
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
	# The same way out in a browser, where a dropped save is emptied instead of removed (scripts/saved_file.gd).
	var SF = load("res://scripts/saved_file.gd")
	SF.empties = true
	g._resolve(g.plan.values())
	await _frames(25)
	t = current_scene
	expect(FightSave.exists(), "browser: the replanned week launches its fight and saves it")
	t._set_paused(true)
	await _frames(2)
	var out: Button = t.pause_layer.find_child("replan", true, false)
	SF.breaks = ["open"]
	out.pressed.emit()
	await _frames(6)
	expect(current_scene == t and paused and FightSave.exists() and out.text.begins_with("Couldn't"), "browser: if the fight can't be dropped you stay in it, and the button says so")
	SF.breaks = []
	out.pressed.emit()
	await _frames(6)
	g = current_scene
	expect(FileAccess.file_exists("user://fight.save") and not FightSave.exists() and _has_button(g, "CONTINUE"), "browser: replan empties the saved fight; the title says CONTINUE")
	g._continue_run()
	await _frames(3)
	expect(g.where == "district" and g.s.week == 2 and g.plan.size() == 2, "browser: Continue replays week 2 with its plan")
	var disk := func() -> String: return FileAccess.get_file_as_string(g.PLAN_PATH)
	var op := 0
	for pair in [[g.plan.keys()[1], ["open", "short", "move"]], [g.plan.keys()[0], ["open", "move"]]]:   # two jobs down to one, then to none
		op = pair[0]
		var job := {"action": g.plan[op].action, "zone": g.plan[op].zone, "person": ""}
		var given: String = disk.call()
		for how in pair[1]:
			SF.breaks = [how]
			g.screen.get_node("page")._send(job, op, true)
			await _frames(3)
			expect(g.message.text == g.CANT_SAVE and g.plan.has(op) and disk.call() == given, "browser: a job that can't be taken back stays given, on the page and on disk (%d jobs, %s)" % [g.plan.size(), how])
		g.screen.get_node("page")._send(job, op, true)
		await _frames(3)
		expect(g.message.text == "" and not g.plan.has(op) and disk.call() != given, "browser: the same tap works the next time")
	expect(g.plan.is_empty() and not SF.has(g.PLAN_PATH), "browser: both jobs are taken back")
	var entry := {"action": "aid", "op": op, "zone": "dorms"}
	for how in ["open", "short", "move"]:
		SF.breaks = [how]
		g._commit(entry.duplicate(), "")
		await _frames(3)
		expect(g.message.text == g.CANT_SAVE and g.plan.is_empty() and not SF.has(g.PLAN_PATH), "browser: a job that can't be saved isn't given (%s)" % how)
	g._commit(entry.duplicate(), "")
	await _frames(3)
	expect(g.message.text == "" and g.plan.has(op) and SF.has(g.PLAN_PATH), "browser: and the next try gives it")
	g._continue_run()
	await _frames(3)
	expect(g.where == "district" and g.plan.has(op), "browser: Continue has it too")
	var old := FileAccess.open(g.SAVE_PATH, FileAccess.WRITE)
	old.store_string("a save from an older build")
	old.close()
	expect(not g._has_save() and FileAccess.get_file_as_string(g.SAVE_PATH) == "a save from an older build" and g.save_note.contains("older build"), "browser: an older build's save is left alone and never loaded")
	g._new_run()
	await _frames(3)
	expect(g._has_save() and not SF.has(g.PLAN_PATH) and not FightSave.exists(), "browser: a new run takes its place")
	SF.empties = OS.has_feature("web")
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
## The app killed with no goodbye (a phone out of memory, a browser tab gone): nothing tells the game it's closing, so a
## job has to be on disk the moment it's given (Vig, Dec 22: Continue brought back week 1 with nobody on a job).
func _plan_survives_a_dead_app() -> void:
	for f in ["user://run.save", "user://plan.save", "user://fight.save"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	var g = current_scene
	g.new_opts = {"tutorial": false}
	g._new_run()
	g._commit({"action": "aid", "op": 1, "zone": "depot"}, "")
	g._commit({"action": "listen", "op": 2, "zone": "dorms"}, "")
	g._commit({"action": "listen", "op": 1, "zone": "depot"}, "")   # and Mara moved
	var want := JSON.stringify(g.plan)
	var plan := FileAccess.get_file_as_string(g.PLAN_PATH) if FileAccess.file_exists(g.PLAN_PATH) else ""
	var run := FileAccess.get_file_as_string(g.SAVE_PATH)
	g.s = null   # dead: no focus-out, nothing written on the way down
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	g = current_scene
	expect(FileAccess.get_file_as_string(g.SAVE_PATH) == run and plan != "", "jobs are on disk as soon as they're given")
	g._continue_run()
	await _frames(2)
	expect(g.plan.size() == 2 and JSON.stringify(g.plan) == want, "killed without a goodbye, Continue has the same two jobs (%s)" % [g.plan])
	expect(g.s.week == 1 and g.s.to_json() == run, "and the week and what you have are as they were: a plan isn't paid for until the week ends")
	g.screen.get_node("page")._send({"action": "listen", "zone": "dorms", "person": ""}, 2, true)   # Kesh taken off
	g.s = null
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	g = current_scene
	g._continue_run()
	await _frames(2)
	expect(g.plan.size() == 1 and g.plan.has(1), "taken off, he stays off (%s)" % [g.plan])
	var before: int = g.s.supplies
	g._commit({"action": "aid", "op": 1, "zone": "depot"}, "")
	g._end_week()
	await _frames(2)
	expect(g.s.week == 2 and before - int(g.s.supplies) == 2 and not FileAccess.file_exists(g.PLAN_PATH), "the week is paid for once and the plan is gone with it (supplies %d to %d)" % [before, g.s.supplies])


## The talks are yours whoever sets them up, so the page says who that was (Vig, Dec 22).
func _who_is_talking() -> void:
	for op in [1, 0]:
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(4)
		var g = current_scene
		g.new_opts = {"tutorial": false}
		g._new_run()
		await _frames(2)
		expect(await _touch(g, "", _tile(g, "MEET TEODOR")) and g.overlay != null, "Meet Teodor opens its sheet")
		expect(g.overlay.find_children("*", "Label", true, false).any(func(l): return l.text.contains("You do the talking")), "the sheet says you do the talking")
		await _touch(g, "", _tile(g.overlay, "MARA" if op == 1 else "YOU"))
		await _touch(g, "END THE WEEK")
		var talk: Label = g.find_child("in_room", true, false)
		while talk == null and g.where.begins_with("dialogue"):   # his photo is up from his first line
			g._dialogue_step()
			await _frames(1)
			talk = g.find_child("in_room", true, false)
		var says: String = talk.text.replace("\n", " ") if talk != null else "nothing"
		expect(says == ("TALKING: YOU MARA GOT YOU IN" if op == 1 else "TALKING: YOU"), "the talk says who's there: %s" % says)


## The tip about a guard's nerve lay right over that guard's nerve (Dec 22, played by touch in a phone-size browser).
## Tap every guard in turn: at each text size and screen shape the tip hides neither him nor his name, nor the shot buttons.
func _tips_uncover() -> void:
	var st = root.get_node("Settings")
	var was := root.size
	for look in [[0, Vector2i(1280, 720)], [2, Vector2i(1280, 720)], [0, Vector2i(1688, 780)], [2, Vector2i(1280, 960)]]:
		root.size = look[1]
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", look[0])
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(5)
		current_scene._fight_now()
		await _frames(20)
		var t = current_scene
		t._close_card()
		var hidden := []
		for g in t.battle.alive_units("regime"):
			g.state = "alert"
			t.aimed = g
			t._refresh()
			t._show_tip("nerve")
			await create_timer(0.8).timeout
			var tip: Rect2 = t.tip_label.get_global_rect()
			var over: bool = tip.intersects(t._with_tag(g)) or not root.get_visible_rect().encloses(tip)
			for mine in t.battle.alive_units("us"):
				over = over or tip.intersects(t._with_tag(mine))
			over = over or tip.intersects(t.squad_row.get_global_rect().grow_individual(0, 28, 0, 0))
			for b in t.column.get_children():
				over = over or tip.intersects(b.get_global_rect())
			if over:
				hidden.append("%s under %s" % [g.name, tip])
		expect(hidden.is_empty(), "text size %d, %dx%d: the tip leaves the guard it is about and the shot buttons in sight %s" % [look[0], look[1].x, look[1].y, hidden])
		# Somebody walks in under a tip that is already up: it steps aside for them too.
		var walker = t.battle.alive_units("us")[0]
		var put: Vector3 = t.unit_nodes[walker].position
		var under := Vector3.INF
		for x in range(t.Battle.W):
			for y in range(t.Battle.H):
				var there: Vector3 = t.to_world(Vector2i(x, y))
				if t.tip_label.get_global_rect().grow(-12).has_point(t.cam.unproject_position(there + Vector3(0, 0.9, 0))):
					under = there
		if under != Vector3.INF:
			t.unit_nodes[walker].position = under
			await create_timer(0.5).timeout
			expect(not t.tip_label.get_global_rect().intersects(t._with_tag(walker)), "text size %d, %dx%d: a tip steps aside for whoever walks under it" % [look[0], look[1].x, look[1].y])
			t.unit_nodes[walker].position = put
		# You beside the box with everything on offer (six tiles, so two rows) and a guard tapped: his card covers no tile.
		var you = t.battle.alive_units("us")[0]
		for d in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if t.battle.standable(t.battle.box + d):
				you.pos = t.battle.box + d
				break
		you.ap = 2
		t.selected = you
		t.aimed = t.battle.alive_units("regime")[0]
		t._refresh()
		await _frames(3)
		var tiles: Array = t.acts.get_children()
		var cards: Array = t.column.get_children()
		var clash := []
		for a in tiles:
			for c in cards:
				if a.get_global_rect().intersects(c.get_global_rect()):
					clash.append(a.name)
		for c in tiles + cards:
			if not root.get_visible_rect().encloses(c.get_global_rect()):
				clash.append("%s off the screen" % c.name)
		expect(tiles.size() > 4 and cards.size() > 0 and clash.is_empty(), "text size %d, %dx%d: %d actions and a guard's card, and none covers another %s" % [look[0], look[1].x, look[1].y, tiles.size(), clash])
		if look[0] == 0:
			# Leaving people behind: the first fight promises nobody dies, so its card says so too.
			for first in [true, false]:
				t.battle.rescue = first
				t._confirm_leave(t.battle.alive_units("us").slice(0, 1 if first else 2))
				var says: String = "\n".join(t.brief_panel.find_children("*", "Label", true, false).map(func(l): return l.text))
				expect(says.contains("You are down" if first else "You and Mara are down") and not says.contains("%s") and says.contains("goes back in" if first else "left behind"), "the leave card tells the truth (first fight %s): %s" % [first, says.replace("\n", " / ")])
				t._close_card()
	# Lantern Row at HUGE on a wide phone: a guard's name lay across THE MARCH'S NERVE.
	root.size = Vector2i(1688, 780)
	st.set_value("text_size", 2)
	var crew := []
	for i in 4:
		crew.append({"name": ["You", "Mara", "Kesh", "Teodor"][i], "op": i, "is_you": i == 0, "cls": ["talker", "medic", "scout", "steward"][i]})
	Engine.set_meta("mission", {"params": {"mission": "lantern_march", "guards": 6, "extra_pct": 100, "wave_n": 2, "legitimacy": 2, "seed": 4, "squad": crew}})
	change_scene_to_file("res://scenes/tactical.tscn")
	await _frames(20)
	current_scene._close_card()
	await _frames(5)
	await _frames(3)
	var on_top := []
	for r in current_scene.drawn_tags:
		for hud in [current_scene.goal_btn, current_scene.top_label, current_scene.meter_label, current_scene.pause_btn]:
			if hud.is_visible_in_tree() and r.intersects(hud.get_global_rect()):
				on_top.append(r)
	expect(current_scene.meter_label.text != "" and current_scene.drawn_tags.size() > 4 and on_top.is_empty(), "Lantern Row at HUGE: no name lies on what is written along the top %s" % [on_top])
	Engine.remove_meta("mission")
	root.size = was
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()
	tips_done = true


## Vig, Dec 22, by touch: OVERWATCH and LEAVE answered from behind the first brief, and two of the squad had walked out
## before GO. Every button on the fight screen gets a real finger while a card is up, and nothing may happen.
func _cards_hold_the_floor() -> void:
	var st = root.get_node("Settings")
	for size in [0, 2]:
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(5)
		current_scene._fight_now()
		await _frames(20)
		var t = current_scene
		for card in ["the brief", "the regime's turn", "a question"]:
			if card == "the regime's turn":
				t._show_regime_turn(["Guard 1 hears something"])
			elif card == "a question":
				t._confirm_leave([t.battle.alive_units("us")[0]])
			await _frames(3)
			var up = t.brief_panel if t.brief_panel != null else t.regime_panel
			var before := JSON.stringify(t.battle.to_dict())
			var who = t.selected
			var tried := 0
			var broke := ""
			var spots := {}
			for b: BaseButton in t.hud_layer.find_children("*", "BaseButton", true, false):
				if b.is_visible_in_tree() and not b.disabled and not up.is_ancestor_of(b):
					spots[b.name] = b.get_global_rect().get_center()
			for y in [0.3, 0.5, 0.7]:
				spots["the yard at %s" % y] = root.get_visible_rect().size * Vector2(0.1, y)
			for name in spots:
				if up.get_global_rect().has_point(spots[name]):
					continue
				tried += 1
				await _finger(spots[name], true)
				await _finger(spots[name], false)
				await _frames(2)
				if JSON.stringify(t.battle.to_dict()) != before or t.selected != who or t.aimed != null or t.tool_mode != "" or paused or t.busy or t.sneaking or not is_instance_valid(up) or up.is_queued_for_deletion():
					broke = str(name)
					break
			expect(tried > 4 and broke == "", "text size %d: %d places behind %s, all touched, and nothing happened%s" % [size, tried, card, "" if broke == "" else " until %s" % broke])
			t._set_paused(false)
			t._close_card()
			await create_timer(0.7).timeout
		await _cards_hold_other_ways(t, size)
		# The regime's card holds its own place after it goes, and nothing beside it.
		t._show_regime_turn(["Guard 1 hears something"])
		await _frames(2)
		await _finger(t.regime_panel.find_children("*", "BaseButton", true, false)[0].get_global_rect().get_center(), true)
		await _finger(t.regime_panel.find_children("*", "BaseButton", true, false)[0].get_global_rect().get_center(), false)
		expect(t.regime_panel == null and await _touch(t, "", t.end_btn) == true and (t.busy or t.battle.turn > 1 or t.battle.side != "us" or t.brief_panel != null), "text size %d: END TURN answers at once after the regime's card" % size)
		await _fresh_fight()
		t = current_scene
		var over: Button = t.acts.find_child("act_Overwatch", true, false)
		expect(await _touch(t, "", over) and t.battle.units.any(func(u): return u.overwatch), "text size %d: with the card gone, OVERWATCH answers" % size)
		# The first hint covers nobody, and makes way while a guard is tapped.
		if t.coach == null:
			DirAccess.remove_absolute(t.COACH_FILE)
			t._build_coach(t.hud_layer)
		await create_timer(0.4).timeout
		var pill: Rect2 = t.coach.get_global_rect()
		var stood_on: Array = t.battle.units.filter(func(u): return u.alive() and not u.escaped and pill.intersects(t._with_tag(u))).map(func(u): return u.name)
		expect(t.coach.visible and stood_on.is_empty() and root.get_visible_rect().encloses(pill), "text size %d: the first hint covers nobody %s" % [size, stood_on])
		var fresh = t.battle.alive_units("us").filter(func(u): return u.ap == 2)[0]
		t.selected = fresh
		t.aimed = t.battle.alive_units("regime")[0]
		t._refresh()
		await create_timer(0.3).timeout
		expect(not t.coach.visible, "text size %d: and it goes while a guard is tapped" % size)
		# The tip says "Tap Sneak and the red crosses show": they have to, with that guard still tapped.
		expect(await _touch(t, "", t.acts.find_child("act_Sneak", true, false)) and t.sneaking and t.aimed == null and t.C_SNEAK in t.tile_fill.values(), "text size %d: SNEAK shows the sneaking ground, not the tapped guard's reach" % size)
		# What the tip says and what the button says are the same distance.
		var g = t.battle.alive_units("regime").filter(func(x): return x.wavering)[0]
		var you = t.battle.units.filter(func(x): return x.is_you)[0]
		you.pos = Vector2i(0, t.Battle.H - 1)
		t.selected = you
		t.aimed = g
		t._refresh()
		t._show_tip("waver")
		var says: Array = t.column.find_children("*", "Label", true, false).map(func(l): return l.text)
		expect(says.has("Get within %d" % t._persuade_reach()) and t.tip_label.text.contains("within %d " % t._persuade_reach()), "text size %d: the tip and Persuade name the same distance (%s / %s)" % [size, t.tip_label.text, says])
		# That tip is about him and You: another guard, another of the squad or nobody tapped, and it goes.
		var kesh = t.battle.alive_units("us").filter(func(x): return x != you)[0]
		var other = t.battle.alive_units("regime").filter(func(x): return x != g)[0]
		for to in [["another guard", you, other], ["another of the squad", kesh, g], ["nobody", you, null]]:
			t.selected = you
			t.aimed = g
			t._show_tip("waver")
			await create_timer(0.3).timeout
			var up: bool = t.tip_label.visible
			t.selected = to[1]
			t.aimed = to[2]
			await _frames(3)
			expect(up and not t.tip_label.visible, "text size %d: the Wavering tip stays with him, and goes with %s picked" % [size, to[0]])
		t.selected = you
		t.aimed = g
		# Sneaking in reach of a guard who is looking for you isn't hidden.
		you.hidden = true
		g.state = "patrol"
		for x in t.battle.alive_units("regime"):
			x.state = "patrol"
		t._refresh_units()
		var calm: String = t.unit_tags[you][0]
		you.pos = g.pos + Vector2i(0, 3) if t.battle.line_of_sight(g.pos, g.pos + Vector2i(0, 3)) else you.pos
		g.state = "alert"
		t._refresh_units()
		if t.battle._can_target(g, you):
			expect(calm.contains("HIDDEN") and not t.unit_tags[you][0].contains("HIDDEN"), "text size %d: HIDDEN goes once a guard who's looking has you in reach (%s, then %s)" % [size, calm, t.unit_tags[you][0]])
		else:
			expect(false, "text size %d: the check never put You in his reach" % size)
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()


## Codex, Dec 22: the ways past the shade that a fresh tap doesn't try. A finger already on a button when the card comes up,
## a thumb resting on the screen while another finger taps Go, the second half of a double tap on Go, and the keyboard.
func _cards_hold_other_ways(t, size: int) -> void:
	var state := func() -> String:
		return str([JSON.stringify(t.battle.to_dict()), t.selected, t.aimed, t.tool_mode, t.sneaking, t.busy, paused])
	var behind: Array = t.hud_layer.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)
	var names: Array = behind.map(func(b): return b.name)
	var was: String = state.call()
	var broke := []
	for i in range(behind.size()):
		var at: Vector2 = behind[i].get_global_rect().get_center()
		# Down on the button, then the card comes up, then the finger lifts.
		await _put_finger(0, at, true)
		t._show_card("A question", "Under a finger.", [["Go", func(): t._close_card()]])
		await _frames(2)
		await _put_finger(0, at, false)
		await _frames(2)
		if state.call() != was or t.brief_panel == null:
			broke.append("%s, held down when the card came up" % names[i])
		# Enter and Space, with that button asked to take the keyboard. They may press the card's Go, never the button.
		for key in [KEY_ENTER, KEY_SPACE]:
			behind[i].grab_focus()
			if behind[i].has_focus():
				broke.append("%s took the keyboard" % names[i])
			await _press(key)
		if state.call() != was:
			broke.append("%s, by keyboard" % names[i])
		# A thumb rests over the button, another finger taps Go, and the thumb lifts.
		t._show_card("A question", "Under a thumb.", [["Go", func(): t._close_card()]])
		await _frames(2)
		if t.brief_panel != null:
			var go: Vector2 = t.brief_panel.find_children("*", "BaseButton", true, false)[0].get_global_rect().get_center()
			if not t.brief_panel.get_global_rect().has_point(at):
				await _put_finger(0, at, true)
				await _put_finger(1, go, true)
				await _put_finger(1, go, false)
				if t.brief_panel != null:
					broke.append("Go, which a second finger couldn't press")
				await _put_finger(0, at, false)
			else:
				await _finger(go, true)
				await _finger(go, false)
			behind[i].grab_focus()
			await _press(KEY_ENTER)
			if state.call() != was:
				broke.append("%s, right after Go" % names[i])
		await create_timer(0.55).timeout
		await _frames(2)
		if state.call() != was or not is_instance_valid(behind[i]):
			break
	expect(behind.size() > 4 and broke.is_empty(), "text size %d: %d buttons behind a card, held, typed at and let go of after Go, and nothing happened%s" % [size, behind.size(), "" if broke.is_empty() else ": but " + str(broke)])
	# A double tap on Go, with a button of the fight's right under it. The second tap is still the card's; a later one isn't.
	var hits := [0]
	var under := Button.new()
	under.pressed.connect(func(): hits[0] += 1)
	t.hud_layer.add_child(under)
	t.hud_layer.move_child(under, 0)
	t._show_card("A question", "Tapped twice.", [["Go", func(): t._close_card()]])
	await _frames(2)
	var spot: Rect2 = t.brief_panel.find_children("*", "BaseButton", true, false)[0].get_global_rect()
	under.position = spot.position
	under.size = spot.size
	for tap in 2:
		await _finger(spot.get_center(), true)
		await _finger(spot.get_center(), false)
	expect(t.brief_panel == null and hits[0] == 0 and state.call() == was, "text size %d: a double tap on Go presses nothing under it" % size)
	await create_timer(0.55).timeout
	await _frames(2)
	await _finger(spot.get_center(), true)
	await _finger(spot.get_center(), false)
	expect(hits[0] == 1, "text size %d: a moment later that button answers" % size)
	under.free()
	# The card itself still answers the keyboard, and the fight does once the card has gone.
	t._show_card("A question", "By keyboard.", [["Go", func(): t._close_card()]])
	await _frames(2)
	await _press(KEY_ENTER)
	expect(t.brief_panel == null and state.call() == was, "text size %d: Enter presses the card's own button" % size)
	await create_timer(0.55).timeout
	await _frames(2)
	t.end_btn.grab_focus()
	expect(t.end_btn.has_focus(), "text size %d: and END TURN takes the keyboard again" % size)
	t.end_btn.release_focus()


func _fresh_fight() -> void:
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	current_scene._fight_now()
	await _frames(20)
	current_scene._close_card()
	await create_timer(0.55).timeout
	await _frames(2)


## The result has the screen to itself: Vig went down with the fox's tip still up, and it covered the heading (Dec 23).
func _result_without_a_tip() -> void:
	var st = root.get_node("Settings")
	for size in [0, 2]:
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		await _fresh_fight()
		var t = current_scene
		t._show_tip("fox")
		await _frames(2)
		var up: bool = t.tip_label.visible
		for u in t.battle.alive_units("us"):
			u.hp = 0
			u.dead = true
		t._refresh()
		await _frames(2)
		var gone: bool = t.result_panel.visible and not t.tip_label.visible
		t._show_tip("nerve")
		await _frames(2)
		expect(up and gone and not t.tip_label.visible, "text size %d: the tip goes when the result comes up, and no new one covers it" % size)
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()


## Radio's Confirm says the most of any: its last line sat on the button's edge (seen in a browser at 720x360, Dec 23).
func _confirm_holds_its_words() -> void:
	var st = root.get_node("Settings")
	for size in [0, 2]:
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		await _fresh_fight()
		var t = current_scene
		var tight := []
		for tool in ["smoke", "flash", "lights", "radio"]:
			t.tool_mode = tool
			t.tool_at = Vector2i(6, 8)
			t._refresh()
			await _frames(3)
			for b in t.column.find_children("aim_*", "Button", true, false):
				var says: Control = b.get_child(0)
				if says.get_combined_minimum_size().y > b.size.y - 12.0:
					tight.append("%s %s" % [tool, b.name])
		expect(tight.is_empty(), "text size %d: every Confirm holds its words%s" % [size, "" if tight.is_empty() else ", but not " + str(tight)])
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()


var fails_done := false


## What's on disk belongs together: a run, its week's plan and its fight. When a write fails on the way from one to the next, all
## three stay, Continue still works, and the game says so (Codex, Dec 23). Once the way phones save, once the way browsers do.
func _saves_that_fail() -> void:
	var SF = load("res://scripts/saved_file.gd")
	var FightSave = load("res://scripts/fight_save.gd")
	var read := func(p: String) -> String: return FileAccess.get_file_as_bytes(p).hex_encode() if SF.has(p) else ""
	for web in [false, true]:
		var on := "browser" if web else "phone"
		SF.empties = web
		SF.breaks = []
		for how in ["open", "short", "move"]:
			change_scene_to_file("res://scenes/game.tscn")
			await _frames(5)
			var g = current_scene
			g.new_opts = {"tutorial": false}
			g._new_run()
			g.s.week = 2
			g.s.cash = 6
			g._save()
			var ready: Array = g.s.ready_operatives()
			g.plan = {ready[0]: {"action": "signal_box", "op": ready[0], "zone": "", "choice": ""}}
			g._resolve(g.plan.values())
			await _frames(25)
			var t = current_scene
			# Pausing and quitting.
			var turn: String = read.call(FightSave.PATH)
			t.battle.noise += 1
			SF.breaks = [how]
			t._set_paused(true)
			await _frames(2)
			var says: bool = t.pause_layer.find_child("not_kept", true, false) != null
			SF.breaks = [how]
			var quit: Button = t.pause_layer.find_child("quit", true, false)
			quit.pressed.emit()
			await _frames(4)
			expect(says and current_scene == t and paused and quit.text.contains("Try again") and t.pause_layer.find_child("quit_anyway", true, false) != null
				and read.call(FightSave.PATH) == turn, "%s, %s: a turn that can't be saved keeps you in the fight, and the last one is still there" % [on, how])
			quit.pressed.emit()
			await _frames(6)
			g = current_scene
			expect(g.on_title and _has_button(g, "CONTINUE FIGHT") and read.call(FightSave.PATH) != turn, "%s, %s: trying again saves it and quits" % [on, how])
			g._continue_run()
			await _frames(25)
			t = current_scene
			# Back to the week, with the result of the fight.
			for u in t.battle.units:
				if u.side == "us":
					u.hp = 0
					u.dead = true
			t._on_end_turn()
			for i in 200:   # the guards walk their round, then the result comes up and is saved
				await _frames(2)
				if t.result_panel.visible and not t.busy:
					break
			await _frames(4)
			var before := [read.call(g_path("run")), read.call(g_path("plan")), read.call(FightSave.PATH)]
			SF.breaks = [how]
			t._return_to_run(t.battle.mission_result())
			await _frames(10)
			g = current_scene
			expect(not g.run_kept and SF.breaks.is_empty() and "" not in before and before == [read.call(g_path("run")), read.call(g_path("plan")), read.call(FightSave.PATH)],
				"%s, %s: if the week can't be saved, the run, its plan and its fight all stay" % [on, how])
			change_scene_to_file("res://scenes/game.tscn")   # killed here
			await _frames(5)
			current_scene._continue_run()
			await _frames(25)
			t = current_scene
			expect(t.scene_file_path.ends_with("tactical.tscn") and t.battle.is_over() and t.result_panel.visible, "%s, %s: and Continue is back at the fight's result" % [on, how])
			# A new game on top of it.
			change_scene_to_file("res://scenes/game.tscn")
			await _frames(5)
			g = current_scene
			SF.breaks = [how]
			g._new_run()
			await _frames(3)
			expect(before == [read.call(g_path("run")), read.call(g_path("plan")), read.call(FightSave.PATH)] and g.message.text == g.RUN_NOT_SAVED,
				"%s, %s: a new game that can't be saved leaves the old one whole, and says so" % [on, how])
			var op: int = g.s.ready_operatives()[0]
			SF.breaks = [how]
			g._commit({"action": "aid", "op": op, "zone": "dorms"}, "")
			await _frames(3)
			expect(g.plan.is_empty() and g.message.text == g.CANT_SAVE and read.call(g_path("plan")) == before[1], "%s, %s: its jobs don't land beside the old run" % [on, how])
			g._commit({"action": "aid", "op": op, "zone": "dorms"}, "")
			await _frames(3)
			expect(g.run_kept and g.plan.has(op) and g.message.text == "" and read.call(g_path("run")) != before[0] and not FightSave.exists(),
				"%s, %s: once it can be saved, the run and the job go in and the old fight goes" % [on, how])
			# Back to the title.
			SF.breaks = [how]
			g._go_back()
			await _frames(3)
			var stayed: bool = not g.on_title and g.message.text == g.RUN_NOT_SAVED
			g._go_back()
			await _frames(3)
			expect(stayed and g.on_title and g.run_kept and _has_button(g, "CONTINUE"), "%s, %s: Back stays when the run can't be saved, then leaves once it is" % [on, how])
		# The run goes in, but the last run's plan can't be cleared: it is never taken for this run's.
		for how in ["open", "move"]:   # an empty file can't be cut short
			change_scene_to_file("res://scenes/game.tscn")
			await _frames(5)
			var g = current_scene
			g._new_run()
			g.s.run_seed = 41
			var op: int = g.s.ready_operatives()[0]
			g._commit({"action": "aid", "op": op, "zone": "dorms"}, "")
			var old: String = read.call(g_path("plan"))
			g.new_opts = {"tutorial": false}
			SF.breaks = ["", how]
			g._new_run()   # another run, week 1 again, the same people
			var both: bool = SF.breaks.is_empty() and g.run_kept and old != "" and read.call(g_path("plan")) == old and op in g.s.ready_operatives()
			change_scene_to_file("res://scenes/game.tscn")   # killed here
			await _frames(5)
			g = current_scene
			g._continue_run()
			await _frames(3)
			expect(both and g.s.week == 1 and g.s.run_seed != 41 and g.plan.is_empty(), "%s, %s: a new run never picks up the last run's jobs" % [on, how])
			g._save()
			expect(not SF.has(g_path("plan")), "%s, %s: and they're cleared by the next save" % [on, how])
			g._commit({"action": "aid", "op": op, "zone": "dorms"}, "")
			change_scene_to_file("res://scenes/game.tscn")
			await _frames(5)
			g = current_scene
			g._continue_run()
			await _frames(3)
			expect(g.plan.has(op), "%s, %s: its own jobs come back" % [on, how])
			g._go_back()
			await _frames(3)
		# What the page says is kept is what Continue brings back, whichever write goes wrong. The new run's first save fails, so
		# giving a job writes the run, clears the old fight, then writes the plan.
		for how in ["open", "short", "move"]:
			for good in 5:
				change_scene_to_file("res://scenes/game.tscn")
				await _frames(4)
				var g = current_scene
				g.new_opts = {"tutorial": false}
				g._new_run()
				SF.put(FightSave.PATH, "a fight".to_utf8_buffer())
				SF.breaks = ["open"]
				g._new_run()
				var told: bool = not g.run_kept
				g.s.run_seed += 7   # two runs begun in the same second
				var op: int = g.s.ready_operatives()[0]
				var faults := []
				for i in good:
					faults.append("")
				SF.breaks = faults + [how]
				g._commit({"action": "aid", "op": op, "zone": "dorms"}, "")
				SF.breaks = []
				await _frames(2)
				var shown: bool = g.plan.has(op) and g.message.text != g.CANT_SAVE
				var seed: int = g.s.run_seed
				change_scene_to_file("res://scenes/game.tscn")   # killed here
				await _frames(4)
				g = current_scene
				g._continue_run()
				await _frames(2)
				var back: bool = g.s.run_seed == seed and g.plan.has(op)
				expect(told and shown == back, "%s, %s after %d good writes: the job the page shows is the job that comes back (%s, %s)" % [on, how, good, shown, back])
				g._go_back()
				await _frames(2)
		# A save that can't be read isn't an old one.
		var run: String = read.call(g_path("run"))
		SF.breaks = ["read"]
		expect(not current_scene._has_save() and read.call(g_path("run")) == run and current_scene.save_note.contains("can't be read"), on + ": a run that can't be read just now is left alone, and the title says that")
		expect(current_scene._has_save(), on + ": and it's there the next time")
	SF.empties = OS.has_feature("web")
	fails_done = true


func g_path(n: String) -> String:
	return "user://%s.save" % n


## Nobody has got as far as playing the row beside the box by hand (Vig went down on the way, twice). So You are put there
## with a guard tapped, and a finger presses every tile and every line of the guard's card, each in a fight of its own.
func _beside_the_box() -> void:
	var st = root.get_node("Settings")
	for size in [0, 2]:
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		var i := 0
		var pressed := []
		var dead := []
		while true:
			await _fresh_fight()
			var t = current_scene
			var you = t.battle.units.filter(func(u): return u.is_you)[0]
			for d in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if t.battle.standable(t.battle.box + d):
					you.pos = t.battle.box + d
					break
			you.ap = 2
			t.selected = you
			var from: Vector2i = you.pos
			var near: Array = t.battle.alive_units("regime")
			near.sort_custom(func(a, b): return a.pos.distance_squared_to(from) < b.pos.distance_squared_to(from))
			t.aimed = near[0]
			t._refresh_units()
			t._refresh()
			await _frames(3)
			var on := func(b) -> bool: return b.is_visible_in_tree() and not b.disabled
			var all: Array = (t.acts.find_children("*", "BaseButton", true, false) + t.column.find_children("*", "BaseButton", true, false)).filter(on)
			if i >= all.size():
				break
			var b: BaseButton = all[i]
			var name := str(b.name)
			var state := func() -> String: return str([JSON.stringify(t.battle.to_dict()), t.aimed, t.tool_mode, t.sneaking, t.busy, t.brief_panel != null])
			var was: String = state.call()
			var got := await _touch(t, "", b)
			await _frames(2)
			pressed.append(name)
			if not got or state.call() == was:
				dead.append(name)
			i += 1
		expect(pressed.size() > 4 and dead.is_empty(), "text size %d: beside the box, a finger works every action %s%s" % [size, pressed, "" if dead.is_empty() else ", but not " + str(dead)])
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()


func _put_finger(index: int, at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.pressed = down
	t.position = root.get_final_transform() * at
	Input.parse_input_event(t)
	Input.flush_buffered_events()
	await process_frame


func _press(key: Key) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = key
		k.physical_keycode = key
		k.pressed = down
		Input.parse_input_event(k)
		Input.flush_buffered_events()
		await process_frame


## The screens that aren't a district page, on a long phone, a tablet and 16:9: no black bars, what the page is for in plain
## sight, every button in reach, and with a camera hole at the side, no word or button under it. The holes are as deep as
## phones make them, and deeper on one side (Codex, Dec 24: 50 px on an 844 px phone is 92 units, and the page stopped at 90).
func _every_screen_fills() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	var Screens = load("res://scripts/ui/screens.gd")
	var st = root.get_node("Settings")
	for look in [[1, Vector2i(1280, 720), Vector2.ZERO], [1, Vector2i(2340, 1080), Vector2.ZERO], [2, Vector2i(2340, 1080), Vector2(110, 110)],
			[2, Vector2i(844, 390), Vector2(50, 0)], [0, Vector2i(844, 390), Vector2(0, 50)], [1, Vector2i(2340, 1080), Vector2(190, 60)], [1, Vector2i(1280, 960), Vector2.ZERO]]:
		root.size = look[1]
		st.set_value("text_size", look[0])
		Page.hole_px = look[2]
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(4)
		var g = current_scene
		var say := "%dx%d%s: " % [look[1].x, look[1].y, "" if look[2] == Vector2.ZERO else " with a camera hole %d left, %d right" % [look[2].x, look[2].y]]
		await _title_fits(g, say)
		Screens.new_game(g)
		await _fills(g, say + "who are you", ["WHO ARE YOU", "YOUR FACE", "HOW HARD"])
		g.s = RunState.create(11)
		Rules.start_week(g.s)
		g.show_report()
		await _fills(g, say + "the week's report", ["WEEK"])
		g._play_scenes([{"node": "teodor_first"}] if g.Story.has_node("teodor_first") else [{"node": "coalition_table"}], [], func(): pass)
		await _frames(2)
		g._dialogue_step()
		await _fills(g, say + "a talk", ["TRANSCRIPT", "SUBJECT"])
		Screens.act_card(g, 2)
		await _fills(g, say + "an act card", ["ACT 2", "Six more districts", "CONTINUE"])
		for e in load("res://scripts/sim/data.gd").rows("events", "events"):
			if e.id == "whose_signature":
				g.s.event = Campaign.event_card(e)
		Screens.event(g)
		await _fills(g, say + "an event card", [str(g.s.event.title).to_upper(), "WEEK"])
		g.s.event = {}
		g.s.flags["stills"] = [g.Text.STILLS.keys()[0]]
		Screens.play_stills(g, func(): pass)
		await _fills(g, say + "a still", [str(g.Text.STILLS.values()[0].line).left(24)])
		g.s.phase = "republic"
		Screens.republic(g)
		await _fills(g, say + "the constitution", ["THE REPUBLIC", "ARTICLE 1"])
		g.s.phase = "yards"
		g.s = RunState.create(11)
		Rules.start_week(g.s)
		g.show_district()   # laid out by hand, and by the same hole; tools/district_check.gd looks at all twelve and the city
		await _fills(g, say + "the Rail Yards", ["RAIL YARDS"])
		while not g.s.is_over():
			Rules.resolve_week(g.s, load("res://scripts/sim/policies.gd").careful_plan(g.s))
		g.show_ending()
		await _fills(g, say + "the end of the first weeks", [])
		g.s.ending = str(load("res://scripts/sim/data.gd").rows("endings", "endings")[0].id)
		Screens.ending(g)
		await _fills(g, say + "an ending", ["CASE CLOSED", "CREDITS"])
		Screens.credits(g)
		await _fills(g, say + "the credits", ["Duff Powell", "NEW GAME PLUS", "TITLE"])
	await _turned_round()
	await _fight_fills()
	Page.hole_px = Vector2.ZERO
	root.size = Vector2i(1280, 720)
	st.set_value("text_size", 0)
	wide_done = true


## The same page, still up, when the phone is turned round: its size stays, and only the hole changes sides (Codex, Dec 24:
## a district page kept its old edges, and END THE WEEK ended up under the camera). Then a reading no phone gives.
func _turned_round() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	var Screens = load("res://scripts/ui/screens.gd")
	root.size = Vector2i(844, 390)
	root.get_node("Settings").set_value("text_size", 1)
	Page.hole_px = Vector2(50, 0)
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	var g = current_scene
	for up in ["the Rail Yards", "the week's report", "the title", "the opening"]:
		Page.hole_px = Vector2(50, 0)
		await create_timer(0.6).timeout
		g.s = RunState.create(11)
		Rules.start_week(g.s)
		match up:
			"the Rail Yards": g.show_district()
			"the week's report": g.show_report()
			"the title": g.show_title()
			"the opening": g._play_opening()
		await _frames(14)
		for side in [Vector2(0, 50), Vector2(50, 0), Vector2.ZERO, Vector2(0, 50)]:   # and none, then one: a page even on both sides has to move too
			Page.hole_px = side
			await create_timer(0.6).timeout
			var say := "844x390, turned round with the hole %s: %s" % ["right" if side.y > 0.0 else ("left" if side.x > 0.0 else "gone"), up]
			if up == "the opening":
				var r: Rect2 = g.opening.skip_btn.get_global_rect()
				expect(r.end.x <= root.get_visible_rect().size.x * (1.0 - side.y / 844.0), "%s keeps SKIP clear of it (%d)" % [say, int(r.end.x)])
			else:
				await _fills(g, say, {"the Rail Yards": ["RAIL YARDS", "END THE WEEK"], "the week's report": ["WEEK"], "the title": ["NEW GAME"]}[up])
	g.opening.skip()
	Page.hole_px = Vector2(700, 0)
	var wide := root.get_visible_rect().size.x
	expect(is_equal_approx(Page.holes(root).x, wide * 0.2) and Page.edge(root, 24.0) <= wide * 0.2 + 0.5, "a hole of 700 of 844 px is a wrong reading: a fifth of the screen at most (%d of %d)" % [int(Page.holes(root).x), int(wide)])


## The fight on a long phone, turned round while it's up: its buttons, the squad's faces, the news, the card for a tapped guard
## and the names over people all keep clear of the camera hole, and none of the buttons lies on another.
func _fight_fills() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	root.size = Vector2i(844, 390)
	for size in [0, 2]:
		root.get_node("Settings").set_value("text_size", size)
		Page.hole_px = Vector2.ZERO
		var crew := []
		for n in ["You", "Mara", "Kesh", "Teodor"]:
			crew.append({"name": n, "class": "shooter", "hp": 2, "persuade_pct": 40, "trait": ""})
		Engine.set_meta("mission", {"params": {"mission": "lantern_march", "guards": 6, "extra_pct": 100, "wave_n": 2, "legitimacy": 2, "seed": 4, "squad": crew}})
		change_scene_to_file("res://scenes/tactical.tscn")
		await _frames(20)
		var t = current_scene
		t._close_card()
		await _frames(8)
		t.log_label.text = "Somebody on the corner heard that and is coming to look."
		for u in t.battle.units:
			if u.side != t.Battle.US and t.aimed == null:
				t.aimed = u
		t._refresh_column()
		for side in [Vector2.ZERO, Vector2(0, 50), Vector2(50, 0), Vector2(190.0 * 844.0 / 2340.0, 0), Vector2.ZERO]:
			Page.hole_px = side
			await create_timer(0.6).timeout
			await _frames(3)
			var canvas := root.get_visible_rect()
			var hole: Vector2 = side * canvas.size.x / root.size.x
			var clear := Rect2(hole.x, 0, canvas.size.x - hole.x - hole.y, canvas.size.y)
			var wrong: Array[String] = []
			var pressable: Array[Control] = []
			for c: Control in t.hud_layer.find_children("*", "Control", true, false):
				if not c.is_visible_in_tree() or c.modulate.a < 0.1 or not (c is BaseButton or c is Label and c.text != "" or c == t.noise):
					continue
				var r := c.get_global_rect()
				if r.position.x < clear.position.x - 0.5 or r.end.x > clear.end.x + 0.5:
					wrong.append("'%s' runs under the camera (%d to %d)" % [str(c.text).left(16) if "text" in c and c.text != "" else str(c.name), int(r.position.x), int(r.end.x)])
				if c is BaseButton:
					for o in pressable:
						if o.get_global_rect().grow(-1).intersects(r):
							wrong.append("two buttons lie on each other at %s" % r)
					pressable.append(c)
			for r: Rect2 in t.drawn_tags:
				if r.position.x < clear.position.x or r.end.x > clear.end.x:
					wrong.append("a name runs under the camera (%d to %d)" % [int(r.position.x), int(r.end.x)])
			if pressable.size() < 6 or t.drawn_tags.is_empty() or t.column.get_child_count() == 0:
				wrong.append("the fight isn't all there (%d buttons, %d names, %d on the card)" % [pressable.size(), t.drawn_tags.size(), t.column.get_child_count()])
			expect(wrong.is_empty(), "844x390, text size %d, a hole %d left, %d right: the fight keeps clear of it%s" % [size, int(side.x), int(side.y), "" if wrong.is_empty() else ": " + "; ".join(wrong)])
			if "shots" in OS.get_cmdline_user_args():
				root.get_texture().get_image().save_png("/tmp/lp/f_%d_%d_%d.png" % [size, int(side.x), int(side.y)])
		await _view_steps_back(t, size)
		Engine.remove_meta("mission")


## The buttons moving in takes ground from the view, and nothing else says so: same window, no tap, no turn (Codex, Dec 24).
## Somebody who stood clear of them at the edge must still be clear once the hole is there, whichever way the squad is spread.
func _view_steps_back(t, size: int) -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	var ours: Array = t.battle.alive_units(t.Battle.US)
	t.aimed = null
	t._refresh_column()
	var moved := 0
	for spread in [[Vector2i(0, 11), Vector2i(2, 6), Vector2i(10, 7), Vector2i(13, 3)], [Vector2i(4, 3), Vector2i(9, 13), Vector2i(8, 13), Vector2i(13, 12)],
			[Vector2i(13, 6), Vector2i(4, 12), Vector2i(7, 7), Vector2i(1, 10)], [Vector2i(1, 10), Vector2i(8, 7), Vector2i(12, 3), Vector2i(1, 7)]]:
		for i in 4:
			ours[i].pos = spread[i]
			t.unit_nodes[ours[i]].global_position = t.to_world(spread[i])
		Page.hole_px = Vector2.ZERO
		await create_timer(0.6).timeout
		t.cam_goal = Vector3.INF
		t._frame_camera()
		await _frames(3)
		var say := "844x390, text size %d, the squad at %s" % [size, spread]
		var before := _under(t, ours)
		expect(before.is_empty(), "%s: all in view with no hole %s" % [say, before])
		var stood: Vector3 = t.cam.global_position
		for side in [Vector2(0, 50), Vector2.ZERO, Vector2(190.0 * 844.0 / 2340.0, 0)]:
			Page.hole_px = side
			await create_timer(1.4).timeout   # it is noticed, then the view glides there
			var lost := _under(t, ours)
			expect(lost.is_empty(), "%s: and still in view with a hole %d left, %d right %s" % [say, int(side.x), int(side.y), lost])
			moved += int(side != Vector2.ZERO and not stood.is_equal_approx(t.cam.global_position))
	expect(moved > 0, "844x390, text size %d: the view had to move for some of them, so this looked at something (%d)" % [size, moved])
	Page.hole_px = Vector2.ZERO


## Whose feet or head is off the clear part of the glass, or under the faces or the buttons.
func _under(t, who: Array) -> Array[String]:
	var canvas := root.get_visible_rect()
	var hole: Vector2 = load("res://scripts/ui/district_page.gd").hole_px * canvas.size.x / root.size.x
	var out: Array[String] = []
	for u in who:
		for high in [0.0, 1.9]:
			var at: Vector2 = t.cam.unproject_position(t.to_world(u.pos) + Vector3(0, t._ground(u.pos) + high, 0))
			var where := "feet" if high == 0.0 else "head"
			if at.x < hole.x or at.x > canvas.size.x - hole.y or at.y < 0.0 or at.y > canvas.size.y:
				out.append("%s's %s off the glass at %s" % [u.name, where, at.round()])
			for c in [t.squad_row, t.acts, t.end_btn, t.goal_btn, t.pause_btn]:
				if c.get_global_rect().has_point(at):
					out.append("%s's %s under %s at %s" % [u.name, where, c.name, at.round()])
	return out


## The title with everything on it a player can have at once: a fight to go back to, endings seen, a note about the save.
## Then the phone changes shape while it's up.
func _title_fits(g, say: String) -> void:
	var SavedFile = load("res://scripts/saved_file.gd")
	var Screens = load("res://scripts/ui/screens.gd")
	var needs := ["NO ONE", "FIGHT NOW", "NEW GAME", "SETTINGS", load("res://scripts/config.gd").version_label()]
	g.show_title()
	await _frames(14)
	await _fills(g, say + "the title", needs)
	var had = {}
	for path in [g.SAVE_PATH, g.FightSave.PATH, Screens.LEGACY_PATH]:
		had[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	SavedFile.put(g.SAVE_PATH, RunState.create(11).to_json().to_utf8_buffer())
	SavedFile.put(g.FightSave.PATH, "x".to_utf8_buffer())
	var c := ConfigFile.new()
	c.set_value("legacy", "runs", 1)
	c.save(Screens.LEGACY_PATH)
	g.save_note = "Your saved run can't be read right now. Restart the game to try again before you start a new one."
	g.show_title()
	await _frames(14)
	needs += ["CONTINUE FIGHT", "ENDINGS", "can't be read"]
	await _fills(g, say + "the full title", needs)
	var was := root.size
	for turn in [Vector2i(1280, 720), Vector2i(1280, 960), was]:
		root.size = turn
		await _frames(14)
		await _fills(g, say + "the full title, turned to %dx%d" % [turn.x, turn.y], needs)
	g.save_note = ""
	for path in had:
		if had[path] == null:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			SavedFile.put(path, had[path])


## `needs`: words that have to be on the page and in plain sight (or in a list that scrolls to them).
func _fills(g, what: String, needs: Array) -> void:
	await _frames(3)
	var canvas := root.get_visible_rect()
	var wrong: Array[String] = ScreenFit.problems(g.screen, canvas)
	if absf(canvas.size.x / canvas.size.y - float(root.size.x) / root.size.y) > 0.01:
		wrong.append("black bars: the canvas is %dx%d" % [int(canvas.size.x), int(canvas.size.y)])
	if not g.screen.get_global_rect().encloses(canvas):
		wrong.append("the screen stops at %s" % g.screen.get_global_rect())
	var hole: Vector2 = g.DistrictPage.hole_px * canvas.size.x / root.size.x
	var said := ""
	var live := 0
	for c: Control in g.screen.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.modulate.a < 0.1 or not (c is Label or c is BaseButton):
			continue
		var words := str(c.text).strip_edges() if "text" in c else ""
		if words == "" and c is Label:
			continue
		said += words + "\n"
		live += int(c is BaseButton and not c.disabled)
		var name := words.left(24) if words != "" else str(c.name)
		var r := c.get_global_rect()
		if r.position.x < hole.x - 0.5 or r.end.x > canvas.size.x - hole.y + 0.5:
			if hole != Vector2.ZERO:
				wrong.append("'%s' runs under the camera (%d to %d of %d)" % [name, int(r.position.x), int(r.end.x), int(canvas.size.x)])
		var up := c.get_parent()
		while up != g.screen and not (up is ScrollContainer):
			up = up.get_parent()
		if up == g.screen and c is Label and r.end.y > canvas.size.y - 4.0:
			wrong.append("'%s' runs off the bottom (%d of %d)" % [name, int(r.end.y), int(canvas.size.y)])
	for n in needs:
		if not str(n).to_upper() in said.to_upper():
			wrong.append("'%s' isn't on it" % n)
	if live == 0:
		wrong.append("nothing on it can be pressed")
	expect(wrong.is_empty(), what + " fills the screen" + ("" if wrong.is_empty() else ": " + "; ".join(wrong)))
	if "shots" in OS.get_cmdline_user_args():
		root.get_texture().get_image().save_png("/tmp/lp/w_%s.png" % what.validate_filename().replace(" ", "_"))


func _touch_first_weeks() -> void:
	var st = root.get_node("Settings")
	for size in range(st.TEXT_SCALES.size()):
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		for f in ["user://run.save", "user://plan.save", "user://fight.save", "user://story.cfg"]:   # story.cfg: a phone that has never been taught
			DirAccess.remove_absolute(f)
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(5)
		var g = current_scene
		var ok := await _touch(g, "NEW GAME") and await _touch(g, "BEGIN")
		await _frames(5)
		ok = ok and await _touch(g, "SKIP")
		ok = ok and await _touch_to(func(): return g.where == "district" and g.s.week == 1)
		expect(ok, "touch, text size %d: title, creator and opening to week 1" % size)
		ok = ok and await _touch(g, "END THE WEEK") and await _touch(g, "LET THE WEEK GO") and await _touch_to(func(): return g.where == "district" and g.s.week == 2)
		expect(ok, "touch, text size %d: END WEEK 1, then on to week 2" % size)
		# Week 2: You lead the Signal Box. Its card, then your face.
		ok = ok and await _touch(g, "", _tile(g, "THE SIGNAL BOX"))
		ok = ok and g.overlay != null and await _touch(g, "", _tile(g.overlay, "YOU")) and g.plan.size() == 1 and await _touch(g, "END THE WEEK")
		ok = ok and await _touch_to(func(): return current_scene.get("battle") != null)
		await _frames(12)
		var t = current_scene
		expect(ok and t.battle != null and t.battle.rescue and t.brief_panel != null, "touch, text size %d: the op planned, week 2 ended, and the first fight opens on its brief" % size)
		if not ok:
			continue
		var said: String = "\n".join(t.brief_panel.find_children("*", "Label", true, false).map(func(l): return l.text))
		var problems := ScreenFit.problems(t.brief_panel, root.get_visible_rect())
		expect(said.contains("This first time") and problems.is_empty(), "text size %d: the brief says nobody dies this time and its button can be reached %s" % [size, problems])
		ok = await _touch(t.brief_panel, "GO")
		await _frames(3)
		expect(ok and (t.brief_panel == null or not is_instance_valid(t.brief_panel) or t.brief_panel.is_queued_for_deletion() or not t.brief_panel.visible), "touch, text size %d: Go closes the brief" % size)
		await create_timer(0.5).timeout   # LEAVE sits where the brief was, and for a moment a tap there is still the brief's
		# Everyone walks straight back out: they start on the south edge.
		for i in range(8):
			if t.battle.is_over():
				break
			await _touch(t, "", _tile(t, "LEAVE"))
			while t.busy:   # one at a time
				await process_frame
		ok = t.battle.is_over()
		await create_timer(1.0).timeout   # the last one runs off down the street, then the result comes up
		ok = ok and t.result_panel.visible and await _touch(t, "BACK TO THE WEEK")
		await _frames(8)
		g = current_scene
		ok = ok and await _touch_to(func(): return current_scene.where == "district" and current_scene.s.week == 3)
		expect(ok, "touch, text size %d: the squad leaves, and the run goes on to week 3" % size)
		g = current_scene
		ok = ok and await _touch(g, "END THE WEEK") and await _touch_to(func(): return g.where == "district" and g.s.week == 4)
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
	var was := root.size
	# Each text size, and at the middle one the longest phone and a tablet too (the canvas follows the screen's shape).
	for look in [[0, Vector2i(1280, 720)], [1, Vector2i(1280, 720)], [2, Vector2i(1280, 720)], [2, Vector2i(1688, 780)], [2, Vector2i(1280, 960)]]:
		var size: int = look[0]
		root.size = look[1]
		await _frames(2)
		var shape := root.get_visible_rect().size
		expect(absf(shape.x / shape.y - float(look[1].x) / look[1].y) < 0.01, "the canvas is the shape of a %dx%d screen (%dx%d)" % [look[1].x, look[1].y, int(shape.x), int(shape.y)])
		st.values = st.DEFAULTS.duplicate()
		st.set_value("text_size", size)
		change_scene_to_file("res://scenes/game.tscn")
		await _frames(5)
		var g = current_scene
		var bad: Array[String] = []
		var seen := 0
		await _reach(g, "title", bad)
		g.new_opts = {}
		g._mark_taught()   # the creator at its longest: with the row for somebody who's been here before
		g.Screens.new_game(g)
		await _reach(g, "creator", bad)
		g.new_opts["tutorial"] = true
		g._new_run()   # as the creator's BEGIN does, lessons and all
		await _reach(g, "week 1", bad)
		expect(g.where == "district" and g.screen.find_child("lesson", true, false) != null, "a new game opens on week 1 with its lesson (text size %d)" % size)
		var end: Button = _button(g, "END THE WEEK")
		var there := end != null
		if there:
			await _click(end.get_global_rect().get_center())
			await _reach(g, "nobody has a job", bad)
			var go: Button = _button(g, "LET THE WEEK GO")
			expect(g.where == "district" and g.s.week == 1 and go != null, "ending a week with nobody on a job asks first (text size %d)" % size)
			if go != null:
				await _click(go.get_global_rect().get_center())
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
			var page = g.screen.get_node("page")
			for j in page.jobs:
				page.sheet(j)
				await _reach(g, "week %d, who goes on %s" % [week, j.key], bad)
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
		expect(seen == RunState.MAX_WEEKS * 2 and bad.is_empty(), "every button on those screens can be reached at text size %d on %dx%d (%d can't)" % [size, look[1].x, look[1].y, bad.size()])
	root.size = was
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


func _button(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.contains(text):
			return b
	return null


## Dec 1 (Blitzo, build 75 and 76), on the district pages since Dec 22: a sheet closes with a tap beside it or BACK and
## nothing is planned; a job that was given can be seen on the page and taken back.
func _desk_tap_checks() -> void:
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	var g = current_scene
	g.new_opts = {"tutorial": false}   # scripted plans use every action from week 1
	g._new_run()
	await _frames(3)
	var view := root.get_visible_rect().size
	expect(await _touch(g, "", _tile(g, "POSTERS")) and g.overlay != null, "a tap on a small job opens its sheet")
	await _click(Vector2(6, view.y - 6))
	await _frames(3)
	expect(g.overlay == null and g.plan.is_empty(), "a tap beside the sheet closes it (nothing planned)")
	await _touch(g, "", _tile(g, "POSTERS"))
	expect(await _touch(g.overlay, "BACK") and g.overlay == null, "BACK closes it too")
	# The two sides of the yards.
	await _touch(g, "", _tile(g, "FREIGHT DEPOT"))
	expect(g.zone == "depot", "a tap on THE FREIGHT DEPOT works that side of the yards")
	await _touch(g, "", _tile(g, "FEED PEOPLE"))
	expect(await _touch(g, "", _tile(g.overlay, "MARA")) and g.plan.size() == 1 and g.plan[1].zone == "depot", "Mara feeds people at the depot")
	expect(_tile(g, "MARA") != null, "her name is on the job")
	await _touch(g, "", _tile(g, "FEED PEOPLE"))
	expect(await _touch(g, "", _tile(g.overlay, "MARA")) and g.plan.is_empty(), "tapped again, she's off it")


## Every list that runs past its box, swiped from wherever a finger lands (Dec 22: on a tester's iPhone the public job
## list said "more below" and was right, but a swipe only took in the thin gaps between the cards, so See Teodor was
## out of reach). A swipe scrolls and presses nothing; a shaky tap still presses.
func _swipe_lists() -> void:
	root.size = Vector2i(1280, 720)
	var st = root.get_node("Settings")
	st.set_value("text_size", 2)
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	var g = current_scene
	g.new_opts = {"tutorial": false}
	g._new_run()
	var s = g.s
	s.phase = "city"
	s.act = 3
	s.week = 30
	s.event = {}
	for id in s.districts:
		s.districts[id].open = true
	while s.ready_operatives().size() < 12 and Campaign._add_cast_operative(s) != "":
		pass
	var lists := 0
	g.DistrictPage.open(g, "")
	await _frames(2)
	lists += await _swipe_all(g, g.screen, "the people on the map")
	g.DistrictPage.open(g, "kell")
	var page = g.screen.get_node("page")
	page.sheet(page.jobs[0])
	await _frames(2)
	lists += await _swipe_all(g, g.overlay, "who goes, with twelve people")
	# A thumb that wobbles is still a tap; one that travels 20 px is scrolling (14 is the line, Swipe.SLACK).
	for case in [[20, false], [10, true]]:
		for sc: ScrollContainer in g.overlay.find_children("*", "ScrollContainer", true, false):
			sc.scroll_vertical = 0
		await _frames(2)
		var b: BaseButton = g.overlay.find_child("who_0", true, false)
		var at := b.get_global_rect().get_center()
		await _finger(at, true)
		for i in 5:
			var d := InputEventScreenDrag.new()
			d.position = root.get_final_transform() * (at + Vector2(0, -case[0] * (i + 1) / 5.0))
			d.relative = root.get_final_transform().basis_xform(Vector2(0, -case[0] / 5.0))
			Input.parse_input_event(d)
			Input.flush_buffered_events()
			await process_frame
		await _finger(at + Vector2(0, -case[0]), false)
		await _frames(2)
		expect(g.plan.has(0) == case[1], "a finger that moves %d px on your face %s" % [case[0], "still sends You" if case[1] else "sends nobody"])
	for i in 14:
		s.report.append("A long week, line %d. Somebody stood in a doorway and somebody else remembered it." % i)
	g._close_overlay()
	g.show_report()
	await _frames(2)
	lists += await _swipe_all(g, g.screen, "a long week's report")
	# A list inside a sheet: the sheet itself fits, so only the list scrolls and nothing fights over the finger.
	g.show_title()
	await _frames(2)
	g.Screens.endings_seen(g)
	await _frames(3)
	lists += await _swipe_all(g, g.overlay, "the endings")
	expect(lists == 4, "the long lists were all there to swipe (%d)" % lists)
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()


## A touch the phone takes back (a swipe from the edge, a call coming in) presses nothing: not a button on a page, not the
## dark beside a sheet, not a fight's card. (That a browser tells the game so: tools/web_cancel_check.js.)
func _taken_back() -> void:
	var st = root.get_node("Settings")
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	var g = current_scene
	g.new_opts = {"tutorial": false}
	g._new_run()
	await _frames(3)
	# Week 1's page first, then the city map (Codex, Dec 23: only the map was tried). Each button on a fresh page: touched and
	# taken back, nothing may change, the words on the screen included, since some buttons only answer in words. Then an
	# ordinary tap has to change something, or the first half proves nothing.
	var state := func() -> Array:
		var words := g.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
		return [g.where, g.s.week, g.overlay != null, JSON.stringify(g.plan), words, g.find_children("*", "Control", true, false).size()]
	for look in [["the Rail Yards", ["zone_dorms", "zone_depot", "job_aid", "job_see_teodor", "job_listen", "end_week"]], ["the city map", ["go_rail_yards", "person_0", "end_week"]]]:
		var names := []
		var pressed := []
		var deaf := []
		var i := 0
		while true:
			g._new_run()
			await _frames(2)
			if look[0] == "the city map":
				g.DistrictPage.open(g, "")
			await _frames(3)
			var all: Array = g.screen.find_children("*", "BaseButton", true, false).filter(func(x): return x.is_visible_in_tree() and not x.disabled and _shown(x).has_point(x.get_global_rect().get_center()))
			if i >= all.size():
				break
			var name := str(all[i].name)
			var at: Vector2 = all[i].get_global_rect().get_center()
			var was: Array = state.call()
			names.append(name)
			await _point(0, at, true)
			await _point(0, at, false, false, true)
			await _frames(3)
			if state.call() != was:
				pressed.append(name)
			else:
				await _finger(at, true)
				await _finger(at, false)
				await _frames(3)
				if state.call() == was:
					deaf.append(name)
			i += 1
		var missing: Array = look[1].filter(func(n): return not n in names)
		expect(missing.is_empty() and pressed.is_empty(), "%s: a touch taken back presses none of %s%s" % [look[0], names, "" if missing.is_empty() and pressed.is_empty() else " but pressed %s, missing %s" % [pressed, missing]])
		expect(deaf.all(func(n): return n == "zone_dorms"), "%s: and an ordinary tap on each does something (the zone you're looking at aside)%s" % [look[0], "" if deaf.is_empty() else ": quiet " + str(deaf)])
	g._new_run()
	await _frames(2)
	g.DistrictPage.open(g, "")
	await _frames(3)
	for sheet in ["a job's", "a small"]:
		if sheet == "a small":
			g._overlay_box("What came of it")
		else:
			var page = g.screen.get_node("page")
			page.sheet(page.jobs[0])
		await _frames(3)
		var beside := Vector2(20, 360)
		await _point(0, beside, true)
		await _point(0, beside, false, false, true)
		await _frames(3)
		expect(g.overlay != null, "a touch the phone takes back beside %s sheet leaves it open" % sheet)
		await _finger(beside, true)
		await _finger(beside, false)
		await _frames(3)
		expect(g.overlay == null, "and a tap beside %s sheet still closes it" % sheet)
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
	taken_done = true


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
