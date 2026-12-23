class_name CrewCoach
extends Node
## The walk-through of a trade: works out the one next thing to do and why, from the state of things and
## what has been done. A trade extends it and lists the steps of the job in hand in `_make`, with `_add`.
## A step is {id, done, act, do, why, know, at}. `act` is [verb, what, more]: see `how`. `at` is a node or a
## place in the world for the mark.

var crew: Crew
var game: Game
## id: [title, what it teaches, kind of call]
var lessons := {}
## What gave each kind away, for the report.
var tells := {}
var on := false
var lesson := ""
var step := {}
var known: Array[String] = []
var _seen := {}
var _job := {}
var _plan: Array = []
var _t := 0.0


func _ready() -> void:
	on = GameState.walk


func turn(yes: bool) -> void:
	on = yes
	if lesson == "":
		GameState.walk = yes
		GameState.save_settings()
	refresh()
	game.hud._t = 0.0


func go_on() -> void:
	if on and not step.is_empty() and step.act[0] == "read":
		_seen[step.id] = true
		refresh()
		game.hud._t = 0.0


func saw(what: String) -> void:
	_seen[what] = true


func _process(delta: float) -> void:
	if not crew.mine():
		return
	var j := crew.active
	if not is_same(j, _job):
		_job = j
		_seen = {}
		known = []
		step = {}
		if j.is_empty():
			lesson = ""
			on = GameState.walk
	if j.is_empty() or not game.started:
		return
	_watch()
	_t -= delta
	if _t <= 0.0:
		_t = 0.15
		refresh()


## Every frame of a job: what has been seen or measured.
func _watch() -> void:
	pass


func refresh() -> void:
	step = {}
	known = []
	if not on or _job.is_empty() or crew.active.is_empty():
		return
	_plan = []
	_make()
	for q: Dictionary in _plan:
		if not q.done:
			step = q
			return
		if q.know != "":
			known.append(q.know)


## Lists the steps of the job in hand.
func _make() -> void:
	_add("report", false, ["report"], "All done. File the report.")


func _add(id: String, done: bool, act: Array, do: String, why := "", know := "", at: Variant = null) -> void:
	_plan.append({"id": id, "done": done, "act": act, "do": do, "why": why, "know": know, "at": at})


## Drives up, if they are not there yet.
## Whether the player is anywhere along a work zone: its signs stand a long way out, and that is not driving off.
func by_zone(z: ZoneSite) -> bool:
	if not is_instance_valid(z) or z.marks.is_empty():
		return false
	var q := z.measure(game.player.global_position)
	return absf(q[1]) < 40.0 and float(q[0]) > float(z.reach.x) - 60.0 and float(q[0]) < float(z.reach.y) + 60.0


## A word about a mark that is a long walk away.
func far_off(at: Vector3) -> String:
	var d := game.player.global_position.distance_to(at)
	return " It's about %d ft from here, so you can take the truck." % (roundi(d / 0.3048 / 50.0) * 50) if d > 70.0 and game.player.truck == null else ""


func _drive(near := 45.0) -> void:
	_add("drive", crew.far(_job) < near, ["drive"], "Drive to %s." % crew.spot(_job).name, "{map} shows the way. \"%s\" on the job page takes you straight there." % game.bikes.skip(), "", crew.spot(_job).at)


## Takes a part from the vehicle, unless it is in the bag or already fitted.
func _fetch(part: String, fitted := false, why := "") -> void:
	var n := Kit.low(part)
	if BikeBag.has(part) and not Kit.has(part):
		_add("get_" + part, fitted, ["bag"], "Take the %s out of the bike's supply bag." % n, why, "", game.bikes.bike)
		return
	_add("get_" + part, fitted or Kit.has(part), ["fetch"], "Take %s from the %s." % [("an " if n.left(1) in ["a", "e", "i", "o", "u"] else "a ") + n, crew.vehicle], why, "", _bins())


func _report(why := "") -> void:
	_add("report", false, ["report"], "All done. File the report.", why)


## The nearest place on the truck where parts are.
func _bins() -> Vector3:
	var near := Vector3.INF
	for q: Usable in game.truck.bins:
		if near == Vector3.INF or q.global_position.distance_to(game.player.global_position) < near.distance_to(game.player.global_position):
			near = q.global_position
	return near


## Where the step is in the world, or null.
func where() -> Variant:
	if step.is_empty():
		return null
	var at: Variant = step.get("at")
	if at is Vector3:
		return null if at == Vector3.INF else at
	return (at as Node3D).global_position if is_instance_valid(at) and at is Node3D and at.is_inside_tree() else null


## How it is done, in keys.
func how() -> String:
	if step.is_empty():
		return ""
	match step.act[0]:
		"read": return "{go_on}  continue"
		"use": return "Point at it, {use}"
		"hold": return "Point at it, hold {work}"
		"meter": return "{meter} for the %s, then point at it" % str(crew.tools[2]).to_lower()
		"second": return "{keys} for the %s, point at it, {use}" % str(crew.tools[1]).to_lower()
		"fetch": return "Point at the %s's doors, {use}" % crew.vehicle
		"bag": return "Point at the bike, hold {work}"
		"drive": return "{use} at the driver's door"
		"report": return "{tablet}"
	return str(step.act[1]) if step.act.size() > 1 else ""
