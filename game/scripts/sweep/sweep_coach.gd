class_name SweepCoach
extends CrewCoach
## The walk-through for the street sweeper: fill the tank, drive to the next curb, set the levers, go along it, and tip the
## hopper out in the yard.

const LESSONS := {
	"sw_route": ["Sweep a street", "Broom, head, fan and water, then along the curb and around the cars that didn't move.", "route"],
	"sw_leaves": ["Leaf season", "A hopper fills fast. Learn when to go back and tip it out.", "leaves"],
	"sw_curve": ["After the storm", "Sand on a curve is like marbles. Clear it, both sides.", "curve"],
	"sw_bikes": ["Room for bikes", "The small sweeper, a narrow lane, and glass nobody wants to ride over.", "bikes"],
	"sw_plaza": ["After the fair", "No curb to follow here. Up one row and down the next.", "plaza"],
	"sw_spill": ["Oil on the road", "Soak it up with granules, then vacuum it with the hand hose.", "spill"],
	"sw_drains": ["Open the drains", "Rake a grate clear in the rain and see the water go down.", "drains"],
	"sw_inlets": ["Before the storm", "Look into the drains while it's still dry, and empty the ones that are full.", "inlets"],
	"sw_service": ["A rainy day", "Wash out the hopper, change the brooms and the filter, and use the safety prop.", "service"],
	"sw_pretrip": ["Once around the truck", "Seven things to look at before a sweeper goes out.", "pretrip"],
	"sw_flood": ["A street under water", "Close both ends, let the water out, clean up the mud, open it again.", "flood"],
}


var _lined := ""    # the curb the sweeper last stood lined up for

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
	_add("in", false, ["use"], "Get in the %s." % sweep().truck.called(), "", "", sweep().truck.to_global(sweep().truck.door(-1.0)))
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
	if c.yard.on():
		_yard_work(c, c.yard)
		return
	if c.storm.on() and c.storm.stage() not in ["", "sweep"]:
		_storm(c, c.storm)
		return
	if c.storm.on() and c.storm.held != "":
		_hang_up(c.storm)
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
	if q[0] == "hydrant":
		_hydrant(c, c.hydrant)
		return
	if q[0] == "water" or c.in_yard() and not j.is_empty() and t.tank < minf(_need(), t.cask - 1.0) and not c.damp():
		_water()
		return
	if q[0] == "":
		_finish()
		return
	var at := c.route.nearest(j, t.global_position)
	var from: Vector3 = c.route.along(j, 0.0)[0]
	var to := t.to_local(from)
	# On it, or just short of it and pointed at it.
	# Once lined up, a little farther back still counts, so the step doesn't flip at the edge.
	var reach := 20.0 if _lined == str(j.name) else 16.0
	var here: bool = (at[1] < 3.2 or to.z < 0.0 and to.z > -reach and absf(to.x) < 2.5) and (-t.global_basis.z).dot(at[2]) > 0.7
	_lined = str(j.name) if here else ""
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
		if c.active.kind == "plaza":
			_add("line", false, ["follow"], "Line up at the start of this row.", "The rows run the long way, so there's less turning.", "", from)
		elif c.active.kind == "alley":
			_add("line", false, ["follow"], "Line up along this side of the alley.", "One side up, the other side back.", "", from)
		elif c.active.kind == "bikes":
			_add("line", false, ["follow"], "Line up with the bike lane, going the way traffic goes.", "It's tight in there, so be straight before you go in.", "", from)
		else:
			_add("line", false, ["follow"], "Line up at the start of this curb, going the way traffic goes.", "The curb goes on your right, where the big broom is.", "", from)
		return
	if not _seated():
		return
	var small := t is CompactTruck
	if not _lever("brooms", t.brooms, "Put the brooms down.", "They pull everything in toward the middle." if small else "They dig the dirt out of the gutter."):
		return
	if not _lever("head", t.head, "Lower the pickup head.", "It runs right on the ground, between the wheels." if small else "It runs right on the road, as wide as the truck."):
		return
	if not _lever("fan", t.fan, "Turn on the fan.", "It pulls everything up into the hopper."):
		return
	if not c.damp() and not _lever("water", t.water, "Turn on the water.", "It keeps the dust down."):
		return
	var next := c.route.along(j, at[0] + (5.0 if small else 9.0))
	if small:
		_add("follow", false, ["follow"], {"plaza": "Follow the row at 5 to 7 mph.", "alley": "Follow this side at 5 to 7 mph."}.get(c.active.kind, "Follow the bike lane at 5 to 7 mph."), {"plaza": "Overlap the last row a little, so nothing is left between them."}.get(c.active.kind, "Stay about a foot off the edge. Both brooms reach past the wheels."), "", next[0])
		return
	var parked: bool = Array(c.route.curb(j).stays).any(func(s: float) -> bool:
		var d: float = (s - c.route.curb(j).s0 if int(j.side) == 0 else c.route.curb(j).s1 - s) - at[0]
		return d > -4.0 and d < 30.0)
	_add("follow", false, ["follow"], "Ease out around the parked car, then come back to the curb." if parked else "Follow the curb at 5 to 10 mph.", "Somebody didn't move for sweeping day. Leave what's under it." if parked else "Stay about a foot and a half off it. Any faster and you leave a trail.", "", next[0])


