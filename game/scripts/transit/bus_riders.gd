class_name BusRiders
extends Node3D
## Everybody who rides one trip: who waits at which stop, who has rung, who is in a doorway, who was left behind.

signal boarded(r: Passenger)
signal alighted(r: Passenger)
signal spoke(text: String)                   # somebody says something to the driver
signal asked(r: Passenger)
signal caught(r: Passenger)                  # somebody who ran for the bus is on it, because it waited
signal unhelped(need: String)                # the ramp or the step was asked for and not given

const NEAR := 230.0                          # they are put at a stop when the bus is this close
const RING := 190.0                          # and ring this far before theirs
const MOST := 22
const OFF := 70.0                            # those who got off are taken away once the bus is this far

const QUESTIONS := [
	{"text": "Does this bus go downtown?", "kind": "downtown"},
	{"text": "Does this one stop at %s?", "kind": "stop"},
	{"text": "My card didn't beep. Can I still ride?", "answers": ["Tap it again, please.", "No. Get off, please.", "I don't know."], "right": 0, "thanks": "There it goes. Thank you."},
]

var bus: CityBus
var net: TransitNet
var sheet: RunSheet
var people: Array[Passenger] = []
var plan: Array = []                         # by stop: [{seed, dest, need, ask}]
var asking: Passenger
var raining := false
var served := -1                             # the stop where the doors are open now
var _rng := RandomNumberGenerator.new()
var _shown := {}
var _gap := 0.0
var _open_for := 0.0
var _roof: OmniLight3D                       # under the shelter of the stop ahead, at night
var _runner := -1                            # the stop where somebody comes running, or -1


## Decides who rides. `busy` scales how many; `sure` puts a wheelchair at one stop and an old lady at another.
func plan_trip(seed_: int, busy := 1.0, sure := false) -> void:
	_rng.seed = seed_
	plan = []
	var n := sheet.list.size()
	for i in n:
		var list := []
		if i < n - 1:
			var stop: Dictionary = net.stops[sheet.list[i].stop]
			var most := (3.6 if stop.shelter else 2.2) * busy
			for k in clampi(roundi(_rng.randf() * most + (0.8 if i == 0 else 0.0)), 0, 5):
				var need := "kneel" if _rng.randf() < 0.10 else ("ramp" if _rng.randf() < 0.03 else "")
				list.append({"seed": _rng.randi() % 100000, "dest": _dest(i, n), "need": need, "ask": {}})
		plan.append(list)
	if sure and n >= 4:
		plan[1].push_front({"seed": 4711, "dest": 3, "need": "ramp", "ask": {}})
		plan[2].push_front({"seed": 512, "dest": n - 1, "need": "kneel", "ask": {}})
	_runner = _rng.randi_range(1, n - 2) if n >= 4 and not sure and _rng.randf() < 0.4 else -1
	# Only one wheelchair fits, and one question is enough for a trip.
	var chairs := 1 if sure else 0
	for list: Array in plan:
		for p: Dictionary in list:
			if p.need == "ramp" and int(p.seed) != 4711:
				chairs += 1
				if chairs > 1:
					p.need = ""
	for i in range(1, n - 1):
		var able: Array = plan[i].filter(func(p: Dictionary) -> bool: return p.need == "")
		if not able.is_empty() and (sure or _rng.randf() < 0.45):
			able[0].ask = _question(i)
			break


func _dest(i: int, n: int) -> int:
	return mini(n - 1, i + 1 + int(_rng.randf() * _rng.randf() * float(n - i)) + (1 if _rng.randf() < 0.6 else 0))


func _question(i: int) -> Dictionary:
	var q: Dictionary = QUESTIONS[_rng.randi() % QUESTIONS.size()].duplicate()
	match q.get("kind", ""):
		"downtown":
			var yes := false
			for k in range(i + 1, sheet.list.size()):
				yes = yes or net.stops[sheet.list[k].stop].get("district", "") == "downtown"
			q.merge({"answers": ["Yes, it does.", "No, not this way.", "I don't know."], "right": 0 if yes else 1, "thanks": "Great, thank you." if yes else "Oh. Thanks for telling me. I'll ride along anyway."})
		"stop":
			q.text = q.text % net.stops[sheet.list[_rng.randi_range(i + 1, sheet.list.size() - 1)].stop].name
			q.merge({"answers": ["Yes. I'll call it out.", "No, not this way.", "I don't know."], "right": 0, "thanks": "Perfect, thanks."})
	return q


# ---------------------------------------------------------------- who is where

