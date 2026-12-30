class_name Metro
extends Node3D
## The metro in the city: keeps MetroSim going by the game's clock, shows the trains near the player and the people about them, loads
## what is below when somebody goes down there, and carries whoever steps aboard. Nothing here is the train operator's alone:
## anybody can ride. What is done in a cab goes to the operator's trade (MetroTrade).

const SHOW := 280.0
const STAIRS := 14.0                # so near the top of the stairs somebody could look down them
const STEP := 0.1
const MOST := 4                     # trains drawn at once
const ISLAND := 6.0                 # from the middle to the track, where the platform lies between the tracks

var net: MetroNet
var sim: MetroSim
var squares := MetroSquares.new()
var life := MetroLife.new()
var game: Game
var main: Node3D
var shown := {}                     # train: MetroCars
var ride := {}                      # {cars, c, x, z, seat}: aboard, in which car, where in it
var under := false                  # below ground, and nothing of the street can be seen
var driver: MetroTrade              # whoever is at the handle
var awake := false
var _acc := 0.0                     # seconds since the trains were last stepped
var _t := 0.0
var _lamps: Array = []              # [signal, where its head is, MetroSignal or null while it is too far to see]
var _boards: Array[Node3D] = []     # speed boards for work on the track
var _hidden := false
var _told_climb := false
var _yaw := 0.0
var _signs := 0
var bed := MetroBed.new()
var _dressed: Array[MetroDress] = []  # the station the player is at, and where two cross, both
var heard_ := {}                    # player: the train they drive, as they last told it
var _away := {}                     # player: that train here
var lifts := {}                     # elevator: what it was last told, see MetroLift.plan
var lift_clock := 0.0               # the time of the day for them, without the steps the city's own goes in
var _stairs := false                # at a way in or on it: from the street around it no train can be seen, and they are a lot to draw
var _lifts: Array[MetroLift] = []   # those near the player


func setup(map: Dictionary, main_: Node3D) -> void:
	main = main_
	net = MetroNet.open(map.dir)
	if net == null:
		set_process(false)
		return
	sim = MetroSim.make(net)
	sim.happened.connect(_happened)
	add_child(squares)
	squares.setup(map, net.data.index)
	bed.net = net
	add_child(bed)
	life.metro = self
	add_child(life)
	_gear()


# ---------------------------------------------------------------- elevators

const LIFTS := 190.0                 # from here on their doors are there; the map has only the shafts


func _physics_process(delta: float) -> void:
	if game == null or net == null:
		return
	var gap := fposmod(float(game.signals.clock) - lift_clock + 43200.0, 86400.0) - 43200.0
	var jump := absf(gap) > 2.5
	lift_clock = game.signals.clock if jump else fposmod(lift_clock + delta * (1.0 + clampf(gap * 0.5, -0.3, 0.3)), 86400.0)
	for l in _lifts:
		l.tick(delta, jump)


## The elevators of the stations around are there before anybody can come to their doors.
func _near_lifts(at: Vector3) -> void:
	for i in range(_lifts.size() - 1, -1, -1):
		var c := _lifts[i].station.c
		if Vector2(c.x - at.x, c.z - at.z).length() > LIFTS + 40.0:
			_lifts[i].queue_free()
			_lifts.remove_at(i)
	for s: MetroNet.Station in net.stations.values():
		if s.lifts.is_empty() or Vector2(s.c.x - at.x, s.c.z - at.z).length() > LIFTS or _lifts.any(func(l: MetroLift) -> bool: return l.station == s):
			continue
		for i in s.lifts.size():
			var l := MetroLift.make(self, s, i)
			add_child(l)
			_lifts.append(l)
	for l in _lifts:
		l.show_(squares.under or squares.near_way)


