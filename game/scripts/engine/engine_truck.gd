class_name EngineTruck
extends Truck
## The fire engine the player drives: warning lights, a siren with two voices, an air horn, the emitter that
## asks signals for the green, and the pump with its panel on the driver's side.

const NOSE := -4.9                   # half of its length, ahead of the middle
const PANEL := NOSE + 3.76           # where the pump panel begins
const RANGE := FireRuns.RANGE
const OWN_LAYER := 1 << 13           # the engine itself, so that its own flashing lights do not turn the cab red
const ROOM := Vector3(5.0, 1.5, 14.0) # what it needs round it, to work at its sides and behind

signal worked(what: String)          # something on it has been used

var pump := EnginePump.new()
var number := 4
var lights := false
var siren := ""                      # "", "wail" or "yelp"
var signals: Signals
var stuck := Callable()              # why it cannot move just now, "" when it can
var usable := {}                     # what can be used on it, by name
var greens := 0                      # signals that turned for it
var _asked := {}
var _bar: Array = []                 # [material, group, lamp]
var _voice := AudioStreamPlayer3D.new()
var _horn := AudioStreamPlayer3D.new()
var _hum := AudioStreamPlayer3D.new()
var _click := AudioStreamPlayer3D.new()
var _needles: Array[Node3D] = []
var _flag := Traffic.Car.new()       # stands for the engine in the eyes of the other drivers
var _look := 0.0
var _lit := false


static func make(n: int) -> EngineTruck:
	var t := EngineTruck.new()
	t.number = n
	return t


func _ready() -> void:
	GameState.truck = self
	kind = "engine"
	eyes = Vector3(-0.62, 2.28, NOSE + 1.15)
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var mi := MultiMeshInstance3D.new()
	_view = MultiMesh.new()
	_view.transform_format = MultiMesh.TRANSFORM_3D
	_view.use_colors = true
	_view.use_custom_data = true
	_view.mesh = Vehicles.mesh("engine")
	_view.instance_count = 1
	_view.set_instance_transform(0, Transform3D.IDENTITY)
	_view.set_instance_color(0, Color(0.82, 0.82, 0.80))
	mi.multimesh = _view
	mi.layers = OWN_LAYER
	add_child(mi)
	var cs := CollisionShape3D.new()
	_shape = BoxShape3D.new()
	_shape.size = Vector3(2.4, 2.5, 9.9)
	cs.shape = _shape
	cs.position.y = 1.72
	add_child(cs)
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.9, 1.05, NOSE - 0.1)
		l.rotation_degrees.x = -4.0
		l.spot_range = 60.0
		l.spot_angle = 32.0
		l.light_energy = 12.0
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_beacon.visible = false
	add_child(_beacon)
	_engine.stream = Sounds.motor()
	_engine.unit_size = 7.0
	_engine.max_distance = 90.0
	add_child(_engine)
	for q: Array in [[_voice, 14.0, 600.0], [_horn, 12.0, 400.0], [_hum, 5.0, 50.0]]:
		(q[0] as AudioStreamPlayer3D).unit_size = q[1]
		(q[0] as AudioStreamPlayer3D).max_distance = q[2]
		add_child(q[0])
	_voice.pitch_scale = 0.82
	_voice.position.z = NOSE
	_horn.stream = EngineSounds.air_horn()
	_hum.stream = Sounds.motor()
	_hum.pitch_scale = 1.3
	_click.stream = Sounds.small("clunk")
	_click.position = Vector3(-1.3, 1.6, PANEL + 0.5)
	add_child(_click)
	_lamps()
	_words()
	_cab()
	_doors()
	_panel()


