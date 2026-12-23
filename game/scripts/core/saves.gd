class_name Saves
## Where a career is kept. In somebody else's company it is kept with them: what is read here came from
## their computer, and what is written goes back to it.

static var away: Variant = null           # {file name: text} while in another's company, else null
static var sent := Callable()             # tells them: (file name, text)


static func has(path: String) -> bool:
	return away.has(path.get_file()) if away is Dictionary else FileAccess.file_exists(path)


static func read(path: String) -> String:
	return str(away.get(path.get_file(), "")) if away is Dictionary else FileAccess.get_file_as_string(path)


static func write(path: String, text: String) -> void:
	if away is Dictionary:
		away[path.get_file()] = text
		if sent.is_valid():
			sent.call(path.get_file(), text)
		return
	# Written beside the old one and then put in its place, so that a crash or a full disk never leaves half a career.
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return
	var whole := f.store_string(text)
	f.close()
	if whole:
		DirAccess.rename_absolute(path + ".new", path)
