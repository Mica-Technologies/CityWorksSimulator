class_name TrashCloseup
## What the sanitation crew has its hands on all day, as it looks from an arm's length: the carts, the steel dumpsters, and
## what is bolted on the back of a truck. Each is one draw and has a simpler version from farther off. Places and sizes
## that the work goes by are given by TrashCart, TrashDumpster and TrashModels.

const INK := "#101113:0.6:0.0:0.3"
const PAPER := "#dedcd2:0.5:0.0:0.7"
const STAMP := "#c9cbc6:0.55:0.0:0.5"     # white foil pressed into plastic
const ZINC := "#9da2a4:0.40:0.7:0.8"
const POLY := "#17181a:0.62:0.0:0.8"      # a black lid
const FACE_X := Basis(Vector3.UP, -PI / 2.0)      # turns what faces -Z so that it faces +X
const FACE_BACK := Basis(Vector3.UP, PI)          # and +Z
const FACE_UP := Basis(Vector3.RIGHT, PI / 2.0)   # and up, to be read from -Z

static var _made := {}               # key -> mesh, or an array of them


## Made once, by name: see Show, which sends the names to other players and not the shapes.
static func mesh(key: String) -> ArrayMesh:
	if not _made.has(key):
		var a := key.split(":")
		var s := FineSolid.new()
		match a[0]:
			"cart" when a.size() == 4 and TrashCart.KINDS.has(a[1]) and TrashCart.PAINT.has(a[2]) and a[3] in ["body", "lid"]:
				if a[3] == "body":
					_cart(s, TrashCart.KINDS[a[1]], TrashCart.PAINT[a[2]])
				else:
					_cart_lid(s, TrashCart.KINDS[a[1]], TrashCart.PAINT[a[2]], a[2])
			"dumpster" when a.size() == 3 and TrashDumpster.YARDS.has(int(a[1])) and int(a[2]) in range(TrashDumpster.PAINT.size()):
				_dumpster(s, int(a[1]), TrashDumpster.PAINT[int(a[2])])
			"dumplid" when a.size() == 2 and TrashDumpster.YARDS.has(int(a[1])):
				_dumpster_lid(s, int(a[1]))
			"wheel" when a.size() == 2 and a[1] in ["front", "twin"]:
				_wheel(s, a[1] == "twin")
			"steering":
				_steering(s)
			"box" when a.size() == 2 and a[1] in ["rear", "side", "front"]:
				_box_words(s, a[1])
			_:
				return null
		_made[key] = s.whole()
	return _made[key]


## A skin through rings of points that belong together, smooth where it bends gently and sharp where it doesn't.
static func loft(s: Solid, rings: Array, what: String, inside := false) -> void:
	s.use(what)
	var m: int = (rings[0] as Array).size()
	var norm := func(i: int, k: int) -> Vector3:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var round_ := ((a[(k + 1) % m] as Vector3) - (a[(k + m - 1) % m] as Vector3)) + ((b[(k + 1) % m] as Vector3) - (b[(k + m - 1) % m] as Vector3))
		return round_.cross((b[k] as Vector3) - (a[k] as Vector3)).normalized()
	# Which way is out: the first ring says so.
	var mid := Vector3.ZERO
	for p: Vector3 in rings[0]:
		mid += p / m
	var all := []
	for i in rings.size() - 1:
		var l := []
		for k in m:
			l.append(norm.call(i, k))
		all.append(l)
	var flip := 0.0
	var tall := []
	for i in all.size():
		tall.append((rings[i][0] as Vector3).distance_to(rings[i + 1][0]) + 0.0001)
	for i in all.size():
		for k in m:
			var c := Vector3.ZERO
			c = (rings[i][k] as Vector3) - mid
			flip += (all[i][k] as Vector3).dot(Vector3(c.x, 0, c.z))
	var way := (1.0 if flip > 0.0 else -1.0) * (-1.0 if inside else 1.0)
	for i in all.size():
		for k in m:
			var j := (k + 1) % m
			var ns := []
			for q: Array in [[k, 0], [j, 0], [j, 1], [k, 1]]:
				var n: Vector3 = all[i][q[0]]
				var o := i - 1 if q[1] == 0 else i + 1
				if o >= 0 and o < all.size() and n.dot(all[o][q[0]]) > 0.72:
					# The longer of the two gives more: a small step must not shade the whole wall beside it.
					n = (n * tall[i] + (all[o][q[0]] as Vector3) * float(tall[o])).normalized()
				ns.append(n * way)
			s.quad4([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], ns)


## A rounded box seen from above: half its width and depth, the round of its corners, `n` points on each and `mid` between.
static func ring(w: float, d: float, y: float, r: float, n := 5, mid := 2, warp := Callable()) -> Array:
	var out := []
	for q: Array in [[1.0, 1.0, 0.0], [-1.0, 1.0, 0.25], [-1.0, -1.0, 0.5], [1.0, -1.0, 0.75]]:
		var c := Vector2(float(q[0]) * (w - r), float(q[1]) * (d - r))
		for i in n:
			var a := TAU * (float(q[2]) + 0.25 * i / (n - 1))
			out.append(Vector3(c.x + cos(a) * r, y, c.y + sin(a) * r))
	if mid > 0:
		var more := []
		for i in out.size():
			more.append(out[i])
			if i % n == n - 1:
				for e in mid:
					more.append((out[i] as Vector3).lerp(out[(i + 1) % out.size()], (e + 1.0) / (mid + 1.0)))
		out = more
	return out.map(warp) if warp.is_valid() else out


## Letters on something that faces another way than -Z.
static func say(s: FineSolid, p: Vector3, face: Basis, what: String, t: String, cap: float, most := 0.0) -> void:
	var was := s.at
	s.at = was * Transform3D(face, p)
	s.text(what, t, cap, Vector3.ZERO, most)
	s.at = was


static func sign_(s: FineSolid, p: Vector3, face: Basis, half: Vector2, what: String, rows: Array) -> void:
	var was := s.at
	var lv := s.level
	s.at = was * Transform3D(face, p)
	s.level = FineSolid.NEAR
	s.label(Vector3.ZERO, half, what, rows)
	s.level = lv
	s.at = was


# ---------------------------------------------------------------- the cart

## Half its width and depth at a height from 0 to 1.
static func wall(d: Dictionary, t: float) -> Vector2:
	var k := lerpf(0.80, 0.965, clampf(t, 0.0, 1.0))
	return Vector2(float(d.w) * k, float(d.d) * k)


