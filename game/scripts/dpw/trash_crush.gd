class_name TrashCrush
extends Node3D
## The crushing to look at, in one truck's hopper. The Packer says where each thing is, how far it is pressed and when
## it gives way; this shows it: whole things squash against the steel (shaders/dpw_hopper.gdshader), broken ones come
## apart into the pieces of TrashBreak, which the plates push, stack, snap and press into the wall of waste at the
## back. It never changes a number of the packer. The pieces are not physics bodies: they know the shape of the
## hopper, the plate that moves and how high the heap is, and nothing else. No more than CAP of them at a time, and
## none at all when nobody is near.

signal cracked(stuff: String, at: Vector3, big: float)     # a piece snapped in two, or a pane went

const CAP := [18, 44, 70, 90]        # loose pieces, by the graphics preset
const SKIN := [5, 10, 14, 18]        # of those, how many stay to be seen in the wall
const NEAR := 32.0                   # metres from the camera within which any of it is shown
const LARGE := 0.28                  # half the length of a piece that is worth telling other players of
const NX := 5
const NZ := 18
const GRAVITY := 9.0

static var _mat: ShaderMaterial
static var most := 0                 # the most pieces there have been at once, for the tests

var rig: TrashRig
var packer: Packer
var p: Dictionary
var rear := true
var pieces: Array[Piece] = []
var watched := false                 # a camera is on the hopper, however far off the player is
var pile := TrashPile.new()          # the whole things: how they lie on each other
var always := false                  # for the tests: as if somebody stood beside it
var wall := MeshInstance3D.new()
var wall_z := 0.0                    # the face of the pressed waste
var heave := 0.0                     # how far the plate has pushed it in
var awake := false
var took := 0                        # microseconds the last step took, for the tests
var _pool: Array[MeshInstance3D] = []
var _heap := PackedFloat32Array()    # how high it lies in each square of the hopper, this step
var _floor := PackedFloat32Array()   # the steel under it, along the hopper
var _side := 1.0
var _flat := 0.0
var _z0 := 0.0
var _z1 := 0.0
var _r := 1.0
var _len := 1.0
var _was := Vector3(-9, -9, -9)
var _place := Transform3D()
var _busy := false
var _seen := false
var _look := 0.0
var _quiet := 0.0
var _since := 0.0                    # seconds since the last thing fell in
var _snaps := 0
var _mid := Vector3.ZERO
var _level := -1
var _shown_wall := -99.0
var _rng := RandomNumberGenerator.new()


class Piece:
	## One loose piece. Everything is in the truck's own space.
	var node: MeshInstance3D
	var part: TrashBreak.Part
	var item: Dictionary
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var b := Basis.IDENTITY
	var w := Vector3.ZERO
	var half := Vector3.ONE
	var e := Vector3.ONE             # half of the box round it as it lies
	var thin := 1                    # the axis it is thinnest along
	var k := 0.0                     # how far it is squashed
	var give := 0.0
	var limit := 1.0
	var strain := 0.0
	var pressed := 0.0               # seconds held against the wall
	var stuck := false
	var goal := Vector3.ZERO         # in the wall: where, with z from its face
	var shown := -1.0
	var still := 0
	var out := 0.0                   # falling out of the picture: 0 to 1


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/dpw_hopper.gdshader")
	return _mat


static func level() -> int:
	return clampi(GameState.quality if GameState.quality < Graphics.CUSTOM else GameState.g_shadows, 0, 3)


static func on(r: TrashRig) -> TrashCrush:
	var c := TrashCrush.new()
	c.rig = r
	c.packer = r.packer
	c.p = r.p
	return c


