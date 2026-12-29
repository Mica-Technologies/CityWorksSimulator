class_name SweeperTruck
extends RoadTruck
## The street sweeper: brooms that fetch the dirt out of the gutter, a head that blows it loose and sucks it up, water for
## the dust, and a hopper that fills and has to be tipped out in the yard. What it does to a street is in DirtField.

signal full                          # nothing more goes into the hopper
signal dry_                          # the water is used up
signal poured(m3: float, at: Vector3)

const HOPPER := 5.5                  # cubic metres
const TANK := 230.0                  # gallons
const DRINKS := 0.13                 # gallons to a metre swept
const GOOD := 4.6                    # metres a second, 10 mph: faster than this it leaves a trail
const ARM := 1.72                  # how far its right broom reaches, from the middle of the truck
const HEAD := 1.24                   # and its head and left broom to the other side
const SHAPE := 65.0                  # farther off than this it is drawn as a plain shape
## [its name in Keys.LIST, the lever or switch, words]
const KEYS := [["sweep_brooms", "brooms", "Brooms down, up"], ["sweep_head", "head", "Pickup head down, up"], ["sweep_fan", "fan", "Fan"], ["sweep_water", "water", "Water"], ["sweep_tip", "tip", "Tip the hopper"]]

var dirt: DirtField                  # the streets that have any, or nothing
var brooms := false
var head := false
var fan := false
var water := false
var tip := false                     # the hopper goes up, or down again
var load_ := 0.0                     # cubic metres in the hopper
var tank := TANK
var room := HOPPER                   # what the hopper holds
var cask := TANK                     # and the water tank
var sip := DRINKS
var good := GOOD
var arm := ARM
var reach := HEAD                    # and to the other side
var wide := 1.16                     # half of the truck
var spill := 4.8                     # how far behind it the pile lands
var may_tip := Callable()            # why it cannot be tipped out here, or ""
var inlet := Vector3(1.18, 1.05, -0.80)      # where the fill hose goes on, away from the traffic
var propped := false                 # the safety prop is under the hopper
var guard := false                   # somebody works in the street beside it, on foot
var raining := false                 # the street is wet by itself, so there is no dust
var under := []                      # what DirtField.find says of the curb beside it
var dusty := 0.0                     # metres swept with no water
var trail := 0.0                     # and too fast
var against := 0.0                   # and the wrong way up the street
var swept := 0.0                     # metres of curb
var picked := 0.0                    # cubic metres since the job began
var _parts := {}
var _work: Array[SpotLight3D] = []
var _bar := ShaderMaterial.new()     # the arrow bar
var _was_on := -1
var _shade: MeshInstance3D
var _solid_parts: Array[MeshInstance3D] = []
var _rockers: Array[MeshInstance3D] = []
var _set := -1                       # how the switches stood the last time
var _port := SubViewport.new()       # what the camera behind sees
var _eye := Camera3D.new()
var _rear_view := MeshInstance3D.new()
var _rear_t := 0.0
static var _keep_lamps := {}         # the meshes of the lamps, the same for every one of these trucks
var _lean := 0.0                     # how far the hopper is up, 0 to 1
var _drop_ := 0.0                    # how far the brooms are down
var _low := 0.0                      # and the head
var _last := Vector3.INF
var _done := []                      # the curb and the cell that was swept last
var _busy := 0.0
var _roar := AudioStreamPlayer3D.new()
var _brush := AudioStreamPlayer3D.new()
var _spray: GPUParticles3D
var _dust: GPUParticles3D
var _pour: GPUParticles3D


static func make() -> RoadTruck:
	return SweeperTruck.new()


func rack() -> Dictionary:
	return {}


func holds() -> Dictionary:
	return {}


func _cab() -> Array[ArrayMesh]:
	return DutyCab.cab()


func _bed() -> Mesh:
	return SweepBody.fixed()


## Its levers and switches in the cab.
func keys() -> Array:
	return KEYS


## What hangs on it for the work on foot: [place, how large to point at, name].
func hooks() -> Dictionary:
	return StormWork.RACK


## What people call it.
func called() -> String:
	return "sweeper"


## How a tool is called on this truck.
func tool_name(k: String) -> String:
	return "hand hose" if k == "hose" else k


