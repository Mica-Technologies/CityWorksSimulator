class_name PoliceDetails
extends Node3D
## Officers sent to junctions when no player is there to do it: a figure in the middle who runs it well by hand until
## the signal is back. The dispatcher sends one to a dark signal; anything else in the game may ask for one with `send`.

var game: Game
var list := {}                       # site id -> {officer, figure, site, t}


func _ready() -> void:
	set_process(false)


func send(s: SignalSite) -> bool:
	if s == null or list.has(s.id) or game.main.traffic.led or game.main.traffic.officers.has(int(s.d.node)):
		return false
	var o := Officer.at(game.main.traffic, s)
	o.brain = true
	o.start()
	list[s.id] = {"officer": o, "figure": null, "site": s, "t": 0.0}
	set_process(true)
	return true


## The same for whatever signal stands at a place, if it is not running.
func send_to(at: Vector3) -> bool:
	for s in game.signals.sites:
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


func _process(delta: float) -> void:
	for id: int in list.keys():
		var q: Dictionary = list[id]
		var s: SignalSite = q.site
		q.officer.night = GameState.night > 0.35
		# The signal has run by itself for a while: the officer waves and goes.
		q.t = q.t + delta if s.cab.mode == Cabinet.NORMAL else 0.0
		if q.t > 12.0:
			recall(s)
			continue
		var close: bool = s.at.distance_to(game.main.traffic.focus) < 260.0
		if close and not is_instance_valid(q.figure):
			var y: float = game.main.world.ground(s.at, -99.0)
			if y > -90.0:
				var f := PoliceFigure.make("police", s.id * 31 + 7)
				f.officer = q.officer
				add_child(f)
				f.global_position = Vector3(s.at.x, y, s.at.z)
				q.figure = f
		elif not close and is_instance_valid(q.figure):
			q.figure.queue_free()
			q.figure = null
