class_name FireCoach
extends Node
## The walk-through for the life safety trade: works out the one next thing to do and why, from the state
## of the building and what has been done, the way Coach does for a signal. A step is {id, done, act, do,
## why, know}. `act` is [verb, place or word, more]. Places are "panel", "breaker", "bins", "base" and
## "dev"; the last goes with a device in `at`.

## id: [title, what it teaches, kind of call]
const LESSONS := {
	"fa_reset": ["An alarm that will not reset", "The panel, the pull stations, and the key.", "pull_latched"],
	"fa_test": ["Testing without fire engines", "The monitoring station, the tester and a detector. A zone left disabled.", "zone_disabled"],
	"fa_power": ["Panel beeping: power", "The breaker, the charger and the standby batteries.", "ac_power"],
	"fa_missing": ["A detector that is gone", "Reading a trouble, and fitting a new detector.", "device_missing"],
	"fa_horn": ["A horn that stays quiet", "Dead horn or dead wire? The meter knows.", "nac_dead"],
	"fa_water": ["Sprinklers", "A fused head, the valve, and a waterflow test.", "head_fused"],
	"fa_dust": ["False alarms", "The event list, and what dust does.", "detector_dusty"],
	"fa_ground": ["Ground fault", "Lifting circuits one by one.", "ground"],
	"fa_exit": ["Exit signs", "Breaker 6, and what every sign must do.", "el_breaker"],
	"fa_lamp": ["Emergency lights", "TEST, batteries, chargers and lamps.", "el_charger"],
	"fa_aim": ["Light on the floor", "The light meter, and a head that looks at the ceiling.", "el_aim"],
	"fa_ninety": ["Ninety minutes", "The yearly test of the emergency lights.", "el_year"],
	"fa_year": ["Yearly inspection", "The whole system, in order.", "inspect"],
}
## What gave each fault away.
const TELLS := {
	"pull_latched": "The panel would not reset, and it named the pull station that was still down.",
	"ac_power": "AC POWER FAILURE on the panel while the lights were on. Only its own breaker could be off.",
	"batteries": "The batteries showed 26 volts at rest. Under load they fell below 20. A resting voltage says very little.",
	"ext_used": "The needle was in the red and the pin was gone. An extinguisher that has been used at all has to be changed.",
	"elight_battery": "It looked fine on the wall. With TEST pressed its lamps went dark in seconds.",
	"valve_closed": "A supervisory signal is not a fault in the wiring. It is a sprinkler valve that is not open.",
	"device_missing": "OPEN CIRCUIT, and the name of a room. There was an empty base on the ceiling.",
	"zone_disabled": "The panel said ZONE DISABLED. Smoke in that room showed on the screen and rang nothing.",
	"head_fused": "The head's link was gone, so water would have come again the moment the valve was opened.",
	"nac_dead": "The meter had 24 volts at its terminals during an alarm, and it stayed quiet. The wire was good and the horn was not.",
	"nac_open": "No volts at its terminals while everything else rang. The wire was off, not the horn.",
	"detector_dusty": "Every alarm in the event list came from the same detector, with no smoke in the room.",
	"ground": "The trouble cleared when one circuit was lifted, and on that circuit the ohms were lowest at one device.",
}

var game: Game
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


## The panel's window tells what was pressed and seen.
func saw(what: String) -> void:
	_seen[what] = true


func _process(delta: float) -> void:
	var j := game.alarm.active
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
	# What the meter has shown at the place that matters.
	var pl := game.player
	if pl.reading != "" and j.has("fault") and j.fault.has("dev") and is_instance_valid(j.fault.dev) and pl.target and pl.target.info.get("of") == j.fault.dev:
		_seen["ohms" if "ground" in pl.reading else "volts"] = true
	_t -= delta
	if _t <= 0.0:
		_t = 0.15
		refresh()


