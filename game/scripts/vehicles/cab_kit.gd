class_name CabKit
extends Node3D
## The inside of a cab, for whoever sits at its wheel: pillars, headliner and door tops that follow the very outline
## the outside is made from, a dash with gauges, seats, and a wheel that turns. It is one mesh for each kind of
## vehicle, made the first time somebody gets in, and it is only there while somebody is. From outside the windows are
## dark, and the outside alone is enough.

const LAYER := 1 << 13               # its own, so that the lights on the roof do not shine through it
## `at`: how far along the vehicle its body was moved. `eye`: the driver's, from the middle of the vehicle. `floor`:
## its height. `wall`: how far behind the eyes the cab ends, 0 for a car with a back seat. `mirror`: [x, y, z] of the
## tall mirrors on arms, for those that have them.
const KINDS := {
	"bucket": {"shape": "fleet_cab", "at": -2.3, "eye": Vector3(-0.47, 1.74, -1.45), "floor": 0.90, "wall": 0.60, "mirror": [1.0, 1.68, -2.02]},
	"crew": {"shape": "crew", "at": 0.0, "eye": Vector3(-0.45, 1.58, -0.62), "floor": 0.72, "wall": 0.0},
	"parking": {"shape": "parking", "at": 0.0, "eye": Vector3(-0.35, 1.24, 0.04), "floor": 0.50, "wall": 0.0},
	"ambulance": {"shape": "truck_cab", "at": -2.15, "eye": Vector3(-0.48, 1.76, -1.52), "floor": 0.90, "wall": 0.74, "mirror": [1.02, 1.66, -2.26]},
	"service": {"shape": "service", "at": 0.0, "eye": Vector3(-0.46, 1.76, -1.06), "floor": 0.80, "wall": 0.62},
	"police": {"shape": "police", "at": 0.0, "eye": Vector3(-0.38, 1.40, -0.08), "floor": 0.67, "wall": 0.0},
	"engine": {"eye": Vector3(-0.62, 2.28, -3.75)},
}

static var _made := {}
static var _glow: StandardMaterial3D
static var _pip: ArrayMesh
static var _wheel: ArrayMesh

var truck: Truck
var _rim := Node3D.new()
var _dial: DashDials
var _light := OmniLight3D.new()
var _say: Label3D                    # the figures or the words on its own device, for those that have one
var _lamps: Array[StandardMaterial3D] = []
var _knob: MeshInstance3D
var _from := Transform3D.IDENTITY    # the first place of that knob, and from one to the next
var _step := 0.0
var _was := -1


func _init() -> void:
	set_meta("unseen", true)         # it is for whoever sits in it: another player sees the outside, see Show

static func has(kind: String) -> bool:
	return KINDS.has(kind)


static func eye(kind: String) -> Vector3:
	return KINDS[kind].eye


static func fit(t: Truck) -> CabKit:
	var c := CabKit.new()
	c.truck = t
	c.name = "Cab"
	var made := inside(t.kind)
	var mi := MeshInstance3D.new()
	mi.name = "Inside"
	mi.mesh = made.mesh
	mi.set_instance_shader_parameter("dirt", 0.08)
	mi.set_instance_shader_parameter("indoors", 1.0)
	c.add_child(mi)
	if _wheel == null:
		_wheel = TrashModels.steering()
	c._rim.position = made.rim
	c._rim.rotation.x = -0.5
	var w := MeshInstance3D.new()
	w.name = "Wheel"
	w.mesh = _wheel
	w.set_instance_shader_parameter("indoors", 1.0)
	c._rim.add_child(w)
	c.add_child(c._rim)
	c._dial = DashDials.put(t, c, made.dial, 0.35)
	var lit := MeshInstance3D.new()
	lit.name = "Lit"
	lit.mesh = made.lit
	c.add_child(lit)
	var all: Array[GeometryInstance3D] = [mi, w, c._dial, lit]
	if made.has("say"):
		all.append_array(c._fit_own(made, float(KINDS[t.kind].at)))
	for g in all:
		g.layers = LAYER
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c._light.position = made.light
	c._light.omni_range = 2.0
	c._light.light_specular = 0.0
	c._light.light_cull_mask = LAYER
	c._light.light_color = Color(0.93, 0.96, 1.0)
	c.add_child(c._light)
	c.seat(false)
	t.add_child(c)
	return c


## What only this kind has: a line of figures or words, small lamps, and a slide with a knob.
func _fit_own(made: Dictionary, z: float) -> Array[GeometryInstance3D]:
	var by := Transform3D(Basis.IDENTITY, Vector3(0, 0, z))
	_say = Label3D.new()
	_say.name = "Say"
	_say.font = UI.mono_font()
	_say.font_size = 48
	_say.pixel_size = float(made.high) / 48.0
	_say.outline_size = 0
	_say.modulate = Color.html(made.color)
	_say.transform = by * (made.say as Transform3D)
	add_child(_say)
	var out: Array[GeometryInstance3D] = [_say]
	if _pip == null:
		var s := Solid.new()
		s.box(Vector3.ZERO, Vector3(0.0085, 0.0045, 0.0015), "white", 0.001)
		_pip = s.mesh()
	for q: Array in made.lamps:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.html(q[1]).darkened(0.85)
		m.set_meta("on", Color.html(q[1]))
		_lamps.append(m)
		var l := MeshInstance3D.new()
		l.mesh = _pip
		l.material_override = m
		l.transform = by * (q[0] as Transform3D)
		add_child(l)
		out.append(l)
	if made.has("knob"):
		var s := Solid.new()
		s.box(Vector3(0, 0, 0.006), Vector3(0.0075, 0.013, 0.008), "red", 0.004)
		_knob = MeshInstance3D.new()
		_knob.mesh = s.mesh()
		_from = by * (made.knob as Transform3D)
		_step = made.step
		_knob.transform = _from
		_knob.set_instance_shader_parameter("indoors", 1.0)
		add_child(_knob)
		out.append(_knob)
	return out


## The switch of the lamps as it is now: 0 is off.
func _set_to() -> int:
	var v: Variant = truck.get("lights")
	return ["off", "scene", "run"].find(v) if v is String else int(v == true)


