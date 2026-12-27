class_name EmsRuns
extends FireRuns
## The city's other ambulances: one goes to a crash or a fire near the player when no player is a medic. It drives as
## the fire engines do, with the same emitter, so a signal whose detector is dead or that is dark holds it up too.

const STAY := 75.0                  # seconds it stands at a call before it goes on

var trade: MedicTrade
var waiting: Array = []             # places somebody has asked for one: [where, seconds until one is free]
var came := 0                       # calls it has reached
var _there := 0.0
var _look := 0.0


func _dress() -> void:
	kind = "ambulance"
	_due = INF
	for q: Array in Ambulance.lamps():
		_lights.append(Ambulance.lamp(_node, q))


func ask(at: Vector3, wait := 12.0) -> bool:
	if waiting.size() >= 3 or waiting.any(func(q: Array) -> bool: return q[0].distance_to(at) < 40.0) or engine != null and _door != Vector3.INF and _door.distance_to(at) < 45.0:
		return false
	waiting.append([at, wait])
	return true


## A crash that hurt somebody brings one by itself, unless the player is the medic, or a dispatcher has yet to send it.
func _crashes() -> void:
	if trade.mine():
		return
	for e: Dictionary in game.crashes.events:
		if e.has("medic") or not e.told or not e.settled or game.crashes.held.is_valid() and game.crashes.held.call(e):
			continue
		e.medic = true
		if MedicTrade.hurt(e) and not e.kept and not e.wrecks.is_empty() and is_instance_valid(e.wrecks[0]):
			ask(e.wrecks[0].global_position, 20.0)


func clear() -> void:
	super()
	_there = 0.0


func _process(delta: float) -> void:
	super(delta)
	if game == null or not game.started:
		return
	if game._moving:
		waiting.clear()
		if engine != null:
			clear()
		return
	trade.calls.wait(delta)
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		_crashes()
	if engine != null:
		if at_door():
			if _there == 0.0:
				came += 1
			_there += delta
			if _there > STAY:
				leave()
		return
	for q: Array in waiting.duplicate():
		q[1] -= delta
		if q[1] <= 0.0:
			waiting.erase(q)
			# Too far away to be seen: it goes all the same, and nobody here knows.
			if traffic.foci.gap(q[0], traffic.focus) < Traffic.DROP:
				to_address(q[0])
			return
