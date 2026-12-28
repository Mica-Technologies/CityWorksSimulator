class_name TowCoach
extends CrewCoach
## The walk-through for the tow truck: from how the car lies, where the bed is and what holds the car, the one next
## thing to do.

const LESSONS := {
	"to_crash": ["Your first crash", "Warn traffic, winch it on, strap it down, take it in.", "crash"],
	"to_jump": ["A dead battery", "Find out why it won't start, then jump it.", "battery"],
	"to_flat": ["A flat tire", "Nuts, jack, spare, nuts.", "flat"],
	"to_hydrant": ["No keys", "A locked car on a hydrant, and four skates.", "illegal"],
	"to_lock": ["Locked out", "A wedge, a rod and a little patience.", "lockout"],
	"to_mud": ["In the mud", "A slow pull from solid ground.", "stuck"],
	"to_roll": ["On its side", "Bring it over onto its wheels with the winch.", "rollover"],
	"to_two": ["Two cars, one truck", "One on the bed and one on the wheel-lift.", "crash2"],
}


const NEAREST := 9.2                 # from the middle of the truck to the nose of a car, for the bed to come down between them


func _init() -> void:
	lessons = LESSONS
	tells = {"battery": "The meter read 9.4 volts on the battery.", "fuel": "It cranked fine, and the gauge was on E.", "starter": "Good battery, gas in the tank, and only a clunk."}


func tow() -> TowTrade:
	return crew as TowTrade


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"put": return "Look at the outline, {use} when it turns green" if step.id.begins_with("set") else "Look at the ring, {use}"
			"work": return "Hold {work}"
			"lever": return "Hold {use} on the lever, or hold {%s} beside it" % TowTruck.key(step.act[1], step.act[2]) if step.act.size() > 2 else "Hold {use} on the lever"
	return super()


static func a(k: String) -> String:
	return {"hook": "the winch hook", "cone": "the cones", "triangle": "the warning triangles", "broom": "the broom", "absorbent": "the absorbent", "skates": "the skates", "dolly": "the dollies", "jack": "the jack and wrench", "jump": "the jump pack", "can": "the gas can", "kit": "the lockout kit"}.get(k, k)


func _place(k: String) -> Vector3:
	var t := tow().truck
	if k == "hook":
		return (t.bed.get_node("Hook") as Node3D).global_position
	var at: Vector3 = TowTruck.TOOLS[k][0]
	return t.to_global(at + Vector3(signf(at.x) * 0.10, 0.25 if k not in ["broom", "cone"] else 0.35, 0))


func _hold(k: String, why := "") -> bool:
	var h := tow().hands
	if h.held == k:
		return true
	if h.held != "":
		_back()
		return false
	for n in h.lying:
		if is_instance_valid(n) and n.get_meta("what") == k:
			_add("up_" + k, false, ["use"], "Pick up %s." % a(k), "", "", n.global_position + Vector3(0, 0.2, 0))
			return false
	_add("get_" + k, false, ["use"], ("Pull the winch hook off the drum." if k == "hook" else "Get %s from the truck." % a(k)), why, "", _place(k))
	return false


func _back() -> void:
	var k := tow().hands.held
	_add("put_" + k, false, ["use"], "Hang the hook back on the truck." if k == "hook" else "Put %s back on the truck." % a(k), "", "", _place(k))


## The lever on the curb side.
func _lever(what: String, way: float, do: String, why := "") -> void:
	_add("lever_%s_%s" % [what, "a" if way > 0.0 else "b"], false, ["lever", what, way], do, why, "", tow().truck.lever(what, way, 1.0))


func _on(c: Casualty, what: String) -> Node3D:
	return c.get_node_or_null(what)


