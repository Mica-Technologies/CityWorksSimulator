class_name TrashPile
extends RefCounted
## How trash lies: every thing falls until something holds it up, slides off what is steep and never sits inside
## another. Bags are egg-shaped and give a little; the flat faces where they press on their neighbours go to the
## shader, which holds each bag on its own side of them. The rest are boxes, cans are round, and what is hollow is made
## of a few boxes. What slides out of a cart goes straight along it, and comes in over the edge. No physics bodies: a thing that lies
## still costs nothing, and only what moves is looked at. Used for hoppers, carts and dumpsters, each a round or flat
## floor between four walls, all in the space of whatever carries it.

const SOFT := ["bag", "bag_white", "bag_leaf", "cans", "pumpkin"]
const CARD := ["carton", "flats", "mattress"]
const PAD := {"mattress": 0.05, "carton": 0.02, "flats": 0.02}       # metres a padded thing gives before it moves
const ROUND := ["bin", "tyre", "propane"]
## What is not a plain box: (middle, half) of each of its boxes, as shares of half its size. Its back is at +Z.
const BITS := {
	"chair": [[Vector3(0, -0.46, 0), Vector3(0.95, 0.54, 0.95)], [Vector3(0, 0.54, 0.85), Vector3(0.95, 0.46, 0.15)]],
	"table": [[Vector3(0, 0.83, 0), Vector3(1, 0.17, 1)], [Vector3(-0.86, -0.17, 0), Vector3(0.07, 0.83, 0.90)], [Vector3(0.86, -0.17, 0), Vector3(0.07, 0.83, 0.90)]],
	"sofa": [[Vector3(0, -0.45, 0), Vector3(1, 0.55, 1)], [Vector3(0, 0.55, 0.66), Vector3(1, 0.45, 0.34)], [Vector3(-0.90, 0.25, 0), Vector3(0.10, 0.20, 1)], [Vector3(0.90, 0.25, 0), Vector3(0.10, 0.20, 1)]],
	"armchair": [[Vector3(0, -0.45, 0), Vector3(1, 0.55, 1)], [Vector3(0, 0.55, 0.66), Vector3(1, 0.45, 0.34)], [Vector3(-0.78, 0.25, 0), Vector3(0.22, 0.20, 1)], [Vector3(0.78, 0.25, 0), Vector3(0.22, 0.20, 1)]],
}
const G := 9.0
const ROLLS := 2.0                   # seconds a thing may roll about on top of a heap

var bodies: Array[Body] = []
var side := 1.0                      # half the width
var z0 := -1.0
var z1 := 1.0
var near := -INF                     # how far they may go, when that is less than the floor
var far := INF
var roof := INF                      # the top of the body behind a hopper that is filled from above, and where
var front := INF                     # that body begins: over the roof nothing goes further back than this
var back := -INF                     # the wall behind the plate of a side or front loader,
var deck := INF                      # and the top of that plate: what lies higher stays on it as it goes under
var grows := false                   # what was made to fit a cart gets its own size back
var rim := PackedVector2Array()      # (height, how far along z a thing may reach there), when the open side leans in
var floors := PackedFloat32Array()   # the height of the floor, evenly along z
var lip := -INF                      # the edge that what comes in from outside has to clear
var space: Node3D                    # whose space this is, for what slides out of a cart
var awake := false
var _n := Vector3.UP                 # the last touch: which way, how deep, how much of that gives, where the face is
var _over := 0.0
var _give := 0.0
var _face := 0.0
var pair := ""                      # the two of worst()