func _show_own() -> void:
	var mph := roundi(absf(truck.speed) * 2.237)
	var text := "%3d" % mph if _knob else ("READING BOTH SIDES" if mph > 0 else "READER READY")
	if _say.text != text:
		_say.text = text
	var now := _set_to()
	if now == _was:
		return
	_was = now
	for i in _lamps.size():
		var on: Color = _lamps[i].get_meta("on")
		_lamps[i].albedo_color = on if (i == now if _lamps.size() > 1 else now > 0) else on.darkened(0.85)
	if _knob:
		_knob.transform = _from.translated_local(Vector3(_step * now, 0, 0))


## What shines by itself in a cab, the same for all: the colors of its corners, less bright in the dark.
static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
	return _glow


static func dim() -> void:
	var k := snappedf(lerpf(1.0, 0.42, GameState.night), 0.05)
	if _glow.albedo_color.r != k:
		_glow.albedo_color = Color(k, k, k)


## Somebody sits down in it, or has gone.
func seat(on: bool) -> void:
	visible = on
	set_process(on)


func _process(_delta: float) -> void:
	_rim.rotation = Vector3(-0.5, 0, 0)
	_rim.rotate_object_local(Vector3.BACK, truck.smooth.steer * 6.5)
	_light.light_energy = lerpf(0.45, 0.05, GameState.night)
	dim()
	if _say:
		_show_own()


## The mesh of a kind and where its wheel, gauges and light go.
static func inside(kind: String) -> Dictionary:
	if not _made.has(kind):
		_made[kind] = _engine() if kind == "engine" else _build(KINDS[kind])
	return _made[kind]


static func _build(q: Dictionary) -> Dictionary:
	var s := Solid.new()
	var g := Solid.new()             # what shines by itself
	s.at = Transform3D(Basis.IDENTITY, Vector3(0, 0, q.at))
	g.at = s.at
	var p := Vehicles.shape(q.shape)
	var made := Vehicles.rings_of(p)
	var zs: Array[float] = made[0]
	var rings: Array = made[1]
	var e: Vector3 = (q.eye as Vector3) - Vector3(0, 0, q.at)
	var fl: float = q.floor
	var walled: bool = float(q.wall) > 0.0
	var z0: float = p.screen[0]
	var z1: float = p.screen[1]
	var zb: float = minf(e.z + float(q.wall), float(p.l) - 0.05) if walled else float(p.back[1])
	var from := zs.bsearch(z0 - 0.004)
	var to := zs.bsearch(zb)
	# The last place is where the wall stands.
	if walled and zs[to] > zb + 0.004:
		rings[to] = Vehicles._ring_at(rings, zs, zb)
		zs[to] = zb
	_liner(s, p, zs, rings, from, to)
	var x: float = (rings[from][4] as Vector3).x - 0.05
	var d: float = (rings[from][4] as Vector3).y - 0.015
	_doors(s, zs, rings, from, to, fl)
	# The foot of the windshield, up to the hood.
	for k in range(4, 8):
		for m: float in [-1.0, 1.0]:
			var a: Vector3 = rings[from][k] * Vector3(m, 1, 1)
			var b: Vector3 = rings[from][k + 1] * Vector3(m, 1, 1)
			s.use("trim")
			s.quad(a, b, Vector3(b.x, d - 0.06, b.z), Vector3(a.x, d - 0.06, a.z), Vector3.BACK)
	var zd := e.z - 0.66
	var more := _dash(s, g, x, d, z0, zd, e, fl, q.shape)
	if q.shape == "crew":
		# The hard hat rides on the passenger's seat, and the gloves with it.
		var hat := Vector3(-e.x + 0.04, e.y - 0.647, e.z + 0.13)
		s.turned(hat, Vector3.UP, [Vector2(0.142, 0.0), Vector2(0.142, 0.006), Vector2(0.112, 0.014), Vector2(0.108, 0.045), Vector2(0.090, 0.085), Vector2(0.055, 0.110), Vector2(0.0, 0.118)], "#e3a90f:0.4", 20)
		s.box(hat + Vector3(0, 0.086, 0), Vector3(0.012, 0.030, 0.085), "#e3a90f:0.4", 0.010)
		for i in 2:
			s.box(Transform3D(Basis(Vector3.UP, 0.4 + i * 0.5), hat + Vector3(-0.10 + i * 0.04, 0.012 + i * 0.016, -0.18)), Vector3(0.045, 0.010, 0.095), "#b98a4a:0.95", 0.009)
	# The top of the windshield, its shade, and the lamp over the seats.
	var top := Vehicles._ring_at(rings, zs, z1)
	var hy: float = (top[8] as Vector3).y
	var ly: float = (top[6] as Vector3).y
	s.span(Vector3(-(top[6] as Vector3).x + 0.01, ly - 0.055, z1 - 0.02), Vector3((top[6] as Vector3).x - 0.01, hy - 0.035, z1 + 0.05), "liner", 0.02)
	for m: float in [-1.0, 1.0]:
		var up := Vehicles._ring_at(rings, zs, z1 + 0.13)
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(e.x * -m, (up[6] as Vector3).y - 0.045, z1 + 0.13)), Vector3(0.24, 0.010, 0.075), "seat", 0.008)
	var mid := Vehicles._ring_at(rings, zs, e.z)
	s.box(Vector3(0, (mid[8] as Vector3).y - 0.05, e.z), Vector3(0.09, 0.014, 0.05), "lens", 0.01)
	# Floor, front and seats.
	var wide: float = (mid[4] as Vector3).x - 0.03
	s.span(Vector3(-wide, fl - 0.04, z0 + 0.05), Vector3(wide, fl, zb), "trim", 0.0)
	s.span(Vector3(-wide, fl, z0 + 0.05), Vector3(wide, d - 0.05, z0 + 0.09), "trim", 0.0)
	for m: float in [-1.0, 1.0]:
		TrashModels._seat(s, e.x * m, e.y - 0.72, e.z + 0.07)
	s.span(Vector3(-0.13, fl, e.z - 0.45), Vector3(0.13, e.y - 0.66, e.z + 0.32), "trim", 0.03)
	if walled:
		_wall(s, Vehicles._ring_at(rings, zs, zb - 0.02), zb - 0.02, fl, q.shape in ["truck_cab", "fleet_cab"])
	else:
		# The back seat, and the shelf from it to the back glass.
		var y := e.y - 0.66
		s.span(Vector3(-0.66, fl, e.z + 0.72), Vector3(0.66, y, e.z + 1.24), "seat", 0.05)
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, y + 0.28, e.z + 1.26)), Vector3(0.68, 0.34, 0.07), "seat", 0.05)
		for m: float in [-0.38, 0.38]:
			s.box(Vector3(m, y + 0.68, e.z + 1.35), Vector3(0.12, 0.075, 0.04), "seat", 0.035)
		s.span(Vector3(-wide, y + 0.40, e.z + 1.30), Vector3(wide, y + 0.43, float(p.l) - 0.12), "trim", 0.0)
		# The mirror in the middle of the windshield.
		s.rod(Vector3(0, ly - 0.03, z1 + 0.02), Vector3(0, ly - 0.09, z1 + 0.05), 0.010, "trim", 6)
		s.box(Vector3(0, ly - 0.115, z1 + 0.055), Vector3(0.125, 0.034, 0.014), "trim", 0.012)
		Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(0, ly - 0.115, z1 + 0.0705)), Vector2(0.115, 0.027), 0.10, 0.0, _tip(e, Vector3(0, ly - 0.115, z1 + 0.07)))
	_mirrors(s, q, p, zs, rings)
	var by := Vector3(0, 0, q.at)
	more.merge({"mesh": s.mesh(), "lit": g.mesh(glow()), "rim": Vector3(e.x, d + 0.03, e.z - 0.46) + by, "dial": Vector3(e.x, d + 0.052, zd - 0.018) + by, "light": Vector3(0, e.y + 0.12, e.z - 0.15) + by})
	return more


