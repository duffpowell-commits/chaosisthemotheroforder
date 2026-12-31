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
	await _in_a_hurry()
	await _on_the_way_out()
	await _on_a_slow_phone()
	await _words_on_the_screen()
	await _batons()
	await _when_it_shows()
	for need in ["move", "shoot", "overwatch", "smoke", "flash", "subdue", "stabilize", "revive", "upload"]:
		expect(orders.has(need), "it was tried: %s (%d)" % [need, orders.get(need, 0)])
	print("     orders: %s" % str(orders))
	# Feet: nobody's legs have to hurry more than twice their own pace to keep up with the board.
	for w in [["run", T.STEP_RUN], ["run", T.ENEMY_STEP], ["walk", T.PATROL_STEP], ["crouch_walk", T.STEP_SNEAK], ["limp", T.STEP_RUN]]:
		var pace: float = 1.0 / w[1] / Moves.PACE[w[0]]
		expect(pace > 0.5 and pace < 2.0, "%s at %.2f s a tile plays at %.2f of its own pace" % [w[0], w[1], pace])
	print("MOVES PASS" if ok else "MOVES FAIL")
	quit(0 if ok else 1)


func _touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = root.get_final_transform() * at
	e.pressed = down
	Input.parse_input_event(e)


func _tap(at: Vector2) -> void:
	_touch(at, true)
	await process_frame
	_touch(at, false)
	await process_frame


func _middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _settle() -> void:
	while t.busy or t.moves.waiting > 0:
		await process_frame


## You and a policeman in the open, two tiles apart; everybody else out of the way.
func _face_off(mission: String) -> Array:
	await _open([mission, 4, 0])
	var b = t.battle
	var you = b.units[0]
	var g = b.alive_units(Battle.REGIME)[0]
	for u in b.units:
		if u != you and u != g:
			u.escaped = true
			t.unit_nodes[u].visible = false
	you.pos = Vector2i(9, 9) if mission == "garden_party" else Vector2i(6, 10)
	g.pos = you.pos + Vector2i(0, -2)
	g.kind = ""
	g.hp = 2
	g.state = Battle.ALERT
	g.facing = Vector2i(0, 1)
	for u in [you, g]:
		t.unit_nodes[u].position = t.to_world(u.pos)
	t._select(you)
	t.aimed = g
	t._refresh()
	await create_timer(0.8).timeout   # the camera arrives, and a tap is a tap again after the card
	return [you, g]


## Thumbs are faster than a gun comes up (Codex, PR #64): Shoot, then at once Shoot again, a tile, a face and End turn, by touch.
func _in_a_hurry() -> void:
	var two := await _face_off("garden_party")
	var you = two[0]
	var b = t.battle
	var shoot: Control = t.column.find_child("aim_Shoot*", true, false)
	expect(shoot != null, "in a hurry: there is a Shoot button to press")
	if shoot == null:
		return
	a.heard.clear()
	var at := _middle(shoot)
	Engine.max_fps = 60
	await _tap(at)
	var once := var_to_str(b.to_dict())
	var midway: bool = t.busy and t.moves.waiting > 0
	await _tap(at)
	await _tap(t.cam.unproject_position(t.to_world(you.pos + Vector2i(-1, 0))))
	await _tap(_middle(t.squad_row.get_child(0)))
	await _tap(_middle(t.end_btn))
	var still: bool = t.moves.waiting > 0
	expect(midway and still, "in a hurry: four more taps came before the shot was fired")
	expect(var_to_str(b.to_dict()) == once and b.turn == 1 and you.ap == 1, "in a hurry: none of them is taken before the shot has been seen")
	expect(t.moves.cues.has(you) and t.moves.cues[you][0] == "ready", "in a hurry: the gun is still coming up")
	await _settle()
	expect(a.heard.has("shot") and t.moves.cues.has(you) and t.moves.cues[you][0] == "fire", "in a hurry: and then it is fired")
	Engine.time_scale = 1.0
	await create_timer(0.3).timeout
	var more: Control = t.column.find_child("aim_Shoot*", true, false)
	if more != null:
		await _tap(_middle(more))
	expect(more != null and you.ap == 0, "in a hurry: the next tap after that counts")
	await _settle()
	Engine.max_fps = 0


