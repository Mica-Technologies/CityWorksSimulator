class_name Wiring
extends RefCounted
## The wires in a cabinet, laid the way a careful shop does it: square bends, wires of one job side by
## side, bundles tied at even steps, nothing loose. All of it is one mesh with a colour on each wire.
## Places are millimetres in the cabinet's front view, as in Cabinet3D.

const RED := Color(0.66, 0.03, 0.03)
const ORANGE := Color(0.90, 0.36, 0.02)
const GREEN := Color(0.02, 0.40, 0.11)
const WHITE := Color(0.82, 0.82, 0.80)
const BLACK := Color(0.03, 0.03, 0.032)
const GREY := Color(0.33, 0.34, 0.36)
const TIE := Color(0.90, 0.90, 0.86)
## Control wires. A harness has one of each and starts again.
const LOGIC := [Color(0.10, 0.24, 0.62), Color(0.80, 0.80, 0.78), Color(0.42, 0.20, 0.07), Color(0.86, 0.68, 0.08), Color(0.34, 0.10, 0.45), Color(0.45, 0.46, 0.48), Color(0.80, 0.34, 0.05), Color(0.30, 0.56, 0.80)]

static var _skin: StandardMaterial3D

var _at: Callable                   # millimetres to the node's space
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func _init(at: Callable) -> void:
	_at = at


# ---------------------------------------------------------------- drawing

## A path with its corners rounded.
static func bent(pts: Array, r: float) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var p: Vector3 = pts[i]
		var a: Vector3 = (pts[i - 1] as Vector3) - p
		var b: Vector3 = (pts[i + 1] as Vector3) - p
		if a.length() < 0.01 or b.length() < 0.01:
			continue
		var k := minf(r, minf(a.length(), b.length()) * 0.49)
		a = p + a.normalized() * k
		b = p + b.normalized() * k
		for t: float in [0.0, 0.3, 0.7, 1.0]:
			out.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	out.append(pts[-1])
	return out


func wire(pts: Array, r: float, color: Color, bend := 9.0, sides := 6) -> void:
	_tube(bent(pts, bend), r, color, sides)


func _tube(line: PackedVector3Array, r: float, color: Color, sides: int) -> void:
	var base := _v.size()
	var side := Vector3.ZERO
	for i in line.size():
		var t := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = t.cross(Vector3.UP if absf(t.y) < 0.8 else Vector3.RIGHT)
		side = (side - t * side.dot(t)).normalized()
		var up := t.cross(side)
		for k in sides:
			var a := TAU * k / sides
			var n := side * cos(a) + up * sin(a)
			_v.append(_at.call(line[i].x + n.x * r, line[i].y + n.y * r, line[i].z + n.z * r))
			_n.append(Vector3(-n.x, n.y, -n.z))
			_c.append(color)
	for i in line.size() - 1:
		for k in sides:
			var a := base + i * sides + k
			var b := base + i * sides + (k + 1) % sides
			_i.append_array(PackedInt32Array([a, a + sides, b, b, a + sides, b + sides]))


## Round a bundle: half its width and half its height, across the way it runs.
func tie(at: Vector3, along: Vector3, a: float, b: float) -> void:
	var u := Vector3.UP if absf(along.y) < 0.8 else Vector3.BACK
	var s := along.cross(u).normalized()
	u = s.cross(along).normalized()
	var ring := PackedVector3Array()
	for q: Vector2 in [Vector2(-1, -0.6), Vector2(-1, 0.6), Vector2(-0.6, 1), Vector2(0.6, 1), Vector2(1, 0.6), Vector2(1, -0.6), Vector2(0.6, -1), Vector2(-0.6, -1), Vector2(-1, -0.6)]:
		ring.append(at + s * q.x * (a + 0.4) + u * q.y * (b + 0.4))
	_tube(ring, 1.1, TIE, 4)


## Where the wires of a round bundle lie, and how thick the bundle is.
static func pack(n: int, r: float) -> Array:
	var out: Array[Vector2] = [Vector2.ZERO]
	var shell := 1
	while out.size() < n:
		for k in shell * 6:
			if out.size() < n:
				out.append(Vector2.from_angle(TAU * k / (shell * 6)) * shell * r * 1.95)
		shell += 1
	return [out, (shell * 2 - 1) * r * 0.9]


