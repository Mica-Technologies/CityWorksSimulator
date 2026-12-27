class_name StreetBoxes
## Two jobs at the small lids in the ground, for places where it never freezes (`water: { hydrants: 'wet' }`): a gate
## valve that sand and scale have seized, and a meter box that a truck has driven over. There the meters lie in a shallow
## box behind the curb, with a valve of their own beside them. What is done is kept in the job (`info.step`, and
## `info.gates` for how far the meter's own valve is open; the gate valve is WaterNet's).

const KINDS := {
	"valve_frozen": ["Valve that won't turn", ["Work order: on the yearly round, this gate valve turned only part of the way. Get it moving before somebody needs it.", "Work order: the crew at last week's break couldn't close this valve and had to shut off two more blocks. Free it."], 55, 390, 1, "Sand and scale had seized the valve"],
	"meter_box": ["Meter box run over", ["A delivery truck drove over the water meter in front of my house. The lid's in pieces and the box is full of water.", "There's a broken lid in the sidewalk with a puddle under it. My kid nearly stepped in."], 45, 340, 0, "A truck had crushed the box and pulled the meter's joint loose"],
}
const PARTS := {"meter_box": ["Meter box and lid", 58, 2], "meter_gaskets": ["Meter gaskets", 6, 6]}
const GUIDE := [
	["Valves that stick", "A gate valve that nobody turns for years fills up with sand and scale. Every one gets turned now and then, all the way closed and all the way open, and the turns are counted.\nWhen it stops halfway, don't force it: the stem bends or snaps, and then you have to dig. Back it off a few turns, which stirs up the grit and lets the water wash it out, and try again. Each time it'll go a little farther. Write the number of turns down for the next crew."],
	["Meter boxes", "It never freezes here, so the meter sits in a shallow box behind the curb, with its own valve right beside it. Lift the lid with the hook on your key, and look before you reach in: black widows like it in there.\nClose the valve before you loosen anything. Afterward, read the pressure and check that the joint stays dry."]]
## How far open it is when it stops: each place holds until it has been backed off once.
const STOPS := [0.7, 0.42, 0.16]
const BACK := 0.12
const TURNS := 2                      # of the small valve at a meter


static func here() -> bool:
	return WetHydrants.here()


static func fit(w: WaterTrade) -> void:
	w.parts = w.parts.merged(PARTS)
	w.guide.append_array(GUIDE)
	w.guide = w.guide.map(func(q: Array) -> Array: return [q[0], q[1].replace("the meter pit", "the meter box")])


static func scene(w: WaterTrade) -> void:
	w.active.info.gates = {"stop": 1.0}


static func valve(w: WaterTrade) -> int:
	return int(w.net.pipes[w._pipe()].v[0])


static func build(w: WaterTrade) -> void:
	if w.active.kind == "valve_frozen":
		_build_valve(w)
	else:
		_build_box(w)


static func checks(w: WaterTrade) -> Array:
	var s: Dictionary = w.active.info.step
	if w.active.kind == "valve_frozen":
		return [["Closed all the way", s.has("home")], ["Wide open again", s.has("home") and w.net.opening(valve(w)) >= 1.0], ["Turns written down", s.has("noted")], ["Lid back on", s.has("noted") and not s.has("off")]]
	return [["Joint sealed", s.has("sealed")], ["New box in", s.has("boxed")], ["Water back on, and the joint dry", s.has("sealed") and s.has("read") and w.active.info.gates.stop >= 1.0], ["Lid on", s.has("boxed") and not s.has("off")]]