static func _cart(s: FineSolid, d: Dictionary, col: String) -> void:
	var w: float = d.w
	var dd: float = d.d
	var h: float = d.h
	var in_ := col.replace(":0:0.8", ":0:0.95")
	# The wall goes in round the wheels at the back, and has a flat for the gripper's belts below the rim.
	var well := func(p: Vector3) -> Vector3:
		return Vector3(clampf(p.x, -w * 0.625, w * 0.625), p.y, p.z) if p.z > dd * 0.38 and p.y < 0.256 else p
	var rise := func(y: float, out := 0.0, r := 0.075, n := 5, mid := 2) -> Array:
		var q := wall(d, y / h)
		return ring(q.x + out, q.y + out, y, r, n, mid, well)
	var foot := wall(d, 0.0)
	s.level = FineSolid.NEAR
	loft(s, [ring(foot.x - 0.035, foot.y - 0.035, 0.050, 0.05, 5, 2, well), ring(foot.x - 0.010, foot.y - 0.010, 0.056, 0.065, 5, 2, well), rise.call(0.080), rise.call(0.16), rise.call(0.250), rise.call(0.262), rise.call(0.300), rise.call(h * 0.46), rise.call(h * 0.475, 0.006), rise.call(h * 0.665, 0.006), rise.call(h * 0.68), rise.call(h - 0.105)], col)
	# The rim: a collar turned over outward, with a bead.
	loft(s, [rise.call(h - 0.105), rise.call(h - 0.100, 0.016), rise.call(h - 0.092, 0.021), rise.call(h - 0.030, 0.021), rise.call(h - 0.010, 0.017), rise.call(h - 0.002, 0.006), rise.call(h - 0.002, -0.006), rise.call(h - 0.012, -0.016)], col)
	loft(s, [rise.call(h - 0.012, -0.016), rise.call(h * 0.5, -0.014), rise.call(0.31, -0.014), rise.call(0.25, -0.014), rise.call(0.075, -0.018)], in_, true)
	s.use(in_)
	_floor(s, rise.call(0.075, -0.018))
	s.use(col)
	_floor(s, ring(foot.x - 0.035, foot.y - 0.035, 0.050, 0.05, 5, 2, well), -1.0)
	# From farther off: four plain walls with their corners cut, and the collar.
	s.level = FineSolid.FAR
	loft(s, [rise.call(0.055, 0.0, 0.06, 2, 0), rise.call(h - 0.10, 0.0, 0.06, 2, 0), rise.call(h - 0.09, 0.019, 0.06, 2, 0), rise.call(h, 0.012, 0.06, 2, 0), rise.call(h, -0.014, 0.06, 2, 0)], col)
	loft(s, [rise.call(h, -0.014, 0.06, 2, 0), rise.call(0.10, -0.016, 0.06, 2, 0)], in_, true)
	_floor(s, rise.call(0.10, -0.016, 0.06, 2, 0))
	s.level = FineSolid.NEAR
	var lean := atan2(dd * 0.165, h)     # of the front, and the like of the sides
	var front := func(y: float, out := 0.0) -> float: return -wall(d, y / h).y - out
	# Ribs that keep the front stiff, and under the collar on the sides.
	for x: float in [-0.46, 0.0, 0.46]:
		s.box(Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(x * w, h * 0.27, front.call(h * 0.27, 0.001))), Vector3(0.011, h * 0.155, 0.009), col, 0.008)
	for e: float in [-1.0, 1.0]:
		for z: float in [-0.5, -0.17, 0.17, 0.5]:
			s.box(Transform3D(Basis(Vector3.BACK, -e * atan2(w * 0.165, h)), Vector3(e * wall(d, 0.84).x, h * 0.835, z * dd)), Vector3(0.013, 0.045, 0.006), col, 0.005)
	# The steel bar a tipper catches, in two lugs with a gusset, over a hollow.
	var by := h * 0.735
	s.level = FineSolid.ALL
	s.rod(Vector3(-w * 0.60, by, front.call(by, 0.030)), Vector3(w * 0.60, by, front.call(by, 0.030)), 0.0125, ZINC, 9)
	s.level = FineSolid.NEAR
	for e: float in [-1.0, 1.0]:
		var x := e * w * 0.60
		RigBodies.hull(s, [Vector2(front.call(by, 0.052), by - 0.020), Vector2(front.call(by, 0.052), by + 0.020), Vector2(front.call(by + 0.055, -0.004), by + 0.055), Vector2(front.call(by - 0.055, -0.004), by - 0.055)], x - 0.016, x + 0.016, col, 0.010, 0.003)
	# The label with its number's place, and a tag that a truck can read.
	s.box(Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(0, h * 0.585, front.call(h * 0.585, 0.0065))), Vector3(w * 0.62, 0.048, 0.0012), col, 0.001)
	s.turned(Vector3(w * 0.42, h * 0.895, front.call(h * 0.895, 0.020)), Vector3.FORWARD, [Vector2(0.017, 0.0), Vector2(0.016, 0.003), Vector2(0.0, 0.004)], "#26282a:0.5:0:0.4", 14)
	var was := s.at
	s.at = Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(0, h * 0.655, front.call(h * 0.655, 0.0075)))
	s.text(STAMP, "THIS SIDE TO THE STREET", 0.013, Vector3.ZERO, w * 1.15)
	s.at = Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(-w * 0.30, h * 0.895, front.call(h * 0.895, 0.0215)))
	s.text(STAMP, "%d GAL" % (96 if h > 1.0 else 64), 0.016, Vector3.ZERO)
	s.at = was
	# The handle: a bar between two cheeks that grow out of the collar, with the lid's hinges round it.
	s.level = FineSolid.ALL
	var hy := h - 0.018
	var hz := dd + 0.045
	s.rod(Vector3(-w * 0.80, hy, hz), Vector3(w * 0.80, hy, hz), 0.0145, col, 10)
	s.level = FineSolid.NEAR
	for x: float in [-0.80, -0.30, 0.30, 0.80]:
		RigBodies.hull(s, [Vector2(dd * 0.95, h - 0.090), Vector2(dd * 0.97, h - 0.008), Vector2(hz + 0.010, h - 0.002), Vector2(hz + 0.018, hy - 0.012), Vector2(hz - 0.006, hy - 0.030)], x * w - 0.011, x * w + 0.011, col, 0.012, 0.003)
	for i in 5:
		for e: float in [-1.0, 1.0]:
			s.turned(Vector3(e * w * 0.55 + (i - 2) * 0.017, hy, hz), Vector3.RIGHT, [Vector2(0.0145, -0.005), Vector2(0.0162, 0.0), Vector2(0.0145, 0.005)], col, 10)
	# The axle in its hollows, and the wheels: a tread, five spokes, a cap.
	var ax := Vector3(0, 0.125, dd * 0.80)
	s.level = FineSolid.ALL
	s.rod(ax - Vector3(w * 0.90, 0, 0), ax + Vector3(w * 0.90, 0, 0), 0.0095, ZINC, 8)
	for e: float in [-1.0, 1.0]:
		var at := ax + Vector3(e * w * 0.80, 0, 0)
		var out := Vector3.RIGHT * e
		s.level = FineSolid.NEAR
		s.turned(at, out, [Vector2(0.088, -0.026), Vector2(0.104, -0.031), Vector2(0.119, -0.028), Vector2(0.125, -0.014), Vector2(0.125, 0.014), Vector2(0.119, 0.028), Vector2(0.104, 0.031), Vector2(0.088, 0.026)], "rubber", 26)
		s.turned(at, out, [Vector2(0.090, 0.026), Vector2(0.083, 0.024), Vector2(0.078, 0.004), Vector2(0.030, 0.008), Vector2(0.027, 0.026), Vector2(0.021, 0.031), Vector2(0.0, 0.033)], POLY, 22)
		s.turned(at, out, [Vector2(0.0, -0.020), Vector2(0.088, -0.020), Vector2(0.090, -0.026)], POLY, 18)
		for i in 5:
			var a := TAU * i / 5.0
			s.box(Transform3D(Basis(Vector3.RIGHT, a), at + out * 0.012 + Vector3(0, cos(a) * 0.054, sin(a) * 0.054)), Vector3(0.010, 0.029, 0.007), POLY, 0.004)
		s.turned(at + out * 0.033, out, [Vector2(0.011, 0.0), Vector2(0.010, 0.004), Vector2(0.0, 0.006)], ZINC, 10)
		s.level = FineSolid.FAR
		s.turned(at, out, [Vector2(0.0, -0.028), Vector2(0.119, -0.028), Vector2(0.119, 0.028), Vector2(0.0, 0.028)], "rubber", 10, true)
	s.level = FineSolid.ALL


