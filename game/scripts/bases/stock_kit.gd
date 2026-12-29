class_name StockKit
extends Props.Parts
## The geometry kit of Props, with every material in one surface: colour, finish and what a thing is made of are
## kept in its points. What a shop holds can then be drawn at once, however many kinds of thing it is. A piece
## that is needed often is made once and stamped wherever it stands.

## name: [colour, roughness, metal, shine (below zero: without power as well), what it is made of (see stock.gdshader)]
const LOOKS := {
	"cone": [Color(0.93, 0.27, 0.04), 0.55, 0.0, -0.10, 10.0], "collar": [Color(0.93, 0.93, 0.90), 0.35, 0.0, -0.10, 10.0],
	"sheet_orange": [Color(0.95, 0.36, 0.04), 0.4, 0.0, -0.10, 10.0], "sheet_yellow": [Color(0.97, 0.76, 0.05), 0.4, 0.0, -0.08, 10.0],
	"sheet_white": [Color(0.93, 0.94, 0.92), 0.4, 0.0, -0.06, 10.0], "sheet_red": [Color(0.72, 0.05, 0.06), 0.4, 0.0, -0.08, 10.0],
	"sheet_green": [Color(0.0, 0.40, 0.24), 0.4, 0.0, -0.06, 10.0], "sheet_blue": [Color(0.0, 0.25, 0.58), 0.4, 0.0, -0.06, 10.0],
	"ink": [Color(0.04, 0.04, 0.045), 0.55, 0.0],
	"wood": [Color(0.70, 0.54, 0.35), 0.9, 0.0, 0.0, 1.0], "wood_grey": [Color(0.50, 0.46, 0.40), 0.95, 0.0, 0.0, 1.0],
	"creosote": [Color(0.30, 0.215, 0.15), 0.93, 0.0, 0.0, 1.0], "ply": [Color(0.74, 0.60, 0.42), 0.8, 0.0, 0.0, 1.0],
	"galv": [Color(0.62, 0.64, 0.65), 0.55, 0.5, 0.0, 4.0], "zinc": [Color(0.70, 0.72, 0.73), 0.42, 0.55, 0.0, 4.0],
	"concrete": [Color(0.60, 0.59, 0.56), 0.95, 0.0, 0.0, 5.0], "precast": [Color(0.68, 0.67, 0.64), 0.95, 0.0, 0.0, 5.0],
	"stone": [Color(0.50, 0.49, 0.47), 0.95, 0.0, 0.0, 6.0], "gravel": [Color(0.56, 0.50, 0.42), 0.95, 0.0, 0.0, 6.0],
	"millings": [Color(0.20, 0.195, 0.19), 0.95, 0.0, 0.0, 6.0], "earth": [Color(0.32, 0.23, 0.15), 1.0, 0.0, 0.0, 6.0],
	"sand": [Color(0.72, 0.60, 0.42), 1.0, 0.0, 0.0, 7.0], "salt": [Color(0.83, 0.84, 0.84), 0.85, 0.0, 0.0, 7.0],
	"fibre": [Color(0.86, 0.32, 0.06), 0.5, 0.0],
	"yard_yellow": [Color(0.86, 0.60, 0.07), 0.6, 0.0, 0.0, 8.0], "yard_orange": [Color(0.86, 0.32, 0.06), 0.6, 0.0, 0.0, 8.0],
	"yard_blue": [Color(0.10, 0.24, 0.44), 0.6, 0.0, 0.0, 8.0], "yard_green": [Color(0.12, 0.30, 0.20), 0.6, 0.0, 0.0, 8.0],
	"yard_red": [Color(0.48, 0.12, 0.09), 0.6, 0.0, 0.0, 8.0], "yard_grey": [Color(0.44, 0.46, 0.47), 0.6, 0.0, 0.0, 8.0],
	"yard_white": [Color(0.80, 0.80, 0.77), 0.6, 0.0, 0.0, 8.0], "rusty": [Color(0.36, 0.23, 0.17), 0.9, 0.0, 0.0, 8.0],
	"worn": [Color(0.70, 0.71, 0.71), 0.30, 0.85], "blade": [Color(0.40, 0.40, 0.41), 0.5, 0.7, 0.0, 8.0],
	"jacket": [Color(0.07, 0.07, 0.075), 0.6, 0.0], "copper": [Color(0.80, 0.46, 0.27), 0.3, 0.9],
	"glaze": [Color(0.34, 0.12, 0.07), 0.12, 0.0], "glaze_grey": [Color(0.60, 0.62, 0.63), 0.15, 0.0],
	"unit_green": [Color(0.17, 0.27, 0.20), 0.5, 0.0], "unit_grey": [Color(0.58, 0.60, 0.61), 0.5, 0.0],
	"ductile": [Color(0.10, 0.10, 0.105), 0.6, 0.0], "pvc_blue": [Color(0.16, 0.36, 0.62), 0.42, 0.0],
	"pvc_green": [Color(0.18, 0.45, 0.30), 0.42, 0.0], "pvc_white": [Color(0.86, 0.87, 0.87), 0.42, 0.0], "pvc_grey": [Color(0.48, 0.50, 0.52), 0.45, 0.0],
	"hydrant": [Color(0.74, 0.08, 0.05), 0.45, 0.0], "bronze": [Color(0.62, 0.44, 0.22), 0.35, 0.8],
	"tyre": [Color(0.09, 0.09, 0.092), 0.93, 0.0], "cab_glass": [Color(0.09, 0.115, 0.13), 0.05, 0.0],
	"dark": [Color(0.13, 0.13, 0.14), 0.6, 0.0], "charcoal": [Color(0.20, 0.205, 0.22), 0.55, 0.0],
	"body_alu": [Color(0.72, 0.73, 0.73), 0.45, 0.7], "inner": [Color(0.80, 0.81, 0.81), 0.55, 0.0], "ivory": [Color(0.90, 0.87, 0.77), 0.6, 0.0],
	"pcb": [Color(0.08, 0.36, 0.18), 0.4, 0.0], "strip": [Color(0.12, 0.12, 0.125), 0.5, 0.0],
	"hose_yellow": [Color(0.88, 0.70, 0.16), 0.9, 0.0, 0.0, 9.0], "hose_white": [Color(0.84, 0.81, 0.72), 0.9, 0.0, 0.0, 9.0], "hose_red": [Color(0.62, 0.10, 0.07), 0.9, 0.0, 0.0, 9.0],
	"cloth": [Color(0.17, 0.18, 0.21), 1.0, 0.0, 0.0, 9.0], "tarp": [Color(0.12, 0.30, 0.55), 0.55, 0.0],
	"cushion": [Color(0.10, 0.105, 0.115), 0.95, 0.0, 0.0, 9.0], "stripe_floor": [Color(0.86, 0.66, 0.10), 0.6, 0.0],
	"gloss_black": [Color(0.13, 0.13, 0.135), 0.35, 0.0], "w_shell": [Color(0.10, 0.10, 0.105), 0.5, 0.0],
	"clear_relay": [Color(0.62, 0.64, 0.60), 0.15, 0.0], "filter_media": [Color(0.62, 0.62, 0.58), 1.0, 0.0, 0.0, 9.0],
	"led_green": [Color(0.15, 1.0, 0.35), 0.3, 0.0, 2.6], "led_red": [Color(1.0, 0.12, 0.08), 0.3, 0.0, 2.6], "led_amber": [Color(1.0, 0.62, 0.10), 0.3, 0.0, 2.6],
	"blink_green": [Color(0.15, 1.0, 0.35), 0.3, 0.0, 2.6, 21.0], "blink_amber": [Color(1.0, 0.62, 0.10), 0.3, 0.0, 2.6, 21.0],
	"lcd": [Color(0.45, 0.72, 0.36), 0.3, 0.0, 0.9], "scope": [Color(0.12, 0.55, 0.62), 0.2, 0.0, 0.9],
	"glass": [Color(0.55, 0.60, 0.61), 0.05, 0.0], "mirror": [Color(0.80, 0.84, 0.85), 0.05, 1.0], "flame": [Color(1.0, 0.6, 0.2), 0.5, 0.0],
	"oak": [Color(0.60, 0.44, 0.28), 0.5, 0.0, 0.0, 1.0], "walnut": [Color(0.42, 0.28, 0.18), 0.42, 0.0, 0.0, 1.0],
	"pallet": [Color(0.66, 0.53, 0.36), 0.9, 0.0, 0.0, 1.0],
	"v:head": [Color(0.80, 0.82, 0.84), 0.12, 0.3], "v:tail": [Color(0.45, 0.03, 0.03), 0.2, 0.0],
}