func waiting(i: int) -> Array[Passenger]:
	return people.filter(func(r: Passenger) -> bool: return r.from == i and r.state in [Passenger.WAITING, Passenger.BOARDING])


func aboard() -> Array[Passenger]:
	return people.filter(func(r: Passenger) -> bool: return r.state in [Passenger.PAYING, Passenger.ASKING, Passenger.FINDING, Passenger.RIDING])


func standing() -> int:
	return people.filter(func(r: Passenger) -> bool: return r.state == Passenger.FINDING or (r.state == Passenger.RIDING and r.seat.get("standing", false))).size()


## Those who want to get off at a stop and are still on.
func due_off(i: int) -> Array[Passenger]:
	return people.filter(func(r: Passenger) -> bool: return r.dest == i and r.state in [Passenger.RIDING, Passenger.FINDING, Passenger.PAYING, Passenger.ASKING])


## Nobody is on the way in or out, and all who can board have.
func settled(i: int) -> bool:
	return due_off(i).is_empty() and waiting(i).is_empty() and not people.any(func(r: Passenger) -> bool: return r.state in [Passenger.BOARDING, Passenger.PAYING, Passenger.ASKING] or (r.state == Passenger.LEAVING and r.get_parent() == bus.rig))


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if bus == null or sheet == null or not is_instance_valid(bus):
		return
	_appear()
	_light_up()
	_ring()
	_serve(delta)
	bus.sys.in_front = false
	bus.sys.in_rear = false
	var weight := 0.0
	var d1 := bus.rig.front_door()
	var d2 := bus.rig.rear_door()
	for r: Passenger in people.duplicate():
		_move(r, delta)
		if r.state == Passenger.GONE:
			continue
		# Umbrellas are up in the rain, but not under a roof, and they are shut on the way in.
		r.human.umbrella = raining and not r.dry and not r.on_wheels() and r.who % 10 < 7 and (r.get_parent() != bus.rig or r.position.x > BusRig.W + 0.6)
		r.act(delta)
		if r.get_parent() != bus.rig:
			continue
		weight += 78.0
		var p := r.position
		# A wheelchair takes the whole length of the ramp.
		if absf(p.z - d1.z) < 0.75 and p.x > BusRig.W - 0.62 and p.x < BusRig.W + (1.7 if r.on_wheels() else 0.62):
			bus.sys.in_front = true
		if absf(p.z - d2.z) < 0.75 and absf(p.x - BusRig.W) < 0.62:
			bus.sys.in_rear = true
	bus.load_kg = weight


func _far(stop: Dictionary) -> float:
	return Vector2(stop.p.x - bus.global_position.x, stop.p.z - bus.global_position.z).length()


## The shelter ahead is lit at night, so the driver sees who waits in it. One lamp does for all of them.
func _light_up() -> void:
	var on := false
	if GameState.night > 0.1 and not sheet.finished():
		var stop: Dictionary = net.stops[sheet.current().stop]
		if stop.has("shade") and not sheet.current().skip and _far(stop) < NEAR:
			on = true
			if _roof == null:
				_roof = OmniLight3D.new()
				_roof.omni_range = 5.5
				_roof.light_color = Color(0.92, 0.96, 1.0)
				_roof.light_energy = 1.6
				_roof.light_specular = 0.1
				add_child(_roof)
			_roof.position = stop.shade + Vector3.UP * 2.3
	if _roof:
		_roof.visible = on


func _appear() -> void:
	for i in range(sheet.next, mini(sheet.next + 2, plan.size())):
		var stop: Dictionary = net.stops[sheet.list[i].stop]
		if _shown.has(i) or sheet.list[i].skip or _far(stop) > NEAR:
			continue
		_shown[i] = true
		var k := 0
		for p: Dictionary in plan[i]:
			if people.size() - people.filter(func(r: Passenger) -> bool: return r.state == Passenger.LEAVING).size() >= MOST:
				break
			var r := _come(p.seed, p.need, i, k)
			r.dest = p.dest
			while r.dest < sheet.list.size() - 1 and sheet.list[r.dest].skip:
				r.dest += 1
			r.question = p.ask
			k += 1


## Somebody who waits at a stop, `k`th in the line.
func _come(seed_: int, need: String, i: int, k: int) -> Passenger:
	var stop: Dictionary = net.stops[sheet.list[i].stop]
	var r := Passenger.make(seed_, need)
	r.from = i
	add_child(r)
	var h: Vector3 = stop.h
	var in_ := h.cross(Vector3.UP)
	r.home = stop.wait - h * (0.75 * k + 0.2 * sin(k * 5.0)) + in_ * 0.22 * sin(k * 3.1)
	# In the rain the first three stand under the roof of the shelter.
	if raining and k < 3 and stop.has("shade"):
		r.dry = true
		r.home = stop.shade + h * (k - 1) * 1.0 - in_ * 0.15
	r.global_position = r.home
	r.look_at_ = (-in_ - h * 0.6).normalized()
	r.turn_to(r.look_at_)
	people.append(r)
	return r


