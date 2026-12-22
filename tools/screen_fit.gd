extends RefCounted
## Can a thumb reach every button on this screen? (Dec 22, 2026: on a new game END WEEK 1 sat below the bottom
## of the screen and nothing scrolled, so nobody could leave week 1. The checks missed it because they fire the
## button in code.) Used by tools/qol_check.gd (CI) and tools/campaign_ui_check.gd.
##
## A button is reachable if all of it is on the canvas, or if it sits in a list that scrolls and enough of that
## list is on the canvas to put a finger on. The canvas is 1280x720 on every phone (a longer phone gets black
## bars), so what changes a layout is the text size in Settings, not the phone.

const SLACK := 4.0       # px: cards lie a few degrees off square
const LIST_SLACK := 16.0 # px: a card in a list may lean further out before its middle is hard to hit
const MIN_WINDOW := 60.0 # px of a scrolling list that has to show (the smallest touch target)


static func problems(from: Node, canvas: Rect2) -> Array[String]:
	var out: Array[String] = []
	for b: BaseButton in from.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree():
			continue
		var r := b.get_global_rect()
		var why := ""
		var list := _scroller(b)
		if list == null:
			if not canvas.grow(SLACK).encloses(r):
				why = "runs off the screen and nothing scrolls"
		else:
			var win := list.get_global_rect().intersection(canvas)
			if win.size.y < minf(MIN_WINDOW, r.size.y) or win.size.x < MIN_WINDOW:
				why = "is in a list with only %dx%d px showing" % [int(win.size.x), int(win.size.y)]
			elif r.position.x < win.position.x - LIST_SLACK or r.end.x > win.end.x + LIST_SLACK:
				why = "is wider than the list it scrolls in"
		if why != "":
			out.append("'%s' %s (%d,%d to %d,%d on %dx%d)" % [_name(b), why, int(r.position.x), int(r.position.y),
				int(r.end.x), int(r.end.y), int(canvas.size.x), int(canvas.size.y)])
	return out


static func _scroller(n: Node) -> ScrollContainer:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return p
		p = p.get_parent()
	return null


static func _name(b: BaseButton) -> String:
	var t := str(b.get("text")) if b.get("text") != null else ""
	return t.left(28).replace("\n", " / ") if t != "" else str(b.name)
