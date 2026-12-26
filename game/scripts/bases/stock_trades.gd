class_name StockTrades
extends RefCounted
## Pieces of the power, public works, water, paving and cell yards. They are asked for through Stock.piece.

const MINE := ["can", "padmount", "crossarms", "insulators", "meters", "poles_wood", "derrick", "plow", "shed", "spreader", "rolloff", "cart", "dump_truck", "sweeper_broom", "hydrant", "fittings", "valve_boxes", "manholes", "keys", "water_meters", "excavator", "bucket_spare", "roller", "paver", "plate", "lutes", "tack", "saw", "panels", "radios", "outdoor_cabinet", "reel_trailer", "harnesses", "mast_section", "test_rack", "spill", "tarp_stack", "mower", "gas_bottles", "trench_box"]


static func v3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func num(a: PackedStringArray, i: int, other: float) -> float:
	return float(a[i]) if a.size() > i else other


static func word(a: PackedStringArray, i: int, other: String) -> String:
	return a[i] if a.size() > i else other


static func _within(k: StockKit, p: Vector3, yaw: float, make: Callable) -> void:
	var keep := k.at
	k.at = keep * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), p)
	make.call()
	k.at = keep


# ---------------------------------------------------------------- power

## A transformer that hangs on a pole: its size as a factor, and its rating in kVA.
static func _can(k: StockKit, a: PackedStringArray) -> void:
	var s := num(a, 1, 1.0)
	var r := 0.25 * s
	var h := 0.92 * s
	k.turn("unit_grey", Vector3.ZERO, [[0.0, 0.02], [r * 0.96, 0.02], [r, 0.05], [r, h], [r + 0.02, h], [r + 0.02, h + 0.04], [r * 0.9, h + 0.09], [0.0, h + 0.13]], 24)
	k.turn("unit_grey", Vector3.ZERO, [[r * 0.8, 0.0], [r * 0.85, 0.025]], 20)
	# Bushings: one tall on the lid, three small on the front; lugs on the back, an arrester.
	_bushing(k, v3(0.0, h + 0.11, -0.02), 0.30, 0.050, "glaze_grey")
	for i in 3:
		_within(k, v3((i - 1) * 0.12 * s, h * 0.74, -r * (0.98 - 0.12 * absf(i - 1))), 0.0, func() -> void:
			k.lathe("glaze_grey", Vector3.ZERO, v3(0, 0, -1), [[0.030, 0.0], [0.034, 0.03], [0.022, 0.05], [0.020, 0.07]], 12)
			k.lathe("bronze", v3(0, 0, -0.07), v3(0, 0, -1), [[0.014, 0.0], [0.014, 0.05], [0.0, 0.05]], 8)
			k.box("zinc", v3(-0.02, -0.03, -0.125), v3(0.02, 0.03, -0.11), 0.002))
	for y: float in [h * 0.28, h * 0.80]:
		k.box("unit_grey", v3(-0.07, y - 0.04, r - 0.01), v3(0.07, y + 0.04, r + 0.09), 0.004)
	k.box("sheet_white", v3(-0.05, h * 0.30, -r - 0.006), v3(0.05, h * 0.38, -r + 0.01), 0.0)
	k.text("ink", word(a, 2, "25"), 0.13 * s, v3(0, h * 0.50, -r - 0.003))
	k.rod("dark", v3(r * 0.75, h * 0.95, -r * 0.5), v3(r * 0.75, h * 1.24, -r * 0.5), 0.030, 10)
	for i in 4:
		k.lathe("dark", v3(r * 0.75, h * (0.98 + i * 0.065), -r * 0.5), v3(r * 0.75, 9, -r * 0.5), [[0.03, 0.0], [0.046, 0.012], [0.03, 0.02]], 12)


static func _bushing(k: StockKit, p: Vector3, h: float, r: float, m: String) -> void:
	k.turn(m, p, [[r * 1.1, 0.0], [r * 0.7, 0.03], [r * 0.6, h]], 14)
	for i in 5:
		k.turn(m, p + v3(0, 0.04 + i * h * 0.17, 0), [[r * 0.6, 0.0], [r * 1.15, 0.008], [r * 1.1, 0.016], [r * 0.6, 0.03]], 14)
	k.turn("bronze", p + v3(0, h, 0), [[r * 0.35, 0.0], [r * 0.35, 0.06], [0.0, 0.065]], 8)


## A green transformer that stands on the ground: width, height, depth.
static func _padmount(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.05) / 2
	var h := num(a, 2, 0.95)
	var d := num(a, 3, 1.0) / 2
	k.hull("unit_green", v3(-w, 0.0, -d), v3(w, h * 0.72, d))
	k.hull("unit_green", v3(-w - 0.015, h * 0.70, -d - 0.02), v3(w + 0.015, h, d), 0.10, 0.02, 0.02)
	k.box("dark", v3(-w + 0.03, 0.03, -d - 0.004), v3(w - 0.03, 0.036, -d), 0.0)
	k.box("dark", v3(-0.004, 0.05, -d - 0.003), v3(0.004, h * 0.68, -d), 0.0)
	k.box("worn", v3(0.03, h * 0.38, -d - 0.035), v3(0.08, h * 0.50, -d), 0.004)
	k.box("sheet_yellow", v3(-w * 0.72, h * 0.30, -d - 0.004), v3(-w * 0.72 + 0.20, h * 0.30 + 0.26, -d), 0.0)
	k.text("ink", "WARNING", 0.032, v3(-w * 0.72 + 0.10, h * 0.30 + 0.21, -d - 0.006), 0.18)
	k.text("ink", "HIGH VOLTAGE", 0.028, v3(-w * 0.72 + 0.10, h * 0.30 + 0.12, -d - 0.006), 0.18)
	for i in int(w * 2 / 0.09):
		var x := -w + 0.06 + i * 0.09
		k.box("unit_green", v3(x - 0.008, h * 0.10, d), v3(x + 0.008, h * 0.66, d + 0.13), 0.0)


## Crossarms on edge in a stack: length, how many across, rows.
static func _crossarms(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 2.4) / 2
	var n := int(num(a, 2, 6))
	var rows := int(num(a, 3, 4))
	for x: float in [-l * 0.6, l * 0.6]:
		k.box("wood_grey", v3(x - 0.05, 0, -n * 0.06 - 0.03), v3(x + 0.05, 0.09, n * 0.06 + 0.03), 0.003)
	for j in rows:
		for i in n:
			var z := (i - (n - 1) / 2.0) * 0.12
			var o := k.rng.randf_range(-0.03, 0.03)
			k.box("wood" if (i + j) % 4 else "wood_grey", v3(-l + o, 0.09 + j * 0.13, z - 0.05), v3(l + o, 0.09 + j * 0.13 + 0.12, z + 0.05), 0.012)
			for s: float in [-1.0, 1.0]:
				k.rod("dark", v3(s * (l + 0.002) + o, 0.15 + j * 0.13, z), v3(s * (l - 0.02) + o, 0.15 + j * 0.13, z), 0.009, 7)


## Insulators in an open crate, stood up on straw: "post", "string" or "pin".
static func _insulators(k: StockKit, a: PackedStringArray) -> void:
	var kind := word(a, 1, "post")
	k.box("ply", v3(-0.55, 0, -0.38), v3(0.55, 0.05, 0.38), 0.003)
	for z: float in [-0.38, 0.38]:
		for y: float in [0.08, 0.24, 0.40]:
			k.box("wood", v3(-0.58, y, z - 0.012), v3(0.58, y + 0.11, z + 0.012), 0.002)
	for x: float in [-0.57, 0.57]:
		for y: float in [0.08, 0.24, 0.40]:
			k.box("wood", v3(x - 0.012, y, -0.38), v3(x + 0.012, y + 0.11, 0.38), 0.002)
	k.box("sand", v3(-0.55, 0.05, -0.37), v3(0.55, 0.30, 0.37), 0.0)
	var m := "glaze" if kind != "post" else "glaze_grey"
	for i in 6:
		for j in 4:
			var p := v3(-0.45 + i * 0.18, 0.28, -0.27 + j * 0.18)
			match kind:
				"post": _bushing(k, p, 0.40, 0.062, m)
				"string":
					for q in 3:
						k.turn(m, p + v3(0, q * 0.12, 0), [[0.02, 0.0], [0.075, 0.02], [0.078, 0.035], [0.03, 0.06], [0.02, 0.12]], 14)
					k.turn("zinc", p + v3(0, 0.36, 0), [[0.022, 0.0], [0.022, 0.05], [0.0, 0.055]], 8)
				_:
					k.turn(m, p, [[0.05, 0.0], [0.078, 0.03], [0.06, 0.08], [0.066, 0.12], [0.045, 0.17], [0.05, 0.20], [0.0, 0.22]], 14)


## Meters in their sockets on a board, tested and ready: width, height. The back is at z = 0.
static func _meters(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.8)
	var h := num(a, 2, 1.0)
	k.box("ply", v3(-w / 2, 0, -0.02), v3(w / 2, h, 0.0), 0.003)
	var n := int(w / 0.22)
	for j in int(h / 0.24):
		for i in n:
			var p := v3(-w / 2 + (i + 0.5) * w / n, 0.13 + j * 0.24, -0.02)
			k.lathe("unit_grey", p, p + v3(0, 0, -1), [[0.0, 0.0], [0.092, 0.0], [0.092, 0.04], [0.086, 0.045]], 18)
			if (i * 3 + j * 5) % 7 == 4:
				k.lathe("dark", p, p + v3(0, 0, -1), [[0.086, 0.044], [0.0, 0.044]], 14)
				continue
			k.lathe("ivory" if (i + j) % 3 else "charcoal", p, p + v3(0, 0, -1), [[0.082, 0.04], [0.080, 0.085], [0.070, 0.10], [0.0, 0.102]], 18)
			k.box("lcd", p + v3(-0.042, 0.005, -0.1045), p + v3(0.042, 0.038, -0.10), 0.0)
			k.box("dark", p + v3(-0.03, -0.045, -0.1045), p + v3(0.03, -0.018, -0.10), 0.0)
			k.box("led_red", p + v3(0.05, -0.02, -0.1045), p + v3(0.056, -0.014, -0.10), 0.0)


