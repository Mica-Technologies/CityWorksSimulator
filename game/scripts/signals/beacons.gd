class_name Beacons
extends Node3D
## The flashers over STOP signs (see Beacon). Only those within sight are drawn. All of them together cost a few sums a frame.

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
