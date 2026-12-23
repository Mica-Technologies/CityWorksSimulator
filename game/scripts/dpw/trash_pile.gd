class_name TrashPile
extends RefCounted
## How trash lies: every thing falls until something holds it up, slides off what is steep and never sits inside
## another. Bags are egg-shaped and give a little; the flat faces where they press on their neighbours go to the
## shader, which holds each bag on its own side of them. The rest are boxes. No physics bodies: a thing that lies
## still costs nothing, and only what moves is looked at. Used for hoppers, carts and dumpsters, each a round or flat
## floor between four walls, all in the space of whatever carries it.

const SOFT := ["bag", "bag_white", "bag_leaf", "cans", "pumpkin"]
const CARD := ["carton", "flats"]
const G := 9.0

var bodies: Array[Body] = []
var side := 1.0                      # half the width
var z0 := -1.0
var z1 := 1.0
var near := -INF                     # how far they may go, when that is less than the floor
var far := INF
var rim := PackedVector2Array()      # (height, how far along z a thing may reach there), when the open side leans in
var floors := PackedFloat32Array()   # the height of the floor, evenly along z
var awake := false


class Body:
	var node: Node3D
	var kind := ""
	var item: Dictionary
	var soft := false
	var card := false
	var half := Vector3.ONE          # as it is
	var h := Vector3.ONE             # as it is squashed now
	var r := 1.0                     # of the ball round it
	var p := Vector3.ZERO
	var off := Vector3.ZERO          # its middle, in what is seen
	var b := Basis.IDENTITY
	var v := Vector3.ZERO
	var m := 10.0
	var k := 0.0                     # squashed by the machine
	var load_ := 0.0                 # kilograms on top of it
	var lean := Vector3.ZERO         # which way what holds it is facing
	var still := 0
	var asleep := false
	var held := false                # the machine has it: it does not fall
	var turned := true
	var flats := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]   # its flat faces, in its own space
	var sent := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	var deep := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var size := 1.0                  # it is shown this large
	var press := 0.0
	var lo := Vector2(INF, INF)      # how far to each side of its middle something holds it up
	var hi := Vector2(-INF, -INF)
	var touched := false             # it has landed on something

	func reach(n: Vector3) -> float:
		var q := Vector3(n.dot(b.x) * h.x, n.dot(b.y) * h.y, n.dot(b.z) * h.z)
		return q.length() if soft else absf(q.x) + absf(q.y) + absf(q.z)

	func squash(k_: float) -> void:
		k = k_
		h = half * (1.0 - 0.42 * k)


static func box(w: float, d: float, low: float) -> TrashPile:
	var q := TrashPile.new()
	q.side = w
	q.z0 = -d
	q.z1 = d
	q.floors = PackedFloat32Array([low, low])
	return q


func add(node: Node3D, kind: String, kg: float, at: Transform3D, size := 1.0) -> Body:
	var q := Body.new()
	q.node = node
	q.kind = kind
	q.m = maxf(1.0, kg)
	q.soft = kind in SOFT
	q.card = kind in CARD
	q.size = size
	var z := (TrashItem.KINDS[kind].size as Vector3) * 0.5 * size
	q.half = z * 0.98
	if q.soft:
		q.half = z * Vector3(0.96, 0.96, 0.96)
		if kind in ["bag", "bag_white", "cans"]:
			# The knot on top is not part of the bag.
			q.half.y = z.y * 0.80
			q.off.y = -z.y * 0.19
	q.h = q.half
	q.r = maxf(q.half.x, maxf(q.half.y, q.half.z)) if q.soft else q.half.length()
	q.b = at.basis.orthonormalized()
	q.p = at.origin + q.b * q.off
	bodies.append(q)
	awake = true
	return q


func drop(q: Body) -> void:
	bodies.erase(q)
	wake()


func wake() -> void:
	awake = not bodies.is_empty()
	for q in bodies:
		q.asleep = false
		q.still = 0


func low(z: float) -> float:
	var n := floors.size() - 1
	var s := clampf((z - z0) / (z1 - z0), 0.0, 1.0) * n
	var i := mini(int(s), n - 1)
	return lerpf(floors[i], floors[i + 1], s - i)


