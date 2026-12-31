extends SceneTree
## The first weeks as a new player gets them (Duff, Dec 31, 2026: "a better tutorial and guidance on why things are
## necessary ... keep it story driven"): the opening, Mara and Kesh before each week, their note on the page, the question
## before an empty week, leaving mid-scene and coming back, and New Game for somebody who has been here before.
## Everything is tapped where it is drawn.
##   godot --headless --path . --script tools/first_weeks_check.gd        -> last line FIRST WEEKS PASS
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/first_weeks_check.gd -- --pics /tmp/first_weeks

const Campaign = preload("res://scripts/sim/campaign.gd")
const Story = preload("res://scripts/dialogue/story.gd")
const RunState = preload("res://scripts/sim/run_state.gd")
const SavedFile = preload("res://scripts/saved_file.gd")
const ScreenFit = preload("res://tools/screen_fit.gd")
const SHAPES := [Vector2i(1280, 720), Vector2i(1688, 780), Vector2i(1280, 960)]   # a 16:9 phone, a long one, a tablet

var ok := true
var pics := ""
var shot_n := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--pics")
	if i >= 0 and i + 1 < args.size():
		pics = args[i + 1]
		DirAccess.make_dir_recursive_absolute(pics)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


func _shot(name: String) -> void:
	if pics == "":
		return
	await _frames(3)
	shot_n += 1
	root.get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [pics, shot_n, name])


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * at   # taps come in window pixels
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	await _frames(2)


## Taps the button with this name or these words, wherever it is drawn. False if there isn't one to tap.
func _tap(what: String) -> bool:
	var g = current_scene
	var from: Node = g.overlay if g.overlay != null else g.screen
	for b in from.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and not b.disabled and (str(b.name) == what or (b is Button and b.text.contains(what))):
			await _click(b.get_global_rect().get_center())
			return true
	print("  nothing to tap called ", what, " on ", g.where)
	return false


## Reads a scene to the end by tapping CONTINUE; returns how many lines it had.
func _read(name: String) -> int:
	var g = current_scene
	var n := 0
	while g.where == "dialogue " + name and n < 40:
		if n in [0, 5]:
			await _shot(name + "_%d" % n)
		await _tap("CONTINUE")
		n += 1
	return n


func _game(opts := {}):
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	current_scene.new_opts = opts
	return current_scene


func _run() -> void:
	for f in ["run.save", "plan.save", "fight.save", "story.cfg", "legacy.cfg"]:
		DirAccess.remove_absolute("user://" + f)
	root.size = SHAPES[0]
	await _new_player()
	await _one_extra_a_week()
	await _comes_back()
	await _again_in_one_sitting()
	await _old_save()
	await _what_you_heard()
	await _heard_a_while_ago()
	await _fits()
	print("FIRST WEEKS PASS" if ok else "FIRST WEEKS FAIL")
	quit(0 if ok else 1)


