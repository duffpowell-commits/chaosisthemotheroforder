extends RefCounted
## Glue between the week loop and Teodor's scenes (docs/slice-spec.md §7).
## Pure functions, so the headless tests can drive a run exactly like the UI:
##   1. pre_scenes() before the week resolves; their `choice` fills the plan.
##   2. Rules.resolve_week().
##   3. post_beats() for what happened to Teodor (betrayal, found out, ...).

const Dialogue = preload("res://scripts/dialogue/dialogue.gd")
const SCRIPT_PATH := "res://dialogue/teodor.dlg"
## Every script file; nodes from all of them share one namespace (lint catches duplicates across files).
const SCRIPT_PATHS := ["res://dialogue/teodor.dlg", "res://dialogue/chapter1.dlg", "res://dialogue/act1.dlg",
	"res://dialogue/act2.dlg", "res://dialogue/act3.dlg", "res://dialogue/first_weeks.dlg"]

## The scenes that open the first weeks (dialogue/first_weeks.dlg).
const WEEK_NODES := ["week_1", "week_2", "week_3", "week_4", "week_5", "week_6", "yards_lost", "city_first",
	"ledger_first", "heat_five", "flour_gone"]

## Every scene the game can start directly.
const ALL_NODES := ["meet", "talk", "confess", "strike", "confess_stayed", "confess_left", "found_out", "betrayal",
	"joined_trust", "joined_leverage", "joined_lie", "dream"]

## Who appears in a scene's portrait, by speaker name. In assets/, not docs/: docs/ is
## excluded from every export, so portraits there never shipped (Nov 25 review).
const PORTRAITS := {
	"TEODOR": "res://assets/portraits/teodor_dialogue.png",
	"MARA": "res://assets/portraits/mara_dialogue.png",
	"KESH": "res://assets/portraits/kesh_dialogue.png",
}

static var _cache := {}


static func load_nodes() -> Dictionary:
	if _cache.is_empty():
		var text := ""
		for path in SCRIPT_PATHS:
			if not FileAccess.file_exists(path):
				continue   # a later act's script that hasn't been written yet
			var f := FileAccess.open(path, FileAccess.READ)
			if f == null:
				push_error("story: can't open " + path)
				return {}
			text += f.get_as_text() + "\n"
		_cache = Dialogue.parse(text)
	return _cache


## What a scene's conditions can see.
static func context(s) -> Dictionary:
	var t: Dictionary = s.teodor
	return {
		"wait_for_aid": false, "aid_runs": int(s.zones.depot.aid_runs), "knows_skim": bool(t.knows_skim),
		"lied": bool(t.lied), "confessed": bool(t.confessed), "path": str(t.path),
		"loyalty": str(t.loyalty), "legitimacy": int(s.legitimacy), "heat": int(s.heat),
		"week": int(s.week), "kills": int(s.kills),
		"fed": int(s.zones.dorms.aid_runs) + int(s.zones.depot.aid_runs) > 0, "aired": bool(s.broadcast_aired),
	}


static func context_keys() -> Array:
	return ["wait_for_aid", "aid_runs", "knows_skim", "lied", "confessed", "path", "loyalty", "legitimacy", "heat", "week", "kills",
		"trust_ok", "knows", "loss", "act", "strain", "free", "occupied",
		"ally_teodor", "ally_brisa", "ally_juno", "ally_reyk", "ally_corvina", "ally_pryce_hall",
		"lost_n", "balcony", "immunity", "visors", "fed", "aired"]


# ---------- the first weeks: Mara and Kesh say why, before you plan (Dec 31, 2026) ----------

const EXTRAS := ["ledger_first", "heat_five", "flour_gone"]