class Body:
	var node: Node3D
	var kind := ""
	var item: Dictionary
	var soft := false
	var card := false
	var pad := 0.0
	var tube := false
	var bits: Array = []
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
	var age := 0.0                   # seconds it has been lying about
	var home := Vector3.ZERO         # where it was when it last went anywhere, and how it was turned
	var level := Vector3.UP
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
	var from: Node3D                 # the cart or dumpster it still slides out of, and how far along that its mouth is
	var mouth := 0.0
	var at := Transform3D.IDENTITY   # its place in there
	var speed := 0.0
	var entering := false            # it is on its way in over the edge
	var rung := 99                   # how many things there are under it down to the floor; 99 when it hangs in the air
	var next := 99
	var air := 9                     # steps since something was under it
	var tight := 0.0                 # how far it still is inside another, this step
	var rolls := 0.0                 # for how long it has been rolling off the top of the heap
	var stuck := 0                   # steps in a row it has been well inside another
	var hooked := 0                  # steps it has been caught in something hollow
	var late := 0.0                  # for how long

	func reach(n: Vector3) -> float:
		return span(n, h)

	func span(n: Vector3, s: Vector3) -> float:
		var q := Vector3(n.dot(b.x) * s.x, n.dot(b.y) * s.y, n.dot(b.z) * s.z)
		if soft:
			return q.length()
		return absf(q.y) + sqrt(q.x * q.x + q.z * q.z) if tube else absf(q.x) + absf(q.y) + absf(q.z)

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
	q.pad = PAD.get(kind, 0.0)
	q.tube = kind in ROUND
	q.bits = BITS.get(kind, [])
	_measure(q, size)
	q.b = at.basis.orthonormalized()
	q.p = at.origin + q.b * q.off
	bodies.append(q)
	awake = true
	return q


static func _measure(q: Body, size: float) -> void:
	q.size = size
	var z := (TrashItem.KINDS[q.kind].size as Vector3) * 0.5 * size
	q.half = z * 0.98
	q.off = Vector3.ZERO
	if q.soft:
		q.half = z * Vector3(0.96, 0.96, 0.96)
		if q.kind in ["bag", "bag_white", "cans"]:
			# The knot on top is not part of the bag.
			q.half.y = z.y * 0.80
			q.off.y = -z.y * 0.19
	q.squash(q.k)
	q.r = maxf(q.half.x, maxf(q.half.y, q.half.z)) if q.soft else q.half.length()


func drop(q: Body) -> void:
	bodies.erase(q)
	# What lay on it or beside it comes down.
	for o in bodies:
		if o.asleep and o.p.distance_squared_to(q.p) < (o.r + q.r + 0.1) * (o.r + q.r + 0.1):
			o.asleep = false
			o.still = 0
	awake = not bodies.is_empty()


## Lets a thing go inside a cart or dumpster that hangs over the hopper: it slides along it to the mouth, `far` up its
## own Y, and falls from there.
func slide(q: Body, from: Node3D, far_: float) -> void:
	q.from = from
	q.mouth = far_
	q.at = from.global_transform.affine_inverse() * space.global_transform * Transform3D(q.b, q.p)
	q.at.basis = q.at.basis.orthonormalized()
	q.speed = 0.5
	q.touched = false


## One step along the cart. When all of it is past the mouth it aims for the hopper, as far off as it is.
func _sliding(q: Body, dt: float) -> void:
	if not is_instance_valid(q.from):
		q.from = null
		q.entering = true
		return
	var t := space.global_transform.affine_inverse() * q.from.global_transform
	var out := t.basis.y.normalized()
	q.speed = minf(4.0, q.speed + G * maxf(0.3, -out.y) * dt)
	q.at.origin.y += q.speed * dt
	q.p = t * q.at.origin
	q.b = (t.basis * q.at.basis).orthonormalized()
	q.v = out * q.speed
	# Out of a dumpster it drops as soon as its middle is well past the edge, out of a cart when all of it is.
	if q.at.origin.y - q.reach(out) * (0.25 if roof < INF and q.from is TrashDumpster else 1.0) > q.mouth:
		q.from = null
		aim(q)


## Gives it just the push that brings it in over the edge by its own size.
func aim(q: Body) -> void:
	q.entering = true
	q.late = 0.0
	var ex := q.reach(Vector3.RIGHT)
	var ez := q.reach(Vector3.BACK)
	var a := _near(q) + ez + 0.02
	var c := minf(edge(lip + 2.0 * q.reach(Vector3.UP)), far) - ez - 0.02
	var to := Vector2(clampf(q.p.x, -maxf(0.0, side - ex - 0.02), maxf(0.0, side - ex - 0.02)), clampf(q.p.z, a, c) if a < c else (a + c) / 2.0)
	var down := maxf(0.4, -q.v.y)
	var high := maxf(0.0, q.p.y - q.reach(Vector3.UP) - lip)
	var time := maxf(0.15, (sqrt(down * down + 2.0 * G * high) - down) / G)
	var v := (to - Vector2(q.p.x, q.p.z)) / time
	v = v.limit_length(4.0)
	q.v = Vector3(v.x, -down, v.y)


