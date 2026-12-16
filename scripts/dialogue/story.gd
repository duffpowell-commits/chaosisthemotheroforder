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
	"res://dialogue/act2.dlg", "res://dialogue/act3.dlg"]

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
		"aid_runs": int(s.zones.depot.aid_runs), "knows_skim": bool(t.knows_skim),
		"lied": bool(t.lied), "confessed": bool(t.confessed), "path": str(t.path),
		"loyalty": str(t.loyalty), "legitimacy": int(s.legitimacy), "heat": int(s.heat),
		"week": int(s.week), "kills": int(s.kills),
	}


static func context_keys() -> Array:
	return ["aid_runs", "knows_skim", "lied", "confessed", "path", "loyalty", "legitimacy", "heat", "week", "kills",
		"trust_ok", "knows", "loss", "act", "strain", "free", "occupied",
		"ally_teodor", "ally_brisa", "ally_juno", "ally_reyk", "ally_corvina", "ally_pryce_hall",
		"lost_n", "balcony", "immunity", "visors"]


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
