class_name PoliceCar
extends Truck
## The traffic unit's patrol car: a light bar with three settings, a siren, a message board behind, and a gear tray that
## slides out under the raised rear door.

signal wanted(what: String)          # somebody reaches for gear, or brings it back

const LIGHTS := ["off", "scene", "run"]
const LIGHTS_SAY := {"off": "off", "scene": "on", "run": "on, with the siren"}
const BOARD := ["", "<<<", ">>>", "SLOW\nDOWN", "CRASH\nAHEAD"]
## [place on the tray, size to point at, name, how many]
const GEAR := {
	"cone": [Vector3(-0.42, 0.34, -0.06), Vector3(0.36, 0.66, 0.36), "Cones", 8],
	"flare": [Vector3(0.02, 0.05, 0.36), Vector3(0.40, 0.12, 0.32), "LED flares", 8],
	"stop": [Vector3(0.44, 0.24, -0.06), Vector3(0.36, 0.40, 0.36), "Portable stop signs", 4],
	"wheel": [Vector3(0.02, 0.24, -0.06), Vector3(0.40, 0.40, 0.32), "Measuring wheel", 1],
	"paddle": [Vector3(-0.42, 0.05, 0.36), Vector3(0.36, 0.12, 0.32), "STOP/SLOW paddle", 1],
	"vest": [Vector3(0.44, 0.05, 0.36), Vector3(0.36, 0.12, 0.32), "Reflective vest", 1],
}

var lights := "off"
var board := ""
var open_ := false
var stock := {}
const COLORS := ["#15306b", "#d9a010", "#15306b"]      # stripe, line and letters, unless the map says otherwise
var _half := 2.35
var _bar: Array = []                 # [material, lamp, which half of the beat]
var _text: Label3D
var _tray := Node3D.new()
var _gate := Node3D.new()
var _show := {}
var _gear: Array[Usable] = []
var _siren := AudioStreamPlayer3D.new()


static func make() -> PoliceCar:
	return PoliceCar.new()


func _ready() -> void:
	GameState.truck = self
	kind = "police"
	burns = "cruiser"
	eyes = CabKit.eye(kind)
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_half = float(Vehicles.LENGTH.suv) / 2.0
	var mi := MultiMeshInstance3D.new()
	_view = MultiMesh.new()
	_view.transform_format = MultiMesh.TRANSFORM_3D
	_view.use_colors = true
	_view.use_custom_data = true
	_view.mesh = Vehicles.mesh("suv")
	_view.instance_count = 1
	_view.set_instance_transform(0, Transform3D.IDENTITY)
	_view.set_instance_color(0, Color(0.88, 0.88, 0.87))
	mi.multimesh = _view
	add_child(mi)
	var cs := CollisionShape3D.new()
	_shape = BoxShape3D.new()
	_shape.size = Vector3(1.86, 1.3, _half * 2.0)
	cs.shape = _shape
	cs.position.y = 1.0
	add_child(cs)
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.66, 0.85, -_half - 0.05)
		l.rotation_degrees.x = -4.0
		l.spot_range = 60.0
		l.spot_angle = 32.0
		l.light_energy = 12.0
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_engine.stream = Sounds.motor()
	_engine.unit_size = 4.0
	_engine.max_distance = 60.0
	add_child(_engine)
	_siren.stream = Sounds.siren()
	_siren.unit_size = 12.0
	_siren.max_distance = 380.0
	_siren.volume_db = -5.0
	_siren.position = Vector3(0, 1.6, -1.0)
	add_child(_siren)
	_marks()
	_lamps()
	_rear_gear()
	for s: float in [-1.0, 1.0]:
		var u := Usable.make(self, Vector3(s * 0.97, 1.0, -0.15), Vector3(0.14, 1.2, 1.1), func() -> String: return "Driver's door" if s < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
		u.second_hint = func() -> String: return "Light bar: %s. Switch it" % LIGHTS_SAY[lights]
		u.second = next_lights
	reset()


func _solid(parent: Node3D, make_: Callable) -> void:
	var s := Solid.new()
	make_.call(s)
	s.node(parent, 0.15)


func _marks() -> void:
	var col: Array = Maps.livery("police", COLORS)
	var ink := Color.html(col[2]) if col != COLORS else Color(0.08, 0.19, 0.42)
	_solid(self, func(s: Solid) -> void:
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * 0.937, 0.74, 0.10), Vector3(0.006, 0.055, 1.45), col[0] + ":0.4", 0.002)
			s.box(Vector3(e * 0.937, 0.66, 0.10), Vector3(0.006, 0.012, 1.45), col[1] + ":0.4", 0.002)
		# The push bar.
		for x: float in [-0.34, 0.34]:
			s.box(Vector3(x, 0.62, -_half - 0.07), Vector3(0.03, 0.24, 0.03), "black", 0.01)
		for y: float in [0.46, 0.66, 0.84]:
			s.rod(Vector3(-0.52, y, -_half - 0.09), Vector3(0.52, y, -_half - 0.09), 0.018, "black", 8)
		# The light bar and the board's case.
		s.box(Vector3(0, 1.755, 0.10), Vector3(0.60, 0.018, 0.13), "black", 0.01)
		s.box(Vector3(0, 1.93, 1.55), Vector3(0.58, 0.20, 0.035), "black", 0.012)
		for x: float in [-0.40, 0.40]:
			s.rod(Vector3(x, 1.66, 1.55), Vector3(x, 1.76, 1.55), 0.016, "steel", 8))
	for e: float in [-1.0, 1.0]:
		_word("POLICE", Vector3(e * 0.945, 0.90, 0.35), PI / 2.0 * e, 0.17, ink)
		_word("TRAFFIC UNIT", Vector3(e * 0.945, 0.58, 0.35), PI / 2.0 * e, 0.055, ink)
		_word("CITY OF " + Maps.city().to_upper(), Vector3(e * 0.945, 0.51, 0.35), PI / 2.0 * e, 0.036, Color(0.12, 0.12, 0.14))
		_word("T4", Vector3(e * 0.945, 0.92, -1.60), PI / 2.0 * e, 0.085, Color(0.12, 0.12, 0.14))
	_text = Label3D.new()
	_text.font = UI.mono_font()
	_text.font_size = 96
	_text.pixel_size = 0.0019
	_text.line_spacing = -14.0
	_text.outline_size = 0
	_text.modulate = Color(1.0, 0.62, 0.10)
	_text.position = Vector3(0, 1.93, 1.592)
	_text.double_sided = false
	add_child(_text)


