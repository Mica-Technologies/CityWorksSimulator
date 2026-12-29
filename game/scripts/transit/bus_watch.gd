class_name BusWatch
extends RefCounted
## What a supervisor on the front seat would write down: which lane the bus is in and what is ahead of it, lights
## and signs obeyed, tracks stopped for, signals used, speed kept, curbs left alone.

signal wrong(points: int, text: String)
signal crossed(lane: Traffic.Lane)           # over the line at the end of a lane

const SIGNAL_FOR := 9.0                      # seconds for which a turn signal counts after it was last on

var bus: CityBus
var traffic: Traffic
var lane: Traffic.Lane                       # the one the bus is in, or null
var s := 0.0                                 # where its nose is along it
var left := 999.0                            # and how far from the line at its end
var halted := false                          # it has come to a full stop close to this line
var halted_rail := false
var _t := 0.0
var _fast := 0.0
var _curb := 0.0
var _last := {-1: 99.0, 1: 99.0}             # seconds since each signal was on
var _turn := {}                              # a junction being crossed: {yaw, t, stop, red, on}
var _over := false
var _lost := 0.0
var _showed := "none"
var _told := ""                      # and what an officer in the junction said, which goes before it
var _street := -1                    # the edge and direction it was last seen on


func nose() -> Vector3:
	return bus.global_transform * Vector3(0, 0, bus.rig.nose())


func tick(delta: float) -> void:
	for k: int in _last:
		_last[k] = 0.0 if bus.sys.turn == k else _last[k] + delta
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_find()
	_measure()
	_line()
	_rail()
	_corner(delta)
	var limit := traffic.limit(lane, s) if lane else 13.4
	_fast = _fast + delta if bus.speed > limit * 1.12 + 0.9 else 0.0
	if _fast > 3.0:
		wrong.emit(6, "Drove faster than the limit")
	_curb = _curb + delta if bus.on_curb and bus.speed > 0.8 else 0.0
	if _curb > 0.8:
		wrong.emit(5, "Ran the wheels over the curb")


## The lane under the middle of the bus that goes its way.
func _find() -> void:
	var at := bus.global_position + bus.global_basis.z * (bus.rig.nose() * 0.5)
	var way := -bus.global_basis.z
	var best: Traffic.Lane = null
	var near := 4.2
	for q: Array in traffic._near:
		var l := traffic.lane(q[0])
		# Turn lanes are not in the list cars are put from.
		for x: int in [l.id, l.left, l.right]:
			if x >= 0 and (x == l.id or traffic.net.lanes[x].turn):
				var d := _gap(traffic.lane(x), at, way)
				if d < near:
					near = d
					best = traffic.lane(x)
	if best == null:
		# Between streets, or off the road: the lane it had still counts for a moment.
		_lost += 0.2
		if _lost > 3.0:
			lane = null
		return
	_lost = 0.0
	if best != lane:
		var where := best.edge * 2 + int(traffic.net.lanes[best.id].dir)
		if where != _street:
			_street = where
			halted = false
			halted_rail = false
			_over = false
		lane = best


## How far a place is from the middle of a lane that goes about the same way, or 999.
func _gap(l: Traffic.Lane, at: Vector3, way: Vector3) -> float:
	var near := 999.0
	for i in l.pts.size() - 1:
		var a := l.pts[i]
		var b := l.pts[i + 1]
		if (absf(a.x - at.x) > 60.0 and absf(b.x - at.x) > 60.0) or (absf(a.z - at.z) > 60.0 and absf(b.z - at.z) > 60.0) or absf(a.y - at.y) > 5.0:
			continue
		if (b - a).normalized().dot(way) > 0.7:
			var p := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
			near = minf(near, p.distance_to(Vector2(at.x, at.z)))
	return near


func _measure() -> void:
	if lane == null:
		left = 999.0
		return
	var end := lane.pts[-1]
	var d := (end - lane.pts[-2]).normalized()
	var n := nose()
	var straight := (end - n).dot(d)
	left = straight
	# On a bend the distance is along the lane.
	if straight > 25.0:
		var near := 7.0
		for i in lane.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(n, lane.pts[i], lane.pts[i + 1])
			if p.distance_to(n) < near:
				near = p.distance_to(n)
				left = lane.length - lane.cum[i] - lane.pts[i].distance_to(p)
	s = lane.length - left