## Leave, then at once End turn, another face and a tile: whoever is leaving is seen until they are away (Codex, PR #64).
func _on_the_way_out() -> void:
	await _open(["garden_party", 4, 0])
	var b = t.battle
	var you = b.units[0]
	you.pos = Vector2i(Battle.W / 2, Battle.H - 1)   # right behind the word EXIT
	t.unit_nodes[you].position = t.to_world(you.pos)
	b.upload = b.upload_turns   # the job is done, so the way out is open
	t._select(you)
	await create_timer(0.8).timeout
	var leave: Control = t.acts.find_child("act_Leave*", true, false)
	expect(leave != null, "on the way out: there is a Leave button to press")
	if leave == null:
		return
	Engine.max_fps = 60
	var body: Node3D = t.unit_nodes[you]
	var from := body.position.z
	await _tap(_middle(leave))
	var gone := var_to_str(b.to_dict())
	expect(you.escaped and body.visible and t.busy, "on the way out: out by the rules, and still seen")
	await _tap(_middle(t.end_btn))
	await _tap(_middle(t.squad_row.get_child(1)))
	await _tap(t.cam.unproject_position(t.to_world(b.units[1].pos + Vector2i(0, -1))))
	var seen := true
	var far := 0.0
	var pictures := 0
	var crossed := 0
	while t.busy:
		pictures += 1
		seen = seen and body.visible
		far = maxf(far, body.position.z - from)
		if body.visible and t.drawn_exit.has_area():
			for h in [0.1, 0.9, 1.7]:
				crossed += int(t.drawn_exit.has_point(t.cam.unproject_position(body.global_position + Vector3(0, h, 0))))
		await process_frame
	expect(pictures > 3 and var_to_str(b.to_dict()) == gone and b.turn == 1, "on the way out: three more taps came, and none was taken (%d pictures left to go)" % pictures)
	expect(seen and far > 2.2, "on the way out: seen until %.1f m down the street" % far)
	expect(crossed == 0, "on the way out: nobody runs through the word EXIT (%d times)" % crossed)
	expect(not body.visible and t.selected != you and t.selected != null, "on the way out: then gone, and the next person is up")
	await _tap(_middle(t.end_btn))
	expect(t.busy or b.turn == 2, "on the way out: and End turn counts again")
	await _settle()
	Engine.max_fps = 0


## A phone that takes more than half a second over a picture: does what is written still keep step with what is seen? (Vig, PR #64: the news said
## Juno was down while her face still had a heart, and the top of the screen said it was your move all through theirs.)
func _on_a_slow_phone() -> void:
	var downs := 0
	var ahead: Array[String] = []
	var wrong_side := 0
	var pictures := 0
	var early_ones := 0
	for dice in [4, 9, 13]:
		await _open(["garden_party", dice, 0])
		var b = t.battle
		var i := 0
		for g in b.alive_units(Battle.REGIME).slice(0, 4):   # four of them right on top of you, everybody one hit from going down
			g.state = Battle.ALERT
			g.pos = [Vector2i(5, 9), Vector2i(8, 9), Vector2i(9, 7), Vector2i(6, 7)][i]
			t.unit_nodes[g].position = t.to_world(g.pos)
			i += 1
		i = 0
		for u in b.alive_units(Battle.US):
			u.hp = 1
			u.pos = [Vector2i(5, 11), Vector2i(8, 11), Vector2i(9, 9), Vector2i(4, 9)][i]
			t.unit_nodes[u].position = t.to_world(u.pos)
			i += 1
		b.alarm = true
		b.reinforce_in = 1
		b.reinforcements = 2
		t.alarm_heard = true
		t._refresh()
		var turn: int = b.turn
		var here: int = t.unit_nodes.size()
		t._on_end_turn()
		while t.busy:
			OS.delay_msec(620)
			await process_frame
			pictures += 1
			if not t.busy:
				break
			if t.top_label.text != "TURN %d  ·  THEIR MOVE" % turn:
				wrong_side += 1
			if t.unit_nodes.size() > here and not (t.log_label.text.contains("Reinforcements") or t.arrived):
				early_ones += 1
			var ours: Array = b.units.filter(func(u): return u.side == Battle.US)
			for k in ours.size():
				var said: bool = Array(t.log_label.text.split("\n")).any(func(l): return l.contains(" " + ours[k].name + " (") and l.ends_with(", down"))
				var face := " ".join(t.squad_row.get_child(k).find_children("*", "Label", true, false).map(func(l): return l.text))
				if said:
					downs += 1
					if t.moves.up(ours[k]) or not (face.contains("DOWN") or face.contains("STABLE")):
						ahead.append("%s: %s" % [ours[k].name, face])
		t._close_card()
		Engine.time_scale = 1.0
	expect(downs > 0 and ahead.is_empty(), "on a slow phone: nobody is down in the news before they are down on their face (%d pictures said so)%s" % [downs, "" if ahead.is_empty() else ": " + ", ".join(ahead.slice(0, 4))])
	expect(wrong_side == 0, "on a slow phone: it says THEIR MOVE until it is yours (wrong in %d of %d pictures)" % [wrong_side, pictures])
	expect(early_ones == 0, "on a slow phone: reinforcements come when the news says so (early in %d)" % early_ones)


