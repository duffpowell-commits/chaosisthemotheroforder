extends RefCounted
## Can a thumb reach every button on this screen? (Dec 22, 2026: on a new game END WEEK 1 sat below the bottom
## of the screen and nothing scrolled, so nobody could leave week 1. The checks missed it because they fire the
## button in code.) Used by tools/qol_check.gd (CI) and tools/campaign_ui_check.gd.
##
## A button is reachable if, after scrolling every list it sits in as far as that list really goes, all of it shows:
## on the canvas and inside everything that clips it. "As far as it really goes" is the scroll bar's own range, and
## zero on an axis whose scrolling is switched off (Vig, Dec 22, 2026: the first version called any button in a list
## reachable as long as the list itself showed, so a button cut off inside a list that can't scroll passed).
## A button too long for its list passes if a finger's width of it can be brought into view. The canvas is 1280x720 on
## every phone (a longer phone gets black bars), so what changes a layout is the text size in Settings, not the phone.
## Fixtures: cases() below, run by tools/qol_check.gd.

const SLACK := 4.0       # px: cards lie a few degrees off square
const LIST_SLACK := 16.0 # px sideways: a card in a list may lean further out before its middle is hard to hit
const MIN_WINDOW := 60.0 # px that have to show of a button longer than its list (the smallest touch target)


static func problems(from: Node, canvas: Rect2) -> Array[String]:
	var out: Array[String] = []
	for b: BaseButton in from.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree():
			continue
		var why := _why(b, canvas)
		if why != "":
			var r := b.get_global_rect()
			out.append("'%s' %s (%d,%d to %d,%d on %dx%d)" % [_name(b), why, int(r.position.x), int(r.position.y),
				int(r.end.x), int(r.end.y), int(canvas.size.x), int(canvas.size.y)])
	return out


## Why a finger can't get to all of this button, or "" if it can.
static func _why(b: BaseButton, canvas: Rect2) -> String:
	# Everything between the button and the screen that clips or scrolls, outermost first.
	var chain: Array[Control] = []
	var p := b.get_parent()
	while p != null and not (p is CanvasLayer):
		if p is Control and (p is ScrollContainer or p.clip_contents):
			chain.push_front(p)
		p = p.get_parent()
	var lists := chain.filter(func(c): return c is ScrollContainer)
	var window := canvas
	var moved := Vector2.ZERO      # how far the lists outside this one have carried it
	for c: Control in chain:
		var box := c.get_global_rect()
		window = window.intersection(Rect2(box.position + moved, box.size))
		if window.size.x <= 0.0 or window.size.y <= 0.0:
			return "is inside something that is off the screen"
		if c is ScrollContainer:
			# Bring the next list in, or the button itself, as far as this one lets us.
			var i := lists.find(c)
			var target: Control = lists[i + 1] if i + 1 < lists.size() else b
			var r := target.get_global_rect()
			moved += _pull(c, Rect2(r.position + moved, r.size), window)
	var at := Rect2(b.global_position + moved, b.get_global_rect().size)
	for axis in 2:
		var shows := minf(at.end[axis], window.end[axis]) - maxf(at.position[axis], window.position[axis])
		var lean := SLACK if axis == 1 or lists.is_empty() else LIST_SLACK
		var enough: float = at.size[axis] - lean * 2.0
		if not lists.is_empty() and at.size[axis] > window.size[axis]:
			enough = minf(enough, MIN_WINDOW)
		# From each edge, not just in total: a button may lean out a little on both sides.
		var cut := maxf(window.position[axis] - at.position[axis], at.end[axis] - window.end[axis])
		if shows < enough or (at.size[axis] <= window.size[axis] and cut > lean):
			var way: String = ["sideways", "up and down"][axis]
			if lists.is_empty():
				return "is cut off %s and nothing scrolls" % way
			return "is cut off %s even with its list scrolled all the way (%d of %d px show)" % [way, int(maxf(shows, 0.0)), int(at.size[axis])]
	return ""


## How far this list can move `r` toward the middle of `window`, within what its scroll bars allow.
static func _pull(list: ScrollContainer, r: Rect2, window: Rect2) -> Vector2:
	var out := Vector2.ZERO
	for axis in 2:
		var bar: ScrollBar = list.get_h_scroll_bar() if axis == 0 else list.get_v_scroll_bar()
		var mode: int = list.horizontal_scroll_mode if axis == 0 else list.vertical_scroll_mode
		if mode == ScrollContainer.SCROLL_MODE_DISABLED:
			continue
		var want: float = r.get_center()[axis] - window.get_center()[axis]
		var to := clampf(bar.value + want, bar.min_value, maxf(bar.min_value, bar.max_value - bar.page))
		out[axis] = bar.value - to
	return out


## Pages built to fool this check, and what it has to say about each: [name, page, should the button be reachable].
## Put each under a Control, wait for layout, then ask problems().
static func cases() -> Array:
	return [
		["a button below the screen with nothing to scroll", _page(func(root): _put(root, 700.0)), false],
		["a button in a list that scrolls to it", _list(func(sc, box): box.custom_minimum_size.y = 900.0; _put(box, 800.0)), true],
		["the same list with scrolling switched off", _list(func(sc, box):
			sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			_put(box, 500.0)), false],
		["a button half inside a list with scrolling switched off", _list(func(sc, box):
			sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			_put(box, 264.0)), false],
		["a list that stops short of the button", _list(func(sc, box): box.custom_minimum_size.y = 500.0; _put(box, 800.0)), false],
		["a button half cut off by a box that clips", _page(func(root):
			var clip := Control.new()
			clip.clip_contents = true
			clip.position = Vector2(100, 100)
			clip.size = Vector2(400, 200)
			root.add_child(clip)
			_put(clip, 160.0)), false],
		["a list whose lower half is off the screen, button at its end", _list(func(sc, box):
			sc.position.y = 520.0
			box.custom_minimum_size.y = 900.0
			_put(box, 820.0)), false],
		["a sideways list that scrolls to it", _list(func(sc, box): box.custom_minimum_size = Vector2(1400, 80); _put(box, 5.0, 1100.0)), true],
		["the same with sideways scrolling switched off", _list(func(sc, box):
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			box.custom_minimum_size.y = 80.0
			_put(box, 5.0, 1100.0)), false],
	]


static func _page(fill: Callable) -> Control:
	var root := Control.new()
	root.size = Vector2(1280, 720)
	fill.call(root)
	return root


static func _list(fill: Callable) -> Control:
	return _page(func(root):
		var sc := ScrollContainer.new()
		sc.position = Vector2(100, 100)
		sc.size = Vector2(400, 300)
		root.add_child(sc)
		var box := Control.new()
		sc.add_child(box)
		fill.call(sc, box))


static func _put(parent: Node, y: float, x := 20.0) -> void:
	var b := Button.new()
	b.text = "GO"
	b.position = Vector2(x, y)
	b.size = Vector2(200, 72)
	parent.add_child(b)


## The nearest list this sits in, or null.
static func _scroller(n: Node) -> ScrollContainer:
	var p := n.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	return p


static func _name(b: BaseButton) -> String:
	var t := str(b.get("text")) if b.get("text") != null else ""
	return t.left(28).replace("\n", " / ") if t != "" else str(b.name)
