class_name TrashFx
extends RefCounted
## Bits that fly: litter, glass, splinters, dust, juice, sparks and smoke, each a short burst or a steady stream.

static var _puff: Texture2D
static var _splat: Texture2D
static var _meshes := {}
static var _mats := {}


static func puff() -> Texture2D:
	if _puff == null:
		var n := FastNoiseLite.new()
		n.seed = 4
		n.frequency = 0.035
		n.fractal_octaves = 4
		var im := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var d := Vector2(x - 47.5, y - 47.5).length() / 47.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = smoothstep(0.0, 0.75, a) * clampf(0.75 + n.get_noise_2d(x, y) * 1.3, 0.0, 1.0)
				im.set_pixel(x, y, Color(1, 1, 1, a))
		im.generate_mipmaps()
		_puff = ImageTexture.create_from_image(im)
	return _puff


## A spill with a hard edge, runs and drops round it.
static func splat() -> Texture2D:
	if _splat == null:
		var n := FastNoiseLite.new()
		n.seed = 11
		n.frequency = 0.03
		n.fractal_octaves = 3
		var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var o := Vector2(x - 63.5, y - 63.5) / 63.5
				var v := 0.62 - o.length() + n.get_noise_2d(x, y * 0.45) * 0.85
				var a := smoothstep(0.0, 0.05, v) * (0.72 + 0.28 * smoothstep(0.16, 0.0, v)) * smoothstep(1.0, 0.9, o.length())
				im.set_pixel(x, y, Color(1, 1, 1, a))
		im.generate_mipmaps()
		_splat = ImageTexture.create_from_image(im)
	return _splat


static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: Mesh
	match kind:
		"smoke":
			var q := QuadMesh.new()
			q.size = Vector2.ONE
			var s := StandardMaterial3D.new()
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			s.billboard_keep_scale = true
			s.vertex_color_use_as_albedo = true
			s.albedo_texture = puff()
			s.roughness = 1.0
			s.disable_receive_shadows = false
			s.proximity_fade_enabled = true
			s.proximity_fade_distance = 0.5
			q.material = s
			m = q
		"flame":
			var q := QuadMesh.new()
			q.size = Vector2.ONE
			var s := StandardMaterial3D.new()
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			s.billboard_keep_scale = true
			s.vertex_color_use_as_albedo = true
			s.albedo_texture = puff()
			q.material = s
			m = q
		"litter", "glass", "splinter", "stuffing":
			var b := BoxMesh.new()
			b.size = {"litter": Vector3(0.09, 0.004, 0.065), "glass": Vector3(0.028, 0.004, 0.020), "splinter": Vector3(0.10, 0.008, 0.014), "stuffing": Vector3(0.05, 0.035, 0.045)}[kind]
			var s := StandardMaterial3D.new()
			s.vertex_color_use_as_albedo = true
			s.roughness = 0.05 if kind == "glass" else 0.85
			s.metallic = 0.3 if kind == "glass" else 0.0
			b.material = s
			m = b
		"drop", "spark":
			var b := SphereMesh.new()
			b.radius = 0.014 if kind == "drop" else 0.007
			b.height = b.radius * 3.0
			b.radial_segments = 6
			b.rings = 3
			var s := StandardMaterial3D.new()
			s.vertex_color_use_as_albedo = true
			s.roughness = 0.1
			if kind == "spark":
				s.emission_enabled = true
				s.emission = Color(1.0, 0.6, 0.2)
				s.emission_energy_multiplier = 6.0
			b.material = s
			m = b
	_meshes[kind] = m
	return m


static func _colours(list: Array) -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array(range(list.size()).map(func(i: int) -> float: return float(i) / list.size()))
	g.colors = PackedColorArray(list.map(func(c: String) -> Color: return Color.html(c)))
	return g


const COLOURS := {
	"litter": ["e8e6de", "c9ad7f", "b3271d", "e6e8ea", "2b5fa0", "3c7a38", "d9b43a", "a9abac"],
	"glass": ["9fc0b4", "2c5a34", "5a2f12", "cfd9d6"], "splinter": ["d7b680", "b98c54", "8a5a30"], "stuffing": ["e9e2cc", "d8cfb4", "f1ede0"],
	"pulp": ["e08a1e", "d2620c", "efe6c4"], "drop": ["2b2212", "3a2f18", "1e1a10"], "paint": ["e9e6dc", "2a5d9a", "b83a1e"], "spark": ["ffd27a", "ffb040"],
}


const BURSTS := [4, 7, 10, 12]       # how many there may be at once, by the graphics preset
static var _ways := {}               # kind, push and spread -> how it flies
static var _live := 0


