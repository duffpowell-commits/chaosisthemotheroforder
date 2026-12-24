extends SceneTree
## Every district's page, the city map and the "who goes" sheet, on three shapes of screen, at every text size, in every
## state a place can be in: is there anything a finger can't get to, too small to hit, too small to read, or too long for
## its box? Then a job is given, moved and taken back by touch.
##   godot --headless --path . --script tools/district_check.gd          -> last line DISTRICTS PASS

const Campaign = preload("res://scripts/sim/campaign.gd")
const Data = preload("res://scripts/sim/data.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const ScreenFit = preload("res://tools/screen_fit.gd")
const SHAPES := [Vector2i(1280, 720), Vector2i(1560, 720), Vector2i(1280, 960), Vector2i(1561, 720)]
const HOLES := {Vector2i(1561, 720): Vector2(92, 40)}   # the long phone again, with a deep camera hole on the left and round corners on the right
const MIN_TOUCH := 60.0
const MIN_TEXT := 18

var ok := true
var g
var bad := {}
var pages := 0
var buttons := 0
var walked := 0   # jobs given through their own button
var given := {}   # the actions among them


func _init() -> void:
	_run.call_deferred()


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _city_run():
	var s = Campaign.new_run(1000, {"difficulty": "standard", "tutorial": false})
	s.phase = "city"
	s.act = 3
	s.week = 48
	s.heat = 8; s.cash = 88; s.supplies = 88; s.parts = 88; s.legitimacy = 88
	while s.operatives.size() < Campaign.MAX_OPERATIVES:
		if Campaign._add_cast_operative(s) == "":
			break
	s.operatives[5].out_weeks = 2
	return s


func _hole(px: Vector2) -> void:
	load("res://scripts/ui/district_page.gd").hole_px = px


func _look(from: Node, name: String) -> void:
	pages += 1
	var view := root.get_visible_rect()
	var hole: Vector2 = load("res://scripts/ui/district_page.gd").hole_px * view.size.x / root.size.x
	for c: Control in from.find_children("*", "Control", true, false):
		if hole == Vector2.ZERO or not (c is Label or c is BaseButton) or not c.is_visible_in_tree() or c.has_meta("scenery") or (c is Label and c.text.strip_edges() == ""):
			continue
		var r := c.get_global_rect()
		if r.position.x < hole.x - 0.5 or r.end.x > view.size.x - hole.y + 0.5:
			_note("under the camera hole: %s '%s' %d to %d" % [c.name, str(c.text).left(24) if "text" in c else "", int(r.position.x), int(r.end.x)], name)
	for p in ScreenFit.problems(from, view):
		_note("out of reach: %s" % p, name)
	for b: BaseButton in from.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled:
			continue
		buttons += 1
		if b.size.x < MIN_TOUCH or b.size.y < MIN_TOUCH - 0.5:
			_note("too small to hit: %s %s" % [b.name, b.size], name)
	for l: Label in from.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text.strip_edges() != "" and l.get_theme_font_size("font_size") < MIN_TEXT and not l.has_meta("scenery"):
			_note("too small to read: '%s' %d px" % [l.text.left(30), l.get_theme_font_size("font_size")], name)
	var page = g.screen.get_node("page")
	for m in page.misfits:
		_note("doesn't fit: " + m, name)
	page.misfits.clear()


func _note(what: String, where: String) -> void:
	if not bad.has(what):
		bad[what] = where


func _run() -> void:
	for f in ["run.save", "plan.save", "fight.save"]:
		DirAccess.remove_absolute("user://" + f)
	var st = root.get_node("Settings")
	for shape in SHAPES:
		root.size = shape
		_hole(HOLES.get(shape, Vector2.ZERO))
		for size in st.TEXT_SCALES.size():
			st.values = st.DEFAULTS.duplicate()
			st.values["text_size"] = size
			change_scene_to_file("res://scenes/game.tscn")
			await _frames(4)
			g = current_scene
			var at := "%dx%d, text %d" % [shape.x, shape.y, size]
			g.new_opts = {}
			g._new_run()
			for week in range(1, 7):   # the Rail Yards weeks, both sides, lessons and all
				g.s.week = week
				for z in ["dorms", "depot"]:
					g.zone = z
					g.s.zones[z].certainty = week % 3
					g.show_district()
					_look(g.screen, "%s, yards week %d %s" % [at, week, z])
					if size == 2 and week in [1, 3]:
						await _walk_jobs("rail_yards", "%s, yards week %d %s" % [at, week, z])
			if size == 2:   # the Rail Yards with everything to say: the rally, the strike and the truth
				_yards_full()
				for z in ["dorms", "depot"]:
					g.zone = z
					await _walk_jobs("rail_yards", "%s, yards ready %s" % [at, z])
			var s = _city_run()
			g.s = s
			for state in ["rumor", "ready", "free", "occupied"]:
				for id in s.districts:
					var d: Dictionary = s.districts[id]
					d.open = true
					d.status = state if state in ["free", "occupied"] else "regime"
					d.certainty = 0 if state == "rumor" else 2
					d.support = 100 if state == "ready" else 24
					d.attention = 3
					d.control = 100 if state != "ready" else 40
				for id in s.districts:
					var ops: Array = s.ready_operatives()
					g.plan = {}
					for j in g.DistrictPage.jobs_here(g, id).slice(0, 3):
						if state == "ready" or j.action == "aid":   # some with faces on, some asking
							g.plan[ops[g.plan.size()]] = {"action": j.action, "op": ops[g.plan.size()], "zone": j.zone, "choice": "", "who": j.person}
					g.DistrictPage.open(g, id)
					_look(g.screen, "%s, %s %s" % [at, id, state])
					if size != 1 and shape == SHAPES[0]:
						for j in g.screen.get_node("page").jobs:
							g.screen.get_node("page").sheet(j)
							await _frames(1)
							_look(g.overlay, "%s, %s sheet for %s" % [at, id, j.key])
						g._close_overlay()
					if size == 2 or (size == 0 and shape == SHAPES[0]):
						await _walk_jobs(id, "%s, %s %s" % [at, id, state])
				g.plan = {}
				g.DistrictPage.open(g, "")
				await _frames(1)
				_look(g.screen, "%s, map %s" % [at, state])
				if size == 2 or (size == 0 and shape == SHAPES[0]):
					await _walk_jobs("", "%s, map %s" % [at, state])
			for act in [1, 2, 3]:   # the map with its lesson pinned on it
				s.act = act
				s.flags["tutorial"] = true
				s.flags.erase("lessons")
				g.DistrictPage.open(g, "")
				await _frames(1)
				_look(g.screen, "%s, map act %d" % [at, act])
	for w in bad:
		print("  ", w, "   [", bad[w], "]")
	expect(bad.is_empty() and pages > 500, "%d pages and sheets, %d buttons: everything can be reached, hit, read and fits (%d problems)" % [pages, buttons, bad.size()])
	expect(walked > 500, "%d jobs opened through their own button and given to a face by touch" % walked)
	var never := (Campaign.ACTIONS.keys() + Rules.ACTIONS.keys()).filter(func(a): return not given.has(a))
	expect(never.is_empty(), "every kind of job was given that way at least once (never: %s)" % [never])
	st.values = st.DEFAULTS.duplicate()
	st.save_settings()
	await _by_touch()
	await _fooled()
	print("DISTRICTS PASS" if ok else "DISTRICTS FAIL")
	quit(0 if ok else 1)


func _yards_full() -> void:
	g.new_opts = {"tutorial": false}
	g._new_run()
	g.new_opts = {}
	g.s.week = 4
	for z in ["dorms", "depot"]:
		g.s.zones[z].sentiment = 100
	g.s.teodor.state = "ally"
	g.s.teodor.loyalty = "high"
	g.s.teodor.lied = true


## Every job the rules allow in a place this week, asked of the rules and not of the page: [button name, action, zone, who].
## In the city, "" is the map, which has the jobs with no place of their own.
func _allowed(id: String) -> Array:
	var out := []
	for a in Campaign.available_actions(g.s):
		if g.in_yards():
			out.append(["job_" + a, a, g.zone if Rules.ACTIONS[a].zone else "", ""])
		elif Campaign.ACTIONS[a].get("who", false):
			for who in (Campaign.meetable(g.s) if a == "meet" else Campaign.confessable(g.s)):
				if str(Data.recruit(who).get("home", "")) == id:
					out.append(["job_%s_%s" % [a, who], a, "", who])
		elif Campaign.ACTIONS[a].zone:
			if id in Campaign.targets(g.s, a):
				out.append(["job_" + a, a, id, ""])
		elif id == "":
			out.append(["job_" + a, a, "", ""])
	return out


## Every one of those jobs through the button a player sees: a finger goes down where it is drawn, its own sheet has to
## open, and a finger on a face has to put that person on that job (or say why the rules won't have it). A job with no
## button, or with something lying over it, fails here (Codex, Dec 22: the sheets used to be opened straight from the data).
func _walk_jobs(id: String, name: String) -> int:
	var worked := 0
	var op: int = g.s.ready_operatives()[0]
	for job in _allowed(id):
		g.plan = {}
		g.DistrictPage.open(g, id)
		await _frames(1)
		var why := await _give(job, op)
		if why == "":
			worked += 1
			given[job[1]] = true
		else:
			_note("job by touch: " + why, name)
	g.plan = {}
	g._close_overlay()
	walked += worked
	return worked


func _give(job: Array, op: int) -> String:
	if not await _tap(job[0], g.screen):
		return "no button for %s" % job[0]
	if g.overlay == null or not g.overlay.has_meta("job"):
		return "%s: a tap where it is drawn opens nothing" % job[0]
	var sheet: Array = g.overlay.get_meta("job")
	if "job_" + str(sheet[0]) != job[0] or str(sheet[1]) != job[2]:
		return "%s for '%s' opens the sheet for %s" % [job[0], job[2], sheet]
	var title := ""   # what the job is called there, which is what the person on it should say they're on
	for l: Label in g.overlay.find_children("*", "Label", true, false):
		if title == "":
			title = l.text
	if not await _tap("who_%d" % op, g.overlay):
		return "%s: nobody to send" % job[0]
	var entry := {"action": job[1], "op": op, "zone": job[2], "choice": "", "who": job[3]}
	var err: String = Campaign.validate(g.s, [entry])
	if err != "":
		return "" if g.plan.is_empty() and g.message.text == err else "%s: the rules say '%s', the page says '%s'" % [job[0], err, g.message.text]
	if g.overlay != null:   # posters and some meetings ask how before they are planned: take the first answer
		var how: Array = g.overlay.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)
		if how.is_empty() or not await _press(how[0]):
			return "%s: asks how, and there is nothing to answer with" % job[0]
	var got: Dictionary = g.plan.get(op, {})
	if got.get("action", "") != job[1] or str(got.get("zone", "")) != job[2] or str(got.get("who", "")) != job[3]:
		return "%s: a tap on a face planned %s" % [job[0], got]
	# Then on every list that says what they're doing: another job's sheet, opened by its own button.
	var other: BaseButton = null
	for b: BaseButton in g.screen.find_children("job_*", "BaseButton", true, false):
		if b.name != job[0] and b.is_visible_in_tree() and not b.disabled:
			other = b
			break
	if other == null:
		return ""
	await _press(other)
	var cell: Node = g.overlay.find_child("who_%d" % op, true, false) if g.overlay != null else null
	var said: Array = cell.find_children("*", "Label", true, false).map(func(l): return str(l.text)) if cell != null else []
	g._close_overlay()
	if not said.any(func(t): return t.to_lower().begins_with(("On: " + title).to_lower())):
		return "%s: given '%s', the next sheet says %s" % [job[0], title, said]
	return ""