## Work on foot. The truck stands by it with its lights on.
func _storm(c: SweepCrew, s: StormWork) -> void:
	var t := c.truck
	if not s.build():
		_add("drive", false, ["drive"], "Drive to %s." % c.active.spot, "", "", s.stand()[0])
		return
	match s.stage():
		"close", "open": _closure(c, s)
		"drains": _drain(c, s)
		"spread":
			if not _beside(c, s, c.active.at, "Stop just short of the spill.", "The sweeper keeps traffic off you while you're out there."):
				return
			if not _fetch_tool(s, "sack", "Take a sack of granules.", "They lie on the right side, under the hand hose."):
				return
			_add("spread", false, ["hold"], "Shake granules over the oil until it's covered.", "They soak it up, and people can brake on them.", "", s._n.get("spill"))
		"soak": _add("soak", false, ["wait", "Wait"], "Give it a minute to soak in.", "Too soon and the oil stays on the road.")
		"suck":
			if not _beside(c, s, c.active.at, "Bring the sweeper closer.") or not _fetch_tool(s, "hose", "Take the hand hose.", "It hangs on the right side. The fan starts by itself."):
				return
			_add("suck", false, ["hold"], "Vacuum up the granules.", "Never wash oil down a drain. Nothing cleans it on the way, and it ends up wherever the rain does.", "", s._n.get("spill"))


## The truck near enough, and the player out of it.
func _beside(c: SweepCrew, s: StormWork, at: Vector3, do: String, why := "") -> bool:
	var t := c.truck
	var to: Vector3 = s.stand()[0]
	if Vector2(t.global_position.x - at.x, t.global_position.z - at.z).length() > StormWork.REACH:
		if t.driver == null and t.global_position.distance_to(to) > 60.0:
			_add("drive", false, ["drive"], "Drive to %s." % c.active.spot, "\"%s\" on the job page takes you there." % game.bikes.skip(), "", to)
			return false
		if not _seated():
			return false
		_add("stand", false, ["follow"], do, why, "", to)
		return false
	return _on_foot()


func _fetch_tool(s: StormWork, k: String, do: String, why := "") -> bool:
	if s.held == k:
		return true
	_add("get_" + k, false, ["use"], do, why, "", s.crew.truck.to_global(s.crew.truck.hooks()[k][0]))
	return false


func _back_words(s: StormWork) -> String:
	if s.held == "hose":
		return "Send the boom back at the panel." if s.crew.truck is VacTruck else "Hang the hose up."
	return "Put the %s back on the %s." % [s.crew.truck.tool_name(s.held), s.crew.truck.called()]


func _hang_up(s: StormWork) -> void:
	_add("back_" + s.held, false, ["use"], _back_words(s), "The fan stops when it's on its hook." if s.held == "hose" and not s.crew.truck is VacTruck else "", "", s.crew.truck.to_global(s.crew.truck.hooks()[s.held][0]))


