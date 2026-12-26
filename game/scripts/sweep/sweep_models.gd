class_name SweepModels
extends RefCounted
## The street sweeper and what goes with it, built in code at real sizes: the cab and the frame of the road crew's truck, and
## on them a hopper that tips to the back, a head as wide as the truck that blows and sucks between the axles, and a steel
## broom on either side to fetch what lies in the gutter. Also the pile it leaves in the yard and the pipe it takes water at.

const P := RoadModels.P
const HINGE := Vector3(0, 1.16, 2.86)      # the hopper tips about it
const LID := Vector3(0, 2.66, 0.04)        # and its door hangs here: its height, and how far behind that hinge
const BODY := "white"
static var _c := {}


## The hopper seen from behind.
static func _outline(grow := 0.0) -> PackedVector2Array:
	var g := grow
	var out := PackedVector2Array([Vector2(0.62, 1.14 - g), Vector2(1.14 + g, 1.62), Vector2(1.14 + g, 2.50), Vector2(0.96, 2.72 + g), Vector2(-0.96, 2.72 + g), Vector2(-1.14 - g, 2.50), Vector2(-1.14 - g, 1.62), Vector2(-0.62, 1.14 - g)])
	if not Solid.ccw(out):
		out.reverse()
	return out


## Everything that stays on the frame.
static func bed() -> ArrayMesh:
	if _c.has("bed"):
		return _c.bed
	var s := Solid.new()
	TrashModels._chassis(s, P, 3.05)
	for e: float in [-1.0, 1.0]:
		var arc := []
		for i in 11:
			var a := lerpf(0.25, PI - 0.25, i / 10.0)
			arc.append(Vector2(1.45 + cos(a) * 0.63, 0.42 + sin(a) * 0.62))
		s.sheet(arc, minf(e * 0.62, e * 1.13), maxf(e * 0.62, e * 1.13), 0.012, "black")
		# The rails the hopper rests on.
		s.span(Vector3(minf(e * 0.36, e * 0.48), 1.00, -0.95), Vector3(maxf(e * 0.36, e * 0.48), 1.13, 2.95), "frame", 0.01)
		# Water, low on both sides.
		s.rod(Vector3(e * 0.93, 1.27, 0.35), Vector3(e * 0.93, 1.27, 2.55), 0.17, "blue", 18)
		for z: float in [0.60, 1.45, 2.30]:
			s.turned(Vector3(e * 0.93, 1.27, z), Vector3.BACK, [Vector2(0.172, -0.025), Vector2(0.177, -0.025), Vector2(0.177, 0.025), Vector2(0.172, 0.025)], "steel", 18)
		# The bar that carries a broom.
		s.span(Vector3(minf(e * 0.42, e * 0.98), 0.86, -0.44), Vector3(maxf(e * 0.42, e * 0.98), 0.94, -0.30), "yellow", 0.008)
	# The motor of the fan, between the cab and the hopper.
	s.span(Vector3(-0.86, 1.06, -1.10), Vector3(0.86, 2.30, -0.97), "black", 0.02)
	for i in 7:
		s.span(Vector3(-0.78, 1.24 + i * 0.14, -1.115), Vector3(0.78, 1.28 + i * 0.14, -1.10), "worn", 0.002)
	s.tube([Vector3(0.70, 2.28, -1.03), Vector3(0.70, 2.92, -1.03), Vector3(0.70, 3.00, -0.95)], 0.05, "worn", 10)
	# Bumper and plates.
	s.span(Vector3(-1.16, 0.62, 3.04), Vector3(1.16, 0.86, 3.10), "black", 0.015)
	for i in 10:
		s.span(Vector3(-1.10 + i * 0.22, 0.80, 3.102), Vector3(-0.99 + i * 0.22, 0.85, 3.105), "red", 0.0)
		s.span(Vector3(-0.99 + i * 0.22, 0.80, 3.102), Vector3(-0.88 + i * 0.22, 0.85, 3.105), "decal", 0.0)
	# Where the water goes in, on the driver's side.
	s.tube([Vector3(-1.08, 1.27, 2.62), Vector3(-1.14, 1.10, 2.72), Vector3(-1.14, 0.98, 2.72)], 0.032, "steel", 10)
	s.turned(Vector3(-1.14, 0.94, 2.72), Vector3.UP, [Vector2(0.045, 0.0), Vector2(0.050, 0.02), Vector2(0.045, 0.06)], "red", 14)
	# The nozzles in front of the bumper, that lay the dust.
	s.rod(Vector3(-1.10, 0.40, -4.20), Vector3(1.10, 0.40, -4.20), 0.022, "steel", 8)
	_c.bed = s.mesh()
	return _c.bed


