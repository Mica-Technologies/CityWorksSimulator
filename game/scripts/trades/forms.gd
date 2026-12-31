class_name Forms
## The forms that one kind of call can take, so that the same call is not solved by the same moves every time. A trade
## lists them by kind: {kind: {form: [title, what the caller says, more minutes, more pay]}}. The kind as its own table has
## it is a form too, and has no name: "". A call from before there were any, or with one that nobody knows, is that one.

static var only := "*"               # for the tests: this form and no other, where the kind has it


## For the tests: "pothole:old" is that form of the kind, and "pothole" the plain one. Gives the kind.
static func ask(k: String) -> String:
	only = k.get_slice(":", 1) if ":" in k else ""
	return k.get_slice(":", 0)


## A call in its plain form, for a lesson or a test that shows how that is done.
static func plain(c: Crew, kind: String) -> Dictionary:
	var was := only
	only = ""
	var j := c.make(kind)
	only = was
	return j


## Picks one and writes it into the call. Not the one there was last time, which `had` remembers by kind.
static func deal(j: Dictionary, all: Dictionary, rng: RandomNumberGenerator, had: Dictionary, can := Callable()) -> void:
	if not all.has(j.kind):
		return
	var list: Array = [""] + all[j.kind].keys()
	if can.is_valid():
		list = list.filter(can)
	if only in list:
		list = [only]
	elif list.size() > 1:
		list.erase(had.get(j.kind))
	if list.is_empty():
		return
	var f: String = list[rng.randi() % list.size()]
	had[j.kind] = f
	put(j, all, f, rng)


static func put(j: Dictionary, all: Dictionary, f: String, rng: RandomNumberGenerator) -> void:
	if f == "":
		return
	var q: Array = all[j.kind][f]
	j.form = f
	j.title = q[0]
	j.text = q[1][rng.randi() % q[1].size()]
	j.limit = int(j.limit) + int(q[2])
	j.pay = float(j.pay) + float(q[3])


## The form of a call, or "".
static func of(j: Dictionary, all: Dictionary) -> String:
	var f: Variant = j.get("form", "")
	return f if f is String and all.get(j.get("kind", ""), {}).has(f) else ""


## Whether a call that came from somewhere else has a form there is.
static func fits(j: Dictionary, all: Dictionary) -> bool:
	return not j.has("form") or of(j, all) != ""
