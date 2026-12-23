class_name Saves
## Where a career is kept. In somebody else's company it is kept with them: what is read here came from
## their computer, and what is written goes back to it.

static var away: Variant = null           # {file name: text} while in another's company, else null
static var sent := Callable()             # tells them: (file name, text)
static var ours := Callable()             # while others are in our company: (file name, text), false when it is not ours to write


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
	if ours.is_valid() and not ours.call(path.get_file(), text):
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)