## The walk has to be able to fail: a job button that isn't there, one with something over it, and one that opens
## another job's sheet.
func _fooled() -> void:
	g.s = _city_run()
	for id in g.s.districts:
		g.s.districts[id].open = true
	g.s.event = {}
	g.plan = {}
	for spec in [["kell", "aid", "kell"], ["", "safehouse", ""], ["", "scavenge", ""]]:   # a district's job, and two of the map's
		var job := ["job_" + spec[1], spec[1], spec[2], ""]
		var where: String = "the map" if spec[0] == "" else spec[0]
		await _fresh(spec[0])
		var sound := await _give(job, 0)
		expect(sound == "", "a sound page: %s on %s can be given by touch %s" % [spec[1], where, sound])
		for trick in ["missing", "covered", "switched"]:
			await _fresh(spec[0])
			var b := g.screen.find_child(job[0], true, false) as BaseButton
			match trick:
				"missing":
					b.free()
				"covered":
					var lid := ColorRect.new()
					lid.size = root.get_visible_rect().size
					g.screen.get_node("page").add_child(lid)
				"switched":
					var other := g.screen.find_child("job_listen" if spec[0] != "" else "job_lay_low", true, false) as BaseButton
					b.name = "aside"
					other.name = job[0]
			var why := await _give(job, 0)
			expect(why != "", "%s on %s: a button that is %s is caught (%s)" % [spec[1], where, trick, why])
			g._close_overlay()


