class_name PlowModels
extends RefCounted
## The plow truck and what works with it, built in code at real sizes. It has the cab and the frame of the road crew's
## truck. On the back is a hopper of salt with a spinner under its tail, in front an eleven-foot blade, a wing on the
## right and a scraper under the frame. Also the loader of the salt shed, the tank of brine and a buried hydrant.

const P := RoadModels.P
const HIGH := 1.02                   # of the blade
static var _c := {}


## The curved face of a blade, seen from its end: [along the truck, up].
static func _face(high: float) -> Array:
	var out := []
	for q: Array in [[-0.12, 0.0], [-0.03, 0.16], [0.0, 0.38], [-0.03, 0.62], [-0.13, 0.86], [-0.28, 1.0]]:
		out.append(Vector2(q[0], q[1] * high))
	return out


## The blade about its pivot: its middle is at x = 0, its foot at y = 0.
static func blade() -> ArrayMesh:
	if _c.has("blade"):
		return _c.blade
	var s := Solid.new()
	var w := SnowField.BLADE / 2.0
	s.sheet(_face(HIGH), -w, w, 0.014, "yellow")
	s.span(Vector3(-w, 0.0, -0.15), Vector3(w, 0.17, -0.11), "worn", 0.004)
	for i in 7:
		var x := -w + 0.06 + i * (w * 2.0 - 0.12) / 6.0
		s.sheet(_face(HIGH).map(func(q: Vector2) -> Vector2: return q + Vector2(0.06, 0.01)), x - 0.015, x + 0.015, 0.09, "yellow")
	for y: float in [0.32, 0.74]:
		s.span(Vector3(-w + 0.04, y, 0.05), Vector3(w - 0.04, y + 0.09, 0.14), "yellow", 0.01)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * w, e * (w - 0.02)), 0.05, -0.30), Vector3(maxf(e * w, e * (w - 0.02)), HIGH, 0.08), "yellow", 0.006)
		s.rod(Vector3(e * (w - 0.04), HIGH - 0.05, -0.22), Vector3(e * (w - 0.04), HIGH + 0.72, -0.22), 0.013, "orange", 8)
		s.rod(Vector3(e * 0.95, 0.42, 0.12), Vector3(e * 0.36, 0.44, 0.60), 0.034, "rod", 10)
	# A rubber flap keeps the snow off the windshield.
	s.span(Vector3(-w, HIGH - 0.02, -0.52), Vector3(w, HIGH + 0.01, -0.26), "rubber", 0.004)
	_c.blade = s.mesh()
	return _c.blade


## What carries the blade: the frame that goes up and down with it.
static func push_frame() -> ArrayMesh:
	if _c.has("push"):
		return _c.push
	var s := Solid.new()
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(e * 0.18, 0.36, 0.10), Vector3(e * 0.55, 0.42, 0.80)], 0.055, "yellow", 8)
	s.span(Vector3(-0.60, 0.34, 0.74), Vector3(0.60, 0.50, 0.86), "black", 0.012)
	s.turned(Vector3(0, 0.30, 0.10), Vector3.UP, [Vector2(0.10, 0.0), Vector2(0.10, 0.20), Vector2(0.0, 0.20)], "steel", 16)
	_c.push = s.mesh()
	return _c.push


## The wing about its hinge behind the right front wheel, straight back along the truck.
static func wing() -> ArrayMesh:
	if _c.has("wing"):
		return _c.wing
	var s := Solid.new()
	var l := 2.45
	# Its face looks to the right and ahead: a flat plate with a curl at the top.
	s.span(Vector3(-0.012, 0.0, 0.0), Vector3(0.012, 0.86, l), "yellow", 0.006)
	s.span(Vector3(-0.02, 0.0, 0.0), Vector3(0.03, 0.14, l), "worn", 0.004)
	s.span(Vector3(0.0, 0.84, 0.0), Vector3(0.14, 0.87, l), "yellow", 0.006)
	for i in 5:
		s.span(Vector3(-0.09, 0.06, 0.08 + i * 0.56), Vector3(-0.01, 0.82, 0.12 + i * 0.56), "yellow", 0.006)
	s.rod(Vector3(0.02, 0.8, l - 0.04), Vector3(0.02, 1.45, l - 0.04), 0.013, "orange", 8)
	_c.wing = s.mesh()
	return _c.wing


