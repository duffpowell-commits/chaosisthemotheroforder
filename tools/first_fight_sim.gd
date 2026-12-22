extends SceneTree
## What happens to a new player's run in the first fight: NEW GAME with the lessons on, week 1 worked by the bot,
## then You, Mara and Kesh into the Signal Box in week 2, fought by the squad bot on the real rules.
##   godot --headless --path . --script tools/first_fight_sim.gd -- [runs=300] [difficulty=standard]
## Prints how many runs end right there, and how many of the rest reach the city. No PASS or FAIL: it measures.

const Campaign = preload("res://scripts/sim/campaign.gd")
const Bot = preload("res://scripts/sim/campaign_bot.gd")
const Fight = preload("res://scripts/tactics/mission_bot.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 300
	var level := str(args[1]) if args.size() > 1 else "standard"
	var fought := 0
	var aired := 0
	var you_down := 0
	var ended := 0
	var dead := 0
	var city := 0
	var someone := 0
	var guards := 0
	for i in range(n):
		var s = Campaign.new_run(5000 + i * 31, {"difficulty": level, "tutorial": true})
		Bot.step(s, "clean")
		s.event = {}
		if s.week != 2 or s.ready_operatives().size() < 3:
			continue
		fought += 1
		var plan := [{"action": "signal_box", "op": 1, "zone": "", "choice": "", "who": ""}]
		Campaign.begin_resolve(s, plan)
		var fight = Fight.play(Campaign.mission_params(s, plan), false)
		var r: Dictionary = fight.mission_result()
		guards += fight.units.filter(func(u): return u.name.begins_with("Guard")).size()
		if not r.out.is_empty():
			someone += 1
		Campaign.finish_resolve(s, plan, r)
		var you: Dictionary = s.operatives[0]
		if s.broadcast_aired:
			aired += 1
		if you.dead or int(you.out_weeks) > 0:
			you_down += 1
		dead += s.operatives.filter(func(o): return o.dead).size()
		if s.is_over():
			ended += 1
			continue
		Bot.play_on(s, "clean", func(r): return r.phase != "yards")
		if not s.is_over():
			city += 1
	print("%s, %d first fights, %.1f guards: someone got out in %.1f%%; You went down in %.1f%%, footage aired in %.1f%%, %.2f dead a fight; the run ended there in %.1f%%; %.1f%% went on to reach the city" % [
		level, fought, float(guards) / fought, 100.0 * someone / fought, 100.0 * you_down / fought, 100.0 * aired / fought, float(dead) / fought, 100.0 * ended / fought, 100.0 * city / fought])
	quit()