func _ready() -> void:
	rear = p.type == "rear"
	_heap.resize(NX * NZ)
	_rng.seed = 7
	_flat = float(p.floor) + 0.035
	if rear:
		var q := rig.q
		_side = float(q.x) - 0.03
		_z0 = float(p.body[1]) - 1.0
		_z1 = float(q.sill.x) - 0.02
		_r = q.r
		_len = q.len
	else:
		_side = float(p.w) - 0.09
		_z0 = packer.ram_from() - 0.4
		_z1 = float(p.body[0]) + 1.6
	for i in 65:
		_floor.append(_steel(lerpf(_z0, _z1, i / 64.0)))
	pile.side = _side
	pile.z0 = _z0
	pile.z1 = _z1
	pile.floors = _floor
	pile.space = rig
	pile.grows = true
	if not rear:
		pile.deck = _flat + 1.12
		pile.roof = float(p.top)
		pile.front = float(p.body[0])
		pile.back = (-2.62 if p.type == "side" else -2.86) + 0.05
	pile.lip = float(rig.q.sill.y) + 0.015 if rear else (3.05 if p.type == "side" else 3.30)
	if rear:
		# The cheeks of the tailgate lean in above the sill, and nothing hangs out past them.
		var k: float = rig.q.k
		var y: float = p.floor
		var z: float = p.body[1]
		pile.rim = PackedVector2Array([Vector2(y + 0.18 * k, _z1), Vector2(y + 0.80 * k, z + 1.79 * k), Vector2(y + 1.30 * k, z + 1.74 * k), Vector2(float(p.top) - 0.42, z + 1.60 * k)])
	wall.visible = false
	add_child(wall)
	_mid = Vector3(0, _flat + 0.5, float(rig.q.down.x) if rear else float(p.body[0]) - 0.6)


## The height of the steel at a place along the truck.
func _steel(z: float) -> float:
	if not rear:
		return _flat
	var line := TrashModels.trough(p)
	if z <= (line[0] as Vector2).x:
		return _flat
	for i in range(1, line.size()):
		var a: Vector2 = line[i - 1]
		var b: Vector2 = line[i]
		if z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / maxf(b.x - a.x, 0.001)) + 0.015
	return (line[-1] as Vector2).y + 0.015


# ---------------------------------------------------------------- what the packer says

## A thing has come to lie in the hopper.
func take(i: Dictionary, v := Vector3.ZERO) -> void:
	TrashBreak.want(i.kind, int(i.get("seed", 0)))
	_want_wall()
	var n := i.node as MeshInstance3D
	if n == null:
		return
	n.material_override = material()
	var how: String = TrashItem.KINDS[i.kind].how
	n.set_instance_shader_parameter("give", {"soft": 0.85, "bag": 0.45, "card": 0.35, "wet": 0.4}.get(how, 0.12))
	n.set_instance_shader_parameter("sag", {"mattress": 1.0, "flats": 0.9, "bag": 0.35, "bag_white": 0.35, "cans": 0.35, "bag_leaf": 0.4}.get(i.kind, 0.0))
	var q := pile.add(n, i.kind, i.kg, n.transform, n.scale.x if v != Vector3.ZERO else 1.0)
	q.entering = v != Vector3.ZERO
	q.item = i
	q.v = v
	q.squash(i.c)
	i.lies = q
	i.tears = i.kind in ["bag", "bag_white", "bag_leaf"] and posmod(int(i.get("seed", 0)), 4) == 3 and level() > 0 and v != Vector3.ZERO
	pile.awake = true
	_since = 0.0
	_place = Transform3D()
	awake = true
	_quiet = 0.0


## It is whole no more, or gone.
func _off(i: Dictionary) -> void:
	if i.has("lies"):
		pile.drop(i.lies)
		i.erase("lies")
		_since = 0.0


## It gives way: the big things come apart, the others spill what is in them.
func burst(i: Dictionary) -> void:
	if not is_instance_valid(i.node) or not _near():
		return
	if not TrashBreak.parts_yet(i.kind, int(i.get("seed", 0))):
		i.late = true                # a moment later, once they are made
		return
	i.erase("late")
	var made: bool = i.kind in TrashBreak.MADE
	var list := TrashBreak.parts(i.kind, int(i.get("seed", 0)))
	var room := _room(list.size())
	if made and room < mini(list.size(), 5):
		return                       # it stays in one piece, and is squashed as it is
	var order := range(list.size())
	if room < list.size():
		# The largest first, and those that are seen before those that were inside.
		order.sort_custom(func(a: int, b: int) -> bool: return _worth(list[a]) > _worth(list[b]))
	var from: Transform3D = (i.node as Node3D).transform
	from.basis = from.basis.orthonormalized()
	for n in mini(room, order.size()):
		var part: TrashBreak.Part = list[order[n]]
		var q := _piece(part, from * part.at, i)
		var away := q.p - from.origin
		q.v = away.normalized() * _rng.randf_range(0.3, 1.1) + Vector3(0, _rng.randf_range(0.1, 0.8), 0) if made else away * 2.0 + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.3, 1.0), _rng.randf_range(0.0, 0.8))
		q.w = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 2.0
		q.k = minf(float(i.c) * 0.5, q.give)
	if made:
		(i.node as Node3D).queue_free()
		i.node = null
		i.apart = true
		_off(i)
	awake = true


