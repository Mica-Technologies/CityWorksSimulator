class_name EngineCoach
extends CrewCoach
## The walk-through of a run with the engine: from the run sheet to the report.

var c: EngineCompany:
	get: return crew as EngineCompany


func _init() -> void:
	lessons = {
		"engine_fire": ["Your first fire", "Gear, engine, hydrant, pump and hose, and then the way in.", "room_fire"],
		"engine_alarm": ["The alarm with no fire", "Read the panel, find the device, and find out what set it off.", "false_alarm"],
		"engine_pipe": ["Raining indoors", "A broken sprinkler, and the valve that stops it.", "pipe"],
		"engine_car": ["Car fire", "The fire hides under the hood until you force it open.", "car_fire"],
		"engine_wires": ["Wires down", "Keep everybody away, and let the power company do its part.", "wires"],
		"engine_help": ["A hand up", "The most common call of all.", "medical"],
	}


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"pry": return "{keys} for the irons, point at it, hold {work}"
			"hold": return "{hands} for your hands, point at it, hold {work}"
			"tic": return "{gauge} for the thermal camera, and look at it"
			"mask": return "{down}"
			"spray": return "Hold {left_mouse} and sweep. {crouch} to stay low"
			"go": return "Walk there"
			"lights": return "{engine_lights}"
			"siren": return "{engine_siren}"
			"drop": return "{next_key}"
			"up": return "Point at it, {use} for each 10 psi"
			"wait": return ""
	return super()


func _on(key: String) -> Vector3:
	return (c.truck.usable[key] as Node3D).global_position


func _make() -> void:
	var i := c.info()
	var scene: bool = i.get("scene", false)
	_roll(i, scene)
	if not scene:
		return
	match crew.active.kind:
		"room_fire": _fire(i)
		"false_alarm": _alarm(i)
		"pipe": _pipe(i)
		"medical":
			_add("bag", i.get("bag", false), ["use"], "Take the medical bag.", "", "", _on("bag"))
			if i.people.is_empty():
				# The building is still being put up.
				_add("door", false, ["wait"], "Take the bag to the front door.", "He's inside, on the ground floor.", "", crew.active.place.door())
			else:
				_add("care", c.did("care") >= 3, ["hold"], "Help him: ask, check, then lift.", "Ask first. Lifting somebody with a broken hip makes it worse.", "", i.people[0].node.global_position + Vector3(0, 0.45, 0))
		"car_fire": _car(i)
		"wires": _wires(i)
	_home()


## In the station, and on the way.
func _roll(i: Dictionary, scene: bool) -> void:
	var aboard := c.truck.driver != null
	var near: bool = c.base() != null and not away(40.0, "station", c.base().gap(game.player.global_position))
	if is_instance_valid(c._sheet):
		_add("sheet", scene or aboard or c.did("sheet") > 0 or not near, ["use"], "Read the run sheet at the printer.", "It says where you're going and what was reported.", "", c._sheet.global_position)
		_add("coat", scene or aboard or c.coat or not near, ["use"], "Put your turnout gear on.", "You won't have time for it there.", "", c._rack.global_position)
	_add("board", scene or aboard, ["use"], "Get in and drive.", "", "", _on("door"))
	_add("lights", scene or c.truck.lights, ["lights"], "Turn the warning lights on.", "They also start the emitter that asks signals ahead for a green.")
	_add("siren", scene or c.truck.siren != "", ["siren"], "Siren on.")
	_add("drive", scene, ["drive"], "Drive to %s." % crew.spot(_job).name, "Look before you go through a light, green or not. Park past the door, and leave it clear.", "", crew.spot(_job).at)
	_add("down", c.truck.driver == null, ["use_seat", "{use} to get out"], "Get out of the engine.")
	if crew.active.kind in ["room_fire", "false_alarm", "pipe", "car_fire"]:
		_add("pack", c.pack.worn, ["use"], "Take an air pack.", "On every alarm, even the hundredth false one.", "", _on("packs"))


func _wait_built() -> void:
	_add("ready", c.info().get("planted", false) and float(c.info().lead) <= 0.0 or crew.active.kind != "room_fire" and c.info().get("planted", false), ["wait"], "Look the building over.", "Smoke, people, doors: a few seconds of looking saves minutes.")


