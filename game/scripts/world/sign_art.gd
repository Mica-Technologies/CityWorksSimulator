class_name SignArt
extends RefCounted
## The signs along the roads, by their numbers in the manual, each one mesh (see SignBoard). And plain plates with a few
## words for what is not a road sign: a notice on a cabinet, a fence or a door.

const BEFORE := 0.024          # from the middle of a post to the plate on the front of it, which is placed to the centimeter
const BARE := Color(0.60, 0.62, 0.63, 0.5)  # the aluminium of the back; half clear says so to sign.gdshader
static var _plates := {}
static var _sheet: ShaderMaterial


# ---------------------------------------------------------------- names of streets

## What stands beside a name in smaller letters: which end of the street it is, and what kind.
const ENDS: Array[String] = ["N", "S", "E", "W", "NE", "NW", "SE", "SW"]
const KINDS: Array[String] = ["St", "Ave", "Rd", "Dr", "Ln", "Blvd", "Way", "Ct", "Pl", "Pkwy", "Hwy", "Cir", "Ter", "Trl", "Sq", "Loop", "Path", "Expy", "Aly", "Row"]


## A name as its sign has it: [[words, how tall beside the name], ...].
static func parts(name: String) -> Array:
	var w := Array(name.split(" ", false))
	var out := []
	if w.size() > 1 and w[0] in ENDS:
		out.append([w.pop_front(), 0.75])
	var last := []
	while w.size() > 1 and (w[-1] in KINDS or w[-1] in ENDS):
		last.push_front(w.pop_back())
	out.append([" ".join(w), 1.0])
	if last:
		out.append([" ".join(last), 0.75])
	return out


## The name along the middle of a board, both sides. Returns how wide it has to be: `least`, or more in steps of six inches.
static func _name(b: SignBoard, name: String, cap: float, margin: float, least: float, usual: float, most: float, draw: bool, w := 0.0) -> float:
	var list := parts(name)
	var gap := cap * 0.55
	var wide := func(series: String) -> float:
		var x := gap * (list.size() - 1)
		for q: Array in list:
			x += SignBoard.width(q[0], series) * cap * float(q[1])
		return x
	var series := "D"
	for s: String in ["C", "B"]:
		if wide.call(series) + 2.0 * margin > usual:
			series = s
	var need: float = wide.call(series)
	if not draw:
		return clampf(ceilf((need + 2.0 * margin) / 0.1524) * 0.1524, least, most)
	var k := minf(1.0, (w - 2.0 * margin) / need)
	for back: bool in [false, true]:
		var x := -need * k / 2.0
		for q: Array in list:
			x = b.run(q[0], cap * float(q[1]), Vector2(x, -cap / 2.0), SignBoard.WHITE, SignBoard.GREEN, series, back, 2, k) + gap * k
	return w


## A street's name on a green blade, read from both sides: 8 in high with 4 in capitals, or in the same proportions.
static func blade(root: Node3D, name: String, height := 0.2032) -> float:
	var k := height / 0.2032
	var w := _name(null, name, 0.1016 * k, 0.051 * k, 0.61, 1.22 * k, 2.75, false)
	root.add_child(SignBoard.node("blade %s %s" % [name, height], func(b: SignBoard) -> void:
		b.panel(w, height, SignBoard.GREEN, SignBoard.WHITE, 0.0095 * k, 0.038, true)
		_name(b, name, 0.1016 * k, 0.051 * k, 0.61, 1.22 * k, 2.75, true, w)))
	return w


static var _boxes := {}

## A street name in a box with a lamp in it, six feet long or as long as the name needs, that hangs under a mast arm.
static func lit_blade(root: Node3D, name: String) -> float:
	var cap := 0.254
	var w := _name(null, name, cap, 0.08, 1.83, 2.44, 2.75, false)
	if not _boxes.has(w):
		var kit := {}
		for y: float in [-0.27, 0.27]:
			Hardware.box(kit, "bare", Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(w / 2.0, 0.012, 0.068))
		for x: float in [-1.0, 1.0]:
			Hardware.box(kit, "bare", Transform3D(Basis.IDENTITY, Vector3(x * (w / 2.0 - 0.012), 0, 0)), Vector3(0.012, 0.27, 0.068))
			Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(x * w * 0.32, 0.33, 0)), Vector3(0.02, 0.06, 0.02))
		_boxes[w] = Hardware.commit(kit)
	var mi := MeshInstance3D.new()
	mi.mesh = _boxes[w]
	mi.visibility_range_end = SignBoard.REACH
	root.add_child(mi)
	root.add_child(SignBoard.node("lit %s" % name, func(b: SignBoard) -> void:
		for back: bool in [false, true]:
			b.patch(Vector2.ZERO, Vector2(w - 0.04, 0.52), SignBoard.GREEN, 0, back)
		_name(b, name, cap, 0.08, 1.83, 2.44, 2.75, true, w)
		b.deepen(0.058), true))
	return w


# ---------------------------------------------------------------- signs of the manual

## What a map calls a sign, where it is not its number.
const CODES := {"XBIKE": "R3-7bP", "NTOR": "R10-11a"}


static func speed(root: Node3D, mph: String) -> void:
	root.add_child(SignBoard.sign_("R2-1:" + mph))