## As plain as it is from far away.
func _plain() -> ArrayMesh:
	return SweepBody.far()


func _name_it() -> void:
	kind = "sweeper"
	burns = "sweeper"
	number = 438


func _ready() -> void:
	_name_it()
	super()
	_fit_out()
	_far_off()
	_camera()
	_panel()
	_roar.stream = TrashSounds.pump()
	_roar.unit_size = 5.0
	_roar.max_distance = 70.0
	_roar.position = Vector3(0, 1.8, -1.0)
	add_child(_roar)
	_pose()


## The parts that move.
func _fit_out() -> void:
	_parts.barrel = _mesh(_parts.hopper, SweepBody.barrel(), 0.4)
	_parts.ram = _mesh(_parts.hopper, SweepBody.ram(), 0.1)
	for e: float in [-1.0, 1.0]:
		var a := Node3D.new()
		a.position = Vector3(e * SweepBody.BROOM.x, 0, SweepBody.BROOM.z)
		add_child(a)
		var arm_ := _mesh(a, SweepBody.arm(), 0.6)
		if e < 0.0:
			arm_.rotation.y = PI
			arm_.scale.z = -1.0
		var b := Node3D.new()
		a.add_child(b)
		_mesh(b, SweepBody.broom(), 0.6)
		_parts["arm" + ("l" if e < 0.0 else "r")] = a
		_parts["broom" + ("l" if e < 0.0 else "r")] = b
	var q := Node3D.new()
	q.position = Vector3(0, 0, SweepBody.HEAD_Z)
	add_child(q)
	_mesh(q, SweepBody.head(), 0.6)
	_parts.head = q
	_parts.hoses = _mesh(self, SweepBody.hoses(), 0.6)
	_parts.hoses.position.y = SweepBody.HOSE_TOP
	_brush.stream = TrashSounds.roll()
	_brush.unit_size = 4.0
	_brush.max_distance = 50.0
	add_child(_brush)
	_spray = SweepModels.stream(self, Vector3(0, 0.35, -4.27), "spray", Vector3(0.95, 0.01, 0.02))
	_dust = SweepModels.stream(self, Vector3(0.2, 0.15, 0.7), "dust", Vector3(1.1, 0.08, 0.5))
	_pour = SweepModels.stream(self, Vector3(0, 0.95, 3.10), "pour", Vector3(0.8, 0.15, 0.1))