## Holding the key on one of the two.
static func turning(w: WaterTrade, key: String, delta: float, quick: bool) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	if not s.has("off"):
		return
	if key == "xstop":
		var now: float = i.gates.stop
		var way: float = w.dir.get(key, -1.0 if now > 0.5 else 1.0)
		w.dir[key] = way
		i.gates.stop = clampf(now + way * delta * (2.4 if quick else 1.2) / TURNS, 0.0, 1.0)
		if i.gates.stop <= 0.0 or i.gates.stop >= 1.0:
			w._held_at_end = true
			w.dir.erase(key)
			w.game.hud.toast("Closed" if i.gates.stop <= 0.0 else "Open", "info")
		if i.gates.stop != now:
			s.erase("read")
		return
	if not s.has("sand"):
		return
	var v := valve(w)
	var turns := w.net.turns(v)
	var now := w.net.opening(v)
	var past := int(s.get("past", 0))
	var least: float = STOPS[past] if past < STOPS.size() and not s.has("home") else 0.0
	var way := _way(w)
	w.dir[key] = way
	if way < 0.0 and now <= least and least > 0.0:
		w._held_at_end = true
		w.dir[key] = 1.0
		w.blame(8, "You forced a stuck valve and bent its stem")
		return
	var to := clampf(now + way * delta * (7.5 if quick else 3.4) / turns, least, 1.0)
	if quick and to < 0.35:
		w._fast += delta
		if w._fast > 0.7:
			w.blame(6, "You turned it too fast, and the pressure wave shook the mains")
	w.net.turn(v, to)
	if way < 0.0 and to <= least:
		w._held_at_end = true
		w.dir[key] = 1.0
		if least > 0.0:
			s.hit = past
			GameState.toast.emit("It stops dead after %d turns. Back it off a little." % roundi((1.0 - to) * turns), "warn")
			w._noise(i.at, "clunk")
		else:
			s.home = true
			GameState.toast.emit("All the way closed, %d turns. Now open it, and count again." % turns, "good")
	elif way > 0.0 and past < STOPS.size() and s.get("hit", -1) == past and to >= STOPS[past] + BACK:
		s.past = past + 1
		w._held_at_end = true
		w.dir[key] = -1.0
		GameState.toast.emit("Something crunches and gives. Try closing it again.", "good")
	elif to >= 1.0:
		w._held_at_end = true
		w.dir.erase(key)
		w.game.hud.toast("Open, %d turns." % turns, "info")


## The job is taken up again: what is drawn follows what was done.
static func again(w: WaterTrade) -> void:
	var s: Dictionary = w.active.info.step
	if w.active.kind == "meter_box":
		_draw_box(w)
	elif s.has("off"):
		_uncover(w)
		w.things.frozen.hold = 9999.0 if s.has("sand") else 2.2


## Which way the key goes next, unless the player turns it round: back from where it stuck, or closed until it has been.
static func _way(w: WaterTrade) -> float:
	var s: Dictionary = w.active.info.step
	return w.dir.get("xstem", 1.0 if s.has("home") or s.get("hit", -1) == int(s.get("past", 0)) else -1.0)


# ---------------------------------------------------------------- the valve

