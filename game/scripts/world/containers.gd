class_name Containers
extends Node3D
## The city's shipping containers as they are seen. The map says where each one stands, its paint, whose it is and its number
## (tools/world/containers.mjs); its shape is ContainerShape's, and one that stands in a trade's yard comes from `one`.
##
## The few right beside the eye are drawn in full, all in one draw, while their square leaves them out.

## How far off they are drawn in full, and how many at most, by the setting for detail.
const NEAR: Array[float] = [0.0, 8.0, 13.0]
const MOST: Array[int] = [0, 14, 30]
## How far past the outermost of a square its plain boxes begin.
const PLAINER: Array[float] = [40.0, 70.0, 110.0]
const CELL := 8.0
enum {SHORT = 1, CUBE = 2, UPRIGHT = 4, NAMED = 8}

var world: World
var _on := {}                         # number of a square and of one in it -> [its node in the square, its number there]
var _mm := MultiMesh.new()
var _due := 0.0
static var _book := {}


func _init(w: World) -> void:
	world = w
	name = "Containers"
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = ContainerShape.of(ContainerShape.CLOSE)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.name = "Close"
	mmi.visible = false
	add_child(mmi)


# ---------------------------------------------------------------- whose they are

## The owners and the paints, the same list the map is built with.
static func book() -> Dictionary:
	if _book.is_empty():
		_book = JSON.parse_string(FileAccess.get_file_as_string("res://data/containers.json"))
	return _book


## The last digit of a number, by ISO 6346: letters count from 10 up without the multiples of 11, each place double the one before.
static func check(code: String, number: int) -> int:
	var sum := 0
	var all := code + "%06d" % number
	for i in all.length():
		var c := all.unicode_at(i)
		var v := c - 48 if c < 65 else c - 55 + (c - 56) / 10
		sum += v << i
	return sum % 11 % 10


## What the shader is told of one.
static func color(paint: String, owner_: int, number: int, flags: int) -> Color:
	var p: Array = book().paints[paint]
	return Color(p[0] + 2.0 * owner_, p[1] + 2.0 * check(book().owners[owner_].code, number), p[2] + 2.0 * flags, number)


## Any one, by the throw of `r`.
static func some(r: RandomNumberGenerator, flags := 0) -> Color:
	var o := r.randi() % (book().owners as Array).size()
	var paints: Array = book().owners[o].paints
	if flags & SHORT == 0 and r.randf() < 0.4:
		flags |= CUBE
	return color(paints[r.randi() % paints.size()], o, r.randi_range(100000, 999999), flags | (NAMED if book().owners[o].name != "" else 0))


## The other way round: owner, number, flags and check digit.
static func told(c: Color) -> Dictionary:
	return {"owner": int(c.r / 2.0), "number": roundi(c.a), "flags": int(c.b / 2.0), "check": int(c.g / 2.0)}


## One by itself, about the middle of its foot, its doors toward -Z. It gets plainer from a few steps away.
static func one(c: Color) -> Node3D:
	var root := Node3D.new()
	var fine := GameState.g_detail > 0
	for level: int in [ContainerShape.CLOSE, ContainerShape.PLAIN] if fine else [ContainerShape.PLAIN]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = ContainerShape.of(level)
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_color(0, c)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if level == ContainerShape.CLOSE:
			mmi.visibility_range_end = 18.0
		elif fine:
			mmi.visibility_range_begin = 18.0
		root.add_child(mmi)
	return root


# ---------------------------------------------------------------- those of the map

## Those of a map from before they had numbers: they lay along x, and their color was all there was. Each gets a number from
## where it stands, and an owner without a name.
static func fit(data: PackedFloat32Array) -> PackedFloat32Array:
	if data.size() < 16 or data[15] >= 100000.0:
		return data
	var r := RandomNumberGenerator.new()
	for i in range(0, data.size(), 16):
		r.seed = hash(Vector3(data[i + 3], data[i + 7], data[i + 11]).snapped(Vector3.ONE * 0.1))
		for k in [i, i + 4, i + 8]:
			var x := data[k]
			data[k] = -data[k + 2]
			data[k + 2] = x
		var number := r.randi_range(100000, 999999)
		var o := 8 + r.randi() % 8
		data[i + 13] += 2.0 * check(book().owners[o].code, number)
		data[i + 12] += 2.0 * o
		data[i + 15] = number
	return data


