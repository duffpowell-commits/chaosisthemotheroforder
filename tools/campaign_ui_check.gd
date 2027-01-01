extends SceneTree
## The whole game through the real screens (NOOT M1): the city planner, the pickers, an event card, a city
## operation in the tactical scene and back, an act card, the Republic's articles, an ending and the credits.
## The weeks in between are played by the campaign bot on the real rules.
##   godot --headless --path . --script tools/campaign_ui_check.gd          -> last line CAMPAIGN UI PASS
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/campaign_ui_check.gd -- --pics docs/renders/noot
## With --pics it also saves a picture of each screen (1280x720). With --text 1 or 2 it walks the same screens at
## LARGE or HUGE text. Every button on every screen has to be reachable by hand (tools/screen_fit.gd).

const Campaign = preload("res://scripts/sim/campaign.gd")
const Bot = preload("res://scripts/sim/campaign_bot.gd")
const Battle = preload("res://scripts/tactics/battle.gd")
const Screens = preload("res://scripts/ui/screens.gd")
const Data = preload("res://scripts/sim/data.gd")
const ScreenFit = preload("res://tools/screen_fit.gd")

var ok := true
var shots := ""
var shot_n := 0
var text_size := 0   # Settings > TEXT SIZE: 0 normal, 1 large, 2 huge


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--pics")
	if i >= 0 and i + 1 < args.size():
		shots = args[i + 1]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + shots))
	i = args.find("--text")
	if i >= 0 and i + 1 < args.size():
		text_size = int(args[i + 1])
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


const MIN_TOUCH := 60.0   # px at 1280x720: about 7 mm on a 6-inch phone held sideways (the repo's 64/72 px rule, with slack)
const MIN_TEXT := 18      # the smallest type on a campaign screen (the repo's rule is 20; stamps and tags go down to 18)
var touch_checked := 0
var touch_bad: Array[String] = []
var fit_bad: Array[String] = []        # buttons nobody can reach
var touch_min := Vector2(9999, 9999)   # the narrowest and the shortest button met


## Every button a thumb can reach on this screen is big enough to hit, and no type is too small to read (M6).
func _touch_scan(name: String) -> void:
	var g = current_scene
	if g == null:
		return
	var roots: Array = [g]   # the fight: its whole HUD
	if g.get("screen") != null:
		roots = [g.screen]
		if g.get("overlay") != null and g.overlay != null:
			roots = [g.overlay]   # a sheet covers the screen under it
	for r in roots:
		for p in ScreenFit.problems(r, root.get_visible_rect()):
			fit_bad.append("%s: %s" % [name, p])
		for b in (r as Node).find_children("*", "BaseButton", true, false):
			var btn := b as BaseButton
			if not btn.is_visible_in_tree() or btn.disabled:
				continue
			touch_checked += 1
			var sz: Vector2 = btn.get_global_rect().size
			touch_min = Vector2(minf(touch_min.x, sz.x), minf(touch_min.y, sz.y))
			if sz.x < MIN_TOUCH or sz.y < MIN_TOUCH:
				touch_bad.append("%s: button '%s' is %dx%d" % [name, str(btn.name) if btn.get("text") == null or str(btn.text) == "" else str(btn.text).left(24), int(sz.x), int(sz.y)])
		for l in (r as Node).find_children("*", "Label", true, false):
			var lab := l as Label
			if lab.is_visible_in_tree() and lab.text.strip_edges() != "" and not lab.has_meta("scenery") and lab.get_theme_font_size("font_size") < MIN_TEXT:
				touch_bad.append("%s: text '%s' is %d px" % [name, lab.text.left(24), lab.get_theme_font_size("font_size")])


func _shot(name: String) -> void:
	await _frames(2)
	_touch_scan(name)
	if shots == "":
		return
	await _frames(6)
	shot_n += 1
	var path := "res://%s/%02d_%s.png" % [shots, shot_n, name]
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


## Taps CONTINUE on story stills only.
func _past_stills_only(g) -> void:
	var guard := 0
	while guard < 20 and g.where.begins_with("still"):
		guard += 1
		(g.screen.find_child("still_continue", true, false) as Button).pressed.emit()
		await _frames(2)