func _lamps() -> void:
	for q: Array in [[Vector3(-0.72, 3.22, NOSE + 1.2), 0], [Vector3(0.72, 3.22, NOSE + 1.2), 1], [Vector3(0, 3.22, NOSE + 1.2), 2], [Vector3(-0.8, 1.35, NOSE - 0.05), 1], [Vector3(0.8, 1.35, NOSE - 0.05), 0], [Vector3(-0.95, 3.0, 4.92), 0], [Vector3(0.95, 3.0, 4.92), 1]]:
		var high: bool = q[0].y > 3.1
		var b := BoxMesh.new()
		b.size = Vector3(0.62, 0.17, 0.34) if high else Vector3(0.24, 0.12, 0.05)
		var m := StandardMaterial3D.new()
		var col := Color(1.0, 0.03, 0.02) if q[1] < 2 else Color(0.9, 0.95, 1.0)
		m.albedo_color = col * 0.35
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.0
		b.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.position = q[0]
		add_child(mi)
		var o: OmniLight3D = null
		if high and q[1] < 2:
			o = OmniLight3D.new()
			o.position = q[0] + Vector3(0, 0.3, 0)
			o.omni_range = 18.0
			o.light_color = col
			o.light_cull_mask = 0xFFFFF & ~OWN_LAYER
			o.visible = false
			add_child(o)
		_bar.append([m, q[1], o])


func _words() -> void:
	for q: Array in [["ENGINE %d" % number, 0.30, Vector3(1.222, 2.72, 2.2), PI / 2.0], ["ENGINE %d" % number, 0.30, Vector3(-1.222, 2.72, 2.2), -PI / 2.0], ["FIRE DEPT", 0.13, Vector3(1.232, 1.20, NOSE + 2.98), PI / 2.0], ["FIRE DEPT", 0.13, Vector3(-1.232, 1.20, NOSE + 2.98), -PI / 2.0]]:
		var l := Label3D.new()
		l.text = q[0]
		l.font = UI.road_font()
		l.font_size = 96
		l.pixel_size = q[1] / 70.0
		l.outline_size = 0
		l.modulate = Color(0.93, 0.93, 0.90) if q[1] > 0.2 else Color(0.08, 0.08, 0.09)
		l.shaded = true
		l.position = q[2]
		l.rotation.y = q[3]
		l.visibility_range_end = 90.0
		add_child(l)


## What the driver sees of the cab: the dash, the wheel, and the radio between the seats.
func _cab() -> void:
	var s := Solid.new()
	s.span(Vector3(-1.14, 1.30, NOSE + 0.10), Vector3(1.14, 1.58, NOSE + 0.52), "dash", 0.04)
	s.span(Vector3(-0.22, 1.10, NOSE + 0.52), Vector3(0.22, 1.62, NOSE + 0.86), "trim", 0.03)
	s.span(Vector3(-0.17, 1.40, NOSE + 0.855), Vector3(0.17, 1.58, NOSE + 0.872), "screen", 0.004)
	for e: float in [-0.62, 0.62]:
		s.span(Vector3(e - 0.26, 0.98, NOSE + 0.98), Vector3(e + 0.26, 1.16, NOSE + 1.48), "seat", 0.05)
		s.span(Vector3(e - 0.26, 1.10, NOSE + 1.44), Vector3(e + 0.26, 1.90, NOSE + 1.60), "seat", 0.05)
	# The doors under their windows, and the posts that hold the roof.
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(e * 1.13, 0.60, NOSE + 0.14), Vector3(e * 1.19, 1.60, NOSE + 1.40), "liner", 0.02)
		s.span(Vector3(e * 1.09, 1.10, NOSE + 0.62), Vector3(e * 1.14, 1.17, NOSE + 1.10), "trim", 0.015)
		s.span(Vector3(e * 1.10, 1.56, NOSE + 0.23), Vector3(e * 1.16, 2.74, NOSE + 0.36), "liner", 0.02)
		s.span(Vector3(e * 1.10, 1.56, NOSE + 1.30), Vector3(e * 1.16, 2.74, NOSE + 1.50), "liner", 0.02)
		s.span(Vector3(e * 1.10, 2.58, NOSE + 0.30), Vector3(e * 1.16, 2.76, NOSE + 1.40), "liner", 0.02)
	s.span(Vector3(-1.14, 2.60, NOSE + 0.24), Vector3(1.14, 2.74, NOSE + 0.40), "liner", 0.02)
	var mi := s.node(self, 0.1)
	mi.layers = OWN_LAYER
	var rim := MeshInstance3D.new()
	rim.layers = OWN_LAYER
	rim.mesh = TrashModels.steering()
	rim.position = Vector3(-0.62, 1.62, NOSE + 0.66)
	rim.rotation.x = -0.75
	add_child(rim)