## A tied bundle of `n` wires along a path. The wires keep their places round every corner.
func loom(pts: Array, n: int, r: float, colors: Array, bend := 22.0, every := 75.0, from := 30.0) -> void:
	var p := pack(n, r)
	var lines: Array = []
	for i in n:
		lines.append([])
	var side := Vector3.ZERO
	for i in pts.size():
		var a: Vector3 = ((pts[i] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var b: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[i] as Vector3)).normalized()
		if i == 0:
			a = b
			side = a.cross(Vector3.UP if absf(a.y) < 0.8 else Vector3.RIGHT).normalized()
		if i == pts.size() - 1:
			b = a
		var up := a.cross(side)
		var mid := (a + b).normalized()
		for k in n:
			var o: Vector3 = side * p[0][k].x + up * p[0][k].y
			lines[k].append((pts[i] as Vector3) + o - a * (o.dot(mid) / a.dot(mid)))
		if a.dot(b) < 0.999:
			var turn := a.cross(b).normalized()
			side = side.rotated(turn, a.angle_to(b))
	for k in n:
		wire(lines[k], r, colors[k % colors.size()], bend)
	if every <= 0.0:
		return
	# Ties on the straights, clear of the corners.
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var far := a.distance_to(b)
		var x := from
		while x < far - 24.0:
			tie(a.lerp(b, x / far), (b - a) / far, p[1], p[1])
			x += every


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.vertex_color_is_srgb = true
		_skin.roughness = 0.42
	m.surface_set_material(0, _skin)
	return m


# ---------------------------------------------------------------- the cabinet

static func conduit_x(l: Dictionary, i: int) -> float:
	return lerpf(l.w * 0.2, l.w * 0.72, i / 3.0)


static func build(cab: Cabinet3D) -> ArrayMesh:
	var w := Wiring.new(cab._p)
	if cab.kind == "rack_west":
		w._rack(cab)
		return w.mesh()
	w._outputs(cab)
	w._field(cab)
	w._bars(cab)
	w._harness(cab)
	w._loops(cab)
	w._power(cab)
	return w.mesh()


## From the load switches down to the field terminals: a flight of steps, so that no wire crosses its
## neighbour.
func _outputs(cab: Cabinet3D) -> void:
	var l := cab._l
	var tm: Array = l.terms
	var cw: float = tm[2] / 16.0
	var rows: Array = l.ls
	var top: float = rows[-1][1] - 32.0
	var foot: float = tm[1] + 44.0
	var order: Array = l.get("order", range(1, 17))
	var slot := 0
	for ri in rows.size():
		var row: Array = rows[ri]
		var z := 43.4 + 3.6 * ri
		var list := []
		for i in int(row[3]):
			var ch: int = order[slot]
			for c in 3:
				if cab.site.cab.used[ch] and cab.site.cab.load_n[ch * 3 + c] > 0:
					var x: float = row[0] + i * row[2] + 19.0 + (c - 1) * 4.0
					var pts := [Vector3(x, row[1] - 20.0, z)]
					if ri < rows.size() - 1:
						# Down between the sockets of the row below.
						var gap: float = row[0] + i * row[2] + minf(44.5, row[2] - 2.5) + (c - 1) * 3.0
						var y: float = row[1] - 30.0 - (2 - c) * 3.4
						pts.append_array([Vector3(x, y, z), Vector3(gap, y, z)])
						x = gap
					list.append({"x": x, "to": tm[0] + (ch - 1) * cw + (c + 0.5) * cw / 3.0, "c": c, "pts": pts})
			slot += 1
		var right := list.filter(func(q: Dictionary) -> bool: return q.to >= q.x)
		var left := list.filter(func(q: Dictionary) -> bool: return q.to < q.x)
		right.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x > b.x)
		left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x)
		for part: Array in [right, left]:
			var step := minf(4.2, (top - foot) / maxf(1.0, part.size()))
			for k in part.size():
				var q: Dictionary = part[k]
				var y := top - k * step
				q.pts.append_array([Vector3(q.x, y, z), Vector3(q.to, y, z), Vector3(q.to, tm[1] + 30.0, z)])
				wire(q.pts, 1.45, [RED, ORANGE, GREEN][q.c], 5.0, 5)


