extends SceneTree
## The whole game through the real screens (NOOT M1): the city planner, the pickers, an event card, a city
## operation in the tactical scene and back, an act card, the Republic's articles, an ending and the credits.
## The weeks in between are played by the campaign bot on the real rules.
##   godot --headless --path . --script tools/campaign_ui_check.gd          -> last line CAMPAIGN UI PASS
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/campaign_ui_check.gd -- --pics docs/renders/noot
## With --pics it also saves a picture of each screen (1280x720).

const Campaign = preload("res://scripts/sim/campaign.gd")
const Bot = preload("res://scripts/sim/campaign_bot.gd")
const Battle = preload("res://scripts/tactics/battle.gd")
const Screens = preload("res://scripts/ui/screens.gd")
const Data = preload("res://scripts/sim/data.gd")

var ok := true
var shots := ""
var shot_n := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--pics")
	if i >= 0 and i + 1 < args.size():
		shots = args[i + 1]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + shots))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


func _shot(name: String) -> void:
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
	expect(g.where == "city", "PLAN WEEK opens the city planner")
	var cards: int = g.screen.find_children("district_*", "PanelContainer", true, false).size()
	expect(cards == 4, "four districts are open in Act 1 (%d cards)" % cards)
	await _shot("city_planner")
	# Pick a job: action, then district.
	var op: int = g.s.ready_operatives()[0]
	g._pick_action(op)
	await _frames(3)
	expect(g.overlay != null, "the action picker opens")
	await _shot("city_actions")
	g._after_action(op, "aid")
	await _frames(3)
	expect(g.overlay != null, "aid asks where")
	await _shot("city_pick_district")
	var target: String = Campaign.targets(g.s, "aid")[0]
	g.s.supplies = maxi(g.s.supplies, 4)
	Screens._after_zone(g, {"action": "aid", "op": op, "zone": "", "choice": "", "who": ""}, target)
	await _frames(3)
	expect(g.plan.has(op) and g.plan[op].zone == target, "the job is on the plan: %s" % g.entry_label(g.plan.get(op, {"action": "aid"})))
	# Someone to see: who, then how.
	var who: String = Campaign.meetable(g.s)[0]
	Campaign.rec(g.s, who)["state"] = "met"
	var op2: int = g.s.ready_operatives()[1]
	Screens.pick_target(g, {"action": "meet", "op": op2, "zone": "", "choice": "", "who": ""})
	await _frames(3)
	expect(g.overlay != null, "see someone asks who")
	Screens._after_who(g, {"action": "meet", "op": op2, "zone": "", "choice": "", "who": ""}, who)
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
	expect(g.where == "report" and g.s.week > 0, "END WEEK resolves the city week and shows the report")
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
	while g.s.ready_operatives().size() < 5:
		Campaign._add_cast_operative(g.s)
	var district: String = Campaign.targets(g.s, "op")[0]
	var mission_id: String = Campaign.next_op(g.s, district)
	var week0: int = g.s.week
	var ready: Array = g.s.ready_operatives()
	g.plan = {ready[1]: {"action": "op", "op": ready[1], "zone": district, "choice": "", "who": ""}}
	g._resolve(g.plan.values())
	await _frames(12)
	var t = current_scene
	expect(t.scene_file_path.ends_with("tactical.tscn") and t.battle != null and t.battle.mission_id == mission_id, "the op opens its own mission (%s)" % mission_id)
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
		Screens.pick_target(g, {"action": "meet", "op": sit_op, "zone": "", "choice": "", "who": ""})
		await _frames(3)
		expect(g.overlay != null and "corvina" in Campaign.meetable(g.s), "see someone offers a sit-down with an uneasy ally")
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
	print("CAMPAIGN UI PASS" if ok else "CAMPAIGN UI FAIL")
	quit(0 if ok else 1)
