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
var _by := {}                        # the places they have come to: see `away`
var _picked := {}                    # what `nearest` chose last

const SLACK := 1.35                  # who has arrived is there until they are this much farther off again
const NEARER := 0.7                  # another is only chosen when it is at least this much nearer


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
		_by = {}
		_picked = {}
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


## Whether they are still on the way to somewhere: farther from it than this, and once there, a good bit farther. Without the
## difference the step, and the mark with it, would change at every few feet along the line. `key` is for the place.
func away(line: float, key := "work", far := -1.0) -> bool:
	_by[key] = (crew.far(_job) if far < 0.0 else far) <= line * (SLACK if _by.get(key, false) else 1.0)
	return not _by[key]


## The nearest of these nodes, or null. The choice stays until that one is gone from the list or another is a good deal
## nearer, so that the mark doesn't swing between two.
func nearest(key: String, all: Array) -> Node3D:
	var me := game.player.global_position
	var best: Node3D = null
	for n: Node3D in all:
		if best == null or n.global_position.distance_squared_to(me) < best.global_position.distance_squared_to(me):
			best = n
	var had: Variant = _picked.get(key)
	if best != null and is_instance_valid(had) and had in all and best.global_position.distance_to(me) > (had as Node3D).global_position.distance_to(me) * NEARER:
		return had
	_picked[key] = best
	return best


## Whether the player is anywhere along a work zone: its signs stand a long way out, and that is not driving off.
func by_zone(z: ZoneSite) -> bool:
	if not is_instance_valid(z) or z.marks.is_empty():
		return false
	var q := z.measure(game.player.global_position)
	var k := SLACK if _by.get("zone", false) else 1.0
	_by.zone = absf(q[1]) < 40.0 * k and float(q[0]) > float(z.reach.x) - 60.0 * k and float(q[0]) < float(z.reach.y) + 60.0 * k
	return _by.zone


## A word about a mark that is a long walk away.
func far_off(at: Vector3) -> String:
	var d := game.player.global_position.distance_to(at)
	return " It's about %d ft from here, so you can take the truck." % (roundi(d / 0.3048 / 50.0) * 50) if d > 70.0 and game.player.truck == null else ""


## Drives up, if they are not there yet.
func _drive(near := 45.0) -> void:
	_add("drive", not away(near, "drive"), ["drive"], "Drive to %s." % crew.spot(_job).name, "{map} shows the way. \"%s\" on the Jobs page takes you straight there." % game.bikes.skip(), "", crew.spot(_job).at)


## Takes a part from the vehicle, unless it is in the bag or already fitted.
func _fetch(part: String, fitted := false, why := "") -> void:
	var n := Kit.low(part)
	if BikeBag.has(part) and not Kit.has(part):
		_add("get_" + part, fitted, ["bag"], "Take the %s out of the bike's supply bag." % n, why, "", game.bikes.bike)
		return
	_add("get_" + part, fitted or Kit.has(part), ["fetch"], "Take %s from the %s." % [Kit.an(n), crew.vehicle], why, "", _bins())


func _report(why := "") -> void:
	_add("report", false, ["report"], "All done. File the report.", why)


## The nearest place on the truck where parts are.
func _bins() -> Vector3:
	var n := nearest("bins", game.truck.bins)
	return n.global_position if n else Vector3.INF


## Where the step is in the world, or null. One that has no place of its own but is done at the work, such as getting out of
## the truck, points at the work until they are close to it.
func where() -> Variant:
	if step.is_empty():
		return null
	var at: Variant = _place_of_step()
	return at if at != null else _toward_work()


func _place_of_step() -> Variant:
	var at: Variant = step.get("at")
	if at is Vector3:
		return null if at == Vector3.INF else at
	return (at as Node3D).global_position if is_instance_valid(at) and at is Node3D and at.is_inside_tree() else null


func _toward_work() -> Variant:
	if step.act[0] == "report" or step.id == "back":      # done there
		return null
	var to := _work()
	# What is done on the tablet or by waiting is as good from the truck.
	var there: bool = step.act[0] in ["press", "drive", "go", "follow", "walk"] and not "{tablet}" in str(step.act)
	if to == Vector3.INF or not away(8.0 if there else 25.0, "mark", game.player.global_position.distance_to(to)):
		return null
	return to


## Where the work is, for a step that doesn't say. A trade whose job leads along a route has no such place.
func _work() -> Vector3:
	return Vector3.INF if crew.id in Minimap.FAR_JOBS else crew.spot(_job).at + Vector3(0, 1.0, 0)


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