## Poles in a pile held by stakes: length, how many across the bottom, rows. They lie along x.
static func _poles_wood(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 12.0)
	var across := int(num(a, 2, 7))
	var rows := int(num(a, 3, 3))
	var r := 0.17
	var pitch := r * 2.04
	for x: float in [-l * 0.36, 0.0, l * 0.36]:
		k.box("creosote", v3(x - 0.10, 0, -across * pitch / 2 - 0.35), v3(x + 0.10, 0.20, across * pitch / 2 + 0.35), 0.006)
		for s: float in [-1.0, 1.0]:
			k.box("rusty", v3(x - 0.05, 0.1, s * (across * pitch / 2 + 0.07) - 0.05), v3(x + 0.05, 1.25, s * (across * pitch / 2 + 0.07) + 0.05), 0.004)
	for j in rows:
		for i in across - j:
			var z := (i - (across - j - 1) / 2.0) * pitch
			var y := 0.20 + r + j * pitch * 0.87
			var s := 1.0 if (i + j) % 5 else -1.0
			var o := k.rng.randf_range(-0.25, 0.25)
			var m := "creosote" if (i * 3 + j) % 4 else "wood_grey"
			k.lathe(m, v3(-s * l / 2 + o, y, z), v3(s * l / 2 + o, y, z), [[0.0, 0.0], [r, 0.0], [r * 0.98, 0.3], [r * 0.72, l], [0.0, l]], 14)
			for e: float in [-1.0, 1.0]:
				var q := v3(e * (l / 2 + 0.003) + o, y, z)
				k.lathe("wood", q, q + v3(e, 0, 0), [[r * (0.80 if e == -s else 0.60), 0.0], [0.0, 0.001]], 12)
			k.box("sheet_white", v3(-s * (l / 2 - 3.2) + o - 0.03, y - 0.03, z - r * 0.93 - 0.004), v3(-s * (l / 2 - 3.2) + o + 0.03, y + 0.03, z - r * 0.7), 0.0)


## The bed of a truck that sets poles: an auger and a boom on the bucket truck's chassis.
static func _derrick(k: StockKit, _a: PackedStringArray) -> void:
	k.vehicle("bucket:up,bare,plain", Color(0.88, 0.66, 0.12))
	k.turn("yard_white", v3(0, 1.80, 1.9), [[0.0, 0.0], [0.40, 0.0], [0.40, 0.16], [0.30, 0.42], [0.0, 0.42]], 18)
	k.bar("yard_white", v3(0, 2.42, 2.3), v3(0, 2.62, -3.3), 0.30, 0.34)
	k.bar("yard_yellow", v3(0, 2.61, -2.6), v3(0, 2.64, -3.7), 0.22, 0.26)
	k.rod("dark", v3(0.0, 2.12, 1.4), v3(0, 2.38, 0.0), 0.08, 12)
	k.rod("worn", v3(0.0, 2.36, 0.1), v3(0, 2.45, -0.7), 0.045, 10)
	k.rod("worn", v3(0.30, 2.40, 1.6), v3(0.30, 2.52, -1.5), 0.045, 10)
	for i in 30:
		var z := 1.5 - i * 0.062
		var p := v3(0.30, 2.405 + (1.6 - z) * 0.04, z)
		var o := Vector2.from_angle(i * 0.75) * 0.13
		k.bar("rusty", p, p + v3(o.x, o.y, 0.0), 0.10, 0.02)
	for s: float in [-1.0, 1.0]:
		k.box("yard_yellow", v3(s * 0.95 - 0.10, 0.36, 3.35), v3(s * 0.95 + 0.10, 1.2, 3.55), 0.01)
		k.box("rusty", v3(s * 0.95 - 0.16, 0.30, 3.29), v3(s * 0.95 + 0.16, 0.36, 3.61), 0.006)


# ---------------------------------------------------------------- public works

## A snow plow's blade standing on the ground: width.
static func _plow(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 3.0) / 2
	var m := word(a, 2, "yard_orange")
	var prof := [Vector2(0.10, 0.0), Vector2(0.02, 0.16), Vector2(0.0, 0.40), Vector2(0.04, 0.66), Vector2(0.14, 0.88), Vector2(0.28, 1.0)]
	for i in prof.size() - 1:
		var p: Vector2 = prof[i]
		var q: Vector2 = prof[i + 1]
		var nn := v3(0, -(q.x - p.x), -(q.y - p.y)).normalized()
		var mid := v3(0, (p.y + q.y) / 2, -(p.x + q.x) / 2)
		nn = v3(0, q.x - p.x, -(q.y - p.y)).normalized() if nn.z > 0.0 else nn
		k.quad("blade" if i < 2 else m, v3(-w, p.y, -p.x + 0.0), v3(w, p.y, -p.x), v3(w, q.y, -q.x), v3(-w, q.y, -q.x), nn)
		k.quad(m, v3(-w, p.y, -p.x + 0.012), v3(w, p.y, -p.x + 0.012), v3(w, q.y, -q.x + 0.012), v3(-w, q.y, -q.x + 0.012), -nn)
		mid.x = 0.0
	k.box("rusty", v3(-w, 0.0, -0.125), v3(w, 0.15, -0.10), 0.003)
	for i in 6:
		var x := -w + 0.08 + i * (w * 2 - 0.16) / 5
		for j in prof.size() - 1:
			k.bar(m, v3(x, prof[j].y + 0.01, -prof[j].x + 0.06), v3(x, prof[j + 1].y, -prof[j + 1].x + 0.06), 0.02, 0.10)
	for y: float in [0.30, 0.72]:
		k.box(m, v3(-w + 0.05, y, 0.05), v3(w - 0.05, y + 0.09, 0.15), 0.005)
	for s: float in [-1.0, 1.0]:
		k.bar("yard_grey", v3(s * 0.75, 0.34, 0.12), v3(s * 0.32, 0.30, 1.05), 0.10, 0.12)
		k.rod("worn", v3(s * 0.95, 0.40, 0.15), v3(s * 0.40, 0.42, 0.90), 0.035, 10)
		k.rod("cone", v3(s * (w - 0.04), 0.95, -0.24), v3(s * (w - 0.04), 1.65, -0.24), 0.014, 6)
	k.box("yard_grey", v3(-0.42, 0.24, 1.0), v3(0.42, 0.42, 1.12), 0.006)
	k.box("wood_grey", v3(-0.5, 0.0, 0.92), v3(0.5, 0.24, 1.1), 0.004)


## A shed for salt: concrete walls, a roof of steel on timber arches, open to -z. Width, depth.
static func _shed(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 9.0) / 2
	var d := num(a, 2, 8.0) / 2
	k.box("concrete", v3(-w - 0.4, -0.05, -d - 1.2), v3(w + 0.4, 0.03, d + 0.4), 0.0)
	k.box("precast", v3(-w - 0.25, 0, -d), v3(-w, 2.6, d), 0.01)
	k.box("precast", v3(w, 0, -d), v3(w + 0.25, 2.6, d), 0.01)
	k.box("precast", v3(-w - 0.25, 0, d), v3(w + 0.25, 2.6, d + 0.25), 0.01)
	for i in 5:
		k.box("concrete", v3(-w - 0.27, 0.5 + i * 0.5, -d - 0.004), v3(-w - 0.25, 0.512 + i * 0.5, d), 0.0)
		k.box("concrete", v3(w + 0.25, 0.5 + i * 0.5, -d - 0.004), v3(w + 0.27, 0.512 + i * 0.5, d), 0.0)
	# The arch in seven straight runs.
	var arc := []
	for i in 9:
		var t := PI * i / 8.0
		arc.append(Vector2(-cos(t) * (w + 0.12), 2.6 + sin(t) * w * 0.62))
	for i in 8:
		var p: Vector2 = arc[i]
		var q: Vector2 = arc[i + 1]
		var o := (q - p).orthogonal().normalized()
		var nn := v3(-o.x, -o.y, 0) if o.y < 0.0 else v3(o.x, o.y, 0)
		k.quad("yard_white", v3(p.x, p.y, -d - 0.5), v3(q.x, q.y, -d - 0.5), v3(q.x, q.y, d + 0.3), v3(p.x, p.y, d + 0.3), nn)
		k.quad("inner", v3(p.x, p.y, -d - 0.5) - nn * 0.04, v3(q.x, q.y, -d - 0.5) - nn * 0.04, v3(q.x, q.y, d + 0.3) - nn * 0.04, v3(p.x, p.y, d + 0.3) - nn * 0.04, -nn)
		var n := int(p.distance_to(q) / 0.3)
		for j in n:
			var m := p.lerp(q, (j + 0.5) / n)
			k.bar("yard_white", v3(m.x, m.y, -d - 0.5) + nn * 0.012, v3(m.x, m.y, d + 0.3) + nn * 0.012, 0.03, 0.03)
		var z := -d - 0.3
		while z <= d + 0.1:
			k.bar("wood", v3(p.x, p.y, z) - nn * 0.16, v3(q.x, q.y, z) - nn * 0.16, 0.10, 0.22)
			z += (d * 2 + 0.3) / 4.0
	# The gable behind.
	var gable := PackedVector2Array()
	for q: Vector2 in arc:
		gable.append(q)
	k.sheet("yard_white", "yard_white", gable, d + 0.22, 0.03)
	k.box("sheet_yellow", v3(-w - 0.2, 0.0, -d - 0.012), v3(-w - 0.05, 2.4, -d), 0.0)
	k.box("sheet_yellow", v3(w + 0.05, 0.0, -d - 0.012), v3(w + 0.2, 2.4, -d), 0.0)


