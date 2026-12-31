extends SceneTree
## Films every combat move in a real fight, from the game's own camera, one after another (combat animation review, Dec 30, 2026).
## The movie clock is exact however slow the machine is:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --write-movie /tmp/film.avi \
##     --script tools/anim_film.gd [-- beat beat ...]
## Prints "BEAT <first picture> <name>" for cutting it up. It sets people up by hand and calls what the buttons call; no rules change.

const Battle = preload("res://scripts/tactics/battle.gd")
var t
var pic := 0
var only: Array = []
var you
var pal
var medic
var third
var g1
var g2
var g3
var close := 0.0
var look_at := ""


func _init() -> void:
	process_frame.connect(func():
		pic += 1
		if close > 0.0 and t != null and is_instance_valid(t):
			t.cam.fov = close
			if look_at != "" and get(look_at) != null:
				t.cam.look_at(t.unit_nodes[get(look_at)].global_position + Vector3(0, 0.9, 0)))
	_run.call_deferred()


func _for(s: float) -> void:
	for i in int(s * 30.0):
		await process_frame


func put(u, at: Vector2i, look := Vector2i.ZERO) -> void:
	u.pos = at
	u.hp = u.max_hp if "max_hp" in u else (3 if u.cls == "steward" else 2)
	u.ap = 2
	for k in ["subdued", "surrendered", "stabilized", "dead", "hidden", "overwatch", "escaped", "cuffed", "startled"]:
		u.set(k, false)
	u.stun = 0
	u.busy = 0
	u.bleed = 0
	u.nerve = Battle.NERVE
	if look != Vector2i.ZERO:
		u.facing = look
	t.unit_nodes[u].visible = true
	t.unit_nodes[u].position = t.to_world(at) + Vector3(0, t._ground(at), 0)
	if look != Vector2i.ZERO:
		t.unit_nodes[u].rotation.y = atan2(look.x, look.y) + PI
	if t.get("moves") != null:
		t.moves.last.erase(u)
		t.moves.cues.erase(u)
		t.moves.shown.erase(u)
	else:
		t.body_seen.erase(u)   # a build from before the review


## Everybody back to their marks: yours in the middle of the yard, the guards a few tiles north, the rest out of the picture.
func marks() -> void:
	t.busy = false
	t.tool_mode = ""
	t.sneaking = false
	t.aimed = null
	t.battle.smokes.clear()
	t.battle.smoke_left = 9
	t.battle.noise = 0
	t.battle.alarm = false
	t.battle.stunned = 0
	put(you, Vector2i(9, 9), Vector2i(0, -1))   # open floor, nothing in front of anybody
	put(pal, Vector2i(11, 9), Vector2i(0, -1))
	put(medic, Vector2i(5, 9), Vector2i(0, -1))
	put(third, Vector2i(9, 12), Vector2i(0, -1))
	put(g1, Vector2i(9, 6), Vector2i(0, 1))
	put(g2, Vector2i(11, 6), Vector2i(0, 1))
	put(g3, Vector2i(5, 6), Vector2i(1, 0))
	for g in [g1, g2, g3]:
		g.state = Battle.ALERT
	t.selected = you
	t._refresh()
	t._frame_camera(true)


func beat(name: String, seconds: float, what: Callable) -> void:
	if not only.is_empty() and not name in only:
		return
	marks()
	await _for(0.6)
	print("BEAT %d %s" % [pic, name])
	await what.call()
	await _for(seconds)