static func _floor(s: Solid, l: Array, up := 1.0) -> void:
	var mid := Vector3.ZERO
	for p: Vector3 in l:
		mid += p / l.size()
	for i in l.size():
		s.tri(mid, l[i], l[(i + 1) % l.size()], Vector3.UP * up, Vector3.UP * up, Vector3.UP * up)


## The lid about its hinge at the handle: a crowned top that reaches over the collar all round, and a lip to lift it by.
static func _cart_lid(s: FineSolid, d: Dictionary, col: String, stream: String) -> void:
	var w: float = d.w
	var dd: float = d.d
	# The collar's outside, seen from the hinge.
	var q := wall(d, 1.0) + Vector2(0.030, 0.030)
	var mid := -dd - 0.015
	var put := func(e: Array) -> Array:      # [how far in, height]
		return ring(q.x - float(e[0]), q.y - float(e[0]), float(e[1]), maxf(0.02, 0.085 - float(e[0]) * 0.6), 5, 3).map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0, mid))
	var line := [[0.001, -0.040], [0.0, -0.036], [0.0, 0.006], [0.006, 0.018], [0.020, 0.025], [0.060, 0.032], [0.075, 0.040], [0.17, 0.052], [0.29, 0.056]]
	s.level = FineSolid.NEAR
	loft(s, line.map(put), col)
	s.use(col)
	_floor(s, put.call(line[-1]))
	loft(s, [[0.006, -0.040], [0.012, 0.004], [0.030, 0.014], [0.17, 0.042], [0.29, 0.046]].map(put), col, true)
	_floor(s, put.call([0.29, 0.046]), -1.0)
	loft(s, [[0.001, -0.040], [0.006, -0.040]].map(put), col)
	s.level = FineSolid.FAR
	var few := func(e: Array) -> Array: return ring(q.x - float(e[0]), q.y - float(e[0]), float(e[1]), 0.06, 2, 0).map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0, mid))
	loft(s, [few.call([0.0, -0.040]), few.call([0.0, 0.015]), few.call([0.16, 0.052])], col)
	s.use(col)
	_floor(s, few.call([0.16, 0.052]))
	_floor(s, few.call([0.0, -0.030]), -1.0)
	s.level = FineSolid.NEAR
	# The lip in front, two ridges, and the hinges that go round the handle.
	RigBodies.hull(s, [Vector2(mid - q.y - 0.034, -0.012), Vector2(mid - q.y - 0.034, 0.000), Vector2(mid - q.y + 0.006, 0.016), Vector2(mid - q.y + 0.006, -0.010)], -w * 0.42, w * 0.42, col, 0.006, 0.004)
	for x: float in [-0.52, 0.52]:
		s.tube([Vector3(x * w, 0.034, mid - q.y * 0.80), Vector3(x * w, 0.050, mid - q.y * 0.55), Vector3(x * w, 0.053, mid + q.y * 0.45), Vector3(x * w, 0.036, mid + q.y * 0.78)], [0.004, 0.012, 0.012, 0.004], col, 7)
	for x: float in [-0.55, 0.55]:
		s.box(Vector3(x * w, 0.002, 0.012), Vector3(0.038, 0.013, 0.034), col, 0.010)
		s.turned(Vector3(x * w - 0.038, -0.020, 0.030), Vector3.RIGHT, [Vector2(0.0, 0.0), Vector2(0.021, 0.0), Vector2(0.023, 0.003), Vector2(0.023, 0.073), Vector2(0.021, 0.076), Vector2(0.0, 0.076)], col, 14)
	# What goes in, and which way it stands: pressed into the lid in white, to be read from the street.
	var top := Transform3D(FACE_UP, Vector3(0, 0.0590, mid - q.y * 0.30))
	s.at = top
	s.text(STAMP, {"recycling": "RECYCLING", "green": "YARD WASTE"}.get(stream, "TRASH"), 0.052, Vector3.ZERO, w * 1.0)
	s.text(STAMP, {"recycling": "NO BAGS, NO FOOD, NO FOAM", "green": "NO PLASTIC BAGS"}.get(stream, "NO HOT ASHES, NO PAINT"), 0.017, Vector3(0, -0.050, 0), w * 1.0)
	s.use(STAMP)
	for e: float in [-1.0, 1.0]:
		var o := Vector3(e * w * 0.36, 0.135, 0)
		for t: Array in [[Vector3(-0.026, -0.010, 0), Vector3(0.026, -0.010, 0), Vector3(0, -0.044, 0)], [Vector3(-0.009, 0.034, 0), Vector3(0.009, 0.034, 0), Vector3(0.009, -0.010, 0)], [Vector3(-0.009, 0.034, 0), Vector3(0.009, -0.010, 0), Vector3(-0.009, -0.010, 0)]]:
			s.tri(o + (t[0] as Vector3), o + (t[1] as Vector3), o + (t[2] as Vector3), Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
	s.at = Transform3D.IDENTITY
	s.level = FineSolid.ALL


# ---------------------------------------------------------------- the dumpster

## Pockets for the forks run along Z; -Z is low and is where the truck comes from. See TrashDumpster for the sizes.
static func _dumpster(s: FineSolid, yards: int, col: String) -> void:
	var q: Array = TrashDumpster.YARDS[yards]
	var w: float = q[0] / 2.0
	var d: float = q[1] / 2.0
	var h: float = q[2]
	var y := 0.14
	var top := y + h                     # at the back, and in front
	var low := y + h * 0.78
	var in_ := col.get_slice(":", 0) + ":0.75:0:1.0"
	var edge := func(z: float) -> float: return lerpf(low, top, (z + d) / (d * 2.0))
	# The box: four sheets with their corners welded, seen from outside and inside, and a floor.
	var side := PackedVector2Array([Vector2(-d, y), Vector2(-d, low), Vector2(d, top), Vector2(d, y)])
	for e: float in [-1.0, 1.0]:
		s.plate(side, e * (w - 0.006), e * w, col)
	for e: float in [-1.0, 1.0]:
		var up := low if e < 0.0 else top
		s.span(Vector3(-w + 0.004, y, e * d - 0.004), Vector3(w - 0.004, up, e * d + 0.004), col, 0.0)
	s.span(Vector3(-w, y - 0.008, -d), Vector3(w, y, d), col, 0.0)
	s.use(in_)
	s.quad(Vector3(-w + 0.01, y + 0.004, -d + 0.01), Vector3(w - 0.01, y + 0.004, -d + 0.01), Vector3(w - 0.01, y + 0.004, d - 0.01), Vector3(-w + 0.01, y + 0.004, d - 0.01), Vector3.UP)
	# The channel round the top, and the angle round the foot.
	var tubes := func(sides_: int, r: float) -> void:
		s.rod(Vector3(-w - 0.01, low, -d), Vector3(w + 0.01, low, -d), r, col, sides_)
		s.rod(Vector3(-w - 0.01, top, d), Vector3(w + 0.01, top, d), r, col, sides_)
		for e: float in [-1.0, 1.0]:
			s.rod(Vector3(e * w, low, -d), Vector3(e * w, top, d), r * 0.9, col, sides_)
	s.level = FineSolid.NEAR
	tubes.call(10, 0.026)
	s.level = FineSolid.FAR
	tubes.call(4, 0.028)
	s.level = FineSolid.NEAR
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(-w - 0.012, y - 0.012, e * d - 0.012), Vector3(w + 0.012, y + 0.05, e * d + 0.012), col, 0.005)
		s.span(Vector3(e * w - 0.012, y - 0.012, -d - 0.012), Vector3(e * w + 0.012, y + 0.05, d + 0.012), col, 0.005)
		for k: float in [-1.0, 1.0]:
			# Corner posts, folded from the sheet.
			s.span(Vector3(e * w - 0.022, y, k * d - 0.022), Vector3(e * w + 0.010, (low if k < 0.0 else top) - 0.02, k * d + 0.022), col, 0.010)
	# Ribs pressed out of the sheets: rounded, with a gap for the letters in front.
	for e: float in [-1.0, 1.0]:
		var n := 5 if e > 0.0 else 4
		for i in n:
			var x := lerpf(-w + 0.17, w - 0.17, i / (n - 1.0))
			if e < 0.0 and i in [1, 2]:
				s.box(Vector3(x, y + 0.15, -d - 0.012), Vector3(0.034, 0.08, 0.016), col, 0.012)
				continue
			s.box(Vector3(x, (y + 0.07 + (low if e < 0.0 else top) - 0.07) / 2.0, e * (d + 0.012)), Vector3(0.034, ((low if e < 0.0 else top) - y - 0.14) / 2.0, 0.016), col, 0.013)
		for z: float in [-0.62, 0.0, 0.62]:
			s.box(Vector3(e * (w + 0.010), y + 0.24, z * d), Vector3(0.016, 0.185, 0.034), col, 0.013)
			var u: float = edge.call(z * d) - 0.05
			s.box(Vector3(e * (w + 0.010), (y + 0.70 + u) / 2.0, z * d), Vector3(0.016, (u - y - 0.70) / 2.0, 0.034), col, 0.013)
	s.level = FineSolid.ALL
	# The pockets: a channel each side with its mouths flared, held by gussets; worn bright where the forks go in.
	for e: float in [-1.0, 1.0]:
		var x0 := e * w
		var x1 := e * (w + 0.14)
		for r: Array in [[y + 0.435, y + 0.450], [y + 0.660, y + 0.675]]:
			s.span(Vector3(minf(x0, x1), r[0], -d + 0.02), Vector3(maxf(x0, x1), r[1], d - 0.02), col, 0.0)
		s.span(Vector3(minf(x1, x1 - e * 0.012), y + 0.435, -d + 0.02), Vector3(maxf(x1, x1 - e * 0.012), y + 0.675, d - 0.02), col, 0.0)
		s.level = FineSolid.NEAR
		s.span(Vector3(minf(x0 + e * 0.004, x1 - e * 0.014), y + 0.450, -d + 0.03), Vector3(maxf(x0 + e * 0.004, x1 - e * 0.014), y + 0.453, d - 0.03), "worn", 0.0)
		for k: float in [-1.0, 1.0]:
			var z := k * (d - 0.02)
			for r: Array in [[y + 0.4425, 0.5], [y + 0.6675, -0.5]]:
				s.box(Transform3D(Basis(Vector3.RIGHT, k * float(r[1])), Vector3((x0 + x1) / 2.0, r[0], z)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, k * 0.030)), Vector3(0.072, 0.007, 0.034), col, 0.003)
			s.box(Vector3(x1 - e * 0.006, y + 0.555, k * (d - 0.035)), Vector3(0.010, 0.128, 0.022), col, 0.005)
		for z: float in [-0.62, 0.0, 0.62]:
			s.wall(PackedVector2Array([Vector2(x0, y + 0.435), Vector2(x0 + e * 0.12, y + 0.435), Vector2(x0, y + 0.31)]), z * d - 0.005, z * d + 0.005, col)
		s.level = FineSolid.ALL
	# Castors in their forks under plates.
	for e: float in [-1.0, 1.0]:
		for k: float in [-1.0, 1.0]:
			var at := Vector3(e * (w - 0.18), 0.066, k * (d - 0.18))
			s.level = FineSolid.NEAR
			s.turned(at, Vector3.RIGHT, [Vector2(0.0, -0.021), Vector2(0.050, -0.021), Vector2(0.062, -0.018), Vector2(0.066, 0.0), Vector2(0.062, 0.018), Vector2(0.050, 0.021), Vector2(0.0, 0.021)], "rubber", 18)
			for i: float in [-1.0, 1.0]:
				RigBodies.hull(s, [Vector2(at.z - 0.020, at.y - 0.020), Vector2(at.z + 0.020, at.y - 0.020), Vector2(at.z + 0.045, y - 0.022), Vector2(at.z - 0.045, y - 0.022)], at.x + i * 0.029, at.x + i * 0.034, ZINC, 0.012, 0.0)
			s.bolt(at + Vector3(0.034, 0, 0), Vector3.RIGHT, 0.009)
			s.box(Vector3(at.x, y - 0.018, at.z), Vector3(0.052, 0.008, 0.055), ZINC, 0.003)
			s.level = FineSolid.FAR
			s.box(at, Vector3(0.022, 0.060, 0.050), "rubber", 0.0)
	# What is stuck on it.
	s.level = FineSolid.NEAR
	var f := -d - 0.0052
	s.text(PAPER, "NO PARKING", 0.075, Vector3(0, y + h * 0.47, f), w * 0.95)
	s.text(PAPER, "%d YD" % yards, 0.055, Vector3(0, y + h * 0.36, f))
	s.label(Vector3(-w * 0.40, y + h * 0.63, f), Vector2(0.115, 0.050), "#e2a512:0.5:0.0:0.6", [["DANGER", 0.028, 0.016, INK], ["DO NOT CLIMB IN", 0.016, -0.022, INK]])
	s.label(Vector3(w * 0.40, y + h * 0.63, f), Vector2(0.13, 0.050), PAPER, [["KEEP THE LIDS SHUT", 0.018, 0.018, INK], ["NO TIRES, NO PAINT, NO FRIDGES", 0.012, -0.018, INK]])
	for e: float in [-1.0, 1.0]:
		var face := FACE_X if e > 0.0 else FACE_X.transposed()
		sign_(s, Vector3(e * (w + 0.0022), y + 0.80, -d * 0.31), face, Vector2(0.11, 0.045), "#c9a413:0.5:0:0.7", [["FORKS HERE", 0.024, 0.010, INK], ["BOTH POCKETS", 0.013, -0.024, INK]])
	# Rust at the foot, where the salt and the rain stand.
	s.rust = Vector2.ZERO
	for e: float in [-1.0, 1.0]:
		s.rusty(Vector3(-w + 0.03, y + 0.052, e * (d + 0.0062)), Vector3(w - 0.03, y + 0.052, e * (d + 0.0062)), 0.15, Vector3.BACK * e, col)
	# The rod the lids hang on, and the bar that a padlock goes through.
	s.rod(Vector3(-w + 0.02, top + 0.030, d + 0.004), Vector3(w - 0.02, top + 0.030, d + 0.004), 0.011, ZINC, 8)
	for x: float in [-w + 0.03, 0.0, w - 0.03]:
		s.box(Vector3(x, top + 0.016, d + 0.004), Vector3(0.010, 0.030, 0.022), col, 0.006)
	for e: float in [-1.0, 1.0]:
		s.turned(Vector3(e * w * 0.5 - 0.018, low - 0.055, -d - 0.022), Vector3.RIGHT, [Vector2(0.010, 0.0), Vector2(0.022, 0.0), Vector2(0.022, 0.036), Vector2(0.010, 0.036)], ZINC, 12)
	s.level = FineSolid.ALL