func _new_player() -> void:
	var g = await _game()
	g.Screens.new_game(g)
	await _frames(3)
	expect(g.screen.find_child("walk_know", true, false) == null, "a new player isn't asked whether they know the yards")
	await _tap("begin")
	await _frames(2)
	g.opening.skip()
	await _frames(3)
	expect(g.where == "dialogue week_1", "the opening leads into week 1's scene (%s)" % g.where)
	# Left halfway through: Continue starts the scene again, not the week without it.
	await _tap("CONTINUE")
	g._go_back()
	await _frames(2)
	g._continue_run()
	await _frames(3)
	expect(g.where == "dialogue week_1" and g.dlg_log.size() == 1, "leave in the middle and Continue plays it again from the top (%s, line %d)" % [g.where, g.dlg_log.size()])
	expect(await _read("week_1") >= 6 and g.where == "district", "it reads through to the page (%s)" % g.where)
	await _shot("week_1_page")
	var note: Node = g.screen.find_child("lesson", true, false)
	expect(note != null and _says(note, "depot is the other half"), "week 1's note is pinned to the page, and points at the other half of the yards")
	g._go_back()
	await _frames(2)
	g._continue_run()
	await _frames(3)
	expect(g.where == "district", "seen once, it doesn't play again")
	# One tap too many.
	await _tap("end_week")
	expect(g.overlay != null and g.s.week == 1, "END THE WEEK with nobody on a job asks first")
	await _shot("nobody_has_a_job")
	await _tap("GIVE OUT JOBS")
	expect(g.overlay == null and g.where == "district" and g.s.week == 1, "and goes back to the page")
	# A real first week.
	for job in [["job_aid", "who_1"], ["job_listen", "who_2"]]:
		await _tap(job[0])
		await _tap(job[1])
	expect(g.plan.size() == 2, "two jobs given by touch")
	await _tap("end_week")
	await _frames(3)
	expect(g.where == "report" and g.s.week == 2, "a week with jobs in it just ends (%s)" % g.where)
	await _shot("week_1_report")
	await _tap("PLAN WEEK 2")
	expect(g.where == "dialogue week_2", "week 2 opens with its scene (%s)" % g.where)
	var skip: Button = g.screen.find_child("skip", true, false)
	expect(skip != null and skip.get_global_rect().size.y >= 60, "with SKIP beside CONTINUE")
	await _read("week_2")
	await _shot("week_2_page")
	# The rest of the weeks, one read and one skipped, on the page each time with the right note.
	for w in range(3, 7):
		g.s.week = w
		g.s.heat = 0
		g.s.supplies = 6
		if w == 4:
			for z in ["dorms", "depot"]:
				g.s.zones[z].certainty = 2 if z == "dorms" else 0
			g.s.zones.dorms.sentiment = 45
		g._start_planning()
		await _frames(2)
		expect(g.where == "dialogue week_%d" % w, "week %d opens with its scene (%s)" % [w, g.where])
		if w == 5:
			await _tap("skip")
		else:
			await _read("week_%d" % w)
		expect(g.where == "district" and g.screen.find_child("lesson", true, false) != null, "then the page, with a note on it (week %d, %s)" % [w, g.where])
		await _shot("week_%d_page" % w)
	expect(not g.knows_yards(), "nothing says they know the yards until a taught week 3 has really been played")
	g.s.week = 3
	g._start_planning()
	g._end_week(true)
	await _frames(3)
	expect(g.knows_yards(), "after week 3 this phone knows the yards")


func _says(n: Node, words: String) -> bool:
	return n.find_children("*", "Label", true, false).any(func(l): return words in l.text)


func _comes_back() -> void:
	var g = await _game()
	g.Screens.new_game(g)
	await _frames(3)
	expect(g.screen.find_child("walk_know", true, false) != null and g.new_opts.tutorial == false, "somebody who's been here is offered the yards without the teaching, and that's what's picked")
	await _shot("creator_again")
	await _tap("begin")
	await _frames(2)
	g.opening.skip()
	await _frames(3)
	expect(g.where == "district" and "expose" in Campaign.available_actions(g.s) and g.screen.find_child("lesson", true, false) == null, "no scene, no note, every job open (%s)" % g.where)
	g.Screens.new_game(g)
	await _frames(3)
	await _tap("walk_walk")
	expect(g.new_opts.tutorial == true, "and they can ask to be walked through it")
	await _tap("begin")
	await _frames(2)
	g.opening.skip()
	await _frames(3)
	expect(g.where == "dialogue week_1", "which starts it again (%s)" % g.where)


## Three things come true in the same week: one of them gets a word this week, and leaving or skipping doesn't let another in.
func _one_extra_a_week() -> void:
	var g = await _game({"tutorial": true})
	g._new_run()
	g.s.flags["talks"] = ["week_1", "week_2"]
	g.s.week = 3
	g.s.heat = 5
	g.s.supplies = 1
	Campaign.ledger_add(g.s, "lie", "Teodor")
	g._start_planning()
	await _frames(2)
	await _read("week_3")
	expect(g.where == "dialogue ledger_first", "after week 3's own scene, one more (%s)" % g.where)
	await _tap("CONTINUE")
	g._go_back()
	await _frames(2)
	g._continue_run()
	await _frames(3)
	expect(g.where == "dialogue ledger_first", "left in the middle, it is that one that plays again (%s)" % g.where)
	await _tap("skip")
	expect(g.where == "district", "skipped, the page comes next, not another scene (%s)" % g.where)
	g._go_back()
	await _frames(2)
	g._continue_run()
	await _frames(3)
	expect(g.where == "district", "and not after coming back either (%s)" % g.where)
	for next in [[4, "heat_five"], [5, "flour_gone"]]:
		g.s.week = next[0]
		g._start_planning()
		await _frames(2)
		await _tap("skip")
		expect(g.where == "dialogue " + next[1], "week %d gets the next one (%s)" % [next[0], g.where])
		await _read(next[1])
		expect(g.where == "district", "read, the page comes next (%s)" % g.where)


