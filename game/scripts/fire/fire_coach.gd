class_name FireCoach
extends CrewCoach
## The walk-through for the life safety trade: works out the one next thing to do and why, from the state
## of the building and what has been done, the way Coach does for a signal. A step is {id, done, act, do,
## why, know}. `act` is [verb, place or word, more]. Places are "panel", "breaker", "bins", "base" and
## "dev"; the last goes with a device in `at`.

## id: [title, what it teaches, kind of call]
const LESSONS := {
	"fa_reset": ["An alarm that won't reset", "The panel, the pull stations, and the key.", "pull_latched"],
	"fa_test": ["Testing without fire engines", "The monitoring station, the tester and a detector. A zone left disabled.", "zone_disabled"],
	"fa_power": ["Panel beeping: power", "The breaker, the charger and the standby batteries.", "ac_power"],
	"fa_missing": ["A missing detector", "Reading a trouble, and putting in a new detector.", "device_missing"],
	"fa_horn": ["A horn that stays quiet", "Dead horn or dead wire? The meter knows.", "nac_dead"],
	"fa_water": ["Sprinklers", "A fused head, the valve, and a waterflow test.", "head_fused"],
	"fa_dust": ["False alarms", "The event list, and what dust does.", "detector_dusty"],
	"fa_ground": ["Ground fault", "Lifting circuits one by one.", "ground"],
	"fa_exit": ["Exit signs", "Breaker 6, and what every sign has to do.", "el_breaker"],
	"fa_lamp": ["Emergency lights", "TEST, batteries, chargers and lamps.", "el_charger"],
	"fa_aim": ["Light on the floor", "The light meter, and a head aimed at the ceiling.", "el_aim"],
	"fa_ninety": ["Ninety minutes", "The yearly test of the emergency lights.", "el_year"],
	"fa_year": ["Yearly inspection", "The whole system, in order.", "inspect"],
}
## What gave each fault away.
const TELLS := {
	"pull_latched": "The panel wouldn't reset, and it named the pull station that was still down.",
	"ac_power": "AC POWER FAILURE on the panel while the lights were on. It had to be the panel's own breaker.",
	"batteries": "The batteries showed 26 volts at rest. Under load they fell below 20. Resting voltage tells you very little.",
	"ext_used": "The needle was in the red and the pin was gone. An extinguisher that's been used at all has to be replaced.",
	"elight_battery": "It looked fine on the wall, but on TEST its lamps went dark in seconds.",
	"valve_closed": "A supervisory signal isn't a wiring fault. It's a sprinkler valve that isn't open.",
	"device_missing": "OPEN CIRCUIT, and the name of a room. There was an empty base on the ceiling.",
	"zone_disabled": "The panel said ZONE DISABLED. Smoke in that room showed on the screen, but nothing sounded.",
	"head_fused": "The head's link was gone, so water would have come pouring out again the moment the valve was opened.",
	"nac_dead": "The meter had 24 volts at its terminals during an alarm, but it stayed quiet. The wire was good and the horn was bad.",
	"nac_open": "No volts at its terminals while everything else sounded. The problem was the wire, not the horn.",
	"detector_dusty": "Every alarm in the event list came from the same detector, with no smoke in the room.",
	"ground": "The trouble cleared when one circuit was lifted, and on that circuit the ohms were lowest at one device.",
}


func _init() -> void:
	lessons = LESSONS
	tells = TELLS


## What the meter has shown at the place that matters.
func _watch() -> void:
	var pl := game.player
	if pl.reading != "" and _job.has("fault") and _job.fault.has("dev") and is_instance_valid(_job.fault.dev) and pl.target and pl.target.info.get("of") == _job.fault.dev:
		_seen["ohms" if "ground" in pl.reading else "volts"] = true


