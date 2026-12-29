class_name CrossingEnds
extends Node
## The posts of the crossings with rapid flashing beacons (Crossings), one by one, for the signal technician: what can be wrong with
## each, and what it does to the crossing. They talk by radio: a press at one is heard by all on the same channel. A post is only drawn near
## a player; what is wrong with it is kept here meanwhile.

## Something was done at one: a deed, as GameState.deed tells it of a signal.
signal done(e: End, what: String, info: Variant)

const FIRST := 10000                  # the number of the first of them among all places that a technician is sent to
const NEAR := 45.0                    # so near somebody can soon touch it
const CHANNELS := 5
## Of the state of a post, what only a crossing has: `link`, the channel of its radio where that isn't the crossing's.
const OURS := ["link"]

## One post. A technician can be sent to it, so it has what is asked of a signal as well: `id`, `at`, `d` and `notes`.
class End:
	var id := 0
	var at := Vector3.ZERO
	var d := {}
	var notes: Array[String] = []
	var walk: Crossings.Walk
	var k := 0                        # its place among the posts of the crossing
	var others: Array[End] = []
	var post: SolarPost               # while it is drawn
	var kept := {}                    # what is wrong with it, while it is not
	var solo := 0.0                   # s for which it still flashes by itself, or with the others on a wrong channel
	var last := -1.0                  # the time of day it was last pressed at
	var state: Dictionary:
		get: return post.state if post else kept

	func part(what: String) -> Dictionary:
		return state.get(what, {"in": true, "bad": {}})

	func good(what: String) -> bool:
		return part(what).in and part(what).bad.is_empty()

	func fine() -> bool:
		return not state.keys().any(func(q: String) -> bool: return q in SolarPost.OWN or q in OURS)

	func ends() -> Array[End]:
		var out: Array[End] = [self]
		out.append_array(others)
		return out

	## Whether there is power, and a controller that does something with it.
	func alive() -> bool:
		return good("battery") and part("unit").in and not part("unit").bad.has("dead")

	func home() -> int:
		return 2 + walk.id % (CHANNELS - 1)

	func channel() -> int:
		return state.get("link", home())

	func held_down() -> bool:
		return part("button").in and part("button").bad.has("stuck")

	## Whether it flashes for those who drive up to it.
	func shows() -> bool:
		return alive() and part("bar").in and (solo > 0.0 or walk.left > 0.0 and not state.has("link"))

	## Whether that can be the state of this one: it may come from another computer or out of a file.
	func fits(s: Variant) -> bool:
		return s is Dictionary and s.size() <= 12 and s.keys().all(func(q: Variant) -> bool:
			return Fit.whole(s[q], 1, CHANNELS) and s[q] != home() if q is String and q == "link" else SolarPost.may(q, s[q], 0, true))

var all: Crossings
var list: Array[End] = []


func setup(c: Crossings) -> void:
	all = c
	for w in c.list:
		# One with a hybrid beacon has other gear.
		if w.d.level != "rrfb":
			continue
		for q: Dictionary in w.d.posts:
			var e := End.new()
			e.id = FIRST + list.size()
			e.walk = w
			e.k = w.ends.size()
			e.at = Vector3(q.p[0], q.p[1], q.p[2])
			# It stands on the right of those who drive up to it: that is the way a truck comes too. One on an island is come to like the one across.
			var h := -Vector3(q.faces[0][0], 0, q.faces[0][1])
			var out := (e.at - w.at).dot(w.right)
			var island := absf(out) < minf(float(w.d.hl), float(w.d.hr))
			var side := "middle" if island else (("east" if w.right.x * out > 0.0 else "west") if absf(w.right.x) > absf(w.right.z) else ("south" if w.right.z * out > 0.0 else "north"))
			var by := e.at + h.cross(Vector3.UP) * -3.0
			if island:
				by = w.at - h * 4.0 + h.cross(Vector3.UP) * (float(w.d.hr if h.cross(Vector3.UP).dot(w.right) > 0.0 else w.d.hl) - 1.6)
			e.d = {"name": "the crossing on %s, %s" % [w.d.street, "the island" if island else "%s side" % side], "side": side, "poles": [{"p": q.p}],
				"approaches": [{"heading": [h.x, h.z], "stop": [by.x, e.at.y - 0.15, by.z], "lanes": [{"o": 0.0}]}]}
			w.ends.append(e)
			list.append(e)
		for e: End in w.ends:
			e.others.assign(w.ends.filter(func(o: End) -> bool: return o != e))