func lift(id: String) -> MetroLift:
	for l in _lifts:
		if l.id == id:
			return l
	return null


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if game == null:
		return
	if game._moving and not ride.is_empty():
		ride = {}
		game.player.perch = {}
	driver = game.metro if game.metro.mine() and game.started else null
	var p := game.player
	var at := p.global_position if game.started else main.world.focus as Vector3
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_wake(at)
		_near(at)
		_below(at)
		_near_lifts(at)
		_show_signals(at)
		_times(at)
		_dress(at)
	if awake:
		_clock(delta)
		for t: MetroTrain in shown:
			shown[t].show_(_acc, delta)
	if game.started and not game._moving:
		if not ride.is_empty():
			_carry(p, delta)
		elif not shown.is_empty():
			_board(p)
			_tracks(p)


## Nobody near a way in, on the open line or aboard: the trains stand still, and are put where the timetable has them when
## somebody comes. It costs nothing meanwhile.
func _wake(at: Vector3) -> void:
	awake = driver != null or not ride.is_empty() or under or squares.near(at, 460.0)


## The trains go by the game's clock. When that has jumped, they are where the timetable has them then. It moves ten times a
## second, too coarse for a train seen close by: they keep their own time and lean toward it.
func _clock(delta: float) -> void:
	var now: float = game.signals.clock
	var gap := fposmod(now - sim.time + 43200.0, 86400.0) - 43200.0
	if absf(gap) > 20.0 or sim.trains.is_empty():
		if not ride.is_empty() and ride.cars.train.ai:
			get_off()
		sim.populate(now)
		_acc = 0.0
		return
	_acc += delta * (1.0 + clampf((gap - _acc) * 0.1, -0.05, 0.05)) if absf(gap) < 2.0 else delta + clampf(gap, 0.0, 0.5)
	var n := 0
	while _acc >= STEP and n < 12:
		if n == 0:
			_conditions()
		sim.step(STEP)
		_acc -= STEP
		n += 1
	_acc = minf(_acc, STEP)


## What the weather and the power company do to the trains.
func _conditions() -> void:
	sim.wet = main.sky.wetness > 0.4
	var out := not GameState.outages.is_empty()
	for t in sim.trains:
		t.brown = out and _browned(t)


## A feeder that is down leaves the trains over it with half their power: the next substation along the line helps out.
func _browned(t: MetroTrain) -> bool:
	var p := t.path.at(t.x)
	return GameState.outages.any(func(o: Vector4) -> bool: return Vector2(p.x - o.x, p.z - o.y).length() < o.z)


## Which trains have to be seen from here.
func _near(at: Vector3) -> void:
	for t: MetroTrain in shown.keys():
		if not awake or t not in sim.trains or _far(t, at) > SHOW + 60.0:
			if ride.get("cars") == shown[t]:
				if awake and t in sim.trains:
					continue
				get_off()
			shown[t].queue_free()
			shown.erase(t)
	if not awake:
		return
	for t in sim.trains:
		if not shown.has(t) and shown.size() < MOST and _far(t, at) < SHOW:
			var c := MetroCars.make(t, Color(str(net.lines[t.line].color)).srgb_to_linear(), self)
			add_child(c)
			shown[t] = c
	for t: MetroTrain in shown:
		# Out in the open they are seen from the street; below only from below.
		shown[t].visible = squares.under or _stairs or not t.path.roofed(t.x) or not t.path.roofed(maxf(0.0, t.tail()))


func _far(t: MetroTrain, at: Vector3) -> float:
	var h := t.path.at(minf(t.x, t.path.length))
	var b := t.path.at(maxf(0.0, t.tail()))
	return Geometry3D.get_closest_point_to_segment(at, h, b).distance_to(at)


