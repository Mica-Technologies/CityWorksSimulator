class_name Winter
extends Node3D
## Winter weather, while a job asks for it or the forecast has it: falling snow, what lies on the streets (SnowField), how it is drawn near the
## player (SnowSheet), and what it does to drivers. With no winter on, nothing of this exists and nothing runs.

const FAR := 230.0                  # streets are drawn with their snow this near
const LIVES := ["snow", "sweep"]     # the trades that a snowy day changes
const ENOUGH := 5.0                 # inches, and it stops, when nobody asked for a storm
const FULL := 3.0                   # inches that hide the grass

var game: Game
var field: SnowField
var on := false
var fall := 0.0                     # inches an hour, now
var sleet := 0.0                    # freezing rain
var temp := 27.0
var whole := 0.0                    # how white the city is, 0 to 1
var from_sky := false               # the forecast brought it, and takes it away again
var heard := false                  # another player's winter: only the weather of it is known here
var _sheets := {}                   # [street or -1 - junction, piece] -> SnowSheet
var _late := {}                     # pieces whose ground was not there: when to try again
var _feel_t := 0.0
var _flakes: GPUParticles3D
var _t := 0.0
var _turn := 0
var _was_weather := 0


func setup(g: Game) -> void:
	game = g
	set_process(false)


## Winter begins: {deep, coat, packed, fall, sleet, temp, hours: how long it has snowed already}.
func begin(d: Dictionary) -> void:
	if on:
		end()
	on = true
	field = SnowField.new(game.main.world.net)
	fall = d.get("fall", 0.0)
	sleet = d.get("sleet", 0.0)
	temp = d.get("temp", 27.0)
	_tell()
	# What fell in the night has been driven on since.
	var before := float(d.get("hours", 0.0))
	if before > 0.0:
		field.fall = float(d.get("deep", 0.0)) / before
		field.glaze = float(d.get("coat", 0.0)) / before
		field.step(before * 3600.0 / SnowField.PACE)
		_tell()
	elif d.has("deep") or d.has("coat"):
		field.lay(d.get("deep", 0.0), d.get("coat", 0.0), d.get("packed", 0.0))
	var sky: SkyDome = game.main.sky
	_was_weather = sky.weather
	sky.weather = SkyDome.RAIN if sleet > 0.0 else SkyDome.CLOUDY
	game.main.traffic.slick = _feel
	game.crashes.slick = risk
	set_process(true)
	_white()


## Whether the forecast may have snow in it: where it snows at all, and while somebody has a trade that lives by it. For
## everybody else it stays with the plow jobs, which bring their own.
func may() -> bool:
	if on or not Maps.offers("snow"):
		return false
	return game.trade in LIVES or Party.on and LIVES.any(func(t: String) -> bool: return Party.first(t) > 0)


## A snowy spell of the forecast. It began a while ago, and it ends with the next change in the weather.
func come(d := {}) -> void:
	begin(d if not d.is_empty() else {"deep": Dice.city.randf_range(1.0, 2.5), "hours": 2.0, "fall": Dice.city.randf_range(0.2, 0.7), "temp": Dice.city.randf_range(23.0, 30.0)})
	from_sky = true


## The snow is gone from one moment to the next: it was only there for the job.
func end() -> void:
	if not on:
		return
	on = false
	heard = false
	from_sky = false
	set_process(false)
	for s: SnowSheet in _sheets.values():
		s.queue_free()
	_sheets.clear()
	_late.clear()
	if _flakes:
		_flakes.queue_free()
		_flakes = null
	field = null
	fall = 0.0
	sleet = 0.0
	whole = 0.0
	game.main.traffic.slick = Callable()
	game.crashes.slick = Callable()
	game.truck.tread = 1.0
	Sensors.snowed = 0.0
	RenderingServer.global_shader_parameter_set("snow", 0.0)
	Footing.snow = 0.0
	game.main.sky.snowing = 0.0
	game.main.sky.slush = 0.0
	game.main.sky.weather = SkyDome.CLEAR if _was_weather >= SkyDome.RAIN else _was_weather


