class_name Earned
extends RefCounted
## What somebody has earned while another player keeps the books of their trade. They never say "add ten", which is
## lost or counted twice when the keeper goes at that moment, but always all of it since they began. The keeper writes
## down how much of each count is in the books and sends that along with them. So whoever keeps them next knows what is
## still to come, and hearing it again adds nothing.

const MOST := 64                     # counts that are remembered; the oldest go first

var mark := 0                        # what my count is called: a new one each time I begin to help
var mine := {}                       # field: all I have earned under it
var taken := {}                      # mark: {field: how much of it is in the books}


func _init() -> void:
	start()


## A new count, as what was earned so far is in the books.
func start() -> void:
	if not mine.is_empty():
		_note(mark, mine)
	mark = Dice.city.randi() | 1
	mine = {}


func earn(add: Dictionary) -> void:
	for f: String in add:
		mine[f] = mine.get(f, 0) + add[f]


## What of mine is not in the books yet.
func owed() -> Dictionary:
	return _more(mine, taken.get(mark, {}))


## The keeper hears a whole count. Gives what of it is new.
func take(who: int, all: Dictionary) -> Dictionary:
	var out := _more(all, taken.get(who, {}))
	_note(who, all)
	return out


## The books have come from whoever keeps them.
func hear(t: Dictionary) -> void:
	taken = t.duplicate(true)


func _note(who: int, all: Dictionary) -> void:
	taken.erase(who)
	taken[who] = all.duplicate()
	while taken.size() > MOST:
		taken.erase(taken.keys()[0])


static func _more(all: Dictionary, had: Dictionary) -> Dictionary:
	var out := {}
	for f: String in all:
		var d: Variant = all[f] - had.get(f, 0)
		if absf(d) > 0.0005:
			out[f] = d
	return out


## Whether what came from another computer is one.
static func sound(d: Variant) -> bool:
	return d is Dictionary and d.size() <= MOST and d.keys().all(func(k: Variant) -> bool: return k is int and count(d[k]))


static func count(d: Variant) -> bool:
	return d is Dictionary and d.keys().all(func(f: Variant) -> bool: return f in Wire.SUMS and Fit.num(d[f], -1e6, 1e6))
