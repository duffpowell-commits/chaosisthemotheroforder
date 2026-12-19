extends SceneTree
## Renders the chapter-1 story scenes to docs/renders/story/ (xvfb-run -a godot --path . --rendering-driver opengl3
## --script tools/capture_story.gd): the dream's choice and its receipt (lie path), the queue, Teodor's recipe scene.

func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _snap(name: String) -> void:
	await _frames(12)
	root.get_viewport().get_texture().get_image().save_png("res://docs/renders/story/%s.png" % name)
	print("saved ", name)


## Steps the open scene until a line containing `text` is on screen.
func _until(g, text: String) -> void:
	for i in range(40):
		if g.dlg_log.any(func(l): return String(l.text).contains(text)):
			return
		g._dialogue_step()
		await _frames(2)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/renders/story"))
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(6)
	var g = current_scene
	g._new_run()
	g.s.teodor.path = "lie"
	g.s.teodor.lied = true
	g.show_dialogue("dream", func(_v): pass)
	g._dialogue_step()   # the narration, then the choice
	await _snap("1_dream_choice")
	g.dlg_runner.choose(0)   # Sleep
	g._dialogue_step()
	await _until(g, "A promise to a man")
	await _snap("2_dream_receipt_lie")
	await _until(g, "smiling like him")
	await _snap("3_dream_queue")
	g.show_dialogue("joined_trust", func(_v): pass)
	await _until(g, "Six years")
	await _snap("4_teodor_recipe")
	quit()