## Whether the player is where the street cannot be seen, and what to load for that.
func _below(at: Vector3) -> void:
	squares.focus = at
	squares.ahead.clear()
	var deep := false
	var keep := true                # the city's own squares can stay few
	var near := false
	var stairs := not ride.is_empty()
	if not ride.is_empty():
		var t: MetroTrain = ride.cars.train
		deep = t.path.roofed(clampf(t.x + 260.0, 0.0, t.path.length)) and t.path.roofed(t.x) and t.path.roofed(maxf(0.0, t.x - 200.0))
		keep = deep and t.path.roofed(clampf(t.x + 900.0, 0.0, t.path.length))
		var x := t.tail() - 60.0
		while x < t.x + 180.0 + t.v * 26.0:
			squares.ahead.append(t.path.at(clampf(x, 0.0, t.path.length)))
			x += 60.0
		near = true
	else:
		for s: MetroNet.Station in net.stations.values():
			if s.open or Vector2(s.c.x - at.x, s.c.z - at.z).length() > 170.0:
				continue
			var top := INF
			for w: Dictionary in s.ways:
				top = minf(top, float(w.stair[1]))
				var far := MetroNet.v3(w.stair).distance_to(at)
				if far < 85.0:
					near = true
					stairs = stairs or far < STAIRS or at.y < float(w.stair[1]) - 0.5
			if s.below != "":
				top = s.c.y + 12.0
			if at.y < top - 4.2 and at.y > s.c.y - 3.0:
				deep = true
		keep = deep
	squares.near_way = near
	_stairs = stairs
	squares.under = deep
	main.world.deep = keep
	main.sky.under = 1.0 if deep else 0.0
	under = deep
	if deep != _hidden:
		_hidden = deep
		for n: Variant in [main.world, main.signals, main.traffic, main.railway, main.premises, main.dress, game.peds, game.truck, game.bikes, game.crashes]:
			if n is Node3D:
				n.visible = not deep


# ---------------------------------------------------------------- aboard

func _board(p: Player) -> void:
	if p.truck or p.bike or not p.perch.is_empty() or p.frozen:
		return
	# The way they mean to go: at the side of a train they stand still, however they push.
	var go := p.global_basis * Vector3(Input.get_axis("left", "right"), 0, Input.get_axis("forward", "back"))
	if go.length() < 0.1:
		return
	for t: MetroTrain in shown:
		if t.v > 0.05:
			continue
		var c: MetroCars = shown[t]
		for i in c.cars.size():
			var l := c.cars[i].global_transform.affine_inverse() * p.global_position
			if absf(l.z) > 9.0 or absf(l.x) > MetroCars.WIDE + 0.62 or absf(l.y - MetroCars.FLOOR) > 0.5:
				continue
			var side := 1 if l.x > 0.0 else -1
			var d := _door(t, i, side, l.z)
			if d < 0 or t.doors[0 if side < 0 else 1] < 0.7:
				continue
			if (c.cars[i].global_basis.inverse() * go).x * side < -0.4:
				get_on(c, i, side * 1.12, l.z)
				return


## Which door of a car is here, or -1. One that is locked out does not count.
func _door(t: MetroTrain, i: int, side: int, z: float) -> int:
	for d in 3:
		if absf(z - MetroTrain.DOORS[d]) < MetroCars.DOOR - 0.12 and not t.cut.any(func(q: Array) -> bool: return q[0] == i and q[1] == side and q[2] == d):
			return d
	return -1


## The open doorway of a train's first car that is nearest to the player, or null when it is not to be seen.
func doorway(t: MetroTrain) -> Variant:
	if t == null or not shown.has(t):
		return null
	var c: MetroCars = shown[t]
	var side := 1 if t.open[1] else -1
	var best := Vector3.INF
	for d: float in MetroTrain.DOORS:
		var q := c.cars[0].global_transform * Vector3(side * (MetroCars.WIDE - 0.2), MetroCars.FLOOR + 1.0, d)
		if best == Vector3.INF or q.distance_to(game.player.global_position) < best.distance_to(game.player.global_position):
			best = q
	return best