func refresh() -> void:
	step = {}
	known = []
	if not on or _job.is_empty() or game.alarm.active.is_empty():
		return
	_plan = []
	_make()
	for q: Dictionary in _plan:
		if not q.done:
			step = q
			return
		if q.know != "":
			known.append(q.know)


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
		"read": return "{go_on}  go on"
		"use": return "{hands} for bare hands, point at it, {use}"
		"hold": return "{hands} for bare hands, point at it, hold {work}"
		"tester": return "{keys} for the tester, point at it, {use}"
		"meter": return "{meter} for the meter, then point at it"
		"look": return "Look up at it from the floor"
		"light": return "{gauge} for the light meter, point it at the floor"
		"panel": return "{use} at the panel, then %s" % step.act[2]
		"phone": return "{tablet}, then Phone"
		"fetch": return "Point at the van's doors, {use}"
		"report": return "{tablet}"
	return ""


## The floor in front of a lamp, where its light should fall.
func floor_by(u: Egress.Unit) -> Vector3:
	var p: Premises.Place = _job.place
	var a := u.pos + u.normal * 1.7
	var hit := p.root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 6.0, 1))
	return hit.position if not hit.is_empty() else a


func _panel() -> Device:
	var l := FireFaults.of_kind(_job.place, ["panel"])
	return l[0] if not l.is_empty() else null


# ---------------------------------------------------------------- building the list

func _add(id: String, done: bool, act: Array, do: String, why := "", know := "", at: Variant = null) -> void:
	_plan.append({"id": id, "done": done, "act": act, "do": do, "why": why, "know": know, "at": at})


func _place_of(d: Device) -> String:
	return FireKit.spot(d)


func _fetch(part: String, why := "") -> void:
	_add("get_" + part, Kit.has(part), ["fetch", "bins", part], "Take %s from the van." % FireKit.an(Kit.low(part)) if part != "panel_battery" else "Take a pair of panel batteries from the van.", why)


func _on_test() -> void:
	var p: Premises.Place = _job.place
	# Once all is proved the building goes back in service, and these two are over.
	var over: bool = _fixed() and game.alarm.checks().slice(0, -1).all(func(c: Array) -> bool: return c[1])
	_add("test", over or game.watch.on_test(p.id), ["phone", "", "test"], "Call the monitoring station. Put the building on test.", "Every alarm goes to them, and they send Engine 4. On test they only write it down. This call comes before anything that could set the system off.", "Station: on test")
	_add("people", over or p.fire.people_told, ["phone", "", "people"], "Tell the front desk you are testing.", "Otherwise everybody walks out into the car park, and next time they stay in their chairs.", "Front desk: told")


func _read_panel(know: String) -> void:
	_add("panel", _seen.has("panel"), ["panel", "panel", "read the screen"], "Read the fire alarm panel.", "Always the panel first. It names what is wrong and where. The red box in %s." % FireKit.room(_panel().zone_label()) if _panel() else "", know)


func _finish(reset := true) -> void:
	var p: Premises.Place = _job.place
	var s := p.system
	for d: Device in FireFaults.of_kind(p, ["valve"]):
		if not d.valve_open:
			_add("valve", false, ["use", "dev"], "Open the sprinkler valve.", "There is no water in the building until you do.", "", d)
	if FireFaults.of_kind(p, ["riser"]).any(func(d: Device) -> bool: return d.test_valve_open):
		_add("shut_test", false, ["use", "dev"], "Close the inspector's test valve.", "The water has to stop before the panel can be reset.", "", FireFaults.of_kind(p, ["riser"])[0])
	for c: String in game.watch.wiring[p.id].lifted:
		_add("land_" + c, false, ["panel", "panel", "Circuits, LAND"], "Land %s again." % c, "A lifted circuit protects nobody.")
	if reset:
		for d: Device in FireFaults.of_kind(p, ["pull"]):
			if d.latched:
				_add("key", false, ["use", "dev"], "Reset the %s with its key." % _place_of(d), "A pull station stays down until somebody comes with the key. Until then the panel will not reset.", "", d)
		_add("reset", not s.in_alarm and s.troubles.keys().all(func(k: String) -> bool: return not k.begins_with("missing")), ["panel", "panel", "RESET"], "Reset the panel.", "It lets go of every detector and looks at the building afresh. The green light alone means normal.")
	if not FireTrade.round_(_job.kind):
		_add("sign", _job.info.get("signed", false), ["panel", "panel", "Sign the log book"], "Sign the log book in the panel.", "Date, what you did, your name. The fire inspector reads it, and so does the next technician.")
	_add("restore", not game.watch.on_test(p.id), ["phone", "", "restore"], "Call the station again. Put the building back in service.", "Forget this and a real fire tonight goes on a list instead of to the firehouse.", "Station: in service")
	_add("report", false, ["report"], "Everything is done. Open the tablet and file the report.", "Pick what was really wrong.")