func _drain(c: SweepCrew, s: StormWork) -> void:
	var i := s.at_drain()
	var d: Dictionary = s.info().drains[i]
	var flood: bool = c.active.kind == "flood"
	var vac := c.truck as VacTruck
	if c.truck.load_ + StormWork.BITE > c.truck.room or c.truck.tip or c.truck._lean > 0.02:
		_tip()
		return
	if vac and int(d.get("pipe", 0)) > 0 and (vac.tank < VacTruck.JET or c.filling):
		_water()
		return
	if not _beside(c, s, c.active.drains[i].at, "Pull up just short of the drain.", "Water is standing over it." if flood else "The truck keeps traffic off you while you're out there."):
		return
	if int(d.rake) > 0:
		if _fetch_tool(s, "rake", "Take the rake.", "It hangs on the right side, away from traffic."):
			_add("rake", false, ["hold"], "Rake the leaves off the grate.", "The first hard rain would wash all of it onto the drain." if c.active.kind == "inlets" else "The drain is fine. It just can't breathe.", "", s._n.get("drain%d" % i))
		return
	if int(d.get("look", 0)) > 0:
		_add("look", false, ["hold"], "Look down into the basin.", "A clear grate doesn't help when the basin under it is full.", "", s._n.get("drain%d" % i))
		return
	if int(d.muck) > 0:
		if _fetch_tool(s, "hose", "Take the suction tube at the panel on the right side." if vac else "Take the hand hose.", "The boom swings out and follows you, and the blower starts." if vac else "The grate is clear and the water still stands, so the basin is full of sand."):
			_add("muck", false, ["hold"], "Hold the %s in the basin until it's empty." % ("tube" if vac else "hose"), "", "", s._n.get("drain%d" % i))
		return
	if int(d.get("pipe", 0)) > 0:
		if _fetch_tool(s, "jet", "Take the jetting hose off the reel at the front bumper.", "The water still stands, so the pipe behind the basin is blocked."):
			_add("jet", false, ["hold"], "Feed the hose up the pipe until it breaks through.", "The nozzle pulls itself along, and the water washes the sand back to you.", "", s._n.get("drain%d" % i))
		return
	if int(d.pile) > 0:
		if _fetch_tool(s, "hose", "Take the suction tube at the panel on the right side." if vac else "Take the hand hose.", "What you raked off would wash right back."):
			_add("pile", false, ["hold"], "Vacuum up the leaves.", "", "", s._n.get("suck%d" % i))
		return
	_add("falls", false, ["wait", "Wait"], "Wait while the water runs off.")


func _closure(c: SweepCrew, s: StormWork) -> void:
	var i := s.next_item()
	if i < 0:
		return
	var q: Dictionary = c.active.items[i]
	if s.held in ["rake", "hose", "sack"]:
		_hang_up(s)
		return
	if s.item >= 0:
		_add("set_%s" % q.k, false, ["use"], "Set it up on the ring." if q.k != "ahead" else "Set the sign up on the ring, facing the drivers.", "" if q.k != "ahead" else "They have to know before they get here.", "", s._n.get("spot%d" % i))
		return
	var at: Vector3 = q.at if s.info().up[i] else q.home
	if away(75.0, "end%d" % i, game.player.global_position.distance_to(at)):
		if c.truck.driver == null and c.truck.global_position.distance_to(at) > 75.0:
			_add("drive", false, ["drive"], "Drive to %s." % c.active.spot, "\"%s\" on the job page takes you there." % game.bikes.skip(), "", at)
			return
		_add("end", false, ["follow"], "Now the other end of the street.", "Go around the block, or let the job page take you. Never drive through the water." if s.stage() == "close" else "\"To the other end of the street\" on the job page takes you there.", "", at)
		return
	if c.truck.driver and not _levers_off("You're done sweeping here."):
		return
	if not _on_foot():
		return
	if s.stage() == "close":
		_add("take_%s" % q.k, false, ["use"], "Take the sign from the side of the road." if q.k == "ahead" else "Take a barricade from the side of the road.", "They were dropped off here before the storm." if q.k == "ahead" else "One on each side, so nobody can squeeze by.", "", s._n.get("grab%d" % i))
	else:
		_add("down_%s" % q.k, false, ["use"], "Take the sign down." if q.k == "ahead" else "Move the barricade back to the side of the road.", "The street is clean. Let people through.", "", s._n.get("grab%d" % i))