## The fire engine's: flat front, high seats, square posts. `f` is its nose.
static func _engine() -> Dictionary:
	var s := Solid.new()
	var g := Solid.new()
	var f := -Vehicles.LENGTH.engine / 2.0
	var back := f + 1.72
	var e: Vector3 = KINDS.engine.eye
	s.span(Vector3(-1.14, 1.30, f + 0.10), Vector3(1.14, 1.60, f + 0.52), "dash", 0.04)
	s.span(Vector3(-1.12, 1.596, f + 0.10), Vector3(1.12, 1.604, f + 0.46), "#141517:0.98", 0.0)
	# Gauges under their hood, and the column.
	s.span(Vector3(e.x - 0.205, 1.56, f + 0.30), Vector3(e.x + 0.205, 1.835, f + 0.455), "trim", 0.03)
	s.box(Vector3(e.x, 1.835, f + 0.45), Vector3(0.205, 0.010, 0.07), "trim", 0.009)
	for m: float in [-1.0, 1.0]:
		s.span(Vector3(e.x + m * 0.180, 1.58, f + 0.40), Vector3(e.x + m * 0.205, 1.835, f + 0.495), "trim", 0.008)
	s.tube([Vector3(e.x, 1.42, f + 0.45), Vector3(e.x, 1.75, f + 0.645)], 0.036, "trim", 10)
	# The middle, with the screen and the switches of the lights.
	s.span(Vector3(-0.22, 1.10, f + 0.50), Vector3(0.22, 1.64, f + 0.74), "trim", 0.03)
	s.span(Vector3(-0.17, 1.40, f + 0.735), Vector3(0.17, 1.58, f + 0.748), "screen", 0.004)
	for k in 6:
		s.span(Vector3(-0.17 + k * 0.058, 1.30, f + 0.735), Vector3(-0.125 + k * 0.058, 1.35, f + 0.752), "red" if k < 2 else "steel", 0.004)
	# On that screen what the pump says; beside it a radio and a microphone for either of the two.
	g.span(Vector3(-0.165, 1.545, f + 0.748), Vector3(0.165, 1.575, f + 0.7500), "#7a1d18", 0.0)
	for k in 3:
		g.span(Vector3(-0.155 + k * 0.108, 1.415, f + 0.748), Vector3(-0.060 + k * 0.108, 1.530, f + 0.7500), "#22313a", 0.0)
		g.span(Vector3(-0.145 + k * 0.108, 1.425, f + 0.7485), Vector3(-0.125 + k * 0.108, 1.450 + k * 0.026, f + 0.7515), "#8fd0c4", 0.0)
	s.span(Vector3(-0.17, 1.175, f + 0.735), Vector3(0.17, 1.265, f + 0.750), "#101113:0.6", 0.004)
	g.span(Vector3(-0.09, 1.205, f + 0.750), Vector3(0.06, 1.245, f + 0.7520), "#35504a", 0.0)
	for k: float in [-0.13, 0.125]:
		s.rod(Vector3(k, 1.222, f + 0.748), Vector3(k, 1.222, f + 0.770), 0.018, "steel", 10)
	for k: float in [-1.0, 1.0]:
		var m := Vector3(k * 0.232, 1.50, f + 0.66)
		s.box(m, Vector3(0.014, 0.040, 0.027), "black", 0.010)
		var cord := []
		for i in 41:
			var q := i / 40.0
			var a := TAU * 7.0 * q
			cord.append(m + Vector3(k * (0.004 + sin(PI * q) * 0.02) + cos(a) * 0.006, -0.04 - sin(PI * q) * 0.12 - q * 0.10, sin(a) * 0.006 + q * 0.03))
		s.tube(cord, 0.0028, "black", 4, false)
	# The officer's side: the tablet with the way there on its arm, a glove box, and the book of hydrants on the dash.
	var tab := Transform3D(Basis(Vector3.UP, -0.30) * Basis(Vector3.RIGHT, -0.22), Vector3(0.36, 1.745, f + 0.47))
	s.rod(Vector3(0.36, 1.59, f + 0.42), Vector3(0.36, 1.72, f + 0.455), 0.014, "trim", 8)
	s.box(tab, Vector3(0.128, 0.086, 0.009), "trim", 0.008)
	s.box(tab.translated_local(Vector3(0, 0, 0.0095)), Vector3(0.114, 0.072, 0.001), "screen", 0.0)
	_map(g, tab)
	s.span(Vector3(-e.x - 0.20, 1.345, f + 0.515), Vector3(-e.x + 0.20, 1.505, f + 0.5215), "#0d0e10:0.9", 0.0)
	s.box(Vector3(-e.x, 1.425, f + 0.520), Vector3(0.193, 0.073, 0.009), "dash", 0.006)
	s.span(Vector3(-e.x - 0.040, 1.465, f + 0.529), Vector3(-e.x + 0.040, 1.480, f + 0.534), "trim", 0.0)
	var book := Transform3D(Basis(Vector3.UP, 0.35), Vector3(-e.x + 0.20, 1.622, f + 0.27))
	s.box(book, Vector3(0.115, 0.018, 0.145), "#8c1f1a:0.7", 0.004)
	s.box(book.translated_local(Vector3(0.004, 0, 0.004)), Vector3(0.114, 0.013, 0.144), "decal", 0.0)
	s.box(book.translated_local(Vector3(0, 0.0185, -0.03)), Vector3(0.070, 0.0006, 0.030), "#e6e4da:0.6", 0.0)
	# Air along the dash, and a bright line under it.
	for k: float in [-1.0, -0.33, 0.33, 1.0]:
		s.span(Vector3(k - 0.060, 1.520, f + 0.50), Vector3(k + 0.060, 1.580, f + 0.523), "trim", 0.0)
		s.span(Vector3(k - 0.052, 1.526, f + 0.523), Vector3(k + 0.052, 1.574, f + 0.524), "#08090a:0.9", 0.0)
		for i in 3:
			s.span(Vector3(k - 0.052, 1.534 + i * 0.014, f + 0.524), Vector3(k + 0.052, 1.538 + i * 0.014, f + 0.528), "grey", 0.0)
	s.span(Vector3(-1.12, 1.330, f + 0.514), Vector3(1.12, 1.336, f + 0.522), "steel", 0.0)
	for k: float in [-0.06, 0.12]:
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(e.x + k, 1.10, f + 0.36)), Vector3(0.050, 0.060, 0.010), "rubber", 0.006)
	s.span(Vector3(-1.14, 0.94, f + 0.08), Vector3(1.14, 0.98, back), "trim", 0.0)
	s.span(Vector3(-1.14, 0.98, f + 0.08), Vector3(1.14, 1.34, f + 0.12), "trim", 0.0)
	for k: float in [-1.0, 1.0]:
		TrashModels._seat(s, e.x * k, 1.42, f + 1.24)
		# The doors under their windows, and the posts that hold the roof.
		s.span(Vector3(k * 1.13, 0.60, f + 0.10), Vector3(k * 1.19, 1.60, back), "dash", 0.02)
		s.span(Vector3(k * 1.12, 1.585, f + 0.12), Vector3(k * 1.20, 1.615, back), "trim", 0.01)
		s.span(Vector3(k * 1.07, 1.24, f + 0.62), Vector3(k * 1.14, 1.29, f + 1.10), "seat", 0.02)
		s.box(Vector3(k * 1.115, 1.44, f + 0.70), Vector3(0.012, 0.015, 0.06), "chrome", 0.008)
		s.turned(Vector3(k * 1.13, 1.12, f + 0.50), Vector3.LEFT * k, [Vector2(0.082, -0.01), Vector2(0.080, 0.012), Vector2(0.070, 0.014), Vector2(0.0, 0.008)], "trim", 16)
		s.box(Vector3(k * 1.105, 1.10, f + 0.92), Vector3(0.024, 0.075, 0.20), "trim", 0.012)
		s.tube([Vector3(k * 1.13, 1.58, f + 0.16), Vector3(k * 1.10, 2.68, f + 0.32)], 0.055, "liner", 8)
		s.span(Vector3(k * 1.09, 1.56, f + 1.30), Vector3(k * 1.17, 2.72, f + 1.50), "liner", 0.02)
		s.span(Vector3(k * 1.06, 2.58, f + 0.26), Vector3(k * 1.17, 2.72, back), "liner", 0.02)
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(e.x * k, 2.655, f + 0.47)), Vector3(0.27, 0.010, 0.08), "seat", 0.008)
		# Bright faces on the mirrors outside.
		Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(k * (Rigs.W + 0.27), 2.08, f + 0.064)), Vector2(0.085, 0.24), 0.12, Rigs.W)
	s.span(Vector3(-1.12, 2.59, f + 0.235), Vector3(1.12, 2.73, f + 0.34), "liner", 0.02)
	s.span(Vector3(-1.14, 1.30, f + 0.055), Vector3(1.14, 1.655, f + 0.11), "trim", 0.0)
	s.span(Vector3(-1.12, 2.68, f + 0.26), Vector3(1.12, 2.73, back), "liner", 0.0)
	s.span(Vector3(-1.14, 0.98, back - 0.03), Vector3(1.14, 2.70, back), "liner", 0.0)
	s.box(Vector3(0, 2.67, e.z), Vector3(0.12, 0.014, 0.06), "lens", 0.01)
	return {"mesh": s.mesh(), "lit": g.mesh(glow()), "rim": Vector3(e.x, 1.765, f + 0.66), "dial": Vector3(e.x, 1.768, f + 0.482), "light": Vector3(0, 2.45, f + 0.95)}