func _make() -> void:
	var t := tow()
	var tr := t.truck
	var h := t.hands
	if t.at_yard(tr.global_position) and t.active.info.has("cleared"):
		_yard()
		return
	if t.wrong_truck():
		if t.at_yard(tr.global_position):
			_add("flatbed", false, ["press", "{tablet}, then Take the flatbed instead"], "Take the flatbed.", "One car rides on the bed and the other on the wheel-lift.", "", tr.to_global(Vector3(-1.1, 1.55, -2.6)))
		else:
			_add("fetch", false, ["press", "{tablet}, then Go back for the flatbed"], "Go back to the yard for the flatbed.", "The wrecker takes one car at a time, and these two have to come in together.", "", tr.to_global(Vector3(-1.1, 1.55, -2.6)))
		return
	# Set down on the way, in the wrong place: it has to go up again from there.
	var astray: bool = t.active.info.has("cleared") and tr.driver == null and t.cases.any(func(c: Casualty) -> bool: return is_instance_valid(c) and c.where == "road" and c.car.global_position.distance_to(tr.global_position) < 30.0)
	if not t.ready_() or tr.driver == null and away(60.0) and not astray or tr.driver != null and away(25.0, "wheel"):
		_add("drive", false, ["drive"], "Drive to %s." % crew.spot(_job).name, "{map} shows the way. \"%s\" on the Jobs page takes you there and parks you well." % game.bikes.skip(), "", crew.spot(_job).at)
		return
	if tr.driver != null and not _packed_up():
		_add("out", false, ["press", "{use}  get out"], "Stop just past the car and get out.")
		return
	if not t.active.info.has("begun"):
		_add("bar", tr.lights, ["use"], "Turn on the light bar.", "Drivers slow down and move over for it.", "", tr.to_global(Vector3(-1.05, 1.45, -1.32)))
		_add("vest", h.vest, ["use"], "Put on the vest.", "", "", tr.to_global(Vector3(1.05, 1.55, -1.32)))
	if not t.active.info.has("warned") and not t.active.info.has("cleared"):
		if h.held == "" and not t.zone.loose.is_empty() and not t.zone.complete():
			_add("loose", false, ["use"], "Pick this one up. It isn't where it belongs.", t.zone.advice(t.zone.loose[0]) + ".", "", t.zone.loose[0].global_position + Vector3(0, 0.3, 0))
			return
		for k: String in ["triangle", "cone"]:
			var m := t.zone.missing(k)
			if m.is_empty():
				continue
			if not _hold(k, "Triangles go first and farthest out. Drivers need time to see you." if k == "triangle" else "They slant across the lane and move traffic over."):
				return
			_add("set_" + k, false, ["put"], "Set a triangle on its mark. %d to go." % m.size() if k == "triangle" else "Set a cone on its mark. %d to go." % m.size(), "", "", m[0].at + Vector3(0, 0.3, 0))
			return
	if _job.kind == "pole" and not t.active.info.get("clear", false):
		_add("ring", t.active.info.has("rung"), ["press", "{tablet}, then Call the signal shop"], "Call the signal shop before you touch anything.", "The pole is cracked and there are live wires in it.")
		_add("clear", false, ["wait", "Wait"], "Wait until they say the power is off.", "Stay away from the pole.")
		return
	if t.cases.is_empty():
		return
	if t.hopeless() != null:
		_add("hand", false, ["press", "{tablet}, then Call the yard for a hand"], "Call the yard for a hand.", "You can't get this car any farther with what's on the truck. They'll set it on its wheels behind you.", "", tr.to_global(Vector3(-1.1, 1.55, -2.6)))
		return
	match t.papers[t.cases[0]].goal:
		"fix": _fix()
		"free": _free()
		"tow": _tow()


func _packed_up() -> bool:
	return tow().loaded()


# ---------------------------------------------------------------- towing

