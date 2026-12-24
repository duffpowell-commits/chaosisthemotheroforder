extends SceneTree
## The short game's two jobs, played by the squad bot: godot --headless --path . --script tools/jam_sim.gd -- 300
## How often the footage airs, how often Halina gets out, with the plates, how long it takes and who is left behind.

const Battle = preload("res://scripts/tactics/battle.gd")
const Bot = preload("res://scripts/tactics/mission_bot.gd")
const Night = preload("res://scripts/jam/night.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if not args.is_empty() else 200
	for job in [["job one", func(s): return Night.job_one(s)],
			["job two, radio off", func(s): return Night.job_two(s, "dark", [])],
			["job two, radio on", func(s): return Night.job_two(s, "air", [])],
			["job two, dark, two hurt", func(s): return Night.job_two(s, "dark", ["You", "Mara"])]]:
		for loud in [false, true]:
			var won := 0
			var plates := 0
			var turns := 0
			var left := 0
			var clean := 0
			var alarm := 0
			var all_gone := 0
			for i in n:
				var p: Dictionary = job[1].call(1000 + i)
				var b = Bot.play(p, loud)
				var r: Dictionary = b.mission_result()
				won += int(r.success)
				plates += int(r.load_out)
				turns += int(r.turns)
				left += r.left.size()
				clean += int(r.left.is_empty())
				alarm += int(r.alarm)
				all_gone += int(r.out.is_empty())
			print("%-26s %-5s done %3d%%  plates %3d%%  nobody left %3d%%  left/run %.1f  alarm %3d%%  nobody out %2d%%  turns %.1f" % [job[0], "loud" if loud else "quiet",
				won * 100 / n, plates * 100 / n, clean * 100 / n, float(left) / n, alarm * 100 / n, all_gone * 100 / n, float(turns) / n])
	quit()