func get_on(c: MetroCars, i: int, x: float, z: float) -> void:
	ride = {"cars": c, "c": i, "x": x, "z": z, "seat": -1}
	_yaw = c.cars[i].global_rotation.y
	game.player.perch = {"at": _at(), "site": null, "lower": stand_up, "metro": true}
	game.player.velocity = Vector3.ZERO
	if driver == null and not c.train.ai:
		return
	if driver == null:
		GameState.toast.emit("%s to %s." % [net.lines[c.train.line].name, net.last(c.train.line, c.train.way).name], "info")


## Whether the player looks out over the desk they sit at, by at least this much.
func facing(least: float) -> bool:
	if ride.is_empty() or ride.seat < 0:
		return false
	var car: Node3D = ride.cars.cars[ride.c]
	return -game.player.cam.global_basis.z.dot(-car.global_basis.z * (1.0 if ride.seat == 0 else -1.0)) > least


func _at() -> Vector3:
	var car: Node3D = ride.cars.cars[ride.c]
	return car.global_transform * Vector3(ride.x, MetroCars.FLOOR - (0.43 if ride.seat >= 0 else 0.0), ride.z)


## Aboard: the train carries them, and they can walk about in it.
func _carry(p: Player, delta: float) -> void:
	if not is_instance_valid(ride.cars) or not p.perch.has("metro"):
		ride = {}
		return
	var c: MetroCars = ride.cars
	if ride.seat < 0 and not p.frozen and p.close_up == null:
		var w := Vector2.ZERO
		if not GameState.automated or GameState.args.has("auto"):
			w = Vector2(Input.get_axis("left", "right"), Input.get_axis("forward", "back"))
		if w.length() > 0.05:
			var fast := Input.is_action_pressed("run")
			var go := c.cars[ride.c].global_basis.inverse() * (p.global_basis * Vector3(w.x, 0, w.y)).normalized() * (Player.RUN * 0.7 if fast else Player.WALK) * delta
			step_(go)
			p._bob += go.length() * 1.75
			if ride.is_empty():
				return
	var yaw: float = c.cars[ride.c].global_rotation.y
	if absf(angle_difference(_yaw, yaw)) < 0.5:
		p.face(p._yaw + angle_difference(_yaw, yaw), p._pitch)
	_yaw = yaw
	p.perch.at = _at()
	p.global_position = p.perch.at
	if ride.seat >= 0:
		c.cab(ride.seat).live(delta)
		if Input.is_action_just_pressed("train_stand") and not p.frozen and not game.typing():
			stand_up()


## A step inside the train, kept to the aisle, the doorways and, for the crew, the cabs.
func step_(go: Vector3) -> void:
	var c: MetroCars = ride.cars
	if _fits(ride.c, ride.x + go.x, ride.z):
		ride.x += go.x
	elif absf(ride.x + go.x) > 1.1 and _way_out(go):
		return
	if _fits(ride.c, ride.x, ride.z + go.z):
		ride.z += go.z
	elif absf(ride.x) > 0.3 and absf(go.z) > absf(go.x):
		# Walls and seats turn them toward the aisle.
		var to := move_toward(ride.x, 0.0, absf(go.z))
		if _fits(ride.c, to, ride.z):
			ride.x = to
	if absf(ride.z) > MetroTrain.CAR / 2.0:
		var n: int = ride.c + (1 if ride.z > 0.0 else -1)
		if n >= 0 and n < c.cars.size():
			ride.z -= signf(ride.z) * MetroTrain.CAR
			ride.c = n


func _fits(c: int, x: float, z: float) -> bool:
	var end := (c == 0 and z < 0.0) or (c == MetroTrain.CARS - 1 and z > 0.0)
	var a := absf(z)
	if end and a > 6.75:
		if driver == null:
			return false
		var m := x if c == 0 else -x          # the cab at the tail is turned round
		if a < 7.25:
			return m > 0.42 and m < 0.92
		return a < 8.05 and absf(m) < 1.12 and not (m < -0.1 and a > 7.3 and a < 7.9 and m > -0.8)
	if a > 8.4:
		return absf(x) < 0.32
	for d: float in MetroTrain.DOORS:
		if absf(z - d) < 0.62:
			return absf(x) < 1.18
	return absf(x) < 0.66