## Whether it is past the edge on some side, so that the edge holds it up and not the floor.
func _past(q: Body) -> bool:
	if q.p.z + q.reach(Vector3.BACK) > minf(edge(q.p.y + q.reach(Vector3.UP) * 0.8), far) + 0.01:
		return true
	return rim.is_empty() and (absf(q.p.x) + q.reach(Vector3.RIGHT) > side + 0.01 or q.p.z - q.reach(Vector3.BACK) < _near(q) - 0.01)


func _over_the_edge(q: Body, from: Vector3, dt: float) -> void:
	var ey := q.reach(Vector3.UP)
	# Over the body the roof holds it up, elsewhere the edge.
	var over := q.p.y > roof and q.p.z + q.reach(Vector3.BACK) > front
	var hold := roof + 0.02 if over else lip
	if q.p.y - ey < hold:
		q.p.y = move_toward(q.p.y, hold + ey, 0.12)
		q.lean += Vector3.UP
		q.next = 0
		q.lo = Vector2(-1, -1)
		q.hi = Vector2(1, 1)
	var a := _near(q)
	var c := minf(edge(q.p.y + ey * 0.8), far)
	var ex := minf(q.reach(Vector3.RIGHT), side)
	var ez := minf(q.reach(Vector3.BACK), (c - a) / 2.0)
	# It is on its way in, whatever it meets: nothing pushes it further out than it was.
	if absf(q.p.x) > side - ex and absf(q.p.x) > absf(from.x):
		q.p.x = from.x
	if (q.p.z > c - ez and q.p.z > from.z) or (q.p.z < a + ez and q.p.z < from.z):
		q.p.z = from.z
	var push := ((2.6 if over else 1.4) + q.late * 2.0) * dt
	q.p.x = move_toward(q.p.x, clampf(q.p.x, ex - side, side - ex), push)
	q.p.z = move_toward(q.p.z, clampf(q.p.z, a + ez, c - ez), push)


func wake() -> void:
	awake = not bodies.is_empty()
	for q in bodies:
		q.asleep = false
		q.still = 0