func _tow() -> void:
	var t := tow()
	var tr := t.truck
	if _job.kind == "starter" and not _starter():
		return
	for c in t.cases:
		for k: String in ["front", "rear", "left", "right", "plate", "vin"]:
			if not t.papers[c].seen.has(k) and c.where == "road":
				# What lies against the ground is looked over once the car is on its wheels.
				if not c.over() or c.to_global(c.get_node(k).position).y - c.car.global_position.y > -0.3:
					_add("note_" + k, false, ["use"], {"plate": "Write down the plate.", "vin": "Write down the VIN.", "front": "Write down the damage in front.", "rear": "Look over the back.", "left": "Look over the left side.", "right": "Look over the right side."}[k], "Before you hook up. Then nobody can say you did it." if k == "front" else "", "", _on(c, k))
					return
	for c in t.cases:
		if c == t.first() and t.boxed_in(c):
			if t.room_behind(c):
				_add("hand", false, ["press", "{tablet}, then Call the yard for a hand"], "Call the yard for a hand.", "Cars are parked too close for your winch. Two people will roll it out on dollies, to right behind your truck.", "", tr.to_global(Vector3(-1.1, 1.55, -2.6)))
			else:
				_add("beside", false, ["press", "{use} at the driver's door"], "Stop in the lane next to it, a little ahead.", "Cars are parked too close for your winch. It gets rolled out behind your truck, and needs room there.", "", c)
			return
	var bed := tr.aboard()
	for c in t.cases:
		if c == bed or c.where == "road" and bed == null and c == t.first():
			if not _load(c):
				return
			bed = c
			break
	for c in t.cases:
		if c.where == "road" and not _lift(c):
			return
	if t.mess and is_instance_valid(t.mess):
		var n := t.mess.next(game.player.global_position)
		if not n.is_empty():
			if _hold(n[0], "It soaks up the oil. A wet road is the next crash." if n[0] == "absorbent" else "Glass cuts tires."):
				_add("mess_" + str(n[0]), false, ["work"], "Pour absorbent on the spill." if n[0] == "absorbent" else "Sweep up the glass and plastic.", "", "", n[1])
			return
	if not _tidy():
		return
	_add("yard", false, ["press", "{tablet}, then Take it to the yard"], "Take it to the yard.", "Drive there, or let the Jobs page take you.", "", tr.to_global(Vector3(-1.1, 1.55, -2.6)))


## Everything between a car on the road and the same car strapped on the bed. True when it is.
func _load(c: Casualty) -> bool:
	var t := tow()
	var tr := t.truck
	var w := tr.winch
	if tr.sort != "flatbed":
		return _lift(c)
	if c.where == "bed":
		if c.tight() == 4 or c.u - c.half() < 0.80 or w.on == c and w.out < 0.65 or tr.flat():
			if tr.tilt > 0.0:
				_lever("tilt", -1.0, "Lower the bed level.", "Keep the hook on. It holds the car.")
				return false
			if tr.slide > 0.0:
				_lever("slide", -1.0, "Slide the bed forward.", "It clicks home on the frame.")
				return false
			for i in 4:
				if c.straps[i] == 0:
					_add("strap_%d" % i, false, ["use"], "Put a strap over the %s wheel." % ["left front", "right front", "left rear", "right rear"][i], "Four of them. Brakes and a hook alone won't hold it.", "", _on(c, "wheel_%d" % i))
					return false
				if c.straps[i] == 1:
					_add("tight_%d" % i, false, ["hold"], "Ratchet it tight.", "", "", _on(c, "wheel_%d" % i))
					return false
			return true
		if w.on != c:
			return _hook(c, "front", "Hook the front tow eye.")
		_lever("winch", 1.0, "Pull it all the way up to the headboard.")
		return false
	if not _upright(c):
		return false
	if w.on == c and w.eye != "front":
		return _unhook()
	var nose := tr.to_local(c.car.to_global(c.eye("front")))
	if tr.slide < 0.05 and w.state == "home" and nose.z < NEAREST:
		var ahead := tr.to_local(c.car.global_position).z > 4.0
		_add("ahead", false, ["press", "{use} at the driver's door"], "Pull ahead a few feet. The bed needs room to come down." if ahead else "Pull past the car, so your tail points at its nose.", "Leave about a car length between the two." if ahead else "The bed is at the back, so the car has to be behind you.", "", c)
		return false
	# The more road there is between them, the farther off to the side it may stand: it is steered in on the way.
	if tr.slide < 0.05 and w.state == "home" and absf(nose.x) > (1.0 if c.stiff() else 0.42 * maxf(nose.z - 8.5, 1.5)):
		_add("line_up", false, ["press", "{use} at the driver's door"], "Move the truck so its tail points straight at the car.", "From off to the side it comes up crooked and slips off the bed.", "", c)
		return false
	if tr.slide < TowTruck.FAR - 0.02:
		_lever("slide", 1.0, "Slide the bed all the way back.", "All the way back makes a gentle ramp.")
		return false
	if not tr.down_():
		_lever("tilt", 1.0, "Tilt the bed until the tail is on the road.")
		return false
	if w.on != c:
		return _hook(c, "front", "Hook the front tow eye.")
	if c.park and t.papers[c].keys:
		_add("neutral", false, ["use"], "Shift it into neutral.", "In park, the front wheels stay locked. The rope is on, so it can't roll away.", "", _on(c, "door"))
		return false
	if c.dragging() > 0:
		if _hold("skates", "Locked wheels don't roll. They drag, and the rope takes the load."):
			var n := 0
			for i in 4:
				if c.locked(c.wheels[i]):
					n = i
			_add("skates", false, ["use"], "Put the skates under the locked wheels.", "", "", _on(c, "wheel_%d" % n))
		return false
	if w.out < 0.9:
		_add("crooked", false, ["press", "Let out rope, then drive ahead a little"], "It's coming up crooked. Let it back down and line up the truck with it.", "The tail has to point straight at the car.", "", c)
		return false
	_lever("winch", 1.0, "Winch it up onto the bed.", "Stand to the side. A rope that snaps comes back fast.")
	return false