## A bag that has split as it landed: a few things roll out and lie on the heap.
func _tear(i: Dictionary, q: TrashPile.Body) -> void:
	var list := TrashBreak.parts(i.kind, int(i.get("seed", 0)))
	for n in mini(2, mini(list.size(), _room(2))):
		var a := _rng.randf() * TAU
		var o := _piece(list[n], Transform3D(Basis(Vector3.UP, a), q.p + Vector3(cos(a) * q.half.x * 0.9, q.half.y + 0.05, sin(a) * q.half.z * 0.9)), i)
		o.v = Vector3(cos(a), 0.6, sin(a)) * 0.8
	TrashFx.burst(rig, q.p, "litter", 10, 1.2, Vector3(0.15, 0.1, 0.15), 1.4)


static func _worth(a: TrashBreak.Part) -> float:
	return a.half.x * a.half.y + a.half.y * a.half.z + a.half.x * a.half.z - (10.0 if a.inside else 0.0)


## It has gone into the load. What is left of it stays in the wall for a while.
func absorb(i: Dictionary) -> void:
	_off(i)
	if _seen and not i.get("apart", false) and is_instance_valid(i.node) and _room(1) > 0:
		var n := i.node as MeshInstance3D
		if n:
			var part := TrashBreak.Part.new()
			part._mesh = n.mesh as ArrayMesh
			part.half = (i.size as Vector3) / 2.0
			part.stuff = {"bag": "soft", "metal": "metal", "tin": "metal", "soft": "soft"}.get(TrashItem.KINDS[i.kind].how, "card")
			var q := _piece(part, n.transform.orthonormalized(), i)
			q.k = clampf(float(i.c), 0.6, 0.92)
			_stick(q)
	var spare := true
	for q in pieces:
		if is_same(q.item, i) and not q.stuck:
			_stick(q)
			spare = false
	if not spare:
		awake = true


## It has sprung back, and wants a second go.
func bounce(i: Dictionary) -> void:
	for q in pieces:
		if is_same(q.item, i):
			q.stuck = false
			q.pressed = 0.0
			q.still = 0
			q.k *= 0.65
			q.v = Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.6, 1.6), _rng.randf_range(0.8, 2.2) * (1.0 if rear else -1.0))
			if rear:
				q.p.z = maxf(q.p.z, wall_z + 0.1)
	awake = true


## The load goes out of the back, or nobody is near any more.
func clear() -> void:
	for q in pieces:
		_give_back(q)
	pieces.clear()
	if packer.hopper.is_empty():
		pile.bodies.clear()


func _want_wall() -> void:
	if wall.mesh == null and not wall.has_meta("asked"):
		wall.set_meta("asked", true)
		TrashBreak.pressed(rig.kind, _wall_size(), 1 if rear else -1, 90, 4 + rig.kind.length(), true)


func _wall_size() -> Vector3:
	return Vector3(float(p.w) - 0.10, (float(p.top) - float(p.floor)) / 2.0 - 0.07, 0.26) if rear else Vector3(float(p.w) - 0.10, 0.85, 0.30)


# ---------------------------------------------------------------- pieces

## How many more there may be, after sending off those that matter least.
func _room(want: int) -> int:
	var cap: int = CAP[level()]
	var over := pieces.size() + want - cap
	for q in pieces:
		if over <= 0:
			break
		if q.stuck and q.out == 0.0:
			q.out = 0.01
			over -= 1
	var i := 0
	while pieces.size() + want > cap and i < pieces.size():
		if pieces[i].stuck:
			_give_back(pieces[i])
			pieces.remove_at(i)
		else:
			i += 1
	return maxi(0, cap - pieces.size())