## Out through an open door, if there is a platform there.
func _way_out(go: Vector3) -> bool:
	var c: MetroCars = ride.cars
	var t := c.train
	var side := 1 if ride.x > 0.0 else -1
	if go.x * side <= 0.0 or t.v > 0.05 or t.doors[0 if side < 0 else 1] < 0.7 or _door(t, ride.c, side, ride.z) < 0:
		return false
	var out := c.cars[ride.c].global_transform * Vector3(side * (MetroCars.WIDE + 0.62), 1.07, ride.z)
	if not platform_at(out):
		return false
	get_off(out)
	return true


## Whether there is a platform to step onto here.
func platform_at(p: Vector3) -> bool:
	for s: MetroNet.Station in net.stations.values():
		var l := s.to_local(p)
		if absf(l.x) < 47.8 and absf(l.y - 1.05) < 0.6 and (absf(l.z) < ISLAND - 1.4 if s.kind == "island" else absf(l.z) > 3.5 and absf(l.z) < 7.2):
			return true
	for b: Dictionary in net.data.depot.board if net.data.get("depot") else []:
		if MetroNet.v3(b.p).distance_to(p) < 5.5:
			return true
	return false


## Puts them down beside the train, or at the nearest platform.
func get_off(at := Vector3.INF) -> void:
	var p := game.player
	if at == Vector3.INF:
		var s := net.near_station(p.global_position, 1e9)
		at = s.place(clampf(s.to_local(p.global_position).x, -44.0, 44.0), 1.07, 0.0 if s.kind == "island" else 5.4)
	ride = {}
	p.perch = {}
	p.global_position = at + Vector3(0, 0.03, 0)
	p.velocity = Vector3.ZERO


## Whether they stand by the seat of a cab: 0 the front one, 1 the other.
func at_cab(e: int) -> bool:
	return ride.c == (0 if e == 0 else MetroTrain.CARS - 1) and absf(ride.z) > 6.7 and (ride.z < 0.0) == (e == 0)


func sit(e: int) -> void:
	ride.seat = e
	ride.c = 0 if e == 0 else MetroTrain.CARS - 1
	var m := 1.0 if e == 0 else -1.0
	ride.x = -0.46 * m
	ride.z = -7.62 * m
	var c: MetroCars = ride.cars
	_yaw = c.cars[ride.c].global_rotation.y
	game.player.face(_yaw + (0.0 if e == 0 else PI), -0.12)


## Out of the seat. Whoever is standing already has nothing to come down from.
func stand_up() -> void:
	if ride.is_empty() or ride.seat < 0:
		return
	var m := 1.0 if ride.seat == 0 else -1.0
	ride.x = 0.55 * m
	ride.z = -7.55 * m
	ride.seat = -1


## Help at the foot of the view for somebody riding along.
func hints() -> Array:
	return [[Keys.both("forward", "back"), "walk about"], [Keys.title("run"), "walk faster"], [Keys.title("phone"), "phone"]]


# ---------------------------------------------------------------- on the tracks

## Nobody belongs down there: a way back up, and what happens if a train comes.
func _tracks(p: Player) -> void:
	if p.truck or p.bike or not p.perch.is_empty():
		return
	for t: MetroTrain in shown:
		if t.v < 0.6 or not shown[t].visible:
			continue
		for n: Node3D in shown[t].cars:
			var l := n.global_transform.affine_inverse() * p.global_position
			if absf(l.x) < 1.5 and absf(l.z) < 9.2 and l.y > -1.0 and l.y < 0.95:
				_struck(p)
				return
	var s := net.near_station(p.global_position, 6.0)
	if s == null:
		return
	var l := s.to_local(p.global_position)
	if l.y > 0.5 or l.y < -1.2 or absf(l.x) > 47.0:
		_told_climb = false
		return
	if not _told_climb:
		_told_climb = true
		GameState.toast.emit(Keys.fill("Get off the tracks! {jump} climbs back up."), "danger")
	if Input.is_action_just_pressed("jump"):
		_up(p, s, l)