## Which light the driver of this lane has. The left signal is on to pull out from a stop too, so the arrow counts only where
## the lane goes left: "G", "GA", "Y", "R", "FY", "FR", "FYB", "" for dark, or "none".
func light() -> String:
	if lane == null or lane.site == null or lane.ap.is_empty():
		return "none"
	return lane.site.aspect(lane.ap, lane.is_left or (bus.sys.turn < 0 and int(lane.ap.get("leftPhase", 0)) > 0 and lane.next.any(func(w: Dictionary) -> bool: return w.mv == "L")))


## What an officer who directs traffic by hand tells this lane: Officer.STOP, GO, HOLD, or "" for nothing.
func told() -> String:
	if lane == null or not traffic.officers.has(lane.to):
		return ""
	var o: Officer = traffic.officers[lane.to]
	return o.word(lane, maxf(0.0, left))


func _line() -> void:
	if lane == null:
		return
	if bus.speed < 0.25 and left < 14.0 and left > -2.5:
		halted = true
	if left > 1.0:
		_over = false
	# What it showed as the nose came to the line is what counts, or as it set off again from a stand just over it.
	if left > 0.0 or bus.speed < 0.25 and left > -0.8 and not _over:
		_showed = light()
		_told = told()
	if left > -0.8 or _over or left < -12.0:
		return
	_over = true
	var see := _showed
	var h := -bus.global_basis.z
	_turn = {"yaw": atan2(-h.x, -h.z), "t": 0.0, "red": false, "left": _last[-1], "right": _last[1], "hold": _told == Officer.HOLD}
	if _told == Officer.STOP:
		wrong.emit(20, "Drove past an officer's stop signal")
	elif _told == "":
		_obeyed(see)
	crossed.emit(lane)
	halted = false


## Whether the line was passed as the signal or the sign there allows.
func _obeyed(see: String) -> void:
	match see:
		"R":
			if halted and _last[1] < SIGNAL_FOR and not lane.ap.get("ntor", false):
				_turn.red = true         # right on red, if a right it is
			else:
				wrong.emit(20, "Went through a red light")
		"", "FR":
			if not halted:
				wrong.emit(12, "Did not stop at a %s signal" % ("dark" if see == "" else "flashing red"))
		"none":
			if lane.stops and not halted:
				wrong.emit(8, "Did not stop at a stop sign")


## A bus stops before every railroad crossing, looks and listens.
func _rail() -> void:
	if lane == null or lane.rail.is_empty():
		return
	var to: float = lane.rail.at - s
	if bus.speed < 0.25 and to > 1.0 and to < 18.0:
		halted_rail = true
	if to < 0.5 and to > -8.0:
		if lane.rail.x.closed:
			wrong.emit(25, "Drove onto the railroad crossing with the gates down")
		elif not halted_rail and bus.speed > 0.5:
			wrong.emit(8, "Did not stop before the railroad tracks")


func _corner(delta: float) -> void:
	if _turn.is_empty():
		return
	_turn.t += delta
	for k: Array in [["left", -1], ["right", 1]]:
		_turn[k[0]] = minf(_turn[k[0]], _last[k[1]])
	var h := -bus.global_basis.z
	var by := wrapf(atan2(-h.x, -h.z) - float(_turn.yaw), -PI, PI)
	if absf(by) > 0.95:
		if float(_turn.left if by > 0.0 else _turn.right) > SIGNAL_FOR:
			wrong.emit(4, "Turned without signaling")
		if by > 0.0 and _turn.hold:
			wrong.emit(20, "Turned left when the officer was holding left turns")
		_turn = {}
	elif _turn.t > 14.0 or (_turn.t > 5.0 and bus.speed > 6.0):
		if _turn.red:
			wrong.emit(20, "Went through a red light")
		_turn = {}


## Whether a signal was given to one side a moment ago.
func signaled(side: int) -> bool:
	return _last[side] < SIGNAL_FOR
