extends Node
## Autoload "Swipe": a list scrolls from wherever a finger lands on it. Buttons, cards and holders keep every touch to
## themselves by default, so a swipe that began on a card did nothing and only the thin gaps between cards scrolled
## (Dec 22, 2026: "more below" was true on a tester's iPhone, and See Teodor was out of reach). Everything inside a
## ScrollContainer now passes its touches on; Godot itself lets go of the button once the list starts to move.

const SLACK := 14   # canvas pixels a thumb may wobble before a tap becomes a swipe


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is ScrollContainer:
		n.scroll_deadzone = maxi(n.scroll_deadzone, SLACK)
	elif n is Control and n.mouse_filter == Control.MOUSE_FILTER_STOP and not (n is Range or n is LineEdit or n is TextEdit) and _in_list(n):
		n.mouse_filter = Control.MOUSE_FILTER_PASS


static func _in_list(n: Node) -> bool:
	var p := n.get_parent()
	while p is Control:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false