func _piece(part: TrashBreak.Part, at: Transform3D, i: Dictionary) -> Piece:
	var q := Piece.new()
	q.part = part
	q.item = i
	q.p = at.origin
	q.b = at.basis.orthonormalized()
	q.half = part.half
	q.thin = q.half.min_axis_index()
	var g: Array = TrashBreak.GIVES[part.stuff]
	q.give = g[0]
	q.limit = g[1] if not part.halves.is_empty() or part.stuff == "glass" else 99.0
	if _pool.is_empty():
		q.node = MeshInstance3D.new()
		q.node.material_override = material()
		q.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level() > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q.node)
	else:
		q.node = _pool.pop_back()
		q.node.visible = true
	q.node.mesh = part.mesh()
	# Other players see the plates, the things that are whole, the pressed waste and the large pieces.
	if q.half.length() < LARGE:
		q.node.set_meta("unseen", true)
	else:
		q.node.remove_meta("unseen")
	q.node.set_instance_shader_parameter("dirt", 0.3)
	q.node.set_instance_shader_parameter("give", 0.7 if part.stuff == "soft" else 0.1)
	q.node.set_instance_shader_parameter("crush_seed", _rng.randf() * 5.0)
	q.node.set_instance_shader_parameter("crush", 0.0)
	_box_of(q)
	q.node.transform = Transform3D(q.b, q.p)
	pieces.append(q)
	most = maxi(most, pieces.size())
	return q


func _give_back(q: Piece) -> void:
	q.node.visible = false
	_pool.append(q.node)


static func _box_of(q: Piece) -> void:
	var x := q.b.x
	var y := q.b.y
	var z := q.b.z
	var h := q.half
	q.e = Vector3(absf(x.x) * h.x + absf(y.x) * h.y + absf(z.x) * h.z, absf(x.y) * h.x + absf(y.y) * h.y + absf(z.y) * h.z, absf(x.z) * h.x + absf(y.z) * h.y + absf(z.z) * h.z) * (1.0 - 0.62 * q.k)


## Presses a piece into the wall, where the last of it is seen.
func _stick(q: Piece) -> void:
	q.stuck = true
	q.v = Vector3.ZERO
	q.k = maxf(q.k, q.give * 0.8)
	# It ends up flat against the wall.
	var n := Vector3(0, 0, 1)
	var t: Vector3 = q.b[q.thin]
	var axis := t.cross(n * (1.0 if t.z >= 0.0 else -1.0))
	if axis.length() > 0.05:
		q.b = (Basis(axis.normalized(), asin(clampf(axis.length(), 0.0, 1.0)) * _rng.randf_range(0.6, 0.95)) * q.b).orthonormalized()
	_box_of(q)
	var top := 1.05 if rear else 1.25
	q.goal = Vector3(clampf(q.p.x, -_side + minf(q.e.x, 0.8), _side - minf(q.e.x, 0.8)), clampf(q.p.y, _flat + minf(q.e.y, 0.5), _flat + top), _rng.randf_range(-0.03, 0.05) * (1.0 if rear else -1.0))
	_paint(q, Vector3(0, 0, 1))


func _paint(q: Piece, along: Vector3) -> void:
	if q.give > 0.0 and absf(q.k - q.shown) > 0.03:
		q.shown = q.k
		q.node.set_instance_shader_parameter("crush", q.k)
		q.node.set_instance_shader_parameter("crush_dir", along * q.b)
		_box_of(q)


## A board breaks across, or a pane goes to bits.
func _snap(q: Piece) -> void:
	_snaps += 1
	cracked.emit(q.part.stuff, q.p, q.half.length())
	var at := Transform3D(q.b, q.p)
	if q.part.halves.is_empty() or _room(1) < 1:
		if q.part.stuff == "glass" and q.part.halves.is_empty():
			q.stuck = true
			q.out = 0.9
			q.goal = q.p - Vector3(0, 0, wall_z)
		q.limit = 99.0
		return
	var a := q.part.halves[0]
	var b := q.part.halves[1]
	var l := (at.basis * a.at.origin).normalized()
	var other := _piece(b, at * b.at, q.item)
	q.part = a
	q.p = at * a.at.origin
	q.half = a.half
	q.thin = q.half.min_axis_index()
	q.limit = 99.0
	q.strain = 0.0
	q.node.mesh = a.mesh()
	_box_of(q)
	# It folds at the break before it comes apart.
	var turn := l.cross(Vector3.UP)
	q.w = turn * 3.0
	other.w = turn * -3.0
	q.v += Vector3(0, 0.5, 0) + l * 0.3
	other.v = q.v - l * 0.6
	other.limit = 99.0
	_paint(q, Vector3.UP)