func _put(key: String, at: Vector3, size: Vector3, name_: Variant, act: Callable, hint: Variant, second := Callable(), second_hint: Variant = "", hold := 0.0) -> Usable:
	var u := Usable.make(self, at, size, name_, act, hint)
	u.second = second
	u.second_hint = second_hint
	u.hold = hold
	usable[key] = u
	return u


func _doors() -> void:
	for s: float in [-1.0, 1.0]:
		_put("door" if s < 0.0 else "officer", Vector3(s * 1.26, 1.5, NOSE + 0.85), Vector3(0.12, 1.9, 0.95), "Driver's door" if s < 0.0 else "Officer's door", func() -> void: get_in(GameState.player), "Get in and drive")
	_rear = _put("cones", Vector3(0.75, 1.0, 5.02), Vector3(0.7, 1.0, 0.2), func() -> String: return "Cones" + (" are out" if cones else ""), func() -> void: set_cones(not cones), func() -> String: return "Take them in" if cones else "Set out the work zone")


# ---------------------------------------------------------------- the pump panel

func _tap(what: String) -> void:
	_click.play()
	worked.emit(what)


func _panel() -> void:
	var x := -1.27
	var gauge := func() -> String: return pump.text()
	for q: Array in [["gauge", 0.26], ["gauge2", 0.60]]:
		_put(q[0], Vector3(x, 2.12, PANEL + q[1]), Vector3(0.08, 0.24, 0.24), gauge, Callable(), "" )
		var n := Node3D.new()
		n.position = Vector3(-1.246, 2.12, PANEL + q[1])
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.004, 0.075, 0.007)
		mi.mesh = b
		mi.position.y = 0.032
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.05, 0.03)
		mi.material_override = m
		n.add_child(mi)
		add_child(n)
		_needles.append(n)
	_put("shift", Vector3(x, 1.42, PANEL + 0.24), Vector3(0.10, 0.18, 0.20), func() -> String: return "Pump shift: %s" % ("PUMP" if pump.engaged else "ROAD"), func() -> void:
		if absf(speed) > 0.1 or driver:
			return
		pump.engaged = not pump.engaged
		if not pump.engaged:
			pump.throttle = 0.0
		_tap("shift"), func() -> String: return "Back to road" if pump.engaged else "Engage the pump")
	_put("throttle", Vector3(x, 1.42, PANEL + 0.62), Vector3(0.10, 0.18, 0.24), func() -> String: return "Throttle: %d psi at the pump" % roundi(pump.psi), func() -> void:
		if not pump.engaged:
			GameState.toast.emit("Engage the pump first.", "warn")
			return
		pump.turn(true)
		worked.emit("throttle"), "Up 10 psi", func() -> void:
			pump.turn(false)
			worked.emit("throttle"), "Down 10 psi")
	var gate := func(key: String, i: int, name_: String, prop: String) -> void:
		_put(key, Vector3(x, 1.70, PANEL + 0.15 + i * 0.14), Vector3(0.10, 0.22, 0.12), func() -> String: return "%s: %s" % [name_, "open" if pump.get(prop) else "shut"], func() -> void:
			pump.set(prop, not pump.get(prop))
			_tap(key), func() -> String: return "Shut it" if pump.get(prop) else "Open it")
	gate.call("tank", 0, "Tank to pump", "tank_valve")
	gate.call("line", 1, "Crosslay 1", "line_gate")
	gate.call("fdc", 2, "Discharge 2, sprinkler line", "fdc_gate")
	gate.call("refill", 3, "Tank fill", "refill")
	_put("intake", Vector3(x, 0.98, PANEL + 0.64), Vector3(0.14, 0.34, 0.34), func() -> String: return "Main intake: %s" % ("open" if pump.intake_open else "shut"), func() -> void:
		pump.intake_open = not pump.intake_open
		_tap("intake"), func() -> String: return "Shut it" if pump.intake_open else "Open it to the hydrant")


# ---------------------------------------------------------------- lights, siren and the green

func set_lights(on: bool) -> void:
	lights = on
	if not on:
		set_siren("")


func set_siren(how: String) -> void:
	siren = how
	if how == "":
		_voice.stop()
		return
	_voice.stream = Sounds.siren() if how == "wail" else EngineSounds.yelp()
	_voice.play()


