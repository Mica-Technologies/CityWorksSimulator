class_name Hydrants
extends Node3D
## The city's fire hydrants as they are seen: which maker's each one is, how it leans, and the color of its top and caps, which
## is what the water net says it would give with 20 psi left in the main (WaterNet.rated). The map only says where they stand.
##
## Those within a few steps of the eye are drawn once more in full, all in one draw, while their square leaves them out.
## A trade that works on one says what is off or on it with `wear`; what it screws on is in HydrantGear.

enum {FRONT_OFF = 1, LEFT_OFF = 2, RIGHT_OFF = 4, POLE = 8, OUT = 16}
const UNTESTED := 4
const NEAR: Array[float] = [0.0, 14.0, 22.0]                  # how far off they are drawn in full, by the setting for detail
const MARKER := 10                    # where in a hydrant's numbers the marker in the road is, on a map that has them

var world: World
var net := WaterNet.new()             # as it was built: no valve shut, nothing running
var wet := false
var gear: HydrantGear                # what crews have put on them
var _class := {}
var _lock := Mutex.new()
var _worn := {}                       # hydrant -> [bits that are on it now, class it shows or -1]
var _on := {}                         # hydrant -> [its node in the square, its number there]
var _mm := MultiMesh.new()
var _due := 0.0


func _init(w: World) -> void:
	world = w
	name = "Hydrants"
	net.setup(w.net)
	wet = Maps.here().get("water", {}).get("hydrants", "") == "wet"
	HydrantShape.dress(wet)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = HydrantShape.of(wet, HydrantShape.CLOSE)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.name = "Close"
	mmi.visible = false
	add_child(mmi)
	gear = HydrantGear.new(w)
	add_child(gear)


## The hydrant at a place, or -1.
func at(p: Vector3) -> int:
	for h: int in net.hydrants_near(p, 0.3):
		if absf(net.hydrants[h][0] - p.x) < 0.3 and absf(net.hydrants[h][2] - p.z) < 0.3:
			return h
	return -1


## Which class its color says: 0 light blue, 1 green, 2 orange, 3 red.
func shows(h: int) -> int:
	_lock.lock()
	if not _class.has(h):
		_class[h] = WaterNet.class_of(net.rated(h))
	var out: int = _class[h]
	_lock.unlock()
	return out