## The hopper about its hinge.
static func hopper() -> ArrayMesh:
	if _c.has("hopper"):
		return _c.hopper
	var s := Solid.new()
	s.at = Transform3D(Basis.IDENTITY, -HINGE)
	s.wall(_outline(), -0.92, 2.86, BODY)
	for i in 5:
		s.wall(_outline(0.028), -0.80 + i * 0.86, -0.74 + i * 0.86, BODY)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * 1.142, e * 1.147), 1.86, -0.72), Vector3(maxf(e * 1.142, e * 1.147), 2.02, 2.64), "orange", 0.0)
	# What it breathes out through, and a hatch.
	s.span(Vector3(-0.62, 2.70, -0.80), Vector3(0.62, 2.90, 0.20), "black", 0.03)
	for i in 6:
		s.span(Vector3(-0.56, 2.90, -0.70 + i * 0.15), Vector3(0.56, 2.915, -0.62 + i * 0.15), "worn", 0.002)
	s.span(Vector3(-0.40, 2.72, 1.10), Vector3(0.40, 2.77, 1.90), "grey", 0.02)
	# The mouth, that the door covers.
	s.wall(_outline(-0.06), 2.855, 2.87, "#12100d:0.95")
	_c.hopper = s.mesh()
	return _c.hopper


## Its door, from the hinge at the top down.
static func door() -> ArrayMesh:
	if _c.has("door"):
		return _c.door
	var s := Solid.new()
	s.at = Transform3D(Basis.IDENTITY, -Vector3(0, LID.y, HINGE.z + LID.z))
	s.wall(_outline(0.02), 2.88, 2.94, BODY)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(e * 0.55 - 0.05, 1.24, 2.94), Vector3(e * 0.55 + 0.05, 2.66, 2.98), BODY, 0.01)
	for i in 6:
		s.span(Vector3(-1.02 + i * 0.35, 1.68, 2.941), Vector3(-0.85 + i * 0.35, 1.78, 2.944), "red" if i % 2 else "decal", 0.0)
	_c.door = s.mesh()
	return _c.door


## A broom that stands in the gutter, about the middle of its foot.
static func broom() -> ArrayMesh:
	if _c.has("broom"):
		return _c.broom
	var s := Solid.new()
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.34), Vector2(0.10, 0.34), Vector2(0.12, 0.25), Vector2(0.25, 0.24), Vector2(0.25, 0.20), Vector2(0.0, 0.20)], "yellow", 22)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.15, 0.20), Vector2(0.24, 0.20), Vector2(0.44, 0.03), Vector2(0.30, 0.03), Vector2(0.15, 0.20)], "#2c2a27:0.95", 26)
	for i in 30:
		var a := TAU * i / 30.0
		var o := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-sin(a), 0, cos(a)) * 0.05
		s.rod(o * 0.24 + Vector3(0, 0.20, 0), o * (0.50 if i % 2 else 0.54) + t + Vector3(0, 0.0, 0), 0.011, "#4a463e:0.8", 4)
	_c.broom = s.mesh()
	return _c.broom