static var _looks := {}
static var _pieces := {}
static var _font := {}

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()


## [colour, (roughness, metal), (shine, made of)] of a name. "#rrggbb" is a paint of that colour.
static func look(name: String) -> Array:
	if _looks.has(name):
		return _looks[name]
	var f: Array
	if LOOKS.has(name):
		f = LOOKS[name]
	elif name.begins_with("#"):
		f = [Color.html(name), 0.45, 0.0]
	elif Props.GLOWS.has(name):
		f = [Props.GLOWS[name][1], 0.3, 0.0, Props.GLOWS[name][2]]
	elif Props.FINISHES.has(name):
		f = Props.FINISHES[name]
	elif Furniture.FINISHES.has(name):
		f = Furniture.FINISHES[name]
	elif Equipment.FINISHES.has(name):
		f = Equipment.FINISHES[name]
	elif name.begins_with("hw:"):
		f = _of(Hardware.mat(name.substr(3)))
	elif name.begins_with("v:wheel"):
		f = Vehicles.WHEEL[int(name.substr(7))]
	elif name == "v:glass":
		f = Vehicles.PANE
	elif name.begins_with("v:"):
		f = _of(Vehicles.mat(name.substr(2)))
	else:
		push_error("No such finish: " + name)
		f = [Color.MAGENTA, 0.5, 0.0]
	_looks[name] = [f[0], Vector2(f[1], f[2]), Vector2(f[3] if f.size() > 3 else 0.0, f[4] if f.size() > 4 else 0.0)]
	return _looks[name]


