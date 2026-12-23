class_name Gush
extends Node3D
## Water that is where it should not be, or that is let out on purpose: a jet, the spray round it, what runs
## off over the street, and the noise. `power` is 0 for none to 1 for a sheared hydrant.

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
static var _shine: Texture2D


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
	_noise.stream = Sounds.hose()
	_noise.unit_size = 6.0
	_noise.max_distance = 140.0
	add_child(_noise)


func _process(delta: float) -> void:
	var on := power > 0.02
	_jet.emitting = on
	_mist.emitting = on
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
	_jm.direction = Vector3.UP if up else Vector3(0, 0.1, -1)
	_jm.spread = lerpf(38.0, 7.0, smoothstep(0.15, 0.8, power)) if up else 6.0
	var v := lerpf(1.6, 12.5, power)
	_jm.initial_velocity_min = v * 0.8
	_jm.initial_velocity_max = v * 1.05
	_mm.direction = Vector3.UP
	_mm.spread = 40.0
	_mm.initial_velocity_min = v * 0.15
	_mm.initial_velocity_max = v * 0.35