## One of its two lids, about the rod at the back: black plastic with hollow ribs, bent down over the front edge.
static func _dumpster_lid(s: FineSolid, yards: int) -> void:
	var q: Array = TrashDumpster.YARDS[yards]
	var w: float = q[0] / 4.0 - 0.008
	var d: float = q[1]
	var h: float = q[2]
	s.at = Transform3D(Basis(Vector3.RIGHT, -atan2(h * 0.22, d)), Vector3.ZERO)
	var l := sqrt(d * d + h * h * 0.0484)
	# Worn plastic never lies quite flat.
	var sag := func(p: Vector3) -> Vector3: return p + Vector3(0, -0.012 * sin(clampf(-p.z / l, 0.0, 1.0) * PI) * cos(p.x / w * 1.4), 0)
	s.level = FineSolid.NEAR
	s.box(Vector3(0, 0.006, -l / 2.0 - 0.012), Vector3(w, 0.008, l / 2.0 + 0.026), POLY, 0.006, 6, sag)
	for i in 4:
		var x := lerpf(-w + 0.10, w - 0.10, i / 3.0)
		s.box(Vector3(x, 0.018, -l * 0.52), Vector3(0.034, 0.016, l * 0.43), POLY, 0.014, 4, sag)
	s.box(Vector3(0, -0.020, -l - 0.034), Vector3(w, 0.030, 0.007), POLY, 0.006)
	s.box(Vector3(0, 0.004, -l - 0.056), Vector3(w * 0.42, 0.009, 0.022), POLY, 0.008)
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * (w - 0.007), -0.012, -l / 2.0 - 0.012), Vector3(0.006, 0.020, l / 2.0 + 0.012), POLY, 0.004)
		s.box(Vector3(e * w * 0.62, 0.002, 0.010), Vector3(0.060, 0.013, 0.026), POLY, 0.010)
	s.level = FineSolid.FAR
	s.box(Vector3(0, 0.008, -l / 2.0 - 0.012), Vector3(w, 0.014, l / 2.0 + 0.026), POLY, 0.0)
	s.level = FineSolid.ALL
	s.at = Transform3D.IDENTITY


