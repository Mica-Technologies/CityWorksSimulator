class_name Grass
extends Node3D
## Blades of grass on the lawns near the player. The squares of the map hand over their lawns as triangles sorted
## into tiles; the tiles round the player are planted on worker threads and dug up again behind them.

const TILE := 8.0
const REACH := [0.0, 26.0, 42.0, 62.0]
const THICK := [0.0, 9.0, 14.0, 18.0]      # tufts to a square metre

var focus := Vector3.ZERO
var _lawns := {}                # map square -> {tile -> PackedVector3Array of triangles}
var _tiles := {}                # tile -> MultiMeshInstance3D, or the number of its task while it is planted
var _done: Array = []
var _lock := Mutex.new()
var _tasks: Array[int] = []
var _tuft: ArrayMesh
var _mat := ShaderMaterial.new()
var _t := 0.0
var _level := -1
var _made := 0
var _short := true              # some tiles in reach are not planted yet
## Places kept bare: the ground under buildings that can be gone into.
var bare: Array[Rect2] = []
var stones: Array[Rect2] = []    # those of them that are gravel


func _ready() -> void:
	_mat.shader = load("res://shaders/blades.gdshader")
	_tuft = _make_tuft()


func _exit_tree() -> void:
	for id: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	for d: Array in _done:
		if d[1]:
			d[1].free()


## A tuft of blades, each two bent pieces.
func _make_tuft() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in 9:
		var a := r.randf() * TAU
		var side := Vector3(cos(a), 0, sin(a))
		var out := Vector3(-side.z, 0, side.x)
		var o := Vector3(r.randf_range(-0.13, 0.13), 0, r.randf_range(-0.13, 0.13))
		var h := r.randf_range(0.045, 0.095)
		var w := r.randf_range(0.0050, 0.0085)
		var m := o + Vector3(0, h * 0.6, 0) + out * h * 0.14
		var top := o + Vector3(0, h, 0) + out * h * r.randf_range(0.35, 0.7)
		for q: Array in [[o - side * w, 0.0], [o + side * w, 0.0], [m + side * w * 0.8, 0.6], [o - side * w, 0.0], [m + side * w * 0.8, 0.6], [m - side * w * 0.8, 0.6], [m - side * w * 0.8, 0.6], [m + side * w * 0.8, 0.6], [top, 1.0]]:
			v.append(q[0])
			n.append(out)
			uv.append(Vector2(0.5, q[1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	var out_ := ArrayMesh.new()
	out_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out_


static func tile_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.z / TILE))


## The lawns among the surfaces of a map square, by tile. Runs on a worker thread.
static func lawns(f: PackFile) -> Dictionary:
	var out := {}
	var dry := Scenery.dry()
	for s: Dictionary in f.head.surfaces:
		var mat: String = s.mat
		if mat != "ground" and mat != "grass":
			continue
		var a := f.arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var p := v[ix[i]]
			var q := v[ix[i + 1]]
			var r := v[ix[i + 2]]
			if dry:
				# There only what is watered is green: it is marked with less than nothing (land.gdshader).
				if uv[ix[i]].x + uv[ix[i + 1]].x + uv[ix[i + 2]].x > -1.5:
					continue
			elif mat == "ground":
				# Not the woods' floor, nor the yards that are paved or gravel.
				var k := uv[ix[i]] + uv[ix[i + 1]] + uv[ix[i + 2]]
				if k.x > 1.0 or k.y > 0.6:
					continue
			var lo := tile_at(p.min(q).min(r))
			var hi := tile_at(p.max(q).max(r))
			if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) > 900:
				continue
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var key := Vector2i(x, y)
					if not out.has(key):
						out[key] = PackedVector3Array()
					out[key].append_array([p, q, r])
	return out


func add(square: Vector2i, by_tile: Dictionary) -> void:
	_lawns[square] = by_tile


## A place kept bare that has gravel on it.
func gravel(r: Rect2) -> void:
	bare.append(r)
	stones.append(r)


## Whether a lawn is there.
func lawn_at(p: Vector3) -> bool:
	var k := tile_at(p)
	var at := Vector2(p.x, p.z)
	if bare.any(func(r: Rect2) -> bool: return r.has_point(at)):
		return false
	for s: Dictionary in _lawns.values():
		var tri: PackedVector3Array = s.get(k, PackedVector3Array())
		for i in range(0, tri.size(), 3):
			if Geometry2D.point_is_inside_triangle(at, Vector2(tri[i].x, tri[i].z), Vector2(tri[i + 1].x, tri[i + 1].z), Vector2(tri[i + 2].x, tri[i + 2].z)):
				return absf(tri[i].y - p.y) < 3.0
	return false


func drop(square: Vector2i) -> void:
	_lawns.erase(square)


func settled() -> bool:
	return GameState.g_grass == 0 or (_tasks.is_empty() and _done.is_empty() and not _short)