## The top of what lies there.
func top() -> float:
	var y := low((z0 + z1) / 2.0)
	for q in bodies:
		y = maxf(y, q.p.y + q.reach(Vector3.UP))
	return y


func step(dt: float) -> void:
	if not awake:
		return
	var n := bodies.size()
	var was := PackedVector3Array()
	was.resize(n)
	for i in n:
		var q := bodies[i]
		was[i] = q.p
		if q.asleep:
			continue
		q.deep.fill(0.0)
		q.press = 0.0
		q.lean = Vector3.ZERO
		q.lo = Vector2(INF, INF)
		q.hi = Vector2(-INF, -INF)
		if not q.held:
			q.v.y -= G * dt
			q.p += q.v * dt
	for i in n:
		var a := bodies[i]
		if a.asleep:
			continue
		for j in n:
			var c := bodies[j]
			# Two that move are looked at once.
			if j == i or (j < i and not c.asleep):
				continue
			var d := a.p - c.p
			var reach := a.r + c.r
			if d.y > reach or d.y < -reach or d.length_squared() > reach * reach:
				continue
			_meet(a, c, d)
	var all := true
	for i in n:
		var q := bodies[i]
		if q.asleep:
			continue
		_walls(q)
		_turn(q, dt)
		_inside_walls(q)
		var went := q.p - was[i]
		var v := went / dt
		# A push apart is not a throw.
		if q.v.y <= 0.0:
			v.y = minf(v.y, 0.3)
		q.v = v.limit_length(4.0)
		if q.lean != Vector3.ZERO:
			q.touched = true
			q.v.x *= 0.80
			q.v.z *= 0.80
			q.v.y *= 0.5
			# Held up on one side only, it slides off on the other.
			var l := q.lean.normalized()
			if l.y < 0.97 and not q.held:
				q.v.x += l.x * 3.2 * dt
				q.v.z += l.z * 3.2 * dt
		q.load_ = lerpf(q.load_, q.press, 0.12)
		if went.length_squared() < 0.000003 and not q.turned and absf(q.load_ - q.press) < 1.5:
			q.still += 1
			if q.still > 14 and not q.held:
				q.asleep = true
				q.v = Vector3.ZERO
		else:
			q.still = 0
		all = all and q.asleep
		show(q)
	# A heap that will not quite lie still is let be after a while, by the caller.
	awake = not all