func _make() -> void:
	var p: Premises.Place = _job.place
	if p.gap(game.player.global_position) > 60.0 or not game.alarm.set_up():
		_add("go", false, ["go", "site"], "Go to %s, %s." % [p.d.name, p.d.address], "The box at the top left says how far and which way. The tablet ({tablet}) can skip the drive.")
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
	_ring(p, _proved(d))
	_add("hear", _proved(d), ["walk", "dev"], "Go and stand by the %s." % _place_of(d), why, "It sounds", d)


## Starts an alarm with the nearest detector.
func _ring(p: Premises.Place, done: bool) -> void:
	var l := FireFaults.of_kind(p, ["detector"]).filter(func(d: Device) -> bool: return d.system != null and not d.has_meta("dusty"))
	l.sort_custom(func(a: Device, b: Device) -> bool: return a.global_position.distance_squared_to(_panel().global_position) < b.global_position.distance_squared_to(_panel().global_position))
	if l.is_empty():
		return
	_add("ring", done or p.system.audible_active() or _waits(l), ["tester", "dev"], "Set off a detector with the tester.", "A real alarm is the only full test: detector, panel, wires and horns in one.", "", l[0])
	if not done and not p.system.audible_active():
		_add("ring_wait", false, ["wait"], "Wait for the alarm.", "The smoke takes a few seconds to get in.")


func _waits(l: Array) -> bool:
	return l.any(func(d: Device) -> bool: return d._smoke_timer > 0.0)


func _try(d: Device, done: bool, why: String, know := "") -> void:
	_add("try", done or d._smoke_timer > 0.0, ["tester", "dev"], "Test the %s." % _place_of(d), why, know, d)
	if not done and d._smoke_timer > 0.0:
		_add("try_wait", false, ["wait"], "Watch it.", "Its light turns red when it goes into alarm.")