## From the terminals to the conduits. Each cable's wires gather into a square bundle along the back,
## come forward together and go down.
func _field(cab: Cabinet3D) -> void:
	var l := cab._l
	var tm: Array = l.terms
	var cw: float = tm[2] / 16.0
	var g := 3.5
	var low: float = tm[1] - 46.0
	for group in 4:
		var cx := conduit_x(l, group)
		var sides := [[], []]
		for ch in range(group * 4 + 1, group * 4 + 5):
			for c in 3:
				if cab.site.cab.used[ch] and cab.site.cab.load_n[ch * 3 + c] > 0:
					var x: float = tm[0] + (ch - 1) * cw + (c + 0.5) * cw / 3.0
					sides[0 if x < cx else 1].append([x, c])
		for s in 2:
			var list: Array = sides[s]
			var way := 1.0 if s == 0 else -1.0
			# The farthest wire lies at the bottom of the bundle, and the others come down onto it.
			list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] * way < b[0] * way)
			for i in list.size():
				var x: float = list[i][0]
				var y := low + (i / 3) * g
				var z := 88.0 + (i % 3) * g
				var to := cx - way * (9.0 + (i % 3) * g)
				var out := 196.0 + (i / 3) * g
				wire([Vector3(x, tm[1] + 3.0, 83.0), Vector3(x, tm[1] - 6.0, z), Vector3(x, y, z), Vector3(to, y, z), Vector3(to, y, out), Vector3(to, 56.0, out)], 1.55, [RED, ORANGE, GREEN][list[i][1]], 7.0)
				wire([Vector3(x, tm[1] - 8.0, z), Vector3(x, tm[1] - 16.0, z)], 2.2, WHITE, 0.0)
			if list.is_empty():
				continue
			var high := ceilf(list.size() / 3.0)
			var mid := Vector3(cx - way * (9.0 + g), low + (high - 1.0) * g / 2.0, 0)
			for z: float in [118.0, 162.0]:
				tie(mid + Vector3(0, 0, z), Vector3.BACK, 5.3, high * g / 2.0)
			tie(Vector3(mid.x, 74.0, 196.0 + (high - 1.0) * g / 2.0), Vector3.UP, 5.3, high * g / 2.0)


## Neutral and ground: one of each from every conduit, side by side along the floor to the copper bars.
func _bars(cab: Cabinet3D) -> void:
	var l := cab._l
	var deep: bool = l.d > 500.0
	for kind in 2:
		var bar: float = [368.0, 420.0][kind] if deep else [250.0, 300.0][kind]
		var z := 224.0 + kind * 8.0
		for i in 4:
			var x := conduit_x(l, i) + (-7.0 if kind == 0 else 7.0)
			var y := 74.0 + (3 - i) * 5.0
			var side: float = l.w - 40.0 - (3 - i) * 5.0
			var end := 152.0 + (3 - i) * (34.0 if kind == 0 else 22.0)
			wire([Vector3(x, 56.0, z), Vector3(x, y, z), Vector3(side, y, z), Vector3(side, y, bar + 6.0), Vector3(side, end, bar + 6.0), Vector3(l.w - 28.0, end, bar + 6.0)], 1.9, [WHITE, GREEN][kind])


