extends RefCounted
## A browser keeps a file in memory first and copies it into its own storage a moment later, so a page closed too soon loses it.
## `await Keep.wait(node, night)` holds a result back until the browser's storage has the newest save: what a player was told is what
## they find when they come back. Elsewhere a written file is kept and this returns at once. The idea is Wash, Rinse, Regret's kept.gd.

const Poster = preload("res://scripts/ui/poster.gd")
const FightHud = preload("res://scripts/tactics/fight_hud.gd")
const Data = preload("res://scripts/sim/data.gd")
const SAY_MS := 700
const ASK_MS := 8000     # after this long it's the player's choice to stay or go on
const DRAW_MS := 400
const RETRY_MS := 5000   # no answer in this long: the file is written once more, so the browser copies it again

static var web := OS.has_feature("web")
static var stand_in := Callable()   # tests answer for the browser: is the newest save in there yet?
static var _id := 0
static var _asked := ""
static var _asked_at := 0

const ASK := """(function (file, want, id, giveUp) {
	window.nightAsk = id;
	var end = Date.now() + giveUp;
	function again() { if (window.nightAsk === id && Date.now() < end) setTimeout(look, 40); }
	function look() {
		try {
			var o = indexedDB.open('/userfs');
			o.onerror = again;
			o.onsuccess = function () {
				var db = o.result;
				if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); return again(); }
				var q = db.transaction('FILE_DATA').objectStore('FILE_DATA').get(file);
				q.onerror = function () { db.close(); again(); };
				q.onsuccess = function () {
					db.close();
					var e = q.result;
					if (e && e.contents && new TextDecoder().decode(e.contents) === want) window.nightKept = id; else again();
				};
			};
		} catch (err) { again(); }
	}
	look();
})(%s, %s, %d, %d);"""


## True once the newest save is kept; false if the player was told it isn't and chose to go on.
static func wait(on: Node, night) -> bool:
	var tree := on.get_tree()
	var w: Dictionary = Data.table("jam").words.saving
	while night.failed:
		var said := [""]
		var card := _card(tree, w.failed, [w.retry, w.anyway], said)
		while said[0] == "":
			await tree.process_frame
		card.queue_free()
		if said[0] == w.anyway:
			return false
		night.save()
	if not web and not stand_in.is_valid():
		return true
	if web and not OS.is_userfs_persistent():
		var said := [""]
		var card := _card(tree, w.never, [w.anyway], said)
		while said[0] == "":
			await tree.process_frame
		card.queue_free()
		return false
	var from := Time.get_ticks_msec()
	var drawn := from
	var up: CanvasLayer = null
	var answer := [""]
	var asking := false
	while not _landed(night) and answer[0] == "":
		var ms := Time.get_ticks_msec() - from
		if up == null and ms > SAY_MS:
			up = _card(tree, w.wait, [], answer)
			drawn = 0
		elif not asking and ms > ASK_MS:
			asking = true
			up.queue_free()
			up = _card(tree, w.late, [w.anyway], answer)
			drawn = 0
		var draw := Time.get_ticks_msec() - drawn > DRAW_MS   # on a slow phone it is the drawing that holds the browser's copy up
		RenderingServer.render_loop_enabled = draw
		if draw:
			drawn = Time.get_ticks_msec()
		await tree.process_frame
	RenderingServer.render_loop_enabled = true
	if up != null:
		up.queue_free()
	return answer[0] == ""


static func _landed(night) -> bool:
	if stand_in.is_valid():
		return stand_in.call()
	var now: String = night.saved_text
	if _asked != now or Time.get_ticks_msec() - _asked_at > RETRY_MS:
		if _asked == now:
			night.save()
		_asked = now
		_asked_at = Time.get_ticks_msec()
		_id += 1
		JavaScriptBridge.eval(ASK % [JSON.stringify(ProjectSettings.globalize_path(night.PATH)), JSON.stringify(now), _id, RETRY_MS * 4], true)
	var a = JavaScriptBridge.eval("window.nightKept || 0", true)
	return (a is int or a is float) and int(a) == _id   # an older question's yes doesn't count


static func _card(tree: SceneTree, text: String, buttons: Array, said: Array) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "keep_card"
	layer.layer = 91
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(c)
	var p := Poster.card()
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var l := FightHud.words(text, 26, Poster.BLACK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520 if not buttons.is_empty() else 160, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	for b in buttons:
		var btn := Button.new()
		btn.text = str(b).to_upper()
		btn.custom_minimum_size = Vector2(320, 72)
		Poster.button(btn, b == buttons[0], 26)
		btn.pressed.connect(func(): said[0] = b)
		v.add_child(btn)
	tree.root.add_child(layer)
	return layer
