class_name Beacons
extends Node3D
## The flashers over STOP signs (see Beacon). Only those within sight are drawn. All of them together cost a few sums a frame.

## Something was done at one: a deed, as GameState.deed tells it of a signal.
signal done(b: Beacon, what: String, info: Variant)

const DRAW := Signals.DRAW
## As far as a bulb is seen to warm up and to fade. Beyond that it is lit or dark from one picture to the next.
const NEAR := 90.0

var list: Array[Beacon] = []
var views := {}                         # by number: BeaconView
var signals: Signals                    # for the time of day, and where the player is
var world: World
var held := -1.0                        # for pictures: where in their flash all of them stand still
var _look := 0.0


func setup(w: World, s: Signals) -> void:
	world = w
	signals = s
	for d: Dictionary in w.net.get("beacons", []):
		var b := Beacon.new(d)
		if w.grid:
			b.tx = w.grid.feeds(box_of(b))
		list.append(b)
	set_process(not list.is_empty())


## The foot of the pole that has its box.
static func box_of(b: Beacon) -> Vector3:
	var p: Array = b.d.poles[int(b.d.cabinet.pole)].p
	return Vector3(p[0], p[1], p[2])


## What is drawn of it, all there now and not in a moment: for somebody who stands at it. Null when it is out of sight.
func at_hand(b: Beacon) -> BeaconView:
	if not views.has(b.id):
		refresh()
	var v: BeaconView = views.get(b.id)
	if v and not v.ready_:
		v.complete()
	return v


## By its number among all places, or null.
func find(id: Variant) -> Beacon:
	return list[int(id) - Beacon.FIRST] if id is int and id >= Beacon.FIRST and id < Beacon.FIRST + list.size() else null


## Makes one as `state` says, and shows it. An empty one is as it was hung.
func put(b: Beacon, state: Dictionary) -> void:
	b.state = Beacon.tidy(state.duplicate(true))
	if views.has(b.id):
		views[b.id].follow()


## Changes one thing of it, or puts it right with null.
func change(b: Beacon, what: String, v: Variant) -> void:
	var s := b.state.duplicate(true)
	if v == null:
		s.erase(what)
	else:
		s[what] = v
	put(b, s)


## All that are not as they were hung, by number.
func changed() -> Dictionary:
	var out := {}
	for b in list:
		if not b.state.is_empty():
			out[b.id] = b.state
	return out


## The same as a table for the Ledger: everybody in the city sees the same light stuck and the same box open.
func table() -> Array:
	return ["signal.flashers", changed, func(k: int, v: Variant) -> void: put(find(k), v if v else {}), false, Callable(),
		func(k: Variant, v: Variant) -> bool: return find(k) != null and (v == null or find(k).fits(v))]


func nearest(p: Vector3) -> Beacon:
	var best: Beacon = null
	for b in list:
		if best == null or b.at.distance_squared_to(p) < best.at.distance_squared_to(p):
			best = b
	return best


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		refresh()
	# Between two of its tenths of a second the clock of the signals stands still.
	var now := signals.clock + signals.since()
	for v: BeaconView in views.values():
		v.show_at(v.b.beat(now) if held < 0.0 else held, delta, GameState.quality > 0 and signals.focus.distance_squared_to(v.b.at) < NEAR * NEAR)


## Puts up what has come within sight, takes down what is out of it, and looks who has power.
func refresh() -> void:
	for b in list:
		var far := Vector2(b.at.x - signals.focus.x, b.at.z - signals.focus.z).length()
		if far > DRAW:
			if views.has(b.id) and far > DRAW + 120.0:
				views[b.id].queue_free()
				views.erase(b.id)
			continue
		b.powered = not dark(b)
		if not views.has(b.id):
			var v := BeaconView.new(b)
			add_child(v)
			views[b.id] = v


func dark(b: Beacon) -> bool:
	return GameState.outages.any(func(o: Vector4) -> bool: return Vector2(b.at.x - o.x, b.at.z - o.y).length() < o.z) or (world.grid != null and world.grid.is_out(b.tx))
