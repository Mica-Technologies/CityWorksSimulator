class_name TowPoints
extends RefCounted
## What can be pointed at on a car that is worked on: its sides, plate and VIN, the tow eyes, the wheels, the hood and
## the driver's door. What each does depends on the job and on what is in the hands.


static func dress(t: TowTrade, c: Casualty) -> void:
	var l := c.half()
	for q: Array in [["front", Vector3(0, 0.72, -l - 0.04), Vector3(1.5, 0.34, 0.16)], ["rear", Vector3(0, 0.95, l + 0.04), Vector3(1.5, 0.30, 0.16)], ["left", Vector3(-0.96, 0.92, 0.55), Vector3(0.14, 0.42, 0.9)], ["right", Vector3(0.96, 0.92, 0.10), Vector3(0.14, 0.42, 1.8)]]:
		var k: String = q[0]
		var u := Usable.make(c, q[1], q[2], {"front": "Front of the car", "rear": "Back of the car", "left": "Left side", "right": "Right side"}[k], func() -> void:
			if hooked(t, c, k):
				t.hook_on(c, k)
			else:
				t.note(c, k), func() -> String:
			if hooked(t, c, k):
				return "Take the hook off"
			return "" if t.papers[c].seen.has(k) else "Write down the damage")
		u.reach = 3.6
		u.name = k
	var p := Usable.make(c, Vector3(0, 0.66, l + 0.16), Vector3(0.42, 0.24, 0.16), func() -> String: return "Plate" + (": " + str(t.papers[c].plate) if t.papers[c].seen.has("plate") else ""), func() -> void: t.note(c, "plate"), func() -> String: return "" if t.papers[c].seen.has("plate") else "Write it down")
	p.reach = 3.6
	p.name = "plate"
	var v := Usable.make(c, Vector3(-0.80, 1.12, -l * 0.42), Vector3(0.32, 0.26, 0.36), "VIN, at the foot of the windshield", func() -> void: t.note(c, "vin"), func() -> String: return "" if t.papers[c].seen.has("vin") else "Write it down")
	v.reach = 3.0
	v.name = "vin"
	for k: String in ["front", "rear", "left", "right"]:
		var at := c.eye(k)
		var out: Vector3 = {"front": Vector3(0, 0, -0.24), "rear": Vector3(0, 0, 0.24), "left": Vector3(-0.10, -0.05, 0), "right": Vector3(0.10, -0.05, 0)}[k]
		var u := Usable.make(c, at + out, Vector3(0.7, 0.26, 0.24) if k in ["front", "rear"] else Vector3(0.22, 0.24, 0.60), {"front": "Front tow eye", "rear": "Rear tow eye", "left": "Frame, left side", "right": "Frame, right side"}[k], func() -> void: t.hook_on(c, k), func() -> String:
			if t.truck.winch.on == c and t.truck.winch.eye == k:
				return "Take the hook off"
			return "Hook it here" if t.hands.held == "hook" else "")
		u.reach = 3.4
		u.name = "eye_" + k
	for i in 4:
		var w: Dictionary = c.wheels[i]
		var u := Usable.make(c, (w.at as Vector3) + Vector3(signf(w.at.x) * 0.20, 0, 0), Vector3(0.18, c.radius() * 2.0, c.radius() * 2.0), _wheel.bind(t, c, i), _press.bind(t, c, i), _what.bind(t, c, i))
		u.second = _ratchet.bind(t, c, i)
		u.second_hint = _tighten.bind(t, c, i)
		u.hold = 0.9
		u.reach = 3.2
		u.name = "wheel_%d" % i
		var out := signf(w.at.x)
		var nuts := [0, 2, 4, 1, 3].map(func(k: int) -> Vector3: return Vector3(-out * 0.10, cos(TAU * k / 5.0) * 0.057, sin(TAU * k / 5.0) * 0.057))
		PowerTool.give(u, "impact", {"nuts": nuts, "way": Vector3(out, 0, 0), "hold": [3.5, 0.9], "when": func() -> bool: return "nuts" in _tighten(t, c, i)})
	var hood := Usable.make(c, Vector3(0.25, 0.98, -l + 0.55), Vector3(0.8, 0.22, 0.7), _hood.bind(t), _open_hood.bind(t), _hood_hint.bind(t))
	hood.reach = 3.2
	hood.name = "hood"
	hood.info.reading = func() -> String: return _volts(t)
	var door := Usable.make(c, Vector3(-0.98, 0.88, -0.42), Vector3(0.14, 0.50, 0.62), _door.bind(t, c), _at_door.bind(t, c), _door_hint.bind(t, c))
	door.second = _fish.bind(t, c)
	door.second_hint = func() -> String: return "Reach for the lock" if t.active.kind == "lockout" and t.hands.held == "kit" and not _fix(t).open else ""
	door.hold = 2.5
	door.reach = 3.0
	door.name = "door"
	var cap := Usable.make(c, Vector3(0.98, 0.88, l * 0.52), Vector3(0.14, 0.26, 0.30), "Gas cap", func() -> void:
		if t.hands.held != "can":
			t.say("You need the gas can."), func() -> String: return "Hold to pour" if t.hands.held == "can" else "")
	cap.second = func() -> void: _pour(t)
	cap.second_hint = func() -> String: return "Pour two gallons in" if t.hands.held == "can" and not _fix(t).get("gas", false) else ""
	cap.hold = 3.0
	cap.reach = 3.0
	cap.name = "cap"