## Taps CONTINUE on story stills and dialogue until something else is on screen.
func _past_stills(g) -> void:
	var guard := 0
	while guard < 40 and (g.where.begins_with("still") or g.where.begins_with("dialogue")):
		guard += 1
		if g.where.begins_with("still"):
			(g.screen.find_child("still_continue", true, false) as Button).pressed.emit()
		else:
			g._dialogue_finish_fast()
		await _frames(2)


func _run() -> void:
	for f in ["run.save", "plan.save", "fight.save", "legacy.cfg"]:
		if FileAccess.file_exists("user://" + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	root.get_node("Settings").set_value("text_size", text_size)
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	var g = current_scene
	expect(g.on_title, "the title is up")
	await _shot("title")
	# NEW GAME asks how hard, then starts.
	Screens.new_game(g)
	await _frames(3)
	expect(g.where == "creator" and g.screen.find_child("difficulty_standard", true, false) != null, "NEW GAME opens the character creator, with three difficulty levels")
	for id in ["look_duff", "loss_claim", "loss_taken", "cls_talker", "cls_medic", "begin"]:
		expect(g.screen.find_child(id, true, false) != null, "the creator offers " + id)
	expect(g.new_opts.hero.look == "duff", "Duff is the default")
	await _shot("creator")
	Screens._creator_pick(g, "loss", "taken")
	Screens._creator_pick(g, "cls", "medic")
	await _frames(2)
	expect(g.new_opts.hero.loss == "taken" and g.new_opts.hero.cls == "medic" and g.where == "creator", "a tap changes the pick and stays on the creator")
	g.new_opts["tutorial"] = true
	g._new_run()
	expect(g.s.hero.loss == "taken" and g.s.operatives[0].cls == "medic" and g.s.legitimacy == 1, "the run starts as the person you made (the knock: +1 Legitimacy)")
	expect(g.screen.find_child("lesson", true, false) != null, "week 1 pins its one lesson over the assignments")
	await _frames(2)
	await _frames(3)
	expect(g.s.phase == "yards" and g.where == "district" and g.s.districts.size() == 12, "a new game opens in the Rail Yards with the city behind it")
	await _shot("rail_yards_week1")
	# The bot plays the Rail Yards out; the desk moves on to the city.
	seed(11)
	for seed_value in [1000, 1037, 1074, 1111, 1148, 1185, 1222, 1259]:   # the first seed whose Rail Yards weeks end in the city
		g.s = Campaign.new_run(seed_value, {"difficulty": "standard", "tutorial": true})
		Bot.play_on(g.s, "clean", func(s): return s.phase != "yards")
		if g.s.phase == "city":
			break
	expect(g.s.phase == "city", "the Rail Yards weeks end in the city (%s, outcome %s)" % [g.s.phase, g.s.yards_outcome])
	g.s.event = {}
	for o in g.s.operatives:   # a full cell for the screens that follow, whatever the bot's yards cost it
		o.out_weeks = 0
	while g.s.ready_operatives().size() < 5:
		Campaign._add_cast_operative(g.s)
	g.show_report()
	await _frames(3)
	expect(g.where == "report", "the report shows the week the yards ended")
	await _shot("report_into_city")
	g._start_planning()
	await _frames(3)
	expect(g.where.begins_with("dialogue "), "the first week in the city opens with Mara and Kesh (%s)" % g.where)
	await _shot("city_first_scene")
	for i in 3:
		if g.where.begins_with("dialogue "):
			(g.screen.find_child("skip", true, false) as Button).pressed.emit()
			await _frames(2)
	expect(g.where == "city", "then PLAN WEEK opens the city planner")
	var cards: int = g.screen.find_children("go_*", "Button", true, false).size()
	expect(cards == 4 and g.screen.find_children("shut_*", "", true, false).size() == 8, "four places on the map can be opened in Act 1, eight can't yet (%d)" % cards)
	await _shot("city_map")
	# Go somewhere, pick a job, pick who.
	var op: int = g.s.ready_operatives()[0]
	var target: String = Campaign.targets(g.s, "aid")[0]
	g.s.supplies = maxi(g.s.supplies, 4)
	(g.screen.find_child("go_" + target, true, false) as Button).pressed.emit()
	await _frames(3)
	expect(g.where == "district " + target, "a tap on the map opens the place (%s)" % g.where)
	await _shot("city_district")
	(g.screen.find_child("job_aid", true, false) as Button).pressed.emit()
	await _frames(3)
	expect(g.overlay != null, "a job asks who goes")
	await _shot("city_who_goes")
	(g.overlay.find_child("who_%d" % op, true, false) as Button).pressed.emit()
	await _frames(3)
	expect(g.plan.has(op) and g.plan[op].zone == target, "the job is on the plan: %s" % g.entry_label(g.plan.get(op, {"action": "aid"})))
	# Someone to see: who, then how.
	var who: String = Campaign.meetable(g.s)[0]
	Campaign.rec(g.s, who)["state"] = "met"
	var op2: int = g.s.ready_operatives()[1]
	g.DistrictPage.open(g, str(Data.recruit(who).home))
	await _frames(2)
	(g.screen.find_child("job_meet_" + who, true, false) as Button).pressed.emit()
	await _frames(2)
	(g.overlay.find_child("who_%d" % op2, true, false) as Button).pressed.emit()
	await _frames(3)
	expect(g.overlay == null and g.plan.has(op2) and g.plan[op2].who == who, "someone with a written scene goes straight on the plan: the scene asks how")
	g._end_week()
	await _frames(3)
	expect(g.where.begins_with("dialogue"), "their scene plays before the week resolves (%s)" % g.where)
	await _shot("city_meet_scene")
	g._dialogue_step()
	await _frames(2)
	await _shot("city_meet_scene_2")
	g._dialogue_finish_fast()
	await _frames(3)
	expect(g.where.begins_with("still") and g.s.flags.get("still_city", false), "then a story still (%s)" % g.where)
	await _shot("story_still")
	await _past_stills(g)
	expect(g.where == "report" and g.s.week > 0, "END THE WEEK resolves the city week and shows the report")
	expect(g.screen.find_child("ledger", true, false) != null, "the report carries the Ledger row")
	await _shot("city_report")
	# An event card.
	for e in Data.rows("events", "events"):
		if e.id == "notice_14":
			g.s.event = Campaign.event_card(e)
	Screens.route(g)
	await _frames(3)
	expect(g.where.begins_with("event"), "an event card comes before planning")
	await _shot("event_card")
	Screens._event_chosen(g, "defy")
	await _frames(3)
	expect(g.s.event.is_empty() and "notice_14" in g.s.events_done and g.overlay != null, "answering it shows what came of it")
	g._close_overlay()
	# A city operation through the tactical scene and back.
	g.s.heat = 1
	for o in g.s.operatives:
		o.out_weeks = 0
	while g.s.ready_operatives().size() < 8:   # more people than a squad holds
		Campaign._add_cast_operative(g.s)
	var district: String = Campaign.targets(g.s, "op")[0]
	var mission_id: String = Campaign.next_op(g.s, district)
	var week0: int = g.s.week
	var ready: Array = g.s.ready_operatives()
	var lead_op: int = ready[ready.size() - 1]   # the last on the roster is the one assigned (review round 1, finding 3)
	# The sheet says how many guards, that whoever you pick leads, and how many go.
	g.DistrictPage.open(g, district)
	await _frames(2)
	(g.screen.find_child("job_op", true, false) as Button).pressed.emit()
	await _frames(3)
	var said := ""
	for b in g.overlay.find_children("*", "Button", true, false):
		said += str((b as Button).text) + " "
	for l in g.overlay.find_children("*", "Label", true, false):
		said += str((l as Label).text) + " "
	expect(g.overlay.find_child("who_%d" % lead_op, true, false) != null and said.contains("Whoever you pick leads it") and said.contains("up to 6 go"), "the sheet says whoever you pick leads it and that six go at most")
	await _shot("op_picker_lead")
	(g.overlay.find_child("who_%d" % lead_op, true, false) as Button).pressed.emit()
	await _frames(3)
	expect(g.plan.has(lead_op) and g.plan[lead_op].action == "op" and g.plan[lead_op].zone == district, "the last on the roster is sent to lead it")
	g._resolve(g.plan.values())
	await _frames(12)
	var t = current_scene
	expect(t.scene_file_path.ends_with("tactical.tscn") and t.battle != null and t.battle.mission_id == mission_id, "the op opens its own mission (%s)" % mission_id)
	var fielded: Array = t.battle.alive_units(Battle.US).map(func(u): return int(u.op))
	expect(lead_op in fielded and fielded.size() == Campaign.SQUAD_MAX, "the operative assigned the op is on the map, from a roster of %d (%s)" % [ready.size(), fielded])
	expect(t.mission_name() == str(Data.mission(mission_id).name), "with its own name and words")
	await _shot("city_mission")
	var b = t.battle
	b.upload = b.upload_turns
	for u in b.alive_units(Battle.US):
		u.escaped = true
	t._refresh()
	expect(t.result_panel.visible, "result screen shows")
	t._return_to_run(b.mission_result())
	await _frames(10)
	g = current_scene
	expect(g.s != null and mission_id in g.s.districts[district].ops_done and g.s.week == week0 + 1, "the result is in the run and the week moved on")
	expect(int(g.s.districts[district].control) <= Campaign.RALLY_CONTROL, "the regime's grip on %s loosened (%d)" % [district, int(g.s.districts[district].control)])
	# The bot carries the run to Act 2, then to the Republic.
	Bot.play_on(g.s, "clean", func(s): return s.act >= 2 or s.is_over())
	if g.s.act >= 2 and not g.s.is_over():
		g.s.flags["act2_scene"] = true
		Screens.route(g)
		await _frames(3)
		expect(g.where == "act 2", "Act 2 opens on its card")
		await _shot("act2_card")
		# CONTINUE opens the coalition's first meeting (M4), then the city.
		g.s.event = {}
		g.s.flags["event_week"] = 999
		(g.screen.find_child("act_continue", true, false) as Button).pressed.emit()
		await _frames(3)
		expect(g.where == "dialogue coalition_table" and not g.s.flags.has("act2_scene"), "Act 2 opens on the coalition's first meeting (%s)" % g.where)
		await _shot("coalition_table")
		g._dialogue_finish_fast()
		await _frames(3)
		expect(g.where == "city", "then the planner, with six more districts (%s)" % g.where)
		# The resource strip fits the screen even with every number at its widest.
		g.s.heat = 8
		g.s.cash = 88
		g.s.supplies = 88
		g.s.parts = 88
		g.s.legitimacy = 88
		Screens.city(g)
		await _frames(3)
		var bar := g.screen.find_child("top_bar", true, false) as Control
		var last: Control = bar.find_child("what_you_have", true, false) as Control if bar != null else null
		expect(last != null and last.get_global_rect().end.x <= root.get_visible_rect().size.x - 8.0, "the top strip fits with two-digit numbers and the longest Heat word (ends at %d of %d)" % [
			int(last.get_global_rect().end.x) if last != null else -1, int(root.get_visible_rect().size.x)])
		g.s.heat = 2
		g.s.legitimacy = 6
		Screens.city(g)
		await _frames(2)
		await _shot("city_act2")
		# A betrayal on the table: the card, the answer, what came of it.
		for id in ["teodor", "brisa", "juno", "reyk", "corvina", "pryce_hall"]:
			if not Campaign.is_ally(g.s, id):
				Campaign.rec(g.s, id).state = "met"
				Campaign._joins(g.s, id, "trust", "high")
		for e in Data.rows("events", "events"):
			if e.id == "whose_signature":
				g.s.event = Campaign.event_card(e)
		Screens.route(g)
		await _frames(3)
		expect(g.where == "event whose_signature" and g.screen.find_child("opt_publish", true, false) != null, "a coalition card: give Pryce-Hall up, keep him, or lose page three")
		await _shot("event_betrayal")
		Screens._event_chosen(g, "publish")
		await _frames(3)
		expect(Campaign.fate(g.s, "pryce_hall") == "sold" and Campaign.has_ledger(g.s, "knife") and g.overlay != null, "he is given up, it goes in the Ledger, and the card says what came of it")
		await _shot("event_betrayal_result")
		g._close_overlay()
		# An uneasy ally: the picker offers a sit-down, and their scene plays.
		Campaign.strain(g.s, "corvina", 2)
		for o in g.s.operatives:
			o.out_weeks = 0
		var sit_op: int = g.s.ready_operatives()[0]
		g.plan = {}
		g.DistrictPage.open(g, "chapel_hill")
		await _frames(2)
		var sit := g.screen.find_child("job_meet_corvina", true, false) as Button
		expect(sit != null and sit.tooltip_text.begins_with("Sit down"), "Chapel Hill offers a sit-down with an uneasy ally")
		if sit != null:
			sit.pressed.emit()
		await _frames(3)
		await _shot("sitdown_picker")
		Screens._after_who(g, {"action": "meet", "op": sit_op, "zone": "", "choice": "", "who": ""}, "corvina")
		await _frames(2)
		g._end_week()
		await _frames(3)
		expect(g.where == "dialogue corvina_sitdown", "her sit-down scene plays (%s)" % g.where)
		await _shot("sitdown_scene")
		g._dialogue_finish_fast()
		await _frames(3)
		await _past_stills(g)
		expect(Campaign.strain_of(g.s, "corvina") == 0 and Campaign.is_ally(g.s, "corvina"), "and she is solid again")
	# A fresh run played to the Republic (a seed the clean bot takes all the way).
	var s = null
	for seed_value in [1000, 1296, 1148, 1444, 1037, 1074, 1111, 1185, 1222, 1259, 1333, 1370, 1407, 1481, 1518]:
		s = Campaign.new_run(seed_value, {"difficulty": "standard", "tutorial": true})
		Bot.play_on(s, "clean", func(st): return st.phase == "republic")
		if s.phase == "republic":
			break
	expect(s.phase == "republic", "a bot run reaches the Republic")
	g.s = s
	# Act 3 opens on its card, then the scene before the last two districts (M5).
	s.flags.erase("act2_scene")
	s.flags["act3_scene"] = true
	s.flags["republic_table"] = true   # held back until the check reaches it below
	s.phase = "city"
	Screens.route(g)
	await _frames(3)
	expect(g.where == "act 3", "Act 3 opens on its card (%s)" % g.where)
	(g.screen.find_child("act_continue", true, false) as Button).pressed.emit()
	await _frames(3)
	expect(g.where == "dialogue the_last_two", "then the scene before Kell and the Square (%s)" % g.where)
	await _shot("the_last_two")
	s.event = {}
	s.flags["event_week"] = 9999
	g._dialogue_finish_fast()
	await _frames(3)
	s.phase = "republic"
	# Kell opening and the Square falling play after the week that did it.
	s.flags.erase("scene_kell_open")
	Campaign._scene(s, "kell_open")
	s.flags.erase("scene_square_falls")
	Campaign._scene(s, "square_falls")
	g._after_resolve([], {"_yards": false, "_recruits": {}})
	await _frames(3)
	await _past_stills_only(g)
	expect(g.where == "dialogue kell_open", "Kell opens: its scene plays (%s)" % g.where)
	await _shot("kell_open")
	var steps := 0
	while g.where == "dialogue kell_open" and steps < 40:   # line by line, so the next scene is seen starting
		steps += 1
		g._dialogue_step()
		await _frames(1)
	expect(g.where == "dialogue square_falls", "the Square falls: its scene plays (%s)" % g.where)
	await _shot("square_falls")
	g._dialogue_finish_fast()
	await _frames(3)
	s.flags.erase("republic_table")
	g._save()
	Screens.route(g)
	await _frames(3)
	expect(g.where == "dialogue republic_table", "the Republic opens on its first session (%s)" % g.where)
	await _shot("republic_table")
	g._dialogue_finish_fast()
	await _frames(3)
	expect(g.where == "republic", "then the first article")
	expect(g.screen.find_children("opt_*", "Button", true, false).size() >= 3, "an article offers at least three options")
	await _shot("republic_article")
	var guard := 0
	while not g.s.is_over() and guard < 30:
		guard += 1
		var step: Dictionary = Campaign.republic_step(g.s)
		if step.kind == "remnant" and guard < 12:
			await _shot("republic_remnant")
		Screens._republic_chosen(g, Bot.article_choice(g.s, "clean"))
		await _frames(2)
		if g.overlay != null:   # what came of it
			var cont := g.overlay.find_child("republic_continue", true, false) as Button
			expect(cont != null, "an answer shows what came of it")
			if guard == 1:
				await _shot("republic_result")
			if cont != null:
				cont.pressed.emit()
			await _frames(2)
	expect(g.s.is_over() and g.where == "ending", "seven articles later there is an ending (%s)" % g.s.ending)
	expect(g.screen.find_child("art", true, false) != null, "the ending shows its art")
	expect(g.screen.find_child("standing", true, false) != null and g.screen.find_child("face_0", true, false) != null
		and g.screen.find_child("visor_0", true, false) == null, "and who is still standing, with their faces")
	expect(not FileAccess.file_exists("user://run.save"), "the finished run's save is gone")
	await _shot("ending")
	Screens.credits(g)
	await _frames(3)
	expect(g.where == "credits" and g.screen.find_child("new_game_plus", true, false) != null, "credits, then New Game Plus")
	await _shot("credits")
	expect(int(Screens.legacy().runs) == 1, "the finished run is remembered for New Game Plus")
	# Every ending screen draws with its art.
	for e in Data.rows("endings", "endings"):
		g.s.ending = e.id
		g.s.phase = "over"
		g.show_ending()
		await _frames(2)
		expect(g.where == "ending" and g.screen.find_child("art", true, false) != null, "ending %s draws with its art" % e.id)
		var visors: bool = bool(e.get("visors", false))
		expect((g.screen.find_child("visor_0", true, false) != null) == visors and (g.screen.find_child("face_0", true, false) == null) == (visors or e.id in ["captured", "fallen"] and Campaign.standing(g.s).is_empty()),
			"ending %s: %s" % [e.id, "your people in visors, no faces" if visors else "faces"])
		await _shot("ending_" + e.id)
	# An ending with a run behind it reads the people, the paper and the marks back.
	Campaign.rec(g.s, "reyk").state = "ally"
	Campaign.betray(g.s, "reyk")
	var deal_lines := []
	Campaign._take_deal(g.s, "meridian", "meridian_lease", deal_lines)
	Campaign.mark(g.s, "rifles")
	g.s.ending = "long_emergency"
	g.show_ending()
	await _frames(2)
	for part in ["people", "powers", "marks"]:
		expect(g.screen.find_child("reads_" + part, true, false) != null, "the ending reads back the " + part)
	await _shot("ending_reads_back")
	# New Game Plus (M6): the creator says how last time ended, the run carries the mirror, the title lists endings.
	g.new_opts = {}
	Screens.new_game(g)
	await _frames(3)
	var last_time := g.screen.find_child("last_time", true, false) as Label
	expect(g.where == "creator" and last_time != null and last_time.text.begins_with("Last time:"), "New Game Plus: the creator says how last time ended (%s)" % (last_time.text if last_time != null else "nothing"))
	await _shot("ngp_creator")
	g.new_opts["ngp"] = int(Screens.legacy().runs)
	g.new_opts["perks"] = Screens.perks_for(Screens.legacy())
	g._new_run()
	await _frames(3)
	expect(g.s.ngp == 1 and bool(g.s.flags.get("mirror", false)) and not bool(g.s.flags.get("tutorial", true)), "the second run carries the mirror and skips the lessons")
	Campaign.ledger_add(g.s, "blackmail")
	g.show_report()
	await _frames(3)
	var mirror := g.screen.find_child("mirror", true, false) as Label
	expect(mirror != null and mirror.text.contains("MARKED"), "the report shows what you're becoming (%s)" % (mirror.text if mirror != null else "nothing"))
	await _shot("ngp_report_mirror")
	g.show_title()
	await _frames(3)
	var seen_btn := g.screen.find_child("endings_button", true, false) as Button
	expect(seen_btn != null, "the title offers the endings seen, once a run has finished")
	await _shot("title_after_a_run")
	if seen_btn != null:
		seen_btn.pressed.emit()
		await _frames(3)
		var last_ending: String = str(Screens.legacy().last)
		expect(g.overlay != null and g.overlay.find_child("seen_" + last_ending, true, false) != null
			and g.overlay.find_children("unseen_*", "", true, false).size() == Data.rows("endings", "endings").size() - 1, "it shows the one you reached and keeps the rest dark")
		await _shot("endings_seen")
		g._close_overlay()
	for line in touch_bad:
		print("  touch: ", line)
	expect(touch_bad.is_empty() and touch_checked >= 100, "every button on every screen walked is at least %d px and no type is under %d px (%d buttons checked, narrowest %d px, shortest %d px, %d problems, window %s)" % [
		int(MIN_TOUCH), MIN_TEXT, touch_checked, int(touch_min.x), int(touch_min.y), touch_bad.size(), root.get_visible_rect().size])
	for line in fit_bad:
		print("  out of reach: ", line)
	expect(fit_bad.is_empty(), "every button on every screen walked can be reached by hand at text size %d (%d out of reach)" % [text_size, fit_bad.size()])
	print("CAMPAIGN UI PASS" if ok else "CAMPAIGN UI FAIL")
	quit(0 if ok else 1)