## The scenes this week opens with, in order: the week's own, then at most one of EXTRAS, about something that has just
## happened for the first time. A week that has had its extra (flags.extra_week) gets no other: the rest wait their turn. Only a first run has them (flags.tutorial), each plays once (flags.talks), and nothing in them touches
## the rules. A save from before they existed has no flags.talks and carries on as it was. Both of them have to be alive.
static func week_scenes(s) -> Array[String]:
	var out: Array[String] = []
	var seen = s.flags.get("talks")
	if not bool(s.flags.get("tutorial", false)) or not seen is Array or s.is_over():
		return out
	if s.operatives.any(func(o): return o.name in ["Mara", "Kesh"] and o.dead):
		return out
	if s.phase == "yards":
		out.append("week_%d" % int(s.week))
	elif s.phase == "city" and int(s.week) == int(s.flags.get("city_week", -1)):
		if s.yards_outcome == "window_closes":
			out.append("yards_lost")
		out.append("city_first")
	elif s.phase != "city" or int(s.act) > 1:
		return out
	if int(s.flags.get("extra_week", -1)) == int(s.week):
		return out.filter(func(n): return not n in seen and has_node(n))
	for now in [["ledger_first", not s.ledger.is_empty()], ["heat_five", int(s.heat) >= 5], ["flour_gone", int(s.supplies) < 2]]:
		if now[1] and not now[0] in seen:
			out.append(now[0])
			break
	return out.filter(func(n): return not n in seen and has_node(n))


## Watched or skipped, it is done.
static func saw(s, node: String) -> void:
	var seen: Array = s.flags.get("talks", [])
	if not node in seen:
		seen.append(node)
	s.flags["talks"] = seen
	if node in EXTRAS:
		s.flags["extra_week"] = int(s.week)


# ---------- every other key recruit (NOOT M3): the same three paths, their own scenes ----------
# Scenes are named <recruit id>_<beat>: meet, talk, joined_trust / joined_leverage / joined_lie,
# found_out, betrayal, confess_stayed, confess_left. A recruit with no scenes written yet still works:
# the planner asks "how?" itself and the report carries the outcome.

static func has_node(name: String) -> bool:
	return load_nodes().has(name)


## What a recruit's scene can test: Teodor's keys (for shared lines) plus their own.
static func context_for(s, who: String) -> Dictionary:
	var Campaign = load("res://scripts/sim/campaign.gd")
	var ctx := context(s)
	# Teodor’s honest reply follows the same district deliveries as Campaign.trust_ok in the city.
	if s.phase == "city" and s.districts.has("rail_yards"):
		ctx["aid_runs"] = int(s.districts.rail_yards.get("aid_runs", ctx.aid_runs))
	var r: Dictionary = Campaign.rec(s, who)
	ctx["trust_ok"] = Campaign.trust_ok(s, who) if who != "" and not r.is_empty() else false
	ctx["knows"] = Campaign.knows(s, who) if who != "" and not r.is_empty() else false
	ctx["loss"] = str(s.hero.get("loss", ""))
	ctx["act"] = int(s.act)
	ctx["strain"] = Campaign.strain_of(s, who) if who != "" else 0
	ctx["free"] = Campaign.count_status(s, "free")
	ctx["occupied"] = Campaign.count_status(s, "occupied")
	var lost := 0
	for id in ["teodor", "brisa", "juno", "reyk", "corvina", "pryce_hall"]:
		ctx["ally_" + id] = Campaign.is_ally(s, id)
		if Campaign.fate(s, id) in ["walked", "sold", "betrayed", "found_out", "fell"]:
			lost += 1
	ctx["lost_n"] = lost
	ctx["balcony"] = Campaign.has_mark(s, "balcony")
	ctx["immunity"] = Campaign.has_mark(s, "immunity")
	ctx["visors"] = Campaign.has_mark(s, "visors")
	if who != "" and who != "teodor" and not r.is_empty():
		ctx["lied"] = bool(r.get("lied", false))
		ctx["confessed"] = bool(r.get("confessed", false))
		ctx["path"] = str(r.get("path", ""))
		ctx["loyalty"] = str(r.get("loyalty", ""))
	return ctx


## The recruit a scene belongs to ("" for Teodor's unprefixed scenes and anything else).
static func who_of(node: String) -> String:
	var Data = load("res://scripts/sim/data.gd")
	for c in Data.cast():
		if c.get("kind", "") == "key" and node.begins_with(str(c.id) + "_"):
			return str(c.id)
	return ""


## Only an earlier Rail Yards delivery can change this meeting's answer.
static func waiting_meeting(s, plan: Array) -> Dictionary:
	if s.phase != "city" or s.teodor.state != "met":
		return {}
	var Campaign = load("res://scripts/sim/campaign.gd")
	if Campaign.trust_ok(s, "teodor"):
		return {}
	var earlier_aid := false
	for entry in plan:
		if entry.action == "aid" and entry.get("zone") == "rail_yards":
			earlier_aid = true
		if entry.action == "meet" and entry.get("who") == "teodor":
			return entry if earlier_aid else {}
	return {}


