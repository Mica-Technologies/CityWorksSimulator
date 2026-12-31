class_name TruckRepair
extends Node3D
## The parts of a garbage truck a person gets at with their own hands when it has stopped working: the oil tank with
## its valve and filter, the hose to the packer, the air fittings, the hook of the tailgate, the arm's switch. What is
## wrong is a fault in the Packer; this is where it is seen and put right.

signal mended(what: String)
signal careless(points: int, text: String)

const FITTINGS := 3

var truck: TrashTruck
var bar := false                     # the safety bar is in under the tailgate
var shut := false                    # the valve at the tank
var soaked := false                  # absorbent on the oil
var bad := 1                         # the fitting that leaks air
var soaped := {}
var e := 1.0                         # the side it is on
var tank: Usable
var valve: Usable
var filter: Usable
var hose: Usable
var pool: Usable
var hook: Usable
var prop: Usable
var switch: Usable
var fittings: Array[Usable] = []
var _lever: Node3D
var _rod: Node3D
var _torn: Node3D
var _whole: Node3D
var _rag: Node3D
var _puddle: MeshInstance3D
var _grit: MeshInstance3D
var _mud: Node3D
var _spray: GPUParticles3D
var _bubbles: Array[MeshInstance3D] = []


static func on(t: TrashTruck) -> TruckRepair:
	var r := TruckRepair.new()
	r.truck = t
	t.add_child(r)
	return r