## Gallons for what is left, with some over.
func _need() -> float:
	var c := sweep()
	var m := 0.0
	for j: Dictionary in c.route.jobs:
		if c.route.left(j):
			m += c.route.length(j)
	return minf(m * sweep().truck.sip * 1.15, minf(150.0, sweep().truck.cask * 0.9))


func _levers_off(why := "") -> bool:
	var t := sweep().truck
	if t is VacTruck:
		return _lever("fan", not t.fan, "Turn off the blower.")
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
		if not _lever("tip", not t.tip, "Lower the tank." if t is VacTruck else "Lower the hopper."):
			return
		_add("lowering", false, ["wait", "Wait"], "Wait until the %s is all the way down." % ("tank" if t is VacTruck else "hopper"), "Never drive with it up. It catches wires and tips the truck over.")
		return
	if not _seated():
		return
	if not _levers_off("They don't like being dragged across town."):
		return
	if not c.in_yard():
		_add("yard", false, ["follow"], "Drive back to the yard and stop beside the water pipe.", "\"Back to the yard\" on the job page takes you there.", "", c.dock()[0])
		return
	_lever("tip", false, "Raise the tank." if t is VacTruck else "Raise the hopper.", "The door at the back opens by itself. Check your mirrors first.")


func _water() -> void:
	var c := sweep()
	if not c.in_yard():
		_add("yard", false, ["follow"], "Drive back to the yard for water.", "Or choose \"Call for a hydrant\" on the job page, and a water crew opens one near you.", "", c.dock()[0])
		return
	if not _on_foot():
		return
	_add("tap", c.filling, ["use"], "Turn on the water at the pipe.", "This street takes about %d gallons." % roundi(_need()) if not c.truck is VacTruck else "The jetting hose uses about a hundred gallons on a pipe.", "", c._pipe.to_global(Vector3(0, 1.1, 0.15)))
	_add("pour", false, ["wait", "Wait"], "Wait while the tank fills.")


## A water crew opens a hydrant for the sweeper.
func _hydrant(c: SweepCrew, h: HydrantFill) -> void:
	var t := c.truck
	var step_ := h.step()
	if step_ in ["called", "fitting", "hook"] and not h._near():
		if t.driver == null and t.global_position.distance_to(h.at()) > 60.0:
			_add("drive", false, ["drive"], "Drive to the hydrant on %s." % h.street(), "The water crew meets you there.", "", h.stand()[0])
			return
		if not _seated() or not _lever("brooms", not t.brooms, "Lift the brooms to drive there.") or not _lever("head", not t.head, "Lift the pickup head."):
			return
		_add("at_hydrant", false, ["follow"], "Stop with the hydrant beside your right door.", "The fill hose is only about twenty feet long.", "", h.stand()[0])
		return
	match step_:
		"called": _add("crew", false, ["wait", "Wait"], "Wait for the water crew.", "Only they may open a hydrant.")
		"fitting": _add("crew", false, ["wait", "Wait"], "Wait while they put the meter and the backflow preventer on.", "It keeps what's in your tank out of the drinking water.")
		"hook":
			if not _on_foot():
				return
			if not h.held:
				_add("fill_hose", false, ["use"], "Take the end of the fill hose.", "It's on the right side, behind the cab.", "", h._n.get("inlet"))
				return
			_add("hook_up", false, ["use"], "Hook it up to the backflow preventer.", "", "", h._n.get("hook"))
		"filling": _add("filling", false, ["wait", "Wait"], "Wait while the tank fills.", "They open it slowly, so the pressure in the mains doesn't jump.")
		"closing": _add("filling", false, ["wait", "Wait"], "Wait until the hydrant is closed.", "Slowly again. Water that stops all at once hits the pipes like a hammer.")
		"unhook":
			if _on_foot():
				_add("unhook", false, ["use"], "Take the hose off and roll it up.", "Never drive with it on.", "", h._n.get("hook"))