# ---------------------------------------------------------------- the trucks

static func _wheel(s: FineSolid, twin: bool) -> void:
	const TYRE := TrashModels.TYRE
	var out := Vector3.RIGHT
	for k in (2 if twin else 1):
		var x := -k * 0.33
		var line := []
		for q: Array in [[0.29, -0.125], [0.315, -0.137], [0.40, -0.140], [0.475, -0.138], [0.508, -0.120], [TYRE, -0.088], [TYRE, 0.088], [0.508, 0.120], [0.475, 0.138], [0.40, 0.140], [0.315, 0.137], [0.29, 0.125]]:
			line.append(Vector2(q[0], q[1] + x))
		s.level = FineSolid.NEAR
		s.turned(Vector3.ZERO, out, line, "rubber", 40)
		# Tread: grooves round it, lugs at the shoulders, and a ridge on the wall that rubs along the curb.
		for g: float in [-0.055, 0.0, 0.055]:
			s.turned(Vector3.ZERO, out, [Vector2(TYRE + 0.0015, x + g - 0.006), Vector2(TYRE + 0.0015, x + g + 0.006)], "#060606:0.95", 40)
		for i in 36:
			var a := TAU * i / 36.0
			for e: float in [-0.105, 0.105]:
				s.box(Transform3D(Basis(out, a), Vector3(x + e, cos(a) * 0.507, sin(a) * 0.507)), Vector3(0.020, 0.012, 0.022), "rubber", 0.0)
		if k == 0:
			for r: float in [0.345, 0.452]:
				s.turned(Vector3.ZERO, out, [Vector2(r - 0.004, 0.1395), Vector2(r, 0.1425), Vector2(r + 0.004, 0.1395)], "rubber", 40)
		s.level = FineSolid.FAR
		s.turned(Vector3.ZERO, out, [Vector2(0.29, x - 0.12), Vector2(0.48, x - 0.138), Vector2(TYRE, x - 0.09), Vector2(TYRE, x + 0.09), Vector2(0.48, x + 0.138), Vector2(0.29, x + 0.12)], "rubber", 16)
	# The rim: a deep dish on a drive wheel, a domed one in front.
	var deep := [Vector2(0.300, 0.125), Vector2(0.300, 0.105), Vector2(0.275, 0.095), Vector2(0.262, -0.055), Vector2(0.15, -0.085), Vector2(0.15, -0.02), Vector2(0.135, 0.075), Vector2(0.10, 0.095), Vector2(0.0, 0.10)] if twin else [Vector2(0.300, 0.125), Vector2(0.300, 0.110), Vector2(0.272, 0.100), Vector2(0.262, 0.055), Vector2(0.21, 0.110), Vector2(0.13, 0.135), Vector2(0.115, 0.135), Vector2(0.105, 0.185), Vector2(0.085, 0.20), Vector2(0.0, 0.205)]
	s.turned(Vector3.ZERO, out, [deep[0], deep[3], deep[4], deep[-2], deep[-1]], "rim", 12)
	s.level = FineSolid.NEAR
	s.turned(Vector3.ZERO, out, deep, "rim", 32)
	var o := -0.075 if twin else 0.115
	for i in 10:
		var a := TAU * i / 10.0
		var r := 0.205 if twin else 0.165
		var on := Vector3(o, cos(a) * r, sin(a) * r)
		s.tube([on - out * 0.02, on + out * 0.008], 0.021, "steel", 8)
		s.tube([on + out * 0.008, on + out * 0.026], 0.0155, "steel", 6)
		s.rod(on + out * 0.026, on + out * 0.040, 0.008, "worn", 6)
		a = TAU * (i + 0.5) / 10.0
		s.box(Transform3D(Basis(out, a), Vector3(o + (0.022 if twin else -0.045), cos(a) * 0.238, sin(a) * 0.238)), Vector3(0.004, 0.016, 0.028), "#0a0a0a:0.9", 0.004)
	# The hub's cap with its bolts, and the valve.
	for i in 8:
		var a := TAU * i / 8.0
		var r := 0.118 if twin else 0.092
		s.rod(Vector3(deep[-1].y - 0.012, cos(a) * r * 0.80, sin(a) * r * 0.80), Vector3(deep[-1].y + 0.006, cos(a) * r * 0.80, sin(a) * r * 0.80), 0.008, "steel", 6)
	s.rod(Vector3(0.03, 0.262, 0.0), Vector3(0.105, 0.250, 0.0), 0.006, "worn", 6)
	s.level = FineSolid.ALL


