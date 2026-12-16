extends RefCounted
## Glue between the week loop and Teodor's scenes (docs/slice-spec.md §7).
## Pure functions, so the headless tests can drive a run exactly like the UI:
##   1. pre_scenes() before the week resolves; their `choice` fills the plan.
##   2. Rules.resolve_week().
##   3. post_beats() for what happened to Teodor (betrayal, found out, ...).

const Dialogue = preload("res://scripts/dialogue/dialogue.gd")
const SCRIPT_PATH := "res://dialogue/teodor.dlg"
## Every script file; nodes from all of them share one namespace (lint catches duplicates across files).
const SCRIPT_PATHS := ["res://dialogue/teodor.dlg", "res://dialogue/chapter1.dlg"]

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
	return ["aid_runs", "knows_skim", "lied", "confessed", "path", "loyalty", "legitimacy", "heat", "week", "kills"]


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
