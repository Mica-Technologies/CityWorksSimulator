class_name SkyDome
extends Node3D
## The time of day and the weather: the sun's path, the clouds, rain and lightning, street light
## after dark, and the light each lends the ground.

enum { CLEAR, CLOUDY, RAIN, STORM }
const NAMES := ["Clear", "Cloudy", "Rain", "Storm"]
const SUN := [1.0, 0.16, 0.03, 0.0]
const SKY := [1.0, 0.86, 0.58, 0.36]
## How far off things still throw a shadow in the sun, by the setting.
const SHADED := [90.0, 160.0, 220.0, 320.0]

var env := Environment.new()
var lens := CameraAttributesPractical.new()
var hour := 10.0
var weather := CLEAR
var fog := 0.0                      # how thick it gets this time, 0 to 1. It comes at night and burns off in the morning
var fog_stays := false              # asked for: at any hour
var _mist := 0.0                    # how thick it is now
var _mist_shown := 0.0
var drizzle := false                 # under clouds: a fine rain that only wets the street
var daylight := 1.0
var wetness := 0.0
## Under the ground, where no sky reaches: 0 or 1.
var under := 0.0:
	set(v):
		if v != under:
			under = v
			refresh()
var snowing := 0.0                  # how hard: 0 is not at all. The snow itself is Winter's
var slush := 0.0                    # how wet melting snow keeps the ground
var _snow_shown := 0.0
var wind := Wind.new(self)
var _sun := DirectionalLight3D.new()
var _mat := ShaderMaterial.new()
var _rain := GPUParticles3D.new()
var _rain_sound := AudioStreamPlayer.new()
var _thunder := AudioStreamPlayer.new()
var _shown := Vector2(-9, -9)
var _flash := 0.0
var _next := 7.0
var _boom := -1.0
var _close := false          # the last strike was a near one


func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = lens
	lens.auto_exposure_min_sensitivity = 20.0
	lens.auto_exposure_max_sensitivity = 170.0
	lens.auto_exposure_scale = 0.22
	lens.auto_exposure_speed = 1.4
	add_child(we)
	_mat.shader = load("res://shaders/sky.gdshader")
	_mat.set_shader_parameter("puff", _puff())
	var f := FastNoiseLite.new()
	f.seed = 3
	f.frequency = 0.012
	f.fractal_octaves = 5
	var w := f.get_seamless_image(512, 512, false, false, 0.12, true)
	w.generate_mipmaps()
	_mat.set_shader_parameter("wisp", ImageTexture.create_from_image(w))
	var sky := Sky.new()
	sky.sky_material = _mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.18
	env.tonemap_agx_contrast = 1.45
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.35
	_sun.shadow_enabled = true
	_sun.light_cull_mask = 0xFFFFF & ~MetroSquares.LAYER & ~MetroCars.BELOW
	_sun.light_angular_distance = 0.5
	add_child(_sun)
	add_child(_rain_sound)
	add_child(_thunder)
	add_child(wind)
	_make_rain()
	apply_settings()
	GameState.changed.connect(apply_settings)


## Heaped shapes in three dimensions, for the clouds.
static func _puff() -> ImageTexture3D:
	const N := 48
	var f := FastNoiseLite.new()
	f.seed = 11
	f.noise_type = FastNoiseLite.TYPE_CELLULAR
	f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	f.frequency = 0.075
	f.fractal_octaves = 3
	f.fractal_gain = 0.45
	var list := f.get_seamless_image_3d(N, N, N, true, 0.15, true)
	var t := ImageTexture3D.new()
	t.create(list[0].get_format(), N, N, N, false, list)
	return t