## City weeks: scenes to play before the week resolves ([{node, entry}]). A "talk" scene sets `choice`.
static func city_pre_scenes(s, plan: Array) -> Array:
	var Campaign = load("res://scripts/sim/campaign.gd")
	var out := []
	for i in range(plan.size()):
		if plan[i].action != "meet":
			continue
		var who := str(plan[i].get("who", ""))
		var state := str(Campaign.rec(s, who).get("state", ""))
		var node := who + ("_meet" if state == "unmet" else "_talk")
		if who == "teodor":
			node = "meet" if state == "unmet" else "talk"
		if state == "ally":
			node = who + "_sitdown"   # an ally who is uneasy: you go and listen
		if has_node(node):
			out.append({"node": node, "entry": i})
	return out


## A snapshot of every key recruit before the week, for city_post_beats.
static func recruits_before(s) -> Dictionary:
	var out := {}
	for id in s.recruits:
		out[id] = s.recruits[id].duplicate(true)
	out["teodor"] = s.teodor.duplicate(true)
	return out


## City weeks: scenes for what the week did to each key recruit.
static func city_post_beats(before: Dictionary, s, plan: Array) -> Array[String]:
	var Campaign = load("res://scripts/sim/campaign.gd")
	var out: Array[String] = []
	var Data = load("res://scripts/sim/data.gd")
	for c in Data.cast():
		if c.get("kind", "") != "key":
			continue
		var id := str(c.id)
		var was: Dictionary = before.get(id, {})
		var now: Dictionary = Campaign.rec(s, id)
		if was.is_empty() or now.is_empty():
			continue
		var prefix := "" if id == "teodor" else id + "_"
		var node := ""
		var confessed_now := plan.any(func(p): return p.action == "confess" and p.get("who", "") == id)
		if confessed_now:
			node = prefix + ("confess_stayed" if now.state == "ally" else "confess_left")
		elif was.state != "ally" and now.state == "ally":
			node = prefix + "joined_" + str(now.path)
		elif was.state == "ally" and now.state == "lost":
			if now.get("betrayed", false) and not was.get("betrayed", false):
				node = prefix + "betrayal"
			elif now.get("walked", false) and not was.get("walked", false):
				node = id + "_walked"
			elif was.get("lied", false) and not was.get("confessed", false):
				node = prefix + "found_out"
		if node != "" and has_node(node):
			out.append(node)
	return out


## The city clears its report before resolving jobs. Only an executed honest
## meeting writes one of these lines, even if a later takeover ends the week.
static func teodor_answer(s) -> String:
	var Campaign = load("res://scripts/sim/campaign.gd")
	var name: String = Campaign.Data.recruit("teodor").name
	if Campaign.TRUST_ACCEPTED % name in s.report:
		return "honest_yes"
	if Campaign.TRUST_DECLINED % [name, Campaign.trust_hint("teodor")] in s.report:
		return "honest_no"
	return ""


## A prior lie can precede a walkout. Only a report of the actual loss
## contradicts that flag. Reject conflicting accounts before choosing a scene.
static func _loss_beat(s, c: Dictionary, r: Dictionary) -> String:
	for flag in ["fell", "sold", "walked", "betrayed", "lied", "confessed"]:
		if not r.get(flag, false) is bool:
			return ""
	if r.get("fell", false) or r.get("sold", false) or c.sold_line in s.report:
		return ""
	var Campaign = load("res://scripts/sim/campaign.gd")
	var walked: bool = r.get("walked", false)
	var betrayed: bool = r.get("betrayed", false)
	if (r.get("confessed", false) and not r.get("lied", false)) or (betrayed and r.get("lied", false)):
		return ""
	var confessed: bool = Campaign.CONFESSION_LEFT % c.name in s.report
	var discovered: bool = Campaign.LIE_DISCOVERED % c.name in s.report
	var betrayal_report: bool = Campaign.STRAIN_BETRAYAL % c.name in s.report or Campaign.RAID_BETRAYAL % c.name in s.report
	if (c.walks in s.report and not walked) or (betrayal_report and not betrayed):
		return ""
	if int(walked) + int(betrayed) + int(confessed) + int(discovered) != 1:
		return ""
	if walked or betrayed:
		return "walked" if walked else "betrayal"
	if not r.get("lied", false) or r.get("confessed", false):
		return ""
	return "confess_left" if confessed else "found_out"