## One burst at a place in `parent`, gone when it is over. Nothing when enough is flying already.
static func burst(parent: Node3D, at: Vector3, kind: String, count := 24, push := 1.6, spread := Vector3(0.3, 0.2, 0.3), life := 1.6) -> GPUParticles3D:
	var level := TrashCrush.level()
	if _live >= BURSTS[level]:
		return null
	var p := GPUParticles3D.new()
	p.process_material = _way(kind, push, spread)
	p.draw_pass_1 = _mesh({"dust": "smoke", "paint": "drop", "pulp": "drop"}.get(kind, kind))
	p.amount = maxi(4, int(count * [0.5, 0.8, 1.0, 1.2][level]))
	p.lifetime = life
	p.explosiveness = 0.92
	p.one_shot = true
	p.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	parent.add_child(p)
	p.position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	_live += 1
	p.tree_exited.connect(func() -> void: _live -= 1, CONNECT_ONE_SHOT)
	return p


static func _way(kind: String, push: float, spread: Vector3) -> ParticleProcessMaterial:
	var key := [kind, push, spread]
	if _ways.has(key):
		return _ways[key]
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = spread
	m.direction = Vector3(0, 1, 0.35)
	m.spread = 65.0
	m.gravity = Vector3(0, -7.5, 0)
	m.initial_velocity_min = push * 0.4
	m.initial_velocity_max = push * 1.5
	m.particle_flag_rotate_y = false
	m.angular_velocity_min = -500.0
	m.angular_velocity_max = 500.0
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = 0.6
	m.scale_max = 1.5
	match kind:
		"dust":
			m.gravity = Vector3(0, 0.12, 0)
			m.damping_min = 1.2
			m.damping_max = 2.0
			m.scale_min = 0.5
			m.scale_max = 1.3
			m.angular_velocity_min = -25.0
			m.angular_velocity_max = 25.0
			m.color_ramp = fade([Color(0.62, 0.57, 0.50, 0.0), Color(0.62, 0.57, 0.50, 0.26), Color(0.62, 0.57, 0.50, 0.0)])
			var c := Curve.new()
			c.add_point(Vector2(0, 0.35))
			c.add_point(Vector2(1, 1.0))
			var ct := CurveTexture.new()
			ct.curve = c
			m.scale_curve = ct
		"litter", "stuffing":
			m.gravity = Vector3(0, -4.0, 0)
			m.damping_min = 0.6
			m.damping_max = 1.6
	if COLOURS.has(kind):
		var gt := GradientTexture1D.new()
		gt.gradient = _colours(COLOURS[kind])
		m.color_initial_ramp = gt
	_ways[key] = m
	return m


static func fade(colours: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(colours.size()).map(func(i: int) -> float: return float(i) / (colours.size() - 1)))
	g.colors = PackedColorArray(colours)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.use_hdr = true
	return t


## A steady stream: "smoke", "flame", "exhaust", "juice" or "steam". Turn it with `emitting` and `amount_ratio`.
## What goes up or runs down without end. Another player's game makes the same from the name, and takes no other.
const STREAMS := ["smoke", "exhaust", "flame", "juice", "steam"]


static func stream(parent: Node3D, at: Vector3, kind: String, box := Vector3(0.3, 0.1, 0.3)) -> GPUParticles3D:
	if kind not in STREAMS:
		push_error("TrashFx.STREAMS has no \"%s\": other players will not see it" % kind)
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.direction = Vector3.UP
	m.spread = 14.0
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -30.0
	m.angular_velocity_max = 30.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	var gt := CurveTexture.new()
	gt.curve = grow
	match kind:
		"smoke":
			m.gravity = Vector3(0.5, 0.5, 0.1)
			m.initial_velocity_min = 0.9
			m.initial_velocity_max = 1.9
			m.scale_min = 1.4
			m.scale_max = 3.4
			m.scale_curve = gt
			m.color_ramp = fade([Color(0.10, 0.09, 0.085, 0.0), Color(0.10, 0.09, 0.085, 0.60), Color(0.20, 0.19, 0.18, 0.40), Color(0.32, 0.31, 0.30, 0.0)])
			p.amount = 90
			p.lifetime = 5.0
			p.draw_pass_1 = _mesh("smoke")
		"exhaust":
			m.gravity = Vector3(0.3, 0.4, 0.2)
			m.initial_velocity_min = 1.0
			m.initial_velocity_max = 1.7
			m.scale_min = 0.3
			m.scale_max = 0.8
			m.scale_curve = gt
			m.color_ramp = fade([Color(0.12, 0.12, 0.13, 0.0), Color(0.14, 0.14, 0.15, 0.22), Color(0.3, 0.3, 0.3, 0.0)])
			p.amount = 26
			p.lifetime = 1.6
			p.draw_pass_1 = _mesh("smoke")
		"flame":
			m.gravity = Vector3(0.1, 1.2, 0)
			m.initial_velocity_min = 0.7
			m.initial_velocity_max = 1.7
			m.scale_min = 0.5
			m.scale_max = 1.15
			var sh := Curve.new()
			sh.add_point(Vector2(0, 0.7))
			sh.add_point(Vector2(0.3, 1.0))
			sh.add_point(Vector2(1, 0.1))
			var st := CurveTexture.new()
			st.curve = sh
			m.scale_curve = st
			m.color_ramp = fade([Color(1.6, 0.9, 0.3, 0.0), Color(1.5, 0.55, 0.10, 0.42), Color(1.1, 0.20, 0.02, 0.35), Color(0.5, 0.05, 0.0, 0.0)])
			p.amount = 60
			p.lifetime = 0.95
			p.draw_pass_1 = _mesh("flame")
		"juice":
			m.direction = Vector3.DOWN
			m.gravity = Vector3(0, -9.0, 0)
			m.initial_velocity_min = 0.0
			m.initial_velocity_max = 0.2
			m.color = Color(0.055, 0.042, 0.02)
			p.amount = 26
			p.lifetime = 0.45
			p.draw_pass_1 = _mesh("drop")
	p.process_material = m
	p.visibility_aabb = AABB(Vector3(-5, -3, -5), Vector3(10, 14, 10))
	p.set_meta("fx", [kind, box])
	parent.add_child(p)
	p.position = at
	p.emitting = false
	return p