## Somebody comes running along the sidewalk from behind the bus. Whoever waits a few seconds has them aboard.
func _run_for_it() -> void:
	_runner = -1
	var stop: Dictionary = net.stops[sheet.list[served].stop]
	var r := _come(_rng.randi() % 100000, "", served, 0)
	r.dest = mini(sheet.list.size() - 1, served + 2)
	while r.dest < sheet.list.size() - 1 and sheet.list[r.dest].skip:
		r.dest += 1
	r.dry = false
	r.home = stop.wait
	r.runs = true
	r.position = stop.wait - stop.h * 26.0
	r.path = [stop.wait]
	r.turn_to(stop.h)
	spoke.emit("Wait! Hold the bus, please!")


## Everybody of this trip for the save. Who is on the way in waits outside again, and who is on the way out is out.
func kept() -> Dictionary:
	var list := []
	var places: Array = bus.rig.seats + bus.rig.stands + [bus.rig.bay]
	for r in people:
		if r.state in [Passenger.LEAVING, Passenger.GONE]:
			continue
		var at := -1
		if r.state in [Passenger.FINDING, Passenger.RIDING]:
			at = range(places.size()).filter(func(i: int) -> bool: return is_same(places[i], r.seat))[0]
		list.append([r.who, r.need, r.from, r.dest, at, r.told, r.patience, r.question.duplicate(), r.on_wheels(), r.runs or r.caught])
	return {"people": list, "shown": _shown.keys(), "runner": _runner}


func keep(d: Dictionary) -> void:
	clear()
	_shown.clear()
	_runner = int(d.get("runner", -1))
	for i: int in d.shown:
		_shown[i] = true
	var places: Array = bus.rig.seats + bus.rig.stands + [bus.rig.bay]
	var line := {}
	for q: Array in d.people:
		var from := int(q[2])
		line[from] = int(line.get(from, -1)) + 1
		var r := _come(q[0], "ramp" if q[8] else q[1], from, line[from])
		r.need = q[1]
		r.dest = q[3]
		r.told = q[5]
		r.patience = q[6]
		r.question = q[7].duplicate()
		r.caught = q.size() > 9 and q[9]
		var at := int(q[4])
		if at < 0:
			continue
		r.seat = places[at]
		r.seat.who = r
		if at >= bus.rig.seats.size() and not r.on_wheels():
			r.seat.standing = true
		_into(r, bus.rig)
		r.state = Passenger.RIDING
		r.position = r.seat.at
		r.rotation = Vector3(0, r.seat.yaw, 0)


## The bell goes for the next stop when somebody aboard wants it.
func _ring() -> void:
	if sheet.finished() or bus.sys.bell or served == sheet.next:
		return
	var last := sheet.next == sheet.list.size() - 1
	if _far(net.stops[sheet.current().stop]) < RING and (not due_off(sheet.next).is_empty() or last and not aboard().is_empty()):
		bus.sys.ring()


## At a stop with the doors open: off first, then on, one after another.
func _serve(delta: float) -> void:
	var at := bus.speed == 0.0 and not sheet.finished() and at_stop(sheet.next)
	if not at or (bus.sys.front < 0.98 and bus.sys.rear < 0.98):
		if bus.sys.shut():
			served = -1
		_open_for = 0.0
		return
	if served != sheet.next:
		served = sheet.next
		bus.sys.bell = false
	if served == sheet.list.size() - 1:
		for r in aboard():
			r.dest = served
	_open_for += delta
	if served == _runner and _open_for > 3.0 and bus.sys.front > 0.98:
		_run_for_it()
	_gap = maxf(0.0, _gap - delta)
	var off := due_off(served)
	if _gap <= 0.0:
		for r in off:
			if r.state != Passenger.RIDING:
				continue
			if r.on_wheels():
				if bus.sys.front > 0.98 and _able(r, delta):
					_leave(r, true)
					_gap = 1.1
					return
				continue
			var front: bool = bus.sys.front > 0.98 and (r.position.z < bus.rig.front_door().z + 2.6 or (bus.sys.rear < 0.5 and _open_for > 7.0))
			if front or bus.sys.rear > 0.98:
				_leave(r, front)
				_gap = 1.1
				return
		if bus.sys.rear < 0.5 and _open_for > 4.0 and _open_for - delta <= 4.0 and off.any(func(r: Passenger) -> bool: return not r.on_wheels()):
			spoke.emit("Back door, please!")
	if bus.sys.front < 0.98 or _gap > 0.0:
		return
	# The way in is clear once those who leave by the front are out.
	if people.any(func(r: Passenger) -> bool: return r.state in [Passenger.BOARDING, Passenger.PAYING, Passenger.ASKING] or (r.state == Passenger.LEAVING and r.get_parent() == bus.rig and absf(r.position.z - bus.rig.front_door().z) < 1.6)):
		return
	var line := waiting(served)
	line.sort_custom(func(a: Passenger, b: Passenger) -> bool: return a.need == "ramp" and b.need != "ramp")
	for r in line:
		if not r.runs and _able(r, delta) and _board(r):
			_gap = 0.4
			return