## The post of a crossing that is nearest to a place, or null.
static func nearest(w: Crossings.Walk, p: Vector3) -> End:
	var best: End = null
	for e: End in w.ends:
		if best == null or e.at.distance_squared_to(p) < best.at.distance_squared_to(p):
			best = e
	return best


# ---------------------------------------------------------------- what is drawn

## One of them has just been drawn, or is about to be put away.
func up(e: End, post: SolarPost) -> void:
	post.put(e.kept)
	e.post = post
	post.pages = _pages(e)
	post.done.connect(_done.bind(e))
	post.shown.connect(all.show_walk.bind(e.walk))


func away(e: End) -> void:
	e.kept = e.post.state.duplicate(true)
	e.post = null


func _done(what: String, info: Variant, e: End) -> void:
	if what == "new_unit":
		# It comes set to channel 1, which none of them is on.
		change(e, "link", 1)
		return
	done.emit(e, what, info)


func _pages(e: End) -> Array:
	return [
		["BUTTON", func() -> Array:
			return ["THE BUTTON IS " + ("DOWN" if e.held_down() else "UP"), "LAST PRESS: " + ("NONE" if e.last < 0.0 else SchoolDays.said(e.last / 60.0))], Callable(), ""],
		["RADIO LINK", func() -> Array:
			var n := e.others.filter(func(o: End) -> bool: return o.alive() and o.channel() == e.channel()).size()
			return ["CHANNEL %d" % e.channel(), "HEARS NOBODY" if n == 0 else "HEARS %d OTHER POST%s" % [n, "" if n == 1 else "S"]],
			func() -> void:
				var next := e.channel() % CHANNELS + 1
				change(e, "link", null if next == e.home() else next),
			"Change the channel"],
	]


# ---------------------------------------------------------------- what is wrong with them

## By its number among all places, or null.
func find(id: Variant) -> End:
	return list[int(id) - FIRST] if id is int and id >= FIRST and id < FIRST + list.size() else null


## Makes one as `state` says, and shows it. An empty one is as it was put up.
func put(e: End, state: Dictionary) -> void:
	if state.get("link", 0) == e.home():
		state.erase("link")
	if e.post:
		e.post.put(state)
	else:
		e.kept = SolarPost.tidy(state.duplicate(true))


## Changes one thing of it, or puts it right with null.
func change(e: End, what: String, v: Variant) -> void:
	var s := e.state.duplicate(true)
	if v == null:
		s.erase(what)
	else:
		s[what] = v
	put(e, s)


## All that are not as they were put up, by number.
func changed() -> Dictionary:
	var out := {}
	for e in list:
		if not e.state.is_empty():
			out[e.id] = e.state
	return out


## The same as a table for the Ledger: everybody in the city sees the same.
func table() -> Array:
	return ["signal.crossings", changed, func(k: int, v: Variant) -> void: put(find(k), (v as Dictionary).duplicate(true) if v else {}), false, Callable(),
		func(k: Variant, v: Variant) -> bool: return find(k) != null and (v == null or find(k).fits(v))]


## What can be touched at one, there at once: for somebody who stands at it.
func at_hand(e: End) -> SolarBox:
	all.draw(e.walk)
	near(e, true)
	return e.post.box


func near(e: End, yes: bool) -> void:
	e.post.near(yes)
	if e.post.box and e.post.has_meta("button"):
		e.post.box.uses.button = e.post.get_meta("button")