func _panel_of() -> Variant:
	var best: Variant = null
	var p := c.place()
	if p == null or not p.ready:
		return null
	for d: Device in FireFaults.of_kind(p, ["annunciator", "panel"]):
		if best == null or d.global_position.distance_to(p.door()) < (best as Device).global_position.distance_to(p.door()):
			best = d
	return best


func _read_panel() -> void:
	_add("panel", c.did("panel") > 0, ["use"], "Read the alarm panel.", "It names the zone, and the device that went first.", "", _panel_of())


func _water(gone: bool) -> void:
	var i := c.info()
	var h := c._good_hydrant()
	var at: Vector3 = c.net().hydrant_at(h) + Vector3(0, 0.55, 0) if h >= 0 else Vector3.INF
	var on: bool = c._open_hydrant() >= 0
	var hyd: int = i.get("hyd", -1)
	var dry: bool = hyd >= 0 and i.get("dry", {}).has(hyd)
	if h >= 0:
		_add("dry", gone or not dry, ["use"], "This hydrant is dead. Take the line off it.", "It has to go on the city's list, too.", "", c.net().hydrant_at(maxi(hyd, 0)) + Vector3(0, 0.55, 0))
		_add("supply", gone or on or hyd >= 0 or c._out("supply"), ["use"], "Take the supply line from the back.", "The tank lasts five minutes. Or send %s to the hydrant from the Jobs page." % c.mates[1].name_ if c.mates.size() > 1 else "", "", _on("bed"))
		_add("flush", gone or on or hyd >= 0 or c._known(h), ["hold"], "Flush the hydrant for a moment.", "It clears out the grit, and you find out if it's dead before the line is on.", "", at)
		_add("couple", gone or on or hyd >= 0, ["use"], "Screw the line on to the hydrant.", "", "", at)
		_add("wrench", gone or on, ["hold"], "Open the hydrant all the way.", "Half open it washes away the ground under itself.", "", at)
		_add("intake", gone or c.truck.pump.intake_open, ["use"], "Open the main intake.", "", "", _on("intake"))


## The pump first. The line comes last, because with the nozzle in hand nobody gets farther than its hose.
func _pump(gone: bool) -> void:
	var q := c.truck.pump
	_add("shift", gone or q.engaged, ["use"], "Shift the engine to PUMP.", "", "", _on("shift"))
	_add("tank", gone or q.tank_valve, ["use"], "Open the tank to the pump.", "750 gallons, right away.", "", _on("tank"))


## `dry`: when no more water is wanted. A nozzle that lies on the ground has to be picked up again until then.
func _attack(gone: bool, dry := gone) -> void:
	var q := c.truck.pump
	_add("line", gone or c._out("attack"), ["use"], "Pull the crosslay.", "200 feet, with a nozzle on the end.", "", _on("crosslay"))
	_add("gate", gone or q.line_gate, ["use"], "Open Crosslay 1.", "That charges the line.", "", _on("line"))
	_add("throttle", gone or q.throttle * EnginePump.TOP >= 118.0, ["up"], "Throttle up to 120 psi.", "The hose keeps about 70 of it, and 50 are left at the nozzle.", "", _on("throttle"))
	var l: EngineLine = c.lines.get("attack")
	if not dry and c._out("attack") and not l.nozzle_held and is_instance_valid(l._pickup):
		_add("grab", false, ["use"], "Pick the nozzle up.", "", "", l._pickup)


## With the nozzle in hand nobody gets farther than the hose, and that may be short of the engine.
func _leave_the_nozzle() -> void:
	_add("leave", not c._out("attack") or not (c.lines.attack as EngineLine).nozzle_held, ["drop"], "Put the nozzle down.", "You need both hands now. Leave the line where it is until you pack up.")