func _word(text: String, at: Vector3, turn: float, high: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UI.sign_font(0)
	l.font_size = 96
	l.pixel_size = high / 68.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.rotation.y = turn
	l.visibility_range_end = 90.0
	add_child(l)


func _lamps() -> void:
	for i in 4:
		var red := i < 2
		var col := Color(1.0, 0.03, 0.02) if red else Color(0.03, 0.12, 1.0)
		var m := StandardMaterial3D.new()
		m.albedo_color = col * 0.3
		m.roughness = 0.15
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.0
		var b := BoxMesh.new()
		b.size = Vector3(0.27, 0.085, 0.22)
		b.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.position = Vector3(-0.43 + i * 0.287, 1.815, 0.10)
		add_child(mi)
		var lamp: OmniLight3D = null
		if i % 3 == 0:
			lamp = OmniLight3D.new()
			lamp.position = Vector3(-0.5 if red else 0.5, 2.05, 0.10)
			lamp.omni_range = 16.0
			lamp.light_color = col
			lamp.light_energy = 0.0
			add_child(lamp)
		_bar.append([m, lamp, i % 2])


# ---------------------------------------------------------------- the gear behind

func _rear_gear() -> void:
	add_child(_gate)
	_solid(_gate, func(s: Solid) -> void:
		s.box(Vector3(0, 1.72, _half + 0.40), Vector3(0.70, 0.030, 0.50), "white", 0.02)
		s.box(Vector3(0, 1.12, _half + 0.012), Vector3(0.60, 0.40, 0.010), "black", 0.002))
	add_child(_tray)
	_solid(_tray, func(s: Solid) -> void:
		s.box(Vector3(0, -0.03, 0.14), Vector3(0.66, 0.025, 0.44), "trim", 0.008)
		s.box(Vector3(0, 0.02, 0.57), Vector3(0.66, 0.06, 0.012), "steel", 0.004)
		for x: float in [-0.66, 0.66]:
			s.box(Vector3(x, 0.02, 0.14), Vector3(0.010, 0.06, 0.44), "steel", 0.004))
	_tray.position = Vector3(0, 0.80, _half + 0.24)
	for k: String in GEAR:
		var n := Node3D.new()
		n.position = GEAR[k][0] * Vector3(1, 0, 1)
		_tray.add_child(n)
		_show[k] = n
		_gear.append(Usable.make(_tray, GEAR[k][0], GEAR[k][1], _name.bind(k), func() -> void: wanted.emit(k), _hint.bind(k)))
	var u := Usable.make(self, Vector3(0, 1.25, _half + 0.02), Vector3(1.3, 0.8, 0.10), "Rear door", func() -> void: set_open(not open_), func() -> String: return "Close it" if open_ else "Open it")
	u.second_hint = func() -> String: return "Message board: %s. Change it" % (board.replace("\n", " ") if board != "" else "off")
	u.second = next_board
	u.reach = 3.0
	bins.append(u)
	set_open(false)


func set_open(yes: bool) -> void:
	open_ = yes
	_tray.visible = yes
	_gate.visible = yes
	for u in _gear:
		u.collision_layer = Usable.LAYER if yes else 0


func _name(k: String) -> String:
	if k == "vest":
		return "Reflective vest" if int(stock.vest) > 0 else "You have the vest on"
	return "%s: %d" % [GEAR[k][2], stock[k]] if int(GEAR[k][3]) > 1 else (GEAR[k][2] if int(stock[k]) > 0 else "%s goes here" % GEAR[k][2])


func _hint(k: String) -> String:
	if k == "vest":
		return "Put it on" if int(stock.vest) > 0 else "Take it off"
	var h := PoliceHands.of(GameState.player)
	if h.held == k:
		return "Put it back"
	return "Your hands are full" if h.held != "" else "Take it"


## Takes gear off the tray, or puts it back.
func out(k: String, n: int) -> void:
	stock[k] = clampi(int(stock[k]) - n, 0, int(GEAR[k][3]))
	_fill(k)


func _fill(k: String) -> void:
	var at: Node3D = _show[k]
	for c in at.get_children():
		c.free()
	for i in int(stock[k]):
		var n := PoliceHands.thing(k)
		at.add_child(n)
		match k:
			"cone": n.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.72), Vector3(0, i * 0.036, 0))
			"flare": n.position = Vector3(-0.12 + 0.08 * (i % 4), 0.03 + 0.045 * (i / 4), 0)
			"stop": n.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * 0.42), Vector3(0, 0.02 + i * 0.05, 0.12))
			"wheel": n.transform = Transform3D(Basis(Vector3.FORWARD, PI / 2.0).scaled(Vector3.ONE * 0.6), Vector3(-0.1, 0.08, 0))
			"paddle": n.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * 0.38), Vector3(0, 0.04, 0.30))