func apply_settings() -> void:
	var g := GameState
	env.ssao_enabled = g.g_ao >= 1
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.ssao_light_affect = 0.12
	env.ssil_enabled = g.g_bounce >= 1
	env.ssil_radius = 6.0
	env.ssil_intensity = 1.1
	env.ssr_enabled = g.g_reflections >= 1
	env.ssr_max_steps = 48 if g.g_reflections == 1 else 96
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 2.0
	env.volumetric_fog_enabled = g.g_haze >= 1
	env.volumetric_fog_length = 160.0
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	_halos()
	lens.auto_exposure_enabled = g.g_eye >= 1
	_mat.set_shader_parameter("steps", [0, 20, 32, 48][g.g_clouds])
	env.adjustment_enabled = true
	env.adjustment_brightness = GameState.brightness
	env.adjustment_saturation = 1.06
	_sun.directional_shadow_max_distance = SHADED[g.g_shadows]
	# Everything in the shade of the sun is drawn again for each split, and twice where two of them blend.
	var few: bool = g.g_shadows == 0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if few else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_split_1 = 0.2 if few else 0.05
	_sun.directional_shadow_split_2 = 0.15
	_sun.directional_shadow_split_3 = 0.4
	_sun.directional_shadow_blend_splits = g.g_shadows >= 2
	_shown.x = -9


func _make_rain() -> void:
	_rain.amount = 6000
	_rain.lifetime = 1.1
	_rain.preprocess = 1.0
	_rain.local_coords = false
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visibility_aabb = AABB(Vector3(-20, -16, -20), Vector3(40, 24, 40))
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(17, 0.6, 17)
	p.direction = Vector3(0.06, -1, 0.03)
	p.spread = 1.5
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 14.5
	p.gravity = Vector3.ZERO
	_rain.process_material = p
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.42)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.82, 0.9, 0.24)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 4.0
	q.material = m
	_rain.draw_pass_1 = q
	_rain.emitting = false
	add_child(_rain)


static func sun_height(h: float) -> float:
	const RISE := 6.0
	const SET := 19.2
	if h > RISE and h < SET:
		return 58.0 * sin(PI * (h - RISE) / (SET - RISE))
	return -40.0 * sin(PI * fposmod(h - SET, 24.0) / (24.0 - SET + RISE))


func _process(delta: float) -> void:
	var goal := 1.0 if weather >= RAIN else (maxf(slush, 0.55) if drizzling() else slush)
	wetness = move_toward(wetness, goal, delta * (0.05 if goal > wetness else 0.012))
	RenderingServer.global_shader_parameter_set("wet", wetness)
	Truck.wet = wetness
	Truck.falling = 1.0 if weather == STORM else (0.6 if weather >= RAIN else (0.3 if snowing > 0.0 or drizzling() else 0.0))
	# It rolls in and lifts over a few minutes.
	_mist = move_toward(_mist, fog_now(), delta * 0.008)
	if absf(hour - _shown.x) > 0.02 or _shown.y != _kind() or absf(snowing - _snow_shown) > 0.05 or absf(_mist - _mist_shown) > 0.01:
		refresh()
	var cam := get_viewport().get_camera_3d()
	if cam:
		_rain.global_position = cam.global_position + Vector3(0, 7.5, 0)
	_storm(delta)


func drizzling() -> bool:
	return drizzle and weather == CLOUDY and snowing <= 0.0


## How thick the fog ought to be at this hour. Rain washes it out of the air, and under clouds it lasts longer.
func fog_now() -> float:
	if weather >= RAIN or snowing > 0.0:
		return 0.0
	if fog_stays:
		return fog
	var late := 1.5 if weather == CLOUDY else 0.0
	return fog * maxf(1.0 - smoothstep(7.5 + late, 10.0 + late, hour), smoothstep(20.5, 23.5, hour))


## The weather as one number, so that a drizzle that begins is seen.
func _kind() -> float:
	return weather + (0.5 if drizzling() else 0.0)


## Shows the hour and weather now, with the ground already wet or dry: for pictures and tests.
func settle() -> void:
	wetness = 1.0 if weather >= RAIN else (0.55 if drizzling() else 0.0)
	_mist = fog_now()
	wind.settle()
	refresh()


