extends SceneTree
## Signal Box balance check (M5). Two simple player policies against the guard AI:
##   quiet: sneak, take guards down by hand, talk the Wavering one over, shoot only once spotted
##   loud:  walk in and shoot anything worth shooting
## godot --headless --path . --script tools/mission_sim.gd -- [missions] [focus]
## "focus" runs only the cases that decide the jam's difficulty (3 or 5 vs 4).
##
## Tension (does it feel close, not just who wins):
##   close   share of missions that came down to the wire: aired after someone
##           went down, or failed after the upload had started
##   flips   coin-flip shots per mission (35-65% hit chance), the rolls that
##           make you hold your breath
## Target for the jam: close 40-70%, flips 2+ per mission.
##
## Diversion tools (J1.5, spec §4): both bots use them. Lights out early (the
## squad member nearest the junction box), Radio from the box before the
## upload, Smoke on the run home once spotted, Flash when 2+ guards bunch.
## `-- 300 focus notools` runs the bots without them, for before/after.
## White Flag (Nov 26): guards break (surrender or run); `nowf` turns it off for before/after.

const Battle = preload("res://scripts/tactics/battle.gd")
const Bot = preload("res://scripts/tactics/mission_bot.gd")

const SQUAD := [
	{"name": "You", "op": 0, "is_you": true},
	{"name": "Mara", "op": 1, "is_you": false},
	{"name": "Kesh", "op": 2, "is_you": false},
	{"name": "Teodor", "op": 3, "is_you": false},
	{"name": "Ana", "op": 4, "is_you": false},
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 500
	var focus := "focus" in args
	Bot.use_tools = not "notools" in args
	Bot.white_flag = not "nowf" in args
	for size in [3, 5]:
		for guards in ([4] if focus else [2, 4, 6]):
			for loud in [false, true]:
				_report(guards, size, loud, n)
	quit()


func _report(guards: int, size: int, loud: bool, n: int) -> void:
	var aired := 0
	var clean := 0
	var wiped := 0
	var alarms := 0
	var kills := 0
	var dead := 0
	var defections := 0
	var turns := 0
	var prisoners := 0
	var fled := 0
	var close := 0
	var flips := 0
	var tools_used := {"smoke": 0, "lights": 0, "radio": 0, "flash": 0}
	for i in range(n):
		var b = Bot.play({"guards": guards, "legitimacy": 1, "squad": SQUAD.slice(0, size), "seed": i + 1}, loud)
		var r: Dictionary = b.mission_result()
		prisoners += int(r.prisoners)
		fled += int(r.fled)
		if r.aired:
			aired += 1
			if r.kills == 0:
				clean += 1
		if r.out.is_empty():
			wiped += 1
		if b.alarm:
			alarms += 1
		kills += r.kills
		for line in b.log:
			if "smoke flare" in line: tools_used.smoke += 1
			elif "floodlight dies" in line: tools_used.lights += 1
			elif "answers the call" in line or "stranger on their channel" in line: tools_used.radio += 1
			elif "throws a flashbang" in line: tools_used.flash += 1
		dead += r.dead.size()
		defections += r.defections
		turns += b.turn
		var hurt_any := false
		for u in b.units:
			if u.side == Battle.US and not u.defected and (u.hp < Battle.MAX_HP or u.dead):
				hurt_any = true
		if (r.aired and hurt_any) or (not r.aired and b.upload >= 1):
			close += 1
		for line in b.log:
			var m := _chance_re().search(line)
			if m != null and (" hit" in line or " miss" in line):
				var c := int(m.get_string(1))
				if c >= 35 and c <= 65:
					flips += 1
	print("squad %d v %d guards, %s: aired %d%% (clean %d%%), nobody out %d%%, alarm %d%%, kills %.1f, our dead %.2f, defections %.2f, turns %.1f | close %d%%, flips %.1f" % [
		size, guards, "loud " if loud else "quiet", 100 * aired / n, 100 * clean / n, 100 * wiped / n,
		100 * alarms / n, float(kills) / n, float(dead) / n, float(defections) / n, float(turns) / n,
		100 * close / n, float(flips) / n])
	if Bot.white_flag:
		print("    white flag per mission: surrendered %.2f, fled %.2f" % [float(prisoners) / n, float(fled) / n])
	if Bot.use_tools:
		print("    tools used per 100 missions: smoke %d, lights %d, radio %d (calls), flash %d" % [
			100 * tools_used.smoke / n, 100 * tools_used.lights / n, 100 * tools_used.radio / n / 2, 100 * tools_used.flash / n])


static var _re: RegEx
static func _chance_re() -> RegEx:
	if _re == null:
		_re = RegEx.create_from_string("\\((\\d+)%\\)")
	return _re


## Kept so older callers (and notes) that say mission_sim.play / .act still work.
static func play(params: Dictionary, loud: bool) -> RefCounted:
	return Bot.play(params, loud)


static func act(b, u, loud: bool) -> void:
	Bot.act(b, u, loud)
