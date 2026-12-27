class_name BusDash
extends Node3D
## What a bus driver has round the speedometer: how much air there is and how hot the engine runs, a row of lamps that
## say what is open or set, switches with their names lit, and the box of the radio. The needles and the lamps only
## move while somebody drives, and only when what they show has changed.

const FACE := 0.0515                 # the front of the board the dials are on, from its middle
const ROUND := 0.052                 # a gauge
const FROM := 2.2                    # where a needle lies at nothing, and how far it goes
const OVER := -4.4
## The lamps in their row: [what, color].
const LAMPS := [["left", "#3ad05a"], ["front", "#f0a21c"], ["rear", "#f0a21c"], ["bell", "#f4f1e6"], ["kneel", "#3f8df0"], ["park", "#f0341c"], ["air", "#f0341c"], ["right", "#3ad05a"]]

static var _solid: ArrayMesh
static var _lit: ArrayMesh
static var _hand: ArrayMesh

var bus: CityBus
var _hands: Array[MeshInstance3D] = []
var _row := MultiMeshInstance3D.new()
var _was := {}
var _t := 0.0


static func put(b: CityBus, n: float) -> BusDash:
	var d := BusDash.new()
	d.bus = b
	d.name = "Dash"
	d.position.z = n
	d.set_meta("unseen", true)       # by other players: it is for whoever drives
	b.rig.add_child(d)
	return d


static func board() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(-0.74, 1.17, 0.47))


func _ready() -> void:
	if _solid == null:
		_make()
	for m: Mesh in [_solid, _lit]:
		_part(self, m)
	for x: float in [-0.262, 0.262]:
		var h := _part(self, _hand)
		h.transform = board() * Transform3D(Basis(Vector3.BACK, FROM), Vector3(x, 0, FACE + 0.004))
		_hands.append(h)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(0.026, 0.012)
	m.mesh = q
	m.instance_count = LAMPS.size()
	for i in LAMPS.size():
		m.set_instance_transform(i, board() * Transform3D(Basis.IDENTITY, Vector3(-0.140 + i * 0.040, 0.0675, FACE + 0.001)))
		m.set_instance_color(i, Color(0.03, 0.03, 0.03))
	_row.multimesh = m
	_row.material_override = CabKit.glow()
	_row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_row.visibility_range_end = 8.0
	add_child(_row)