## The walls of the hopper have moved: what stands against them moves too.
func between(near_: float, far_: float) -> void:
	if absf(near_ - near) > 0.004 or absf(far_ - far) > 0.004:
		for q in bodies:
			if q.asleep and (q.p.z - q.r < near_ or q.p.z + q.r > far_):
				q.asleep = false
				q.still = 0
				awake = true
		near = near_
		far = far_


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
		q.next = 99
		q.tight = 0.0
		q.lo = Vector2(INF, INF)
		q.hi = Vector2(-INF, -INF)
		if q.from:
			_sliding(q, dt)
		elif not q.held:
			q.v.y -= G * dt
			q.p += q.v * dt
		# It was made to fit into the cart.
		if q.size < 1.0 and not q.from and grows:
			_measure(q, minf(1.0, q.size + dt * 2.5))
	var ys := PackedFloat32Array()
	var rs := PackedFloat32Array()
	ys.resize(n)
	rs.resize(n)
	for i in n:
		ys[i] = bodies[i].p.y
		rs[i] = bodies[i].r
	for i in n:
		var a := bodies[i]
		if a.asleep:
			continue
		var ya := ys[i]
		var ra := rs[i]
		var sinks := a.v.y < -0.2 and a.touched
		for j in n:
			if absf(ya - ys[j]) > ra + rs[j]:
				continue
			var c := bodies[j]
			# Two that move are looked at once.
			if j == i or (j < i and not c.asleep) or (a.from and c.from):
				continue
			var d := a.p - c.p
			var reach := ra + rs[j]
			if d.length_squared() > reach * reach:
				continue
			if sinks and c.asleep and d.y < 0.0:
				c.asleep = false
				c.still = 0
			_meet(a, c, d)
	var all := true
	for i in n:
		var q := bodies[i]
		if q.asleep:
			continue
		if q.from:
			all = false
			show(q)
			continue
		if q.entering:
			q.late += dt
			q.entering = _past(q) and q.late < 3.0
		if q.entering:
			_fit(q, side, (minf(edge(q.p.y), far) - _near(q)) / 2.0)
			_over_the_edge(q, was[i], dt)
			if q.lean != Vector3.ZERO:
				_turn(q, dt)
		else:
			# The longer it lies on something, the less it is shaken by what trembles round it.
			# What has nothing under it falls as it should.
			q.age = 0.0 if q.rung > 98 or q.tight > 0.024 else q.age + dt
			var calm := 1.0 - 0.85 * clampf((q.age - 0.7) / 1.5, 0.0, 1.0)
			if calm < 1.0:
				q.p = was[i] + (q.p - was[i]) * calm
			if not q.card and lip > -INF and rim.is_empty() and q.lean != Vector3.ZERO and not q.held and q.rolls < ROLLS and (q.age > 0.4 or q.rolls > 0.0) and q.tight < 0.024 and q.load_ < 1.0 and q.p.y + q.reach(Vector3.UP) > lip + 0.05:
				_roll(q, dt)
			# What the plate has too little room for turns upright, and does not lie down again meanwhile.
			if not _walls(q) and not _topple(q, dt):
				_turn(q, dt * calm)
			_inside_walls(q)
		var went := q.p - was[i]
		var v := went / dt
		# A push apart is not a throw: it only takes from how fast it was going.
		q.v = Vector3(_least(q.v.x, v.x), _least(q.v.y, v.y), _least(q.v.z, v.z)).limit_length(6.0)
		# One that trembles lets go for a step now and then: only a few of them in a row are a fall.
		q.stuck = q.stuck + 1 if q.tight > 0.024 else maxi(0, q.stuck - 4)
		q.air = 0 if q.next < 14 else q.air + 1
		if q.air == 0 or q.air > 3:
			q.rung = q.next if q.next < 14 else 99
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
		# It trembles a little on what holds it: what counts is whether it has gone anywhere.
		if q.p.distance_squared_to(q.home) < 0.0001 and q.b.y.dot(q.level) > 0.9994 and q.rung < 99 and q.tight < 0.03:
			q.still += 1
			if q.still > 18 and not q.held:
				q.asleep = true
				q.v = Vector3.ZERO
		else:
			q.still = 0
			q.home = q.p
			q.level = q.b.y
		all = all and q.asleep
		show(q)
	# A heap that will not quite lie still is let be after a while, by the caller.
	awake = not all


static func _least(a: float, b: float) -> float:
	return 0.0 if a * b <= 0.0 else (a if absf(a) < absf(b) else b)


## How far the span between two of them is used up, along the way out that is the shortest. False when they are apart.
func _touch(a: Body, pa: Vector3, ha: Vector3, c: Body, pc: Vector3, hc: Vector3) -> bool:
	var d := pa - pc
	if a.soft and c.soft:
		var l := d.length()
		_n = d / l if l > 0.001 else Vector3(0.1, 0.99, 0)
		var ra := a.span(_n, ha)
		var rc := c.span(_n, hc)
		_over = ra + rc - l
		_give = (ra + rc) * 0.13
		_face = pc.dot(_n) + rc - _over * rc / (ra + rc)
		return _over > 0.0
	if a.soft or c.soft:
		var s := a if a.soft else c
		var hs := ha if a.soft else hc
		var o := c if a.soft else a
		var ho := hc if a.soft else ha
		var po := pc if a.soft else pa
		var q := (d if a.soft else -d) * o.b
		var at := q.clamp(-ho, ho)
		if o.tube:
			var w := Vector2(q.x, q.z).limit_length(ho.x)
			at.x = w.x
			at.z = w.y
		var l := q.distance_to(at)
		var m: Vector3
		if l > 0.001:
			m = o.b * ((q - at) / l)
			_over = s.span(m, hs) - l
		else:
			# Its middle is inside the box: out by the nearest side.
			var gap := ho - q.abs()
			var axis := gap.min_axis_index()
			m = o.b[axis] * (1.0 if q[axis] >= 0.0 else -1.0)
			at[axis] = ho[axis] * (1.0 if q[axis] >= 0.0 else -1.0)
			_over = s.span(m, hs) + gap[axis]
		_give = s.span(m, hs) * (0.16 + 0.14 * clampf(s.load_ / 45.0, 0.0, 1.0))       # a loaded bag is pressed flatter
		_face = (po + o.b * at).dot(m)
		_n = m if a.soft else -m
		return _over > 0.0
	var best := INF
	for t in 8:
		var x: Vector3
		if t < 6:
			var o := a if t < 3 else c
			if o.tube and t % 3 != 1:
				continue
			x = o.b[t % 3]
		else:
			# A round thing has no side of its own: the one that faces the other.
			var o := a if t == 6 else c
			if not o.tube:
				continue
			x = d - o.b.y * d.dot(o.b.y)
			if x.length_squared() < 0.0001:
				continue
			x = x.normalized()
		var s := d.dot(x)
		var o_ := a.span(x, ha) + c.span(x, hc) - absf(s)
		if o_ <= 0.0:
			return false
		# Rather on top of each other than side by side, when it is close.
		var w := o_ * (1.0 - 0.35 * absf(x.y))
		if w < best:
			best = w
			_n = x if s >= 0.0 else -x
			_over = o_
	_give = 0.004 + minf(a.pad + c.pad, 0.08)
	# The one that gives takes the shape of the one that does not.
	_face = pc.dot(_n) + c.span(_n, hc) - _over * (0.5 if a.card == c.card else (0.0 if a.card else 1.0))
	return true