static func scraper() -> ArrayMesh:
	if not _c.has("scraper"):
		var s := Solid.new()
		s.sheet(_face(0.42), -1.36, 1.36, 0.02, "worn")
		s.span(Vector3(-0.7, 0.34, 0.0), Vector3(0.7, 0.46, 0.14), "frame", 0.01)
		_c.scraper = s.mesh()
	return _c.scraper


## The frame, the hopper on it with its grate, the chute and the ladder.
static func bed() -> ArrayMesh:
	if _c.has("bed"):
		return _c.bed
	var s := Solid.new()
	RoadModels.under(s, P.axles[1], 3.05)
	for e: float in [-1.0, 1.0]:
		var arc := []
		for i in 11:
			var a := lerpf(0.25, PI - 0.25, i / 10.0)
			arc.append(Vector2(1.45 + cos(a) * 0.63, 0.42 + sin(a) * 0.62))
		s.sheet(arc, minf(e * 0.62, e * 1.13), maxf(e * 0.62, e * 1.13), 0.012, "black")
	s.span(Vector3(-1.05, 1.06, -0.90), Vector3(1.05, 1.13, 2.95), "frame", 0.01)
	# Two sides that slope to the conveyor in the middle.
	for e: float in [-1.0, 1.0]:
		var side := PackedVector2Array([Vector2(e * 0.26, 1.16), Vector2(e * 1.08, 2.02), Vector2(e * 1.08, 2.10), Vector2(e * 1.02, 2.10), Vector2(e * 0.20, 1.20)])
		if not Solid.ccw(side):
			side.reverse()
		s.wall(side, -0.80, 2.70, "orange")
		for i in 6:
			var z := -0.74 + i * 0.67
			s.tube([Vector3(e * 0.34, 1.16, z), Vector3(e * 1.10, 1.96, z)], 0.032, "orange", 6)
			s.rod(Vector3(e * 1.02, 1.13, z), Vector3(e * 1.06, 1.95, z), 0.022, "orange", 6)
		s.tube([Vector3(e * 1.06, 2.10, -0.82), Vector3(e * 1.06, 2.10, 2.72)], 0.035, "orange", 8)
	for z: float in [-0.82, 2.70]:
		var end := PackedVector2Array([Vector2(-0.24, 1.14), Vector2(0.24, 1.14), Vector2(1.06, 2.02), Vector2(1.06, 2.10), Vector2(-1.06, 2.10), Vector2(-1.06, 2.02)])
		if not Solid.ccw(end):
			end.reverse()
		s.wall(end, z, z + 0.02, "orange")
	for i in 15:
		s.rod(Vector3(-1.04, 2.12, -0.70 + i * 0.235), Vector3(1.04, 2.12, -0.70 + i * 0.235), 0.009, "worn", 5)
	# The tail: a chute, and the plate that spins.
	s.span(Vector3(-0.30, 0.74, 2.72), Vector3(0.30, 1.30, 3.02), "worn", 0.012)
	s.rod(Vector3(0, 0.50, 3.05), Vector3(0, 0.80, 3.05), 0.03, "steel", 8)
	# Tanks of brine on both sides, under the hopper.
	for e: float in [-1.0, 1.0]:
		s.rod(Vector3(e * 0.86, 1.36, 0.05), Vector3(e * 0.86, 1.36, 1.75), 0.20, "decal", 18)
	# The fuel tank it is filled at. The wing, folded back, hangs before the one on the right.
	s.rod(Vector3(-0.86, 0.74, -1.12), Vector3(-0.86, 0.74, 0.03), 0.29, "worn", 28)
	for z: float in [-0.95, -0.14]:
		s.turned(Vector3(-0.86, 0.74, z), Vector3.BACK, [Vector2(0.293, -0.03), Vector2(0.297, -0.03), Vector2(0.297, 0.03), Vector2(0.293, 0.03)], "frame", 28)
	# The bar with the brine nozzles, bumper and plates.
	s.rod(Vector3(-1.10, 0.52, 2.62), Vector3(1.10, 0.52, 2.62), 0.028, "steel", 8)
	s.span(Vector3(-1.16, 0.62, 3.04), Vector3(1.16, 0.86, 3.10), "black", 0.015)
	for i in 10:
		s.span(Vector3(-1.10 + i * 0.22, 0.80, 3.102), Vector3(-0.99 + i * 0.22, 0.85, 3.105), "red", 0.0)
		s.span(Vector3(-0.99 + i * 0.22, 0.80, 3.102), Vector3(-0.88 + i * 0.22, 0.85, 3.105), "decal", 0.0)
	# In front: the hitch, and lamps over the blade.
	s.span(Vector3(-0.66, 0.30, -4.36), Vector3(0.66, 0.78, -4.18), "yellow", 0.015)
	for e: float in [-1.0, 1.0]:
		s.rod(Vector3(e * 0.62, 0.70, -4.24), Vector3(e * 0.62, 1.62, -4.24), 0.028, "yellow", 8)
		s.box(Vector3(e * 0.62, 1.70, -4.26), Vector3(0.12, 0.09, 0.07), "black", 0.02)
	s.rod(Vector3(-0.62, 1.58, -4.24), Vector3(0.62, 1.58, -4.24), 0.022, "yellow", 8)
	_c.bed = s.mesh()
	return _c.bed