## Under the STOP sign where every street stops.
static func all_way(root: Node3D) -> void:
	root.add_child(SignBoard.sign_("R1-3P"))


## The number of a sign of a street with a median, with the way its arrow points: `d` 1 is to the right.
static func code_of(l: Dictionary) -> String:
	if l.t == "R6-1":
		return "R6-1:%s%s" % ["L" if int(l.get("d", 1)) < 0 else "R", "48" if float(l.w) > 1.0 else ""]
	return CODES.get(l.t, l.t)


## The signs of a street with a median, by their numbers in the manual: `t` which one, `w` and `h` its size in metres, `d`
## which way a one-way arrow points, 1 to the right.
static func divided(root: Node3D, l: Dictionary) -> void:
	if l.t == "R15-1":
		crossbuck(root)
		return
	var size := Vector2(l.w, l.h)
	var code := code_of(l)
	if SignBoard.table().faces[code].has("turn"):
		size /= sqrt(2.0)                  # a map gives how wide it is from point to point
	root.add_child(SignBoard.sign_(code, size))


## The signs a street with bicycles has, by their numbers in the manual.
static func bike(root: Node3D, kind: String) -> void:
	root.add_child(SignBoard.sign_(CODES.get(kind, kind)))


## Two boards four feet long, one over the other, and white on the back as well.
static func crossbuck(root: Node3D) -> void:
	root.add_child(SignBoard.node("crossbuck", func(b: SignBoard) -> void:
		for q: Array in [["R15-1:RAILROAD", -PI / 4.0, 0.0], ["R15-1:CROSSING", PI / 4.0, 0.012]]:
			b.at = Transform3D(Basis(Vector3.BACK, q[1]), Vector3(0, 0, q[2]))
			b.face(q[0], Vector2.ZERO, true, false)
			b.patch(Vector2.ZERO, Vector2(1.2, 0.051), SignBoard.WHITE, 1, true)))


# ---------------------------------------------------------------- plates that are no road signs

## A plate w x h metres in the XY plane, facing +Z, with a border. It is one mesh: the border, the face inside it, and
## the bare aluminium of the edges and the back, unless both sides are lettered.
static func plate(root: Node3D, w: float, h: float, face: Color, border := Color.TRANSPARENT, z := 0.0, both := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _plate(w, h, face, border, both)
	mi.position.z = z
	mi.material_override = _sheeting()
	mi.visibility_range_end = 260.0
	root.add_child(mi)


static func _sheeting() -> ShaderMaterial:
	if _sheet == null:
		_sheet = ShaderMaterial.new()
		_sheet.shader = load("res://shaders/sign.gdshader")
	return _sheet


static func _plate(w: float, h: float, face: Color, border: Color, both: bool) -> ArrayMesh:
	var key := [w, h, face, border, both]
	if _plates.has(key):
		return _plates[key]
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rect := func(c: Color, n: Vector3, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
		t.set_color(c)
		t.set_normal(n)
		for p: Vector3 in [a, b, d, a, d, e]:
			t.add_vertex(p)
	var x := w / 2.0
	var y := h / 2.0
	var k := 0.002
	for s: float in [1.0, -1.0]:
		var bare := s < 0.0 and not both
		var n := Vector3(0, 0, s)
		if bare or border.a <= 0.0:
			rect.call(BARE if bare else face, n, Vector3(-x * s, y, k * s), Vector3(x * s, y, k * s), Vector3(x * s, -y, k * s), Vector3(-x * s, -y, k * s))
			continue
		var u := x - 0.011
		var v := y - 0.011
		rect.call(face, n, Vector3(-u * s, v, k * s), Vector3(u * s, v, k * s), Vector3(u * s, -v, k * s), Vector3(-u * s, -v, k * s))
		for q: Array in [[-x, x, v, y], [-x, x, -y, -v], [-x, -u, -v, v], [u, x, -v, v]]:
			rect.call(border, n, Vector3((q[0] if s > 0.0 else q[1]), q[3], k * s), Vector3((q[1] if s > 0.0 else q[0]), q[3], k * s), Vector3((q[1] if s > 0.0 else q[0]), q[2], k * s), Vector3((q[0] if s > 0.0 else q[1]), q[2], k * s))
	for s: float in [1.0, -1.0]:
		rect.call(BARE, Vector3(s, 0, 0), Vector3(x * s, y, k * s), Vector3(x * s, y, -k * s), Vector3(x * s, -y, -k * s), Vector3(x * s, -y, k * s))
		rect.call(BARE, Vector3(0, s, 0), Vector3(-x * s, y * s, -k), Vector3(x * s, y * s, -k), Vector3(x * s, y * s, k), Vector3(-x * s, y * s, k))
	_plates[key] = t.commit()
	return _plates[key]


static func text(root: Node3D, t: String, height: float, color: Color, at: Vector3, max_w := 0.0, back := false) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = UI.road_font()
	l.font_size = 72
	l.pixel_size = height / 51.0
	if max_w > 0.0:
		var w := UI.road_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x * l.pixel_size
		if w > max_w:
			l.scale.x = max_w / w
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = at
	if back:
		l.rotation.y = PI
	l.visibility_range_end = 140.0
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	root.add_child(l)
	return l