func _ready() -> void:
	var p := truck.p
	e = -1.0 if p.type == "side" else 1.0
	var w := float(p.w)
	var z := lerpf(float(p.axles[0]), float(p.axles[1]), 0.50)
	var out := Vector3(e, 0, 0)
	var at := Vector3(e * (w - 0.20), 0.80, z)
	var s := Solid.new()
	s.box(at, Vector3(0.20, 0.27, 0.42), "steel", 0.05)
	s.box(at + Vector3(e * 0.203, 0.03, 0.30), Vector3(0.004, 0.14, 0.018), "white", 0.0)
	s.box(at + Vector3(e * 0.206, -0.02, 0.30), Vector3(0.003, 0.09, 0.011), "#7a5a18:0.3", 0.0)
	s.turned(at + Vector3(0, 0.27, -0.22), Vector3.UP, [Vector2(0.06, 0.0), Vector2(0.06, 0.05), Vector2(0.045, 0.06), Vector2(0.0, 0.06)], "yellow", 18)
	# The return filter in its can.
	var f := at + Vector3(0, -0.02, 0.62)
	s.turned(f + Vector3(0, -0.18, 0), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.08, 0.02), Vector2(0.08, 0.26), Vector2(0.055, 0.28), Vector2(0.055, 0.34), Vector2(0.0, 0.34)], "white", 22)
	s.turned(f + Vector3(e * 0.07, 0.12, 0), out, [Vector2(0.032, 0.0), Vector2(0.032, 0.02), Vector2(0.0, 0.022)], "chrome", 16)
	s.tube([at + Vector3(0, 0.05, 0.42), at + Vector3(0, 0.10, 0.52), f + Vector3(0, 0.13, 0)], 0.022, "black", 10)
	# Pipes to the pump and the body.
	s.tube([at + Vector3(0, -0.15, -0.42), at + Vector3(0, -0.15, -0.70), at + Vector3(-e * 0.35, -0.10, -0.80)], 0.026, "steel", 10)
	s.turned(at + Vector3(0, -0.15, -0.58), out, [Vector2(0.045, -0.05), Vector2(0.045, 0.05), Vector2(0.0, 0.052)], "#a8843a:0.35:0.8", 16)
	s.node(self, 0.45)
	_lever = Node3D.new()
	_lever.position = at + Vector3(e * 0.06, -0.15, -0.58)
	add_child(_lever)
	s = Solid.new()
	s.box(Vector3(0, 0, 0.07), Vector3(0.006, 0.014, 0.085), "red", 0.004)
	s.node(_lever, 0.1)
	var h0 := at + Vector3(0, 0.24, 0.10)
	var h1 := Vector3(e * (w - 0.10), float(p.floor) + 0.02, z + 1.15)
	_whole = Node3D.new()
	add_child(_whole)
	s = Solid.new()
	s.tube([h0, h0 + Vector3(e * 0.10, 0.16, 0.10), h1 + Vector3(e * 0.06, 0.02, -0.45), h1], 0.021, "black", 12)
	s.turned(h1, Vector3(0, 0, 1), [Vector2(0.030, -0.05), Vector2(0.030, 0.03), Vector2(0.0, 0.035)], "chrome", 6)
	s.node(_whole, 0.4)
	_torn = Node3D.new()
	_torn.visible = false
	add_child(_torn)
	s = Solid.new()
	s.tube([h0, h0 + Vector3(e * 0.12, 0.10, 0.08), h0 + Vector3(e * 0.16, -0.16, 0.22)], [0.021, 0.021, 0.030], "black", 12)
	s.tube([h1, h1 + Vector3(e * 0.05, -0.06, -0.25), h1 + Vector3(e * 0.08, -0.34, -0.36)], [0.021, 0.021, 0.028], "black", 12)
	for i in 7:
		var a := TAU * i / 7.0
		s.rod(h0 + Vector3(e * 0.16, -0.16, 0.22), h0 + Vector3(e * 0.18 + cos(a) * 0.03, -0.24, 0.25 + sin(a) * 0.03), 0.002, "steel", 4)
	s.node(_torn, 0.6)
	tank = _use(at + Vector3(0, 0.30, -0.22), Vector3(0.24, 0.20, 0.24), func() -> String: return "Oil tank, %d%%" % int(truck.packer.oil * 100.0), _fill, func() -> String: return "Pour in the oil" if Kit.has("oil") else ("Full" if truck.packer.oil > 0.8 else "Needs a can of oil from the tool box"))
	valve = _use(at + Vector3(e * 0.05, -0.15, -0.58), Vector3(0.26, 0.18, 0.22), func() -> String: return "Tank valve, %s" % ("shut" if shut else "open"), _turn, func() -> String: return "Open it" if shut else "Shut it")
	filter = _use(f + Vector3(e * 0.02, 0, 0), Vector3(0.22, 0.42, 0.22), func() -> String: return "Oil filter, its needle in the %s" % ("red" if truck.packer.faults.has("slow") else "green"), _change_filter, func() -> String: return "Change it" if Kit.has("oil_filter") else "There's a new one in the tool box")
	hose = _use(h1.lerp(h0, 0.35) + Vector3(e * 0.08, 0.0, 0), Vector3(0.22, 0.34, 0.75), func() -> String: return "Burst hose" if truck.packer.faults.has("hose") else "Packer hose", _fit_hose, func() -> String: return ("Put on the new hose" if Kit.has("hose") else "Needs a hose from the tool box") if truck.packer.faults.has("hose") else "Good")
	for i in FITTINGS:
		var q := at + Vector3(e * 0.10, -0.36, -0.30 + 0.34 * i)
		s = Solid.new()
		s.rod(q - Vector3(e * 0.16, 0, 0), q, 0.011, "#a8843a:0.35:0.8", 8)
		s.turned(q, out, [Vector2(0.018, -0.03), Vector2(0.018, 0.0), Vector2(0.013, 0.004), Vector2(0.0, 0.004)], "#a8843a:0.35:0.8", 6)
		s.tube([q, q + Vector3(e * 0.03, -0.01, 0.04), q + Vector3(0, -0.02, 0.15)], 0.008, "#204a90:0.5", 8)
		s.node(self, 0.3)
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.028
		sm.height = 0.056
		b.mesh = sm
		b.material_override = Solid.glass()
		b.position = q + Vector3(e * 0.012, 0, 0)
		b.visible = false
		add_child(b)
		_bubbles.append(b)
		fittings.append(_use(q, Vector3(0.16, 0.13, 0.20), "Air fitting %d" % (i + 1), _air.bind(i), func() -> String: return "Spray it with soap" if Kit.tool == "keys" else ("Change it" if Kit.has("air_fitting") else "Soap finds the leak: key {keys}" .replace("{keys}", Keys.title("keys")))))
	# The hook the tailgate locks on, and the bar that keeps it from coming down on somebody.
	var gz := float(p.body[1])
	var g := Vector3(e * (w - 0.03), float(p.floor) + 0.12, gz - 0.10)
	s = Solid.new()
	s.box(g, Vector3(0.035, 0.09, 0.06), "steel", 0.012)
	s.turned(g + Vector3(e * 0.03, 0.03, 0.02), out, [Vector2(0.03, 0.0), Vector2(0.03, 0.03), Vector2(0.0, 0.032)], "chrome", 14)
	s.node(self, 0.5)
	_rag = Node3D.new()
	_rag.position = g + Vector3(e * 0.03, -0.02, 0.06)
	_rag.visible = false
	add_child(_rag)
	s = Solid.new()
	for i in 5:
		s.box(Transform3D(Basis.from_euler(Vector3(i * 0.7, i * 1.1, i * 0.5)), Vector3(e * 0.01 * i, -0.045 * i, 0.015 * sin(i * 2.0))), Vector3(0.035, 0.045, 0.012), "white", 0.01, 2)
	s.node(_rag, 0.6)
	hook = _use(g + Vector3(e * 0.03, 0, 0.03), Vector3(0.16, 0.30, 0.26), func() -> String: return "Tailgate hook" + (", a torn bag caught in it" if truck.packer.faults.has("latch") else ""), _clear_hook, func() -> String: return "Pull it out" if truck.packer.faults.has("latch") else "Clean")
	_rod = Node3D.new()
	_rod.position = Vector3(e * (w - 0.02), float(p.floor) + 0.62, gz - 0.06)
	add_child(_rod)
	s = Solid.new()
	s.rod(Vector3.ZERO, Vector3(0, 0, -0.75), 0.018, "yellow", 10)
	s.node(_rod, 0.3)
	prop = _use(_rod.position + Vector3(e * 0.02, 0, -0.35), Vector3(0.14, 0.20, 0.72), func() -> String: return "Safety bar" + (", under the tailgate" if bar else ""), _swing, func() -> String: return "Fold it away" if bar else "Swing it under the tailgate")
	if p.type == "side":
		var q := Vector3(w - 0.06, 1.02, -1.02)
		s = Solid.new()
		s.box(q, Vector3(0.03, 0.05, 0.035), "yellow", 0.008)
		s.turned(q + Vector3(0.03, 0, 0), Vector3.RIGHT, [Vector2(0.014, 0.0), Vector2(0.014, 0.012), Vector2(0.0, 0.013)], "blue", 12)
		s.node(self, 0.2)
		_mud = Node3D.new()
		_mud.position = q + Vector3(0.045, 0.005, 0)
		_mud.visible = false
		add_child(_mud)
		s = Solid.new()
		for i in 4:
			s.box(Transform3D(Basis.from_euler(Vector3(i, i * 2.0, i)), Vector3(0.004 * i, 0.012 * sin(i * 3.0), 0.012 * cos(i * 2.0))), Vector3(0.016, 0.022, 0.020), "#3a2c1c:0.95", 0.008)
		s.node(_mud, 0.9)
		switch = _use(q + Vector3(0.05, 0, 0), Vector3(0.16, 0.20, 0.20), func() -> String: return "Arm switch" + (", caked with dirt" if truck.packer.faults.has("stow") else ""), _wipe, func() -> String: return "Wipe it clean" if truck.packer.faults.has("stow") else "Clean")
	_spray = TrashFx.stream(self, h0 + Vector3(e * 0.18, -0.2, 0.24), "juice", Vector3(0.02, 0.02, 0.02))
	_puddle = MeshInstance3D.new()
	_puddle.top_level = true
	_puddle.visible = false
	_puddle.mesh = blot(1.15, 5)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.020, 0.016, 0.010)
	m.roughness = 0.08
	m.metallic_specular = 0.8
	_puddle.material_override = m
	_puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puddle)
	_grit = MeshInstance3D.new()
	_grit.top_level = true
	_grit.visible = false
	_grit.mesh = blot(1.35, 9)
	m = StandardMaterial3D.new()
	m.albedo_color = Color(0.46, 0.39, 0.29)
	m.roughness = 1.0
	_grit.material_override = m
	_grit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grit)
	pool = _use(Vector3(e * (w + 0.35), 0.10, z + 0.35), Vector3(1.5, 0.16, 1.7), func() -> String: return "Oil on the ground" + (", soaked up" if soaked else ""), _soak, func() -> String: return "" if soaked else ("Spread the absorbent" if Kit.has("absorbent") else "Absorbent is in the tool box"))
	(pool.get_child(0) as CollisionShape3D).disabled = true