## Whether somebody can manage the step. They ask, and after a while do without where they can.
func _able(r: Passenger, delta: float) -> bool:
	if r.need == "" or (r.need == "ramp" and bus.sys.ramp > 0.98) or (r.need == "kneel" and bus.sys.kneel > 0.9):
		return true
	r.patience += delta
	if r.patience > 1.5 and not r.told:
		r.told = true
		spoke.emit("Could you put the ramp down, please?" if r.need == "ramp" else "Could you lower the step for me, please?")
	if r.need == "kneel" and r.patience > 16.0:
		unhelped.emit("kneel")
		r.need = ""
		return true
	return false


## What somebody at the door has asked for and still waits for: "ramp", "kneel" or "".
func wanted() -> String:
	if served < 0 or served != sheet.next:
		return ""
	for r in people:
		if r.told and (r.state == Passenger.WAITING and r.from == served or r.state == Passenger.RIDING and r.dest == served and r.on_wheels()):
			if r.need == "ramp" and bus.sys.ramp < 0.98 or r.need == "kneel" and bus.sys.kneel < 0.9:
				return r.need
	return ""


## Whether the bus stands at a stop well enough for people to use it.
func at_stop(i: int) -> bool:
	var b := bus.beside(net.stops[sheet.list[i].stop])
	return b.x < 1.8 and b.x > -0.7 and b.y > -17.0 and b.y < 5.0


func _into(r: Passenger, parent: Node3D) -> void:
	var was := r.global_transform
	r.get_parent().remove_child(r)
	parent.add_child(r)
	r.global_transform = was
	r.rotation = Vector3(0, r.rotation.y, 0)


func _board(r: Passenger) -> bool:
	if r.on_wheels():
		if bus.rig.bay.who != null:
			return false
		r.seat = bus.rig.bay
	else:
		r.seat = bus.rig.free_seat(r.need == "kneel", _rng)
		if r.seat.is_empty():
			r.seat = bus.rig.free_place()
			if r.seat.is_empty():
				return false
			r.seat.standing = true
	r.seat.who = r
	r.state = Passenger.BOARDING
	r.dry = false
	# On the way out they ask again.
	r.told = false
	r.patience = 0.0
	_into(r, bus.rig)
	var y := bus.rig.to_local(net.stops[sheet.list[served].stop].wait).y
	var d := bus.rig.front_door()
	r.path = [Vector3(d.x + (2.0 if r.on_wheels() else 0.75), y, d.z)]
	if r.on_wheels():
		r.path.append(Vector3(d.x + 1.15, y, d.z))
	r.path.append(Vector3(d.x - 0.35, d.y, d.z))
	r.path.append(bus.rig.farebox() + Vector3(0.42, 0, 0))
	return true


func _leave(r: Passenger, front: bool) -> void:
	r.state = Passenger.LEAVING
	var d := bus.rig.front_door() if front else bus.rig.rear_door()
	var y := bus.rig.to_local(net.stops[sheet.list[served].stop].wait).y
	r.path = _aisle(r.position, d.z)
	r.path.append(Vector3(d.x - 0.35, d.y, d.z))
	r.path.append(Vector3(d.x + (1.2 if r.on_wheels() else 0.55), y, d.z))
	r.path.append(Vector3(d.x + 1.9, y, d.z))
	r.seat.erase("standing")
	r.seat.who = null
	r.seat = {}


## Along the aisle from one place to level with another, over the steps.
func _aisle(a: Vector3, z: float) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(0, bus.rig.floor_at(a.z), a.z)]
	var s: float = bus.rig.q.step
	var edges := [s - 0.42, s - 0.24, s - 0.06, s + 0.12]
	if z < a.z:
		edges.reverse()
	for e: float in edges:
		if (e - a.z) * (z - e) > 0.0:
			out.append(Vector3(0, bus.rig.floor_at(e), e))
	out.append(Vector3(0, bus.rig.floor_at(z), z))
	return out


