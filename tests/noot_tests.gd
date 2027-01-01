extends RefCounted
## Rule tests for the whole game (No One Owns Tomorrow): the campaign over the Rail Yards rules, the city,
## key recruits, acts, events, the Republic and the endings. Run by tests/run_tests.gd (SUITES).

const RunState = preload("res://scripts/sim/run_state.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const Policies = preload("res://scripts/sim/policies.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")
const Bot = preload("res://scripts/sim/campaign_bot.gd")
const Data = preload("res://scripts/sim/data.gd")
const Battle = preload("res://scripts/tactics/battle.gd")
const FightHud = preload("res://scripts/tactics/fight_hud.gd")

var harness: Object


func bind(h: Object) -> void:
	harness = h


func check(cond: bool, msg: String) -> void:
	harness.check(cond, msg)


func act(action: String, op: int, zone := "", choice := "", who := "") -> Dictionary:
	return {"action": action, "op": op, "zone": zone, "choice": choice, "who": who}


## A run already in the city, Act 1, with a healthy cell and nothing pending.
func city(seed_value := 5, opts := {}) -> RunState:
	var o := {"tutorial": false}
	o.merge(opts, true)
	var s: RunState = Campaign.new_run(seed_value, o)
	s.ending = "window_closes"
	s.week = 7
	Campaign._yards_ended(s)
	s.event = {}
	s.flags["event_week"] = 999   # no event cards unless a test asks for one
	s.cash = 10
	s.supplies = 20
	s.parts = 4
	s.heat = 1
	while s.operatives.size() < 8:
		Campaign._add_cast_operative(s)
	return s


## Ends the week with these jobs and no event cards in the way.
func week(s: RunState, plan: Array, mission := {}) -> void:
	s.event = {}
	Campaign.resolve_week(s, plan, mission)
	s.event = {}


func won(mission_id: String, extra := {}) -> Dictionary:
	var r := {"mission": mission_id, "success": true, "aired": true, "kills": 0, "defections": 0, "subdued": 2,
		"dead": [], "hurt": [], "out": ["Mara"], "you_dead": false, "prisoners": 0, "fled": 0, "radio_used": false}
	r.merge(extra, true)
	return r


# ---------- content ----------

func test_content_tables_meet_the_scope_floors() -> void:
	var ds: Array = Data.districts()
	check(ds.size() == 12, "12 districts (%d)" % ds.size())
	var acts := {1: 0, 2: 0, 3: 0}
	for d in ds:
		acts[int(d.act)] += 1
		check(not (d.ops as Array).is_empty(), "%s has an operation" % d.id)
		for op in d.ops:
			check(Data.mission(str(op)).get("district", "") == d.id, "%s's op %s points back at it" % [d.id, op])
		for key in ["name", "blurb", "state_tv", "free_line", "cold_line"]:
			check(str(d.get(key, "")) != "", "%s has %s" % [d.id, key])
	check(acts[1] == 4 and acts[2] == 6 and acts[3] == 2, "Act 1 has 4 districts, Act 2 six, Act 3 two: %s" % acts)
	check(ds[0].id == "rail_yards", "the Rail Yards are district 1")
	var keys := 0
	var named := 0
	for c in Data.cast():
		named += 1
		check(str(c.get("line", "")).length() > 20, "%s has a story line" % c.id)
		check(c.cls in Data.table("cast").classes, "%s has a real class (%s)" % [c.id, c.cls])
		if c.get("kind", "") == "key":
			keys += 1
			for field in ["faction", "secret", "promise", "trust"]:
				check(c.has(field), "key recruit %s has %s" % [c.id, field])
			check(c.id == "teodor" or c.has("lie"), "key recruit %s has a lie to tell" % c.id)
			check(not Data.district(c.home).is_empty() and Data.district(c.home).get("key", "") == c.id, "%s is %s's person" % [c.id, c.home])
	check(keys >= 6, "at least 6 key recruits (%d)" % keys)
	check(named >= 12, "a named cast of at least 12 (%d)" % named)
	check((Data.table("cast").classes as Dictionary).size() >= 4, "at least four classes")
	var endings: Array = Data.rows("endings", "endings")
	check(endings.size() >= 8, "at least 8 endings (%d)" % endings.size())
	for e in endings:
		check(str(e.text).length() > 80 and str(e.title) != "", "ending %s has words" % e.id)
		check(ResourceLoader.exists(str(e.art)), "ending %s has its art (%s)" % [e.id, e.art])
	for m in Data.rows("ledger", "methods"):
		check(str(m.becomes).length() > 20 and int(m.corruption) > 0, "ledger method %s says what it becomes" % m.id)
	check(Data.rows("constitution", "articles").size() == 7, "seven articles")
	for art in Data.rows("constitution", "articles"):
		var plain: Array = (art.options as Array).filter(func(o): return not o.has("needs"))
		check(plain.size() >= 3, "article %s has three options" % art.id)
		check(plain.any(func(o): return o.get("give", false)) and plain.any(func(o): return o.get("hoard", false)),
			"article %s has a way to give power away and a way to keep it" % art.id)
	check(Data.rows("powers", "powers").size() >= 3, "three foreign powers")
	for e in Data.rows("events", "events"):
		check((e.options as Array).size() >= 2, "event %s is a choice" % e.id)
		for o in e.options:
			for fx in o.get("effects", {}):
				check(fx in EFFECTS, "event %s uses a known effect (%s)" % [e.id, fx])
			if o.get("effects", {}).has("ledger"):
				check(not Data.row("ledger", "methods", str(o.effects.ledger)).is_empty(), "event %s names a real ledger method" % e.id)


# ---------- the Rail Yards inside the campaign ----------

func test_campaign_yards_weeks_are_the_rail_yards_rules() -> void:
	for seed_value in [3, 11, 42]:
		var a: RunState = RunState.create(seed_value)
		Rules.start_week(a)
		var b: RunState = Campaign.new_run(seed_value, {"tutorial": false})
		check(b.phase == "yards" and b.districts.size() == 12, "a new run starts in the yards with the city behind it")
		for w in range(2):   # careful_plan runs the Signal Box from week 3; before that both paths are the same dice
			var plan: Array = Policies.careful_plan(a)
			Rules.resolve_week(a, plan)
			Campaign.resolve_week(b, plan)
		check(a.week == b.week and a.cash == b.cash and a.supplies == b.supplies and a.heat == b.heat
			and a.legitimacy == b.legitimacy and a.zones == b.zones and a.teodor == b.teodor and a.report == b.report,
			"two weeks through the campaign match the Rail Yards rules (seed %d)" % seed_value)


func test_campaign_first_district_unlocks_one_idea_at_a_time() -> void:
	var s: RunState = Campaign.new_run(9, {"tutorial": true})
	var w1: Array = Campaign.available_actions(s)
	check("aid" in w1 and "listen" in w1 and "see_teodor" in w1, "week 1 offers aid, listening and Teodor: %s" % [w1])
	check(not "expose" in w1 and not "diversion" in w1 and not "recruit" in w1, "week 1 holds the rest back")
	check(Campaign.validate(s, [act("expose", 0, "dorms")]) != "", "a held-back action isn't legal yet")
	Campaign.resolve_week(s, [act("aid", 1, "depot")])
	var w2: Array = Campaign.available_actions(s)
	check("expose" in w2 and "recruit" in w2 and "lay_low" in w2 and "signal_box" in w2, "week 2 adds exposing, recruiting, lying low and the op")
	check(not "diversion" in w2, "the Signal Fire waits for week 3")
	Campaign.resolve_week(s, [act("aid", 1, "depot")])
	check("diversion" in Campaign.available_actions(s), "from week 3 everything is open")
	var free: RunState = Campaign.new_run(9, {"tutorial": false})
	check("diversion" in Campaign.available_actions(free) and "expose" in Campaign.available_actions(free), "New Game Plus and tests skip the lessons")


func test_campaign_yards_outcomes_carry_into_the_city() -> void:
	for how in ["district_turns", "yards_silent", "occupiers", "window_closes"]:
		var s: RunState = Campaign.new_run(4, {"tutorial": false})
		s.zones.dorms.sentiment = 70
		s.zones.depot.sentiment = 50
		s.broadcast_aired = how != "window_closes"
		s.ending = how
		Campaign._yards_ended(s)
		check(s.phase == "city" and s.ending == "" and s.yards_outcome == how, "%s moves on to the city" % how)
		var d: Dictionary = s.districts.rail_yards
		check(d.status == {"occupiers": "occupied", "window_closes": "regime"}.get(how, "free"), "%s leaves the yards %s" % [how, d.status])
		check(int(d.support) == 60, "the yards keep the support you built (%d)" % int(d.support))
		check(Campaign.open_districts(s).size() == 4, "Act 1's four districts are open")
		check((how == "occupiers") == Campaign.has_ledger(s, "occupation"), "an occupied yard is in the Ledger")
	# Captured stays an ending unless a bolt hole takes the raid.
	var c: RunState = Campaign.new_run(4, {"tutorial": false, "difficulty": "brutal"})
	c.heat = 9
	Campaign.resolve_week(c, [])
	check(c.ending == "captured" and c.phase == "over", "no bolt hole on brutal: Heat 9 ends the run")
	var saved: RunState = Campaign.new_run(4, {"tutorial": false})
	saved.heat = 9
	Campaign.resolve_week(saved, [])
	check(saved.ending == "" and saved.bolt_holes == 0 and saved.heat == 5 and saved.phase == "yards" and saved.week == 2,
		"on standard the first raid hits the wrong flat (bolt holes %d, heat %d, week %d)" % [saved.bolt_holes, saved.heat, saved.week])


func test_campaign_yards_ledger() -> void:
	var s: RunState = Campaign.new_run(8, {"tutorial": false})
	s.teodor.state = "met"
	Campaign.resolve_week(s, [act("see_teodor", 0, "", "lie")])
	check(Campaign.has_ledger(s, "lie") and s.corruption == 2, "lying to Teodor goes in the Ledger and feeds Corruption")
	Campaign.resolve_week(s, [act("lay_low", 0)])
	Campaign.resolve_week(s, [act("lay_low", 0)])
	check(not Campaign.has_ledger(s, "secrecy"), "lying low twice is just lying low")
	Campaign.resolve_week(s, [act("lay_low", 0)])
	check(Campaign.has_ledger(s, "secrecy"), "a habit of it is secrecy")
	var n := s.ledger.size()
	Campaign.ledger_add(s, "lie", "again")
	check(s.ledger.size() == n, "a method is written down once")


# ---------- the city ----------

func test_city_actions_move_a_district() -> void:
	var s := city()
	var d: Dictionary = s.districts.saltmarket
	d.attention = 0
	var support0 := int(d.support)
	s.rng.seed = 2
	week(s, [act("aid", 1, "saltmarket"), act("listen", 2, "saltmarket")])
	check(int(d.support) == support0 + 10 and int(d.aid_runs) == 1, "an aid run moves support by 10 (%d -> %d)" % [support0, int(d.support)])
	check(Campaign.reading(s, "saltmarket").certainty in ["Confirmed", "Likely"], "listening tells you what the district thinks")
	check(Campaign.validate(s, [act("aid", 1, "kell")]) != "", "a district that isn't open can't be worked")
	check(Campaign.validate(s, [act("aid", 1, "saltmarket"), act("aid", 1, "saltmarket")]) != "", "one job per operative")
	var four := [act("aid", 1, "saltmarket"), act("aid", 2, "saltmarket"), act("scavenge", 3), act("lay_low", 4)]
	check(Campaign.validate(s, four) != "" and Campaign.max_actions(s) == 3, "three jobs a week in Act 1")
	s.supplies = 1
	check(Campaign.validate(s, [act("aid", 1, "saltmarket")]) == "Not enough supplies.", "aid costs supplies")


func test_city_operation_then_rally_frees_a_district() -> void:
	var s := city()
	var d: Dictionary = s.districts.saltmarket
	d.support = 70
	check("rally" in Campaign.available_actions(s), "a Ready district can be rallied")
	var s2 := city()
	s2.districts.saltmarket.support = 70
	week(s2, [act("rally", 1, "saltmarket")])
	check(s2.districts.saltmarket.status == "regime" and int(s2.districts.saltmarket.support) == 60,
		"a rally with no operation behind it is crushed")
	check(Campaign.next_op(s, "saltmarket") == "permit_office", "the district's operation is waiting")
	var p := act("op", 1, "saltmarket")
	var params: Dictionary = Campaign.mission_params(s, [p])
	check(params.mission == "permit_office" and params.squad.size() == 6 and params.squad[0].is_you, "the op takes everyone free, You first, six at most")
	check(params.squad.all(func(m): return str(m.get("cls", "")) != ""), "every squad member has a class")
	week(s, [p], won("permit_office"))
	check("permit_office" in d.ops_done and int(d.control) <= Campaign.RALLY_CONTROL and s.missions_won == 1, "a won op loosens the regime's grip")
	check(s.legitimacy >= 2, "a clean op earns Legitimacy")
	d.support = 70
	week(s, [act("rally", 1, "saltmarket")])
	check(d.status == "free" and Campaign.taken(s) == 1, "then the rally frees the district")
	check(not "saltmarket" in Campaign.targets(s, "aid"), "a free district needs no more work")


func test_city_seize_makes_you_an_occupier() -> void:
	var s := city()
	check("seize" in Campaign.available_actions(s), "four ready operatives can seize")
	var legit := s.legitimacy
	week(s, [act("seize", 1, "lantern_row")])
	var d: Dictionary = s.districts.lantern_row
	check(d.status == "occupied" and Campaign.has_ledger(s, "occupation") and Campaign.has_ledger(s, "killing"), "taken before it's Ready: you are an occupier, and it's written down")
	check(s.legitimacy < legit and s.corruption >= 4, "it costs Legitimacy and feeds Corruption")
	var before := int(d.support)
	Campaign._shift(s, "lantern_row", 30)
	check(int(d.support) == before, "an occupied district stays cold")
	check(Campaign.taken(s) == 1, "it still counts as taken")


func test_city_mission_losses_and_death() -> void:
	var s := city()
	var names: Array = [s.operatives[1].name, s.operatives[2].name]
	week(s, [act("op", 3, "saltmarket")], {"mission": "permit_office", "success": false, "kills": 2, "defections": 0,
		"dead": [names[0]], "hurt": [names[1]], "out": [], "prisoners": 1, "radio_used": true})
	check(s.operatives[1].dead and s.operatives[2].out_weeks >= 1, "the dead stay dead and the hurt sit out")
	check(Campaign.has_ledger(s, "killing") and Campaign.has_ledger(s, "fake_radio"), "kills and the fake call go in the Ledger")
	check(s.turned == 1 and s.prisoners == 1, "a guard who gave up is counted")
	check(s.districts.saltmarket.ops_done.is_empty(), "a failed op is still to do")
	var t := city()
	week(t, [act("op", 0, "saltmarket")], {"mission": "permit_office", "success": false, "kills": 0, "dead": ["You"], "hurt": [], "out": []})
	check(t.ending == "fallen" and t.phase == "over", "if You die in a fight the run ends as one of the names")
	var story := city(5, {"difficulty": "story"})
	week(story, [act("op", 0, "saltmarket")], {"mission": "permit_office", "success": false, "kills": 0, "dead": ["You"], "hurt": [], "out": []})
	check(story.ending == "" and story.operatives[0].out_weeks >= 1 and not story.operatives[0].dead, "on story you are carried out instead")


## Scope M3: "a test reaches all three paths for each key recruit".
func test_every_key_recruit_has_trust_leverage_and_lie_paths() -> void:
	for c in Data.cast():
		if c.get("kind", "") != "key" or c.id == "teodor":
			continue   # Teodor's three paths are tested with the Rail Yards (test_story_* in run_tests.gd)
		var id: String = c.id
		var home: String = c.home
		# --- trust: refused until the movement has earned it, then they join with high loyalty
		var s := city()
		_open_all(s)
		week(s, [act("meet", 0, "", "", id)])
		check(Campaign.rec(s, id).state == "met", "%s: first you meet" % id)
		week(s, [act("meet", 0, "", "honest", id)])
		check(Campaign.rec(s, id).state == "met", "%s: the honest ask is refused before it's earned" % id)
		_earn_trust(s, id)
		check(Campaign.trust_ok(s, id), "%s: trust can be earned (%s)" % [id, Campaign.trust_hint(id)])
		week(s, [act("meet", 0, "", "honest", id)])
		var r: Dictionary = Campaign.rec(s, id)
		check(r.state == "ally" and r.path == "trust" and r.loyalty == "high", "%s joins by trust" % id)
		check(not Campaign.has_ledger(s, "blackmail") and not Campaign.has_ledger(s, "lie"), "%s: trust leaves the Ledger alone" % id)
		check(s.operatives.any(func(o): return o.get("id", "") == id and o.get("cls", "") == c.cls), "%s is on the roster as a %s" % [id, c.cls])
		# --- leverage: needs their secret (listen twice in their district), joins now, can sell you out
		var l := city()
		_open_all(l)
		Campaign.rec(l, id).state = "met"
		week(l, [act("meet", 0, "", "blackmail", id)])
		check(Campaign.rec(l, id).state == "met", "%s: no secret, no leverage" % id)
		week(l, [act("listen", 1, home)])
		week(l, [act("listen", 1, home)])
		check(Campaign.knows(l, id), "%s: two weeks of listening in %s turns up their secret" % [id, home])
		week(l, [act("meet", 0, "", "blackmail", id)])
		r = Campaign.rec(l, id)
		check(r.state == "ally" and r.path == "leverage" and r.loyalty == "low" and Campaign.has_ledger(l, "blackmail"), "%s joins under leverage, and it's in the Ledger" % id)
		var sold := false
		for i in range(12):
			l.heat = 8
			l.bolt_holes = 3
			week(l, [])
			if Campaign.rec(l, id).state == "lost":
				sold = true
				break
		check(sold and Campaign.rec(l, id).betrayed, "%s: at Heat 7+ someone you blackmailed sells you out" % id)
		# --- the lie: joins now with high loyalty; it comes out LIE_WEEKS later unless you confess
		var f := city()
		_open_all(f)
		Campaign.rec(f, id).state = "met"
		week(f, [act("meet", 0, "", "lie", id)])
		r = Campaign.rec(f, id)
		check(r.state == "ally" and r.path == "lie" and r.lied and Campaign.has_ledger(f, "lie"), "%s joins on a lie, and it's in the Ledger" % id)
		check(id in Campaign.confessable(f), "%s: you can still tell them" % id)
		var c2: RunState = RunState.from_dict(f.to_dict())   # the same run, where you confess instead
		for i in range(Campaign.LIE_WEEKS):
			week(f, [])
		check(Campaign.rec(f, id).state == "lost", "%s: the lie comes out after %d weeks and they leave" % [id, Campaign.LIE_WEEKS])
		c2.legitimacy = 9
		week(c2, [act("confess", 0, "", "", id)])
		r = Campaign.rec(c2, id)
		check(r.state == "ally" and r.confessed and r.path == "trust", "%s: confess with standing and they stay" % id)
		for i in range(Campaign.LIE_WEEKS + 1):
			week(c2, [])
		check(Campaign.rec(c2, id).state == "ally", "%s: after a confession there is nothing left to come out" % id)


func _open_all(s: RunState) -> void:
	for id in s.districts:
		s.districts[id].open = true


## Does whatever this recruit's "trust" asks for (cast.json).
func _earn_trust(s: RunState, id: String) -> void:
	var c: Dictionary = Data.recruit(id)
	var t: Dictionary = c.trust
	var d: Dictionary = s.districts[c.home]
	if t.has("aid"):
		d.aid_runs = int(t.aid)
	if t.has("expose"):
		d.exposes = int(t.expose)
	if t.has("legit"):
		s.legitimacy = int(t.legit)
	if t.has("turned"):
		s.turned = int(t.turned)
	if t.has("free"):
		var n := 0
		for did in s.districts:
			if n < int(t.free) and did != c.home:
				s.districts[did].status = "free"
				n += 1


func test_acts_open_as_districts_fall() -> void:
	var s := city()
	check(s.act == 1 and Campaign.open_districts(s).size() == 4, "Act 1: four districts")
	for id in ["rail_yards", "saltmarket"]:
		s.districts[id].status = "free"
	week(s, [])
	check(s.act == 1, "two taken is still Act 1")
	s.districts.lantern_row.status = "occupied"
	week(s, [])
	check(s.act == 2 and Campaign.open_districts(s).size() == 10 and s.flags.get("act2_scene", false), "three taken opens Act 2 and six more districts")
	check(Campaign.max_actions(s) == 4, "four jobs a week from Act 2")
	for id in ["harbor_gate", "foundry_flats", "chapel_hill", "brightwater", "exchange"]:
		s.districts[id].status = "free"
	week(s, [])
	check(s.act == 3 and s.districts.kell.open and s.districts.continuity_square.open, "eight taken opens Act 3: Kell and the Square")
	# The Square: winning its operation is the takeover (free once the Square is Ready; the occupation side of that
	# rule is test_the_square_taken_before_it_is_ready_is_an_occupation).
	s.districts.continuity_square.support = Campaign.READY_AT
	week(s, [act("op", 1, "continuity_square")], won("the_square"))
	check(s.phase == "republic" and s.districts.continuity_square.status == "free" and not s.is_over(), "taking the Square opens the Republic")
	var coup := city()
	_open_all(coup)
	week(coup, [act("seize", 1, "continuity_square")])
	check(coup.phase == "republic" and Campaign.has_ledger(coup, "coup"), "seizing the Square is a coup, and the Ledger says so")


func test_the_window_closes_if_it_takes_too_long() -> void:
	var s := city()
	s.week = Campaign.MAX_WEEK
	week(s, [])
	check(s.ending == "window_closes" and s.phase == "over", "after week %d the regime has outlasted you" % Campaign.MAX_WEEK)


func test_events_seats_offers_and_strings() -> void:
	var s := city()
	s.act = 2
	Campaign.rec(s, "juno").state = "ally"
	for e in Data.rows("events", "events"):
		if e.id == "seat_juno":
			check(Campaign._event_ok(s, e), "an ally asks for their seat in Act 2")
			s.event = Campaign.event_card(e)
	check(Campaign.validate(s, []) != "", "a card on the table has to be answered before the week")
	Campaign.choose_event(s, "promise")
	check(s.promises.get("juno", "") == "made" and s.event.is_empty() and "seat_juno" in s.events_done, "the promise is on record")
	check(Campaign.validate(s, []) == "", "then the week can be planned")
	var cash := s.cash
	for e in Data.rows("events", "events"):
		if e.id == "offer_meridian_lease":
			s.event = Campaign.event_card(e)
	check(str(s.event.title).contains("Meridian") and str(s.event.text).length() > 60, "a foreign offer takes its words from powers.json")
	Campaign.choose_event(s, "accept")
	check(s.cash == cash + 10 and Campaign.strings(s) == 2 and Campaign.has_ledger(s, "strings"), "the deal pays now and the strings are counted")
	s.phase = "republic"
	var step: Dictionary = Campaign.republic_step(s)
	var councils: Dictionary = {}
	var concession := false
	for o in step.options:
		if o.id == "councils":
			councils = o
		if o.id == "concession":
			concession = true
	check(councils.has("locked") and concession, "the lease you signed takes the workers' option off the table and puts the concession on it")
	Campaign.renege(s, "meridian")
	step = Campaign.republic_step(s)
	check(Campaign.strings(s) == 0 and Campaign.has_ledger(s, "knife") and not step.options.any(func(o): return o.has("locked")),
		"breaking the deal frees the article, and that goes in the Ledger too")


# ---------- the Republic and the endings ----------

## A run standing at the first article with a chosen coalition.
func republic(setup := {}) -> RunState:
	var s := city()
	_open_all(s)
	for id in s.districts:
		s.districts[id].status = "free"
	s.legitimacy = 8
	s.heat = 2
	for k in setup:
		s.set(k, setup[k])
	Campaign._enter_republic(s)
	return s


func draft(s: RunState, kind: String) -> void:
	var guard := 0
	while s.phase == "republic" and guard < 30:
		guard += 1
		Campaign.republic_choose(s, Bot.article_choice(s, kind))


func test_republic_drafts_seven_articles_with_remnants_between() -> void:
	var s := republic()
	check(s.phase == "republic" and s.stability >= 70, "twelve free districts make a solid start (%d)" % s.stability)
	var seen_articles := 0
	var seen_remnants := 0
	var guard := 0
	while s.phase == "republic" and guard < 30:
		guard += 1
		var step: Dictionary = Campaign.republic_step(s)
		if step.kind == "article":
			seen_articles += 1
			var before := s.stability
			var give: Dictionary = step.options.filter(func(o): return o.get("give", false))[0]
			Campaign.republic_choose(s, str(give.id))
			check(s.stability <= before, "giving power away costs stability (%s)" % step.article.id)
		else:
			seen_remnants += 1
			Campaign.republic_choose(s, "refuse")
	check(seen_articles == 7 and seen_remnants == 4, "7 articles, 4 visits between them when nobody abroad holds your paper (%d, %d)" % [seen_articles, seen_remnants])
	check(s.is_over() and s.phase == "over" and s.articles.size() == 7, "then the run ends")
	check(Campaign.economy(s) == "cooperative", "the economy came out of the articles")


func test_promises_are_kept_or_broken_by_the_articles() -> void:
	var s := republic()
	s.promises = {"teodor": "made", "juno": "made"}
	Campaign.republic_choose(s, "ministry")
	check(s.promises.teodor == "broken" and Campaign.has_ledger(s, "broken_word"), "a ministry over the port breaks your word to the union")
	var k := republic()
	k.promises = {"teodor": "made"}
	Campaign.republic_choose(k, "councils")
	check(k.promises.teodor == "kept" and not Campaign.has_ledger(k, "broken_word"), "the councils keep it")


## Scope M5: "a scripted run reaches every ending in tests".
func test_every_ending_is_reachable() -> void:
	var got := {}
	# The clean endings.
	var a := republic()
	draft(a, "clean")
	got[a.ending] = true
	check(a.ending == "unowned", "clean hands, power given away while it holds: %s (corruption %d, stability %d)" % [a.ending, a.corruption, a.stability])
	var b := republic()
	Campaign.ledger_add(b, "killing")
	Campaign.ledger_add(b, "lie")
	draft(b, "middle")
	got[b.ending] = true
	check(b.ending == "open_republic", "a few things in the foundations, the middle road: %s" % b.ending)
	var c := republic({"legitimacy": 0})
	c.stability = 80
	draft(c, "giver")
	got[c.ending] = true
	check(c.ending == "federation", "everything handed to the districts and it just about holds: %s (stability %d)" % [c.ending, c.stability])
	var d := republic()
	d.stability = 36
	draft(d, "giver")
	got[d.ending] = true
	check(d.ending == "counter_coup", "everything given away with nothing underneath: %s (stability %d)" % [d.ending, d.stability])
	# The dark ones.
	var e := republic()
	draft(e, "hard")
	got[e.ending] = true
	check(e.ending == "new_continuity", "every power kept: %s (corruption %d)" % [e.ending, e.corruption])
	var f := republic()
	for id in ["blackmail", "lie", "fabricate", "secrecy", "knife", "strings", "first_shot"]:
		Campaign.ledger_add(f, id)
	draft(f, "middle")
	got[f.ending] = true
	check(f.ending == "long_emergency", "a dirty road to a middling constitution: %s (corruption %d)" % [f.ending, f.corruption])
	var g := city()
	_open_all(g)
	var n := 0
	for id in g.districts:
		g.districts[id].status = "occupied" if n < 5 else "free"
		n += 1
	Campaign._enter_republic(g)
	draft(g, "clean")
	got[g.ending] = true
	check(g.ending == "garrison", "five districts held by force: %s" % g.ending)
	var h := republic()
	h.powers.meridian.strings = 2
	h.powers.sorel.strings = 2
	draft(h, "client")
	got[h.ending] = true
	check(h.ending == "client_state", "four strings and you sign what they draft: %s" % h.ending)
	# The ones that end a run early.
	var i := city()
	i.week = Campaign.MAX_WEEK
	week(i, [])
	got[i.ending] = true
	var j := city(5, {"difficulty": "brutal"})
	j.heat = 9
	week(j, [])
	got[j.ending] = true
	check(j.ending == "captured", "Heat 9 with no bolt hole: %s" % j.ending)
	var k := city()
	week(k, [act("op", 0, "saltmarket")], {"mission": "permit_office", "success": false, "dead": ["You"], "hurt": [], "out": []})
	got[k.ending] = true
	for row in Data.rows("endings", "endings"):
		check(got.has(row.id), "ending %s was reached" % row.id)
	check(got.size() == Data.rows("endings", "endings").size(), "and nothing ended outside the table: %s" % [got.keys()])
	# One line per shortcut the Ledger recorded.
	check(Campaign.ledger_lines(f).size() == f.ledger.size() and f.ledger.size() >= 4, "the ending reads the Ledger back, a line a shortcut")


# ---------- saves and the automated playthrough ----------

func test_campaign_save_round_trip_and_determinism() -> void:
	var s: RunState = Campaign.new_run(21, {"tutorial": true, "difficulty": "standard", "hero": {"name": "Ana", "loss": "job"}})
	Bot.play_on(s, "hard", func(st): return st.phase == "city" and st.week >= 12)
	check(s.phase == "city", "a run in the city (week %d)" % s.week)
	var t: RunState = RunState.from_json(s.to_json())
	check(RunState.from_json("not json {") == null and RunState.from_json("{\"week\": 2}") == null, "a broken or old save is no save")
	check(t.to_dict() == s.to_dict(), "a city run survives the JSON save")
	check(t.hero.name == "Ana" and t.difficulty == "standard" and t.districts.size() == 12, "hero, difficulty and districts come back")
	for i in range(6):
		if s.is_over():
			break
		Bot.step(s, "hard")
		Bot.step(t, "hard")
	check(t.to_dict() == s.to_dict(), "and plays on exactly as the original does")
	# An old Rail Yards-only dict (no whole-game fields) still makes a state, with defaults.
	var old := {"run_seed": 3, "week": 2, "cash": 4, "supplies": 4, "parts": 0, "legitimacy": 0, "heat": 1, "heat_gained": 0,
		"strike_weeks": 0, "diversion_zone": "", "broadcast_aired": false, "kills": 0, "ending": "", "operatives": [],
		"zones": {}, "teodor": {}, "rng_state": 1}
	var o: RunState = RunState.from_dict(old)
	check(o.phase == "yards" and o.act == 1 and o.ledger.is_empty(), "missing fields fall back to defaults")


## Scope: "an automated playthrough runs from the opening to the credits". tools/playthrough.gd runs 20 seeds;
## this keeps one seed of each style in the test run.
func test_bot_plays_from_the_first_week_to_an_ending() -> void:
	var reached_republic := 0
	for i in range(Bot.STYLES.size()):
		var s: RunState = Bot.play(1000 + i * 37, Bot.STYLES[i], {"tutorial": true})
		check(s.is_over() and not Data.row("endings", "endings", s.ending).is_empty(),
			"%s bot, seed %d: ends in a real ending (%s, week %d)" % [Bot.STYLES[i], s.run_seed, s.ending, s.week])
		check(s.weeks_played >= 4 and s.missions_played >= 1, "it played weeks and fights (%d, %d)" % [s.weeks_played, s.missions_played])
		if not s.articles.is_empty():
			reached_republic += 1
			check(s.articles.size() == 7, "a run that reached the Republic drafted all seven articles")
	check(reached_republic >= 2, "at least half of them drafted a constitution (%d of 4)" % reached_republic)


# ---------- M2: fights at full depth ----------

const MissionBot = preload("res://scripts/tactics/mission_bot.gd")


## An empty yard on the deep rules. `tiles`: {Vector2i: Battle.HALF / FULL / HIGH ...}.
func deep_yard(tiles := {}) -> RefCounted:
	var b = Battle.new()
	b.setup_empty(7)
	b.mission = true
	b.deep = true
	for p in tiles:
		b.set_tile(p, tiles[p])
	return b


func ours(b, name: String, at: Vector2i, cls := "") -> RefCounted:
	var u = b.add_unit(name, Battle.US, at)
	b._enlist(u, cls)
	return u


func guard(b, name: String, at: Vector2i, kind := "", facing := Vector2i.DOWN) -> RefCounted:
	var g = b.add_unit(name, Battle.REGIME, at)
	b._post(g, kind)
	g.facing = facing
	return g


func test_facing_a_patrol_does_not_see_behind_him() -> void:
	var b = deep_yard()
	var g = guard(b, "G", Vector2i(6, 6), "", Vector2i.UP)   # looking north
	var front = ours(b, "A", Vector2i(6, 2))
	var back = ours(b, "B", Vector2i(6, 10))
	var touching = ours(b, "C", Vector2i(6, 7))
	check(b.can_spot(g.pos, front, g), "he sees what's in front of him")
	check(not b.can_spot(g.pos, back, g), "he doesn't see four tiles behind his back")
	check(b.can_spot(g.pos, touching, g), "right behind him, he hears you")
	check(b.can_spot(g.pos, back), "without a watcher the old all-round check stands (the bot's planning uses it)")
	g.state = Battle.ALERT
	check(b.can_spot(g.pos, back, g), "an alerted guard is looking everywhere")
	g.state = Battle.PATROL
	b.move(g, Vector2i(6, 8))
	check(g.facing == Vector2i.DOWN and b.can_spot(g.pos, back, g), "walking south turns him south, and now he sees you")
	# Facing follows what a unit does.
	var a2 = ours(b, "D", Vector2i(1, 12))
	b.move(a2, Vector2i(3, 12))
	check(a2.facing == Vector2i.RIGHT, "a move east faces east")
	check(Battle.dir_to(Vector2i(2, 2), Vector2i(3, 9)) == Vector2i.DOWN and Battle.dir_to(Vector2i(2, 2), Vector2i(2, 2)) == Vector2i.ZERO, "the longer axis wins")


## Codex and Vig, Dec 22: the torch shows a cone in front of a guard, but he also notices whoever is right behind him. The
## crosses while you sneak have to be the rule itself: beside, behind, scouts and smoke.
func test_the_sneaking_crosses_are_what_he_would_notice() -> void:
	var b = deep_yard()
	var g = guard(b, "G", Vector2i(6, 6), "", Vector2i.UP)
	var u = ours(b, "A", Vector2i(1, 15))
	var says := func(who, p: Vector2i) -> bool: return not b.sneak_spotters(who, p).is_empty()
	check(says.call(u, Vector2i(6, 4)) and not says.call(u, Vector2i(6, 3)), "in front: two tiles, not three")
	check(says.call(u, Vector2i(6, 7)) and not says.call(u, Vector2i(6, 8)), "behind his back: one tile, not two")
	check(says.call(u, Vector2i(8, 6)), "beside him, outside his torch: two tiles")
	check(u.pos == Vector2i(1, 15) and not u.hidden, "asking moves nobody")
	var sc = ours(b, "S", Vector2i(2, 15))
	sc.cls = "scout"
	check(not says.call(sc, Vector2i(6, 4)) and says.call(sc, Vector2i(6, 5)), "a scout gets one tile closer")
	b.smokes.append([Vector2i(6, 4), 2])
	check(not says.call(u, Vector2i(6, 4)), "smoke covers it")
	b.smokes.clear()
	g.state = Battle.ALERT
	check(not says.call(u, Vector2i(6, 4)), "a guard who has seen you isn't one to sneak past")


func test_facing_a_shot_in_the_back_is_easier() -> void:
	var b = deep_yard()
	var g = guard(b, "G", Vector2i(6, 6), "", Vector2i.UP)
	var behind = ours(b, "A", Vector2i(6, 9))
	var ahead = ours(b, "B", Vector2i(6, 3))
	check(b.chance(ahead, g) == Battle.BASE_HIT, "from the front: the plain %d" % Battle.BASE_HIT)
	check(b.chance(behind, g) == Battle.BASE_HIT + Battle.REAR_BONUS, "from behind: +%d" % Battle.REAR_BONUS)
	var parts: Array = b.shot_preview(behind, g).parts
	check(parts.size() == 1 and parts[0][0] == "from behind" and parts[0][1] == Battle.REAR_BONUS, "and the preview says why: %s" % [parts])
	check(b.shot_preview(ahead, g).parts.is_empty(), "a plain shot has nothing to explain")
	b.shoot(ahead, g)
	check(ahead.facing == Vector2i.DOWN, "you face what you shoot at")
	# The same yard without the deep rules is the old M4 game.
	var old = Battle.new()
	old.setup_empty(7)
	var og = old.add_unit("G", Battle.REGIME, Vector2i(6, 6))
	var oa = old.add_unit("A", Battle.US, Vector2i(6, 9))
	check(old.chance(oa, og) == Battle.BASE_HIT and og.facing == Vector2i.ZERO, "the old skirmish has no facing")


func test_height_costs_a_climb_and_pays_in_shots_and_sight() -> void:
	var b = deep_yard({Vector2i(6, 6): Battle.HIGH, Vector2i(6, 5): Battle.HIGH})
	var u = ours(b, "A", Vector2i(6, 8))
	var r: Dictionary = b.reachable(u, 1)
	check(int(r.get(Vector2i(6, 7), 0)) == 1, "the foot of the gantry is one step away")
	check(int(r.get(Vector2i(6, 6), 0)) == 1 + Battle.CLIMB_COST, "climbing onto it costs %d steps" % Battle.CLIMB_COST)
	check(int(r.get(Vector2i(6, 5), 99)) == 4, "walking along it costs one a tile")
	var flat = deep_yard()
	check(int(flat.reachable(ours(flat, "A", Vector2i(6, 8)), 1).get(Vector2i(6, 6), 0)) == 2, "the same tile on the flat is two steps")
	var up = ours(b, "Up", Vector2i(6, 6))
	up.facing = Vector2i.ZERO
	var low = guard(b, "G", Vector2i(6, 2), "", Vector2i.ZERO)
	check(b.chance(up, low) == Battle.BASE_HIT + 10, "shooting down: +10")
	check(b.chance(low, up) == Battle.BASE_HIT - Battle.UPHILL_PENALTY, "shooting up: -%d" % Battle.UPHILL_PENALTY)
	check(b.shot_preview(low, up).parts == [["uphill", -Battle.UPHILL_PENALTY]], "and the preview says so")
	# Sight: a guard on high ground spots further.
	b.sight = 5
	flat.sight = 5
	var far = ours(b, "Far", Vector2i(6, 5 + b.sight + Battle.HIGH_SIGHT))
	var high_g = guard(b, "HG", Vector2i(6, 5), "", Vector2i.DOWN)
	b.units.erase(up)
	check(Battle.in_bounds(far.pos) and b.can_spot(high_g.pos, far, high_g), "from the gantry he sees %d tiles" % (b.sight + Battle.HIGH_SIGHT))
	var flat_g = guard(flat, "FG", Vector2i(6, 1), "", Vector2i.DOWN)
	var flat_far = ours(flat, "Far", Vector2i(6, 1 + flat.sight + Battle.HIGH_SIGHT))
	check(not flat.can_spot(flat_g.pos, flat_far, flat_g), "from the ground he doesn't")


func test_classes_each_do_one_thing_the_others_cannot() -> void:
	# Talker: anyone but You needs the class to talk a guard over; a talker is better at it, from further.
	var b = deep_yard()
	b.legitimacy = 1
	var you = ours(b, "You", Vector2i(6, 10), "medic")
	you.is_you = true
	var talker = ours(b, "T", Vector2i(5, 10), "talker")
	var scout = ours(b, "S", Vector2i(7, 10), "scout")
	var w = guard(b, "W", Vector2i(6, 7))
	w.wavering = true
	check(b.can_persuade(you, w) and b.can_persuade(talker, w) and not b.can_persuade(scout, w), "You and talkers can talk a guard over")
	check(b.persuade_chance(talker) == b.persuade_chance(you) + Battle.TALKER_BONUS, "a talker is %d better at it" % Battle.TALKER_BONUS)
	w.pos = Vector2i(5, 10 - Battle.PERSUADE_RANGE - 1)
	check(b.can_persuade(talker, w) and not b.can_persuade(you, w), "and reaches a tile further")
	# Medic: stabilizes from two tiles, and gets one person back up.
	var m = deep_yard()
	var medic = ours(m, "M", Vector2i(6, 10), "medic")
	var other = ours(m, "O", Vector2i(2, 10), "shooter")
	var hurt = ours(m, "H", Vector2i(6, 8))
	hurt.hp = 0
	hurt.bleed = 2
	check(m.stabilize_target(medic) == hurt and m.stabilize_target(other) == null, "a medic reaches %d tiles" % Battle.MEDIC_REACH)
	m.stabilize(medic)
	check(hurt.stabilized and m.revive_target(medic) == null, "getting someone up needs you next to them")
	medic.pos = Vector2i(6, 9)
	check(m.revive(medic) and hurt.alive() and hurt.hp == 1 and medic.revives == 0, "a medic gets one person back on their feet")
	hurt.hp = 0
	hurt.stabilized = true
	medic.ap = 2
	check(not m.revive(medic), "once a mission")
	other.pos = Vector2i(6, 7)
	check(m.revive_target(other) == null, "nobody else can")
	# Scout: sneaks further, and has to be closer to be spotted.
	var s = deep_yard()
	var sc = ours(s, "S", Vector2i(6, 13), "scout")
	var plain = ours(s, "P", Vector2i(2, 13))
	check(s.sneak_reach(sc).has(Vector2i(6, 13 - Battle.SCOUT_SNEAK)) and not s.sneak_reach(plain).has(Vector2i(2, 13 - Battle.SCOUT_SNEAK)), "a scout sneaks %d tiles" % Battle.SCOUT_SNEAK)
	check(s.sneak(sc, Vector2i(6, 13 - Battle.SCOUT_SNEAK)) and sc.hidden, "and does")
	var pg = guard(s, "G", Vector2i(6, 13 - Battle.SCOUT_SNEAK - 2), "", Vector2i.DOWN)
	check(not s.can_spot(pg.pos, sc, pg), "two tiles from a sneaking scout he still sees nothing")
	plain.pos = Vector2i(5, 13 - Battle.SCOUT_SNEAK)
	plain.hidden = true
	check(s.can_spot(pg.pos, plain, pg), "anyone else sneaking there is seen")
	# Shooter and steward.
	var f = deep_yard()
	var shooter = ours(f, "Sh", Vector2i(6, 10), "shooter")
	var steward = ours(f, "St", Vector2i(8, 10), "steward")
	var t = guard(f, "G", Vector2i(6, 6), "", Vector2i.DOWN)
	check(f.chance(shooter, t) == Battle.BASE_HIT + Battle.SHOOTER_BONUS, "a shooter hits %d more often" % Battle.SHOOTER_BONUS)
	check(steward.hp == Battle.STEWARD_HP and f.max_hp(steward) == Battle.STEWARD_HP and shooter.hp == Battle.MAX_HP, "a steward takes one more hit")


func test_regime_kinds_and_what_answers_them() -> void:
	var b = deep_yard()
	var shield = guard(b, "Shield 1", Vector2i(6, 6), "shield", Vector2i.DOWN)
	shield.state = Battle.ALERT
	var front = ours(b, "F", Vector2i(6, 7), "shooter")
	var side = ours(b, "Si", Vector2i(7, 6), "scout")
	var back = ours(b, "B", Vector2i(6, 5), "scout")
	var steward = ours(b, "St", Vector2i(5, 7), "steward")
	check(b.chance(front, shield) == Battle.BASE_HIT + Battle.SHOOTER_BONUS - Battle.SHIELD_FRONT, "a shot into a riot shield loses %d" % Battle.SHIELD_FRONT)
	check(b.chance(back, shield) == Battle.BASE_HIT + Battle.REAR_BONUS, "from behind it is just a man with his back to you")
	check(not b.can_subdue(front, shield) and not b.can_subdue(side, shield), "nobody takes a shield by hand from the front or the side")
	check(b.can_subdue(back, shield) and b.can_subdue(steward, shield), "except from behind, or a steward")
	check(b.subdue_cost(back, shield) == 1, "a takedown is one action in a stealth mission")
	b.nonviolent = true
	check(b.subdue_cost(back, shield) == Battle.AP_PER_TURN, "against a braced police line it takes the whole turn")
	b.nonviolent = false
	shield.stun = 1
	check(b.can_subdue(front, shield) and b.subdue_cost(front, shield) == 1, "a stunned shield is anybody's")
	# Marksman: hits harder, sees further.
	var m = deep_yard()
	var mk = guard(m, "Marksman 1", Vector2i(6, 2), "marksman", Vector2i.DOWN)
	var tgt = ours(m, "T", Vector2i(6, 2 + m.sight + 2))
	tgt.facing = Vector2i.ZERO
	check(m.chance(mk, tgt) == Battle.BASE_HIT + Battle.MARKSMAN_BONUS, "a marksman hits %d more often" % Battle.MARKSMAN_BONUS)
	check(m.can_spot(mk.pos, tgt, mk), "and sees %d tiles further" % Battle.HIGH_SIGHT)
	# Officer: never breaks, and keeps the men near him steady when a partner goes down.
	var o = deep_yard()
	var officer = guard(o, "Officer 1", Vector2i(6, 4), "officer")
	var near = guard(o, "G1", Vector2i(7, 5))
	var down = guard(o, "G2", Vector2i(8, 5))
	var far = guard(o, "G3", Vector2i(12, 5))
	var puller = ours(o, "P", Vector2i(8, 6), "steward")
	down.state = Battle.PATROL
	o.subdue(puller, down)
	check(near.nerve == Battle.NERVE and far.nerve == Battle.NERVE - 1, "the man by the officer keeps his nerve; the one alone loses some (%d, %d)" % [near.nerve, far.nerve])
	o._shake(officer, 5)
	check(officer.nerve == Battle.NERVE and not officer.wavering, "an officer doesn't break and doesn't waver")
	# Rookie: half the nerve, always open to a word.
	var rk = guard(o, "Rookie 1", Vector2i(2, 2), "rookie")
	check(rk.nerve == Battle.ROOKIE_NERVE and rk.wavering, "a rookie is one bad minute from quitting")


func test_a_guard_who_comes_over_takes_his_helmet_off() -> void:
	var b = deep_yard()
	b.legitimacy = 9   # 95%: the dice won't refuse on this seed
	var you = ours(b, "You", Vector2i(6, 8), "talker")
	you.is_you = true
	var g = guard(b, "Shield 2", Vector2i(6, 6), "shield")
	g.wavering = true
	check(b.persuade(you, g), "he comes over")
	check(g.side == Battle.US and g.defected and g.kind == "" and g.facing == Vector2i.ZERO, "no shield, no visor: one of yours")
	check(b.log[b.log.size() - 1].contains("takes his helmet off"), "the log says the helmet came off: %s" % b.log[b.log.size() - 1])


func strike(squad_cls := ["steward", "medic", "scout", "talker"]) -> RefCounted:
	var squad := []
	for i in range(squad_cls.size()):
		squad.append({"name": ["You", "Mara", "Kesh", "Juno", "Dov", "Ilse"][i], "op": i, "is_you": i == 0, "cls": squad_cls[i]})
	return Battle.create_mission({"mission": "customs_shed", "seed": 3, "guards": 1, "wave_n": 0, "extra_pct": 0, "squad": squad})


func test_strike_a_manned_line_holds_and_a_thin_one_does_not() -> void:
	var b = strike()
	check(b.kind == "hold" and b.nonviolent and b.pickets.size() == 6 and b.hold_need == 3, "the strike is a picket line of six places, three to hold")
	for g in b.alive_units(Battle.REGIME):
		g.hp = 0   # nobody to push: this test is about the line
	var us: Array = b.alive_units(Battle.US)
	us[0].pos = b.pickets[0]
	us[1].pos = b.pickets[1]
	b.end_turn()
	check(b.upload == 0 and b.log.any(func(l): return l.contains("too thin")), "two on the line is too thin, and the log says so")
	us[2].pos = b.pickets[2]
	for i in range(b.upload_turns - 1):
		b.end_turn()
	check(b.upload == b.upload_turns - 1 and not b.objective_done(), "three on the line hold it a turn at a time (%d/%d)" % [b.upload, b.upload_turns])
	b.end_turn()
	check(b.objective_done() and b.mission_result().success and not b.mission_result().first_shot, "hold it long enough and the strike is won, clean")


func test_strike_batons_arrest_and_the_first_shot_changes_everything() -> void:
	var b = strike()
	var cop = b.alive_units(Battle.REGIME)[0]
	var you = b.alive_units(Battle.US)[0]
	var mara = b.alive_units(Battle.US)[1]
	you.pos = b.pickets[2]
	mara.pos = Vector2i(0, 13)
	cop.pos = you.pos + Vector2i(0, -1)
	check(b.baton_chance(cop, you) == Battle.BATON_HIT, "alone on the line: %d%% to be hit" % Battle.BATON_HIT)
	mara.pos = b.pickets[3]
	check(b.baton_chance(cop, you) == Battle.BATON_HIT - Battle.LINKED_ARMS, "arms linked: %d%% less" % Battle.LINKED_ARMS)
	check(b.shot_preview(you, cop).first_shot and b.shot_preview(you, cop).noise == 0, "the preview warns that a shot here is the first shot")
	# The regime's turn at a strike is batons: nobody is shot.
	var n_log: int = b.log.size()
	b.end_turn()
	var regime_lines: Array = b.log.slice(n_log)
	check(regime_lines.any(func(l): return l.contains("clubs") or l.contains("swings")), "police swing batons: %s" % [regime_lines])
	check(not regime_lines.any(func(l): return l.contains("fires") or l.contains("hits ")), "and nobody fires")
	# Beaten down is arrested, not dead.
	mara.hp = 1
	mara.pos = Vector2i(2, 2)
	cop.pos = Vector2i(2, 3)
	cop.ap = 2
	b.baton_hit = 95
	var tries := 0
	while mara.alive() and tries < 20:
		cop.ap = 2
		b.baton(cop, mara)
		tries += 1
	check(mara.cuffed and mara.stabilized and not mara.dead, "a baton takes you down alive")
	var r: Dictionary = b.mission_result()
	check("Mara" in r.hurt and not "Mara" in r.dead, "dragged off counts as hurt (weeks lost), never dead: %s" % r)
	# One shot from your side and it stops being a strike.
	cop.pos = Vector2i(8, 3)
	you.ap = 2
	check(not b.shots_fired, "no shot yet")
	b.shoot(you, cop)
	check(b.shots_fired and b.mission_result().first_shot, "the first shot is on the record")
	var n2: int = b.log.size()
	you.hp = 2
	for g in b.alive_units(Battle.REGIME):
		g.state = Battle.ALERT
		g.nerve = Battle.NERVE
	b.end_turn()
	b.end_turn()
	check(b.log.slice(n2).any(func(l): return l.contains("fires") or l.contains(" hits ") or l.contains(" misses ")), "after it, the police shoot back")


func march() -> RefCounted:
	var squad := []
	for i in range(4):
		squad.append({"name": ["You", "Mara", "Kesh", "Juno"][i], "op": i, "is_you": i == 0, "cls": ["talker", "medic", "scout", "steward"][i]})
	return Battle.create_mission({"mission": "lantern_march", "seed": 3, "guards": 1, "wave_n": 0, "extra_pct": 0, "squad": squad})


func test_march_walks_while_the_road_is_clear_and_someone_leads_it() -> void:
	var b = march()
	check(b.kind == "escort" and b.crowd_route.size() >= 4 and b.crowd_pos() == b.crowd_route[0], "the march starts at the south end of its road")
	check(not b.standable(b.crowd_pos()), "nobody can stand where the march is")
	var cop = b.alive_units(Battle.REGIME)[0]
	cop.pos = Vector2i(13, 0)
	var steps: int = b.crowd_route.size() - 1
	check(b.crowd_blocked() == "", "clear road, marshals close: it can move")
	b.end_turn()
	check(b.crowd_i == 1, "it walks one stretch at the end of your turn")
	# A policeman in the road stops it.
	cop.pos = b.crowd_route[2] + Vector2i(1, 0)
	check(b.crowd_blocked().contains(cop.name), "a policeman by the next stretch stops it: %s" % b.crowd_blocked())
	b.end_turn()
	check(b.crowd_i == 1, "and it waits")
	cop.pos = Vector2i(13, 0)
	# So does having nobody close enough to lead it.
	for u in b.alive_units(Battle.US):
		u.pos = Vector2i(u.pos.x, 13)
	b.crowd_i = 3
	check(b.crowd_blocked().contains("close enough"), "with every marshal far behind it stops too: %s" % b.crowd_blocked())
	b.crowd_i = 1
	var i := 0
	for u in b.alive_units(Battle.US):
		u.pos = Vector2i(4 + i, 9)
		i += 1
	var guard_n := 0
	while not b.objective_done() and guard_n < 12:
		guard_n += 1
		var head: Vector2i = b.crowd_route[mini(b.crowd_i + 1, steps)]
		var k := 0
		for u in b.alive_units(Battle.US):
			u.pos = head + [Vector2i(-2, 1), Vector2i(2, 1), Vector2i(-2, 0), Vector2i(2, 0)][k]
			k += 1
		b.end_turn()
	check(b.objective_done() and b.crowd_i == steps and b.mission_result().success, "walked to the end, the march has arrived")


func test_march_breaks_when_police_push_in_unopposed() -> void:
	var b = march()
	var cop = b.alive_units(Battle.REGIME)[0]
	var you = b.alive_units(Battle.US)[0]
	var x := 0
	for u in b.alive_units(Battle.US):
		u.pos = Vector2i(x, 13)   # the far corner: nobody is near the march
		x += 1
	cop.stun = 9   # he stands where the test puts him
	cop.pos = b.crowd_pos() + Vector2i(1, 0)
	check(b.crowd_pushers().is_empty(), "a stunned policeman pushes nobody")
	cop.stun = 0
	cop.busy = 9
	you.pos = cop.pos + Vector2i(1, 0)
	check(b.crowd_pushers().is_empty(), "with one of yours beside him he has you to deal with, not the crowd")
	you.pos = Vector2i(12, 13)
	check(b.crowd_pushers() == [cop], "alone at the edge of the march, he pushes in")
	var morale: int = b.crowd_morale
	for n in range(morale):
		cop.pos = b.crowd_pos() + Vector2i(1, 0)
		cop.busy = 9
		b._crowd_pressure()
	check(b.crowd_broken and not b.objective_done() and not b.mission_result().success, "after %d unanswered pushes the march breaks" % morale)
	check(b.alive_units(Battle.US).is_empty() and b.is_over(), "the street is closed at both ends: the fight is over")
	var r: Dictionary = b.mission_result()
	check(r.dead.is_empty() and r.hurt.size() == 4 and r.out.is_empty(), "everyone still on it is booked, alive: %s" % r)
	check(b.crowd_pos() == Vector2i(-1, -1), "there is no march left to walk with")


## Every kind of mission can be played to a win and to a loss by the squad bot (the table says how often).
func test_squad_bot_plays_every_kind_of_mission() -> void:
	var by_kind := {}
	for def in Data.rows("missions", "missions"):
		var kind := str(def.get("kind", "upload"))
		if by_kind.has(kind):
			continue
		by_kind[kind] = true
		var won := 0
		var out := 0
		var runs := 16
		for i in range(runs):
			var squad := []
			for k in range(int(def.ref_squad)):
				squad.append({"name": ["You", "Mara", "Kesh", "Teodor", "Ilse", "Dov"][k], "op": k, "is_you": k == 0,
					"cls": ["talker", "medic", "scout", "steward", "shooter", "steward"][k]})
			var r: Dictionary = MissionBot.play({"mission": def.id, "seed": 50 + i, "legitimacy": 2, "squad": squad}, false).mission_result()
			check(r.kind == kind and r.has("success") and r.has("first_shot"), "%s reports its kind and result" % def.id)
			if r.success:
				won += 1
			if not r.out.is_empty():
				out += 1
		check(won > 0, "%s (%s): the bot can win it (%d of %d)" % [def.id, kind, won, runs])
		check(out > 0, "%s (%s): the bot can get someone out (%d of %d)" % [def.id, kind, out, runs])
	check(by_kind.has("upload") and by_kind.has("hold") and by_kind.has("escort"), "a broadcast, a strike and a march all exist: %s" % [by_kind.keys()])


# ---------- M3: Act 1 ----------

const Story = preload("res://scripts/dialogue/story.gd")
const Dialogue = preload("res://scripts/dialogue/dialogue.gd")
const Text = preload("res://scripts/ui/text.gd")


## Plays one scene to its end, taking the menu option whose text starts with `pick` ("" = the first).
## Returns [lines spoken, vars set, the text].
func play_scene(node: String, ctx: Dictionary, pick := "") -> Array:
	var r := Dialogue.Runner.new(Story.load_nodes(), ctx)
	r.start(node)
	var lines := 0
	var said := ""
	var guard := 0
	while guard < 200:
		guard += 1
		var ev: Dictionary = r.next()
		if ev.type == "end":
			break
		if ev.type == "line":
			lines += 1
			said += str(ev.text) + "\n"
		elif ev.type == "choices":
			var chosen: int = ev.options[0].index
			for o in ev.options:
				if pick != "" and str(o.text).begins_with(pick):
					chosen = o.index
			r.choose(chosen)
	return [lines, r.vars, said]


func test_act1_recruits_have_scenes_for_all_three_paths() -> void:
	var picks := {"honest": "Tell", "lie": "Promise", "blackmail": ""}
	var first_words := {
		"brisa": {"honest": "Tell her what", "blackmail": "Say the name", "lie": "Tell her the movement"},
		"juno": {"honest": "Tell her what", "blackmail": "Ask how", "lie": "Promise her"},
		"reyk": {"honest": "Tell him what", "blackmail": "Tell him you've watched", "lie": "Promise him"},
	}
	for id in ["brisa", "juno", "reyk"]:
		for beat in ["meet", "talk", "joined_trust", "joined_leverage", "joined_lie", "found_out", "betrayal", "confess_stayed", "confess_left"]:
			check(Story.has_node("%s_%s" % [id, beat]), "%s has a %s scene" % [id, beat])
		var s := city()
		check(play_scene(id + "_meet", Story.context_for(s, id))[0] >= 5, "%s: the first meeting is a real scene" % id)
		# The three ways in, each chosen from the same menu.
		for path in ["honest", "blackmail", "lie"]:
			var t := city()
			Campaign.rec(t, id).state = "met"
			if path == "blackmail":
				Campaign.rec(t, id)["knows"] = true
			if path == "honest":
				_earn_trust(t, id)
			var out := play_scene(id + "_talk", Story.context_for(t, id), first_words[id][path])
			check(str(out[1].get("choice", "")) == path, "%s: the %s line sets choice (%s)" % [id, path, out[1]])
		# Without their secret the leverage line isn't on the menu.
		var blind := city()
		Campaign.rec(blind, id).state = "met"
		var no_secret := play_scene(id + "_talk", Story.context_for(blind, id), first_words[id]["blackmail"])
		check(str(no_secret[1].get("choice", "")) != "blackmail", "%s: no secret, no leverage line" % id)
		# The honest ask answers differently once it has been earned.
		var early := city()
		Campaign.rec(early, id).state = "met"
		var late := city()
		Campaign.rec(late, id).state = "met"
		_earn_trust(late, id)
		check(play_scene(id + "_talk", Story.context_for(early, id), first_words[id]["honest"])[2]
			!= play_scene(id + "_talk", Story.context_for(late, id), first_words[id]["honest"])[2], "%s: the honest ask reads differently before and after it's earned" % id)
	# The week plays them in order: scene before, rules, scene after.
	var w := city()
	Campaign.rec(w, "brisa").state = "met"
	var plan := [act("meet", 0, "", "", "brisa")]
	var pre: Array = Story.city_pre_scenes(w, plan)
	check(pre.size() == 1 and pre[0].node == "brisa_talk" and pre[0].entry == 0, "a visit plays the recruit's talk scene first: %s" % [pre])
	plan[0].choice = str(play_scene(pre[0].node, Story.context_for(w, "brisa"), "Tell her the movement")[1].get("choice", ""))
	var before: Dictionary = Story.recruits_before(w)
	week(w, plan)
	check(Story.city_post_beats(before, w, plan) == ["brisa_joined_lie"], "then the scene for how they joined")
	before = Story.recruits_before(w)
	for i in range(Campaign.LIE_WEEKS):
		before = Story.recruits_before(w)
		week(w, [])
	check(Story.city_post_beats(before, w, []) == ["brisa_found_out"], "and, a month on, the scene where the lie comes out")
	var m := city()
	check(Story.city_pre_scenes(m, [act("meet", 0, "", "", "juno")])[0].node == "juno_meet", "someone you haven't met gets their meeting scene")
	# Losses open a line of their own.
	var taken := city(5, {"hero": {"loss": "taken"}})
	var plain := city()
	check(play_scene("reyk_meet", Story.context_for(taken, "reyk"))[0] > play_scene("reyk_meet", Story.context_for(plain, "reyk"))[0],
		"your loss changes what Reyk says to you")


func test_lessons_teach_one_idea_a_week() -> void:
	var s: RunState = Campaign.new_run(12, {"tutorial": true})
	for w in range(1, 7):   # Dec 31, 2026: weeks 4 to 6 used to explain nothing, and they are the ones you win in
		s.week = w
		check(Campaign.lesson(s) == "yards_%d" % w and Text.LESSONS.has("yards_%d" % w), "week %d has its note" % w)
	s.week = 1
	Campaign.resolve_week(s, [act("aid", 1, "depot")])
	check(s.flags.get("lesson_yards_1", false) and Campaign.lesson(s) == "yards_2", "a week that is over has had its note")
	var off: RunState = Campaign.new_run(12, {"tutorial": false})
	check(Campaign.lesson(off) == "", "a run without lessons has none")
	var c := city()
	check(Campaign.lesson(c) == "city_1", "the city gets one note")
	week(c, [])
	check(Campaign.lesson(c) == "", "once")
	c.act = 2
	check(Campaign.lesson(c) == "act_2", "and so does the coalition")
	for id in Text.LESSONS:
		for doors in 3:
			s.bolt_holes = doors
			check(str(Text.note(s, id).text).length() < 260, "note %s is short enough to read at a glance" % id)


## The first weeks open with a scene (Duff, Dec 31, 2026: "guidance on why things are necessary ... keep it story driven").
func test_first_weeks_open_with_a_scene_once() -> void:
	var s: RunState = Campaign.new_run(12, {"tutorial": true})
	for w in range(1, 7):
		s.week = w
		check(Story.week_scenes(s) == ["week_%d" % w] and Story.has_node("week_%d" % w), "week %d opens with its scene: %s" % [w, Story.week_scenes(s)])
		Story.saw(s, "week_%d" % w)
		check(Story.week_scenes(s).is_empty(), "week %d's scene plays once" % w)
	var kept = RunState.from_json(s.to_json())
	check(kept != null and Story.week_scenes(kept).is_empty(), "a loaded run remembers what it has seen")
	check(Story.week_scenes(Campaign.new_run(12, {"tutorial": false})).is_empty(), "a run without the lessons has none")
	# A run saved before the scenes existed has no list of them: it carries on as it was.
	var old: RunState = Campaign.new_run(12, {"tutorial": true})
	old.flags.erase("talks")
	var back = RunState.from_json(old.to_json())
	check(back != null and Story.week_scenes(back).is_empty() and Campaign.lesson(back) == "yards_1", "a save from before the scenes opens, with its note and no scene")
	# Nobody speaks who isn't there.
	var gone: RunState = Campaign.new_run(12, {"tutorial": true})
	gone.operatives[1].dead = true
	check(Story.week_scenes(gone).is_empty(), "no scene with Mara in it once Mara is dead")


func test_first_weeks_scenes_answer_what_you_did() -> void:
	var s: RunState = Campaign.new_run(12, {"tutorial": true})
	s.flags["talks"] = ["week_1", "week_2", "week_3", "week_4"]
	s.week = 4
	check(Story.week_scenes(s).is_empty(), "nothing extra on an ordinary week")
	s.supplies = 1
	check(Story.week_scenes(s) == ["flour_gone"], "the last of the flour is worth a word")
	s.heat = 5
	check(Story.week_scenes(s) == ["heat_five"], "being stopped in the street comes before the flour, one a week")
	Campaign.ledger_add(s, "lie", "Teodor")
	check(Story.week_scenes(s) == ["ledger_first"], "the first shortcut comes before both")
	for n in ["ledger_first", "heat_five", "flour_gone"]:
		Story.saw(s, n)
	check(Story.week_scenes(s).is_empty(), "each of them once")
	# Week 2 counts who came: more if somebody was fed, fewer if nobody was.
	var fed: RunState = Campaign.new_run(12, {"tutorial": true})
	fed.zones.depot.aid_runs = 1
	check(Story.context(fed).fed and not Story.context(Campaign.new_run(12, {"tutorial": true})).fed, "the scene knows whether anybody ate")
	# The city: the week after the yards, whichever way they went.
	for how in ["district_turns", "window_closes"]:
		var c: RunState = Campaign.new_run(4, {"tutorial": true})
		c.zones.dorms.sentiment = 70
		c.zones.depot.sentiment = 70
		c.ending = how
		Campaign._yards_ended(c)
		check(Story.week_scenes(c) == (["yards_lost", "city_first"] if how == "window_closes" else ["city_first"]), "%s: %s" % [how, Story.week_scenes(c)])
		c.week += 1
		check(Story.week_scenes(c).is_empty(), "only in the first week there")


## Words only: a scene that teaches never sets anything the rules read, so skipping one changes nothing.
func test_first_weeks_scenes_change_nothing() -> void:
	for node in Story.WEEK_NODES:
		check(Story.has_node(node), "the scene %s is written" % node)
		for op in Story.load_nodes().get(node, []):
			check(op.op != "set" and op.op != "menu", "%s only talks (%s)" % [node, op.op])
	var a: RunState = Campaign.new_run(31, {"tutorial": true})
	var b: RunState = Campaign.new_run(31, {"tutorial": true})
	for w in 3:
		for n in Story.week_scenes(a):
			Story.saw(a, n)
		for r in [a, b]:
			Campaign.resolve_week(r, [act("aid", 1, "depot"), act("listen", 2, "dorms")] if r.supplies >= 2 and r.ready_operatives().size() == 3 else [])
	check(a.zones == b.zones and a.heat == b.heat and a.report == b.report and a.rng.state == b.rng.state, "a run that watched them and one that didn't roll the same dice")


## Week 4's note is filled in from the run, and never says more than you have found out.
func test_note_reads_the_run() -> void:
	var s: RunState = Campaign.new_run(12, {"tutorial": true})
	s.week = 4
	s.zones.dorms.sentiment = 45
	s.zones.dorms.certainty = 2
	s.zones.depot.sentiment = 70
	s.zones.depot.certainty = 0
	s.legitimacy = 2
	var t: String = Text.note(s, "yards_4").text
	check("Dormitories: 45 of 61" in t and "Legitimacy: 2 of 3" in t, "it has your numbers: %s" % t)
	check(not "70" in t and "Depot: nobody's listened" in t, "it doesn't give away what nobody has listened for: %s" % t)
	check("not aired" in t, "and whether the film has been seen")
	s.zones.depot.certainty = 2
	s.broadcast_aired = true
	s.legitimacy = 3
	t = Text.note(s, "yards_4").text
	check("Depot: ready" in t and "Legitimacy: 3 of 3" in t and not "not aired" in t, "it keeps up: %s" % t)
	s.kills = 3
	check("3 dead" in str(Text.note(s, "yards_4").text) and Rules.rally_ending(s) == "occupiers", "and it says when too many have died for a rally to set the place free")
	for doors in 3:
		s.bolt_holes = doors
		check(["no spare door", "one spare door", "two spare doors"][doors] in str(Text.note(s, "yards_3").text), "%d spare doors: the note says so" % doors)


## The note against the action itself, on both sides of Ready (Codex on #65: support 61 read "60 of 61" with the rally already open).
func test_note_never_argues_with_the_rally() -> void:
	var wrong: Array[String] = []
	for seed_value in 40:   # enough seeds for the one reading in five that is off by one
		var s: RunState = Campaign.new_run(seed_value, {"tutorial": true})
		for w in [4, 5]:
			s.week = w
			for sure in [1, 2]:
				for v in [59, 60, 61, 62, 63]:
					for z in ["dorms", "depot"]:
						s.zones[z].sentiment = v
						s.zones[z].certainty = sure
					var t: String = Text.note(s, "yards_%d" % w).text
					var right := false
					if "rally" in Rules.available_actions(s):
						right = "Dormitories: ready." in t and "Depot: ready." in t
					elif sure == 2:
						right = "Dormitories: %d of 61." % v in t and "Depot: %d of 61." % v in t
					else:
						right = not ": ready." in t and t.count("~") + t.count("sounds ready, can't be sure") == 2
					if not right:
						wrong.append("seed %d week %d certainty %d support %d: %s" % [seed_value, w, sure, v, t])
	check(wrong.is_empty(), "the note agrees with whether the rally can be called (%d don't): %s" % [wrong.size(), wrong.slice(0, 2)])
	# One half heard of and one half short: nothing on the page says the rally is open, so the note only says about.
	var half: RunState = Campaign.new_run(12, {"tutorial": true})
	half.week = 4
	half.zones.dorms.sentiment = 70
	half.zones.dorms.certainty = 1
	half.zones.depot.sentiment = 40
	half.zones.depot.certainty = 2
	var says: String = Text.note(half, "yards_4").text
	check("Dormitories: ~" in says or "Dormitories: sounds ready, can't be sure." in says, "what you only heard isn't given as fact: %s" % says)


## The same in the city, where one place at a time can be ready: its rally is on the page the week it is.
func test_a_city_place_never_argues_with_its_rally() -> void:
	var wrong: Array[String] = []
	var off := 0
	for seed_value in 60:
		var c := city(seed_value)
		for v in [35, 36, 59, 60, 61, 62, 63, 80]:
			for sure in [1, 2]:
				c.districts.saltmarket.support = v
				c.districts.saltmarket.certainty = sure
				var r: Dictionary = Campaign.heard(c, "saltmarket")
				var word: String = Campaign.reading(c, "saltmarket").label
				var open: bool = "saltmarket" in Campaign.targets(c, "rally")
				off += int(word != Rules.sentiment_state(v))
				# Only a confirmed number is exact. An open rally tells you they're past 61, not by how much (Codex on #65).
				if int(r.support) != (v if sure == 2 else Rules.about(v, r.label)):
					wrong.append("seed %d certainty %d: a real %d is shown as %d" % [seed_value, sure, v, r.support])
				if r.label != ("Ready" if open else word) or Rules.sentiment_state(r.support) != r.label or (open and not r.sure):
					wrong.append("seed %d certainty %d support %d: %s ~%d, rally %s" % [seed_value, sure, v, r.label, r.support, open])
	var quiet := city(3)
	quiet.districts.saltmarket.support = 62
	quiet.districts.saltmarket.certainty = 0
	check(int(Campaign.heard(quiet, "saltmarket").support) == -1 and not Campaign.heard(quiet, "saltmarket").sure, "nobody listened: no number at all, rally or not")
	check(wrong.is_empty() and off > 20, "a place, its number and its rally agree (%d don't, %d misheard): %s" % [wrong.size(), off, wrong.slice(0, 2)])


## Never listened, and listened too long ago, are different things (Vig on #65), in the yards and in the city.
func test_old_news_is_not_no_news() -> void:
	var s: RunState = Campaign.new_run(12, {"tutorial": true})
	s.week = 4
	check("Dormitories: nobody's listened." in str(Text.note(s, "yards_4").text), "nobody has: %s" % Text.note(s, "yards_4").text)
	s.zones.dorms.listens = 1
	var t: String = Text.note(s, "yards_4").text
	check("Dormitories: old news, listen again." in t and "Depot: nobody's listened." in t, "somebody did, a while ago: %s" % t)
	check(int(Rules.heard(s, "dorms").support) == -1 and Rules.heard(s, "dorms").certainty == "Rumor", "it still tells you no number")
	# However often you listen, planning never gets past "likely" (rules.gd start_week), so nothing may tell you to listen until you're sure.
	for w in 3:
		Campaign.resolve_week(s, [act("listen", 1, "dorms"), act("listen", 2, "depot")])
		check(Rules.reading(s, "dorms").certainty == "Likely", "listened this week: likely, not confirmed")
		s.zones.dorms.sentiment = 80
		s.zones.depot.sentiment = 20
		check(not "ready, listen again" in str(Text.note(s, "yards_5").text), "so a heard ready doesn't send you round in circles: %s" % Text.note(s, "yards_5").text)
		s.ending = ""
		s.week = 4


## One extra scene a week, however many things came true at once, and a save in between doesn't let a second one in.
func test_first_weeks_one_extra_a_week() -> void:
	var s: RunState = Campaign.new_run(12, {"tutorial": true})
	s.flags["talks"] = ["week_1", "week_2", "week_3"]
	s.week = 3
	s.supplies = 1
	s.heat = 5
	Campaign.ledger_add(s, "lie", "Teodor")
	for n in ["ledger_first", "heat_five", "flour_gone"]:
		check(Story.week_scenes(s) == [n], "week %d: %s, and only that (%s)" % [s.week, n, Story.week_scenes(s)])
		Story.saw(s, n)
		check(Story.week_scenes(s).is_empty(), "week %d has had its extra scene: %s" % [s.week, Story.week_scenes(s)])
		var kept = RunState.from_json(s.to_json())
		check(kept != null and Story.week_scenes(kept).is_empty(), "and a loaded run knows it")
		s.week += 1
		Story.saw(s, "week_%d" % s.week)


## New Game Plus is never taught, whatever the creator was left on.
func test_new_game_plus_is_never_taught() -> void:
	var plus: RunState = Campaign.new_run(5, {"ngp": 1, "tutorial": true})
	check(not plus.flags.tutorial and not plus.flags.has("talks") and Campaign.lesson(plus) == "", "New Game Plus skips the first weeks' teaching")


## The report says what a job really did: near the top there is less left to win.
func test_report_says_the_real_gain() -> void:
	for job in ["aid", "expose"]:
		for from in [40, 95, 100]:
			var said := {}
			for seed_value in 12:
				var y: RunState = Campaign.new_run(seed_value, {"tutorial": false})
				y.zones.depot.sentiment = from
				Rules._do_action(y, act(job, 1, "depot"))
				var c := city(seed_value)
				c.districts.saltmarket.support = from
				c.report.clear()
				Campaign._do(c, act(job, 1, "saltmarket"))
				for got in [[y.report, int(y.zones.depot.sentiment) - from], [c.report, int(c.districts.saltmarket.support) - from]]:
					var line: String = " ".join(got[0])
					if "support" in line:
						said["+%d support" % got[1] in line] = line
			check(said.has(true) and not said.has(false), "%s from %d: the report has the real gain (%s)" % [job, from, said])


## Scope M3: "a first-timer bot clears district 1 using only what the game taught it".
func test_first_timer_bot_clears_district_one() -> void:
	var cleared := 0
	var runs := 12
	for i in range(runs):
		var s: RunState = Campaign.new_run(300 + i * 11, {"tutorial": true})
		var used := {}
		var guard := 0
		while not s.is_over() and guard < 40 and s.districts.rail_yards.status == "regime" and s.week <= 16:
			guard += 1
			if not s.event.is_empty():
				Campaign.choose_event(s, Bot.event_choice(s, "clean"))
				continue
			var plan: Array = Bot.plan(s, "clean")
			if s.phase == "yards" and s.week <= 2:
				for e in plan:
					check(e.action in Campaign.TEACH[s.week], "week %d: the bot only used what it had been taught (%s)" % [s.week, e.action])
			for e in plan:
				used[e.action] = true
			Campaign.resolve_week(s, plan)
		if s.districts.rail_yards.status != "regime":
			cleared += 1
		if i == 0:
			check(s.flags.get("lesson_yards_1", false) and s.flags.get("lesson_yards_2", false), "the lessons were on screen while it played")
			check(used.has("aid") and used.has("see_teodor"), "it did what week 1 taught: %s" % [used.keys()])
	check(cleared * 2 >= runs, "a first-timer bot takes the Rail Yards in at least half its runs (%d of %d)" % [cleared, runs])


func test_creator_who_you_are_changes_the_start() -> void:
	var plain: RunState = Campaign.new_run(2, {"tutorial": false})
	check(plain.hero.look == "duff" and plain.operatives[0].cls == "talker", "Duff, a talker, is the default")
	for loss in Text.LOSSES:
		var s: RunState = Campaign.new_run(2, {"tutorial": false, "hero": {"loss": loss.id}})
		var gift: Dictionary = Campaign.LOSSES[loss.id]
		for k in gift:
			check(int(s.get(k)) == int(plain.get(k)) + int(gift[k]), "%s: %s +%d" % [loss.id, k, int(gift[k])])
		var home: String = Campaign.LOSS_HOME[loss.id]
		check(int(s.districts[home].support) == int(plain.districts[home].support) + 6, "%s: %s starts a little warmer" % [loss.id, home])
	var medic: RunState = Campaign.new_run(2, {"tutorial": false, "hero": {"cls": "medic", "look": "ana"}})
	check(medic.operatives[0].cls == "medic" and medic.hero.look == "ana", "your class and face are yours")
	medic.week = 2
	var params: Dictionary = Campaign.mission_params(medic, [{"action": "signal_box", "op": 0, "zone": "", "choice": ""}])
	check(params.squad[0].cls == "medic" and params.squad[0].look == "ana", "and they go into the fight with you: %s" % [params.squad[0]])
	check(Text.LOOKS[0].id == "duff" and Text.LOOKS.size() >= 3 and Text.LOSSES.size() >= 5, "a default, other faces, five losses")
	for look in Text.LOOKS:
		check(ResourceLoader.exists(str(look.portrait)), "look %s has a portrait" % look.id)


func test_story_stills_queue_once() -> void:
	var s: RunState = Campaign.new_run(6, {"tutorial": false})
	s.week = 2
	Campaign.resolve_week(s, [{"action": "signal_box", "op": 1, "zone": "", "choice": ""}], won("signal_box"))
	check("broadcast" in s.flags.get("stills", []), "airing the footage queues its picture: %s" % [s.flags.get("stills", [])])
	s.flags["stills"] = []
	Campaign._still(s, "broadcast")
	check((s.flags.get("stills", []) as Array).is_empty(), "a still is shown once a run")
	for id in Text.STILLS:
		check(ResourceLoader.exists(str(Text.STILLS[id].art)) and str(Text.STILLS[id].line) != "", "still %s has its art and its line" % id)


# ---------- M4. Act 2, The Coalition ----------

## Every effect an event answer may use (Campaign._apply_effects).
const EFFECTS := ["cash", "supplies", "parts", "legitimacy", "heat", "stability", "corruption", "prisoners", "bolt_holes", "turned",
	"support_all", "support_home", "support", "control", "ledger", "mark", "promise", "deal", "renege", "strings", "strain",
	"strain_all", "betray", "walks", "out", "gone", "joins"]
const KEY_SIX := ["teodor", "brisa", "juno", "reyk", "corvina", "pryce_hall"]
const FATES := ["kept", "broken", "ally", "walked", "sold", "betrayed", "found_out", "fell"]


func event_row(id: String) -> Dictionary:
	for e in Data.rows("events", "events"):
		if e.id == id:
			return e
	return {}


## Puts a card on the table whatever its needs say (tests of what an answer does).
func deal_card(s: RunState, id: String) -> void:
	s.event = Campaign.event_card(event_row(id))


## A coalition: Act 2, all six key recruits in by trust, the whole named cast on the roster.
func coalition(seed_value := 5) -> RunState:
	var s := city(seed_value)
	s.act = 2
	_open_all(s)
	for id in KEY_SIX:
		Campaign.rec(s, id).state = "met"
		Campaign._joins(s, id, "trust", "high")
	for c in Data.cast():   # past the roster cap on purpose: every named person is here to be tested
		if c.kind == "cast" and Campaign.operative_index(s, str(c.id)) < 0:
			s.operatives.append({"name": c.name, "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false, "cls": str(c.cls), "id": str(c.id)})
	s.report.clear()
	return s


func test_act2_recruits_have_scenes_for_all_three_paths() -> void:
	var first_words := {
		"corvina": {"honest": "Tell her what", "blackmail": "Ask about", "lie": "Promise her"},
		"pryce_hall": {"honest": "Tell him what", "blackmail": "Tell him you've read", "lie": "Promise him"},
	}
	for id in ["corvina", "pryce_hall"]:
		for beat in ["meet", "talk", "joined_trust", "joined_leverage", "joined_lie", "found_out", "betrayal", "confess_stayed", "confess_left"]:
			check(Story.has_node("%s_%s" % [id, beat]), "%s has a %s scene" % [id, beat])
		var s := city()
		check(play_scene(id + "_meet", Story.context_for(s, id))[0] >= 5, "%s: the first meeting is a real scene" % id)
		for path in ["honest", "blackmail", "lie"]:
			var t := city()
			Campaign.rec(t, id).state = "met"
			if path == "blackmail":
				Campaign.rec(t, id)["knows"] = true
			if path == "honest":
				_earn_trust(t, id)
			var out := play_scene(id + "_talk", Story.context_for(t, id), first_words[id][path])
			check(str(out[1].get("choice", "")) == path, "%s: the %s line sets choice (%s)" % [id, path, out[1]])
		var blind := city()
		Campaign.rec(blind, id).state = "met"
		check(str(play_scene(id + "_talk", Story.context_for(blind, id), first_words[id]["blackmail"])[1].get("choice", "")) != "blackmail",
			"%s: no secret, no leverage line" % id)
		var early := city()
		Campaign.rec(early, id).state = "met"
		var late := city()
		Campaign.rec(late, id).state = "met"
		_earn_trust(late, id)
		check(play_scene(id + "_talk", Story.context_for(early, id), first_words[id]["honest"])[2]
			!= play_scene(id + "_talk", Story.context_for(late, id), first_words[id]["honest"])[2], "%s: the honest ask reads differently once it's earned" % id)
	# Every key recruit can be sat down with, and can walk.
	for id in KEY_SIX:
		check(Story.has_node(id + "_sitdown") and Story.has_node(id + "_walked"), "%s has sit-down and walk-out scenes" % id)
	# The first coalition meeting gives a line to whoever is at the table.
	var empty := city()
	var full := coalition()
	check(Story.has_node("coalition_table"), "Act 2 opens on the coalition's first meeting")
	check(play_scene("coalition_table", Story.context_for(full, ""))[0] > play_scene("coalition_table", Story.context_for(empty, ""))[0] + 3,
		"each ally at the table speaks")
	var loss := city(5, {"hero": {"loss": "claim"}})
	check(play_scene("corvina_meet", Story.context_for(loss, "corvina"))[0] > play_scene("corvina_meet", Story.context_for(empty, "corvina"))[0],
		"your loss changes what Corvina says to you")


func test_coalition_a_shortcut_strains_the_allies_who_will_not_stand_for_it() -> void:
	var s := coalition()
	check(Campaign.strain_of(s, "corvina") == 0 and Campaign.strained(s).is_empty(), "a fresh coalition is solid")
	Campaign.ledger_add(s, "fabricate", "Chapel Hill")
	check(Campaign.strain_of(s, "corvina") == Campaign.STRAIN_LEDGER, "forgery goes in the Ledger and Corvina takes it personally: %d" % Campaign.strain_of(s, "corvina"))
	check(Campaign.strain_of(s, "teodor") == 0, "Teodor doesn't care about forgery")
	check(s.report.any(func(l): return l.contains("Corvina") and l.contains("FORGERY")), "the report says who heard, and about what: %s" % [s.report])
	check("corvina" in Campaign.meetable(s) and "corvina" in Campaign.strained(s), "an uneasy ally can be sat down with")
	# Doing it again doesn't add a Ledger line, but she still counts.
	Campaign.shortcut(s, "fabricate")
	check(Campaign.strain_of(s, "corvina") == Campaign.STRAIN_LEDGER + 1 and s.ledger.size() == 1, "the second forgery strains her again: %d" % Campaign.strain_of(s, "corvina"))
	# A sit-down: the scene is hers, the hour is yours.
	var plan := [act("meet", 0, "", "", "corvina")]
	check(Story.city_pre_scenes(s, plan)[0].node == "corvina_sitdown", "seeing an ally plays their sit-down, not the recruiting menu")
	week(s, plan)
	check(Campaign.strain_of(s, "corvina") == Campaign.STRAIN_LEDGER + 1 - Campaign.SITDOWN_EASES and Campaign.is_ally(s, "corvina"), "an hour across the table eases it")
	# Past what she'll carry, she walks: gone from the roster, her promise void, her hill colder, a scene for it.
	s.promises["corvina"] = "made"
	Campaign.strain(s, "corvina", Campaign.STRAIN_WALKS)
	var hill := int(s.districts.chapel_hill.support)
	var before: Dictionary = Story.recruits_before(s)
	week(s, [])
	check(not Campaign.is_ally(s, "corvina") and Campaign.fate(s, "corvina") == "walked", "at %d she leaves: %s" % [Campaign.STRAIN_WALKS, Campaign.fate(s, "corvina")])
	check(Campaign.operative_index(s, "corvina") < 0 and s.promises.corvina == "void" and int(s.districts.chapel_hill.support) < hill, "and takes the parish with her")
	check(Story.city_post_beats(before, s, []) == ["corvina_walked"], "her walk-out scene plays: %s" % [Story.city_post_beats(before, s, [])])
	check(Campaign.people_lines(s).any(func(l): return l == str(Data.recruit("corvina").epilogue.walked)), "the ending reads it back")
	# Someone you hold something over doesn't walk. They sell you.
	var t := coalition()
	Campaign.rec(t, "brisa").path = "leverage"
	Campaign.strain(t, "brisa", Campaign.STRAIN_WALKS)
	var heat := t.heat
	before = Story.recruits_before(t)
	week(t, [])
	check(Campaign.fate(t, "brisa") == "betrayed" and t.heat > heat, "a strained ally you blackmailed sells the safehouse: %s" % Campaign.fate(t, "brisa"))
	check(Story.city_post_beats(before, t, []) == ["brisa_betrayal"], "and her betrayal scene plays")
	# Only allies carry strain; a refused seat is the first mark against you.
	var u := coalition()
	deal_card(u, "seat_reyk")
	Campaign.choose_event(u, "refuse")
	check(Campaign.strain_of(u, "reyk") == 1, "a refused seat strains the one who asked")
	var v := city()
	Campaign.strain(v, "juno", 3)
	check(Campaign.strain_of(v, "juno") == 0, "someone who never joined has nothing to strain")
	# Every key recruit has a line they won't cross, and it's a real Ledger method.
	for id in KEY_SIX:
		var hates: Array = Data.recruit(id).get("breaks_with", [])
		check(not hates.is_empty() and hates.all(func(m): return not Data.row("ledger", "methods", str(m)).is_empty()), "%s won't stand for something real: %s" % [id, hates])


func test_you_can_betray_an_ally_and_everyone_watches() -> void:
	var s := coalition()
	s.heat = 5
	check(Campaign._event_ok(s, event_row("prosecutors_offer")), "with Reyk in and the heat up, the prosecutor makes an offer")
	deal_card(s, "prosecutors_offer")
	var control := int(s.districts.northgate.control)
	Campaign.choose_event(s, "give")
	check(Campaign.fate(s, "reyk") == "sold" and not Campaign.is_ally(s, "reyk"), "Reyk is given up: %s" % Campaign.fate(s, "reyk"))
	check(Campaign.has_ledger(s, "knife") and s.heat == 1 and int(s.districts.northgate.control) == control - 20, "the Ledger files it; the regime pays what it offered")
	var reads: Array[String] = Campaign.ending_reads(s)
	check(str(Data.recruit("reyk").epilogue.sold) in reads and str(Data.row("ledger", "methods", "knife").becomes) in reads, "the ending reads back his name and the knife")
	check((s.flags.get("event_lines", []) as Array).any(func(l): return str(l).contains("Reyk")), "the card says what happened to him")
	# A second betrayal: the Ledger has one line for the knife, but nobody at the table forgets either.
	deal_card(s, "whose_signature")
	Campaign.choose_event(s, "publish")
	check(Campaign.fate(s, "pryce_hall") == "sold" and s.ledger.filter(func(e): return e.id == "knife").size() == 1, "Pryce-Hall goes the same way")
	# The other answer keeps him and tells him.
	var t := coalition()
	Campaign.strain(t, "reyk", 2)
	deal_card(t, "prosecutors_offer")
	Campaign.choose_event(t, "tell")
	check(Campaign.is_ally(t, "reyk") and Campaign.strain_of(t, "reyk") == 1 and not Campaign.has_ledger(t, "knife"), "telling him costs heat and earns him")
	# You can't sell someone who isn't yours.
	var u := city()
	Campaign.betray(u, "reyk")
	check(Campaign.fate(u, "reyk") == "never" and not Campaign.has_ledger(u, "knife"), "nobody to betray, nothing in the Ledger")


func test_every_key_recruit_has_an_epilogue_for_every_fate() -> void:
	for id in KEY_SIX:
		var ep: Dictionary = Data.recruit(id).get("epilogue", {})
		for f in FATES:
			check(str(ep.get(f, "")).length() > 30, "%s has a line for '%s'" % [id, f])
		check(str(Data.recruit(id).get("walks", "")).length() > 30 and str(Data.recruit(id).get("sold_line", "")).length() > 30, "%s has walk-out and sold lines" % id)
		# Each fate is something the rules can do to them.
		var got := {}
		var a := coalition()
		got[Campaign.fate(a, id)] = true                                   # ally
		a.promises[id] = "kept"
		got[Campaign.fate(a, id)] = true                                   # kept
		a.promises[id] = "broken"
		got[Campaign.fate(a, id)] = true                                   # broken
		var b := coalition()
		Campaign.strain(b, id, Campaign.STRAIN_WALKS)
		week(b, [])
		got[Campaign.fate(b, id)] = true                                   # walked
		var c := coalition()
		Campaign.betray(c, id)
		got[Campaign.fate(c, id)] = true                                   # sold
		var d := coalition()
		Campaign.rec(d, id).path = "leverage"
		Campaign.strain(d, id, Campaign.STRAIN_WALKS)
		week(d, [])
		got[Campaign.fate(d, id)] = true                                   # betrayed
		var e := coalition()
		Campaign.rec(e, id).path = "lie"
		Campaign.rec(e, id)["lied"] = true
		Campaign.rec(e, id)["lied_week"] = e.week - Campaign.LIE_WEEKS
		e.week = maxi(e.week, 6)
		week(e, [])
		got[Campaign.fate(e, id)] = true                                   # found_out
		var f2 := coalition()
		var i := Campaign.operative_index(f2, id)
		Campaign._lost_in_action(f2, f2.operatives[i])
		got[Campaign.fate(f2, id)] = true                                  # fell
		for f in FATES:
			check(got.has(f), "%s can end up '%s' (got %s)" % [id, f, got.keys()])
		check(Campaign.fate(city(), id) in ["never", "ally"] and (id == "teodor" or Campaign.people_lines(city()).is_empty()), "someone who never joined gets no line")


func test_every_foreign_deal_leaves_a_mark_the_ending_reads() -> void:
	for p in Data.rows("powers", "powers"):
		for key in ["held", "reneged", "paid"]:
			check(str(p.get("epilogue", {}).get(key, "")).length() > 30, "%s has a '%s' line" % [p.id, key])
		for deal in p.deals:
			var s := coalition()
			var before: Array[String] = Campaign.ending_reads(s)
			var lines := []
			Campaign._take_deal(s, str(p.id), str(deal.id), lines)
			var after: Array[String] = Campaign.ending_reads(s)
			check(str(p.epilogue.held) in after and str(Data.row("ledger", "methods", "strings").becomes) in after and after.size() >= before.size() + 2,
				"%s / %s: the ending reads the deal back" % [p.id, deal.id])
			Campaign.renege(s, str(p.id))
			var torn: Array[String] = Campaign.ending_reads(s)
			check(str(p.epilogue.reneged) in torn and not str(p.epilogue.held) in torn and str(Data.row("ledger", "methods", "knife").becomes) in torn,
				"%s / %s: tearing it up is read back too" % [p.id, deal.id])
	# Each power sends a bill in Act 2, and each bill can be paid, refused or torn up.
	for pair in [["meridian", "compact_ship"], ["sorel", "colonels_vetting"], ["diaspora", "committees_editor"]]:
		var e := event_row(pair[1])
		var s := coalition()
		check(not Campaign._event_ok(s, e), "%s: no deal, no bill" % pair[1])
		s.powers[pair[0]].strings = 1
		s.powers[pair[0]].deals = ["x"]
		check(Campaign._event_ok(s, e), "%s: the bill arrives once you've signed" % pair[1])
		var tags := (e.options as Array).map(func(o): return str(o.tag))
		check("dirty" in tags and "clean" in tags and "renege" in tags, "%s can be paid, refused or torn up: %s" % [pair[1], tags])
		deal_card(s, pair[1])
		Campaign.choose_event(s, str((e.options as Array).filter(func(o): return o.tag == "renege")[0].id))
		check(int(s.powers[pair[0]].strings) == 0 and bool(s.powers[pair[0]].reneged) and Campaign.has_ledger(s, "knife"), "%s: torn up" % pair[1])


func test_every_dirty_answer_and_betrayal_leaves_a_mark_the_ending_reads() -> void:
	var checked := 0
	for e in Data.rows("events", "events"):
		for o in e.options:
			var tag := str(o.get("tag", ""))
			if not (tag in ["dirty", "betray", "renege"] or (o.get("effects", {}) as Dictionary).has("deal")):
				continue
			var s := coalition()
			s.prisoners = 3
			for pid in s.powers:
				if tag == "renege":
					s.powers[pid].strings = 1
					s.powers[pid].deals = ["x"]
			var before: Array[String] = Campaign.ending_reads(s)
			deal_card(s, str(e.id))
			Campaign.choose_event(s, str(o.id))
			var after: Array[String] = Campaign.ending_reads(s)
			var gained := after.filter(func(l): return not l in before)
			check(not gained.is_empty(), "%s / %s (%s) leaves something for the ending to read" % [e.id, o.id, tag])
			checked += 1
		# Every card is answerable and says what came of it.
		for o in e.options:
			check(str(o.get("label", "")).length() > 3 and (str(o.get("result", "")).length() > 10 or e.kind == "offer"), "%s / %s has a label and a result" % [e.id, o.id])
	check(checked >= 30, "at least thirty tempting answers in the deck: %d" % checked)
	# Marks point at lines that exist.
	for e in Data.rows("events", "events"):
		for o in e.options:
			var fx: Dictionary = o.get("effects", {})
			if fx.has("mark"):
				check(str(Data.row("ledger", "marks", str(fx.mark)).get("reads", "")).length() > 30, "mark '%s' has a line" % fx.mark)
			if fx.has("ledger"):
				check(not Data.row("ledger", "methods", str(fx.ledger)).is_empty(), "ledger method '%s' exists" % fx.ledger)


func test_event_cards_wait_for_what_they_need() -> void:
	var s := coalition()
	check(not Campaign._event_ok(s, event_row("two_schools_thursday")), "Thursday doesn't come unless you told them both they'd won")
	deal_card(s, "two_schools")
	Campaign.choose_event(s, "both")
	check(Campaign.has_ledger(s, "lie") and Campaign._event_ok(s, event_row("two_schools_thursday")), "then it does")
	# What follows from an answer comes before anything the dice would pick.
	s.flags["event_week"] = -9
	Campaign._roll_event(s)
	check(str(s.event.get("id", "")) in ["two_schools_thursday"] or str(s.event.get("kind", "")) == "seat", "a follow-up (or a seat) jumps the queue: %s" % s.event.get("id", ""))
	# One of yours: the card needs them alive and on the roster.
	var t := coalition()
	check(Campaign._event_ok(t, event_row("ilse_logs")), "Ilse's card needs Ilse")
	t.operatives[Campaign.operative_index(t, "ilse")].dead = true
	check(not Campaign._event_ok(t, event_row("ilse_logs")), "and doesn't come without her")
	# Paths, districts, the Ledger and prisoners gate cards too.
	check(not Campaign._event_ok(t, event_row("the_minutes")), "the minutes only leak if you hold something over Pryce-Hall")
	Campaign.rec(t, "pryce_hall").path = "leverage"
	check(Campaign._event_ok(t, event_row("the_minutes")), "then they do")
	check(not Campaign._event_ok(t, event_row("her_feed")), "Juno has nothing to post about until someone is dead")
	Campaign.ledger_add(t, "killing")
	check(Campaign._event_ok(t, event_row("her_feed")), "then she does")
	check(not Campaign._event_ok(t, event_row("the_exchange")), "no prisoners, no exchange")
	t.prisoners = 2
	check(Campaign._event_ok(t, event_row("the_exchange")), "two held, and the Mission calls")
	t.act = 3
	check(not Campaign._event_ok(t, event_row("recipes")), "no dinner while Kell is shut")
	t.districts.kell.status = "free"
	check(Campaign._event_ok(t, event_row("recipes")), "Kell opens, and Teodor's brother cooks")
	# The wider cast: every one of the eight has a card of their own.
	for c in Data.cast():
		if c.kind == "cast":
			check(Data.rows("events", "events").any(func(e): return e.get("needs", {}).get("operative", "") == c.id), "%s has a story card" % c.id)
	# Counts the scope asked for more of.
	var kinds := {}
	for e in Data.rows("events", "events"):
		kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
	check(int(kinds.get("coalition", 0)) >= 6 and int(kinds.get("debt", 0)) >= 4 and int(kinds.get("regime", 0)) >= 10 and int(kinds.get("cast", 0)) == 8,
		"the deck: %s" % [kinds])


func test_act2_plays_by_bot() -> void:
	var reached := 0
	var kinds := {}
	var marks := 0
	for i in range(8):
		var style: String = Bot.STYLES[i % Bot.STYLES.size()]
		var s: RunState = Bot.play(4000 + i * 53, style, {"tutorial": false})
		check(s.is_over(), "seed %d (%s) ends" % [s.run_seed, style])
		if s.act >= 3:
			reached += 1
		for id in s.events_done:
			var e := event_row(str(id))
			if not e.is_empty() and int(e.get("act", 1)) == 2:
				kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
		if s.act >= 2 and not Campaign.ending_reads(s).is_empty():
			marks += 1
	check(reached >= 4, "the bot gets through Act 2 on at least half the seeds: %d of 8" % reached)
	for k in ["seat", "coalition", "regime", "cast"]:
		check(int(kinds.get(k, 0)) > 0, "Act 2 cards of kind '%s' turned up in play: %s" % [k, kinds])
	check(marks >= 4, "runs that reach the coalition leave something for the ending to read: %d" % marks)


# ---------- M5. Act 3, The Republic, and the endings ----------

func remnant_row(id: String) -> Dictionary:
	for r in Data.table("constitution").get("remnants", []):
		if r.id == id:
			return r
	return {}


## Drafts articles (the middle road) until the next thing on the table is the visitor with this id.
func until_visitor(s: RunState, id: String) -> bool:
	var guard := 0
	while s.phase == "republic" and guard < 30:
		guard += 1
		var step: Dictionary = Campaign.republic_step(s)
		if step.kind == "remnant" and step.event.id == id:
			return true
		Campaign.republic_choose(s, Bot.article_choice(s, "middle"))
	return false


func test_republic_every_answer_says_what_came_of_it() -> void:
	for art in Data.table("constitution").get("articles", []):
		for o in art.options:
			check(str(o.get("after", "")).length() > 30, "article %s / %s says what came of it" % [art.id, o.id])
	for r in Data.table("constitution").get("remnants", []):
		for o in r.options:
			check(str(o.get("result", "")).length() > 20, "visitor %s / %s says what came of it" % [r.id, o.id])
	for id in KEY_SIX:
		check(str(Data.recruit(id).get("kept_line", "")).length() > 20 and str(Data.recruit(id).get("broken_line", "")).length() > 20, "%s answers a promise kept and a promise broken" % id)
	# The screen is handed the lines: the article's own, then whoever it kept faith with or didn't.
	var s := republic()
	s.promises = {"teodor": "made"}
	Campaign.republic_choose(s, "councils")
	var lines: Array = s.flags.get("republic_lines", [])
	check(lines.size() >= 2 and str(lines[0]).contains("tea rota") and str(Data.recruit("teodor").kept_line) in lines, "councils: its consequence and Teodor's answer: %s" % [lines])
	var b := republic()
	Campaign._joins(b, "teodor", "trust", "high")
	b.promises = {"teodor": "made"}
	Campaign.republic_choose(b, "ministry")
	check(str(Data.recruit("teodor").broken_line) in (b.flags.get("republic_lines", []) as Array) and Campaign.fate(b, "teodor") == "broken", "a ministry over the port: his other answer")
	# When the coalition's footing changes, it says so in a word, never a number.
	var c := republic()
	c.stability = 51
	Campaign.republic_choose(c, "councils")
	check((c.flags.get("republic_lines", []) as Array).any(func(l): return str(l).contains("strained")), "the footing is named when it shifts: %s" % [c.flags.get("republic_lines", [])])
	check(not (c.flags.get("republic_lines", []) as Array).any(func(l): return str(l).contains("%d" % c.stability)), "and the number stays hidden")


func test_republic_foreign_powers_come_to_collect() -> void:
	for pair in [["meridian", "lease_due"], ["sorel", "colonel_stays"], ["diaspora", "three_chairs"]]:
		var power: String = pair[0]
		var clean := republic()
		check(not until_visitor(clean, pair[1]), "%s: nobody calls if you never signed" % pair[1])
		# Sign: the paper gets heavier.
		var a := republic()
		a.powers[power].strings = 1
		a.powers[power].deals = ["x"]
		check(until_visitor(a, pair[1]), "%s: they come once you hold their paper" % pair[1])
		var tags := (remnant_row(pair[1]).options as Array).map(func(o): return str(o.tag))
		check(tags == ["dirty", "clean", "renege"], "%s can be honoured, opened up or torn up: %s" % [pair[1], tags])
		var corruption := a.corruption
		Campaign.republic_choose(a, str(remnant_row(pair[1]).options[0].id))
		check(a.corruption > corruption and int(a.powers[power].strings) >= 1, "%s honoured: more of you is theirs" % pair[1])
		# Tear it up: free of it, and it goes in the Ledger.
		var b := republic()
		b.powers[power].strings = 2
		b.powers[power].deals = ["x"]
		until_visitor(b, pair[1])
		Campaign.republic_choose(b, str(remnant_row(pair[1]).options[2].id))
		check(int(b.powers[power].strings) == 0 and bool(b.powers[power].reneged) and Campaign.has_ledger(b, "knife"), "%s torn up" % pair[1])
		check(str(Data.row("powers", "powers", power).epilogue.reneged) in Campaign.ending_reads(b), "%s: and the ending reads that back" % pair[1])


func test_corruption_is_fed_by_the_ledger_and_by_every_power_kept() -> void:
	# The Ledger: each method, once.
	for m in Data.rows("ledger", "methods"):
		var s := city()
		var before := s.corruption
		Campaign.ledger_add(s, str(m.id))
		check(s.corruption == before + int(m.corruption) and int(m.corruption) > 0, "%s feeds Corruption" % m.id)
		Campaign.ledger_add(s, str(m.id))
		check(s.corruption == before + int(m.corruption), "%s only once" % m.id)
	# The articles: keeping a power always costs, handing one back always pays.
	for art in Data.table("constitution").get("articles", []):
		for o in art.options:
			if o.get("hoard", false):
				check(int(o.corruption) > 0 and int(o.stability) > 0, "%s / %s: keeping it steadies you and corrupts you" % [art.id, o.id])
			if o.get("give", false):
				check(int(o.corruption) < 0 and int(o.stability) < 0, "%s / %s: handing it back cleans you and costs you" % [art.id, o.id])
	# It is never on a screen before the ending: nothing in the run's report names the number.
	var r := republic()
	Campaign.ledger_add(r, "blackmail")
	draft(r, "hard")
	check(r.corruption >= 14 and r.ending == "new_continuity", "every power kept: the New Continuity (%d)" % r.corruption)
	check(not r.report.any(func(l): return str(l).to_lower().contains("corruption")), "the word never appears in a report")


func test_helmet_rule_your_own_people_in_visors() -> void:
	# The movement shows faces.
	var good := republic()
	draft(good, "clean")
	check(not Campaign.visors(good), "a clean ending (%s): faces" % good.ending)
	var who: Array = Campaign.standing(good)
	check(who.size() >= 3 and who[0].id == "you", "You and yours are still standing: %s" % [who.map(func(p): return p.name)])
	# The endings where you became them say so in the data, and the screen is told.
	for e in Data.rows("endings", "endings"):
		var s := republic()
		s.ending = str(e.id)
		s.phase = "over"
		check(Campaign.visors(s) == bool(e.get("visors", false)), "ending %s: visors %s" % [e.id, bool(e.get("visors", false))])
	var dark := republic()
	draft(dark, "hard")
	check(dark.ending == "new_continuity" and Campaign.visors(dark), "the New Continuity: your people at the doors, in visors")
	# Or you chose it yourself, at The Doors, for good reasons.
	var chose := republic()
	check(until_visitor(chose, "the_doors"), "your head of security asks about helmets")
	Campaign.republic_choose(chose, "visors")
	check(Campaign.has_mark(chose, "visors") and Campaign.visors(chose), "visors down: the rule is turned on you whatever the ending")
	draft(chose, "clean")
	check(Campaign.visors(chose) and str(Data.row("ledger", "marks", "visors").reads) in Campaign.ending_reads(chose), "and it is read back (%s)" % chose.ending)
	var faces := republic()
	until_visitor(faces, "the_doors")
	Campaign.republic_choose(faces, "faces")
	check(not Campaign.has_mark(faces, "visors"), "faces: nothing marked")
	# Who stands: the dead don't, nameless volunteers aren't listed, and You aren't there if you were taken.
	var s := coalition()
	s.operatives[Campaign.operative_index(s, "reyk")].dead = true
	Campaign._add_cast_operative(s)
	var names: Array = Campaign.standing(s).map(func(p): return p.id)
	check(not "reyk" in names and "you" in names and "corvina" in names and not "" in names, "standing: %s" % [names])
	s.ending = "captured"
	check(not "you" in Campaign.standing(s).map(func(p): return p.id), "captured: you are not at the doors")
	# The regime never shows a face in a fight; a guard who comes over does (the M2 test covers the model swap).
	for m in Data.rows("missions", "missions"):
		check(not str(m.get("brief", "")).to_lower().contains("unmasked guard"), "mission %s keeps the rule" % m.id)


func test_act3_scenes_and_when_they_play() -> void:
	for node in ["the_last_two", "kell_open", "square_falls", "republic_table"]:
		check(Story.has_node(node), "Act 3 has the scene '%s'" % node)
	check(Dialogue.lint(Story.load_nodes(), Story.context_keys()).is_empty(), "every script lints clean: %s" % [Dialogue.lint(Story.load_nodes(), Story.context_keys())])
	# Kell opening is queued once, when Kell changes hands.
	var s := coalition()
	s.act = 3
	check(Campaign.take_scenes(s).is_empty(), "nothing queued on an ordinary week")
	Campaign._take(s, "kell", "free")
	check(Campaign.take_scenes(s) == ["kell_open"] and Campaign.take_scenes(s).is_empty(), "Kell opens: its scene, once")
	Campaign._take(s, "kell", "free")
	check(Campaign.take_scenes(s).is_empty(), "never twice")
	# The Square falling is queued as the Republic begins.
	Campaign._take(s, "continuity_square", "free")
	check(s.phase == "republic" and Campaign.take_scenes(s) == ["square_falls"], "the Square falls: its scene, and the Republic")
	# What you did changes what they show.
	var plain := coalition()
	var marked := coalition()
	Campaign.mark(marked, "balcony")
	check(play_scene("square_falls", Story.context_for(plain, ""))[2] != play_scene("square_falls", Story.context_for(marked, ""))[2], "the balcony is empty unless you chose to stand on it")
	Campaign.mark(marked, "immunity")
	check(play_scene("square_falls", Story.context_for(marked, ""))[2].contains("airport road"), "the deal you took is on the airport road")
	var lost := coalition()
	Campaign.betray(lost, "reyk")
	check(play_scene("republic_table", Story.context_for(lost, ""))[0] > play_scene("republic_table", Story.context_for(plain, ""))[0], "an empty chair at the first session")
	var alone := city()
	check(play_scene("the_last_two", Story.context_for(plain, ""))[0] > play_scene("the_last_two", Story.context_for(alone, ""))[0], "allies speak before the last two districts")
	var taken := coalition()
	taken.hero["loss"] = "taken"
	check(play_scene("kell_open", Story.context_for(taken, ""))[0] > play_scene("kell_open", Story.context_for(city(), ""))[0], "Kell opening is different if someone of yours was taken, and if Teodor is there")


func test_every_ending_has_its_art_words_and_read_back() -> void:
	var ids := Data.rows("endings", "endings").map(func(e): return str(e.id))
	check(ids.size() >= 8, "at least eight endings (scope floor): %d" % ids.size())
	for e in Data.rows("endings", "endings"):
		check(ResourceLoader.exists(str(e.art)), "ending %s has its art in the build (%s)" % [e.id, e.art])
		check(str(e.text).length() > 200 and str(e.title).length() > 3, "ending %s has its words" % e.id)
	# Whatever the ending, it reads back what the run did: Ledger, people, powers, marks.
	var s := coalition()
	Campaign.ledger_add(s, "blackmail")
	Campaign.betray(s, "reyk")
	var lines := []
	Campaign._take_deal(s, "sorel", "sorel_advisers", lines)
	Campaign.mark(s, "rifles")
	for id in ids:
		s.ending = id
		var reads: Array[String] = Campaign.ending_reads(s)
		check(reads.size() >= 4 + 5 and str(Data.row("ledger", "methods", "blackmail").becomes) in reads and str(Data.recruit("reyk").epilogue.sold) in reads
			and str(Data.row("powers", "powers", "sorel").epilogue.held) in reads and str(Data.row("ledger", "marks", "rifles").reads) in reads,
			"ending %s reads the run back (%d lines)" % [id, reads.size()])
	# A run with nothing to read still has an ending.
	var clean := republic()
	draft(clean, "clean")
	check(Campaign.ledger_lines(clean).is_empty() and Campaign.power_lines(clean).is_empty(), "clean hands: an empty Ledger and no foreign paper (%s)" % clean.ending)


# ---------- M6. Replay, difficulty and phones ----------

const Screens = preload("res://scripts/ui/screens.gd")


func test_new_game_plus_carries_the_last_run_and_shows_the_mirror() -> void:
	var none := {"runs": 0, "endings": [], "last": "", "last_ledger": [], "last_people": {}}
	check(Screens.perks_for(none).is_empty() and Screens.last_time(none) == "", "a first run starts with nothing")
	var leg := {"runs": 1, "endings": ["long_emergency"], "last": "long_emergency", "last_ledger": ["blackmail", "killing"], "last_people": {"reyk": "sold", "juno": "kept"}}
	var perks: Array = Screens.perks_for(leg)
	check("stash" in perks and "hindsight" in perks and "mirror" in perks and not "veteran" in perks, "one finished run: a stash, better ears, the mirror: %s" % [perks])
	var line := Screens.last_time(leg)
	check(line.contains("The Long Emergency") and line.contains("KOMPROMAT") and line.contains("BLOOD") and line.contains("Reyk") and not line.contains("Juno"),
		"the creator says how last time ended, what the Ledger read and who was lost: %s" % line)
	var more := {"runs": 3, "endings": ["long_emergency", "captured", "open_republic", "federation"], "last": "federation", "last_ledger": [], "last_people": {}}
	check("veteran" in Screens.perks_for(more) and "bolt_hole" in Screens.perks_for(more) and Screens.last_time(more).contains("empty"), "more runs and endings: an old hand and a spare flat")
	# What the perks do.
	var first: RunState = Campaign.new_run(5)
	var plus: RunState = Campaign.new_run(5, {"ngp": 1, "perks": perks})
	check(plus.cash == first.cash + 2 and plus.supplies == first.supplies + 2, "the stash")
	check(bool(plus.flags.get("hindsight", false)) and bool(plus.flags.get("mirror", false)) and not first.flags.get("mirror", false), "ears and the mirror, on New Game Plus only")
	check(bool(first.flags.tutorial) and not bool(plus.flags.tutorial), "a second run isn't taught the Rail Yards again")
	var vet: RunState = Campaign.new_run(5, {"ngp": 3, "perks": Screens.perks_for(more)})
	check(vet.operatives.size() == first.operatives.size() + 1 and vet.bolt_holes == first.bolt_holes + 1, "an old hand joins and there's a spare flat")
	# The mirror names what a first run hides.
	var s := city()
	check(Campaign.hands(s) == "clean", "nothing in the Ledger: clean")
	Campaign.ledger_add(s, "blackmail")
	check(Campaign.hands(s) == "marked", "one shortcut: marked")
	s.corruption = 8
	check(Campaign.hands(s) == "compromised", "the Long Emergency's side of the line: compromised")
	s.corruption = 14
	check(Campaign.hands(s) == "theirs", "the New Continuity's: theirs")
	# A New Game Plus run plays from the first week to an ending, in every style.
	var endings := {}
	for i in range(Bot.STYLES.size()):
		var run: RunState = Bot.play(6100 + i * 41, Bot.STYLES[i], {"ngp": 1, "perks": perks})
		check(run.is_over() and not Data.row("endings", "endings", run.ending).is_empty() and run.ngp == 1, "New Game Plus, %s: reaches an ending (%s)" % [Bot.STYLES[i], run.ending])
		endings[run.ending] = true
	check(endings.size() >= 2, "and not always the same one: %s" % [endings.keys()])
	# A save keeps it.
	var back: RunState = RunState.from_json(plus.to_json())
	check(back.ngp == 1 and "mirror" in back.perks and bool(back.flags.get("mirror", false)), "the run remembers it is a second one")


func test_three_difficulty_levels_change_the_fights_and_the_city() -> void:
	# Every mission has its own numbers on each level, ordered story <= standard <= brutal.
	for def in Data.rows("missions", "missions"):
		var pressure := []
		for lvl in ["story", "standard", "brutal"]:
			var lv: Dictionary = Campaign.level(def, lvl)
			check(lv.has("guards") and lv.has("extra_pct") and lv.has("wave_n"), "%s has numbers for %s" % [def.id, lvl])
			pressure.append((int(lv.wave_n) if str(def.get("kind", "upload")) in ["hold", "escort"] else int(lv.guards)) * 100 + int(lv.extra_pct))
		check(pressure[0] < pressure[1] and pressure[1] < pressure[2], "%s: story is lighter than standard, brutal heavier: %s" % [def.id, pressure])
		check(def.get("levels", {}).has("story") and def.get("levels", {}).has("brutal"), "%s was tuned for story and brutal, not left on the one-guard fallback" % def.id)
	# The numbers reach the fight.
	var st := city(5, {"difficulty": "story"})
	var br := city(5, {"difficulty": "brutal"})
	var plan := [act("op", 1, "saltmarket")]
	var ps: Dictionary = Campaign.mission_params(st, plan)
	var pb: Dictionary = Campaign.mission_params(br, plan)
	var def: Dictionary = Data.mission("permit_office")
	check(int(ps.guards) * 100 + int(ps.extra_pct) < int(pb.guards) * 100 + int(pb.extra_pct), "the same op is lighter on story than on brutal: %s vs %s" % [[ps.guards, ps.extra_pct], [pb.guards, pb.extra_pct]])
	check(int(ps.extra_pct) == int(Campaign.level(def, "story").extra_pct) and str(ps.difficulty) == "story", "and carries its level's chance of one more")
	# The city: story starts richer with two bolt holes and never escalates; brutal starts poorer with none.
	var a: RunState = Campaign.new_run(9, {"difficulty": "story", "tutorial": false})
	var b: RunState = Campaign.new_run(9, {"difficulty": "standard", "tutorial": false})
	var c: RunState = Campaign.new_run(9, {"difficulty": "brutal", "tutorial": false})
	check(a.cash > b.cash and b.cash > c.cash and a.bolt_holes == 2 and b.bolt_holes == 1 and c.bolt_holes == 0, "what you start with")
	check(int(Campaign.diff(a).escalate) == 0 and int(Campaign.diff(c).escalate) < int(Campaign.diff(b).escalate), "how fast they turn the screw")
	# On story You can't die in a fight.
	var d := city(5, {"difficulty": "story"})
	week(d, [act("op", 1, "saltmarket")], {"mission": "permit_office", "success": false, "kills": 0, "defections": 0, "dead": ["You"], "hurt": [], "out": [], "prisoners": 0})
	check(not d.is_over() and not d.operatives[0].dead and int(d.operatives[0].out_weeks) > 0, "story: they carry you out")
	var e := city(5, {"difficulty": "standard"})
	week(e, [act("op", 1, "saltmarket")], {"mission": "permit_office", "success": false, "kills": 0, "defections": 0, "dead": ["You"], "hurt": [], "out": [], "prisoners": 0})
	check(e.is_over() and e.ending == "fallen", "standard: you don't come back")


# ---------- Review round 1 (Codex, Dec 16, 2026, on 68d8ea6) ----------

## A fight that was played is applied exactly once, whatever order the week's jobs were queued in
## (finding 1: a seizure of the Square queued before an operation elsewhere dropped the fight's result).
func test_a_played_fight_is_never_lost_to_the_order_of_the_jobs() -> void:
	var lost := {"mission": "kell_gate", "success": true, "aired": true, "kills": 2, "defections": 1, "subdued": 0,
		"dead": ["Mara"], "hurt": ["Kesh"], "out": ["Ilse"], "you_dead": false, "prisoners": 0, "fled": 0, "radio_used": true, "first_shot": false}
	for order in ["seize_first", "op_first"]:
		var s := city()
		_open_all(s)
		s.act = 3
		var seize := act("seize", 3, "continuity_square")
		var op := act("op", 4, "kell")
		var plan: Array = [seize, op] if order == "seize_first" else [op, seize]
		check(Campaign.validate(s, plan) == "", "%s: the plan is legal (%s)" % [order, Campaign.validate(s, plan)])
		var played := s.missions_played
		Campaign.begin_resolve(s, plan)
		Campaign.finish_resolve(s, plan, lost)
		check(s.missions_played == played + 1 and s.missions_won == 1, "%s: the fight counts, once (%d played)" % [order, s.missions_played - played])
		check("kell_gate" in s.districts.kell.ops_done and int(s.districts.kell.control) < 100, "%s: Kell's operation is done" % order)
		check(s.operatives[1].dead and int(s.operatives[2].out_weeks) > 0, "%s: Mara is dead and Kesh is hurt" % order)
		check(s.kills >= 2 and Campaign.has_ledger(s, "killing") and Campaign.has_ledger(s, "fake_radio") and s.turned >= 1, "%s: the blood, the fake call and the defector are on record" % order)
		check(s.phase == "republic" and Campaign.has_ledger(s, "coup") and s.districts.continuity_square.status == "occupied", "%s: and the Square was still seized" % order)
	# You die in the fight: that is the ending, whatever else was queued, in either order.
	for order in ["seize_first", "op_first"]:
		var s := city()
		_open_all(s)
		s.act = 3
		var seize := act("seize", 3, "continuity_square")
		var op := act("op", 4, "kell")
		var plan: Array = [seize, op] if order == "seize_first" else [op, seize]
		var fatal := lost.duplicate(true)
		fatal["dead"] = ["You"]
		fatal["success"] = false
		Campaign.begin_resolve(s, plan)
		Campaign.finish_resolve(s, plan, fatal)
		check(s.is_over() and s.ending == "fallen" and s.phase == "over", "%s: You died at Kell: the run ends there (%s, %s)" % [order, s.ending, s.phase])
		check(s.districts.continuity_square.status == "regime", "%s: nobody seized anything afterwards" % order)
	# The same holds when nobody hands a result in (the bot plays the fight): it is played and applied once.
	var b := city()
	_open_all(b)
	b.act = 3
	var before := b.missions_played
	Campaign.resolve_week(b, [act("seize", 3, "continuity_square"), act("op", 4, "kell")])
	check(b.missions_played == before + 1, "an unplayed fight queued after a seizure is still fought (%d)" % (b.missions_played - before))


## Taking the Square before it is Ready makes you an occupier, by its operation as much as by force
## (finding 2: winning the march always freed the district, at any support).
func test_the_square_taken_before_it_is_ready_is_an_occupation() -> void:
	var reward := int(Data.mission("the_square").reward.support)
	var early := city()
	_open_all(early)
	early.act = 3
	early.districts.continuity_square.support = Campaign.READY_AT - reward - 1
	week(early, [act("op", 1, "continuity_square")], won("the_square"))
	check(early.phase == "republic" and early.districts.continuity_square.status == "occupied", "one short of Ready: you hold the Square, it isn't free (%s)" % early.districts.continuity_square.status)
	check(Campaign.has_ledger(early, "occupation") and Campaign.has_ledger(early, "coup"), "and the Ledger says occupier, and coup")
	var ready := city()
	_open_all(ready)
	ready.act = 3
	ready.districts.continuity_square.support = Campaign.READY_AT - reward
	week(ready, [act("op", 1, "continuity_square")], won("the_square"))
	check(ready.phase == "republic" and ready.districts.continuity_square.status == "free", "Ready once the march has landed: the Square is free (%s)" % ready.districts.continuity_square.status)
	check(not Campaign.has_ledger(ready, "occupation") and not Campaign.has_ledger(ready, "coup"), "and nothing goes in the Ledger for it")
	check(ready.stability > early.stability, "a Republic that starts from a coup stands on less (%d vs %d)" % [early.stability, ready.stability])
	# At the data's own starting support the march alone is not enough.
	var raw := city()
	_open_all(raw)
	raw.act = 3
	check(int(raw.districts.continuity_square.support) + reward < Campaign.READY_AT, "the Square starts far from Ready: the march alone doesn't make it so")
	check(Campaign.final_op_takes(raw, "continuity_square") == "occupied", "and the planner can say so before the week is ended")
	raw.districts.continuity_square.support = 70
	check(Campaign.final_op_takes(raw, "continuity_square") == "free", "once it is Ready the same question answers free")
	# A lost march takes nothing.
	var fail := city()
	_open_all(fail)
	fail.act = 3
	week(fail, [act("op", 1, "continuity_square")], won("the_square", {"success": false, "aired": false}))
	check(fail.phase == "city" and fail.districts.continuity_square.status == "regime", "a broken march takes nothing")


## Whoever is assigned the operation goes on it, however long the roster (finding 3: with seven ready and the
## seventh assigned, the first six deployed without them).
func test_the_operative_assigned_the_operation_is_always_in_the_squad() -> void:
	var s := city()
	while s.operatives.size() < 10:
		Campaign._add_cast_operative(s)
	check(s.ready_operatives().size() >= 9, "a roster larger than a squad (%d ready)" % s.ready_operatives().size())
	for lead in [8, 9, 6, 1]:
		var p: Dictionary = Campaign.mission_params(s, [act("op", lead, "saltmarket")])
		var ops: Array = (p.squad as Array).map(func(m): return int(m.op))
		check(ops.size() == Campaign.SQUAD_MAX and lead in ops, "operative %d is assigned and deploys (squad %s)" % [lead, ops])
		check(ops[0] == 0 and bool(p.squad[0].is_you), "You still go first when you are free")
		check(ops.size() == ops.reduce(func(acc, o): return acc if o in acc else acc + [o], []).size(), "nobody deploys twice")
		# The fight built from those params fields exactly that squad.
		var b = Battle.create_mission(p)
		var fielded: Array = b.alive_units(Battle.US).map(func(u): return int(u.op))
		check(lead in fielded and fielded.size() == Campaign.SQUAD_MAX, "and the fight itself has them on the map (%s)" % [fielded])
	# You busy elsewhere: the assignee leads the squad.
	var q: Dictionary = Campaign.mission_params(s, [act("op", 9, "saltmarket"), act("lay_low", 0)])
	check(int(q.squad[0].op) == 9 and not (q.squad as Array).any(func(m): return int(m.op) == 0), "with You on another job the assignee leads")
	# People on other jobs stay on them.
	var r: Dictionary = Campaign.mission_params(s, [act("op", 9, "saltmarket"), act("scavenge", 1), act("scavenge", 2)])
	var went: Array = (r.squad as Array).map(func(m): return int(m.op))
	check(not 1 in went and not 2 in went and 9 in went, "anyone given another job doesn't deploy (%s)" % [went])
	# The Rail Yards weeks: the same promise for the Signal Box.
	var y: RunState = Campaign.new_run(21, {"tutorial": false})
	while y.operatives.size() < 9:
		y.operatives.append({"name": "Vol %d" % y.operatives.size(), "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false})
	y.week = 3
	var yp: Dictionary = Campaign.mission_params(y, [{"action": "signal_box", "op": 8, "zone": "", "choice": "quiet"}])
	var yops: Array = (yp.squad as Array).map(func(m): return int(m.op))
	check(8 in yops and yops.size() <= Campaign.SQUAD_MAX, "the Signal Box: the assignee deploys from a long roster too (%s)" % [yops])


# ---------- review round 2 (Codex on 4f148e6d, Dec 18): one played fight, applied once, before any takeover ----------

## A Rail Yards week, week 3, with enough hands for a seizure and a Signal Box op in the same week.
func yards_week3(seed_value := 1) -> RunState:
	var s: RunState = Campaign.new_run(seed_value, {"tutorial": false})
	while s.operatives.size() < 6:
		s.operatives.append({"name": "Vol %d" % s.operatives.size(), "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false})
	s.week = 3
	s.event = {}
	return s


func test_a_yards_seizure_never_erases_the_fight_you_died_in() -> void:
	var outcomes := []
	for order in [["seize", "signal_box"], ["signal_box", "seize"]]:
		var s := yards_week3(1)
		var you_name: String = s.operatives[0].name
		var plan := [act(order[0], 1), act(order[1], 2)]
		check(Campaign.validate(s, plan) == "", "%s then %s is a legal Rail Yards week (%s)" % [order[0], order[1], Campaign.validate(s, plan)])
		var died := {"aired": false, "kills": 1, "defections": 0, "dead": [you_name], "hurt": [], "prisoners": 0}
		Campaign.resolve_week(s, plan, died)
		outcomes.append({"you_dead": bool(s.operatives[0].dead), "ending": s.ending, "phase": s.phase, "kills": s.kills})
		check(bool(s.operatives[0].dead) == bool(Campaign.diff(s).you_die), "%s then %s: your death in the fight stands (dead %s, ending '%s')" % [order[0], order[1], s.operatives[0].dead, s.ending])
	check(outcomes[0] == outcomes[1], "the order the jobs were queued in doesn't change the week (%s vs %s)" % [outcomes[0], outcomes[1]])


func test_one_signal_box_fight_counts_once() -> void:
	var s := yards_week3(2)
	var three := [act("signal_box", 0), act("signal_box", 1), act("signal_box", 2)]
	check(Campaign.validate(s, three) != "", "three Signal Box jobs in one week are refused")
	check(Campaign.validate(s, [act("signal_box", 0), act("signal_box", 1)]) != "", "two are refused too")
	check(Campaign.validate(s, [act("signal_box", 0), act("scavenge", 1)]) == "", "one op plus other work is still fine")
	# Defensive: even if such a plan reached the resolver, the one fight lands once.
	var r := {"aired": true, "kills": 1, "defections": 0, "dead": [], "hurt": [], "prisoners": 1}
	Rules.finish_resolve(s, three, r)
	check(s.kills == 1 and s.prisoners == 1, "one fight's result applied once (kills %d, prisoners %d)" % [s.kills, s.prisoners])


func test_one_takeover_per_district_a_week() -> void:
	var s := city(8)
	var zone := ""
	for id in Campaign.targets(s, "seize"):
		if id != "continuity_square":
			zone = id
			break
	check(zone != "", "a district to fight over")
	s.districts[zone].support = Campaign.READY_AT + 5
	s.districts[zone].control = 0
	check(zone in Campaign.targets(s, "rally"), "%s is ready for a rally" % zone)
	for pair in [["seize", "rally"], ["rally", "seize"], ["seize", "seize"], ["rally", "rally"]]:
		var plan := [act(pair[0], 0, zone), act(pair[1], 1, zone)]
		check(Campaign.validate(s, plan) != "", "%s then %s on one district in one week is refused" % pair)
	# Different districts, or an operation and a rally on the same one, stay legal.
	var ops_zone := ""
	for id in Campaign.targets(s, "op"):
		ops_zone = id
		break
	check(ops_zone != "", "a district with an operation to run")
	s.districts[ops_zone].support = Campaign.READY_AT + 5
	s.districts[ops_zone].control = 0
	var err := Campaign.validate(s, [act("op", 0, ops_zone), act("rally", 1, ops_zone)])
	check(err == "", "an operation then a rally in %s is still a legal week (%s)" % [ops_zone, err])
	# Defensive: a district that has already changed hands this week is not taken again.
	var kills0 := s.kills
	var occ0 := int(s.flags.get("occupied_n", 0))
	Campaign.finish_resolve(s, [act("seize", 0, zone), act("rally", 1, zone), act("seize", 2, zone)], {})
	check(s.districts[zone].status == "occupied", "the first takeover stands (%s)" % s.districts[zone].status)
	check(s.kills == kills0 + 2 and int(s.flags.get("occupied_n", 0)) == occ0 + 1,
		"one seizure's dead and one occupation counted (kills +%d, occupations +%d)" % [s.kills - kills0, int(s.flags.get("occupied_n", 0)) - occ0])


# ---------- The first fight (review, Dec 22, 2026) ----------

## A new Standard game sends You, Mara and Kesh into the Signal Box in week 2. The squad bot loses You in about two
## of three of those fights, and You dying ends a Standard run. So the lesson fight wounds, and never kills.
func first_fight(difficulty: String, seed_value := 1, tutorial := true) -> RunState:
	var s: RunState = Campaign.new_run(seed_value, {"difficulty": difficulty, "tutorial": tutorial})
	Campaign.resolve_week(s, [])
	s.event = {}
	return s


func test_the_first_fight_wounds_and_never_kills() -> void:
	var lost := 0
	for i in range(12):
		var s := first_fight("standard", 300 + i)
		check(s.week == 2 and s.phase == "yards" and s.missions_played == 0, "a new game, week 2")
		var before: int = s.operatives.size()
		Campaign.resolve_week(s, [act("signal_box", 1)])   # no result passed in: the squad bot fights it on the real rules
		check(s.missions_played == 1, "the fight was fought")
		check(not s.is_over(), "seed %d: losing the first fight doesn't end the run (%s)" % [s.run_seed, s.ending])
		check(s.operatives.size() >= before and s.operatives.all(func(o): return not o.dead), "seed %d: nobody dies in it" % s.run_seed)
		if int(s.operatives[0].out_weeks) > 0:
			lost += 1
			check(s.ready_operatives().size() < 3 and s.week == 3, "seed %d: whoever went down sits out week 3" % s.run_seed)
			check(s.report.any(func(l): return str(l).begins_with("You were carried out")), "seed %d: the report says so" % s.run_seed)
			if s.ready_operatives().is_empty():
				Campaign.resolve_week(s, [])   # a week with nobody to send still ends
				s.event = {}
				check(not s.is_over() and s.week == 4 and s.ready_operatives().size() >= 3, "seed %d: and they are back in week 4" % s.run_seed)
	check(lost >= 4, "these seeds really do lose You (%d of 12)" % lost)


func test_only_the_first_lesson_fight_is_spared() -> void:
	var s := first_fight("standard")
	var plan := [act("signal_box", 1)]
	check(bool(Campaign.mission_params(s, plan).get("rescue", false)), "standard: the first fight of a new game")
	s.missions_played = 1
	check(not bool(Campaign.mission_params(s, plan).get("rescue", false)), "the second one kills")
	check(bool(Campaign.mission_params(first_fight("story"), plan).get("rescue", false)), "story: spared too")
	check(not bool(Campaign.mission_params(first_fight("brutal"), plan).get("rescue", false)), "brutal: never")
	# The regime's eyes on the depot add guards from the second fight on (week 3 teaches them), not to the lesson.
	var def: Dictionary = Data.mission("signal_box")
	for level in ["story", "standard", "brutal"]:
		var w := first_fight(level)
		w.zones.depot.attention = 3
		var own := int(Campaign.level(def, level).guards)
		var first := int(Campaign.mission_params(w, plan).guards)
		check(first == (mini(own + 3, 8) if level == "brutal" else own), "%s: three eyes on the depot, first fight: %d guards (the mission's own: %d)" % [level, first, own])
		w.missions_played = 1
		check(int(Campaign.mission_params(w, plan).guards) == mini(own + 3, 8), "%s: and they all turn up for the second" % level)
	check(not bool(Campaign.mission_params(first_fight("standard", 1, false), plan).get("rescue", false)), "a run without the lessons: never")
	var c := city()
	c.missions_played = 0
	check(not bool(Campaign.mission_params(c, [act("op", 0, "saltmarket")]).get("rescue", false)), "the city: never")


func test_a_rescued_squad_is_hurt_not_dead_and_the_dice_do_not_move() -> void:
	var base := {"mission": "signal_box", "guards": 4, "legitimacy": 0, "seed": 0, "squad": [
		{"name": "You", "op": 0, "is_you": true, "cls": "talker"}, {"name": "Mara", "op": 1, "is_you": false, "cls": "medic"},
		{"name": "Kesh", "op": 2, "is_you": false, "cls": "scout"}]}
	var bot = load("res://scripts/tactics/mission_bot.gd")
	var moved := 0
	for i in range(12):
		var a := base.duplicate(true)
		a.seed = 900 + i * 13
		var b := a.duplicate(true)
		b["rescue"] = true
		var x: Dictionary = bot.play(a, false).mission_result()
		var fight = bot.play(b, false)
		var y: Dictionary = fight.mission_result()
		check(y.dead.is_empty() and not y.you_dead, "seed %d: nobody is dead" % a.seed)
		check(y.out == x.out and y.aired == x.aired and y.turns == x.turns and y.hurt.size() == x.hurt.size() + x.dead.size(), "seed %d: the same fight, the dead are the hurt" % a.seed)
		check(bool(y.rescued) == (not x.dead.is_empty()), "seed %d: it says whether anyone needed it" % a.seed)
		moved += x.dead.size()
		var again = Battle.from_dict(fight.to_dict())
		check(again.mission_result() == y, "seed %d: a saved and resumed fight keeps it" % a.seed)
	check(moved > 0, "and some of these fights do kill without it (%d)" % moved)


# ---------- The painted yard (Dec 22, 2026; docs/painted-look.md) ----------

const PaintedYard = preload("res://scripts/painted/painted_yard.gd")


func test_the_painted_yards_were_built_on_the_maps_the_rules_use() -> void:
	var missions := Data.rows("missions", "missions")
	check(missions.size() == 12 and PaintedYard.PLACES.size() == 12, "all twelve fights have a painted yard")
	for mission in missions:
		var id := str(mission.id)
		check(PaintedYard.covers(id) and PaintedYard.probes(id).map == mission.map, "%s: same map. If a crate moves in missions.json, rebuild the yard (tools/painted, pack.gd)" % id)
	# The light people stand in comes from the same bake: bright under the south lamp, dark behind the crates.
	check(PaintedYard.reach(Vector3(-2.7, 0, 1.7)).x > 0.4, "the south lamp reaches the tracks (%.2f)" % PaintedYard.reach(Vector3(-2.7, 0, 1.7)).x)
	check(PaintedYard.reach(Vector3(5.0, 0, 3.0)).x < 0.3, "and not the far corner (%.2f)" % PaintedYard.reach(Vector3(5.0, 0, 3.0)).x)


func test_the_painted_yards_stay_light_enough_for_an_old_phone() -> void:
	# docs/painted-look.md: what stands still, whole yard. The cast comes on top. The march is part of its yard.
	for id in PaintedYard.PLACES:
		for row in [["high", 60000], ["low", 26000]]:
			var tris := 0
			for part in ["yard", "march"]:
				var path := "res://assets/painted/%s/%s_%s.res" % [PaintedYard.PLACES[id].dir, part, row[0]]
				if part == "march" and not ResourceLoader.exists(path):
					continue
				var m: ArrayMesh = load(path)
				tris += m.surface_get_array_index_len(0) / 3
				check(m.get_surface_count() == 1, "%s %s %s is one draw" % [id, part, row[0]])
			check(tris <= row[1], "%s %s: %d triangles, at most %d" % [id, row[0], tris, row[1]])


func test_the_fox_only_shows_where_its_wall_stands() -> void:
	for d in Data.rows("missions", "missions"):
		var b = Battle.create_mission({"mission": d.id, "guards": 4, "legitimacy": 1, "seed": 5, "squad": [{"name": "You", "op": 0, "is_you": true}]})
		for i in Battle.FOX_WALLS.size():
			b.fox = Vector2i(-1, -1)
			b.place_fox(i)
			if b.fox.x >= 0:
				check(b.tile(b.fox) == Battle.FULL and b.tile(b.fox + Vector2i(1, 0)) == Battle.FULL and b.tile(b.fox + Vector2i(0, 1)) == Battle.FLOOR, "%s: the fox is on a wall somebody can see (%s)" % [d.id, b.fox])
			elif d.id == "signal_box":
				check(false, "the Signal Box has all its fox walls (%d)" % i)


## Vig, Dec 25: for one frame, as police walked in, black shapes covered the Customs Gate. What people hold is drawn as one batch, and the
## batch made itself a new buffer each time somebody joined.
func test_reinforcements_do_not_remake_what_people_hold() -> void:
	var world := Node3D.new()
	var yard = PaintedYard.new()
	yard.build(world, true, "customs_shed")
	var room: int = yard.hand_batch.instance_count
	for i in 30:
		var held := MeshInstance3D.new()
		held.mesh = BoxMesh.new()
		world.add_child(held)
		yard.hand_parts.append(held)
		yard._sync_hands()
		check(yard.hand_batch.instance_count == room, "%d things held: still the same buffer (%d)" % [i + 1, yard.hand_batch.instance_count])
	world.free()


func test_the_painted_cast_is_light_and_brings_no_heavy_pictures() -> void:
	for who in ["duff", "mara", "kesh", "teodor", "guard"]:
		for row in [["high", 9500], ["low", 3800], ["shadow", 2400]]:
			var m: ArrayMesh = load("res://assets/painted/cast/%s_%s.res" % [who, row[0]])
			var tris := m.surface_get_array_index_len(0) / 3
			check(tris <= row[1], "%s %s: %d triangles, at most %d (tools/painted/cast.py)" % [who, row[0], tris, row[1]])
		var deps := ResourceLoader.get_dependencies("res://assets/painted/cast/%s.scn" % who)
		check(deps.is_empty(), "%s.scn pulls in nothing else, above all not the 2K Meshy pictures: %s" % [who, deps])


## The phone app and the browser copy leave out the old comic street and the models it used. That's only safe while every
## fight has a painted yard (the test above counts them), and the clips the painted people move with still go in.
func test_the_old_street_stays_home_and_no_fight_needs_it() -> void:
	var cfg := ConfigFile.new()
	check(cfg.load("res://export_presets.cfg") == OK, "export presets load")
	for p in ["preset.0", "preset.1"]:
		var out: PackedStringArray = str(cfg.get_value(p, "exclude_filter", "")).split(",", false)
		var left_out := func(path: String) -> bool:
			for f in out:
				if path.trim_prefix("res://").match(f.strip_edges()):
					return true
			return false
		check(left_out.call("res://assets/polyhaven/hdri/night.hdr"), "%s: the old street stays home" % p)
		check(left_out.call("res://assets/characters/meshy/guard.glb"), "%s: so do the heavy models" % p)
		for clip in load("res://scripts/render_test.gd").MESHY_CLIPS:
			check(not left_out.call("res://assets/characters/meshy/clips/%s.res" % clip), "%s: ships the %s clip" % [p, clip])
		for kind in ["duff", "mara", "kesh", "teodor", "guard"]:
			check(not left_out.call(PaintedYard.CAST + kind + ".scn"), "%s: ships painted %s" % [p, kind])



func test_painted_shaders_say_what_their_colours_mean() -> void:
	# Android's renderer works in linear light, the browser's doesn't. A shader that skips paint() looks right in one only.
	for f in DirAccess.get_files_at("res://shaders/painted"):
		if f.ends_with(".gdshader"):
			var code := FileAccess.get_file_as_string("res://shaders/painted/" + f)
			check((code.contains("ALBEDO = paint(") or code.contains("ALBEDO = beam(")) and not code.contains("source_color"), "%s goes through paint(), with no source_color" % f)


## A browser has no system fonts, so a sign the lettering lacks shows as a box ("LIVE" and "ON AIR" on the week's report,
## Dec 22). Every sign the screens use has to be in the lettering or in the symbols it borrows from.
func test_every_sign_has_a_letter_in_a_browser() -> void:
	load("res://scripts/fonts.gd").lend()
	for path in ["res://assets/fonts/Anton-Regular.ttf", "res://assets/fonts/SpecialElite-Regular.ttf"]:
		var f: Font = load(path)
		for sign in "●▶▼▲✕✦◎♥♡⚐":
			var drawn: bool = f.has_char(sign.unicode_at(0)) or f.fallbacks.any(func(b): return b.has_char(sign.unicode_at(0)))
			check(drawn, "%s can draw %s" % [path.get_file(), sign])


func test_a_guards_torch_stops_at_a_container() -> void:
	var open_ground := PaintedYard.beam(Vector3.ZERO, 0.0, 2.6, deg_to_rad(80), func(_w: Vector3) -> bool: return true)
	var walled := PaintedYard.beam(Vector3.ZERO, 0.0, 2.6, deg_to_rad(80), func(w: Vector3) -> bool: return w.z > -1.0)
	check(open_ground.get_aabb().position.z < -2.4 and open_ground.get_aabb().end.z < 0.05, "it lies in front of him, not behind (%s)" % open_ground.get_aabb())
	check(walled.get_aabb().position.z > -1.2, "a container a metre ahead cuts it off (%s)" % walled.get_aabb())


## Dec 22, 2026 (Duff: "Build all twelve"): every district has a page of its own. Its inks, its layout, both pictures, its
## place on the map and its lines; and every job the rules offer there is somewhere on that page, once.
func test_every_district_has_its_own_page() -> void:
	var Palette = load("res://scripts/ui/district_palette.gd")
	var Looks = load("res://scripts/ui/district_looks.gd")
	var Page = load("res://scripts/ui/district_page.gd")
	var words: Dictionary = Data.table("district_words")
	var accents := {}
	for d in Data.districts():
		check(Palette.PALETTE.has(d.id) and Looks.FOCUS.has(d.id) and Page.PLATES.has(d.id), "%s has inks, a layout and a place on the map" % d.id)
		check(Looks.get_script_method_list().any(func(m): return m.name == d.id), "%s is drawn by its own function" % d.id)
		for state in ["theirs", "free"]:
			check(ResourceLoader.exists("res://assets/ui/districts/%s_%s.webp" % [d.id, state]), "%s has its %s picture" % [d.id, state])
		for a in ["aid", "expose", "listen", "recruit", "op"]:
			check(str(words.get(d.id, {}).get(a, "")) != "", "%s has a line for %s" % [d.id, a])
		accents[Palette.PALETTE[d.id].accent] = true
	check(accents.size() == 12, "no two districts share a colour (%d)" % accents.size())


## What the page's script needs from the screen it sits on, for asking it which jobs a place offers.
class PageHost:
	var s
	var plan := {}
	var zone := "dorms"
	func in_yards() -> bool: return s.phase == "yards"
	func cost_of(a: String) -> Dictionary: return Rules.ACTIONS.get(a, {}) if in_yards() else Campaign.ACTIONS.get(a, {})


func test_every_job_is_on_a_page() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	var g := PageHost.new()
	g.s = city()
	g.s.act = 2
	for id in g.s.districts:
		var d: Dictionary = g.s.districts[id]
		d.open = true
		d.status = "regime"
		d.support = 70
		d.certainty = 2
	while g.s.ready_operatives().size() < 6:
		Campaign._add_cast_operative(g.s)
	g.s.bolt_holes = 0
	for spec in [["brisa", "met"], ["juno", "unmet"]]:
		Campaign.rec(g.s, spec[0])["state"] = spec[1]
	Campaign._joins(g.s, "corvina", "lie", "high")   # owed the truth, and uneasy
	Campaign.rec(g.s, "corvina")["lied"] = true
	Campaign.strain(g.s, "corvina", 2)
	var seen := {}
	for id in [""] + g.s.districts.keys():
		var here := {}
		for j in Page.jobs_here(g, id):
			check(not here.has(j.key), "%s offers %s once" % [id, j.key])
			here[j.key] = true
			seen[[j.action, j.zone, j.person]] = true
			check(not str(j.title).contains("%") and j.title != "", "%s: %s has a name" % [id, j.key])
	for a in Campaign.available_actions(g.s):
		if Campaign.ACTIONS[a].zone:
			for z in Campaign.targets(g.s, a):
				check(seen.has([a, z, ""]), "%s can be given in %s" % [a, z])
		elif Campaign.ACTIONS[a].get("who", false):
			for w in (Campaign.meetable(g.s) if a == "meet" else Campaign.confessable(g.s)):
				check(seen.has([a, "", w]), "%s %s is on a page" % [a, w])
		else:
			check(seen.has([a, "", ""]), "%s can be given from the map" % a)
	g.s = Campaign.new_run(3, {"tutorial": false})
	g.s.week = 4
	g.s.teodor.state = "ally"
	g.s.teodor.loyalty = "high"
	g.s.teodor.lied = true
	var yards: Array = Page.jobs_here(g, "rail_yards").map(func(j): return j.action)
	for a in Campaign.available_actions(g.s):
		check(a in yards, "the Rail Yards page offers %s" % a)


## What the Rail Yards rally's own words say, next to what the rules then do (Codex, Dec 22: the page said "this place
## is free" when the rally would be gassed, or would leave you an occupier).
func test_yards_rally_says_what_it_would_do() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	var g := PageHost.new()
	for case in [[0, false, false, 0, "", "crushed"], [0, true, false, 2, "", "crushed"], [0, true, false, 3, "district_turns", "go free"],
			[0, true, true, 0, "yards_silent", "go free"], [3, true, true, 9, "occupiers", "by force"], [0, false, true, 9, "", "crushed"]]:
		g.s = Campaign.new_run(3, {"tutorial": false})
		g.s.week = 3
		g.s.zones.dorms.sentiment = 100
		g.s.zones.depot.sentiment = 100
		g.s.kills = case[0]
		g.s.broadcast_aired = case[1]
		g.s.teodor.strike_used = case[2]
		g.s.legitimacy = case[3]
		var j: Dictionary = Page.jobs_here(g, "rail_yards").filter(func(x): return x.action == "rally")[0]
		check(str(j.fx).contains(case[5]), "%s: the rally says it's %s (%s)" % [case, case[5], j.fx])
		Rules._rally(g.s)
		check(g.s.ending == case[4], "%s: and that is what happens (%s)" % [case, g.s.ending])


func test_no_job_shows_a_blank_name() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	var g := PageHost.new()
	g.s = Campaign.new_run(3, {"tutorial": false})
	g.s.week = 4
	g.s.teodor.state = "ally"
	g.s.teodor.loyalty = "high"
	g.s.teodor.lied = true
	for j in Page.jobs_here(g, "rail_yards"):
		check(not (str(j.title) + str(j.say) + str(j.fx) + str(j.note)).contains("%s"), "%s reads as a sentence: %s" % [j.key, j.title])
	check(Page.jobs_here(g, "rail_yards").any(func(j): return j.title == "Tell Teodor the truth"), "the yards' confession names Teodor")


## "Not enough" is only true when the rules would refuse everyone (Codex, Dec 22: Mara, already feeding one place with
## the last supplies, could be moved to feed another, and the page said there wasn't enough).
func test_not_enough_agrees_with_the_rules() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	var g := PageHost.new()
	for left in [0, 1, 2, 3, 4]:
		for plan in [{}, {1: act("aid", 1, "saltmarket")}, {1: act("listen", 1, "saltmarket")},
				{1: act("aid", 1, "saltmarket"), 2: act("aid", 2, "lantern_row")}]:
			g.s = city()
			g.s.supplies = left
			g.s.cash = 9
			g.plan = plan
			if Campaign.validate(g.s, plan.values()) != "":
				continue
			var j: Dictionary = Page.jobs_here(g, "lantern_row").filter(func(x): return x.action == "aid")[0]
			var could := []
			for op in g.s.ready_operatives():
				if op in j.ops:
					continue
				var trial: Dictionary = plan.duplicate()
				trial[op] = act("aid", op, "lantern_row")
				if Campaign.validate(g.s, trial.values()) == "":
					could.append(op)
			var anyone: int = g.s.ready_operatives().size() - j.ops.size()
			var at := "%d supplies, %s" % [left, plan.values().map(func(p): return "%s %s" % [p.action, p.zone])]
			if j.short_of == "":
				check(could.size() == anyone, "%s: no warning, and anyone can go (%s)" % [at, could])
			else:
				check(could == j.movers, "%s: a warning, and only %s can go (the page says %s)" % [at, could, j.movers])


func test_painted_mark_batch_tracks_motion_and_visibility() -> void:
	const Marks = preload("res://scripts/tactics/ground_marks.gd")
	var parent := Node3D.new()
	var batch := Marks.Batch.new()
	batch.output = Marks.node(parent, 0.5)
	var a := Marks.node(parent, 0.5)
	var b := Marks.node(parent, 0.5)
	a.mesh = Marks.ring(Color.RED, false, true, 14)
	b.mesh = Marks.ring(Color.BLUE, true, false, 14)
	var pieces := {0: [a], 1: [b]}
	batch.update(pieces)
	var first := batch.output.mesh
	check(first.get_surface_count() == 1 and first.surface_get_array_len(0) == 171, "both rings and a facing wedge in one surface")
	batch.update(pieces)
	check(first == batch.output.mesh, "stationary marks keep the existing mesh")
	b.position.x = 3.0
	a.visible = false
	batch.update(pieces)
	check(batch.output.mesh.surface_get_array_len(0) == 87 and batch.output.mesh.get_aabb().position.x > 2.5, "only the moved visible ring remains")
	b.visible = false
	batch.update(pieces)
	check(not batch.output.visible, "no stale rings when the last unit leaves")
	parent.free()


func test_teodor_walkout_uses_betrayed_portrait_in_both_lights() -> void:
	var s := coalition()
	var game = load("res://scripts/ui/game.gd").new()
	game.s = s
	check(game._portrait_for("TEODOR").ends_with("teodor_resolved_cold.png"), "trusted ally before the walkout")
	var before := Story.recruits_before(s)
	Campaign.strain(s, "teodor", Campaign.STRAIN_WALKS)
	week(s, [])
	check("teodor_walked" in Story.city_post_beats(before, s, []), "Teodor speaks as he leaves")
	for tone in ["cold", "warm"]:
		if tone == "warm":
			for d in s.districts.values():
				d.status = "free"
		var path := "res://assets/portraits/teodor_betrayed_%s.png" % tone
		check(ResourceLoader.exists(path) and game._portrait_for("TEODOR") == path, "walkout portrait in %s light" % tone)
	game.free()


func test_teodor_honest_talk_counts_city_aid_after_the_yards() -> void:
	var s := city()
	var meet := [act("meet", 0, "", "", "teodor")]
	week(s, meet)
	var node: String = Story.city_pre_scenes(s, meet)[0].node
	var who := Story.who_of(node)
	for n in [1, 2]:
		var aid := [act("aid", 0, "rail_yards")]
		check(Campaign.validate(s, aid) == "", "the city can send aid to the Rail Yards")
		week(s, aid)
		check(s.districts.rail_yards.aid_runs == n and s.zones.depot.aid_runs == 0, "only district aid advances")
		var scene := play_scene(node, Story.context_for(s, who))
		check(scene[1].choice == "honest", "the honest choice is unchanged")
		check(scene[2].contains("The flour came twice.") == Campaign.trust_ok(s, "teodor"), "Teodor responds to %d city aid runs" % n)
		meet[0].choice = scene[1].choice
	week(s, meet)
	check(s.teodor.state == "ally" and s.teodor.path == "trust", "the two deliveries earned his trust")
	var yards := Campaign.new_run(5)
	yards.zones.depot.aid_runs = 2
	check(play_scene("talk", Story.context_for(yards, who))[2].contains("The flour came twice."), "opening weeks still use depot aid")


func test_teodor_reply_waits_only_for_earlier_city_aid() -> void:
	var s := city()
	s.teodor.state = "met"
	s.districts.rail_yards.aid_runs = 1
	var aid := act("aid", 0, "rail_yards")
	var meet := act("meet", 1, "", "", "teodor")
	check(Story.waiting_meeting(s, [meet, aid]).is_empty(), "later deliveries cannot affect this reply")
	check(Story.waiting_meeting(s, [act("aid", 0, "saltmarket"), meet]).is_empty(), "another district cannot earn his trust")
	var ctx := Story.context_for(s, Story.who_of("talk"))
	ctx.wait_for_aid = Story.waiting_meeting(s, [aid, meet]) == meet
	var talk := play_scene("talk", ctx)
	check(talk[1].choice == "honest" and talk[2].contains("We want the yards back."), "the player still makes the honest offer")
	for reply in ["honest_yes", "honest_no"]:
		var lines: String = play_scene(reply, ctx)[2]
		check(not lines.is_empty() and not talk[2].contains(lines), "the answer waits for the result: " + reply)
	s.districts.rail_yards.aid_runs = 2
	check(Story.waiting_meeting(s, [aid, meet]).is_empty(), "earned trust needs no delay")


func test_teodor_waits_for_ordered_aid_across_an_operation() -> void:
	var s := city(2, {"difficulty": "story"})
	s.week = 9
	s.teodor.state = "met"
	s.districts.rail_yards.aid_runs = 1
	var aid := act("aid", 2, "rail_yards")
	var meet := act("meet", 1, "", "", "teodor")
	var op := act("op", 3, "saltmarket")
	check(Campaign.validate(s, [aid, meet, op]) == "", "week 9 can include aid, the visit and Permit Office")
	check(Story.waiting_meeting(s, [aid, meet, op]) == meet, "the operation must not force a premature reply")
	check(Story.waiting_meeting(s, [meet, aid, op]).is_empty(), "later aid does not defer the answer")


func test_saved_teodor_queue_is_a_single_ordered_reply() -> void:
	var s := city()
	s.teodor.state = "met"
	check(Story.valid_reply(s, {"nodes": ["honest_no"], "line": 3}), "last refusal line can resume")
	s.ending = "fallen"
	check(not Story.valid_reply(s, {"nodes": ["honest_no"], "line": 0}), "fatal operation never reached the meeting")
	s.ending = ""
	Campaign._joins(s, "teodor", "trust", "high")
	var queue := ["honest_yes", "joined_trust"]
	check(Story.valid_reply(s, {"nodes": queue, "line": 0}), "acceptance leads to the joining scene")
	for bad in [null, {}, {"nodes": queue, "line": -1}, {"nodes": queue, "line": 4}, {"nodes": queue, "line": "0"}]:
		check(not Story.valid_reply(s, bad), "invalid reply position or structure")
	for tail in ["honest_yes", "honest_no", "joined_trust", "talk", "kell_open", null, 7, {}, []]:
		check(not Story.valid_reply(s, {"nodes": queue + [tail], "line": 0}), "reject invalid tail before playing any line")
	Campaign._joins(s, "brisa", "trust", "high")
	s.flags.scene_kell_open = true
	var beats := queue + ["brisa_joined_trust", "kell_open"]
	check(Story.valid_reply(s, {"nodes": beats, "line": 1}), "preserve the other recruit and district scene")


func test_square_takeover_only_answers_an_executed_meeting() -> void:
	for order in ["win", "before", "after"]:
		var s := city(2)
		_open_all(s)
		s.act = 3
		s.teodor.state = "met"
		s.districts.rail_yards.aid_runs = 1
		var aid := act("aid", 2, "rail_yards")
		var meet := act("meet", 1, "", "honest", "teodor")
		var square := act("op" if order == "win" else "seize", 3, "continuity_square")
		var plan := [square, aid, meet] if order == "before" else [aid, meet, square]
		week(s, plan, won("the_square") if order == "win" else {})
		check(s.phase == "republic", "the Square fell")
		check(Story.teodor_answer(s) == ("honest_yes" if order == "after" else ""), "answer only after the meeting: " + order)


func test_saved_walkout_cannot_be_replayed_as_a_different_loss() -> void:
	var s := city()
	s.teodor.state = "met"
	Campaign._joins(s, "brisa", "trust", "high")
	Campaign.strain(s, "brisa", Campaign.STRAIN_WALKS)
	Campaign._coalition_strain(s)
	for beat in ["walked", "betrayal", "found_out", "confess_left"]:
		var pending := {"nodes": ["honest_no", "brisa_" + beat], "line": 0}
		check(Story.valid_reply(s, pending) == (beat == "walked"), "only the recorded walkout can replay: " + beat)


func test_named_cast_uses_full_colour_portraits_in_dialogue_and_endings() -> void:
	var game = load("res://scripts/ui/game.gd").new()
	game.s = city()
	var own := 0
	for c in Data.cast():
		if not c.get("kind", "") in ["key", "cast"] or c.id == "teodor":
			continue
		var path := "res://assets/portraits/%s_cold.png" % c.id
		var who := str(c.get("short", c.name))
		var speaker := who.to_upper()
		check(ResourceLoader.exists(path) and Story.portrait(speaker) == path, "cast portrait for " + who)
		check(game._portrait_for(speaker) == path and game.face_of(who) == path, "both frames for " + who)
		check(game._tint_for(speaker) == Color.WHITE and game._tint_for(who) == Color.WHITE, "full colour for " + who)
		check(ResourceLoader.exists("res://assets/ui/districts/faces/%s_cold.png" % c.id), "a printed face in the city for " + who)
		var named: String = Text.SPEAKERS.get(speaker, speaker.capitalize())   # the way the transcript prints it: Pryce-Hall lost his hyphen
		check(named == who or named.ends_with(" " + who), "%s is written %s" % [who, named])
		own += 1
	check(own == 13, "all thirteen (%d)" % own)
	game.free()


func test_saved_gate_four_and_report_positions() -> void:
	var s := city()
	Campaign._joins(s, "teodor", "trust", "high")
	var nodes := ["honest_yes", "joined_trust"]
	for line in 6:
		check(Story.valid_reply(s, {"nodes": nodes, "scene": 1, "line": line}), "Gate 4 line %d" % line)
	check(Story.valid_reply(s, {"nodes": nodes, "scene": 2, "line": 0}), "report before dismissal")
	for pos in [[-1, 0], [3, 0], [1, -1], [1, 6], [2, 1], [null, 0], ["1", 0], [true, 0], [1, "2"]]:
		check(not Story.valid_reply(s, {"nodes": nodes, "scene": pos[0], "line": pos[1]}), "reject invalid cursor")
	for scene in [1, 2, 3]:
		check(not Story.valid_reply(s, {"nodes": nodes + ["honest_no"], "scene": scene, "line": 0}), "validate even a completed queue")
	s.flags.scene_kell_open = true
	check(Story.valid_reply(s, {"nodes": nodes + ["kell_open"], "scene": 2, "line": 6}), "Kell branch with Teodor")


## In a fight Ilse, Renata and Yusra all wore Mara's face, and Dov and Oren Teodor's: everybody with a portrait has their own.
func test_everyone_wears_their_own_face_in_a_fight() -> void:
	var t = load("res://scripts/tactics/tactical.gd").new()
	var seen := {}
	for c in Data.cast():
		if not c.get("kind", "") in ["key", "cast"] or c.id == "teodor":
			continue
		var u := Battle.Unit.new()
		u.side = Battle.US
		u.name = str(c.get("short", c.name))
		var f: Array = t._cast_face(u)
		check(not seen.has(f[0]), "%s looks like %s" % [u.name, seen.get(f[0], "")])
		seen[f[0]] = u.name
		check(ResourceLoader.exists(FightHud.FACE % f[0]) and f[1] == Color.WHITE, "%s's own colours" % u.name)
	check(seen.size() == 13, "all thirteen (%d)" % seen.size())
	t.free()


## And their own body: thirteen recruits walked round as Mara, Kesh, Teodor or You with a tint.
func test_every_recruit_has_a_body_of_their_own() -> void:
	var t = load("res://scripts/tactics/tactical.gd").new()
	var many := 0
	for c in Data.cast():
		if c.id in ["you", "mara", "kesh", "teodor"]:
			continue
		var u := Battle.Unit.new()
		u.side = Battle.US
		u.name = c.name
		check(t._cast_look(u) == c.id, "%s's own skin and clothes" % c.name)
		check(ResourceLoader.exists("res://assets/painted/cast/%s_low.png" % c.id), "%s on GRAPHICS LOW" % c.name)
		u.defected = true
		check(t._cast_look(u) == "", "a guard who came over is nobody's double")
		many += 1
	check(many == 13, "thirteen recruits (%d)" % many)
	t.free()


## The city's YOUR PEOPLE list: an inked face for everyone with a portrait, not a letter (tools/districts/faces.py).
func test_everyone_with_a_portrait_has_an_inked_face_on_the_city() -> void:
	for c in Data.cast():
		var p := str(c.get("portrait", ""))
		check(p != "" and ResourceLoader.exists("res://assets/ui/districts/faces/%s.png" % p.get_file().get_basename()), "%s has an inked face" % c.name)


## A body's picture only fits the body it was painted for (Codex, PR #62: Oren wore Teodor's on Duff's).
func test_every_painted_body_is_on_the_body_it_was_painted_for() -> void:
	var tool := FileAccess.get_file_as_string("res://tools/painted/people.py")
	var row := RegEx.create_from_string("\"(\\w+)\":\\s+dict\\(body=\"(\\w+)\"")
	var seen := 0
	for m in row.search_all(tool):
		var c: Dictionary = Data.cast().filter(func(x): return x.id == m.get_string(1))[0]
		check(c.model == m.get_string(2), "%s is painted for %s's body and stands in %s's" % [c.name, m.get_string(2), c.model])
		seen += 1
	check(seen == 13, "all thirteen (%d)" % seen)