## A flat blot, uneven at its edge.
static func blot(r: float, n: int) -> ArrayMesh:
	var f := FastNoiseLite.new()
	f.seed = n
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_normal(Vector3.UP)
	var at := func(k: int) -> Vector3:
		var a := TAU * k / 40.0
		var d := r * (0.78 + 0.5 * f.get_noise_2d(cos(a) * 60.0, sin(a) * 60.0))
		return Vector3(cos(a) * d * 0.7, 0.0, sin(a) * d)
	for k in 40:
		for p: Vector3 in [Vector3.ZERO, at.call(k), at.call(k + 1)]:
			s.set_uv(Vector2(p.x, p.z))
			s.add_vertex(p)
	return s.commit()


func _use(at: Vector3, size: Vector3, name_: Variant, act: Callable, hint: Variant) -> Usable:
	# The side of the truck is solid: what can be worked has to stand a little proud of it.
	var more := float(truck.p.w) + 0.04 - absf(at.x) - size.x / 2.0
	if more > 0.0:
		size.x += more
		at.x += signf(at.x) * more / 2.0
	return Usable.make(self, at, size, name_, act, hint)


func _say(text: String, kind := "warn") -> void:
	GameState.toast.emit(text, kind)


## Puts a fault into the truck.
func break_(what: String, n := 0) -> void:
	var k := truck.packer
	bar = false
	soaked = false
	match what:
		"jam":
			k.faults.jam = "tight"
			for t: Array in [["dresser", 40.0], ["wood", 20.0], ["bag", 9.0]]:
				var i := TrashItem.make(t[0], n + 3, t[1])
				truck.get_parent().add_child(i)
				i.global_position = truck.to_global(truck.hopper_mid() - Vector3(0, 0.5, 0))
				truck.load_(i)
			if k.type == "rear":
				k.slide = 1.0
				k.sweep = 0.42
			else:
				k.ram = 0.55
		"hose":
			k.faults.hose = true
			k.oil = 0.42
		"low":
			k.faults.low = true
			k.oil = 0.30
		"stop":
			# Nothing is broken: somebody has pushed the red button and left it in.
			k.stop = true
		"air":
			k.faults.air = true
			k.air = 74.0
			bad = n % FITTINGS
			soaped = {}
		_:
			k.faults[what] = true
			if what == "latch":
				k.locked = false