static func _of(m: Material) -> Array:
	if m is ShaderMaterial and m.get_shader_parameter("color") is Color:
		return [m.get_shader_parameter("color"), m.get_meta("rough", 0.68), 0.0]
	var s := m as StandardMaterial3D
	return [s.albedo_color, s.roughness, s.metallic] if s else [Color(0.5, 0.5, 0.5), 0.5, 0.0]


## Every shape of the kit comes down to this.
func face(mat: String, a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3) -> void:
	var l := look(mat)
	var made: Vector2 = l[2]
	var qa := at * a
	var qb := at * b
	var qd := at * d
	if made.y == 1.0:
		# The grain runs along a plank.
		var far := Vector3.ZERO
		for e: Vector3 in [qb - qa, qd - qb, qa - qd]:
			if e.length_squared() > far.length_squared():
				far = e
		made.y += far.abs().max_axis_index()
	var flip := (b - a).cross(d - a).dot(na + nb + nd) > 0.0
	v.append(qa)
	n.append((at.basis * na).normalized())
	v.append(qd if flip else qb)
	n.append((at.basis * (nd if flip else nb)).normalized())
	v.append(qb if flip else qd)
	n.append((at.basis * (nb if flip else nd)).normalized())
	var paint: Color = l[0]
	var finish: Vector2 = l[1]
	for i in 3:
		c.append(paint)
		uv.append(finish)
		uv2.append(made)


## A round shape about the line from a to b: [radius, how far along] pairs.
func lathe(mat: String, a: Vector3, b: Vector3, line: Array, segs := 16) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	var keep := at
	at = at * Transform3D(Basis(x, y, x.cross(y)), a)
	turn(mat, Vector3.ZERO, line, segs)
	at = keep


## A pipe through points.
func pipe(mat: String, pts: Array, r: float, segs := 8) -> void:
	for i in pts.size() - 1:
		rod(mat, pts[i], pts[i + 1], r, segs)
		if i > 0:
			ball(mat, pts[i], r, 1.0, segs)