func _up(p: Player, s: MetroNet.Station, l: Vector3) -> void:
	p.global_position = s.place(l.x, 1.1, signf(l.z) * (ISLAND - 2.6 if s.kind == "island" else 4.9))
	p.velocity = Vector3.ZERO


func _struck(p: Player) -> void:
	var s := net.near_station(p.global_position, 1e9)
	var l := s.to_local(p.global_position)
	_up(p, s, Vector3(clampf(l.x, -44.0, 44.0), 0.0, l.z if l.z != 0.0 else 1.0))
	p.stun(3.0)
	get_tree().call_group("hud", "flash_screen", Color(0.8, 0.0, 0.0, 0.6))
	if driver:
		driver.blame(35, "You were on the tracks in front of a train")
	else:
		GameState.toast.emit("A train nearly killed you. Stay off the tracks.", "danger")


# ---------------------------------------------------------------- playing together

## Another player tells of the train they drive; null when they have given it back.
func hear(id: int, v: Variant) -> void:
	if v == null:
		heard_.erase(id)
		if _away.has(id):
			var t: MetroTrain = _away[id]
			_away.erase(id)
			if t.state == "yard":
				sim.remove(t)
			else:
				sim.give_back(t)
		return
	if id == Party.me():
		return                      # my own train is where I drive it
	heard_[id] = v
	if sim.trains.is_empty():
		sim.populate(game.signals.clock)
	var t := sim.hear(_away.get(id), v)
	if t:
		_away[id] = t


## What a train is called between players: by its round of the timetable, or in the yard by who has it.
func _called(t: MetroTrain) -> String:
	if t.state != "yard":
		return t.line + str(t.chain)
	var id: Variant = _away.find_key(t)
	return "yard %d" % (id if id != null else Party.me())


## Where in which train the player is, for the others: they see that train where it is for them.
func seat_of() -> Array:
	if ride.is_empty():
		# An elevator is told of like a car of a train.
		for l in _lifts:
			if game.player.perch.is_empty() and l.aboard(game.player.global_position):
				var q := l.local(game.player.global_position)
				return ["lift " + l.id, 0, q.x, q.z, angle_difference(l.global_rotation.y, game.player.rotation.y), false]
		return []
	var car: Node3D = ride.cars.cars[ride.c]
	return [_called(ride.cars.train), int(ride.c), ride.x, ride.z, game.player.rotation.y - car.global_rotation.y, ride.seat >= 0]


## And here for one of them: the car, or null when that train is not to be seen.
func car_of(name_: String, i: int) -> Node3D:
	if name_.begins_with("lift "):
		var l := lift(name_.substr(5))
		return l.seat() if l else null
	for t: MetroTrain in shown:
		if _called(t) == name_:
			return shown[t].cars[clampi(i, 0, MetroTrain.CARS - 1)]
	return null


# ---------------------------------------------------------------- the station the player is at

## One station at a time is fitted out. In a train it is the one ahead as soon as it is nearer than the one behind.
func _dress(at: Vector3) -> void:
	var s := net.near_station(at, 260.0 if not ride.is_empty() else 130.0) if awake or not game else null
	var want := []
	if s:
		want.append(s)
		if net.meets(s.id):
			want.append_array(net.stations.values().filter(func(o: MetroNet.Station) -> bool: return o.below == s.id or s.below == o.id))
	for i in range(_dressed.size() - 1, -1, -1):
		if _dressed[i].station not in want:
			_dressed[i].queue_free()
			_dressed.remove_at(i)
	for o: MetroNet.Station in want:
		if not _dressed.any(func(d: MetroDress) -> bool: return d.station == o):
			var d := MetroDress.make(net, o)
			add_child(d)
			_dressed.append(d)
	var under_ := squares.under or squares.near_way
	for d in _dressed:
		d.show_(under_, sim.time)
	bed.update(at, s != null or not ride.is_empty() or awake and under_, under_)