## The hopper that goes in a truck and spreads salt, on its stand: its length along z.
static func _spreader(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 3.2) / 2
	var m := word(a, 2, "yard_orange")
	for z: float in [-l + 0.3, l - 0.3]:
		for s: float in [-1.0, 1.0]:
			k.bar("yard_grey", v3(s * 0.85, 0, z), v3(s * 0.62, 0.85, z), 0.08, 0.08)
		k.box("yard_grey", v3(-0.85, 0.30, z - 0.04), v3(0.85, 0.38, z + 0.04), 0.003)
	for s: float in [-1.0, 1.0]:
		k.quad(m, v3(s * 0.28, 0.72, -l), v3(s * 0.28, 0.72, l), v3(s * 0.95, 1.60, l), v3(s * 0.95, 1.60, -l), v3(s * 0.78, -0.6, 0).normalized())
		k.quad(m, v3(s * 0.27, 0.73, -l), v3(s * 0.27, 0.73, l), v3(s * 0.94, 1.61, l), v3(s * 0.94, 1.61, -l), v3(-s * 0.78, 0.6, 0).normalized())
		k.box(m, v3(s * 0.95 - 0.04, 1.58, -l), v3(s * 0.95 + 0.04, 1.68, l), 0.006)
		for i in 5:
			var z := -l + 0.1 + i * (l * 2 - 0.2) / 4
			k.bar(m, v3(s * 0.31, 0.70, z), v3(s * 0.97, 1.57, z), 0.06, 0.06)
	for z: float in [-l, l]:
		k.flat(m, PackedVector2Array([Vector2(-0.28, 0.72), Vector2(0.28, 0.72), Vector2(0.95, 1.60), Vector2(-0.95, 1.60)]), z)
	k.box("yard_grey", v3(-0.28, 0.55, -l - 0.3), v3(0.28, 0.73, l + 0.05), 0.006)
	for i in int(l * 2 / 0.16):
		k.rod("rusty", v3(-0.94, 1.63, -l + 0.08 + i * 0.16), v3(0.94, 1.63, -l + 0.08 + i * 0.16), 0.008, 5)
	k.turn("worn", v3(0, 0.36, -l - 0.35), [[0.0, 0.0], [0.24, 0.0], [0.24, 0.02], [0.0, 0.02]], 18)
	k.box("yard_grey", v3(-0.2, 0.40, -l - 0.36), v3(0.2, 0.60, -l - 0.05), 0.01)


## A roll-off bin: length along z, height, finish, what lies in it.
static func _rolloff(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 5.5) / 2
	var h := num(a, 2, 1.5)
	var m := word(a, 3, "yard_green")
	var full := word(a, 4, "")
	var w := 1.2
	for x: float in [-0.5, 0.5]:
		k.box("rusty", v3(x - 0.05, 0.06, -l), v3(x + 0.05, 0.22, l), 0.003)
	for s: float in [-1.0, 1.0]:
		for z: float in [-l + 0.4, l - 0.4]:
			k.rod("rusty", v3(s * 0.62, 0.10, z), v3(s * 0.80, 0.10, z), 0.10, 14)
		k.box(m, v3(s * w - 0.02, 0.20, -l), v3(s * w + 0.02, h, l), 0.0)
		k.box(m, v3(s * w - 0.05, h - 0.02, -l), v3(s * w + 0.05, h + 0.08, l), 0.006)
		var n := int(l * 2 / 0.6)
		for i in n + 1:
			var z := -l + l * 2 * i / n
			k.box(m, v3(s * (w + 0.02), 0.22, z - 0.045), v3(s * (w + 0.09), h, z + 0.045), 0.006)
	k.box("rusty", v3(-w, 0.20, -l), v3(w, 0.24, l), 0.0)
	k.box(m, v3(-w, 0.20, l - 0.02), v3(w, h + 0.08, l + 0.02), 0.0)
	k.box(m, v3(-w, 0.20, -l - 0.03), v3(w, h + 0.08, -l + 0.01), 0.0)
	for x: float in [-w + 0.06, -0.05, 0.05, w - 0.06]:
		k.box(m, v3(x - 0.04, 0.22, -l - 0.09), v3(x + 0.04, h + 0.06, -l - 0.03), 0.006)
	k.rod("worn", v3(0.16, 0.3, -l - 0.12), v3(0.16, h, -l - 0.12), 0.02, 8)
	k.box("sheet_white", v3(-0.62, h * 0.55, -l - 0.034), v3(-0.22, h * 0.55 + 0.20, -l - 0.03), 0.0)
	if full == "scrap":
		k.box("dark", v3(-w + 0.02, 0.24, -l + 0.02), v3(w - 0.02, h * 0.55, l - 0.02), 0.0)
		for i in 26:
			var p := v3(k.rng.randf_range(-0.9, 0.9), k.rng.randf_range(h * 0.5, h * 0.9), k.rng.randf_range(-l + 0.4, l - 0.4))
			var o := v3(k.rng.randf_range(-0.6, 0.6), k.rng.randf_range(-0.15, 0.3), k.rng.randf_range(-0.8, 0.8))
			k.bar(["rusty", "galv", "wood_grey", "yard_grey", "ply"][i % 5], p - o * 0.6, p + o * 0.6, k.rng.randf_range(0.04, 0.22), 0.03)
	elif full != "":
		k.stamp(Stock.piece("heap:%.2f:%.2f:%.2f:%s" % [w * 1.05, l * 0.98, h * 0.6, full]), Transform3D(Basis(), v3(0, h * 0.55, 0)))
		k.box(full, v3(-w + 0.02, 0.24, -l + 0.02), v3(w - 0.02, h * 0.56, l - 0.02), 0.0)


## A cart for refuse or recycling, on two wheels.
static func _cart(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "pvc_blue")
	k.hull(m, v3(-0.24, 0.05, -0.24), v3(0.24, 0.06, 0.24))
	for q: Array in [[0.05, 0.225, 0.98, 0.29]]:
		var b := [v3(-q[1], q[0], -q[1]), v3(q[1], q[0], -q[1]), v3(q[1], q[0], q[1]), v3(-q[1], q[0], q[1])]
		var t := [v3(-q[3], q[2], -q[3] - 0.02), v3(q[3], q[2], -q[3] - 0.02), v3(q[3], q[2], q[3] + 0.04), v3(-q[3], q[2], q[3] + 0.04)]
		for i in 4:
			var j := (i + 1) % 4
			var nn: Vector3 = [v3(0, -0.07, -1), v3(1, -0.07, 0), v3(0, -0.07, 1), v3(-1, -0.07, 0)][i]
			k.quad(m, b[i], b[j], t[j], t[i], nn.normalized())
	k.box(m, v3(-0.32, 0.96, -0.35), v3(0.32, 1.02, 0.36), 0.015)
	k.hull(m, v3(-0.31, 1.02, -0.34), v3(0.31, 1.08, 0.35), 0.10, 0.02, 0.06)
	k.rod("dark", v3(-0.24, 1.0, 0.42), v3(0.24, 1.0, 0.42), 0.016, 7)
	for s: float in [-1.0, 1.0]:
		k.rod("tyre", v3(s * 0.25, 0.13, 0.26), v3(s * 0.31, 0.13, 0.26), 0.13, 16)
		k.rod(m, v3(s * 0.22, 0.98, 0.36), v3(s * 0.22, 1.0, 0.42), 0.014, 6)
	k.text("sheet_white", "CITY", 0.09, v3(0, 0.62, -0.283))


