class_name BusRig
extends Node3D
## How a transit bus looks, inside and out: body, doors, ramp, seats, lamps and signs, all made in code. Nose to -Z,
## wheels on y = 0, doors on +X. `pose` moves the parts to where a BusSystems has them.

## Half length, axles, rear door, where the raised floor starts, rows of seats. Metres.
const SPEC := {
	"forty": {"name": "40-ft bus", "l": 6.1, "front": -3.35, "rear": 3.72, "door2": [0.75, 1.95], "step": 2.55, "left": [-0.75, 0.02, 0.79, 1.56], "right": [-0.75, 0.0], "back": [3.05, 3.82, 4.55], "kg": 12800.0},
	"thirty": {"name": "30-ft bus", "l": 4.7, "front": -1.95, "rear": 2.42, "door2": [-0.35, 0.85], "step": 1.3, "left": [-0.35, 0.42], "right": [], "back": [1.85, 2.62, 3.25], "kg": 9600.0},
}
const W := 1.28
const FLOOR := 0.40
const HIGH := 0.84
const BELT := 1.15
const TOP := 2.40
const COLORS := ["#e4e2da", "#0d5560", "#d99a2b"]    # body, skirt and stripe, unless the map says otherwise

var kind := "forty"
var q: Dictionary
var wheels: Array[Node3D] = []
var seats: Array[Dictionary] = []    # {at, yaw, seat, who}
var stands: Array[Dictionary] = []   # {at, yaw, who}
var bay := {}                        # where a wheelchair rides: {at, yaw, who}
var ramp: Node3D
var rack := Node3D.new()
var rack_out := 0.0                  # 1 when the bicycle rack is folded down
var lamps := {}
var entry := OmniLight3D.new()
var _leaves := []                    # [node, which door, which way it swings]
var _signs: Array[Label3D] = []
var _next: Label3D
var _bell: Label3D
var _wipers: Array[Node3D] = []
var _wet: MeshInstance3D              # rain on the windshield, there only while it falls
var _swept := 0.0                    # where the wipers are in their round, radians
var _inside: Array[OmniLight3D] = []


static func make(kind_: String) -> BusRig:
	var r := BusRig.new()
	r.kind = kind_
	r.q = SPEC[kind_]
	r._build()
	return r


func nose() -> float:
	return -float(q.l)


func front_door() -> Vector3:
	return Vector3(W, FLOOR, nose() + 0.97)


func rear_door() -> Vector3:
	return Vector3(W, FLOOR, (float(q.door2[0]) + float(q.door2[1])) / 2.0)


func farebox() -> Vector3:
	return Vector3(-0.12, FLOOR, nose() + 1.05)


func eye() -> Vector3:
	return Vector3(-0.74, 1.90, nose() + 1.41)


func floor_at(z: float) -> float:
	var s: float = q.step
	return FLOOR if z < s - 0.30 else ((FLOOR + HIGH) / 2.0 if z < s else HIGH)


# ---------------------------------------------------------------- building

## All that is only for near by. What is far away is one plain shape, the lamps that burn, and the signs.
const AWAY := 65.0

