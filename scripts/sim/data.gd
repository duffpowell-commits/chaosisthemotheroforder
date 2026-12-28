extends RefCounted
## Content tables, read once from res://data/*.json (NOOT M1, Dec 15, 2026).
## Everything a later art or writing pass swaps lives in those files (formats: docs/DATA_FORMATS.md),
## not in code: districts, missions, the cast, foreign powers, constitution articles, endings.
## JSON numbers arrive as floats; whole ones are turned back into ints so the rules can use them.

const TABLES := ["city", "missions", "cast", "powers", "constitution", "endings", "events", "ledger"]

static var _cache := {}
static var _index := {}


static func table(name: String) -> Dictionary:
	if not _cache.has(name):
		var path := "res://data/%s.json" % name
		var d = {}
		if FileAccess.file_exists(path):
			var j := JSON.new()
			if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary:
				d = fix_ints(j.data)
			else:
				push_error("data: can't parse %s (line %d: %s)" % [path, j.get_error_line(), j.get_error_message()])
		_cache[name] = d
	return _cache[name]


## A list inside a table, e.g. rows("missions", "missions").
static func rows(name: String, key: String) -> Array:
	return table(name).get(key, [])


## One row by its "id" ({} if there is none).
static func row(name: String, key: String, id: String) -> Dictionary:
	var k := name + "/" + key
	if not _index.has(k):
		var ix := {}
		for r in rows(name, key):
			ix[str(r.get("id", ""))] = r
		_index[k] = ix
	return _index[k].get(id, {})


static func mission(id: String) -> Dictionary:
	var m := row("missions", "missions", id)
	return m if not m.is_empty() else row("jam", "missions", id)   # jobs that belong to the short game (data/jam.json), not to the campaign


static func district(id: String) -> Dictionary:
	return row("city", "districts", id)


static func districts() -> Array:
	return rows("city", "districts")


static func recruit(id: String) -> Dictionary:
	return row("cast", "cast", id)


static func cast() -> Array:
	return rows("cast", "cast")


static func fix_ints(v):
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = fix_ints(v[k])
		return out
	if v is Array:
		return v.map(func(x): return fix_ints(x))
	if v is float and v == floor(v) and absf(v) < 9.0e15:
		return int(v)
	return v


## Tests swap content in and out.
static func clear_cache() -> void:
	_cache.clear()
	_index.clear()