## The same for two that may be made of several boxes: the deepest touch.
func _deepest(a: Body, c: Body) -> bool:
	if a.bits.is_empty() and c.bits.is_empty():
		return _touch(a, a.p, a.h, c, c.p, c.h)
	var n := Vector3.ZERO
	var over := 0.0
	var give := 0.0
	var face := 0.0
	for i in maxi(1, a.bits.size()):
		var pa := a.p
		var ha := a.h
		if not a.bits.is_empty():
			pa += a.b * ((a.bits[i][0] as Vector3) * a.h)
			ha *= a.bits[i][1] as Vector3
		for j in maxi(1, c.bits.size()):
			var pc := c.p
			var hc := c.h
			if not c.bits.is_empty():
				pc += c.b * ((c.bits[j][0] as Vector3) * c.h)
				hc *= c.bits[j][1] as Vector3
			if _touch(a, pa, ha, c, pc, hc) and _over > over:
				n = _n
				over = _over
				give = _give
				face = _face
	_n = n
	_over = over
	_give = give
	_face = face
	return over > 0.0


## Two of them touch: pushes them apart, and remembers the face between them.
func _meet(a: Body, c: Body, d: Vector3) -> void:
	if not _deepest(a, c):
		return
	var n := _n
	var over := _over
	var give := _give
	if (a.soft and c.soft) or a.soft or (a.card and not c.soft):
		_flat(a, n, _face, over)
	if (a.soft and c.soft) or c.soft or (c.card and not a.soft):
		_flat(c, -n, -_face, over)
	if n.y > 0.35:
		c.press += (a.m + a.load_) * n.y
		a.lean += n
		_prop(a, c)
	elif n.y < -0.35:
		a.press -= (c.m + c.load_) * n.y
		c.lean -= n
		_prop(c, a)
	else:
		# Two that have come to a stop side by side are jammed between the walls: the one holds the other.
		if a.v.length_squared() < 0.04:
			a.next = mini(a.next, c.rung + 1)
		if c.v.length_squared() < 0.04:
			c.next = mini(c.next, a.rung + 1)
	var out := over - give
	if out <= 0.0:
		return
	a.tight = maxf(a.tight, out)
	c.tight = maxf(c.tight, out)
	if out > 0.03 and not (a.bits.is_empty() and c.bits.is_empty()) and not a.from and not c.from:
		# Legs hooked through each other do not come apart by themselves: from then on it is as if they were solid.
		a.hooked += 1
		c.hooked += 1
		if a.hooked > 24 and not a.bits.is_empty():
			a.bits = []
		if c.hooked > 24 and not c.bits.is_empty():
			c.bits = []
	out = minf(out, 0.10) * 0.75
	var fast_a := a.held or a.from != null
	var fast_c := c.held or c.from != null
	var wa := 0.0 if fast_a and not fast_c else c.m / (a.m + c.m)
	if fast_c and not fast_a:
		wa = 1.0
	# What lies under holds; what is on top moves.
	if n.y > 0.5 and not fast_a and c.rung < 99:
		wa = maxf(wa, 0.8)
	elif n.y < -0.5 and not fast_c and a.rung < 99:
		wa = minf(wa, 0.2)
	if a.asleep or c.asleep:
		if out < 0.014:
			# What sleeps is not woken by a touch: the other makes room.
			if n.y > -0.2 if c.asleep else n.y < 0.2:
				wa = 1.0 if c.asleep else 0.0
			else:
				return
		if a.asleep and wa < 1.0:
			a.asleep = false
			a.still = 0
		if c.asleep and wa < 1.0:
			c.asleep = false
			c.still = 0
	if out > 0.018 and (a.stuck > 60 or c.stuck > 60):
		# It does not come apart by itself: the upper one is worked up out of the other.
		var u := a if d.y >= 0.0 else c
		if not u.held and not u.from and not u.asleep:
			u.p.y += 0.012 if maxi(a.stuck, c.stuck) < 240 else 0.03
	elif over > 0.06 and absf(n.y) < 0.7:
		# Wedged between the walls: the upper one gives way upward.
		var u := a if d.y >= 0.0 else c
		var o := c if d.y >= 0.0 else a
		if not u.held and not u.from and o.rung < 99:
			u.p.y += 0.008
			u.turned = true
	if not a.asleep and not a.from:
		a.p += n * out * wa
	if not c.asleep and not c.from:
		c.p -= n * out * (1.0 - wa)