## HIT over somebody at the far wall stays on the screen (Vig, PR #64).
func _words_on_the_screen() -> void:
	await _open(["garden_party", 4, 0])
	await create_timer(0.8).timeout
	var cut := 0
	var seen := 0
	for x in range(0, Battle.W, 2):
		var g = t.battle.alive_units(Battle.REGIME)[0]
		g.pos = Vector2i(x, 0)
		if t.cam.unproject_position(t.to_world(g.pos)).y < 0.0:
			continue
		t._pop(g, "HIT", Color.WHITE)
		var word: Label3D = t.world_root.get_child(t.world_root.get_child_count() - 1)
		seen += 1
		cut += int(t.cam.unproject_position(word.position + Vector3(0, T.POP_RISE + 0.25, 0)).y < 0.0)
	expect(seen > 0 and cut == 0, "a word over somebody at the far wall is all on the screen (%d of %d cut off)" % [cut, seen])


## A baton that misses is a swing, not a gunshot (Codex, PR #64).
func _batons() -> void:
	var two := await _face_off("lantern_march")
	var you = two[0]
	var g = two[1]
	for hit in [false, true]:
		a.heard.clear()
		var line := "%s %s (40%%)" % [g.name, "clubs You" if hit else "swings at You and misses"]
		t.busy = true
		t._replay(line, [], {})
		var clip: String = t.moves.cues[g][0] if t.moves.cues.has(g) else ""
		while t.moves.waiting > 0:
			await process_frame
		t.busy = false
		expect(T._baton_line(line) and not T._shot_line(line) and clip == "swing" and not a.heard.has("guard_shot") and a.heard.has("hurt") == hit,
			"a baton that %s is swung, and nothing is fired (%s, heard %s)" % ["lands" if hit else "misses", clip, a.heard])
	expect(T._shot_line("Guard 1 misses You (40%)") and T._shot_line("Guard 1 hits You (40%), down"), "and a shot is still a shot")
	expect(you.hp > 0, "nobody was hurt by acting it out")


## What an action did shows when the hands get there, not when the button is pressed (Codex, PR #64).
func _when_it_shows() -> void:
	await _open(["garden_party", 4, 0])
	var b = t.battle
	var medic = b.units[2]
	var pal = b.units[1]
	pal.hp = 0
	pal.bleed = 3
	medic.pos = pal.pos + Vector2i(1, 0)
	medic.revives = 1
	t._select(medic)
	var tag: String = t.unit_tags[pal][0]
	t._on_stabilize()
	await process_frame
	expect(pal.stabilized and not t.moves.stable(pal) and t.unit_tags[pal][0] == tag, "first aid: still \"%s\" while they kneel" % tag)
	await _settle()
	expect(t.unit_tags[pal][0].contains("stable"), "first aid: then \"%s\"" % t.unit_tags[pal][0])
	t._on_revive()
	await process_frame
	expect(pal.alive() and not t.moves.up(pal), "back up: still down while they are helped")
	await _settle()
	expect(t.moves.up(pal), "back up: then up")
	var you = b.units[0]
	you.pos = b.box + Vector2i(0, 1)
	t._select(you)
	var goal: String = t.goal_btn.text
	var news: String = t.log_label.text
	a.heard.clear()
	t._on_upload()
	await process_frame
	expect(b.upload == 1 and t.goal_btn.text == goal and t.log_label.text == news and a.heard.is_empty(), "the job: nothing is said while the hand reaches out")
	await _settle()
	expect(t.goal_btn.text != goal and t.log_label.text != news and a.heard.has("static"), "the job: then it is (%s)" % t.goal_btn.text)


func _fight(f: Array) -> void:
	await _open(f)
	await _play(f)


func _open(f: Array) -> void:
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


func _play(f: Array) -> void:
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
