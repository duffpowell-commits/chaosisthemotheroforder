extends SceneTree
## Bodies move, rules don't (combat animation review, Dec 30, 2026). Three fights are played through the screen, buttons and all,
## while a twin plays the same orders on the bare rules: after every order the two must be the same to the last dice roll. And
## nobody may be seen to go down before the shot or the blow that did it has landed.
##   godot --headless --path . --script tools/moves_check.gd          -> last line MOVES PASS

const Battle = preload("res://scripts/tactics/battle.gd")
const Moves = preload("res://scripts/tactics/moves.gd")
const T = preload("res://scripts/tactics/tactical.gd")
const FIGHTS := [["garden_party", 4, 5], ["lantern_march", 7, 4], ["signal_box", 11, 5]]   # where, the dice, how many turns

var ok := true
var t
var twin
var a: Node
var orders := {}
var early: Array[String] = []   # seen falling with nothing to show for it
var was_up := {}
var fell := 0


func _init() -> void:
	_run.call_deferred()


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


func _same() -> bool:
	return var_to_str(t.battle.to_dict()) == var_to_str(twin.to_dict())


## Every picture: has anybody just been seen to go down, and was that right after a shot or a blow was heard?
func _watch() -> void:
	if t == null or not is_instance_valid(t) or t.battle == null:
		return
	for u in t.battle.units:
		var up: bool = t.moves.up(u)
		if was_up.get(u, true) and not up:
			fell += 1
			if not a.heard.slice(-4).any(func(c): return c in ["shot", "guard_shot", "hurt"]):
				early.append("%s, turn %d" % [u.name, t.battle.turn])
		was_up[u] = up


## The same order to the screen and to the twin, and wait until it has been seen through.
func _order(name: String, press: Callable, bare: Callable) -> bool:
	orders[name] = orders.get(name, 0) + 1
	a.heard.clear()
	press.call()
	bare.call()
	var same := _same()   # at once: nothing waits for a body to finish moving
	if not same:
		expect(false, "%s changed something on the screen only (or on the twin only)" % name)
	while t.busy or t.moves.waiting > 0:
		await process_frame
	return same


func _twin_of(u):
	return twin.units[t.battle.units.find(u)]


func _act(u) -> bool:
	var b = t.battle
	t._select(u)
	var w = _twin_of(u)
	for g in b.alive_units(Battle.REGIME):
		if b.can_subdue(u, g) and not b.shield_blocks(u, g):
			t.aimed = g
			return await _order("subdue", t._on_subdue, func(): twin.subdue(w, _twin_of(g)))
		if b.can_persuade(u, g):
			t.aimed = g
			return await _order("persuade", t._on_persuade, func(): twin.persuade(w, _twin_of(g)))
	if b.revive_target(u) != null:
		return await _order("revive", t._on_revive, func(): twin.revive(w))
	if b.stabilize_target(u) != null:
		return await _order("stabilize", t._on_stabilize, func(): twin.stabilize(w))
	if b.can_upload(u):
		return await _order("upload", t._on_upload, func(): twin.do_upload(w))
	for g in b.alive_units(Battle.REGIME):
		for tool in ["flash", "smoke"]:
			if orders.get(tool, 0) < 2 and (b.can_flash(u, g.pos) if tool == "flash" else b.can_smoke(u, g.pos)):
				t._start_tool(tool)
				t.tool_at = g.pos
				return await _order(tool, t._confirm_tool, func(): twin.call("flashbang" if tool == "flash" else "smoke", w, g.pos))
	if u.name == "Teodor" and b.turn == 2 and u.ap > 0 and not u.overwatch:
		return await _order("overwatch", t._on_overwatch, func(): twin.overwatch(w))
	if b.can_lights_out(u):
		t._start_tool("lights")
		return await _order("lights", t._confirm_tool, func(): twin.lights_out(w))
	if b.can_radio(u):
		t._start_tool("radio")
		return await _order("radio", t._confirm_tool, func(): twin.radio(w))
	var best = null
	for g in b.alive_units(Battle.REGIME):
		if b.chance(u, g) > 0 and (best == null or b.chance(u, g) > b.chance(u, best)):
			best = g
	if best != null and b.turn > 1:
		t.aimed = best
		return await _order("shoot", t._on_shoot, func(): twin.shoot(w, _twin_of(best)))
	var near = null
	var from := 999
	for p in b.reachable(u, 1):
		for g in b.alive_units(Battle.REGIME):
			var d: int = absi(p.x - g.pos.x) + absi(p.y - g.pos.y)
			if p != u.pos and d < from:
				from = d
				near = p
	if near != null and b.alive_units(Battle.REGIME).any(func(g): return absi(u.pos.x - g.pos.x) + absi(u.pos.y - g.pos.y) > from):
		return await _order("move", func(): t._move_selected(near, false), func(): twin.move(w, near))
	if u.ap > 0 and not u.overwatch:
		return await _order("overwatch", t._on_overwatch, func(): twin.overwatch(w))
	return false