## Bags, boxes and boards lying in a heap, so that it is made of things and not only of colour.
static func dress(heap_: MeshInstance3D, m3: float, n := 1) -> void:
	for c in heap_.get_children():
		if not c.has_meta("chunk"):
			c.queue_free()
	var r := RandomNumberGenerator.new()
	r.seed = n
	var form := heap_.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = form[Mesh.ARRAY_VERTEX]
	var up: PackedVector3Array = form[Mesh.ARRAY_NORMAL]
	var count := clampi(int(6.0 + pow(m3, 0.62) * 9.0), 5, 64)
	var put: Array[Vector4] = []
	for i in count * 3:
		if put.size() >= count:
			break
		var k: String = ["bag", "bag", "bag", "bag_white", "carton", "bag_white", "flats", "wood", "carton", "chair"][r.randi() % 10]
		var c := r.randf_range(0.12, 0.40)
		var q := r.randi() % v.size()
		var z: Vector3 = TrashItem.KINDS[k].size
		var at := v[q] * Vector3(0.96, 1.0, 0.96)
		# Each has its own place, half in what is loose.
		var far := (z.x + z.z) * 0.25 * (1.0 + 0.2 * c)
		var free := true
		for o in put:
			if at.distance_to(Vector3(o.x, o.y, o.z)) < (far + o.w) * 0.94:
				free = false
				break
		if not free:
			continue
		put.append(Vector4(at.x, at.y, at.z, far))
		var n_ := up[q].lerp(Vector3.UP, 0.3).normalized()
		var turn := Basis(Quaternion(Vector3.UP, n_)) * Basis(Vector3.UP, r.randf() * TAU)
		var mi := MeshInstance3D.new()
		mi.mesh = TrashItem.shape(k, r.randi() % 4)
		mi.position = at + n_ * z.y * (0.5 - 0.42 * c) * 0.55
		mi.basis = turn
		heap_.add_child(mi)
		mi.set_instance_shader_parameter("crush", c)
		mi.set_instance_shader_parameter("crush_dir", Vector3.UP)
		mi.set_instance_shader_parameter("crush_seed", r.randf() * 5.0)
		mi.set_instance_shader_parameter("dirt", r.randf_range(0.4, 0.75))


## A heap of loose rubbish of about `m3` cubic metres, `n` sets its shape. Its foot is at y = 0.
static func heap(m3: float, n := 1, long := 1.6) -> ArrayMesh:
	var h := pow(m3 / (1.05 * long), 1.0 / 3.0)
	var rx := h * 1.5
	var rz := rx * long
	var f := FastNoiseLite.new()
	f.seed = n
	f.frequency = 1.1
	f.fractal_octaves = 3
	var s := Solid.new()
	s.use("white")
	var rows := 18
	var cols := 40
	var at := func(i: int, k: int) -> Vector3:
		var t := float(i) / rows
		var a := TAU * k / cols
		var r := t * (1.0 + 0.16 * f.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0))
		var y := h * (pow(maxf(0.0, 1.0 - t * t), 1.15)) 
		var p := Vector3(cos(a) * r * rx, y, sin(a) * r * rz)
		return p + Vector3(f.get_noise_3dv(p * 1.6), f.get_noise_3dv(p * 1.6 + Vector3(9, 0, 0)) * (1.0 if i < rows else 0.0), f.get_noise_3dv(p * 1.6 + Vector3(0, 0, 9))) * 0.30 * minf(1.0, h)
	for i in rows:
		for k in cols:
			var a: Vector3 = at.call(i, k)
			var b: Vector3 = at.call(i, (k + 1) % cols)
			var c: Vector3 = at.call(i + 1, (k + 1) % cols)
			var d: Vector3 = at.call(i + 1, k)
			var out := (c - a).cross(b - d)
			if out.y < 0.0:
				out = -out
			s.quad(a, b, c, d, out.normalized() if out.length() > 0.0001 else Vector3.UP)
	return s.mesh(waste())


static func waste() -> ShaderMaterial:
	if not _mats.has("waste"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/dpw_waste.gdshader")
		_mats.waste = m
	return _mats.waste