## A box between two points as a bar with a square section.
func bar(mat: String, a: Vector3, b: Vector3, w: float, h: float) -> void:
	var z := (b - a).normalized()
	var x := (Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).cross(z).normalized()
	var keep := at
	at = at * Transform3D(Basis(x, z.cross(x), z), a)
	box(mat, Vector3(-w / 2, -h / 2, 0), Vector3(w / 2, h / 2, a.distance_to(b)), 0.003)
	at = keep


## A box whose top is drawn in: `front`, `back` and `side` metres at the top, for the bodies of machines.
func hull(mat: String, lo: Vector3, hi: Vector3, front := 0.0, back := 0.0, side := 0.0) -> void:
	var b := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)]
	var t := [Vector3(lo.x + side, hi.y, lo.z + front), Vector3(hi.x - side, hi.y, lo.z + front), Vector3(hi.x - side, hi.y, hi.z - back), Vector3(lo.x + side, hi.y, hi.z - back)]
	var mid := (lo + hi) / 2.0
	for q: Array in [[b[0], b[1], t[1], t[0]], [b[1], b[2], t[2], t[1]], [b[2], b[3], t[3], t[2]], [b[3], b[0], t[0], t[3]], [t[0], t[1], t[2], t[3]], [b[0], b[1], b[2], b[3]]]:
		var nn: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
		if nn.dot((q[0] + q[1] + q[2] + q[3]) / 4.0 - mid) < 0.0:
			nn = -nn
		quad(mat, q[0], q[1], q[2], q[3], nn)


## A machine's wheel about the x axis, its outside toward the sign of at.x.
func wheel(p: Vector3, r: float, w: float, rim := "yard_yellow") -> void:
	var s := signf(p.x)
	var a := p - Vector3(s * w / 2, 0, 0)
	lathe("tyre", a, a + Vector3(s, 0, 0), [[r * 0.55, 0.0], [r * 0.93, 0.0], [r, w * 0.14], [r, w * 0.86], [r * 0.93, w], [r * 0.60, w], [r * 0.56, w * 0.92]], 24)
	lathe(rim, a, a + Vector3(s, 0, 0), [[r * 0.57, w * 0.92], [r * 0.50, w * 0.70], [r * 0.22, w * 0.62], [r * 0.20, w * 0.80], [0.0, w * 0.82]], 18)
	for i in 14:
		var q := Vector2.from_angle(TAU * i / 14.0)
		bar("tyre", p + Vector3(-w * 0.40, q.x * (r + 0.004), q.y * (r + 0.004)), p + Vector3(w * 0.40, q.rotated(0.16).x * (r + 0.004), q.rotated(0.16).y * (r + 0.004)), r * 0.12, r * 0.05)
	for i in 8:
		var q := Vector2.from_angle(TAU * i / 8.0) * r * 0.32
		rod("worn", p + Vector3(s * w * 0.12, q.x, q.y), p + Vector3(s * w * 0.20, q.x, q.y), r * 0.03, 6)


## A crawler track along z at x: its half length, height and width.
func track(x: float, half: float, h: float, w: float) -> void:
	var r := h / 2
	var pts := []
	for i in 9:
		var a := -PI / 2 + PI * i / 8.0
		pts.append(Vector2(half - r + cos(a) * r, r + sin(a) * r))
	for i in 9:
		var a := PI / 2 + PI * i / 8.0
		pts.append(Vector2(-half + r + cos(a) * r, r + sin(a) * r))
	for i in pts.size():
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		bar("tyre", Vector3(x, p.y, p.x), Vector3(x, q.y, q.x), w, 0.05)
		var n := maxi(1, int(p.distance_to(q) / 0.14))
		for j in n:
			var m := p.lerp(q, (j + 0.5) / n)
			var o := (q - p).orthogonal().normalized()
			box("rusty", Vector3(x - w / 2 - 0.01, m.y - o.y * 0.03 - 0.018, m.x - o.x * 0.03 - 0.018), Vector3(x + w / 2 + 0.01, m.y - o.y * 0.03 + 0.018, m.x - o.x * 0.03 + 0.018), 0.0)
	box("dark", Vector3(x - w * 0.35, r * 0.55, -half + r), Vector3(x + w * 0.35, h - 0.06, half - r), 0.01)
	for i in 5:
		var z := lerpf(-half + r, half - r, i / 4.0)
		rod("yard_grey", Vector3(x - w * 0.45, r * (1.0 if i in [0, 4] else 0.62), z), Vector3(x + w * 0.45, r * (1.0 if i in [0, 4] else 0.62), z), r * (0.74 if i in [0, 4] else 0.42), 14)


