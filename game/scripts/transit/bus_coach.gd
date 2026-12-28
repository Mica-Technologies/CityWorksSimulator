class_name BusCoach
extends CrewCoach
## The walk-through for the bus driver: from the bus, the stop ahead and the people at it, the one next thing to do.

const LESSONS := {
	"bu_walk": ["Around the bus", "Ten things to look at, and a card for what's wrong.", "inspect"],
	"bu_first": ["Your first trip", "The curb, the doors, the ramp, and never leaving early.", "short"],
	"bu_late": ["Behind time", "Catching up without rushing, and what the signals can do.", "late"],
	"bu_detour": ["Around a closed street", "A detour, and stops that are left out.", "detour"],
	"bu_broke": ["It won't go any farther", "Brake, hazards, and a call to the garage.", "breakdown"],
}


func _init() -> void:
	lessons = LESSONS


func bt() -> BusTrade:
	return crew as BusTrade


func _key(what: String) -> String:
	for k: Array in CityBus.KEYS:
		if k[1] == what:
			return Keys.title(k[0])
	return ""


func _press(id: String, what: String, do: String, why := "") -> void:
	_add(id, false, ["key", "%s, or point at the button" % _key(what), what], do, why)


func _make() -> void:
	var c := bt()
	match c.phase():
		"yard": _yard()
		"out", "run": _road()
		"lay": _end()
		"end": _home()
		_: _report()


func _seat(why := "") -> bool:
	if bt().bus.driver:
		return true
	_add("in", false, ["use"], "Get in at the front door.", why, "", bt().bus.to_global(Vector3(BusRig.W, 1.3, -bt().bus.half() + 0.97)))
	return false


func _yard() -> void:
	var c := bt()
	if away(80.0, "drive") and away(60.0, "bus", c.bus.global_position.distance_to(c.game.player.global_position)):
		_drive(80.0)
		return
	var seen: Dictionary = _job.info.seen
	for p: Array in BusSystems.POINTS:
		if seen.has(p[0]):
			continue
		var inside: bool = p[0] in ["extinguisher", "seat"]
		if inside and not _seat("The last two are checked from the driver's seat."):
			return
		if not inside and c.bus.driver:
			_add("out", false, ["key", "{use}"], "Get out. There's more to look at outside.", "", "", c.bus.point(p[0]))
			return
		_add("look_" + str(p[0]), false, ["use", p[0]], "Look at the %s." % str(p[1]).to_lower() if not inside else "Turn around and look at the %s." % str(p[1]).to_lower(), {"windshield": "Start at the front and work your way around, so you don't miss anything.", "ramp": "Somebody will need it today.", "edge": "The edge feels an arm in the door and opens it again."}.get(p[0], ""), "", c.bus.point(p[0]))
		return
	var found: Array = _job.info.get("found", [])
	var card: Dictionary = _job.info.card
	var right: bool = found.all(func(k: String) -> bool: return card.has(k)) and card.size() == found.size()
	var words := ", ".join(found.map(func(k: String) -> String: return str(BusSystems.DEFECTS[k][2]).to_lower()))
	_add("card", right, ["key", "{tablet}, then Defects"], "Write it on the defect card: %s." % words if not found.is_empty() else "Clear the defect card. Nothing was wrong.", "The shop only fixes what's written down.")
	_add("hand", false, ["key", "{tablet}, then Defects"], "Give the card to the shop.", "" if not found.is_empty() else "A clean card goes in too.")