# ---------------------------------------------------------------- every step

## Whether anybody is there to see it.
func seen() -> bool:
	return _seen


func _near() -> bool:
	if always or watched:
		return true
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.global_position.distance_squared_to(rig.global_position) < NEAR * NEAR


## Called by the truck after the packer has moved. Costs next to nothing when the plates stand still.
func step(delta: float) -> void:
	var from := Time.get_ticks_usec()
	_step(delta)
	took = Time.get_ticks_usec() - from


func _step(delta: float) -> void:
	var now := Vector3(packer.slide, packer.sweep, packer.ram)
	var moved := now != _was
	if not moved and not awake:
		follow()
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		_seen = _near()
		if not _seen and not pieces.is_empty():
			clear()
	_busy = moved and (packer.cycle != "" or not packer.held.is_empty())
	_quiet = 0.0 if _busy or packer.cycle != "" else _quiet + delta
	if _seen or watched:
		_walls(delta)
	if _seen:
		_tell()
	_things(delta)
	TrashBreak.send_one()
	if _seen and not pieces.is_empty():
		_solve(minf(delta, 1.0 / 30.0))
	_was = now
	awake = _quiet < 2.5 or _restless() or (pile.awake and _seen)


func _restless() -> bool:
	for q in pieces:
		if q.out > 0.0 or (not q.stuck and q.still < 12):
			return _quiet < 6.0
	return false


## The truck drives on with things in the hopper: the shader has to know where it is.
func follow() -> void:
	if (pile.bodies.is_empty() and pieces.is_empty()) or rig.global_transform == _place:
		return
	_place = rig.global_transform
	var m := material()
	m.set_shader_parameter("h_origin", _place.origin)
	m.set_shader_parameter("h_basis", _place.basis.orthonormalized())


func _tell() -> void:
	follow()
	var m := material()
	m.set_shader_parameter("h_rear", rear)
	m.set_shader_parameter("h_push", _pushing())
	m.set_shader_parameter("h_box", Vector4(_side, _flat, wall_z, float(p.body[1])))
	if rear:
		var h := packer.hinge()
		var a := packer.blade_angle()
		m.set_shader_parameter("h_blade", Vector4(h.x, h.y, sin(a), -cos(a)))
		m.set_shader_parameter("h_trough", Vector4(rig.q.down.x, rig.q.down.y, _r, _len))
	else:
		m.set_shader_parameter("h_ram", packer.ram_face())


## Whether the plate is at its working stroke, and not swinging out of the way.
func _pushing() -> bool:
	if not rear:
		return packer.ram > 0.0
	return packer.slide > 0.02 and not (packer.cycle == "pack" and packer.step == 0)


## The wall of pressed waste: nearer the fuller the body is, pushed in by the plate, and coming back a little.
func _walls(delta: float) -> void:
	var f := clampf(packer.full(), 0.0, 1.0)
	var some := packer.kg > 25.0 and packer.eject < 0.02
	if rear:
		var push := (1.0 - packer.slide) * 0.16 if packer.slide > 0.0 and packer.sweep < 0.4 and packer.cycle != "" else 0.0
		heave = move_toward(heave, push * minf(1.0, packer.hopper_full() * 2.5), delta * 0.12)
		var z := float(p.body[1])
		var area := (float(p.w) - 0.09) * 2.0 * (float(p.top) - _flat - 0.10)
		var deep := clampf(packer.m3 / area, 0.0, 0.55)
		wall_z = z - 0.55 + deep + lerpf(-0.04, 0.17, f) * (1.0 if deep >= 0.5 else 0.0) - heave
	else:
		var push := smoothstep(0.55, 1.0, packer.ram) * 0.22
		heave = move_toward(heave, push * minf(1.0, packer.hopper_full() * 2.5), delta * 0.2)
		wall_z = float(p.body[0]) + lerpf(0.85, 0.42, f) + heave
	if some and wall.mesh == null:
		_want_wall()
		if not TrashBreak.pressed_yet(rig.kind):
			return
		wall.mesh = TrashBreak.pressed(rig.kind, _wall_size(), 1 if rear else -1, 90, 4 + rig.kind.length())
	wall.visible = some
	if some and absf(wall_z - _shown_wall) > 0.001:
		_shown_wall = wall_z
		wall.position = Vector3(0, _flat, wall_z - (0.26 if rear else -0.30))


