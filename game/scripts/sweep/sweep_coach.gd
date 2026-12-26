class_name SweepCoach
extends CrewCoach
## The walk-through for the street sweeper: fill the tank, drive to the next curb, set the levers, go along it, and tip the
## hopper out in the yard.

const LESSONS := {
	"sw_route": ["Sweep a street", "Broom, head, fan and water, then along the curb and around the cars that didn't move.", "route"],
	"sw_leaves": ["Leaf season", "A hopper fills fast. Learn when to go back and tip it out.", "leaves"],
}


func _init() -> void:
	lessons = LESSONS


func sweep() -> SweepCrew:
	return crew as SweepCrew


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"lever": return "%s  in the cab" % Keys.title(SweeperTruck.KEYS.filter(func(k: Array) -> bool: return k[1] == step.act[1])[0][0])
			"follow": return "Drive along it, both hands on the wheel"
	return super()


## A lever of the cab, unless it is where it should be. True when nothing is left to do about it.
func _lever(what: String, ready: bool, do: String, why := "") -> bool:
	if ready:
		return true
	_add("lever_" + what, false, ["lever", what], do, why)
	return false


func _seated() -> bool:
	if sweep().truck.driver:
		return true
	_add("in", false, ["use"], "Get in the sweeper.", "", "", sweep().truck.to_global(Vector3(-1.10, 1.55, -2.02)))
	return false


func _on_foot() -> bool:
	if sweep().truck.driver == null:
		return true
	_add("out", false, ["press", "{use}  get out"], "Stop and get out.")
	return false


func _make() -> void:
	var c := sweep()
	var t := c.truck
	if c.route == null:
		return
	var q := c.todo()
	var j: Dictionary = q[1]
	# While it is in the yard anyway, it goes out with an empty hopper and enough water.
	if t._lean > 0.02 or t.tip:
		_tip()
		return
	if q[0] == "tip" or c.in_yard() and t.load_ > 2.0:
		_tip()
		return
	if q[0] == "water" or c.in_yard() and not j.is_empty() and t.tank < minf(_need(), SweeperTruck.TANK - 1.0):
		_water()
		return
	if q[0] == "":
		_finish()
		return
	var at := c.route.nearest(j, t.global_position)
	var from: Vector3 = c.route.along(j, 0.0)[0]
	var to := t.to_local(from)
	# On it, or just short of it and pointed at it.
	var here: bool = (at[1] < 3.2 or to.z < 0.0 and to.z > -16.0 and absf(to.x) < 2.5) and (-t.global_basis.z).dot(at[2]) > 0.7
	if not here:
		if t.driver == null and t.global_position.distance_to(from) > 60.0:
			_add("drive", false, ["drive"], "Drive to %s." % j.name, "{map} shows which curbs are left. \"%s\" on the job page puts you at the start of the next one." % game.bikes.skip(), "", from)
			return
		if not _seated():
			return
		if not _lever("brooms", not t.brooms, "Lift the brooms to drive there."):
			return
		if not _lever("head", not t.head, "Lift the pickup head."):
			return
		_add("line", false, ["follow"], "Line up at the start of this curb, going the way traffic goes.", "The curb goes on your right, where the big broom is.", "", from)
		return
	if not _seated():
		return
	if not _lever("brooms", t.brooms, "Put the brooms down.", "They dig the dirt out of the gutter."):
		return
	if not _lever("head", t.head, "Lower the pickup head.", "It runs right on the road, as wide as the truck."):
		return
	if not _lever("fan", t.fan, "Turn on the fan.", "It pulls everything up into the hopper."):
		return
	if not c.raining() and not _lever("water", t.water, "Turn on the water.", "It keeps the dust down."):
		return
	var next := c.route.along(j, at[0] + 9.0)
	var parked: bool = Array(c.route.curb(j).stays).any(func(s: float) -> bool:
		var d: float = (s - c.route.curb(j).s0 if int(j.side) == 0 else c.route.curb(j).s1 - s) - at[0]
		return d > -4.0 and d < 30.0)
	_add("follow", false, ["follow"], "Ease out around the parked car, then come back to the curb." if parked else "Follow the curb at 5 to 10 mph.", "Somebody didn't move for sweeping day. Leave what's under it." if parked else "Stay about a foot and a half off it. Any faster and you leave a trail.", "", next[0])


## Gallons for what is left, with some over.
func _need() -> float:
	var c := sweep()
	var m := 0.0
	for j: Dictionary in c.route.jobs:
		if c.route.left(j):
			m += c.route.length(j)
	return minf(m * SweeperTruck.DRINKS * 1.15, 150.0)


func _levers_off(why := "") -> bool:
	var t := sweep().truck
	return _lever("water", not t.water, "Turn off the water.") and _lever("fan", not t.fan, "Turn off the fan.") and _lever("brooms", not t.brooms, "Lift the brooms.", why) and _lever("head", not t.head, "Lift the pickup head.")


func _tip() -> void:
	var c := sweep()
	var t := c.truck
	if t._lean > 0.02 or t.tip:
		if t.load_ > 0.0 and t.tip:
			_add("pouring", false, ["wait", "Wait"], "Wait while it empties.")
			return
		if not _seated():
			return
		if not _lever("tip", not t.tip, "Lower the hopper."):
			return
		_add("lowering", false, ["wait", "Wait"], "Wait until the hopper is all the way down.", "Never drive with it up. It catches wires and tips the truck over.")
		return
	if not _seated():
		return
	if not _levers_off("They don't like being dragged across town."):
		return
	if not c.in_yard():
		_add("yard", false, ["follow"], "Drive back to the yard and stop beside the water pipe.", "\"Back to the yard\" on the job page takes you there.", "", c.dock()[0])
		return
	_lever("tip", false, "Raise the hopper.", "The door at the back opens by itself. Check your mirrors first.")


func _water() -> void:
	var c := sweep()
	if not c.in_yard():
		_add("yard", false, ["follow"], "Drive back to the yard for water.", "\"Back to the yard\" on the job page takes you there.", "", c.dock()[0])
		return
	if not _on_foot():
		return
	_add("tap", c.filling, ["use"], "Turn on the water at the pipe.", "This street takes about %d gallons." % roundi(_need()), "", c._pipe.to_global(Vector3(0, 1.1, 0.15)))
	_add("pour", false, ["wait", "Wait"], "Wait while the tank fills.")


func _finish() -> void:
	if not sweep().truck.stowed():
		if not _seated() or not _levers_off():
			return
	_report("The gutters are clean and the pile stays in the yard.")