## The truck from far away in a few plain shapes: all of it but the blade and the wing, or one of those, which move.
static func far(what := "far") -> ArrayMesh:
	if _c.has(what):
		return _c[what]
	var s := Solid.new()
	match what:
		"far_blade":
			var w := SnowField.BLADE / 2.0
			s.span(Vector3(-w, 0.0, -0.14), Vector3(w, 0.18, -0.08), "worn", 0.0)
			s.sheet(_face(HIGH), -w, w, 0.05, "yellow")
		"far_wing":
			var b := wing().get_aabb()
			s.span(b.position.lerp(b.end, 0.02), b.end, "yellow", 0.0)
		_:
			DutyCab.far(s, P.axles[1], 1.0)
			var tub := PackedVector2Array([Vector2(-0.26, 1.14), Vector2(0.26, 1.14), Vector2(1.10, 2.02), Vector2(1.10, 2.12), Vector2(-1.10, 2.12), Vector2(-1.10, 2.02)])
			s.wall(tub, -0.82, 2.72, "orange")
			s.span(Vector3(-0.98, 2.121, -0.70), Vector3(0.98, 2.125, 2.60), "#5f6163:0.8", 0.0)
			s.span(Vector3(-1.05, 1.02, -0.90), Vector3(1.05, 1.13, 2.95), "frame", 0.0)
			s.span(Vector3(-1.16, 0.62, 3.02), Vector3(1.16, 0.86, 3.10), "black", 0.0)
			s.span(Vector3(-0.30, 0.74, 2.72), Vector3(0.30, 1.30, 3.02), "worn", 0.0)
			s.rod(Vector3(-0.86, 0.74, -1.12), Vector3(-0.86, 0.74, 0.03), 0.29, "worn", 8)
			for e: float in [-1.0, 1.0]:
				s.rod(Vector3(e * 0.86, 1.36, 0.05), Vector3(e * 0.86, 1.36, 1.75), 0.20, "decal", 8)
				s.span(Vector3(minf(e * 0.62, e * 1.13), 1.0, 0.90), Vector3(maxf(e * 0.62, e * 1.13), 1.04, 2.0), "black", 0.0)
				s.span(Vector3(e * 0.62 - 0.12, 1.61, -4.33), Vector3(e * 0.62 + 0.12, 1.79, -4.19), "black", 0.0)
				s.span(Vector3(e * 0.62 - 0.03, 0.70, -4.27), Vector3(e * 0.62 + 0.03, 1.62, -4.21), "yellow", 0.0)
			s.span(Vector3(-0.66, 0.30, -4.80), Vector3(0.66, 0.78, -4.18), "yellow", 0.0)
	_c[what] = s.mesh()
	return _c[what]


static func spinner() -> ArrayMesh:
	if not _c.has("spinner"):
		var s := Solid.new()
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.27, 0.012), Vector2(0.0, 0.012)], "steel", 24)
		for i in 4:
			s.box(Transform3D(Basis(Vector3.UP, TAU * i / 4.0), Vector3.ZERO) * Vector3(0.14, 0.035, 0), Vector3(0.012 if i % 2 else 0.12, 0.025, 0.12 if i % 2 else 0.012), "steel", 0.0)
		_c.spinner = s.mesh()
	return _c.spinner


## Salt in the hopper: a long heap, one metre high at full size.
static func heap() -> ArrayMesh:
	if not _c.has("heap"):
		var s := Solid.new()
		s.plate(PackedVector2Array([Vector2(-0.76, 0.0), Vector2(-0.6, 0.18), Vector2(0.0, 0.34), Vector2(2.0, 0.34), Vector2(2.5, 0.18), Vector2(2.66, 0.0)]), -0.55, 0.55, "#b9bbbb:0.95")
		s.plate(PackedVector2Array([Vector2(-0.70, 0.0), Vector2(0.0, 0.12), Vector2(2.0, 0.12), Vector2(2.6, 0.0)]), -0.98, 0.98, "#aeb0b0:0.95")
		_c.heap = s.mesh()
	return _c.heap