## Where a point of the outline comes to on the inside.
static func _in(ring: Array, k: int) -> Vector3:
	var v: Vector3 = ring[k]
	var t := 0.04 * clampf(((ring[8] as Vector3).y - (ring[4] as Vector3).y - 0.05) / 0.12, 0.0, 1.0)
	match k:
		4: return v + Vector3(-0.05, 0, 0)
		5: return v + Vector3(-t - 0.004, -t * 0.6, 0)
		6: return v + Vector3(-t * 0.4, -t, 0)
	return v + Vector3(0, -t, 0)


## Pillars and headliner: everything over the belt line that is not glass, a hand's breadth thinner than outside, with
## the thickness of it shown wherever it meets a window. It stops short of the outer skin, which nobody inside can see:
## right at the skin the sun leaks past its own shadow.
static func _liner(s: Solid, p: Dictionary, zs: Array[float], rings: Array, from: int, to: int) -> void:
	var clear := func(i: int, k: int) -> bool:
		return i >= from and i < to and k >= 4 and k < 8 and Vehicles.pane(p, k, (zs[i] + zs[i + 1]) / 2.0) == "glass"
	for i in range(from, to):
		for k in range(4, 8):
			if clear.call(i, k):
				continue
			var a: Vector3 = _in(rings[i], k)
			var b: Vector3 = _in(rings[i + 1], k)
			var c: Vector3 = _in(rings[i + 1], k + 1)
			var d: Vector3 = _in(rings[i], k + 1)
			var o := (c - a).cross(b - d).normalized()
			var mid := (a + b + c + d) / 4.0
			if o.dot(Vector3(0, 1.0, mid.z) - mid) < 0.0:
				o = -o
			for m: float in [-1.0, 1.0]:
				var f := Vector3(m, 1, 1)
				s.use("liner")
				s.quad(a * f, b * f, c * f, d * f, o * f)
				for w: Array in [[i - 1, k, rings[i][k], rings[i][k + 1], a, d, Vector3.FORWARD], [i + 1, k, rings[i + 1][k], rings[i + 1][k + 1], b, c, Vector3.BACK], [i, k - 1, rings[i][k], rings[i + 1][k], a, b, Vector3.DOWN], [i, k + 1, rings[i][k + 1], rings[i + 1][k + 1], d, c, Vector3(-0.8, 0.6, 0)]]:
					if clear.call(w[0], w[1]):
						s.quad((w[2] as Vector3).lerp(w[4], 0.45) * f, (w[3] as Vector3).lerp(w[5], 0.45) * f, (w[5] as Vector3) * f, (w[4] as Vector3) * f, (w[6] as Vector3) * f)
	# The pillars beside the windshield are rounded.
	var line := []
	for i in range(from, to):
		if zs[i] > float(p.screen[1]) + 0.01:
			break
		line.append((_in(rings[i], 5) + _in(rings[i], 6)) / 2.0)
	for m: float in [-1.0, 1.0]:
		s.tube(line.map(func(v: Vector3) -> Vector3: return v * Vector3(m, 1, 1)), 0.034, "liner", 8)