## Where the step's place is in the world, or null.
func where() -> Variant:
	if step.is_empty() or step.act.size() < 2:
		return null
	var p: Premises.Place = _job.place
	match step.act[1]:
		"site": return p.door() + Vector3(0, 1.4, 0)
		"panel": return _panel().global_position if _panel() else null
		"breaker": return game.alarm._breaker.global_position if is_instance_valid(game.alarm._breaker) else null
		"base": return _job.fault.get("pos")
		"spot": return step.at
		"breaker6": return game.alarm._six.global_position if is_instance_valid(game.alarm._six) else null
		"lights": return game.alarm._switch.global_position if is_instance_valid(game.alarm._switch) else null
		"cover": return game.alarm._cover.global_position if is_instance_valid(game.alarm._cover) else null
		"bag": return game.bikes.bike.global_position + Vector3(0, 0.9, 0)
		"bins":
			var tr := game.truck
			var near := Vector3.INF
			for q: Usable in tr.bins:
				if near == Vector3.INF or q.global_position.distance_to(game.player.global_position) < near.distance_to(game.player.global_position):
					near = q.global_position
			return near
		"dev": return (step.at as Device).global_position if is_instance_valid(step.get("at")) else null
	return null


func how() -> String:
	if step.is_empty():
		return ""
	match step.act[0]:
		"read": return "{go_on}  continue"
		"use": return "{hands} for bare hands, point at it, {use}"
		"hold": return "{hands} for bare hands, point at it, hold {work}"
		"tester": return "{keys} for the tester, point at it, {use}"
		"meter": return "{meter} for the meter, then point at it"
		"look": return "Look up at it from the floor"
		"light": return "{gauge} for the light meter, point it at the floor"
		"panel": return "{use} at the panel, then %s" % step.act[2]
		"phone": return "{tablet}, then Phone"
		"fetch": return "Point at the van's doors, {use}" if step.act[1] != "bag" else "Point at the bike, hold {work}"
		"report": return "{tablet}"
	return ""


## The floor in front of a lamp, where its light should fall.
func floor_by(u: Egress.Unit) -> Vector3:
	var p: Premises.Place = _job.place
	var space := p.root.get_world_3d().direct_space_state
	var from := u.pos + u.normal * 0.25
	var side := u.normal.cross(Vector3.UP)
	# Not behind the other wall of a corridor, and not in the shadow of the furniture.
	for q: Vector2 in [Vector2(1.7, 0), Vector2(1.2, 0), Vector2(2.4, 0), Vector2(0.8, 0), Vector2(1.5, 0.9), Vector2(1.5, -0.9), Vector2(3.0, 0.8), Vector2(3.0, -0.8), Vector2(0.8, 1.2), Vector2(0.8, -1.2)]:
		var a := u.pos + u.normal * q.x + side * q.y
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, a, 1)).is_empty():
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 6.0, 1))
		if not hit.is_empty() and hit.position.y < u.pos.y - 1.9 and space.intersect_ray(PhysicsRayQueryParameters3D.create(from, hit.position + Vector3.UP * 0.04, 1)).is_empty():
			return hit.position
	return u.pos + u.normal * 1.2 + Vector3.DOWN * 2.4


func _panel() -> Device:
	var l := FireFaults.of_kind(_job.place, ["panel"])
	return l[0] if not l.is_empty() else null


func _place_of(d: Device) -> String:
	return FireKit.spot(d)


func _van(part: String, why := "") -> void:
	if BikeBag.has(part) and not Kit.has(part):
		_add("get_" + part, false, ["fetch", "bag", part], "Take the %s out of the bike's supply bag." % Kit.low(part), why)
		return
	_add("get_" + part, Kit.has(part), ["fetch", "bins", part], "Take %s from the van." % FireKit.an(Kit.low(part)) if part != "panel_battery" else "Take a pair of panel batteries from the van.", why)


func _on_test() -> void:
	var p: Premises.Place = _job.place
	# Once all is proved the building goes back in service, and these two are over.
	var over: bool = _fixed() and game.alarm.checks().slice(0, -1).all(func(c: Array) -> bool: return c[1])
	_add("test", over or game.watch.on_test(p.id), ["phone", "", "test"], "Call the monitoring station. Put the building on test.", "Every alarm goes to them, and they send %s. On test they just log it. Make this call before you do anything that could set the system off." % Maps.yours("Engine"), "Station: on test")
	_add("people", over or p.fire.people_told, ["phone", "", "people"], "Tell the front desk you're testing.", "Otherwise everybody walks out to the parking lot, and next time they'll stay in their chairs.", "Front desk: told")