func _run() -> void:
	a = root.get_node("Audio")
	process_frame.connect(_watch)
	for f in FIGHTS:
		await _fight(f)
	expect(early.is_empty(), "nobody goes down before the shot or the blow lands (%d fell)%s" % [fell, "" if early.is_empty() else ": " + ", ".join(early)])
	expect(fell >= 4, "and enough of them fell to say so")
	for need in ["move", "shoot", "overwatch", "smoke", "flash", "subdue", "stabilize", "revive", "upload"]:
		expect(orders.has(need), "it was tried: %s (%d)" % [need, orders.get(need, 0)])
	print("     orders: %s" % str(orders))
	# Feet: nobody's legs have to hurry more than twice their own pace to keep up with the board.
	for w in [["run", T.STEP_RUN], ["run", T.ENEMY_STEP], ["walk", T.PATROL_STEP], ["crouch_walk", T.STEP_SNEAK], ["limp", T.STEP_RUN]]:
		var pace: float = 1.0 / w[1] / Moves.PACE[w[0]]
		expect(pace > 0.5 and pace < 2.0, "%s at %.2f s a tile plays at %.2f of its own pace" % [w[0], w[1], pace])
	print("MOVES PASS" if ok else "MOVES FAIL")
	quit(0 if ok else 1)


func _fight(f: Array) -> void:
	was_up.clear()
	t = null
	Engine.set_meta("mission", {"params": {"mission": f[0], "guards": 6, "legitimacy": 3, "seed": f[1], "squad": [
		{"name": "You", "op": 0, "is_you": true, "cls": "talker"}, {"name": "Kesh", "op": 1, "is_you": false, "cls": "scout"},
		{"name": "Mara", "op": 2, "is_you": false, "cls": "medic"}, {"name": "Teodor", "op": 3, "is_you": false, "cls": "steward"}]}})
	change_scene_to_file("res://scenes/tactical.tscn")
	for i in 6:
		await process_frame
	t = current_scene
	t._close_card()
	twin = Battle.from_dict(t.battle.to_dict())
	for b in [t.battle, twin]:   # only somebody who came over from the police carries one of these
		b.units[0].flash = 1
		if f[0] == "signal_box":   # and here there is a box to work and somebody to get back on their feet
			b.units[0].pos = b.box + Vector2i(0, 1)
			b.units[1].hp = 0
			b.units[1].bleed = 3
			b.units[2].revives = 1
			b.units[2].pos = b.units[1].pos + Vector2i(1, 0)
	for u in t.battle.units:
		was_up[u] = u.alive()
	expect(_same(), "%s: the twin starts the same" % f[0])
	var held := true
	for turn in f[2]:
		for u in t.battle.alive_units(Battle.US):
			for i in 4:
				if t.battle.is_over() or not u.alive() or u.ap <= 0:
					break
				if not await _act(u):
					break
		if t.battle.is_over():
			break
		await _order("end turn", t._on_end_turn, func(): twin.end_turn())
		t._close_card()
		held = held and t.moves.shown.is_empty()
	expect(_same(), "%s: the same fight to the last dice roll, on the screen and on the bare rules (%d turns, %d lines of news)" % [f[0], t.battle.turn, t.battle.log.size()])
	expect(held, "%s: once a turn is over everybody is shown as they are" % f[0])