## The tops of the doors, their insides down to the floor, an armrest and a pull on each.
static func _doors(s: Solid, zs: Array[float], rings: Array, from: int, to: int, fl: float) -> void:
	for m: float in [-1.0, 1.0]:
		var f := Vector3(m, 1, 1)
		for i in range(from, to):
			var a: Vector3 = rings[i][4]
			var b: Vector3 = rings[i + 1][4]
			var c := b + Vector3(-0.05, 0.0, 0)
			var d := a + Vector3(-0.05, 0.0, 0)
			s.use("trim")
			s.quad(a * f, b * f, c * f, d * f, Vector3.UP)
			s.quad(d * f, c * f, (c + Vector3(-0.01, -0.09, 0)) * f, (d + Vector3(-0.01, -0.09, 0)) * f, Vector3.LEFT * m)
			s.use("dash")
			s.quad((d + Vector3(-0.01, -0.09, 0)) * f, (c + Vector3(-0.01, -0.09, 0)) * f, Vector3((c.x - 0.02) * m, fl, c.z), Vector3((d.x - 0.02) * m, fl, d.z), Vector3.LEFT * m)
		var z := zs[from] + 0.95
		var q := Vehicles._ring_at(rings, zs, z)
		var at: Vector3 = q[4]
		s.box(Vector3((at.x - 0.085) * m, at.y - 0.20, z), Vector3(0.035, 0.024, 0.22), "seat", 0.02)
		s.box(Vector3((at.x - 0.072) * m, at.y - 0.12, z - 0.24), Vector3(0.010, 0.014, 0.055), "chrome", 0.008)
		# Window switches at the front of the armrest; low down a loudspeaker and a pocket.
		for i in 2:
			s.box(Vector3((at.x - 0.088) * m, at.y - 0.174, z - 0.165 + i * 0.045), Vector3(0.014, 0.005, 0.015), "#0c0d0f:0.5", 0.004)
		var low := lerpf(at.y, fl, 0.68)
		s.turned(Vector3((at.x - 0.075) * m, low, z - 0.40), Vector3.LEFT * m, [Vector2(0.082, -0.02), Vector2(0.080, 0.010), Vector2(0.070, 0.012), Vector2(0.0, 0.006)], "trim", 16)
		s.box(Vector3((at.x - 0.085) * m, low - 0.03, z), Vector3(0.022, 0.075, 0.20), "trim", 0.012)


