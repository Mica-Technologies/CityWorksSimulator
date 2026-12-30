class_name Wipers
extends Node3D
## The wipers of whatever the player drives, and the rain on its windshield. They are there while somebody sits at the wheel
## and only move while something falls: three small shapes, and nothing at all is worked out on a dry day. The body of each
## truck has its own pair lying at the foot of the glass, which these start from. A city bus has better ones: see BusRig.

const PARKED := 0.05
const SWEEP := 1.62

static var _blades := {}              # length in cm -> its mesh, shared

var _arms: Array[Node3D] = []
var _rest: Array[Basis] = []
var _wet: MeshInstance3D
var _swept := 0.0


func _init() -> void:
	name = "Wipers"
	set_meta("unseen", true)          # for whoever sits behind them, see Show


## Those for this one, or null when it has no windshield that is known here.
static func fit(t: Truck) -> Wipers:
	var g := _glass(t)
	if g.is_empty():
		return null
	var w := Wipers.new()
	w._build(g.pane, g.get("hubs", [0.10, 0.52]), g.get("away", 0.024))
	w.visible = false
	w.set_process(false)
	t.add_child(w)
	return w


## `pane`: where the glass is, from (0, 0) at its lower left to (1, 1), `out` meters before it.
static func _glass(t: Truck) -> Dictionary:
	if t is CityBus:
		return {}
	if t is CompactTruck:
		return {"pane": CompactBody._pane, "hubs": [0.16]}
	if t is TrashTruck:
		var q := TrashModels.places((t as TrashTruck).p)
		var low: bool = (t as TrashTruck).p.cab == "low"
		var roof := 2.86 if low else 2.66
		var lean := 0.17 if low else 0.24
		return {"pane": func(u: float, v: float, out := 0.0) -> Vector3:
			return Vector3(lerpf(-1.0, 1.0, u) * (float(q.w) - lerpf(0.06, 0.12, v)), lerpf(float(q.belt) - 0.10, roof - 0.12, v), float(q.front) + 0.012 + lean * v - out)}
	if t is RoadTruck or t is TowTruck:
		return {"pane": DutyCab._pane}
	if t is EngineTruck:
		var f := -Vehicles.LENGTH.engine / 2.0 as float
		return {"pane": func(u: float, v: float, out := 0.0) -> Vector3:
			var y := lerpf(1.62, 2.60, v)
			return Vector3(lerpf(-1.10, 1.10, u), y, f + 0.024 + 0.20 * (y - 1.55) / 1.19 - out)}
	if not CabKit.KINDS.get(t.kind, {}).has("shape"):
		return {}
	var p := Vehicles.shape(CabKit.KINDS[t.kind].shape)
	var by: float = CabKit.KINDS[t.kind].at
	return {"away": 0.03, "pane": func(u: float, v: float, out := 0.0) -> Vector3:
		var z := lerpf(float(p.screen[0]) + 0.03, float(p.screen[1]) - 0.03, v)
		var n := Vector3(0, 0.75, -0.66)
		return Vector3(lerpf(-1.0, 1.0, u) * (float(p.w) - lerpf(0.10, float(p.lean) + 0.08, v)), Vehicles._curve(p.roof, z), z + by) + n * out}


func _build(pane: Callable, hubs: Array, away: float) -> void:
	var a: Vector3 = pane.call(0.0, 0.0)
	var wide := a.distance_to(pane.call(1.0, 0.0))
	var high := (pane.call(0.5, 0.0) as Vector3).distance_to(pane.call(0.5, 1.0))
	var long := minf(high * 0.90, wide * (0.80 if hubs.size() == 1 else 0.46))
	for u: float in hubs:
		var up := ((pane.call(u, 1.0) as Vector3) - (pane.call(u, 0.0) as Vector3)).normalized()
		var over := ((pane.call(minf(u + 0.36, 1.0), 0.0) as Vector3) - (pane.call(u, 0.0) as Vector3)).normalized()
		var arm := Node3D.new()
		arm.transform = Transform3D(Basis(over, up, over.cross(up)).orthonormalized(), pane.call(u, 0.02, away))
		_rest.append(arm.basis)
		var mi := MeshInstance3D.new()
		mi.mesh = _blade(long)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(mi)
		add_child(arm)
		_arms.append(arm)
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 8
	const M := 3
	for i in N:
		for j in M:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var q := Vector2((i + c.x) / N, (j + c.y) / M)
				t.set_uv(q * Vector2(wide, high))
				t.add_vertex(pane.call(q.x, q.y, 0.006))
	_wet = MeshInstance3D.new()
	_wet.mesh = t.commit()
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rain_glass.gdshader")
	var at := hubs.map(func(u: float) -> Vector2: return Vector2(u * wide, 0.02 * high))
	m.set_shader_parameter("left", at[0])
	m.set_shader_parameter("right", at[-1])
	m.set_shader_parameter("from", PARKED)
	m.set_shader_parameter("sweep", SWEEP)
	m.set_shader_parameter("reach", long)
	_wet.material_override = m
	add_child(_wet)


## One of them, lying along +X from where it turns.
static func _blade(long: float) -> ArrayMesh:
	var key := roundi(long * 100.0)
	if not _blades.has(key):
		var s := Solid.new()
		s.turned(Vector3(0, 0, -0.008), Vector3.BACK, [Vector2(0.017, 0.0), Vector2(0.016, 0.018), Vector2(0.0, 0.022)], "black", 8)
		s.tube([Vector3(0.0, 0, 0.006), Vector3(long * 0.30, 0.004, 0.016), Vector3(long * 0.62, 0.0, 0.010)], [0.008, 0.006, 0.004], "black", 5)
		s.box(Vector3(long * 0.62, 0.0, -0.002), Vector3(long * 0.38, 0.006, 0.006), "black", 0.003)
		_blades[key] = s.mesh()
	return _blades[key]


## Somebody sat down at the wheel, or left it.
func seat(on: bool) -> void:
	set_process(on)
	if not on:
		_swept = 0.0
		visible = false


func _process(delta: float) -> void:
	var fall := Truck.falling
	if fall <= 0.0 and _swept == 0.0:
		visible = false
		return
	visible = true
	_swept += delta * TAU / (1.1 if fall > 0.7 else 1.7)
	if _swept >= TAU:
		_swept = fmod(_swept, TAU) if fall > 0.0 else 0.0
	var turn := PARKED + SWEEP * (0.5 - 0.5 * cos(_swept))
	for i in _arms.size():
		_arms[i].basis = _rest[i] * Basis(Vector3.BACK, turn)
	_wet.visible = fall > 0.0
	if _wet.visible:
		var m := _wet.material_override as ShaderMaterial
		m.set_shader_parameter("phase", _swept)
		m.set_shader_parameter("amount", fall)
