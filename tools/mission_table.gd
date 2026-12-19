extends SceneTree
## The 60 to 70 table (scope definition): on standard, for each tactical mission, at least one squad member
## gets off the map alive in 60 to 70 percent of automated runs (300 runs or more per mission).
##   godot --headless --path . --script tools/mission_table.gd -- [runs=300] [difficulty|all] [tune] [mission_id] [seeds N]
## Each row is a mission at its reference squad and its own numbers on that difficulty (Campaign.level), played by
## the quiet squad bot on the real rules. Story and brutal are held to the scope doc's proposed bands (80 to 90,
## 40 to 50). `tune` searches each level's knob for the middle of its band and prints TUNE lines (it changes no
## file; tools/apply_tune.py writes them into data/missions.json). `seeds N` measures on a different set of fights.
## Ends with `TABLE PASS` when every standard row is inside 60 to 70, else `TABLE FAIL`.

const Battle = preload("res://scripts/tactics/battle.gd")
const Bot = preload("res://scripts/tactics/mission_bot.gd")
const Data = preload("res://scripts/sim/data.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")

## Bands per level: standard is the scope's definition; story and brutal are the scope doc's proposed bands.
const BANDS := {"story": [80.0, 90.0], "standard": [60.0, 70.0], "brutal": [40.0, 50.0]}
const REF_NAMES := ["You", "Mara", "Kesh", "Teodor", "Ilse", "Dov"]
const REF_CLS := ["talker", "medic", "scout", "steward", "shooter", "steward"]

static var seed_base := 7001   # `seeds N` on the command line measures on a different set of fights


static func ref_squad(n: int) -> Array:
	var out := []
	for i in range(n):
		out.append({"name": REF_NAMES[i], "op": i, "is_you": i == 0, "cls": REF_CLS[i]})
	return out


## {out: % of runs someone got out, won: % objective done, clean: % won with no kills, dead: avg our dead, turns}
## guards / extra_pct / wave_n below zero mean "the mission's own number for this level".
static func measure(def: Dictionary, runs: int, difficulty: String, guards := -1, extra_pct := -1, wave_n := -1) -> Dictionary:
	var out := 0
	var won := 0
	var clean := 0
	var dead := 0
	var turns := 0
	var lv: Dictionary = Campaign.level(def, difficulty)
	var g: int = int(lv.guards) if guards < 0 else guards
	for i in range(runs):
		var params := {"mission": def.id, "guards": maxi(1, g), "legitimacy": 2, "seed": seed_base + i * 13,
			"squad": ref_squad(int(def.get("ref_squad", 4))), "difficulty": difficulty,
			"extra_pct": int(lv.extra_pct) if extra_pct < 0 else extra_pct, "wave_n": int(lv.wave_n) if wave_n < 0 else wave_n}
		if lv.has("baton"):
			params["baton"] = int(lv.baton)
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
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a == "seeds" and i + 1 < args.size():
			seed_base = int(args[i + 1])
			i += 1
		elif a.is_valid_int():
			runs = int(a)
		elif a == "all":
			levels = ["story", "standard", "brutal"]
		elif a in ["story", "standard", "brutal"]:
			levels = [a]
		elif a == "tune":
			tune = true
		else:
			only = a
		i += 1
	var ok := true
	var inside_n := 0
	var rows := 0
	if not tune:
		print("%d runs per row, seeds from %d" % [runs, seed_base])
		print("mission            | level    | squad | guards | +chance | waves | someone out | objective | clean | our dead | turns")
	for def in Data.rows("missions", "missions"):
		if only != "" and def.id != only:
			continue
		for level in levels:
			if tune:
				_tune_level(def, runs, level)
				continue
			var m := measure(def, runs, level)
			var band: Array = BANDS[level]
			var inside: bool = m.out >= band[0] and m.out <= band[1]
			rows += 1
			inside_n += 1 if inside else 0
			if level == "standard":
				ok = ok and inside
			var lv: Dictionary = Campaign.level(def, level)
			print("%-18s | %-8s | %5d | %6d | %6d%% | %5d | %10.1f%% | %8.1f%% | %4.1f%% | %8.2f | %5.1f%s" % [def.id, level, int(def.get("ref_squad", 4)),
				int(lv.guards) + int(def.get("extra", 0)), int(lv.extra_pct), int(lv.wave_n), m.out, m.won, m.clean, m.dead, m.turns,
				"" if inside else "   <-- outside %d-%d" % [int(band[0]), int(band[1])]])
	if not tune:
		print("%d of %d rows inside their band" % [inside_n, rows])
		print("TABLE PASS" if ok else "TABLE FAIL")
	quit(0 if ok or tune else 1)


## One measurement with the knob at step n (and a chance pct of one more step).
func _at(def: Dictionary, runs: int, level: String, waves: bool, n: int, pct: int) -> float:
	if waves:
		return measure(def, runs, level, int(def.get("guards", 4)), pct, n).out
	return measure(def, runs, level, n, pct, int(def.get("wave_n", 0))).out


## Tunes one mission on one level to the middle of its band and prints a line a script can read:
##   TUNE {"id": ..., "level": ..., "guards": n, "extra_pct": n, "wave_n": n, "out": pct}
## Stealth missions move guards (and a chance of one more); strikes and marches move the police waves.
func _tune_level(def: Dictionary, runs: int, level: String) -> void:
	var target: float = (float(BANDS[level][0]) + float(BANDS[level][1])) / 2.0
	var waves: bool = str(def.get("kind", "upload")) in ["hold", "escort"]
	var top: int = 6 if waves else (def.routes as Array).size() - int(def.get("extra", 0))
	var lo: int = 0 if waves else 1
	# Walk the whole knob quickly, then settle the step that straddles the target at full runs.
	var quick := mini(runs, 120)
	var a := lo   # the last step still at or above the target
	for n in range(lo, top + 1):
		var o := _at(def, quick, level, waves, n, 0)
		if o >= target:
			a = n
		elif o < target - 25.0:
			break
	var here := _at(def, runs, level, waves, a, 0)
	var best := {"n": a, "pct": 0, "out": here}
	if here > target and a < top:
		var next := _at(def, runs, level, waves, a + 1, 0)
		if absf(next - target) < absf(float(best.out) - target):
			best = {"n": a + 1, "pct": 0, "out": next}
		if next < here:
			# The chance of one more step that lands on the target: a first guess on the straight line between the
			# two whole steps, then bisection (a wave's chance compounds over the turns, so the line is only a guess).
			var p_lo := 0     # out is above the target here
			var p_hi := 100   # and below it here
			var p: int = clampi(roundi(100.0 * (here - target) / (here - next)), 1, 99)
			for attempt in range(6):
				var m := _at(def, runs, level, waves, a, p)
				if absf(m - target) < absf(float(best.out) - target):
					best = {"n": a, "pct": p, "out": m}
				if absf(m - target) <= 1.5:
					break
				if m > target:
					p_lo = p
				else:
					p_hi = p
				if p_hi - p_lo <= 1:
					break
				p = (p_lo + p_hi) / 2
	print("TUNE %s" % JSON.stringify({"id": def.id, "level": level, "guards": int(def.get("guards", 4)) if waves else int(best.n),
		"extra_pct": int(best.pct), "wave_n": int(best.n) if waves else int(def.get("wave_n", 0)), "out": snappedf(float(best.out), 0.1)}))