static func _build_valve(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	i.at = w.net.valve_at(valve(w))
	var u := w._use("frozen", i.at + Vector3(0, 0.1, 0), Vector3(0.45, 0.35, 0.45), func() -> String:
			if not s.has("off"):
				return "Valve box, %d inch main" % int(w.net.pipes[w._pipe()].d)
			return "Valve box, full of sand" if not s.has("sand") else "Gate valve, %d of %d turns open" % [roundi(w.net.opening(valve(w)) * w.net.turns(valve(w))), w.net.turns(valve(w))],
		func() -> void: _valve_use(w), func() -> String: return _valve_hint(w),
		func() -> void: _scoop(w), func() -> String:
			if not s.has("off"):
				return ""
			if not s.has("sand"):
				return "Scoop the sand out" if Kit.tool == "hands" else ""
			if Kit.tool != "keys":
				return "Needs the valve key" if not s.has("noted") else ""
			var turns := w.net.turns(valve(w))
			return "%s, %d of %d turns open" % ["Open it" if _way(w) > 0.0 else "Close it", roundi(w.net.opening(valve(w)) * turns), turns], 2.2)
	u.info.turn = "xstem"
	again(w)


static func _valve_hint(w: WaterTrade) -> String:
	var s: Dictionary = w.active.info.step
	if Kit.tool == "keys":
		return "Turn the other way" if s.has("sand") and s.has("off") else ""
	if Kit.tool != "hands":
		return ""
	if not s.has("off"):
		return "Take the lid off" if not s.has("noted") else ""
	if s.has("home") and w.net.opening(valve(w)) >= 1.0 and not s.has("noted"):
		return "Write the turns down"
	# Only on a valve that is open: with the lid on, nobody would get at it again.
	return "Put the lid back" if s.has("noted") and w.net.opening(valve(w)) >= 1.0 else ""


static func _valve_use(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	match _valve_hint(w):
		"Turn the other way": w.dir["xstem"] = -_way(w)
		"Take the lid off":
			if not w.game.truck.cones:
				w.blame(8, "You worked in the street with no cones out")
			s.off = true
			_uncover(w)
		"Write the turns down":
			s.noted = true
			GameState.toast.emit("%d turns, both ways. It's in the book." % w.net.turns(valve(w)), "good")
			return
		"Put the lid back":
			s.erase("off")
			_covered(w)
		_: return
	if Kit.tool == "hands":
		w._noise(i.at, "clunk")


static func _scoop(w: WaterTrade) -> void:
	var s: Dictionary = w.active.info.step
	if Kit.tool != "hands" or not s.has("off") or s.has("sand"):
		return
	s.sand = true
	w.things.frozen.hold = 9999.0
	_uncover(w)
	w._noise(w.active.info.at, "rattle")
	GameState.toast.emit("There's the nut, two feet down.", "good")


## The lid beside its box, and the box open: sand to the top, or the dark with the nut at the bottom.
static func _uncover(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	_covered(w)
	_disc(w, "hole", i.at + Vector3(0, 0.024, 0), 0.105, 0.006, Color(0.012, 0.012, 0.012) if i.step.has("sand") else Color(0.62, 0.47, 0.27))
	# The cast collar of the box, and the sand that was in it in a heap beside it.
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.10
	t.outer_radius = 0.165
	t.rings = 24
	t.ring_segments = 8
	ring.mesh = t
	ring.material_override = _paint(Color(0.16, 0.155, 0.15))
	w._stand("ring", ring, i.at + Vector3(0, 0.014, 0))
	if i.step.has("sand"):
		var heap := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.02
		c.bottom_radius = 0.2
		c.height = 0.09
		c.radial_segments = 14
		heap.mesh = c
		heap.material_override = _paint(Color(0.62, 0.47, 0.27))
		w._stand("heap", heap, i.at + Vector3(0.1, 0.05, -0.42))
	# The lid lies beside it, blue for drinking water, with its raised rim and the bar to lift it by.
	var lid: Vector3 = i.at + Vector3(-0.05, 0.02, 0.42)
	_disc(w, "off", lid, 0.15, 0.035, Color(0.10, 0.30, 0.62))
	_disc(w, "off_in", lid + Vector3(0, 0.016, 0), 0.118, 0.006, Color(0.06, 0.19, 0.42))
	var bar := MeshInstance3D.new()
	var x := BoxMesh.new()
	x.size = Vector3(0.17, 0.014, 0.03)
	bar.mesh = x
	bar.material_override = _paint(Color(0.55, 0.57, 0.60))
	w._stand("off_bar", bar, lid + Vector3(0, 0.024, 0))


static func _covered(w: WaterTrade) -> void:
	for k: String in ["hole", "off", "off_in", "off_bar", "ring", "heap"]:
		if w.things.has(k):
			w.things[k].queue_free()
			w.things.erase(k)


static func _disc(w: WaterTrade, name_: String, at: Vector3, r: float, h: float, c: Color) -> void:
	var m := MeshInstance3D.new()
	var d := CylinderMesh.new()
	d.top_radius = r
	d.bottom_radius = r
	d.height = h
	d.radial_segments = 16
	d.rings = 1
	m.mesh = d
	m.material_override = _paint(c)
	w._stand(name_, m, at)


static func _paint(c: Color) -> StandardMaterial3D:
	var a := StandardMaterial3D.new()
	a.albedo_color = c
	a.roughness = 0.85
	return a


# ---------------------------------------------------------------- the meter box

static func _build_box(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	var f := w.net.hydrants[i.hyd[0]] as Array
	var out := Vector3(f[3], 0, f[4]).normalized()
	i.at = w._drop(w.net.hydrant_at(i.hyd[0]) + Vector3(-out.z, 0, out.x) * 3.2 - out * 0.35)
	i.out = out
	_draw_box(w)
	w._use("box", i.at + Vector3(0, 0.1, 0), Vector3(0.62, 0.35, 0.5), func() -> String: return _box_label(w), func() -> void: _box_use(w), func() -> String: return _box_hint(w), func() -> void: _box_hold(w), func() -> String: return _hold_hint(w), 2.0)
	var u := w._use("stop", i.at + Vector3(-out.z, 0, out.x) * 0.5 + Vector3(0, 0.1, 0), Vector3(0.28, 0.35, 0.4), "The meter's own valve", func() -> void: w.dir["xstop"] = -float(w.dir.get("xstop", -1.0 if i.gates.stop > 0.5 else 1.0)), func() -> String: return "Turn the other way" if Kit.tool == "keys" and s.has("off") else "",
		func() -> void: pass, func() -> String: return w._turn_hint("xstop", i.gates.stop, TURNS) if s.has("off") else "", 9999.0)
	u.info.turn = "xstop"


static func _leaks(w: WaterTrade) -> bool:
	return not w.active.info.step.has("sealed") and w.active.info.gates.stop > 0.0


static func _box_label(w: WaterTrade) -> String:
	var s: Dictionary = w.active.info.step
	if not s.has("off"):
		return "Meter box" if s.has("boxed") else "Meter box, crushed"
	if Kit.tool == "meter":
		return "At the meter: %d psi%s" % [roundi(_psi(w)), ", and the joint drips" if _leaks(w) else ""]
	return "Water meter" + (", under water" if not s.has("bailed") else (", dripping at the joint" if _leaks(w) else ""))


static func _psi(w: WaterTrade) -> float:
	return w.net.psi(w._pipe(), w.active.info.at.y) * (0.0 if w.active.info.gates.stop <= 0.0 else 1.0)


static func _box_hint(w: WaterTrade) -> String:
	var s: Dictionary = w.active.info.step
	if not s.has("off"):
		return "" if s.has("boxed") else ("Hook the lid and lift it" if Kit.tool == "keys" else ("Reach in and lift the lid" if Kit.tool == "hands" else ""))
	if Kit.tool == "meter":
		return "Read the pressure"
	return "Put the lid on" if Kit.tool == "hands" and s.has("boxed") and s.has("read") else ""


static func _box_use(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	match _box_hint(w):
		"Hook the lid and lift it", "Reach in and lift the lid":
			if Kit.tool == "hands":
				w.blame(5, "You reached into a meter box without looking for spiders")
			s.off = true
			GameState.toast.emit("A black widow drops off the lid and hurries away. The box is full of water.", "info")
		"Read the pressure":
			w.game.hud.toast("%d psi%s" % [roundi(_psi(w)), ", and it drips" if _leaks(w) else ", and dry"], "info")
			if s.has("sealed") and i.gates.stop >= 1.0 and _psi(w) > 20.0:
				s.read = true
			return
		"Put the lid on": s.erase("off")
		_: return
	_draw_box(w)
	w._noise(i.at, "clunk")


static func _hold_hint(w: WaterTrade) -> String:
	var s: Dictionary = w.active.info.step
	if not s.has("off") or Kit.tool != "hands" or s.has("boxed"):
		return ""
	if not s.has("bailed"):
		return "Bail it out"
	if not s.has("sealed"):
		return "Put new gaskets in the joint" if Kit.has("meter_gaskets") else "Needs meter gaskets from the truck"
	return "Set a new box around it" if Kit.has("meter_box") else "Needs a meter box and lid from the truck"


static func _box_hold(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	if _hold_hint(w) == "":
		return
	if not s.has("bailed"):
		if _leaks(w):
			GameState.toast.emit("It fills up as fast as you bail. Close the meter's valve first.", "warn")
			return
		s.bailed = true
	elif not s.has("sealed"):
		if i.gates.stop > 0.0:
			w.blame(6, "You loosened a meter with its valve open, and got wet")
			return
		if Kit.draw("meter_gaskets").is_empty():
			return
		s.sealed = true
	else:
		if Kit.draw("meter_box").is_empty():
			return
		s.boxed = true
	_draw_box(w)
	w._noise(i.at, "rattle")


## The box as it is now: crushed, open with water or a meter in it, or new.
static func _draw_box(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	for k: String in w.things.keys():
		if k.begins_with("mb_"):
			w.things[k].queue_free()
			w.things.erase(k)
	var b := Basis.looking_at(i.out, Vector3.UP)
	var grey := _paint(Color(0.46, 0.45, 0.43))
	var lid := _paint(Color(0.13, 0.17, 0.14))
	var put := func(name_: String, size: Vector3, at: Vector3, turn: Basis, mat: Material) -> void:
		var m := MeshInstance3D.new()
		var x := BoxMesh.new()
		x.size = size
		m.mesh = x
		m.material_override = mat
		w._stand("mb_" + name_, m, i.at + b * at)
		m.global_basis = b * turn
	var bad: bool = not s.has("boxed")
	for q: Array in [["a", Vector3(0.62, 0.05, 0.05), Vector3(0, 0.015, -0.205)], ["b", Vector3(0.62, 0.05, 0.05), Vector3(0, 0.015, 0.205)], ["c", Vector3(0.05, 0.05, 0.36), Vector3(-0.285, 0.015, 0)], ["d", Vector3(0.05, 0.05, 0.36), Vector3(0.285, 0.015, 0)]]:
		put.call(q[0], q[1], q[2] + (Vector3(0.02, -0.015, 0) if bad and q[0] in ["a", "d"] else Vector3.ZERO), Basis(Vector3.UP, 0.12) if bad and q[0] in ["a", "d"] else Basis.IDENTITY, grey)
	if not s.has("off"):
		if bad:
			put.call("l1", Vector3(0.27, 0.025, 0.35), Vector3(-0.13, 0.02, 0), Basis(Vector3.BACK, -0.17), lid)
			put.call("l2", Vector3(0.24, 0.025, 0.35), Vector3(0.14, 0.012, 0.02), Basis(Vector3.BACK, 0.22) * Basis(Vector3.UP, 0.2), lid)
		else:
			put.call("l", Vector3(0.52, 0.025, 0.36), Vector3(0, 0.032, 0), Basis.IDENTITY, lid)
		return
	# Flat on the ground beside it, upside up, with the hole for the hook and the ribs that say it is a lid.
	var by: float = w.game.main.world.ground(i.at + b * Vector3(0.1, 0, 0.52), i.at.y, i.at.y + 0.6) - i.at.y
	var turn := Basis(Vector3.UP, 0.3)
	put.call("l", Vector3(0.52, 0.025, 0.36), Vector3(0.1, by + 0.012, 0.52), turn, lid)
	var rib := _paint(Color(0.24, 0.30, 0.25))
	for x: float in [-0.19, -0.095, 0.095, 0.19]:
		put.call("r%d" % roundi(x * 100.0), Vector3(0.02, 0.006, 0.30), Vector3(0.1, by + 0.027, 0.52) + turn * Vector3(x, 0, 0), turn, rib)
	put.call("h", Vector3(0.07, 0.004, 0.03), Vector3(0.1, by + 0.026, 0.52) + turn * Vector3(0, 0, -0.12), turn, _paint(Color(0.01, 0.01, 0.01)))
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.52, 0.36)
	m.mesh = pl
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pit.gdshader")
	for v: Array in [["half_size", Vector2(0.26, 0.18)], ["depth", 0.42], ["pipe_r", 0.045], ["pipe_y", 0.2], ["pipe_color", Color(0.45, 0.24, 0.07)], ["crack", 0.0], ["water", 0.0 if s.has("bailed") else 0.08]]:
		mat.set_shader_parameter(v[0], v[1])
	m.material_override = mat
	w._stand("mb_pit", m, i.at + Vector3(0, 0.03, 0))
	m.global_basis = b


# ---------------------------------------------------------------- the walk-through

static func steps(c: WaterCoach) -> void:
	var w := c.t
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	if w.active.kind == "meter_box":
		var at: Vector3 = (w.things.box as Node3D).global_position
		var stop: Vector3 = (w.things.stop as Node3D).global_position
		var over: bool = s.has("boxed") and s.has("read") and not s.has("off")
		c._add("lid", s.has("off") or over, ["hook"], "Lift the broken lid with the hook on your valve key.", "Don't reach in blind. Black widows live in these boxes.", "", at)
		c._add("stop_c", s.has("sealed") or i.gates.stop <= 0.0, ["turn"], "Close the meter's own valve.", "Only this house loses water.", "", stop)
		c._add("bail", s.has("bailed"), ["hold"], "Bail the box out.", "", "", at)
		c._fetch("meter_gaskets", s.has("sealed"))
		c._add("seal", s.has("sealed"), ["hold"], "Put new gaskets in the meter's joint.", "The truck pushed the box against the meter and pulled the joint open.", "", at)
		c._fetch("meter_box", s.has("boxed"))
		c._add("box", s.has("boxed"), ["hold"], "Set a new box around the meter.", "", "", at)
		c._add("stop_o", over or i.gates.stop >= 1.0, ["turn"], "Open the meter's valve again.", "", "", stop)
		c._add("read", s.has("read"), ["gauge"], "Read the pressure, and see if the joint stays dry.", "", "", at)
		c._add("close", over, ["hands"], "Put the lid on.", "People walk here in the dark.", "", at)
		return
	var at: Vector3 = (w.things.frozen as Node3D).global_position
	var end: bool = s.has("noted") and not s.has("off")
	var past := int(s.get("past", 0))
	var home: bool = s.has("home")
	c._cones()
	c._add("lid", s.has("off") or end, ["hands"], "Take the lid off the valve box.", "", "", at)
	c._add("sand", s.has("sand"), ["hold"], "Scoop the sand out.", "The wind fills these up. The key can't get hold of the nut through it.", "", at)
	for k in STOPS.size():
		c._add("in%d" % k, home or past > k or s.get("hit", -1) == k, ["turn"], "Close the valve until it stops." if k == 0 else "Close it again. It'll go farther this time.", "The block still gets its water from the other end.", "", at)
		c._add("back%d" % k, home or past > k, ["turn"], "Back it off a few turns.", "Never force it: the stem would bend. Backing off stirs up the grit, and the water washes it out.", "", at)
	c._add("home", home, ["turn"], "Close it all the way.", "Nothing holds it now.", "", at)
	c._add("open", w.net.opening(valve(w)) >= 1.0, ["turn"], "Open it all the way, %d turns." % w.net.turns(valve(w)), "The same number both ways means it's really open.", "", at)
	c._add("note", s.has("noted"), ["hands"], "Write the turns down.", "The next crew will know when it's closed.", "", at)
	c._add("shut", not s.has("off"), ["hands"], "Put the lid back.", "", "", at)
