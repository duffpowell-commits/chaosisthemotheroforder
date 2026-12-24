extends RefCounted
## Writing and dropping saves so that nothing is lost when a write fails, and a browser doesn't trip over a file that vanishes
## (Vig's find in Wildmade, Dec 23, 2026). A browser copies user:// to its own storage a moment after a write: it lists the files,
## then reads them. A file removed in between makes that copy fail ("Failed to save IDB file system"), and the old file stays in
## storage until the next copy: close the tab before that and the fight you left comes back. So in a browser no save is ever
## removed or renamed: a dropped one is emptied, and an empty file counts as no file. Phones remove it.
## Checked in a real browser by tools/web_save_check.js.

static var empties := OS.has_feature("web")
static var breaks: Array = []   # tests only: what goes wrong with the next writes, in order: "open" refused, "short" cut off, "" fine


static func has(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() > 0


## Writes a save and reads it back. False if that didn't work, and then the last good one is still there.
static func put(path: String, bytes: PackedByteArray) -> bool:
	if empties:   # written in place, because a renamed file is a vanished one; nothing can stop the game halfway in a browser
		var before := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
		if _write(path, bytes):
			return true
		if not _write(path, before):
			push_warning("%s couldn't be written or put back" % path)
		return false
	var fresh := path + ".new"   # a phone can be killed halfway: the new file takes the old one's place in one step
	if _write(fresh, bytes) and DirAccess.rename_absolute(ProjectSettings.globalize_path(fresh), ProjectSettings.globalize_path(path)) == OK:
		return true
	if FileAccess.file_exists(fresh):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fresh))
	return false


## False if it couldn't: the file is then as it was. A browser never falls back to removing it.
static func drop(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	if not empties:
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
	return _write(path, PackedByteArray())


static func _write(path: String, bytes: PackedByteArray) -> bool:
	var fault: String = breaks.pop_front() if not breaks.is_empty() else ""
	var f: FileAccess = null if fault == "open" else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes.slice(0, bytes.size() / 2) if fault == "short" else bytes)
	var err := f.get_error()
	f.close()
	var back := FileAccess.open(path, FileAccess.READ)
	return err == OK and back != null and back.get_length() == bytes.size() and back.get_buffer(bytes.size()) == bytes