## A dump truck: colour of its cab. "plow" puts a blade on its front.
static func _dump_truck(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "yard_orange")
	# Frame and wheels: one axle ahead, two behind.
	for s: float in [-1.0, 1.0]:
		k.box("dark", v3(s * 0.42 - 0.05, 0.62, -3.5), v3(s * 0.42 + 0.05, 0.90, 3.6), 0.006)
		k.wheel(v3(s * 1.02, 0.52, -2.55), 0.52, 0.30, "body_alu")
		for z: float in [1.45, 2.80]:
			k.wheel(v3(s * 1.02, 0.52, z), 0.52, 0.28, "body_alu")
			k.wheel(v3(s * 0.70, 0.52, z), 0.52, 0.28, "body_alu")
		# Fuel tank and steps, fenders, mirrors, stacks.
		k.lathe("body_alu", v3(s * 0.88, 0.62, -1.35), v3(s * 0.88, 0.62, 0), [[0.0, 0.0], [0.28, 0.0], [0.28, 0.95], [0.0, 0.95]], 18)
		k.box("worn", v3(s * 1.0 - 0.18, 0.86, -1.30), v3(s * 1.0 + 0.16, 0.90, -0.45), 0.004)
		for i in 7:
			var t := PI * i / 6.0
			var u := PI * (i + 1) / 6.0
			if i < 6:
				k.bar(m, v3(s * 1.03, 0.52 + sin(t) * 0.66, -2.55 - cos(t) * 0.68), v3(s * 1.03, 0.52 + sin(u) * 0.66, -2.55 - cos(u) * 0.68), 0.34, 0.03)
		k.pipe("dark", [v3(s * 1.02, 2.2, -1.72), v3(s * 1.40, 2.25, -1.80), v3(s * 1.40, 1.75, -1.80)], 0.014, 6)
		k.box("dark", v3(s * 1.40 - 0.10, 1.72, -1.83), v3(s * 1.40 + 0.10, 2.22, -1.76), 0.012)
		k.rod("worn", v3(s * 0.98, 0.95, -0.28), v3(s * 0.98, 3.0, -0.28), 0.06, 12)
		k.box("v:head", v3(s * 0.86 - 0.15, 1.05, -3.60), v3(s * 0.86 + 0.15, 1.28, -3.50), 0.02)
		k.box("sheet_orange", v3(s * 0.86 - 0.13, 0.92, -3.59), v3(s * 0.86 + 0.13, 1.0, -3.50), 0.008)
		k.box("v:tail", v3(s * 0.92 - 0.10, 0.92, 3.60), v3(s * 0.92 + 0.10, 1.04, 3.64), 0.006)
	# Hood, grille, bumper, cab.
	k.hull(m, v3(-0.98, 0.95, -3.52), v3(0.98, 1.35, -1.90), 0.02, 0.0, 0.04)
	k.hull(m, v3(-0.94, 1.35, -3.50), v3(0.94, 1.80, -1.90), 0.30, 0.0, 0.10)
	k.box("worn", v3(-0.60, 0.98, -3.56), v3(0.60, 1.58, -3.46), 0.02)
	for i in 8:
		k.box("dark", v3(-0.55, 1.02 + i * 0.066, -3.565), v3(0.55, 1.055 + i * 0.066, -3.5), 0.0)
	k.box("dark", v3(-1.14, 0.52, -3.72), v3(1.14, 0.86, -3.52), 0.03)
	k.box(m, v3(-1.05, 0.95, -1.92), v3(1.05, 1.78, -0.40), 0.03)
	k.hull(m, v3(-1.05, 1.76, -1.92), v3(1.05, 2.62, -0.40), 0.30, 0.03, 0.09)
	k.hull(m, v3(-0.92, 2.60, -1.60), v3(0.92, 2.72, -0.46), 0.10, 0.03, 0.10)
	# Glass, laid just outside the slopes.
	k.quad("cab_glass", v3(-0.94, 1.86, -1.893), v3(0.94, 1.86, -1.893), v3(0.89, 2.52, -1.665), v3(-0.89, 2.52, -1.665), v3(0, 0.33, -0.94))
	for s: float in [-1.0, 1.0]:
		k.quad("cab_glass", v3(s * 1.046, 1.84, -1.74), v3(s * 1.046, 1.84, -0.70), v3(s * 0.982, 2.50, -0.70), v3(s * 0.982, 2.50, -1.52), v3(s, 0.1, 0).normalized())
		k.box("dark", v3(s * 1.052 - 0.004, 1.0, -0.66), v3(s * 1.052 + 0.002, 1.80, -0.65), 0.0)
		k.box("worn", v3(s * 1.05, 1.58, -0.86), v3(s * 1.075, 1.62, -0.70), 0.0)
		k.box("collar", v3(s * 1.05, 1.12, -1.80), v3(s * 1.054, 1.24, -0.45), 0.0)
	k.turn("sheet_orange", v3(0, 2.72, -0.9), [[0.0, 0.0], [0.09, 0.0], [0.08, 0.12], [0.0, 0.14]], 12)
	# The body: ribbed sides, a board over the cab, the gate, a load's stain.
	k.box("yard_grey", v3(-1.18, 1.02, -0.10), v3(1.18, 1.10, 3.70), 0.0)
	for s: float in [-1.0, 1.0]:
		k.box("yard_grey", v3(s * 1.18 - 0.02, 1.08, -0.12), v3(s * 1.18 + 0.02, 2.05, 3.72), 0.0)
		k.box("yard_grey", v3(s * 1.18 - 0.05, 2.02, -0.12), v3(s * 1.18 + 0.06, 2.12, 3.72), 0.008)
		for i in 7:
			k.box("yard_grey", v3(s * 1.20, 1.08, -0.08 + i * 0.61), v3(s * 1.27, 2.04, 0.02 + i * 0.61), 0.008)
	k.box("yard_grey", v3(-1.18, 1.08, -0.14), v3(1.18, 2.86, -0.08), 0.0)
	k.box("yard_grey", v3(-1.12, 2.84, -1.35), v3(1.12, 2.88, -0.08), 0.008)
	k.box("yard_grey", v3(-1.18, 1.08, 3.68), v3(1.18, 2.0, 3.74), 0.0)
	for x: float in [-0.8, 0.0, 0.8]:
		k.box("yard_grey", v3(x - 0.05, 1.10, 3.74), v3(x + 0.05, 1.98, 3.80), 0.008)
	k.box("dark", v3(-1.14, 0.30, 3.45), v3(-0.52, 0.80, 3.47), 0.0)
	k.box("dark", v3(0.52, 0.30, 3.45), v3(1.14, 0.80, 3.47), 0.0)
	if word(a, 2, "") == "plow":
		_within(k, v3(0, 0.02, -4.75), 0.0, func() -> void: _plow(k, PackedStringArray(["plow", "3.2", "yard_yellow"])))


## A walk-behind mower or blower, orange or red.
static func _mower(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "yard_red")
	k.hull(m, v3(-0.28, 0.08, -0.38), v3(0.28, 0.26, 0.30), 0.10, 0.02, 0.04)
	k.box("dark", v3(-0.14, 0.26, -0.18), v3(0.14, 0.46, 0.12), 0.03)
	k.rod("worn", v3(0.14, 0.36, -0.05), v3(0.20, 0.36, -0.05), 0.03, 10)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.28, 0.28]:
			k.rod("tyre", v3(s * 0.29, 0.10, z), v3(s * 0.34, 0.10, z), 0.10, 14)
		k.pipe("dark", [v3(s * 0.22, 0.24, 0.28), v3(s * 0.22, 0.95, 0.95)], 0.012, 6)
	k.rod("dark", v3(-0.22, 0.95, 0.95), v3(0.22, 0.95, 0.95), 0.014, 6)


static func _spill(k: StockKit, a: PackedStringArray) -> void:
	# Bags on a pallet: how many layers, what colour.
	k.stamp(Stock.piece("pallet:1.2:1.0"))
	var m := word(a, 2, "ivory")
	for j in int(num(a, 1, 5)):
		for i in 5:
			var along := i < 3
			var x := -0.38 + i * 0.38 if along else -0.29 + (i - 3) * 0.58
			var z := (-0.24 if along else 0.27) * (1.0 if j % 2 else -1.0)
			var s := v3(0.18, 0.058, 0.26) if along else v3(0.28, 0.058, 0.19)
			var y := 0.20 + j * 0.112
			k.box(m, v3(x, y, z) - s, v3(x, y, z) + s, 0.05)
			k.box("sheet_blue", v3(x, y, z) - s * v3(0.6, -0.9, 0.6), v3(x, y + 0.0575, z) + s * v3(0.6, 0.06, 0.6), 0.0)


# ---------------------------------------------------------------- water

## A hydrant as it comes, on a bit of its barrel: colour of its top.
static func _hydrant(k: StockKit, a: PackedStringArray) -> void:
	var top := word(a, 1, "hydrant")
	k.turn("hydrant", Vector3.ZERO, [[0.0, 0.0], [0.17, 0.0], [0.17, 0.035], [0.105, 0.04], [0.10, 0.14], [0.155, 0.145], [0.155, 0.185], [0.105, 0.19], [0.105, 0.58], [0.15, 0.585], [0.15, 0.625], [0.125, 0.63]], 20)
	k.turn(top, Vector3.ZERO, [[0.13, 0.625], [0.125, 0.70], [0.085, 0.77], [0.03, 0.80], [0.0, 0.80]], 18)
	k.turn(top, v3(0, 0.79, 0), [[0.028, 0.0], [0.026, 0.055], [0.0, 0.055]], 5)
	for i in 8:
		var q := Vector2.from_angle(TAU * i / 8)
		for y: float in [0.02, 0.165, 0.605]:
			k.rod("rusty" if y < 0.1 else "worn", v3(q.x * 0.135, y - 0.035, q.y * 0.135), v3(q.x * 0.135, y + 0.035, q.y * 0.135), 0.009, 6)
	for q: Array in [[v3(0, 0, -1), 0.075, 0.15], [v3(1, 0, 0), 0.052, 0.14], [v3(-1, 0, 0), 0.052, 0.14]]:
		var p: Vector3 = v3(0, 0.44, 0) + q[0] * 0.08
		k.lathe("hydrant", p, p + q[0], [[q[1] * 0.95, 0.0], [q[1] * 0.9, 0.05]], 14)
		k.lathe(top, p, p + q[0], [[q[1] * 1.12, 0.05], [q[1] * 1.12, 0.09], [q[1] * 0.9, 0.105], [0.0, 0.11]], 14)
		k.lathe(top, p, p + q[0], [[0.02, 0.10], [0.02, q[2]], [0.0, q[2]]], 5)


## Elbows, tees and sleeves of black iron on a pallet.
static func _fittings(k: StockKit, a: PackedStringArray) -> void:
	k.stamp(Stock.piece("pallet:1.2:1.0"))
	var y := 0.13
	for i in int(num(a, 1, 7)):
		var r: float = [0.10, 0.085, 0.13][i % 3]
		var x := -0.40 + (i % 3) * 0.40
		var z: float = [-0.28, 0.05, 0.32][i / 3 % 3]
		var make := func() -> void:
			match i % 3:
				0:
					var pts := []
					for j in 7:
						var t := PI / 2 * j / 6.0
						pts.append(v3(-0.16 + sin(t) * 0.18, 0, 0.16 - (1.0 - cos(t)) * 0.18 - 0.08))
					k.pipe("ductile", pts, r, 14)
					_flange(k, pts[0], v3(-1, 0, 0), r)
					_flange(k, pts[6], v3(0, 0, -1), r)
				1:
					k.rod("ductile", v3(-0.20, 0, 0), v3(0.20, 0, 0), r, 16)
					k.rod("ductile", v3(0, 0, 0), v3(0, 0, -0.17), r, 16)
					_flange(k, v3(-0.20, 0, 0), v3(-1, 0, 0), r)
					_flange(k, v3(0.20, 0, 0), v3(1, 0, 0), r)
					_flange(k, v3(0, 0, -0.17), v3(0, 0, -1), r)
				_:
					k.rod("pvc_blue", v3(-0.14, 0, 0), v3(0.14, 0, 0), r, 18)
					_flange(k, v3(-0.13, 0, 0), v3(-1, 0, 0), r, "pvc_blue")
					_flange(k, v3(0.13, 0, 0), v3(1, 0, 0), r, "pvc_blue")
		_within(k, v3(x, y + r * 1.2, z), i * 47.0, make)


static func _flange(k: StockKit, p: Vector3, d: Vector3, r: float, m := "ductile") -> void:
	k.lathe(m, p, p + d, [[r, 0.0], [r * 1.45, 0.0], [r * 1.45, 0.025], [r * 0.85, 0.026], [r * 0.84, -0.05], [0.0, -0.05]], 18)
	var x := d.cross(Vector3.UP).normalized()
	for i in 6:
		var o := (x * cos(TAU * i / 6.0) + Vector3.UP * sin(TAU * i / 6.0)) * r * 1.24
		k.rod("dark", p + o + d * 0.020, p + o + d * 0.027, 0.012, 6)