func _pull_latched(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("FIRE ALARM, silenced. A pull station: %s" % FireKit.room(f.dev.zone_label()))
	_add("find", not f.dev.latched, ["use", "dev"], "Find the pull station that is down, and reset it with the key.", "The panel names the room. A pulled handle stays down so that you can see who called.", "The handle is up again", f.dev)
	_finish()


func _ac_power(_p: Premises.Place, w: FireWiring, _f: Dictionary) -> void:
	_read_panel("AC POWER FAILURE: it runs on its batteries")
	_add("think", _seen.has("think") or w.breaker, ["read"], "The lights in the building are on.", "So the building has power and the panel does not. It has a breaker of its own, and somebody was at the electrical panel.")
	_add("breaker", w.breaker, ["use", "breaker"], "Turn the FIRE ALARM breaker back on.", "In the grey electrical panel. It should have a lock on it, so that nobody does this by mistake.", "120 volts at the panel")
	_load(w, "It has lived on its batteries since the breaker was opened. See whether there is anything left in them.")
	_finish(false)


func _load(w: FireWiring, why: String) -> void:
	_add("load", _proved("batteries") or w.load_t >= 0.0, ["panel", "panel", "Power, Load test"], "Load-test the standby batteries.", why, "Batteries hold under load")
	if not _proved("batteries"):
		_add("load_wait", false, ["wait"], "Watch the voltage.", "A good pair stays above 24 volts. A worn pair falls away in seconds.")


func _batteries(_p: Premises.Place, w: FireWiring, _f: Dictionary) -> void:
	_read_panel("BATTERY LOW")
	if w.worn:
		_add("prove", w.loaded != "" or w.load_t >= 0.0, ["panel", "panel", "Power, Load test"], "Load-test the batteries.", "At rest they show 26 volts and look healthy. Make them work for five seconds.", "Under load they fall below 20 volts")
		if w.load_t >= 0.0:
			_add("prove_wait", false, ["wait"], "Watch the voltage.")
		_fetch("panel_battery", "They last four or five years. Both are changed together, never one.")
	_add("fit", not w.worn, ["panel", "panel", "Power, Fit new batteries"], "Fit the new batteries.", "The panel stays on its 120 volts meanwhile, so nobody loses protection.", "New batteries")
	_load(w, "New is not the same as good.")
	_finish(false)


func _ext_used(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("Panel normal. Extinguishers are not wired to it")
	var fixed := _fixed()
	if not fixed:
		var left := FireFaults.mounts(p).filter(func(d: Device) -> bool: return not _job.tried.has(d))
		left.sort_custom(func(a: Device, b: Device) -> bool: return a.global_position.distance_squared_to(game.player.global_position) < b.global_position.distance_squared_to(game.player.global_position))
		if not _job.tried.has(f.dev):
			_add("check_%d" % left.size(), false, ["use", "dev"], "Check the %s." % _place_of(left[0]), "Nobody knows which one it was, so look at them all: needle in the green, pin in, seal unbroken.", "", left[0])
			return
		_fetch(FireKit.part_for(f.dev), "The same kind goes back in the same place. Water on a grease fire, or on something live, makes it worse.")
	_add("swap", fixed, ["use", "dev"], "Hang the full one in its place.", "Even a second's use lets the pressure leak away. It is changed, always.", "A full extinguisher hangs there", f.dev)
	_finish(false)


func _elight_battery(_p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_read_panel("Panel normal. Emergency lights run by themselves")
	if d.battery_low:
		_add("press", d.battery_failed_test or d._test_timer > 0.0, ["use", "dev"], "Press TEST on the emergency light.", "With power on you cannot see that a battery is worn out. TEST takes the power away.", "The lamps died at once", d)
		if not d.battery_failed_test and d._test_timer > 0.0:
			_add("press_wait", false, ["wait"], "Watch the lamps.")
		_fetch("elight_battery")
	_add("fit", not d.battery_low, ["use", "dev"], "Fit the new battery.", "", "New battery", d)
	_add("again", _proved(d), ["use", "dev"], "Press TEST again.", "In a real power cut it has to last an hour and a half.", "The lamps hold", d)
	_finish(false)


func _water_test(p: Premises.Place) -> void:
	var r: Device = FireFaults.of_kind(p, ["riser"])[0]
	_add("flow", _proved(r) or r.test_valve_open, ["use", "dev"], "Open the inspector's test valve on the riser.", "It lets out as much water as one head does. If the switch is good the panel goes into alarm after about ten seconds.", "Water flows to the heads", r)
	if not _proved(r):
		_add("flow_wait", false, ["wait"], "Wait for the waterflow switch.", "The delay is there so that a surge in the street main does not empty the building.")


func _valve_closed(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("SUPERVISORY: a valve is closed")
	_add("open", f.dev.valve_open, ["use", "dev"], "Open the sprinkler control valve.", "The big wheel by the riser. With the stem out it is open. Shut, there is no water at any head in the building.", "The valve is open", f.dev)
	_on_test()
	_water_test(p)
	_finish()


func _head_fused(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("SUPERVISORY: the sprinkler valve is closed")
	if f.dev.fused:
		_fetch("sprinkler_head", "The same temperature and the same thread as the one that opened.")
	_add("head", not f.dev.fused, ["use", "dev"], "Fit the new head in %s." % FireKit.room(f.dev.zone_label()), "Before the valve, not after. An open head is an open tap.", "The head is whole", f.dev)
	_on_test()
	_add("open", f.valve.valve_open, ["use", "dev"], "Open the sprinkler control valve.", "Slowly, in life: water hammer breaks pipes. The supervisory signal clears by itself.", "The valve is open", f.valve)
	_water_test(p)
	_finish()


func _device_missing(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("OPEN CIRCUIT: a detector is missing in %s" % FireKit.room(f.zone))
	var n := FireFaults.there(p, f)
	if n == null:
		_add("see", _seen.has("see"), ["read", "base"], "Look for the empty base on the ceiling.", "Painters take detectors down so that they stay clean, and leave them on a shelf.", "")
		_fetch("smoke_detector")
	_add("fit", n != null, ["use", "base"], "Twist the new detector on to the base.", "", "The detector is back")
	_on_test()
	_add("learn", _proved(n) or n != null and not p.system.troubles.keys().any(func(k: String) -> bool: return k.begins_with("missing")), ["panel", "panel", "RESET"], "Reset the panel so that it takes the new one in.", "It only counts its devices at a reset.")
	if n:
		_try(n, _proved(n), "A detector on a base is not yet a detector that works.", "The new detector works")
	_finish()


func _zone_disabled(p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	_read_panel("ZONE DISABLED: %s" % FireKit.room(f.zone))
	_add("enable", not p.system.zone_option(f.zone, "disabled"), ["panel", "panel", "Zones, ENABLE"], "Enable %s again." % FireKit.room(f.zone), "While it was off, smoke in that room rang nothing.", "Every zone is on")
	_on_test()
	var l := FireFaults.smokes(p).filter(func(q: Device) -> bool: return q.zone_label() == f.zone)
	_try(l[0], l.any(_proved), "Prove that the room is watched again.", "The room is watched")
	_finish()


func _nac_dead(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_read_panel("Panel normal: it does not know that a horn is dead")
	_on_test()
	if not _fixed():
		_ring(p, false)
		_add("walk", _job.tried.has(d), ["walk", "dev"], "Walk through the rooms and look for the one that is quiet.", "Every strobe should flash and every horn should sound. The ring takes you to it.", "The %s stays quiet" % _place_of(d), d)
		_add("volts", _seen.has("volts"), ["meter", "dev"], "Meter it while the alarm runs.", "24 volts there and still quiet: the horn is dead. No volts: the wire is. Two different repairs that look the same.", "24 volts reach it, so the horn itself has failed", d)
		_fetch(FireKit.part_for(d))
	_add("swap", _fixed(), ["use", "dev"], "Change it.", "", "A new horn strobe", d)
	_hear(p, d, "Hear it and see it. A test nobody watched is not a test.")
	_finish()


func _nac_open(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_read_panel("OPEN CIRCUIT on %s: a wire is off behind a horn or strobe" % w.of(d))
	_on_test()
	if not _fixed():
		_ring(p, false)
		_add("walk", _job.tried.has(d), ["walk", "dev"], "Walk along that circuit and look for the one that is quiet.", "The panel knows the circuit, not the place.", "The %s stays quiet" % _place_of(d), d)
		_add("volts", _seen.has("volts"), ["meter", "dev"], "Meter it.", "0 volts, while its neighbours have 24.", "No volts reach it: a wire is off", d)
	_add("wire", _fixed(), ["hold", "dev"], "Take it off the box and put the wire back.", "", "The wire is under its screw", d)
	_hear(p, d, "Now it has to join in.")
	_finish()


func _detector_dusty(_p: Premises.Place, _w: FireWiring, f: Dictionary) -> void:
	var d: Device = f.dev
	_on_test()
	_read_panel("The panel is normal now")
	_add("events", _seen.has("events"), ["panel", "panel", "Events"], "Read the event list.", "Three alarms this week. Look at where they came from.", "All of them from one detector, in %s" % FireKit.room(d.zone_label()))
	_add("clean", _fixed(), ["hold", "dev"], "Open that detector and blow it clean.", "Dust in the chamber scatters light just as smoke does. A steam kettle under it would do the same.", "The dust is out", d)
	_try(d, _proved(d), "Clean is not enough. It has to answer to real smoke.", "It answers to smoke")
	_finish()


func _ground(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	var c := w.of(f.dev)
	_read_panel("GROUND FAULT somewhere on the field wiring")
	_on_test()
	if not _fixed():
		_add("halve", w.lifted.has(c), ["panel", "panel", "Circuits, LIFT"], "Lift the circuits one at a time until the ground fault clears.", "The panel cannot say where it is. Take the wires off, one circuit after another, and watch the trouble. It is %s." % c, "It clears with %s lifted, so the fault is out there" % c)
		_add("ohms", _seen.has("ohms"), ["meter", "dev"], "Meter the devices of %s. Look for the lowest ohms." % c, "Every point reads low, and the wire between adds a little. The lowest reading is the nearest to the fault.", "Lowest at the %s" % _place_of(f.dev), f.dev)
		_fetch("wire_kit")
	_add("wire", _fixed(), ["hold", "dev"], "Take it off the box and free the pinched wire.", "", "Nothing touches ground", f.dev)
	if w.lifted.has(c):
		_add("land", false, ["panel", "panel", "Circuits, LAND"], "Land %s again." % c, "And see that the ground fault stays away.")
	if f.dev.kind() == "pull":
		_add("pull", _proved(f.dev), ["use", "dev"], "Pull that station.", "Its wires have been handled. Prove it.", "It works", f.dev)
	else:
		_hear(p, f.dev, "Its wires have been handled. Prove it.")
	_finish()


func _inspect(p: Premises.Place, w: FireWiring, f: Dictionary) -> void:
	_on_test()
	_read_panel("Panel read")
	_add("load", w.loaded != "" or _proved("batteries") or w.load_t >= 0.0, ["panel", "panel", "Power, Load test"], "Load-test the standby batteries.", "Start with what is quiet. Horns come later.", "Batteries tested")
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
	var valve: Device = FireFaults.of_kind(p, ["valve"])[0]
	_add("shut", _proved(valve) or _job.info.get("shut", false), ["use", "dev"], "Shut the sprinkler valve, to see the panel notice.", "Its switch must show a supervisory signal before the wheel has turned twice.", "", valve)
	_add("open", _proved(valve) and valve.valve_open, ["use", "dev"], "And open it again.", "This is the step nobody may forget.", "Valve switch works", valve)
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
		_add("pull_%d" % pull.size(), false, ["use", "dev"], "Pull the %s." % _place_of(pull[0]), "%d left. They are reset with the key afterwards." % pull.size(), "", pull[0])
		return
	_water_test(p)
	_finish()


## What the inspection has turned up, put right as soon as it has shown itself.
func _mend_flaw(w: FireWiring, f: Dictionary) -> void:
	if _fixed():
		return
	var d: Variant = f.get("dev")
	match f.type:
		"batteries":
			_fetch("panel_battery", "They fell away under load.")
			_add("fit", false, ["panel", "panel", "Power, Fit new batteries"], "Fit the new batteries.")
		"ext_used":
			_fetch(FireKit.part_for(d), "The %s was empty." % _place_of(d))
			_add("swap", false, ["use", "dev"], "Hang the full one in its place.", "", "", d)
		"elight_battery":
			if not d.battery_failed_test:
				_add("wait_l", false, ["wait"], "Watch the lamps.")
				return
			_fetch("elight_battery", "The lamps died at once.")
			_add("fit", false, ["use", "dev"], "Fit the new battery.", "", "", d)
		"nac_dead":
			if _job.tried.has(d):
				_fetch("horn_strobe", "The %s stayed quiet." % _place_of(d))
				_add("swap", false, ["use", "dev"], "Change it.", "", "", d)
		"detector_dead":
			if _job.tried.has(d):
				_fetch("smoke_detector", "The %s did not answer to smoke." % _place_of(d))
				_add("swap", false, ["use", "dev"], "Change it.", "", "", d)
