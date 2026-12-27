class_name Gush
extends Node3D
## Water that is where it should not be, or that is let out on purpose: a jet, the spray round it, what runs
## off over the street, and the noise. `power` is 0 for none to 1 for a sheared hydrant.
##
## Out of a nozzle it is one solid stream in an arc, which breaks up and spreads where it comes down.

var power := 0.0
var brown := 0.0
var up := true                       # straight up out of the ground, or out of a nozzle along -Z
var _jet := GPUParticles3D.new()
var _mist := GPUParticles3D.new()
var _wet := Decal.new()
var _noise := AudioStreamPlayer3D.new()
var _jm := ParticleProcessMaterial.new()
var _mm := ParticleProcessMaterial.new()
var _mat := StandardMaterial3D.new()
var _spread := 0.0
var _arc: MeshInstance3D             # the stream out of a nozzle
var _arc_mat: StandardMaterial3D
var _bent := -1.0                    # the power it was last made for
static var _shine: Texture2D
static var _streaks: Texture2D

const DROP := 0.55                   # from a hydrant's outlet down to the street
const OUTLET := 0.034                # half of 2 1/2 inches, and a little


func _ready() -> void:
	for q: Array in [[_jet, _jm, 420, 1.5, Vector2(0.16, 0.34)], [_mist, _mm, 60, 1.8, Vector2(1.5, 1.5)]]:
		var g: GPUParticles3D = q[0]
		var m: ParticleProcessMaterial = q[1]
		g.amount = q[2]
		g.lifetime = q[3]
		g.emitting = false
		g.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 16, 18))
		m.gravity = Vector3(0, -9.8, 0)
		m.particle_flag_align_y = g == _jet
		m.scale_min = 0.6
		m.scale_max = 1.4
		g.process_material = m
		var quad := QuadMesh.new()
		quad.size = q[4]
		g.draw_pass_1 = quad
		add_child(g)
	_mat.albedo_texture = Crashes.soft()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.roughness = 0.25
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat.billboard_keep_scale = true
	_mat.vertex_color_use_as_albedo = true
	_jet.draw_pass_1.material = _mat
	_mist.draw_pass_1.material = _mat
	_mm.gravity = Vector3(0, -1.6, 0)
	if _shine == null:
		var im := Image.create(4, 4, false, Image.FORMAT_RGB8)
		im.fill(Color(1.0, 0.05, 0.0))
		_shine = ImageTexture.create_from_image(im)
	_wet.texture_albedo = Crashes.soft()
	_wet.texture_orm = _shine
	_wet.size = Vector3(1, 1.6, 1)
	_wet.albedo_mix = 0.62
	_wet.upper_fade = 0.1
	_wet.lower_fade = 0.1
	_wet.visible = false
	add_child(_wet)
	if not up:
		_nozzle()
	_noise.stream = Sounds.hose()
	_noise.unit_size = 6.0
	_noise.max_distance = 140.0
	add_child(_noise)


func _process(delta: float) -> void:
	var on := power > 0.02
	_jet.emitting = on
	_mist.emitting = on
	if _arc:
		_arc.visible = on
	if on != _noise.playing:
		if on:
			_noise.play()
		else:
			_noise.stop()
	_noise.volume_db = linear_to_db(clampf(power, 0.02, 1.0)) - 2.0
	# It spreads while it runs, and dries slowly after.
	_spread = move_toward(_spread, 1.0 if on else 0.0, delta * (0.06 + 0.1 * power if on else 0.008))
	_wet.visible = _spread > 0.02
	_wet.size = Vector3(5.0 + 5.0 * _spread, 2.4, 7.0 + 12.0 * _spread) * (0.4 + 0.6 * _spread)
	_wet.modulate = Color(0.05, 0.047, 0.043, 1).lerp(Color(0.12, 0.075, 0.04, 1), brown)
	if not on:
		return
	var tint := Color(0.86, 0.91, 0.95, 0.34).lerp(Color(0.42, 0.26, 0.12, 0.6), brown)
	_jm.color = tint
	_mm.color = Color(tint, tint.a * 0.3)
	if not up:
		_stream(delta, tint)
		return
	_jm.direction = Vector3.UP
	_jm.spread = lerpf(38.0, 7.0, smoothstep(0.15, 0.8, power))
	var v := lerpf(1.6, 12.5, power)
	_jm.initial_velocity_min = v * 0.8
	_jm.initial_velocity_max = v * 1.05
	_mm.direction = Vector3.UP
	_mm.spread = 40.0
	_mm.initial_velocity_min = v * 0.15
	_mm.initial_velocity_max = v * 0.35


# ---------------------------------------------------------------- out of a nozzle