func reset() -> void:
	for k: String in GEAR:
		stock[k] = int(GEAR[k][3])
		_fill(k)


func all_back() -> bool:
	return GEAR.keys().all(func(k: String) -> bool: return k == "vest" or int(stock[k]) >= int(GEAR[k][3]))


# ---------------------------------------------------------------- switches

func next_lights() -> void:
	set_lights(LIGHTS[(LIGHTS.find(lights) + 1) % LIGHTS.size()])
	GameState.toast.emit("Light bar %s." % LIGHTS_SAY[lights], "info")


func hints() -> Array:
	return [[Keys.title("police_lights"), "light bar: %s" % ("off" if lights == "off" else "on")], [Keys.title("police_siren"), "siren: %s" % ("on" if lights == "run" else "off")], [Keys.title("police_board"), "message board"], [Keys.title("forward") + " " + Keys.title("back"), "drive, brake"], [Keys.title("jump"), "hard brake"], [Keys.title("use"), "get out"]]


## The two switches at the wheel. The siren never runs without the lights.
func switch_lights() -> void:
	set_lights("scene" if lights == "off" else "off")


func switch_siren() -> void:
	set_lights("scene" if lights == "run" else "run")


func set_lights(what: String) -> void:
	lights = what
	if lights == "run" and not GameState.automated:
		_siren.play()
	else:
		_siren.stop()


func next_board() -> void:
	board = BOARD[(BOARD.find(board) + 1) % BOARD.size()]
	_text.text = board


func set_cones(_on: bool) -> void:
	pass


func get_in(pl: Player) -> void:
	if PoliceHands.of(pl).held != "":
		GameState.toast.emit("Your hands are full. Put it back in the car.", "warn")
		return
	set_open(false)
	super(pl)


func get_out() -> void:
	super()
	if driver == null and lights == "run":
		set_lights("scene")


func _process(_delta: float) -> void:
	var dark := GameState.night > 0.1
	for l in _heads:
		l.visible = dark and driver != null
	var t := Time.get_ticks_msec() / 1000.0
	for q: Array in _bar:
		var on: bool = lights != "off" and (GameState.reduce_flashing or fmod(t * 1.7 + q[2] * 0.5, 1.0) < 0.5 and fmod(t * 9.0, 1.0) < 0.6)
		q[0].emission_energy_multiplier = 9.0 if on else 0.05
		if q[1]:
			q[1].light_energy = (6.0 if on else 0.0) * (1.0 if GameState.night > 0.2 else 0.35)
	_text.visible = board != "" and (GameState.reduce_flashing or fmod(t, 1.6) < 1.2)