func shoots(from, to, hit: bool) -> void:
	if t.get("moves") != null:
		t.moves.hold()
	if hit:
		to.hp -= 1
	t._flash(from, to, hit)
	t._refresh()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("close="):
			close = float(a.trim_prefix("close="))   # a tighter lens, to look at hands and feet
		elif a.begins_with("at="):
			look_at = a.trim_prefix("at=")
		else:
			only.append(a)
	Engine.set_meta("mission", {"params": {"mission": "garden_party", "guards": 6, "legitimacy": 3, "seed": 4, "squad": [
		{"name": "You", "op": 0, "is_you": true, "cls": "talker"}, {"name": "Kesh", "op": 1, "is_you": false, "cls": "scout"},
		{"name": "Mara", "op": 2, "is_you": false, "cls": "medic"}, {"name": "Teodor", "op": 3, "is_you": false, "cls": "steward"}]}})
	change_scene_to_file("res://scenes/tactical.tscn")
	for i in 20:
		await process_frame
	t = current_scene
	t._close_card()
	var ours: Array = t.battle.alive_units("us")
	you = ours[0]; pal = ours[1]; medic = ours[2]; third = ours[3]
	var them: Array = t.battle.alive_units("regime")
	g1 = them[0]; g2 = them[1]; g3 = them[2]
	for g in them.slice(3):   # out of the way
		g.escaped = true
		t.unit_nodes[g].visible = false
	for g in [g1, g2, g3]:
		g.kind = ""
		g.wavering = false
	await _for(1.0)

	await beat("idle", 2.5, func(): pass)
	await beat("run", 0.8, func(): await t._move_selected(Vector2i(6, 8), false))
	await beat("sneak", 0.8, func(): await t._move_selected(Vector2i(7, 8), true))
	await beat("hidden", 1.5, func():
		you.hidden = true
		t._refresh())
	await beat("cover", 1.8, func(): await t._move_selected(Vector2i(7, 9), false))
	await beat("wounded_walk", 0.8, func():
		you.hp = 1
		await t._move_selected(Vector2i(6, 8), false))
	await beat("shoot_hit", 1.8, func(): shoots(you, g1, true))
	await beat("shoot_miss", 1.8, func(): shoots(you, g2, false))
	await beat("shoot_down", 2.6, func():
		g1.hp = 1
		shoots(you, g1, true))
	await beat("overwatch", 1.8, func():
		t._on_overwatch())
	await beat("subdue", 2.6, func():
		put(g1, Vector2i(9, 8), Vector2i(0, -1))
		t.aimed = g1
		t._refresh()
		await _for(0.4)
		t._on_subdue())
	await beat("persuade", 2.4, func():
		put(g1, Vector2i(9, 8), Vector2i(0, 1))
		g1.wavering = true
		t.aimed = g1
		t._refresh()
		await _for(0.4)
		t._on_persuade())
	await beat("smoke", 2.2, func():
		t._start_tool("smoke")
		t.tool_at = Vector2i(7, 7)
		t._confirm_tool())
	await beat("flash", 2.4, func():
		you.flash = 1
		t._start_tool("flash")
		t.tool_at = Vector2i(9, 6)
		t._confirm_tool())
	await beat("work_the_box", 2.4, func():
		put(you, t.battle.box + Vector2i(0, 1), Vector2i(0, -1))
		t.selected = you
		t._refresh()
		await _for(0.4)
		t._on_upload())
	await beat("patch_up", 2.8, func():
		pal.hp = 0
		pal.bleed = 3
		put(medic, Vector2i(10, 9), Vector2i(1, 0))
		put(you, Vector2i(9, 11), Vector2i(0, -1))
		t.selected = medic
		t._refresh()
		await _for(1.6)
		t._on_stabilize())
	await beat("back_up", 2.8, func():
		pal.hp = 0
		pal.stabilized = true
		medic.revives = 1
		put(medic, Vector2i(10, 9), Vector2i(1, 0))
		put(you, Vector2i(9, 11), Vector2i(0, -1))
		t.selected = medic
		t._refresh()
		await _for(1.6)
		t._on_revive())
	await beat("surrender", 2.6, func():
		g1.surrendered = true
		g1.hp = 0
		t._refresh())
	await beat("stunned", 2.0, func():
		g1.stun = 1
		t._refresh())
	await beat("guard_walks", 1.0, func():
		g1.state = Battle.PATROL
		await t._walk(g1, t._way(g1.pos, Vector2i(5, 7))).finished)
	await beat("guard_shoots", 2.2, func(): shoots(g1, you, true))
	await beat("reload", 3.2, func():
		for i in 3:
			g1.hp = 2
			shoots(you, g1, false)
			await _for(0.7))
	await beat("lights", 2.0, func():
		put(you, t.battle.junction + Vector2i(0, 1), Vector2i(0, -1))
		t.selected = you
		t.battle.lights_used = false
		t._refresh()
		await _for(0.4)
		t._start_tool("lights")
		t._confirm_tool())
	await beat("fake_call", 2.6, func():
		put(you, t.battle.box + Vector2i(0, 1), Vector2i(0, -1))
		t.selected = you
		t._refresh()
		await _for(0.4)
		t._start_tool("radio")
		t._confirm_tool())
	await beat("leave", 1.2, func():
		put(you, Vector2i(6, Battle.H - 1), Vector2i(0, 1))
		t.selected = you
		t._refresh()
		await _for(0.4)
		t._do_leave())
	await beat("baton", 1.6, func():
		t.battle.nonviolent = true
		t.battle.shots_fired = false
		put(g1, Vector2i(9, 8), Vector2i(0, 1))
		t._refresh()
		await _for(0.4)
		t.busy = true
		await t._replay("%s swings at You and misses (40%%)" % g1.name, [], {})
		await _for(0.8)
		await t._replay("%s clubs You (40%%)" % g1.name, [], {})
		t.busy = false
		t.battle.nonviolent = false)
	await beat("police_turn", 2.5, func():
		# the real turn: they walk, then shoot; somebody of yours is one hit from going down
		you.hp = 1
		put(g1, Vector2i(9, 4), Vector2i(0, 1))
		put(g2, Vector2i(11, 4), Vector2i(0, 1))
		t._refresh()
		await _for(0.3)
		print("  before: you hp %d" % you.hp)
		await t._on_end_turn()
		print("  after: you hp %d, log %s" % [you.hp, " / ".join(t.battle.log.slice(-6))]))
	print("BEAT %d end" % pic)
	quit()