func _fire(i: Dictionary) -> void:
	_wait_built()
	if not i.get("planted", false):
		return
	var out := c.out()
	_pump(out)
	_water(out)
	_attack(out)
	var p := c.place()
	_add("mask", c.pack.mask or out, ["mask"], "Mask on, at the door.", "One breath of that smoke is enough to put you on the floor.", "", p.door() + Vector3(0, 1, 0))
	_read_panel()
	if is_instance_valid(i.get("jammed")):
		_add("force", c.did("forced") > 0 or i.jammed.is_open, ["pry"], "Force the door.", "Stay low and to the side when it opens.", "", i.jammed)
	_add("spray", out, ["spray"], "Put the fire out.", "Hit what's burning, not the smoke. {mop} changes to fog, which cools the room.".replace("{mop}", Keys.title("mop")), "", _burning(i))
	_leave_the_nozzle()
	_people(i)
	for ri: int in i.rooms:
		_add("room%d" % ri, c.searched(ri), ["go"], "Search the %s." % str(c.sim().rooms[ri].name).to_lower(), "Along the walls, all the way around.", "", _middle(ri))
	_add("fan", i.get("fan", "") != "" or c.did("vented") > 0, ["use"], "Take the fan from the engine.", "Now that the fire is down, blow the smoke out.", "", _on("fan"))
	_add("fan_set", i.get("fan", "") == "set" or c.did("vented") > 0, ["use"], "Set it in front of the door.", "", "", p.door() + Vector3(0, 0.6, 0))
	_add("overhaul", c.did("overhaul") > 0, ["pry"], "Open up where it started.", "Fire hides in walls and under floors. The cause is there too.", "", i.origin)
	_add("tic", i.tic.has(i.room), ["tic"], "Check the room with the thermal camera.", "", "", i.origin)
	_add("vent", c.did("vented") > 0, ["wait"], "Give the fan time to clear the smoke.")
	if i.get("impaired", false):
		var v: Array = FireFaults.of_kind(p, ["valve"])
		if not v.is_empty():
			_add("valve_note", c.did("valve_noted") > 0, ["hold"], "Look at the sprinkler valve and write down how it stands.", "The sprinklers never held this fire. Somebody will ask why.", "", v[0])
	if c.sim().flowing_heads() > 0 or c.did("shut_down") > 0:
		_shut_valve()
	_handover()
	_pack_up()


func _burning(i: Dictionary) -> Vector3:
	var best: Vector3 = i.origin
	var top := 0.0
	# The room it started in first, and then wherever it has spread to.
	for ri: int in [i.room] + range(c.sim().rooms.size()):
		var r: Dictionary = c.sim().rooms[ri]
		for cell: Dictionary in r.cells:
			if cell.burning and cell.q > top:
				top = cell.q
				best = Vector3(cell.x, r.floor_y + 0.4, cell.z)
		if top > 0.0:
			break
	return best


func _middle(ri: int) -> Vector3:
	var r: Dictionary = c.sim().rooms[ri]
	return Vector3((r.rect[0] + r.rect[2]) / 2.0, r.floor_y + 1.0, (r.rect[1] + r.rect[3]) / 2.0)


func _people(i: Dictionary) -> void:
	for n in i.people.size():
		var w: Dictionary = i.people[n]
		if not is_instance_valid(w.node):
			continue
		_add("find%d" % n, w.state != "down", ["hold"], "Pick them up.", "", "", w.node.global_position + Vector3(0, 0.45, 0))
		_add("carry%d" % n, w.state == "safe", ["go"], "Bring them outside.", "Straight out, the way you came in.", "", c.place().door() + (c.place().door() - w.node.global_position).normalized() * 4.0)


func _shut_valve() -> void:
	var v: Array = FireFaults.of_kind(c.place(), ["valve"])
	if not v.is_empty():
		_add("shut", c.sim().flowing_heads() == 0, ["use"], "Shut the sprinkler valve.", "Not before you're sure there's no fire.", "", v[0])


func _handover() -> void:
	_add("hand", c.did("handed") > 0, ["hold"], "Leave a note at the panel for the life safety company.", "The system did its job. It's theirs to check and reset, not yours.", "", _panel_of())


func _pack_up() -> void:
	var q := c.truck.pump
	_add("mask_off", not c.pack.mask, ["mask"], "Mask off.", "The air is clear.")
	_add("line_shut", not q.line_gate, ["use"], "Shut Crosslay 1.", "", "", _on("line"))
	_add("rack", not c._out("attack"), ["use"], "Rack the line.", "", "", _on("crosslay"))
	var h := c._open_hydrant()
	if h >= 0:
		_add("hyd_shut", false, ["hold"], "Shut the hydrant.", "Slowly, or it hammers the main.", "", c.net().hydrant_at(h) + Vector3(0, 0.55, 0))
	_add("intake_shut", not c._out("supply"), ["use"], "Roll up the supply line.", "", "", _on("bed"))
	_add("road", not q.engaged, ["use"], "Shift back to ROAD.", "", "", _on("shift"))
	_add("fan_back", c.info().get("fan", "") == "", ["use"], "Put the fan back.", "", "", _on("fan"))


