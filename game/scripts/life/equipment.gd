class_name Equipment
## What fills the shop, the fire station, the apartments, the factory, the mall and the hospital,
## in the same frame as Props: metres, the middle of the box's floor side at the origin, y up, the
## front facing -Z.

const FINISHES := {
	"turnout": [Color(0.52, 0.40, 0.22), 0.95, 0.0], "hivis": [Color(0.80, 0.86, 0.12), 0.6, 0.0],
	"machine": [Color(0.80, 0.81, 0.80), 0.35, 0.1], "machine_blue": [Color(0.10, 0.27, 0.45), 0.4, 0.1],
	"machine_green": [Color(0.20, 0.38, 0.30), 0.45, 0.1], "safety": [Color(0.90, 0.68, 0.06), 0.45, 0.0],
	"belt": [Color(0.07, 0.07, 0.075), 0.8, 0.0], "gown": [Color(0.52, 0.68, 0.72), 0.95, 0.0],
	"clinic": [Color(0.86, 0.89, 0.90), 0.35, 0.0], "clinic_blue": [Color(0.30, 0.50, 0.62), 0.45, 0.0],
	"mattress": [Color(0.20, 0.34, 0.46), 0.7, 0.0], "water": [Color(0.10, 0.28, 0.32), 0.04, 0.1],
	"peg": [Color(0.72, 0.64, 0.50), 0.9, 0.0], "hose": [Color(0.78, 0.72, 0.56), 0.9, 0.0],
	"tub": [Color(0.94, 0.94, 0.93), 0.1, 0.0], "tank": [Color(0.74, 0.76, 0.77), 0.3, 0.6],
}
static var _known := {}


static func has(model: String) -> bool:
	if _known.is_empty():
		for m in load("res://scripts/life/equipment.gd").get_script_method_list():
			_known[m.name] = true
	return _known.has("_" + model)