func _solids() -> void:
	for q: Array in [[Vector3(0, 1.55, -3.05), Vector3(2.1, 2.0, 2.1)], [Vector3(0, 1.75, -1.75), Vector3(2.06, 1.9, 1.5)], [Vector3(0, 1.85, -0.81), Vector3(2.24, 1.9, 0.5)], [Vector3(0, 1.85, 1.70), Vector3(2.30, 1.75, 3.2)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


func _racks() -> void:
	for e: float in [-1.0, 1.0]:
		Usable.make(self, door(e), Vector3(0.14, 1.5, 0.95), "Driver's door" if e < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")


## Where a door is taken hold of: -1 is the driver's.
func door(e: float) -> Vector3:
	return Vector3(e * 1.10, 1.55, float(seat().front) + 0.56)


func _words() -> void:
	var ink := Color(0.10, 0.12, 0.14)
	var blue := DutyCab.letters()
	var says := DutyCab.words()
	for e: float in [-1.0, 1.0]:
		var turn := PI / 2.0 * e
		var x := e * (DutyCab.WIDE + 0.004)
		_word(says[0], Vector3(x, 1.500, -1.98), turn, 0.040, blue, 1)
		_word(says[1], Vector3(x, 1.145, -1.98), turn, 0.044, ink, 1)
		_word("STREET MAINTENANCE", Vector3(x, 1.080, -1.98), turn, 0.030, ink, 1)
		_word_on(_parts.hopper, str(number), Vector3(e * 1.154, 2.40, 2.74) - SweepBody.HINGE, turn, 0.16, ink).visibility_range_end = 70.0
		_word_on(_parts.hopper, "DRUMMOCK  CurbHound", Vector3(e * 1.154, 2.41, 2.00) - SweepBody.HINGE, turn, 0.062, blue)
	_word_on(_parts.door, "SW %d" % number, Vector3(0.52, 1.52, 3.372) - SweepBody.LID, 0.0, 0.060, ink)
	_word("KEEP BACK", Vector3(-0.88, 0.60, 2.149), 0.0, 0.050, Color(0.95, 0.94, 0.90), 1)
	_word("200 FEET", Vector3(0.88, 0.60, 2.149), 0.0, 0.050, Color(0.95, 0.94, 0.90), 1)


func _word_on(parent: Node3D, text: String, at: Vector3, turn: float, high: float, col: Color) -> Label3D:
	_word(text, at, turn, high, col, 1)
	var l: Label3D = get_child(get_child_count() - 1)
	l.reparent(parent, false)
	return l


# ---------------------------------------------------------------- the lamps, and how it looks from far away

func _hue(what: String, col: Color, own: Color) -> StandardMaterial3D:
	if not _lamps.has(what):
		var m := StandardMaterial3D.new()
		m.albedo_color = own
		m.roughness = 0.12
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.0
		_lamps[what] = m
	return _lamps[what]


## One mesh for all the lamps that burn together.
func _lens(parent: Node3D, s: Solid, what: String, key := "") -> void:
	const HUES := {"head": [Color(1.0, 0.95, 0.86), Color(0.80, 0.83, 0.86)], "left": [Color(1.0, 0.45, 0.03), Color(0.78, 0.36, 0.04)], "right": [Color(1.0, 0.45, 0.03), Color(0.78, 0.36, 0.04)], "amber": [Color(1.0, 0.45, 0.03), Color(0.78, 0.36, 0.04)],
		"tail": [Color(1.0, 0.05, 0.02), Color(0.42, 0.02, 0.02)], "brake": [Color(1.0, 0.05, 0.02), Color(0.50, 0.02, 0.02)], "back": [Color(1.0, 0.97, 0.9), Color(0.82, 0.84, 0.86)], "work": [Color(1.0, 0.98, 0.92), Color(0.75, 0.78, 0.80)], "beacon": [Color(1.0, 0.45, 0.03), Color(0.80, 0.34, 0.03)]}
	key = what if key == "" else key
	if not _keep_lamps.has(key):
		_keep_lamps[key] = s.mesh(StandardMaterial3D.new())
	var mi := MeshInstance3D.new()
	mi.mesh = _keep_lamps[key]
	mi.material_override = _hue(what, HUES[what][0], HUES[what][1])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_burns[what] = _burns.get(what, []) + [mi]


func _spot(parent: Node3D, at: Vector3, turn: Vector3, reach: float, wide: float, power: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = at
	l.rotation_degrees = turn
	l.spot_range = reach
	l.spot_angle = wide
	l.light_energy = power
	l.light_color = Color(1.0, 0.95, 0.87)
	l.visible = false
	parent.add_child(l)
	return l


func _lights() -> void:
	_shell()
	var pl := seat()
	_cab_light.position = Vector3(0, 2.50, float(pl.front) + 0.9)
	_cab_light.omni_range = 2.4
	_cab_light.light_specular = 0.0
	_cab_light.light_color = Color(0.93, 0.96, 1.0)
	_cab_light.visible = false
	add_child(_cab_light)
	eyes = pl.eye
	DashDials.put(self, self, pl.dash + Vector3(0, 0.003, 0.007), 0.5)
	_dash = Label3D.new()
	_dash.font = UI.mono_font()
	_dash.font_size = 40
	_dash.pixel_size = 0.00092
	_dash.outline_size = 0
	_dash.modulate = Color(0.55, 0.92, 1.0)
	_dash.transform = readout().translated_local(Vector3(0, 0, 0.020))
	_dash.visibility_range_end = 3.0
	add_child(_dash)


## The parts that carry the lamps, and the lamps.
func _shell() -> void:
	# The hopper and its door come first: most of the lamps are on them.
	var h := Node3D.new()
	h.position = SweepBody.HINGE
	add_child(h)
	_mesh(h, SweepBody.hopper(), 0.22)
	var d := Node3D.new()
	d.position = SweepBody.LID - SweepBody.HINGE
	h.add_child(d)
	_mesh(d, SweepBody.door(), 0.22)
	_parts = {"hopper": h, "door": d}
	var front := DutyCab.lamps()
	_lens(self, front.head, "head", "chead")
	_lens(self, front.turnl, "left", "cleft")
	_lens(self, front.turnr, "right", "cright")
	_lens(self, front.marker, "amber", "cmark")
	var back := SweepBody.lamps()
	for k: String in back:
		_lens(h, back[k], k, "h" + k)
	back = SweepBody.door_lamps()
	for k: String in back:
		_lens(d, back[k], k, "d" + k)
	var b := SweepBody.beacon()
	_lens(h, b, "beacon", "beacon")
	h.get_child(-1).position = Vector3(0, 2.865, 2.93) - SweepBody.HINGE
	for e: float in [-1.0, 1.0]:
		_lens(self, b, "beacon", "beacon")
		get_child(-1).position = Vector3(e * 0.62, DutyCab.ROOF - 0.02, -1.45)
		_heads.append(Headlamps.lit(_spot(self, Vector3(e * 0.86, 0.92, -4.3), Vector3(-4, 0, 0), 60.0, 32.0, 12.0)))
	# Work lamps: one on each broom, and one that looks at the street behind.
	for e: float in [-1.0, 1.0]:
		_work.append(_spot(self, Vector3(e * 1.0, 1.35, -1.15), Vector3(-58, e * -28, 0), 4.0, 48.0, 3.0))
	_work.append(_spot(h, Vector3(0, 2.05, 3.2) - SweepBody.HINGE, Vector3(-38, 180, 0), 11.0, 52.0, 4.0))
	_beacon.position = Vector3(0, 2.95, 2.93)
	_beacon.omni_range = 16.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	var bar := MeshInstance3D.new()
	bar.mesh = SweepBody.bar()
	_bar.shader = load("res://shaders/lightbar.gdshader")
	bar.material_override = _bar
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(bar)


## Not the shape of a road truck: `_far_off` gives it its own, once all its parts are there.
func _far() -> void:
	pass


## Near by it is some thirty meshes, from far away one of a few hundred triangles.
func _far_off() -> void:
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).visibility_range_end <= 0.0:
			n.visibility_range_end = SHAPE
			n.visibility_range_end_margin = 4.0
	var mi := _mesh(self, _plain(), 0.35)
	mi.visibility_range_begin = SHAPE
	mi.visibility_range_begin_margin = 4.0
	# Close by, the plain shape throws the shadow too, a little smaller so that it stays under the skin.
	_shade = _mesh(self, _plain(), 0.35)
	_shade.visibility_range_end = SHAPE
	_shade.scale = Vector3(0.96, 0.97, 0.98)
	_shade.position = Vector3(0, 0.01, 0)
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		if n != mi and n != _shade and n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_solid_parts.append(n)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _odd() -> bool:
	return _lean > 0.01


## With the hopper up it has another shape: then every part throws its own shadow.
func _shadows() -> void:
	var up := _odd()
	if up == (_shade.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF):
		return
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if up else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shade.visible = not up
	for n in _solid_parts:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if up else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The switches of the sweeper on the box beside the driver, in the order of their keys, each with a lamp that says it is on.
## And a second wheel at the right, for whoever would rather look down at the curb.
func _panel() -> void:
	var list := keys()
	var pl := seat()
	var box := Node3D.new()
	box.transform = Transform3D(Basis(Vector3.RIGHT, 0.25), pl.box)
	add_child(box)
	var plate := Solid.new()
	plate.box(Vector3(0, 0.006, -0.05), Vector3(0.125, 0.004, 0.085), "#17181a:0.6", 0.003)
	for i in list.size():
		plate.box(Vector3(-0.096 + i * 0.048, 0.011, -0.03), Vector3(0.016, 0.003, 0.028), "black", 0.002)
	var pn := plate.node(box, 0.0)
	pn.visibility_range_end = 4.0
	pn.set_instance_shader_parameter("indoors", 1.0)
	for i in list.size():
		var n := MeshInstance3D.new()
		if not _keep_lamps.has("rocker"):
			var r := Solid.new()
			r.box(Vector3.ZERO, Vector3(0.012, 0.006, 0.024), "#3a3c40:0.4", 0.004)
			_keep_lamps.rocker = r.mesh()
			var g := SphereMesh.new()
			g.radius = 0.0055
			g.height = 0.008
			g.radial_segments = 8
			g.rings = 4
			_keep_lamps.dot = g
		n.mesh = _keep_lamps.rocker
		n.position = Vector3(-0.096 + i * 0.048, 0.016, -0.03)
		n.visibility_range_end = 4.0
		n.set_instance_shader_parameter("indoors", 1.0)
		box.add_child(n)
		var d := MeshInstance3D.new()
		d.mesh = _keep_lamps.dot
		d.material_override = _hue("key" + str(list[i][1]), Color(0.2, 1.0, 0.35) if list[i][1] != "tip" else Color(1.0, 0.5, 0.05), Color(0.10, 0.14, 0.11))
		d.position = Vector3(-0.096 + i * 0.048, 0.012, -0.085)
		d.visibility_range_end = 4.0
		box.add_child(d)
		_rockers.append(n)
	if pl.side == 0.0:
		return      # one seat, in the middle
	var w := _mesh(self, TrashModels.steering(), 0.1)
	w.transform = Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(-pl.rim.x, pl.rim.y, pl.rim.z))
	w.visibility_range_end = 20.0
	w.set_instance_shader_parameter("indoors", 1.0)


## The camera over the door. Its picture comes up on the screen in the cab when the truck backs up.
func _camera() -> void:
	_port.size = Vector2i(320, 210)
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_port)
	_eye.fov = 95.0
	_eye.far = 40.0
	_port.add_child(_eye)
	var q := QuadMesh.new()
	q.size = Vector2(0.285, 0.187)
	_rear_view.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _port.get_texture()
	_rear_view.material_override = m
	_rear_view.transform = readout().translated_local(Vector3(0, 0, 0.0195))
	_rear_view.visible = false
	add_child(_rear_view)


# ---------------------------------------------------------------- the levers

func all_back() -> bool:
	return true


func reset() -> void:
	brooms = false
	head = false
	fan = false
	water = false
	tip = false
	dusty = 0.0
	trail = 0.0
	against = 0.0
	swept = 0.0
	picked = 0.0
	mode = "off"
	guard = false
	propped = false
	_done = []


func stowed() -> bool:
	return not (brooms or head or fan or water or tip) and _lean < 0.02


func stays() -> String:
	return "The hopper is up. Bring it down first." if tip or _lean > 0.02 else ""


func lightness() -> float:
	return 0.12


func held_still() -> bool:
	return super() or _lean > 0.02


## What it swept before has nothing to do with where it stands now.
func put(at: Vector3, heading: Vector3) -> void:
	super(at, heading)
	_last = Vector3.INF


## A lever or a switch of the cab, by its name in KEYS.
func push(what: String) -> void:
	match what:
		"brooms": brooms = not brooms
		"head": head = not head
		"fan": fan = not fan
		"water":
			if not water and tank <= 0.0:
				GameState.toast.emit("The water tank is empty. Call for a hydrant on the job page, or fill up at the yard.", "warn")
				return
			water = not water
		"tip":
			if not tip:
				var why: String = may_tip.call() if may_tip.is_valid() else ""
				if absf(speed) > 0.2:
					why = "Stop the truck first."
				elif brooms or head:
					why = "Lift the brooms and the pickup head first."
				if why != "":
					GameState.toast.emit(why, "warn")
					return
			elif propped:
				GameState.toast.emit("The safety prop is still under the hopper. Take it out first.", "warn")
				return
			tip = not tip
	_air.play()


func _unhandled_input(e: InputEvent) -> void:
	if driver == null or driver.frozen or not e is InputEventKey or e.echo or not e.pressed:
		return
	for k: Array in keys():
		if e.is_action(k[0]):
			push(k[1])


func turn_board() -> void:
	pass


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	# With the hopper in the air it stays where it is.
	if _lean > 0.02 and gas != 0.0:
		gas = 0.0
		brake = true
	super(delta, gas, turn, brake)


func _physics_process(delta: float) -> void:
	super(delta)
	work()


## What it has done to the street since the last time it was asked.
func work() -> void:
	if dirt == null or dirt.curbs.is_empty():
		under = []
		return
	var here := global_position
	if _last == Vector3.INF or _last.distance_to(here) > 30.0:
		_last = here
		_done = []
	var went := Vector2(here.x - _last.x, here.z - _last.z)
	if went.length() < 0.3:
		return
	var f := Vector2(-global_basis.z.x, -global_basis.z.z).normalized()
	var ahead := went.dot(f) > 0.0
	_last = here
	under = dirt.find(Vector2(here.x, here.z))
	if under.is_empty() or not ahead or not (brooms or head):
		_done = []
		return
	var c: DirtField.Curb = under[0]
	var way: Vector2 = TrashRoute.on(dirt.edge(c.e), under[1])[1]
	var with := way.dot(f) * (1.0 if c.side == 0 else -1.0)
	if absf(with) < 0.5:
		return
	var i := c.cell(under[1])
	if not _done.is_empty() and _done[0] == c and _done[1] == i:
		return
	var from := i
	if not _done.is_empty() and _done[0] == c:
		from = int(_done[1]) + (1 if i > int(_done[1]) else -1)
	_done = [c, i]
	var pace := absf(speed)
	# The broom only throws it before the head, and the head only takes what the fan pulls.
	var pull := (0.97 - 0.62 * clampf((pace - good - 0.6) / 5.0, 0.0, 1.0)) if fan else 0.12
	var spray := water and tank > 0.0
	# Going against the traffic the curb is on its left, where the broom does not reach as far.
	var x: float = under[2]
	var x0 := x - (arm if with > 0.0 else reach)
	var x1 := x + (reach if with > 0.0 else arm)
	var got := 0.0
	var k := from
	while true:
		got += dirt.sweep(c, k, x0, x1, pull if brooms and head else (0.10 if brooms else 0.0), pull if head else 0.0, spray, room - load_ - got)
		swept += c.long()
		if spray:
			tank = maxf(0.0, tank - sip * c.long())
		elif got > 0.0 and not raining:
			dusty += c.long()
		if pace > good + 1.8 and head:
			trail += c.long()
		if with < 0.0 and not DirtField.KINDS[c.kind].get("open", false):
			against += c.long()
		if k == i:
			break
		k += 1 if i > k else -1
	_busy = 0.6 if got > 0.0 else 0.0
	if water and tank <= 0.0:
		water = false
		dry_.emit()
	if got > 0.0:
		load_ += got
		picked += got
		if load_ >= room - 0.02:
			load_ = room
			full.emit()


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	# The board says caution while it is at work, as the beacons do.
	mode = "caution" if guard and driver == null and absf(speed) < 0.2 or driver and (brooms or head or fan or _lean > 0.02) else "off"
	super(delta)
	_shine(delta)
	# It stands in the street for hours: its beacon is for the drivers behind, not for the one in the cab.
	_beacon.light_energy *= 0.3
	_move(delta)
	_empty(delta)
	_hum(_roar, fan and (driver != null or guard), 0.9 + 0.1 * absf(speed) / good, -10.0)
	if driver:
		_dash.text = _readout()


func _readout() -> String:
	return "HOPPER %d%%\nWATER %d gal\nCURB %s" % [roundi(load_ / room * 100.0), int(tank), "%.1f ft" % curb_feet() if curb_feet() < 12.0 else "--"]


func _move(delta: float) -> void:
	var moved := _drop_ != (1.0 if brooms else 0.0) or _low != (1.0 if head else 0.0) or _lean != (1.0 if tip else 0.0)
	if moved:
		_drop_ = move_toward(_drop_, 1.0 if brooms else 0.0, delta * 1.1)
		_low = move_toward(_low, 1.0 if head else 0.0, delta * 1.2)
		_lean = move_toward(_lean, 1.0 if tip else 0.0, delta * 0.16)
		_pose()
	var turning := brooms and driver != null
	if turning:
		_parts.brooml.rotation.y -= delta * 7.0
		_parts.broomr.rotation.y += delta * 7.0
	_busy = maxf(0.0, _busy - delta)
	_spray.emitting = water and driver != null and (brooms or head)
	_dust.emitting = _busy > 0.0 and not water and not raining and absf(speed) > 0.5
	_hum(_brush, turning and absf(speed) > 0.3, 1.3, -8.0)


## What is in it runs out behind once it is up.
func _empty(delta: float) -> void:
	var out := _lean > 0.55 and load_ > 0.0
	_pour.emitting = out
	if out:
		var m3 := minf(load_, delta * 1.1)
		load_ -= m3
		if load_ < 0.02:
			m3 += load_
			load_ = 0.0
		poured.emit(m3, to_global(Vector3(0, 0, spill)))


## From its side to the curb, in feet. 99 where there is none to sweep.
func curb_feet() -> float:
	return maxf(0.0, (float(under[2]) - wide) / 0.3048) if not under.is_empty() else 99.0


func _hum(a: AudioStreamPlayer3D, on: bool, pitch: float, db: float) -> void:
	if a.playing != on:
		if on:
			a.play()
		else:
			a.stop()
	if on:
		a.pitch_scale = pitch
		a.volume_db = db


## The arrow bar, the work lamps and the picture of the camera.
func _shine(delta: float) -> void:
	var t := fmod(Time.get_ticks_msec() / 1000.0, 1.6)
	var on := 0
	match mode:
		# The arrow grows toward the side to pass on; caution goes to and fro between the ends.
		"left": on = (0xff << maxi(0, 7 - int(t * 8.0))) & 0xff if t < 1.2 else 0
		"right": on = (1 << mini(8, int(t * 8.0) + 1)) - 1 if t < 1.2 else 0
		"caution": on = 0xc3 if fmod(t, 0.8) < 0.4 else 0x3c
	if on != _was_on:
		_was_on = on
		_bar.set_shader_parameter("on", on)
	var list := keys()
	var set_ := 0
	for i in list.size():
		set_ |= int(get(list[i][1])) << i
	if set_ != _set:
		_set = set_
		for i in _rockers.size():
			var yes := set_ >> i & 1 == 1
			_rockers[i].rotation.x = -0.22 if yes else 0.22
			(_lamps["key" + str(list[i][1])] as StandardMaterial3D).emission_energy_multiplier = 3.0 if yes else 0.0
	var dark := GameState.night > 0.1
	var busy := dark and (guard or driver != null and (brooms or head or _backing or _lean > 0.02))
	if _work[0].visible != busy:
		for l in _work:
			l.visible = busy
		(_lamps.work as StandardMaterial3D).emission_energy_multiplier = 5.0 if busy else 0.0
	var look := _backing and driver == GameState.player
	if _rear_view.visible != look:
		_rear_view.visible = look
		_dash.visible = not look
	if look:
		_rear_t -= delta
		if _rear_t <= 0.0:
			_rear_t = 0.1
			_eye.global_transform = _behind()
			_port.render_target_update_mode = SubViewport.UPDATE_ONCE


## Where the camera behind looks from.
func _behind() -> Transform3D:
	return (_parts.hopper as Node3D).global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.60), Vector3(0, 2.06, 3.22) - SweepBody.HINGE)