## The things that are still whole: they lie as they fell until the machine takes them along.
func _things(delta: float) -> void:
	var push := _pushing() and _busy
	for i in packer.hopper:
		if i.get("apart", false):
			continue
		var n: Node3D = i.node if is_instance_valid(i.node) else null
		if n == null:
			n = _thing(i)
		if i.has("late"):
			burst(i)
			if i.get("apart", false):
				continue
		var q: TrashPile.Body = i.get("lies")
		var c: float = i.c
		if q == null:
			continue
		if q.touched and i.get("tears", false) and TrashBreak.parts_yet(i.kind, int(i.get("seed", 0))):
			i.tears = false
			_tear(i, q)
		if q.from or q.entering:
			if _seen:
				continue
			# Nobody watched it come in.
			q.from = null
			q.entering = false
			q.p = Vector3(packer.at(i).x, pile.low(q.p.z) + 0.6, packer.at(i).z)
		if float(i.squeezed) > 0.0 and push:
			var at := packer.at(i)
			q.p = q.p.lerp(at, 0.16)
			q.v = Vector3.ZERO
			q.asleep = false
			pile.awake = true
		if push:
			_shoved(q)
		if absf(c - float(i.get("shown", 0.0))) > 0.01:
			i.shown = c
			q.squash(c)
			q.asleep = false
			pile.awake = true
			if c > float(n.get_meta("sags", 0.0)):
				n.set_instance_shader_parameter("crush", c)
				n.set_instance_shader_parameter("crush_dir", (i.dir as Vector3).normalized() * n.basis.orthonormalized())
	if not _seen:
		return
	if rear:
		pile.between(maxf(_z0, wall_z) if wall.visible else float(p.body[1]) - 0.55, INF)
	else:
		pile.between(packer.ram_face() + 0.03, wall_z)
	if not pile.awake:
		return
	_since += delta
	pile.step(minf(delta, 1.0 / 30.0))
	if _since > 7.0 and not _busy:
		# Whatever still trembles is let be. Only what is stuck inside another, or still on its way down, goes on for a while.
		var left := false
		for q in pile.bodies:
			q.asleep = q.asleep or (q.tight < 0.03 and q.rung < 99) or _since > 20.0
			left = left or not q.asleep
		pile.awake = left


## The plate moves a whole thing out of its way, however the packer has it.
func _shoved(q: TrashPile.Body) -> void:
	if rear:
		var h := packer.hinge()
		var a := packer.blade_angle()
		var d := Vector2(sin(a), -cos(a))
		var o := Vector2(q.p.z - h.x, q.p.y - h.y)
		var along := o.dot(d)
		if along < -0.5 or along > _len + 0.12:
			return
		var n := Vector3(0, -d.x, d.y)
		var pen := q.reach(n) * 0.75 + 0.03 - (o.x * n.z + o.y * n.y)
		if pen > 0.0 and pen < 0.9:
			q.p += n * minf(pen, 0.06)
			q.asleep = false
			pile.awake = true
	elif q.p.y < _flat + 1.2:
		var pen := packer.ram_face() + q.reach(Vector3.BACK) * 0.75 + 0.03 - q.p.z
		if pen > 0.0:
			q.p.z += minf(pen, 0.06)
			q.asleep = false
			pile.awake = true