func _road() -> void:
	var c := bt()
	var b := c.bus
	var s := b.sys
	var i := c.sheet.next
	var at: bool = b.speed == 0.0 and c.riders.at_stop(i)
	var row: Dictionary = c.sheet.list[i]
	var broke := c.trouble()
	if not _seat("The trip is %s." % RunSheet.words(c.behind()) if c.phase() == "run" else ""):
		return
	if broke != "":
		var says: String = BusTrade.TROUBLE[broke][0]
		_add("safe", absf(b.speed) < 0.1, ["key", "{back}  brake"], "Pull over and stop somewhere safe.", says if c.clear_of_corner() else says + " Get clear of the intersection first.")
		if not s.parked:
			_press("fix_park", "park", "Set the parking brake.", says)
		if not s.hazards:
			_press("fix_hazards", "hazards", "Turn on the hazards.", "So people behind you can see you're not moving.")
		_press("fix_call", "call", "Call the garage.", "They'll send a mechanic out. The delay isn't on you.")
		return
	if c.riders.asking:
		var q: Dictionary = c.riders.asking.question
		_add("answer", false, ["key", str(int(q.right) + 1), int(q.right)], "Answer the rider: \"%s\"" % q.answers[int(q.right)], "The run sheet has every stop on it.")
		return
	if at and not c.sheet.here() or at and not c.riders.settled(i):
		if s.front < 0.98:
			if not s.front_want:
				_press("open", "front", "Open the front door.")
			else:
				_add("wait_door", false, ["wait", "Wait"], "The door is opening.")
			return
		if s.rear < 0.5 and not s.rear_want and c.riders.due_off(i).any(func(r: Passenger) -> bool: return not r.on_wheels() and not r.racked):
			_press("open_rear", "rear", "Open the rear door.", "Those who get off go out the back, and nobody has to squeeze past.")
			return
		var line := c.riders.waiting(i) + c.riders.due_off(i)
		if s.ramp < 0.02 and not s.ramp_want and line.any(func(r: Passenger) -> bool: return r.need == "ramp"):
			_press("ramp", "ramp", "Fold out the ramp.", "Somebody in a wheelchair is waiting for it.")
			return
		if not s.kneel_want and line.any(func(r: Passenger) -> bool: return r.need == "kneel" and r.state == Passenger.WAITING):
			_press("kneel", "kneel", "Lower the front step.", "The stroller rolls right in then." if line.any(func(r: Passenger) -> bool: return r.brings == "stroller" and r.state == Passenger.WAITING) else "It saves somebody a high step up.")
			return
		if c.bus.sys.at_rack:
			_add("wait", false, ["wait", "Wait"], "Somebody's at the bike rack in front of the bus. Wait until they're clear.", "The brakes hold while they're there.")
			return
		if line.any(func(r: Passenger) -> bool: return r.runs):
			_add("wait", false, ["wait", "Wait"], "Somebody's running for the bus. Give them a moment.", "It costs you a few seconds, and saves them the wait for the next one.")
			return
		_add("wait", false, ["wait", "Wait"], "Let everybody on and off.")
		return
	var last := i == c.sheet.list.size() - 1
	if at and last:
		_press("park", "park", "Set the parking brake. This is the last stop.")
		return
	if s.hazards:
		_press("hazards_off", "hazards", "Turn the hazards off.")
		return
	var hold := c.sheet.hold(c.active.info.t) if c.sheet.here() else 0.0
	if at and hold > 0.0 and i < c.sheet.list.size() - 1:
		_add("hold", false, ["wait", "Wait"], "Wait %d seconds. This is a timepoint." % ceili(hold), "Somebody who shows up on time should find the bus here.")
		return
	if s.ramp_want or s.ramp > 0.02:
		if s.ramp_want:
			_press("ramp_in", "ramp", "Fold the ramp in.")
		else:
			_add("wait_ramp", false, ["wait", "Wait"], "The ramp is folding in.")
		return
	if s.kneel_want:
		_press("rise", "kneel", "Raise the front again.")
		return
	if s.rear_want:
		_press("shut_rear", "rear", "Close the rear door.", "Look in the mirror first.")
		return
	if s.front_want:
		_press("shut", "front", "Close the front door.")
		return
	if not s.shut() or s.kneel > 0.25:
		_add("wait_shut", false, ["wait", "Wait"], "Wait until the doors are shut.")
		return
	if s.parked:
		_press("release", "park", "Let the parking brake off.")
		return
	if at and s.turn >= 0:
		_press("signal", "left", "Signal left, and look in the mirror.")
		return
	var stop := c.next_stop()
	var q := c.next_turn()
	var how_ := "Pull out and drive" if at else "Drive"
	var far := Vector2(stop.p.x - b.global_position.x, stop.p.z - b.global_position.z).length()
	var why := ""
	if watch_dark():
		why = "The signal ahead is dark. Stop at the line, then take your turn."
	elif c.tracks() < minf(far, BusTrade.TRACKS):
		why = "Railroad tracks ahead. A bus always stops before them, even with nothing coming. Look, listen, then go."
	elif not at and far < 90.0 and c.may_pass():
		why = "Nobody's waiting and nobody rang, so you can drive on by."
	elif not q.is_empty() and q[2] < 260.0:
		why = "%s on %s next. Signal for it." % [q[0], q[1]]
	elif far < 90.0:
		why = "Signal right and roll in along the curb, front door by the sign."
	elif c.active.info.get("asking", false):
		why = "You're late, so the bus is asking the signal for help. It may give you a longer green."
	elif row.timepoint and c.sheet.next > 0:
		why = "It's a timepoint, due at %s." % Hud.clock(c.sheet.leave + float(row.t))
	if at:
		var n := served_after(i)
		stop = c.net.stops[int(c.sheet.list[n].stop)]
		_add("go", false, ["drive_on", "{forward}  drive", n], "Pull out for %s." % stop.name, "", "", stop.p)
	else:
		_add("to_stop", false, ["drive_on", "{forward}  drive, {back}  brake", i], "%s to %s." % [how_, stop.name], why, "", stop.p)


## The place on the run sheet of the stop after this one that the bus still goes to.
func served_after(i: int) -> int:
	var c := bt()
	i += 1
	while i < c.sheet.list.size() - 1 and c.sheet.list[i].skip:
		i += 1
	return i


func watch_dark() -> bool:
	var w := bt().watch
	return w.lane != null and w.lane.site != null and w.left < 90.0 and w.light() == "" and w.told() == ""


func _end() -> void:
	var c := bt()
	if not _seat():
		return
	if not c.bus.sys.parked:
		_press("park", "park", "Set the parking brake.")
	_add("sweep", false, ["use", "seat"], "Turn around and look through the bus.", "People fall asleep, and they leave things.", "", c.bus.point("seat"))


func _home() -> void:
	var c := bt()
	var s := c.bus.sys
	if not c.pulls_in():
		_add("leave", false, ["key", "{use}"], "Get out. Another driver takes the bus from here.")
		return
	var there := c.base().gap(c.bus.global_position) < 2.0
	if not _seat():
		return
	if there and absf(c.bus.speed) < 0.1:
		if not s.parked:
			_press("park", "park", "Set the parking brake.")
		_add("leave", false, ["key", "{use}"], "Get out. The bus is home.")
		return
	for k: Array in [[s.rear_want, "rear", "Close the rear door."], [s.ramp_want, "ramp", "Fold the ramp in."], [s.kneel_want, "kneel", "Raise the front."], [s.front_want, "front", "Close the front door."], [s.parked and s.shut(), "park", "Let the parking brake off."]]:
		if k[0]:
			_press("home_" + str(k[1]), k[1], k[2])
			return
	_add("home", false, ["drive_home", "{forward}  drive"], "Take the bus back to the garage.", "{map} shows the way. \"Skip the drive\" on the Jobs page takes you there.", "", c.base().gate())