## A flat outline in the plane facing -Z with some thickness.
func sheet(mat: String, back: String, outline: PackedVector2Array, z: float, thick := 0.003) -> void:
	flat(mat, outline, z)
	var keep := at
	at = at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0))
	var other := PackedVector2Array()
	for q in outline:
		other.append(Vector2(-q.x, q.y))
	flat(back, other, -z - thick)
	at = keep


## A road sign as SignBoard makes it, turned to face -Z.
func board(m: ArrayMesh) -> void:
	var q := m.surface_get_arrays(0)
	var p: PackedVector3Array = q[Mesh.ARRAY_VERTEX]
	var out: PackedVector3Array = q[Mesh.ARRAY_NORMAL]
	var pic: PackedVector2Array = q[Mesh.ARRAY_TEX_UV]
	var ground: PackedColorArray = q[Mesh.ARRAY_COLOR]
	var bare: Array = look("body_alu")
	var x := at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	for i in p.size():
		var metal := ground[i].a < 0.75
		v.append(x * p[i])
		n.append((x.basis * out[i]).normalized())
		c.append(bare[0] if metal else ground[i])
		uv.append(bare[1] if metal else pic[i])
		uv2.append(Vector2(0, 0) if metal else Vector2(0, 11.0 if pic[i] != Vector2.ZERO else 12.0))


static var _face: SystemFont


static func _letters() -> Font:
	if _face == null:
		_face = SystemFont.new()
		_face.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "DejaVu Sans"])
		_face.font_weight = 700
	return _face


## Lettering that faces -Z, its middle at p, `cap` metres high.
func text(mat: String, t: String, cap: float, p: Vector3, max_w := 0.0) -> void:
	if not _font.has(t):
		var tm := TextMesh.new()
		tm.font = _letters()
		tm.font_size = 64
		tm.pixel_size = 1.0 / (0.70 * 64.0)
		tm.depth = 0.0
		tm.curve_step = 1.5
		tm.text = t
		_font[t] = tm.get_mesh_arrays()
	var a: Array = _font[t]
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
		return
	var w := 0.0
	for q: Vector3 in a[Mesh.ARRAY_VERTEX]:
		w = maxf(w, absf(q.x) * 2.0)
	var sx := cap
	if max_w > 0.0 and w * cap > max_w:
		sx = max_w / w
	add_arrays(a, look(mat), Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(sx, cap, 1.0)), p))


## Adds a surface of any mesh in one finish.
func add_arrays(a: Array, l: Array, by := Transform3D.IDENTITY) -> void:
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	if a[Mesh.ARRAY_INDEX] != null and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		var p2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		for i: int in a[Mesh.ARRAY_INDEX]:
			p2.append(pts[i])
			n2.append(nor[i])
		pts = p2
		nor = n2
	for i in nor.size():
		if not nor[i].is_finite() or nor[i].length_squared() < 0.25:
			nor[i] = Vector3.UP
	var x := at * by
	v.append_array(x * pts)
	n.append_array(Transform3D(x.basis.orthonormalized(), Vector3.ZERO) * nor)
	var m := c.size()
	c.resize(m + pts.size())
	uv.resize(c.size())
	uv2.resize(c.size())
	for i in range(m, c.size()):
		c[i] = l[0]
		uv[i] = l[1]
		uv2[i] = l[2]


