class_name SnowCoach
extends CrewCoach
## The walk-through for snow and ice: load, drive to the next lane on the sheet, set the levers, and go along it.

const LESSONS := {
	"sn_plow": ["Plow and salt a street", "Load at the shed, work from the middle out, and salt behind the blade.", "priority"],
	"sn_hydrant": ["Dig out a hydrant", "Three feet clear and a path to the street.", "hydrant"],
	"sn_brine": ["Brine before a storm", "Get ahead of the snow while the road is dry.", "brine"],
	"sn_hill": ["Ice on a hill", "Go easy, and salt all the way down.", "hill"],
	"sn_storm": ["Your first storm", "A route sheet, in order, while it is still snowing.", "storm"],
}


func _init() -> void:
	lessons = LESSONS


func snow() -> SnowCrew:
	return crew as SnowCrew


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"lever": return "%s  in the cab" % OS.get_keycode_string(PlowTruck.KEYS.filter(func(k: Array) -> bool: return k[1] == step.act[1])[0][0])
			"follow": return "Drive along it, both hands on the wheel"
	return super()


## A lever of the cab, unless it is where it should be. True when nothing is left to do about it.
func _lever(what: String, ready: bool, do: String, why := "") -> bool:
	if ready:
		return true
	_add("lever_" + what, false, ["lever", what], do, why)
	return false


## The setting of the spreader for this cold.
func right() -> int:
	var ok := SnowField.right_rate(game.winter.temp)
	for i in PlowTruck.RATES.size():
		if float(PlowTruck.RATES[i]) >= ok[0]:
			return i
	return PlowTruck.RATES.size() - 1


func _seated() -> bool:
	if snow().truck.driver:
		return true
	_add("in", false, ["use"], "Get in the truck.", "", "", snow().truck.to_global(Vector3(-1.10, 1.55, -2.02)))
	return false


func _on_foot() -> bool:
	if snow().truck.driver == null:
		return true
	_add("out", false, ["press", "{use}  get out"], "Stop and get out.")
	return false


func _make() -> void:
	var c := snow()
	var t := c.truck
	if c.active.kind == "hydrant":
		_hydrant()
		return
	if c.route == null:
		return
	var brine: bool = c.active.kind == "brine"
	if c.short() != "" or c.truck_in_place() and (t.tank < 100.0 if brine else t.hopper < _need()) and not c.ready_to_close():
		_fill(brine)
		return
	var q := c.todo()
	var what: String = q[0]
	var j: Dictionary = q[1]
	if what == "":
		_finish()
		return
	if not brine and t.load_ == "salt" and not _seated():
		return
	var at := c.route.nearest(j, t.global_position)
	var from: Vector3 = c.route.start(j)[0]
	var to := t.to_local(from)
	# On it, or just short of it and pointed at it.
	var here: bool = (at[1] < 4.0 or to.z < 0.0 and to.z > -16.0 and absf(to.x) < 2.5) and (-t.global_basis.z).dot(at[2]) > 0.7
	if not here:
		if t.driver == null and t.global_position.distance_to(from) > 60.0:
			_add("drive", false, ["drive"], "Drive to %s." % j.name, "{map} shows your streets. \"%s\" on the job page puts you at the start of the lane." % game.bikes.skip(), "", from)
			return
		if not _seated():
			return
		_add("line", false, ["follow"], "Line up at the start of this lane, going the way traffic goes.", "Lanes next to the middle come first: every pass moves the snow toward the curb.", "", from)
		return
	if not _seated():
		return
	if brine:
		if not _lever("brine", t.brining, "Turn the brine on.", "It dries on the road and keeps the snow from sticking."):
			return
	else:
		if what == "plow":
			if not _lever("blade", t.blade != "up", "Put the blade down.", "Set to float, it follows the road by itself."):
				return
			if not _lever("right", t.angle > 0, "Turn the blade to the right.", "Snow goes to the curb, never into the oncoming lane."):
				return
		elif not _lever("blade", t.blade == "up", "Raise the blade.", "This lane only needs salt."):
			return
		if c.route.left(j, "treat"):
			if not _lever("rate", t.rate == right(), "Set the spreader to %d pounds." % PlowTruck.RATES[right()], "At %d°F that is what it takes." % roundi(game.winter.temp)):
				return
			if not _lever("wide", not t.two, "Set the spreader to one lane.", "You'll come back along the other side."):
				return
			if not _lever("spread", t.spreading, "Turn the spreader on.", "It throws behind the blade, so one pass does both."):
				return
		elif not _lever("spread", not t.spreading, "Turn the spreader off.", "This lane has enough salt."):
			return
	var next := c.route.along(j, at[0] + 14.0)
	_add("follow", false, ["follow"], "Drive along the lane at %s." % ("20 to 30 mph" if c.active.kind != "hill" else "about 15 mph"), "Slow down early: the brakes do much less on snow." if not brine else "Thirty is plenty.", "", next[0])