## The hook sits under the bumper, where the bed can hide it: the end of the car above it will do as well.
static func hooked(t: TowTrade, c: Casualty, k: String) -> bool:
	return t.hands.held == "" and t.papers[c].seen.has(k) and t.truck.winch.state == "on" and t.truck.winch.on == c and t.truck.winch.eye == k


static func _fix(t: TowTrade) -> Dictionary:
	return t.active.info.get("fix", {}) if not t.active.is_empty() else {}


# ---------------------------------------------------------------- the wheels

static func _wheel(t: TowTrade, c: Casualty, i: int) -> String:
	if t.active.is_empty():
		return ""
	var w: Dictionary = c.wheels[i]
	var name_: String = ["Left front", "Right front", "Left rear", "Right rear"][i] + " wheel"
	if c.where == "bed":
		return name_ + [", no strap", ", strap loose", ", strapped tight"][c.straps[i]]
	if w.flat:
		return name_ + ", flat"
	if w.skate:
		return name_ + ", on a skate"
	if w.bad:
		return name_ + ", jammed"
	return name_ + (", locked" if c.locked(w) else "")


static func _mine(t: TowTrade, i: int) -> bool:
	return t.active.get("kind", "") == "flat" and t.active.info.get("wheel", -1) == i


static func _what(t: TowTrade, c: Casualty, i: int) -> String:
	if t.active.is_empty():
		return ""
	if c.where == "bed":
		return ["Put a strap over it", "Take the strap off", "Take the strap off"][c.straps[i]]
	if c.where == "lift":
		return ""
	if _mine(t, i):
		var f := _fix(t)
		if t.hands.held == "jack":
			if f.off and not f.on:
				return "Put the spare on"
			return "Take the wheel off" if f.up >= 1.0 and not f.off else ""
		return "You need the jack and wrench" if not f.on else ""
	var w: Dictionary = c.wheels[i]
	if t.hands.held == "skates" and c.dragging() > 0:
		return "Put skates under the locked wheels"
	if t.hands.held == "dolly" and not c.dolly:
		return "Put the wheels on dollies"
	return "It won't roll. It needs a skate" if c.locked(w) and not w.skate and t.papers[c].goal == "tow" else ""


static func _press(t: TowTrade, c: Casualty, i: int) -> void:
	if t.active.is_empty():
		return
	if c.where == "bed":
		if c.straps[i] == 0:
			c.straps[i] = 1
			t.hands.hit("cone", -10.0)
		else:
			if t.truck.tilt > 3.0 and t.truck.winch.on != c:
				t.blame(12, "Took the straps off with nothing else holding the car")
			c.straps[i] = 0
			t.hands.hit("cone", -10.0)
		show_straps(c)
		return
	if _mine(t, i):
		_flat(t, c)
		return
	if t.hands.held == "skates" and c.where == "road":
		if c.over():
			t.say("Get it on its wheels first.")
			return
		for w in c.wheels:
			if c.locked(w):
				w.skate = true
				_skid(c, w)
		t.hands.give()
		t.hands.hit("shovel", -8.0)
	elif t.hands.held == "dolly":
		c.dolly = true
		t.hands.give()
		t.hands.hit("shovel", -8.0)


static func _tighten(t: TowTrade, c: Casualty, i: int) -> String:
	if t.active.is_empty():
		return ""
	if c.where == "bed":
		return "Ratchet it tight" if c.straps[i] == 1 else ""
	if _mine(t, i) and t.hands.held == "jack":
		var f := _fix(t)
		if f.on:
			return "Let the jack down" if f.up > 0.0 else ("Tighten the nuts" if f.tight < 1 else "")
		if f.off:
			return ""
		return "Crack the nuts loose" if f.nuts < 1 else ("Jack it up" if f.up < 1.0 else "")
	return ""


