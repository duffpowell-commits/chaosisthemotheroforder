extends Node
## Autoload "Swipe": a list scrolls from wherever a finger lands on it. Buttons, cards and holders keep every touch to
## themselves by default, so a swipe that began on a card did nothing and only the thin gaps between cards scrolled
## (Dec 22, 2026: "more below" was true on a tester's iPhone, and See Teodor was out of reach). Everything inside a
## ScrollContainer now passes its touches on; Godot itself lets go of the button once the list starts to move.

const SLACK := 14   # canvas pixels a thumb may wobble before a tap becomes a swipe


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(WATCH_TOUCHES, true)
		get_tree().root.window_input.connect(_mark_taken)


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


# ---------- touches the phone takes back ----------

## A touch the phone takes back (a swipe from the edge, a call coming in) reaches a browser build as an ordinary lift, so
## whatever was under the finger got pressed (Vig, Dec 22, 2026). Android marks that lift as canceled, and buttons and cards
## know to ignore it. So the page writes down how each touch ended, in order, and the lift is marked here before the game
## sees it. finger -1 is the click Godot makes out of the touch that is about to lift: look, but leave it on the list.
## Answers 1 or 0, because eval hands a JavaScript true back as the number 1.
const WATCH_TOUCHES := """(function () {
	var ends = [], canvas = document.getElementById("canvas");
	["touchend", "touchcancel"].forEach(function (kind) {
		window.addEventListener(kind, function (ev) {
			if (ev.target !== canvas) return;
			for (var i = 0; i < ev.changedTouches.length; i++) ends.push([ev.changedTouches[i].identifier, kind === "touchcancel" ? 1 : 0]);
		}, { capture: true, passive: true });
	});
	window.__chaosTouchTaken = function (finger) {
		if (finger < 0) return ends.length ? ends[0][1] : 0;
		while (ends.length) {
			var e = ends.shift();
			if (e[0] === finger) return e[1];
		}
		return 0;
	};
})();"""
const NOT_A_LIFT := -99


static func _mark_taken(ev: InputEvent) -> void:
	var finger := lifted(ev)
	if finger != NOT_A_LIFT and JavaScriptBridge.eval("window.__chaosTouchTaken(%d)" % finger, true) == 1:
		ev.canceled = true


## Whose finger this event lifts: its number, -1 for the click Godot makes out of a touch, or NOT_A_LIFT.
static func lifted(ev: InputEvent) -> int:
	if ev is InputEventScreenTouch and not ev.pressed:
		return ev.index
	if ev is InputEventMouseButton and not ev.pressed and ev.device == InputEvent.DEVICE_ID_EMULATION:
		return -1
	return NOT_A_LIFT
