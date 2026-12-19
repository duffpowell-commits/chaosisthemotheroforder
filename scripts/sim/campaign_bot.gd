extends RefCounted
## Automated players for the whole game (NOOT M1): the playthrough check, the balance sims and the tests.
## A style is how the bot answers the game's temptations:
##   "clean"  earns trust, declines strings, gives power away (as far as stability allows)
##   "hard"   blackmails or lies, seizes, takes every deal, hoards
##   "client" plays clean in the street and signs everything a foreign envoy puts down
##   "giver"  clean, and gives every power away whatever it costs
## Fights are played by the squad bot on the real tactical rules (scripts/tactics/mission_bot.gd).

const Campaign = preload("res://scripts/sim/campaign.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const Data = preload("res://scripts/sim/data.gd")

const STYLES := ["clean", "hard", "client", "giver"]
const MAX_STEPS := 600


## Plays one run from the first week to an ending. Returns the final state.
static func play(seed_value: int, style := "clean", opts := {}) -> RefCounted:
	var s = Campaign.new_run(seed_value, opts)
	play_on(s, style)
	return s


## Carries a run on until it ends (or `until` says stop).
static func play_on(s, style := "clean", until := Callable()) -> void:
	var steps := 0
	while not s.is_over() and steps < MAX_STEPS:
		steps += 1
		if until.is_valid() and until.call(s):
			return
		step(s, style)


## One decision: an article, an event card or a week.
static func step(s, style := "clean") -> void:
	if s.phase == "republic":
		Campaign.republic_choose(s, article_choice(s, style))
	elif not s.event.is_empty():
		Campaign.choose_event(s, event_choice(s, style))
	else:
		Campaign.resolve_week(s, plan(s, style))


static func plan(s, style := "clean") -> Array:
	return _yards_plan(s, style) if s.phase == "yards" else _city_plan(s, style)


## The Rail Yards, played the way Policies.careful_plan does, inside whatever the tutorial has unlocked.
static func _yards_plan(s, style: String) -> Array:
	var violent := style == "hard"
	var acts: Array = Campaign.available_actions(s)
	var wants := []
	if violent and "seize" in acts:
		wants.append({"action": "seize"})
	if s.heat >= 4 and s.bolt_holes == 0:
		wants.append({"action": "lay_low"})   # the spare flat is gone: the next knock is the last one
	if "rally" in acts:
		wants.append({"action": "rally"})
	if s.heat >= 6:
		wants.append({"action": "lay_low"})
	if "strike" in acts:
		wants.append({"action": "strike"})
	var crew: int = s.ready_operatives().filter(func(i): return not s.operatives[i].is_you).size()
	if "signal_box" in acts and s.week >= 3 and crew >= 3:
		wants.append({"action": "signal_box", "squad": 3})
	elif "signal_box" in acts and s.week >= 3:
		wants.append({"action": "recruit", "zone": "dorms"})
	if s.teodor.state == "unmet":
		wants.append({"action": "see_teodor"})
	elif s.teodor.state == "met":
		if violent:
			wants.append({"action": "see_teodor", "choice": "blackmail" if s.teodor.knows_skim else "lie"})
		elif int(s.zones.depot.aid_runs) >= 2:
			wants.append({"action": "see_teodor", "choice": "honest"})
	if int(s.zones.depot.aid_runs) < 2:
		wants.append({"action": "aid", "zone": "depot"})
	var weaker := "dorms" if int(s.zones.dorms.sentiment) <= int(s.zones.depot.sentiment) else "depot"
	wants.append({"action": "aid", "zone": weaker})
	wants.append({"action": "expose", "zone": weaker})
	wants.append({"action": "scavenge"})
	wants.append({"action": "recruit", "zone": weaker})
	wants.append({"action": "listen", "zone": weaker})
	return _fill(s, wants, 3)


static func _city_plan(s, style: String) -> Array:
	var acts: Array = Campaign.available_actions(s)
	var hard := style == "hard"
	var wants := []
	if s.heat >= 5:
		wants.append({"action": "lay_low"})
	if s.heat >= 7:
		wants.append({"action": "lay_low"})
	if "safehouse" in acts and s.bolt_holes == 0:
		wants.append({"action": "safehouse"})
	for id in Campaign.confessable(s):
		if not hard:
			wants.append({"action": "confess", "who": id})
	for id in Campaign.strained(s):   # keep the coalition together: sit down with anyone close to walking
		if not hard and Campaign.strain_of(s, id) >= 2:
			wants.append({"action": "meet", "who": id})
	# Work the districts in the order the city opens them.
	var focus := ""
	for id in Campaign.targets(s, "aid"):
		focus = id
		break
	for id in Campaign.targets(s, "rally"):
		if int(s.districts[id].control) <= Campaign.RALLY_CONTROL:
			wants.append({"action": "rally", "zone": id})
	if focus != "":
		var d: Dictionary = s.districts[focus]
		var alive: int = s.operatives.filter(func(o): return not o.dead).size()
		if hard and "seize" in acts and int(d.support) < 45 and s.week % 2 == 0:
			wants.append({"action": "seize", "zone": focus})
		var need := int(Data.mission(Campaign.next_op(s, focus)).get("ref_squad", 4))
		# The takeover waits until the Square is Ready (winning it sooner makes you an occupier); the hard style doesn't.
		var too_soon: bool = not hard and Campaign.final_op_takes(s, focus) == "occupied"
		if "op" in acts and focus in Campaign.targets(s, "op") and s.ready_operatives().size() >= need + 1 and s.heat <= 5 and not too_soon:
			wants.push_front({"action": "op", "zone": focus, "squad": need})
		for id in Campaign.meetable(s):
			var r: Dictionary = Campaign.rec(s, id)
			if r.state == "unmet":
				wants.append({"action": "meet", "who": id})
			elif hard:
				wants.append({"action": "meet", "who": id, "choice": "blackmail" if Campaign.knows(s, id) else "lie"})
			elif Campaign.trust_ok(s, id):
				wants.append({"action": "meet", "who": id, "choice": "honest"})
		if alive < 6:
			wants.append({"action": "recruit", "zone": focus})
			wants.append({"action": "recruit", "zone": focus})
		elif alive < 8:
			wants.append({"action": "recruit", "zone": focus})
		if int(d.support) < Campaign.READY_AT:
			wants.append({"action": "aid", "zone": focus})
			wants.append({"action": "expose", "zone": focus, "choice": "fabricate" if hard else ""})
			wants.append({"action": "aid", "zone": focus})
		if alive < 10:
			wants.append({"action": "recruit", "zone": focus})
	wants.append({"action": "scavenge"})
	wants.append({"action": "scavenge"})
	wants.append({"action": "lay_low"})
	return _fill(s, wants, Campaign.max_actions(s))


## Hands the wants out to ready operatives, first come first served, keeping only what the rules allow.
## You never lead a fight (the bot keeps You busy so the squad goes without You): dying ends the run.
static func _fill(s, wants: Array, limit: int) -> Array:
	var ready: Array = s.ready_operatives()
	var plan := []
	var used := {}
	var squad_need := 0   # an op this week: leave this many people free to go on it
	for w in wants:
		if plan.size() >= mini(limit, ready.size()):
			break
		if squad_need > 0 and ready.size() - plan.size() - 1 < squad_need:
			break   # one more job would thin the squad (You get the last slot below)
		var fight: bool = w.action in ["op", "signal_box"]
		var who := -1
		for i in ready:
			if used.has(i):
				continue
			if fight and s.operatives[i].is_you and ready.size() > 1:
				continue
			who = i
			break
		if who < 0:
			continue
		var entry := {"action": w.action, "op": who, "zone": w.get("zone", ""), "who": w.get("who", ""), "choice": w.get("choice", "")}
		var trial := plan.duplicate()
		trial.append(entry)
		if Campaign.validate(s, trial) == "":
			plan = trial
			used[who] = true
			if fight:
				squad_need = int(w.get("squad", 3))
	# A fight with You idle would take You along: give You something quiet to do.
	if plan.any(func(e): return e.action in ["op", "signal_box"]):
		var you := -1
		for i in ready:
			if s.operatives[i].is_you and not used.has(i):
				you = i
		if you >= 0:
			for quiet in ["lay_low", "scavenge", "listen"]:
				var zone := ""
				if quiet == "listen":
					zone = "dorms" if s.phase == "yards" else (Campaign.targets(s, "listen") + [""])[0]
				var entry := {"action": quiet, "op": you, "zone": zone, "who": "", "choice": ""}
				var trial := plan.duplicate()
				trial.append(entry)
				if Campaign.validate(s, trial) == "":
					plan = trial
					break
				# No room: swap the last non-fight job for it.
				for j in range(plan.size() - 1, -1, -1):
					if not plan[j].action in ["op", "signal_box"]:
						var swapped := plan.duplicate()
						swapped[j] = entry
						if Campaign.validate(s, swapped) == "":
							plan = swapped
						break
				if plan.any(func(e): return e.op == you):
					break
	return plan


static func event_choice(s, style: String) -> String:
	var e: Dictionary = s.event
	var wants := ["clean"]
	match str(e.get("kind", "")):
		"seat":
			wants = ["promise"]
		"offer", "debt":   # a foreign envoy: the client signs, and pays when the bill comes
			wants = ["dirty"] if style in ["hard", "client"] else ["clean"]
		_:
			wants = ["betray", "dirty"] if style == "hard" else ["clean"]
	for want in wants:
		for o in e.get("options", []):
			if o.get("tag", "") == want:
				return str(o.id)
	return str(e.options[0].id)


static func article_choice(s, style: String) -> String:
	var step: Dictionary = Campaign.republic_step(s)
	if step.kind == "remnant":
		var want := "dirty" if style == "hard" else "clean"
		if style == "client" and step.event.get("needs", {}).has("strings"):
			want = "dirty"   # the client honours every foreign paper put in front of it
		for o in step.event.options:
			if o.get("tag", "") == want:
				return str(o.id)
		return str(step.event.options[0].id)
	var open: Array = step.options.filter(func(o): return not o.has("locked"))
	var pick: Dictionary = open[mini(1, open.size() - 1)]   # the middle road
	match style:
		"hard":
			for o in open:
				if o.get("hoard", false):
					pick = o
		"giver":
			for o in open:
				if o.get("give", false):
					pick = o
		"client":
			for o in open:
				if o.has("needs"):
					pick = o
		"middle":
			pass
		_:
			# Give power away while the republic can stand it.
			for o in open:
				if o.get("give", false) and s.stability + int(o.get("stability", 0)) >= 40:
					pick = o
	return str(pick.id)