# ---------------------------------------------------------------- when the next trains come

## Once a second, the signs over the platforms near the player. Each is only written again when it says something new.
func _times(at: Vector3) -> void:
	_signs -= 1
	if _signs > 0 or not awake:
		return
	_signs = 4
	var said := {}
	for l: Label3D in get_tree().get_nodes_in_group("metro_next"):
		if l.global_position.distance_to(at) > 75.0:
			continue
		var id := "%s %d" % [l.get_meta("s"), l.get_meta("way")]
		if not said.has(id):
			said[id] = next_trains(net.stations[l.get_meta("s")], l.get_meta("way"))
		if l.text != said[id]:
			l.text = said[id]


## What such a sign says: where the next train goes, when it leaves, and when the one after it does.
func next_trains(s: MetroNet.Station, way: int) -> String:
	if s.end != "":
		way = 1 if s.end == "start" else -1
	var p: Dictionary = sim.plans[s.line]
	var ids: Array = net.lines[s.line].stations.duplicate()
	if way < 0:
		ids.reverse()
	var i := ids.find(s.id)
	var now: float = sim.time
	# One that stands here with its doors open is the next one, though its time to leave may be past.
	var first := sim.departure(s.line, way, now - float(p[way].leave[i]))
	var min_ := (first + float(p[way].leave[i]) - now) / 60.0
	return "%s   %s\nThen %d min        %s" % [net.stations[ids[-1]].name, "Now" if min_ < 0.75 else "%d min" % roundi(min_), roundi(min_ + p.headway / 60.0), Hud.clock(now)]


# ---------------------------------------------------------------- signals and boards along the track

func _gear() -> void:
	for s: Dictionary in net.signals:
		_lamps.append([s, MetroSignal.place(net, s).origin, null])
	# A mark for the head of the train at the end of each platform.
	var b := MetroKit.new()
	b.box(Vector3(-0.17, -0.17, -0.02), Vector3(0.17, 0.17, 0.0), Color(0.95, 0.70, 0.05), MetroKit.PAINT, 0.5)
	var board := b.mesh()
	for st: MetroNet.Station in net.stations.values():
		for i in 2:
			var t: MetroNet.Track = net.tracks[st.line + str(i)]
			for way: int in ([1, -1] if st.end != "" else [1 if i == 0 else -1]):
				var n := _beside(t, (st.at[i][1] if way > 0 else st.at[i][0]) - MetroNet.STOP * way + 1.2 * way, way, 1.72, 2.25, int(st.at[i][2]) * -1 * way)
				MetroKit.node(n, board)
				MetroKit.words(n, "S5", Vector3(0, 0, 0.012), 0.19, Color.BLACK)


## A thing beside the track, turned to whoever comes along it. `side` is 1 on their right.
func _beside(t: MetroNet.Track, s: float, way: int, out: float, up: float, side := 0) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var d := t.dir(s) * way
	d.y = 0.0
	d = d.normalized()
	var r := d.cross(Vector3.UP)
	if side == 0:
		# On the outer side: away from the other track.
		side = (1 if t.k == 0 else -1) * way
	n.position = t.at(s) + r * side * out + Vector3(0, up, 0)
	n.basis = Basis.looking_at(d, Vector3.UP)
	return n


func _show_signals(at: Vector3) -> void:
	for q: Array in _lamps:
		var n: MetroSignal = q[2]
		var far: float = q[1].distance_to(at)
		if far > (420.0 if n == null else 440.0) or not (squares.under or squares.near_way or not net.tracks[q[0].t].roofed(q[0].s)):
			if n:
				n.queue_free()
				q[2] = null
			continue
		if n == null:
			n = MetroSignal.make(net, q[0])
			add_child(n)
			q[2] = n
		n.show_(sim.aspect(q[0]), _over(net.tracks[q[0].t].at(q[0].s)))