func _thing(i: Dictionary) -> Node3D:
	var n := MeshInstance3D.new()
	if not i.has("seed"):
		i.seed = int(float(i.spin.x) * 100.0)
	n.mesh = TrashItem.shape(i.kind, i.seed)
	rig.things.add_child(n)
	# Nobody threw it: it comes down on top of what is there.
	var at := packer.at(i)
	n.position = Vector3(at.x, pile.top() + float(i.half) + 0.1, at.z)
	n.basis = Basis.from_euler(Vector3(float(i.spin.x) * 0.1, i.spin.y, float(i.spin.z) * 0.1))
	n.set_instance_shader_parameter("dirt", 0.4)
	i.node = n
	take(i)
	return n


## Adds a thing's height to the squares it lies on.
func _pile(x: float, z: float, ex: float, ey: float, ez: float) -> void:
	var fx := NX / (2.0 * _side)
	var fz := NZ / (_z1 - _z0)
	var x0 := clampi(int((x - ex * 0.7 + _side) * fx), 0, NX - 1)
	var x1 := clampi(int((x + ex * 0.7 + _side) * fx), 0, NX - 1)
	var y0 := clampi(int((z - ez * 0.7 - _z0) * fz), 0, NZ - 1)
	var y1 := clampi(int((z + ez * 0.7 - _z0) * fz), 0, NZ - 1)
	# A thing smaller than its square does not raise all of it.
	var h := ey * 1.7 * minf(1.0, 4.0 * ex * ez * fx * fz / ((x1 - x0 + 1) * (y1 - y0 + 1)))
	for j in range(y0, y1 + 1):
		for i in range(x0, x1 + 1):
			_heap[j * NX + i] += h


