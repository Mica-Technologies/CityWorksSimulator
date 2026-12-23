class_name Furniture
## Furniture for the hotel, the schools, the offices and the store, in the same frame as Props:
## metres, the middle of the box's floor side at the origin, y up, the front facing -Z.

const FINISHES := {
	"fabric_blue": [Color(0.13, 0.20, 0.30), 0.95, 0.0], "fabric_teal": [Color(0.12, 0.30, 0.31), 0.95, 0.0],
	"fabric_grey": [Color(0.36, 0.36, 0.37), 0.95, 0.0], "fabric_sand": [Color(0.62, 0.54, 0.43), 0.95, 0.0],
	"fabric_rust": [Color(0.52, 0.24, 0.13), 0.95, 0.0], "rug": [Color(0.20, 0.24, 0.31), 1.0, 0.0],
	"rug_edge": [Color(0.66, 0.58, 0.44), 1.0, 0.0], "marble": [Color(0.86, 0.85, 0.82), 0.12, 0.0],
	"board_white": [Color(0.94, 0.95, 0.95), 0.12, 0.0], "board_green": [Color(0.08, 0.20, 0.15), 0.85, 0.0],
	"laminate": [Color(0.74, 0.64, 0.48), 0.45, 0.0], "laminate_grey": [Color(0.66, 0.67, 0.68), 0.45, 0.0],
	"locker_blue": [Color(0.12, 0.25, 0.43), 0.42, 0.2], "locker_red": [Color(0.45, 0.10, 0.10), 0.42, 0.2],
	"locker_green": [Color(0.14, 0.33, 0.24), 0.42, 0.2], "locker_grey": [Color(0.48, 0.50, 0.52), 0.42, 0.2],
	"book_a": [Color(0.42, 0.10, 0.09), 0.8, 0.0], "book_b": [Color(0.10, 0.20, 0.36), 0.8, 0.0],
	"book_c": [Color(0.12, 0.29, 0.18), 0.8, 0.0], "book_d": [Color(0.68, 0.52, 0.22), 0.8, 0.0],
	"book_e": [Color(0.66, 0.64, 0.58), 0.8, 0.0], "lab_top": [Color(0.05, 0.05, 0.055), 0.35, 0.0],
	"orange": [Color(0.80, 0.33, 0.06), 0.6, 0.0], "pink": [Color(0.75, 0.35, 0.42), 0.6, 0.0],
	"skin_wall": [Color(0.78, 0.75, 0.68), 0.7, 0.0], "log": [Color(0.16, 0.10, 0.06), 0.95, 0.0],
	"rack_blue": [Color(0.10, 0.20, 0.42), 0.4, 0.3], "rack_orange": [Color(0.75, 0.30, 0.05), 0.4, 0.3],
	"pallet": [Color(0.60, 0.47, 0.31), 0.9, 0.0], "wrap": [Color(0.78, 0.80, 0.82), 0.25, 0.0],
}
const BOOKS := ["book_a", "book_b", "book_c", "book_d", "book_e"]
static var _known := {}
const GOODS := ["red", "blue", "yellow", "green", "white", "orange", "pink", "cream", "book_b", "card"]


static func has(model: String) -> bool:
	if _known.is_empty():
		for m in load("res://scripts/life/furniture.gd").get_script_method_list():
			_known[m.name] = true
	return _known.has("_" + model)


static func make(model: String, k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	Callable(Furniture, "_" + model).call(k, s, o)


static func _legs4(k: Props.Parts, mat: String, hx: float, hz: float, top: float, r := 0.018) -> void:
	for x in [-hx, hx]:
		for z in [-hz, hz]:
			k.rod(mat, Vector3(x, 0, z), Vector3(x, top, z), r)


## A row of books along x between x0 and x1, standing on y, their spines facing -Z at z.
static func _books(k: Props.Parts, x0: float, x1: float, y: float, h: float, z: float, d: float) -> void:
	var x := x0
	while x < x1 - 0.05:
		if k.rng.randf() < 0.07:
			x += k.rng.randf_range(0.05, 0.18)
			continue
		var w := k.rng.randf_range(0.02, 0.05)
		var t := h * k.rng.randf_range(0.68, 0.95)
		k.box(BOOKS[k.rng.randi() % BOOKS.size()], Vector3(x, y, z + k.rng.randf() * 0.02), Vector3(minf(x + w - 0.002, x1), y + t, z + d), 0.0)
		x += w


## Goods on a shelf: rows of boxes, tins and bottles of one kind side by side.
static func _goods(k: Props.Parts, x0: float, x1: float, y: float, h: float, z: float, d: float) -> void:
	var x := x0 + 0.01
	while x < x1 - 0.071:
		var w := k.rng.randf_range(0.07, 0.20)
		var t := h * k.rng.randf_range(0.45, 0.88)
		var mat: String = GOODS[k.rng.randi() % GOODS.size()]
		var n := k.rng.randi_range(2, 4)
		var round := w < 0.11
		for i in n:
			if x + w > x1:
				break
			if round:
				k.cyl(mat, Vector3(x + w / 2.0, y, z + w / 2.0), w / 2.0 - 0.004, t, 8)
				k.cyl("white", Vector3(x + w / 2.0, y + t * 0.3, z + w / 2.0), w / 2.0 - 0.003, t * 0.35, 8)
			else:
				k.box(mat, Vector3(x, y, z), Vector3(x + w - 0.006, y + t, z + d), 0.0)
				k.box("white" if mat != "white" else "blue", Vector3(x + w * 0.15, y + t * 0.45, z - 0.0015), Vector3(x + w * 0.8, y + t * 0.75, z), 0.0)
			x += w


# ---------------------------------------------------------------- hotel

## The front desk: panelled in walnut with a lit toe, a stone counter guests lean on and a lower
## work top behind it with two screens and a phone.
static func _reception(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("black", Vector3(-hx + 0.06, 0, -hz + 0.08), Vector3(hx - 0.06, 0.09, -hz + 0.30), 0.0)
	k.box("lens_warm", Vector3(-hx + 0.08, 0.075, -hz + 0.072), Vector3(hx - 0.08, 0.088, -hz + 0.08), 0.0)
	k.box("walnut", Vector3(-hx, 0.09, -hz + 0.04), Vector3(hx, s.y - 0.05, -hz + 0.30), 0.004)
	var n := maxi(2, int(s.x / 0.8))
	for i in n:
		var a := -hx + s.x * i / n + 0.05
		Props._raised_panel(k, "walnut", a, a + s.x / n - 0.10, 0.18, s.y - 0.14, -hz + 0.04)
	k.box("marble", Vector3(-hx - 0.03, s.y - 0.05, -hz), Vector3(hx + 0.03, s.y, -hz + 0.36), 0.006)
	k.box("walnut", Vector3(-hx, 0.70, -hz + 0.30), Vector3(hx, 0.74, hz), 0.004)
	for x in [-hx, hx - 0.03]:
		k.box("walnut", Vector3(x, 0, -hz + 0.30), Vector3(x + 0.03, 0.70, hz), 0.003)
	var keep := k.at
	for x in ([-s.x * 0.25, s.x * 0.25] if s.x > 2.0 else [0.0]):
		k.at = keep * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.74, hz - 0.34))
		Props._monitor(k, Vector3(0, 0, -0.02))
	k.at = keep
	Props._phone(k, Vector3(0.0, s.y, -hz + 0.2) if s.x > 2.0 else Vector3(-hx + 0.2, s.y, -hz + 0.2))
	k.turn("brass", Vector3(hx * 0.6, s.y, -hz + 0.14), [[0.0, 0.0], [0.045, 0.0], [0.045, 0.008], [0.036, 0.03], [0.012, 0.045], [0.006, 0.052], [0.006, 0.06], [0.0, 0.06]], 18)