## Whether a car of a train that can be seen stands over this place on the track.
func _over(p: Vector3) -> bool:
	for t: MetroTrain in shown:
		for c: Node3D in shown[t].cars:
			if c.global_position.distance_squared_to(p) < 100.0:
				return true
	return false


## Speed boards at both ends of a stretch where people work on the track.
func boards(list: Array) -> void:
	for n in _boards:
		n.queue_free()
	_boards.clear()
	sim.set_slow(list)
	for q: Array in list:
		var t: MetroNet.Track = net.tracks[q[0]]
		var way := 1 if t.k == 0 else -1
		for e: Array in [[(q[1] if way > 0 else q[2]), str(q[3]), Color(0.95, 0.65, 0.05)], [(q[2] if way > 0 else q[1]), "END", Color(0.2, 0.75, 0.3)]]:
			var n := _beside(t, e[0], way, 1.85, 1.9)
			var k := MetroKit.new()
			k.box(Vector3(-0.24, -0.24, -0.02), Vector3(0.24, 0.24, 0.0), e[2], MetroKit.PAINT, 0.6)
			MetroKit.node(n, k.mesh())
			MetroKit.words(n, e[1], Vector3(0, 0, 0.012), 0.22, Color.BLACK)
			_boards.append(n)


# ---------------------------------------------------------------- the cab

func key_in(t: MetroTrain) -> bool:
	return t.ai or t.away and t.keyed or driver != null and driver.train() == t and driver.cab.key


func lights_on(t: MetroTrain) -> bool:
	return t.ai or t.away and t.keyed or driver != null and driver.train() == t and driver.cab.lights


const NAMES := {"seat": "Operator's seat", "handle": "Power and brake handle", "key": "Reverser key", "lights": "Headlights", "test": "Brake test", "left": "Left doors", "right": "Right doors", "monitor": "Platform cameras", "radio": "Radio to control", "speaker": "Announcements", "sheet": "Run sheet"}


func says(_c: MetroCars, _e: int, what: String) -> String:
	return NAMES[what]


func does(c: MetroCars, e: int, what: String) -> String:
	return driver.cab_hint(c, e, what) if driver else ""


func uses(c: MetroCars, e: int, what: String) -> void:
	if driver:
		driver.cab_use(c, e, what)


# ---------------------------------------------------------------- what the trains tell

func _happened(t: MetroTrain, what: String, info: Variant) -> void:
	if what == "turned" and shown.has(t):
		# What was the last car is the first one now, and everybody in it faces the other way.
		if ride.get("cars") == shown[t]:
			ride.c = MetroTrain.CARS - 1 - ride.c
			ride.x = -ride.x
			ride.z = -ride.z
			if ride.seat >= 0:
				ride.seat = 1 - ride.seat
			shown[t].show_(0.0, 0.0)
			_yaw = shown[t].cars[ride.c].global_rotation.y
		life.turned(shown[t])
	if what in ["arrived", "left"]:
		life.train_at(t, what)
	if not ride.is_empty() and ride.cars.train == t and driver == null and what == "left":
		var s := t.next_stop()
		if not s.is_empty():
			GameState.toast.emit("Next stop: %s." % net.stations[s.id].name, "info")
	if driver:
		driver.heard(t, what, info)


# ---------------------------------------------------------------- getting there without the walk

## Loads what is around a place below ground, and stands the player there.
func put(at: Vector3, yaw: float) -> void:
	if not ride.is_empty():
		get_off(at)
	var p := game.player
	p.frozen = true
	p.global_position = at
	p.perch = {"at": at, "site": null}
	main.focus_on(at)
	_below(at)
	_near_lifts(at)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 15000:
		squares.focus = at
		squares.refresh()
		if squares.settled(at):
			break
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.perch = {}
	p.global_position = at + Vector3(0, 0.04, 0)
	p.velocity = Vector3.ZERO
	p.face(yaw)
	p.frozen = false