## The wheel every truck of the city is steered by, its face to +Z: a rim with a seam and grips, three flat spokes, a horn.
static func _steering(s: FineSolid) -> void:
	var ring_ := func(n: int, r := 0.225) -> Array: return range(n + 1).map(func(k: int) -> Vector3: return Vector3(cos(TAU * k / n) * r, sin(TAU * k / n) * r, 0))
	s.level = FineSolid.FAR
	s.tube(ring_.call(14), 0.016, "trim", 5, false)
	s.level = FineSolid.NEAR
	s.tube(ring_.call(48), 0.0160, "#1b1c1f:0.72:0:0.3", 12, false)
	for q: Array in [[0.0, 0.42], [PI - 0.42, 0.42], [-PI / 2.0 - 0.25, 0.5]]:
		# Where hands hold it: a little thicker, and worn smooth.
		var l := []
		var r := []
		for k in 11:
			var a: float = float(q[0]) + float(q[1]) * k / 10.0
			l.append(Vector3(cos(a) * 0.225, sin(a) * 0.225, 0))
			r.append(0.0162 if k in [0, 10] else 0.0182)
		s.tube(l, r, "#141517:0.42:0:0.2", 12)
	s.level = FineSolid.ALL
	for a: float in [0.30, PI - 0.30, -PI / 2.0]:
		var way := Vector3(cos(a), sin(a), 0)
		s.box(Transform3D(Basis(Vector3.BACK, a), way * 0.135 + Vector3(0, 0, -0.006)), Vector3(0.085, 0.017, 0.006), "#2b2d30:0.6:0:0.3", 0.005)
		s.level = FineSolid.NEAR
		for r: float in [0.105, 0.135, 0.165]:
			s.box(Transform3D(Basis(Vector3.BACK, a), way * r + Vector3(0, 0, 0.0002)), Vector3(0.009, 0.0065, 0.0008), "#0c0d0e:0.8", 0.0)
		s.level = FineSolid.ALL
	s.box(Vector3(0, 0, -0.012), Vector3(0.074, 0.062, 0.016), "trim", 0.014, 2)
	s.level = FineSolid.NEAR
	s.box(Vector3(0, 0.002, 0.004), Vector3(0.058, 0.044, 0.008), "#1f2023:0.55:0:0.3", 0.007, 2)
	s.tube([Vector3(-0.016, 0.004, 0.0125), Vector3(0.002, 0.010, 0.0125), Vector3(0.002, -0.006, 0.0125), Vector3(-0.016, 0.0, 0.0125)], 0.0012, STAMP, 4)
	s.tube([Vector3(0.008, 0.012, 0.0125), Vector3(0.013, 0.002, 0.0125), Vector3(0.008, -0.008, 0.0125)], 0.0012, STAMP, 4)
	s.turned(Vector3(0, 0, -0.026), Vector3.FORWARD, [Vector2(0.050, 0.0), Vector2(0.040, 0.04), Vector2(0.030, 0.05)], "trim", 14)
	s.level = FineSolid.ALL


