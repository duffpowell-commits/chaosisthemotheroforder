extends SceneTree
## Plays the whole short game with the squad bot on the real scenes, and drops it and picks it up again at every step:
##   godot --headless --path . --script tools/jam_check.gd   -> last line JAM PASS

const Night = preload("res://scripts/jam/night.gd")
const Keep = preload("res://scripts/jam/keep.gd")
const Bot = preload("res://scripts/tactics/mission_bot.gd")
const Battle = preload("res://scripts/tactics/battle.gd")
const FrontPage = preload("res://scripts/jam/front_page.gd")
const SavedFile = preload("res://scripts/saved_file.gd")

var bad := 0


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	bad += int(not good)


func _initialize() -> void:
	go.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func until(what: Callable, ms := 20000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await process_frame
	return false


func press(name: String) -> bool:
	for b in root.find_children("*", "Button", true, false):
		if b.text.to_upper() == name.to_upper() and b.is_visible_in_tree():
			b.pressed.emit()
			return true
	ok(false, "no button %s" % name)
	return false


func here(scene: String) -> bool:
	return current_scene != null and current_scene.scene_file_path.ends_with(scene)


## The tab is gone and comes back: only what was saved is left.
func reopen() -> void:
	Engine.remove_meta("mission")
	Engine.remove_meta("night")
	change_scene_to_file("res://scenes/jam.tscn")
	await until(func(): return here("jam.tscn") and current_scene.where == "title")
	await frames(2)


func fight(loud: bool) -> void:
	await until(func(): return here("tactical.tscn") and current_scene.battle != null)
	var f = current_scene
	await frames(3)
	ok(f.brief_panel != null, "%s opens on its brief" % f.battle.mission_id)
	f._close_card()
	ok(f.painted != null, "%s is painted" % f.battle.mission_id)
	f.selected = f.battle.alive_units(Battle.US)[0]
	ok(f.mission_meta.night.hint(f) != "", "the first turn says what to do")
	for turn in 3:
		for u in f.battle.alive_units(Battle.US):
			Bot.act(f.battle, u, loud)
		f.battle.end_turn()
		f._refresh()
	ok(f._save_fight(), "the fight saves")
	var was: int = f.battle.turn
	await reopen()
	press(Night.words("title").go_on)
	await until(func(): return here("tactical.tscn") and current_scene.battle != null)
	f = current_scene
	ok(f.battle.turn == was, "closed on turn %d, it opens on turn %d" % [was, f.battle.turn])
	while not f.battle.is_over():
		for u in f.battle.alive_units(Battle.US):
			Bot.act(f.battle, u, loud)
		if not f.battle.is_over():
			f.battle.end_turn()
	var kept := [false]
	Keep.stand_in = func(): return kept[0]
	f._refresh()
	await create_timer(1.2).timeout
	ok(here("tactical.tscn") and root.has_node("keep_card"), "the result waits while the browser hasn't got it")
	kept[0] = true
	await until(func(): return here("jam.tscn"))
	Keep.stand_in = Callable()
	ok(here("jam.tscn") and not root.has_node("keep_card"), "and shows once it has")
	await frames(2)


func go() -> void:
	SavedFile.drop(Night.PATH)
	for pick in ["air", "dark"]:
		await reopen()
		press(Night.words("title").start if Night.load_saved() == null or Night.load_saved().stage == "page" else Night.words("title").over)
		await fight(pick == "dark")
		ok(current_scene.where == "after_one", "job one: %s" % current_scene.night.one)
		await reopen()
		press(Night.words("title").go_on)
		await frames(2)
		ok(current_scene.where == "after_one", "closed on the result, it opens on the result")
		press(Night.words("after_one").button)
		await frames(2)
		await reopen()
		press(Night.words("title").go_on)
		await frames(2)
		ok(current_scene.where == "choice", "closed on the choice, it opens on the choice")
		press(Night.words("choice")[pick].title)
		await fight(pick == "dark")
		var n = current_scene.night
		ok(n.stage == "after_two" and n.choice == pick, "job two, %s: %s" % [pick, n.two])
		press(Night.words("after_two").button)
		await frames(4)
		var paper: Control = current_scene.find_child("paper", true, false)
		ok(paper != null and n.page() in ["all", "read", "back", "late", "thanks", "mourn"], "the morning's page: %s" % n.headline()[0])
		var again = Night.load_saved()
		ok(again != null and again.stage == "page" and again.headline() == n.headline(), "and it is kept")
	pages()
	print("JAM PASS" if bad == 0 else "JAM FAIL %d" % bad)
	quit(int(bad > 0))


## Every front page comes up from the night that earns it, with nothing left to fill in and somebody named if somebody was left.
func pages() -> void:
	var seen := {}
	for aired in [true, false]:
		for her in [true, false]:
			for plates in [true, false]:
				for kills in [0, 1, 9]:
					for left in [[], ["You"], ["Mara", "You", "Kesh"]]:
						for c in ["air", "dark"]:
							var n = Night.new()
							n.choice = c
							n.one = {"success": aired, "hurt": ["Mara"], "left": [], "kills": kills, "defections": 1, "load_out": false}
							n.two = {"success": her, "hurt": left, "left": left + ([] if her else ["Halina"]), "kills": 0, "defections": 0, "load_out": plates}
							seen[n.page()] = true
							var all: String = " ".join(n.headline()) + str(n.small_print())
							if "%" in all or n.small_print().size() < 4 or n.small_print().size() > 4:
								ok(false, "a page with a hole in it: %s" % all)
							if not left.is_empty() and not ("red scarf" in all):
								ok(false, "nobody says who was left: %s" % all)
	ok(seen.size() == 6, "all six pages can happen: %s" % [seen.keys()])
