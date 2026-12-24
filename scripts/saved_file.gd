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


static func drop(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	if empties:
		var f := FileAccess.open(path, FileAccess.WRITE)   # opening to write empties it, and closing asks for a copy
		if f != null:
			f.close()
			return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Renames a file, over any older one. In a browser: a copy, then a drop.
static func set_aside(path: String, to: String) -> void:
	if not FileAccess.file_exists(path):
		return
	if empties:
		var f := FileAccess.open(to, FileAccess.WRITE)
		if f != null:
			f.store_buffer(FileAccess.get_file_as_bytes(path))
			f.close()
		drop(path)
		return
	if FileAccess.file_exists(to):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(to))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(to))