## `kind` is the shape it is in. Comes back with where the things of its own trade are that move: see _own.
static func _dash(s: Solid, g: Solid, x: float, d: float, z0: float, zd: float, e: Vector3, fl: float, kind: String) -> Dictionary:
	s.plate(PackedVector2Array([Vector2(z0, d - 0.34), Vector2(z0, d), Vector2(zd - 0.07, d), Vector2(zd - 0.025, d - 0.012), Vector2(zd, d - 0.045), Vector2(zd - 0.01, d - 0.17), Vector2(zd - 0.09, d - 0.32), Vector2(zd - 0.14, d - 0.34)]), -x, x, "dash")
	# A soft dark top, so that it does not show in the glass.
	s.span(Vector3(-x + 0.03, d - 0.004, z0 + 0.03), Vector3(x - 0.03, d + 0.004, zd - 0.08), "#141517:0.98", 0.0)
	# Gauges under their hood.
	s.span(Vector3(e.x - 0.205, d - 0.02, zd - 0.20), Vector3(e.x + 0.205, d + 0.112, zd - 0.045), "trim", 0.03)
	s.box(Vector3(e.x, d + 0.112, zd - 0.06), Vector3(0.205, 0.010, 0.07), "trim", 0.009)
	for m: float in [-1.0, 1.0]:
		s.span(Vector3(e.x + m * 0.180, d - 0.01, zd - 0.10), Vector3(e.x + m * 0.205, d + 0.115, zd - 0.005), "trim", 0.008)
	s.tube([Vector3(e.x, d - 0.12, zd - 0.06), Vector3(e.x, d + 0.02, e.z - 0.48)], 0.036, "trim", 10)
	for m: float in [-1.0, 1.0]:
		s.rod(Vector3(e.x, d - 0.01, e.z - 0.53), Vector3(e.x + m * 0.17, d + 0.03, e.z - 0.55), 0.008, "trim", 6)
	# The middle: radio, knobs, and the tablet on its arm.
	s.span(Vector3(-0.17, d - 0.33, zd - 0.12), Vector3(0.17, d - 0.03, zd + 0.018), "trim", 0.02)
	s.span(Vector3(-0.13, d - 0.13, zd + 0.016), Vector3(0.13, d - 0.055, zd + 0.021), "screen", 0.0)
	for k: float in [-0.10, 0.0, 0.10]:
		s.rod(Vector3(k, d - 0.20, zd + 0.010), Vector3(k, d - 0.20, zd + 0.038), 0.021, "steel", 10)
	var own := {}
	if kind in ["police", "parking"]:
		own = _patrol(s, g, d, zd) if kind == "police" else _reader(s, g, d, zd)
	else:
		s.rod(Vector3(0.0, d - 0.01, zd - 0.06), Vector3(0.0, d + 0.07, zd - 0.045), 0.012, "trim", 8)
		var tab := Transform3D(Basis(Vector3.UP, -0.32) * Basis(Vector3.RIGHT, -0.22), Vector3(0.0, d + 0.095, zd - 0.02))
		s.box(tab, Vector3(0.128, 0.086, 0.009), "trim", 0.008)
		s.box(tab.translated_local(Vector3(0, 0, 0.0095)), Vector3(0.114, 0.072, 0.001), "screen", 0.0)
		_map(g, tab)
	# Air at both ends and beside the middle, with slats.
	for k: float in [-x + 0.10, -0.245, 0.245, x - 0.10]:
		s.span(Vector3(k - 0.055, d - 0.115, zd - 0.02), Vector3(k + 0.055, d - 0.055, zd + 0.004), "trim", 0.006)
		s.span(Vector3(k - 0.047, d - 0.109, zd + 0.004), Vector3(k + 0.047, d - 0.061, zd + 0.005), "#08090a:0.9", 0.0)
		for i in 3:
			s.span(Vector3(k - 0.047, d - 0.101 + i * 0.015, zd + 0.004), Vector3(k + 0.047, d - 0.097 + i * 0.015, zd + 0.009), "grey", 0.0)
	# A thin bright line along the whole dash, and the glove box with its catch.
	s.span(Vector3(-x + 0.02, d - 0.137, zd - 0.012), Vector3(x - 0.02, d - 0.131, zd - 0.001), "steel", 0.0)
	var lid := Transform3D(Basis(Vector3.RIGHT, 0.49), Vector3(-e.x, d - 0.245, zd - 0.050))
	s.box(lid, Vector3(0.196, 0.070, 0.006), "#0d0e10:0.9", 0.0)
	s.box(lid, Vector3(0.189, 0.063, 0.012), "dash", 0.008)
	s.box(lid.translated_local(Vector3(0, 0.040, 0.013)), Vector3(0.040, 0.010, 0.004), "trim", 0.003)
	_gear(s, g, d, zd, e, kind != "police")
	# Pedals.
	for k: float in [-0.06, 0.12]:
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(e.x + k, fl + 0.12, z0 + 0.22)), Vector3(0.045, 0.055, 0.010), "rubber", 0.006)
	return own


## The patrol car: the box that works the light bar and the siren, on the dash where the hand finds it, a radar that says
## how fast the car itself goes, and the way there on a laptop.
static func _patrol(s: Solid, g: Solid, d: float, zd: float) -> Dictionary:
	var box := Transform3D(Basis(Vector3.UP, -0.30) * Basis(Vector3.RIGHT, -0.30), Vector3(0.035, d + 0.062, zd - 0.035))
	s.box(box, Vector3(0.128, 0.052, 0.024), "#101113:0.6", 0.008)
	s.box(box.translated_local(Vector3(0, 0, 0.0245)), Vector3(0.120, 0.045, 0.0008), "#1b1d21:0.5", 0.0)
	s.span(Vector3(0.0, d - 0.01, zd - 0.07), Vector3(0.07, d + 0.03, zd - 0.03), "trim", 0.004)
	# The slot of the slide, with a mark for each of its three places, and eight keys.
	s.box(box.translated_local(Vector3(-0.066, -0.016, 0.0255)), Vector3(0.044, 0.0045, 0.0006), "#050506:0.9", 0.0)
	for i in 8:
		var at := Vector3(0.010 + (i % 4) * 0.030, 0.016 - (i / 4) * 0.030, 0.027)
		s.box(box.translated_local(at), Vector3(0.0115, 0.0105, 0.004), "#2b2e33:0.5", 0.003)
		g.box(box.translated_local(at + Vector3(0, 0, 0.0042)), Vector3(0.0065, 0.0016, 0.0002), ["#e2452c", "#5a8cf0", "#e8eaea", "#e8eaea", "#e8a23a", "#e8a23a", "#62c47a", "#e8eaea"][i], 0.0)
	var radar := Transform3D(Basis(Vector3.UP, -0.55) * Basis(Vector3.RIGHT, -0.20), Vector3(0.265, d + 0.052, zd - 0.06))
	s.box(radar, Vector3(0.070, 0.038, 0.030), "#141517:0.6", 0.008)
	s.box(radar.translated_local(Vector3(0, 0, 0.0305)), Vector3(0.060, 0.028, 0.0008), "screen", 0.0)
	s.turned(Vector3(0.265, d + 0.115, zd - 0.13), Vector3.FORWARD, [Vector2(0.026, -0.04), Vector2(0.034, 0.03), Vector2(0.030, 0.036), Vector2(0.0, 0.036)], "#141517:0.5", 16)
	s.rod(Vector3(0.265, d + 0.0, zd - 0.13), Vector3(0.265, d + 0.10, zd - 0.13), 0.008, "trim", 6)
	# The laptop stands on its arm before the radio, turned to the driver.
	var lid := Transform3D(Basis(Vector3.UP, -0.38) * Basis(Vector3.RIGHT, -0.30), Vector3(0.055, d - 0.155, zd + 0.095))
	s.box(lid, Vector3(0.132, 0.088, 0.006), "#2a2c30:0.5", 0.005)
	s.box(lid.translated_local(Vector3(0, 0, 0.0065)), Vector3(0.121, 0.077, 0.0006), "screen", 0.0)
	_map(g, lid.translated_local(Vector3(0, 0, -0.0035)))
	var keys := Transform3D(Basis(Vector3.UP, -0.38), Vector3(0.055, d - 0.255, zd + 0.095)).translated_local(Vector3(0, 0, 0.098))
	s.box(keys, Vector3(0.132, 0.008, 0.088), "#2a2c30:0.5", 0.005)
	for i in 4:
		s.box(keys.translated_local(Vector3(0, 0.0085, -0.055 + i * 0.021)), Vector3(0.114, 0.0015, 0.0080), "#0c0d0f:0.6", 0.0)
	s.box(keys.translated_local(Vector3(0, 0.0085, 0.052)), Vector3(0.034, 0.0008, 0.021), "#1b1d21:0.4", 0.0)
	s.rod(keys * Vector3(0, 0, -0.02), keys * Vector3(0, -0.20, -0.09), 0.016, "trim", 8)
	var lamps := []
	for q: Array in [[-0.105, "#f2c14a"], [-0.066, "#e8eaea"], [-0.027, "#ff2a18"]]:
		lamps.append([box.translated_local(Vector3(q[0], 0.016, 0.026)), q[1]])
	return {"say": radar.translated_local(Vector3(0, 0, 0.032)), "high": 0.036, "color": "#ff5a2a", "knob": box.translated_local(Vector3(-0.105, -0.016, 0.029)), "step": 0.039, "lamps": lamps}