## `under` holds `q` up: remembers on which side of its middle.
static func _prop(q: Body, under: Body) -> void:
	var x := under.reach(Vector3.RIGHT)
	var z := under.reach(Vector3.BACK)
	q.lo = q.lo.min(Vector2(under.p.x - x - q.p.x, under.p.z - z - q.p.z))
	q.hi = q.hi.max(Vector2(under.p.x + x - q.p.x, under.p.z + z - q.p.z))
	q.next = mini(q.next, under.rung + 1)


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


func _walls(q: Body) -> bool:
	var a := _near(q)
	var c := minf(edge(q.p.y + q.reach(Vector3.UP) * 0.8), far)
	var turns := _fit(q, side, (c - a) / 2.0)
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
	if q.p.y > deck and q.p.z < near:
		stand = maxf(stand, deck)
	if q.p.y - ey < stand:
		q.p.y = q.p.y + minf(stand + ey - q.p.y, 0.12) * 0.8
		var slope := (y1 - y0) / (2.0 * e)
		q.lean += Vector3(0, 1, -slope).normalized() * 2.0
		q.next = 0
		q.lo = Vector2(-1, -1)
		q.hi = Vector2(1, 1)
		if not q.held:
			q.p.z -= slope * 0.0022
	return turns


## A bookcase that stands on end on top of a full hopper falls over, across the truck, where there is room for its length.
func _topple(q: Body, dt: float) -> bool:
	if q.soft or q.card or q.tube or q.held or lip == -INF or not rim.is_empty() or q.lean == Vector3.ZERO or q.rolls >= ROLLS or q.load_ >= 1.0 or q.p.y + q.reach(Vector3.UP) < lip + 0.20:
		return false
	var l := q.half.max_axis_index()
	var along: Vector3 = q.b[l]
	if absf(along.y) < 0.35 or q.half[l] > side * 0.95:
		return false
	if along.y < 0.0:
		along = -along
	# To the side it leans to already, or else to the middle.
	var to := Vector3(signf(along.x) if absf(along.x) > 0.05 else (-1.0 if q.p.x > 0.0 else 1.0), 0, 0)
	q.b = (Basis(along.cross(to).normalized(), dt * 1.8) * q.b).orthonormalized()
	q.turned = true
	q.rolls += dt
	q.age = 0.0
	q.still = 0
	return true


