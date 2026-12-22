extends SceneTree
## Pictures of the real district pages, the job sheet and the city map, from a run set up to show them.
##   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path . --rendering-driver opengl3 --script tools/districts/pages.gd -- OUT_DIR [--size 1560x720] [--text 0-2] [--state regime|free|occupied|rumor|ready] [id ... map sheet yards]

const Campaign = preload("res://scripts/sim/campaign.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var size := Vector2i(1560, 720)
	var state := "regime"
	var text := 0
	var want := []
	var i := 1
	while i < a.size():
		match a[i]:
			"--size":
				size = Vector2i(int(a[i + 1].split("x")[0]), int(a[i + 1].split("x")[1])); i += 1
			"--text":
				text = int(a[i + 1]); i += 1
			"--state":
				state = a[i + 1]; i += 1
			_:
				want.append(a[i])
		i += 1
	DirAccess.make_dir_recursive_absolute(out)
	root.size = size
	root.get_node("Settings").values["text_size"] = text
	change_scene_to_file("res://scenes/game.tscn")
	for f in 4:
		await process_frame
	var g = current_scene
	var s = Campaign.new_run(1000, {"difficulty": "standard", "tutorial": true})
	if "yards" in want:
		g.s = s
		for week in [1, 2, 3]:
			s.week = week
			if week == 2:
				s.zones.dorms.certainty = 2
				s.zones.dorms.sentiment = 45
			g.show_district()
			await _snap("%s/yards_week%d.png" % [out, week])
			if week == 2:
				g.plan = {1: {"action": "aid", "op": 1, "zone": "dorms", "choice": ""}}
				g.show_district()
				g.screen.get_node("page").sheet(g.screen.get_node("page").jobs[0])
				await _snap(out + "/yards_sheet.png")
				g._close_overlay()
				g.plan = {}
	s.phase = "city"
	s.act = 3
	s.week = 27
	s.flags["tutorial"] = false
	s.heat = 5; s.cash = 6; s.supplies = 9; s.parts = 3; s.legitimacy = 12
	for d in s.districts:
		var q: Dictionary = s.districts[d]
		q.open = true
		q.status = "regime" if state in ["regime", "rumor", "ready"] else state
		q.certainty = 0 if state == "rumor" else 2
		q.support = 66 if state == "ready" else 36
		q.attention = 2
	for n in 5:
		Campaign._add_cast_operative(s)
	Campaign._joins(s, "teodor", "trust", "high") if "teodor" in s.recruits else null
	g.s = s
	var ids: Array = s.districts.keys()
	for id in ids:
		if not want.is_empty() and not id in want:
			continue
		g.plan = {}
		if state != "free" and state != "occupied":
			g.plan[1] = {"action": "aid", "op": 1, "zone": id, "choice": "", "who": ""}
			g.plan[2] = {"action": "expose", "op": 2, "zone": id, "choice": "", "who": ""}
		g.DistrictPage.open(g, id)
		await _snap("%s/%s.png" % [out, id])
	if want.is_empty() or "sheet" in want:
		g.plan = {1: {"action": "aid", "op": 1, "zone": "saltmarket", "choice": "", "who": ""}, 3: {"action": "expose", "op": 3, "zone": "kell", "choice": "", "who": ""}}
		s.operatives[4].out_weeks = 2
		g.DistrictPage.open(g, "saltmarket")
		var p = g.screen.get_node("page")
		p.sheet(p.jobs[0])
		await _snap("%s/sheet.png" % out)
		g._close_overlay()
	if want.is_empty() or "map" in want:
		g.plan = {1: {"action": "aid", "op": 1, "zone": "saltmarket", "choice": "", "who": ""}, 3: {"action": "scavenge", "op": 3, "zone": "", "choice": "", "who": ""}}
		s.act = 1
		s.flags["tutorial"] = true
		var n := 0
		for d in ids:
			s.districts[d].status = {"rail_yards": "free", "foundry_flats": "occupied"}.get(d, "regime") if state != "free" else "free"
			s.districts[d].open = d in ["rail_yards", "saltmarket", "lantern_row", "harbor_gate", "foundry_flats"]
		g.DistrictPage.open(g, "")
		await _snap("%s/map.png" % out)
	quit()


func _snap(path: String) -> void:
	for f in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("page ", path)