## The roll of snow in front of a blade.
static func roll() -> ArrayMesh:
	if not _c.has("roll"):
		var s := Solid.new()
		s.rod(Vector3(-1.55, 0.0, 0.0), Vector3(1.55, 0.0, 0.0), 0.42, "#dfe5ec:0.95:0:0", 18)
		_c.roll = s.mesh()
	return _c.roll


# ---------------------------------------------------------------- the yard

## The loader: a front, a cab over the back wheels, and an arm with a bucket as a part of its own.
static func loader() -> Array:
	if _c.has("loader"):
		return _c.loader
	var s := Solid.new()
	s.box(Vector3(0, 1.05, 1.15), Vector3(0.72, 0.42, 1.05), "yellow", 0.10, 3)
	s.box(Vector3(0, 0.95, -0.75), Vector3(0.42, 0.36, 0.85), "yellow", 0.04)
	s.box(Vector3(0, 0.66, 0.2), Vector3(0.50, 0.12, 1.9), "frame", 0.03)
	for e: float in [-1.0, 1.0]:
		for z: float in [-0.95, 1.35]:
			s.turned(Vector3(e * 0.92, 0.62, z), Vector3.RIGHT * e, [Vector2(0.0, 0.17), Vector2(0.30, 0.15), Vector2(0.34, 0.19), Vector2(0.58, 0.17), Vector2(0.62, 0.10), Vector2(0.62, -0.10), Vector2(0.58, -0.17), Vector2(0.0, -0.17)], "rubber", 28)
			s.turned(Vector3(e * 0.92, 0.62, z), Vector3.RIGHT * e, [Vector2(0.0, 0.19), Vector2(0.28, 0.16), Vector2(0.30, 0.10), Vector2(0.0, 0.10)], "yellow", 20)
		for z: float in [-0.10, 0.92]:
			s.rod(Vector3(e * 0.60, 1.4, z), Vector3(e * 0.56, 2.62, z), 0.045, "black", 8)
	s.box(Vector3(0, 2.68, 0.41), Vector3(0.68, 0.06, 0.62), "yellow", 0.03)
	s.box(Vector3(0, 1.50, 0.45), Vector3(0.24, 0.10, 0.24), "seat", 0.05)
	s.turned(Vector3(0.3, 2.74, 0.75), Vector3.UP, [Vector2(0.07, 0.0), Vector2(0.06, 0.12), Vector2(0.0, 0.14)], "orange", 14)
	var a := Solid.new()
	for e: float in [-1.0, 1.0]:
		a.tube([Vector3(e * 0.38, 0.0, 0.0), Vector3(e * 0.40, 0.08, -0.95), Vector3(e * 0.42, -0.62, -1.75)], 0.075, "yellow", 8)
	var b := [Vector2(-2.55, -0.94), Vector2(-1.90, -0.98), Vector2(-1.72, -0.80), Vector2(-1.68, -0.45), Vector2(-1.85, -0.10)]
	a.sheet(b, -1.15, 1.15, 0.03, "worn")
	for e: float in [-1.0, 1.0]:
		a.plate(PackedVector2Array([Vector2(-2.50, -0.93), Vector2(-1.85, -0.10), Vector2(-1.68, -0.45), Vector2(-1.72, -0.80), Vector2(-1.90, -0.96)]), e * 1.13, e * 1.16, "worn")
	_c.loader = [s.mesh(), a.mesh()]
	return _c.loader


static func brine_tank() -> ArrayMesh:
	if not _c.has("tank"):
		var s := Solid.new()
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.90, 0.0), Vector2(0.90, 2.1), Vector2(0.62, 2.42), Vector2(0.22, 2.50), Vector2(0.22, 2.58), Vector2(0.0, 2.58)], "decal", 36)
		for y: float in [0.5, 1.0, 1.5, 2.0]:
			s.turned(Vector3(0, y, 0), Vector3.UP, [Vector2(0.90, -0.03), Vector2(0.925, 0.0), Vector2(0.90, 0.03)], "decal", 36)
		s.tube([Vector3(0, 0.25, -0.88), Vector3(0, 0.25, -1.10), Vector3(0, 0.80, -1.14), Vector3(0, 0.88, -1.20)], 0.035, "black", 10)
		s.box(Vector3(0, 0.96, -1.18), Vector3(0.12, 0.10, 0.06), "red", 0.02)
		_c.tank = s.mesh()
	return _c.tank