## The parking car: the screen of the plate reader, with what the eye on either side of the roof sees and a line of words
## under it, and the switch of the amber lamps.
static func _reader(s: Solid, g: Solid, d: float, zd: float) -> Dictionary:
	var on := Transform3D(Basis(Vector3.UP, -0.30) * Basis(Vector3.RIGHT, -0.24), Vector3(0.035, d + 0.098, zd - 0.030))
	s.rod(Vector3(0.035, d - 0.01, zd - 0.08), Vector3(0.035, d + 0.07, zd - 0.050), 0.012, "trim", 8)
	s.box(on, Vector3(0.150, 0.090, 0.010), "#17181b:0.5", 0.008)
	s.box(on.translated_local(Vector3(0, 0, 0.0104)), Vector3(0.139, 0.079, 0.0008), "screen", 0.0)
	var put := func(x: float, y: float, w: float, h: float, z: float, what: String) -> void:
		g.box(on.translated_local(Vector3(x, y, 0.0115 + z)), Vector3(w, h, 0.0002), what, 0.0)
	put.call(0.0, 0.070, 0.139, 0.009, 0.0, "#c2500e")
	put.call(-0.100, 0.070, 0.030, 0.0022, 0.0004, "#f2efe6")
	for m: float in [-1.0, 1.0]:
		var x := m * 0.069
		# A street, and the tail of a car by its curb with a white plate.
		put.call(x, 0.018, 0.065, 0.039, 0.0, "#56646c")
		put.call(x, -0.010, 0.065, 0.011, 0.0004, "#3a4146")
		put.call(x, 0.016, 0.042, 0.020, 0.0008, "#8c3a34" if m < 0.0 else "#3f6a94")
		put.call(x, 0.036, 0.031, 0.011, 0.0008, "#8c3a34" if m < 0.0 else "#3f6a94")
		put.call(x, 0.036, 0.027, 0.008, 0.0012, "#1b2429")
		for k: float in [-0.035, 0.035]:
			put.call(x + k, 0.018, 0.005, 0.006, 0.0012, "#e2452c")
			put.call(x + k * 0.9, -0.007, 0.005, 0.006, 0.0010, "#101214")
		put.call(x, 0.008, 0.013, 0.0055, 0.0012, "#eef0ea")
		put.call(x, 0.008, 0.010, 0.0022, 0.0016, "#27406b")
		# The frame it has drawn round that plate.
		for q: Array in [[0.0, 0.0085, 0.017, 0.0008], [0.0, -0.0085, 0.017, 0.0008], [0.017, 0.0, 0.0008, 0.0093], [-0.017, 0.0, 0.0008, 0.0093]]:
			put.call(x + float(q[0]), 0.008 + float(q[1]), q[2], q[3], 0.0020, "#4fe07a")
	var sw := Vector3(-0.112, d - 0.272, zd + 0.034)
	return {"say": on.translated_local(Vector3(0, -0.050, 0.013)), "high": 0.020, "color": "#7ff09a", "lamps": [[Transform3D(Basis.IDENTITY, sw), "#ffa01e"]]}


## What the tablet shows: the streets around, the way there, and where one is.
static func _map(s: Solid, tab: Transform3D) -> void:
	var on := func(x: float, y: float, w: float, h: float, z: float, what: String) -> void:
		s.box(tab.translated_local(Vector3(x, y, 0.0108 + z)), Vector3(w, h, 0.0002), what, 0.0)
	on.call(0.0, -0.008, 0.110, 0.060, 0.0, "#9fb0a2")
	on.call(0.0, 0.061, 0.110, 0.008, 0.0, "#1f4f73")
	on.call(-0.070, 0.061, 0.030, 0.0025, 0.0004, "#dfe8ec")
	for q: Array in [[0.0, 0.022, 0.110, 0.003], [0.0, -0.034, 0.110, 0.004], [-0.052, -0.008, 0.003, 0.060], [0.034, -0.008, 0.004, 0.060], [0.080, -0.008, 0.002, 0.060]]:
		on.call(q[0], q[1], q[2], q[3], 0.0004, "#e9ebe6")
	on.call(-0.009, -0.034, 0.045, 0.0022, 0.0008, "#2a6fd0")
	on.call(0.034, -0.006, 0.0022, 0.030, 0.0008, "#2a6fd0")
	on.call(0.034, 0.024, 0.006, 0.006, 0.0012, "#d2391f")
	on.call(-0.052, -0.034, 0.006, 0.006, 0.0012, "#f4f6f8")


