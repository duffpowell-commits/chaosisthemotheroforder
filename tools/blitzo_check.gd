extends "res://tools/first_weeks_check.gd"
## Standard, two lost Signal Box fights, no forced results. Run with a clean test profile.
## godot --headless --fixed-fps 30 --path . -s tools/blitzo_check.gd

func _job(action: String, op: int) -> void:
	await _tap("job_" + action)
	await _tap("who_" + str(op))


func _run() -> void:
	root.size = Vector2i(844, 390)
	var g = await _game()
	g.s = Campaign.new_run(11)
	g.show_district()
	await _frames(5)
	await _tap("end_week")
	expect(g.overlay != null and g.s.week == 1, "empty week warning")
	await _tap("GIVE OUT JOBS")
	await _job("aid", 1)
	await _job("see_teodor", 0)
	await _job("listen", 2)
	await _tap("end_week")
	await _read("meet")
	if g.where == "still teodor":
		await _tap("CONTINUE")
	await _report(g)
	await _tap("PLAN WEEK 2")
	await _read("week_2")
	for w in [2, 3]:
		await _job("signal_box", w - 2)
		await _job("aid" if w == 3 else "listen", 2)
		if w == 2:
			await _job("lay_low", 1)
			expect(_says(g.screen, "3 OF 3 JOBS SET"), "three fit operatives")
		else:
			expect(_says(g.screen, "2 OF 2 JOBS SET"), "two ready in week 3")
			await _tap("job_see_teodor")
			expect(not _says(g.overlay, "left to give") and _says(g.overlay, "Tap to move"), "both can move, no phantom third job")
			await _tap("BACK")
		await _tap("end_week")
		if is_instance_valid(g) and g.where == "dialogue dream":
			g._dialogue_finish_fast()
		await _frames(10)
		if not "battle" in current_scene:
			expect(false, "fight launched")
			quit(1)
			return
		await _fight(current_scene, w)
		await _frames(12)
		g = current_scene
		await _report(g)
		await _tap("PLAN WEEK " + str(w + 1))
		await _read("week_" + str(w + 1))
	await _tap("job_signal_box")
	expect(_says(g.overlay, "2 left to give") and not _says(g.overlay, "MARA"), "week 4 retry offers only You and Kesh")
	await _tap("BACK")
	await _job("see_teodor", 2)
	await _tap("end_week")
	await _tap("CONTINUE")
	expect(_says(g.screen, "KESH GOT YOU IN"), "meeting credits Kesh and leaves You talking")
	g._dialogue_finish_fast()
	await _frames(5)
	print("BLITZO PASS" if ok else "BLITZO FAIL")
	quit(0 if ok else 1)


func _fight(t, week: int) -> void:
	var b = t.battle
	var actor := "You" if week == 2 else "Mara"
	await _click(t.brief_panel.get_global_rect().get_center())
	expect(t.brief_panel == null, "brief dismissed")
	expect(t.selected.name == actor and b.rescue == (week == 2), "solo %s, rescue %s" % [actor, b.rescue])
	if week == 3:
		var guard = b.alive_units("regime").filter(func(x): return x.wavering)[0]
		t.tap_tile(guard.pos)
		print("Mara only: ", t.tip_label.text if t.tip_label else "no tip")
		expect(not t._tip_seen("waver") and (not t.tip_label or not "Persuade" in t.tip_label.text), "no order to move absent You")
		t.tap_tile(Vector2i(2, 13))
	for n in 8:
		if b.is_over():
			break
		var u = t.selected
		var dest: Vector2i = u.pos
		for p in b.reachable(u, u.ap):
			if p.distance_to(b.box) < dest.distance_to(b.box):
				dest = p
		t.tap_tile(dest)
		while t.busy:
			await process_frame
		expect(t.selected == u and (u.ap > 0) == (t.acts.get_child_count() > 0), "%s still selected, %d AP, %d buttons" % [actor, u.ap, t.acts.get_child_count()])
		var start: int = b.log.size()
		await t._on_end_turn()
		if t.regime_panel:
			await _frames(4)
			var recap := " ".join(t.regime_panel.find_children("*", "Label", true, false).map(func(l): return l.text))
			print("RECAP ", recap.replace("\n", " / "))
			expect("spots " + actor in recap and recap.count("Guard 3 fires") == 1, "initial sighting and one shared cause")
			for line in b.log.slice(start):
				if " is alerted" in line:
					expect(line.get_slice(" is alerted", 0) in recap, "named: " + line)
			await _click(t.regime_panel.get_global_rect().get_center())
			expect(t.regime_panel == null, "recap dismissed")
			await _frames(8)
	expect(("Carried out: You." if week == 2 else "Didn't make it: Mara.") in t.result_label.text, "correct casualty")
	print("Battle ", week, " ", JSON.stringify(b.to_dict()).sha256_text())
	t._return_to_run(b.mission_result())


func _report(g) -> void:
	await _frames(12)
	print("W", g.s.week - 1, " ", g.where, " ", g.s.report, " ", g.s.to_json().sha256_text())
	expect(g.where == "report", "report shown")
	var sc: ScrollContainer = g.screen.find_children("*", "ScrollContainer", true, false)[0]
	var bottom := sc.get_global_rect().end.y
	var last := 0.0
	for n: Label in sc.find_children("*", "Label", true, false):
		if n.text.begins_with("—"):
			var r: Rect2 = n.get_global_transform() * Rect2(Vector2.ZERO, n.size)
			last = maxf(last, r.end.y)
	print("radio bottom %.1f, visible to %.1f" % [last, bottom])
	expect(last > 0 and last <= bottom, "whole radio report visible above PLAN")