func _hook(c: Casualty, eye: String, do: String) -> bool:
	if _hold("hook", "The drum spins free, so you can walk it out."):
		_add("hook_" + eye, false, ["use"], do, "", "", _on(c, "eye_" + eye))
	return false


func _unhook() -> bool:
	var w := tow().truck.winch
	if w.tension > 380.0:
		_lever("winch", -1.0, "Let out some rope.", "The hook only comes off a slack rope.")
	else:
		_add("off_" + w.eye, false, ["use"], "Take the hook off.", "", "", _on(w.on, "eye_" + w.eye))
	return false


func _upright(c: Casualty) -> bool:
	if not c.over():
		return true
	var w := tow().truck.winch
	var to := tow().truck.global_position - c.car.global_position
	if w.state == "home" and (to * Vector3(1, 0, 1)).normalized().dot(-c.car.global_basis.y) < 0.4:
		_add("ahead", false, ["press", "{use} at the driver's door"], "Move the truck to the side the wheels are on, with its tail toward the car.", "The winch pulls the high edge over toward you. From the other side it would only drag the car.", "", c)
		return false
	var high := "left" if c.car.to_global(c.eye("left")).y > c.car.to_global(c.eye("right")).y else "right"
	if w.on != c:
		return _hook(c, high, "Hook the frame, on the edge that's up in the air.")
	_lever("winch", 1.0, "Pull it over, slowly.", "It tips at the balance point and drops onto its wheels. Stay well back.")
	return false


## The other car, by its front wheels. True when it hangs in the wheel-lift.
func _lift(c: Casualty) -> bool:
	var t := tow()
	var tr := t.truck
	if c.where == "lift":
		return true
	if not _upright(c):
		return false
	if tr.winch.state != "home" and tr.winch.on == c:
		return _unhook()
	if tr.under() == c:
		if not tr.armed():
			if t.hands.held != "":
				_back()
				return false
			_add("arms", false, ["use"], "Close the arms around the tires.", "", "", tr.get_node("Bar"))
			return false
		if c.park and t.papers[c].keys:
			_add("neutral", false, ["use"], "Shift this one into neutral.", "Its back wheels have to roll. The arms hold it now, so it stays put.", "", _on(c, "door"))
			return false
		# Whatever still won't roll once it hangs by the bar needs something under it.
		for i: int in [2, 3] if c.meets(tr.bar())[1] > 0.0 else [0, 1]:
			if c.locked(c.wheels[i]) and not c.dolly:
				if _hold("dolly", "One of its trailing wheels is locked and would drag all the way in."):
					_add("dolly", false, ["use"], "Put the trailing wheels on the dollies.", "", "", _on(c, "wheel_%d" % i))
				return false
		if t.hands.held != "":
			_back()
			return false
		_lever("lift", 1.0, "Raise it.")
		return false
	if tr.reach_ < TowTruck.REACH_OUT - 0.03:
		_lever("reach", 1.0, "Reach the wheel-lift all the way out.")
		return false
	if tr.up > 0.09:
		_lever("lift", -1.0, "Lower it to the ground.")
		return false
	if tr.to_local(c.car.global_position).z < tr.to_local(tr.bar().origin).z:
		_add("ahead", false, ["press", "{use} at the driver's door"], "Pull past the car, so your tail points at its nose.", "The wheel-lift is at the back, so the car has to be behind you.", "", c)
		return false
	_add("back", false, ["press", "{use} at the driver's door"], "Back up until the bar is against the front tires.", "Slowly. A few feet are enough.", "", c)
	return false


# ---------------------------------------------------------------- at the yard

