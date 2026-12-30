class_name TrashSlab
extends Node3D
## The load as it comes out of the back: a pressed slab slides out past the sill, breaks off, falls and goes to
## chunks, which lie on the heap until the loader pushes it all back. They fall by themselves, without physics
## bodies: a few numbers each, and only until they lie still.

const MOST := [4, 8, 12, 14]         # chunks on one heap, by the graphics preset
const THICK := 0.62                  # metres of the load that break off at once

signal landed(at: Vector3, big: bool)

var truck: Node3D
var p: Dictionary
var out := 0.0                       # how far the slab has come
var _slab := MeshInstance3D.new()
var _n := 0
var _falling: Array[Dictionary] = []


static func of(t: Node3D, spec: Dictionary) -> TrashSlab:
	var s := TrashSlab.new()
	s.truck = t
	s.p = spec
	return s


func _ready() -> void:
	set_meta("unseen", true)
	_slab.visible = false
	add_child(_slab)
	set_process(false)


func _size() -> Vector3:
	return Vector3(float(p.w) - 0.14, (float(p.top) - float(p.floor)) * 0.40, THICK / 2.0)


## Has the shapes made beside the game, when the tailgate goes up.
func get_ready() -> void:
	TrashBreak.pressed("slab" + str(p.name), _size(), 0, 70, 21, true)
	for n in 3:
		TrashBreak.pressed("chunk%d" % n, _chunk(n), 0, 16, 31 + n, true)


static func _chunk(n: int) -> Vector3:
	return [Vector3(0.52, 0.32, 0.34), Vector3(0.40, 0.26, 0.42), Vector3(0.34, 0.36, 0.30)][n]


## Some of the load has been pushed out; `heap` is what it falls on.
func push(kg: float, heap: MeshInstance3D) -> void:
	var name_ := "slab" + str(p.name)
	if not TrashBreak.pressed_yet(name_) or not TrashBreak.pressed_yet("chunk2"):
		get_ready()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(truck.global_position) > 60.0 * 60.0:
		return
	if _slab.mesh == null:
		_slab.mesh = TrashBreak.pressed(name_, _size(), 0, 70, 21)
	out += kg / Packer.LOOSE / (_size().x * _size().y * 4.0)
	_slab.visible = true
	_slab.position = Vector3(0, float(p.floor) + 0.05, float(p.body[1]) + minf(out, THICK) - THICK / 2.0)
	# It droops as it comes free.
	_slab.rotation.x = 0.10 * smoothstep(0.3, 1.0, out / THICK)
	if out >= THICK:
		out -= THICK
		_break_off(heap)


func done() -> void:
	out = 0.0
	_slab.visible = false


func _break_off(heap: MeshInstance3D) -> void:
	_slab.visible = false
	var cap: int = MOST[TrashCrush.level()]
	var have := heap.get_children().filter(func(c: Node) -> bool: return c.has_meta("chunk") and not c.is_queued_for_deletion())
	# The oldest are buried by the new ones.
	for i in maxi(0, have.size() + 4 - cap):
		if i < have.size():
			have[i].queue_free()
	for i in mini(4, cap):
		_n += 1
		var half := _chunk(_n % 3)
		var mi := MeshInstance3D.new()
		mi.mesh = TrashBreak.pressed("chunk%d" % (_n % 3), half, 0, 16, 31 + _n % 3)
		mi.set_meta("chunk", half.y)
		mi.set_meta("unseen", true)
		heap.add_child(mi)
		var at := Vector3((-0.75 + 0.5 * i) * _size().x, float(p.floor) + 0.1 + (0.75 if i % 2 else 0.0), float(p.body[1]) + 0.35)
		mi.global_transform = truck.global_transform * Transform3D(Basis(Vector3.UP, Dice.city.randf_range(-0.2, 0.2)), at)
		_falling.append({"node": mi, "heap": heap, "v": truck.global_basis * Vector3(Dice.city.randf_range(-0.3, 0.3), 0.0, Dice.city.randf_range(0.9, 1.7)), "w": truck.global_basis * Vector3(Dice.city.randf_range(1.0, 2.6), Dice.city.randf_range(-0.8, 0.8), Dice.city.randf_range(-0.8, 0.8)), "half": half, "hits": 0})
	set_process(true)


## How high a heap of so many cubic metres is at a place on it: see TrashFx.heap.
static func surface(m3: float, at: Vector3) -> float:
	var h := pow(maxf(m3, 0.05) / 1.68, 1.0 / 3.0)
	var d := Vector2(at.x / (h * 1.5), at.z / (h * 2.4)).length_squared()
	return h * pow(maxf(0.0, 1.0 - d), 1.15)


## The heap has grown and moved: what lies on it keeps its place, and comes up with it.
static func keep(heap: MeshInstance3D, was: Transform3D, m3: float) -> void:
	for c in heap.get_children():
		if c.has_meta("chunk"):
			var n := c as Node3D
			n.transform = heap.global_transform.affine_inverse() * was * n.transform
			n.position.y = maxf(n.position.y, surface(m3, n.position) * 0.80 - 0.12)


func _process(delta: float) -> void:
	var left: Array[Dictionary] = []
	for f in _falling:
		if not is_instance_valid(f.node) or not is_instance_valid(f.heap):
			continue
		var n: Node3D = f.node
		var half: Vector3 = f.half
		f.v += Vector3(0, -9.8, 0) * delta
		n.global_position += (f.v as Vector3) * delta
		var fast := (f.w as Vector3).length()
		if fast > 0.01:
			n.global_basis = (Basis((f.w as Vector3) / fast, fast * delta) * n.global_basis).orthonormalized()
		var up := absf(n.basis.y.y)
		var low := surface(float((f.heap as Node).get_meta("m3", 1.0)), n.position) * 0.85 - half.y * (0.7 if up > 0.6 else 0.35)
		if n.position.y <= low and (f.v as Vector3).y < 0.0:
			n.position.y = low
			f.hits += 1
			if f.hits == 1:
				landed.emit(n.global_position, half.x > 0.45)
			f.v = Vector3(f.v.x * 0.45, -f.v.y * 0.12, f.v.z * 0.45)
			f.w = (f.w as Vector3) * 0.35
			if f.hits > 4:
				continue
		left.append(f)
	_falling = left
	if _falling.is_empty():
		set_process(false)