func _pose() -> void:
	var u := smoothstep(0.0, 1.0, _drop_)
	for e: float in [-1.0, 1.0]:
		var side := "l" if e < 0.0 else "r"
		_parts["arm" + side].position = Vector3(e * lerpf(0.72, SweepBody.BROOM.x, u), lerpf(0.13, 0.0, u), SweepBody.BROOM.z)
		# Toward the gutter and forward a little, so that the outer edge does the work.
		_parts["arm" + side].rotation = Vector3(-0.05 * u, 0, -e * 0.07 * u)
	var low := lerpf(0.17, 0.0, smoothstep(0.0, 1.0, _low))
	_parts.head.position.y = low
	_parts.hoses.scale.y = SweepBody.HOSE_TOP - 0.41 - low
	_parts.hopper.rotation.x = smoothstep(0.0, 1.0, _lean) * 0.86
	_parts.door.rotation.x = -clampf(_lean * 2.2, 0.0, 1.0) * 1.70
	_shadows()
	# Each ram looks at its other end.
	var a := SweepBody.RAM_A - SweepBody.HINGE
	var b: Vector3 = _parts.door.transform * (SweepBody.RAM_B - SweepBody.LID)
	var d := Vector3(0, b.y - a.y, b.z - a.z)
	var on := Basis(Vector3.RIGHT, -atan2(d.y, d.z))
	_parts.barrel.transform = Transform3D(on, Vector3(0, a.y, a.z))
	_parts.ram.transform = Transform3D(on, Vector3(0, b.y, b.z))
