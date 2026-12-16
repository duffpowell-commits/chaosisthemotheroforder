extends SceneTree
## The 60 to 70 table (scope definition): on standard, for each tactical mission, at least one squad member
## gets off the map alive in 60 to 70 percent of automated runs (300 runs or more per mission).
##   godot --headless --path . --script tools/mission_table.gd -- [runs=300] [difficulty|all] [tune] [mission_id]
## Each row is a mission at its reference squad and its own guard count on that difficulty, played by the
## quiet squad bot on the real rules. `tune` searches guards and extra_pct for the 65 percent midpoint on
## standard and prints the values to put in data/missions.json (it changes no file).
## Ends with `TABLE PASS` when every standard row is inside 60 to 70, else `TABLE FAIL`.

const Battle = preload("res://scripts/tactics/battle.gd")
const Bot = preload("res://scripts/tactics/mission_bot.gd")
const Data = preload("res://scripts/sim/data.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")

const REF_NAMES := ["You", "Mara", "Kesh", "Teodor", "Ilse", "Dov"]
const REF_CLS := ["talker", "medic", "scout", "steward", "shooter", "steward"]


static func ref_squad(n: int) -> Array:
	var out := []
	for i in range(n):
		out.append({"name": REF_NAMES[i], "op": i, "is_you": i == 0, "cls": REF_CLS[i]})
	return out


## {out: % of runs someone got out, won: % objective done, clean: % won with no kills, dead: avg our dead, turns}
static func measure(def: Dictionary, runs: int, difficulty: String, guards := -1, extra_pct := -1, wave_n := -1) -> Dictionary:
	var out := 0
	var won := 0
	var clean := 0
	var dead := 0
	var turns := 0
	var g: int = (int(def.get("guards", 4)) if guards < 0 else guards) + int(Campaign.DIFF[difficulty].guards)
	for i in range(runs):
		var params := {"mission": def.id, "guards": maxi(1, g), "legitimacy": 2, "seed": 7001 + i * 13,
			"squad": ref_squad(int(def.get("ref_squad", 4))), "difficulty": difficulty}
		if extra_pct >= 0:
			params["extra_pct"] = extra_pct
		if wave_n >= 0:
			params["wave_n"] = wave_n
		var b = Bot.play(params, false)
		var r: Dictionary = b.mission_result()
		if not r.out.is_empty():
			out += 1
		if r.success:
			won += 1
			if int(r.kills) == 0:
				clean += 1
		dead += r.dead.size()
		turns += b.turn
	return {"out": 100.0 * out / runs, "won": 100.0 * won / runs, "clean": 100.0 * clean / runs,
		"dead": float(dead) / runs, "turns": float(turns) / runs}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := 300
	var levels := ["standard"]
	var tune := false
	var only := ""
	for a in args:
		if a.is_valid_int():
			runs = int(a)
		elif a == "all":
			levels = ["story", "standard", "brutal"]
		elif a in ["story", "standard", "brutal"]:
			levels = [a]
		elif a == "tune":
			tune = true
		else:
			only = a
	var ok := true
	print("mission            | level    | squad | guards | someone out | objective | clean | our dead | turns")
	for def in Data.rows("missions", "missions"):
		if only != "" and def.id != only:
			continue
		for level in levels:
			var m := measure(def, runs, level)
			var inside: bool = m.out >= 60.0 and m.out <= 70.0
			if level == "standard":
				ok = ok and inside
			print("%-18s | %-8s | %5d | %6d | %10.1f%% | %8.1f%% | %4.1f%% | %8.2f | %5.1f%s" % [def.id, level, int(def.get("ref_squad", 4)),
				int(def.get("guards", 4)) + int(def.get("extra", 0)) + int(Campaign.DIFF[level].guards), m.out, m.won, m.clean, m.dead, m.turns,
				"" if level != "standard" or inside else "   <-- outside 60-70"])
		if tune:
			_tune(def, runs)
	print("TABLE PASS" if ok else "TABLE FAIL")
	quit(0 if ok else 1)


## Finds guards + extra_pct that put "someone out" nearest 65% on standard.
func _tune(def: Dictionary, runs: int) -> void:
	if str(def.get("kind", "upload")) in ["hold", "escort"]:
		_tune_waves(def, runs)
		return
	var best := {}
	var routes: int = (def.routes as Array).size()
	var prev := {}
	for g in range(1, routes + 1):
		var m := measure(def, runs, "standard", g, 0)
		if best.is_empty() or absf(m.out - 65.0) < absf(best.out - 65.0):
			best = {"guards": g, "extra_pct": 0, "out": m.out}
		# Between two whole guard counts that straddle 65: a chance of the extra guard lands in between.
		if not prev.is_empty() and prev.out > 65.0 and m.out < 65.0:
			var pct := clampi(roundi(100.0 * (prev.out - 65.0) / maxf(0.1, prev.out - m.out)), 0, 100)
			var mm := measure(def, runs, "standard", g - 1, pct)
			if absf(mm.out - 65.0) < absf(best.out - 65.0):
				best = {"guards": g - 1, "extra_pct": pct, "out": mm.out}
		prev = m
		if m.out < 40.0:
			break
	print("    tune %s: guards %d (before extra %d), extra_pct %d -> someone out %.1f%%" % [def.id, int(best.guards), int(def.get("extra", 0)), int(best.extra_pct), best.out])


## A strike or a march is balanced on its waves: police per wave, plus a chance of one more.
func _tune_waves(def: Dictionary, runs: int) -> void:
	var best := {}
	var prev := {}
	for n in range(0, 6):
		var m := measure(def, runs, "standard", -1, 0, n)
		if best.is_empty() or absf(m.out - 65.0) < absf(best.out - 65.0):
			best = {"wave_n": n, "extra_pct": 0, "out": m.out, "won": m.won}
		if not prev.is_empty() and prev.out > 65.0 and m.out < 65.0:
			var pct := clampi(roundi(100.0 * (prev.out - 65.0) / maxf(0.1, prev.out - m.out)), 0, 100)
			var mm := measure(def, runs, "standard", -1, pct, n - 1)
			if absf(mm.out - 65.0) < absf(best.out - 65.0):
				best = {"wave_n": n - 1, "extra_pct": pct, "out": mm.out, "won": mm.won}
		prev = m
		if m.out < 40.0:
			break
	print("    tune %s: wave_n %d, extra_pct %d -> someone out %.1f%%, objective %.1f%%" % [def.id, int(best.wave_n), int(best.extra_pct), best.out, best.won])