func _part(on: Node3D, m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 8.0
	if m != _lit:
		mi.set_instance_shader_parameter("dirt", 0.05)
	on.add_child(mi)
	return mi


## Whether a lamp of the row burns.
func burns(what: String) -> bool:
	var s := bus.sys
	match what:
		"left": return (s.turn < 0 or s.hazards) and _t < 0.36
		"right": return (s.turn > 0 or s.hazards) and _t < 0.36
		"front": return s.front > 0.02
		"rear": return s.rear > 0.02
		"bell": return s.bell
		"kneel": return s.kneel > 0.02
		"park": return s.parked
		"air": return s.air < BusSystems.LOW_AIR
	return false


func _process(delta: float) -> void:
	if bus.driver == null:
		return
	CabKit.dim()
	_t = fmod(_t + delta, 0.72)
	for i in LAMPS.size():
		var on := burns(LAMPS[i][0])
		if _was.get(i) != on:
			_was[i] = on
			_row.multimesh.set_instance_color(i, Color.html(LAMPS[i][1]).srgb_to_linear() if on else Color(0.03, 0.03, 0.03))
	for i in 2:
		var k := clampf((bus.sys.heat - 40.0) / 80.0 if i == 0 else bus.sys.air / 150.0, 0.0, 1.0)
		if absf(float(_was.get("hand%d" % i, -1.0)) - k) > 0.004:
			_was["hand%d" % i] = k
			_hands[i].basis = board().basis * Basis(Vector3.BACK, FROM + OVER * k)


static func _make() -> void:
	var s := Solid.new()
	var g := Solid.new()
	var b := board()
	for x: float in [-0.262, 0.262]:
		s.turned(b * Vector3(x, 0, FACE - 0.002), b.basis.z, [Vector2(ROUND + 0.006, 0.0), Vector2(ROUND + 0.005, 0.006), Vector2(ROUND, 0.006), Vector2(ROUND, 0.002), Vector2(0.0, 0.002)], "#0b0c0e:0.6", 28)
		for i in 11:
			var a := FROM + OVER * i / 10.0 + PI / 2.0
			var long := 0.006 if i % 5 == 0 else 0.0035
			var red := i < 5 if x > 0.0 else i > 8
			g.box(b * Transform3D(Basis(Vector3.BACK, a), Vector3(x + cos(a) * (ROUND - 0.009), sin(a) * (ROUND - 0.009), FACE + 0.001)), Vector3(long, 0.0011, 0.0003), "#e2452c" if red else "#dfe6ea", 0.0)
	# A brow over all of it.
	s.box(b * Transform3D(Basis.IDENTITY, Vector3(0, 0.094, 0.052)), Vector3(0.345, 0.007, 0.045), "trim", 0.006)
	# The face under the board: switches on the right, air and the buttons of the gears on the left, the radio below.
	var z := 0.602
	for i in 7:
		var x := -0.455 + i * 0.058
		s.box(Vector3(x, 1.035, z), Vector3(0.023, 0.030, 0.005), "#0c0d0f:0.5", 0.003)
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.18 if i % 2 else -0.18), Vector3(x, 1.031, z + 0.006)), Vector3(0.017, 0.020, 0.005), "trim", 0.003)
		g.box(Vector3(x, 1.058, z + 0.0056), Vector3(0.011, 0.0022, 0.0003), ["#e8a23a", "#d8e0e4", "#d8e0e4", "#62c47a", "#d8e0e4", "#d8e0e4", "#e2452c"][i], 0.0)
	s.box(Vector3(-0.275, 0.945, z), Vector3(0.200, 0.042, 0.006), "#101113:0.6", 0.004)
	g.box(Vector3(-0.330, 0.945, z + 0.0065), Vector3(0.095, 0.024, 0.0003), "#123038", 0.0)
	for q: Array in [[-0.360, 0.957, 0.055], [-0.375, 0.945, 0.040], [-0.350, 0.933, 0.065]]:
		g.box(Vector3(q[0], q[1], z + 0.0070), Vector3(q[2], 0.0026, 0.0003), "#7fd0d8", 0.0)
	for x: float in [-0.200, -0.140]:
		s.rod(Vector3(x, 0.945, z + 0.004), Vector3(x, 0.945, z + 0.026), 0.017, "steel", 14)
		g.box(Vector3(x, 0.970, z + 0.0065), Vector3(0.003, 0.003, 0.0003), "#d8e0e4", 0.0)
	for x: float in [-1.115, -0.060]:
		s.box(Vector3(x, 1.035, z), Vector3(0.055, 0.032, 0.005), "trim", 0.004)
		s.box(Vector3(x, 1.035, z + 0.0052), Vector3(0.047, 0.025, 0.0004), "#08090a:0.9", 0.0)
		for i in 3:
			s.box(Vector3(x, 1.021 + i * 0.014, z + 0.007), Vector3(0.047, 0.002, 0.003), "grey", 0.0)
	for i in 3:
		var at := Vector3(-1.160 + i * 0.046, 0.945, z)
		s.box(at, Vector3(0.019, 0.019, 0.007), "#0c0d0f:0.5", 0.004)
		g.box(at + Vector3(0, 0, 0.0072), Vector3(0.011, 0.0025, 0.0003), ["#62c47a", "#d8e0e4", "#e8a23a"][i], 0.0)
	s.box(Vector3(-0.62, 0.990, z - 0.001), Vector3(0.560, 0.0025, 0.003), "steel", 0.0)
	# A line of light by each button of the side console: see CityBus._controls.
	for q: Array in [[0.80, "#62c47a"], [0.92, "#5aa0e8"], [1.04, "#d8e0e4"], [1.15, "#5aa0e8"], [1.30, "#e8c03a"]]:
		g.box(Vector3(-BusRig.W + 0.188, 1.0705, q[0]), Vector3(0.004, 0.0006, 0.018), q[1], 0.0)
	var h := Solid.new()
	h.box(Vector3(0, 0.016, 0), Vector3(0.0016, 0.026, 0.0006), "#f0531c:0.4", 0.0)
	h.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.007, -0.001), Vector2(0.006, 0.003), Vector2(0.0, 0.003)], "black", 12)
	_solid = s.mesh()
	_lit = g.mesh(CabKit.glow())
	_hand = h.mesh()