## New Game again without closing the game: the last answer isn't carried over, and New Game Plus never teaches.
func _again_in_one_sitting() -> void:
	var g = current_scene   # the one that was just asked to walk them through it
	g.show_title()
	await _frames(3)
	await _tap("NEW GAME")
	expect(g.where == "creator" and g.new_opts.get("tutorial") == false, "a second New Game starts on 'I know the yards' again (%s)" % [g.new_opts.get("tutorial")])
	await _tap("walk_walk")
	await _tap("difficulty_story")
	expect(g.new_opts.get("tutorial") == true and g.new_opts.difficulty == "story", "changing another row keeps the answer")
	# A run finishes: the next one is New Game Plus.
	var c := ConfigFile.new()
	c.set_value("legacy", "runs", 1)
	c.save(g.Screens.LEGACY_PATH)
	g.show_title()
	await _frames(3)
	await _tap("NEW GAME")
	expect(g.screen.find_child("walk_know", true, false) == null, "New Game Plus doesn't ask")
	await _tap("begin")
	await _frames(2)
	g.opening.skip()
	await _frames(3)
	expect(g.s.ngp == 1 and not g.s.flags.tutorial and g.where == "district", "and doesn't teach (%s)" % g.where)
	DirAccess.remove_absolute(g.Screens.LEGACY_PATH)


## What the page really says about a place, read off its labels, against the jobs really on it. The word is the rules' own reading
## (one in five is off by one). Something you only heard is written as heard, so a wrong "ready" sends nobody looking for a
## rally that isn't there (Codex on #65), and once the rally is there nothing beside it says wait.
func _what_you_heard() -> void:
	var g = await _game({"tutorial": true})
	g._new_run()
	g.s.week = 4
	var bad: Array[String] = []
	var off := 0
	var false_ready := 0
	var false_wait := 0
	for seed_value in 60:
		g.s.run_seed = seed_value
		for v in [[25, 25], [59, 59], [60, 60], [61, 61], [63, 63], [60, 70], [70, 40]]:   # dorms, depot: both alike, and not
			for sure in [1, 2]:
				g.s.zones.dorms.sentiment = v[0]
				g.s.zones.depot.sentiment = v[1]
				for z in ["dorms", "depot"]:
					g.s.zones[z].certainty = sure
				g.zone = "dorms"
				g.show_district()
				var said := _page_says(g)
				var heard: String = g.Rules.reading(g.s, "dorms").label
				off += int(heard != g.Rules.sentiment_state(v[0]))
				false_ready += int(heard == "Ready" and not said.rally)
				if false_ready == 1 and sure == 1 and heard == "Ready" and not said.rally:
					await _shot("heard_not_confirmed")
				var wrong := _argues(g, said, heard, v[0], sure)
				var half: String = str(g.Text.note(g.s, "yards_4").text).get_slice("Depot", 0)
				if (said.rally or (sure == 2 and v[0] >= 61)) != ("Dormitories: ready." in half):
					wrong += " note: " + half
				if sure == 1 and not said.rally and heard == "Ready" and not "Dormitories: sounds ready, can't be sure." in half:
					wrong += " note: " + half
				if wrong != "":
					bad.append("yards, seed %d, support %s, certainty %d:%s" % [seed_value, v, sure, wrong])
	# The city: one place at a time can be ready.
	g.s = Campaign.new_run(4, {"tutorial": false})
	g.s.ending = "window_closes"
	Campaign._yards_ended(g.s)
	g.s.event = {}
	for seed_value in 60:
		g.s.run_seed = seed_value
		for v in [36, 59, 60, 61, 62, 63, 70]:
			for sure in [1, 2]:
				g.s.districts.saltmarket.support = v
				g.s.districts.saltmarket.certainty = sure
				g.DistrictPage.open(g, "saltmarket", false)
				var said := _page_says(g)
				var heard: String = Campaign.reading(g.s, "saltmarket").label
				false_wait += int(said.rally and heard != "Ready")
				false_ready += int(heard == "Ready" and not said.rally)
				var wrong := _argues(g, said, heard, v, sure)
				if wrong != "":
					bad.append("city, seed %d, support %d, certainty %d:%s" % [seed_value, v, sure, wrong])
	for b in bad.slice(0, 6):
		print("  ", b)
	expect(bad.is_empty() and off > 20 and false_ready > 5 and false_wait > 5, "the page, the note and the jobs on it agree (%d don't; %d misheard, %d of them a false ready, %d a false wait)" % [bad.size(), off, false_ready, false_wait])