## The wall behind the desk: walnut slats, a lit stone panel and a round brass mark.
static func _feature_wall(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	k.box("black", Vector3(-hx, 0, s.z / 2.0 - 0.012), Vector3(hx, s.y, s.z / 2.0), 0.0)
	var n := int(s.x / 0.075)
	for i in n:
		var x := -hx + s.x * (i + 0.5) / n
		if absf(x) < s.x * 0.24:
			continue
		k.box("walnut", Vector3(x - 0.022, 0, -s.z / 2.0 + 0.01), Vector3(x + 0.022, s.y, s.z / 2.0 - 0.01), 0.003)
	k.box("lens_warm", Vector3(-s.x * 0.235, 0.02, -s.z / 2.0 + 0.02), Vector3(s.x * 0.235, s.y - 0.02, s.z / 2.0 - 0.012), 0.0)
	k.box("marble", Vector3(-s.x * 0.225, 0.05, -s.z / 2.0), Vector3(s.x * 0.225, s.y - 0.05, -s.z / 2.0 + 0.02), 0.003)
	var c := Vector3(0, s.y * 0.60, -s.z / 2.0 - 0.012)
	for i in 40:
		var a := Vector2.from_angle(TAU * i / 40.0) * 0.27
		var b := Vector2.from_angle(TAU * (i + 1) / 40.0) * 0.27
		k.rod("brass", c + Vector3(a.x, a.y, 0), c + Vector3(b.x, b.y, 0), 0.009, 6)
	for i in 3:
		var h := [0.30, 0.42, 0.24][i] as float
		k.box("brass", c + Vector3(-0.15 + i * 0.11, -0.16, -0.004), c + Vector3(-0.07 + i * 0.11, -0.16 + h * 0.8, 0.012), 0.002)


static func _sofa(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var mat: String = o.get("cloth", "fabric_blue")
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	_legs4(k, "walnut", hx - 0.09, hz - 0.09, 0.13, 0.02)
	k.box(mat, Vector3(-hx, 0.12, -hz + 0.03), Vector3(hx, 0.30, hz), 0.02)
	k.box(mat, Vector3(-hx, 0.28, hz - 0.20), Vector3(hx, s.y, hz), 0.05)
	for x in [-hx, hx - 0.17]:
		k.box(mat, Vector3(x, 0.28, -hz + 0.02), Vector3(x + 0.17, 0.60, hz - 0.05), 0.045)
	var n := maxi(1, roundi((s.x - 0.34) / 0.66))
	var w := (s.x - 0.34) / n
	for i in n:
		var x := -hx + 0.17 + w * i
		k.box(mat, Vector3(x + 0.006, 0.295, -hz), Vector3(x + w - 0.006, 0.45, hz - 0.19), 0.045)
		var keep := k.at
		k.at = keep * Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(x + w / 2.0, 0.43, hz - 0.24))
		k.box(mat, Vector3(-w / 2.0 + 0.01, 0.0, -0.09), Vector3(w / 2.0 - 0.01, s.y - 0.50, 0.06), 0.05)
		k.at = keep
	if n > 1:
		for q in [[-hx + 0.38, "fabric_sand"], [hx - 0.38, "fabric_rust"]]:
			var keep := k.at
			k.at = keep * Transform3D(Basis(Vector3.UP, 0.25 * signf(q[0])) * Basis(Vector3.RIGHT, 0.35), Vector3(q[0], 0.62, hz - 0.38))
			k.box(q[1], Vector3(-0.20, -0.18, -0.06), Vector3(0.20, 0.18, 0.06), 0.055)
			k.at = keep


static func _coffee_table(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("marble", Vector3(-hx, s.y - 0.03, -hz), Vector3(hx, s.y, hz), 0.006)
	for z in [-hz + 0.05, hz - 0.05]:
		k.rod("brass", Vector3(-hx + 0.05, 0.02, z), Vector3(hx - 0.05, 0.02, z), 0.012)
		for x in [-hx + 0.05, hx - 0.05]:
			k.rod("brass", Vector3(x, 0.02, z), Vector3(x, s.y - 0.03, z), 0.012)
	for i in 3:
		k.box(["book_b", "paper", "book_a"][i], Vector3(-0.30, s.y + i * 0.012, -0.10 + i * 0.01), Vector3(-0.06 - i * 0.01, s.y + 0.011 + i * 0.012, 0.08), 0.0)
	k.turn("porcelain", Vector3(0.22, s.y, 0), [[0.0, 0.0], [0.05, 0.0], [0.11, 0.06], [0.105, 0.06], [0.0, 0.012]], 18)


static func _floor_lamp(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.turn("brass", Vector3.ZERO, [[0.0, 0.0], [0.14, 0.0], [0.14, 0.015], [0.02, 0.025], [0.0, 0.025]], 24)
	k.rod("brass", Vector3(0, 0.02, 0), Vector3(0, s.y - 0.22, 0), 0.011)
	k.turn("lamp", Vector3(0, s.y - 0.30, 0), [[0.17, 0.0], [0.12, 0.28], [0.118, 0.28], [0.168, 0.0]], 24)


static func _table_lamp(k: Props.Parts, y: float, x: float, z: float) -> void:
	k.turn("brass", Vector3(x, y, z), [[0.0, 0.0], [0.06, 0.0], [0.055, 0.015], [0.012, 0.03], [0.012, 0.20], [0.0, 0.2]], 16)
	k.turn("lamp", Vector3(x, y + 0.17, z), [[0.11, 0.0], [0.075, 0.17], [0.073, 0.17], [0.108, 0.0]], 20)


## A gas fireplace in a stone surround with a mantel over it.
static func _fireplace(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	var b := s.z / 2.0
	k.box("marble", Vector3(-hx, 0, f + 0.04), Vector3(-0.50, s.y, b), 0.004)
	k.box("marble", Vector3(0.50, 0, f + 0.04), Vector3(hx, s.y, b), 0.004)
	k.box("marble", Vector3(-0.50, 0.80, f + 0.04), Vector3(0.50, s.y, b), 0.0)
	k.box("marble", Vector3(-0.50, 0, f + 0.04), Vector3(0.50, 0.22, b), 0.0)
	k.box("walnut", Vector3(-hx - 0.05, 1.14, f - 0.06), Vector3(hx + 0.05, 1.22, b), 0.008)
	k.box("black", Vector3(-0.50, 0.22, b - 0.03), Vector3(0.50, 0.80, b), 0.0)
	for e in [[-0.52, 0.20, -0.48, 0.82], [0.48, 0.20, 0.52, 0.82], [-0.48, 0.78, 0.48, 0.82], [-0.48, 0.20, 0.48, 0.24]]:
		k.box("iron", Vector3(e[0], e[1], f + 0.025), Vector3(e[2], e[3], f + 0.045), 0.002)
	for i in 4:
		k.rod("log", Vector3(-0.34 + i * 0.14, 0.26 + (i % 2) * 0.05, f + 0.14), Vector3(-0.08 + i * 0.13, 0.27 + ((i + 1) % 2) * 0.05, f + 0.24), 0.035, 9)
	for i in 9:
		k.turn("flame", Vector3(-0.36 + i * 0.09, 0.28, f + 0.18 + 0.03 * (i % 2)), [[0.0, 0.0], [0.028, 0.03], [0.018, 0.10 + 0.05 * ((i * 7) % 3)], [0.0, 0.17 + 0.06 * ((i * 7) % 3)]], 7)
	_table_lamp(k, 1.22, -hx + 0.18, 0.0)
	k.turn("fabric_teal", Vector3(hx - 0.2, 1.22, 0.0), [[0.0, 0.0], [0.05, 0.0], [0.085, 0.10], [0.03, 0.22], [0.04, 0.26], [0.03, 0.26], [0.0, 0.1]], 18)


static func _luggage_cart(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0 - 0.05
	var hz := s.z / 2.0 - 0.05
	k.box("rug", Vector3(-hx, 0.17, -hz), Vector3(hx, 0.22, hz), 0.01)
	for x in [-hx + 0.05, hx - 0.05]:
		for z in [-hz + 0.05, hz - 0.05]:
			k.turn("rubber", Vector3(x, 0, z), [[0.0, 0.02], [0.05, 0.02], [0.05, 0.12], [0.0, 0.12]], 12)
			k.rod("brass", Vector3(x, 0.12, z), Vector3(x, s.y - 0.3, z), 0.016)
			var mid := Vector3(x, s.y - 0.3, z)
			for i in 6:
				var a := PI / 2.0 * i / 6.0
				var b := PI / 2.0 * (i + 1) / 6.0
				var p := Vector3(lerpf(x, 0.0, 1.0 - cos(a)), s.y - 0.3 + 0.28 * sin(a), z)
				var q := Vector3(lerpf(x, 0.0, 1.0 - cos(b)), s.y - 0.3 + 0.28 * sin(b), z)
				k.rod("brass", p, q, 0.016)
			mid = mid
	k.rod("brass", Vector3(0, s.y - 0.02, -hz + 0.05), Vector3(0, s.y - 0.02, hz - 0.05), 0.016)
	k.box("book_b", Vector3(-hx + 0.12, 0.22, -hz + 0.08), Vector3(-hx + 0.40, 0.72, hz - 0.08), 0.03)
	k.box("leather", Vector3(-hx + 0.46, 0.22, -hz + 0.10), Vector3(hx - 0.12, 0.55, hz - 0.10), 0.03)


static func _rug(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("rug_edge", Vector3(-s.x / 2, 0, -s.z / 2), Vector3(s.x / 2, 0.008, s.z / 2), 0.003)
	k.box("rug", Vector3(-s.x / 2 + 0.12, 0.007, -s.z / 2 + 0.12), Vector3(s.x / 2 - 0.12, 0.010, s.z / 2 - 0.12), 0.0)
	for t in [0.22, 0.27]:
		for e in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
			var hx: float = s.x / 2 - t
			var hz: float = s.z / 2 - t
			var c := Vector3(e[0] * hx, 0.0105, e[1] * hz)
			var h := Vector3(0.008 if e[0] != 0 else hx, 0.0008, 0.008 if e[1] != 0 else hz)
			k.box("rug_edge", c - h, c + h, 0.0)


## A made-up hotel bed: an upholstered headboard against the wall at +Z, white linen turned down
## over a duvet, four pillows and a runner across the foot.
static func _bed(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var board: String = o.get("cloth", "fabric_grey")
	k.box("walnut", Vector3(-hx + 0.05, 0.05, -hz + 0.06), Vector3(hx - 0.05, 0.24, hz - 0.08), 0.004)
	k.box(board, Vector3(-hx - 0.04, 0, hz - 0.08), Vector3(hx + 0.04, 1.18, hz), 0.02)
	var n := 5
	for i in n:
		var w := (s.x + 0.06) / n
		k.box(board, Vector3(-hx - 0.03 + w * i + 0.006, 0.50, hz - 0.11), Vector3(-hx - 0.03 + w * (i + 1) - 0.006, 1.15, hz - 0.07), 0.018)
	k.box("linen", Vector3(-hx + 0.03, 0.24, -hz + 0.03), Vector3(hx - 0.03, 0.52, hz - 0.10), 0.05)
	k.box("linen", Vector3(-hx, 0.30, -hz), Vector3(hx, 0.60, hz - 0.62), 0.06)   # the duvet, hanging over the sides
	k.box("white", Vector3(-hx - 0.004, 0.40, hz - 0.86), Vector3(hx + 0.004, 0.612, hz - 0.60), 0.05)
	k.box(o.get("runner", "fabric_blue"), Vector3(-hx - 0.006, 0.34, -hz + 0.18), Vector3(hx + 0.006, 0.61, -hz + 0.70), 0.05)
	for x in [-hx * 0.5, hx * 0.5]:
		for row in 2:
			var keep := k.at
			k.at = keep * Transform3D(Basis(Vector3.RIGHT, 0.75 - row * 0.25), Vector3(x, 0.68 - row * 0.03, hz - 0.24 - row * 0.20))
			k.box("linen" if row == 0 else "white", Vector3(-hx * 0.44, -0.20, -0.07), Vector3(hx * 0.44, 0.20, 0.07), 0.065)
			k.at = keep


static func _nightstand(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("walnut", Vector3(-hx, 0.12, -hz + 0.01), Vector3(hx, s.y, hz), 0.006)
	_legs4(k, "brass", hx - 0.04, hz - 0.04, 0.12, 0.01)
	k.box("walnut", Vector3(-hx + 0.02, 0.15, -hz), Vector3(hx - 0.02, s.y - 0.05, -hz + 0.012), 0.004)
	k.rod("brass", Vector3(-0.06, s.y * 0.6, -hz - 0.012), Vector3(0.06, s.y * 0.6, -hz - 0.012), 0.005)
	_table_lamp(k, s.y, 0.0, 0.04)
	if o.get("phone", false):
		k.at = k.at * Transform3D(Basis.from_scale(Vector3.ONE * 0.75), Vector3.ZERO)
		Props._phone(k, Vector3(0.0, s.y / 0.75, -hz + 0.02))


## A long low chest with the television on it, and at one end the coffee things, a small fridge
## and a microwave oven.
static func _hotel_dresser(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("walnut", Vector3(-hx, 0.06, -hz + 0.015), Vector3(hx, s.y, hz), 0.004)
	k.box("black", Vector3(-hx + 0.03, 0, -hz + 0.05), Vector3(hx - 0.03, 0.06, hz), 0.0)
	var fx := -hx + 0.54
	for i in 2:
		for r in 3:
			var w := (hx - fx) / 2.0
			var y := 0.09 + (s.y - 0.12) * r / 3.0
			k.box("walnut", Vector3(fx + w * i + 0.01, y, -hz), Vector3(fx + w * (i + 1) - 0.01, y + (s.y - 0.12) / 3.0 - 0.012, -hz + 0.018), 0.003)
			k.rod("brass", Vector3(fx + w * (i + 0.5) - 0.07, y + 0.13, -hz - 0.014), Vector3(fx + w * (i + 0.5) + 0.07, y + 0.13, -hz - 0.014), 0.005)
	k.box("black", Vector3(-hx + 0.03, 0.09, -hz), Vector3(fx - 0.02, s.y - 0.04, -hz + 0.02), 0.006)   # the fridge
	k.rod("steel", Vector3(-hx + 0.08, 0.40, -hz - 0.02), Vector3(-hx + 0.08, s.y - 0.10, -hz - 0.02), 0.007)
	_microwave_at(k, Vector3(-hx + 0.28, s.y, 0.0))
	# The television on its foot.
	var tx := 0.18
	k.box("black", Vector3(tx - 0.18, s.y, -0.06), Vector3(tx + 0.18, s.y + 0.015, 0.12), 0.004)
	k.box("black", Vector3(tx - 0.03, s.y + 0.015, 0.03), Vector3(tx + 0.03, s.y + 0.10, 0.06), 0.0)
	k.box("black", Vector3(tx - 0.56, s.y + 0.08, 0.02), Vector3(tx + 0.56, s.y + 0.74, 0.05), 0.006)
	k.box("screen", Vector3(tx - 0.545, s.y + 0.095, 0.018), Vector3(tx + 0.545, s.y + 0.725, 0.021), 0.0)
	# An ice bucket and two glasses on a tray.
	k.box("steel_dark", Vector3(hx - 0.36, s.y, -0.12), Vector3(hx - 0.06, s.y + 0.012, 0.10), 0.004)
	k.cyl("steel", Vector3(hx - 0.27, s.y + 0.012, 0.0), 0.065, 0.15, 16)
	for z in [-0.06, 0.03]:
		k.turn("glass", Vector3(hx - 0.13, s.y + 0.012, z), [[0.0, 0.0], [0.03, 0.0], [0.034, 0.10], [0.032, 0.10], [0.028, 0.006], [0.0, 0.006]], 12)


static func _microwave_at(k: Props.Parts, p: Vector3) -> void:
	k.box("black", p + Vector3(-0.235, 0.008, -0.17), p + Vector3(0.235, 0.27, 0.17), 0.006)
	k.box("steel", p + Vector3(-0.232, 0.012, -0.178), p + Vector3(0.232, 0.266, -0.168), 0.003)
	k.box("stone", p + Vector3(-0.09, 0.04, -0.181), p + Vector3(0.21, 0.24, -0.176), 0.002)   # the door's window
	k.box("black", p + Vector3(-0.222, 0.02, -0.181), p + Vector3(-0.115, 0.258, -0.176), 0.002)
	k.box("ui_green", p + Vector3(-0.21, 0.215, -0.1825), p + Vector3(-0.13, 0.242, -0.180), 0.0)
	for r in 4:
		for c in 3:
			k.box("grey", p + Vector3(-0.208 + c * 0.028, 0.075 + r * 0.030, -0.1825), p + Vector3(-0.188 + c * 0.028, 0.093 + r * 0.030, -0.180), 0.0)
	k.rod("steel", p + Vector3(-0.102, 0.05, -0.20), p + Vector3(-0.102, 0.23, -0.20), 0.007)


static func _microwave(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.at = k.at * Transform3D(Basis.from_scale(Vector3(s.x / 0.47, s.y / 0.27, s.z / 0.36)), Vector3.ZERO)
	_microwave_at(k, Vector3.ZERO)


## An open closet: hangers on a rail, a shelf with a spare blanket, an ironing board and a safe.
static func _wardrobe(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	for x in [-hx, hx - 0.025]:
		k.box("walnut", Vector3(x, 0, -hz), Vector3(x + 0.025, s.y, hz), 0.003)
	k.box("walnut", Vector3(-hx, 0, hz - 0.015), Vector3(hx, s.y, hz), 0.0)
	for y in [0.0, 1.78, s.y - 0.03]:
		k.box("walnut", Vector3(-hx, y, -hz), Vector3(hx, y + 0.03, hz), 0.003)
	k.rod("chrome", Vector3(-hx, 1.68, 0), Vector3(hx, 1.68, 0), 0.012)
	for i in 6:
		var x := -hx + 0.12 + i * 0.07
		k.rod("steel", Vector3(x, 1.68, 0), Vector3(x, 1.60, 0), 0.002, 5)
		k.rod("oak", Vector3(x, 1.60, 0), Vector3(x + 0.01, 1.53, -0.19), 0.007, 6)
		k.rod("oak", Vector3(x, 1.60, 0), Vector3(x + 0.01, 1.53, 0.19), 0.007, 6)
	k.box("fabric_sand", Vector3(-hx + 0.08, 1.81, -hz + 0.06), Vector3(hx - 0.2, 1.99, hz - 0.05), 0.04)
	k.box("grey", Vector3(hx - 0.42, 0.03, -hz + 0.05), Vector3(hx - 0.05, 0.28, hz - 0.05), 0.006)
	k.box("ui_red", Vector3(hx - 0.36, 0.17, -hz + 0.046), Vector3(hx - 0.26, 0.21, -hz + 0.05), 0.0)


## A breakfast counter: stone top, cupboards, and on it a waffle iron, juice, cereal and coffee.
static func _breakfast_bar(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("walnut", Vector3(-hx, 0.08, -hz + 0.03), Vector3(hx, s.y - 0.035, hz), 0.003)
	k.box("black", Vector3(-hx + 0.02, 0, -hz + 0.07), Vector3(hx - 0.02, 0.08, hz), 0.0)
	k.box("stone", Vector3(-hx - 0.01, s.y - 0.035, -hz), Vector3(hx + 0.01, s.y, hz), 0.004)
	var n := maxi(1, int(s.x / 0.5))
	for i in n:
		var x := -hx + s.x * i / n
		Props._raised_panel(k, "walnut", x + 0.025, x + s.x / n - 0.025, 0.13, s.y - 0.08, -hz + 0.03)
		k.rod("brass", Vector3(x + 0.06, s.y - 0.30, -hz + 0.005), Vector3(x + 0.06, s.y - 0.18, -hz + 0.005), 0.005)
	var x := -hx + 0.3
	k.cyl("steel", Vector3(x, s.y, 0), 0.13, 0.09, 20)   # the waffle iron, its lid up
	k.box("black", Vector3(x - 0.03, s.y + 0.03, -0.30), Vector3(x + 0.03, s.y + 0.06, -0.12), 0.006)
	for i in 2:
		x += 0.38
		k.cyl("steel_dark", Vector3(x, s.y, 0.02), 0.10, 0.05, 18)
		k.cyl("glass", Vector3(x, s.y + 0.05, 0.02), 0.09, 0.32, 18)
		k.cyl(["orange", "book_d"][i], Vector3(x, s.y + 0.055, 0.02), 0.085, 0.20, 18)
		k.box("black", Vector3(x - 0.015, s.y + 0.05, -0.12), Vector3(x + 0.015, s.y + 0.09, -0.07), 0.004)
	while x < hx - 0.55:
		x += 0.30
		k.cyl("glass", Vector3(x, s.y, 0.03), 0.085, 0.34, 16)
		k.cyl(GOODS[k.rng.randi() % GOODS.size()], Vector3(x, s.y + 0.01, 0.03), 0.08, 0.22, 16)
	k.box("black", Vector3(hx - 0.36, s.y, -0.12), Vector3(hx - 0.06, s.y + 0.40, 0.16), 0.01)
	k.box("ui_white", Vector3(hx - 0.30, s.y + 0.29, -0.123), Vector3(hx - 0.12, s.y + 0.35, -0.12), 0.0)
	k.cyl("steel", Vector3(hx - 0.21, s.y, -0.16), 0.06, 0.15, 14)


## A front-loading washer or a dryer (round door, control strip along the top).
static func _washer(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	k.box("white", Vector3(-hx + 0.005, 0.02, f + 0.02), Vector3(hx - 0.005, s.y, s.z / 2.0), 0.01)
	k.box("grey", Vector3(-hx + 0.02, s.y - 0.13, f + 0.012), Vector3(hx - 0.02, s.y - 0.02, f + 0.022), 0.003)
	var c := Vector3(0, s.y * 0.48, f + 0.02)
	var r := minf(hx * 0.70, 0.22)
	for ring in [[r, "chrome", 0.03], [r * 0.80, "stone" if o.get("dryer", false) else "bottle_clear", 0.036]]:
		k.rod(ring[1], c, c + Vector3(0, 0, -ring[2]), ring[0], 26)
	k.rod("black", Vector3(hx * 0.5, s.y - 0.075, f + 0.012), Vector3(hx * 0.5, s.y - 0.075, f - 0.01), 0.028, 16)
	k.box("ui_green", Vector3(-hx * 0.7, s.y - 0.095, f + 0.009), Vector3(-hx * 0.2, s.y - 0.055, f + 0.012), 0.0)


# ---------------------------------------------------------------- school

## A whiteboard in an aluminium frame, with a tray of pens and something written on it.
static func _whiteboard(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var face: String = "board_green" if o.get("chalk", false) else "board_white"
	k.box("satin", Vector3(-hx, 0, -s.z / 2.0), Vector3(hx, s.y, s.z / 2.0), 0.003)
	k.box(face, Vector3(-hx + 0.03, 0.03, -s.z / 2.0 - 0.002), Vector3(hx - 0.03, s.y - 0.03, -s.z / 2.0 + 0.002), 0.0)
	k.box("satin", Vector3(-hx + 0.1, -0.02, -s.z / 2.0 - 0.06), Vector3(hx - 0.1, 0.0, -s.z / 2.0), 0.002)
	for i in 4:
		var x := -0.3 + i * 0.13
		k.rod(["blue", "red", "green", "black"][i], Vector3(x, 0.008, -s.z / 2.0 - 0.03), Vector3(x + 0.11, 0.008, -s.z / 2.0 - 0.03), 0.007, 6)
	var ink := "cream" if face == "board_green" else "blue"
	var z := -s.z / 2.0 - 0.003
	for i in 5:
		var x := hx - 0.15
		var y := s.y - 0.22 - i * 0.13
		var end := x - s.x * k.rng.randf_range(0.20, 0.42)
		while x > end:
			var w := k.rng.randf_range(0.04, 0.12)
			k.box(ink if i > 0 else ("cream" if ink == "cream" else "red"), Vector3(x - w, y, z), Vector3(x, y + (0.028 if i > 0 else 0.045), z + 0.001), 0.0)
			x -= w + 0.03
	# A diagram on the other half: a triangle and its measures.
	var c := Vector3(-s.x * 0.24, s.y * 0.28, z)
	for e in [[Vector3(0.28, 0, 0), Vector3(-0.28, 0, 0)], [Vector3(-0.28, 0, 0), Vector3(-0.28, 0.42, 0)], [Vector3(-0.28, 0.42, 0), Vector3(0.28, 0, 0)]]:
		k.rod(ink, c + e[0], c + e[1], 0.004, 4)


## A run of lockers, two doors high or one: louvres, a handle and a number plate on each.
static func _lockers(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var mat: String = "locker_" + String(o.get("color", "blue"))
	var tiers: int = o.get("tiers", 1)
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	var n := maxi(1, roundi(s.x / 0.305))
	var w := s.x / n
	k.box("black", Vector3(-hx, 0, f + 0.03), Vector3(hx, 0.10, s.z / 2.0), 0.0)
	k.box(mat, Vector3(-hx, 0.10, f + 0.012), Vector3(hx, s.y, s.z / 2.0), 0.0)
	for i in n:
		for t in tiers:
			var x := -hx + w * i
			var h := (s.y - 0.11) / tiers
			var y := 0.105 + h * t
			k.box(mat, Vector3(x + 0.006, y, f), Vector3(x + w - 0.006, y + h - 0.01, f + 0.012), 0.003)
			for v in 4:
				k.box("black", Vector3(x + 0.07, y + h - 0.12 - v * 0.022, f - 0.001), Vector3(x + w - 0.07, y + h - 0.114 - v * 0.022, f), 0.0)
			k.box("chrome", Vector3(x + 0.03, y + h * 0.5, f - 0.012), Vector3(x + 0.055, y + h * 0.5 + 0.13, f), 0.003)
			k.box("cream", Vector3(x + w / 2.0 - 0.022, y + h - 0.18 - 0.02, f - 0.002), Vector3(x + w / 2.0 + 0.022, y + h - 0.18, f), 0.0)


## A pupil's desk: a laminate top on a steel frame, with a book box under it. A chair stands at
## it (people sit there).
static func _pupil_desk(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("laminate", Vector3(-hx, s.y - 0.025, -hz), Vector3(hx, s.y, hz), 0.006)
	k.box("steel_dark", Vector3(-hx + 0.06, s.y - 0.14, -hz + 0.12), Vector3(hx - 0.06, s.y - 0.13, hz - 0.04), 0.0)
	for x in [-hx + 0.05, hx - 0.05]:
		k.rod("chrome", Vector3(x, 0.02, -hz + 0.04), Vector3(x, 0.02, hz - 0.04), 0.012)
		for z in [-hz + 0.08, hz - 0.08]:
			k.rod("chrome", Vector3(x, 0.02, z), Vector3(x, s.y - 0.025, z), 0.012)
		k.box("steel_dark", Vector3(x - 0.004, s.y - 0.13, -hz + 0.12), Vector3(x + 0.004, s.y - 0.025, hz - 0.04), 0.0)
	if k.rng.randf() < 0.65:
		k.box(BOOKS[k.rng.randi() % 5], Vector3(-0.16, s.y, -0.12), Vector3(0.04, s.y + 0.022, 0.14), 0.002)
		k.box("paper", Vector3(0.07, s.y, -0.14), Vector3(0.27, s.y + 0.003, 0.13), 0.0)


static func _bookcase(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	var b := s.z / 2.0
	var both: bool = o.get("both", false)
	var wood: String = o.get("wood", "oak")
	for x in [-hx, hx - 0.025]:
		k.box(wood, Vector3(x, 0, f), Vector3(x + 0.025, s.y, b), 0.003)
	if both:
		k.box(wood, Vector3(-hx, 0, -0.01), Vector3(hx, s.y, 0.01), 0.0)
	else:
		k.box(wood, Vector3(-hx, 0, b - 0.01), Vector3(hx, s.y, b), 0.0)
	k.box(wood, Vector3(-hx, 0, f + 0.02), Vector3(hx, 0.08, b), 0.0)
	k.box(wood, Vector3(-hx, s.y - 0.025, f), Vector3(hx, s.y, b), 0.003)
	var rows := maxi(1, int((s.y - 0.1) / 0.34))
	var bays := maxi(1, roundi(s.x / 0.9))
	for r in rows:
		var y := 0.08 + (s.y - 0.105) * r / rows
		k.box(wood, Vector3(-hx + 0.02, y, f + 0.01), Vector3(hx - 0.02, y + 0.02, b), 0.0)
		for c in bays:
			var x0 := -hx + 0.03 + (s.x - 0.05) * c / bays
			var x1 := -hx + 0.01 + (s.x - 0.05) * (c + 1) / bays
			if r == 0:
				k.box(wood, Vector3(x1, 0.08, f + 0.01), Vector3(x1 + 0.02, s.y - 0.02, b), 0.0)
			_books(k, x0, x1, y + 0.02, (s.y - 0.105) / rows - 0.03, f + 0.03, 0.17 if both else minf(0.2, s.z - 0.06))
			if both:
				var keep := k.at
				k.at = keep * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
				_books(k, -x1, -x0, y + 0.02, (s.y - 0.105) / rows - 0.03, f + 0.03, 0.17)
				k.at = keep


## A science bench: black resin top over cupboards, a sink with a goose-neck tap, gas taps, a
## microscope and glassware.
static func _lab_bench(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("lab_top", Vector3(-hx, s.y - 0.035, -hz), Vector3(hx, s.y, hz), 0.005)
	k.box("oak", Vector3(-hx + 0.35, 0.0, -hz + 0.25), Vector3(hx - 0.35, s.y - 0.035, hz - 0.03), 0.003)
	for x in [-hx + 0.03, hx - 0.08]:
		k.box("oak", Vector3(x, 0, -hz + 0.03), Vector3(x + 0.05, s.y - 0.035, hz - 0.03), 0.003)
	k.box("steel_dark", Vector3(-0.2, s.y - 0.002, -0.05), Vector3(0.2, s.y + 0.002, hz - 0.12), 0.0)
	k.rod("chrome", Vector3(0, s.y, hz - 0.07), Vector3(0, s.y + 0.28, hz - 0.07), 0.010)
	for i in 8:
		var a := PI * i / 8.0
		var b := PI * (i + 1) / 8.0
		k.rod("chrome", Vector3(0, s.y + 0.28 + 0.07 * sin(a), hz - 0.14 + 0.07 * cos(a)), Vector3(0, s.y + 0.28 + 0.07 * sin(b), hz - 0.14 + 0.07 * cos(b)), 0.010)
	for x in [-hx * 0.45, hx * 0.45]:
		k.rod("yellow", Vector3(x, s.y, hz - 0.10), Vector3(x, s.y + 0.09, hz - 0.10), 0.012)
		k.rod("brass", Vector3(x - 0.05, s.y + 0.07, hz - 0.10), Vector3(x + 0.05, s.y + 0.07, hz - 0.10), 0.008)
	var m := Vector3(-hx * 0.72, s.y, 0.02)
	k.box("black", m + Vector3(-0.07, 0, -0.10), m + Vector3(0.07, 0.025, 0.09), 0.008)
	k.box("white", m + Vector3(-0.025, 0.025, 0.03), m + Vector3(0.025, 0.24, 0.08), 0.01)
	k.box("black", m + Vector3(-0.06, 0.10, -0.08), m + Vector3(0.06, 0.112, 0.05), 0.002)
	k.rod("black", m + Vector3(0, 0.14, -0.02), m + Vector3(0, 0.31, -0.075), 0.018, 12)
	for i in 3:
		var p := Vector3(hx * 0.62 + i * 0.11, s.y, 0.05 - 0.09 * (i % 2))
		k.turn("glass", p, [[0.0, 0.0], [0.045, 0.0], [0.045, 0.02], [0.013, 0.09], [0.013, 0.13], [0.011, 0.13], [0.0, 0.01]], 12)
		k.cyl(["blue", "green", "red"][i], p + Vector3(0, 0.003, 0), 0.036, 0.018, 12)


## A bench of computers, one a metre, people facing the wall at +Z.
static func _computer_bench(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("laminate_grey", Vector3(-hx, s.y - 0.03, -hz), Vector3(hx, s.y, hz), 0.004)
	var n := maxi(1, roundi(s.x / 1.0))
	for i in n + 1:
		var x := clampf(-hx + s.x * i / n, -hx + 0.02, hx - 0.02)
		k.box("steel_dark", Vector3(x - 0.015, 0, -hz + 0.06), Vector3(x + 0.015, s.y - 0.03, hz - 0.04), 0.0)
	for i in n:
		var x := -hx + s.x * (i + 0.5) / n
		Props._monitor(k, Vector3(x, s.y, hz - 0.36))
		k.box("black", Vector3(x + 0.31, 0.06, hz - 0.44), Vector3(x + 0.45, 0.42, hz - 0.06), 0.004)


## A cafeteria table that folds up: a long laminate top with round stools along both sides.
static func _lunch_table(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var top := s.z / 2.0
	k.box("laminate_grey", Vector3(-hx, s.y - 0.03, -top), Vector3(hx, s.y, top), 0.006)
	k.box("black", Vector3(-hx - 0.004, s.y - 0.026, -top - 0.004), Vector3(hx + 0.004, s.y - 0.004, top + 0.004), 0.004)
	var n := maxi(2, int(s.x / 0.6))
	for x in [-hx * 0.62, 0.0, hx * 0.62]:
		k.rod("steel", Vector3(x, 0.05, -0.36), Vector3(x, 0.05, 0.36), 0.018)
		for z in [-0.26, 0.26]:
			k.rod("steel", Vector3(x, 0.05, z), Vector3(x, s.y - 0.03, z), 0.018)
	for i in n:
		var x := -hx + s.x * (i + 0.5) / n
		for z in [-1.0, 1.0]:
			var p := Vector3(x, 0, z * (top + 0.36))
			k.rod("steel", Vector3(x, 0.10, z * 0.30), Vector3(x, 0.40, p.z), 0.015)
			k.cyl(o.get("stool", "locker_blue"), p + Vector3(0, 0.41, 0), 0.165, 0.035, 18)


## A cafeteria serving line: steel counter with lit wells of food under a glass guard, a tray
## slide along the front.
static func _serving_line(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var y := 0.90
	k.box("steel", Vector3(-hx, 0.10, -hz + 0.30), Vector3(hx, y, hz), 0.004)
	k.box("black", Vector3(-hx + 0.03, 0, -hz + 0.36), Vector3(hx - 0.03, 0.10, hz), 0.0)
	for z in [-hz + 0.03, -hz + 0.11, -hz + 0.19]:
		k.rod("steel", Vector3(-hx, y - 0.04, z), Vector3(hx, y - 0.04, z), 0.012)
	var n := maxi(1, int(s.x / 0.42))
	for i in n:
		var x := -hx + s.x * (i + 0.5) / n
		k.box("steel_dark", Vector3(x - 0.17, y, -hz + 0.42), Vector3(x + 0.17, y + 0.004, hz - 0.12), 0.0)
		k.box(["yellow", "orange", "green", "cream", "card", "red"][i % 6], Vector3(x - 0.155, y + 0.002, -hz + 0.435), Vector3(x + 0.155, y + 0.012, hz - 0.135), 0.004)
		k.rod("lamp", Vector3(x - 0.15, s.y - 0.05, 0.10), Vector3(x + 0.15, s.y - 0.05, 0.10), 0.012)
	for x in [-hx + 0.03, 0.0, hx - 0.03]:
		k.rod("steel", Vector3(x, y, 0.12), Vector3(x, s.y, 0.12), 0.014)
	k.box("steel", Vector3(-hx, s.y - 0.03, -0.12), Vector3(hx, s.y, 0.26), 0.004)
	k.quad("glass", Vector3(-hx + 0.03, y + 0.14, -hz + 0.34), Vector3(hx - 0.03, y + 0.14, -hz + 0.34), Vector3(hx - 0.03, s.y - 0.03, -0.10), Vector3(-hx + 0.03, s.y - 0.03, -0.10), Vector3(0, 0.3, -1).normalized())


## Bleachers: rows of wooden seats stepping up toward +Z.
static func _bleachers(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var rows := maxi(2, int(s.z / 0.62))
	for r in rows:
		var z := -s.z / 2.0 + s.z * r / rows
		var y := s.y * (r + 1) / rows
		k.box("oak", Vector3(-hx, y - 0.04, z), Vector3(hx, y, z + 0.27), 0.006)
		k.box("grey", Vector3(-hx, y - s.y / rows * 0.5 - 0.02, z + 0.27), Vector3(hx, y - s.y / rows * 0.5, z + s.z / rows), 0.0)
		k.box("steel_dark", Vector3(-hx, y - s.y / rows * 0.5, z + s.z / rows - 0.02), Vector3(hx, y - 0.04, z + s.z / rows), 0.0)
	for i in maxi(2, int(s.x / 1.5)) + 1:
		var x := clampf(-hx + 1.5 * i, -hx + 0.03, hx - 0.03)
		for r in rows:
			var z := -s.z / 2.0 + s.z * r / rows + 0.14
			k.rod("steel_dark", Vector3(x, 0, z), Vector3(x, s.y * (r + 1) / rows - 0.04, z), 0.022, 6)


## A basketball backboard and hoop, its net hanging, braced to the wall behind.
static func _hoop(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.at = k.at * Transform3D(Basis.IDENTITY, Vector3(0, 0.13, 0))   # the net hangs below the board
	var f := -s.z / 2.0 + 0.62
	k.box("board_white", Vector3(-0.90, 0.15, f), Vector3(0.90, 1.22, f + 0.03), 0.004)
	for e in [[-0.30, 0.30, 0.30, 0.34], [-0.30, 0.72, 0.30, 0.76], [-0.30, 0.34, -0.26, 0.72], [0.26, 0.34, 0.30, 0.72], [-0.90, 0.15, 0.90, 0.19], [-0.90, 1.18, 0.90, 1.22], [-0.90, 0.19, -0.86, 1.18], [0.86, 0.19, 0.90, 1.18]]:
		k.box("red", Vector3(e[0], e[1], f - 0.002), Vector3(e[2], e[3], f), 0.0)
	var c := Vector3(0, 0.30, f - 0.38)
	const N := 20
	for i in N:
		var a := Vector2.from_angle(TAU * i / N)
		var b := Vector2.from_angle(TAU * (i + 1) / N)
		k.rod("orange", c + Vector3(a.x, 0, a.y) * 0.225, c + Vector3(b.x, 0, b.y) * 0.225, 0.009, 6)
		for t in 2:
			var d: Vector2 = Vector2.from_angle(TAU * (i + (1.5 if t == 0 else -1.5)) / N)
			k.rod("white", c + Vector3(a.x, 0, a.y) * 0.22, c + Vector3(d.x * 0.13, -0.42, d.y * 0.13), 0.003, 4)
	k.box("orange", Vector3(-0.06, 0.27, f - 0.16), Vector3(0.06, 0.32, f), 0.003)
	for x in [-0.5, 0.5]:
		for y in [0.35, 1.0]:
			k.rod("steel_dark", Vector3(x, y, f + 0.03), Vector3(x * 0.8, y, s.z / 2.0), 0.025)


## Painted lines on a court: the box is the court. Laid flat a hair above the floor.
static func _court(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var h := 0.0015
	var line := func(x0: float, z0: float, x1: float, z1: float, mat: String) -> void:
		k.quad(mat, Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1), Vector3.UP)
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	const W := 0.05
	for e in [[-hx, -hz, hx, -hz + W], [-hx, hz - W, hx, hz], [-hx, -hz, -hx + W, hz], [hx - W, -hz, hx, hz], [-hx, -W / 2, hx, W / 2]]:
		line.call(e[0], e[1], e[2], e[3], "white")
	for q: float in [-1.0, 1.0]:
		var z0: float = minf(q * hz, q * (hz - 4.6))
		h = 0.001
		k.quad("locker_blue", Vector3(-1.8, h, z0), Vector3(1.8, h, z0), Vector3(1.8, h, z0 + 4.6), Vector3(-1.8, h, z0 + 4.6), Vector3.UP)
	var ring := func(c: Vector2, r: float, a0: float, a1: float) -> void:
		var n := int((a1 - a0) / 0.10)
		for i in n:
			var p := Vector2.from_angle(a0 + (a1 - a0) * i / n)
			var t := Vector2.from_angle(a0 + (a1 - a0) * (i + 1) / n)
			k.quad("white", Vector3(c.x + p.x * r, 0.002, c.y + p.y * r), Vector3(c.x + t.x * r, 0.002, c.y + t.y * r),
				Vector3(c.x + t.x * (r - W), 0.002, c.y + t.y * (r - W)), Vector3(c.x + p.x * (r - W), 0.002, c.y + p.y * (r - W)), Vector3.UP)
	ring.call(Vector2.ZERO, 1.8, 0.0, TAU)
	for q: float in [-1.0, 1.0]:
		ring.call(Vector2(0, q * (hz - 4.6)), 1.8, 0.0, TAU)
		var r := minf(6.2, hx - 0.4)
		ring.call(Vector2(0, q * (hz - 1.3)), r, PI if q > 0 else 0.0, TAU if q > 0 else PI)


## A glass-fronted case of cups and shields.
static func _trophy_case(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	var b := s.z / 2.0
	k.box("walnut", Vector3(-hx, 0, f), Vector3(hx, 0.45, b), 0.005)
	k.box("walnut", Vector3(-hx, s.y - 0.12, f), Vector3(hx, s.y, b), 0.005)
	k.box("walnut", Vector3(-hx, 0.45, b - 0.02), Vector3(hx, s.y - 0.12, b), 0.0)
	for x in [-hx, -0.02, hx - 0.04]:
		k.box("walnut", Vector3(x, 0.45, f), Vector3(x + 0.04, s.y - 0.12, f + 0.04), 0.003)
	k.box("lens_warm", Vector3(-hx + 0.06, s.y - 0.125, f + 0.06), Vector3(hx - 0.06, s.y - 0.12, f + 0.10), 0.0)
	k.quad("glass", Vector3(-hx, 0.45, f + 0.015), Vector3(hx, 0.45, f + 0.015), Vector3(hx, s.y - 0.12, f + 0.015), Vector3(-hx, s.y - 0.12, f + 0.015), Vector3(0, 0, -1))
	for r in 3:
		var y := 0.45 + (s.y - 0.57) * r / 3.0
		k.box("glass", Vector3(-hx + 0.02, y, f + 0.05), Vector3(hx - 0.02, y + 0.008, b - 0.02), 0.0)
		var x := -hx + 0.18
		while x < hx - 0.12:
			var h := k.rng.randf_range(0.16, 0.36)
			var g: String = ["brass", "brass", "chrome"][k.rng.randi() % 3]
			k.box("walnut", Vector3(x - 0.05, y + 0.008, -0.05), Vector3(x + 0.05, y + 0.05, 0.05), 0.003)
			k.turn(g, Vector3(x, y + 0.05, 0), [[0.0, 0.0], [0.03, 0.0], [0.009, h * 0.25], [0.012, h * 0.4], [0.055, h * 0.7], [0.065, h], [0.06, h], [0.0, h * 0.5]], 14)
			for q in [-1.0, 1.0]:
				k.rod(g, Vector3(x + q * 0.055, y + 0.05 + h * 0.9, 0), Vector3(x + q * 0.09, y + 0.05 + h * 0.75, 0), 0.005, 6)
				k.rod(g, Vector3(x + q * 0.09, y + 0.05 + h * 0.75, 0), Vector3(x + q * 0.03, y + 0.05 + h * 0.55, 0), 0.005, 6)
			x += k.rng.randf_range(0.20, 0.30)


## A work table for art: a paint-flecked top on heavy legs, jars of brushes and paper.
static func _art_table(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("laminate", Vector3(-hx, s.y - 0.04, -hz), Vector3(hx, s.y, hz), 0.005)
	for x in [-hx + 0.04, hx - 0.10]:
		for z in [-hz + 0.04, hz - 0.10]:
			k.box("oak", Vector3(x, 0, z), Vector3(x + 0.06, s.y - 0.04, z + 0.06), 0.003)
	for i in 26:
		var p := Vector3(k.rng.randf_range(-hx + 0.05, hx - 0.05), s.y + 0.001, k.rng.randf_range(-hz + 0.05, hz - 0.05))
		k.turn(["red", "blue", "yellow", "green", "white", "orange"][i % 6], p, [[k.rng.randf_range(0.006, 0.022), 0.0], [0.0, 0.0005]], 8)
	for q in [-hx * 0.4, hx * 0.35]:
		k.cyl("glass", Vector3(q, s.y, 0.0), 0.045, 0.12, 14)
		for i in 6:
			var a := Vector2.from_angle(i * 1.1) * 0.03
			k.rod("oak", Vector3(q + a.x * 0.4, s.y + 0.01, a.y * 0.4), Vector3(q + a.x * 1.5, s.y + 0.24, a.y * 1.5), 0.004, 5)
	k.box("paper", Vector3(-0.2, s.y, -hz + 0.06), Vector3(0.22, s.y + 0.004, -hz + 0.36), 0.0)


static func _easel(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	for x in [-0.28, 0.28]:
		k.rod("oak", Vector3(x, 0, -0.18), Vector3(x * 0.3, s.y, 0.08), 0.016, 6)
	k.rod("oak", Vector3(0, 0, 0.38), Vector3(0, s.y - 0.1, 0.06), 0.016, 6)
	k.box("oak", Vector3(-0.34, 0.72, -0.16), Vector3(0.34, 0.75, -0.06), 0.003)
	k.at = k.at * Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0, 0.75, -0.10))
	k.box("linen", Vector3(-0.32, 0.0, -0.02), Vector3(0.32, 0.72, 0.0), 0.002)
	Props._patch(k, "sky", -0.30, 0.36, 0.60, 0.34, -0.022)
	Props._patch(k, "hill", -0.30, 0.20, 0.60, 0.17, -0.023)
	Props._patch(k, "field", -0.30, 0.02, 0.60, 0.19, -0.022)
	Props._patch(k, "sun", 0.08, 0.50, 0.12, 0.12, -0.024)


## A kiln: a ribbed steel drum with a hinged lid and a control box on its side.
static func _kiln(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var r := minf(s.x, s.z) / 2.0 - 0.06
	_legs4(k, "iron", r * 0.6, r * 0.6, 0.20, 0.018)
	k.cyl("steel", Vector3(0, 0.20, 0), r, s.y - 0.32, 14)
	for y in [0.24, 0.24 + (s.y - 0.36) / 2.0, s.y - 0.16]:
		k.cyl("steel_dark", Vector3(0, y, 0), r + 0.006, 0.03, 14)
	k.cyl("steel", Vector3(0, s.y - 0.12, 0), r + 0.01, 0.10, 14)
	k.box("grey", Vector3(-0.12, 0.30, -r - 0.09), Vector3(0.12, 0.70, -r + 0.03), 0.006)
	k.box("ui_red", Vector3(-0.07, 0.58, -r - 0.092), Vector3(0.07, 0.64, -r - 0.09), 0.0)


## A music teacher's upright piano with its bench.
static func _piano(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var b := s.z / 2.0
	k.box("black", Vector3(-hx, 0.05, b - 0.36), Vector3(hx, s.y, b), 0.006)
	k.box("black", Vector3(-hx, 0.60, b - 0.66), Vector3(hx, 0.70, b - 0.36), 0.006)
	for x in [-hx, hx - 0.05]:
		k.box("black", Vector3(x, 0, b - 0.66), Vector3(x + 0.05, 0.78, b - 0.36), 0.005)
	k.box("porcelain", Vector3(-hx + 0.06, 0.70, b - 0.65), Vector3(hx - 0.06, 0.715, b - 0.50), 0.0)
	var n := int((s.x - 0.12) / 0.0235)
	for i in n:
		if (i % 7) in [0, 1, 3, 4, 5]:
			var x := -hx + 0.06 + (i + 0.72) * 0.0235
			k.box("black", Vector3(x, 0.714, b - 0.60), Vector3(x + 0.012, 0.725, b - 0.50), 0.0)
	k.box("paper", Vector3(-0.2, 0.86, b - 0.385), Vector3(0.2, 1.12, b - 0.38), 0.0)


static func _music_stand(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	for i in 3:
		var a := Vector2.from_angle(TAU * i / 3.0 + 0.5) * 0.2
		k.rod("black", Vector3(a.x, 0.01, a.y), Vector3(0, 0.22, 0), 0.009, 6)
	k.rod("black", Vector3(0, 0.2, 0), Vector3(0, s.y - 0.2, 0), 0.010, 8)
	k.at = k.at * Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0, s.y - 0.22, 0))
	k.box("black", Vector3(-0.25, 0, -0.01), Vector3(0.25, 0.32, 0.0), 0.002)
	k.box("paper", Vector3(-0.21, 0.02, -0.014), Vector3(0.21, 0.29, -0.010), 0.0)


## A wood shop's cabinet saw or drill press ("drill").
static func _shop_tool(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	if o.get("kind", "saw") == "drill":
		k.box("locker_green", Vector3(-0.2, 0, -0.25), Vector3(0.2, 0.05, 0.25), 0.006)
		k.rod("steel", Vector3(0, 0.05, 0.12), Vector3(0, s.y - 0.1, 0.12), 0.04, 16)
		k.box("steel_dark", Vector3(-0.18, 0.92, -0.22), Vector3(0.18, 0.96, 0.10), 0.006)
		k.box("locker_green", Vector3(-0.14, s.y - 0.42, -0.24), Vector3(0.14, s.y, 0.30), 0.02)
		k.rod("chrome", Vector3(0, s.y - 0.42, -0.12), Vector3(0, s.y - 0.66, -0.12), 0.014)
		return
	k.box("locker_green", Vector3(-hx * 0.55, 0.05, -hz * 0.7), Vector3(hx * 0.55, s.y - 0.06, hz * 0.7), 0.01)
	k.box("steel", Vector3(-hx, s.y - 0.05, -hz), Vector3(hx, s.y, hz), 0.006)
	k.box("steel_dark", Vector3(-0.012, s.y, -0.16), Vector3(-0.008, s.y + 0.08, 0.16), 0.0)
	k.box("yellow", Vector3(-0.03, s.y + 0.05, -0.18), Vector3(0.01, s.y + 0.11, 0.20), 0.01)
	k.box("satin", Vector3(hx * 0.45, s.y, -hz), Vector3(hx * 0.5, s.y + 0.06, hz), 0.003)
	k.cyl("red", Vector3(-hx * 0.3, s.y - 0.22, -hz * 0.7 - 0.02), 0.03, 0.03)


## A stage: a raised platform with its curtain drawn to the sides.
static func _stage(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("walnut", Vector3(-s.x / 2, 0, -s.z / 2), Vector3(s.x / 2, s.y - 0.03, s.z / 2), 0.0)
	k.box("oak", Vector3(-s.x / 2, s.y - 0.03, -s.z / 2 - 0.03), Vector3(s.x / 2, s.y, s.z / 2), 0.005)


static func _projector_screen(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("white", Vector3(-s.x / 2, s.y - 0.09, -0.05), Vector3(s.x / 2, s.y, 0.05), 0.01)
	k.box("black", Vector3(-s.x / 2 + 0.06, 0, -0.006), Vector3(s.x / 2 - 0.06, s.y - 0.08, 0.0), 0.0)
	k.box("board_white", Vector3(-s.x / 2 + 0.10, 0.05, -0.008), Vector3(s.x / 2 - 0.10, s.y - 0.18, -0.006), 0.0)


## A school's flag at the front, on its pole.
static func _flagpole(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.cyl("skin_wall", Vector3.ZERO, 0.35, 0.12, 20)
	k.rod("satin", Vector3(0, 0.1, 0), Vector3(0, s.y, 0), 0.045, 12)
	k.ball("brass", Vector3(0, s.y - 0.08, 0), 0.08)
	const N := 14
	for i in N:
		var a := float(i) / N
		var b := float(i + 1) / N
		var za := sin(a * 7.0) * 0.12 * a
		var zb := sin(b * 7.0) * 0.12 * b
		for band in 3:
			var y0 := s.y - 0.25 - (band + 1) * 0.36 - a * 0.1
			var mat: String = ["locker_blue", "white", "red"][band]
			for q in [-1.0, 1.0]:
				k.quad(mat, Vector3(0.05 + a * 1.7, y0, za), Vector3(0.05 + b * 1.7, y0, zb), Vector3(0.05 + b * 1.7, y0 + 0.36, zb), Vector3(0.05 + a * 1.7, y0 + 0.36, za), Vector3(0, 0, q))


# ---------------------------------------------------------------- offices

## A fabric screen between desks, capped in aluminium: the box is the screen.
static func _screen(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var cloth: String = o.get("cloth", "fabric_grey")
	k.box(cloth, Vector3(-hx, 0.08, -hz), Vector3(hx, s.y - 0.02, hz), 0.004)
	k.box("satin", Vector3(-hx - 0.004, s.y - 0.022, -hz - 0.004), Vector3(hx + 0.004, s.y, hz + 0.004), 0.004)
	k.box("steel_dark", Vector3(-hx, 0, -hz), Vector3(hx, 0.08, hz), 0.0)


## The desk in a screened bay: a work top, drawers, a screen and a phone, notes pinned up behind.
static func _bay_desk(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var y := s.y
	k.box("laminate_grey", Vector3(-hx, y - 0.03, -hz), Vector3(hx, y, hz), 0.004)
	k.box("grey", Vector3(-hx + 0.03, 0.0, -hz + 0.12), Vector3(-hx + 0.43, y - 0.10, hz - 0.03), 0.006)
	for i in 3:
		k.box("steel_dark", Vector3(-hx + 0.15, 0.12 + i * 0.19, -hz + 0.108), Vector3(-hx + 0.31, 0.135 + i * 0.19, -hz + 0.12), 0.002)
	Props._monitor(k, Vector3(-0.05, y, hz - 0.37))
	Props._phone(k, Vector3(hx - 0.24, y, hz - 0.26))
	k.at = Transform3D.IDENTITY
	k.box("paper", Vector3(-hx + 0.14, y, -hz + 0.12), Vector3(-hx + 0.36, y + 0.02, -hz + 0.42), 0.0)
	for i in 4:
		var x := -hx + 0.2 + k.rng.randf() * (s.x - 0.6)
		var py := 0.92 + k.rng.randf() * 0.12
		k.box(["paper", "yellow", "pink", "paper"][i], Vector3(x, py, hz - 0.006), Vector3(x + 0.12, py + 0.16, hz - 0.001), 0.0)


static func _meeting_table(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("walnut", Vector3(-hx, s.y - 0.04, -hz), Vector3(hx, s.y, hz), 0.012)
	for x in ([-hx * 0.55, hx * 0.55] if s.x > 1.8 else [0.0]):
		k.box("steel_dark", Vector3(x - 0.05, 0.03, -0.25), Vector3(x + 0.05, s.y - 0.04, 0.25), 0.004)
		k.box("steel_dark", Vector3(x - 0.10, 0, -hz * 0.7), Vector3(x + 0.10, 0.03, hz * 0.7), 0.004)
	if s.x > 2.0:
		Props._phone(k, Vector3(0, s.y, 0))


static func _copier(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("white", Vector3(-hx, 0.06, -hz + 0.02), Vector3(hx, s.y - 0.12, hz), 0.012)
	for i in 3:
		k.box("grey", Vector3(-hx + 0.02, 0.10 + i * 0.17, -hz), Vector3(hx - 0.02, 0.25 + i * 0.17, -hz + 0.03), 0.006)
		k.box("black", Vector3(-0.10, 0.19 + i * 0.17, -hz - 0.002), Vector3(0.10, 0.215 + i * 0.17, -hz + 0.002), 0.0)
	k.box("black", Vector3(-hx + 0.04, s.y - 0.30, -hz + 0.01), Vector3(hx - 0.04, s.y - 0.18, -hz + 0.03), 0.0)
	k.box("grey", Vector3(-hx + 0.01, s.y - 0.11, -hz + 0.08), Vector3(hx - 0.01, s.y, hz - 0.01), 0.012)
	k.at = k.at * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(hx * 0.4, s.y - 0.10, -hz + 0.02))
	k.box("black", Vector3(-0.12, 0, -0.08), Vector3(0.12, 0.02, 0.08), 0.005)
	k.box("ui_white", Vector3(-0.10, 0.02, -0.06), Vector3(0.10, 0.022, 0.06), 0.0)


static func _water_cooler(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("white", Vector3(-0.15, 0, -0.15), Vector3(0.15, 0.95, 0.15), 0.012)
	k.box("black", Vector3(-0.11, 0.62, -0.154), Vector3(0.11, 0.86, -0.14), 0.004)
	for x in [-0.05, 0.05]:
		k.box("blue" if x > 0 else "red", Vector3(x - 0.015, 0.80, -0.18), Vector3(x + 0.015, 0.83, -0.15), 0.003)
	k.turn("bottle_clear", Vector3(0, 0.95, 0), [[0.04, 0.0], [0.13, 0.05], [0.13, s.y - 1.0], [0.0, s.y - 0.96]], 20)


static func _server_rack(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	k.box("black", Vector3(-hx, 0, f + 0.05), Vector3(hx, s.y, s.z / 2.0), 0.004)
	for x in [-hx, hx - 0.05]:
		k.box("black", Vector3(x, 0, f), Vector3(x + 0.05, s.y, f + 0.06), 0.003)
	var y := 0.10
	while y < s.y - 0.14:
		var h: float = [0.044, 0.088, 0.044, 0.132][k.rng.randi() % 4]
		k.box("steel_dark", Vector3(-hx + 0.055, y, f + 0.035), Vector3(hx - 0.055, y + h - 0.004, f + 0.055), 0.002)
		for i in 5:
			k.box("ui_green" if k.rng.randf() < 0.8 else "ui_amber", Vector3(hx - 0.09 - i * 0.022, y + h * 0.4, f + 0.033), Vector3(hx - 0.082 - i * 0.022, y + h * 0.4 + 0.008, f + 0.036), 0.0)
		y += h


static func _vending(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	var c: String = o.get("color", "locker_red")
	k.box(c, Vector3(-hx, 0.05, f + 0.03), Vector3(hx, s.y, s.z / 2.0), 0.01)
	k.box("black", Vector3(-hx + 0.24, 0.42, f + 0.02), Vector3(hx - 0.05, s.y - 0.12, f + 0.035), 0.004)
	for r in 5:
		var y := 0.48 + (s.y - 0.70) * r / 5.0
		_goods(k, -hx + 0.27, hx - 0.07, y, 0.20, f + 0.012, 0.02)
		k.box("lens", Vector3(-hx + 0.26, y - 0.014, f + 0.010), Vector3(hx - 0.06, y - 0.006, f + 0.02), 0.0)
	k.box("black", Vector3(-hx + 0.05, 0.95, f + 0.02), Vector3(-hx + 0.19, 1.35, f + 0.032), 0.004)
	k.box("ui_green", Vector3(-hx + 0.07, 1.28, f + 0.017), Vector3(-hx + 0.17, 1.32, f + 0.021), 0.0)
	k.box("black", Vector3(-hx + 0.24, 0.14, f + 0.02), Vector3(hx - 0.05, 0.32, f + 0.032), 0.004)


## A kitchenette: cupboards under and over a counter, sink, microwave and coffee maker.
static func _kitchenette(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	var b := s.z / 2.0
	const Y := 0.90
	k.box("laminate_grey", Vector3(-hx, 0.08, f + 0.03), Vector3(hx, Y - 0.035, b), 0.003)
	k.box("black", Vector3(-hx, 0, f + 0.08), Vector3(hx, 0.08, b), 0.0)
	k.box("stone", Vector3(-hx, Y - 0.035, f), Vector3(hx, Y, b), 0.004)
	const TOP := 2.2   # the wall cupboards, above the box
	k.box("laminate_grey", Vector3(-hx, 1.42, b - 0.34), Vector3(hx, TOP, b), 0.003)
	var n := maxi(1, roundi(s.x / 0.45))
	for i in n:
		var x := -hx + s.x * i / n
		k.box("white", Vector3(x + 0.006, 0.10, f + 0.012), Vector3(x + s.x / n - 0.006, Y - 0.05, f + 0.03), 0.003)
		k.box("white", Vector3(x + 0.006, 1.43, b - 0.36), Vector3(x + s.x / n - 0.006, TOP - 0.01, b - 0.34), 0.003)
		k.rod("steel", Vector3(x + 0.05, Y - 0.22, f), Vector3(x + 0.05, Y - 0.10, f), 0.005)
		k.rod("steel", Vector3(x + 0.05, 1.48, b - 0.372), Vector3(x + 0.05, 1.60, b - 0.372), 0.005)
	k.box("steel_dark", Vector3(-0.25, Y - 0.002, f + 0.12), Vector3(0.25, Y + 0.003, b - 0.14), 0.0)
	k.rod("chrome", Vector3(0, Y, b - 0.09), Vector3(0, Y + 0.25, b - 0.09), 0.011)
	k.rod("chrome", Vector3(0, Y + 0.25, b - 0.09), Vector3(0, Y + 0.23, b - 0.28), 0.010)
	if s.x > 1.6:
		_microwave_at(k, Vector3(hx - 0.32, Y, b - 0.22))
		k.box("black", Vector3(-hx + 0.10, Y, b - 0.32), Vector3(-hx + 0.32, Y + 0.34, b - 0.06), 0.01)
		k.cyl("glass", Vector3(-hx + 0.21, Y + 0.02, b - 0.38), 0.06, 0.13, 14)


# ---------------------------------------------------------------- stores

## Store shelving with goods on both sides, a coloured strip along each shelf's edge.
static func _gondola(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var both: bool = o.get("both", true)
	var rows := 4 if s.y < 1.7 else 5
	k.box("white", Vector3(-hx, 0, -0.02 if both else hz - 0.03), Vector3(hx, s.y, 0.02 if both else hz), 0.0)
	for q in ([0, 1] if both else [0]):
		var keep := k.at
		if q == 1:
			k.at = keep * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		var depth := hz - 0.03 if both else s.z - 0.05
		for r in rows:
			var y := 0.14 + (s.y - 0.20) * r / rows
			var d := depth if r == 0 else depth * 0.82
			var back := -0.02 if both else hz - 0.03
			k.box("white", Vector3(-hx, y - 0.025, back - d), Vector3(hx, y, back), 0.0)
			k.box("ui_white", Vector3(-hx, y - 0.034, back - d - 0.006), Vector3(hx, y + 0.002, back - d), 0.0)
			_goods(k, -hx + 0.02, hx - 0.02, y, (s.y - 0.20) / rows - 0.04, back - d + 0.03, d - 0.06)
		k.box("grey", Vector3(-hx, 0, (-0.02 if both else hz - 0.03) - depth + 0.03), Vector3(hx, 0.115, 0), 0.0)
		k.at = keep


## A checkout: belt, scanner, till screen and a bagging end; its number on a lit pole.
static func _checkout(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("laminate_grey", Vector3(-hx, 0.06, -hz), Vector3(hx, s.y - 0.04, hz), 0.006)
	k.box("black", Vector3(-hx + 0.03, 0, -hz + 0.03), Vector3(hx - 0.03, 0.06, hz - 0.03), 0.0)
	k.box("steel", Vector3(-hx, s.y - 0.04, -hz), Vector3(hx, s.y, hz), 0.004)
	k.box("rubber", Vector3(-0.1, s.y, -hz + 0.08), Vector3(hx - 0.06, s.y + 0.004, hz - 0.10), 0.0)
	k.box("stone", Vector3(-0.46, s.y, -hz + 0.12), Vector3(-0.16, s.y + 0.005, hz - 0.12), 0.0)
	k.rod("steel_dark", Vector3(-0.34, s.y, hz - 0.07), Vector3(-0.34, s.y + 0.30, hz - 0.07), 0.016)
	k.box("black", Vector3(-0.52, s.y + 0.25, hz - 0.09), Vector3(-0.16, s.y + 0.50, hz - 0.06), 0.005)
	k.box("ui_white", Vector3(-0.50, s.y + 0.27, hz - 0.058), Vector3(-0.18, s.y + 0.48, hz - 0.056), 0.0)
	k.box("black", Vector3(-0.62, s.y + 0.06, -hz + 0.05), Vector3(-0.52, s.y + 0.22, -hz + 0.09), 0.005)
	for i in 2:
		k.rod("steel", Vector3(-hx + 0.12, s.y, -0.12 + i * 0.24), Vector3(-hx + 0.12, s.y + 0.42, -0.12 + i * 0.24), 0.008)
	k.rod("steel_dark", Vector3(hx - 0.05, s.y, hz - 0.06), Vector3(hx - 0.05, 2.15, hz - 0.06), 0.016)
	k.box("lens", Vector3(hx - 0.17, 2.0, hz - 0.17), Vector3(hx + 0.07, 2.24, hz + 0.05), 0.012)
	for i in clampi(int(o.get("number", 1)), 1, 5):
		k.box("red", Vector3(hx - 0.14 + i * 0.034, 2.06, hz - 0.172), Vector3(hx - 0.125 + i * 0.034, 2.18, hz - 0.17), 0.0)


## A round-ended rail of clothes on hangers.
static func _clothes_rack(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	for x in [-hx + 0.03, hx - 0.03]:
		k.rod("chrome", Vector3(x, 0.03, 0), Vector3(x, s.y, 0), 0.014)
		k.rod("chrome", Vector3(x, 0.03, -s.z / 2.0 + 0.05), Vector3(x, 0.03, s.z / 2.0 - 0.05), 0.014)
	k.rod("chrome", Vector3(-hx + 0.03, s.y, 0), Vector3(hx - 0.03, s.y, 0), 0.014)
	var x := -hx + 0.12
	var mats := ["fabric_blue", "fabric_teal", "fabric_sand", "fabric_rust", "white", "black", "pink", "fabric_grey"]
	while x < hx - 0.12:
		var m: String = mats[k.rng.randi() % mats.size()]
		for i in k.rng.randi_range(3, 6):
			if x > hx - 0.12:
				break
			var l := s.y - 0.12 - k.rng.randf_range(0.62, 0.78)
			k.rod("steel", Vector3(x, s.y + 0.01, 0), Vector3(x, s.y - 0.08, 0), 0.002, 4)
			k.box(m, Vector3(x - 0.014, l, -0.20), Vector3(x + 0.014, s.y - 0.10, 0.20), 0.012)
			x += 0.042


## An upright cooler with lit glass doors and drinks inside.
static func _cooler(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var f := -s.z / 2.0
	var b := s.z / 2.0
	k.box("black", Vector3(-hx, 0, b - 0.05), Vector3(hx, s.y, b), 0.0)
	k.box("black", Vector3(-hx, 0, f + 0.04), Vector3(hx, 0.22, b), 0.004)
	k.box("black", Vector3(-hx, s.y - 0.22, f + 0.04), Vector3(hx, s.y, b), 0.004)
	k.box("ui_white", Vector3(-hx + 0.05, s.y - 0.18, f + 0.034), Vector3(hx - 0.05, s.y - 0.04, f + 0.04), 0.0)
	for x in [-hx, hx - 0.04]:
		k.box("black", Vector3(x, 0.22, f + 0.04), Vector3(x + 0.04, s.y - 0.22, b), 0.0)
	var n := maxi(1, roundi(s.x / 0.75))
	for i in n:
		var x0 := -hx + s.x * i / n
		var x1 := x0 + s.x / n
		for e in [[x0 + 0.01, 0.23, x0 + 0.05, s.y - 0.23], [x1 - 0.05, 0.23, x1 - 0.01, s.y - 0.23], [x0 + 0.05, 0.23, x1 - 0.05, 0.27], [x0 + 0.05, s.y - 0.27, x1 - 0.05, s.y - 0.23]]:
			k.box("satin", Vector3(e[0], e[1], f), Vector3(e[2], e[3], f + 0.035), 0.003)
		k.quad("glass", Vector3(x0 + 0.05, 0.27, f + 0.015), Vector3(x1 - 0.05, 0.27, f + 0.015), Vector3(x1 - 0.05, s.y - 0.27, f + 0.015), Vector3(x0 + 0.05, s.y - 0.27, f + 0.015), Vector3(0, 0, -1))
		k.rod("steel", Vector3(x0 + 0.03, 0.9, f - 0.03), Vector3(x0 + 0.03, 1.3, f - 0.03), 0.009)
		k.box("lens", Vector3(x1 - 0.045, 0.28, f + 0.05), Vector3(x1 - 0.03, s.y - 0.28, f + 0.065), 0.0)
		for r in 5:
			var y := 0.24 + (s.y - 0.50) * r / 5.0
			k.box("steel", Vector3(x0 + 0.04, y - 0.012, f + 0.08), Vector3(x1 - 0.04, y, b - 0.05), 0.0)
			_goods(k, x0 + 0.05, x1 - 0.05, y, 0.27, f + 0.09, 0.10)


## Warehouse racking: blue posts, orange beams, pallets of wrapped cartons on each level.
static func _pallet_rack(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var bays := maxi(1, roundi(s.x / 2.6))
	var levels := maxi(1, int(s.y / 1.6))
	for i in bays + 1:
		var x := clampf(-hx + s.x * i / bays, -hx + 0.045, hx - 0.045)
		for z in [-hz + 0.04, hz - 0.04]:
			k.box("rack_blue", Vector3(x - 0.04, 0, z - 0.035), Vector3(x + 0.04, s.y, z + 0.035), 0.003)
		var y := 0.2
		var side := 1.0
		while y < s.y - 0.7:
			k.rod("rack_blue", Vector3(x, y, -side * (hz - 0.05)), Vector3(x, y + 0.7, side * (hz - 0.05)), 0.014, 5)
			y += 0.7
			side = -side
	for b in bays:
		var x0 := -hx + s.x * b / bays + 0.05
		var x1 := -hx + s.x * (b + 1) / bays - 0.05
		for l in levels:
			var y := 0.0 if l == 0 else s.y * l / levels
			if l > 0:
				for z in [-hz + 0.02, hz - 0.07]:
					k.box("rack_orange", Vector3(x0, y - 0.12, z), Vector3(x1, y, z + 0.05), 0.003)
			for q in 2:
				if k.rng.randf() < 0.14:
					continue
				var c := x0 + (x1 - x0) * (q + 0.5) / 2.0
				_pallet_at(k, Vector3(c, y, 0), minf(1.05, (x1 - x0) / 2.0 - 0.08), minf(s.z - 0.12, 1.0), minf(1.15, s.y / levels - 0.30) * k.rng.randf_range(0.7, 1.0))


static func _pallet_at(k: Props.Parts, p: Vector3, w: float, d: float, h: float) -> void:
	for z in [-d / 2.0, -0.05, d / 2.0 - 0.10]:
		k.box("pallet", p + Vector3(-w / 2.0, 0.0, z), p + Vector3(w / 2.0, 0.10, z + 0.10), 0.0)
	for i in 6:
		var x := -w / 2.0 + (w - 0.10) * i / 5.0
		k.box("pallet", p + Vector3(x, 0.10, -d / 2.0), p + Vector3(x + 0.10, 0.12, d / 2.0), 0.0)
	var rows := maxi(1, int(h / 0.32))
	var mat: String = ["card", "card_dark", "card", "wrap"][k.rng.randi() % 4]
	for r in rows:
		for i in 3:
			var bw := (w - 0.04) / 3.0
			var x := -w / 2.0 + 0.02 + bw * i
			k.box(mat, p + Vector3(x, 0.12 + r * h / rows, -d / 2.0 + 0.02), p + Vector3(x + bw - 0.006, 0.12 + (r + 1) * h / rows - 0.005, d / 2.0 - 0.02), 0.004)
			if mat != "wrap":
				k.box("tape", p + Vector3(x + bw * 0.42, 0.12 + r * h / rows + 0.01, -d / 2.0 + 0.0185), p + Vector3(x + bw * 0.58, 0.12 + (r + 1) * h / rows - 0.02, -d / 2.0 + 0.02), 0.0)


static func _pallet(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	_pallet_at(k, Vector3.ZERO, s.x, s.z, s.y - 0.13)


## A nest of shopping carts.
static func _carts(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var n := maxi(1, int((s.z - 0.7) / 0.24))
	for i in n:
		var z := -s.z / 2.0 + i * 0.24
		for x in [-0.25, 0.25]:
			k.rod("steel", Vector3(x, 0.12, z + 0.05), Vector3(x, 0.14, z + 0.85), 0.012, 6)
			k.rod("steel", Vector3(x, 0.14, z + 0.85), Vector3(x, 0.98, z + 0.90), 0.012, 6)
			k.rod("steel", Vector3(x * 0.8, 0.86, z + 0.02), Vector3(x, 0.92, z + 0.86), 0.007, 6)
			for w in [z + 0.10, z + 0.80]:
				k.rod("rubber", Vector3(x - 0.015, 0.06, w), Vector3(x + 0.015, 0.06, w), 0.055, 12)
			for r in 4:
				k.rod("steel", Vector3(x * 0.8, 0.50 + r * 0.09, z + 0.06), Vector3(x, 0.50 + r * 0.10, z + 0.86), 0.003, 4)
		k.rod("red", Vector3(-0.26, 0.99, z + 0.91), Vector3(0.26, 0.99, z + 0.91), 0.016)
		k.box("steel", Vector3(-0.20, 0.47, z + 0.05), Vector3(0.20, 0.475, z + 0.84), 0.0)


# ---------------------------------------------------------------- outdoors

static func _bench(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	for x in [-hx + 0.15, hx - 0.19]:
		k.box("iron", Vector3(x, 0, -0.20), Vector3(x + 0.04, 0.42, 0.22), 0.006)
		k.box("iron", Vector3(x, 0.42, 0.18), Vector3(x + 0.04, s.y, 0.24), 0.006)
	for i in 4:
		k.box("oak", Vector3(-hx, 0.42, -0.22 + i * 0.105), Vector3(hx, 0.45, -0.13 + i * 0.105), 0.006)
	for i in 3:
		k.box("oak", Vector3(-hx, 0.54 + i * 0.12, 0.16), Vector3(hx, 0.63 + i * 0.12, 0.185), 0.006)


static func _bike_rack(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var n := maxi(2, int(s.x / 0.7))
	for i in n:
		var x := -s.x / 2.0 + s.x * (i + 0.5) / n
		k.rod("satin", Vector3(x, 0, -0.35), Vector3(x, 0.62, -0.35), 0.024)
		k.rod("satin", Vector3(x, 0, 0.35), Vector3(x, 0.62, 0.35), 0.024)
		for j in 8:
			var a := PI * j / 8.0
			var b := PI * (j + 1) / 8.0
			k.rod("satin", Vector3(x, 0.62 + sin(a) * 0.22, -cos(a) * 0.35), Vector3(x, 0.62 + sin(b) * 0.22, -cos(b) * 0.35), 0.024)
