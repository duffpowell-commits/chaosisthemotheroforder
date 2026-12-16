extends SceneTree
## Lite mode numbers (scope: "each build reports frame time for its heaviest mission in normal and lite").
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/lite_bench.gd -- [mission ...]
## Loads each mission's fight at its reference squad twice, GRAPHICS normal and LOW (Settings low_graphics), lets it
## settle, then averages 90 drawn frames: milliseconds a frame, draw calls and triangles.
## A cloud session draws with a software renderer, so the milliseconds only compare normal with lite on this
## machine; the draw calls and triangles are the part that carries over to a phone. Ends with `LITE BENCH DONE`.

const Data = preload("res://scripts/sim/data.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")

const NAMES := ["You", "Mara", "Kesh", "Teodor", "Ilse", "Dov"]
const CLASSES := ["talker", "medic", "scout", "steward", "shooter", "steward"]


func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _measure(mission: String, low: bool) -> Dictionary:
	var st := root.get_node_or_null("Settings")
	if st:
		st.set_value("low_graphics", low)
	var def: Dictionary = Data.mission(mission)
	var crew := []
	for i in range(int(def.get("ref_squad", 4))):
		crew.append({"name": NAMES[i], "op": i, "is_you": i == 0, "cls": CLASSES[i]})
	var lv: Dictionary = Campaign.level(def, "standard")
	Engine.set_meta("mission", {"params": {"mission": mission, "guards": int(lv.guards), "extra_pct": 100, "wave_n": int(lv.wave_n),
		"legitimacy": 2, "seed": 4, "squad": crew}})
	change_scene_to_file("res://scenes/tactical.tscn")
	await _frames(40)   # build, first shader compiles, camera settles
	var t0 := Time.get_ticks_usec()
	var calls := 0
	var tris := 0
	var n := 90
	for i in range(n):
		await process_frame
		calls += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		tris += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / n
	var units := 0
	if current_scene != null and current_scene.get("battle") != null:
		units = current_scene.battle.units.size()
	Engine.remove_meta("mission")
	return {"ms": ms, "calls": calls / n, "tris": tris / n, "units": units}


func _run() -> void:
	var missions: Array = Array(OS.get_cmdline_user_args())
	if missions.is_empty():
		missions = ["dead_air", "the_square", "signal_box"]
	var st := root.get_node_or_null("Settings")
	var was: bool = st != null and bool(st.get_value("low_graphics"))
	for m in missions:
		if Data.mission(str(m)).is_empty():
			continue
		var normal: Dictionary = await _measure(str(m), false)
		var lite: Dictionary = await _measure(str(m), true)
		print("LITE %-12s units %2d | normal %6.1f ms/frame, %4d draw calls, %7d triangles | lite %6.1f ms/frame, %4d draw calls, %7d triangles | lite is %.0f%% of normal's frame time" % [
			str(m), int(normal.units), normal.ms, int(normal.calls), int(normal.tris), lite.ms, int(lite.calls), int(lite.tris), 100.0 * lite.ms / maxf(0.01, normal.ms)])
	if st:
		st.set_value("low_graphics", was)
	print("LITE BENCH DONE")
	quit(0)
