class_name PoliceDetails
extends Node3D
## Officers sent to junctions when no player is there to do it: a figure in the middle who runs it well by hand until
## the signal is back. The dispatcher sends one to a dark signal; anything else in the game may ask for one with `send`.
##
## With others playing, everybody sees the same officer. The computer that runs the streets there does the thinking.

const NEAR := 500.0
const CLEAR := 3.0                   # metres from the middle of a truck to an officer beside it

var game: Game
var list := {}                       # site id -> {officer, figure, site, t, own}


func _ready() -> void:
	set_process(false)


func send(s: SignalSite) -> bool:
	if s == null or Hybrid.is_one(s.d) or list.has(s.id) or game.main.traffic.officers.has(int(s.d.node)):
		return false
	_put(s, true)
	return true


func _put(s: SignalSite, own: bool) -> void:
	var o := Officer.at(game.main.traffic, s)
	o.start()
	list[s.id] = {"officer": o, "figure": null, "site": s, "t": 0.0, "own": own}
	set_process(true)


## The same for whatever signal stands at a place, if it is not running.
func send_to(at: Vector3) -> bool:
	for s in game.signals.corners:
		if s.at.distance_squared_to(at) < 900.0 and s.cab.mode != Cabinet.NORMAL:
			return send(s)
	return false


func recall_from(at: Vector3) -> void:
	for q: Dictionary in list.values():
		if q.site.at.distance_squared_to(at) < 900.0:
			recall(q.site)


func recall(s: SignalSite) -> void:
	if s == null or not list.has(s.id):
		return
	var q: Dictionary = list[s.id]
	q.officer.stop()
	if is_instance_valid(q.figure):
		q.figure.queue_free()
	list.erase(s.id)
	set_process(not list.is_empty())


# ---------------------------------------------------------------- for the others

func words() -> Dictionary:
	var out := {}
	for id: int in list:
		out[id] = Array(list[id].officer.says)
	return out


func fits(id: Variant, v: Variant) -> bool:
	return id is int and (v == null or v is Array and v.size() <= 8 and v.all(func(w: Variant) -> bool: return w is String and w in ["", Officer.STOP, Officer.GO, Officer.HOLD]))


func hear(id: Variant, v: Variant) -> void:
	if not id is int:
		return
	var s: SignalSite = null
	for q in game.signals.sites:
		if q.id == id:
			s = q
	if s == null:
		return
	if v == null:
		recall(s)
	elif v is Array and v.size() == s.approaches.size() and v.all(func(w: Variant) -> bool: return w in ["", Officer.STOP, Officer.GO, Officer.HOLD]):
		if not list.has(id):
			_put(s, false)
		var o: Officer = list[id].officer
		for i in v.size():
			if o.says[i] != v[i]:
				o.tell(i, v[i])


func _process(delta: float) -> void:
	var t: Traffic = game.main.traffic
	for id: int in list.keys():
		var q: Dictionary = list[id]
		var s: SignalSite = q.site
		var far := s.at.distance_to(t.focus)
		q.officer.night = GameState.night > 0.35
		# Whoever runs the streets there gives the words; for the others the figure only repeats them.
		q.officer.brain = not t.led and far < NEAR
		if t.led:
			q.officer.look_on(delta)
		# The signal has run by itself for a while: the officer waves and goes.
		q.t = q.t + delta if s.cab.mode == Cabinet.NORMAL and (q.own or far < NEAR) else 0.0
		if q.t > 12.0:
			recall(s)
			continue
		var close := far < 260.0
		if close and not is_instance_valid(q.figure):
			var y: float = game.main.world.ground(s.at, -99.0)
			if y > -90.0:
				var f := PoliceFigure.make("traffic", s.id * 31 + 7)
				f.officer = q.officer
				add_child(f)
				f.global_position = Vector3(s.at.x, y, s.at.z)
				q.figure = f
		elif not close and is_instance_valid(q.figure):
			q.figure.queue_free()
			q.figure = null
		if is_instance_valid(q.figure):
			_step_aside(q.figure, s, delta)


## A truck with its bucket up stands in the junction itself: whoever directs traffic there makes room for it.
func _step_aside(f: PoliceFigure, s: SignalSite, delta: float) -> void:
	var to := s.at
	for q: Array in game.seen._trucks():
		var off: Vector3 = (s.at - q[0]) * Vector3(1, 0, 1)
		var way := ((q[2] as Vector3) * Vector3(1, 0, 1)).normalized()
		var side := way.cross(Vector3.UP)
		var over: float = off.dot(side)
		if absf(off.dot(way)) < 6.0 and absf(over) < CLEAR:
			to += side * ((CLEAR if over >= 0.0 else -CLEAR) - over)
	var step := (to - f.global_position) * Vector3(1, 0, 1)
	if step.length() > 0.05:
		f.global_position += step.limit_length(1.4 * delta)
		f.global_position.y = game.main.world.ground(f.global_position, f.global_position.y, f.global_position.y + 1.2)