## Pounds of salt for what is left of the sheet, with some over.
func _need() -> float:
	var c := snow()
	var m := 0.0
	for j: Dictionary in c.route.jobs:
		if c.route.left(j, "treat"):
			m += c.route.length(j) / 1609.0
	return clampf(m * PlowTruck.RATES[right()] * 1.3, 0.0 if m <= 0.0 else 500.0, PlowTruck.HOPPER - 100.0)


func _fill(brine: bool) -> void:
	var c := snow()
	if not c.truck_in_place():
		_add("shed", false, ["follow"], "Drive to the salt shed and stop beside the loader.", "\"Back to the salt shed\" on the job page takes you there.", "", c.dock()[0])
		return
	if not _on_foot():
		return
	if brine:
		_add("tank", c.filling, ["use"], "Open the valve on the brine tank.", "Salt water, 23 percent.", "", c._tank.global_position + Vector3(0, 0.95, 0) + c._tank.global_basis * Vector3(0, 0, -1.1))
		_add("pour", false, ["wait", "Wait"], "Wait while the tanks fill.")
		return
	_add("load", c.queued > 0 or c._loading, ["use"], "Start the loader.", "Four buckets fill the hopper.", "", c._loader.global_position + Vector3(0, 1.3, 0))
	_add("pour", false, ["wait", "Wait"], "Wait while the loader fills the hopper.", "You have %s lb. This job takes about %s." % [Hud.money(c.truck.hopper), Hud.money(_need())])


func _finish() -> void:
	var t := snow().truck
	if not t.stowed():
		if not _seated():
			return
		if not _lever("spread", not t.spreading, "Turn the spreader off."):
			return
		if not _lever("brine", not t.brining, "Turn the brine off."):
			return
		if not _lever("blade", t.blade == "up", "Raise the blade."):
			return
		if not _lever("scraper", not t.scraper, "Raise the scraper."):
			return
		if not _lever("wing", not t.wing, "Fold the wing in."):
			return
	_report("The street is open again.")


func _hydrant() -> void:
	var c := snow()
	if crew.far(_job) > 30.0 or not c.at_job:
		_drive(30.0)
		if c.at_job:
			return
		_add("wait", false, ["wait", "Wait"], "Look around for the hydrant.")
		return
	if not _on_foot():
		return
	var side := c.truck.to_global(Vector3(1.16, 1.62, 0.75))
	var left: bool = c.active.info.bites.any(func(n: int) -> bool: return n > 0)
	if left:
		_add("get_shovel", c.shovel, ["use"], "Take the shovel off the truck.", "It hangs on the right side, away from traffic.", "", side)
		for k in 2:
			_add("dig%d" % k, int(c.active.info.bites[k]) <= 0, ["hold"], "Dig out the hydrant." if k == 0 else "Cut a path to the street.", "Firefighters need three feet clear all the way around." if k == 0 else "They bring the hose in from the street.", "", c.things.get("dig%d" % k))
		return
	_add("put_shovel", not c.shovel, ["use"], "Hang the shovel back on the truck.", "", "", side)
	_report("They can find it now.")