## Two of them touch: pushes them apart, and remembers the face between them.
func _meet(a: Body, c: Body, d: Vector3) -> void:
	var n: Vector3
	var over := 0.0
	var give := 0.0
	var face := 0.0                  # along n, where the face is
	if a.soft and c.soft:
		var l := d.length()
		n = d / l if l > 0.001 else Vector3(0.1, 0.99, 0)
		var ra := a.reach(n)
		var rc := c.reach(n)
		over = ra + rc - l
		if over <= 0.0:
			return
		give = (ra + rc) * 0.13
		face = c.p.dot(n) + rc - over * rc / (ra + rc)
		_flat(a, n, face, over)
		_flat(c, -n, -face, over)
	elif a.soft or c.soft:
		var s := a if a.soft else c
		var o := c if a.soft else a
		var q := (s.p - o.p) * o.b
		var at := q.clamp(-o.h, o.h)
		var l := q.distance_to(at)
		var m: Vector3
		if l > 0.001:
			m = o.b * ((q - at) / l)
			over = s.reach(m) - l
		else:
			# Its middle is inside the box: out by the nearest side.
			var gap := o.h - q.abs()
			var axis := gap.min_axis_index()
			m = o.b[axis] * (1.0 if q[axis] >= 0.0 else -1.0)
			at[axis] = o.h[axis] * (1.0 if q[axis] >= 0.0 else -1.0)
			over = s.reach(m) + gap[axis]
		if over <= 0.0:
			return
		give = s.reach(m) * 0.16
		face = (o.p + o.b * at).dot(m)
		_flat(s, m, face, over)
		n = m if a.soft else -m
	else:
		over = INF
		for t in 6:
			var x: Vector3 = a.b[t] if t < 3 else c.b[t - 3]
			var s := d.dot(x)
			var o := a.reach(x) + c.reach(x) - absf(s)
			if o <= 0.0:
				return
			# Rather on top of each other than side by side, when it is close.
			var w := o * (1.0 - 0.35 * absf(x.y))
			if w < over:
				over = w
				n = x if s >= 0.0 else -x
				give = o
		over = give
		give = 0.004
		if a.card or c.card:
			face = c.p.dot(n) + c.reach(n) - over * 0.5
			if a.card:
				_flat(a, n, face, over)
			if c.card:
				_flat(c, -n, -face, over)
	if n.y > 0.35:
		c.press += (a.m + a.load_) * n.y
		a.lean += n
		_prop(a, c)
	elif n.y < -0.35:
		a.press -= (c.m + c.load_) * n.y
		c.lean -= n
		_prop(c, a)
	var out := over - give
	if out <= 0.0:
		return
	out = minf(out, 0.10) * 0.75
	var wa := 0.0 if a.held and not c.held else c.m / (a.m + c.m)
	if c.held and not a.held:
		wa = 1.0
	# What lies under holds; what is on top moves.
	if n.y > 0.5 and not a.held:
		wa = maxf(wa, 0.8)
	elif n.y < -0.5 and not c.held:
		wa = minf(wa, 0.2)
	if out > 0.004:
		if a.asleep:
			a.asleep = false
			a.still = 0
		if c.asleep:
			c.asleep = false
			c.still = 0
	if over > 0.06 and absf(n.y) < 0.7:
		# Wedged between the walls: the upper one gives way upward.
		var u := a if d.y >= 0.0 else c
		if not u.held:
			u.p.y += 0.008
			u.turned = true
	if not a.asleep:
		a.p += n * out * wa
	if not c.asleep:
		c.p -= n * out * (1.0 - wa)


## `under` holds `q` up: remembers on which side of its middle.
static func _prop(q: Body, under: Body) -> void:
	var x := under.reach(Vector3.RIGHT)
	var z := under.reach(Vector3.BACK)
	q.lo = q.lo.min(Vector2(under.p.x - x - q.p.x, under.p.z - z - q.p.z))
	q.hi = q.hi.max(Vector2(under.p.x + x - q.p.x, under.p.z + z - q.p.z))


## One of the four deepest faces of a thing, kept in its own space.
func _flat(q: Body, n: Vector3, d: float, over: float) -> void:
	if q.asleep:
		return
	var i := 0
	for t in 4:
		if q.deep[t] < q.deep[i]:
			i = t
	if over > q.deep[i]:
		q.deep[i] = over
		var l := n * q.b
		q.flats[i] = Vector4(l.x, l.y, l.z, d - q.p.dot(n))


func _walls(q: Body) -> void:
	var a := maxf(z0, near)
	var c := minf(edge(q.p.y + q.reach(Vector3.UP) * 0.8), far)
	_fit(q, side, (c - a) / 2.0)
	var ex := q.reach(Vector3.RIGHT)
	var ez := q.reach(Vector3.BACK)
	var give := 0.90 if q.soft else 1.0
	var room := maxf(0.0, side - ex * give)
	q.p.x = move_toward(q.p.x, clampf(q.p.x, -room, room), 0.12)
	if c - a > ez * 2.0 * give:
		q.p.z = move_toward(q.p.z, clampf(q.p.z, a + ez * give, c - ez), 0.12)
	else:
		q.p.z = lerpf(q.p.z, (a + c) / 2.0, 0.2)
	# The floor under its middle and under both its ends.
	var ey := q.reach(Vector3.UP) * (0.90 if q.soft else 1.0)
	var y := low(q.p.z)
	var e := ez * (0.55 if q.soft else 0.92)
	var y0 := low(q.p.z - e)
	var y1 := low(q.p.z + e)
	var stand := maxf(y, (y0 + y1) / 2.0)
	if q.p.y - ey < stand:
		q.p.y = q.p.y + minf(stand + ey - q.p.y, 0.12) * 0.8
		var slope := (y1 - y0) / (2.0 * e)
		q.lean += Vector3(0, 1, -slope).normalized() * 2.0
		q.lo = Vector2(-1, -1)
		q.hi = Vector2(1, 1)
		if not q.held:
			q.p.z -= slope * 0.0022