static func make(model: String, k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	Callable(Equipment, "_" + model).call(k, s, o)


static func v3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _pic(k: Props.Parts, c: Vector3, w: float, h: float) -> void:
	k.box("black", c - v3(w / 2, h / 2, 0), c + v3(w / 2, h / 2, 0.04), 0.005)
	k.box("screen", c - v3(w / 2 - 0.015, h / 2 - 0.015, 0.003), c + v3(w / 2 - 0.015, h / 2 - 0.015, 0), 0.0)
	for i in 4:
		var y := c.y + h * (0.30 - 0.2 * i)
		k.box(["ui_green", "ui_white", "ui_amber", "ui_green"][i], v3(c.x - w * 0.40, y, c.z - 0.0045), v3(c.x - w * 0.40 + w * (0.35 + 0.4 * k.rng.randf()), y + h * 0.05, c.z - 0.003), 0.0)


# ---------------------------------------------------------------- the shop and the fire station

## Open lockers with a crew's coats, helmets and boots.
static func _turnout_rack(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	var n := maxi(1, roundi(s.x / 0.62))
	var w := s.x / n
	k.box("red", v3(-hx, 0, hz - 0.02), v3(hx, s.y, hz), 0.0)
	for y: float in [0.10, 1.62, s.y - 0.03]:
		k.box("red", v3(-hx, y, -hz), v3(hx, y + 0.03, hz), 0.003)
	for i in n + 1:
		var x := -hx + w * i
		k.box("red", v3(maxf(x - 0.012, -hx), 0, -hz), v3(minf(x + 0.012, hx), s.y, hz), 0.003)
	for i in n:
		var x := -hx + w * (i + 0.5)
		k.box("turnout", v3(x - 0.20, 0.72, -0.10), v3(x + 0.20, 1.50, 0.12), 0.05)
		for sx: float in [-1.0, 1.0]:
			k.box("turnout", v3(x + sx * 0.20 - 0.05, 0.80, -0.07), v3(x + sx * 0.20 + 0.05, 1.44, 0.07), 0.04)
			k.box("rubber", v3(x + sx * 0.10 - 0.055, 0.13, -0.18), v3(x + sx * 0.10 + 0.055, 0.46, 0.04), 0.03)
			k.box("safety", v3(x + sx * 0.10 - 0.058, 0.42, -0.10), v3(x + sx * 0.10 + 0.058, 0.47, 0.045), 0.01)
		for y: float in [0.80, 1.16]:
			k.box("hivis", v3(x - 0.203, y, -0.103), v3(x + 0.203, y + 0.055, 0.123), 0.01)
		k.turn("red" if i == 0 else "black", v3(x, 1.66, -0.02), [[0.20, 0.0], [0.20, 0.012], [0.13, 0.03], [0.125, 0.10], [0.06, 0.17], [0.0, 0.18]], 14)


## Hoses rolled on their rack.
static func _hose_rack(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	for x: float in [-hx + 0.02, hx - 0.02]:
		for z: float in [-hz + 0.02, hz - 0.02]:
			k.rod("steel_dark", v3(x, 0, z), v3(x, s.y, z), 0.02)
	var rows := maxi(1, int(s.y / 0.58))
	for r in rows:
		var y := 0.10 + r * 0.58
		k.box("steel_dark", v3(-hx, y, -hz), v3(hx, y + 0.03, hz), 0.003)
		for i in int(s.x / 0.16):
			var x := -hx + 0.09 + 0.16 * i
			var mat := "hose" if (i + r) % 4 else "safety"
			k.rod(mat, v3(x - 0.05, y + 0.27, 0), v3(x + 0.05, y + 0.27, 0), 0.23, 16)
			k.rod("black", v3(x - 0.053, y + 0.27, 0), v3(x + 0.053, y + 0.27, 0), 0.05, 8)


## A bench with a vice and drawers, and the tools on a board over it.
static func _workbench(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("oak", v3(-hx, 0.84, -hz), v3(hx, 0.90, hz), 0.006)
	k.box("steel_dark", v3(-hx + 0.03, 0.0, -hz + 0.05), v3(-hx + 0.50, 0.84, hz), 0.006)
	for i in 4:
		k.box("red", v3(-hx + 0.05, 0.06 + 0.195 * i, -hz + 0.03), v3(-hx + 0.48, 0.245 + 0.195 * i, -hz + 0.06), 0.004)
		k.rod("steel", v3(-hx + 0.14, 0.20 + 0.195 * i, -hz + 0.015), v3(-hx + 0.39, 0.20 + 0.195 * i, -hz + 0.015), 0.006, 6)
	for z: float in [-hz + 0.05, hz - 0.05]:
		k.box("steel_dark", v3(hx - 0.07, 0, z - 0.03), v3(hx - 0.01, 0.84, z + 0.03), 0.004)
	k.box("steel_dark", v3(-hx + 0.5, 0.20, -hz + 0.08), v3(hx - 0.02, 0.23, hz), 0.003)
	k.box("card", v3(hx - 0.6, 0.23, -hz + 0.14), v3(hx - 0.15, 0.52, hz - 0.1), 0.006)
	k.box("machine_blue", v3(hx - 0.36, 0.90, -hz + 0.02), v3(hx - 0.18, 1.02, -hz + 0.24), 0.01)
	k.rod("steel", v3(hx - 0.38, 0.97, -hz - 0.01), v3(hx - 0.16, 0.97, -hz - 0.01), 0.012)
	k.box("machine_blue", v3(hx - 0.34, 0.90, -hz + 0.02), v3(hx - 0.20, 1.08, -hz + 0.07), 0.008)
	if s.y > 1.4:
		k.box("peg", v3(-hx, 1.02, hz - 0.025), v3(hx, s.y, hz), 0.003)
		var x := -hx + 0.12
		while x < hx - 0.12:
			var t := k.rng.randi() % 4
			var y := s.y - 0.12
			match t:
				0:   # screwdrivers
					for i in 3:
						k.rod(["red", "yellow", "blue"][i], v3(x + i * 0.05, y, hz - 0.045), v3(x + i * 0.05, y - 0.10, hz - 0.045), 0.012, 6)
						k.rod("steel", v3(x + i * 0.05, y - 0.10, hz - 0.045), v3(x + i * 0.05, y - 0.24, hz - 0.045), 0.004, 5)
				1:   # a hammer
					k.rod("oak", v3(x + 0.06, y - 0.32, hz - 0.045), v3(x + 0.06, y, hz - 0.045), 0.012, 6)
					k.box("steel_dark", v3(x, y - 0.03, hz - 0.065), v3(x + 0.13, y + 0.015, hz - 0.03), 0.006)
				2:   # spanners
					for i in 4:
						k.box("steel", v3(x + i * 0.04, y - 0.12 - i * 0.03, hz - 0.036), v3(x + i * 0.04 + 0.016, y, hz - 0.028), 0.002)
				3:   # a coil of cable
					k.turn("red", v3(x + 0.08, y - 0.14, hz - 0.05), [[0.05, 0.0], [0.09, 0.0], [0.09, 0.03], [0.05, 0.03]], 12)
			x += 0.26


static func _tool_chest(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	var c: String = o.get("color", "red")
	for x: float in [-hx + 0.07, hx - 0.07]:
		for z: float in [-hz + 0.07, hz - 0.07]:
			k.rod("rubber", v3(x - 0.02, 0.05, z), v3(x + 0.02, 0.05, z), 0.05, 10)
	k.box(c, v3(-hx, 0.11, -hz + 0.015), v3(hx, s.y - 0.02, hz), 0.012)
	k.box("black", v3(-hx, s.y - 0.02, -hz), v3(hx, s.y, hz), 0.004)
	var y := 0.14
	var h := (s.y - 0.18) / 6.0
	for i in 6:
		k.box(c, v3(-hx + 0.03, y, -hz), v3(hx - 0.03, y + h - 0.012, -hz + 0.02), 0.004)
		k.rod("chrome", v3(-hx + 0.08, y + h * 0.68, -hz - 0.012), v3(hx - 0.08, y + h * 0.68, -hz - 0.012), 0.007, 6)
		y += h


## A board on the wall with alarm devices wired up for trying things on.
static func _test_board(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var f := -s.z / 2
	k.box("oak", v3(-hx, 0, f + 0.06), v3(hx, s.y, s.z / 2), 0.004)
	k.box("red", v3(hx - 0.62, s.y * 0.42, f), v3(hx - 0.12, s.y - 0.12, f + 0.06), 0.008)
	k.box("screen", v3(hx - 0.50, s.y * 0.66, f - 0.002), v3(hx - 0.24, s.y * 0.66 + 0.10, f), 0.0)
	for i in 3:
		k.box(["ui_green", "ui_amber", "ui_red"][i], v3(hx - 0.50 + 0.05 * i, s.y * 0.58, f - 0.002), v3(hx - 0.47 + 0.05 * i, s.y * 0.58 + 0.02, f), 0.0)
	var n := int((s.x - 0.9) / 0.36)
	for i in n:
		var x := hx - 0.95 - 0.36 * i
		k.box("steel", v3(x - 0.012, s.y * 0.30, f + 0.045), v3(x + 0.012, s.y * 0.88, f + 0.06), 0.0)
		k.box(["red", "white"][i % 2], v3(x - 0.06, s.y * 0.62, f + 0.01), v3(x + 0.06, s.y * 0.62 + 0.13, f + 0.06), 0.008)
		k.box("lens", v3(x - 0.03, s.y * 0.62 + 0.03, f + 0.004), v3(x + 0.03, s.y * 0.62 + 0.07, f + 0.012), 0.003)
		k.cyl("white", v3(x, s.y * 0.24, f + 0.03), 0.05, 0.04, 14)
	k.box("steel", v3(-hx + 0.05, s.y * 0.88, f + 0.045), v3(hx - 0.3, s.y * 0.88 + 0.024, f + 0.06), 0.0)


## A compressor on its tank.
static func _compressor(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var r := minf(s.z / 2 - 0.03, s.y * 0.26)
	k.rod("machine_blue", v3(-hx + 0.08, r + 0.12, 0), v3(hx - 0.08, r + 0.12, 0), r, 18)
	for x: float in [-hx + 0.22, hx - 0.22]:
		k.box("steel_dark", v3(x - 0.03, 0, -r * 0.8), v3(x + 0.03, 0.2, r * 0.8), 0.003)
	var y := 2.0 * r + 0.12
	k.box("steel_dark", v3(-hx * 0.75, y - 0.03, -r * 0.7), v3(hx * 0.75, y, r * 0.7), 0.004)
	k.box("machine_blue", v3(-hx * 0.66, y, -r * 0.5), v3(-hx * 0.18, s.y - 0.06, r * 0.5), 0.02)
	for i in 5:
		k.box("steel", v3(-hx * 0.68, y + 0.10 + i * 0.055, -r * 0.55), v3(-hx * 0.16, y + 0.115 + i * 0.055, r * 0.55), 0.0)
	k.rod("steel_dark", v3(hx * 0.12, y + r * 0.52, 0), v3(hx * 0.62, y + r * 0.52, 0), r * 0.48, 14)
	k.box("safety", v3(-hx * 0.15, y, -r * 0.8), v3(hx * 0.10, s.y, -r * 0.5), 0.01)
	k.cyl("steel", v3(hx - 0.2, y - 0.02, -r * 0.4), 0.02, 0.12, 8)


static func _bunk(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("oak", v3(-hx, 0.0, hz - 0.05), v3(hx, s.y, hz), 0.006)
	k.box("oak", v3(-hx, 0.0, -hz), v3(hx, 0.55, -hz + 0.04), 0.006)
	k.box("oak", v3(-hx, 0.18, -hz + 0.04), v3(hx, 0.32, hz - 0.05), 0.004)
	k.box("linen", v3(-hx + 0.02, 0.32, -hz + 0.05), v3(hx - 0.02, 0.50, hz - 0.06), 0.04)
	k.box(o.get("cloth", "fabric_blue"), v3(-hx + 0.005, 0.36, -hz + 0.05), v3(hx - 0.005, 0.53, hz - 0.55), 0.05)
	k.box("white", v3(-hx * 0.7, 0.50, hz - 0.45), v3(hx * 0.7, 0.62, hz - 0.10), 0.05)


# ---------------------------------------------------------------- homes

static func _tv_stand(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("walnut", v3(-hx, 0.08, -hz + 0.01), v3(hx, 0.48, hz), 0.005)
	for i in 3:
		k.box("oak", v3(-hx + 0.02 + (s.x - 0.04) / 3 * i + 0.005, 0.11, -hz), v3(-hx + 0.02 + (s.x - 0.04) / 3 * (i + 1) - 0.005, 0.45, -hz + 0.015), 0.004)
	for x: float in [-hx + 0.08, hx - 0.08]:
		k.box("black", v3(x - 0.02, 0, -hz + 0.05), v3(x + 0.02, 0.08, hz - 0.05), 0.0)
	k.box("black", v3(-0.25, 0.48, -0.08), v3(0.25, 0.495, 0.10), 0.003)
	k.box("black", v3(-hx * 0.86, 0.54, 0.0), v3(hx * 0.86, s.y, 0.04), 0.006)
	k.box("screen", v3(-hx * 0.86 + 0.012, 0.552, -0.003), v3(hx * 0.86 - 0.012, s.y - 0.012, 0.0), 0.0)


## A kitchen stove with a pan on it, and its small hood.
static func _stove(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("white", v3(-hx, 0.03, -hz + 0.03), v3(hx, 0.90, hz), 0.006)
	k.box("black", v3(-hx + 0.02, 0.90, -hz + 0.03), v3(hx - 0.02, 0.915, hz - 0.08), 0.004)
	k.box("white", v3(-hx, 0.90, hz - 0.08), v3(hx, 1.08, hz), 0.006)
	k.box("ui_green", v3(-0.06, 0.98, hz - 0.082), v3(0.06, 1.02, hz - 0.08), 0.0)
	k.box("stone", v3(-hx + 0.10, 0.38, -hz + 0.015), v3(hx - 0.10, 0.66, -hz + 0.032), 0.004)
	k.rod("steel", v3(-hx + 0.08, 0.76, -hz), v3(hx - 0.08, 0.76, -hz), 0.010)
	for i in 4:
		k.rod("black", v3(-hx + 0.14 + 0.16 * i, 0.84, -hz + 0.03), v3(-hx + 0.14 + 0.16 * i, 0.84, -hz + 0.005), 0.018, 10)
	for x: float in [-hx * 0.5, hx * 0.5]:
		for z: float in [-hz * 0.4, hz * 0.4]:
			k.turn("steel_dark", v3(x, 0.915, z), [[0.06, 0.0], [0.09, 0.0], [0.09, 0.006], [0.06, 0.006]], 14)
	Props._pan(k, v3(-hx * 0.5, 0.92, -hz * 0.4))
	if s.y > 1.6:
		k.box("white", v3(-hx, s.y - 0.16, -hz + 0.18), v3(hx, s.y, hz), 0.006)
		k.box("lens_warm", v3(-0.12, s.y - 0.163, -0.05), v3(0.12, s.y - 0.16, 0.05), 0.0)


static func _bathtub(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("tub", v3(-hx, 0, -hz), v3(hx, 0.50, -hz + 0.07), 0.012)
	k.box("tub", v3(-hx, 0, hz - 0.05), v3(hx, 0.50, hz), 0.012)
	for x: float in [-hx, hx - 0.09]:
		k.box("tub", v3(x, 0, -hz), v3(x + 0.09, 0.50, hz), 0.012)
	k.box("tub", v3(-hx, 0, -hz), v3(hx, 0.12, hz), 0.0)
	k.rod("chrome", v3(hx - 0.02, 0.62, 0), v3(hx - 0.20, 0.60, 0), 0.018)
	if s.y > 1.8:
		k.rod("chrome", v3(-hx, s.y - 0.05, -hz + 0.02), v3(hx, s.y - 0.05, -hz + 0.02), 0.012)
		k.rod("chrome", v3(hx - 0.02, s.y - 0.12, 0), v3(hx - 0.18, s.y - 0.17, 0), 0.010)
		k.turn("chrome", v3(hx - 0.20, s.y - 0.22, 0), [[0.05, 0.0], [0.015, 0.05]], 12)
		for i in 9:   # the curtain, drawn back
			k.box("linen", v3(-hx + 0.02 + i * 0.05, 0.30, -hz + (0.0 if i % 2 else 0.02)), v3(-hx + 0.07 + i * 0.05, s.y - 0.06, -hz + (0.015 if i % 2 else 0.035)), 0.004)


static func _mailboxes(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var f := -s.z / 2
	k.box("steel_dark", v3(-hx, 0, f + 0.02), v3(hx, s.y, s.z / 2), 0.006)
	var cols := maxi(1, int(s.x / 0.30))
	var rows := maxi(1, int(s.y / 0.16))
	for c in cols:
		for r in rows:
			var x := -hx + 0.02 + (s.x - 0.04) * c / cols
			var y := 0.02 + (s.y - 0.04) * r / rows
			k.box("brass", v3(x + 0.006, y + 0.006, f), v3(x + (s.x - 0.04) / cols - 0.006, y + (s.y - 0.04) / rows - 0.006, f + 0.022), 0.003)
			k.box("black", v3(x + 0.05, y + 0.06, f - 0.003), v3(x + 0.065, y + 0.085, f), 0.0)


static func _treadmill(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("black", v3(-hx + 0.06, 0.05, -hz), v3(hx - 0.06, 0.20, hz), 0.02)
	k.box("belt", v3(-hx + 0.14, 0.20, -hz + 0.05), v3(hx - 0.14, 0.21, hz - 0.35), 0.002)
	for x: float in [-hx + 0.09, hx - 0.09]:
		k.box("steel_dark", v3(x - 0.03, 0.15, hz - 0.34), v3(x + 0.03, s.y - 0.12, hz - 0.24), 0.01)
		k.rod("rubber", v3(x, 0.92, hz - 0.3), v3(x, 0.92, hz - 0.95), 0.02)
	k.box("black", v3(-hx + 0.06, s.y - 0.32, hz - 0.36), v3(hx - 0.06, s.y, hz - 0.28), 0.02)
	_pic(k, v3(0, s.y - 0.15, hz - 0.365), 0.42, 0.22)


# ---------------------------------------------------------------- the factory

## A light stack for the top of a machine.
static func _stack(k: Props.Parts, p: Vector3) -> void:
	k.cyl("black", p, 0.03, 0.06, 10)
	k.cyl("ui_green", p + v3(0, 0.06, 0), 0.03, 0.06, 10)
	k.cyl("ui_amber", p + v3(0, 0.12, 0), 0.03, 0.06, 10)
	k.cyl("red", p + v3(0, 0.18, 0), 0.03, 0.06, 10)


## A machining centre in its enclosure: a window in sliding doors and a control panel on an arm.
static func _cnc(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	var t := s.y - 0.25
	k.box("steel_dark", v3(-hx + 0.05, 0, -hz + 0.12), v3(hx - 0.05, 0.12, hz), 0.0)
	k.box("machine", v3(-hx, 0.12, -hz + 0.06), v3(hx, t, hz), 0.03)
	k.box(o.get("color", "machine_blue"), v3(-hx - 0.004, 0.12, -hz + 0.05), v3(hx + 0.004, 0.55, hz - 0.05), 0.02)
	k.box("machine", v3(-hx * 0.55, 0.60, -hz + 0.02), v3(hx * 0.40, t - 0.12, -hz + 0.07), 0.01)
	k.box("stone", v3(-hx * 0.48, 0.95, -hz + 0.012), v3(hx * 0.33, t - 0.25, -hz + 0.022), 0.004)
	k.box("lens", v3(-hx * 0.40, t - 0.32, -hz + 0.009), v3(hx * 0.25, t - 0.29, -hz + 0.013), 0.0)
	k.box("machine", v3(hx * 0.52, 0.95, -hz - 0.02), v3(hx * 0.92, 1.75, -hz + 0.08), 0.015)
	_pic(k, v3(hx * 0.72, 1.52, -hz - 0.025), hx * 0.32, 0.26)
	for r in 3:
		for c in 5:
			k.box(["ui_white", "ui_green", "ui_amber"][r] if k.rng.randf() < 0.3 else "grey", v3(hx * 0.57 + c * 0.045, 1.06 + r * 0.06, -hz - 0.026), v3(hx * 0.57 + c * 0.045 + 0.03, 1.10 + r * 0.06, -hz - 0.02), 0.0)
	k.cyl("red", v3(hx * 0.86, 1.02, -hz - 0.03), 0.025, 0.04, 10)
	_stack(k, v3(-hx * 0.8, t, 0))


static func _press(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("machine_green", v3(-hx, 0, -hz + 0.1), v3(hx, 0.85, hz), 0.02)
	k.box("machine_green", v3(-hx, 0.85, 0.05), v3(hx, s.y - 0.25, hz), 0.02)
	k.box("machine_green", v3(-hx, s.y * 0.60, -hz + 0.05), v3(hx, s.y - 0.25, 0.1), 0.03)
	k.box("steel", v3(-hx * 0.7, 0.85, -hz + 0.12), v3(hx * 0.7, 0.98, 0.04), 0.004)
	k.box("steel", v3(-hx * 0.55, s.y * 0.60 - 0.45, -hz + 0.2), v3(hx * 0.55, s.y * 0.60, -0.02), 0.006)
	k.rod("steel_dark", v3(-hx - 0.02, s.y - 0.55, hz * 0.4), v3(-hx + 0.05, s.y - 0.55, hz * 0.4), 0.38, 20)
	for i in 6:
		k.box("safety" if i % 2 else "black", v3(-hx + s.x * i / 6.0, 0.72, -hz + 0.095), v3(-hx + s.x * (i + 1) / 6.0, 0.80, -hz + 0.1), 0.0)
	for x: float in [-hx * 0.8, hx * 0.8]:
		k.box("safety", v3(x - 0.03, 0.85, -hz + 0.02), v3(x + 0.03, 1.75, -hz + 0.08), 0.006)
	_stack(k, v3(hx * 0.7, s.y - 0.25, 0.2))


## A roller conveyor along x with cartons on it.
static func _conveyor(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	const TOP := 0.72
	for z: float in [-hz, hz - 0.05]:
		k.box("safety", v3(-hx, TOP - 0.12, z), v3(hx, TOP + 0.03, z + 0.05), 0.004)
	var n := int(s.x / 0.11)
	for i in n:
		var x := -hx + 0.06 + (s.x - 0.12) * i / maxf(1.0, n - 1.0)
		k.rod("steel", v3(x, TOP - 0.03, -hz + 0.05), v3(x, TOP - 0.03, hz - 0.05), 0.026, 6)
	var legs := maxi(2, int(s.x / 1.8) + 1)
	for i in legs:
		var x := -hx + 0.15 + (s.x - 0.3) * i / (legs - 1.0)
		for z: float in [-hz + 0.025, hz - 0.025]:
			k.box("steel_dark", v3(x - 0.03, 0, z - 0.02), v3(x + 0.03, TOP - 0.1, z + 0.02), 0.003)
	var x := -hx + 0.3
	while x < hx - 0.6:
		if k.rng.randf() < 0.7:
			var w := k.rng.randf_range(0.28, 0.46)
			Props._carton(k, v3(x, TOP, -w / 2), v3(x + w, TOP + k.rng.randf_range(0.18, s.y - TOP), w / 2))
		x += k.rng.randf_range(0.7, 1.1)


static func _robot(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.cyl("steel_dark", v3(0, 0, 0), 0.38, 0.10, 20)
	k.turn("orange", v3(0, 0.10, 0), [[0.30, 0.0], [0.28, 0.25], [0.22, 0.45], [0.0, 0.46]], 18)
	k.box("orange", v3(-0.16, 0.45, -0.18), v3(0.16, 0.85, 0.16), 0.05)
	var elbow := v3(0, s.y - 0.25, 0.25)
	k.rod("orange", v3(0, 0.75, 0), elbow, 0.12, 12)
	k.rod("steel_dark", elbow - v3(0.18, 0, 0), elbow + v3(0.18, 0, 0), 0.15, 14)
	var wrist := v3(0, s.y - 0.55, -s.z / 2 + 0.25)
	k.rod("orange", elbow, wrist, 0.09, 12)
	k.ball("steel_dark", wrist, 0.10)
	k.rod("steel", wrist, wrist - v3(0, 0.22, 0), 0.05)
	for x: float in [-0.07, 0.07]:
		k.box("steel", wrist + v3(x - 0.015, -0.40, -0.04), wrist + v3(x + 0.015, -0.22, 0.04), 0.003)


static func _tank(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var r := minf(s.x, s.z) / 2 - 0.06
	for a in 4:
		var d := Vector2.from_angle(PI / 4 + a * PI / 2) * r * 0.8
		k.rod("steel_dark", v3(d.x, 0, d.y), v3(d.x, 0.6, d.y), 0.05)
	k.turn("tank", v3(0, 0.35, 0), [[0.0, 0.0], [r * 0.5, 0.05], [r, 0.30], [r, s.y - 0.80], [r * 0.7, s.y - 0.52], [0.0, s.y - 0.45]], 26)
	for y: float in [s.y * 0.35, s.y * 0.65]:
		k.turn("steel_dark", v3(0, y, 0), [[r, 0.0], [r + 0.015, 0.0], [r + 0.015, 0.05], [r, 0.05]], 26)
	k.rod("steel_dark", v3(0, s.y - 0.12, 0), v3(0, s.y, 0), 0.12, 12)
	k.rod("steel", v3(0, 0.3, 0), v3(0, 0.3, -r - 0.05), 0.04)
	k.box("white", v3(-0.25, s.y * 0.5, -r - 0.02), v3(0.25, s.y * 0.5 + 0.3, -r + 0.06), 0.004)
	k.box("red", v3(-0.22, s.y * 0.5 + 0.18, -r - 0.024), v3(0.22, s.y * 0.5 + 0.27, -r - 0.018), 0.0)


## A paint booth, open at the front: lights down the sides, filters across the back.
static func _spray_booth(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("machine", v3(-hx, 0, -hz), v3(-hx + 0.08, s.y, hz), 0.004)
	k.box("machine", v3(hx - 0.08, 0, -hz), v3(hx, s.y, hz), 0.004)
	k.box("machine", v3(-hx, s.y - 0.10, -hz), v3(hx, s.y, hz), 0.004)
	k.box("machine", v3(-hx, 0, hz - 0.06), v3(hx, s.y, hz), 0.0)
	for c in int(s.x / 0.55):
		for r in int(s.y / 0.6):
			var x := -hx + 0.12 + c * 0.55
			var y := 0.12 + r * 0.6
			if x + 0.5 < hx and y + 0.55 < s.y - 0.1:
				k.box("linen", v3(x, y, hz - 0.075), v3(x + 0.5, y + 0.55, hz - 0.06), 0.004)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-hz + 0.5, hz - 0.8]:
			k.box("lens", v3(sx * (hx - 0.085) - 0.004, 0.9, z), v3(sx * (hx - 0.085) + 0.004, s.y - 0.4, z + 0.16), 0.0)
	k.box("safety", v3(-hx, s.y - 0.24, -hz - 0.004), v3(hx, s.y - 0.10, -hz + 0.01), 0.0)


## A cabinet for flammable liquids.
static func _flammables(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var f := -s.z / 2
	k.box("safety", v3(-hx, 0.04, f + 0.02), v3(hx, s.y, s.z / 2), 0.01)
	for sx: float in [-1.0, 1.0]:
		k.box("safety", v3(minf(sx * 0.005, sx * (hx - 0.02)), 0.08, f), v3(maxf(sx * 0.005, sx * (hx - 0.02)), s.y - 0.04, f + 0.022), 0.006)
	k.box("red", v3(-hx * 0.8, s.y - 0.36, f - 0.002), v3(hx * 0.8, s.y - 0.22, f + 0.001), 0.0)
	k.rod("black", v3(-0.05, s.y * 0.5, f - 0.02), v3(-0.05, s.y * 0.5 + 0.18, f - 0.02), 0.012)


## Steel drums standing on a pallet.
static func _drums(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	Furniture._pallet_at(k, Vector3.ZERO, s.x, s.z, 0.02)
	var r := minf(s.x, s.z) / 4 - 0.01
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var p := v3(x * s.x / 4, 0.14, z * s.z / 4)
			k.cyl(o.get("color", "blue"), p, r, 0.86, 18)
			for y: float in [0.02, 0.29, 0.57, 0.83]:
				k.turn("steel_dark", p + v3(0, y, 0), [[r, 0.0], [r + 0.008, 0.01], [r, 0.02]], 18)


static func _forklift(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2 - 0.05
	var hz := s.z / 2
	var b := -hz + 1.05      # where the forks end and the truck begins
	for z: float in [b + 0.30, hz - 0.32]:
		for sx: float in [-1.0, 1.0]:
			k.rod("rubber", v3(sx * hx - sx * 0.18, 0.26, z), v3(sx * hx, 0.26, z), 0.26, 16)
			k.rod("steel", v3(sx * hx - sx * 0.05, 0.26, z), v3(sx * (hx + 0.01), 0.26, z), 0.13, 12)
	k.box("safety", v3(-hx + 0.05, 0.22, b + 0.15), v3(hx - 0.05, 0.72, hz - 0.05), 0.04)
	k.box("safety", v3(-hx + 0.05, 0.72, hz - 0.62), v3(hx - 0.05, 1.05, hz), 0.08)
	k.box("black", v3(-0.24, 0.72, b + 0.62), v3(0.24, 0.84, hz - 0.62), 0.03)
	k.box("black", v3(-0.24, 0.84, hz - 0.68), v3(0.24, 1.25, hz - 0.58), 0.03)
	k.box("black", v3(-hx + 0.08, 0.72, b + 0.18), v3(hx - 0.08, 1.05, b + 0.34), 0.02)
	k.rod("black", v3(-0.1, 1.05, b + 0.32), v3(-0.1, 1.18, b + 0.44), 0.02)
	for sx: float in [-1.0, 1.0]:
		k.rod("black", v3(sx * (hx - 0.1), 0.7, b + 0.25), v3(sx * (hx - 0.14), s.y, b + 0.45), 0.03)
		k.rod("black", v3(sx * (hx - 0.1), 1.0, hz - 0.2), v3(sx * (hx - 0.14), s.y, hz - 0.45), 0.03)
		k.box("steel_dark", v3(sx * 0.30 - 0.05, 0.05, b), v3(sx * 0.30 + 0.05, s.y - 0.05, b + 0.12), 0.004)
		k.box("steel", v3(sx * 0.26 - 0.06, 0.06, -hz), v3(sx * 0.26 + 0.06, 0.10, b), 0.003)
	k.box("black", v3(-hx + 0.12, s.y - 0.05, b + 0.42), v3(hx - 0.12, s.y, hz - 0.42), 0.01)
	k.box("steel_dark", v3(-0.45, 0.30, b - 0.03), v3(0.45, 0.42, b), 0.004)
	k.box("steel_dark", v3(-0.45, 0.70, b - 0.03), v3(0.45, 0.80, b), 0.004)


# ---------------------------------------------------------------- the mall

static func _kiosk(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	for z: float in [-hz, hz - 0.5]:
		k.box("walnut", v3(-hx, 0, z), v3(hx, 0.62, z + 0.5), 0.01)
		k.box("glass", v3(-hx + 0.01, 0.62, z + 0.01), v3(hx - 0.01, 1.05, z + 0.49), 0.0)
		k.box("steel", v3(-hx, 1.05, z), v3(hx, 1.075, z + 0.5), 0.003)
		Furniture._goods(k, -hx + 0.06, hx - 0.06, 0.64, 0.30, z + 0.12, 0.2)
	for x: float in [-hx + 0.04, hx - 0.04]:
		for z: float in [-hz + 0.04, hz - 0.04]:
			k.rod("steel", v3(x, 0, z), v3(x, s.y - 0.4, z), 0.022)
	k.box(o.get("color", "clinic_blue"), v3(-hx, s.y - 0.42, -hz), v3(hx, s.y, hz), 0.02)
	k.box("lens_warm", v3(-hx + 0.1, s.y - 0.425, -hz + 0.1), v3(hx - 0.1, s.y - 0.42, hz - 0.1), 0.0)


static func _fountain(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var r := minf(s.x, s.z) / 2
	k.turn("marble", Vector3.ZERO, [[r, 0.0], [r, 0.42], [r - 0.35, 0.46], [r - 0.35, 0.10], [0.0, 0.10]], 36)
	k.turn("water", v3(0, 0.36, 0), [[r - 0.34, 0.0], [0.0, 0.004]], 36)
	k.turn("marble", Vector3.ZERO, [[0.35, 0.1], [0.22, 0.5], [0.20, 0.78], [r * 0.42, 0.92], [r * 0.42, 0.98], [0.18, 0.90], [0.0, 0.90]], 28)
	k.turn("water", v3(0, 0.95, 0), [[r * 0.40, 0.0], [0.0, 0.004]], 28)
	k.turn("marble", Vector3.ZERO, [[0.10, 0.9], [0.08, s.y - 0.15], [0.16, s.y - 0.08], [0.0, s.y]], 16)


## A fast food counter: tills, a warm case and the lit menu over it.
static func _food_counter(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box(o.get("color", "red"), v3(-hx, 0, -hz + 0.02), v3(hx, 1.02, hz), 0.006)
	k.box("stone", v3(-hx, 1.02, -hz - 0.03), v3(hx, 1.06, hz), 0.006)
	k.box("steel", v3(-hx, 0.0, -hz + 0.012), v3(hx, 0.12, -hz + 0.02), 0.0)
	k.box("glass", v3(-hx + 0.1, 1.06, -hz + 0.05), v3(-0.1, 1.42, -hz + 0.06), 0.0)
	k.box("steel", v3(-hx + 0.1, 1.42, -hz + 0.04), v3(-0.1, 1.44, hz - 0.15), 0.003)
	k.box("lens_warm", v3(-hx + 0.15, 1.405, -hz + 0.12), v3(-0.15, 1.418, -hz + 0.20), 0.0)
	for i in int((hx - 0.4) / 0.4):
		k.box("steel_dark", v3(-hx + 0.2 + 0.4 * i, 1.06, -hz + 0.12), v3(-hx + 0.54 + 0.4 * i, 1.10, hz - 0.18), 0.004)
		k.box(["orange", "cream", "leaf", "red"][k.rng.randi() % 4], v3(-hx + 0.22 + 0.4 * i, 1.09, -hz + 0.14), v3(-hx + 0.52 + 0.4 * i, 1.125, hz - 0.20), 0.01)
	for i in maxi(1, int(hx / 1.1)):
		Props._till(k, v3(0.5 + 1.0 * i, 1.06, 0.05))
	if s.y > 2.2:
		var n := maxi(2, int(s.x / 1.1))
		for i in n:
			var x := -hx + s.x * i / n
			k.box("black", v3(x + 0.02, s.y - 0.62, hz - 0.08), v3(x + s.x / n - 0.02, s.y, hz - 0.02), 0.004)
			k.box(["ui_white", "ui_amber"][i % 2], v3(x + 0.06, s.y - 0.18, hz - 0.083), v3(x + s.x / n * 0.7, s.y - 0.10, hz - 0.08), 0.0)
			for r in 4:
				k.box("ui_white", v3(x + 0.06, s.y - 0.28 - r * 0.08, hz - 0.083), v3(x + s.x / n * (0.45 + 0.3 * k.rng.randf()), s.y - 0.25 - r * 0.08, hz - 0.08), 0.0)


static func _glass_case(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("walnut", v3(-hx, 0, -hz), v3(hx, 0.55, hz), 0.006)
	k.box("linen", v3(-hx + 0.02, 0.55, -hz + 0.02), v3(hx - 0.02, 0.57, hz - 0.02), 0.0)
	k.box("glass", v3(-hx + 0.005, 0.55, -hz + 0.005), v3(hx - 0.005, s.y - 0.02, hz - 0.005), 0.0)
	for x: float in [-hx + 0.01, hx - 0.01]:
		for z: float in [-hz + 0.01, hz - 0.01]:
			k.rod("brass", v3(x, 0.55, z), v3(x, s.y, z), 0.008, 6)
	k.box("lens_warm", v3(-hx + 0.05, s.y - 0.04, hz - 0.05), v3(hx - 0.05, s.y - 0.025, hz - 0.03), 0.0)
	for i in int(s.x / 0.16):
		var x := -hx + 0.1 + 0.16 * i
		k.cyl("book_b", v3(x, 0.57, k.rng.randf_range(-hz * 0.5, hz * 0.5)), 0.03, 0.06, 10)
		k.ball("brass" if i % 2 else "chrome", v3(x, 0.655, 0.0), 0.02)


## A planter with a bench round it.
static func _planter_bench(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("oak", v3(-hx, 0.38, -hz), v3(hx, 0.45, hz), 0.01)
	k.box("planter", v3(-hx + 0.06, 0.0, -hz + 0.06), v3(hx - 0.06, 0.38, hz - 0.06), 0.0)
	k.box("planter", v3(-hx + 0.48, 0.45, -hz + 0.48), v3(hx - 0.48, 0.75, hz - 0.48), 0.01)
	k.box("soil", v3(-hx + 0.52, 0.70, -hz + 0.52), v3(hx - 0.52, 0.76, hz - 0.52), 0.0)
	var keep := k.at
	for i in maxi(1, int((s.x - 0.9) / 0.7)):
		var x := -hx + 0.85 + 0.7 * i if s.x > 1.8 else 0.0
		k.at = keep * Transform3D(Basis(), v3(x, 0.55, 0))
		Props._plant(k, v3(0.8, s.y - 0.55, 0.8), {"kind": ["palm", "ficus"][i % 2]})
	k.at = keep


## A lift's doors in their frame, with the buttons beside and the floor number over them.
static func _elevator(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var f := -s.z / 2
	var d := hx - 0.32
	k.box("steel", v3(-d - 0.12, 0, f + 0.01), v3(-d, 2.22, s.z / 2), 0.004)
	k.box("steel", v3(d, 0, f + 0.01), v3(d + 0.12, 2.22, s.z / 2), 0.004)
	k.box("steel", v3(-d - 0.12, 2.12, f + 0.01), v3(d + 0.12, 2.24, s.z / 2), 0.004)
	for sx: float in [-1.0, 1.0]:
		k.box("satin", v3(minf(sx * 0.004, sx * d), 0.01, f + 0.04), v3(maxf(sx * 0.004, sx * d), 2.12, s.z / 2), 0.003)
	k.box("black", v3(-0.14, 2.28, f + 0.02), v3(0.14, 2.42, s.z / 2), 0.004)
	k.box("ui_amber", v3(-0.03 if int(o.get("floor", 1)) % 2 else -0.045, 2.31, f + 0.016), v3(0.03, 2.39, f + 0.02), 0.0)
	k.box("steel", v3(-hx, 0.95, f + 0.03), v3(-hx + 0.11, 1.25, s.z / 2), 0.004)
	k.box("ui_white", v3(-hx + 0.035, 1.13, f + 0.026), v3(-hx + 0.075, 1.17, f + 0.03), 0.0)
	k.box("ui_white", v3(-hx + 0.035, 1.04, f + 0.026), v3(-hx + 0.075, 1.08, f + 0.03), 0.0)


# ---------------------------------------------------------------- the hospital

## A patient's bed, head at the back, with its rails up.
static func _hospital_bed(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	for x: float in [-hx + 0.12, hx - 0.12]:
		for z: float in [-hz + 0.25, hz - 0.25]:
			k.rod("rubber", v3(x - 0.02, 0.07, z), v3(x + 0.02, 0.07, z), 0.07, 12)
			k.rod("steel", v3(x, 0.07, z), v3(x, 0.30, z), 0.02)
	k.box("clinic", v3(-hx + 0.06, 0.28, -hz + 0.08), v3(hx - 0.06, 0.46, hz - 0.08), 0.02)
	k.box("clinic", v3(-hx, 0.30, hz - 0.05), v3(hx, s.y, hz), 0.03)
	k.box("clinic", v3(-hx, 0.30, -hz), v3(hx, 0.92, -hz + 0.05), 0.03)
	k.box("mattress", v3(-hx + 0.06, 0.46, -hz + 0.06), v3(hx - 0.06, 0.60, hz - 0.06), 0.04)
	var keep := k.at
	k.at = keep * Transform3D(Basis(Vector3.RIGHT, -0.42), v3(0, 0.60, hz * 0.30))
	k.box("mattress", v3(-hx + 0.06, -0.02, 0.0), v3(hx - 0.06, 0.12, hz * 0.70), 0.04)
	k.box("linen", v3(-hx + 0.055, 0.02, 0.0), v3(hx - 0.055, 0.135, hz * 0.68), 0.04)
	k.box("white", v3(-hx * 0.62, 0.12, hz * 0.36), v3(hx * 0.62, 0.24, hz * 0.66), 0.05)
	k.at = keep
	k.box("linen", v3(-hx + 0.05, 0.50, -hz + 0.07), v3(hx - 0.05, 0.625, hz * 0.32), 0.04)
	k.box(o.get("cloth", "gown"), v3(-hx + 0.04, 0.48, -hz + 0.07), v3(hx - 0.04, 0.655, hz * 0.05), 0.05)
	for sx: float in [-1.0, 1.0]:
		for z in [[-hz * 0.30, hz * 0.20], [hz * 0.32, hz * 0.80]]:
			k.box("clinic", v3(sx * (hx - 0.02) - 0.018, 0.55, z[0]), v3(sx * (hx - 0.02) + 0.018, 0.88, z[1]), 0.015)


## The panel at the head of a bed: outlets, gases, a monitor on its arm and the reading light.
static func _headwall(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("oak", v3(-hx, 0, hz - 0.03), v3(hx, s.y, hz), 0.004)
	k.box("clinic", v3(-hx, s.y * 0.34, hz - 0.08), v3(hx, s.y * 0.52, hz - 0.02), 0.008)
	for i in 5:
		k.box("white", v3(-hx + 0.12 + 0.20 * i, s.y * 0.38, hz - 0.084), v3(-hx + 0.22 + 0.20 * i, s.y * 0.48, hz - 0.08), 0.0)
	for i in 3:
		k.rod(["green", "yellow", "white"][i], v3(hx - 0.15 - 0.16 * i, s.y * 0.43, hz - 0.08), v3(hx - 0.15 - 0.16 * i, s.y * 0.43, hz - 0.12), 0.035, 12)
	k.box("lens", v3(-hx * 0.5, s.y - 0.09, hz - 0.10), v3(hx * 0.5, s.y - 0.03, hz - 0.03), 0.004)
	k.rod("steel", v3(hx * 0.65, s.y * 0.75, hz - 0.03), v3(hx * 0.65, s.y * 0.75, -hz + 0.10), 0.02)
	_pic(k, v3(hx * 0.65, s.y * 0.75, -hz + 0.045), 0.40, 0.30)


static func _iv_pole(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	for i in 5:
		var a := Vector2.from_angle(TAU * i / 5) * (minf(s.x, s.z) / 2 - 0.03)
		k.rod("steel_dark", v3(0, 0.10, 0), v3(a.x, 0.06, a.y), 0.012, 6)
		k.ball("rubber", v3(a.x, 0.03, a.y), 0.03, 1.0, 8)
	k.rod("chrome", v3(0, 0.08, 0), v3(0, s.y, 0), 0.012)
	k.rod("chrome", v3(-0.12, s.y - 0.01, 0), v3(0.12, s.y - 0.01, 0), 0.006, 6)
	k.box("wrap", v3(0.06, s.y - 0.30, -0.02), v3(0.18, s.y - 0.05, 0.02), 0.015)
	k.box("clinic_blue", v3(-0.09, 1.05, -0.10), v3(0.09, 1.30, 0.03), 0.01)
	k.box("ui_green", v3(-0.05, 1.21, -0.103), v3(0.05, 1.26, -0.10), 0.0)


static func _gurney(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	for x: float in [-hx + 0.08, hx - 0.08]:
		for z: float in [-hz + 0.2, hz - 0.2]:
			k.rod("rubber", v3(x - 0.02, 0.09, z), v3(x + 0.02, 0.09, z), 0.09, 12)
			k.rod("steel", v3(x, 0.09, z), v3(x * 0.6, 0.62, z * 0.7), 0.018)
	k.box("steel", v3(-hx, 0.62, -hz), v3(hx, 0.66, hz), 0.01)
	k.box("mattress", v3(-hx + 0.03, 0.66, -hz + 0.03), v3(hx - 0.03, 0.75, hz - 0.03), 0.03)
	k.box("linen", v3(-hx + 0.02, 0.74, -hz + 0.02), v3(hx - 0.02, 0.77, hz * 0.4), 0.012)
	k.box("white", v3(-hx * 0.7, 0.75, hz - 0.40), v3(hx * 0.7, 0.85, hz - 0.06), 0.04)
	for sx: float in [-1.0, 1.0]:
		for y: float in [0.80, s.y - 0.01]:
			k.rod("chrome", v3(sx * hx, y, -hz * 0.5), v3(sx * hx, y, hz * 0.6), 0.010, 6)
		for z: float in [-hz * 0.5, 0.0, hz * 0.6]:
			k.rod("chrome", v3(sx * hx, 0.66, z), v3(sx * hx, s.y - 0.01, z), 0.010, 6)


static func _wheelchair(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2 - 0.03
	for sx: float in [-1.0, 1.0]:
		var x := sx * hx
		k.rod("rubber", v3(x - 0.012, 0.30, 0.15), v3(x + 0.012, 0.30, 0.15), 0.30, 22)
		k.rod("steel", v3(x - 0.014, 0.30, 0.15), v3(x + 0.014, 0.30, 0.15), 0.27, 22)
		k.rod("rubber", v3(x - 0.015, 0.09, -0.32), v3(x + 0.015, 0.09, -0.32), 0.09, 12)
		k.rod("chrome", v3(x * 0.85, 0.48, 0.22), v3(x * 0.85, s.y - 0.04, 0.30), 0.012)
		k.rod("rubber", v3(x * 0.85, s.y - 0.04, 0.30), v3(x * 0.85, s.y - 0.04, 0.42), 0.016)
		k.box("black", v3(x * 0.85 - 0.025, 0.68, -0.14), v3(x * 0.85 + 0.025, 0.71, 0.20), 0.008)
		k.rod("chrome", v3(x * 0.7, 0.48, -0.20), v3(x * 0.7, 0.14, -0.38), 0.012)
		k.box("black", v3(x * 0.7 - 0.07, 0.12, -0.48), v3(x * 0.7 + 0.07, 0.135, -0.32), 0.004)
	k.box("mattress", v3(-hx * 0.8, 0.46, -0.22), v3(hx * 0.8, 0.50, 0.22), 0.012)
	k.box("mattress", v3(-hx * 0.8, 0.52, 0.22), v3(hx * 0.8, s.y - 0.08, 0.25), 0.010)


static func _operating_table(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hz := s.z / 2
	k.box("steel", v3(-0.24, 0, -0.40), v3(0.24, 0.10, 0.40), 0.02)
	k.box("steel", v3(-0.13, 0.10, -0.16), v3(0.13, s.y - 0.18, 0.16), 0.02)
	k.box("steel_dark", v3(-s.x / 2 + 0.02, s.y - 0.18, -hz), v3(s.x / 2 - 0.02, s.y - 0.12, hz), 0.006)
	for q in [[-hz, -hz * 0.35], [-hz * 0.33, hz * 0.55], [hz * 0.57, hz]]:
		k.box("black", v3(-s.x / 2 + 0.03, s.y - 0.12, q[0]), v3(s.x / 2 - 0.03, s.y, q[1]), 0.02)
	k.box("gown", v3(-s.x / 2 - 0.01, s.y - 0.02, -hz * 0.8), v3(s.x / 2 + 0.01, s.y + 0.01, hz * 0.4), 0.012)


## The lights over an operating table, hung from the ceiling at the top of the box.
static func _surgical_light(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.cyl("clinic", v3(0, s.y - 0.06, 0), 0.18, 0.06, 18)
	k.rod("clinic", v3(0, s.y - 0.06, 0), v3(0, s.y * 0.55, 0), 0.035)
	for q in [[-0.42, 0.0, 0.34], [0.46, 0.15, 0.26]]:
		var c := v3(q[0], 0.06, q[1])
		k.rod("clinic", v3(0, s.y * 0.58, 0), v3(c.x, s.y * 0.58, c.z), 0.025)
		k.rod("clinic", v3(c.x, s.y * 0.58, c.z), c + v3(0, 0.05, 0), 0.02)
		k.turn("clinic", c, [[q[2], 0.0], [q[2], 0.03], [q[2] * 0.6, 0.10], [0.0, 0.11]], 22)
		k.turn("lens", c - v3(0, 0.004, 0), [[0.0, 0.0], [q[2] * 0.88, 0.0], [q[2] * 0.88, 0.006]], 22)


## A CT scanner: the ring and the couch that slides through it.
static func _scanner(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	var z0 := hz - 0.95
	var c := s.y * 0.53
	var n := 24
	for i in n:       # the ring's faces, round the hole
		var a := Vector2.from_angle(TAU * i / n)
		var b := Vector2.from_angle(TAU * (i + 1) / n)
		var out := func(d: Vector2) -> Vector2: return Vector2(clampf(d.x * 3.0, -hx, hx), clampf(d.y * 3.0, -c, s.y - c))
		for face in [[z0, -1.0], [z0 + 0.8, 1.0]]:
			var pa: Vector2 = a * 0.38
			var pb: Vector2 = b * 0.38
			var qa: Vector2 = out.call(a)
			var qb: Vector2 = out.call(b)
			k.quad("clinic", v3(pa.x, c + pa.y, face[0]), v3(pb.x, c + pb.y, face[0]), v3(qb.x, c + qb.y, face[0]), v3(qa.x, c + qa.y, face[0]), v3(0, 0, face[1]))
		k.quad("clinic_blue", v3(a.x * 0.38, c + a.y * 0.38, z0), v3(b.x * 0.38, c + b.y * 0.38, z0), v3(b.x * 0.38, c + b.y * 0.38, z0 + 0.8), v3(a.x * 0.38, c + a.y * 0.38, z0 + 0.8), v3(-(a.x + b.x), -(a.y + b.y), 0).normalized())
	k.box("clinic", v3(-hx, 0, z0 + 0.003), v3(-hx + 0.03, s.y, z0 + 0.797), 0.0)
	k.box("clinic", v3(hx - 0.03, 0, z0 + 0.003), v3(hx, s.y, z0 + 0.797), 0.0)
	k.box("clinic", v3(-hx, s.y - 0.03, z0 + 0.003), v3(hx, s.y, z0 + 0.797), 0.0)
	_pic(k, v3(hx * 0.72, s.y * 0.72, z0 - 0.045), 0.26, 0.20)
	k.box("clinic", v3(-0.28, 0, -hz + 0.35), v3(0.28, 0.70, z0 - 0.35), 0.04)
	k.box("clinic", v3(-0.24, 0.72, -hz), v3(0.24, 0.80, z0 + 0.3), 0.03)
	k.box("mattress", v3(-0.21, 0.80, -hz + 0.03), v3(0.21, 0.85, z0 - 0.1), 0.02)


## A nurses' station: a long counter with screens behind it.
static func _nurse_station(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("clinic_blue", v3(-hx, 0, -hz), v3(hx, 1.06, -hz + 0.12), 0.01)
	k.box("oak", v3(-hx - 0.02, 1.06, -hz - 0.04), v3(hx + 0.02, 1.10, -hz + 0.28), 0.008)
	k.box("clinic", v3(-hx, 0.70, -hz + 0.12), v3(hx, 0.74, hz), 0.006)
	k.box("oak", v3(-hx, 0, -hz + 0.12), v3(-hx + 0.04, 0.70, hz), 0.004)
	k.box("oak", v3(hx - 0.04, 0, -hz + 0.12), v3(hx, 0.70, hz), 0.004)
	var keep := k.at
	for i in maxi(1, int(s.x / 1.3)):
		k.at = keep * Transform3D(Basis(Vector3.UP, PI), v3(-hx + 0.65 + 1.3 * i, 0.74, -hz + 0.42))
		Props._monitor(k, Vector3.ZERO)
	k.at = keep


static func _exam_table(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("laminate", v3(-hx + 0.05, 0, -hz + 0.20), v3(hx - 0.05, 0.62, hz - 0.05), 0.01)
	for i in 3:
		k.box("oak", v3(-hx + 0.03, 0.06 + 0.18 * i, -hz + 0.4), v3(-hx + 0.055, 0.22 + 0.18 * i, hz - 0.2), 0.003)
	k.box("mattress", v3(-hx, 0.62, -hz), v3(hx, 0.74, hz * 0.4), 0.03)
	var keep := k.at
	k.at = keep * Transform3D(Basis(Vector3.RIGHT, -0.5), v3(0, 0.62, hz * 0.38))
	k.box("mattress", v3(-hx, 0, 0), v3(hx, 0.12, hz * 0.62), 0.03)
	k.at = keep
	k.box("paper", v3(-hx + 0.06, 0.741, -hz - 0.004), v3(hx - 0.06, 0.745, hz * 0.4), 0.0)


# ---------------------------------------------------------------- odds and ends

static func _toilet(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	Props._toilet(k, v3(0, 0, s.z / 2))


## A painted line on a workshop floor.
static func _floor_line(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("safety", v3(-s.x / 2, 0, -s.z / 2), v3(s.x / 2, s.y, s.z / 2), 0.0)


static func _guard_rail(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var n := maxi(2, roundi(s.x / 1.6) + 1)
	for i in n:
		var x := -hx + 0.05 + (s.x - 0.10) * i / (n - 1.0)
		k.box("safety", v3(x - 0.05, 0, -0.05), v3(x + 0.05, s.y, 0.05), 0.006)
	for y: float in [s.y * 0.45, s.y * 0.9]:
		k.box("safety", v3(-hx, y - 0.05, -0.065), v3(hx, y + 0.05, -0.035), 0.006)


## A wire fence round a robot's cell.
static func _cell_fence(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var n := maxi(1, roundi(s.x / 1.5))
	for i in n + 1:
		var x := clampf(-hx + s.x * i / n, -hx + 0.025, hx - 0.025)
		k.box("safety", v3(x - 0.025, 0, -0.025), v3(x + 0.025, s.y, 0.025), 0.004)
	for y: float in [0.12, s.y - 0.03]:
		k.box("black", v3(-hx, y - 0.015, -0.012), v3(hx, y + 0.015, 0.012), 0.0)
	var c := int(s.x / 0.16)
	for i in c:
		var x := -hx + s.x * (i + 0.5) / c
		k.box("black", v3(x - 0.003, 0.12, -0.003), v3(x + 0.003, s.y - 0.03, 0.003), 0.0)
	for i in int(s.y / 0.3):
		k.box("black", v3(-hx, 0.25 + 0.3 * i, -0.003), v3(hx, 0.256 + 0.3 * i, 0.003), 0.0)


## An overhead travelling crane: the bridge across, and the hoist with its hook.
static func _crane(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var t := s.y
	for z: float in [-0.55, 0.55]:
		k.box("safety", v3(-hx, t - 0.75, z - 0.14), v3(hx, t - 0.12, z + 0.14), 0.01)
	for x: float in [-hx + 0.15, hx - 0.15]:
		k.box("safety", v3(x - 0.15, t - 0.70, -s.z / 2), v3(x + 0.15, t - 0.25, s.z / 2), 0.01)
	var h := -hx * 0.3
	k.box("machine_blue", v3(h - 0.5, t - 0.14, -0.8), v3(h + 0.5, t, 0.8), 0.02)
	k.rod("steel_dark", v3(h - 0.4, t - 0.55, 0), v3(h + 0.4, t - 0.55, 0), 0.2, 14)
	for z: float in [-0.06, 0.06]:
		k.rod("steel", v3(h, t - 0.6, z), v3(h, 0.35, z), 0.012, 6)
	k.box("safety", v3(h - 0.12, 0.16, -0.12), v3(h + 0.12, 0.42, 0.12), 0.02)
	k.turn("steel_dark", v3(h, 0.0, 0), [[0.0, 0.0], [0.07, 0.03], [0.05, 0.16]], 10)


static func _arcade_cabinet(k: Props.Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2
	var f := -s.z / 2
	var c: String = o.get("color", "blue")
	k.box("black", v3(-hx + 0.02, 0.05, f + 0.22), v3(hx - 0.02, s.y - 0.02, s.z / 2), 0.004)
	for sx: float in [-1.0, 1.0]:
		k.box(c, v3(sx * (hx - 0.012) - 0.012, 0, f + 0.10), v3(sx * (hx - 0.012) + 0.012, s.y, s.z / 2), 0.0)
	k.box("black", v3(-hx + 0.02, 0.05, f + 0.10), v3(hx - 0.02, 0.88, f + 0.24), 0.004)
	k.box(c, v3(-hx + 0.02, 0.88, f), v3(hx - 0.02, 0.95, f + 0.30), 0.01)
	k.rod("chrome", v3(-hx * 0.5, 0.95, f + 0.13), v3(-hx * 0.5, 1.03, f + 0.13), 0.008, 6)
	k.ball("red", v3(-hx * 0.5, 1.04, f + 0.13), 0.022)
	for i in 3:
		k.cyl(["red", "yellow", "blue"][i], v3(hx * 0.1 + i * 0.07, 0.95, f + 0.13), 0.018, 0.012, 10)
	k.box("screen", v3(-hx + 0.06, 1.02, f + 0.214), v3(hx - 0.06, 1.50, f + 0.22), 0.0)
	for i in 5:
		var x := k.rng.randf_range(-hx + 0.08, hx - 0.16)
		var y := k.rng.randf_range(1.06, 1.42)
		k.box(["ui_green", "ui_amber", "ui_red", "ui_white"][i % 4], v3(x, y, f + 0.211), v3(x + 0.05, y + 0.04, f + 0.214), 0.0)
	k.box("ui_amber", v3(-hx + 0.03, s.y - 0.26, f + 0.12), v3(hx - 0.03, s.y - 0.06, f + 0.22), 0.0)
	k.box(c, v3(-hx + 0.03, s.y - 0.06, f + 0.10), v3(hx - 0.03, s.y, f + 0.24), 0.0)


## A console with sloping controls and a row of screens.
static func _console(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box("steel_dark", v3(-hx, 0, -hz + 0.25), v3(hx, 0.70, hz), 0.006)
	k.box("machine", v3(-hx, 0.70, -hz), v3(hx, 0.76, hz), 0.01)
	var n := maxi(1, int(s.x / 0.62))
	for i in n:
		var x := -hx + s.x * (i + 0.5) / n
		_pic(k, v3(x, s.y - 0.22, 0.02), 0.56, 0.40)
		k.box("black", v3(x - 0.03, 0.76, 0.05), v3(x + 0.03, s.y - 0.3, 0.09), 0.0)
		for j in 6:
			k.box(["ui_green", "ui_amber", "ui_red", "grey"][k.rng.randi() % 4], v3(x - 0.2 + j * 0.07, 0.76, -hz + 0.10), v3(x - 0.16 + j * 0.07, 0.768, -hz + 0.14), 0.0)


## A helicopter's landing place on a roof.
static func _helipad(k: Props.Parts, s: Vector3, _o: Dictionary) -> void:
	var r := minf(s.x, s.z) / 2
	k.box("grey", v3(-r, 0, -r), v3(r, s.y - 0.02, r), 0.0)
	k.turn("white", v3(0, s.y - 0.02, 0), [[r * 0.86, 0.0], [r * 0.86, 0.02], [r * 0.78, 0.02], [r * 0.78, 0.0]], 40)
	for x: float in [-r * 0.32, r * 0.32]:
		k.box("white", v3(x - r * 0.07, s.y - 0.02, -r * 0.45), v3(x + r * 0.07, s.y, r * 0.45), 0.0)
	k.box("white", v3(-r * 0.3, s.y - 0.02, -r * 0.07), v3(r * 0.3, s.y, r * 0.07), 0.0)
	for i in 12:
		var a := Vector2.from_angle(TAU * i / 12) * r * 0.95
		k.cyl("ui_green", v3(a.x, s.y - 0.02, a.y), 0.08, 0.12, 8)
