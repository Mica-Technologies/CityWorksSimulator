class_name Ledger
extends RefCounted
## What is different in the city from how the map has it, as tables of plain values: a valve that is shut, a lamp
## that is out, a part that is broken. Each trade names its tables; this finds what has changed in them, says so,
## and puts in what others say. It knows nothing of the network: `changes` gives what to send, `host_takes` and
## `hear` are given what came.
##
## The host's order is the order. What somebody else says goes to the host, and comes back to everybody from there,
## to the one who said it too. Until a change of my own has come back I keep to it: it was made after what I hear.

var me := 1
const MOST := 20000                   # entries in one table, and in what is told at once

var tables := {}                     # name: {read, write, stays, gist, fits}
var known := {}                      # name: {key: [value, whose, what it was like]}
var _out := {}                       # name: {key: how many of mine have not come back}


## `read` gives the table as it is now, `write` is (key, value), and a null value takes the entry away: things are as
## the map has them. `stays` marks what is kept when the one who did it leaves. `gist` is (key, value) and leaves out
## what does not matter by itself, as a tenth of a volt. `fits` is (key, value or null) and says whether that may be
## in the table: `write` and `gist` are never given anything from another computer that does not fit.
func table(name_: String, read: Callable, write: Callable, stays := false, gist := Callable(), fits := Callable()) -> void:
	tables[name_] = {"read": read, "write": write, "stays": stays, "gist": gist, "fits": fits if fits.is_valid() else Callable(Fit.fact)}
	known[name_] = {}


## The plainest `write`: straight into the table itself.
static func into(d: Dictionary) -> Callable:
	return func(k: Variant, v: Variant) -> void:
		if v == null:
			d.erase(k)
		else:
			d[k] = v


## For numbers that creep: only a step of this size is worth telling.
static func steps(by: float) -> Callable:
	return func(_k: Variant, v: Variant) -> Variant: return snappedf(float(v), by)


## Forgets who did what, as when a company closes. The city stays as it is.
func forget() -> void:
	for k: String in known:
		known[k] = {}
	_out.clear()


func _like(t: Dictionary, k: Variant, v: Variant) -> int:
	return hash((t.gist as Callable).call(k, v) if (t.gist as Callable).is_valid() else v)


## The tables that say nothing of what belongs in them, for the tests. Anything plain is let into those, and `write`
## gets it.
func open_to_all() -> Array:
	return tables.keys().filter(func(k: String) -> bool: return tables[k].fits == Callable(Fit.fact))


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Dictionary or v is Array else v


## What has been done here since the last time: [[table, key, value], ...].
func changes(waits := false) -> Array:
	var out := []
	for name_: String in tables:
		var t: Dictionary = tables[name_]
		var was: Dictionary = known[name_]
		var now: Dictionary = t.read.call()
		for k: Variant in now:
			var like := _like(t, k, now[k])
			if not was.has(k) or was[k][2] != like:
				var v: Variant = _copy(now[k])
				was[k] = [v, me, like]
				out.append([name_, k, v])
		for k: Variant in was.keys():
			if not now.has(k):
				was.erase(k)
				out.append([name_, k, null])
	if waits:
		for c: Array in out:
			var l: Dictionary = _out.get_or_add(c[0], {})
			l[c[1]] = int(l.get(c[1], 0)) + 1
	return out


func _put(name_: String, k: Variant, v: Variant, whose: int, write := true) -> void:
	var t: Dictionary = tables[name_]
	if write:
		t.write.call(k, _copy(v))
	if v == null:
		known[name_].erase(k)
	else:
		known[name_][k] = [v, whose, _like(t, k, v)]


func _sound(c: Variant) -> bool:
	return c is Array and c.size() >= 3 and c[0] is String and tables.has(c[0]) and _fits(c[0], c[1], c[2])


func _fits(name_: String, k: Variant, v: Variant) -> bool:
	return Fit.fact(k, v) and (v == null or known[name_].has(k) or known[name_].size() < MOST) and (tables[name_].fits as Callable).call(k, v)


## The host is told of something. Gives what everybody has to hear, the host's own latest first:
## [[table, key, value, whose], ...].
func host_takes(from: int, list: Array) -> Array:
	var out := changes().map(func(c: Array) -> Array: return c + [me])
	for c: Variant in list.slice(0, MOST):
		if _sound(c):
			_put(c[0], c[1], c[2], from)
			out.append([c[0], c[1], c[2], from])
	return out


## Somebody else hears from the host.
func hear(list: Array) -> void:
	var now := {}
	for c: Variant in list.slice(0, MOST):
		if not _sound(c) or c.size() < 4 or not c[3] is int:
			continue
		var mine: Dictionary = _out.get(c[0], {})
		if int(c[3]) == me and mine.has(c[1]):
			mine[c[1]] -= 1
			if mine[c[1]] <= 0:
				mine.erase(c[1])
			continue
		if mine.has(c[1]):
			continue
		# Something done here that has not been told yet comes after this, and stays.
		if not now.has(c[0]):
			now[c[0]] = tables[c[0]].read.call().duplicate()
		var t: Dictionary = tables[c[0]]
		var here: Dictionary = now[c[0]]
		var was: Dictionary = known[c[0]]
		var touched: bool = here.has(c[1]) != was.has(c[1]) or here.has(c[1]) and _like(t, c[1], here[c[1]]) != was[c[1]][2]
		_put(c[0], c[1], c[2], int(c[3]), not touched)
		if not touched:
			if c[2] == null:
				here.erase(c[1])
			else:
				here[c[1]] = c[2]


## Everything there is to know, for somebody who has just come: {table: {key: [value, whose]}}.
func snapshot() -> Dictionary:
	var out := {}
	for name_: String in known:
		var l := {}
		for k: Variant in known[name_]:
			l[k] = known[name_][k].slice(0, 2)
		out[name_] = l
	return out


func load_(d: Dictionary) -> void:
	_out.clear()
	for name_: String in tables:
		var theirs: Dictionary = d[name_] if d.get(name_) is Dictionary else {}
		for k: Variant in (tables[name_].read.call() as Dictionary).keys():
			if not theirs.has(k):
				tables[name_].write.call(k, null)
		known[name_] = {}
		for k: Variant in theirs:
			var q: Variant = theirs[k]
			if q is Array and q.size() >= 2 and q[1] is int and _fits(name_, k, q[0]):
				_put(name_, k, q[0], q[1])


## Somebody has left. What they had broken or shut for their work is put right, unless it was done for good.
func gone(id: int) -> Array:
	var out := []
	for name_: String in tables:
		if tables[name_].stays:
			continue
		for k: Variant in known[name_].keys():
			if int(known[name_][k][1]) == id:
				_put(name_, k, null, me)
				out.append([name_, k, null, me])
	return out


## A trade has cleared up after a job by putting everything back. What others have done is done again.
func put_back(start: String) -> void:
	for name_: String in tables:
		if not name_.begins_with(start):
			continue
		for k: Variant in known[name_]:
			if int(known[name_][k][1]) != me:
				tables[name_].write.call(k, _copy(known[name_][k][0]))