## Turning over must not put a corner through a wall.
func _inside_walls(q: Body) -> void:
	var give := 0.90 if q.soft else 1.0
	var room := maxf(0.0, side - q.reach(Vector3.RIGHT) * give)
	q.p.x = move_toward(q.p.x, clampf(q.p.x, -room, room), 0.12)
	var ez := q.reach(Vector3.BACK)
	var c := minf(edge(q.p.y + q.reach(Vector3.UP) * 0.8), far)
	if q.p.z > c - ez and c - maxf(z0, near) > ez * 2.0:
		q.p.z = move_toward(q.p.z, c - ez, 0.12)


## How far out a thing may reach at a height.
func edge(y: float) -> float:
	if rim.is_empty():
		return z1
	for i in range(1, rim.size()):
		if y < rim[i].x:
			var u := rim[i - 1]
			var v := rim[i]
			return lerpf(u.y, v.y, clampf((y - u.x) / (v.x - u.x), 0.0, 1.0))
	return rim[-1].y


## What is too long for where it is turns, a little every step, until it goes between the walls.
func _fit(q: Body, x: float, z: float) -> void:
	var out := _over(q, q.b, x, z)
	if out <= 0.0:
		return
	var best := q.b
	for t in 6:
		var turn := Basis([Vector3.UP, Vector3.RIGHT, Vector3.BACK][t >> 1], 0.09 if t & 1 else -0.09) * q.b
		var o := _over(q, turn, x, z)
		if o < out:
			out = o
			best = turn
	q.b = best.orthonormalized()
	q.turned = true


static func _over(q: Body, b: Basis, x: float, z: float) -> float:
	var was := q.b
	q.b = b
	var o := maxf(0.0, q.reach(Vector3.RIGHT) - x) + maxf(0.0, q.reach(Vector3.BACK) - z)
	q.b = was
	return o


## How far a thing is outside of the walls or the lip, or under the floor: for the tests.
func outside(q: Body) -> float:
	var s := 0.90 if q.soft else 1.0          # that much of a bag gives
	var x := absf(q.p.x) + q.reach(Vector3.RIGHT) * s - side
	var z := q.p.z + q.reach(Vector3.BACK) * s - edge(q.p.y + q.reach(Vector3.UP) * 0.8)
	return maxf(maxf(x, z), low(q.p.z) - q.p.y)


## It comes to lie flat on what holds it.
func _turn(q: Body, dt: float) -> void:
	q.turned = false
	if q.lean == Vector3.ZERO or q.held:
		return
	# With nothing under its middle it tips over that way.
	var over := Vector3(1.0 if q.hi.x < -0.02 else (-1.0 if q.lo.x > 0.02 else 0.0), 0, 1.0 if q.hi.y < -0.02 else (-1.0 if q.lo.y > 0.02 else 0.0))
	if over != Vector3.ZERO and not q.soft:
		q.turned = true
		q.b = (Basis(Vector3.UP.cross(over).normalized(), dt * 1.8) * q.b).orthonormalized()
		q.v += over * dt * 2.5
		return
	var up := q.lean.normalized()
	var axis := 0
	var best := 0.0
	for t in 3:
		var s: float = absf(up.dot(q.b[t])) * (1.0 if q.soft else 1.0 + 0.5 * (1.0 - q.half[t] / q.r))
		if s > best:
			best = s
			axis = t
	var x: Vector3 = q.b[axis]
	var c := x.cross(up if x.dot(up) >= 0.0 else -up)
	var a := c.length()
	if a > 0.03:
		q.turned = a > 0.12
		q.b = (Basis(c / a, asin(minf(a, 1.0)) * minf(1.0, dt * 5.0)) * q.b).orthonormalized()