## The controller's and the monitor's cables: along the front of the shelf, back down the right-hand
## wall, and out along the top of the panel to the terminals.
func _harness(cab: Cabinet3D) -> void:
	var l := cab._l
	var plugs := []
	if cab.site.cab.unit_kind == "shelf":
		for i in 4:
			plugs.append([l.ctl[0] + [83, 174, 266, 360][i], l.ctl[1] + 26.9, l.ctl[2] + 256.0, l.ctl[2] + 230.0 + 42.0 + (i % 2) * 14.0, l.ctl[1] + 7.0 + (i / 2) * 14.0])
	for i in 2:
		plugs.append([l.mmu[0] + 30.0 + i * 54.0, l.mmu[1] + 24.0, l.mmu[2] + 220.0, l.mmu[2] + 238.0, l.mmu[1] + 7.0 + i * 14.0])
	var pn: Array = l.panel
	var row: Array = l.ls[0]
	var big := cab.kind == "nema_p"
	var level: float = 632.0 if big else row[1] + 134.0
	var zl := 22.0 if big else 54.0
	var right: float = l.w - 24.0
	for i in plugs.size():
		var q: Array = plugs[i]
		var x: float = right - (i % 3) * 14.5
		var z := 15.5 + (i / 3) * 14.5
		var colors := []
		for k in 7:
			colors.append(LOGIC[(i * 3 + k) % LOGIC.size()])
		loom([Vector3(q[0], q[1], q[2]), Vector3(q[0], q[1], q[3]), Vector3(q[0], q[4], q[3]), Vector3(x, q[4], q[3]), Vector3(x, q[4], z), Vector3(x, level, z)], 7, 2.25, colors, 12.0, 90.0, 45.0 + i * 3.0)
	# The run along the top of the panel, with a few wires leaving it for each strip or switch.
	var from: float = right - 14.0
	var to: float = 112.0 if big else row[0] + 8.0
	loom([Vector3(from, level, zl), Vector3(to, level, zl)], 19, 2.2, LOGIC, 20.0, 60.0, 34.0)
	if big:
		for i in 60:
			var x := 110.5 + i * 15.1
			wire([Vector3(x, level - 5.0, zl + 9.0), Vector3(x, 588.0, zl + 9.0), Vector3(x, 588.0, 55.0), Vector3(x, 564.0, 55.0)], 1.2, LOGIC[(i / 4) % LOGIC.size()], 6.0, 5)
	else:
		for i in int(row[3]):
			for k in 4:
				var x: float = row[0] + i * row[2] + 10.0 + k * 6.0
				wire([Vector3(x, level - 5.0, zl + 6.0), Vector3(x, row[1] + 100.0, zl + 6.0)], 1.2, LOGIC[k], 6.0, 5)


## Loop cables: up from the left conduit, up the back left corner in two flat rows, into the card rack.
func _loops(cab: Cabinet3D) -> void:
	var l := cab._l
	var n := cab.site.cards_n()
	var cx := conduit_x(l, 0)
	var top: float = l.det[1] + 26.0
	for i in n:
		var x := 15.0 + (i % 4) * 7.6
		var z := 14.0 + (i / 4) * 8.0
		var y := 72.0 + (i % 4) * 7.4
		var run := 182.0 - (i / 4) * 8.0
		var from := cx - 27.0 + (i % 4) * 6.0
		wire([Vector3(from, 56.0, run), Vector3(from, y, run), Vector3(x, y, run), Vector3(x, y, z), Vector3(x, top + (3 - i % 4) * 7.6, z), Vector3(l.det[0] + 46.0 + i * 40.0, top + (3 - i % 4) * 7.6, z)], 3.3, GREY, 14.0)
	if n > 0:
		var rows := 1.0 if n <= 4 else 2.0
		var wide := mini(n, 4) * 3.8
		var y := 170.0
		while y < top - 40.0:
			tie(Vector3(11.4 + wide, y, 10.0 + rows * 4.0), Vector3.UP, rows * 4.0, wide)
			y += 85.0


## Service from the right conduit to the main breaker, and from the panel to the switches' bus.
func _power(cab: Cabinet3D) -> void:
	var l := cab._l
	var o: Array = l.power
	var pn: Array = l.panel
	var right: float = l.w - 24.0
	if cab.kind != "rack_332":
		var cx := conduit_x(l, 3)
		for i in 3:
			var x: float = o[0] + 16.0 + i * 9.0
			var y := 104.0 + i * 8.0
			wire([Vector3(cx + 32.0 - i * 8.0, 56.0, 176.0), Vector3(cx + 32.0 - i * 8.0, y, 176.0), Vector3(x, y, 176.0), Vector3(x, y, o[2] + 18.0), Vector3(x, o[1] + 4.0, o[2] + 18.0)], 3.3, [GREEN, WHITE, BLACK][i], 16.0, 8)
		for i in 4:
			var x: float = o[0] + 48.0 + i * 9.0
			var y: float = o[1] - 26.0 - i * 8.0
			wire([Vector3(x, o[1] + 4.0, o[2] + 14.0), Vector3(x, y, o[2] + 14.0), Vector3(x, y, 47.0), Vector3(pn[0] + pn[2] - 14.0, y, 47.0)], 2.9, [BLACK, BLACK, WHITE, RED][i], 14.0, 8)
		for z: float in [o[2] - 40.0, 110.0]:
			tie(Vector3(o[0] + 61.5, o[1] - 38.0, z), Vector3.BACK, 17.0, 15.5)
	# The supply's 24 volts: red and black, back along the shelf and down with the rest.
	var s: Array = l.supply
	var level: float = 632.0 if cab.kind == "nema_p" else l.ls[0][1] + 134.0
	for i in 2:
		var x := right + 11.0 - i * 5.0
		wire([Vector3(s[0] + 140.0, s[1] + 9.0 + i * 6.0, s[2] + 150.0), Vector3(x, s[1] + 9.0 + i * 6.0, s[2] + 150.0), Vector3(x, s[1] + 9.0 + i * 6.0, 28.0), Vector3(x, level + 12.0, 28.0)], 2.0, [RED, BLACK][i], 12.0)