func _yard() -> void:
	var t := tow()
	var tr := t.truck
	if tr.driver != null:
		_add("out", false, ["press", "{use}  get out"], "Stop with your tail to the open yard and get out.")
		return
	var c := tr.lifted()
	if c:
		_lever("lift", -1.0, "Lower the car behind you to the ground.")
		return
	if tr.armed():
		_add("arms", false, ["use"], "Take the arms off the tires.", "", "", tr.get_node("Bar"))
		return
	c = tr.aboard()
	if c == null and tr.winch.state == "on":
		c = tr.winch.on
	if c:
		if t.hands.held != "" and tr.winch.state != "hand":
			_back()
			return
		if c.where == "bed":
			if tr.winch.on != c:
				_hook(c, "front", "Hook it up before the straps come off.")
				return
			for i in 4:
				if c.straps[i] > 0:
					_add("loose_%d" % i, false, ["use"], "Take the strap off.", "The hook holds it now.", "", _on(c, "wheel_%d" % i))
					return
			if tr.slide < TowTruck.FAR - 0.02:
				_lever("slide", 1.0, "Slide the bed all the way back.")
				return
			if not tr.down_():
				_lever("tilt", 1.0, "Tilt the bed until the tail is on the ground.")
				return
			_lever("winch", -1.0, "Let it down on the rope.")
			return
		if c.wheels.any(func(q: Dictionary) -> bool: return Casualty.decked(q)):
			_lever("winch", -1.0, "Let it down on the rope.")
			return
		_unhook()
		return
	if t.hands.held != "":
		_back()
		return
	if t.papers.values().any(func(p: Dictionary) -> bool: return not p.stored):
		_add("rolls", false, ["wait", "Wait"], "Wait while the yard hand takes it.")
		return
	# The wrecker's boom may stay where it is.
	if tr.sort == "flatbed" and tr.tilt > 0.0:
		_lever("tilt", -1.0, "Lower the bed level.")
		return
	if tr.sort == "flatbed" and tr.slide > 0.0:
		_lever("slide", -1.0, "Slide the bed forward.")
		return
	_add("form", t.papers.values().all(func(p: Dictionary) -> bool: return p.get("filed", false)), ["use"], "Hand in the form at the impound window.", "It's in the front of the office.", "", t._window_at() + Vector3(0, 0, 0.1))
	_report("The lane is open and the car is in the lot.")


# ---------------------------------------------------------------- getting them going again

func _free() -> void:
	var t := tow()
	var c := t.cases[0]
	var w := t.truck.winch
	if not t.active.info.has("freed") and not t.freed():
		if w.state == "home" and t.truck.to_local(c.car.to_global(c.eye("front"))).z < 6.0:
			_add("ahead", false, ["press", "{use} at the driver's door"], "Pull past the car and stop on the road, so your tail points at its nose.", "It comes out the way it points. The winch is at the back.", "", c)
			return
		if w.on != c:
			_hook(c, "front", "Hook the front tow eye.")
			return
		_lever("winch", 1.0, "Pull it out, slowly.", "Mud lets go all at once. Keep the rope tight and don't jerk it.")
		return
	if w.state == "on":
		_unhook()
		return
	if _tidy():
		_report("They're back on the road.")


func _fix() -> void:
	var t := tow()
	var c := t.cases[0]
	var f: Dictionary = t.active.info.fix
	if not t.fixed():
		match _job.kind:
			"battery", "fuel": _start(c, f)
			"flat": _wheel(c, f)
			"lockout": _lock(c, f)
		return
	if _tidy():
		_report("They can drive on.")


func _starter() -> bool:
	var t := tow()
	var f: Dictionary = t.active.info.fix
	if f.key == "" or f.hood or not f.get("metered", false):
		if f.key != "" and f.get("metered", false):
			_add("hood", false, ["use"], "Close the hood.", "Full battery, gas in the tank, one clunk. It's the starter, and that comes with you.", "", _on(t.cases[0], "hood"))
		else:
			_start(t.cases[0], f)
		return false
	return true


