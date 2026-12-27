class_name SweepModels
extends RefCounted
## What goes with a sweeper, built in code at real sizes: the pile it leaves in the yard, the pipe it takes water at, its
## spray and its dust. The truck itself is SweepBody on a DutyCab.

static var _c: Dictionary = Vehicles.also({})


# ---------------------------------------------------------------- the yard

## A pile of sweepings, one metre high and two and a half across at full size. It comes out of the hopper wet, and wet dirt
## is dark.
static func pile(n: int, color := "#2e261b") -> ArrayMesh:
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
