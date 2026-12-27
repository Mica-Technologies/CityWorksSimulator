class_name Rescue
extends Node
## The way out for a vehicle that cannot get out by itself, whatever hole or wall it is in: it is set down on the nearest
## lane with room. It costs nothing. A driver who gets nowhere is told about it.

const FAR := 600.0                   # no lane farther off than this will do
const PUSH := 4.0                    # seconds on the pedal without getting anywhere
const HANGS := 0.35                  # metres that one end or one wheel is lower than a street ever makes it
const AGAIN := 45.0                  # seconds before it is said again

var game: Game
var told := 0                        # how often it was said
var _pushed := 0.0
var _from := Vector3.INF
var _quiet := 0.0
var _busy := false


## What the vehicle is called: "truck", "bus", "patrol car".
func called() -> String:
	if game.player.bike:
		return "bike"
	if game.crew:
		return game.crew.vehicle
	return "pickup" if game.truck.kind == "crew" else "truck"


## What the button says.
func title() -> String:
	return "Put the %s back on the road" % called()


## Why it cannot be done just now, or nothing.
func why_not() -> String:
	if not game.started or game._moving or _busy or not game.player.perch.is_empty() and not game.truck.raised:
		return "Not just now."
	if game.player.bike:
		return "Stop first." if absf(game.player.bike.speed) > 0.5 else ""
	if absf(game.truck.speed) > 0.5:
		return "Stop first."
	var no := game.truck.stays()
	return no if no != "" or game.crew == null else game.crew.truck_tied()


## Sets it down on the road, with whoever sits in it. Says whether it did.
func go() -> bool:
	var no := why_not()
	if no != "":
		GameState.toast.emit(no, "warn")
		return false
	_busy = true
	var bike := game.player.bike
	var it: CollisionObject3D = bike if bike else game.truck
	var at := place(it)
	if at.is_empty():
		_busy = false
		GameState.toast.emit("There's no free road near here. Try again in a moment.", "warn")
		return false
	if bike:
		game.main.traffic.make_room(at[0], at[1], 2.0)
		bike.put(at[0], at[1])
	else:
		game.truck.put(at[0], at[1])
	game.main.traffic.moved(0)
	_pushed = 0.0
	_from = Vector3.INF
	GameState.toast.emit("Your %s is back on the road." % called(), "good")
	_busy = false
	return true


## The nearest free place in a lane: [where, which way it faces], or [] when there is none.
func place(it: CollisionObject3D) -> Array:
	var t: Traffic = game.main.traffic
	var here := it.global_position
	var truck := it as Truck
	var half := truck.needs_behind() if truck else 1.5
	var wide := 2.5 if truck else 0.8
	var out: Array[RID] = [it.get_rid()]
	# Whoever only drives by makes room, but a place where nobody is comes first.
	for c in t._boxes:
		out.append(c.get_rid())
	for own in it.find_children("*", "CollisionObject3D", true, false):
		out.append((own as CollisionObject3D).get_rid())
	if truck:
		out.append_array(truck.goes_along())
	var b := BoxShape3D.new()
	b.size = Vector3(wide, 1.4, half * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = out
	var spots := []
	for e: Array in t._near:
		var l := t.lane(e[0])
		if t.closed.has(l.id) or t.rules.has(l.id) or t.bus_lanes.has(l.id) and not it is CityBus:
			continue
		# Not across a junction, nor before a line where it would stand in the way at once.
		var s := maxf(half + 4.0, l.starts)
		while s < l.length - half - 6.0:
			var p: Array = Traffic.along(l.pts, l.cum, s)
			# Down from a bridge, or up on one, is another road.
			var d := Vector2(p[0].x - here.x, p[0].z - here.z).length() + absf(p[0].y - here.y) * 4.0
			if d < FAR and (l.rail.is_empty() or absf(float(l.rail.at) - s) > half + 8.0):
				spots.append([d + (0.0 if _alone(t, l, s, half) else 40.0), p[0], p[1], l.right < 0])
			s += 4.0
	spots.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for o: Array in spots.slice(0, 400):
		var way: Vector3 = (o[2] * Vector3(1, 0, 1)).normalized()
		var at: Vector3 = o[1]
		if truck == null and o[3]:
			at += way.cross(Vector3.UP) * 1.1        # a bicycle keeps to the side
		at.y = game.main.world.ground(at, at.y, at.y + 2.0)
		if absf(at.y - o[1].y) > 0.6 or Party.taken(at, way) or not _level(at, way, minf(half, 3.6)):
			continue
		q.transform = Transform3D(Basis.looking_at(o[2], Vector3.UP), at + Vector3(0, 1.35, 0))
		if it.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return [at, way]
	return []


## Whether nobody drives or waits just there, in this lane.
func _alone(_t: Traffic, l: Traffic.Lane, s: float, half: float) -> bool:
	return not l.cars.any(func(c: Traffic.Car) -> bool: return c.s - c.length < s + half + 3.0 and c.s + 6.0 + c.v * 2.5 > s - half)


## A street under all of it, and no hole or step.
func _level(at: Vector3, way: Vector3, half: float) -> bool:
	var side := way.cross(Vector3.UP)
	var w := func(z: float, x: float) -> float: return game.main.world.ground(at + way * z + side * x, at.y - 9.0, at.y + 2.0)
	var a: float = w.call(half, 0.9)
	var b: float = w.call(half, -0.9)
	var c: float = w.call(-half, 0.9)
	var d: float = w.call(-half, -0.9)
	return absf(a - b) < 0.3 and absf(c - d) < 0.3 and absf(a - c) < half * 0.4 and absf((a + b + c + d) / 4.0 - at.y) < 0.3


func _physics_process(delta: float) -> void:
	if _quiet > 0.0:
		_quiet -= delta
	var p := game.player
	var gas := 0.0
	if p and not p.frozen and (p.truck or p.bike) and not Input.is_action_pressed("jump"):
		gas = absf(Input.get_axis("back", "forward"))
	if gas < 0.3:
		_pushed = 0.0
		_from = Vector3.INF
		return
	var at: Vector3 = (p.truck if p.truck else p.bike).global_position
	if _from == Vector3.INF or Vector2(at.x - _from.x, at.z - _from.z).length() > 1.2:
		_from = at
		_pushed = 0.0
		return
	_pushed += delta
	if _quiet > 0.0 or _pushed < PUSH * 0.4 or p.truck and p.truck.held_still():
		return
	if _pushed > PUSH or p.truck and hangs(p.truck):
		_quiet = AGAIN
		told += 1
		GameState.toast.emit("Stuck? Open the pause menu%s and pick \"%s\"." % ["" if Pad.on else " (Esc)", title()], "info")


## Whether an end or a wheel of it has dropped off something.
func hangs(tr: Truck) -> bool:
	var f := -tr.global_basis.z * Vector3(1, 0, 1)
	f = f.normalized()
	var s := f.cross(Vector3.UP) * 0.9
	var o := tr.global_position
	var y := []
	for w: Vector3 in [f * 2.2 + s, f * 2.2 - s, f * -2.2 + s, f * -2.2 - s]:
		y.append(game.main.world.ground(o + w, o.y, o.y + 1.4))
	# A slope takes both ends of an axle along, and a street is no steeper than one in seven.
	return absf(y[0] - y[1] - y[2] + y[3]) > HANGS or absf(y[0] + y[1] - y[2] - y[3]) / 2.0 > 4.4 / 7.0