static func _ratchet(t: TowTrade, c: Casualty, i: int) -> void:
	if t.active.is_empty():
		return
	if c.where == "bed":
		if c.straps[i] == 1:
			c.straps[i] = 2
			t.hands.hit("shovel", -4.0)
			show_straps(c)
		return
	if not _mine(t, i) or t.hands.held != "jack":
		return
	t._begun()
	var f := _fix(t)
	if f.on:
		if f.up > 0.0:
			f.up = 0.0
		else:
			f.tight = 1
	elif f.nuts < 1:
		f.nuts = 1
	elif f.up < 1.0:
		f.up = 1.0
	t.hands.hit("shovel", -4.0)
	t._sag(c)


static func _flat(t: TowTrade, c: Casualty) -> void:
	var f := _fix(t)
	if t.hands.held != "jack":
		t.say("Get the jack and wrench from the truck.")
		return
	if f.up < 1.0 and not f.on:
		t.say("Loosen the nuts, then jack it up.")
		return
	if not f.off:
		f.off = true
		_spare(t, c, true)
	elif not f.on:
		f.on = true
		c.wheels[t.active.info.wheel].flat = false
		_spare(t, c, false)
	t.hands.hit("plate", -12.0)
	t._sag(c)


## The wheel that is not on the car, lying beside it.
static func _spare(t: TowTrade, c: Casualty, _off: bool) -> void:
	var w: Dictionary = c.wheels[t.active.info.wheel]
	for n in c.get_children():
		if n.name.begins_with("Spare"):
			n.queue_free()
	var mi := MeshInstance3D.new()
	mi.mesh = TowModels.tool("spare")
	mi.name = "Spare"
	mi.position = Vector3(w.at.x + signf(w.at.x) * 0.85, 0.10, w.at.z + 0.75)
	mi.rotation.z = PI / 2.0
	c.add_child(mi)