## A saved reply is followed only by city_post_beats in cast order and
## the two possible district scenes. Reject the whole queue before playing any of it.
static func valid_reply(s, pending) -> bool:
	if not pending is Dictionary or not pending.get("nodes") is Array or not pending.get("line") is int:
		return false
	var scene = pending.get("scene", 0)  # Legacy saves are still on the initial answer.
	if not scene is int or scene < 0 or scene > pending.nodes.size() or pending.line < 0:
		return false
	if not _valid_reply_nodes(s, pending.nodes):
		return false
	if scene == pending.nodes.size():
		return pending.line == 0  # Report awaiting explicit dismissal.
	# Count visible lines, including branches in the two district scenes.
	var node: String = pending.nodes[scene]
	var runner := Dialogue.Runner.new(load_nodes(), context_for(s, who_of(node)))
	runner.start(node)
	for i in range(pending.line):
		if runner.next().type != "line":
			return false
	return runner.next().type == "line"


static func _valid_reply_nodes(s, nodes: Array) -> bool:
	if nodes.is_empty() or s.ending == "fallen":
		return false
	var accepted: bool = s.teodor.state == "ally" and s.teodor.path == "trust"
	if not accepted and s.teodor.state != "met":
		return false
	var answer := "honest_yes" if accepted else "honest_no"
	if s.phase == "republic" and teodor_answer(s) != answer:
		return false
	if not nodes[0] is String or nodes[0] != answer:
		return false
	var i := 1
	if accepted:
		if nodes.size() < 2 or not nodes[1] is String or nodes[1] != "joined_trust":
			return false
		i += 1
	var Data = load("res://scripts/sim/data.gd")
	for c in Data.cast():
		if i == nodes.size():
			return true
		if not nodes[i] is String:
			return false
		if c.kind != "key" or c.id == "teodor" or not nodes[i].begins_with(c.id + "_"):
			continue
		var r: Dictionary = s.recruits.get(c.id, {})
		var beat: String = nodes[i].trim_prefix(c.id + "_")
		if not has_node(nodes[i]):
			return false
		match r.get("state", ""):
			"ally":
				if beat != "joined_" + str(r.path) and not (beat == "confess_stayed" and r.get("confessed", false)):
					return false
			"lost":
				if beat != _loss_beat(s, c, r):
					return false
			_:
				return false
		i += 1
	for scene in ["kell_open", "square_falls"]:
		if i < nodes.size() and nodes[i] is String and nodes[i] == scene and s.flags.get("scene_" + scene, false):
			i += 1
	return i == nodes.size()


## Whose face a line is spoken with: the three painted casts, or the recruit's (recoloured) stand-in.
static func portrait(speaker: String) -> String:
	if PORTRAITS.has(speaker):
		return PORTRAITS[speaker]
	var Data = load("res://scripts/sim/data.gd")
	for c in Data.cast():
		if str(c.get("short", c.name)).to_upper() == speaker or str(c.id).to_upper() == speaker:
			return str(c.get("portrait", ""))
	return ""


## Scenes to play before the week resolves: [{node, entry}], entry = index in plan.
static func pre_scenes(s, plan: Array) -> Array:
	var out := []
	for i in range(plan.size()):
		match plan[i].action:
			"see_teodor":
				out.append({"node": "meet" if s.teodor.state == "unmet" else "talk", "entry": i})
			"confess":
				out.append({"node": "confess", "entry": i})
			"strike":
				out.append({"node": "strike", "entry": i})
	return out


## Scenes for what the week did to Teodor. `before` is his state before resolving.
static func post_beats(before: Dictionary, after: Dictionary, plan: Array) -> Array[String]:
	var out: Array[String] = []
	var confessed_now := plan.any(func(p): return p.action == "confess")
	if confessed_now:
		out.append("confess_stayed" if after.state == "ally" else "confess_left")
		return out
	# Dec 1: the week he joins, a personal scene for the way you got him (words only).
	if before.state != "ally" and after.state == "ally" and after.path in ["trust", "leverage", "lie"]:
		out.append("joined_" + str(after.path))
	if before.state == "ally" and after.state == "lost":
		if after.betrayed and not before.betrayed:
			out.append("betrayal")
		elif before.lied and not before.confessed:
			out.append("found_out")
	return out