func _solve(dt: float) -> void:
	_heap.fill(0.0)
	_snaps = 0
	for i in packer.hopper:
		if not i.get("apart", false) and is_instance_valid(i.node):
			var h: float = i.half
			var at: Vector3 = (i.node as Node3D).position
			_pile(at.x, at.z, h, h * (1.0 - 0.75 * float(i.c)), h)
	var push := _pushing() and _busy
	var last: bool = push and (packer.step == 3 if rear else packer.ram > 0.55) and packer.cycle != "reverse"
	var hz := 0.0
	var hy := 0.0
	var dz := 0.0
	var dy := -1.0
	var face := -99.0
	if rear:
		var h := packer.hinge()
		var a := packer.blade_angle()
		hz = h.x
		hy = h.y
		dz = sin(a)
		dy = -cos(a)
	else:
		face = packer.ram_face() + 0.03
	var nz := dy                     # out of the working side of the plate
	var ny := -dz
	var fx := NX / (2.0 * _side)
	var fz := NZ / (_z1 - _z0)
	var ff := 64.0 / (_z1 - _z0)
	var most_skin: int = SKIN[level()]
	var skin := 0
	for q in pieces:
		if q.stuck and q.out == 0.0:
			skin += 1
	var gone := false
	var over := skin - most_skin
	for q: Piece in pieces:
		if q.stuck:
			if over > 0 and q.out == 0.0:
				over -= 1
				q.out = 0.01
			if q.out > 0.0:
				# It is covered by what comes after it.
				q.out += dt * 0.35
				if q.out >= 1.0:
					gone = true
					continue
			var to := Vector3(q.goal.x, q.goal.y, wall_z + q.goal.z - (q.out * (q.e.z + 0.12)) * (1.0 if rear else -1.0))
			if to.distance_squared_to(q.p) > 0.000001:
				q.p = q.p.lerp(to, minf(1.0, dt * 9.0))
				q.node.position = q.p
			continue
		if not push and q.still > 15:
			_pile(q.p.x, q.p.z, q.e.x, q.e.y, q.e.z)
			continue
		var was := q.p
		q.v.y -= GRAVITY * dt
		var at := q.p + q.v * dt
		var s := clampf((at.z - _z0) * ff, 0.0, 63.0)
		var si := int(s)
		var steel := lerpf(_floor[si], _floor[si + 1], s - si)
		var slope := (_floor[si + 1] - _floor[si]) * ff
		var cell := clampi(int((at.z - _z0) * fz), 0, NZ - 1) * NX + clampi(int((at.x + _side) * fx), 0, NX - 1)
		var low := steel + _heap[cell] + q.e.y
		if not rear and at.z < face - 0.05:
			low = maxf(low, _flat + 1.10 + q.e.y)      # on top of the plate's own deck
		var turn := Vector3.ZERO
		var normal := Vector3.ZERO
		if at.y < low:
			at.y = minf(low, was.y + maxf(0.0, 2.2 * dt)) if low > was.y else low
			q.v = Vector3(q.v.x * 0.80, 0.0, q.v.z * 0.80 - slope * 2.6 * dt)
			normal = Vector3(0, 1, 0)
		# The plate.
		var touched := false
		if push:
			if rear:
				var rz := at.z - hz
				var ry := at.y - hy
				var along := rz * dz + ry * dy
				if along > -0.75 and along < _len + 0.10:
					var mz := nz
					var my := ny
					if along < 0.0 and packer.sweep < 0.5:
						mz = -0.89
						my = -0.45
					var sup := minf(absf(mz) * q.e.z + absf(my) * q.e.y, q.half.length() * 0.8) * (1.0 - 0.3 * q.k)
					var far := rz * mz + ry * my
					var pen := sup + 0.035 - far
					if pen > 0.0 and far > -0.34:
						pen = minf(pen, 0.09)
						at.z += mz * pen
						at.y += my * pen
						touched = true
						normal = Vector3(0, my, mz)
			elif at.y < _flat + 1.12 and at.z > face - 0.4:
				var pen := face + q.e.z - at.z
				if pen > 0.0:
					at.z += minf(pen, 0.09)
					touched = true
					normal = Vector3(0, 0.1, 1.0)
		var tight := 0.0
		if touched:
			# Between the plate and what it is pushed against.
			var deep := low - at.y
			if deep > 0.0:
				at.y += deep * 0.6
				tight = deep
		if rear:
			var stop := wall_z + q.e.z * 0.75
			if at.z < stop:
				tight = maxf(tight, stop - at.z if touched else 0.0)
				at.z = lerpf(at.z, stop, 0.8)
				q.v.z = maxf(0.0, q.v.z)
				if touched and last:
					q.pressed += dt
			at.z = minf(at.z, pile.edge(at.y) - q.e.z)
		else:
			var stop := wall_z - q.e.z * 0.75
			if at.z > stop:
				tight = maxf(tight, at.z - stop if touched else 0.0)
				at.z = lerpf(at.z, stop, 0.8)
				q.v.z = minf(0.0, q.v.z)
				if touched and last:
					q.pressed += dt
		var side := maxf(0.05, _side - q.e.x)
		if absf(at.x) > side:
			at.x = move_toward(at.x, clampf(at.x, -side, side), 0.10)
			q.v.x = 0.0
		if touched:
			q.v = q.v.lerp((at - was) / dt, 0.5).limit_length(1.6)
		elif at.y <= low + 0.002 and q.v.length_squared() < 0.02:
			q.still += 1
		else:
			q.still = 0
		if touched:
			q.still = 0
		if tight > 0.0:
			q.strain += tight
			if q.give > q.k:
				q.k = minf(q.give, q.k + tight / maxf(q.half[q.thin] * 2.0, 0.08) * 0.35)
				_paint(q, normal)
			elif q.strain > q.limit and _snaps < 2:
				_snap(q)
				continue
		# Flat things lie down flat on whatever pushes them.
		if normal != Vector3.ZERO:
			var t: Vector3 = q.b[q.thin]
			var c := t.cross(normal if t.dot(normal) >= 0.0 else -normal)
			turn = c * (7.0 if touched else 3.0)
			q.w = q.w.lerp(turn, 0.25)
		var fast := q.w.length()
		if fast > 0.05:
			q.b = (Basis(q.w / fast, minf(fast, 8.0) * dt) * q.b).orthonormalized()
			_box_of(q)
		q.p = at
		q.node.transform = Transform3D(q.b, at)
		_pile(at.x, at.z, q.e.x, q.e.y, q.e.z)
		if q.pressed > 0.35:
			_stick(q)
	if gone:
		var keep: Array[Piece] = []
		for q in pieces:
			if q.out >= 1.0:
				_give_back(q)
			else:
				keep.append(q)
		pieces = keep