func _read_panel(know: String) -> void:
	_add("panel", _seen.has("panel"), ["panel", "panel", "read the screen"], "Read the fire alarm panel.", "Always start with the panel. It tells you what's wrong and where. It's the red box in %s." % FireKit.room(_panel().zone_label()) if _panel() else "", know)


func _finish(reset := true) -> void:
	var p: Premises.Place = _job.place
	var s := p.system
	for d: Device in FireFaults.of_kind(p, ["valve"]):
		if not d.valve_open:
			_add("valve", false, ["use", "dev"], "Open the sprinkler valve.", "The sprinklers have no water until you do.", "", d)
	for d: Device in FireFaults.of_kind(p, ["riser"]):
		if d.test_valve_open:
			_add("shut_test", false, ["use", "dev"], "Close the inspector's test valve.", "The water has to stop before the panel can be reset.", "", d)
	for c: String in game.watch.wiring[p.id].lifted:
		_add("land_" + c, false, ["panel", "panel", "Circuits, LAND"], "Land %s again." % c, "A lifted circuit doesn't protect anyone.")
	if reset:
		for d: Device in FireFaults.of_kind(p, ["pull"]):
			if d.latched:
				_add("key", false, ["use", "dev"], "Reset the %s with its key." % _place_of(d), "A pull station stays down until somebody resets it with the key. Until then the panel won't reset.", "", d)
		_add("reset", not s.in_alarm and s.troubles.keys().all(func(k: String) -> bool: return not k.begins_with("missing")), ["panel", "panel", "RESET"], "Reset the panel.", "It clears every detector and checks the building again. Only the green light on means normal.")
	if not FireTrade.round_(_job.kind):
		_add("sign", _job.info.get("signed", false), ["panel", "panel", "Sign the log book"], "Sign the log book in the panel.", "The date, what you did, and your name. The fire inspector reads it, and so does the next technician.")
	_add("restore", not game.watch.on_test(p.id), ["phone", "", "restore"], "Call the station again. Put the building back in service.", "Forget this, and a real fire tonight goes in a log instead of to the firehouse.", "Station: in service")
	_add("report", false, ["report"], "All done. Open the tablet and file the report.", "Pick what was really wrong.")


func _make() -> void:
	var p: Premises.Place = _job.place
	if p.gap(game.player.global_position) > 60.0 or not game.alarm.set_up():
		_add("go", false, ["go", "site"], "Go to %s, %s." % [p.d.name, p.d.address], "The box at the top left shows how far and which way. You can skip the drive from the tablet ({tablet}).")
		return
	if Egress.KINDS.has(_job.kind) or EgressWork.ROUNDS.has(_job.kind):
		EgressWork.coach(self, _job.place.fire.egress, _job.fault)
		return
	call("_" + _job.kind, p, game.watch.wiring[p.id], _job.fault)


func _fixed() -> bool:
	return FireFaults.fixed(_job.place, game.alarm.wiring(), _job.fault)


func _proved(d: Variant) -> bool:
	return _job.proved.has(d)


## Standing near a sounder while an alarm runs.
func _hear(p: Premises.Place, d: Device, why: String) -> void:
	_ring(p, _proved(d), d)
	_add("hear", _proved(d), ["walk", "dev"], "Go and stand by the %s." % _place_of(d), why, "It sounds", d)


## Starts an alarm with the detector nearest to the panel. In a big building an alarm may sound only where it
## began: then it is a detector that makes `by` sound.
func _ring(p: Premises.Place, done: bool, by: Device = null) -> void:
	var s := p.system
	var zone := by.zone_label() if by else ""
	var rings := s.audible_active() and (by == null or s.zone_signals(zone))
	var l := FireFaults.of_kind(p, ["detector"]).filter(func(d: Device) -> bool: return d.system != null and not d.has_meta("dusty"))
	l.sort_custom(func(a: Device, b: Device) -> bool: return a.global_position.distance_squared_to(_panel().global_position) < b.global_position.distance_squared_to(_panel().global_position))
	if by and not s.zone_option(zone, "every_alarm"):
		var reach := l.filter(func(d: Device) -> bool: return d.zone_label() == zone or not s.zone_option(d.zone_label(), "selective"))
		l = reach if not reach.is_empty() else l
	if l.is_empty():
		return
	_add("ring", done or rings or _waits(l), ["tester", "dev"], "Set off a detector with the tester.", "A real alarm is the only full test: detector, panel, wires and horns all at once.", "", l[0])
	if not done and not rings:
		_add("ring_wait", false, ["wait"], "Wait for the alarm.", "The smoke takes a few seconds to get in.")