## The arm a broom hangs on, from its pivot on the frame out.
static func arm() -> ArrayMesh:
	if not _c.has("arm"):
		var s := Solid.new()
		s.rod(Vector3(0.02, 0.34, 0), Vector3(-0.02, 0.86, 0), 0.03, "steel", 8)
		s.tube([Vector3(0, 0.30, 0), Vector3(0.12, 0.42, 0), Vector3(0.22, 0.36, 0)], 0.035, "yellow", 8)
		s.box(Vector3(0.22, 0.38, 0), Vector3(0.09, 0.07, 0.09), "black", 0.03)
		_c.arm = s.mesh()
	return _c.arm


## The head: a box on skids with rubber skirts, and the hose that goes up into the hopper.
static func head() -> ArrayMesh:
	if _c.has("head"):
		return _c.head
	var s := Solid.new()
	s.span(Vector3(-1.10, 0.10, -0.24), Vector3(1.10, 0.30, 0.24), "yellow", 0.03)
	for z: float in [-0.25, 0.25]:
		s.span(Vector3(-1.08, 0.0, z - 0.012), Vector3(1.08, 0.14, z + 0.012), "rubber", 0.004)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * 1.10, e * 1.13), 0.0, -0.32), Vector3(maxf(e * 1.10, e * 1.13), 0.16, 0.32), "worn", 0.006)
	_c.head = s.mesh()
	return _c.head


static func hose() -> ArrayMesh:
	if not _c.has("hose"):
		var s := Solid.new()
		s.tube([Vector3(0.72, 0.30, 0.45), Vector3(0.80, 0.62, 0.40), Vector3(0.78, 0.95, 0.20), Vector3(0.70, 1.32, 0.05)], 0.15, "hose", 14)
		for i in 6:
			s.turned(Vector3(0.79, 0.46 + i * 0.09, 0.43 - i * 0.02), Vector3.UP, [Vector2(0.150, -0.016), Vector2(0.166, 0.0), Vector2(0.150, 0.016)], "hose", 14)
		_c.hose = s.mesh()
	return _c.hose


# ---------------------------------------------------------------- the yard

## A pile of sweepings, one metre high and two and a half across at full size.
static func pile(n: int, color := "#4b3c28") -> ArrayMesh:
	var key := "pile%d%s" % [n, color]
	if _c.has(key):
		return _c[key]
	var s := Solid.new()
	var f := FastNoiseLite.new()
	f.seed = n
	f.frequency = 0.8
	s.use(color + ":0.97:0:0")
	var at := func(i: int, k: int) -> Vector3:
		var r := i / 9.0
		var a := TAU * k / 24.0
		var p := Vector3(cos(a) * r * 1.3, 0.0, sin(a) * r * 1.3)
		p.y = pow(maxf(0.0, 1.0 - r), 0.85) * (1.0 + 0.4 * f.get_noise_2d(p.x * 2.0, p.z * 2.0)) - 0.02
		return p
	var up := func(i: int, k: int) -> Vector3:
		var o: Vector3 = (at.call(mini(i + 1, 9), k) - at.call(maxi(i - 1, 0), k)).cross(at.call(maxi(i, 1), k - 1) - at.call(maxi(i, 1), k + 1))
		return (o if o.y > 0.0 else -o).normalized() if i > 0 else Vector3.UP
	for i in 9:
		for k in 24:
			var a: Vector3 = at.call(i, k)
			var b: Vector3 = at.call(i, (k + 1) % 24)
			var c: Vector3 = at.call(i + 1, (k + 1) % 24)
			var d: Vector3 = at.call(i + 1, k)
			s.quad4([a, b, c, d], [up.call(i, k), up.call(i, k + 1), up.call(i + 1, k + 1), up.call(i + 1, k)])
	var r := RandomNumberGenerator.new()
	r.seed = n
	for i in 40:
		var u := r.randf_range(0.1, 0.95)
		var a := r.randf() * TAU
		var p := Vector3(cos(a) * u * 1.3, pow(1.0 - u, 0.85) + 0.02, sin(a) * u * 1.3)
		s.box(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.6, 0.6)), p), Vector3(0.05, 0.004, 0.035) * r.randf_range(0.8, 1.6), ["#b0641c", "#d8d5cb", "#8a3b16", "#c08c2a", "#35506e"][r.randi() % 5] + ":0.9", 0.0)
	_c[key] = s.mesh()
	return _c[key]


