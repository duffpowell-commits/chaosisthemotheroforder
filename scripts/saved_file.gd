extends RefCounted
## Writing and dropping saves so that nothing is lost when a write fails, and a browser doesn't trip over a file that vanishes
## (Vig's find in Wildmade, Dec 23, 2026). A browser copies user:// to its own storage a moment after a write: it lists the files,
## then reads them. A file removed in between makes that copy fail ("Failed to save IDB file system"), and the old file stays in
## storage until the next copy: close the tab before that and the fight you left comes back. So in a browser a dropped save is
## emptied, and an empty file counts as no file. Phones remove it. The same answer as The Devil You Owe's safe_file.gd.
## Checked in a real browser by tools/web_save_check.js.

static var empties := OS.has_feature("web")
static var breaks: Array = []   # tests only: what goes wrong with the next write: "open" refused, "short" cut off, "move" not put in place, "read" the next text() can't be read


static func has(path: String) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_size(path) > 0


## What a save says, or null if it's there and can't be read right now. That isn't the same as a save nobody can use.
static func text(path: String) -> Variant:
	if breaks == ["read"]:
		breaks = []
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var bytes := f.get_buffer(f.get_length())
	return bytes.get_string_from_utf8() if bytes.size() == f.get_length() else null


## Writes a new file, reads it back, and only then puts it in the old one's place, in one step. False if any of that fails: the
## last good save was never touched. It's all done before the browser can look, so the new file's own name is never missed.
static func put(path: String, bytes: PackedByteArray) -> bool:
	var fault: String = breaks.pop_front() if not breaks.is_empty() else ""
	var fresh := path + ".new"
	if _write(fresh, bytes, fault) and fault != "move" \
			and DirAccess.rename_absolute(ProjectSettings.globalize_path(fresh), ProjectSettings.globalize_path(path)) == OK:
		return true
	if FileAccess.file_exists(fresh):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fresh))
	return false


## False if it couldn't: the file is then as it was. A browser never falls back to removing it.
static func drop(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	if empties:
		return put(path, PackedByteArray())
	if not breaks.is_empty() and breaks.pop_front() != "":
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


static func _write(path: String, bytes: PackedByteArray, fault: String) -> bool:
	var f: FileAccess = null if fault == "open" else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes.slice(0, bytes.size() / 2) if fault == "short" else bytes)
	f.close()
	var back := FileAccess.open(path, FileAccess.READ)   # get_error stays OK when the phone is full; the file is just short
	return back != null and back.get_length() == bytes.size() and back.get_buffer(bytes.size()) == bytes