## The sweeper itself is the job.
func _yard_work(c: SweepCrew, y: YardWork) -> void:
	var t := c.truck
	var n := y.next()
	if n[0] == "":
		if c.active.kind == "service" and not t.stowed():
			if _seated():
				_levers_off()
			return
		_report("It's ready for its next route.")
		return
	if c.active.kind == "service" and not c.in_yard() or c.base().gap(t.global_position) > 1.0:
		if _seated():
			_add("yard", false, ["follow"], "Park the sweeper beside the water pipe in the yard.", "\"Back to the yard\" on the job page takes you there.", "", c.dock()[0])
		return
	match n[0]:
		"raise":
			if t.tip:
				_add("lowering", false, ["wait", "Wait"], "Wait until it's all the way up.")
			elif _seated() and _levers_off():
				_lever("tip", false, "Raise the hopper all the way.", "The last load goes out, and then you can get at the inside.")
			return
		"empties":
			_add("pouring", false, ["wait", "Wait"], "Wait while it empties.")
			return
		"lower":
			if _seated() and _lever("tip", not t.tip, "Lower the hopper."):
				_add("lowering", false, ["wait", "Wait"], "Wait until the hopper is all the way down.")
			return
	if not _on_foot():
		return
	var at: Variant = n[1]
	if c.active.kind == "pretrip":
		var q: Array = YardWork.ROUND[n[0]]
		var bad := y._stage(n[0]) == 1
		_add("round_" + str(n[0]) + ("_fix" if bad else ""), false, ["hold"], "%s." % q[5] if bad else "Look over the %s." % str(q[2]).to_lower(), q[4] if bad else "", "", at)
		return
	match n[0]:
		"prop": _add("yard_prop", false, ["hold"], "Set the safety prop under the hopper.", "If a hose bursts, the hopper comes down. The prop is what keeps it off you.", "", at)
		"hose": _add("yard_hose", false, ["use"], "Take the wash-down hose from the water pipe.", "", "", at)
		"rinse": _add("yard_rinse", false, ["hold"], "Wash out the inside of the hopper.", "Wet dirt that sits in there rusts it through.", "", at)
		"hang": _add("yard_hang", false, ["use"], "Hang the hose back up.", "", "", at)
		"unprop": _add("yard_unprop", false, ["hold"], "Take the safety prop out.", "", "", at)
		"right", "left": _add("yard_broom_%s%d" % [n[0], int(y.info()[n[0]])], false, ["hold"], ["Take the worn broom off the %s side.", "Put the new broom on the %s side."][int(y.info()[n[0]])] % n[0], "Short bristles only push the dirt around.", "", at)
		"filter": _add("yard_filter", false, ["hold"], "Put a clean dust filter in.", "It's behind the cab on the right, up high. A full one chokes the fan.", "", at)


func _finish() -> void:
	var c := sweep()
	if c.truck is VacTruck and not (c.truck as VacTruck).rested() and not c.truck.tip:
		_add("boom", false, ["wait", "Wait"], "Wait until the boom is back in its rest.", "Never drive with it out. It's twelve feet up and wider than the lane.")
		return
	if not sweep().truck.stowed():
		if not _seated() or not _levers_off():
			return
	_report({"flood": "The street is open and dry.", "inlets": "Let it rain.", "thaw": "That was the last of the winter.", "drains": "The water has somewhere to go again.", "spill": "People can brake there again.", "curve": "Nobody will slide off there now.", "bikes": "People can ride there again.", "plaza": "You'd never know there was a fair.", "alley": "You can walk through there again."}.get(c.active.kind, "The gutters are clean and the pile stays in the yard."))
