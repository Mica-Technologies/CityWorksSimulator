class_name Stairwell
## A switchback stair in its shaft: two flights side by side with a half landing between them,
## steel stringers, treads with a grip strip along each edge, railings with pickets round the
## open middle, and a handrail along the walls. A map lists them under "switchbacks":
##   {"rect": [x0, z0, x1, z1], "from": y, "to": y, "start": "s", "first": "low"|"high",
##    "run": 3.6, "top": true}
## `rect` holds the flights and the half landing; `start` is the side people come in from, on both
## levels. The first flight is on the low or high x (or z) side. `top`: nothing goes on up, so a
## railing closes the floor's edge over the first flight.

const GAP := 0.24
const RAIL := 0.95        # above a tread's edge
const GUARD := 1.07


static func build(b: MapBuilder, s: Dictionary) -> void:
	var r: Array = s.rect
	var start: String = s.get("start", "s")
	var along_z := start in ["n", "s"]
	var wide: float = r[2] - r[0] if along_z else r[3] - r[1]
	var deep: float = r[3] - r[1] if along_z else r[2] - r[0]
	var run: float = s.get("run", 3.6)
	var y0: float = s.from
	var y1: float = s.to
	var mid := (y0 + y1) / 2.0
	var half := (wide - GAP) / 2.0
	var low: bool = s.get("first", "low") == "low"
	# u across the shaft, v from the entry side into it.
	var at := func(u: float, y: float, v: float) -> Vector3:
		match start:
			"s": return Vector3(r[0] + u, y, r[3] - v)
			"n": return Vector3(r[0] + u, y, r[1] + v)
			"e": return Vector3(r[2] - v, y, r[1] + u)
			_: return Vector3(r[0] + v, y, r[1] + u)
	var solid := func(u0: float, u1: float, ya: float, yb: float, v0: float, v1: float, mat: String, hit: bool) -> void:
		var p: Vector3 = at.call(u0, ya, v0)
		var q: Vector3 = at.call(u1, yb, v1)
		b._slab(p.min(q), p.max(q), mat, hit)
	var k := Props.Parts.new()
	var bar := func(mat: String, a: Vector3, c: Vector3, radius: float) -> void:
		k.rod(mat, at.call(a.x, a.y, a.z), at.call(c.x, c.y, c.z), radius, 8)
	var block := func(mat: String, a: Vector3, c: Vector3, e: float) -> void:
		var p: Vector3 = at.call(a.x, a.y, a.z)
		var q: Vector3 = at.call(c.x, c.y, c.z)
		k.box(mat, p.min(q), p.max(q), e)
	var away := {"s": "n", "n": "s", "e": "w", "w": "e"}
	var steps := int(ceil((mid - y0) / 0.178))
	for f in 2:
		var first := f == 0
		var u0 := 0.0 if first == low else half + GAP
		var u1 := u0 + half
		var ya := y0 if first else mid
		var rise := (mid - y0) / steps
		var tread := run / (steps - 1)
		for i in steps - 1:
			# The second flight comes back toward the entry side.
			var v0 := i * tread if first else run - (i + 1) * tread
			var top := ya + rise * (i + 1)
			solid.call(u0 + 0.03, u1 - 0.03, top - 0.05, top, v0, v0 + tread, "concrete", false)
			var edge := v0 if first else v0 + tread
			var into := 1.0 if first else -1.0
			solid.call(u0 + 0.03, u1 - 0.03, top - rise, top - 0.05, edge, edge + into * 0.012, "steel_paint", false)
			block.call("iron", Vector3(u0 + 0.05, top, edge + into * 0.006), Vector3(u1 - 0.05, top + 0.003, edge + into * 0.05), 0.0)
		await b._breathe()
		var last := run if first else 0.0
		var dirn := 1.0 if first else -1.0
		solid.call(u0 + 0.03, u1 - 0.03, ya + rise * (steps - 1), ya + (mid - y0) - 0.05, last, last + dirn * 0.012, "steel_paint", false)
		# Stringers: a sloped plate each side.
		var va := 0.0 if first else run
		for u in [u0, u1 - 0.03]:
			var pts := []
			for q in [[va, ya - 0.10], [va, ya + rise + 0.06], [last, ya + (mid - y0) + 0.06], [last, ya + (mid - y0) - 0.16]]:
				pts.append([at.call(u, q[1], q[0]), at.call(u + 0.03, q[1], q[0])])
			var n: Vector3 = (pts[0][1] - pts[0][0]).normalized()
			k.quad("stringer", pts[0][0], pts[1][0], pts[2][0], pts[3][0], -n)
			k.quad("stringer", pts[0][1], pts[1][1], pts[2][1], pts[3][1], n)
			var up: Vector3 = (pts[2][0] - pts[1][0]).cross(n).normalized()
			if up.y < 0.0:
				up = -up
			k.quad("stringer", pts[1][0], pts[1][1], pts[2][1], pts[2][0], up)
			k.quad("stringer", pts[0][0], pts[0][1], pts[3][1], pts[3][0], -up)
		# The ramp the player and people walk on.
		var p0: Vector3 = at.call(u0, 0.0, 0.0)
		var p1: Vector3 = at.call(u1, 0.0, run)
		b._ramp([minf(p0.x, p1.x), minf(p0.z, p1.z), maxf(p0.x, p1.x), maxf(p0.z, p1.z)], ya, ya + mid - y0, away[start] if first else start)
		# The railing on the open side, and the handrail on the wall.
		var open_u := u1 + 0.03 if first == low else u0 - 0.03
		var wall_u := u0 + 0.07 if first == low else u1 - 0.07
		var ra := ya + rise
		var rb := ya + mid - y0
		var slope := (rb - ra) / run
		var y_at := func(v: float) -> float: return ra + slope * absf(v - va)
		for h in [RAIL, 0.12]:
			bar.call("rail" if h == RAIL else "stringer", Vector3(open_u, ra + h, va), Vector3(open_u, rb + h, last), 0.021 if h == RAIL else 0.013)
		var count := int(run / 0.115)
		for i in count + 1:
			var v := run * i / count
			var y: float = y_at.call(v)
			var post := i % 10 == 0 or i == count
			bar.call("stringer", Vector3(open_u, y - (0.10 if post else -0.12), v), Vector3(open_u, y + RAIL, v), 0.018 if post else 0.007)
		bar.call("rail", Vector3(wall_u, ra + RAIL, va), Vector3(wall_u, rb + RAIL, last), 0.019)
		for i in 4:
			var v := run * (i + 0.5) / 4.0
			var y: float = y_at.call(v)
			var wu := u0 if first == low else u1
			bar.call("stringer", Vector3(wall_u, y + RAIL - 0.02, v), Vector3(wu, y + RAIL - 0.07, v), 0.008)
		await b._breathe()
	# The half landing, and the rails that turn the corner on it.
	solid.call(0.0, wide, mid - 0.16, mid, run, deep, "concrete", true)
	block.call("stringer", Vector3(0.0, mid - 0.22, run), Vector3(wide, mid + 0.004, run + 0.02), 0.0)
	for h in [RAIL, 0.12]:
		bar.call("rail" if h == RAIL else "stringer", Vector3(half - 0.0 + 0.03, mid + h, run), Vector3(half + GAP - 0.03, mid + h, run), 0.021 if h == RAIL else 0.013)
	bar.call("rail", Vector3(0.07, mid + RAIL, run), Vector3(0.07, mid + RAIL, deep - 0.07), 0.019)
	bar.call("rail", Vector3(wide - 0.07, mid + RAIL, run), Vector3(wide - 0.07, mid + RAIL, deep - 0.07), 0.019)
	# Nobody falls into the gap, whichever flight they are on.
	var gap_lo: Vector3 = at.call(half + 0.02, y0, 0.0)
	var gap_hi: Vector3 = at.call(half + GAP - 0.02, y1 + GUARD, run)
	_wall(b, gap_lo.min(gap_hi), gap_lo.max(gap_hi))
	block.call("stringer", Vector3(0.0, y1 - 0.20, -0.02), Vector3(wide, y1 - 0.002, 0.0), 0.0)
	if s.get("top", true):
		var g0 := 0.0 if low else half + GAP * 0.5
		var g1 := g0 + half + GAP * 0.5
		for h in [GUARD, 0.10]:
			bar.call("rail" if h == GUARD else "stringer", Vector3(g0, y1 + h, -0.03), Vector3(g1, y1 + h, -0.03), 0.021 if h == GUARD else 0.013)
		var n := int((g1 - g0) / 0.115)
		for i in n + 1:
			var u := lerpf(g0 + 0.01, g1 - 0.01, float(i) / n)
			bar.call("stringer", Vector3(u, y1, -0.03), Vector3(u, y1 + GUARD, -0.03), 0.018 if i in [0, n] else 0.007)
		var a: Vector3 = at.call(g0, y1, -0.06)
		var c: Vector3 = at.call(g1, y1 + GUARD, 0.0)
		_wall(b, a.min(c), a.max(c))
	await b._breathe()
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh(b)
	b.root.add_child(mi)


## An unseen barrier where a railing stands.
static func _wall(b: MapBuilder, lo: Vector3, hi: Vector3) -> void:
	var body := StaticBody3D.new()
	body.add_to_group("mountable")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = hi - lo
	cs.shape = shape
	body.add_child(cs)
	body.position = (lo + hi) / 2.0
	b.root.add_child(body)
