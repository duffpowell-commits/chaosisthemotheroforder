extends Node
## Autoload. The default font has no ♥ ● ◎ ✕. On desktop Godot borrows them
## from system fonts; a browser has none, so they showed as boxes in the web
## build (J1 spike). Ship a small DejaVu subset as the fallback everywhere.

const SYMBOLS := preload("res://assets/fonts/symbols_dejavu.ttf")
const ANTON := preload("res://assets/fonts/Anton-Regular.ttf")
const TYPED := preload("res://assets/fonts/SpecialElite-Regular.ttf")


func _enter_tree() -> void:
	lend()


## The poster and typewriter lettering lack them too: "LIVE" and "ON AIR" on the report showed a box (Dec 22, 2026).
static func lend() -> void:
	for f: Font in [ThemeDB.fallback_font, ANTON, TYPED]:
		if f != null and not f.fallbacks.has(SYMBOLS):
			f.fallbacks = f.fallbacks + [SYMBOLS]