func _tell() -> void:
	if from_sky and field.fell > ENOUGH:
		fall = 0.0
	field.fall = fall
	field.glaze = sleet
	field.temp = temp
	var h: float = game.signals.clock / 3600.0
	field.busy = 0.065 if h > 6.5 and h < 19.0 else (0.045 if h > 5.5 and h < 22.0 else 0.015)


func _process(delta: float) -> void:
	_tell()
	field.step(delta, 2)
	# It is winter until the job is over, whatever the forecast had in mind.
	if not from_sky:
		game._weather_t = maxf(game._weather_t, 300.0)
	game.main.sky.weather = SkyDome.RAIN if sleet > 0.0 else SkyDome.CLOUDY
	game.main.sky.snowing = clampf(fall / 1.5, 0.0, 1.0)
	_snowfall()
	var here := game.where()
	_feel_t -= delta
	if _feel_t <= 0.0:
		_feel_t = 0.15
		_under(here)
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		_white()
		_near(here)
	_draw_some()


## How the truck's tires hold where it is.
func _under(here: Vector3) -> void:
	var f := field.find(Vector2(here.x, here.z))
	game.truck.tread = 1.0
	if not f.is_empty():
		var t: SnowField.Street = f[0]
		var k := t.strip(f[2])
		game.truck.tread = field.grip_at(t, t.cell(f[1]), k) if k >= 0 else 0.6


## Time that is skipped, in seconds of the clock.
func pass_(seconds: float) -> void:
	if on:
		_tell()
		# A storm runs ten times as fast as the clock. The forecast's does not bury the city in a night.
		field.step(minf(seconds, 1800.0) if from_sky else seconds)


func _white() -> void:
	whole = clampf((field.plain.loose[0] + field.plain.pack[0]) / FULL, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("snow", whole)
	Footing.snow = whole
	game.main.sky.slush = 0.55 * clampf(field.fell / 0.5, 0.0, 1.0) if temp > 15.0 else 0.0
	# Snow sticks to the glass of the cameras over the road. They call all the time then, as a dirty one does.
	Sensors.snowed = clampf((fall - 0.4) * 0.35, 0.0, 0.5) + 0.12 * whole


# ---------------------------------------------------------------- what drivers feel

func _feel(c: Traffic.Car) -> Vector2:
	if c.link.is_empty():
		return field.lane_feel(c.lane, c.s)
	var n := int(c.link.node)
	if not field.corners.has(n):
		return field.lane_feel(c.lane, 0.0) if c.lane >= 0 else Vector2.ONE
	var t: SnowField.Street = field.corners[n]
	var g := field.grip_at(t, 0, 0)
	return Vector2(SnowField.pace(g, t.loose[0]), g)


## How many times as likely a crash is at a place: more on snow, more again on a hill.
func risk(at: Vector3) -> float:
	var worst := 1.0
	for e: int in field.around(Vector2(at.x, at.z), 14.0):
		var t := field.street(e)
		var i := 0 if Vector2(at.x, at.z).distance_to(TrashRoute.on(field.net.edges[e], t.s0)[0]) < Vector2(at.x, at.z).distance_to(TrashRoute.on(field.net.edges[e], t.s1)[0]) else t.n - 1
		for k in t.m:
			if t.strips[k][2] == "lane":
				worst = maxf(worst, 1.0 + 5.0 * pow(1.0 - field.grip_at(t, i, k), 2.0) * (1.0 + 10.0 * t.steep))
	return worst


# ---------------------------------------------------------------- what is seen

func _snowfall() -> void:
	if fall <= 0.02:
		if _flakes:
			_flakes.emitting = false
		return
	if _flakes == null:
		_flakes = _make_flakes()
		add_child(_flakes)
	_flakes.emitting = true
	_flakes.amount_ratio = clampf(0.25 + fall * 0.45, 0.25, 1.0)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_flakes.global_position = cam.global_position + Vector3(0, 6.5, 0)


static func _make_flakes() -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 9000
	g.lifetime = 5.5
	g.preprocess = 5.0
	g.local_coords = false
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_aabb = AABB(Vector3(-26, -18, -26), Vector3(52, 26, 52))
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(20, 2.0, 20)
	p.direction = Vector3(0.35, -1, 0.15)
	p.spread = 12.0
	p.initial_velocity_min = 1.3
	p.initial_velocity_max = 2.4
	p.gravity = Vector3.ZERO
	p.scale_min = 0.6
	p.scale_max = 1.7
	p.turbulence_enabled = true
	p.turbulence_noise_strength = 0.6
	p.turbulence_noise_scale = 4.0
	p.turbulence_influence_min = 0.03
	p.turbulence_influence_max = 0.10
	g.process_material = p
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.86, 0.90, 0.96, 0.75)
	m.albedo_texture = Crashes.soft()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.8
	m.distance_fade_max_distance = 3.0
	q.material = m
	g.draw_pass_1 = q
	return g