## Boxes for valves in the street, stood on end, and their lids.
static func _valve_boxes(k: StockKit, a: PackedStringArray) -> void:
	k.stamp(Stock.piece("pallet:1.2:1.0"))
	for i in int(num(a, 1, 9)):
		var p := v3(-0.42 + (i % 4) * 0.28, 0.13, -0.32 + (i / 4) * 0.30)
		k.turn("rusty" if i % 3 else "ductile", p, [[0.09, 0.0], [0.09, 0.44], [0.075, 0.46], [0.075, 0.68], [0.105, 0.70], [0.105, 0.76], [0.085, 0.76], [0.085, 0.72], [0.0, 0.72]], 14)
		k.turn("pvc_blue", p + v3(0, 0.721, 0), [[0.083, 0.0], [0.083, 0.02], [0.0, 0.022]], 14)


## Frames and covers for manholes, in stacks.
static func _manholes(k: StockKit, a: PackedStringArray) -> void:
	for q: Array in [[-0.42, 4], [0.42, 6]]:
		for i in int(q[1]):
			var p := v3(q[0], i * (0.035 if q[0] > 0.0 else 0.13), 0)
			if q[0] > 0.0:
				k.turn("rusty", p, [[0.0, 0.0], [0.31, 0.0], [0.31, 0.028], [0.0, 0.028]], 26)
			else:
				k.turn("rusty", p, [[0.30, 0.0], [0.40, 0.0], [0.40, 0.02], [0.34, 0.03], [0.34, 0.125], [0.30, 0.125], [0.30, 0.0]], 26)
	var y := 6 * 0.035 - 0.007
	for r: float in [0.08, 0.16, 0.24]:
		k.turn("rusty", v3(0.42, y, 0), [[r, 0.0], [r, 0.006], [r + 0.03, 0.006], [r + 0.03, 0.0]], 24)


## Keys for valves and hydrants on a wall: width. The back is at z = 0.
static func _keys(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.0)
	k.box("wood_grey", v3(-w / 2, 1.30, -0.03), v3(w / 2, 1.42, 0), 0.004)
	var n := int(w / 0.22)
	for i in n:
		var x := -w / 2 + (i + 0.5) * w / n
		k.rod("worn", v3(x, 1.38, -0.03), v3(x, 1.40, -0.12), 0.006, 6)
		match i % 3:
			0, 1:
				var m: String = ["hydrant", "yard_yellow"][i % 3]
				var lo := 0.10 + 0.12 * (i % 2)
				k.rod(m, v3(x, lo, -0.08), v3(x, 1.44, -0.08), 0.013, 8)
				k.rod(m, v3(x - 0.10 if i % 3 else x - 0.09, 1.44, -0.08), v3(x + 0.10, 1.44, -0.08), 0.013, 8)
				k.box("rusty", v3(x - 0.032, lo - 0.08, -0.112), v3(x + 0.032, lo, -0.048), 0.004)
			2:
				k.box("worn", v3(x - 0.02, 0.92, -0.075), v3(x + 0.02, 1.42, -0.06), 0.004)
				k.lathe("worn", v3(x, 0.90, -0.05), v3(x, 0.90, -1), [[0.024, 0.0], [0.045, 0.0], [0.045, 0.03], [0.024, 0.03]], 5)


## Water meters in rows on a shelf: how many.
static func _water_meters(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 8))
	for i in n:
		var p := v3((i - (n - 1) / 2.0) * 0.19, 0.0, 0.0)
		k.lathe("bronze", p + v3(-0.085, 0.045, 0), p + v3(1, 0.045, 0), [[0.0, 0.0], [0.024, 0.0], [0.024, 0.03], [0.018, 0.035], [0.018, 0.135], [0.024, 0.14], [0.024, 0.17], [0.0, 0.17]], 10)
		k.turn("bronze", p, [[0.0, 0.0], [0.05, 0.0], [0.062, 0.02], [0.062, 0.075], [0.05, 0.085]], 16)
		k.turn("charcoal" if i % 3 else "pvc_blue", p + v3(0, 0.08, 0), [[0.054, 0.0], [0.054, 0.035], [0.0, 0.037]], 16)
		k.turn("sheet_white", p + v3(0, 0.1171, 0), [[0.038, 0.0], [0.0, 0.0005]], 14)


## A compact excavator, its arm folded in front of it.
static func _excavator(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "yard_yellow")
	k.track(-0.72, 1.15, 0.52, 0.34)
	k.track(0.72, 1.15, 0.52, 0.34)
	k.box("yard_grey", v3(-0.60, 0.26, -0.45), v3(0.60, 0.50, 0.45), 0.01)
	k.turn("dark", v3(0, 0.50, 0), [[0.0, 0.0], [0.42, 0.0], [0.42, 0.10], [0.0, 0.10]], 22)
	# The blade behind.
	k.box(m, v3(-0.90, 0.10, 1.38), v3(0.90, 0.46, 1.43), 0.008)
	for s: float in [-1.0, 1.0]:
		k.bar(m, v3(s * 0.40, 0.28, 0.6), v3(s * 0.40, 0.24, 1.40), 0.09, 0.10)
	# The house: engine and weight behind, cab on the left.
	k.hull(m, v3(-0.86, 0.62, -0.45), v3(0.86, 1.28, 1.02), 0.0, 0.10, 0.04)
	k.hull("dark", v3(-0.80, 0.60, 0.72), v3(0.80, 1.16, 1.14), 0.0, 0.10, 0.10)
	k.hull(m, v3(0.10, 1.26, -0.30), v3(0.82, 1.42, 0.90), 0.20, 0.06, 0.04)
	for i in 7:
		k.box("dark", v3(0.835, 0.80 + i * 0.055, 0.20), v3(0.850, 0.83 + i * 0.055, 0.80), 0.0)
	k.rod("rusty", v3(0.62, 1.40, 0.62), v3(0.62, 1.78, 0.62), 0.03, 10)
	# Cab posts, roof and glass.
	for q: Array in [[-0.84, -0.85], [0.04, -0.85], [-0.84, 0.62], [0.04, 0.62]]:
		k.bar("dark", v3(q[0], 0.66, q[1]), v3(q[0] * 0.96 - 0.01, 2.34, q[1] * 0.94), 0.06, 0.06)
	k.box("dark", v3(-0.88, 2.32, -0.88), v3(0.08, 2.41, 0.66), 0.03)
	k.box(m, v3(-0.87, 0.62, -0.88), v3(0.07, 0.76, 0.0), 0.01)
	k.quad("cab_glass", v3(-0.80, 0.78, -0.83), v3(0.0, 0.78, -0.83), v3(0.0, 2.30, -0.79), v3(-0.80, 2.30, -0.79), v3(0, 0, -1))
	k.quad("cab_glass", v3(-0.845, 1.25, -0.80), v3(-0.845, 1.25, 0.58), v3(-0.835, 2.30, 0.56), v3(-0.835, 2.30, -0.76), v3(-1, 0, 0))
	k.quad("cab_glass", v3(0.045, 1.42, -0.80), v3(0.045, 1.42, 0.58), v3(0.035, 2.30, 0.56), v3(0.035, 2.30, -0.76), v3(1, 0, 0))
	k.box("cushion", v3(-0.62, 0.95, -0.10), v3(-0.18, 1.70, 0.30), 0.05)
	# Boom, stick, bucket.
	var p := [v3(0.36, 1.0, -0.70), v3(0.36, 2.35, -1.35), v3(0.36, 2.25, -2.15), v3(0.36, 0.56, -2.75)]
	k.box(m, v3(0.20, 0.66, -0.88), v3(0.52, 1.16, -0.45), 0.02)
	k.bar(m, p[0], p[1], 0.18, 0.26)
	k.bar(m, p[1], p[2], 0.18, 0.26)
	k.ball(m, p[1], 0.135, 1.0, 12)
	k.bar(m, p[2] + v3(0, 0.22, 0.10), p[3], 0.15, 0.20)
	k.rod("dark", v3(0.36, 1.05, -1.05), v3(0.36, 1.72, -1.45), 0.05, 10)
	k.rod("worn", v3(0.36, 1.68, -1.42), v3(0.36, 2.16, -1.70), 0.028, 8)
	k.rod("dark", v3(0.36, 2.56, -1.45), v3(0.36, 2.57, -1.95), 0.045, 10)
	k.rod("worn", v3(0.36, 2.57, -1.93), v3(0.36, 2.48, -2.10), 0.026, 8)
	k.rod("dark", v3(0.36, 1.95, -2.42), v3(0.36, 1.08, -2.76), 0.040, 10)
	k.rod("worn", v3(0.36, 1.10, -2.75), v3(0.36, 0.66, -2.90), 0.024, 8)
	# It rests on the ground, as a machine is left for the night.
	_within(k, v3(0.36, 0.04, -2.55), 180.0, func() -> void: _bucket_spare(k, PackedStringArray(["b", "0.55"])))


## An excavator's bucket lying as it hangs: width. Its teeth look to -z.
static func _bucket_spare(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 0.6) / 2
	var arc := []
	for i in 7:
		var t := lerpf(0.0, PI * 0.95, i / 6.0)
		arc.append(Vector2(sin(t) * 0.30, 0.30 - cos(t) * 0.30))
	for i in 6:
		var p: Vector2 = arc[i]
		var q: Vector2 = arc[i + 1]
		k.bar("rusty", v3(0, p.y, p.x), v3(0, q.y, q.x), w * 2, 0.025)
	for s: float in [-1.0, 1.0]:
		var out := PackedVector2Array()
		for p: Vector2 in arc:
			out.append(p)
		_within(k, v3(s * w, 0, 0), -90.0, func() -> void:
			var f := PackedVector2Array()
			for p: Vector2 in out:
				f.append(Vector2(p.x, p.y))
			k.sheet("yard_grey", "yard_grey", f, -0.01, 0.02))
	for i in 4:
		var x := lerpf(-w + 0.05, w - 0.05, i / 3.0)
		k.hull("worn", v3(x - 0.03, arc[0].y - 0.03, arc[0].x - 0.14), v3(x + 0.03, arc[0].y + 0.02, arc[0].x + 0.02), 0.10, 0.0, 0.01)
	for s: float in [-0.08, 0.08]:
		k.box("yard_grey", v3(s - 0.012, 0.52, -0.02), v3(s + 0.012, 0.74, 0.20), 0.01)