func _alarm(i: Dictionary) -> void:
	_wait_built()
	if not i.get("planted", false):
		return
	_read_panel()
	var d: Device = i.device
	_add("clue", c.did("clue") > 0, ["hold"], "Go to the device and look at it closely.", "No smoke, no heat. So what did it see?", "", d)
	_add("tic", i.rooms.all(func(ri: int) -> bool: return i.tic.has(ri)), ["tic"], "Look around with the thermal camera.", "You can't smell heat in a wall yet.", "", _middle(i.room) if i.room >= 0 else d.global_position)
	_handover()


func _pipe(i: Dictionary) -> void:
	_wait_built()
	if not i.get("planted", false):
		return
	_read_panel()
	_add("tic", i.tic.has(i.room), ["tic"], "Check the room with the thermal camera.", "A sprinkler opens for a fire far more often than for nothing.", "", _middle(i.room))
	_shut_valve()
	_add("clue", c.did("clue") > 0, ["hold"], "Look at the broken sprinkler.", "", "", i.device)
	_handover()


func _car(i: Dictionary) -> void:
	if c.car == null or not c.things.has("bystander"):
		return
	var out := c.out()
	_add("cones", c.truck.cones or c.did("coned") > 0, ["use"], "Put the cones out.", "More firefighters are hurt by traffic than by car fires.", "", c.truck._rear)
	_add("asked", c.did("asked") > 0, ["use"], "Ask the driver who was in the car.", "", "", c.things.bystander)
	_pump(out)
	_attack(out, c.car.wet > CarFire.SOAK)
	_add("mask", c.pack.mask or out, ["mask"], "Mask on.", "Burning plastic is poison.")
	_add("knock", out or c.car.hood or c.car.q <= 1000.0, ["spray"], "Knock it down from the side.", "Not from the front: bumpers and struts can fly.", "", c.wreck.global_position + Vector3(0, 0.7, 0))
	_add("hood", c.car.hood, ["pry"], "Force the hood.", "What's left is under there, out of reach.", "", c.things.hood)
	_add("spray", out, ["spray"], "Put it out.", "", "", (c.things.hood as Node3D).global_position)
	_add("soak", c.car.wet > CarFire.SOAK, ["spray"], "Keep soaking it.", "Seats light up again by themselves.", "", c.wreck.global_position + Vector3(0, 0.7, 0))
	_leave_the_nozzle()
	_add("cooled", c.did("cooled") > 0, ["tic"], "Check it with the thermal camera.", "", "", c.wreck.global_position + Vector3(0, 0.7, 0))
	_add("clue", c.did("clue") > 0, ["hold"], "Look for the cause.", "", "", c.things.under)
	_pack_up()


func _wires(i: Dictionary) -> void:
	if not c.things.has("wire_use"):
		return
	_add("cones", c.truck.cones or c.did("coned") > 0, ["use"], "Put the cones out.", "", "", c.truck._rear)
	_add("called", c.did("called") > 0, ["page", "{tablet}, then Call the power company"], "Call the power company.", "Only they can make it dead.")
	_add("roll", i.get("tape", false), ["use"], "Take a roll of barrier tape.", "", "", _on("tape"))
	for q in 3:
		_add("tape%d" % q, i.get("tapes", {}).has(q), ["use"], "Tape it off, thirty feet out.", "The ground around a live wire is live too.", "", c.things["tape%d" % q])
	_add("dead", c.did("dead") > 0, ["wait"], "Keep people back until they call.", "")
	_add("clue", c.did("clue") > 0, ["hold"], "See why it came down.", "", "", c.things.why)


func _home() -> void:
	_add("cones_in", not c.truck.cones, ["use"], "Take the cones in.", "", "", c.truck._rear)
	if c.base() == null:
		_report()
		return
	_add("home", c.base().gap(game.player.global_position) < 40.0, ["page", "{tablet}, then Drive back to the station"], "Drive back to the station.", "The whole report is on the computer in the watch office.", "", c.base().at(30, 0, 40))
	if is_instance_valid(c._desk):
		_add("desk", c.at_desk(), ["go"], "Go to the computer in the watch office.", "", "", c._desk.global_position)
	_report("Say what you found, and how you found it.")