## Takes in what the signal hardware kit has made.
func take(kit: Dictionary, prefix := "hw:") -> void:
	for key: String in kit:
		if key.ends_with("-"):
			continue          # the simple version of parts that are here in full
		var st: SurfaceTool = kit[key]
		st.generate_normals()
		add_arrays(st.commit_to_arrays(), look(prefix + key.trim_suffix("+")))


## Takes in a vehicle, painted.
func vehicle(kind: String, paint := Color(0.86, 0.86, 0.84)) -> void:
	for q: Array in Vehicles.surfaces(kind):
		if q[0] == "livery":
			# Every corner has its own color here.
			var from := c.size()
			add_arrays(q[1], look("v:livery"))
			var own: PackedColorArray = q[1][Mesh.ARRAY_COLOR]
			var index: PackedInt32Array = q[1][Mesh.ARRAY_INDEX]
			for i in index.size():
				c[from + i] = Color(own[index[i]].linear_to_srgb(), 1.0)
			continue
		if q[0] == "wheel":
			_wheels(q[1])
			continue
		add_arrays(q[1], [paint, Vector2(0.28, 0.2), Vector2.ZERO] if q[0] == "paint" else look("v:" + str(q[0])))


## The wheels of one, which the game's own shader would paint: each part in its color, and spokes on a face that has them.
func _wheels(a: Array) -> void:
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var off: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var code: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var of := {}                     # what it is made of -> its corners
	var hubs := {}                   # the middle of a face -> its radius
	for i: int in a[Mesh.ARRAY_INDEX]:
		var n := int(fmod(code[i].y, Vehicles.STEERS))
		if n > 7:
			var hub := (pts[i] - Vector3(code[i].x, off[i].x, off[i].y)).snappedf(0.001)
			hubs[hub] = [fmod(code[i].y, 1.0), maxf(absf(code[i].x), hubs[hub][1] if hubs.has(hub) else 0.0)]
			n = 3
		if not of.has(n):
			of[n] = PackedInt32Array()
		(of[n] as PackedInt32Array).append(i)
	for n: int in of:
		var part := a.duplicate()
		part[Mesh.ARRAY_INDEX] = of[n]
		add_arrays(part, look("v:wheel%d" % n))
	for at_: Vector3 in hubs:
		var r: float = hubs[at_][0]
		var s := signf(at_.x)
		var x: float = at_.x + s * (float(hubs[at_][1]) + 0.004)
		for k in 5:
			var t := TAU * k / 5.0
			var u := Vector3(0, sin(t), cos(t)) * r
			var w := Vector3(0, cos(t), -sin(t)) * r
			var mid := Vector3(x, at_.y, at_.z)
			var c := [mid + u * 0.05 - w * 0.10, mid + u * 0.05 + w * 0.10, mid + u * 0.64 + w * 0.07, mid + u * 0.64 - w * 0.07]
			var out := Vector3(s, 0, 0)
			face("v:wheel1", c[0], c[1], c[2], out, out, out)
			face("v:wheel1", c[0], c[2], c[3], out, out, out)


## Puts another kit's shapes here.
func stamp(o: StockKit, by := Transform3D.IDENTITY) -> void:
	var x := at * by
	v.append_array(x * o.v)
	n.append_array(Transform3D(x.basis.orthonormalized(), Vector3.ZERO) * o.n)
	c.append_array(o.c)
	uv.append_array(o.uv)
	uv2.append_array(o.uv2)


## A piece made once: `make` fills an empty kit.
static func forget() -> void:
	_looks.clear()
	_pieces.clear()


static func piece(name: String, make: Callable) -> StockKit:
	if not _pieces.has(name):
		var k := StockKit.new()
		k.rng.seed = hash(name)
		make.call(k)
		_pieces[name] = k
	return _pieces[name]


func model(name: String, s: Vector3, o := {}) -> void:
	var keep := at
	if Furniture.has(name):
		Furniture.make(name, self, s, o)
	elif Equipment.has(name):
		Equipment.make(name, self, s, o)
	else:
		Callable(Props, "_" + name).call(self, s, o)
	at = keep


func whole() -> ArrayMesh:
	var m := ArrayMesh.new()
	if not v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	return m


func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	return a