func _waits(l: Array) -> bool:
	return l.any(func(d: Device) -> bool: return d._smoke_timer > 0.0)


func _try(d: Device, done: bool, why: String, know := "") -> void:
	_add("try", done or d._smoke_timer > 0.0, ["tester", "dev"], "Test the %s." % _place_of(d), why, know, d)
	if not done and d._smoke_timer > 0.0:
		_add("try_wait", false, ["wait"], "Watch it.", "Its light turns red when it goes into alarm.")


func _pull_latched(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("FIRE ALARM, silenced. A pull station: %s" % FireKit.room(f.dev.zone_label()))
	_add("find", not f.dev.latched, ["use", "dev"], "Find the pull station that is down, and reset it with the key.", "The panel names the room. A pulled handle stays down so you can see which one it was.", "The handle is up again", f.dev)
	_finish()


func _ac_power(_p: Premises.Place, w: FireWiring, _f: Dictionary) -> void:
	_read_panel("AC POWER FAILURE: it's running on its batteries")
	_add("think", _seen.has("think") or w.breaker, ["read"], "The lights in the building are on.", "So the building has power but the panel doesn't. It has its own breaker, and somebody was working at the electrical panel.")
	_add("breaker", w.breaker, ["use", "breaker"], "Turn the FIRE ALARM breaker back on.", "It's in the gray electrical panel. It should have a lock on it, so nobody does this by mistake.", "120 volts at the panel")
	_load(w, "It's been on its batteries since the breaker was opened. See if there's anything left in them.")
	_finish(false)


func _load(w: FireWiring, why: String) -> void:
	_add("load", _proved("batteries") or w.load_t >= 0.0, ["panel", "panel", "Power, Load test"], "Load-test the standby batteries.", why, "Batteries hold under load")
	if not _proved("batteries"):
		_add("load_wait", false, ["wait"], "Watch the voltage.", "A good pair stays above 24 volts. A worn pair drops off in seconds.")


func _batteries(_p: Premises.Place, w: FireWiring, _f: Dictionary) -> void:
	_read_panel("BATTERY LOW")
	if w.worn:
		_add("prove", w.loaded != "" or w.load_t >= 0.0, ["panel", "panel", "Power, Load test"], "Load-test the batteries.", "At rest they show 26 volts and look fine. Make them work for five seconds.", "Under load they fall below 20 volts")
		if w.load_t >= 0.0:
			_add("prove_wait", false, ["wait"], "Watch the voltage.")
		_van("panel_battery", "They last four or five years. Always replace both together, never just one.")
	_add("fit", not w.worn, ["panel", "panel", "Power, Install new batteries"], "Install the new batteries.", "The panel stays on its 120 volts in the meantime, so nobody loses protection.", "New batteries")
	_load(w, "New doesn't always mean good.")
	_finish(false)


func _ext_used(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("Panel normal. Extinguishers aren't wired to it")
	var fixed := _fixed()
	if not fixed:
		var left := FireFaults.mounts(p).filter(func(d: Device) -> bool: return not _job.tried.has(d))
		left.sort_custom(func(a: Device, b: Device) -> bool: return a.global_position.distance_squared_to(game.player.global_position) < b.global_position.distance_squared_to(game.player.global_position))
		if not _job.tried.has(f.dev):
			_add("check_%d" % left.size(), false, ["use", "dev"], "Check the %s." % _place_of(left[0]), "Nobody knows which one it was, so check them all: needle in the green, pin in, seal unbroken.", "", left[0])
			return
		_van(FireKit.part_for(f.dev), "The same kind goes back in the same place. Water on a grease fire, or on live equipment, makes it worse.")
	_add("swap", fixed, ["use", "dev"], "Hang the full one in its place.", "Even one second of use lets the pressure leak away. Always replace it.", "Full extinguisher in place", f.dev)
	_finish(false)


func _elight_battery(_p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_read_panel("Panel normal. Emergency lights run on their own")
	if d.battery_low:
		_add("press", d.battery_failed_test or d._test_timer > 0.0, ["use", "dev"], "Press TEST on the emergency light.", "With the power on, you can't tell if a battery is worn out. TEST takes the power away.", "The lamps died at once", d)
		if not d.battery_failed_test and d._test_timer > 0.0:
			_add("press_wait", false, ["wait"], "Watch the lamps.")
		_van("elight_battery")
	_add("fit", not d.battery_low, ["use", "dev"], "Put in the new battery.", "", "New battery", d)
	_add("again", _proved(d), ["use", "dev"], "Press TEST again.", "In a real power outage it has to last an hour and a half.", "The lamps hold", d)
	_finish(false)


func _water_test(p: Premises.Place) -> void:
	_flow(FireFaults.of_kind(p, ["riser"])[0])


func _flow(r: Device) -> void:
	_add("flow", _proved(r) or r.test_valve_open, ["use", "dev"], "Open the inspector's test valve on the riser.", "It lets out as much water as one head. If the switch is good, the panel goes into alarm after about ten seconds.", "Water flows to the heads", r)
	if not _proved(r):
		_add("flow_wait", false, ["wait"], "Wait for the waterflow switch.", "The delay keeps a surge in the street main from emptying the building.")


func _valve_closed(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("SUPERVISORY: a valve is closed")
	_add("open", f.dev.valve_open, ["use", "dev"], "Open the sprinkler control valve.", "The big wheel by the riser. When the stem is out, it's open. When it's shut, no head in the building has water.", "The valve is open", f.dev)
	_on_test()
	_water_test(p)
	_finish()


func _head_fused(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("SUPERVISORY: the sprinkler valve is closed")
	if f.dev.fused:
		_van("sprinkler_head", "It needs the same temperature rating and the same thread as the one that opened.")
	_add("head", not f.dev.fused, ["use", "dev"], "Put in the new head in %s." % FireKit.room(f.dev.zone_label()), "Do this before opening the valve, not after. An open head is an open faucet.", "New head in", f.dev)
	_on_test()
	_add("open", f.valve.valve_open, ["use", "dev"], "Open the sprinkler control valve.", "On a real job, go slowly: water hammer breaks pipes. The supervisory signal clears on its own.", "The valve is open", f.valve)
	_water_test(p)
	_finish()


func _device_missing(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("OPEN CIRCUIT: a detector is missing in %s" % FireKit.room(f.zone))
	var n := FireFaults.there(p, f)
	if n == null:
		_add("see", _seen.has("see"), ["read", "base"], "Look for the empty base on the ceiling.", "Painters take detectors down to keep them clean, then leave them on a shelf.", "")
		_van("smoke_detector")
	_add("fit", n != null, ["use", "base"], "Twist the new detector onto the base.", "", "The detector is back")
	_on_test()
	_add("learn", _proved(n) or n != null and not p.system.troubles.keys().any(func(k: String) -> bool: return k.begins_with("missing")), ["panel", "panel", "RESET"], "Reset the panel so it picks up the new one.", "It only counts its devices at a reset.")
	if n:
		_try(n, _proved(n), "A detector on its base still has to prove it works.", "The new detector works")
	_finish()


func _zone_disabled(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("ZONE DISABLED: %s" % FireKit.room(f.zone))
	_add("enable", not p.system.zone_option(f.zone, "disabled"), ["panel", "panel", "Zones, ENABLE"], "Enable %s again." % FireKit.room(f.zone), "While it was off, smoke in that room wouldn't have set off anything.", "Every zone is on")
	_on_test()
	var l := FireFaults.smokes(p).filter(func(q: Device) -> bool: return q.zone_label() == f.zone)
	_try(l[0], l.any(_proved), "Prove that the room is protected again.", "The room is protected")
	_finish()


func _nac_dead(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_read_panel("Panel normal: it can't tell that a horn is dead")
	_on_test()
	if not _fixed():
		_ring(p, false, d)
		_add("walk", _job.tried.has(d), ["walk", "dev"], "Walk through the rooms and look for the one that is quiet.", "Every strobe should flash and every horn should sound. The ring leads you to it.", "The %s stays quiet" % _place_of(d), d)
		_add("volts", _seen.has("volts"), ["meter", "dev"], "Meter it while the alarm is sounding.", "24 volts and still quiet: the horn is dead. No volts: the wire is off. They're two different repairs that look the same.", "24 volts reach it, so the horn itself has failed", d)
		_van(FireKit.part_for(d))
	_add("swap", _fixed(), ["use", "dev"], "Replace it.", "", "A new horn strobe", d)
	_hear(p, d, "Hear it and see it. If nobody watched the test, it doesn't count.")
	_finish()


func _nac_open(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_read_panel("OPEN CIRCUIT on %s: a wire is off behind a horn or strobe" % w.of(d))
	_on_test()
	if not _fixed():
		_ring(p, false, d)
		_add("walk", _job.tried.has(d), ["walk", "dev"], "Walk along that circuit and look for the one that is quiet.", "The panel knows the circuit, not the spot.", "The %s stays quiet" % _place_of(d), d)
		_add("volts", _seen.has("volts"), ["meter", "dev"], "Meter it.", "It has 0 volts, while its neighbors have 24.", "No volts reach it: a wire is off", d)
	_add("wire", _fixed(), ["hold", "dev"], "Take it off the box and put the wire back.", "", "Wire back under its screw", d)
	_hear(p, d, "Now it has to sound with the rest.")
	_finish()


func _detector_dusty(_p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_on_test()
	_read_panel("The panel is normal now")
	_add("events", _seen.has("events"), ["panel", "panel", "Events"], "Read the event list.", "Three alarms this week. Look where they came from.", "All of them from one detector, in %s" % FireKit.room(d.zone_label()))
	_add("clean", _fixed(), ["hold", "dev"], "Open that detector and blow it clean.", "Dust in the chamber scatters light just like smoke does. Steam from a kettle would do the same.", "The dust is out", d)
	_try(d, _proved(d), "Clean isn't enough. It has to respond to real smoke.", "It responds to smoke")
	_finish()


func _ground(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	var c := w.of(f.dev)
	_read_panel("GROUND FAULT somewhere on the field wiring")
	_on_test()
	if not _fixed():
		_add("halve", w.lifted.has(c), ["panel", "panel", "Circuits, LIFT"], "Lift the circuits one at a time until the ground fault clears.", "The panel can't tell you where it is. Take the wires off, one circuit at a time, and watch the trouble. It is %s." % c, "It clears with %s lifted, so the fault is out there" % c)
		_add("ohms", _seen.has("ohms"), ["meter", "dev"], "Meter the devices of %s. Look for the lowest ohms." % c, "Every point reads low, and the wire in between adds a little. The lowest reading is closest to the fault.", "Lowest at the %s" % _place_of(f.dev), f.dev)
		_van("wire_kit")
	_add("wire", _fixed(), ["hold", "dev"], "Take it off the box and free the pinched wire.", "", "Nothing touching ground", f.dev)
	if w.lifted.has(c):
		_add("land", false, ["panel", "panel", "Circuits, LAND"], "Land %s again." % c, "And make sure the ground fault doesn't come back.")
	if f.dev.kind() == "pull":
		_add("pull", _proved(f.dev), ["use", "dev"], "Pull that station.", "You've been at its wires, so prove it works.", "It works", f.dev)
	else:
		_hear(p, f.dev, "You've been at its wires, so prove it works.")
	_finish()


func _inspect(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	_on_test()
	_read_panel("Panel read")
	_add("load", w.loaded != "" or _proved("batteries") or w.load_t >= 0.0, ["panel", "panel", "Power, Load test"], "Load-test the standby batteries.", "Start with the quiet work. Horns come later.", "Batteries tested")
	if w.load_t >= 0.0 and w.loaded == "":
		_add("load_wait", false, ["wait"], "Watch the voltage.")
	var me := game.player.global_position
	var near := func(l: Array) -> Array:
		l.sort_custom(func(a: Device, b: Device) -> bool: return a.global_position.distance_squared_to(me) < b.global_position.distance_squared_to(me))
		return l
	var hand: Array = near.call(game.alarm.round_list("hand").filter(func(d: Device) -> bool: return not _job.tried.has(d)))
	if not hand.is_empty():
		_add("hand_%d" % hand.size(), false, ["use", "dev"], "Check the %s." % _place_of(hand[0]), "%d of these left." % hand.size(), "", hand[0])
		return
	_mend_flaw(w, f)
	# A building may have more than one valve, and more than one riser: the inspection wants them all.
	var valves := FireFaults.of_kind(p, ["valve"])
	var left := valves.filter(func(d: Device) -> bool: return not _proved(d))
	var valve: Device = valves[0] if left.is_empty() else left[0]
	_add("shut", _proved(valve) or _job.tried.has(valve), ["use", "dev"], "Shut the sprinkler valve and see if the panel notices.", "Its switch has to show a supervisory signal before the wheel has turned twice.", "", valve)
	_add("open", _proved(valve) and valve.valve_open, ["use", "dev"], "Now open it again.", "This is the step you can't forget.", "Valve switch works", valve)
	if left.size() > 1:
		return
	var det: Array = near.call(game.alarm.round_list("detector").filter(func(d: Device) -> bool: return not _job.tried.has(d)))
	if not det.is_empty():
		_add("det_%d" % det.size(), false, ["tester", "dev"], "Test the %s." % _place_of(det[0]), "%d detectors left. One that stays dark has failed." % det.size(), "", det[0])
		return
	if FireFaults.of_kind(p, ["detector"]).any(func(d: Device) -> bool: return d._smoke_timer > 0.0):
		_add("det_wait", false, ["wait"], "Watch its light.")
		return
	_ring(p, game.alarm.round_list("horn").all(func(d: Device) -> bool: return _job.tried.has(d)))
	var horn: Array = near.call(game.alarm.round_list("horn").filter(func(d: Device) -> bool: return not _job.tried.has(d)))
	if not horn.is_empty():
		_add("horn_%d" % horn.size(), false, ["walk", "dev"], "Walk by the %s." % _place_of(horn[0]), "Hear it and see it flash. %d left." % horn.size(), "", horn[0])
		return
	_mend_flaw(w, f)
	var pull: Array = near.call(game.alarm.round_list("pull").filter(func(d: Device) -> bool: return not _proved(d)))
	if not pull.is_empty():
		_add("pull_%d" % pull.size(), false, ["use", "dev"], "Pull the %s." % _place_of(pull[0]), "%d left. You reset them with the key afterward." % pull.size(), "", pull[0])
		return
	for r: Device in FireFaults.of_kind(p, ["riser"]):
		if not _proved(r):
			_flow(r)
			break
	_finish()


## What the inspection has turned up, put right as soon as it has shown itself.
func _mend_flaw(w: FireWiring, f: Dictionary) -> void:
	if _fixed():
		return
	var d: Variant = f.get("dev")
	match f.type:
		"batteries":
			_van("panel_battery", "They dropped off under load.")
			_add("fit", false, ["panel", "panel", "Power, Install new batteries"], "Install the new batteries.")
		"ext_used":
			_van(FireKit.part_for(d), "The %s was empty." % _place_of(d))
			_add("swap", false, ["use", "dev"], "Hang the full one in its place.", "", "", d)
		"elight_battery":
			if not d.battery_failed_test:
				_add("wait_l", false, ["wait"], "Watch the lamps.")
				return
			_van("elight_battery", "The lamps died at once.")
			_add("fit", false, ["use", "dev"], "Put in the new battery.", "", "", d)
		"nac_dead":
			if _job.tried.has(d):
				_van("horn_strobe", "The %s stayed quiet." % _place_of(d))
				_add("swap", false, ["use", "dev"], "Replace it.", "", "", d)
		"detector_dead":
			if _job.tried.has(d):
				_van("smoke_detector", "The %s didn't respond to smoke." % _place_of(d))
				_add("swap", false, ["use", "dev"], "Replace it.", "", "", d)