func _nozzle() -> void:
	_arc = MeshInstance3D.new()
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc_mat = StandardMaterial3D.new()
	_arc_mat.albedo_texture = streaks()
	_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arc_mat.vertex_color_use_as_albedo = true
	_arc_mat.roughness = 0.12
	_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arc.material_override = _arc_mat
	add_child(_arc)
	# What the particles are here is the water that leaps off the street where the stream comes down, and a little
	# spray over it. Whoever stands at the hydrant sees over both.
	_jet.amount = 160
	_jet.lifetime = 0.5
	(_jet.draw_pass_1 as QuadMesh).size = Vector2(0.12, 0.12)
	_jm.particle_flag_align_y = false
	_jm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_mist.amount = 14
	_mist.lifetime = 0.9
	(_mist.draw_pass_1 as QuadMesh).size = Vector2(0.55, 0.55)


## How fast it comes out, in metres a second.
static func speed(p: float) -> float:
	return lerpf(1.6, 12.5, p)


## Where the stream is after `t` seconds, from the outlet.
static func fall(p: float, t: float) -> Vector3:
	return Vector3(0, -4.9 * t * t, -speed(p) * t)


## How far out it comes down on the street.
static func reach(p: float) -> float:
	return speed(p) * sqrt(DROP / 4.9)


func _stream(delta: float, tint: Color) -> void:
	if absf(power - _bent) > 0.02:
		_bent = power
		_arc.mesh = _bend(power)
		var down := Vector3(0, -DROP + 0.05, -reach(power))
		_jet.position = down
		_mist.position = down
		_wet.position = down * Vector3(1, 1, 0.8)
		var wide := lerpf(0.05, 0.22, power)
		_jm.emission_box_extents = Vector3(wide, 0.02, wide * 1.6)
		# On along the street more than up.
		_jm.direction = Vector3(0, 0.45, -1)
		_jm.spread = 32.0
		_jm.initial_velocity_min = speed(power) * 0.12
		_jm.initial_velocity_max = speed(power) * 0.38
		_mm.direction = Vector3(0, 0.4, -1)
		_mm.spread = 35.0
		_mm.initial_velocity_min = 0.3
		_mm.initial_velocity_max = 0.9
	_mm.color = Color(tint, tint.a * 0.22)
	_arc_mat.albedo_color = Color(0.80, 0.88, 0.93, 0.82).lerp(Color(0.42, 0.26, 0.12, 0.92), brown)
	_arc_mat.uv1_offset.y = fposmod(_arc_mat.uv1_offset.y - delta * speed(power) * 0.5, 1.0)


## The stream itself: round and clear at the outlet, wider and looser on its way down.
static func _bend(p: float) -> ArrayMesh:
	const LONG := 12
	const ROUND := 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var time := sqrt(DROP / 4.9)
	var gone := 0.0
	var was := Vector3.ZERO
	for i in LONG + 1:
		var t := time * i / LONG
		var at := fall(p, t)
		gone += at.distance_to(was)
		was = at
		var way := Vector3(0, -9.8 * t, -speed(p)).normalized()
		var over := Vector3.RIGHT.cross(way).normalized()
		var r := OUTLET * lerpf(1.0, 1.0 + 2.2 * p, float(i) / LONG)
		for k in ROUND + 1:
			var a := TAU * k / ROUND
			var n := Vector3.RIGHT * cos(a) + over * sin(a)
			st.set_normal(n)
			st.set_uv(Vector2(float(k) / ROUND, gone * 0.5))
			st.set_color(Color(1, 1, 1, lerpf(1.0, 0.7, float(i) / LONG)))
			st.add_vertex(at + n * r)
	for i in LONG:
		for k in ROUND:
			var a := i * (ROUND + 1) + k
			for q: int in [a, a + ROUND + 1, a + 1, a + 1, a + ROUND + 1, a + ROUND + 2]:
				st.add_index(q)
	return st.commit()


## Light and dark along the stream, by which it is seen to run.
static func streaks() -> Texture2D:
	if _streaks == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var im := Image.create(16, 64, false, Image.FORMAT_RGBA8)
		for x in 16:
			var at := rng.randf() * 64.0
			var long := rng.randf_range(14.0, 40.0)
			for y in 64:
				var d := absf(fposmod(y - at + 32.0, 64.0) - 32.0) / long
				var g := lerpf(1.0, 0.72, clampf(d * 2.0, 0.0, 1.0))
				im.set_pixel(x, y, Color(g, g, g, lerpf(1.0, 0.75, clampf(d * 2.0, 0.0, 1.0))))
		_streaks = ImageTexture.create_from_image(im)
	return _streaks