static func _skid(c: Casualty, w: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TowModels.tool("skates")
	mi.scale = Vector3(1, 0.35, 1)
	mi.position = Vector3(w.at.x, 0.0, w.at.z)
	c.add_child(mi)


## Everything that shows on a car that is taken up again half done.
static func show_all(t: TowTrade, c: Casualty) -> void:
	show_straps(c)
	for w in c.wheels:
		if w.skate:
			_skid(c, w)
	if t.active.kind == "flat":
		if _fix(t).get("off", false):
			_spare(t, c, true)
		t._sag(c)


## Yellow webbing over each tire, down to the bed.
static func show_straps(c: Casualty) -> void:
	for i in 4:
		var n := c.get_node_or_null("Strap%d" % i)
		if n:
			n.free()
		if c.straps[i] == 0:
			continue
		var at: Vector3 = c.wheels[i].at
		var r := c.radius()
		var s := Solid.new()
		var slack := 0.05 if c.straps[i] == 1 else 0.0
		var line := [Vector3(at.x, 0.01, at.z - r - 0.42)]
		for k in 9:
			var a := lerpf(PI * 0.86, PI * 0.14, k / 8.0)
			line.append(Vector3(at.x, r + sin(a) * (r + 0.015 + slack), at.z - cos(a) * -1.0 * (r + 0.015 + slack)))
		line.append(Vector3(at.x, 0.01, at.z + r + 0.42))
		s.tube(line, 0.02, "yellow", 6)
		s.box(Vector3(at.x, 0.05, at.z + r + 0.40), Vector3(0.05, 0.035, 0.08), "steel", 0.01)
		s.node(c, 0.2).name = "Strap%d" % i


# ---------------------------------------------------------------- a car that will not start

static func _start_job(t: TowTrade) -> bool:
	return t.active.get("kind", "") in ["battery", "fuel", "starter"]


static func _volts(t: TowTrade) -> String:
	if not _start_job(t) or not _fix(t).hood:
		return "0.0 V"
	var f := _fix(t)
	f.metered = true
	if f.runs:
		return "14.2 V"
	return ("12.9 V" if f.clamps == 2 else "9.4 V") if t.active.kind == "battery" else "12.6 V"


static func _hood(t: TowTrade) -> String:
	if not _start_job(t):
		return "Hood"
	var f := _fix(t)
	if not f.hood:
		return "Hood"
	return ["Battery", "Battery, red clamp on", "Battery, both clamps on"][f.clamps]


static func _hood_hint(t: TowTrade) -> String:
	if not _start_job(t):
		return ""
	var f := _fix(t)
	if not f.hood:
		return "Open it"
	if t.hands.held == "jump":
		return "Red clamp on" if f.clamps == 0 else ("Black clamp on" if f.clamps == 1 else "Take the clamps off")
	return "Close it" if t.hands.held == "" else ""


static func _open_hood(t: TowTrade) -> void:
	if not _start_job(t):
		return
	var f := _fix(t)
	if not f.hood:
		f.hood = true
		t._noise(t.cases[0].car.global_position, "clunk")
	elif t.hands.held == "jump":
		if f.clamps < 2:
			f.clamps += 1
			f.jumped = f.clamps == 2
			t._noise(t.cases[0].car.global_position, "relay")
		else:
			f.clamps = 0
	elif t.hands.held == "":
		if f.clamps > 0:
			t.say("The clamps are still on.")
			return
		f.hood = false
		t._noise(t.cases[0].car.global_position, "door")


static func _pour(t: TowTrade) -> void:
	if t.hands.held != "can" or t.active.is_empty():
		return
	var f := _fix(t)
	if f.is_empty() or f.gas:
		return
	f.gas = true
	GameState.toast.emit("Two gallons in.", "good")
	if t.active.kind in ["battery", "starter"]:
		t._poor("guess", 4, "Poured in gas it didn't need")


# ---------------------------------------------------------------- the driver's door

static func _door(t: TowTrade, c: Casualty) -> String:
	if t.active.is_empty():
		return ""
	if t.active.kind == "lockout":
		return "Driver's door, %s" % ("open" if _fix(t).open else "locked")
	return "Driver's door%s" % (", in neutral" if not c.park and t.papers[c].goal == "tow" else "")


static func _door_hint(t: TowTrade, c: Casualty) -> String:
	if t.active.is_empty():
		return ""
	if _start_job(t) and not (t.active.kind == "starter" and _fix(t).key != ""):
		return "Turn the key"
	if t.active.kind == "lockout":
		return "" if _fix(t).open else ("Wedge the door" if t.hands.held == "kit" else "You need the lockout kit")
	if t.papers[c].goal == "tow":
		if not t.papers[c].keys:
			return "Locked, and no keys"
		return "Shift into neutral" if c.park else "Shift into park"
	return ""


static func _at_door(t: TowTrade, c: Casualty) -> void:
	if t.active.is_empty():
		return
	var f := _fix(t)
	if _start_job(t) and not (t.active.kind == "starter" and f.key != ""):
		_key(t)
		return
	if t.active.kind == "lockout":
		if t.hands.held == "kit" and not f.open and not f.has("wedge"):
			f.wedge = true
			t.hands.hit("cone", -12.0)
			GameState.toast.emit("The door gives a finger's width. Now reach in with the rod.", "info")
		return
	if t.papers[c].goal == "tow":
		if not t.papers[c].keys:
			t.say("It's locked, and the keys are gone. Use skates.")
		elif c.over():
			t.say("Not while it's on its side.")
		else:
			c.park = not c.park
			c.wake()
			t._noise(c.car.global_position, "clunk")


static func _key(t: TowTrade) -> void:
	var f := _fix(t)
	if f.runs:
		return
	f.tried = int(f.get("tried", 0)) + 1
	match t.active.kind:
		"battery":
			if f.clamps == 2:
				f.runs = true
			else:
				f.key = "click"
				GameState.toast.emit("Click click click. The dash goes dim. Gas gauge: half.", "info")
		"fuel":
			if f.gas:
				f.runs = true
			else:
				f.key = "crank"
				GameState.toast.emit("It cranks and cranks. Gas gauge: on E.", "info")
		"starter":
			f.key = "clunk"
			GameState.toast.emit("One clunk, then nothing. Lights are bright. Gas gauge: three quarters.", "info")
	if f.runs:
		GameState.toast.emit("It starts!", "good")
		t._noise(t.cases[0].car.global_position, "relay")


static func _fish(t: TowTrade, _c: Casualty) -> void:
	var f := _fix(t)
	if t.active.get("kind", "") != "lockout" or t.hands.held != "kit" or f.open:
		return
	if not f.has("wedge"):
		t._poor("bent", 10, "Forced the rod in without a wedge and bent the door")
	if not t.active.info.has("asked"):
		t._poor("whose", 10, "Opened a car without asking whose it was")
	t._begun()
	f.open = true
	GameState.toast.emit("Click. The door is open, and there are the keys.", "good")