## A box that keeps a trench from closing, standing up.
static func _trench_box(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 3.0) / 2
	for z: float in [-0.55, 0.55]:
		k.box("yard_yellow", v3(-l, 0.0, z - 0.05), v3(l, 1.8, z + 0.05), 0.01)
		for i in 4:
			k.box("yard_yellow", v3(-l + 0.02, 0.25 + i * 0.45, z + signf(z) * 0.05), v3(l - 0.02, 0.32 + i * 0.45, z + signf(z) * 0.09), 0.004)
		k.hull("rusty", v3(-l, -0.0, z - 0.05), v3(l, 0.10, z + 0.05), 0.0, 0.0, 0.0)
	for x: float in [-l + 0.25, l - 0.25]:
		for y: float in [0.45, 1.45]:
			k.rod("yard_grey", v3(x, y, -0.52), v3(x, y, 0.52), 0.05, 12)


# ---------------------------------------------------------------- paving

## A roller with two smooth drums.
static func _roller(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "yard_yellow")
	for z: float in [-1.25, 1.25]:
		k.lathe("worn", v3(-0.68, 0.52, z), v3(0.68, 0.52, z), [[0.0, 0.10], [0.44, 0.10], [0.46, 0.0], [0.52, 0.0], [0.52, 1.36], [0.46, 1.36], [0.44, 1.26], [0.0, 1.26]], 36)
		k.lathe("dark", v3(-0.60, 0.52, z), v3(0.60, 0.52, z), [[0.0, 0.0], [0.16, 0.0], [0.16, 1.2], [0.0, 1.2]], 14)
		for s: float in [-1.0, 1.0]:
			k.bar(m, v3(s * 0.75, 0.50, z), v3(s * 0.75, 0.98, z - signf(z) * 0.25), 0.08, 0.22)
			k.rod("dark", v3(s * 0.64, 0.52, z), v3(s * 0.80, 0.52, z), 0.10, 14)
		k.hull(m, v3(-0.80, 0.92, z - 0.62 if z < 0 else z - 0.55), v3(0.80, 1.28, z + 0.55 if z < 0 else z + 0.62), 0.14, 0.14, 0.05)
		# The bar that keeps the drum wet, and its scraper.
		k.rod("dark", v3(-0.66, 1.02, z + signf(z) * 0.50), v3(0.66, 1.02, z + signf(z) * 0.50), 0.02, 8)
		k.box("dark", v3(-0.66, 0.60, z - signf(z) * 0.56), v3(0.66, 0.74, z - signf(z) * 0.53), 0.0)
	k.box("dark", v3(-0.66, 0.42, -0.62), v3(0.66, 0.92, 0.62), 0.02)
	k.box(m, v3(-0.72, 0.60, -0.55), v3(0.72, 0.95, 0.55), 0.02)
	# Platform, seat, console, roof on four posts.
	k.box("charcoal", v3(-0.78, 0.94, -0.60), v3(0.78, 1.0, 0.66), 0.006)
	k.box("cushion", v3(-0.24, 1.18, 0.16), v3(0.24, 1.28, 0.58), 0.04)
	k.box("cushion", v3(-0.24, 1.28, 0.52), v3(0.24, 1.74, 0.62), 0.04)
	k.box("dark", v3(-0.14, 1.0, 0.24), v3(0.14, 1.18, 0.50), 0.01)
	k.hull("charcoal", v3(-0.30, 1.0, -0.56), v3(0.30, 1.56, -0.30), 0.10, 0.02, 0.03)
	k.rod("dark", v3(0, 1.50, -0.36), v3(0, 1.62, -0.24), 0.02, 8)
	k.lathe("dark", v3(0, 1.62, -0.24), v3(0, 1.75, -0.11), [[0.15, 0.0], [0.17, 0.01], [0.15, 0.022]], 20)
	for q: Array in [[-0.70, -0.56], [0.70, -0.56], [-0.70, 0.66], [0.70, 0.66]]:
		k.bar("dark", v3(q[0], 1.0, q[1]), v3(q[0], 2.55, q[1]), 0.05, 0.05)
	k.hull(m, v3(-0.82, 2.54, -0.80), v3(0.82, 2.64, 0.86), 0.05, 0.05, 0.05)
	k.turn("sheet_orange", v3(0.5, 2.64, 0.6), [[0.0, 0.0], [0.07, 0.0], [0.06, 0.12], [0.0, 0.14]], 12)
	for s: float in [-1.0, 1.0]:
		k.box("v:head", v3(s * 0.55 - 0.09, 1.10, -1.885), v3(s * 0.55 + 0.09, 1.20, -1.80), 0.01)
		k.box("v:tail", v3(s * 0.55 - 0.07, 1.10, 1.80), v3(s * 0.55 + 0.07, 1.18, 1.885), 0.01)
		k.box("ink", v3(s * 0.79 - 0.012, 1.06, 0.85), v3(s * 0.79 - 0.005, 1.16, 1.7), 0.0)


## An asphalt paver on tracks: hopper at -z, screed at +z.
static func _paver(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "yard_yellow")
	k.track(-0.88, 1.60, 0.70, 0.36)
	k.track(0.88, 1.60, 0.70, 0.36)
	# The hopper: two wings that lean out, a floor with its slats, rollers that push the truck.
	for s: float in [-1.0, 1.0]:
		k.quad(m, v3(s * 0.62, 0.62, -3.05), v3(s * 0.62, 0.62, -1.25), v3(s * 1.55, 1.30, -1.25), v3(s * 1.55, 1.30, -3.05), v3(-s * 0.6, 0.8, 0))
		k.quad("rusty", v3(s * 0.62, 0.63, -3.04), v3(s * 0.62, 0.63, -1.26), v3(s * 1.53, 1.295, -1.26), v3(s * 1.53, 1.295, -3.04), v3(-s * 0.6, 0.8, 0))
		k.quad(m, v3(s * 0.64, 0.59, -3.05), v3(s * 0.64, 0.59, -1.25), v3(s * 1.57, 1.27, -1.25), v3(s * 1.57, 1.27, -3.05), v3(s * 0.6, -0.8, 0))
		k.box(m, v3(s * 1.55 - 0.05, 1.26, -3.08), v3(s * 1.55 + 0.05, 1.40, -1.22), 0.008)
		k.box("millings", v3(s * 0.30 - 0.28, 0.64, -3.0), v3(s * 0.30 + 0.28, 0.67, -1.2), 0.0)
		k.rod("worn", v3(s * 0.25, 0.48, -3.30), v3(s * 1.0, 0.48, -3.30), 0.09, 14)
		k.rod("dark", v3(s * 0.8, 0.66, -2.2), v3(s * 1.30, 1.02, -2.2), 0.05, 10)
	k.box("rusty", v3(-0.64, 0.56, -3.10), v3(0.64, 0.64, -1.20), 0.0)
	k.box("dark", v3(-1.0, 0.36, -3.24), v3(1.0, 0.60, -3.05), 0.01)
	for i in 10:
		k.box("worn", v3(-0.60, 0.66, -2.98 + i * 0.18), v3(0.60, 0.685, -2.95 + i * 0.18), 0.0)
	k.stamp(Stock.piece("heap:0.75:0.6:0.35:millings"), Transform3D(Basis(), v3(0, 0.66, -1.75)))
	# The body with its engine, the driver's platform and roof.
	k.hull(m, v3(-1.02, 0.62, -1.22), v3(1.02, 1.55, 1.10), 0.06, 0.0, 0.05)
	k.box("dark", v3(-0.85, 1.53, -0.95), v3(0.10, 1.60, -0.05), 0.01)
	for i in 8:
		k.box("dark", v3(-1.018, 0.95 + i * 0.055, -0.95), v3(-1.0, 0.98 + i * 0.055, -0.15), 0.0)
		k.box("dark", v3(1.0, 0.95 + i * 0.055, -0.95), v3(1.018, 0.98 + i * 0.055, -0.15), 0.0)
	k.rod("rusty", v3(-0.6, 1.55, -0.7), v3(-0.6, 2.55, -0.7), 0.05, 12)
	k.box("charcoal", v3(-1.15, 1.54, 0.15), v3(1.15, 1.60, 1.35), 0.006)
	for s: float in [-1.0, 1.0]:
		k.box("cushion", v3(s * 0.80 - 0.22, 1.84, 0.62), v3(s * 0.80 + 0.22, 1.94, 1.02), 0.04)
		k.box("cushion", v3(s * 0.80 - 0.22, 1.94, 0.96), v3(s * 0.80 + 0.22, 2.38, 1.05), 0.04)
		k.box("dark", v3(s * 0.80 - 0.10, 1.60, 0.70), v3(s * 0.80 + 0.10, 1.84, 0.94), 0.0)
		for z: float in [0.18, 1.30]:
			k.bar("dark", v3(s * 1.05, 1.58, z), v3(s * 1.05, 3.02, z), 0.05, 0.05)
	k.hull("charcoal", v3(-0.60, 1.60, 0.20), v3(0.60, 2.12, 0.44), 0.02, 0.10, 0.03)
	k.box("lcd", v3(-0.20, 1.98, 0.37), v3(0.10, 2.08, 0.40), 0.0)
	k.hull(m, v3(-1.25, 3.0, 0.0), v3(1.25, 3.10, 1.50), 0.05, 0.05, 0.05)
	# Arms back to the screed; the auger before it; its walkway.
	for s: float in [-1.0, 1.0]:
		k.bar(m, v3(s * 1.22, 0.78, -0.55), v3(s * 1.22, 0.55, 2.05), 0.09, 0.20)
		k.rod("worn", v3(s * 1.12, 0.65, 1.55), v3(s * 1.12, 1.35, 1.0), 0.035, 10)
		k.box(m, v3(s * 1.42, 0.02, 1.75), v3(s * 1.50, 0.62, 2.55), 0.008)
	k.rod("dark", v3(-1.3, 0.34, 1.66), v3(1.3, 0.34, 1.66), 0.05, 10)
	for i in 26:
		var x := -1.25 + i * 0.1
		var o := Vector2.from_angle(i * 0.8 * (1.0 if x < 0.0 else -1.0)) * 0.17
		k.bar("rusty", v3(x, 0.34, 1.66), v3(x + 0.03, 0.34 + o.x, 1.66 + o.y), 0.12, 0.02)
	k.box("yard_grey", v3(-1.40, 0.03, 1.85), v3(1.40, 0.42, 2.30), 0.02)
	k.box("dark", v3(-1.42, 0.0, 1.85), v3(1.42, 0.035, 2.34), 0.0)
	k.box("worn", v3(-1.42, 0.40, 2.28), v3(1.42, 0.44, 2.72), 0.006)
	k.pipe("yard_yellow", [v3(-1.40, 0.44, 2.66), v3(-1.40, 1.35, 2.62), v3(1.40, 1.35, 2.62), v3(1.40, 0.44, 2.66)], 0.02, 8)


