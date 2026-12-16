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
				check(fx in ["cash", "supplies", "parts", "legitimacy", "heat", "stability", "corruption", "support_all",
					"support_home", "ledger", "promise", "deal"], "event %s uses a known effect (%s)" % [e.id, fx])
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
	# The Square: winning its operation is the takeover.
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
	check(seen_articles == 7 and seen_remnants == 3, "7 articles, 3 visits from the old order (%d, %d)" % [seen_articles, seen_remnants])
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
	for id in ["blackmail", "lie", "fabricate", "secrecy", "knife", "strings"]:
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