## What comes to lie on top of the heap, higher than the edge of an open hopper, slides off to where there is still room
## beside it: a bag rolls down, and a dresser does not balance on a chair on a washing machine. When the heap is as high
## all round, it stays.
func _roll(q: Body, dt: float) -> void:
	var under := q.p.y - q.reach(Vector3.UP)
	var ex := q.reach(Vector3.RIGHT) * 0.9
	var ez := q.reach(Vector3.BACK) * 0.9
	var least := under - 0.12
	var way := Vector3.ZERO
	for t in 16:
		var d := Vector3(cos(t * PI / 4.0), 0, sin(t * PI / 4.0))
		var at := q.p + d * (0.45 if t < 8 else 0.90)
		if absf(at.x) > side - ex or at.z < _near(q) + ez or at.z > minf(edge(q.p.y), far) - ez:
			continue
		var h := low(at.z)
		for o in bodies:
			if o != q and o.from == null and not o.entering and Vector2(o.p.x - at.x, o.p.z - at.z).length() < o.r * 0.6 + q.r * 0.3:
				h = maxf(h, o.p.y + o.reach(Vector3.UP))
		if h < least:
			least = h
			way = d
	if way != Vector3.ZERO:
		q.rolls += dt
		q.age = 0.0
		q.still = 0
		q.p += way * minf(0.8, 0.2 + q.rolls * 1.5) * dt


## Turning over must not put a corner through a wall.
func _inside_walls(q: Body) -> void:
	var give := 0.90 if q.soft else 1.0
	var room := maxf(0.0, side - q.reach(Vector3.RIGHT) * give)
	q.p.x = move_toward(q.p.x, clampf(q.p.x, -room, room), 0.12)
	var ez := q.reach(Vector3.BACK)
	var c := minf(edge(q.p.y + q.reach(Vector3.UP) * 0.8), far)
	if q.p.z > c - ez and c - _near(q) > ez * 2.0:
		q.p.z = move_toward(q.p.z, c - ez, 0.12)


func _near(q: Body) -> float:
	return maxf(z0, near if q.p.y < deck else back)


## How far out a thing may reach at a height.
func edge(y: float) -> float:
	if rim.is_empty():
		return front if y > roof else z1
	for i in range(1, rim.size()):
		if y < rim[i].x:
			var u := rim[i - 1]
			var v := rim[i]
			return lerpf(u.y, v.y, clampf((y - u.x) / (v.x - u.x), 0.0, 1.0))
	return rim[-1].y


## What is too long for where it is turns, a little every step, until it goes between the walls.
## Says whether it is to go on with that and not lie down.
func _fit(q: Body, x: float, z: float) -> bool:
	var out := _too_wide(q, q.b, x, z)
	if out <= 0.0:
		return false
	# One that lies flat along the truck is a little longer at first when it begins to turn, so it looks ahead. That is
	# for the plate of the side and front loaders, which presses straight against the waste.
	var plate := rim.is_empty() and far < INF
	for ahead: float in ([0.6, 0.09] if plate else [0.09]):
		var least := out
		var best := Vector3.ZERO
		# One that leans already may get no narrower about any axis of the truck, but it does about one of its own.
		for t in (12 if ahead > 0.5 else 6):
			if t == 6 and best != Vector3.ZERO:
				break
			var axis: Vector3 = ([Vector3.UP, Vector3.RIGHT, Vector3.BACK][t >> 1] if t < 6 else q.b[(t - 6) >> 1].normalized()) * (1.0 if t & 1 else -1.0)
			var o := _too_wide(q, Basis(axis, ahead) * q.b, x, z)
			if o < least - 0.0001:
				least = o
				best = axis
		if best != Vector3.ZERO:
			q.b = (Basis(best, 0.09) * q.b).orthonormalized()
			q.turned = true
			return plate
	return false


static func _too_wide(q: Body, b: Basis, x: float, z: float) -> float:
	var was := q.b
	q.b = b
	var o := maxf(0.0, q.reach(Vector3.RIGHT) - x) + maxf(0.0, q.reach(Vector3.BACK) - z)
	q.b = was
	return o


## How far a thing is outside of the walls or the lip, or under the floor: for the tests.
func outside(q: Body) -> float:
	if q.from:
		return 0.0
	if q.entering and _past(q):
		return lip - (q.p.y - q.reach(Vector3.UP) * (0.90 if q.soft else 1.0))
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