## A plate that shakes, for small patches.
static func _plate(k: StockKit, a: PackedStringArray) -> void:
	k.hull("rusty", v3(-0.24, 0.0, -0.32), v3(0.24, 0.06, 0.32), -0.04, -0.04, 0.0)
	k.box(word(a, 1, "yard_yellow"), v3(-0.16, 0.08, -0.12), v3(0.16, 0.26, 0.22), 0.03)
	k.box("dark", v3(-0.17, 0.26, -0.14), v3(0.17, 0.54, 0.18), 0.03)
	k.turn("collar", v3(0.0, 0.54, 0.02), [[0.0, 0.0], [0.12, 0.0], [0.11, 0.08], [0.0, 0.09]], 14)
	for s: float in [-1.0, 1.0]:
		k.pipe("dark", [v3(s * 0.18, 0.12, 0.20), v3(s * 0.20, 0.45, 0.45), v3(s * 0.20, 0.95, 0.85)], 0.014, 6)
	k.rod("dark", v3(-0.20, 0.95, 0.85), v3(0.20, 0.95, 0.85), 0.016, 6)


## Lutes, rakes and shovels in a rack on a wall: width. The back is at z = 0.
static func _lutes(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.4)
	for y: float in [0.55, 1.35]:
		k.box("wood_grey", v3(-w / 2, y, -0.03), v3(w / 2, y + 0.09, 0), 0.004)
	var n := int(w / 0.28)
	for i in n:
		var x := -w / 2 + (i + 0.5) * w / n
		k.rod("oak" if i % 3 else "worn", v3(x, 0.12, -0.10), v3(x, 1.78, -0.07), 0.015, 7)
		match i % 3:
			0: k.box("worn", v3(x - 0.12 - 0.15 * (i % 2), 1.76, -0.10), v3(x + 0.12 + 0.15 * (i % 2), 1.86, -0.085), 0.003)
			1:
				k.box("blade", v3(x - 0.12, 1.74, -0.09), v3(x + 0.12, 2.02, -0.075), 0.01)
			2:
				k.box("blade", v3(x - 0.17, 1.76, -0.09), v3(x + 0.17, 1.79, -0.07), 0.002)
				for j in 11:
					k.box("blade", v3(x - 0.165 + j * 0.032, 1.79, -0.086), v3(x - 0.157 + j * 0.032, 1.87, -0.074), 0.0)


## A tank on a trailer that sprays tack coat.
static func _tack(k: StockKit, _a: PackedStringArray) -> void:
	for s: float in [-1.0, 1.0]:
		k.box("dark", v3(s * 0.55 - 0.04, 0.44, -1.2), v3(s * 0.55 + 0.04, 0.56, 1.5), 0.004)
		k.bar("dark", v3(s * 0.55, 0.50, -1.2), v3(0, 0.50, -2.2), 0.08, 0.10)
		k.wheel(v3(s * 0.88, 0.34, 0.3), 0.34, 0.20, "body_alu")
		k.box("dark", v3(s * 0.88 - 0.14, 0.72, -0.12), v3(s * 0.88 + 0.14, 0.75, 0.72), 0.006)
	k.rod("dark", v3(0, 0.1, -2.05), v3(0, 0.55, -2.05), 0.03, 8)
	k.lathe("yard_grey", v3(0, 1.10, -1.05), v3(0, 1.10, 9), [[0.0, 0.0], [0.35, 0.03], [0.52, 0.12], [0.52, 2.0], [0.35, 2.09], [0.0, 2.12]], 26)
	k.turn("yard_grey", v3(0, 1.60, 0.0), [[0.20, 0.0], [0.20, 0.10], [0.0, 0.12]], 16)
	for z: float in [-0.7, 0.8]:
		k.box("dark", v3(-0.55, 0.55, z - 0.05), v3(0.55, 0.85, z + 0.05), 0.0)
	k.rod("ink", v3(-0.9, 0.42, 1.62), v3(0.9, 0.42, 1.62), 0.025, 8)
	for i in 8:
		k.rod("bronze", v3(-0.84 + i * 0.24, 0.36, 1.62), v3(-0.84 + i * 0.24, 0.42, 1.62), 0.012, 6)
	k.box("ink", v3(-0.35, 0.70, 1.02), v3(0.30, 1.30, 1.075), 0.02)
	k.box("yard_red", v3(-0.28, 0.56, 1.10), v3(0.28, 0.98, 1.5), 0.02)


## A walk-behind saw for pavement.
static func _saw(k: StockKit, _a: PackedStringArray) -> void:
	k.hull("yard_orange", v3(-0.28, 0.24, -0.50), v3(0.28, 0.66, 0.42), 0.10, 0.04, 0.03)
	k.box("dark", v3(-0.20, 0.64, -0.28), v3(0.20, 0.90, 0.20), 0.03)
	k.lathe("yard_orange", v3(0.30, 0.34, -0.42), v3(1, 0.34, -0.42), [[0.0, 0.0], [0.33, 0.0], [0.33, 0.05], [0.0, 0.05]], 24)
	k.lathe("worn", v3(0.322, 0.27, -0.42), v3(1, 0.27, -0.42), [[0.0, 0.0], [0.26, 0.0], [0.26, 0.004], [0.0, 0.004]], 28)
	for s: float in [-1.0, 1.0]:
		k.rod("tyre", v3(s * 0.24, 0.10, 0.30), v3(s * 0.31, 0.10, 0.30), 0.10, 14)
		k.rod("tyre", v3(s * 0.16, 0.08, -0.36), v3(s * 0.21, 0.08, -0.36), 0.08, 14)
		k.pipe("dark", [v3(s * 0.20, 0.55, 0.40), v3(s * 0.20, 0.98, 1.0)], 0.016, 6)
	k.rod("dark", v3(-0.20, 0.98, 1.0), v3(0.20, 0.98, 1.0), 0.018, 6)


static func _gas_bottles(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 3))
	k.box("yard_grey", v3(-n * 0.14, 0.0, -0.18), v3(n * 0.14, 0.03, 0.18), 0.003)
	for i in n:
		var x := (i - (n - 1) / 2.0) * 0.27
		k.turn(["yard_green", "yard_red", "yard_grey"][i % 3], v3(x, 0.03, 0), [[0.0, 0.0], [0.115, 0.0], [0.115, 1.12], [0.09, 1.22], [0.04, 1.27], [0.04, 1.40], [0.0, 1.42]], 16)
	k.rod("worn", v3(-n * 0.14, 0.85, -0.13), v3(n * 0.14, 0.85, -0.13), 0.008, 6)
	k.box("yard_grey", v3(-n * 0.14, 0.0, 0.14), v3(n * 0.14, 1.15, 0.17), 0.002)


# ---------------------------------------------------------------- cell

## Panel antennas standing in a frame of timber: how many, how high.
static func _panels(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 5))
	var h := num(a, 2, 2.0)
	for z: float in [-0.22, 0.22]:
		k.box("wood", v3(-n * 0.21 - 0.1, 0, z - 0.05), v3(n * 0.21 + 0.1, 0.10, z + 0.05), 0.003)
	k.box("wood", v3(-n * 0.21 - 0.1, h * 0.55, 0.16), v3(n * 0.21 + 0.1, h * 0.55 + 0.10, 0.20), 0.003)
	for s: float in [-1.0, 1.0]:
		k.box("wood", v3(s * (n * 0.21 + 0.05) - 0.045, 0.1, 0.16), v3(s * (n * 0.21 + 0.05) + 0.045, h * 0.6, 0.20), 0.003)
		k.bar("wood", v3(s * (n * 0.21 + 0.05), 0.08, -0.22), v3(s * (n * 0.21 + 0.05), h * 0.55, 0.18), 0.05, 0.09)
	for i in n:
		var x := (i - (n - 1) / 2.0) * 0.42
		var t := h * (1.0 if i % 3 else 0.78)
		k.box("ivory" if i % 2 else "collar", v3(x - 0.16, 0.10, -0.03), v3(x + 0.16, 0.10 + t, 0.10), 0.035)
		k.box("body_alu", v3(x - 0.11, 0.14, 0.10), v3(x + 0.11, 0.06 + t, 0.125), 0.004)
		for y: float in [0.45, t - 0.25]:
			k.box("galv", v3(x - 0.06, y, 0.12), v3(x + 0.06, y + 0.09, 0.17), 0.004)
		k.box("dark", v3(x - 0.13, 0.092, 0.0), v3(x + 0.13, 0.102, 0.08), 0.0)
		k.box("sheet_white", v3(x - 0.07, 0.3, -0.032), v3(x + 0.05, 0.36, -0.029), 0.0)