func _process(delta: float) -> void:
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	_lock.lock()
	var some := _done.slice(0, 4)
	_done = _done.slice(4)
	_lock.unlock()
	for d: Array in some:
		if d[1] == null:
			continue
		# A tile that was dug up and asked for again meanwhile has another task: that one's grass counts.
		if _tiles.get(d[0]) is int and _tiles[d[0]] == d[2]:
			_tiles[d[0]] = d[1]
			add_child(d[1])
		else:
			d[1].free()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.15
	var level: int = GameState.g_grass
	if level != _level:
		_level = level
		for k: Vector2i in _tiles:
			if _tiles[k] is Node:
				_tiles[k].queue_free()
		_tiles.clear()
		_mat.set_shader_parameter("reach", REACH[level])
	if level == 0:
		return
	var reach: float = REACH[level]
	var at := Vector2(focus.x, focus.z)
	for k: Vector2i in _tiles.keys():
		if (Vector2(k) + Vector2(0.5, 0.5)).distance_to(at / TILE) * TILE > reach + TILE * 2.0:
			if _tiles[k] is Node:
				_tiles[k].queue_free()
			_tiles.erase(k)
	var c := tile_at(focus)
	var n := ceili(reach / TILE)
	_short = false
	for ring in n + 1:
		for k: Vector2i in _ring(c, ring):
			if _tiles.has(k) or (Vector2(k) + Vector2(0.5, 0.5)).distance_to(at / TILE) * TILE > reach + TILE * 0.7:
				continue
			var tri := PackedVector3Array()
			for s: Vector2i in _lawns:
				if _lawns[s].has(k):
					tri.append_array(_lawns[s][k])
			if tri.is_empty():
				continue
			if _tasks.size() > 12:
				_short = true
				return
			_made += 1
			_tiles[k] = _made
			_tasks.append(WorkerThreadPool.add_task(First.of("grass", _plant.bind(k, tri, THICK[level], _bare_in(k), _made))))


## The tiles `r` away from one, nearest things first.
static func _ring(c: Vector2i, r: int) -> Array[Vector2i]:
	if r == 0:
		return [c]
	var out: Array[Vector2i] = []
	for i in range(-r, r):
		out.append_array([c + Vector2i(i, -r), c + Vector2i(r, i), c + Vector2i(-i, r), c + Vector2i(-r, -i)])
	return out


## The bare places in a tile. The thread gets a list of its own: more are added to `bare` as places open.
func _bare_in(k: Vector2i) -> Array[Rect2]:
	var tile := Rect2(Vector2(k) * TILE, Vector2(TILE, TILE))
	var out: Array[Rect2] = []
	for b in bare:
		if b.intersects(tile):
			out.append(b)
	return out


func _plant(k: Vector2i, tri: PackedVector3Array, thick: float, none: Array[Rect2], made: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(k)
	var buf := PackedFloat32Array()
	var tile := Rect2(Vector2(k) * TILE, Vector2(TILE, TILE))
	for i in range(0, tri.size(), 3):
		var a := tri[i]
		var ab := tri[i + 1] - a
		var ac := tri[i + 2] - a
		var area := absf(ab.x * ac.z - ab.z * ac.x) * 0.5
		if area < 0.01:
			continue
		# A triangle larger than the tile: scatter over the tile, and keep what falls on it.
		if area > TILE * TILE:
			var d := ab.x * ac.z - ab.z * ac.x
			for j in int(TILE * TILE * thick):
				var p := tile.position + Vector2(r.randf(), r.randf()) * TILE - Vector2(a.x, a.z)
				var u := (p.x * ac.z - p.y * ac.x) / d
				var w := (ab.x * p.y - ab.z * p.x) / d
				if u >= 0.0 and w >= 0.0 and u + w <= 1.0:
					_tuft_at(buf, a + ab * u + ac * w, r, none)
			continue
		var n := area * thick
		for j in int(n) + (1 if r.randf() < n - int(n) else 0):
			var u := r.randf()
			var w := r.randf()
			if u + w > 1.0:
				u = 1.0 - u
				w = 1.0 - w
			var p := a + ab * u + ac * w
			if tile.has_point(Vector2(p.x, p.z)):
				_tuft_at(buf, p, r, none)
	var mi: MultiMeshInstance3D = null
	if buf.size() > 0:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tuft
		mm.instance_count = buf.size() / 12
		mm.buffer = buf
		mi = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lock.lock()
	_done.append([k, mi, made])
	_lock.unlock()


func _tuft_at(buf: PackedFloat32Array, p: Vector3, r: RandomNumberGenerator, none: Array[Rect2]) -> void:
	for b in none:
		if b.has_point(Vector2(p.x, p.z)):
			return
	var a := r.randf() * TAU
	var s := r.randf_range(0.7, 1.35)
	var c := cos(a) * s
	var n := sin(a) * s
	buf.append_array([c, 0.0, n, p.x, 0.0, s * r.randf_range(0.8, 1.25), 0.0, p.y - 0.004, -n, 0.0, c, p.z])