func _fresh(id: String) -> void:
	g.plan = {}
	g._close_overlay()
	g.DistrictPage.open(g, id)
	await _frames(1)


func _tap(nm: String, from: Node = null) -> bool:
	if from == null:
		from = g.overlay if g.overlay != null else g.screen
	var b := from.find_child(nm, true, false) as BaseButton
	if b == null or b.disabled or not b.is_visible_in_tree():
		print("  no button ", nm)
		return false
	return await _press(b)


func _press(b: BaseButton) -> bool:
	var at := b.get_global_transform() * (b.size / 2.0)
	for down in [true, false]:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = down
		t.position = root.get_final_transform() * at
		Input.parse_input_event(t)
		Input.flush_buffered_events()
		await process_frame
	await _frames(2)
	return true


## The city by touch: every open place from the map and back, one job given, moved, and taken off, then the week ended.
func _by_touch() -> void:
	root.size = Vector2i(1560, 720)
	_hole(Vector2.ZERO)
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(4)
	g = current_scene
	g.s = _city_run()
	g.s.heat = 1
	g.s.week = 20
	g.s.event = {}
	for id in g.s.districts:
		g.s.districts[id].open = true
	g.plan = {}
	g.place = ""
	g.show_district()
	await _frames(2)
	expect(g.where == "city", "the week opens on the map")
	var went := 0
	for id in g.s.districts:
		if await _tap("go_" + id) and g.where == "district " + id and await _tap("to_map") and g.where == "city":
			went += 1
	expect(went == 12, "all twelve places open from the map by touch, and THE CITY goes back (%d of 12)" % went)
	var ok2: bool = await _tap("go_lantern_row") and await _tap("job_aid")
	expect(ok2 and g.overlay != null, "a tap on a job asks who goes")
	ok2 = await _tap("who_1")
	expect(ok2 and g.overlay == null and g.plan.has(1) and g.plan[1].action == "aid" and g.plan[1].zone == "lantern_row" and g.where == "district lantern_row", "a tap on Mara's face sends her, and you're still in Lantern Row")
	ok2 = await _tap("job_listen") and await _tap("who_1")
	expect(ok2 and g.plan.size() == 1 and g.plan[1].action == "listen", "tapped for another job, she moves to it")
	ok2 = await _tap("job_listen") and await _tap("who_1")
	expect(ok2 and g.plan.is_empty(), "tapped again on the job she has, she's off it")
	ok2 = await _tap("job_aid") and await _tap("who_0") and await _tap("to_map") and await _tap("person_0")
	expect(ok2 and g.overlay != null, "on the map, a tap on someone with a job opens that job")
	ok2 = await _tap("back")
	expect(ok2 and g.overlay == null, "BACK closes it")
	ok2 = await _tap("person_2")
	expect(ok2 and g.message.text != "", "someone without a job: it says to tap a place (%s)" % g.message.text)
	ok2 = await _tap("job_lay_low") and await _tap("who_2") and g.plan.size() == 2
	expect(ok2 and g.where == "city", "a job with no place of its own is given from the map")
	var week: int = g.s.week
	ok2 = await _tap("end_week")
	await _frames(4)
	expect(ok2 and g.s.week == week + 1, "END THE WEEK ends it (week %d to %d)" % [week, g.s.week])
	# Too many jobs, and jobs you can't pay for.
	g.s = _city_run()
	g.s.supplies = 1
	g.s.event = {}
	g.plan = {}
	g.place = "saltmarket"
	g.s.districts.saltmarket.open = true
	g.show_district()
	await _frames(2)
	ok2 = await _tap("job_aid") and await _tap("who_1")
	expect(ok2 and g.plan.is_empty() and g.message.text.contains("supplies"), "a job you can't pay for isn't taken, and it says why (%s)" % g.message.text)
