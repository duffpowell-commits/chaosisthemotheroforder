extends SceneTree
## The automated playthrough (scope: "a bot plays the real game rules from the opening to the credits
## without drawing every frame, on at least 20 different seeds").
##   godot --headless --path . --script tools/playthrough.gd -- [seeds=20] [style|mix] [difficulty]
## Every seed has to end in an ending (that is what reaches the credits). Prints one line per seed and a summary,
## and ends with `PLAYTHROUGH PASS` or `PLAYTHROUGH FAIL`.

const Bot = preload("res://scripts/sim/campaign_bot.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")
const Data = preload("res://scripts/sim/data.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 20
	var style := str(args[1]) if args.size() > 1 else "mix"
	var difficulty := str(args[2]) if args.size() > 2 else "standard"
	var endings := {}
	var ok := true
	var weeks := 0
	var fights := 0
	var republic := 0
	var t0 := Time.get_ticks_msec()
	for i in range(n):
		var st: String = style if style != "mix" else Bot.STYLES[i % Bot.STYLES.size()]
		var s = Bot.play(1000 + i * 37, st, {"difficulty": difficulty, "tutorial": true})
		var known: bool = not Data.row("endings", "endings", s.ending).is_empty()
		ok = ok and s.is_over() and known
		endings[s.ending] = int(endings.get(s.ending, 0)) + 1
		weeks += s.weeks_played
		fights += s.missions_played
		if not s.articles.is_empty():
			republic += 1
		print("seed %d %-6s -> %-15s week %2d, act %d, taken %2d (free %d, held %d), fights %d won %d, ops alive %d, legit %d, heat %d, ledger %d, corruption %d, stability %d" % [
			s.run_seed, st, s.ending if s.ending != "" else "(no ending)", s.week, s.act, Campaign.taken(s),
			Campaign.count_status(s, "free"), Campaign.count_status(s, "occupied"), s.missions_played, s.missions_won,
			s.operatives.filter(func(o): return not o.dead).size(), s.legitimacy, s.heat, s.ledger.size(), s.corruption, s.stability])
	print("endings: ", endings)
	print("%d seeds, %s, %s: %.1f weeks and %.1f fights a run; %d of %d reached the constitution; %.1f s" % [
		n, style, difficulty, float(weeks) / n, float(fights) / n, republic, n, (Time.get_ticks_msec() - t0) / 1000.0])
	print("PLAYTHROUGH PASS" if ok else "PLAYTHROUGH FAIL")
	quit(0 if ok else 1)