func refresh() -> void:
	_shown = Vector2(hour, _kind())
	_snow_shown = snowing
	_mist_shown = _mist
	GameState.mist = _mist
	var air := Scenery.look()
	var up := sun_height(hour)
	var day := smoothstep(-6.0, 14.0, up)
	var dusk: float = (1.0 - smoothstep(3.0, 16.0, absf(up))) * [1.0, 0.4, 0.06, 0.0][weather]
	daylight = day * SKY[weather] * (1.0 - 0.25 * _mist)
	var sunny := up > -1.0
	_sun.rotation_degrees = Vector3(-maxf(absf(up), 4.0) if sunny else -48.0, 90.0 - (hour - 6.0) * 13.6 if sunny else 75.0, 0)
	if sunny:
		_sun.light_color = Color(1.0, 0.52, 0.27).lerp(Color(1.0, 0.95, 0.86), smoothstep(2.0, 26.0, up))
		_sun.light_energy = 3.1 * smoothstep(-1.0, 12.0, up) * SUN[weather] * air.sun
	else:
		_sun.light_color = Color(0.55, 0.68, 1.0)
		_sun.light_energy = 0.16 * SUN[weather] * smoothstep(1.0, 8.0, -up)
	_sun.light_energy *= 1.0 - 0.85 * _mist
	_sun.visible = _sun.light_energy > 0.001
	_mat.set_shader_parameter("sun_dir", _sun.basis.z if sunny else Vector3(0, -1, 0))
	_mat.set_shader_parameter("day", day)
	_mat.set_shader_parameter("dusk", dusk)
	_mat.set_shader_parameter("cover", air.cover[weather])
	_mat.set_shader_parameter("dry", air.dry)
	_mat.set_shader_parameter("gloom", [0.0, 0.12, 0.45, 0.85][weather])
	_mat.set_shader_parameter("drift", hour * 6.0)
	env.ambient_light_sky_contribution = lerpf(0.25, 0.55, day)
	env.ambient_light_color = Color(0.30, 0.33, 0.44).lerp(Color(0.88, 0.89, 0.92), day)
	env.ambient_light_energy = lerpf(0.40, 0.17, night()) + 0.32 * daylight
	env.fog_density = air.haze[weather] + 0.0062 * snowing
	env.fog_light_color = Color(0.030, 0.034, 0.048).lerp(Color(0.50, 0.62, 0.78), day).lerp(Color(0.95, 0.62, 0.44), dusk * 0.45) * (0.4 + 0.6 * SKY[weather])
	env.fog_light_energy = 0.9
	if air.dust != null and weather == CLOUDY:
		env.fog_light_color = env.fog_light_color.lerp(air.dust, 0.7 * day)
	_mat.set_shader_parameter("dust", day if air.dust != null and weather == CLOUDY else 0.0)
	# At its thickest one sees a block and a half.
	if _mist > 0.0:
		env.fog_density += 0.020 * _mist * _mist + 0.004 * _mist
		env.fog_light_color = env.fog_light_color.lerp(Color(0.012, 0.013, 0.013).lerp(Color(0.66, 0.69, 0.72), day), minf(1.0, _mist * 1.6))
	_mat.set_shader_parameter("veil", minf(1.0, _mist * 1.5))
	_mat.set_shader_parameter("mist_color", Vector3(env.fog_light_color.r, env.fog_light_color.g, env.fog_light_color.b) * env.fog_light_energy)
	env.volumetric_fog_sky_affect = minf(1.0, _mist * 1.5) * night()
	env.fog_aerial_perspective = 0.35 * (1.0 - minf(1.0, _mist * 2.0))
	_halos()
	# Each street lamp lights the haze around it, and all of them together would lay a grey veil over the dark.
	env.volumetric_fog_density = [0.0010, 0.0014, 0.0030, 0.0045][weather] * (1.0 + 1.5 * dusk) * lerpf(1.0 - minf(1.0, _mist * 1.5), 0.22, night()) + 0.0012 * night() * _mist
	env.volumetric_fog_albedo = Color(0.86, 0.90, 0.96)
	GameState.night = night()
	RenderingServer.global_shader_parameter_set("night", GameState.night)
	RenderingServer.global_shader_parameter_set("day_in", daylight)
	# At night the eye opens only so far: dark stays dark, and a lit signal stays plain.
	lens.auto_exposure_max_sensitivity = lerpf(170.0, 60.0, GameState.night)
	# The eye brings every picture to one brightness, and at night that has to be a dark one.
	lens.auto_exposure_scale = lerpf(0.22, 0.05, GameState.night)
	get_tree().call_group("street_light", "set_visible", GameState.night > 0.05)
	RenderingServer.global_shader_parameter_set("wet", wetness)
	_rain.emitting = weather >= RAIN or drizzling()
	_rain.visible = _rain.emitting
	_rain.amount_ratio = 1.0 if weather == STORM else (0.5 if weather == RAIN else 0.1)
	if weather >= RAIN and not _rain_sound.playing:
		_rain_sound.stream = Sounds.rain()
		_rain_sound.play()
	elif weather < RAIN:
		_rain_sound.stop()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if under > 0.5 else Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if under > 0.5 else Environment.REFLECTION_SOURCE_BG
	if under > 0.5:
		_sun.visible = false
		_rain.visible = false
		_rain_sound.stop()
		env.ambient_light_color = Color(0.92, 0.90, 0.84)
		env.ambient_light_energy = 0.50      # for people and things: the metro's own walls take little of it (metro.gdshader)
		env.fog_density = 0.0008
		env.fog_light_color = Color(0.02, 0.02, 0.022)
		lens.auto_exposure_max_sensitivity = 130.0


