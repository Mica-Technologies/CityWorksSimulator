class_name Till
extends RefCounted
## The host's side of the company's careers. Only the host's computer writes them. Whoever keeps a trade's books sends
## their career when they save it, and the numbers in between as soon as they change: so what the others have earned is
## safe with the host whenever the keeper goes.

const WAIT := 5.0                    # seconds from a change in the numbers to the file, so that several go in at once

var _by := {}                        # file -> the career as it was last written or changed
var _due := {}                       # file -> when it is to be written


static func file_of(trade: String) -> String:
	return "career.json" if trade == "signal" else trade + "_career.json"


## Which trade a file belongs to: the signal technician has the timing studies as well.
static func trade_of(file: String) -> String:
	return "signal" if file in ["career.json", "studies.json"] else file.trim_suffix("_career.json")


## A whole career, saved by whoever keeps it. `text` has been looked through: see Fit.career.
func saved(file: String, text: String) -> void:
	_due.erase(file)
	if file == "studies.json":
		return
	_by[file] = JSON.parse_string(text)


## What the keeper's numbers are now: {money, done_count, stars_sum, standing}. The rest of the career stays as it is.
func numbers(trade: String, b: Dictionary, now: float) -> void:
	var file := file_of(trade)
	if not _by.has(file):
		var d: Variant = JSON.parse_string(Party.kept(file)) if Party.has_kept(file) else null
		_by[file] = d if d is Dictionary else {"stock": {}, "map": GameState.map_id}
	var c: Dictionary = _by[file]
	var shop: Dictionary = c.get_or_add("shop", {})
	if is_equal_approx(float(c.get("money", 0.0)), float(b.money)) and int(c.get("done", 0)) == int(b.done_count) and int(c.get("stars", 0)) == int(b.stars_sum) and absf(float(shop.get("standing", 60.0)) - float(b.standing)) < 0.05:
		return
	c.money = b.money
	c.done = b.done_count
	c.stars = b.stars_sum
	shop.standing = b.standing
	if not _due.has(file):
		_due[file] = now + WAIT


## Writes what is due, or all of it at once.
func write(now := INF) -> void:
	for file: String in _due.keys():
		if _due[file] <= now:
			_due.erase(file)
			Party.keep(file, JSON.stringify(_by[file]))
