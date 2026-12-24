extends RefCounted
## Dropping a saved file so a browser doesn't trip over it (Vig's find in Wildmade, Dec 23, 2026). A browser copies user:// to its
## own storage a moment after a write: it lists the files, then reads them. A file removed in between makes that copy fail
## ("Failed to save IDB file system"), and the old file stays in storage until the next copy: close the tab before that and the
## fight you left comes back. So in a browser a dropped file is emptied, and an empty file counts as no file. Phones remove it.
## Checked in a real browser by tools/web_save_check.js.

static var empties := OS.has_feature("web")


static func has(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() > 0


## False if it couldn't: the file is then as it was. A browser never falls back to removing it, since that is what trips the copy.
static func drop(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	if not empties:
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
	var f := _open(path)   # opening to write empties it, and closing asks for a copy
	if f == null:
		return false
	f.close()
	return not has(path)


## Renames a file, over any older one. In a browser: a copy that is read back, and only then a drop. The browser stores both in one
## go, so a tab closed too soon keeps the file where it was. False if it couldn't: the file and the older one are as they were.
static func set_aside(path: String, to: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	if not empties:
		return DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(to)) == OK
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty() and has(path):
		return false
	var older := FileAccess.get_file_as_bytes(to) if FileAccess.file_exists(to) else PackedByteArray()
	if not _put(to, bytes):
		breaks = ""
		_put(to, older)
		return false
	return drop(path)


static var breaks := ""   # tests only: "open" refuses the next write, "short" cuts it off


static func _open(path: String) -> FileAccess:
	return null if breaks == "open" else FileAccess.open(path, FileAccess.WRITE)


static func _put(path: String, bytes: PackedByteArray) -> bool:
	var f := _open(path)
	if f == null:
		return false
	f.store_buffer(bytes.slice(0, bytes.size() / 2) if breaks == "short" else bytes)
	var err := f.get_error()
	f.close()
	return err == OK and FileAccess.get_file_as_bytes(path) == bytes