## Fog spreads every light into a wide soft ball at night. This is the glow round bright things, only wider: no light more
## has to be worked out for it.
func _halos() -> void:
	var g := GameState
	var m := _mist * night() if g.g_halos >= 1 else 0.0
	env.glow_enabled = g.g_bloom >= 1 or m > 0.02
	RenderingServer.global_shader_parameter_set("mist", m)
	env.glow_intensity = lerpf(0.55, 2.2, m)
	# White paint in full sun is brighter than what glows after dark. By day only what shines by itself, or a glint, is above this.
	env.glow_hdr_threshold = lerpf(lerpf(2.6, 1.1, 1.0 if under > 0.5 else night()), 0.7, m)
	# Without fog, what the engine has by itself: a narrow glow. A wide one lies like haze over a white hood in the sun.
	for i in 7:
		env.set_glow_level(i, lerpf([0.0, 0.8, 0.4, 0.1, 0.0, 0.0, 0.0][i], [0.0, 0.0, 0.5, 0.9, 1.4, 1.5, 0.8][i], m))


func night() -> float:
	return 1.0 - smoothstep(0.14, 0.45, daylight)


func _storm(delta: float) -> void:
	if weather == STORM:
		_next -= delta
		if _next <= 0.0:
			_next = Dice.looks.randf_range(9.0, 28.0)
			_boom = Dice.looks.randf_range(0.4, 4.5)
			_close = _boom < 1.4
			_flash = 0.0 if GameState.reduce_flashing else (1.0 if _close else 0.5)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.4)
		_mat.set_shader_parameter("flash", _flash * _flash)
	if _boom > 0.0:
		_boom -= delta
		if _boom <= 0.0:
			_thunder.stream = Sounds.thunder(_close)
			_thunder.stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
			_thunder.play()


static func clock(h: float) -> String:
	var m := int(floorf(h * 60.0)) % 1440
	return "%d:%02d %s" % [(m / 60 + 11) % 12 + 1, m % 60, "AM" if m < 720 else "PM"]