## Radio units with their fins, in a row: how many.
static func _radios(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 4))
	for i in n:
		var x := (i - (n - 1) / 2.0) * 0.42
		var h: float = [0.52, 0.42, 0.60][i % 3]
		k.box("body_alu", v3(x - 0.16, 0.02, -0.07), v3(x + 0.16, h, 0.06), 0.015)
		for j in 11:
			k.box("body_alu", v3(x - 0.15 + j * 0.029, 0.05, 0.06), v3(x - 0.142 + j * 0.029, h - 0.03, 0.13), 0.0)
		k.pipe("dark", [v3(x - 0.07, h, 0), v3(x - 0.07, h + 0.06, 0), v3(x + 0.07, h + 0.06, 0), v3(x + 0.07, h, 0)], 0.009, 6)
		for j in 4:
			k.rod("worn", v3(x - 0.10 + j * 0.065, -0.0, 0), v3(x - 0.10 + j * 0.065, 0.03, 0), 0.015, 8)
		k.box("sheet_white", v3(x - 0.08, h * 0.55, -0.073), v3(x + 0.04, h * 0.55 + 0.05, -0.069), 0.0)
		k.box("led_green", v3(x + 0.10, h * 0.80, -0.073), v3(x + 0.108, h * 0.80 + 0.008, -0.069), 0.0)


## An outdoor cabinet for a cell site, with its cooling on the door: width, height, depth.
static func _outdoor_cabinet(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 0.8) / 2
	var h := num(a, 2, 1.8)
	var d := num(a, 3, 0.8) / 2
	k.box("dark", v3(-w, 0.0, -d), v3(w, 0.10, d), 0.004)
	k.box("ivory", v3(-w, 0.10, -d), v3(w, h, d), 0.012)
	k.hull("ivory", v3(-w - 0.03, h, -d - 0.05), v3(w + 0.03, h + 0.07, d + 0.03), 0.03, 0.03, 0.03)
	k.box("ivory", v3(-w + 0.02, 0.13, -d - 0.025), v3(w - 0.02, h - 0.03, -d), 0.008)
	k.box("ivory", v3(-w + 0.10, h * 0.36, -d - 0.16), v3(w - 0.10, h * 0.86, -d - 0.02), 0.015)
	for i in 10:
		k.box("dark", v3(-w + 0.15, h * 0.40 + i * 0.075 * h / 1.8, -d - 0.163), v3(w - 0.15, h * 0.40 + i * 0.075 * h / 1.8 + 0.03, -d - 0.155), 0.0)
	k.box("worn", v3(w - 0.09, h * 0.48, -d - 0.055), v3(w - 0.05, h * 0.62, -d - 0.02), 0.004)
	k.box("sheet_yellow", v3(-w + 0.12, 0.30, -d - 0.029), v3(-w + 0.24, 0.42, -d - 0.024), 0.0)


## A trailer that carries one great reel of cable, and pays it out.
static func _reel_trailer(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "yard_yellow")
	for s: float in [-1.0, 1.0]:
		k.box(m, v3(s * 0.78 - 0.05, 0.42, -1.3), v3(s * 0.78 + 0.05, 0.58, 1.5), 0.008)
		k.bar(m, v3(s * 0.78, 0.50, -1.28), v3(0, 0.50, -2.35), 0.10, 0.14)
		k.wheel(v3(s * 1.02, 0.36, 0.35), 0.36, 0.22, "body_alu")
		k.box(m, v3(s * 1.02 - 0.14, 0.76, -0.12), v3(s * 1.02 + 0.14, 0.79, 0.82), 0.006)
		k.bar(m, v3(s * 0.78, 0.55, -0.35), v3(s * 0.78, 1.18, 0.10), 0.09, 0.09)
		k.bar(m, v3(s * 0.78, 0.55, 0.62), v3(s * 0.78, 1.18, 0.16), 0.09, 0.09)
		k.box("v:tail", v3(s * 0.72 - 0.08, 0.44, 1.50), v3(s * 0.72 + 0.08, 0.54, 1.53), 0.004)
	k.box(m, v3(-0.78, 0.44, 1.38), v3(0.78, 0.56, 1.50), 0.006)
	k.rod("worn", v3(-0.88, 1.18, 0.13), v3(0.88, 1.18, 0.13), 0.035, 12)
	k.stamp(Stock.piece("reel:0.86:1.1:0.85:jacket"), Transform3D(Basis(), v3(0, 0.32, 0.13)))
	k.rod("dark", v3(0, 0.08, -2.12), v3(0, 0.58, -2.12), 0.03, 8)
	k.box("dark", v3(-0.09, 0.03, -2.2), v3(0.09, 0.08, -2.04), 0.004)
	k.pipe("jacket", [v3(0.1, 1.95, 0.3), v3(0.12, 1.75, 0.95), v3(0.14, 0.95, 1.35), v3(0.12, 0.30, 1.85), v3(0.05, 0.03, 2.2)], 0.022, 8)


## Harnesses, hard hats and ropes on hooks: how many. The back is at z = 0.
static func _harnesses(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 4))
	k.box("wood", v3(-n * 0.24, 1.10, -0.025), v3(n * 0.24, 1.22, 0), 0.004)
	for i in n:
		var x := (i - (n - 1) / 2.0) * 0.46
		k.rod("worn", v3(x, 1.17, -0.02), v3(x, 1.19, -0.10), 0.007, 6)
		var m: String = ["yard_red", "cone", "sheet_yellow", "pvc_blue"][i % 4]
		for s: float in [-1.0, 1.0]:
			k.pipe(m, [v3(x, 1.17, -0.08), v3(x + s * 0.12, 0.98, -0.07), v3(x + s * 0.11, 0.62, -0.06), v3(x + s * 0.13, 0.34, -0.07), v3(x + s * 0.03, 0.22, -0.08), v3(x + s * 0.02, 0.45, -0.06)], 0.014, 6)
		k.pipe("cushion", [v3(x - 0.14, 0.60, -0.06), v3(x, 0.57, -0.10), v3(x + 0.14, 0.60, -0.06)], 0.030, 8)
		k.lathe("worn", v3(x, 0.72, -0.085), v3(x, 0.72, -1), [[0.018, 0.0], [0.028, 0.0], [0.028, 0.006], [0.018, 0.006]], 10)
		k.pipe("ivory", [v3(x + 0.05, 1.17, -0.10), v3(x + 0.10, 0.80, -0.11), v3(x + 0.05, 0.42, -0.12), v3(x - 0.02, 0.80, -0.11), v3(x + 0.03, 1.16, -0.10)], 0.008, 5)
		k.turn(["collar", "safety", "pvc_blue"][i % 3], v3(x, 1.27, -0.14), [[0.145, 0.0], [0.13, 0.012], [0.115, 0.02], [0.105, 0.085], [0.05, 0.13], [0.0, 0.138]], 16)
	k.box("wood", v3(-n * 0.24, 1.245, -0.28), v3(n * 0.24, 1.27, 0), 0.003)


## A length of a lattice mast lying on timber: length.
static func _mast_section(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 6.0) / 2
	for x: float in [-l * 0.6, l * 0.6]:
		k.box("wood_grey", v3(x - 0.06, 0, -0.45), v3(x + 0.06, 0.12, 0.45), 0.003)
	var q := [Vector2(0.15, -0.36), Vector2(0.15, 0.36), Vector2(0.78, 0.0)]
	for i in 3:
		var p: Vector2 = q[i]
		var o: Vector2 = q[(i + 1) % 3]
		k.rod("zinc", v3(-l, p.x, p.y), v3(l, p.x, p.y), 0.032, 10)
		for s: float in [-1.0, 1.0]:
			k.lathe("galv", v3(s * l, p.x, p.y), v3(s * 99, p.x, p.y), [[0.0, 0.0], [0.075, 0.0], [0.075, 0.018], [0.0, 0.018]], 12)
		var n := int(l * 2 / 0.75)
		for j in n:
			var x0 := -l + 0.1 + (l * 2 - 0.2) * j / n
			var x1 := -l + 0.1 + (l * 2 - 0.2) * (j + 1) / n
			k.rod("galv", v3(x0, p.x if j % 2 else o.x, p.y if j % 2 else o.y), v3(x1, o.x if j % 2 else p.x, o.y if j % 2 else p.y), 0.012, 6)


## A bench rack where a site's equipment is set up before it goes out.
static func _test_rack(k: StockKit, a: PackedStringArray) -> void:
	k.stamp(Stock.piece("radio_rack:%s" % word(a, 1, "1.9")))


static func _tarp_stack(k: StockKit, _a: PackedStringArray) -> void:
	k.box("tarp", v3(-0.6, 0.0, -0.45), v3(0.6, 0.55, 0.45), 0.10)
	k.pipe("ivory", [v3(-0.3, 0.0, -0.46), v3(-0.3, 0.56, -0.40), v3(-0.3, 0.56, 0.40), v3(-0.3, 0.0, 0.46)], 0.008, 5)


## A power broom on two wheels.
static func _sweeper_broom(k: StockKit, _a: PackedStringArray) -> void:
	k.lathe("dark", v3(-0.75, 0.32, 0), v3(9, 0.32, 0), [[0.0, 0.0], [0.30, 0.0], [0.32, 0.05], [0.32, 1.45], [0.30, 1.5], [0.0, 1.5]], 22)
	k.bar("yard_yellow", v3(-0.78, 0.68, 0.0), v3(0.78, 0.68, 0.0), 0.75, 0.05)
	for s: float in [-1.0, 1.0]:
		k.box("yard_yellow", v3(s * 0.80 - 0.02, 0.22, -0.32), v3(s * 0.80 + 0.02, 0.70, 0.32), 0.006)
	k.bar("yard_yellow", v3(0, 0.62, 0.3), v3(0, 0.52, 1.5), 0.12, 0.12)
	k.box("dark", v3(-0.24, 0.70, 0.05), v3(0.24, 1.05, 0.45), 0.03)