func _part(on: Node3D, name_: String, dirt: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BusModels.get_(kind, name_)
	if dirt >= 0.0:
		mi.set_instance_shader_parameter("dirt", dirt)
	on.add_child(mi)
	return mi


func _build() -> void:
	var l: float = q.l
	var n := -l
	_part(self, "shell", 0.30)
	var room := _part(self, "room", 0.10)
	room.set_instance_shader_parameter("indoors", 0.85)
	_part(self, "glass", -1.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rack.position = Vector3(0, 0.55, n - 0.10)
	add_child(rack)
	_part(rack, "rack", 0.1)
	for x: Array in BusModels.seats(q):
		seats.append({"at": x[0], "yaw": x[1], "who": null})
	_places()
	_doors(BusModels.doors(q))
	_wheels([float(q.front), float(q.rear)])
	_glass(n)
	_lamps(n, l)
	RoadTruck._near(self)
	_part(self, "far", 0.3).visibility_range_begin = AWAY
	_letters(n, l)


## Where a wheelchair rides, and where people stand.
func _places() -> void:
	var a: float = float(q.front) + 0.95
	bay = {"at": Vector3(-0.86, FLOOR, a + 0.35), "yaw": 0.0, "who": null}
	var z := a - 0.2
	while z < float(q.step) - 0.45:
		stands.append({"at": Vector3(0.14 if stands.size() % 2 == 0 else -0.14, FLOOR, z), "yaw": PI / 2.0 if stands.size() % 2 == 0 else -PI / 2.0, "who": null})
		z += 0.52


func _doors(list: Array) -> void:
	for i in 2:
		var z: Array = list[i]
		var half: float = (z[1] - z[0]) / 2.0
		for e: float in [-1.0, 1.0]:
			var x := -e * half                           # the leaf runs from its hinge to the middle
			var leaf := Node3D.new()
			leaf.position = Vector3(W - 0.03, 0, z[0] if e < 0.0 else z[1])
			add_child(leaf)
			_part(leaf, "leaf_%d" % roundi(x * 1000.0), 0.15)
			_part(leaf, "pane_%d" % roundi(x * 1000.0), -1.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_leaves.append([leaf, i, e])
	# The ramp folds out of the floor inside the front door.
	ramp = Node3D.new()
	ramp.position = Vector3(W - 0.05, FLOOR + 0.004, (list[0][0] + list[0][1]) / 2.0)
	add_child(ramp)
	_part(ramp, "ramp", 0.4)


func _wheels(ax: Array) -> void:
	for i in 2:
		for e: float in [1.0, -1.0]:
			var w := Node3D.new()
			w.position = Vector3(e * (W - 0.17), TrashModels.TYRE, ax[i])
			add_child(w)
			var spin := Node3D.new()
			spin.name = "Spin"
			w.add_child(spin)
			var m := MeshInstance3D.new()
			m.mesh = TrashModels.wheel(i == 1)
			m.set_instance_shader_parameter("dirt", 0.4)
			if e < 0.0:
				m.rotation.y = PI
			spin.add_child(m)
			w.set_meta("front", i == 0)
			wheels.append(w)


const HUBS := [-1.02, 0.12]          # of the wipers, across
const PARKED := 0.06
const SWEEP := 1.5

## The wipers, and the pane on which the rain shows.
func _glass(n: float) -> void:
	for x: float in HUBS:
		var arm := Node3D.new()
		arm.position = Vector3(x, 1.18, n + 0.030)
		arm.rotation.z = PARKED
		add_child(arm)
		_part(arm, "wiper", 0.05)
		_wipers.append(arm)
	_wet = MeshInstance3D.new()
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector2(-1.12, 1.16)
	var b := Vector2(1.12, 2.38)
	for p: Vector2 in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
		t.set_uv(p - a)
		t.add_vertex(Vector3(p.x, p.y, n + 0.042))
	_wet.mesh = t.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rain_glass.gdshader")
	m.set_shader_parameter("left", Vector2(HUBS[0] - a.x, 0.02))
	m.set_shader_parameter("right", Vector2(HUBS[1] - a.x, 0.02))
	m.set_shader_parameter("from", PARKED)
	m.set_shader_parameter("sweep", SWEEP)
	_wet.material_override = m
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wet.set_meta("unseen", true)
	_wet.visible = false
	add_child(_wet)


## In the rain the wipers go, and faster in a storm. Out of it they finish their round and lie down.
func wipe(delta: float, rain: float, seen: bool) -> void:
	if rain <= 0.0 and _swept == 0.0 and not _wet.visible:
		return
	_swept += delta * TAU / (1.1 if rain > 0.7 else 1.7)
	if _swept >= TAU:
		_swept = fmod(_swept, TAU) if rain > 0.0 else 0.0
	for w in _wipers:
		w.rotation.z = PARKED + SWEEP * (0.5 - 0.5 * cos(_swept))
	_wet.visible = seen and rain > 0.0
	if _wet.visible:
		var m := _wet.material_override as ShaderMaterial
		m.set_shader_parameter("phase", _swept)
		m.set_shader_parameter("amount", rain)


var _burns := {}                      # group of lamps -> its mesh

## Each group of lamps is one shape with a material of its own, whose glow says how bright it is.
func _lamps(n: float, l: float) -> void:
	var groups := BusModels.lamps(kind)
	groups["inside"] = [Color(0.93, 0.97, 1.0)]
	for g: String in groups:
		var col: Color = groups[g][0]
		var m := StandardMaterial3D.new()
		m.albedo_color = col.darkened(0.55 if g != "inside" else 0.15)
		m.roughness = 0.2
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.0
		lamps[g] = m
		var mi := _part(self, "lamp_" + g if g != "inside" else "tubes", -1.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_burns[g] = mi
	entry.position = Vector3(W + 0.1, 2.2, front_door().z)
	entry.omni_range = 3.2
	entry.light_color = Color(1.0, 0.95, 0.85)
	entry.light_energy = 1.2
	entry.visible = false
	add_child(entry)
	for z: float in [n + 2.6, 0.6, l - 1.8]:
		var o := OmniLight3D.new()
		o.position = Vector3(0, 2.2, z)
		o.omni_range = 3.6
		o.light_color = Color(0.93, 0.97, 1.0)
		o.light_specular = 0.1
		o.visible = false
		add_child(o)
		_inside.append(o)


func _text(at: Vector3, yaw: float, size: float, col: Color, font: Font) -> Label3D:
	var t := Label3D.new()
	t.font = font
	t.font_size = 64
	t.pixel_size = size / 46.0
	t.modulate = col
	t.outline_size = 0
	t.position = at
	t.rotation.y = yaw
	t.visibility_range_end = 220.0
	add_child(t)
	return t


func _letters(n: float, l: float) -> void:
	var led := Color(1.0, 0.62, 0.12)
	_signs = [_text(Vector3(0, 2.62, n - 0.006), PI, 0.20, led, UI.mono_font()), _text(Vector3(W + 0.004, 2.45, n + 2.15), PI / 2.0, 0.10, led, UI.mono_font()), _text(Vector3(0, 2.14, l + 0.016), 0.0, 0.20, led, UI.mono_font())]
	for k: float in [-1.0, 1.0]:
		var t := _text(Vector3(k * (W + 0.004), 2.62, 0.4), k * PI / 2.0, 0.17, Color.html(Maps.livery("bus", ["", "0d525c"])[1]), UI.sign_font(0))
		t.text = Maps.short("bus", "City Transit")
		t.shaded = true
	_next = _text(Vector3(0.28, 2.56, n + 0.215), 0.0, 0.055, led, UI.mono_font())
	_bell = _text(Vector3(0.28, 2.46, n + 0.215), 0.0, 0.055, Color(1.0, 0.14, 0.08), UI.mono_font())
	_bell.text = "STOP REQUESTED"
	_bell.visible = false
	for t: Label3D in [_next, _bell]:
		t.visibility_range_end = 14.0
		t.double_sided = false


# ---------------------------------------------------------------- moving it

func sign_(number: String, to: String, next := "") -> void:
	var words := (number + "  " + to.to_upper()).strip_edges()
	_signs[0].text = words
	_signs[0].pixel_size = minf(0.20 / 46.0, 2.2 / maxf(1.0, words.length() * 38.5))
	_signs[1].text = words
	_signs[2].text = number
	_next.text = next
	_next.pixel_size = minf(0.055 / 46.0, 1.5 / maxf(1.0, next.length() * 38.5))


func light(name_: String, k: float) -> void:
	var m := lamps[name_] as StandardMaterial3D
	if m.emission_energy_multiplier == k:
		return
	m.emission_energy_multiplier = k
	# Only those that burn are drawn far away.
	(_burns[name_] as MeshInstance3D).visibility_range_end = 0.0 if k > 0.0 else AWAY + 3.0


func pose(b: BusSystems) -> void:
	for x: Array in _leaves:
		var open: float = b.front if x[1] == 0 else b.rear
		# Each leaf swings in and stands beside the doorway.
		(x[0] as Node3D).rotation.y = float(x[2]) * 1.45 * smoothstep(0.0, 1.0, open)
	var low := b.kneel
	position.y = -0.055 * low
	rotation.z = -0.030 * low
	# It ends on the sidewalk, 15 cm up.
	var drop := FLOOR - 0.095 * low - 0.15
	ramp.rotation.z = lerpf(PI, -asin(clampf(drop / 1.15, 0.0, 0.9)), smoothstep(0.0, 1.0, b.ramp))
	ramp.position.y = FLOOR + 0.004 + 0.022 * (1.0 - b.ramp)
	_bell.visible = b.bell


## The lamps over the seats. The one by the driver is turned down on the road, as drivers do to see out, and up again with
## the front door open.
func night(dark: bool, on: bool, door := 0.0) -> void:
	light("inside", 1.6 if dark and on else 0.0)
	for i in _inside.size():
		_inside[i].visible = dark and on
		_inside[i].light_energy = lerpf(0.30, 1.1, door) if i == 0 else 1.1


## Folds the bicycle rack down or up.
func fold(delta: float, down: bool) -> void:
	var to := 1.0 if down else 0.0
	if rack_out != to:
		rack_out = move_toward(rack_out, to, delta / 1.2)
		rack.rotation.x = -PI / 2.0 * smoothstep(0.0, 1.0, rack_out)


## Where a bicycle stands on it, crosswise, in the bus's own space.
func on_rack() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0.60, nose() - 0.44))


## A seat for somebody: the front ones for those who need them. {} when it is full.
func free_seat(front_first: bool, rng: RandomNumberGenerator) -> Dictionary:
	var open := seats.filter(func(x: Dictionary) -> bool: return x.who == null)
	if open.is_empty():
		return {}
	if front_first:
		open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.z < b.at.z)
		return open[0]
	return open[rng.randi() % open.size()]


func free_place() -> Dictionary:
	for x in stands:
		if x.who == null:
			return x
	return {}
