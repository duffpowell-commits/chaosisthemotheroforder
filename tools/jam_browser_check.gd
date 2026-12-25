extends SceneTree
## Writes the save tools/jam_browser_check.js starts from: job one, footage out, only You left and standing on the way out.
##   godot --headless --path . --script tools/jam_browser_check.gd -- OUTFILE

const Night = preload("res://scripts/jam/night.gd")
const Battle = preload("res://scripts/tactics/battle.gd")


func _initialize() -> void:
	var n = Night.new()
	n.seed_value = 12
	var b = Battle.create_mission(n.meta().params)
	b.upload = b.upload_turns
	for u in b.units:
		if u.side == Battle.REGIME:
			u.hp = 0
		elif u.is_you:
			u.pos = Vector2i(6, Battle.H - 1)
		else:
			u.escaped = true
	n.fight = b.to_dict()
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(n.to_text())
	f.close()
	quit()