## Which pieces of street and which junctions need their snow drawn now.
func _near(here: Vector3) -> void:
	var p := Vector2(here.x, here.z)
	var keep := {}
	var open := {}
	var best := Vector2i.ZERO
	var least := FAR
	var found := false
	var now := Dice.msec()
	var r := ceili(FAR / SnowField.GRID)
	var k := SnowField.square(p)
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			for q: Array in field.pieces(k + Vector2i(x, z)):
				var far := p.distance_to(q[1])
				if far > FAR:
					continue
				keep[q[0]] = true
				open[q[0].x] = true
				if far < least and not _sheets.has(q[0]) and int(_late.get(q[0], 0)) < now:
					least = far
					best = q[0]
					found = true
	for q: Vector2i in _sheets.keys():
		if not keep.has(q):
			_sheets[q].queue_free()
			_sheets.erase(q)
	field.forget(open)
	# One a turn, the nearest first: each asks the ground for its height in many places.
	if found:
		var s := SnowSheet.new()
		add_child(s)
		if s.lay(field.street(best.x) if best.x >= 0 else field.corner(-1 - best.x), field, game.main.world, best.y):
			_sheets[best] = s
		else:
			# The ground is not there yet.
			_late[best] = now + 1500
			s.queue_free()
		_t = 0.03


## A few streets a frame have their picture brought up to date, and only those that have changed.
func _draw_some() -> void:
	var l := _sheets.values()
	for i in mini(2, l.size()):
		_turn = (_turn + 1) % l.size()
		SnowSheet.paint((l[_turn] as SnowSheet).t)


## Everything near the player is drawn before anybody looks: after a jump across the city.
func settle() -> void:
	if not on:
		return
	var here := game.where()
	_late.clear()
	for i in 260:
		var n := _sheets.size() + _late.size()
		_near(here)
		if _sheets.size() + _late.size() <= n:
			break


# ---------------------------------------------------------------- playing together

## What the others hear of it: the weather, and how deep it lies where nobody plows.
func wire() -> Array:
	return [fall, sleet, temp, field.plain.loose[0], field.plain.ice[0], field.fell] if on else []


## Weather that there can be, or none: see `wire`.
static func fits(d: Variant) -> bool:
	if not d is Array or not d.is_empty() and d.size() != 6:
		return false
	for i: int in d.size():
		if not Fit.num(d[i], [0.0, 0.0, -60.0, 0.0, 0.0, 0.0][i], [30.0, 10.0, 80.0, 200.0, 20.0, 500.0][i]):
			return false
	return true


func hear(d: Array) -> void:
	if d.is_empty():
		if heard:
			end()
		return
	if from_sky:
		end()                       # the storm that somebody plows in takes the place of the forecast's
	if on and not heard:
		return
	if not on:
		begin({"fall": d[0], "sleet": d[1], "temp": d[2], "deep": d[3], "coat": d[4]})
		heard = true
	fall = d[0]
	sleet = d[1]
	temp = d[2]
