class_name RadioCodes
extends RefCounted
## The 10-codes of this city and what each means. Meanings differ from place to place; these are the common ones, and the only
## ones here. Whoever talks says the code alone. Whoever reads gets the meaning with it, but for 10-4, which everybody knows.

const MEANS := {
	"10-4": "understood", "10-6": "busy", "10-7": "out of service", "10-8": "in service", "10-9": "say again", "10-13": "weather and roads",
	"10-20": "location", "10-22": "disregard", "10-23": "on scene", "10-33": "emergency", "10-41": "starting shift", "10-50": "crash", "10-76": "en route",
}

static var _code: RegEx


## What is spoken, as it is written out: each code with its meaning the first time it comes.
static func caption(parts: Array) -> String:
	return explained(" ".join(parts))


static func explained(text: String) -> String:
	if not "10-" in text:
		return text
	if _code == null:
		_code = RegEx.create_from_string("\\b10-\\d+\\b")
	var out := ""
	var from := 0
	var had := {}
	for m in _code.search_all(text):
		var c := m.get_string()
		out += text.substr(from, m.get_end() - from)
		from = m.get_end()
		if MEANS.has(c) and c != "10-4" and not had.has(c):
			had[c] = true
			out += " (%s)" % MEANS[c]
	return out + text.substr(from)