## What a crew has about it: the radio's keys, switches for the lamps outside, a microphone on its cord, and on the
## console a cup and the papers for the day.
static func _gear(s: Solid, g: Solid, d: float, zd: float, e: Vector3, cup: bool) -> void:
	g.span(Vector3(-0.120, d - 0.085, zd + 0.021), Vector3(-0.030, d - 0.078, zd + 0.0215), "#8fd0c4", 0.0)
	g.span(Vector3(-0.120, d - 0.107, zd + 0.021), Vector3(-0.065, d - 0.102, zd + 0.0215), "#5f8f88", 0.0)
	for i in 3:
		g.span(Vector3(0.045 + i * 0.027, d - 0.108, zd + 0.021), Vector3(0.065 + i * 0.027, d - 0.078, zd + 0.0215), "#2d3b42", 0.0)
	for i in 5:
		var x := -0.112 + i * 0.056
		s.box(Vector3(x, d - 0.272, zd + 0.018), Vector3(0.022, 0.028, 0.005), "#0c0d0f:0.5", 0.003)
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.18 if i % 2 else -0.18), Vector3(x, d - 0.272, zd + 0.024)), Vector3(0.016, 0.021, 0.004), "trim", 0.003)
		s.span(Vector3(x - 0.007, d - 0.262, zd + 0.0275), Vector3(x + 0.007, d - 0.258, zd + 0.030), ["#e08a1e:0.4", "#e08a1e:0.4", "#d8dadb:0.4", "#58b36a:0.4", "#c8331f:0.4"][i], 0.0)
	# The microphone hangs beside the radio, on the passenger's side.
	var m := Vector3(0.212, d - 0.205, zd + 0.022)
	s.box(m, Vector3(0.027, 0.040, 0.013), "black", 0.010)
	for i in 4:
		s.span(m + Vector3(-0.015, 0.004 + i * 0.008, 0.013), m + Vector3(0.015, 0.007 + i * 0.008, 0.0145), "grey", 0.0)
	var cord := []
	for i in 49:
		var k := i / 48.0
		var a := TAU * 8.0 * k
		cord.append(Vector3(lerpf(m.x, 0.14, k) + cos(a) * 0.007, m.y - 0.04 - sin(PI * k) * 0.13 - k * 0.03, m.z + sin(a) * 0.007))
	s.tube(cord, 0.0028, "black", 4, false)
	# The console.
	var top := e.y - 0.66
	for k: float in [-0.052, 0.052]:
		s.turned(Vector3(k, top - 0.001, e.z - 0.375), Vector3.UP, [Vector2(0.046, 0.0), Vector2(0.046, 0.006), Vector2(0.038, 0.006), Vector2(0.038, 0.003), Vector2(0.0, 0.003)], "black", 14, true)
	if cup:                      # where no laptop stands
		s.turned(Vector3(0.052, top, e.z - 0.375), Vector3.UP, [Vector2(0.028, 0.0), Vector2(0.038, 0.105)], "decal", 14, true)
		s.turned(Vector3(0.052, top, e.z - 0.375), Vector3.UP, [Vector2(0.0325, 0.032), Vector2(0.0375, 0.078)], "#8a5f3a:0.9", 14, true)
		s.turned(Vector3(0.052, top, e.z - 0.375), Vector3.UP, [Vector2(0.040, 0.103), Vector2(0.040, 0.112), Vector2(0.034, 0.118), Vector2(0.0, 0.118)], "trim", 14, true)
	var pad := Transform3D(Basis(Vector3.UP, 0.10), Vector3(0.0, top + 0.005, e.z - 0.12))
	s.box(pad, Vector3(0.112, 0.004, 0.155), "#6d4a2c:0.8", 0.003)
	s.box(pad.translated_local(Vector3(0, 0.005, 0.008)), Vector3(0.102, 0.001, 0.140), "decal", 0.0)
	s.box(pad.translated_local(Vector3(0, 0.008, -0.140)), Vector3(0.045, 0.004, 0.010), "steel", 0.003)
	for i in 7:
		s.box(pad.translated_local(Vector3(-0.012 if i % 3 else 0.0, 0.0062, -0.100 + i * 0.030)), Vector3(0.072 if i % 3 else 0.085, 0.0003, 0.002), "#7d8288:0.9", 0.0)


## What is behind the seats of a truck or a van.
static func _wall(s: Solid, ring: Array, z: float, fl: float, window: bool) -> void:
	var line := PackedVector2Array([Vector2((ring[4] as Vector3).x - 0.03, fl)])
	for k in range(4, 9):
		line.append(Vector2((ring[k] as Vector3).x - (0.02 if k < 7 else 0.0), (ring[k] as Vector3).y - 0.015))
	for i in range(line.size() - 2, -1, -1):
		line.append(line[i] * Vector2(-1, 1))
	s.wall(line, z + 0.02, z, "liner")
	if window:
		s.span(Vector3(-0.60, 1.46, z - 0.012), Vector3(0.60, 1.88, z - 0.002), "trim", 0.0)
		s.span(Vector3(-0.57, 1.49, z - 0.016), Vector3(0.57, 1.85, z - 0.012), "screen", 0.0)


## How far a mirror at `m` is tipped for eyes at `e`, so that they see the horizon in it.
static func _tip(e: Vector3, m: Vector3) -> float:
	return 0.5 * (e.y - m.y) / maxf(Vector2(e.x - m.x, e.z - m.z).length(), 0.3)


## Bright faces for the door mirrors, and what the tall ones hang from.
static func _mirrors(s: Solid, q: Dictionary, p: Dictionary, zs: Array[float], rings: Array) -> void:
	var e: Vector3 = q.eye - Vector3(0, 0, q.at)
	for m: float in [-1.0, 1.0]:
		if q.has("mirror"):
			var at := Vector3(float(q.mirror[0]) * m, q.mirror[1], float(q.mirror[2]) - float(q.at))
			var x := at.x + 0.17 * m
			Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(x, at.y, at.z + 0.0385)), Vector2(0.066, 0.168), 0.12, float(p.w), _tip(e, Vector3(x, at.y, at.z)))
			Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(x, at.y - 0.29, at.z + 0.0195)), Vector2(0.036, 0.036), 0.40, float(p.w), _tip(e, Vector3(x, at.y - 0.29, at.z)))
			# A bar in the front corner of the window, from the door to the roof, takes both arms.
			var o := Vehicles._ring_at(rings, zs, at.z + 0.10)
			s.tube([Vector3((o[4] as Vector3).x * m, (o[4] as Vector3).y - 0.02, at.z + 0.10), Vector3((o[5] as Vector3).x * m, (o[5] as Vector3).y + 0.01, at.z + 0.10)], 0.020, "trim", 8)
		else:
			var at := Vector3((float(p.w) + 0.065) * m, Vehicles._curve(p.belt, float(p.screen[0]) + 0.40) + 0.07, float(p.screen[0]) + 0.42)
			Fittings.mirror(s, Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.0485)), Vector2(0.068, 0.049), 0.14, float(p.w), _tip(e, at))