## What is written under the buttons and levers of the box beside the seat: see TrashTruck._build_cab for where they are.
static func _box_words(s: FineSolid, type: String) -> void:
	const READ := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))     # up, to be read from the seat
	const WHITE := "#c4c6c4:0.5:0:0.2"
	s.box(Vector3(0, -0.0015, -0.010), Vector3(0.128, 0.0015, 0.165), "#25282b:0.45:0.35:0.3", 0.001)
	for x: float in [-0.120, 0.120]:
		for z: float in [-0.166, 0.146]:
			s.bolt(Vector3(x, 0.0, z), Vector3.UP, 0.0022)
	for q: Array in [["PUMP", -0.095, -0.13], ["IDLE", -0.045, -0.13], ["PACK", 0.005, -0.13], ["REVERSE", 0.055, -0.13], ["GATE KEY", -0.095, -0.07], ["BEACON", -0.045, -0.07]]:
		say(s, Vector3(q[1], 0.0006, float(q[2]) + 0.0245), READ, WHITE, q[0], 0.0062, 0.044)
	say(s, Vector3(0.095, 0.0006, -0.056), READ, "#d8402c:0.5", "STOP", 0.0085)
	var l := [["GATE", -0.085], ["BLADE", -0.03]]
	l.append_array({"side": [["ARM", 0.03], ["LIFT", 0.075], ["BELTS", 0.115]], "front": [["ARMS", 0.035], ["FORKS", 0.09]]}.get(type, []))
	s.level = FineSolid.NEAR
	for q: Array in l:
		s.box(Vector3(q[1], 0.0008, 0.05), Vector3(0.0045, 0.0008, 0.030), "#060607:0.9", 0.0)
		s.turned(Vector3(q[1], 0.0, 0.05), Vector3.UP, [Vector2(0.015, 0.0), Vector2(0.012, 0.007), Vector2(0.013, 0.009), Vector2(0.007, 0.017)], "rubber", 12)
		say(s, Vector3(q[1], 0.0006, 0.092), READ, WHITE, q[0], 0.0062, 0.038)
	s.level = FineSolid.ALL


## The panel at the back of a rear loader that the crew works the plates from, at `at`, facing the curb.
static func panel(s: FineSolid, at: Vector3, levers: bool) -> void:
	var out := Vector3.RIGHT
	s.box(at + Vector3(0.012, 0.0, 0), Vector3(0.028, 0.20, 0.17), "yellow", 0.014, 2)
	s.level = FineSolid.NEAR
	var face := at + Vector3(0.0402, 0, 0)
	s.box(at + Vector3(0.040, -0.058, 0.0), Vector3(0.0012, 0.128, 0.156), "#1c1e20:0.5:0.2:0.5", 0.001)
	s.box(at + Vector3(0.042, 0.115, 0.07), Vector3(0.004, 0.055, 0.075), "trim", 0.004)
	s.box(at + Vector3(0.050, 0.174, 0.07), Vector3(0.012, 0.003, 0.080), "trim", 0.002)
	s.turned(at + Vector3(0.04, 0.115, -0.095), out, [Vector2(0.055, 0.0), Vector2(0.055, 0.016), Vector2(0.046, 0.019)], "chrome", 28)
	s.turned(at + Vector3(0.04, 0.115, -0.095), out, [Vector2(0.047, 0.010), Vector2(0.0, 0.010)], "white", 28)
	for i in 13:
		var a := deg_to_rad(lerpf(-130.0, 130.0, i / 12.0))
		var long := 0.007 if i % 4 == 0 else 0.004
		s.box(Transform3D(Basis(out, -a), at + Vector3(0.0505, 0.115 + cos(a) * (0.042 - long), -0.095 - sin(a) * (0.042 - long))), Vector3(0.0004, long, 0.0010), "red" if i > 10 else INK, 0.0)
	say(s, at + Vector3(0.0506, 0.096, -0.095), FACE_X, INK, "PSI", 0.008)
	for y: float in [-0.180, 0.185]:
		for z: float in [-0.156, 0.156]:
			s.bolt(at + Vector3(0.0395, y, z), out, 0.0045)
	var rows := [["STOP", -0.082, -0.095, "#e0452f:0.5"], ["PUMP", -0.171, 0.10, PAPER], ["BUZZER", -0.171, 0.02, PAPER]]
	rows.append_array([["UPPER PLATE", 0.034, 0.10, PAPER], ["LOWER PLATE", 0.034, 0.02, PAPER]] if levers else [["PACK", -0.051, 0.10, PAPER], ["REVERSE", -0.051, 0.02, PAPER]])
	for q: Array in rows:
		say(s, face + Vector3(0.0014, q[1], q[2]), FACE_X, q[3], q[0], 0.0125 if q[0] != "STOP" else 0.016, 0.072)
	# A guard round the stop button, so that a bag does not press it.
	s.tube([at + Vector3(0.040, -0.020, -0.150), at + Vector3(0.082, -0.020, -0.150), at + Vector3(0.082, 0.028, -0.115), at + Vector3(0.082, 0.028, -0.075), at + Vector3(0.082, -0.020, -0.040), at + Vector3(0.040, -0.020, -0.040)], 0.005, "yellow", 7)
	# The cable that brings it power, in a gland.
	s.tube([at + Vector3(0.012, -0.20, 0.08), at + Vector3(0.012, -0.29, 0.08), at + Vector3(-0.012, -0.36, 0.02), at + Vector3(-0.016, -0.50, 0.0)], 0.009, "hose", 8)
	s.turned(at + Vector3(0.012, -0.198, 0.08), Vector3.DOWN, [Vector2(0.018, 0.0), Vector2(0.018, 0.016), Vector2(0.012, 0.028)], "trim", 8)
	s.level = FineSolid.ALL