## The first thing that lies still with nothing under it down to the floor, or "". For the tests.
func hanging() -> String:
	for q in bodies:
		if q.asleep and q.rung > 98 and not q.held:
			return "%s at %s, lean %s, still %d" % [q.kind, q.p, q.lean, q.still]
	return ""

## The most any two of them are inside each other, in metres, once what gives has given: for the tests.
func worst() -> float:
	pair = ""
	var most := 0.0
	for i in bodies.size():
		for j in range(i + 1, bodies.size()):
			var a := bodies[i]
			var c := bodies[j]
			var d := a.p - c.p
			if d.length() > a.r + c.r or a.from or c.from:
				continue
			var o := _inside(a, c)
			if o > most:
				most = o
				pair = "a %s at %s %s and a %s at %s %s" % [a.kind, a.p, a.b.get_euler(), c.kind, c.p, c.b.get_euler()]
	return most


func _inside(a: Body, c: Body) -> float:
	if not _deepest(a, c):
		return 0.0
	return _over - _give if a.soft or c.soft or a.pad + c.pad > 0.0 else _over


## Lays things in a box, one over the other, as children of `on`: the first at the bottom. They come to rest as it is
## stepped, a few steps a frame.
func stow(on: Node3D, things: Array, number: int, high := 0.8) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = number
	var y := floors[0]
	for i in things.size():
		var k: String = things[i][0]
		var z: Vector3 = TrashItem.KINDS[k].size
		# It stands on end or lies flat, whichever leaves it larger; what still does not go in is made smaller.
		var by := [0, 1, 2]
		by.sort_custom(func(p: int, q: int) -> bool: return z[p] < z[q])
		var small := minf(side * 2.0, z1 - z0) * 0.94
		var large := maxf(side * 2.0, z1 - z0) * 0.94
		var up := minf(small / z[by[0]], minf(large / z[by[1]], high / z[by[2]]))
		var flat := minf(small / z[by[1]], large / z[by[2]])
		var fit := minf(1.0, maxf(up, flat))
		var stands := up > flat and fit < 1.0 or flat < 1.0
		var n := MeshInstance3D.new()
		n.mesh = TrashItem.shape(k, number + i)
		n.material_override = material()
		n.set_meta("seed", number + i)
		n.visibility_range_end = 30.0
		n.set_instance_shader_parameter("dirt", 0.3)
		on.add_child(n)
		var turn := Basis.from_euler(Vector3(r.randf_range(-0.7, 0.7), r.randf() * TAU, r.randf_range(-0.7, 0.7)))
		if z[by[2]] * fit > small * 0.9:
			# Its longest side goes up or along the longer wall, the thinnest across what is left.
			var e: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			var along := Vector3.RIGHT if side * 2.0 > z1 - z0 else Vector3.BACK
			var across := Vector3.BACK if along == Vector3.RIGHT else Vector3.RIGHT
			e[by[2]] = Vector3.UP if stands else along
			e[by[1]] = along if stands else across
			e[by[0]] = across if stands else Vector3.UP
			turn = Basis(e[0], e[1], e[2])
			if turn.determinant() < 0.0:
				turn.x = -turn.x
		var ext := Vector3(absf(turn.x.x) * z.x + absf(turn.y.x) * z.y + absf(turn.z.x) * z.z, absf(turn.x.y) * z.x + absf(turn.y.y) * z.y + absf(turn.z.y) * z.z, absf(turn.x.z) * z.x + absf(turn.y.z) * z.y + absf(turn.z.z) * z.z) * fit
		var room := Vector2(maxf(0.0, side - ext.x * 0.5), maxf(0.0, z1 - ext.z * 0.5))
		y += ext.y * 0.5
		add(n, k, things[i][1], Transform3D(turn, Vector3(r.randf_range(-1, 1) * room.x, y, r.randf_range(-1, 1) * room.y)), fit)
		if side < 0.6 or i % 3 == 2:
			y += ext.y * 0.5
		else:
			y -= ext.y * 0.5


static var _mat: ShaderMaterial


## For things in a cart or a dumpster: they have flat faces, but no plates and no trough.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/dpw_pile.gdshader")
	return _mat