static func _number(h: int, salt: float) -> float:
	return fposmod(sin((h + 1) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


## 0, 1 or 2. A street was fitted out all at once, so its hydrants are mostly of one make, but for those that a car got.
func make(h: int) -> int:
	if _number(h, 1.0) < 0.18:
		return int(_number(h, 2.0) * 3.0)
	var laid := float(net.pipes[int(net.hydrants[h][5])].yr)
	return 0 if laid < 1950.0 else (1 if laid < 1985.0 else 2)


## Where it stands: a little out of plumb, a little deeper or higher than the next.
func place(h: int) -> Transform3D:
	var q: Array = net.hydrants[h]
	var lean := Basis(Vector3.RIGHT.rotated(Vector3.UP, TAU * _number(h, 3.0)), deg_to_rad(2.6) * pow(_number(h, 4.0), 2.0))
	return Transform3D(lean * Basis.looking_at(Vector3(q[3], 0, q[4]), Vector3.UP), net.hydrant_at(h) + Vector3(0, lerpf(-0.022, 0.018, _number(h, 5.0)), 0))


## What the shader is told of it.
func color(h: int) -> Color:
	var q: Array = net.hydrants[h]
	_lock.lock()
	var set_: Array = _worn.get(h, [0, -1])
	_lock.unlock()
	var bits: int = set_[0] | (POLE if not wet and _number(h, 6.0) < 0.42 else 0)
	var road := 0
	var up := 0
	if q.size() > MARKER + 1:
		road = roundi(float(q[MARKER]) * 20.0)
		up = clampi(roundi((float(q[MARKER + 1]) - place(h).origin.y + 0.5) * 400.0), 0, 400)
	return Color(set_[1] if set_[1] >= 0 else shows(h), make(h) + 4 * road, int(_number(h, 7.0) * 255.0) + 256 * up, bits)


## Fills in a square's list of them. On any thread.
func fit(data: PackedFloat32Array) -> PackedFloat32Array:
	for o in range(0, data.size(), 16):
		var h := at(Vector3(data[o + 3], data[o + 7], data[o + 11]))
		if h >= 0:
			_write(data, o, place(h), color(h))
	return data


static func _write(data: PackedFloat32Array, o: int, t: Transform3D, c: Color) -> void:
	for r in 3:
		data[o + r * 4] = t.basis.x[r]
		data[o + r * 4 + 1] = t.basis.y[r]
		data[o + r * 4 + 2] = t.basis.z[r]
		data[o + r * 4 + 3] = t.origin[r]
	data[o + 12] = c.r
	data[o + 13] = c.g
	data[o + 14] = c.b
	data[o + 15] = c.a


## What is off or on it from now on, and the class it shows instead of its own. Nothing of either: it is as it was.
func wear(h: int, bits: int, class_ := -1) -> void:
	if _worn.get(h, [0, -1]) == [bits, class_]:
		return
	_lock.lock()
	if bits == 0 and class_ < 0:
		_worn.erase(h)
	else:
		_worn[h] = [bits, class_]
	_lock.unlock()
	_paint(h)
	_fill()


## A square has come in. It was filled in on its way, and what is worn may have changed since.
func caught_up(mmi: MultiMeshInstance3D) -> void:
	var data: PackedFloat32Array = mmi.get_meta("data")
	for o in range(0, data.size(), 16):
		var h := at(Vector3(data[o + 3], data[o + 7], data[o + 11]))
		if h >= 0:
			_paint(h)


func _paint(h: int) -> void:
	var q := _find(h)
	if q.is_empty():
		return
	var c := color(h)
	(q[0] as MultiMeshInstance3D).multimesh.set_instance_color(q[1], c)
	if q[0].has_meta("far"):
		(q[0].get_meta("far") as MultiMesh).set_instance_color(q[1], c)


## Its node in the square and its number there.
func _find(h: int) -> Array:
	var p := net.hydrant_at(h)
	var root := world.near_square(world.key_at(p))
	var mmi: MultiMeshInstance3D = root.get_node_or_null("hydrant") if root else null
	if mmi == null:
		return []
	var data: PackedFloat32Array = mmi.get_meta("data")
	for o in range(0, data.size(), 16):
		if absf(data[o + 3] - p.x) < 0.3 and absf(data[o + 11] - p.z) < 0.3:
			return [mmi, o / 16]
	return []


## One by itself, for one that lies in the street. `bits` as in `wear`.
func one(h: int, bits: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = HydrantShape.of(wet, HydrantShape.CLOSE if GameState.g_detail > 0 else HydrantShape.PLAIN)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	var c := color(h)
	mm.set_instance_color(0, Color(c.r, make(h), int(c.b) % 256, bits))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = 0.2
	var cam := get_viewport().get_camera_3d()
	if cam:
		look(cam.global_position)


## Puts those around a place in full, and gives back to their squares those left behind.
func look(from: Vector3) -> void:
	var reach: float = NEAR[clampi(GameState.g_detail, 0, 2)]
	var now := {}
	if reach > 0.0:
		var gone: Dictionary = world.grid.hidden if world.grid else {}
		for h: int in net.hydrants_near(from, reach + 2.0):
			var p := net.hydrant_at(h)
			if p.distance_to(from) > (reach + 2.0 if _on.has(h) else reach) or gone.has(World.gone_key("hydrant", p)):
				continue
			var q := _find(h)
			if not q.is_empty():
				now[h] = q
	var same := now.size() == _on.size()
	for h: int in _on.keys():
		if now.has(h) and is_same(now[h][0], _on[h][0]):
			continue
		same = false
		# One that is hidden for a job stays out of its square.
		if is_instance_valid(_on[h][0]) and not (world.grid and world.grid.hidden.has(World.gone_key("hydrant", net.hydrant_at(h)))):
			World._move(_on[h][0], _on[h][1], place(h))
		_on.erase(h)
	for h: int in now:
		if not _on.has(h):
			same = false
			_on[h] = now[h]
			World._move(now[h][0], now[h][1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), net.hydrant_at(h) - Vector3(0, 20, 0)))
	if not same:
		_fill()


## At once, when one has been taken away or put back.
func again() -> void:
	_due = 0.0


func _fill() -> void:
	var data := PackedFloat32Array()
	data.resize(_on.size() * 16)
	var o := 0
	for h: int in _on:
		_write(data, o, place(h), color(h))
		o += 16
	_mm.instance_count = _on.size()
	if not _on.is_empty():
		_mm.buffer = data
	(get_child(0) as Node3D).visible = not _on.is_empty()