func _move(r: Passenger, delta: float) -> void:
	match r.state:
		Passenger.WAITING when r.runs:
			if r.go(delta):
				r.runs = false
				r.caught = true
				_open_for = maxf(_open_for, 3.0)
			# The bus has gone: they stop running after it.
			elif r.from < sheet.next:
				r.runs = false
				r.path.clear()
		Passenger.WAITING:
			var to := bus.global_position - r.global_position
			r.turn_to(Vector3(to.x, 0, to.z) if to.length() < 45.0 else r.look_at_, delta * 2.0)
			# Left behind, they are gone once the bus is.
			if r.from < sheet.next and to.length() > 160.0:
				_gone(r)
		Passenger.BOARDING:
			if r.go(delta):
				r.state = Passenger.PAYING
				r.pause = r.fare()
				r.human.phone = r.pays() == "phone"
				if r.pays() == "coins":
					bus.play("coins", -6.0)
		Passenger.PAYING:
			r.pause -= delta
			r.turn_to(Vector3(-1, 0, -0.4), delta * 5.0)
			if r.pause <= 0.0:
				r.human.phone = false
				if r.pays() in ["card", "phone"]:
					bus.play("card", -8.0)
				if r.question.is_empty():
					_find(r)
				else:
					r.state = Passenger.ASKING
					r.pause = 25.0
					asking = r
					asked.emit(r)
		Passenger.ASKING:
			r.pause -= delta
			if r.pause <= 0.0:
				answer(-1)
		Passenger.FINDING:
			if r.go(delta):
				r.state = Passenger.RIDING
				r.position = r.seat.at
		Passenger.RIDING:
			r.rotation.y = lerp_angle(r.rotation.y, r.seat.yaw, minf(1.0, delta * 5.0))
		Passenger.LEAVING:
			if not r.go(delta):
				return
			if r.get_parent() != bus.rig:
				# They stay about until the bus is far enough off for nobody to see them go.
				if r.global_position.distance_to(bus.global_position) > OFF:
					_gone(r)
				return
			_into(r, self)
			var h := -bus.global_basis.z
			h = Vector3(h.x, 0, h.z).normalized()
			# Each to a place of their own along the sidewalk.
			r.path = [r.position + h * (6.0 + r.who % 6 * 1.7) * (1.0 if r.who / 6 % 2 == 0 else -1.0) + h.cross(Vector3.UP) * 0.3 * (r.who % 3 - 1)]
			alighted.emit(r)


func _find(r: Passenger) -> void:
	r.state = Passenger.FINDING
	boarded.emit(r)
	if r.caught:
		r.caught = false
		caught.emit(r)
	r.path = [Vector3(0.15, BusRig.FLOOR, bus.rig.front_door().z + 0.55)]
	r.path.append_array(_aisle(r.path[0], r.seat.at.z))
	r.path.append(r.seat.at)


## What the driver says to the one at the farebox. Whether it was right.
func answer(n: int) -> bool:
	if asking == null or not is_instance_valid(asking):
		return false
	var r := asking
	asking = null
	var ok: bool = n == int(r.question.right)
	spoke.emit(str(r.question.thanks) if ok else ("Okay. I'll ask somebody else." if n != -1 else "Never mind."))
	r.question = {}
	_find(r)
	return ok


func _gone(r: Passenger) -> void:
	r.state = Passenger.GONE
	people.erase(r)
	r.queue_free()


## The bus has left a stop: [left waiting, carried past]. Those carried past get off at the next.
func leave_stop(i: int) -> Array:
	var left := waiting(i).filter(func(r: Passenger) -> bool: return r.state == Passenger.WAITING and not r.runs)
	for r: Passenger in left:
		if r.told and r.need != "":
			unhelped.emit(r.need)
	var on := due_off(i)
	for r in on:
		r.dest = mini(i + 1, sheet.list.size() - 1)
	bus.sys.bell = false
	return [left.size(), on.size()]


func clear() -> void:
	for r in people:
		if is_instance_valid(r):
			r.queue_free()
	people.clear()
	asking = null
	if is_instance_valid(bus):
		for x: Dictionary in bus.rig.seats + bus.rig.stands + [bus.rig.bay]:
			x.who = null
			x.erase("standing")
		bus.load_kg = 0.0


func _exit_tree() -> void:
	clear()