## Vig, playing #65: listen once in week 2, give nobody a job in week 3, and week 4 said nobody had ever listened. Tapped the
## same way here. What was heard and has gone stale is old news; what nobody has listened for still says so.
func _heard_a_while_ago() -> void:
	var g = await _game({"tutorial": true})
	g._new_run()
	g._start_planning()
	await _frames(3)
	await _tap("skip")
	await _tap("end_week")
	await _tap("LET THE WEEK GO")
	await _frames(3)
	await _tap("PLAN WEEK 2")
	await _tap("skip")
	await _tap("job_listen")
	await _tap("who_1")
	await _tap("end_week")
	await _frames(3)
	await _tap("PLAN WEEK 3")
	await _tap("skip")
	expect("they sound" in _page_says(g).text, "week 3: what was heard last week is on the page")
	await _tap("end_week")
	await _tap("LET THE WEEK GO")
	await _frames(3)
	await _tap("PLAN WEEK 4")
	while g.where.begins_with("dialogue "):
		await _tap("skip")
	var t: String = _page_says(g).text
	expect(g.s.week == 4 and int(g.s.zones.dorms.listens) == 1 and int(g.s.zones.dorms.certainty) == 0, "week 4: listened once, two weeks ago")
	expect("dormitories: old news, listen again." in t and "that's old news. listen again." in t and not "~" in t, "it's old news, on the page and in the note, with no number")
	expect("depot: nobody's listened." in t, "and where nobody has ever listened, it says that")
	await _shot("week_4_old_news")


## The words on the page now, all together, and whether a rally is one of its jobs.
func _page_says(g) -> Dictionary:
	var page = g.screen.get_node("page")
	var text := ""
	for l in page.find_children("*", "Label", true, false):
		text += l.text + "\n"
	return {"text": text.to_lower(), "rally": page.jobs.any(func(j): return j.action == "rally")}


## "" if what is written fits what is known, otherwise what is wrong with it.
func _argues(g, said: Dictionary, heard: String, support: int, sure: int) -> String:
	var t: String = said.text
	var out := ""
	if sure == 1 and not ("~%d of 100" % g.Rules.about(support, "Ready" if said.rally else heard)) in t:
		out += " only heard, and the number isn't an estimate"
	if said.rally:
		if not "they're ready" in t or "ready at 61" in t or "can't be sure" in t:
			out += " a rally is open and the page says wait"
	elif sure == 2:
		if not ("they're " + g.Rules.sentiment_state(support).to_lower()) in t or not ("%d of 100. ready%s" % [support, "." if support >= 61 else " at 61"]) in t:
			out += " confirmed, and it doesn't say so"
	else:
		if not ("they sound " + heard.to_lower()) in t or "they're " + heard.to_lower() in t or not "~" in t:
			out += " only heard, and it reads as fact"
		if heard == "Ready" and (not "can't be sure" in t or "ready at 61" in t):
			out += " a ready nobody has confirmed doesn't say so"
	return out


## A save written before any of this existed: it opens on its week, with a note and no scene.
func _old_save() -> void:
	var g = await _game()
	var s: RunState = Campaign.new_run(77, {"tutorial": true})
	s.week = 2
	s.flags.erase("talks")
	SavedFile.put(g.SAVE_PATH, s.to_json().to_utf8_buffer())
	DirAccess.remove_absolute(g.PLAN_PATH)
	g._continue_run()
	await _frames(3)
	expect(g.where == "district" and g.s.week == 2 and g.screen.find_child("lesson", true, false) != null, "a save from before the scenes opens on its page (%s)" % g.where)


## Every line and every note fits, and every button can be reached, on three shapes of screen at each text size.
func _fits() -> void:
	var st = root.get_node("Settings")
	var bad: Array[String] = []
	var looked := 0
	for shape in SHAPES:
		root.size = shape
		for size in [0, 2]:
			st.values = st.DEFAULTS.duplicate()
			st.set_value("text_size", size)
			var g = await _game({"tutorial": true})
			g._new_run()
			for w in range(1, 7):
				g.s.week = w
				g.s.bolt_holes = w % 3
				g.s.kills = 3 if w > 4 else 0
				g.show_district()
				await _frames(1)
				looked += 1
				for m in g.screen.get_node("page").misfits:
					bad.append("%s text %d, week %d: %s" % [shape, size, w, m])
			for node in Story.WEEK_NODES:
				g.show_dialogue(node, func(_v): g.where = "done", true)
				while g.where != "done":
					await _frames(1)
					looked += 1
					for p in ScreenFit.problems(g.screen, root.get_visible_rect()):
						bad.append("%s text %d, %s: %s" % [shape, size, node, p])
					g._dialogue_step()
	for b in bad.slice(0, 12):
		print("  ", b)
	expect(bad.is_empty() and looked > 300, "%d pages and lines fit on every shape and text size (%d don't)" % [looked, bad.size()])
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()
