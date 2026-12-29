class_name EngineLine
extends HoseLine
## Hose off the engine: the line laid across behind the cab with its nozzle, the wide supply line to a hydrant,
## or the line to a building's sprinkler connection. It lies where it was dragged.

const FEET := {"attack": 200.0, "supply": 800.0, "fdc": 200.0}
const COLOR := {"attack": Color(0.83, 0.68, 0.10), "supply": Color(0.80, 0.42, 0.06), "fdc": Color(0.75, 0.74, 0.70)}

var what := "attack"
var truck: EngineTruck
var fog := false
var joined := Vector3.INF            # what its far end is screwed to
var way := Vector3.ZERO              # and which way that faces, for a line that hangs from it
var _past: Array[RID] = []           # what a line of hose does not catch on


static func make(kind: String, t: EngineTruck, parent: Node) -> EngineLine:
	var l := EngineLine.new()
	l.what = kind
	l.truck = t
	l.length = float(FEET[kind]) * 0.3048
	l.own_water = true
	parent.add_child(l)
	l._mat.albedo_color = COLOR[kind]
	return l


func _anchor() -> Vector3:
	var side := 1.55 if what == "fdc" else -1.55
	var a := truck.global_transform * Vector3(side, 0.6, EngineTruck.PANEL + {"attack": 0.2, "supply": 0.75, "fdc": 0.4}[what])
	a.y = _floor_y(a)
	return a


func _outs() -> Array[RID]:
	if _past.is_empty():
		_past.append(truck.get_rid())
		for p in get_tree().get_nodes_in_group("player"):
			_past.append(p.get_rid())
	return _past


func _floor_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 4.0, 3, _outs())
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position.y if not hit.is_empty() else p.y) + RADIUS


func _clear_between(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.25, b + Vector3.UP * 0.25, 3, _outs())
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Takes the end of it off the engine.
func pull() -> void:
	out = true
	points.clear()
	points.append(_anchor())
	nozzle_held = true
	joined = Vector3.INF
	way = Vector3.ZERO
	_last_foot = Vector3.INF
	if what == "attack":
		_player().hands.hold_nozzle(self)


## Screws its end to something.
func join(at: Vector3, faces := Vector3.ZERO) -> void:
	nozzle_held = false
	joined = at
	way = faces
	_redraw(at)


## From an outlet it goes straight out, and bends down to the street.
func _redraw(end: Vector3) -> void:
	if way == Vector3.ZERO or end != joined:
		super(end)
		return
	var low := Vector3(end.x, minf(points[-1].y, end.y - 0.38), end.z) + way * 0.95
	drawn = PackedVector3Array(points)
	for k in 9:
		drawn.append(low.bezier_interpolate(low - way * 0.40, end + way * 0.42, end, k / 8.0))
	HoseLine.draw(_mesh.mesh as ImmediateMesh, drawn)


## How it lies, for a save. A nozzle in the hands is where the player stands.
func kept() -> Dictionary:
	return {"points": Array(points), "joined": joined if joined.is_finite() else null, "end": _foot(_player()) if nozzle_held else nozzle_at}


## The same again, with the nozzle on the ground.
func lay(d: Dictionary) -> void:
	out = true
	nozzle_held = false
	points.assign(d.points)
	joined = d.joined if d.joined is Vector3 else Vector3.INF
	_last_foot = Vector3.INF
	if joined.is_finite():
		_redraw(joined)
		return
	nozzle_at = d.end
	_pickup = NozzlePickup.new()
	_pickup.line = self
	get_parent().add_child(_pickup)
	_pickup.global_position = nozzle_at
	_redraw(nozzle_at)


func charged() -> bool:
	return out and truck.pump.could() > 20.0


## Straight reaches far and strikes hard; fog covers more and drinks the heat out of the smoke.
func nozzle() -> Dictionary:
	var lps := truck.pump.could() * 0.0631
	return {"agent": "hose", "name": "Nozzle", "seconds": INF, "range": 9.0 if fog else 18.0, "radius": 2.2 if fog else 1.4, "lps": lps,
		"bright": 0.0, "strength": lps / 6.0 * (0.8 if fog else 1.1), "cools": 0.40 if fog else 0.14}


func status_text() -> String:
	var g := truck.pump.could()
	var state := "Dry. Charge it at the pump panel"
	if g > 20.0:
		state = "%d gpm, %s. Hold %s" % [roundi(g / 5.0) * 5, "weak" if truck.pump.psi < EnginePump.RIGHT[0] else ("too much pressure to hold" if truck.pump.psi > EnginePump.RIGHT[1] + 20.0 else "good"), Keys.fill("{left_mouse}")]
	return "Nozzle, %s  %d of %d ft\n%s   %s %s   %s put down" % ["fog" if fog else "straight stream", roundi(laid_length() / 0.3048), roundi(length / 0.3048), state, Keys.title("mop"), "straight" if fog else "fog", Keys.title("next_key")]


## A supply line lies in the street as it was walked: a bend every few steps, and they come up on the way back.
func follow(p: Player) -> void:
	if what == "attack":
		super(p)
		return
	if not out or not nozzle_held:
		return
	var foot := p.global_position
	foot.y = p.global_position.y + RADIUS
	while points.size() > 1 and points[-2].distance_to(foot) < 5.0:
		points.pop_back()
	if points[-1].distance_to(foot) > 5.0:
		points.append(foot)
	if laid_length() > length:
		var back := points[-1]
		var run := foot - back
		p.global_position = back + run.limit_length(maxf(0.0, run.length() - (laid_length() - length)))
		_toast("That's all the hose there is")
	_redraw(foot)


func _foot(p: Node3D) -> Vector3:
	var f := p.global_position
	f.y += RADIUS
	return f