## How far a repair has got, for the save.
func kept() -> Dictionary:
	var d := Unfinished.props(self, ["bar", "shut", "soaked", "bad", "soaped"])
	if _puddle.visible:
		d.puddle = _puddle.global_transform
	return d


func keep(d: Dictionary) -> void:
	d = d.duplicate()
	if d.has("puddle"):
		_puddle.global_transform = d.puddle
		_grit.global_transform = _puddle.global_transform.translated(Vector3(0, 0.006, 0))
		_puddle.visible = true
		d.erase("puddle")
	Unfinished.set_props(self, d)


func _fill() -> void:
	if truck.packer.oil > 0.8:
		return
	if truck.packer.faults.has("hose"):
		_say("It would just run out again. Put the hose on first.")
	elif Kit.draw("oil").is_empty():
		_say("There's a can of oil in the tool box.")
	else:
		truck.packer.oil = 1.0
		truck.packer.faults.erase("low")
		mended.emit("oil")


func _turn() -> void:
	shut = not shut
	truck.packer.faults.valve = shut
	if not shut:
		truck.packer.faults.erase("valve")
	truck.play("click", -4.0, 0.7)
	if shut and truck.packer.pto:
		careless.emit(6, "Shut the oil off with the pump running")


func _change_filter() -> void:
	if not Kit.has("oil_filter"):
		_say("There's a new filter in the tool box.")
		return
	if truck.packer.pto:
		careless.emit(10, "Opened the oil filter with the pump running")
		_say("That's hot oil under pressure. Switch the pump off first.", "danger")
		return
	Kit.draw("oil_filter")
	truck.packer.faults.erase("slow")
	truck.play("click", -2.0, 0.6)
	mended.emit("slow")