## In a rack the files plug into harnesses that run down both sides, behind the rails. Only the way from the output file to
## the field terminals is on a panel, which stands well forward of the back wall.
func _rack(cab: Cabinet3D) -> void:
	var l := cab._l
	var f: float = l.front
	_at = func(x: float, y: float, z: float) -> Vector3: return cab._p(x, y, z + f)
	_outputs(cab)
	_field(cab)
	_bars(cab)
	_at = cab._p
	# On the right: from the controller to the output file and the monitor. On the left: to the input file.
	loom([Vector3(300, 1400, 280), Vector3(580, 1400, 280), Vector3(580, 1400, 440), Vector3(580, 660, 440), Vector3(545, 660, 440)], 19, 2.2, LOGIC, 20.0, 85.0, 40.0)
	loom([Vector3(300, 1376, 280), Vector3(30, 1376, 280), Vector3(30, 1376, 440), Vector3(30, 1180, 440), Vector3(66, 1180, 440)], 12, 2.2, LOGIC, 20.0, 85.0, 40.0)
	loom([Vector3(66, 850, 440), Vector3(30, 850, 440), Vector3(30, 560, 440), Vector3(66, 560, 440)], 7, 2.6, [RED, BLACK, WHITE], 18.0, 85.0, 30.0)
	# The loops, and whatever else watches the street, come up on the left.
	var cx := conduit_x(l, 0)
	for i in cab.site.cards_n():
		var x := 16.0 + (i % 4) * 7.6
		var z := 380.0 + (i / 4) * 8.0
		var y := 72.0 + (i % 4) * 7.4
		wire([Vector3(cx - 27.0 + (i % 4) * 6.0, 56.0, 442.0 - (i / 4) * 8.0), Vector3(cx - 27.0 + (i % 4) * 6.0, y, 442.0 - (i / 4) * 8.0), Vector3(x, y, 442.0 - (i / 4) * 8.0), Vector3(x, y, z), Vector3(x, l.det[1] + 26.0, z), Vector3(l.det[0] + 20.0 + i * 40.0, l.det[1] + 26.0, z)], 3.3, GREY, 14.0)
	# Service: up the right side to the block over the breakers.
	var px: float = l.power[0]
	var sx := conduit_x(l, 3)
	for i in 3:
		var x := 566.0 + i * 9.0
		var y := 104.0 + i * 8.0
		wire([Vector3(sx + 32.0 - i * 8.0, 56.0, 436.0), Vector3(sx + 32.0 - i * 8.0, y, 436.0), Vector3(x, y, 436.0), Vector3(x, y, 400.0), Vector3(x, 965.0 + i * 8.0, 400.0), Vector3(px + 30.0 + i * 15.0, 965.0 + i * 8.0, 400.0), Vector3(px + 30.0 + i * 15.0, 940.0, 400.0)], 3.3, [GREEN, WHITE, BLACK][i], 16.0, 8)


## The loom across the inside of the door, from the switches to the hinge and down it.
static func door(cab: Cabinet3D) -> ArrayMesh:
	var w := Wiring.new(cab._d)
	var wide: float = cab._l.w
	w.loom([Vector3(wide * 0.5 + 143.0, 930.0, -14.0), Vector3(wide - 34.0, 930.0, -14.0), Vector3(wide - 34.0, 184.0, -14.0), Vector3(wide - 10.0, 184.0, -14.0)], 7, 2.6, LOGIC, 20.0, 80.0, 40.0)
	return w.mesh()
