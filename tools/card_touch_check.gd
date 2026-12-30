extends SceneTree
## Card touch check (Nov 30, 2026): the Signal Box brief's "Go" did nothing on an iPhone in Safari
## (build 62). Godot turns only one finger at a time into a mouse click; a second finger reaches a
## Button only as a screen touch, so Button.pressed never fired. Cards now act on the touch itself.
## Taps go in through Input.parse_input_event, like the web build's touch events.
## Checks: a normal tap dismisses, a tap with a thumb resting on the glass dismisses, it still works
## after the window turns portrait and back, and repeated taps act once.
## godot --headless --path . --script tools/card_touch_check.gd -> CARD TOUCH PASS

var ok := true
var t  # the tactical scene


func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func expect(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	ok = ok and cond


## Viewport point (the 1280x720 game) -> window point, where real touches arrive.
func _to_window(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(idx: int, at_viewport: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = _to_window(at_viewport)
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _sheet_open() -> bool:
	for c in t.get_children():
		if c is CanvasLayer and c.has_meta("sheet_close") and not c.is_queued_for_deletion():
			return true
	return false


func _key(code: Key) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)
		Input.flush_buffered_events()


func _tap(idx: int, at_viewport: Vector2) -> void:
	_touch(idx, at_viewport, true)
	_touch(idx, at_viewport, false)


func _card_open() -> bool:
	return t.brief_panel != null and is_instance_valid(t.brief_panel) and not t.brief_panel.is_queued_for_deletion()


func _go_center() -> Vector2:
	var b: Button = t.brief_panel.find_children("*", "Button", true, false)[0]
	return b.get_global_rect().get_center()


func _body_point() -> Vector2:
	var r: Rect2 = t.brief_panel.get_global_rect()
	return r.position + Vector2(40, 60)


func _drag(idx: int, at_viewport: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = _to_window(at_viewport)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## What a hand does on the map without meaning an order (Vig, Dec 24, 2026: a pinch walked You across the yard, and a step
## can't be taken back). Each is tried over a tile that a plain tap would send somebody to.
func _hands_on_the_map() -> void:
	while t.busy:
		await process_frame
	await _clear_table()
	for u in t.battle.alive_units(t.Battle.US):
		u.ap = 2
	t.aimed = null
	t._refresh()
	await _frames(3)
	var who = t.selected
	var from: Vector2i = who.pos
	var on := _reachable_point(who)
	expect(on.x >= 0, "found a tile to send somebody to")
	var still := func(what: String) -> void:
		await create_timer(0.35).timeout
		expect(who.pos == from and t.selected == who, what + " moves nobody")
		if who.pos != from:   # so the next one is still tried
			await _put_back(who, from)
		await _clear_table()
	_touch(0, on, true)
	_touch(1, on + Vector2(90, 40), true)
	await _frames(2)
	for i in 5:
		_drag(0, on - Vector2(12, 5) * i)
		_drag(1, on + Vector2(90, 40) + Vector2(12, 5) * i)
		await process_frame
	_touch(1, on + Vector2(140, 60), false)
	_touch(0, on - Vector2(50, 20), false)
	await still.call("a pinch")
	_touch(0, on, true)
	_touch(1, on + Vector2(90, 40), true)
	await _frames(2)
	_touch(0, on, false)
	_touch(1, on + Vector2(90, 40), false)
	await still.call("two fingers put down together")
	_touch(0, on, true)
	for i in 6:
		_drag(0, on + Vector2(15, 0) * i)
		await process_frame
	_touch(0, on + Vector2(75, 0), false)
	await still.call("a swipe")
	_touch(0, on, true)
	await _frames(2)
	var back := InputEventScreenTouch.new()
	back.index = 0
	back.position = _to_window(on)
	back.canceled = true
	Input.parse_input_event(back)
	Input.flush_buffered_events()
	await still.call("a touch the phone takes back")
	# A guard's reach is up: the first tap away only puts it away, also when the tap is a finger's (it comes as a click too).
	t.aimed = t.battle.alive_units("regime")[0]
	t._refresh()
	await _frames(2)
	_tap(0, on)
	await still.call("the tap that puts a guard's reach away")
	expect(t.aimed == null, "and it is away")
	# A second finger on a button counts too, though the button keeps that touch to itself (Codex, Dec 25).
	var btn: Vector2 = t.goal_btn.get_global_rect().get_center()
	_touch(0, on, true)
	_touch(1, btn, true)
	await _frames(2)
	_touch(0, on, false)
	await still.call("the map finger of two, the other on a button,")
	_touch(1, btn + Vector2(0, 400), false)
	await _frames(2)
	# A swipe out over the buttons and back again.
	_touch(0, on, true)
	for p in [on, t.end_btn.get_global_rect().get_center(), on]:
		_drag(0, p)
		await process_frame
	_touch(0, on, false)
	await still.call("a swipe over END TURN and back")
	# Put down when no order can be given, lifted when one can.
	t.busy = true
	_touch(0, on, true)
	expect(t.fingers.has(0), "the map saw that finger")
	await _frames(2)
	t.busy = false
	_touch(0, on, false)
	await still.call("a finger put down while somebody was walking")
	_touch(0, on, true)
	await _frames(2)
	t.busy = true
	t.busy = false
	_touch(0, on, false)
	await still.call("a finger that was down while something else happened")
	t.battle.side = t.Battle.REGIME
	_touch(0, on, true)
	await _frames(2)
	t.battle.side = t.Battle.US
	_touch(0, on, false)
	await still.call("a finger put down on the regime's turn")
	_touch(0, on, true)
	await _frames(2)
	t._show_brief()
	await _frames(2)
	_touch(0, on, false)
	await _frames(3)
	expect(_card_open(), "a finger that was down before a card came up doesn't close it")
	await _clear_table()
	_touch(0, on, true)
	await _frames(2)
	t._set_paused(true)
	await _frames(2)
	t._set_paused(false)
	await _frames(2)
	_touch(0, on, false)
	await still.call("a finger that was down through a pause")
	# A card that came and went while the finger was down, long enough ago that the card's own guard is over (Codex, Dec 25).
	_touch(0, on, true)
	await process_frame
	t._show_brief()
	await process_frame
	t._close_card()
	while t._card_just_closed():
		await process_frame
	expect(Time.get_ticks_msec() - t.fingers[0].when < t.TAP_MOST, "and it is still short enough to be a tap")
	_touch(0, on, false)
	await still.call("a finger that was down while a card opened and closed")
	# Somebody else picked under the finger, on their portrait: the tap was meant for whoever was selected when it landed.
	var other = null
	for u in t.battle.alive_units(t.Battle.US):
		if u != who and _reachable_point(who, Vector2i(-1, -1), u).x >= 0:
			other = u
	expect(other != null, "found ground that two of ours could walk to")
	var mate: Vector2i = other.pos
	for portrait_first in [true, false]:
		var both := _reachable_point(who, Vector2i(-1, -1), other)
		var squad: Array = t.battle.units.filter(func(u): return u.side == t.Battle.US)
		var face: Vector2 = t.squad_row.get_child(squad.find(other)).get_global_rect().get_center()
		_touch(0, face, true)
		await create_timer(0.35).timeout
		_touch(1, both, true)
		await _frames(2)
		for i in ([0, 1] if portrait_first else [1, 0]):
			_touch(i, face if i == 0 else both, false)
			if i == 1:
				await create_timer(0.3).timeout
			await _frames(2)
		var how := "portrait lifted first" if portrait_first else "map lifted first"
		if portrait_first:
			expect(t.selected == other, "the portrait still picks its person")
			expect(who.pos == from and who.ap == 2 and other.pos == mate and other.ap == 2, "a tap meant for one person doesn't walk another")
		else:
			expect(who.pos != from and other.pos == mate and other.ap == 2, "with the map lifted first, the order is for who was selected")
		if other.pos != mate:
			await _put_back(other, mate)
		await _put_back(who, from)
		t._select(who)
		await _frames(2)
	# The view glides after a walk: the tile is the one the finger landed on.
	var meant: Vector2i = t.to_tile(_ground_hit(on))
	_touch(0, on, true)
	var cam_was: Vector3 = t.cam.global_position
	t.cam.global_position += t.cam.global_basis.x * 1.6
	_touch(0, on, false)
	t.cam.global_position = cam_was
	await create_timer(0.2).timeout
	expect(who.pos == meant, "a tap goes to the tile it landed on, though the view moved")
	await _put_back(who, from)
	# A lift that got lost doesn't cost the next tap, however quick.
	_touch(0, on, true)
	await process_frame
	_tap(0, on)
	await create_timer(0.2).timeout
	expect(who.pos != from, "a quick tap after a lost lift is an order")
	await _put_back(who, from)
	# A thumb that holds the phone rests on the map: the other hand still gives orders, and lifting the thumb gives none, though
	# it lies on ground somebody could walk to.
	var thumb := _reachable_point(who, t.to_tile(_ground_hit(on)))
	expect(thumb.x >= 0, "found a second tile for the thumb")
	_touch(3, thumb, true)
	await create_timer(0.5).timeout
	expect(who.pos == from, "a thumb resting on the map moves nobody")
	_tap(4, on)
	await create_timer(0.2).timeout
	expect(who.pos != from, "a tap beside a resting thumb is still an order")
	await _put_back(who, from)
	expect(t.battle.reachable(who, who.ap).has(t.to_tile(_ground_hit(thumb))), "the thumb lies on ground they could walk to")
	_touch(3, thumb, false)
	await create_timer(0.3).timeout
	expect(who.pos == from and who.ap == 2 and t.selected == who and not t.busy, "and the thumb coming off gives none")
	# A real mouse, on the map itself.
	for down in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = _to_window(on)
		mb.global_position = mb.position
		Input.parse_input_event(mb)
		Input.flush_buffered_events()
	await create_timer(0.2).timeout
	expect(who.pos != from, "a mouse click on the map is an order")


## No card, and nothing left over from one: for a moment after it closes, the ground it lay on takes no touches.
func _clear_table() -> void:
	if _card_open():
		t._close_card()
	while t.card_shade != null:
		await process_frame


func _put_back(who, from: Vector2i) -> void:
	while t.busy:
		await process_frame
	who.pos = from
	who.ap = 2
	t.unit_nodes[who].global_position = t.to_world(from)
	t._refresh()
	t.cam_goal = Vector3.INF
	t._frame_camera()
	await _frames(3)


## A viewport point over an empty in-bounds tile, clear of the HUD, or (-1, -1).
func _empty_map_point() -> Vector2:
	for y in range(20):
		for x in range(20):
			var p := Vector2i(x, y)
			if not t.Battle.in_bounds(p) or t.battle.unit_at(p) != null:
				continue
			var sp: Vector2 = t.cam.unproject_position(t.to_world(p))
			if sp.x > 300 and sp.x < 900 and sp.y > 160 and sp.y < 520 and t.to_tile(_ground_hit(sp)) == p:
				return sp
	return Vector2(-1, -1)


## A viewport point over a tile `u` can walk to (and `too`, when given), clear of the HUD, or (-1, -1).
func _reachable_point(u, but := Vector2i(-1, -1), too = null) -> Vector2:
	for p in t.battle.reachable(u, u.ap).keys():
		if p == u.pos or p == but or t.battle.unit_at(p) != null or (too != null and not t.battle.reachable(too, too.ap).has(p)):
			continue
		var sp: Vector2 = t.cam.unproject_position(t.to_world(p))
		if sp.x > 200 and sp.x < 1000 and sp.y > 120 and sp.y < 540 and t.to_tile(_ground_hit(sp)) == p:
			return sp
	return Vector2(-1, -1)


func _ground_hit(sp: Vector2) -> Vector3:
	var o: Vector3 = t.cam.project_ray_origin(sp)
	var d: Vector3 = t.cam.project_ray_normal(sp)
	return o + d * ((0.3 - o.y) / d.y)


func _run() -> void:
	Engine.set_meta("mission", {"params": {"guards": 5, "legitimacy": 1, "seed": 4, "squad": [
		{"name": "You", "op": 0, "is_you": true}, {"name": "Mara", "op": 1, "is_you": false},
		{"name": "Kesh", "op": 2, "is_you": false}, {"name": "Teodor", "op": 3, "is_you": false}]}})
	change_scene_to_file("res://scenes/tactical.tscn")
	await _frames(8)
	t = current_scene
	expect(_card_open(), "a fresh Signal Box fight opens on the brief")

	# 1. Normal touch: one finger taps Go.
	_tap(0, _go_center())
	await _frames(3)
	expect(not _card_open(), "one finger tapping Go dismisses the brief")
	# 1b. Nothing covers the goal markers (Blitzo, build 76: "EXIT (after the upload)" sat under Mara's tag and
	#     the coach pill). Tags avoid the marker boxes and each other; the pill sits clear of them.
	await _frames(4)
	var marks: Array[Rect2] = t.goal_marker_rects()
	var tags: Array[Rect2] = t.drawn_tags
	expect(marks.size() >= 1 and tags.size() >= 4, "markers and tags were laid out (%d markers, %d tags)" % [marks.size(), tags.size()])
	var clash := ""
	for i in range(tags.size()):
		for m in marks:
			if tags[i].intersects(m):
				clash += " tag%d/marker" % i
		for j in range(i + 1, tags.size()):
			if tags[i].intersects(tags[j]):
				clash += " tag%d/tag%d" % [i, j]
	expect(clash == "", "no tag covers a goal marker or another tag" + clash)
	if t.coach != null and is_instance_valid(t.coach) and t.coach.visible:
		var cr: Rect2 = t.coach.get_global_rect()
		expect(not marks.any(func(m): return cr.intersects(m)), "the 'Tap a blue tile' pill sits clear of the goal markers")
		expect(cr.position.y >= t.TOP_H, "the pill stays below the top bar")
		var under := tags.filter(func(r): return r.intersects(cr)).size()
		expect(under == 0, "no tag sits under the 'Tap a blue tile' pill (%d did)" % under)

	# 2. Landscape grip: a thumb rests on the top bar (it owns the touch->mouse click), then another
	#    finger taps Go. Build 62 ignored this tap.
	t._show_brief()
	await _frames(3)
	_touch(3, Vector2(300, 20), true)
	await _frames(2)
	_tap(4, _go_center())
	await _frames(3)
	expect(not _card_open(), "Go works with a thumb resting on the screen")
	_touch(3, Vector2(300, 20), false)
	await _frames(2)

	# 3. A tap on the card body (missed the small Go) dismisses too; the map underneath doesn't move.
	t._show_brief()
	await _frames(3)
	var sel = t.selected
	_tap(0, _body_point())
	await _frames(3)
	expect(not _card_open() and t.selected == sel, "a tap on the brief's text dismisses it, nothing else")

	# 4. Orientation: the window turns portrait and back while the brief is up, then Go.
	var land: Vector2i = root.size
	t._show_brief()
	await _frames(3)
	root.size = Vector2i(414, 896)
	await _frames(4)
	root.size = Vector2i(896, 414)
	await _frames(4)
	expect(_card_open(), "the brief survives turning the phone")
	_tap(0, _go_center())
	await _frames(3)
	expect(not _card_open(), "Go dismisses after portrait -> landscape")
	t._show_brief()
	await _frames(3)
	root.size = Vector2i(414, 896)
	await _frames(4)
	_tap(0, _go_center())
	await _frames(3)
	expect(not _card_open(), "Go dismisses in portrait too")
	root.size = land
	await _frames(4)

	# 5. Repeated taps act once (touch + its emulated click, a double tap, a third tap after close).
	var count := [0]
	t._show_card("TEST", "body", [["Go", func(): count[0] += 1; t._close_card()]])
	await _frames(3)
	var at := _go_center()
	_tap(0, at)
	_tap(0, at)
	await _frames(2)
	_tap(0, at)
	await _frames(3)
	expect(count[0] == 1 and not _card_open(), "three quick taps on Go act once (got %d)" % count[0])
	# The extra taps land on the map once the card is gone: they mustn't move or deselect anyone.
	# Probe: a guard's threat view is up; any tap that reaches the map dismisses it (first tap away).
	# (Wait out any move the taps above started: the map ignores taps while someone walks.)
	await create_timer(1.0).timeout
	while t.busy:
		await process_frame
	var guard = t.battle.alive_units("regime")[0]
	t._show_brief()
	await _frames(3)
	var spot := _empty_map_point()
	expect(spot.x >= 0, "found an empty map tile on screen for the probe")
	var before = t.selected
	var before_state := var_to_str(t.battle.to_dict())
	t.aimed = guard
	_tap(0, _go_center())
	await _frames(1)
	_tap(0, spot)   # the second tap of a double tap, right after Go closed the card
	await _frames(3)
	expect(not _card_open() and t.selected == before and t.aimed == guard and var_to_str(t.battle.to_dict()) == before_state,
		"a tap right after Go closes the brief doesn't reach the map")
	# Slow phone: the queued second tap arrives after a long frame (WebKit's software renderer runs
	# ~600 ms a frame). Still the rest of the same double tap: ignored.
	t._show_brief()
	await _frames(3)
	_tap(0, _go_center())
	OS.delay_msec(600)
	_tap(0, spot)
	await _frames(2)
	expect(t.aimed == guard, "a double tap's second half after a 600 ms frame still doesn't reach the map")
	await create_timer(0.6).timeout
	await _frames(5)
	_tap(0, spot)
	await _frames(3)
	expect(t.aimed == null, "a tap on the map a moment later works as usual")
	await create_timer(0.6).timeout
	# ...with a thumb down as well.
	count[0] = 0
	t._show_card("TEST", "body", [["Go", func(): count[0] += 1; t._close_card()]])
	await _frames(3)
	_touch(3, Vector2(300, 20), true)
	at = _go_center()
	_tap(4, at)
	_tap(5, at)
	await _frames(3)
	expect(count[0] == 1, "repeated taps with a thumb down act once (got %d)" % count[0])
	_touch(3, Vector2(300, 20), false)
	await _frames(2)

	# 6. Two-button cards only act on the button tapped: a tap on the body does nothing.
	var stay := [0]
	var go := [0]
	t._show_card("TWO", "body", [["Stay", func(): stay[0] += 1; t._close_card()], ["Leave anyway", func(): go[0] += 1; t._close_card()]])
	await _frames(3)
	_tap(0, _body_point())
	await _frames(3)
	expect(stay[0] == 0 and go[0] == 0 and _card_open(), "a two-button card ignores taps on its text")
	var bs: Array = t.brief_panel.find_children("*", "Button", true, false)
	_tap(0, bs[0].get_global_rect().get_center())
	await _frames(3)
	expect(stay[0] == 1 and go[0] == 0 and not _card_open(), "a two-button card does only the tapped button")

	# 7. Mouse (desktop web) still works.
	t._show_brief()
	await _frames(3)
	var c := _go_center()
	for down in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = _to_window(c)
		mb.global_position = mb.position
		Input.parse_input_event(mb)
		Input.flush_buffered_events()
	await _frames(3)
	expect(not _card_open(), "a mouse click on Go dismisses the brief")

	# 8. Pause (Dec 1): the web has no back button, so the top bar has one. A finger tap opens the menu,
	#    Resume closes it; Esc does what Android's back does.
	var has_pause: bool = t.pause_btn != null and t.pause_btn.is_inside_tree() and t.pause_btn.is_visible_in_tree()
	expect(has_pause, "the fight shows a Pause button")
	if not has_pause:
		print("CARD TOUCH FAIL")
		quit(1)
		return
	_tap(0, t.pause_btn.get_global_rect().get_center())
	await _frames(3)
	expect(t.pause_layer != null and paused, "tapping Pause opens the pause menu and stops the fight")
	var resume: Button = t.pause_layer.find_children("*", "Button", true, false)[0]
	expect(resume.text == "Resume" and resume.get_global_rect().size.y >= 64, "Resume is the first, full-size button")
	_tap(0, resume.get_global_rect().get_center())
	await _frames(3)
	expect(t.pause_layer == null and not paused, "tapping Resume closes it and the fight runs again")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await _frames(3)
	expect(t.pause_layer != null and paused, "Esc pauses (desktop browsers)")
	_key(KEY_ESCAPE)
	await _frames(3)
	expect(t.pause_layer == null and not paused, "a second Esc closes the pause menu")
	_key(KEY_P)
	await _frames(3)
	expect(t.pause_layer != null and paused, "P pauses")
	_key(KEY_P)
	await _frames(3)
	expect(t.pause_layer == null and not paused, "P again resumes")
	# Esc with Settings open from the pause menu: closes Settings first, the menu stays; the next Esc resumes.
	_key(KEY_P)
	await _frames(3)
	var settings_btn: Button = t.pause_layer.find_children("*", "Button", true, false).filter(func(b): return b.text == "Settings")[0]
	_tap(0, settings_btn.get_global_rect().get_center())
	await _frames(3)
	expect(_sheet_open(), "Settings opens from the pause menu")
	_key(KEY_ESCAPE)
	await _frames(3)
	expect(not _sheet_open() and t.pause_layer != null and paused, "Esc closes Settings first; the pause menu stays")
	_key(KEY_P)
	await _frames(3)
	expect(t.pause_layer == null and not paused, "then P resumes")

	# 9. After Pause -> Resume, the board takes taps again (Blitzo, build 75: "the board went dead after one
	#    Pause/Resume"). Pause with the button, Resume with a tap, then tap a reachable tile: You moves.
	_tap(0, t.pause_btn.get_global_rect().get_center())
	await _frames(3)
	var res2: Button = t.pause_layer.find_children("*", "Button", true, false)[0]
	_tap(0, res2.get_global_rect().get_center())
	await create_timer(0.6).timeout   # past the card tap guard, like a player would be
	await _frames(3)
	var mover = t.selected
	var from: Vector2i = mover.pos
	var dest := _reachable_point(mover)
	expect(dest.x >= 0, "found a reachable tile on screen for the probe")
	if dest.x >= 0:
		_tap(0, dest)
		await create_timer(1.5).timeout
		await _frames(5)
		expect(mover.pos != from, "after Pause -> Resume a tap on a blue tile moves %s (%s -> %s)" % [mover.name, from, mover.pos])

	await _hands_on_the_map()
	await _nothing_on_the_buttons()
	await _exit_beside_the_people()
	await _exit_while_the_camera_moves()
	print("CARD TOUCH PASS" if ok else "CARD TOUCH FAIL")
	quit(0 if ok else 1)


## Vig, PR #61: the grey EXIT label sat on the news lines and the hearts. Wherever the south edge lands on the screen,
## it stays off the news, the faces and the buttons, also with eight people in the row.
func _nothing_on_the_buttons() -> void:
	var font: Font = t._map_font()
	t.log_label.text = "Riot 12 drops his rifle and puts his hands up\nMore police come down from the north"
	for i in 5:
		var more: Button = t.squad_row.get_child(0).duplicate()
		t.squad_row.add_child(more)
	await _frames(3)
	var vp: Vector2 = t.get_viewport().get_visible_rect().size
	var on := {"news": 0, "faces": 0, "buttons": 0}
	for x in range(0, int(vp.x), 40):
		for y in range(int(vp.y) - 220, int(vp.y) + 60, 20):
			var r: Rect2 = t._marker_layout(font, Vector2(x, y), "▼ EXIT (AFTER THE JOB)")[0]
			on.news += int(r.intersects(t._news_rect()))
			on.faces += int(r.intersects(t._faces_rect()))
			on.buttons += int(r.intersects(t.end_btn.get_global_rect()) or r.intersects(t.acts.get_global_rect()))
	expect(on.news + on.faces + on.buttons == 0, "the EXIT label keeps off the news, the faces and the buttons %s" % str(on))


## Vig, PR #62: at the Garden Party the EXIT label ran through the ring under Corvina's feet, and one guard's "?" stood right
## against the next guard's tag ("MARKSMAN ? ?"). Our people stand along the south edge, the guards in a knot.
func _exit_beside_the_people() -> void:
	var ours: Array = t.battle.alive_units("us")
	var free := []
	for row in [t.Battle.H - 1, t.Battle.H - 2]:
		for x in range(2, t.Battle.W - 2):
			if t.battle.standable(Vector2i(x, row)):
				free.append(Vector2i(x, row))
	free.sort_custom(func(a, b): return absi(a.x - t.Battle.W / 2) < absi(b.x - t.Battle.W / 2))
	var touched := 0
	var seen := 0
	for shift in 6:   # where they stand along the edge
		for i in ours.size():
			ours[i].pos = free[(i * 2 + shift) % free.size()]
			t.unit_nodes[ours[i]].position = t.to_world(ours[i].pos)
		t._refresh()
		t._frame_camera(true)
		await _frames(2)
		if t.cam_tween:
			t.cam_tween.custom_step(1.0)
		await _frames(3)
		var marks: Array[Rect2] = t.goal_marker_rects()
		var exit: Rect2 = marks[marks.size() - 1]
		for u in ours:
			seen += 1
			for a in 12:
				if exit.has_point(t.cam.unproject_position(t.to_world(u.pos) + Vector3(cos(a * PI / 6), 0.05, sin(a * PI / 6)) * 0.45)):
					touched += 1
					break
	expect(seen > 0 and touched == 0, "the EXIT label stays off the rings of whoever stands along the edge (%d of %d touched)" % [touched, seen])
	var guards: Array = t.battle.alive_units("regime")
	var close := 0
	var tagged := 0
	for back in range(3, 8):   # a knot of them in front of our people, a row further off each time
		var spots := []
		for dy in 3:
			for dx in range(-2, 3):
				var at := Vector2i(t.Battle.W / 2 + dx, t.Battle.H - 1 - back - dy)
				if t.battle.standable(at):
					spots.append(at)
		for i in guards.size():
			guards[i].pos = spots[(i * 2 + back) % spots.size()]
			guards[i].state = t.Battle.PATROL
			t.unit_nodes[guards[i]].position = t.to_world(guards[i].pos)
		t._refresh()
		await _frames(4)
		var tags: Array[Rect2] = t.drawn_tags
		tagged += tags.size() - ours.size()
		for i in tags.size():
			for j in range(i + 1, tags.size()):
				close += int(tags[i].grow_individual(6, 0, 6, 0).intersects(tags[j]))
	expect(tagged >= 10, "the guards in the knot were tagged (%d)" % tagged)
	expect(close == 0, "two tags side by side have room between them (%d pairs without)" % close)


## Vig, PR #63: tapping Brisa, Juno and Reyk one after another made the camera zoom, and for a moment EXIT lay across a ring:
## everything written on the board was laid out from where the camera had been a frame before. A phone's shape (844x390); our
## people picked one after another, two of them far off, and every picture on the way is looked at, as it is drawn.
func _exit_while_the_camera_moves() -> void:
	var was: Vector2i = root.size
	root.size = Vector2i(844, 390)
	await _frames(3)
	var ours: Array = t.battle.alive_units("us")
	var edge: int = t.Battle.H - 1
	var mid: int = t.Battle.W / 2
	var seen := 0
	var moving := 0
	var on_a_ring := 0
	var late := 0.0
	var gone := 0
	var from := [t.cam.global_transform]
	var note := func(): from[0] = t.cam.global_transform
	t.overlay.draw.connect(note)
	# About twenty pictures a game second on any machine: a fast one waits, a slow one gets slower time.
	Engine.max_fps = 20
	await _frames(4)
	Engine.time_scale = clampf(0.05 / maxf(t.get_process_delta_time(), 0.001), 0.1, 1.0)
	for spots in [[Vector2i(mid - 1, edge), Vector2i(mid + 1, edge), Vector2i(2, 3), Vector2i(t.Battle.W - 3, edge - 1)],
			[Vector2i(mid, edge), Vector2i(mid - 3, edge - 1), Vector2i(t.Battle.W - 2, 4), Vector2i(mid + 3, edge)],
			[Vector2i(mid + 2, edge), Vector2i(1, edge), Vector2i(mid, 2), Vector2i(mid - 1, edge - 1)]]:
		for i in ours.size():
			var at: Vector2i = spots[i % spots.size()]
			for dx in [0, 1, -1, 2, -2, 3, -3]:   # the nearest free place in that row
				var near := at + Vector2i(dx, 0)
				if t.battle.standable(near) and not ours.slice(0, i).any(func(u): return u.pos == near):
					at = near
					break
			ours[i].pos = at
			t.unit_nodes[ours[i]].position = t.to_world(at)
		t._refresh()
		await _frames(2)
		for turn in 2:
			for i in ours.size():
				t._select(ours[i])
				for k in (2 if turn == 0 else 9):   # quickly first, then letting it arrive
					await process_frame   # the start of the next one: everything is as it was drawn (a build machine draws no pictures to wait for)
					seen += 1
					late = maxf(late, from[0].origin.distance_to(t.cam.global_position))
					moving += int(t._camera_moving())
					if not t.drawn_exit.has_area():
						gone += 1
						continue
					for u in ours:
						var hit := false
						for a in 16:
							var out := Vector3(cos(a * PI / 8), 0, sin(a * PI / 8)) * 0.45
							hit = hit or t.drawn_exit.has_point(t.cam.unproject_position(t.ring_nodes[u][0].global_position + out))
						on_a_ring += int(hit)
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	t.overlay.draw.disconnect(note)
	expect(moving >= 6, "the camera was on its way in some of the pictures (%d of %d)" % [moving, seen])
	expect(late < 0.001, "what is written on the board is laid out from where the camera is now (%.2f m behind)" % late)
	expect(on_a_ring == 0, "EXIT crosses nobody's ring while the camera moves (%d times in %d pictures)" % [on_a_ring, seen])
	expect(gone * 5 <= seen, "and it is there to read (missing from %d of %d)" % [gone, seen])
	root.size = was
	await _frames(3)