func _fit_hose() -> void:
	var k := truck.packer
	if not k.faults.has("hose"):
		return
	if not Kit.has("hose"):
		_say("There's a new hose in the tool box.")
		return
	if k.pto:
		careless.emit(12, "Took hold of a hose with the pump running")
		_say("Oil at 2500 psi goes right through skin. Switch the pump off.", "danger")
		return
	if not shut:
		_say("Shut the valve at the tank, or the rest will run out on you.")
		return
	Kit.draw("hose")
	k.faults.erase("hose")
	truck.play("click", -2.0, 0.6)
	mended.emit("hose")


func _soak() -> void:
	if soaked:
		return
	if Kit.draw("absorbent").is_empty():
		_say("There's a bag of absorbent in the tool box.")
		return
	soaked = true
	mended.emit("absorbent")


func _air(i: int) -> void:
	if Kit.tool == "keys":
		soaped[i] = true
		var leaks: bool = truck.packer.faults.has("air") and i == bad
		_say("Bubbles, growing fast. It leaks." if leaks else "No bubbles. This one is tight.", "good" if leaks else "info")
		return
	if not Kit.has("air_fitting"):
		_say("Find the leak first: %s for the soap bottle. New fittings are in the tool box." % Keys.title("keys"))
		return
	Kit.draw("air_fitting")
	if truck.packer.faults.has("air") and i == bad:
		truck.packer.faults.erase("air")
		soaped.erase(i)
		mended.emit("air")
	else:
		careless.emit(4, "Changed an air fitting that wasn't leaking")
		_say("That one was fine. The air is still dropping.")


func _clear_hook() -> void:
	var k := truck.packer
	if not k.faults.has("latch"):
		return
	if k.gate < 0.35:
		_say("The tailgate is resting on it. Raise it first.")
		return
	if not bar:
		careless.emit(15, "Reached under the open tailgate without the safety bar")
		_say("There are two tons over your arm. Safety bar in first.", "danger")
		return
	k.faults.erase("latch")
	mended.emit("latch")


func _swing() -> void:
	if not bar and truck.packer.gate < 0.85:
		_say("The tailgate has to be all the way up.")
		return
	bar = not bar
	truck.play("click", 0.0, 0.7)


func _wipe() -> void:
	var k := truck.packer
	if not k.faults.has("stow"):
		return
	if k.pto and not k.stop:
		careless.emit(12, "Stood in the arm's way with the pump running")
		_say("The arm can move while the pump runs. Switch it off.", "danger")
		return
	k.faults.erase("stow")
	mended.emit("stow")


func _process(delta: float) -> void:
	var k := truck.packer
	_lever.rotation.x = lerp_angle(_lever.rotation.x, -PI / 2.0 if shut else 0.0, minf(1.0, delta * 8.0))
	_rod.rotation.x = lerp_angle(_rod.rotation.x, PI * 0.72 if bar else 0.0, minf(1.0, delta * 6.0))
	if bar and k.gate < 0.86:
		k.gate = 0.86
		if k.held.has("gate"):
			k.held.erase("gate")
			_say("The safety bar is holding it. Fold the bar away first.")
	_rag.visible = k.faults.has("latch")
	if _mud:
		_mud.visible = k.faults.has("stow")
	var burst: bool = k.faults.has("hose")
	_torn.visible = burst
	_whole.visible = not burst
	_spray.emitting = burst and not shut and k.oil > 0.02
	if burst and not _puddle.visible:
		var at := truck.to_global(pool.position)
		at.y = truck._g(at, truck.global_position.y + 1.0) + 0.012
		_puddle.global_transform = Transform3D(Basis(Vector3.UP, truck.global_rotation.y), at)
		_grit.global_transform = _puddle.global_transform.translated(Vector3(0, 0.006, 0))
		_puddle.visible = true
	if _puddle.visible and _puddle.global_position.distance_to(truck.global_position) > 60.0:
		_puddle.visible = false
	_grit.visible = _puddle.visible and soaked
	(pool.get_child(0) as CollisionShape3D).disabled = not _puddle.visible or _puddle.global_position.distance_to(pool.global_position) > 1.0
	for i in FITTINGS:
		_bubbles[i].visible = soaped.has(i) and k.faults.has("air") and i == bad
		_bubbles[i].scale = Vector3.ONE * (0.6 + 0.7 * fmod(Dice.msec() / 900.0, 1.0))