## Puts what is seen where it is, with its flat faces and what weighs on it.
func show(q: Body) -> void:
	if not is_instance_valid(q.node):
		return
	q.node.transform = Transform3D(q.b.scaled_local(Vector3.ONE * q.size) if q.size != 1.0 else q.b, q.p - q.b * q.off)
	if not (q.soft or q.card):
		return
	var n := q.node as GeometryInstance3D
	for t in 4:
		var f: Vector4 = q.flats[t] if q.deep[t] > 0.0 else Vector4.ZERO
		if q.off.y != 0.0:
			f.w += f.y * q.off.y
		if q.size != 1.0:
			f.w /= q.size
		var s: Vector4 = q.sent[t]
		if absf(f.x - s.x) + absf(f.y - s.y) + absf(f.z - s.z) + absf(f.w - s.w) > 0.006:
			q.sent[t] = f
			n.set_instance_shader_parameter(FLAT[t], f)
	# A bag sags under its own weight, and more under what lies on it.
	var c := 0.0
	if q.soft and q.kind != "pumpkin":
		c = 0.07 + 0.22 * clampf(q.load_ / 45.0, 0.0, 1.0)
	elif q.card:
		c = 0.20 * clampf((q.load_ - 6.0) / 50.0, 0.0, 1.0)
	if c > q.k and absf(c - float(n.get_meta("sags", 0.0))) > 0.012:
		n.set_meta("sags", c)
		n.set_instance_shader_parameter("crush", c)
		n.set_instance_shader_parameter("crush_dir", Vector3.UP * q.b)


const FLAT := ["flat_a", "flat_b", "flat_c", "flat_d"]


## The most any two of them are inside each other, in metres, once what gives has given: for the tests.
func worst() -> float:
	var most := 0.0
	for i in bodies.size():
		for j in range(i + 1, bodies.size()):
			var a := bodies[i]
			var c := bodies[j]
			var d := a.p - c.p
			if d.length() > a.r + c.r:
				continue
			most = maxf(most, _inside(a, c, d))
	return most


static func _inside(a: Body, c: Body, d: Vector3) -> float:
	if a.soft and c.soft:
		var n := d.normalized()
		var r := a.reach(n) + c.reach(n)
		return r * 0.87 - d.length()
	if a.soft or c.soft:
		var s := a if a.soft else c
		var o := c if a.soft else a
		var q := (s.p - o.p) * o.b
		var at := q.clamp(-o.h, o.h)
		var l := q.distance_to(at)
		if l < 0.001:
			return s.h[s.h.min_axis_index()]
		var m := o.b * ((q - at) / l)
		return s.reach(m) * 0.84 - l
	var over := INF
	for t in 6:
		var x: Vector3 = a.b[t] if t < 3 else c.b[t - 3]
		over = minf(over, a.reach(x) + c.reach(x) - absf(d.dot(x)))
	return over


## Lays things in a box, one over the other, as children of `on`: the first at the bottom. They come to rest as it is
## stepped, a few steps a frame.
func stow(on: Node3D, things: Array, number: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = number
	var y := floors[0]
	for i in things.size():
		var k: String = things[i][0]
		var z: Vector3 = TrashItem.KINDS[k].size
		var fit := minf(1.0, minf(side * 1.9 / minf(z.x, z.z), (z1 - z0) * 1.35 / maxf(z.x, z.z)))
		var n := MeshInstance3D.new()
		n.mesh = TrashItem.shape(k, number + i)
		n.material_override = material()
		n.visibility_range_end = 30.0
		n.set_instance_shader_parameter("dirt", 0.3)
		on.add_child(n)
		var turn := Basis.from_euler(Vector3(r.randf_range(-0.7, 0.7), r.randf() * TAU, r.randf_range(-0.7, 0.7)))
		var room := Vector2(maxf(0.0, side - z.x * fit * 0.5), maxf(0.0, z1 - z.z * fit * 0.5))
		y += z.y * fit * 0.5
		add(n, k, things[i][1], Transform3D(turn, Vector3(r.randf_range(-1, 1) * room.x, y, r.randf_range(-1, 1) * room.y)), fit)
		if side < 0.6 or i % 3 == 2:
			y += z.y * fit * 0.5
		else:
			y -= z.y * fit * 0.5


static var _mat: ShaderMaterial


## For things in a cart or a dumpster: they have flat faces, but no plates and no trough.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/dpw_pile.gdshader")
	return _mat