func hints() -> Array:
	return [[Keys.title("engine_lights"), "lights off" if lights else "lights on"], [Keys.title("engine_siren"), "siren: %s" % ("off" if siren == "" else siren)], [Keys.title("engine_horn"), "air horn"], [Keys.title("forward") + " " + Keys.title("back"), "drive, brake"], [Keys.title("jump"), "hard brake"], [Keys.title("use"), "get out"]]


func _unhandled_input(e: InputEvent) -> void:
	if driver == null or driver.frozen or not e is InputEventKey or not e.pressed or e.echo:
		return
	if e.is_action("engine_lights"):
		set_lights(not lights)
	elif e.is_action("engine_siren"):
		lights = true
		set_siren({"": "wail", "wail": "yelp", "yelp": ""}[siren])


func get_in(p: Player) -> void:
	var why: String = stuck.call() if stuck.is_valid() else ""
	if why != "":
		GameState.toast.emit(why, "warn")
		return
	super(p)
	worked.emit("aboard")


func get_out() -> void:
	super()
	if driver == null:
		if siren != "":
			set_siren("")
		worked.emit("off")


func _process(delta: float) -> void:
	super(delta)
	if lights or _lit:
		_lit = lights
		_blink()
	var honk := driver != null and not driver.frozen and Input.is_action_pressed("engine_horn") and not GameState.automated
	if honk != _horn.playing:
		_horn.playing = honk
	if pump.engaged != _hum.playing:
		_hum.playing = pump.engaged
	_hum.volume_db = -14.0 + pump.psi * 0.05
	for i in _needles.size():
		_needles[i].rotation.x = deg_to_rad(-135.0 + 270.0 * clampf((pump.psi if i else pump.intake) / 300.0, 0.0, 1.0))
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_make_way(lights and driver != null)
	if lights and driver != null:
		emit()


func _blink() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for q: Array in _bar:
		var on: bool = lights and (GameState.reduce_flashing or fmod(t * 1.8 + q[1] * 0.5, 1.0) < 0.5 and fmod(t * 8.0, 1.0) < 0.6)
		q[0].emission_energy_multiplier = (3.0 if GameState.reduce_flashing else 8.0) if on else 0.0
		if q[2] != null:
			q[2].visible = on
			q[2].light_energy = (3.0 if GameState.reduce_flashing else 7.0) * (1.0 if GameState.night > 0.2 else 0.3)


## Asks every signal ahead for the green, as the emitters of the city's other engines do.
func emit() -> void:
	if signals == null:
		return
	var f := -global_basis.z
	for s: SignalSite in signals.awake:
		for a: Dictionary in s.approaches:
			var q := int(a.phase)
			var h := Vector3(a.heading[0], 0, a.heading[1])
			var to := Vector3(a.stop[0] - global_position.x, 0, a.stop[2] - global_position.z)
			var ahead := to.dot(h)
			if f.dot(h) < 0.9 or ahead > RANGE or ahead < -6.0 or absf(to.dot(Vector3(-h.z, 0, h.x))) > 16.0 + ahead * 0.06:
				continue
			if s.evp.has(q):
				s.evp_seen[q] = 1.5
				if ahead < 1.0 and not _asked.has(s):
					_asked[s] = true
					greens += int(s.aspect(a) in ["G", "GA"])


## Drivers ahead in the same lane pull over for it.
func _make_way(on: bool) -> void:
	if traffic == null:
		return
	if not on:
		traffic.beacons.erase(_flag)
		return
	var best := 3.0
	_flag.lane = -1
	for q: Array in traffic._near:
		var l := traffic.lane(q[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(global_position, l.pts[i], l.pts[i + 1])
			var far := Vector2(p.x - global_position.x, p.z - global_position.z).length()
			if far < best and (l.pts[i + 1] - l.pts[i]).normalized().dot(-global_basis.z) > 0.6:
				best = far
				_flag.lane = l.id
				_flag.s = l.cum[i] + l.pts[i].distance_to(p)
	_flag.v = speed
	_flag.pos = global_position
	_flag.dir = -global_basis.z
	if _flag not in traffic.beacons:
		traffic.beacons.append(_flag)


func _exit_tree() -> void:
	if traffic:
		traffic.beacons.erase(_flag)