## Readies a square's list of them, on the thread that loads it: which of them stand in each patch of ground.
static func sort(mmi: MultiMeshInstance3D, data: PackedFloat32Array) -> void:
	var cells := {}
	for i in data.size() / 16:
		var k := Vector2i(floori(data[i * 16 + 3] / CELL), floori(data[i * 16 + 11] / CELL))
		var here: PackedInt32Array = cells.get(k, PackedInt32Array())
		here.append(i)
		cells[k] = here
	mmi.set_meta("data", data)
	mmi.set_meta("cells", cells)


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = 0.2
	var cam := get_viewport().get_camera_3d()
	if cam:
		look(cam.global_position)


## How far it is from a place to the nearest point of one.
static func gap(t: Transform3D, flags: int, from: Vector3) -> float:
	var p := t.basis.transposed() * (from - t.origin)
	var high := 2.896 if flags & CUBE else 2.591
	var half := Vector3(1.219, high / 2.0, 3.029 if flags & SHORT else 6.096)
	return ((p - Vector3(0, high / 2.0, 0)).abs() - half).max(Vector3.ZERO).length()


## Puts those around a place in full, and gives back to their squares those left behind.
func look(from: Vector3) -> void:
	var level := clampi(GameState.g_detail, 0, 2)
	var reach := NEAR[level]
	var found := []
	if reach > 0.0:
		var far := reach + 8.0
		var done := {}
		for c: Vector3 in [Vector3(-far, 0, -far), Vector3(far, 0, -far), Vector3(-far, 0, far), Vector3(far, 0, far)]:
			var k := world.key_at(from + c)
			if done.has(k):
				continue
			done[k] = true
			var root := world.near_square(k)
			var mmi: MultiMeshInstance3D = root.get_node_or_null("container") if root else null
			if mmi == null:
				continue
			var data: PackedFloat32Array = mmi.get_meta("data")
			var cells: Dictionary = mmi.get_meta("cells")
			for x in range(floori((from.x - far) / CELL), floori((from.x + far) / CELL) + 1):
				for z in range(floori((from.z - far) / CELL), floori((from.z + far) / CELL) + 1):
					for i: int in cells.get(Vector2i(x, z), PackedInt32Array()):
						var id := (k.x * 4096 + k.y) * 65536 + i
						var d := gap(World._placed(data, i * 16), int(data[i * 16 + 14] / 2.0), from)
						# One that is drawn in full stays so for another step.
						if _on.has(id):
							d -= 1.5
						if d < reach:
							found.append([d, id, mmi, i])
	if found.size() > MOST[level]:
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		found.resize(MOST[level])
	var now := {}
	for q: Array in found:
		now[q[1]] = [q[2], q[3]]
	var same := now.size() == _on.size()
	for id: int in _on.keys():
		if now.has(id) and is_same(now[id][0], _on[id][0]):
			continue
		same = false
		if is_instance_valid(_on[id][0]):
			World._move(_on[id][0], _on[id][1], World._placed(_on[id][0].get_meta("data"), _on[id][1] * 16))
		_on.erase(id)
	for id: int in now:
		if not _on.has(id):
			same = false
			_on[id] = now[id]
			var at := World._placed(now[id][0].get_meta("data"), now[id][1] * 16).origin
			World._move(now[id][0], now[id][1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at))
	if same:
		return
	var all := PackedFloat32Array()
	for id: int in _on:
		var o: int = _on[id][1] * 16
		all.append_array((_on[id][0].get_meta("data") as PackedFloat32Array).slice(o, o + 16))
	_mm.instance_count = _on.size()
	if not _on.is_empty():
		_mm.buffer = all
	(get_child(0) as Node3D).visible = not _on.is_empty()