## What is bolted, plumbed and stuck on the tailgate of a rear loader; `q` is TrashModels.rear.
static func dress_gate(s: FineSolid, p: Dictionary, q: Dictionary) -> void:
	var k: float = q.k
	var z: float = p.body[1]
	var y: float = p.floor
	var t: float = p.top
	var w: float = p.w
	var lip: Vector2 = q.sill
	s.level = FineSolid.NEAR
	# The lamps sit in rubber, in a plate.
	for e: float in [-1.0, 1.0]:
		for x: float in [0.20, 0.34, 0.48]:
			s.turned(Vector3(e * (w - x), lip.y - 0.20, lip.x - 0.064), Vector3.BACK, [Vector2(0.074, 0.0), Vector2(0.074, 0.028), Vector2(0.068, 0.034), Vector2(0.060, 0.032), Vector2(0.056, 0.024)], "rubber", 20)
	# Bolts that hold the wear plate on the sill, and the scrape marks of a thousand cans.
	for i in 11:
		s.bolt(Vector3(lerpf(-w + 0.16, w - 0.16, i / 10.0), lip.y - 0.040, lip.x + 0.050), Vector3.BACK, 0.010)
	s.box(Vector3(0, lip.y + 0.0135, lip.x - 0.002), Vector3(w - 0.14, 0.0022, 0.026), "#a9acad:0.30:0.85:0.4", 0.002)
	# Over the opening, where whoever loads it looks.
	say(s, Vector3(0, y + 1.34 * k, z + 1.7862 * k), FACE_BACK, INK, "STAND CLEAR WHILE THE PLATES MOVE", 0.040, 1.5)
	for e: float in [-1.0, 1.0]:
		var o := Vector3.RIGHT * e
		var side := e * (w - 0.054)
		var face := FACE_X if e > 0.0 else FACE_X.transposed()
		sign_(s, Vector3(side + e * 0.0012, y + 1.08 * k, z + 1.42 * k), face, Vector2(0.095, 0.070), "#dcdcd4:0.45:0:0.6", [["DANGER", 0.030, 0.034, "#b3170f:0.5"], ["THE PLATES CAN", 0.013, 0.000, INK], ["TAKE AN ARM OFF", 0.013, -0.022, INK], ["PRESS STOP FIRST", 0.013, -0.050, INK]])
		# The hinge at the top: a lug each side of a pin with its keeper.
		s.turned(Vector3(e * (w - 0.075), t - 0.08, z), o, [Vector2(0.0, 0.0), Vector2(0.060, 0.0), Vector2(0.060, 0.055), Vector2(0.030, 0.060), Vector2(0.028, 0.080), Vector2(0.0, 0.082)], "steel", 18)
		# The clamp that locks it to the body, with its nut.
		s.rod(Vector3(e * (w + 0.010), y - 0.03, z - 0.10), Vector3(e * (w + 0.010), y - 0.03, z + 0.18), 0.017, "rod", 10)
		s.box(Vector3(e * (w - 0.010), y - 0.03, z + 0.12), Vector3(0.045, 0.045, 0.028), "yellow", 0.010)
		s.box(Vector3(e * (w - 0.010), y - 0.03, z - 0.07), Vector3(0.045, 0.045, 0.022), "frame", 0.008)
		s.tube([Vector3(e * (w + 0.010), y - 0.03, z + 0.150), Vector3(e * (w + 0.010), y - 0.03, z + 0.178)], 0.032, "steel", 6)
		# Hoses to the plates' cylinders, two together, with clips.
		for i in 2:
			var x := side + e * 0.016
			var d := i * 0.040
			s.tube([Vector3(x, t - 0.13, z + 0.12 + d), Vector3(x, t - 0.26 - d * 0.4, z + 0.42 + d), Vector3(x, t - 0.42 - d * 0.5, z + 0.70 + d * 0.8), Vector3(x, y + 1.32 * k, z + 0.86 * k + d), Vector3(x, y + 1.18 * k, z + 0.88 * k + d), Vector3(side - e * 0.02, y + 1.10 * k, z + 0.88 * k + d)], 0.0145, "hose", 8)
		for q2: Array in [[t - 0.26, 0.44], [t - 0.42, 0.72]]:
			s.box(Vector3(side + e * 0.016, q2[0], z + float(q2[1]) + 0.012), Vector3(0.020, 0.014, 0.046), "steel", 0.006)
		# Feet under the grab rail.
		for f: Array in [[y + 0.40 * k, 1.93], [y + 1.14 * k, 1.80]]:
			s.box(Vector3(e * (w - 0.050), f[0], z + float(f[1]) * k), Vector3(0.008, 0.040, 0.030), "yellow", 0.004)
			for b: float in [-0.026, 0.026]:
				s.bolt(Vector3(e * (w - 0.042), float(f[0]) + b, z + float(f[1]) * k), o, 0.0065)
	# Teeth on the steps the crew rides on, and a chain across the tray.
	for e: float in [-1.0, 1.0]:
		for i in 4:
			for n in 6:
				s.box(Vector3(e * (w - 0.38 + n * 0.066), 0.4935, z + (1.86 + i * 0.06) * k), Vector3(0.006, 0.003, 0.006), "steel", 0.0)
	s.level = FineSolid.ALL


## One arm of a front loader along `line` in (z, y): a girder of plates with its hoses and the plates at its pins.
static func arm(s: FineSolid, line: Array, k: float) -> void:
	var fat := func(half: float) -> Array:
		var a := []
		var b := []
		for i in line.size():
			var d := ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
			var m := Vector2(-d.y, d.x) * half
			a.append((line[i] as Vector2) + m)
			b.append((line[i] as Vector2) - m)
		b.reverse()
		return a + b
	var x0 := k * 1.20
	var x1 := k * 1.31
	s.level = FineSolid.NEAR
	RigBodies.hull(s, fat.call(0.115), x0, x1, "yellow", 0.20, 0.014)
	# A strap welded along the outside, and hoses clipped to the inside.
	RigBodies.hull(s, fat.call(0.055), x1 - k * 0.002, x1 + k * 0.008, "yellow", 0.20, 0.003)
	for d: float in [-0.022, 0.022]:
		var h := []
		for i in line.size() - 1:
			for n in 4:
				h.append(Vector3(x0 - k * 0.016, (line[i] as Vector2).lerp(line[i + 1], n / 4.0).y + d, (line[i] as Vector2).lerp(line[i + 1], n / 4.0).x + d * 0.6))
		s.tube(h.slice(1, -2), 0.012, "hose", 7)
	for i in range(1, line.size() - 1):
		var c: Vector2 = line[i]
		s.box(Vector3(x0 - k * 0.012, c.y, c.x), Vector3(0.018, 0.045, 0.045), "steel", 0.006)
	for c: Vector2 in [line[0], line[-1]]:
		for i in 6:
			var a := TAU * i / 6.0
			s.bolt(Vector3(k * (1.36 if c == line[0] else 1.34), c.y + sin(a) * 0.085, c.x + cos(a) * 0.085), Vector3.RIGHT * k, 0.011)
	# Read by whoever walks in front of it.
	var mid: Vector2 = (line[-1] as Vector2).lerp(line[-2], 0.62)
	sign_(s, Vector3(x1 + k * 0.0095, mid.y, mid.x), FACE_X if k > 0.0 else FACE_X.transposed(), Vector2(0.050, 0.085), "#dcdcd4:0.45:0:0.6", [["DANGER", 0.018, 0.055, "#b3170f:0.5"], ["STAY OUT", 0.012, 0.015, INK], ["FROM UNDER", 0.012, -0.010, INK], ["THE ARMS", 0.012, -0.035, INK]])
	s.level = FineSolid.FAR
	s.sheet(line, x0, x1, 0.23, "yellow")
	s.level = FineSolid.ALL
