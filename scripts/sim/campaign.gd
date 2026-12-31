extends RefCounted
## The whole game (NOOT M1, Dec 15, 2026): Port Varga's twelve districts, three acts, the Ledger,
## foreign powers, the constitution and the endings, as pure functions over a RunState.
## No scenes, no UI, deterministic for a seed, so the playthrough bot and the tests drive it headless.
##
## The first weeks are the Rail Yards exactly as scripts/sim/rules.gd plays them (phase "yards").
## When those weeks end, the same run carries on across the city (phase "city"): the same kind of
## week (plan, resolve, the regime answers), over districts instead of two zones. Taking Continuity
## Square opens phase "republic": seven articles, then the ending the Ledger and Corruption earned.
##
## A city plan entry: {"action", "op", "zone" (a district id), "who" (a key recruit id), "choice"}.
## Content (districts, missions, cast, powers, articles, endings, events) is data: data/*.json.

const RunState = preload("res://scripts/sim/run_state.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const Data = preload("res://scripts/sim/data.gd")

const MAX_WEEK := 72           # the regime outlasts you after this: "The Window Closes"
const READY_AT := 61
const MAX_OPERATIVES := 12
const SQUAD_MAX := 6
const TAKEN_FOR_ACT2 := 3      # of the four Act 1 districts
const TAKEN_FOR_ACT3 := 8      # of the first ten
const LIE_WEEKS := 4           # a lie to a key recruit comes out this many weeks later
const SEIZE_NEEDS := 4         # ready operatives to take a district by force
const RALLY_CONTROL := 50      # a district's op has to have loosened the regime's grip this far
const STRAIN_WALKS := 4        # an ally this strained leaves the coalition (or, if you hold something over them, sells you)
const STRAIN_LEDGER := 2       # strain when the Ledger records a method an ally won't stand for
const SITDOWN_EASES := 2       # what an hour across a table from them takes off

## Difficulty (one setting, three levels; M6 balances the numbers).
##   guards: added to every mission. attention: regime eyes per week. escalate: Heat +1 every N city
##   weeks (0 = never). start: extra cash and supplies. you_die: the run ends if You die in a mission.
##   first_fight_kills: on the others, the first fight of a new game wounds and never kills, and is never
##   bigger than the balance table's (the lesson fight).
const DIFF := {
	"story":    {"guards": -1, "attention": -1, "escalate": 0, "start": 2, "you_die": false, "bolt_holes": 2, "first_fight_kills": false},
	"standard": {"guards": 0,  "attention": 0,  "escalate": 3, "start": 0, "you_die": true,  "bolt_holes": 1, "first_fight_kills": false},
	"brutal":   {"guards": 1,  "attention": 1,  "escalate": 2, "start": -1, "you_die": true, "bolt_holes": 0, "first_fight_kills": true},
}

## What each city action costs and what it has to be aimed at.
const ACTIONS := {
	"aid":       {"cash": 0, "supplies": 2, "parts": 0, "zone": true},
	"expose":    {"cash": 1, "supplies": 0, "parts": 0, "zone": true},
	"recruit":   {"cash": 0, "supplies": 0, "parts": 0, "zone": true},
	"scavenge":  {"cash": 0, "supplies": 0, "parts": 0, "zone": false},
	"listen":    {"cash": 0, "supplies": 0, "parts": 0, "zone": true},
	"lay_low":   {"cash": 0, "supplies": 0, "parts": 0, "zone": false},
	"diversion": {"cash": 1, "supplies": 0, "parts": 0, "zone": true},
	"meet":      {"cash": 0, "supplies": 0, "parts": 0, "zone": false, "who": true},
	"confess":   {"cash": 0, "supplies": 0, "parts": 0, "zone": false, "who": true},
	"op":        {"cash": 0, "supplies": 0, "parts": 0, "zone": true},
	"rally":     {"cash": 0, "supplies": 0, "parts": 0, "zone": true},
	"seize":     {"cash": 0, "supplies": 0, "parts": 0, "zone": true},
	"safehouse": {"cash": 1, "supplies": 0, "parts": 2, "zone": false},
}

## The Rail Yards teach one idea at a time (scope: "the first district teaches the game as you play").
## On a first run, each week of the yards adds actions to the picker; from week 3 everything is open.
const TEACH := {
	1: ["aid", "listen", "see_teodor", "scavenge"],
	2: ["aid", "listen", "see_teodor", "scavenge", "expose", "recruit", "lay_low", "signal_box", "strike", "confess"],
}


# ---------- starting a run ----------

## opts: {difficulty, hero: {name, look, loss, cls}, ngp, perks, tutorial}
static func new_run(seed_value: int, opts := {}) -> RunState:
	var s: RunState = RunState.create(seed_value)
	s.difficulty = str(opts.get("difficulty", "standard"))
	if not DIFF.has(s.difficulty):
		s.difficulty = "standard"
	s.ngp = int(opts.get("ngp", 0))
	s.perks = (opts.get("perks", []) as Array).duplicate()
	var hero: Dictionary = opts.get("hero", {})
	for k in hero:
		s.hero[k] = hero[k]
	s.operatives[0]["cls"] = str(s.hero.get("cls", "talker"))
	s.operatives[0]["id"] = "you"
	s.operatives[1]["cls"] = "medic"
	s.operatives[1]["id"] = "mara"
	s.operatives[2]["cls"] = "scout"
	s.operatives[2]["id"] = "kesh"
	for d in Data.districts():
		s.districts[d.id] = {"support": int(d.get("support", 25)), "control": int(d.get("control", 100)),
			"attention": 0, "certainty": 0, "status": "regime", "aid_runs": 0, "listens": 0, "exposes": 0,
			"ops_done": [], "open": d.id == "rail_yards"}
	for c in Data.cast():
		if c.get("kind", "") == "key" and c.id != "teodor":
			s.recruits[c.id] = {"state": "unmet", "path": "", "loyalty": "", "knows": false, "lied": false,
				"lied_week": 0, "confessed": false, "betrayed": false}
	for p in Data.rows("powers", "powers"):
		s.powers[p.id] = {"deals": [], "strings": 0, "reneged": false}
	var diff: Dictionary = DIFF[s.difficulty]
	s.cash = maxi(1, s.cash + int(diff.start))
	s.supplies = maxi(1, s.supplies + int(diff.start))
	s.bolt_holes = int(diff.bolt_holes)
	_apply_loss(s)
	_apply_perks(s)
	s.flags["tutorial"] = s.ngp == 0 and bool(opts.get("tutorial", true))   # New Game Plus is never taught, whatever it is asked for
	if s.flags.tutorial:
		s.flags["talks"] = []   # the opening scenes this run has seen (Story.week_scenes)
	Rules.start_week(s)
	return s


## The loss you carry in (character creator, M3). Small, and it never locks anything out.
const LOSSES := {
	"": {},
	"claim": {"supplies": 2},       # the denied claim: you know every clinic that looks the other way
	"house": {"cash": 2},           # the house: you learned to count money that isn't there
	"savings": {"parts": 1, "cash": 1},  # the crash: you sold everything once already
	"taken": {"legitimacy": 1},     # someone was taken: people who lost someone talk to you
	"job": {"supplies": 1, "cash": 1},   # the contract: half the old shift still answers your calls
}

## The district where your loss makes you one of them: it starts a little warmer.
const LOSS_HOME := {"claim": "chapel_hill", "house": "saltmarket", "savings": "exchange", "taken": "kell", "job": "foundry_flats"}

static func _apply_loss(s: RunState) -> void:
	var loss := str(s.hero.get("loss", ""))
	var gift: Dictionary = LOSSES.get(loss, {})
	for k in gift:
		s.set(k, int(s.get(k)) + int(gift[k]))
	if LOSS_HOME.has(loss) and s.districts.has(LOSS_HOME[loss]):
		s.districts[LOSS_HOME[loss]].support = int(s.districts[LOSS_HOME[loss]].support) + 6


## The note pinned to this week's page (an id in Text.LESSONS), or "" once it has been seen.
static func lesson(s: RunState) -> String:
	var id := ""
	if s.phase == "yards" and s.flags.get("tutorial", false):
		id = "yards_%d" % s.week
	elif s.phase == "city":
		if s.act == 1:
			id = "city_1"
		else:
			id = "act_%d" % s.act
	if id == "" or s.flags.get("lesson_" + id, false):
		return ""
	return id


## A week that resolves has had its lesson.
static func _lesson_done(s: RunState, id: String) -> void:
	if id != "":
		s.flags["lesson_" + id] = true


## Queues a story still for the screen to show once (Text.STILLS).
static func _still(s: RunState, id: String) -> void:
	var q: Array = s.flags.get("stills", [])
	if not id in q and not s.flags.get("still_" + id, false):
		q.append(id)
		s.flags["stills"] = q
		s.flags["still_" + id] = true


## New Game Plus (M6): what a finished run leaves behind.
static func _apply_perks(s: RunState) -> void:
	for p in s.perks:
		match str(p):
			"stash":
				s.cash += 2
				s.supplies += 2
			"veteran":
				_add_cast_operative(s)
			"hindsight":
				s.flags["hindsight"] = true   # every district starts at Likely instead of Rumor
			"bolt_hole":
				s.bolt_holes += 1
			"mirror":
				s.flags["mirror"] = true   # the planner and the report show what you are becoming (hands())


# ---------- reading the state ----------

## What you are becoming, in a word, from the hidden Corruption count. A first run never shows it (the ending
## reads it back); a New Game Plus run does (the "mirror" perk): you've seen how this ends once already.
##   clean: still good for the best ending. marked: something in the foundations. compromised: the Long
##   Emergency's side of the line. theirs: the New Continuity's.
static func hands(s: RunState) -> String:
	if s.corruption >= 14:
		return "theirs"
	if s.corruption >= 8:
		return "compromised"
	if s.corruption >= 2:
		return "marked"
	return "clean"


static func diff(s: RunState) -> Dictionary:
	return DIFF.get(s.difficulty, DIFF.standard)


static func max_actions(s: RunState) -> int:
	return 3 if s.phase == "yards" or s.act <= 1 else 4


static func rec(s: RunState, id: String) -> Dictionary:
	return s.teodor if id == "teodor" else s.recruits.get(id, {})


static func knows(s: RunState, id: String) -> bool:
	var r := rec(s, id)
	return bool(r.get("knows", r.get("knows_skim", false)))


static func is_ally(s: RunState, id: String) -> bool:
	return rec(s, id).get("state", "") == "ally"


static func allies(s: RunState) -> Array:
	var out := []
	for c in Data.cast():
		if c.get("kind", "") == "key" and is_ally(s, c.id):
			out.append(c.id)
	return out


static func open_districts(s: RunState) -> Array:
	var out := []
	for d in Data.districts():
		if s.districts.has(d.id) and s.districts[d.id].open:
			out.append(d.id)
	return out


static func taken(s: RunState, act := 0) -> int:
	var n := 0
	for d in Data.districts():
		if (act == 0 or int(d.act) == act) and s.districts[d.id].status != "regime":
			n += 1
	return n


static func count_status(s: RunState, status: String) -> int:
	var n := 0
	for id in s.districts:
		if s.districts[id].status == status:
			n += 1
	return n


static func strings(s: RunState) -> int:
	var n := 0
	for id in s.powers:
		n += int(s.powers[id].strings)
	return n


static func has_ledger(s: RunState, id: String) -> bool:
	return s.ledger.any(func(e): return e.id == id)


## Every shortcut goes in the Ledger, once per method (a note says where); the ending reads it back.
static func ledger_add(s: RunState, id: String, note := "") -> void:
	if id == "" or has_ledger(s, id):
		return
	s.ledger.append({"id": id, "week": s.week, "note": note})
	var m: Dictionary = Data.row("ledger", "methods", id)
	s.corruption += int(m.get("corruption", 1))
	_offend(s, id, STRAIN_LEDGER)


# ---------- the coalition (M4): allies watch what you do, and some of it they won't stand for ----------

## A shortcut taken: into the Ledger the first time; every time after that, the allies who won't stand for
## it still notice (the Ledger keeps one line per method, the coalition keeps count).
static func shortcut(s: RunState, method: String, note := "") -> void:
	if has_ledger(s, method):
		_offend(s, method, 1)
	else:
		ledger_add(s, method, note)


## How close an ally is to leaving: 0 solid, STRAIN_WALKS gone.
static func strain_of(s: RunState, id: String) -> int:
	return int(rec(s, id).get("strain", 0))


static func strain_word(n: int) -> String:
	if n <= 0:
		return "solid"
	if n < STRAIN_WALKS - 1:
		return "uneasy"
	return "one more and they walk"


## Moves an ally's strain (only allies have any). Never below zero.
static func strain(s: RunState, id: String, n: int) -> void:
	var r := rec(s, id)
	if r.is_empty() or r.get("state", "") != "ally":
		return
	r["strain"] = maxi(0, int(r.get("strain", 0)) + n)


## A method went in the Ledger (or was used again): every ally who won't stand for it (cast.json
## "breaks_with") takes it personally, and the report says so, so it is never a hidden number.
static func _offend(s: RunState, method: String, n: int) -> void:
	for id in allies(s):
		var c: Dictionary = Data.recruit(id)
		if method in c.get("breaks_with", []):
			strain(s, id, n)
			var title := str(Data.row("ledger", "methods", method).get("title", method))
			s.report.append("%s heard. %s is not something %s will carry for long. (%s: %s.)" % [
				str(c.get("short", c.name)), title, str(c.get("faction", "they")).to_lower(), str(c.get("short", c.name)), strain_word(strain_of(s, id))])


## Allies you could sit down with this week: anyone in the coalition who is uneasy.
static func strained(s: RunState) -> Array:
	return allies(s).filter(func(id): return strain_of(s, id) > 0)


## What became of a key recruit, for the ending to read back (cast.json "epilogue" has a line for each):
##   never (never joined), kept / broken (their seat promise), ally (in the coalition, nothing in writing),
##   walked (left over what you did), sold (you gave them up), betrayed (they gave you up),
##   found_out (your lie came out), fell (died on an operation of yours).
static func fate(s: RunState, id: String) -> String:
	var r := rec(s, id)
	if r.is_empty():
		return "never"
	if r.get("fell", false):
		return "fell"
	if r.get("sold", false):
		return "sold"
	if r.get("betrayed", false):
		return "betrayed"
	if r.get("walked", false):
		return "walked"
	if r.get("state", "") == "lost":
		return "found_out" if r.get("lied", false) and not r.get("confessed", false) else "walked"
	if r.get("state", "") != "ally":
		return "never"
	match str(s.promises.get(id, "")):
		"kept":
			return "kept"
		"broken":
			return "broken"
	return "ally"


## The people the ending reads back: one line for every key recruit who was ever part of it.
static func people_lines(s: RunState) -> Array[String]:
	var out: Array[String] = []
	for c in Data.cast():
		if c.get("kind", "") != "key":
			continue
		var f := fate(s, str(c.id))
		var line := str(c.get("epilogue", {}).get(f, ""))
		if line != "":
			out.append(line)
	return out


## The foreign powers the ending reads back: one line per power you ever signed with.
static func power_lines(s: RunState) -> Array[String]:
	var out: Array[String] = []
	for p in Data.rows("powers", "powers"):
		var mine: Dictionary = s.powers.get(str(p.id), {})
		if (mine.get("deals", []) as Array).is_empty():
			continue
		var key := "reneged" if mine.get("reneged", false) else ("held" if int(mine.get("strings", 0)) > 0 else "paid")
		var line := str(p.get("epilogue", {}).get(key, ""))
		if line != "":
			out.append(line)
	return out


## Everything the ending reads back, in order: the Ledger, the people, the powers, anything else marked.
static func ending_reads(s: RunState) -> Array[String]:
	var out: Array[String] = []
	out.append_array(ledger_lines(s))
	out.append_array(people_lines(s))
	out.append_array(power_lines(s))
	out.append_array(mark_lines(s))
	return out


## A mark is anything else the city remembers (data/ledger.json "marks": id -> the line the ending reads).
static func mark(s: RunState, id: String) -> void:
	var m: Array = s.flags.get("marks", [])
	if id != "" and not id in m:
		m.append(id)
		s.flags["marks"] = m


static func has_mark(s: RunState, id: String) -> bool:
	return id in (s.flags.get("marks", []) as Array)


static func mark_lines(s: RunState) -> Array[String]:
	var out: Array[String] = []
	for id in s.flags.get("marks", []):
		var line := str(Data.row("ledger", "marks", str(id)).get("reads", ""))
		if line != "":
			out.append(line)
	return out


static func sentiment_state(v: int) -> String:
	return Rules.sentiment_state(v)


## What the player may see of a district: same fuzzy intel as the Rail Yards zones.
static func reading(s: RunState, id: String) -> Dictionary:
	var d: Dictionary = s.districts[id]
	if d.status != "regime":
		return {"certainty": "Confirmed", "label": "Free" if d.status == "free" else "Occupied", "attention": int(d.attention)}
	var states := ["Hostile", "Wary", "Sympathetic", "Ready"]
	var true_idx := states.find(sentiment_state(int(d.support)))
	var c := int(d.certainty)
	if s.flags.get("hindsight", false):
		c = maxi(c, 1)
	match c:
		2:
			return {"certainty": "Confirmed", "label": states[true_idx], "attention": int(d.attention)}
		1:
			var h := hash("%d:%s:%d" % [s.run_seed, id, s.week]) % 100
			var idx := true_idx
			if h < 20:
				idx = clampi(true_idx + (1 if h % 2 == 0 else -1), 0, 3)
			return {"certainty": "Likely", "label": states[idx], "attention": int(d.attention)}
		_:
			var lo := clampi(true_idx - 1 if hash("%d:%s" % [s.run_seed, id]) % 2 == 0 else true_idx, 0, 2)
			return {"certainty": "Rumor", "label": "%s or %s" % [states[lo], states[lo + 1]], "attention": -1}


## reading() with the number the page shows: exact when Confirmed, Rules.about() when Likely, -1 when nobody has listened.
## As in the yards (Rules.heard): once this place's rally is on its page, what you heard about it can't say wait.
static func heard(s: RunState, id: String) -> Dictionary:
	var r := reading(s, id)
	var v := int(s.districts[id].support)
	r["sure"] = r.certainty == "Confirmed" or (r.certainty == "Likely" and id in targets(s, "rally"))
	if r.certainty == "Likely" and r.sure:
		r["label"] = "Ready"
	r["support"] = v if r.certainty == "Confirmed" else (Rules.about(v, r.label) if r.certainty == "Likely" else -1)
	r["old"] = r.certainty == "Rumor" and int(s.districts[id].listens) > 0
	return r


## The next operation the movement can run in a district ("" = none left).
static func next_op(s: RunState, id: String) -> String:
	var done: Array = s.districts[id].ops_done
	for op in Data.district(id).get("ops", []):
		if not op in done:
			return str(op)
	return ""


## Districts an action can be aimed at this week.
static func targets(s: RunState, action: String) -> Array:
	var out := []
	for id in open_districts(s):
		var d: Dictionary = s.districts[id]
		if d.status != "regime":
			continue
		match action:
			"op":
				if next_op(s, id) != "":
					out.append(id)
			"rally":
				if int(d.support) >= READY_AT:
					out.append(id)
			_:
				out.append(id)
	return out


## Key recruits you can go and see: their district is open and they haven't joined or left.
static func meetable(s: RunState) -> Array:
	var out := []
	for c in Data.cast():
		if c.get("kind", "") != "key":
			continue
		if not s.districts.get(c.home, {}).get("open", false):
			continue
		if rec(s, c.id).get("state", "") in ["unmet", "met"]:
			out.append(c.id)
	for id in strained(s):   # and anyone already with you who needs an hour of your time
		if not id in out:
			out.append(id)
	return out


static func confessable(s: RunState) -> Array:
	var out := []
	for c in Data.cast():
		if c.get("kind", "") == "key":
			var r := rec(s, c.id)
			if r.get("state", "") == "ally" and r.get("lied", false) and not r.get("confessed", false):
				out.append(c.id)
	return out


## Has the movement earned this recruit's trust the honest way? (cast.json "trust")
static func trust_ok(s: RunState, id: String) -> bool:
	var c: Dictionary = Data.recruit(id)
	var t: Dictionary = c.get("trust", {})
	var d: Dictionary = s.districts.get(c.get("home", ""), {})
	if t.has("aid") and int(d.get("aid_runs", 0)) < int(t.aid):
		return false
	if t.has("expose") and int(d.get("exposes", 0)) < int(t.expose):
		return false
	if t.has("legit") and s.legitimacy < int(t.legit):
		return false
	if t.has("max_kills") and s.kills > int(t.max_kills):
		return false
	if t.has("turned") and s.turned < int(t.turned):
		return false
	if t.has("free") and count_status(s, "free") < int(t.free):
		return false
	if t.has("no_ledger") and has_ledger(s, str(t.no_ledger)):
		return false
	return true


## One line on what would earn it, for the recruit's card.
static func trust_hint(id: String) -> String:
	var c: Dictionary = Data.recruit(id)
	var t: Dictionary = c.get("trust", {})
	var home: String = Data.district(c.get("home", "")).get("name", "their district")
	var bits: Array[String] = []
	if t.has("aid"):
		bits.append("%d aid runs reach %s" % [int(t.aid), home])
	if t.has("expose"):
		bits.append("you expose the regime in %s %d times" % [home, int(t.expose)])
	if t.has("legit"):
		bits.append("Legitimacy %d" % int(t.legit))
	if t.has("turned"):
		bits.append("a guard has come over or given up to you")
	if t.has("free"):
		bits.append("%d districts are free" % int(t.free))
	if t.has("max_kills"):
		bits.append("no more than %d dead" % int(t.max_kills))
	if t.has("no_ledger"):
		bits.append("you have never forged evidence")
	return ", ".join(bits)


static func available_actions(s: RunState) -> Array[String]:
	if s.phase == "yards":
		var acts := Rules.available_actions(s)
		if s.flags.get("tutorial", false) and TEACH.has(s.week):
			var allowed: Array = TEACH[s.week]
			acts = acts.filter(func(a): return a in allowed)
		return acts
	var out: Array[String] = []
	if s.phase != "city":
		return out
	if not targets(s, "aid").is_empty():
		out.append_array(["aid", "expose", "recruit", "listen", "diversion"])
	out.append_array(["scavenge", "lay_low"])
	if not meetable(s).is_empty():
		out.append("meet")
	if not confessable(s).is_empty():
		out.append("confess")
	if not targets(s, "op").is_empty():
		out.append("op")
	if not targets(s, "rally").is_empty():
		out.append("rally")
	if s.ready_operatives().size() >= SEIZE_NEEDS and not targets(s, "seize").is_empty():
		out.append("seize")
	if s.bolt_holes < 2:
		out.append("safehouse")
	return out


## Returns "" if the plan is legal, otherwise the reason it isn't.
static func validate(s: RunState, plan: Array) -> String:
	if s.phase == "yards":
		var allowed := available_actions(s)
		for p in plan:
			if not p.action in allowed:
				return "%s isn't available yet." % p.action
		return Rules.validate(s, plan)
	if s.phase != "city":
		return "There is no week to plan."
	if not s.event.is_empty():
		return "Something needs an answer first."
	if plan.size() > max_actions(s):
		return "At most %d actions a week." % max_actions(s)
	var allowed := available_actions(s)
	var ready := s.ready_operatives()
	var used := {}
	var cost := {"cash": 0, "supplies": 0, "parts": 0}
	var ops := 0
	var met := {}
	var taking := {}   # district -> the takeover already ordered there this week
	for p in plan:
		if not p.action in allowed:
			return "%s isn't available right now." % p.action
		if not p.op in ready:
			return "That operative isn't available."
		if used.has(p.op):
			return "One action per operative."
		used[p.op] = true
		var a: Dictionary = ACTIONS[p.action]
		if a.zone and not p.get("zone", "") in targets(s, p.action):
			return "%s needs a district it can work in." % p.action
		if a.get("who", false):
			var who := str(p.get("who", ""))
			var pool := meetable(s) if p.action == "meet" else confessable(s)
			if not who in pool:
				return "Pick who to see."
			if met.has(who):
				return "One visit per person a week."
			met[who] = true
		if p.action == "op":
			ops += 1
		# Review round 2 (Codex, Dec 18): one takeover per district a week. Seize then Rally ended a district Free,
		# Rally then Seize ended it Occupied, Seize twice counted its dead and its occupation twice. An operation
		# and a rally in the same district stay legal.
		if p.action in ["rally", "seize"]:
			var z := str(p.get("zone", ""))
			if taking.has(z):
				return "%s can only change hands once a week." % _dname(z)
			taking[z] = p.action
		for k in cost:
			cost[k] += int(a[k])
	if ops > 1:
		return "One operation a week."
	if cost.cash > s.cash:
		return "Not enough cash."
	if cost.supplies > s.supplies:
		return "Not enough supplies."
	if cost.parts > s.parts:
		return "Not enough parts."
	return ""


# ---------- missions ----------

## The plan entry that opens a fight this week ({} if none).
static func mission_entry(s: RunState, plan: Array) -> Dictionary:
	for p in plan:
		if (s.phase == "yards" and p.action == "signal_box") or (s.phase == "city" and p.action == "op"):
			return p
	return {}


## A mission's balance on this difficulty: {guards, extra_pct, wave_n}. Standard is the definition itself;
## story and brutal are tuned per mission in data/missions.json "levels" (M6: one guard more or less was far too
## coarse a step). A mission with no entry for the level falls back to one guard either way.
static func level(def: Dictionary, difficulty: String) -> Dictionary:
	var out := {"guards": int(def.get("guards", 4)), "extra_pct": int(def.get("extra_pct", 0)), "wave_n": int(def.get("wave_n", 0))}
	if difficulty == "standard" or not DIFF.has(difficulty):
		return out
	var lv: Dictionary = def.get("levels", {}).get(difficulty, {})
	if lv.is_empty():
		out.guards = maxi(1, int(out.guards) + int(DIFF[difficulty].guards))
		return out
	for k in out:
		if lv.has(k):
			out[k] = int(lv[k])
	if lv.has("baton"):   # a strike's police can also hit harder (more of them only jams the gate)
		out["baton"] = int(lv.baton)
	return out


static func mission_guards(s: RunState, district: String, def: Dictionary) -> int:
	var d: Dictionary = s.districts[district]
	var n := int(level(def, s.difficulty).guards) + maxi(0, int(d.attention) - 1)
	if s.diversion_zone != "" and s.diversion_zone != district:
		n -= 2   # the decoy pulled patrols somewhere else
	if s.flags.get("sorel_advisers", false):
		n -= 1
	return clampi(n, 1, 8)


## Everything the tactical mission needs. Squad: the operative on the op, plus everyone ready who isn't
## doing something else this week (max 6, You first), each with their class.
static func mission_params(s: RunState, plan: Array) -> Dictionary:
	var entry := mission_entry(s, plan)
	var out: Dictionary
	if s.phase == "yards":
		out = Rules.mission_params(s, plan)
		out["mission"] = "signal_box"
		# The data definition's own guard count (balanced for the full fight rules), moved by the regime's eyes
		# on the depot and a Signal Fire in the dorms exactly as the Rail Yards rules move it.
		var lv := level(Data.mission("signal_box"), s.difficulty)
		# The lesson fight (the first of a new game, not on brutal) wounds and never kills, and the regime's eyes add
		# nobody to it: week 3 is the week that teaches them. Before, week 2 posted a guard for every eye on the depot,
		# a harder fight than the 60 to 70 percent one in the balance table; the squad bot lost You in most of them, and
		# You dying ends a Standard run (review, Dec 22, 2026; tools/first_fight_sim.gd measures it).
		var lesson_fight := s.missions_played == 0 and bool(s.flags.get("tutorial", false)) and not bool(diff(s).first_fight_kills)
		var eyes := Rules.signal_box_guards(s) - 4
		out["guards"] = clampi(int(lv.guards) + (mini(eyes, 0) if lesson_fight else eyes), 1, 8)
		out["rescue"] = lesson_fight
		out["extra_pct"] = int(lv.extra_pct)
		out["district"] = "rail_yards"
		out["squad"] = squad_for(s, plan, "signal_box")   # the same promise in the yards: whoever is assigned goes
	else:
		var district := str(entry.get("zone", ""))
		var def: Dictionary = Data.mission(next_op(s, district))
		var lv := level(def, s.difficulty)
		out = {"mission": str(def.get("id", "")), "district": district, "guards": mission_guards(s, district, def),
			"extra_pct": int(lv.extra_pct), "wave_n": int(lv.wave_n),
			"legitimacy": s.legitimacy, "squad": squad_for(s, plan, "op"), "seed": s.rng.randi()}
		if lv.has("baton"):
			out["baton"] = int(lv.baton)
	for m in out.squad:
		m["cls"] = cls_of(s, int(m.op))
		if m.get("is_you", false):
			m["look"] = str(s.hero.get("look", "duff"))
	out["difficulty"] = s.difficulty
	return out


## Who goes on this week's fight: You if you are free (or leading it), then the operative assigned to it, then
## everyone else ready who isn't on another job, in roster order, up to SQUAD_MAX. The assignee always has a
## place (review round 1: with more than six ready, the first six deployed and the assignee could be left behind).
static func squad_for(s: RunState, plan: Array, fight_action: String) -> Array:
	var busy := {}
	var lead := -1
	for p in plan:
		busy[p.op] = true
		if p.action == fight_action:
			lead = p.op
	var you := []
	var assigned := []
	var rest := []
	for i in s.ready_operatives():
		if i != lead and busy.has(i):
			continue
		var o: Dictionary = s.operatives[i]
		var m := {"name": o.name, "op": i, "is_you": o.is_you}
		if o.is_you:
			you.append(m)
		elif i == lead:
			assigned.append(m)
		else:
			rest.append(m)
	return (you + assigned + rest).slice(0, SQUAD_MAX)


static func cls_of(s: RunState, op: int) -> String:
	if op < 0 or op >= s.operatives.size():
		return ""
	var o: Dictionary = s.operatives[op]
	if o.has("cls"):
		return str(o.cls)
	for c in Data.cast():
		if c.name == o.name:
			return str(c.cls)
	return ""


# ---------- the week ----------

## `mission` is the played fight's result (Battle.mission_result()). Empty with an op planned: the
## squad bot plays it on the real rules (the playthrough bot and the tests rely on that).
static func resolve_week(s: RunState, plan: Array, mission := {}) -> void:
	begin_resolve(s, plan)
	if s.is_over():
		return
	if mission.is_empty() and not mission_entry(s, plan).is_empty():
		mission = auto_mission(s, plan)
	finish_resolve(s, plan, mission)


static func auto_mission(s: RunState, plan: Array) -> Dictionary:
	var bot = load("res://scripts/tactics/mission_bot.gd")
	return bot.play(mission_params(s, plan), false).mission_result()


static func begin_resolve(s: RunState, plan: Array) -> void:
	s.flags["lesson_now"] = lesson(s)   # the lesson on screen while this week was planned
	if s.phase == "yards":
		var err := validate(s, plan)
		assert(err == "", err)
		s.flags["yards_before"] = {"aired": s.broadcast_aired, "teodor": s.teodor.state, "bolt": s.bolt_holes}
		Rules.begin_resolve(s, plan)
		if s.ending != "":
			_yards_ended(s)
		return
	var err := validate(s, plan)
	assert(err == "", err)
	s.report.clear()
	for line in s.flags.get("event_lines", []):
		s.report.append(str(line))
	s.flags.erase("event_lines")
	for p in plan:
		var a: Dictionary = ACTIONS[p.action]
		s.cash -= int(a.cash)
		s.supplies -= int(a.supplies)
		s.parts -= int(a.parts)
	for p in plan:
		if p.action == "diversion":
			_do(s, p)


static func finish_resolve(s: RunState, plan: Array, mission := {}) -> void:
	_lesson_done(s, str(s.flags.get("lesson_now", "")))
	if s.phase == "yards":
		Rules.finish_resolve(s, plan, mission)
		_yards_ledger(s, plan, mission)
		s.weeks_played += 1
		var was: Dictionary = s.flags.get("yards_before", {})
		if s.broadcast_aired and not was.get("aired", false):
			_still(s, "broadcast")
		if s.teodor.state != "unmet" and was.get("teodor", "") == "unmet":
			_still(s, "teodor")
		if plan.any(func(p): return p.action == "strike") and s.teodor.strike_used:
			_still(s, "strike")
		if s.ending != "":
			_yards_ended(s)
			if s.bolt_holes < int(was.get("bolt", s.bolt_holes)):
				_still(s, "raid")
		return
	# The fight was fought before anything else this week resolved (the screen plays it right after the plan is
	# paid for), so its result lands first and exactly once, whatever order the jobs were queued in. Review round 1:
	# a seizure of the Square queued ahead of an operation elsewhere opened the Republic and returned before the
	# fight was applied, so its dead, its Ledger entries, even your own death, were lost.
	var fight := mission_entry(s, plan)
	if not fight.is_empty():
		if mission.is_empty():
			mission = auto_mission(s, plan)   # nobody played it: the squad bot does, on the real rules
		apply_mission(s, fight, mission)
		if s.is_over() or s.phase != "city":
			_close(s)
			return
	for p in plan:
		if p.action == "diversion" or p.action == "op":
			continue
		_do(s, p)
		if s.is_over() or s.phase != "city":
			_close(s)
			return
	_regime_response(s)
	if s.is_over():
		_close(s)
		return
	_advance(s)


static func _close(s: RunState) -> void:
	s.weeks_played += 1
	if s.is_over():
		s.phase = "over"


## The Rail Yards weeks wrote an ending. Captured stays an ending (unless a bolt hole saves you);
## anything else is how district 1 turned out, and the run moves on to the city.
static func _yards_ended(s: RunState) -> void:
	var how := s.ending
	if how == "captured":
		var you: Dictionary = s.operatives[0]
		if you.dead and not bool(diff(s).you_die):
			you.dead = false
			you.out_weeks = 3
			s.ending = ""
			s.report.append("They carried you out of the depot. You'll be on your back for three weeks.")
		elif not you.dead and s.bolt_holes > 0:
			s.bolt_holes -= 1
			s.heat = 5
			s.ending = ""
			s.report.append("They came at four in the morning, to the wrong flat. You have one less place to hide.")
		else:
			s.phase = "over"
			if you.dead:
				s.ending = "fallen"
			return
		# The week Rules cut short still has to end.
		s.week += 1
		if s.week > RunState.MAX_WEEKS:
			how = "window_closes"
		else:
			Rules.start_week(s)
			return
	s.yards_outcome = how
	s.ending = ""
	var d: Dictionary = s.districts.rail_yards
	d.support = (int(s.zones.dorms.sentiment) + int(s.zones.depot.sentiment)) / 2
	d.aid_runs = int(s.zones.dorms.aid_runs) + int(s.zones.depot.aid_runs)
	d.listens = int(s.zones.dorms.listens) + int(s.zones.depot.listens)
	if s.broadcast_aired:
		d.ops_done = ["signal_box"]
		d.control = 40
	match how:
		"district_turns", "yards_silent":
			d.status = "free"
			d.control = 0
		"occupiers":
			d.status = "occupied"
			d.control = 0
			ledger_add(s, "occupation", "The Rail Yards")
		_:
			pass   # the window closed: the yards stay the regime's, at the support you built
	if how != "window_closes":
		s.week += 1
	s.phase = "city"
	_still(s, "city")
	s.flags["city_week"] = s.week
	for dd in Data.districts():
		if int(dd.act) == 1:
			s.districts[dd.id].open = true
	s.report.append({
		"district_turns": "The Rail Yards are free. The rest of Port Varga noticed.",
		"yards_silent": "The Rail Yards are free and nothing moves without the dock. The rest of Port Varga noticed.",
		"occupiers": "You hold the Rail Yards. The rest of Port Varga noticed that too.",
	}.get(how, "The yards stayed theirs. But three other districts heard what you tried."))
	_check_acts(s)
	_start_city_week(s)


## What the Rail Yards weeks put in the Ledger (the slice only counted; now it is written down).
static func _yards_ledger(s: RunState, plan: Array, mission: Dictionary) -> void:
	if s.teodor.path == "leverage":
		ledger_add(s, "blackmail", "Teodor")
	if s.teodor.lied:
		ledger_add(s, "lie", "Teodor")
	for p in plan:
		if p.action == "lay_low":
			s.lay_lows += 1
	if s.lay_lows >= 3:
		ledger_add(s, "secrecy")
	if s.kills > 0:
		ledger_add(s, "killing", "The Rail Yards")
	if not mission.is_empty():
		s.missions_played += 1
		if mission.get("success", mission.get("aired", false)):
			s.missions_won += 1
		if mission.get("radio_used", false):
			ledger_add(s, "fake_radio")
		s.turned += int(mission.get("defections", 0)) + int(mission.get("prisoners", 0))


static func _start_city_week(s: RunState) -> void:
	s.diversion_zone = ""
	s.heat_gained = 0
	var open := open_districts(s)
	for id in open:
		var d: Dictionary = s.districts[id]
		d.certainty = maxi(0, int(d.certainty) - 1)
		d.attention = 0
	for id in allies(s):
		var home: String = Data.recruit(id).get("home", "")
		if s.districts.has(home):
			s.districts[home].certainty = maxi(1, int(s.districts[home].certainty))
	# Income: free districts feed the movement; occupied ones are taxed.
	var free := count_status(s, "free")
	var held := count_status(s, "occupied")
	s.supplies += (free + 1) / 2
	s.cash += free / 2 + held
	# The regime's eyes.
	var watched: Array = open.filter(func(id): return s.districts[id].status == "regime")
	var points := maxi(1, 2 + s.act + int(diff(s).attention) + (1 if s.heat >= 5 else 0) - (1 if s.strike_weeks > 0 else 0))
	if not watched.is_empty():
		var total := 0.0
		for id in watched:
			total += float(s.districts[id].support) + 20.0
		for i in range(points):
			var roll := s.rng.randf() * total
			for id in watched:
				roll -= float(s.districts[id].support) + 20.0
				if roll <= 0.0:
					s.districts[id].attention += 1
					break
	_roll_event(s)


static func _success_chance(s: RunState, zone: String) -> float:
	var p := 0.9
	if zone != "":
		p -= 0.10 * int(s.districts[zone].attention)
	if s.heat >= 3:
		p -= 0.05
	return clampf(p, 0.2, 0.95)


## Returns what really changed: support stops at 0 and 100, and an occupied district stays cold.
static func _shift(s: RunState, zone: String, amount: int) -> int:
	var d: Dictionary = s.districts[zone]
	if d.status == "occupied":
		return 0
	var before := int(d.support)
	d.support = clampi(before + amount, 0, 100)
	return int(d.support) - before


static func _heat(s: RunState, amount: int) -> void:
	s.heat = maxi(0, s.heat + amount)
	if amount > 0:
		s.heat_gained += amount


static func _dname(zone: String) -> String:
	return str(Data.district(zone).get("name", zone))


static func _do(s: RunState, p: Dictionary) -> void:
	var zone: String = p.get("zone", "")
	var choice: String = p.get("choice", "")
	var op: Dictionary = s.operatives[p.op]
	var where := _dname(zone)
	match p.action:
		"aid":
			if s.rng.randf() < _success_chance(s, zone):
				var gained := _shift(s, zone, 10)
				s.districts[zone].aid_runs += 1
				s.report.append("%s ran food and medicine into %s. +%d support." % [op.name, where, gained])
			else:
				_heat(s, 1)
				s.report.append("Police turned back the aid run into %s. +1 heat." % where)
		"expose":
			_heat(s, 1)
			if choice == "fabricate":
				ledger_add(s, "fabricate", where)
				if s.rng.randf() < 0.2:
					_shift(s, zone, -6)
					s.legitimacy -= 2
					s.report.append("The forged memo you leaked in %s was traced back to you by lunchtime." % where)
				else:
					_shift(s, zone, 14)
					s.districts[zone].exposes += 1
					s.report.append("A leaked memo is all anyone in %s can talk about. It reads very well. You wrote it." % where)
			elif s.rng.randf() < _success_chance(s, zone):
				var gained := _shift(s, zone, 8)
				s.legitimacy += 1
				s.districts[zone].exposes += 1
				s.report.append("Posters went up overnight in %s. People are reading them. +%d support, +1 legitimacy, +1 heat." % [where, gained])
			else:
				s.report.append("Crews scraped the posters off the walls of %s by dawn. +1 heat." % where)
		"recruit":
			_heat(s, 1)
			if s.rng.randf() < _success_chance(s, zone):
				var n := 2 if sentiment_state(int(s.districts[zone].support)) in ["Sympathetic", "Ready"] else 1
				var names: Array[String] = []
				for i in range(n):
					var who := _add_cast_operative(s)
					if who != "":
						names.append(who)
				if names.is_empty():
					s.report.append("People in %s wanted to join. You have nowhere left to put them." % where)
				else:
					s.report.append("%s joined in %s." % [" and ".join(names), where])
					for who in names:   # the wider cast each come with a story
						for c in Data.cast():
							if c.name == who and c.get("kind", "") == "cast":
								s.report.append("%s: %s" % [who, str(c.line)])
			else:
				s.report.append("Nobody in %s would talk to %s." % [where, op.name])
		"scavenge":
			var roll := s.rng.randi() % 3
			if roll == 0:
				s.parts += 1
			elif roll == 1:
				s.cash += 2
			else:
				s.supplies += 3
			s.report.append("%s came back from the scrapyards with %s." % [op.name, ["parts", "cash", "supplies"][roll]])
			if s.rng.randf() < 0.15:
				op.out_weeks = 2
				_heat(s, 1)
				s.report.append("%s stopped on the way back and held." % Rules._who(op, "was"))
		"listen":
			var d: Dictionary = s.districts[zone]
			d.certainty = 2
			d.listens += 1
			var key: String = Data.district(zone).get("key", "")
			if key != "" and int(d.listens) >= 2 and not knows(s, key) and rec(s, key).get("state", "") != "ally":
				var r := rec(s, key)
				r["knows"] = true
				if key == "teodor":
					r["knows_skim"] = true
				s.report.append("%s talks: %s" % [where, str(Data.recruit(key).get("secret", ""))])
			else:
				s.report.append("%s spent the week listening in %s." % [op.name, where])
		"lay_low":
			_heat(s, -3)
			s.lay_lows += 1
			if s.lay_lows >= 3:
				ledger_add(s, "secrecy")
			s.report.append("%s kept the cell quiet. The streets cooled a little." % op.name)
		"diversion":
			_heat(s, 1)
			var p_ok := clampf(0.7 - 0.1 * maxi(0, s.heat - 3), 0.1, 0.9)
			if s.rng.randf() < p_ok:
				var moved := 0
				for id in open_districts(s):
					if id == zone or moved >= 2:
						continue
					var take := mini(2 - moved, int(s.districts[id].attention))
					s.districts[id].attention -= take
					moved += take
				s.districts[zone].attention += moved
				s.diversion_zone = zone
				s.report.append("The Signal Fire worked. Patrols poured into %s." % where)
			else:
				_heat(s, 1)
				op.out_weeks = 2
				s.report.append("The decoy protest in %s was a trap. %s arrested." % [where, Rules._who(op, "was")])
		"meet":
			_meet(s, str(p.get("who", "")), choice)
		"confess":
			_confess(s, str(p.get("who", "")))
		"op":
			# No played fight was handed in: the squad bot plays it.
			apply_mission(s, p, auto_mission(s, [p]))
		"rally", "seize" when s.districts[zone].status != "regime":
			# Already changed hands this week (a final operation won it, or a stray second order): it isn't taken twice.
			s.report.append("%s had already changed hands. %s stood down." % [where, op.name])
		"rally":
			_rally(s, zone)
		"seize":
			s.kills += 2
			s.legitimacy -= 2
			_heat(s, 2)
			var first_seize := not has_ledger(s, "occupation")
			shortcut(s, "killing", where)   # every time, not only the first
			s.report.append("Your people took %s by force. It's yours the way a held breath is yours." % where)
			_take(s, zone, "occupied")
			if not first_seize:
				_offend(s, "occupation", 1)
		"safehouse":
			s.bolt_holes += 1
			s.report.append("%s set up a flat nobody knows about. If they come for you, they come for the wrong door." % op.name)


static func _rally(s: RunState, zone: String) -> void:
	var d: Dictionary = s.districts[zone]
	var where := _dname(zone)
	if int(d.control) > RALLY_CONTROL:
		_heat(s, 2)
		_shift(s, zone, -10)
		s.report.append("The rally in %s was broken up with gas. Without something to point at, people went home." % where)
		return
	if s.kills >= 3 + 3 * taken(s) and not has_ledger(s, "occupation"):
		pass   # (kept simple: blood is counted by the Ledger and Legitimacy, not by blocking rallies)
	s.legitimacy += 1
	_heat(s, 1)
	s.report.append("Thousands filled the streets of %s. %s" % [where, str(Data.district(zone).get("free_line", ""))])
	_take(s, zone, "free")


## A district changes hands. Taking Continuity Square ends the uprising and opens the Republic.
static func _take(s: RunState, zone: String, status: String) -> void:
	var d: Dictionary = s.districts[zone]
	d.status = status
	d.control = 0
	d.attention = 0
	if status == "occupied":
		ledger_add(s, "occupation", _dname(zone))
		s.flags["occupied_n"] = int(s.flags.get("occupied_n", 0)) + 1
		if zone == "continuity_square":
			ledger_add(s, "coup")
	if zone == "kell":
		_scene(s, "kell_open")
	if zone == "continuity_square":
		_scene(s, "square_falls")
		_enter_republic(s)


# ---------- key recruits (every one works like Teodor: trust, leverage or a lie) ----------

# These lines are also the saved week's record of which conversation actually ran.
const TRUST_ACCEPTED := "%s has watched what you do, not what you say. They're in."
const TRUST_DECLINED := "%s listened. Not yet. (%s.)"
const STRAIN_BETRAYAL := "%s sold your safehouse to the police. You gave them every reason and one piece of leverage."
const RAID_BETRAYAL := "%s sold your safehouse to the police to save themselves."
const CONFESSION_LEFT := "%s heard the truth from you, and it was too late. They're gone."
const LIE_DISCOVERED := "%s found out what your promise was worth. They're gone, and they took their people with them."


static func _meet(s: RunState, id: String, choice: String) -> void:
	var r := rec(s, id)
	var c: Dictionary = Data.recruit(id)
	var name: String = c.get("name", id)
	if r.state == "unmet":
		r.state = "met"
		s.report.append("You met %s. %s" % [name, str(c.get("line", ""))])
		return
	if r.state == "ally":   # a sit-down: they say what's wrong, you listen, it costs you the hour
		strain(s, id, -SITDOWN_EASES)
		s.report.append("You sat down with %s and let them say all of it. (%s: %s.)" % [name, str(c.get("short", name)), strain_word(strain_of(s, id))])
		return
	match choice:
		"honest":
			if trust_ok(s, id):
				_joins(s, id, "trust", "high")
				s.report.append(TRUST_ACCEPTED % name)
			else:
				s.report.append(TRUST_DECLINED % [name, trust_hint(id)])
		"blackmail":
			if knows(s, id):
				_joins(s, id, "leverage", "low")
				ledger_add(s, "blackmail", name)
				s.report.append("%s joined. They looked at you the way they look at the police." % name)
			else:
				s.report.append("You had nothing on %s. They walked away." % name)
		"lie":
			_joins(s, id, "lie", "high")
			r["lied"] = true
			r["lied_week"] = s.week
			ledger_add(s, "lie", name)
			s.report.append("%s %s believed you." % [str(c.get("lie", "You made a promise you can't keep.")), name])
		_:
			s.report.append("You and %s talked around things for an hour." % name)


static func _joins(s: RunState, id: String, path: String, loyalty: String) -> void:
	var r := rec(s, id)
	r.state = "ally"
	r.path = path
	r.loyalty = loyalty
	var c: Dictionary = Data.recruit(id)
	if s.operatives.any(func(o): return o.get("id", "") == id or (id == "teodor" and o.is_teodor)):
		return
	s.operatives.append({"name": str(c.get("short", c.get("name", id))),
		"is_you": false, "is_teodor": id == "teodor", "out_weeks": 0, "dead": false, "cls": str(c.get("cls", "")), "id": id})
	var home: String = c.get("home", "")
	if s.districts.has(home):
		_shift(s, home, 6)


static func _lose(s: RunState, id: String, line: String) -> void:
	var r := rec(s, id)
	r.state = "lost"
	for o in s.operatives:
		if o.get("id", "") == id or (id == "teodor" and o.is_teodor):
			o.dead = true   # gone from the roster (not dead in fiction)
	var home: String = Data.recruit(id).get("home", "")
	if s.districts.has(home):
		_shift(s, home, -12)
	if s.promises.get(id, "") == "made":
		s.promises[id] = "void"
	s.report.append(line)


static func _confess(s: RunState, id: String) -> void:
	var r := rec(s, id)
	var name: String = Data.recruit(id).get("name", id)
	var p_ok := clampf(0.5 + 0.1 * s.legitimacy, 0.1, 0.95)
	if s.rng.randf() < p_ok:
		r.confessed = true
		r.path = "trust"
		s.report.append("You told %s the truth. They didn't speak for a long time. They stayed." % name)
	else:
		_lose(s, id, CONFESSION_LEFT % name)


## Adds the next unused member of the wider cast (then volunteers). Returns the name ("" if the roster is full).
static func _add_cast_operative(s: RunState) -> String:
	if s.operatives.filter(func(o): return not o.dead).size() >= MAX_OPERATIVES:
		return ""
	var used := {}
	for o in s.operatives:
		used[o.name] = true
	for c in Data.cast():
		if c.get("kind", "") == "cast" and not used.has(c.name):
			s.operatives.append({"name": c.name, "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false,
				"cls": str(c.cls), "id": str(c.id)})
			return c.name
	var classes := ["talker", "medic", "scout", "shooter", "steward"]
	var pool: Array = Data.table("cast").get("volunteers", [])
	var pick := ""
	for v in pool:
		if not used.has(v):
			pick = str(v)
			break
	if pick == "" and not pool.is_empty():
		# A long, bloody run can outlast the list: the movement still finds people (same first name, new person).
		var n: int = s.operatives.size()
		pick = "%s %s." % [str(pool[n % pool.size()]), "ABCDEFGHJKLMNPRSTVWZ"[(n / pool.size()) % 20]]
		while used.has(pick):
			n += 1
			pick = "%s %s." % [str(pool[n % pool.size()]), "ABCDEFGHJKLMNPRSTVWZ"[(n / pool.size()) % 20]]
	if pick == "":
		return ""
	s.operatives.append({"name": pick, "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false,
		"cls": classes[s.operatives.size() % classes.size()], "id": ""})
	return pick


# ---------- a played mission comes back ----------

## What winning a district's final operation this week would make of the district: "free" if it is Ready once the
## operation's own Support has landed, else "occupied" (the scope's rule: take one before it is Ready and you are an
## occupier). "" if the district's next operation isn't a final one.
static func final_op_takes(s: RunState, zone: String) -> String:
	var def: Dictionary = Data.mission(next_op(s, zone))
	if def.is_empty() or not bool(def.get("final", false)):
		return ""
	var d: Dictionary = s.districts[zone]
	var after := clampi(int(d.support) + int(def.get("reward", {}).get("support", 15)), 0, 100)
	return "free" if after >= READY_AT else "occupied"


static func apply_mission(s: RunState, p: Dictionary, r: Dictionary) -> void:
	var zone: String = p.get("zone", "")
	var d: Dictionary = s.districts[zone]
	var def: Dictionary = Data.mission(str(r.get("mission", next_op(s, zone))))
	if def.is_empty():
		def = Data.mission(next_op(s, zone))
	var where := _dname(zone)
	var kills := int(r.get("kills", 0))
	var defections := int(r.get("defections", 0))
	var gave_up := int(r.get("prisoners", 0))
	s.missions_played += 1
	s.kills += kills
	s.legitimacy += defections - kills
	s.turned += defections + gave_up
	if kills > 0:
		_heat(s, 1 if kills < 3 else 2)   # a body count is news; it isn't a body count of news stories
		var first_blood := not has_ledger(s, "killing")
		ledger_add(s, "killing", where)
		if not first_blood and kills >= 2:
			_offend(s, "killing", 1)
	if r.get("radio_used", false):
		ledger_add(s, "fake_radio")
	if r.get("first_shot", false):
		ledger_add(s, "first_shot", where)
	var won: bool = r.get("success", r.get("aired", false))
	if won:
		s.missions_won += 1
		if not str(def.id) in d.ops_done:
			d.ops_done.append(str(def.id))
		var reward: Dictionary = def.get("reward", {})
		d.control = maxi(0, int(d.control) - int(reward.get("control", 40)))
		_shift(s, zone, int(reward.get("support", 15)))
		if kills == 0:
			s.legitimacy += 2
			_heat(s, 1)
		if str(def.id) in ["signal_box", "dead_air"]:
			s.broadcast_aired = true
			_still(s, "broadcast")
		if str(def.id) == "kell_gate":
			_still(s, "kell")
		s.report.append("%s: %s." % [where, str(def.get("objective", {}).get("done", "the op worked")).trim_suffix(".")])
	else:
		_heat(s, 1)
		s.report.append("The op in %s failed. Nothing changed there except the patrols." % where)
	if defections > 0:
		s.report.append("A guard in %s took his helmet off and came over to you." % where)
	if gave_up > 0:
		s.prisoners += gave_up
		s.surrenders += gave_up
	if s.prisoners > 0:
		s.report.append("Prisoners: %d held%s." % [s.prisoners, " (%d gave up in %s this week)" % [gave_up, where] if gave_up > 0 else ""])
	for o in s.operatives:
		if o.dead:
			continue
		if o.name in r.get("dead", []):
			if o.is_you and not bool(diff(s).you_die):
				o.out_weeks = 3
				s.report.append("They carried you out of %s. You'll be on your back for three weeks." % where)
				continue
			o.dead = true
			if o.is_you:
				s.ending = "fallen"
				s.report.append("You didn't come back from %s." % where)
			else:
				s.report.append("%s didn't come back from %s." % [o.name, where])
				_lost_in_action(s, o)
		elif o.name in r.get("hurt", []):
			o.out_weeks = 2
			s.report.append(Rules.carried_out(o))
	if won and not s.is_over() and bool(def.get("final", false)):
		# The takeover. The scope's rule holds here as everywhere: take a district before it is Ready and you are
		# an occupier (review round 1: winning the march used to free the Square at any Support).
		if int(d.support) >= READY_AT:
			s.report.append("The ministry's doors are open. Nobody is guarding them.")
			_take(s, zone, "free")
		else:
			s.report.append("You are in the ministry. %s didn't march with you: the doors are open because yours are the only people in the building. The city has a word for that." % where)
			_take(s, zone, "occupied")


## A key recruit who dies in a fight is gone for good (their faction remembers who sent them).
static func _lost_in_action(s: RunState, o: Dictionary) -> void:
	var id := str(o.get("id", ""))
	if o.is_teodor:
		id = "teodor"
	if id == "" or rec(s, id).is_empty():
		return
	rec(s, id).state = "lost"
	rec(s, id)["fell"] = true
	if s.promises.get(id, "") == "made":
		s.promises[id] = "void"


# ---------- the regime answers ----------

## The coalition answers too. An ally strained past what they'll carry leaves; one you hold something over
## doesn't leave, they sell you (the same betrayal Heat can cause, earlier).
static func _coalition_strain(s: RunState) -> void:
	for id in allies(s):
		if strain_of(s, id) < STRAIN_WALKS:
			continue
		var r := rec(s, id)
		var c: Dictionary = Data.recruit(id)
		var name := str(c.get("name", id))
		if r.get("path", "") == "leverage" and not r.get("betrayed", false):
			r["betrayed"] = true
			_heat(s, 2)
			_lose(s, id, STRAIN_BETRAYAL % name)
		else:
			r["walked"] = true
			_lose(s, id, str(c.get("walks", "%s has left the coalition, and said why, in public." % name)))

static func _regime_response(s: RunState) -> void:
	var every := int(diff(s).escalate)
	if every > 0 and s.act >= 2:
		every = maxi(2, every - 1)
	if every > 0 and s.week % every == 0:
		_heat(s, 1)
	if s.heat >= 9:
		if s.bolt_holes > 0:
			s.bolt_holes -= 1
			s.heat = 5
			_still(s, "raid")
			s.report.append("They came at four in the morning, to the wrong flat. You have one less place to hide.")
		else:
			s.ending = "captured"
			s.report.append("They came at four in the morning. You were taken.")
			return
	if s.heat_gained == 0:
		_heat(s, -1)
	if s.heat >= 5:
		var pools := []
		for r in ["cash", "supplies", "parts"]:
			if int(s.get(r)) > 0:
				pools.append(r)
		if not pools.is_empty():
			var r: String = pools[s.rng.randi() % pools.size()]
			s.set(r, int(s.get(r)) - 1)
			s.report.append("A stop-and-search cost you %s." % r)
	if s.heat >= 7:
		var marks := s.ready_operatives().filter(func(i): return not s.operatives[i].is_you)
		if not marks.is_empty():
			var o: Dictionary = s.operatives[marks[s.rng.randi() % marks.size()]]
			o.out_weeks = 2
			s.report.append("A targeted raid took %s." % o.name)
		for id in allies(s):
			var r := rec(s, id)
			if r.path == "leverage" and not r.betrayed and s.rng.randf() < 0.5:
				r.betrayed = true
				_heat(s, 2)
				_lose(s, id, RAID_BETRAYAL % str(Data.recruit(id).get("name", id)))
				break
	for id in allies(s):
		var r := rec(s, id)
		if r.get("lied", false) and not r.get("confessed", false) and id != "teodor" \
				and s.week - int(r.get("lied_week", s.week)) >= LIE_WEEKS:
			_lose(s, id, LIE_DISCOVERED % str(Data.recruit(id).get("name", id)))
	if s.teodor.state == "ally" and s.teodor.lied and not s.teodor.confessed and s.week >= 5:
		_lose(s, "teodor", "Teodor learned there was never a plan for Kell. He's gone, and he took the dock with him.")
	_coalition_strain(s)
	# State TV works on whichever district it is watching hardest.
	var worst := ""
	for id in open_districts(s):
		var d: Dictionary = s.districts[id]
		if d.status == "regime" and int(d.attention) >= 2 and (worst == "" or int(d.attention) > int(s.districts[worst].attention)):
			worst = id
	if worst != "":
		_shift(s, worst, -3)
	# Districts held by force push back.
	for dd in Data.districts():   # data order, never dictionary order: a loaded save sorts its keys
		var id: String = dd.id
		if s.districts[id].status == "occupied" and s.rng.randf() < 0.25:
			_heat(s, 1)
			s.report.append("Someone burned a patrol car in %s. It was one of yours." % _dname(id))
			break
	for o in s.operatives:
		if o.out_weeks > 0:
			o.out_weeks -= 1
	if s.strike_weeks > 0:
		s.strike_weeks -= 1


static func _advance(s: RunState) -> void:
	s.week += 1
	s.weeks_played += 1
	if s.week > MAX_WEEK:
		s.ending = "window_closes"
		s.phase = "over"
		s.report.append("The Normalization Act takes effect at midnight. The window closes.")
		return
	_check_acts(s)
	if s.phase == "city":
		_start_city_week(s)


static func _check_acts(s: RunState) -> void:
	if s.act == 1 and taken(s, 1) >= TAKEN_FOR_ACT2:
		s.act = 2
		s.flags["act2_scene"] = true
		for d in Data.districts():
			if int(d.act) == 2:
				s.districts[d.id].open = true
		s.report.append("Three districts. People who never returned your calls want a meeting. Act 2: The Coalition.")
	if s.act == 2 and taken(s) >= TAKEN_FOR_ACT3:
		s.act = 3
		s.flags["act3_scene"] = true
		for d in Data.districts():
			if int(d.act) == 3:
				s.districts[d.id].open = true
		s.report.append("The city is yours to lose. Kell and Continuity Square are all they have left. Act 3: The Republic.")


# ---------- events: seats, foreign offers, the regime's moves ----------

## What a card can ask of the run before it turns up (data/events.json "needs"):
##   ally / not_ally (a key recruit), allies (at least n in the coalition), taken, free, heat, phase, weeks_in_city,
##   strings [power, n], promise [recruit, state], path [recruit, path], strained (a recruit at strain 1+),
##   operative (a named member of the wider cast is on the roster and alive), ledger / no_ledger (a method),
##   chose [event, option] (an earlier card was answered that way), district [id, status], min_legit, max_legit,
##   prisoners (at least n held), act_only (this act and no later).
static func _event_ok(s: RunState, e: Dictionary) -> bool:
	if e.id in s.events_done or int(e.get("act", 1)) > s.act:
		return false
	return needs_ok(s, e.get("needs", {}))


## The same conditions, for anything that asks (event cards, the Republic's visitors).
static func needs_ok(s: RunState, n: Dictionary) -> bool:
	if n.has("act_only") and s.act != int(n.act_only):
		return false
	if n.has("ally") and not is_ally(s, str(n.ally)):
		return false
	if n.has("not_ally") and is_ally(s, str(n.not_ally)):
		return false
	if n.has("allies") and allies(s).size() < int(n.allies):
		return false
	if n.has("taken") and taken(s) < int(n.taken):
		return false
	if n.has("free") and count_status(s, "free") < int(n.free):
		return false
	if n.has("heat") and s.heat < int(n.heat):
		return false
	if n.has("phase") and s.phase != str(n.phase):
		return false
	if n.has("weeks_in_city") and s.week - int(s.flags.get("city_week", s.week)) < int(n.weeks_in_city):
		return false
	if n.has("strings") and int(s.powers.get(str(n.strings[0]), {}).get("strings", 0)) < int(n.strings[1]):
		return false
	if n.has("promise") and str(s.promises.get(str(n.promise[0]), "")) != str(n.promise[1]):
		return false
	if n.has("path") and (not is_ally(s, str(n.path[0])) or str(rec(s, str(n.path[0])).get("path", "")) != str(n.path[1])):
		return false
	if n.has("strained") and strain_of(s, str(n.strained)) < 1:
		return false
	if n.has("operative") and operative_index(s, str(n.operative)) < 0:
		return false
	if n.has("ledger") and not has_ledger(s, str(n.ledger)):
		return false
	if n.has("no_ledger") and has_ledger(s, str(n.no_ledger)):
		return false
	if n.has("chose") and str(s.flags.get("choices", {}).get(str(n.chose[0]), "")) != str(n.chose[1]):
		return false
	if n.has("district") and str(s.districts.get(str(n.district[0]), {}).get("status", "")) != str(n.district[1]):
		return false
	if n.has("min_legit") and s.legitimacy < int(n.min_legit):
		return false
	if n.has("max_legit") and s.legitimacy > int(n.max_legit):
		return false
	if n.has("prisoners") and s.prisoners < int(n.prisoners):
		return false
	return true


## Where a named member of the cast sits on the roster (-1: never joined, or dead).
static func operative_index(s: RunState, id: String) -> int:
	for i in range(s.operatives.size()):
		var o: Dictionary = s.operatives[i]
		if not o.dead and (str(o.get("id", "")) == id or (id == "teodor" and o.is_teodor)):
			return i
	return -1


## One card every other week at most. Seats, and anything that follows from an earlier answer, come first
## in data order (the coalition doesn't wait); otherwise the dice pick among what could happen now.
static func _roll_event(s: RunState) -> void:
	if not s.event.is_empty() or s.phase != "city":
		return
	if s.week - int(s.flags.get("event_week", -9)) < 2:
		return   # at most one card every other week
	var pool := []
	for e in Data.rows("events", "events"):
		if not _event_ok(s, e):
			continue
		if e.get("kind", "") == "seat" or e.get("needs", {}).has("chose") or e.get("first", false):
			pool = [e]
			break
		pool.append(e)
	if pool.is_empty():
		return
	var pick: Dictionary = pool[0] if pool.size() == 1 else pool[s.rng.randi() % pool.size()]
	s.event = event_card(pick)
	s.flags["event_week"] = s.week


## The card as shown: foreign offers take their words from powers.json.
static func event_card(e: Dictionary) -> Dictionary:
	var card: Dictionary = e.duplicate(true)
	if e.get("kind", "") == "offer":
		var power: Dictionary = Data.row("powers", "powers", str(e.power))
		for deal in power.get("deals", []):
			if deal.id == e.deal:
				card["who"] = str(power.get("envoy", power.name))
				card["title"] = "%s: %s" % [power.name, deal.title]
				card["text"] = "%s\n\n%s" % [str(power.get("who", "")), deal.text]
	return card


static func choose_event(s: RunState, option_id: String) -> void:
	if s.event.is_empty():
		return
	var e: Dictionary = s.event
	var opt: Dictionary = {}
	for o in e.get("options", []):
		if o.id == option_id:
			opt = o
	if opt.is_empty():
		opt = e.options[0]
	var lines: Array = s.flags.get("event_lines", [])
	var said: int = s.report.size()
	_apply_effects(s, opt.get("effects", {}), lines)
	if opt.has("result"):
		lines.append(str(opt.result))
	# Anything the rules said while it was applied (an ally taking it personally) belongs on the same card.
	while s.report.size() > said:
		lines.append(s.report.pop_back())
	s.flags["event_lines"] = lines
	var choices: Dictionary = s.flags.get("choices", {})
	choices[str(e.id)] = str(opt.id)
	s.flags["choices"] = choices
	s.events_done.append(str(e.id))
	s.event = {}


## What an answer does (data/events.json "effects"):
##   cash, supplies, parts, legitimacy, heat, stability, corruption, prisoners, bolt_holes, turned (plain numbers)
##   support_all n, support_home [recruit, n], support [district, n], control [district, n]
##   ledger "method", mark "id", promise [recruit, state], deal [power, deal], renege "power", strings [power, n]
##   strain [recruit, n] (or a list of those), strain_all n (every ally), betray "recruit" (you give them up), walks "recruit" (they go)
##   out [operative id, weeks], gone "operative id" (a member of the cast leaves for good), joins n (new volunteers)
static func _apply_effects(s: RunState, fx: Dictionary, lines: Array) -> void:
	for k in fx:
		match k:
			"cash", "supplies", "parts", "legitimacy":
				s.set(k, maxi(0 if k != "legitimacy" else -99, int(s.get(k)) + int(fx[k])))
			"prisoners", "bolt_holes", "turned":
				s.set(k, maxi(0, int(s.get(k)) + int(fx[k])))
			"heat":
				s.heat = maxi(0, s.heat + int(fx[k]))
			"stability":
				s.stability = clampi(s.stability + int(fx[k]), 0, 100)
			"corruption":
				s.corruption += int(fx[k])
			"support_all":
				for id in open_districts(s):
					if s.districts[id].status == "regime":
						_shift(s, id, int(fx[k]))
			"support_home":
				var home: String = Data.recruit(str(fx[k][0])).get("home", "")
				if s.districts.has(home):
					_shift(s, home, int(fx[k][1]))
			"support":
				if s.districts.has(str(fx[k][0])):
					_shift(s, str(fx[k][0]), int(fx[k][1]))
			"control":
				if s.districts.has(str(fx[k][0])) and s.districts[str(fx[k][0])].status == "regime":
					var d: Dictionary = s.districts[str(fx[k][0])]
					d.control = clampi(int(d.control) + int(fx[k][1]), 0, 100)
			"ledger":
				shortcut(s, str(fx[k]))
			"mark":
				mark(s, str(fx[k]))
			"promise":
				s.promises[str(fx[k][0])] = str(fx[k][1])
				if str(fx[k][1]) == "refused":
					strain(s, str(fx[k][0]), 1)
			"deal":
				_take_deal(s, str(fx[k][0]), str(fx[k][1]), lines)
			"renege":
				renege(s, str(fx[k]))
			"strings":
				if s.powers.has(str(fx[k][0])):
					s.powers[str(fx[k][0])].strings = maxi(0, int(s.powers[str(fx[k][0])].strings) + int(fx[k][1]))
			"strain":
				var pairs: Array = fx[k] if fx[k][0] is Array else [fx[k]]
				for pair in pairs:
					strain(s, str(pair[0]), int(pair[1]))
			"strain_all":
				for id in allies(s):
					strain(s, id, int(fx[k]))
			"betray":
				betray(s, str(fx[k]))
			"walks":
				if is_ally(s, str(fx[k])):
					rec(s, str(fx[k]))["walked"] = true
					_lose(s, str(fx[k]), str(Data.recruit(str(fx[k])).get("walks", "")))
			"out":
				var i := operative_index(s, str(fx[k][0]))
				if i >= 0:
					s.operatives[i].out_weeks = maxi(int(s.operatives[i].out_weeks), int(fx[k][1]))
			"gone":
				var i := operative_index(s, str(fx[k]))
				if i >= 0 and not s.operatives[i].is_you:
					s.operatives[i].dead = true
			"joins":
				for j in range(int(fx[k])):
					_add_cast_operative(s)


## You give an ally up (to the police, to a rival, to the news). They are gone, their people know who did it,
## and the Ledger files it under the knife. The ending reads their name back.
static func betray(s: RunState, id: String) -> void:
	if not is_ally(s, id):
		return
	var c: Dictionary = Data.recruit(id)
	rec(s, id)["sold"] = true
	_lose(s, id, str(c.get("sold_line", "%s is gone. You did that." % str(c.get("name", id)))))
	shortcut(s, "knife", str(c.get("name", id)))   # everyone else in the coalition just watched you do it


static func _take_deal(s: RunState, power_id: String, deal_id: String, lines: Array) -> void:
	var power: Dictionary = Data.row("powers", "powers", power_id)
	for deal in power.get("deals", []):
		if deal.id != deal_id:
			continue
		var p: Dictionary = s.powers[power_id]
		p.deals.append(deal_id)
		p.strings += int(deal.get("strings", 1))
		for k in deal.get("gives", {}):
			s.set(k, int(s.get(k)) + int(deal.gives[k]))
		if deal.get("effect", "") == "fewer_guards":
			s.flags["sorel_advisers"] = true
		if deal.get("effect", "") == "intel":
			s.flags["hindsight"] = true
		ledger_add(s, "strings", str(power.name))
		lines.append("You took the %s deal: %s. It came with paperwork." % [str(power.name).trim_prefix("The "), str(deal.title).to_lower()])


## Walk away from a foreign power's terms (the Republic can; so can a desperate week).
static func renege(s: RunState, power_id: String) -> void:
	var p: Dictionary = s.powers.get(power_id, {})
	if p.is_empty() or int(p.strings) == 0:
		return
	p.strings = 0
	p.reneged = true
	s.legitimacy -= 2
	s.stability = clampi(s.stability - 6, 0, 100)
	ledger_add(s, "knife", str(Data.row("powers", "powers", power_id).get("name", power_id)))


# ---------- Act 3: the Republic ----------

static func _enter_republic(s: RunState) -> void:
	s.phase = "republic"
	s.act = 3
	s.event = {}
	s.article_i = 0
	var free := count_status(s, "free")
	var held := count_status(s, "occupied")
	s.stability = clampi(38 + 3 * free - 4 * held + 3 * allies(s).size() + clampi(s.legitimacy, -5, 10) - s.heat, 5, 95)
	s.flags["republic_week"] = s.week
	s.report.append("The Continuity Government is over. What replaces it is on the table in front of you.")


## What the Republic puts in front of you next:
##   {"kind": "article", "article": {...}, "options": [...]}    options carry "locked" (a reason) when barred
##   {"kind": "remnant", "event": {...}}                         the old order's people, between articles
##   {"kind": "done"}
static func republic_step(s: RunState) -> Dictionary:
	if s.phase != "republic":
		return {"kind": "done"}
	var con: Dictionary = Data.table("constitution")
	for r in con.get("remnants", []):
		if int(r.after) == s.article_i and not r.id in s.events_done and needs_ok(s, r.get("needs", {})):
			return {"kind": "remnant", "event": r}
	var arts: Array = con.get("articles", [])
	if s.article_i >= arts.size():
		return {"kind": "done"}
	var art: Dictionary = arts[s.article_i]
	var opts := []
	for o in art.options:
		var oo: Dictionary = o.duplicate(true)
		var need: Dictionary = o.get("needs", {})
		if need.has("power"):
			var p: Dictionary = s.powers.get(str(need.power), {})
			if int(p.get("strings", 0)) < int(need.get("strings", 1)):
				continue   # nobody is holding you to it: the option isn't on the table
		elif _lease_forbids(s, art, o):
			oo["locked"] = "The Meridian lease forbids it. (You signed it.)"
		opts.append(oo)
	return {"kind": "article", "article": art, "options": opts}


## Strings bite: a port lease you signed takes the workers' option off the table unless you break it.
static func _lease_forbids(s: RunState, art: Dictionary, o: Dictionary) -> bool:
	return art.id == "economy" and o.id == "councils" and int(s.powers.get("meridian", {}).get("strings", 0)) >= 2


static func republic_choose(s: RunState, option_id: String) -> void:
	var step := republic_step(s)
	var lines: Array = []   # what came of it, for the screen (s.flags.republic_lines)
	var was := stability_band(s.stability)
	match step.kind:
		"remnant":
			var e: Dictionary = step.event
			var opt: Dictionary = e.options[0]
			for o in e.options:
				if o.id == option_id:
					opt = o
			s.stability = clampi(s.stability + int(opt.get("stability", 0)), 0, 100)
			s.corruption += int(opt.get("corruption", 0))
			if opt.has("ledger"):
				ledger_add(s, str(opt.ledger))
			var said: int = s.report.size()
			_apply_effects(s, opt.get("effects", {}), lines)
			if opt.has("result"):
				lines.append(str(opt.result))
			while s.report.size() > said:
				lines.append(s.report.pop_back())
			s.events_done.append(str(e.id))
			s.weeks_played += 1
		"article":
			var opt: Dictionary = {}
			for o in step.options:
				if o.id == option_id and not o.has("locked"):
					opt = o
			if opt.is_empty():
				for o in step.options:
					if not o.has("locked"):
						opt = o
						break
			s.articles[str(step.article.id)] = str(opt.id)
			s.stability = clampi(s.stability + int(opt.get("stability", 0)), 0, 100)
			s.corruption += int(opt.get("corruption", 0))
			if opt.has("after"):
				lines.append(str(opt.after))
			if opt.has("ledger"):
				ledger_add(s, str(opt.ledger))
			if opt.has("strings"):
				s.flags["strings_kept"] = true
			for f in opt.get("keeps", []):
				if s.promises.get(f, "") == "made":
					s.promises[f] = "kept"
					s.stability = clampi(s.stability + 2, 0, 100)
					lines.append(str(Data.recruit(f).get("kept_line", "")))
			for f in opt.get("breaks", []):
				if s.promises.get(f, "") == "made":
					s.promises[f] = "broken"
					s.stability = clampi(s.stability - 5, 0, 100)
					ledger_add(s, "broken_word", str(Data.recruit(f).get("faction", f)))
					lines.append(str(Data.recruit(f).get("broken_line", "")))
			s.article_i += 1
			s.week += 1
			s.weeks_played += 1
	var now := stability_band(s.stability)
	if now != was:
		lines.append("The coalition is %s now." % now)
	s.flags["republic_lines"] = lines.filter(func(l): return str(l) != "")
	if republic_step(s).kind == "done":
		s.ending = decide_ending(s)
		s.phase = "over"


## The coalition's footing in a word (the Republic screen shows the word, never the number).
static func stability_band(v: int) -> String:
	if v >= 70:
		return "solid"
	if v >= 50:
		return "holding"
	if v >= 35:
		return "strained"
	return "coming apart"


## Scenes the rules want played (Act 3): the screen plays them after the week's stills, once each.
static func _scene(s: RunState, node: String) -> void:
	if s.flags.get("scene_" + node, false):
		return
	s.flags["scene_" + node] = true
	var q: Array = s.flags.get("scenes", [])
	q.append(node)
	s.flags["scenes"] = q


## Takes the queued scenes (the screen calls this once it is ready to play them).
static func take_scenes(s: RunState) -> Array:
	var q: Array = s.flags.get("scenes", [])
	s.flags.erase("scenes")
	return q


## The helmet rule, turned on you: in an ending where you became them (endings.json "visors"), or once you
## put your own guards in visors (the mark from The Doors), your people are shown faceless too.
static func visors(s: RunState) -> bool:
	return has_mark(s, "visors") or bool(Data.row("endings", "endings", s.ending).get("visors", false))


## Who is still standing at the end: You (unless you fell or were taken), then every living named person.
static func standing(s: RunState) -> Array:
	var out := []
	for o in s.operatives:
		if o.dead:
			continue
		if o.is_you and s.ending in ["captured", "fallen"]:
			continue
		var named: bool = o.is_you or o.is_teodor or str(o.get("id", "")) != ""
		if named:
			out.append({"name": str(o.name), "id": "you" if o.is_you else ("teodor" if o.is_teodor else str(o.get("id", "")))})
	return out


## The ending the Ledger and Corruption earned (data/endings.json holds the words and the art).
static func decide_ending(s: RunState) -> String:
	if s.ending in ["captured", "fallen", "window_closes"]:
		return s.ending
	var gives := 0
	var con: Dictionary = Data.table("constitution")
	for art in con.get("articles", []):
		for o in art.options:
			if s.articles.get(art.id, "") == o.id and o.get("give", false):
				gives += 1
	if s.corruption >= 14:
		return "new_continuity"
	if count_status(s, "occupied") >= 4:
		return "garrison"
	if strings(s) >= 4:
		return "client_state"
	if s.stability < 30:
		return "counter_coup"
	if s.corruption >= 8:
		return "long_emergency"
	if s.articles.get("center", "") == "districts" and gives >= 5 and s.stability < 55:
		return "federation"
	# The best ending is for clean hands: no blood, nothing taken by force, at most two small shortcuts.
	if s.corruption <= 1 and s.ledger.size() <= 2 and not (has_ledger(s, "killing") or has_ledger(s, "occupation") or has_ledger(s, "coup")):
		return "unowned"
	return "open_republic"


## The economy that came out of the articles (it is never picked from a menu).
static func economy(s: RunState) -> String:
	for art in Data.table("constitution").get("articles", []):
		if art.id == "economy":
			for o in art.options:
				if s.articles.get("economy", "") == o.id:
					return str(o.get("econ", ""))
	return ""


## The lines the ending reads back: one per shortcut the Ledger recorded.
static func ledger_lines(s: RunState) -> Array[String]:
	var out: Array[String] = []
	for e in s.ledger:
		var m: Dictionary = Data.row("ledger", "methods", str(e.id))
		if not m.is_empty():
			out.append(str(m.becomes))
	return out