## The pipe with a hose that fills the truck with water.
static func standpipe() -> ArrayMesh:
	if not _c.has("standpipe"):
		var s := Solid.new()
		s.span(Vector3(-0.30, 0.0, -0.30), Vector3(0.30, 0.08, 0.30), "concrete", 0.01)
		s.rod(Vector3(0, 0.05, 0), Vector3(0, 1.45, 0), 0.06, "blue", 14)
		s.tube([Vector3(0, 1.40, 0), Vector3(0, 1.62, 0), Vector3(0, 1.66, 0.16), Vector3(0, 1.50, 0.30)], 0.05, "blue", 12)
		s.turned(Vector3(0, 1.05, 0.10), Vector3.BACK, [Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.11, 0.025), Vector2(0.0, 0.025)], "red", 18)
		var loop := []
		for i in 25:
			var a := TAU * i / 12.0
			loop.append(Vector3(0.10 + 0.012 * (i / 12), 0.80 + cos(a) * 0.26, sin(a) * 0.24))
		s.tube(loop, 0.032, "hose", 8)
		for e: float in [-1.0, 1.0]:
			s.rod(Vector3(e * 0.55, 0.0, 0.0), Vector3(e * 0.55, 0.95, 0.0), 0.075, "yellow", 14)
		_c.standpipe = s.mesh()
	return _c.standpipe


# ---------------------------------------------------------------- what flies

## Water that lays the dust, dust where there is none, or what pours out of the hopper.
static func stream(parent: Node3D, at: Vector3, what: String, box: Vector3) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	g.local_coords = false
	match what:
		"spray":
			m.direction = Vector3(0, -1, -0.5)
			m.spread = 25.0
			m.initial_velocity_min = 1.2
			m.initial_velocity_max = 2.2
			m.gravity = Vector3(0, -6.0, 0)
			m.scale_min = 0.5
			m.scale_max = 1.1
			m.color = Color(0.72, 0.78, 0.82, 0.8)
			g.amount = 120
			g.lifetime = 0.3
			g.draw_pass_1 = TrashFx._mesh("drop")
		"dust":
			m.direction = Vector3(0, 1, 0.3)
			m.spread = 50.0
			m.initial_velocity_min = 0.4
			m.initial_velocity_max = 1.4
			m.gravity = Vector3(0.2, 0.35, 0.0)
			m.scale_min = 0.7
			m.scale_max = 2.0
			m.angle_min = -180.0
			m.angle_max = 180.0
			m.color_ramp = TrashFx.fade([Color(0.55, 0.48, 0.38, 0.0), Color(0.55, 0.48, 0.38, 0.30), Color(0.60, 0.54, 0.45, 0.0)])
			g.amount = 46
			g.lifetime = 2.2
			g.draw_pass_1 = TrashFx._mesh("smoke")
		"pour":
			m.direction = Vector3(0, -0.4, 1)
			m.spread = 14.0
			m.initial_velocity_min = 0.5
			m.initial_velocity_max = 1.6
			m.gravity = Vector3(0, -9.0, 0)
			m.scale_min = 0.6
			m.scale_max = 1.8
			m.angular_velocity_min = -200.0
			m.angular_velocity_max = 200.0
			g.amount = 220
			g.lifetime = 0.62
			g.draw_pass_1 = _crumb()
	g.process_material = m
	g.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 6, 8))
	g.emitting = false
	parent.add_child(g)
	g.position = at
	return g


static func _crumb() -> Mesh:
	if not _c.has("crumb"):
		var b := BoxMesh.new()
		b.size = Vector3(0.09, 0.035, 0.07)
		var s := StandardMaterial3D.new()
		s.albedo_color = Color(0.20, 0.135, 0.07)
		s.roughness = 0.95
		b.material = s
		_c.crumb = b
	return _c.crumb