## Three causes, told apart by the key, the gauge and the meter.
func _start(c: Casualty, f: Dictionary) -> void:
	var t := tow()
	if f.key == "" and not f.runs:
		_add("key", false, ["use"], "Turn the key and listen.", "And look at the gas gauge.", "", _on(c, "door"))
		return
	if f.key == "crank":
		if not f.gas:
			if _hold("can", "It cranks, so the battery is fine. The gauge is on E."):
				_add("pour", false, ["hold"], "Pour the gas in.", "", "", _on(c, "cap"))
			return
		_add("key", false, ["use"], "Turn the key.", "", "", _on(c, "door"))
		return
	if not f.hood and not f.runs:
		if t.hands.held != "":
			_back()
			return
		_add("hood", false, ["use"], "Open the hood.", "", "", _on(c, "hood"))
		return
	if not f.get("metered", false):
		_add("meter", false, ["meter"], "Measure the battery.", "Under 11 volts is flat. Around 12.6 is a good one.", "", _on(c, "hood"))
		return
	if not f.runs:
		if f.clamps < 2:
			if _hold("jump", "9.4 volts. That won't turn an engine."):
				_add("clamp", false, ["use"], "Red clamp on the plus post." if f.clamps == 0 else "Black clamp on bare metal, away from the battery.", "", "", _on(c, "hood"))
			return
		_add("key", false, ["use"], "Turn the key.", "", "", _on(c, "door"))
		return
	if f.clamps > 0:
		_add("clamp", false, ["use"], "Take the clamps off.", "Black first, then red.", "", _on(c, "hood"))
		return
	if t.hands.held != "":
		_back()
		return
	_add("hood", false, ["use"], "Close the hood.", "", "", _on(c, "hood"))


func _wheel(c: Casualty, f: Dictionary) -> void:
	if not _hold("jack"):
		return
	var at := _on(c, "wheel_%d" % int(tow().active.info.wheel))
	if f.on:
		_add("turn", false, ["hold"], "Let the car down." if f.up > 0.0 else "Tighten the nuts.", "Across, not round, so the wheel sits flat." if f.up <= 0.0 else "", "", at)
	elif f.off:
		_add("swap", false, ["use"], "Put the spare on.", "", "", at)
	elif f.nuts < 1:
		_add("turn", false, ["hold"], "Crack the nuts loose.", "While the tire still stands on the road, so it can't spin.", "", at)
	elif f.up < 1.0:
		_add("turn", false, ["hold"], "Jack it up.", "", "", at)
	else:
		_add("swap", false, ["use"], "Take the wheel off.", "", "", at)


func _lock(c: Casualty, f: Dictionary) -> void:
	var t := tow()
	_add("ask", t.active.info.has("asked"), ["use"], "Ask the driver whose car it is.", "You don't open a car for just anybody.", "", t.person.global_position + Vector3(0, 1.1, 0) if is_instance_valid(t.person) else null)
	if not t.active.info.has("asked"):
		return
	if _hold("kit"):
		if not f.has("wedge"):
			_add("wedge", false, ["use"], "Wedge the top of the door open a little.", "Without it the rod bends the frame.", "", _on(c, "door"))
		else:
			_add("fish", false, ["hold"], "Reach in with the rod and pull the lock.", "", "", _on(c, "door"))


## Everything back on the truck, the cones last. True when it is.
func _tidy() -> bool:
	var t := tow()
	var h := t.hands
	if t.may_settle():
		_add("settle", false, ["use"], "Give the driver the bill." if _job.kind in TowTrade.BILL else "Tell the driver where to find the car.", "They pay you right here." if _job.kind in TowTrade.BILL else "They'll need their papers at the impound window.", "", t.person.global_position + Vector3(0, 1.1, 0))
		return false
	if h.held != "" and not (TowTruck.HOLDS.has(h.held) and h.count < int(TowHands.FULL[h.held]) and t.zone._all().any(func(n: Node3D) -> bool: return n.get_meta("kind") == h.held)):
		_back()
		return false
	for n in h.lying:
		if is_instance_valid(n):
			_add("up_" + str(n.get_meta("what")), false, ["use"], "Pick up %s." % a(n.get_meta("what")), "", "", n.global_position + Vector3(0, 0.2, 0))
			return false
	for k: String in ["cone", "triangle"]:
		var best := nearest(k, t.zone._all().filter(func(n: Node3D) -> bool: return n.get_meta("kind") == k))
		if best:
			_add("in_" + k, false, ["use"], "Pick up the cones." if k == "cone" else "Pick up the triangles.", "Cones first, triangles last. Traffic is warned until you're gone." if k == "cone" else "", "", best.global_position + Vector3(0, 0.38, 0))
			return false
	return true