## A heap of snow somebody's blade has left.
static func mound(n: int) -> ArrayMesh:
	var s := Solid.new()
	var f := FastNoiseLite.new()
	f.seed = n
	f.frequency = 0.9
	s.use("#e2e7ee:0.95:0:0")
	var at := func(i: int, k: int) -> Vector3:
		var r := i / 10.0
		var a := TAU * k / 26.0
		var p := Vector3(cos(a) * r * 1.05, 0.0, sin(a) * r * 1.05)
		p.y = 0.80 * pow(maxf(0.0, 1.0 - r * r), 0.7) * (1.0 + 0.45 * f.get_noise_2d(p.x * 2.0, p.z * 2.0)) - 0.03
		return p
	for i in 10:
		for k in 26:
			var a: Vector3 = at.call(i, k)
			var b: Vector3 = at.call(i, (k + 1) % 26)
			var c: Vector3 = at.call(i + 1, (k + 1) % 26)
			var d: Vector3 = at.call(i + 1, k)
			var out := (c - a).cross(b - d)
			out = -out if out.y < 0.0 else out
			s.quad(a, b, c, d, out.normalized() if out.length() > 0.0001 else Vector3.UP)
	return s.mesh()


static func shovel() -> ArrayMesh:
	if not _c.has("shovel"):
		var s := Solid.new()
		s.rod(Vector3(0, 0, -0.55), Vector3(0, 0, 0.60), 0.016, "#a87a45:0.7", 10)
		s.tube([Vector3(-0.07, 0, 0.62), Vector3(-0.05, 0, 0.72), Vector3(0.05, 0, 0.72), Vector3(0.07, 0, 0.62)], 0.014, "black", 8)
		s.sheet([Vector2(-1.02, -0.03), Vector2(-0.80, -0.05), Vector2(-0.60, -0.03), Vector2(-0.54, 0.05)], -0.24, 0.24, 0.006, "blue")
		_c.shovel = s.mesh()
	return _c.shovel


# ---------------------------------------------------------------- what flies

static var _grain: Mesh

## Salt off the spinner, brine from the bar or snow off the blade.
static func stream(parent: Node3D, at: Vector3, what: String) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	g.local_coords = false
	match what:
		"salt":
			m.emission_box_extents = Vector3(0.24, 0.02, 0.24)
			m.direction = Vector3(0, 0.08, 1)
			m.spread = 85.0
			m.flatness = 0.9
			m.initial_velocity_min = 3.0
			m.initial_velocity_max = 7.5
			m.gravity = Vector3(0, -9.8, 0)
			m.color = Color(0.86, 0.86, 0.84)
			g.amount = 260
			g.lifetime = 0.42
			if _grain == null:
				var b := BoxMesh.new()
				b.size = Vector3(0.012, 0.010, 0.012)
				var s := StandardMaterial3D.new()
				s.vertex_color_use_as_albedo = true
				b.material = s
				_grain = b
			g.draw_pass_1 = _grain
		"brine":
			m.emission_box_extents = Vector3(1.1, 0.01, 0.02)
			m.direction = Vector3.DOWN
			m.spread = 6.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 3.0
			m.gravity = Vector3(0, -9.8, 0)
			m.color = Color(0.70, 0.76, 0.80)
			g.amount = 160
			g.lifetime = 0.2
			g.draw_pass_1 = TrashFx._mesh("drop")
		"snow":
			m.emission_box_extents = Vector3(1.4, 0.15, 0.2)
			m.direction = Vector3(1, 0.7, -0.4)
			m.spread = 28.0
			m.initial_velocity_min = 1.5
			m.initial_velocity_max = 5.0
			m.gravity = Vector3(0, -6.0, 0)
			m.scale_min = 0.35
			m.scale_max = 1.1
			m.angle_min = -180.0
			m.angle_max = 180.0
			m.color_ramp = TrashFx.fade([Color(0.88, 0.91, 0.96, 0.0), Color(0.88, 0.91, 0.96, 0.42), Color(0.88, 0.91, 0.96, 0.0)])
			g.amount = 90
			g.lifetime = 0.9
			g.draw_pass_1 = TrashFx._mesh("smoke")
	g.process_material = m
	g.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 7, 18))
	g.emitting = false
	parent.add_child(g)
	g.position = at
	return g
