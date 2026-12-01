extends SceneTree
## Renders "Two Cuts" frames to docs/renders/opening/ (needs a display: xvfb-run -a godot --path . --rendering-driver
## opengl3 --script tools/capture_opening.gd). Frames at 3 s (state TV), 7.5 s, 10 s and 13 s (phone), 17 s (title).

func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _run() -> void:
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(6)
	var g = current_scene
	g._new_run(true)
	await _frames(4)
	var o = g.opening
	o.set_process(false)
	var at := 0.0
	for pair in [[3.0, "1_state_tv"], [7.5, "2_some_soup_was"], [10.0, "3_phone_cut"], [13.5, "4_phone_date"], [17.0, "5_title_card"]]:
		o.advance(pair[0] - at)
		at = pair[0]
		await _frames(30)   # let the steam build up
		root.get_viewport().get_texture().get_image().save_png("res://docs/renders/opening/%s.png" % pair[1])
		print("saved ", pair[1])
	quit()
