class_name Stock
extends RefCounted
## What is kept in shops and yards, as pieces: metres, standing on the ground at the origin, front to -Z. A name
## may carry its options after colons: "head:arrow3:black:border:tunnel".


static func piece(name: String) -> StockKit:
	var a := name.split(":")
	var home: GDScript = StockTrades if a[0] in StockTrades.MINE else HighWalls if a[0] in HighWalls.MINE else Stock
	return StockKit.piece(name, func(k: StockKit) -> void: Callable(home, "_" + a[0]).call(k, a))


static func v3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func num(a: PackedStringArray, i: int, other: float) -> float:
	return float(a[i]) if a.size() > i else other


static func word(a: PackedStringArray, i: int, other: String) -> String:
	return a[i] if a.size() > i else other


# ---------------------------------------------------------------- the work zone

static func _cone_at(k: StockKit, y: float, collars := true) -> void:
	var r := func(h: float) -> float: return 0.140 - 0.115 * (h - 0.04) / 0.67
	k.turn("cone", v3(0, y, 0), [[r.call(0.04) + 0.012, 0.04], [r.call(0.08), 0.08], [r.call(0.34), 0.34]], 20)
	for q: Array in [["collar" if collars else "cone", 0.34, 0.44], ["cone", 0.44, 0.50], ["collar" if collars else "cone", 0.50, 0.65], ["cone", 0.65, 0.71]]:
		var fat := 0.002 if q[0] == "collar" else 0.0
		k.turn(q[0], v3(0, y, 0), [[r.call(q[1]) + fat, q[1]], [r.call(q[2]) + fat, q[2]]], 20)
	k.turn("cone", v3(0, y, 0), [[0.025, 0.71], [0.016, 0.715], [0.014, 0.69]], 20)


static func _cone(k: StockKit, _a: PackedStringArray) -> void:
	k.box("rubber", v3(-0.185, 0, -0.185), v3(0.185, 0.045, 0.185), 0.012)
	_cone_at(k, 0.0)


## Cones one in another: only their skirts and the top one show.
static func _cones(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 8))
	for i in n:
		var y := i * 0.055
		var keep := k.at
		k.at = Transform3D(Basis(Vector3.UP, k.rng.randf_range(-0.10, 0.10)), v3(k.rng.randf_range(-0.006, 0.006), y, k.rng.randf_range(-0.006, 0.006)))
		k.box("rubber", v3(-0.185, 0, -0.185), v3(0.185, 0.045, 0.185), 0.012)
		if i == n - 1:
			_cone_at(k, 0.0)
		else:
			k.turn("cone", Vector3.ZERO, [[0.152, 0.04], [0.133, 0.075]], 16)
		k.at = keep


static func _barrel(k: StockKit, _a: PackedStringArray) -> void:
	k.turn("rubber", Vector3.ZERO, [[0.0, 0.0], [0.34, 0.0], [0.345, 0.05], [0.30, 0.085], [0.24, 0.09]], 20)
	var y := 0.05
	var r := 0.250
	for i in 5:
		var h := 0.17 if i else 0.16
		k.turn("collar" if i % 2 else "cone", Vector3.ZERO, [[r, y], [r - 0.004, y + h - 0.012], [r - 0.014, y + h]], 22)
		y += h
		r -= 0.012
	k.turn("cone", Vector3.ZERO, [[r, y - 0.001], [r - 0.02, y + 0.03], [0.0, y + 0.035]], 22)
	k.box("cone", v3(-0.09, y + 0.02, -0.022), v3(0.09, y + 0.11, 0.022), 0.014)
	k.box("dark", v3(-0.055, y + 0.045, -0.0235), v3(0.055, y + 0.085, 0.0235), 0.0)


## A stack of barrels, their tyres off, one in another.
static func _barrels(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 5))
	for i in n:
		k.turn("cone", v3(0, i * 0.17, 0), [[0.0, 0.0], [0.250, 0.0], [0.254, 0.02], [0.246, 0.15], [0.238, 0.17]], 22)
	k.at = k.at * Transform3D(Basis.IDENTITY, v3(0, (n - 1) * 0.17 - 0.05, 0))
	var y := 0.05
	var r := 0.250
	for i in 5:
		k.turn("collar" if i % 2 else "cone", Vector3.ZERO, [[r, y], [r - 0.004, y + 0.158], [r - 0.014, y + 0.17]], 22)
		y += 0.17
		r -= 0.012
	k.turn("cone", Vector3.ZERO, [[r, y - 0.001], [r - 0.02, y + 0.03], [0.0, y + 0.035]], 22)
	k.box("cone", v3(-0.09, y + 0.02, -0.022), v3(0.09, y + 0.11, 0.022), 0.014)


## A board with the slanted stripes of a barricade.
static func _stripes(k: StockKit, x0: float, x1: float, y0: float, h: float, z: float, left := false) -> void:
	k.box("sheet_white", v3(x0, y0, z), v3(x1, y0 + h, z + 0.02), 0.002)
	var x := x0
	while x < x1:
		var a := clampf(x, x0, x1)
		var b := clampf(x + 0.15, x0, x1)
		var c := clampf(x + 0.15 + h, x0, x1)
		var d := clampf(x + h, x0, x1)
		if left:
			k.quad("sheet_orange", v3(d, y0, z - 0.0015), v3(c, y0, z - 0.0015), v3(b, y0 + h, z - 0.0015), v3(a, y0 + h, z - 0.0015), Vector3.FORWARD)
		else:
			k.quad("sheet_orange", v3(a, y0, z - 0.0015), v3(b, y0, z - 0.0015), v3(c, y0 + h, z - 0.0015), v3(d, y0 + h, z - 0.0015), Vector3.FORWARD)
		x += 0.30


static func _barricade(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.8) / 2.0
	for s: float in [-1.0, 1.0]:
		var x := s * (w - 0.18)
		k.box("galv", v3(x - 0.025, 0, -0.65), v3(x + 0.025, 0.05, 0.65), 0.004)
		k.box("galv", v3(x - 0.022, 0.05, 0.0), v3(x + 0.022, 1.58, 0.044), 0.004)
	for i in 3:
		_stripes(k, -w, w, 0.42 + i * 0.50, 0.20, -0.02)


## Folding barricades leaning in a row.
static func _aframes(k: StockKit, a: PackedStringArray) -> void:
	for i in int(num(a, 1, 6)):
		k.at = Transform3D(Basis(Vector3.RIGHT, -0.10), v3(k.rng.randf_range(-0.02, 0.02), 0.0, i * 0.075))
		for s: float in [-0.28, 0.28]:
			k.box("yard_white", v3(s - 0.022, 0, 0.022), v3(s + 0.022, 1.08, 0.045), 0.002)
		_stripes(k, -0.31, 0.31, 0.76, 0.30, 0.0)
		_stripes(k, -0.31, 0.31, 0.26, 0.20, 0.0)
	k.at = Transform3D.IDENTITY


static func _jersey(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 3.0) / 2.0
	var mat := word(a, 2, "precast")
	var side := [[0.30, 0.0], [0.30, 0.07], [0.18, 0.33], [0.10, 0.80], [0.0, 0.80]]
	for i in side.size() - 1:
		for s: float in [-1.0, 1.0]:
			var p := v3(0, side[i][1], s * side[i][0])
			var q := v3(0, side[i + 1][1], s * side[i + 1][0])
			var nn := v3(0, absf(side[i][0] - side[i + 1][0]), s * (side[i + 1][1] - side[i][1]) + s * 0.001).normalized()
			k.quad(mat, p + v3(-l, 0, 0), p + v3(l, 0, 0), q + v3(l, 0, 0), q + v3(-l, 0, 0), nn)
			for e: float in [-l, l]:
				k.quad(mat, v3(e, p.y, 0), v3(e, p.y, p.z), v3(e, q.y, q.z), v3(e, q.y, 0), v3(signf(e), 0, 0))
	for e: float in [-l - 0.03, l + 0.03]:
		for y: float in [0.25, 0.62]:
			k.rod("rusty", v3(e, y, -0.05), v3(e, y, 0.05), 0.012, 6)


# ---------------------------------------------------------------- signs

static func _diamond(s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var h := s * 0.7071
	var r := 0.04 * s / 0.76
	for i in 4:
		var c := Vector2.from_angle(i * PI / 2.0)
		var t := c.orthogonal()
		out.append(c * (h - r) + t * r)
		out.append(c * h)
		out.append(c * (h - r) - t * r)
	return out


static func _rect(w: float, h: float, r := 0.03) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Array in [[1, 1, 0], [-1, 1, 1], [-1, -1, 2], [1, -1, 3]]:
		for j in 4:
			var a: float = (q[2] + j / 3.0) * PI / 2.0
			out.append(Vector2(q[0] * (w / 2 - r) + cos(a) * r, q[1] * (h / 2 - r) + sin(a) * r))
	return out


static func _round(r: float, n: int, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(Vector2.from_angle(TAU * i / n + turn) * r)
	return out


static func _arrow(s: float, turned: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Vector2 in [Vector2(-0.12, -0.8), Vector2(0.12, -0.8), Vector2(0.12, 0.2), Vector2(0.42, 0.2), Vector2(0, 0.85), Vector2(-0.42, 0.2), Vector2(-0.12, 0.2)]:
		out.append(q.rotated(turned) * s)
	return out


## A sign's plate, its middle at the origin: stop, yield, speed, warn, ahead, crew, lane, oneway, nopark, detour, keep, dead, ped.
static func _sign(k: StockKit, a: PackedStringArray) -> void:
	var kind := word(a, 1, "stop")
	var z := -0.003
	match kind:
		"stop":
			k.sheet("sheet_white", "body_alu", _round(0.41, 8, PI / 8), 0.0)
			k.flat("sheet_red", _round(0.385, 8, PI / 8), z)
			k.text("sheet_white", "STOP", 0.25, v3(0, 0, z * 1.6), 0.62)
		"yield":
			var t := PackedVector2Array([Vector2(-0.45, 0.30), Vector2(-0.41, 0.36), Vector2(0.41, 0.36), Vector2(0.45, 0.30), Vector2(0.03, -0.42), Vector2(-0.03, -0.42)])
			k.sheet("sheet_red", "body_alu", t, 0.0)
			var u := PackedVector2Array()
			for q in t:
				u.append((q - Vector2(0, 0.10)) * 0.52 + Vector2(0, 0.11))
			k.flat("sheet_white", u, z)
			k.text("sheet_red", "YIELD", 0.075, v3(0, 0.18, z * 1.6), 0.30)
		"speed":
			k.sheet("sheet_white", "body_alu", _rect(0.61, 0.76), 0.0)
			k.text("ink", "SPEED", 0.10, v3(0, 0.27, z), 0.5)
			k.text("ink", "LIMIT", 0.10, v3(0, 0.13, z), 0.5)
			k.text("ink", word(a, 2, "30"), 0.25, v3(0, -0.14, z), 0.46)
		"warn", "ahead", "crew":
			var paint := "sheet_yellow" if kind == "warn" else "sheet_orange"
			var s := 0.76 if kind == "warn" else 0.91
			k.sheet("ink", "body_alu", _diamond(s), 0.0)
			k.flat(paint, _diamond(s - 0.035), z)
			if kind == "warn":
				# The three lights of a signal ahead.
				k.flat("ink", _rect(0.17, 0.42, 0.05), z * 1.6)
				for i in 3:
					k.flat(["sheet_red", "sheet_yellow", "sheet_green"][i], _circle(0.056, 0.0, 0.13 - i * 0.13), z * 2.2)
			else:
				var words := (["ROAD", "WORK", "AHEAD"] if kind == "ahead" else ["UTILITY", "WORK", "AHEAD"])
				for i in 3:
					k.text("ink", words[i], 0.125, v3(0, 0.19 - i * 0.19, z * 1.6), 0.62 if i == 1 else 0.48)
		"lane":
			k.sheet("sheet_white", "body_alu", _rect(0.76, 0.91), 0.0)
			k.flat("ink", _shift(_arrow(0.30, PI / 2.0), Vector2(0.0, 0.18)), z)
			k.text("ink", "ONLY", 0.19, v3(0, -0.25, z), 0.6)
		"oneway":
			k.sheet("ink", "body_alu", _rect(0.91, 0.30), 0.0)
			var t := PackedVector2Array([Vector2(0.42, 0.075), Vector2(-0.22, 0.075), Vector2(-0.22, 0.125), Vector2(-0.42, 0.0), Vector2(-0.22, -0.125), Vector2(-0.22, -0.075), Vector2(0.42, -0.075)])
			k.flat("sheet_white", t, z)
			k.text("ink", "ONE WAY", 0.085, v3(0.06, 0, z * 1.6), 0.52)
		"nopark":
			k.sheet("sheet_white", "body_alu", _rect(0.305, 0.455), 0.0)
			for i in 3:
				k.text("sheet_red", ["NO", "PARKING", "ANY TIME"][i], [0.075, 0.055, 0.045][i], v3(0, 0.14 - i * 0.095, z), 0.25)
			k.flat("sheet_red", _shift(_arrow(0.10, PI / 2.0), Vector2(0, -0.15)), z)
		"detour":
			k.sheet("sheet_orange", "body_alu", _rect(0.76, 0.61), 0.0)
			k.text("ink", "DETOUR", 0.13, v3(0, 0.15, z), 0.62)
			k.flat("ink", _shift(_arrow(0.26, -PI / 2.0), Vector2(0, -0.12)), z)
		"keep":
			k.sheet("sheet_white", "body_alu", _rect(0.61, 0.76), 0.0)
			k.text("ink", "KEEP", 0.10, v3(0, 0.27, z), 0.5)
			k.text("ink", "RIGHT", 0.10, v3(0, -0.28, z), 0.5)
			k.flat("ink", _arrow(0.20, -PI * 0.75), z)
		"ped":
			k.sheet("ink", "body_alu", _diamond(0.76), 0.0)
			k.flat("sheet_yellow", _diamond(0.725), z)
			k.flat("ink", _circle(0.045, 0.02, 0.20), z * 1.6)
			for q: Array in [[0.01, 0.14, 0.01, -0.02, 0.09], [0.0, -0.02, 0.10, -0.22, 0.05], [0.02, -0.02, -0.09, -0.22, 0.05], [0.0, 0.10, -0.11, 0.0, 0.035], [0.0, 0.10, 0.11, 0.02, 0.035]]:
				k.flat("ink", _stroke(Vector2(q[0], q[1]), Vector2(q[2], q[3]), q[4]), z * 1.6)
		"street":
			k.sheet("sheet_white", "sheet_white", _rect(0.91, 0.23, 0.02), 0.0)
			k.flat("sheet_green", _rect(0.89, 0.21, 0.015), z)
			k.text("sheet_white", word(a, 2, "Main St"), 0.115, v3(0, 0, z * 1.6), 0.78)
		"blank":
			k.sheet("body_alu", "body_alu", _rect(0.61, 0.76), 0.0)


static func _circle(r: float, x: float, y: float) -> PackedVector2Array:
	return _shift(_round(r, 18), Vector2(x, y))


static func _shift(p: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * p


static func _stroke(a: Vector2, b: Vector2, w: float) -> PackedVector2Array:
	var t := (b - a).normalized().orthogonal() * w / 2.0
	return PackedVector2Array([a + t, b + t, b - t, a - t])


const SIGNS := ["sign:stop", "sign:warn", "sign:speed:30", "sign:lane", "sign:yield", "sign:keep", "sign:ped", "sign:speed:25", "sign:oneway", "sign:nopark", "sign:detour", "street 0", "street 3", "sign:blank"]


## Signs stood on edge in a slotted rack, like records.
static func _sign_rack(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.8)
	var h := w / 2
	for y: float in [0.12, 0.98]:
		for z: float in [-0.42, 0.42]:
			k.box("yard_grey", v3(-h, y - 0.025, z - 0.025), v3(h, y + 0.025, z + 0.025), 0.003)
	for x: float in [-h, 0.0, h]:
		for z: float in [-0.42, 0.42]:
			k.box("yard_grey", v3(x - 0.025, 0, z - 0.025), v3(x + 0.025, 1.0, z + 0.025), 0.003)
		k.box("yard_grey", v3(x - 0.02, 0.10, -0.42), v3(x + 0.02, 0.14, 0.42), 0.003)
	k.box("wood", v3(-h, 0.145, -0.42), v3(h, 0.165, 0.42), 0.0)
	var x := -h + 0.08
	var i := 0
	while x < h - 0.06:
		var s: String = SIGNS[k.rng.randi() % SIGNS.size()]
		if s.begins_with("street "):
			s = "sign:street:" + Maps.street(int(s))
		var tall: float = 0.47 if s.begins_with("sign:stop") else (0.55 if s.contains("warn") or s.contains("ped") else (0.42 if s.contains("yield") or s.contains("lane") else 0.40))
		if s.contains("oneway") or s.contains("street") or s.contains("nopark"):
			tall = 0.24
		k.at = Transform3D(Basis(Vector3.BACK, 0.05 * (1 if k.rng.randf() < 0.5 else -1)) * Basis(Vector3.UP, PI / 2.0 * (1 if k.rng.randf() < 0.65 else -1)), v3(x, 0.17 + tall, k.rng.randf_range(-0.05, 0.05)))
		k.stamp(piece(s))
		k.at = Transform3D.IDENTITY
		x += 0.055
		i += 1


## Signs of the work zone on folding stands.
static func _sign_stand(k: StockKit, a: PackedStringArray) -> void:
	k.at = Transform3D(Basis(Vector3.RIGHT, -0.06), v3(0, 1.02, 0))
	k.stamp(piece("sign:" + word(a, 1, "ahead")))
	k.at = Transform3D.IDENTITY
	k.rod("dark", v3(0, 0.10, 0.04), v3(0, 1.4, 0.10), 0.014, 6)
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		k.bar("galv", v3(0, 0.16, 0.04), v3(s.x * 0.52, 0.015, 0.04 + s.y * 0.45), 0.03, 0.02)


# ---------------------------------------------------------------- signals

## A signal face, its middle at the origin. Its lenses are out.
static func _head(k: StockKit, a: PackedStringArray) -> void:
	var type := word(a, 1, "ball3")
	var kit := {}
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	Hardware.head(kit, lens, Transform3D.IDENTITY, type, {"body": word(a, 2, "black"), "plate": word(a, 3, "border"), "visor": word(a, 4, "tunnel")}, 0, 0.0)
	k.take(kit)
	if word(a, 5, "") == "lit":
		return
	var shapes := SignalSite.sections(type)
	var spots := Hardware.layout(type)
	for i in spots.size():
		var tint: String = {"R": "#4a0c0a", "Y": "#4d3408", "G": "#0a3a26"}[shapes[i][0]]
		k.lathe(tint, v3(-spots[i].x, spots[i].y, -0.018), v3(-spots[i].x, spots[i].y, -1.0), [[Hardware.LENS, 0.0], [Hardware.LENS * 0.7, 0.014], [0.0, 0.020]], 20)


static func _ped(k: StockKit, a: PackedStringArray) -> void:
	var kit := {}
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	Hardware.ped_head(kit, lens, Transform3D.IDENTITY, word(a, 1, "black"), 0, 0)
	k.take(kit)
	k.box("#0b0b0d", v3(-0.215, -0.215, 0.008), v3(0.215, 0.215, 0.012), 0.0)


static func _button(k: StockKit, _a: PackedStringArray) -> void:
	var kit := {}
	Hardware.button(kit, Transform3D.IDENTITY)
	k.take(kit)


## Shelving of welded steel, open on both sides: heads on the two lower decks and hanging from the top rail.
static func _head_rack(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 5.4)
	var h := w / 2
	var n := maxi(2, roundi(w / 1.8))
	for i in n + 1:
		var x := -h + w * i / n
		for z: float in [-0.42, 0.42]:
			k.box("yard_blue", v3(x - 0.03, 0, z - 0.03), v3(x + 0.03, 2.45, z + 0.03), 0.004)
			k.box("yard_blue", v3(x - 0.06, 0, z - 0.06), v3(x + 0.06, 0.012, z + 0.06), 0.0)
		for y: float in [0.24, 1.10, 2.42]:
			k.box("yard_blue", v3(x - 0.02, y - 0.05, -0.42), v3(x + 0.02, y, 0.42), 0.003)
	for z: float in [-0.42, 0.42]:
		for y: float in [0.24, 1.10, 2.45]:
			k.box("yard_orange" if y < 2.0 else "yard_blue", v3(-h, y - 0.09, z - 0.018), v3(h, y, z + 0.018), 0.003)
	for y: float in [0.24, 1.10]:
		k.box("ply", v3(-h + 0.03, y, -0.44), v3(h - 0.03, y + 0.018, 0.44), 0.002)
	k.rod("galv", v3(-h, 2.30, 0), v3(h, 2.30, 0), 0.03, 10)
	# Hanging: complete faces, by turns to one side and the other.
	var types := ["head:ball3:black:none:tunnel", "head:ball3:yellow:none:cut", "head:arrow3:black:none:tunnel", "head:ball3:black:none:cut", "head:fyaL:black:none:tunnel"]
	var m := int((w - 0.4) / 0.55)
	for i in m:
		var x := -h + 0.42 + (w - 0.84) * i / maxf(m - 1, 1.0)
		var side := 1.0 if i % 2 else -1.0
		k.at = Transform3D(Basis(Vector3.UP, 0.0 if side < 0 else PI), v3(x, 1.72, side * 0.10))
		k.stamp(piece(types[(i * 3 + 1) % types.size()]))
		k.at = Transform3D.IDENTITY
		k.rod("galv", v3(x, 2.24, side * 0.025), v3(x, 2.30, 0.0), 0.012, 6)
	# On the deck under them: pedestrian heads, and single sections with their doors to the front.
	for row: float in [-1.0, 1.0]:
		var x := -h + 0.36
		var i := 0
		while x < h - 0.3:
			k.at = Transform3D(Basis(Vector3.UP, 0.0 if row < 0 else PI), v3(x, 0.258 + 0.245, row * 0.20))
			k.stamp(piece("ped:black" if (i + int(row)) % 3 else "ped:yellow"))
			x += 0.56
			i += 1
	k.at = Transform3D.IDENTITY


## A stack of plates for behind the heads, and visors in a crate.
static func _visor_crate(k: StockKit, _a: PackedStringArray) -> void:
	k.stamp(piece("crate:1.1:0.8:0.7"))
	for i in 9:
		k.at = Transform3D(Basis(Vector3.RIGHT, PI / 2 + k.rng.randf_range(-0.4, 0.4)) * Basis(Vector3.FORWARD, k.rng.randf() * TAU), v3(-0.36 + (i % 3) * 0.36, 0.50 + 0.10 * (i / 5), -0.18 + (i / 3) * 0.19))
		var kit := {}
		Hardware._visor(kit, Transform3D.IDENTITY, "tunnel", "black" if i % 4 else "yellow")
		k.take(kit)
	k.at = Transform3D.IDENTITY


static func _crate(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.1) / 2
	var d := num(a, 2, 0.9) / 2
	var h := num(a, 3, 0.7)
	k.stamp(piece("pallet:%s:%s" % [w * 2, d * 2]))
	for s: float in [-1.0, 1.0]:
		var n := int(h / 0.15)
		for i in n:
			var y := 0.13 + i * (h - 0.13) / n
			var up := (h - 0.13) / n - 0.02
			k.box("wood", v3(-w, y, s * d - 0.009), v3(w, y + up, s * d + 0.009), 0.002)
			k.box("wood", v3(s * w - 0.009, y, -d), v3(s * w + 0.009, y + up, d), 0.002)
		for t: float in [-1.0, 1.0]:
			k.box("wood", v3(s * (w - 0.03) - 0.03, 0.12, t * (d - 0.03) - 0.03), v3(s * (w - 0.03) + 0.03, h, t * (d - 0.03) + 0.03), 0.002)


static func _pallet(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.2)
	var d := num(a, 2, 1.0)
	for z: float in [-d / 2, -0.045, d / 2 - 0.09]:
		k.box("wood_grey", v3(-w / 2, 0.022, z), v3(w / 2, 0.105, z + 0.09), 0.002)
		k.box("wood_grey", v3(-w / 2, 0.0, z), v3(w / 2, 0.022, z + 0.09), 0.0)
	for i in 7:
		var x := -w / 2 + (w - 0.10) * i / 6.0
		k.box("pallet", v3(x, 0.105, -d / 2), v3(x + 0.10, 0.127, d / 2), 0.002)


static func _pallets(k: StockKit, a: PackedStringArray) -> void:
	for i in int(num(a, 1, 6)):
		k.at = Transform3D(Basis(Vector3.UP, k.rng.randf_range(-0.05, 0.05)), v3(k.rng.randf_range(-0.03, 0.03), i * 0.128, k.rng.randf_range(-0.03, 0.03)))
		k.stamp(piece("pallet"))
	k.at = Transform3D.IDENTITY


## A tapered mast arm lying along x, its flange at -x. Its middle at the origin.
static func _arm(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 8.0)
	var m := word(a, 2, "galv")
	var r := clampf(0.055 + l * 0.0062, 0.08, 0.15)
	k.lathe(m, v3(-l / 2, 0, 0), v3(l / 2, 0, 0), [[0.0, 0.0], [r + 0.10, 0.0], [r + 0.10, 0.03], [r, 0.03], [lerpf(r, 0.055, 0.5), l / 2], [0.055, l], [0.0, l + 0.01]], 14)
	for i in 4:
		var q := Vector2.from_angle(TAU * (i + 0.5) / 4) * (r + 0.05)
		k.rod("zinc", v3(-l / 2 - 0.012, q.x, q.y), v3(-l / 2 + 0.05, q.x, q.y), 0.018, 6)


static func _pole(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 6.5)
	var m := word(a, 2, "galv")
	var r := num(a, 3, 0.17)
	k.lathe(m, v3(-l / 2, 0, 0), v3(l / 2, 0, 0), [[0.0, 0.0], [r, 0.0], [r * 0.72, l], [r * 0.60, l + 0.03], [0.0, l + 0.03]], 18)
	k.box(m, v3(-l / 2, -r - 0.10, -r - 0.10), v3(-l / 2 + 0.045, r + 0.10, r + 0.10), 0.004)
	k.box("dark", v3(-l / 2 + 0.56, -0.05, -r - 0.004), v3(-l / 2 + 0.74, 0.05, -r + 0.02), 0.0)


## A one-sided rack with arms, for long things that lie along x: columns behind (+Z).
static func _long_rack(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 9.0)
	var d := num(a, 2, 1.3)
	var n := maxi(2, roundi(w / 3.2))
	for i in n:
		var x := -w / 2 + 0.7 + (w - 1.4) * i / (n - 1)
		k.box("yard_orange", v3(x - 0.075, 0, d / 2 - 0.16), v3(x + 0.075, 2.6, d / 2), 0.006)
		k.box("yard_orange", v3(x - 0.085, 0, -d / 2), v3(x + 0.085, 0.14, d / 2), 0.006)
		for y: float in [0.72, 1.36, 2.0]:
			k.box("yard_orange", v3(x - 0.045, y - 0.10, -d / 2), v3(x + 0.045, y, d / 2 - 0.16), 0.004)
			k.box("yard_orange", v3(x - 0.045, y, -d / 2), v3(x + 0.045, y + 0.06, -d / 2 + 0.03), 0.0)
	for y: float in [0.45, 2.3]:
		k.box("yard_orange", v3(-w / 2 + 0.7, y, d / 2 - 0.10), v3(w / 2 - 0.7, y + 0.07, d / 2 - 0.05), 0.003)


# ---------------------------------------------------------------- cabinets

## A pad-mounted cabinet of aluminium, its door shut: width, height, depth.
static func _cabinet(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.12) / 2
	var h := num(a, 2, 1.42)
	var d := num(a, 3, 0.66) / 2
	var m := word(a, 4, "body_alu")
	k.box(m, v3(-w, 0.0, -d + 0.03), v3(w, h - 0.05, d), 0.006)
	k.box(m, v3(-w - 0.02, h - 0.06, -d - 0.03), v3(w + 0.02, h, d + 0.02), 0.012)
	k.box(m, v3(-w + 0.03, 0.05, -d), v3(w - 0.03, h - 0.09, -d + 0.035), 0.008)
	k.box("dark", v3(-w + 0.026, 0.046, -d + 0.028), v3(w - 0.026, h - 0.086, -d + 0.032), 0.0)
	for i in 9:
		k.box("dark", v3(-0.20, 0.20 + i * 0.026, -d - 0.004), v3(0.20, 0.208 + i * 0.026, -d + 0.002), 0.0)
	k.box("worn", v3(-w + 0.10, h * 0.50, -d - 0.035), v3(-w + 0.13, h * 0.50 + 0.17, -d - 0.012), 0.006)
	k.cyl("worn", v3(-w + 0.115, h * 0.5 - 0.05, -d - 0.02), 0.018, 0.02, 10)
	k.box(m, v3(w - 0.38, h * 0.58, -d - 0.010), v3(w - 0.14, h * 0.58 + 0.17, -d + 0.002), 0.004)
	for y: float in [0.16, h * 0.5, h - 0.24]:
		k.box(m, v3(w - 0.035, y, -d - 0.012), v3(w - 0.005, y + 0.08, -d + 0.03), 0.003)
	for s: float in [-1.0, 1.0]:
		k.box("worn", v3(s * (w - 0.10) - 0.03, h, -0.02), v3(s * (w - 0.10) + 0.03, h + 0.055, 0.02), 0.006)


## The same standing open on the shop's floor: a controller, a monitor, detector cards and the wiring of the
## field, all live on the bench supply. The hinge is on its viewer's right.
static func _cabinet_open(k: StockKit, _a: PackedStringArray) -> void:
	var w := 0.56
	var h := 1.52
	var d := 0.36
	var t := 0.012
	k.box("body_alu", v3(-w, 0, d - t), v3(w, h - 0.03, d), 0.0)
	for s: float in [-1.0, 1.0]:
		k.box("body_alu", v3(s * w - t / 2, 0, -d), v3(s * w + t / 2, h - 0.03, d), 0.0)
		k.box("inner", v3(s * (w - 0.012) - 0.002, 0.02, -d + 0.05), v3(s * (w - 0.012) + 0.002, h - 0.06, d - 0.02), 0.0)
	k.box("body_alu", v3(-w - 0.02, h - 0.04, -d - 0.04), v3(w + 0.02, h + 0.01, d + 0.02), 0.012)
	k.box("body_alu", v3(-w, 0, -d), v3(w, 0.05, -d + 0.03), 0.003)
	k.box("body_alu", v3(-w, 0.0, -d), v3(w, 0.02, d), 0.0)
	k.box("inner", v3(-w + 0.02, 0.05, d - 0.022), v3(w - 0.02, h - 0.06, d - 0.014), 0.0)
	k.box("lens", v3(-0.30, h - 0.062, -d + 0.05), v3(0.30, h - 0.045, -d + 0.09), 0.0)
	# Two shelves.
	for y: float in [0.80, 1.14]:
		k.box("inner", v3(-w + 0.02, y - 0.02, -d + 0.14), v3(w - 0.02, y, d - 0.03), 0.002)
	# Top: the controller and the monitor. Under it: the cards of the detectors and their power supply.
	k.box("charcoal", v3(-0.02, 1.142, -d + 0.15), v3(0.48, 1.40, d - 0.14), 0.006)
	k.box("lcd", v3(0.16, 1.27, -d + 0.147), v3(0.42, 1.365, -d + 0.15), 0.0)
	for i in 4:
		k.box("ink", v3(0.175, 1.345 - i * 0.021, -d + 0.1455), v3(0.175 + [0.20, 0.14, 0.22, 0.17][i], 1.352 - i * 0.021, -d + 0.147), 0.0)
	for i in 4:
		for j in 4:
			k.box("inner", v3(0.02 + i * 0.030, 1.265 + j * 0.026, -d + 0.143), v3(0.042 + i * 0.030, 1.284 + j * 0.026, -d + 0.15), 0.002)
	for i in 4:
		k.lathe("worn", v3(0.05 + i * 0.12, 1.195, -d + 0.15), v3(0.05 + i * 0.12, 1.195, -d + 0.10), [[0.0, 0.05], [0.026, 0.05], [0.028, 0.0]], 12)
		k.pipe("jacket", [v3(0.05 + i * 0.12, 1.195, -d + 0.11), v3(0.05 + i * 0.12, 1.16, -d + 0.06), v3(0.03 + i * 0.12, 1.02, -d + 0.09), v3(0.0 + i * 0.13, 0.86, -d + 0.13)], 0.014, 7)
	k.box("ivory", v3(-0.46, 1.142, -d + 0.17), v3(-0.10, 1.39, d - 0.14), 0.006)
	k.box("lcd", v3(-0.30, 1.32, -d + 0.167), v3(-0.14, 1.365, -d + 0.17), 0.0)
	for i in 16:
		for j in 3:
			if (i * 7 + j * 3) % 5 < 2:
				k.box(["led_red", "led_amber", "led_green"][j], v3(-0.445 + i * 0.019, 1.275 - j * 0.022, -d + 0.166), v3(-0.436 + i * 0.019, 1.284 - j * 0.022, -d + 0.17), 0.0)
	k.box("body_alu", v3(-0.50, 0.802, -d + 0.19), v3(0.04, 0.98, d - 0.12), 0.004)
	for i in 12:
		var x := -0.490 + i * 0.044
		k.box(["#3a4a5c", "#3a4a5c", "ivory"][int(i > 8) * 2], v3(x, 0.812, -d + 0.182), v3(x + 0.038, 0.970, -d + 0.19), 0.002)
		k.box("led_green" if i % 3 else "blink_amber", v3(x + 0.010, 0.945, -d + 0.179), v3(x + 0.018, 0.953, -d + 0.183), 0.0)
		k.box("blink_green" if i % 4 == 1 else "dark", v3(x + 0.022, 0.945, -d + 0.179), v3(x + 0.030, 0.953, -d + 0.183), 0.0)
		k.box("worn", v3(x + 0.014, 0.830, -d + 0.170), v3(x + 0.024, 0.860, -d + 0.183), 0.002)
	k.box("charcoal", v3(0.12, 0.802, -d + 0.20), v3(0.30, 0.95, d - 0.12), 0.004)
	k.box("led_green", v3(0.14, 0.925, -d + 0.197), v3(0.15, 0.935, -d + 0.20), 0.0)
	# The back panel: load switches in their bay, relays, and the field's terminals with their wires.
	k.box("inner", v3(-w + 0.05, 0.10, d - 0.10), v3(w - 0.05, 0.76, d - 0.085), 0.002)
	k.box("charcoal", v3(-0.49, 0.45, d - 0.13), v3(0.36, 0.75, d - 0.10), 0.003)
	for i in 8:
		for j in 2:
			var x := -0.48 + i * 0.104
			var y := 0.605 - j * 0.148
			k.box("#24262b", v3(x, y, d - 0.29), v3(x + 0.055, y + 0.135, d - 0.13), 0.003)
			k.box("body_alu", v3(x + 0.004, y + 0.02, d - 0.298), v3(x + 0.051, y + 0.115, d - 0.29), 0.002)
			var on := (i * 3 + j) % 3
			for q in 3:
				k.box(["led_red", "led_amber", "led_green"][q] if q == on else "dark", v3(x + 0.023, y + 0.092 - q * 0.022, d - 0.301), v3(x + 0.031, y + 0.100 - q * 0.022, d - 0.297), 0.0)
	for i in 3:
		k.box("clear_relay", v3(0.385, 0.65 - i * 0.10, d - 0.20), v3(0.455, 0.73 - i * 0.10, d - 0.10), 0.003)
	for row in 3:
		var y := 0.38 - row * 0.085
		k.box("strip", v3(-0.49, y - 0.02, d - 0.115), v3(0.46, y + 0.02, d - 0.10), 0.002)
		for i in 38:
			var x := -0.48 + i * 0.0245
			k.box("worn", v3(x, y - 0.007, d - 0.119), v3(x + 0.012, y + 0.007, d - 0.114), 0.0)
			if (i * 5 + row) % 7 < 5:
				var wire: String = ["w_red", "w_orange", "w_green", "w_white", "w_black"][(i + row * 2) % 5]
				k.rod("hw:" + wire, v3(x + 0.006, y - 0.004, d - 0.12), v3(x + 0.004, y - 0.055, d - 0.125 - 0.01 * (i % 3)), 0.0028, 4)
	for i in 6:
		k.rod("jacket", v3(-0.36 + i * 0.13, 0.13, d - 0.13), v3(-0.30 + i * 0.10, 0.02, d - 0.20), 0.016, 7)
	k.pipe("jacket", [v3(0.47, 1.18, d - 0.10), v3(0.50, 1.0, d - 0.12), v3(0.50, 0.40, d - 0.12), v3(0.44, 0.2, d - 0.14)], 0.02, 7)
	# The door, swung wide, with its fan, its pocket of drawings and the little door for the police.
	k.at = k.at * Transform3D(Basis(Vector3.UP, deg_to_rad(112.0)), v3(-w, 0, -d))
	k.box("body_alu", v3(0.0, 0.05, -0.024), v3(1.07, h - 0.07, 0.0), 0.004)
	k.box("inner", v3(0.03, 0.08, 0.0), v3(1.04, h - 0.10, 0.004), 0.0)
	k.box("body_alu", v3(0.25, 0.62, 0.0), v3(0.82, 1.06, 0.03), 0.004)
	k.box("paper", v3(0.27, 0.70, 0.030), v3(0.80, 1.13, 0.042), 0.0)
	k.box("#5d7fa8", v3(0.29, 0.72, 0.042), v3(0.78, 1.11, 0.046), 0.0)
	k.box("filter_media", v3(0.30, 0.16, 0.004), v3(0.77, 0.50, 0.03), 0.004)
	k.rod("worn", v3(0.98, 0.70, -0.01), v3(0.98, 0.70, -0.06), 0.012, 8)
	k.box("worn", v3(0.965, 0.70, -0.065), v3(0.995, 0.86, -0.045), 0.005)
	k.rod("worn", v3(0.98, 0.10, 0.012), v3(0.98, h - 0.12, 0.012), 0.007, 6)
	k.at = Transform3D.IDENTITY


# ---------------------------------------------------------------- reels, pipes and heaps

## A reel standing on its rims, its axle along x: radius, width, how full, what is on it, "wood" or "steel".
static func _reel(k: StockKit, a: PackedStringArray) -> void:
	var r := num(a, 1, 0.6)
	var w := num(a, 2, 0.6)
	var full := num(a, 3, 0.7)
	var cable := word(a, 4, "jacket")
	var made := word(a, 5, "wood")
	var c := v3(0, r, 0)
	var t := 0.05 if made == "wood" else 0.012
	for s: float in [-1.0, 1.0]:
		var x := s * w / 2
		var out := v3(s, 0, 0)
		var p := c + v3(x, 0, 0)
		if made == "wood":
			k.lathe("wood", p, p + out, [[0.05, 0.0], [r, 0.0], [r, t], [0.05, t]], 26)
			# The boards of the flange, and its bolts.
			var n := int(r * 2 / 0.14)
			for i in range(1, n):
				var y := -r + 2 * r * i / n
				var half := sqrt(maxf(r * r - y * y, 0.0)) - 0.01
				k.box("dark", v3(x + s * (t + 0.0005) - 0.0012, c.y + y - 0.003, -half), v3(x + s * (t + 0.0005) + 0.0012, c.y + y + 0.003, half), 0.0)
			for i in 6:
				var q := Vector2.from_angle(TAU * i / 6) * r * 0.42
				k.lathe("zinc", p + out * t + v3(0, q.x, q.y), p + out * (t + 1) + v3(0, q.x, q.y), [[0.022, 0.0], [0.022, 0.012], [0.0, 0.014]], 6)
			k.lathe("rusty", p + out * t, p + out * (t + 1), [[0.10, 0.0], [0.10, 0.008], [0.045, 0.008], [0.045, -0.02], [0.0, -0.02]], 14)
		else:
			k.lathe(made, p, p + out, [[r - 0.02, 0.0], [r, 0.0], [r, 0.03], [r - 0.02, 0.03], [r - 0.02, 0.0]], 26)
			k.lathe(made, p, p + out, [[0.0, 0.0], [0.12, 0.0], [0.12, 0.02], [0.0, 0.02]], 14)
			for i in 6:
				var q := Vector2.from_angle(TAU * i / 6)
				k.bar(made, p + v3(s * 0.012, q.x * 0.1, q.y * 0.1), p + v3(s * 0.012, q.x * (r - 0.01), q.y * (r - 0.01)), 0.02, 0.045)
	# The cable in its turns: ridges side by side.
	if full > 0.0:
		var rc := lerpf(r * 0.42, r * 0.94, full)
		var n := clampi(int(w / 0.045), 6, 26)
		var line := []
		for i in n:
			var x := w * i / n
			line.append([rc - 0.010, x])
			line.append([rc, x + w / n * 0.25])
			line.append([rc, x + w / n * 0.75])
		line.append([rc - 0.010, w])
		k.lathe(cable, c + v3(-w / 2, 0, 0), c + v3(w / 2, 0, 0), line, 24)
		k.pipe(cable, [c + v3(w * 0.3, rc * 0.7, -rc * 0.72), c + v3(w * 0.34, rc * 0.1, -rc - 0.02), c + v3(w * 0.42, -rc * 0.3, -rc * 0.98)], 0.018, 6)
	else:
		k.lathe("wood" if made == "wood" else made, c + v3(-w / 2, 0, 0), c + v3(w / 2, 0, 0), [[r * 0.4, 0.0], [r * 0.4, w]], 18)
	for s: float in [-1.0, 1.0]:
		k.box("wood", v3(-w * 0.4, 0, s * (r * 0.42) - 0.05), v3(w * 0.4, 0.07, s * (r * 0.42) + 0.05), 0.004)


## Small spools on the bars of a stand by the wall.
static func _spool_rack(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.6)
	var h := w / 2
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.30, 0.30]:
			k.box("yard_grey", v3(s * h - 0.02, 0, z - 0.02), v3(s * h + 0.02, 2.0, z + 0.02), 0.003)
		k.box("yard_grey", v3(s * h - 0.02, 0.0, -0.30), v3(s * h + 0.02, 0.04, 0.30), 0.0)
	var cable := ["hw:w_red", "hw:w_white", "hw:w_black", "hw:w_green", "hw:w_orange", "jacket", "pvc_blue", "cone", "hw:w_grey"]
	for j in 4:
		var y := 0.32 + j * 0.48
		k.rod("worn", v3(-h, y, 0), v3(h, y, 0), 0.014, 8)
		var x := -h + 0.05
		var i := j * 2
		while x < h - 0.18:
			var sw := 0.13 + 0.05 * ((i * 5) % 3)
			var r := 0.17
			var full := 0.10 + 0.012 * ((i * 3) % 5)
			k.lathe("hw:face", v3(x, y, 0), v3(x + 1, y, 0), [[0.0, 0.0], [r, 0.0], [r, 0.008], [full, 0.008]], 18)
			k.lathe(cable[(i * 4 + j) % cable.size()], v3(x, y, 0), v3(x + 1, y, 0), [[full, 0.008], [full + 0.004, 0.02], [full + 0.004, sw - 0.02], [full, sw - 0.008]], 18)
			k.lathe("hw:face", v3(x, y, 0), v3(x + 1, y, 0), [[full, sw - 0.008], [r, sw - 0.008], [r, sw], [0.0, sw]], 18)
			x += sw + 0.03
			i += 1


## Pipes along x in a stack: length, radius, how many across the bottom, rows, finish, "bell" for a socket end.
static func _pipes(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 5.5)
	var r := num(a, 2, 0.11)
	var across := int(num(a, 3, 6))
	var rows := int(num(a, 4, 4))
	var m := word(a, 5, "ductile")
	var bell := word(a, 6, "") == "bell"
	var pitch := r * (2.34 if bell else 2.06)
	for x: float in [-l * 0.32, 0.0, l * 0.32]:
		k.box("wood_grey", v3(x - 0.05, 0, -across * pitch / 2 - 0.08), v3(x + 0.05, 0.10, across * pitch / 2 + 0.08), 0.003)
	for j in rows:
		for i in across - j:
			var z := (i - (across - j - 1) / 2.0) * pitch
			var y := 0.10 + r * 1.0 + j * pitch * 0.87
			var s := 1.0 if j % 2 else -1.0
			var x := k.rng.randf_range(-0.05, 0.05)
			var p := v3(x - s * l / 2, y, z)
			var q := v3(x + s * l / 2, y, z)
			var line := [[r * 0.86, 0.02], [r, 0.0], [r, l]]
			if bell:
				line = [[r * 0.86, 0.02], [r, 0.0], [r, l - 0.16], [r * 1.16, l - 0.12], [r * 1.18, l], [r * 0.98, l], [r * 0.86, l - 0.05]]
			else:
				line.append([r * 0.86, l - 0.02])
			k.lathe(m, p, q, line, 14 if r > 0.06 else 9)
			# Dark inside.
			k.lathe("dark", p, q, [[0.0, 0.05], [r * 0.88, 0.05]], 12)
			k.lathe("dark", q, p, [[0.0, 0.06], [r * 0.90, 0.06]], 12)
	for x: float in [-l * 0.42, l * 0.42]:
		k.box("wood_grey", v3(x - 0.04, 0, across * pitch / 2 + 0.03), v3(x + 0.04, 0.32, across * pitch / 2 + 0.09), 0.002)
		k.box("wood_grey", v3(x - 0.04, 0, -across * pitch / 2 - 0.09), v3(x + 0.04, 0.32, -across * pitch / 2 - 0.03), 0.002)


## A heap of loose stuff with a soft top: half width, half depth, height, what.
static func _heap(k: StockKit, a: PackedStringArray) -> void:
	var rx := num(a, 1, 2.5)
	var rz := num(a, 2, 2.0)
	var h := num(a, 3, 1.6)
	var m := word(a, 4, "stone")
	var noise := FastNoiseLite.new()
	noise.seed = int(rx * 100) + int(rz * 37)
	noise.frequency = 0.55
	var fine := FastNoiseLite.new()
	fine.seed = 5
	fine.frequency = 2.6
	const N := 26
	var p := func(i: int, j: int) -> Vector3:
		var u := Vector2(i, j) / N * 2.0 - Vector2.ONE
		var d := clampf(u.length(), 0.0, 1.0)
		var x := u.x * rx
		var z := u.y * rz
		var y := h * (1.0 - smoothstep(0.0, 1.0, d) * 0.35 - 0.65 * d)
		y += (noise.get_noise_2d(x, z) * 0.22 + fine.get_noise_2d(x, z) * 0.05) * h * (1.0 - d)
		return v3(x * (1.0 + noise.get_noise_2d(z * 2.0, 4.0) * 0.12), maxf(y, 0.0) - 0.01, z)
	var grid := []
	for i in N + 1:
		var row := []
		for j in N + 1:
			row.append(p.call(i, j))
		grid.append(row)
	var nor := func(i: int, j: int) -> Vector3:
		var e: Vector3 = grid[mini(i + 1, N)][j] - grid[maxi(i - 1, 0)][j]
		var f: Vector3 = grid[i][mini(j + 1, N)] - grid[i][maxi(j - 1, 0)]
		return f.cross(e).normalized()
	for i in N:
		for j in N:
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			if q.all(func(g: Array) -> bool: return grid[g[0]][g[1]].y <= 0.0):
				continue
			var w := q.map(func(g: Array) -> Vector3: return grid[g[0]][g[1]])
			var m2 := q.map(func(g: Array) -> Vector3: return nor.call(g[0], g[1]))
			k.tri(m, [w[0], w[1], w[2]], [m2[0], m2[1], m2[2]])
			k.tri(m, [w[0], w[2], w[3]], [m2[0], m2[2], m2[3]])


## Big blocks of concrete set in a U, open to -Z: inside width, depth, height in blocks.
static func _bunker(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 4.0)
	var d := num(a, 2, 4.0)
	var rows := int(num(a, 3, 3))
	for j in rows:
		var y := j * 0.61
		var run := func(from: Vector3, to: Vector3, along: Vector3) -> void:
			var far := from.distance_to(to)
			var x := -0.75 * (j % 2)
			while x < far - 0.05:
				var s := maxf(x, 0.0)
				var e := minf(x + 1.5, far)
				if e - s > 0.2:
					var p := from + along * (s + 0.006)
					var q := from + along * (e - 0.006)
					var side := v3(along.z, 0, along.x).abs() * 0.30
					k.box("precast", p - side + v3(0, y + 0.004, 0), q + side + v3(0, y + 0.606, 0), 0.02)
					if j == rows - 1 and e - s > 1.0:
						k.box("precast", (p + q) / 2 - v3(0.14, -y - 0.60, 0.14), (p + q) / 2 + v3(0.14, y + 0.66, 0.14), 0.03)
				x += 1.5
		run.call(v3(-w / 2 - 0.6, 0, d / 2 + 0.30), v3(w / 2 + 0.6, 0, d / 2 + 0.30), Vector3.RIGHT)
		run.call(v3(-w / 2 - 0.30, 0, -d / 2), v3(-w / 2 - 0.30, 0, d / 2), Vector3.BACK)
		run.call(v3(w / 2 + 0.30, 0, -d / 2), v3(w / 2 + 0.30, 0, d / 2), Vector3.BACK)


## A shipping container used as a store, its doors at -Z.
static func _container(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "yard_blue")
	var l := num(a, 2, 6.06) / 2
	const W := 1.22
	const H := 2.59
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(m, v3(sx * (W - 0.05) - 0.05, 0, sz * (l - 0.08) - 0.08), v3(sx * (W - 0.05) + 0.05, H, sz * (l - 0.08) + 0.08), 0.006)
			for y: float in [0.0, H - 0.12]:
				k.box("dark", v3(sx * (W + 0.001) - 0.004, y + 0.03, sz * (l - 0.09) - 0.04), v3(sx * (W + 0.001) + 0.004, y + 0.09, sz * (l - 0.09) + 0.04), 0.0)
		k.box(m, v3(sx * (W - 0.04) - 0.04, 0.0, -l + 0.1), v3(sx * (W - 0.04) + 0.04, 0.16, l - 0.1), 0.004)
		k.box(m, v3(sx * (W - 0.03) - 0.03, H - 0.07, -l + 0.1), v3(sx * (W - 0.03) + 0.03, H, l - 0.1), 0.004)
		# The sides fold in and out.
		var n := int((l * 2 - 0.3) / 0.28)
		for i in n:
			var z := -l + 0.15 + (l * 2 - 0.3) * i / n
			var s := (l * 2 - 0.3) / n
			var xo := sx * (W - 0.01)
			var xi := sx * (W - 0.046)
			var line := [[xo, 0.0], [xo, 0.25], [xi, 0.5], [xi, 0.75], [xo, 1.0]]
			for q in 4:
				var p0 := v3(line[q][0], 0.16, z + s * line[q][1])
				var p1 := v3(line[q + 1][0], 0.16, z + s * line[q + 1][1])
				var nn := (p1 - p0).cross(Vector3.UP).normalized()
				if nn.x * sx < 0.0:
					nn = -nn
				k.quad(m, p0, p1, p1 + v3(0, H - 0.23, 0), p0 + v3(0, H - 0.23, 0), nn)
	k.box(m, v3(-W + 0.05, H - 0.05, -l + 0.05), v3(W - 0.05, H - 0.01, l - 0.05), 0.0)
	k.box(m, v3(-W + 0.05, 0.05, l - 0.05), v3(W - 0.05, H - 0.05, l - 0.01), 0.0)
	k.box(m, v3(-W + 0.05, 0.0, -l), v3(W - 0.05, 0.14, -l + 0.1), 0.003)
	k.box(m, v3(-W + 0.05, H - 0.12, -l), v3(W - 0.05, H, -l + 0.1), 0.003)
	for sx: float in [-1.0, 1.0]:
		var x0 := minf(sx * 0.006, sx * (W - 0.10))
		var x1 := maxf(sx * 0.006, sx * (W - 0.10))
		k.box(m, v3(x0, 0.15, -l + 0.03), v3(x1, H - 0.13, -l + 0.07), 0.004)
		for y: float in [0.55, 1.05, 1.60, 2.10]:
			k.box(m, v3(x0 + 0.05, y, -l + 0.02), v3(x1 - 0.05, y + 0.10, -l + 0.035), 0.006)
		for f: float in [0.28, 0.75]:
			var x := lerpf(0.0, sx * (W - 0.10), f)
			k.rod("galv", v3(x, 0.06, -l - 0.015), v3(x, H - 0.06, -l - 0.015), 0.017, 8)
			k.box("galv", v3(x - 0.02, 1.08, -l - 0.055), v3(x + sx * 0.30, 1.12, -l - 0.035), 0.004)
			for y: float in [0.30, 1.30, 2.30]:
				k.box("galv", v3(x - 0.04, y, -l - 0.03), v3(x + 0.04, y + 0.06, -l + 0.03), 0.003)


# ---------------------------------------------------------------- plain things of any shop

## A steel shelf along x with four decks and nothing on it: width, depth, height.
static func _shelf(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.4) / 2
	var d := num(a, 2, 0.6) / 2
	var h := num(a, 3, 2.1)
	var decks := int(num(a, 4, 4))
	var n := maxi(1, roundi(w * 2 / 1.5))
	for i in n + 1:
		var x := -w + w * 2 * i / n
		for z: float in [-d, d]:
			k.box("yard_grey", v3(x - 0.02, 0, z - 0.02), v3(x + 0.02, h, z + 0.02), 0.003)
	for i in decks:
		var y := 0.14 + (h - 0.18) * i / (decks - 1)
		k.box("yard_grey", v3(-w, y - 0.04, -d - 0.01), v3(w, y, d + 0.01), 0.004)


## Bins of small parts in rows on a leaning panel: width, height.
static func _bin_wall(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.8)
	var h := num(a, 2, 1.6)
	k.box("yard_grey", v3(-w / 2, 0, 0.0), v3(w / 2, h, 0.02), 0.003)
	var cols := int(w / 0.16)
	var rows := int(h / 0.17)
	for j in rows:
		for i in cols:
			var x := -w / 2 + (i + 0.5) * w / cols
			var y := 0.03 + j * h / rows
			var m: String = ["pvc_blue", "safety", "red"][0 if j < rows - 2 else (1 if j < rows - 1 else 2)]
			var q := w / cols / 2 - 0.006
			k.box(m, v3(x - q, y, -0.20), v3(x + q, y + 0.008, 0.0), 0.0)
			k.box(m, v3(x - q, y, -0.20), v3(x + q, y + 0.055, -0.192), 0.0)
			for s: float in [-1.0, 1.0]:
				k.quad(m, v3(x + s * q, y, -0.20), v3(x + s * q, y, 0.0), v3(x + s * q, y + 0.11, 0.0), v3(x + s * q, y + 0.055, -0.20), v3(s, 0, 0))
			k.box(["zinc", "copper", "dark", "worn", "bronze"][(i * 3 + j * 5) % 5], v3(x - q + 0.004, y + 0.008, -0.188), v3(x + q - 0.004, y + 0.035 + 0.02 * ((i + j) % 2), -0.02), 0.006)


## A workbench with a clear top and drawers: width, depth. Instruments stand on it by themselves.
static func _bench(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.4) / 2
	var d := num(a, 2, 0.75) / 2
	k.box("ply", v3(-w, 0.86, -d), v3(w, 0.90, d), 0.005)
	k.box("rubber", v3(-w + 0.25, 0.90, -d + 0.03), v3(w - 0.4, 0.904, d - 0.22), 0.0)
	for x: float in [-w + 0.05, w - 0.05]:
		for z: float in [-d + 0.06, d - 0.05]:
			k.box("yard_grey", v3(x - 0.03, 0, z - 0.03), v3(x + 0.03, 0.86, z + 0.03), 0.004)
		k.box("yard_grey", v3(x - 0.02, 0.10, -d + 0.06), v3(x + 0.02, 0.15, d - 0.05), 0.0)
	k.box("yard_grey", v3(-w + 0.05, 0.20, -d + 0.12), v3(w - 0.05, 0.225, d - 0.02), 0.003)
	k.box("yard_grey", v3(-w + 0.12, 0.42, -d + 0.05), v3(-w + 0.62, 0.85, d - 0.06), 0.006)
	for i in 3:
		k.box("yard_blue", v3(-w + 0.14, 0.44 + i * 0.137, -d + 0.03), v3(-w + 0.60, 0.565 + i * 0.137, -d + 0.05), 0.004)
		k.rod("worn", v3(-w + 0.27, 0.53 + i * 0.137, -d + 0.018), v3(-w + 0.47, 0.53 + i * 0.137, -d + 0.018), 0.006, 6)


## An oscilloscope or a service monitor on the bench.
static func _scope(k: StockKit, a: PackedStringArray) -> void:
	k.box("ivory" if word(a, 1, "") == "old" else "charcoal", v3(-0.19, 0.012, -0.08), v3(0.19, 0.21, 0.16), 0.010)
	k.box("dark", v3(-0.02, 0.035, -0.084), v3(0.175, 0.195, -0.08), 0.0)
	k.box("#071417", v3(-0.012, 0.045, -0.086), v3(0.167, 0.185, -0.084), 0.0)
	var last := Vector2(-0.008, 0.115)
	for i in 34:
		var p := Vector2(-0.008 + (i + 1) * 0.005, 0.115 + 0.045 * sin(i * 0.55) * (0.6 + 0.4 * sin(i * 0.16)))
		k.quad("scope", v3(last.x, last.y - 0.0012, -0.0865), v3(p.x, p.y - 0.0012, -0.0865), v3(p.x, p.y + 0.0012, -0.0865), v3(last.x, last.y + 0.0012, -0.0865), Vector3.FORWARD)
		last = p
	for i in 4:
		for j in 3:
			var at := v3(-0.16 + i * 0.036, 0.06 + j * 0.05, -0.08)
			k.lathe(["dark", "worn"][(i + j) % 2], at, at + Vector3.FORWARD, [[0.011, 0.0], [0.010, 0.014], [0.0, 0.015]], 10)
	k.box("led_green", v3(-0.17, 0.185, -0.082), v3(-0.162, 0.193, -0.08), 0.0)
	for s: float in [-0.15, 0.15]:
		k.box("rubber", v3(s - 0.02, 0, -0.06), v3(s + 0.02, 0.014, 0.12), 0.0)
	k.rod("dark", v3(-0.17, 0.215, 0.05), v3(0.17, 0.215, 0.05), 0.009, 6)


static func _supply(k: StockKit, _a: PackedStringArray) -> void:
	k.box("ivory", v3(-0.12, 0.008, -0.10), v3(0.12, 0.15, 0.14), 0.006)
	for i in 2:
		k.box("#0a0f0b", v3(-0.105 + i * 0.11, 0.095, -0.103), v3(-0.005 + i * 0.11, 0.135, -0.10), 0.0)
		k.text("led_red", ["24.0", "0.42"][i], 0.024, v3(-0.055 + i * 0.11, 0.115, -0.1035))
		k.lathe("dark", v3(-0.07 + i * 0.05, 0.05, -0.10), v3(-0.07 + i * 0.05, 0.05, -1.0), [[0.014, 0.0], [0.012, 0.018], [0.0, 0.019]], 12)
		k.lathe(["red", "dark"][i], v3(0.04 + i * 0.04, 0.045, -0.10), v3(0.04 + i * 0.04, 0.045, -1.0), [[0.009, 0.0], [0.009, 0.02], [0.0, 0.021]], 8)


static func _meter(k: StockKit, _a: PackedStringArray) -> void:
	k.box("safety", v3(-0.045, 0.0, -0.09), v3(0.045, 0.038, 0.09), 0.010)
	k.box("lcd", v3(-0.034, 0.038, 0.035), v3(0.034, 0.040, 0.075), 0.0)
	k.turn("dark", v3(0, 0.038, -0.01), [[0.024, 0.0], [0.022, 0.010], [0.0, 0.011]], 14)
	for s: float in [-1.0, 1.0]:
		k.pipe("red" if s > 0 else "dark", [v3(s * 0.02, 0.02, -0.09), v3(s * 0.05, 0.008, -0.15), v3(s * 0.12, 0.006, -0.13), v3(s * 0.17, 0.006, -0.02)], 0.0035, 5)


static func _solder(k: StockKit, _a: PackedStringArray) -> void:
	k.box("dark", v3(-0.07, 0, -0.06), v3(0.05, 0.09, 0.06), 0.008)
	k.text("led_green", "350", 0.018, v3(-0.01, 0.06, -0.0615))
	k.cyl("worn", v3(0.12, 0, 0), 0.04, 0.01, 12)
	k.rod("worn", v3(0.12, 0.02, 0.03), v3(0.12, 0.11, -0.03), 0.013, 8)
	k.rod("pvc_blue", v3(0.12, 0.09, -0.02), v3(0.12, 0.19, -0.075), 0.010, 8)
	k.pipe("jacket", [v3(0.12, 0.19, -0.075), v3(0.08, 0.10, -0.12), v3(0.0, 0.02, -0.09), v3(-0.02, 0.03, -0.06)], 0.004, 5)


## A lamp on a jointed arm.
static func _bench_lamp(k: StockKit, _a: PackedStringArray) -> void:
	k.cyl("dark", Vector3.ZERO, 0.05, 0.02, 14)
	k.rod("dark", v3(0, 0.02, 0), v3(0, 0.36, 0.10), 0.008, 6)
	k.rod("dark", v3(0, 0.36, 0.10), v3(0, 0.52, -0.20), 0.008, 6)
	k.lathe("dark", v3(0, 0.53, -0.20), v3(0, 0.40, -0.24), [[0.0, 0.0], [0.02, 0.0], [0.075, 0.09], [0.070, 0.09]], 16)
	k.lathe("lamp", v3(0, 0.53, -0.20), v3(0, 0.40, -0.24), [[0.0, 0.075], [0.066, 0.08]], 16)


static func _toolbox(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "red")
	k.box(m, v3(-0.24, 0.0, -0.11), v3(0.24, 0.17, 0.11), 0.010)
	k.box(m, v3(-0.24, 0.17, -0.11), v3(0.24, 0.23, 0.11), 0.03)
	k.rod("dark", v3(-0.09, 0.25, 0), v3(0.09, 0.25, 0), 0.012, 8)
	for s: float in [-0.13, 0.13]:
		k.box("worn", v3(s - 0.02, 0.13, -0.116), v3(s + 0.02, 0.19, -0.108), 0.002)


static func _drum(k: StockKit, a: PackedStringArray) -> void:
	k.cyl(word(a, 1, "yard_blue"), Vector3.ZERO, 0.285, 0.87, 20)
	for y: float in [0.0, 0.28, 0.57, 0.85]:
		k.turn("dark" if y in [0.0, 0.85] else word(a, 1, "yard_blue"), v3(0, y, 0), [[0.285, 0.0], [0.296, 0.012], [0.285, 0.024]], 20)
	k.cyl("worn", v3(0.17, 0.87, 0), 0.03, 0.012, 10)


## A trash can for the shop, its lid off.
static func _bin(k: StockKit, a: PackedStringArray) -> void:
	k.turn(word(a, 1, "grey"), Vector3.ZERO, [[0.0, 0.0], [0.20, 0.0], [0.26, 0.68], [0.275, 0.69], [0.275, 0.72], [0.25, 0.72], [0.20, 0.10], [0.0, 0.10]], 20)
	k.ball("dark", v3(0, 0.50, 0), 0.22, 0.5, 12)


static func _ladder(k: StockKit, a: PackedStringArray) -> void:
	# Leaning flat against a wall behind it.
	var h := num(a, 1, 3.0)
	k.at = k.at * Transform3D(Basis(Vector3.RIGHT, -0.13), v3(0, 0, -h * 0.12))
	for s: float in [-0.21, 0.21]:
		k.box("yard_orange", v3(s - 0.015, 0.0, -0.035), v3(s + 0.015, h, 0.035), 0.004)
	for i in int(h / 0.305):
		k.rod("worn", v3(-0.20, 0.25 + i * 0.305, 0), v3(0.20, 0.25 + i * 0.305, 0), 0.015, 7)
	k.at = Transform3D.IDENTITY


static func _stepladder(k: StockKit, _a: PackedStringArray) -> void:
	for s: float in [-1.0, 1.0]:
		k.bar("yard_orange", v3(s * 0.28, 0, -0.42), v3(s * 0.19, 1.80, 0.0), 0.03, 0.07)
		k.bar("yard_orange", v3(s * 0.26, 0, 0.44), v3(s * 0.19, 1.78, 0.04), 0.03, 0.05)
	for i in 5:
		var f := (i + 1) / 6.0
		k.box("worn", v3(-0.27 + 0.09 * f, 1.8 * f - 0.012, -0.42 * (1 - f) - 0.04), v3(0.27 - 0.09 * f, 1.8 * f + 0.012, -0.42 * (1 - f) + 0.04), 0.003)
	k.box("red", v3(-0.21, 1.79, -0.10), v3(0.21, 1.84, 0.14), 0.01)


## Yellow lines on the floor along the sides of a bay: width, length.
static func _bay_lines(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 4.6) / 2
	var l := num(a, 2, 9.0) / 2
	for s: float in [-1.0, 1.0]:
		k.quad("stripe_floor", v3(s * w - 0.05, 0.004, -l), v3(s * w + 0.05, 0.004, -l), v3(s * w + 0.05, 0.004, l), v3(s * w - 0.05, 0.004, l), Vector3.UP)
	k.quad("stripe_floor", v3(-w, 0.004, -l), v3(w, 0.004, -l), v3(w, 0.004, -l + 0.1), v3(-w, 0.004, -l + 0.1), Vector3.UP)


## A small trailer with an arrow board on it, folded down for the road or up.
static func _arrow_board(k: StockKit, _a: PackedStringArray) -> void:
	k.box("yard_orange", v3(-0.65, 0.45, -0.9), v3(0.65, 0.55, 0.9), 0.006)
	k.box("yard_orange", v3(-0.45, 0.55, -0.55), v3(0.45, 1.0, 0.35), 0.02)
	k.box("yard_orange", v3(-0.03, 0.46, -2.1), v3(0.03, 0.53, -0.9), 0.004)
	k.lathe("dark", v3(0, 0.50, -2.1), v3(0, 0.50, -2.3), [[0.03, 0.0], [0.05, 0.05], [0.05, 0.16], [0.0, 0.18]], 10)
	k.rod("galv", v3(0, 0.0, -1.7), v3(0, 0.7, -1.7), 0.025, 8)
	for s: float in [-1.0, 1.0]:
		k.rod("tyre", v3(s * 0.70, 0.31, 0.15), v3(s * 0.88, 0.31, 0.15), 0.31, 18)
		k.rod("worn", v3(s * 0.70, 0.31, 0.15), v3(s * 0.885, 0.31, 0.15), 0.17, 12)
		k.box("yard_orange", v3(s * 0.79 - 0.12, 0.64, -0.22), v3(s * 0.79 + 0.12, 0.67, 0.52), 0.01)
		k.box("galv", v3(s * 0.35 - 0.03, 0.55, 0.42), v3(s * 0.35 + 0.03, 3.25, 0.48), 0.003)
	k.box("dark", v3(-1.2, 2.1, 0.36), v3(1.2, 3.3, 0.42), 0.006)
	for i in 5:
		for j in 3:
			var on := j == 1 or (i == 1 and j != 1)
			if not on and i not in [0, 4]:
				continue
			k.lathe("#5c3a08", v3(-1.0 + i * 0.5, 2.34 + j * 0.36, 0.36), v3(-1.0 + i * 0.5, 2.34 + j * 0.36, -1.0), [[0.075, 0.0], [0.075, 0.03], [0.055, 0.012], [0.0, 0.02]], 12)
	k.at = Transform3D(Basis(Vector3.RIGHT, 0.5), v3(0, 3.38, 0.35))
	k.box("#141c30", v3(-0.75, 0, -0.3), v3(0.75, 0.03, 0.3), 0.004)
	k.at = Transform3D.IDENTITY


## Bolts for a pole's base, tied into a cage of bars.
static func _bolt_cage(k: StockKit, _a: PackedStringArray) -> void:
	for i in 8:
		var q := Vector2.from_angle(TAU * i / 8) * 0.26
		k.rod("rusty", v3(-0.75, 0.31 + q.x, q.y), v3(0.75, 0.31 + q.x, q.y), 0.014, 6)
	for i in 6:
		k.lathe("rusty", v3(-0.62 + i * 0.25, 0.31, 0), v3(1, 0.31, 0), [[0.275, 0.0], [0.29, 0.007], [0.275, 0.014], [0.262, 0.007], [0.275, 0.0]], 18)
	k.box("zinc", v3(0.70, 0.08, -0.23), v3(0.72, 0.54, 0.23), 0.0)


## A pull box of polymer concrete with its lid.
static func _pull_box(k: StockKit, _a: PackedStringArray) -> void:
	k.box("precast", v3(-0.40, 0, -0.28), v3(0.40, 0.50, 0.28), 0.02)
	k.box("concrete", v3(-0.36, 0.50, -0.24), v3(0.36, 0.53, 0.24), 0.008)
	k.text("dark", "TRAFFIC SIGNAL", 0.045, v3(0, 0.25, -0.2805))
	for s: float in [-0.25, 0.25]:
		k.cyl("worn", v3(s, 0.53, 0), 0.02, 0.006, 8)


static func _vehicle(k: StockKit, a: PackedStringArray) -> void:
	var c := Color.html(word(a, 2, "#dcdcd6"))
	k.vehicle(word(a, 1, "sedan"), c)


## A second bucket truck, its boom laid along its back.
static func _bucket_truck(k: StockKit, _a: PackedStringArray) -> void:
	k.vehicle("bucket", Color(0.86, 0.86, 0.84))
	var t := v3(0, 2.02, -0.10)
	k.turn("yard_white", v3(0, 1.80, -0.10), [[0.0, 0.0], [0.30, 0.0], [0.30, 0.12], [0.22, 0.20], [0.0, 0.20]], 18)
	for s: float in [-1.0, 1.0]:
		k.box("v:white", v3(s * 0.17 - 0.02, 1.98, -0.32), v3(s * 0.17 + 0.02, 2.38, 0.14), 0.01)
	k.bar("v:white", v3(0, 2.26, -0.35), v3(0, 2.30, 3.30), 0.20, 0.24)
	k.rod("dark", v3(0.0, 2.05, 0.1), v3(0, 2.20, 1.3), 0.045, 10)
	k.rod("worn", v3(0.0, 2.17, 1.1), v3(0, 2.24, 1.9), 0.026, 8)
	k.rod("v:white", v3(-0.26, 2.30, 3.22), v3(0.14, 2.30, 3.22), 0.15, 14)
	k.bar("v:white", v3(-0.24, 2.36, 3.30), v3(-0.24, 2.52, -1.7), 0.16, 0.18)
	k.bar("hw:face", v3(-0.24, 2.44, 1.0), v3(-0.24, 2.525, -1.75), 0.13, 0.15)
	# The bucket, over the cab.
	k.box("v:white", v3(-0.60, 1.0 + 1.42, -2.62), v3(0.06, 1.0 + 2.42, -1.86), 0.05)
	k.box("dark", v3(-0.56, 3.40, -2.58), v3(0.02, 3.425, -1.90), 0.03)
	k.box("dark", v3(-0.34, 2.40, -1.88), v3(-0.14, 2.75, -1.74), 0.01)
	k.lathe("cone", v3(0.45, 0.70, 3.86), v3(0.45, 1.5, 3.86), [[0.15, 0.0], [0.03, 0.66], [0.0, 0.67]], 12)
	for s: float in [-1.0, 1.0]:
		var keep := k.at
		k.at = k.at * Transform3D(Basis(Vector3.UP, -s * PI / 2), v3(s * 1.178, 1.52, 1.1))
		k.text("ink", "TRAFFIC SIGNALS", 0.13, v3(0, 0, 0), 2.6)
		k.at = keep


# ---------------------------------------------------------------- the fire department

## Lettering on both sides of a vehicle: `x` is its side, `z` where along it.
static func _sides(k: StockKit, mat: String, t: String, cap: float, x: float, y: float, z: float, max_w := 0.0) -> void:
	for s: float in [-1.0, 1.0]:
		var keep := k.at
		k.at = k.at * Transform3D(Basis(Vector3.UP, -s * PI / 2.0), v3(s * x, y, z))
		k.text(mat, t, cap, Vector3.ZERO, max_w)
		k.at = keep


static func _engine(k: StockKit, a: PackedStringArray) -> void:
	k.vehicle("engine")
	var n := word(a, 1, "2")
	var f: float = -Vehicles.LENGTH.engine / 2
	_sides(k, "ink", "FIRE DEPT", 0.135, 1.2255, 1.20, f + 2.98, 0.70)
	_sides(k, "sheet_yellow", n, 0.24, 1.2265, 0.84, f + 0.86)
	_sides(k, "sheet_white", "ENGINE " + n, 0.30, 1.2165, 2.76, 2.2, 1.9)
	k.text("sheet_yellow", "ENGINE " + n, 0.085, v3(0, 2.67, f + 0.196))
	_kit_marks(k)


static func _ladder_truck(k: StockKit, a: PackedStringArray) -> void:
	k.vehicle("ladder")
	var n := word(a, 1, "2")
	var f: float = -Vehicles.LENGTH.ladder / 2
	_sides(k, "ink", "FIRE DEPT", 0.135, 1.2255, 1.20, f + 2.98, 0.70)
	_sides(k, "sheet_yellow", n, 0.24, 1.2265, 0.84, f + 0.86)
	for s: float in [-1.0, 1.0]:
		k.box("red", v3(s * 0.485 - 0.012, 3.12, -2.2), v3(s * 0.485 + 0.012, 3.50, 1.0), 0.004)
	_sides(k, "sheet_white", "LADDER " + n, 0.27, 0.499, 3.31, -0.6, 2.6)
	k.text("sheet_yellow", "LADDER " + n, 0.085, v3(0, 2.67, f + 0.196))


## A helmet and an axe left on the tailboard.
static func _kit_marks(k: StockKit) -> void:
	k.turn("sheet_yellow", v3(0.35, 0.67, 5.12), [[0.17, 0.0], [0.17, 0.012], [0.115, 0.03], [0.11, 0.09], [0.05, 0.15], [0.0, 0.155]], 14)


static func _police(k: StockKit, a: PackedStringArray) -> void:
	var col: Array = Maps.livery("police", PoliceCar.COLORS)
	k.vehicle("police", Color(0.90, 0.90, 0.89))
	k.box("v:tail", v3(-0.56, 1.50, -0.29), v3(-0.06, 1.594, -0.01), 0.012)
	k.box("#0f2f8a", v3(0.06, 1.50, -0.29), v3(0.56, 1.594, -0.01), 0.012)
	for s: float in [-1.0, 1.0]:
		k.box(col[0], v3(s * 0.914 - 0.008, 0.60, -0.92), v3(s * 0.914 + 0.008, 0.70, 1.20), 0.0)
	_sides(k, col[2], "POLICE", 0.17, 0.926, 0.80, 0.02, 1.0)
	_sides(k, "ink", word(a, 1, "12"), 0.09, 0.925, 0.80, -1.75)


## Boots with the trousers pushed down over them, ready to step into.
static func _bunkers(k: StockKit, a: PackedStringArray) -> void:
	for i in int(num(a, 1, 2)):
		var x := i * 0.62
		for s: float in [-0.10, 0.10]:
			k.box("rubber", v3(x + s - 0.055, 0.0, -0.18), v3(x + s + 0.055, 0.09, 0.10), 0.03)
			k.lathe("rubber", v3(x + s, 0.05, 0.03), v3(x + s, 1, 0.03), [[0.062, 0.0], [0.064, 0.20], [0.055, 0.22]], 12)
			for j in 3:
				k.lathe("turnout", v3(x + s, 0.17 + j * 0.055, 0.02), v3(x + s, 1, 0.02), [[0.085, 0.0], [0.115 - j * 0.004, 0.028], [0.088, 0.06]], 14)
			k.lathe("hivis", v3(x + s, 0.222, 0.02), v3(x + s, 1, 0.02), [[0.112, 0.0], [0.116, 0.014], [0.112, 0.028]], 14)
			k.lathe("dark", v3(x + s, 0.335, 0.02), v3(x + s, 1, 0.02), [[0.08, 0.0], [0.0, -0.05]], 12)
		for s: float in [-1.0, 1.0]:
			k.pipe("red", [v3(x + s * 0.16, 0.33, 0.06), v3(x + s * 0.22, 0.25, -0.10), v3(x + s * 0.20, 0.06, -0.22), v3(x + s * 0.06, 0.015, -0.27)], 0.012, 6)


## The hose that takes an engine's exhaust away: a rail under the ceiling along z with the hose hung from it.
## Its length, how high the rail is, how high the ceiling.
static func _exhaust(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 14.0) / 2
	var y := num(a, 2, 4.9)
	var top := num(a, 3, 6.5)
	k.lathe("galv", v3(0, y, -l), v3(0, y, l), [[0.0, 0.0], [0.13, 0.0], [0.13, l * 2], [0.0, l * 2]], 16)
	k.box("worn", v3(-0.05, y - 0.19, -l), v3(0.05, y - 0.13, l), 0.004)
	for i in 5:
		var z := lerpf(-l + 0.3, l - 0.3, i / 4.0)
		k.lathe("zinc", v3(0, y, z), v3(0, y, z + 1), [[0.13, 0.0], [0.14, 0.0], [0.14, 0.04], [0.13, 0.04]], 16)
		k.rod("zinc", v3(0, y + 0.13, z + 0.02), v3(0, top, z + 0.02), 0.008, 5)
	# The hose: ribbed, down from the trolley in a loop.
	var last := Vector3.ZERO
	var z0 := l - 2.4
	for i in 17:
		var f := i / 16.0
		var p := v3(0.0 + 0.10 * sin(f * PI), y - 0.25 - 2.6 * sin(f * PI) if f < 0.5 else y - 0.25 - 2.6 + 0.9 * (1.0 - sin(f * PI)), z0 + f * 1.3)
		if i:
			k.rod("yard_yellow", last, p, 0.078, 10)
			k.lathe("dark", p, p + (p - last), [[0.078, -0.01], [0.086, 0.0], [0.078, 0.01]], 10)
		last = p
	k.lathe("dark", last, last + v3(0, -0.2, 0.3), [[0.0, 0.0], [0.085, 0.0], [0.11, 0.24], [0.10, 0.24]], 12)
	k.rod("dark", v3(0.05, y - 0.2, z0 + 1.3), last, 0.006, 5)


## Air bottles standing in a rack: how wide.
static func _bottles(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.4)
	for y: float in [0.0, 0.85]:
		k.box("yard_grey", v3(-w / 2, y, -0.20), v3(w / 2, y + 0.04, 0.20), 0.004)
		k.box("yard_grey", v3(-w / 2, y + 0.34, -0.20), v3(w / 2, y + 0.38, -0.18), 0.002)
		var n := int(w / 0.19)
		for i in n:
			var x := -w / 2 + (i + 0.5) * w / n
			k.turn("safety" if y < 0.5 else "body_alu", v3(x, y + 0.04, 0), [[0.0, 0.0], [0.06, 0.0], [0.078, 0.03], [0.078, 0.46], [0.05, 0.53], [0.02, 0.55], [0.0, 0.55]], 14)
			k.turn("dark" if y < 0.5 else "red", v3(x, y + 0.04, 0), [[0.079, 0.16], [0.079, 0.28]], 14)
			k.lathe("worn", v3(x, y + 0.59, 0), v3(x, 2, 0), [[0.018, 0.0], [0.018, 0.05], [0.0, 0.05]], 8)
			k.lathe("dark", v3(x, y + 0.62, 0), v3(x + 1, y + 0.62, 0), [[0.0, 0.0], [0.022, 0.0], [0.022, 0.05], [0.0, 0.05]], 8)
	for s: float in [-1.0, 1.0]:
		k.box("yard_grey", v3(s * w / 2 - 0.02, 0, -0.20), v3(s * w / 2 + 0.02, 1.3, 0.20), 0.003)


## Hooks, axes and bars on a board: its width. Its back is at z = 0.
static func _tool_wall(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 3.0)
	k.box("ply", v3(-w / 2, 0.0, -0.02), v3(w / 2, 1.15, 0.0), 0.003)
	for y: float in [0.25, 0.90]:
		k.box("yard_red", v3(-w / 2 + 0.04, y, -0.05), v3(w / 2 - 0.04, y + 0.06, -0.02), 0.004)
	var x := -w / 2 + 0.18
	var i := 0
	while x < w / 2 - 0.15:
		match i % 4:
			0:
				k.rod("oak", v3(x, 0.08, -0.07), v3(x, 0.98, -0.07), 0.015, 7)
				k.box("red", v3(x - 0.10, 0.90, -0.082), v3(x + 0.02, 1.0, -0.058), 0.006)
				k.box("worn", v3(x - 0.145, 0.885, -0.076), v3(x - 0.10, 1.015, -0.064), 0.003)
				k.lathe("red", v3(x + 0.02, 0.95, -0.07), v3(x + 1, 0.94, -0.07), [[0.02, 0.0], [0.0, 0.13]], 6)
			1:
				k.rod("worn", v3(x, 0.10, -0.07), v3(x, 0.90, -0.07), 0.013, 8)
				k.box("worn", v3(x - 0.02, 0.88, -0.08), v3(x + 0.10, 0.92, -0.06), 0.004)
				k.lathe("worn", v3(x, 0.93, -0.07), v3(x - 0.5, 0.97, -0.07), [[0.016, 0.0], [0.0, 0.14]], 6)
				k.box("worn", v3(x - 0.03, 0.02, -0.078), v3(x + 0.03, 0.12, -0.066), 0.003)
			2:
				k.rod("hose_yellow", v3(x, -0.25, -0.07), v3(x, 1.38, -0.07), 0.018, 8)
				k.lathe("worn", v3(x, 1.38, -0.07), v3(x, 2, -0.07), [[0.02, 0.0], [0.016, 0.04], [0.0, 0.16]], 8)
				k.pipe("worn", [v3(x, 1.42, -0.07), v3(x + 0.06, 1.46, -0.07), v3(x + 0.08, 1.40, -0.07)], 0.009, 6)
			3:
				k.rod("oak", v3(x, 0.10, -0.07), v3(x, 0.92, -0.07), 0.016, 7)
				k.lathe("dark", v3(x - 0.09, 0.95, -0.07), v3(x + 1, 0.95, -0.07), [[0.0, 0.0], [0.036, 0.0], [0.036, 0.18], [0.0, 0.18]], 8)
		x += 0.29
		i += 1


## Hose hung to dry over bars, both ends down.
static func _hose_hang(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 6))
	var h := num(a, 2, 3.4)
	k.rod("galv", v3(-0.1, h, 0), v3(n * 0.2, h, 0), 0.03, 10)
	for i in n:
		var m: String = ["hose_yellow", "hose_white", "hose_red"][(i * 2) % 3]
		var x := 0.05 + i * 0.2
		for s: float in [-1.0, 1.0]:
			k.box(m, v3(x, 0.35 + 0.12 * ((i * 5) % 3), s * 0.045 - 0.008), v3(x + 0.12, h, s * 0.045 + 0.008), 0.004)
			k.lathe("worn", v3(x + 0.06, 0.24 + 0.12 * ((i * 5) % 3), s * 0.045), v3(x + 0.06, 2, s * 0.045), [[0.0, 0.0], [0.042, 0.0], [0.042, 0.09], [0.03, 0.12]], 10)
		k.lathe(m, v3(x, h, 0), v3(x + 0.12, h, 0), [[0.05, 0.0], [0.053, 0.0], [0.053, 0.12], [0.05, 0.12]], 12)


## A blower for smoke, on two wheels.
static func _fan(k: StockKit, _a: PackedStringArray) -> void:
	k.lathe("yard_red", v3(0, 0.42, -0.10), v3(0, 0.42, 1), [[0.30, 0.0], [0.33, 0.0], [0.33, 0.20], [0.30, 0.20]], 22)
	for i in 6:
		var q := Vector2.from_angle(TAU * i / 6)
		k.bar("dark", v3(0, 0.42, 0.0), v3(q.x * 0.29, 0.42 + q.y * 0.29, 0.03), 0.09, 0.008)
	for r: float in [0.08, 0.15, 0.22, 0.29]:
		k.lathe("worn", v3(0, 0.42, -0.105), v3(0, 0.42, 1), [[r, 0.0], [r + 0.006, 0.003], [r, 0.006]], 22)
	k.box("dark", v3(-0.13, 0.28, 0.12), v3(0.13, 0.54, 0.38), 0.02)
	for s: float in [-1.0, 1.0]:
		k.rod("tyre", v3(s * 0.34, 0.11, 0.20), v3(s * 0.39, 0.11, 0.20), 0.11, 14)
		k.pipe("worn", [v3(s * 0.31, 0.11, 0.20), v3(s * 0.31, 0.10, -0.12)], 0.014, 6)
		k.pipe("worn", [v3(s * 0.22, 0.60, 0.18), v3(s * 0.20, 0.95, 0.42)], 0.012, 6)
	k.rod("worn", v3(-0.20, 0.95, 0.42), v3(0.20, 0.95, 0.42), 0.012, 6)


static func _pail(k: StockKit, a: PackedStringArray) -> void:
	k.turn(word(a, 1, "pvc_white"), Vector3.ZERO, [[0.0, 0.0], [0.13, 0.0], [0.148, 0.36], [0.153, 0.36], [0.153, 0.385], [0.0, 0.39]], 18)
	k.turn("red", Vector3.ZERO, [[0.1385, 0.10], [0.1465, 0.27]], 18)


## The flag on a wall: its height. Its back is at z = 0.
static func _flag(k: StockKit, a: PackedStringArray) -> void:
	var h := num(a, 1, 1.5)
	var w := h * 1.6
	for i in 13:
		k.box("#a51d2e" if i % 2 == 0 else "#e8e6e0", v3(-w / 2, h * (12 - i) / 13, -0.012), v3(w / 2, h * (13 - i) / 13, 0.0), 0.0)
	# From the front the blue field is on the viewer's left, which is +x.
	k.box("#1e2c50", v3(w / 2 - w * 0.4, h * 6 / 13, -0.015), v3(w / 2, h, -0.010), 0.0)
	for r in 9:
		for c in (6 if r % 2 == 0 else 5):
			var x := w / 2 - w * 0.4 * ((c + 0.5) / 6.0 if r % 2 == 0 else (c + 1.0) / 6.0)
			k.flat("#f0efe9", _star(h * 0.028, Vector2(x, h - h * 7 / 13 * (r + 0.5) / 9.0)), -0.0165)


static func _star(r: float, at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		out.append(at + Vector2.from_angle(TAU * i / 10 + PI / 2) * (r if i % 2 == 0 else r * 0.40))
	return out


## A grate over a drain in the floor, along z: its length.
static func _drain(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 14.0) / 2
	k.quad("dark", v3(-0.13, 0.003, -l), v3(0.13, 0.003, -l), v3(0.13, 0.003, l), v3(-0.13, 0.003, l), Vector3.UP)
	for i in int(l * 2 / 0.06):
		k.quad("rusty", v3(-0.11, 0.005, -l + i * 0.06), v3(0.11, 0.005, -l + i * 0.06), v3(0.11, 0.005, -l + i * 0.06 + 0.03), v3(-0.11, 0.005, -l + i * 0.06 + 0.03), Vector3.UP)


static func _bollard(k: StockKit, a: PackedStringArray) -> void:
	k.turn(word(a, 1, "yard_yellow"), Vector3.ZERO, [[0.085, 0.0], [0.085, 1.0], [0.06, 1.04], [0.0, 1.05]], 14)
	k.turn("collar", Vector3.ZERO, [[0.0865, 0.72], [0.0865, 0.82]], 14)


## A cord on a reel under the ceiling, its end hanging down: how far.
static func _cord_reel(k: StockKit, a: PackedStringArray) -> void:
	var y := num(a, 1, 5.0)
	var top := num(a, 2, 6.5)
	k.lathe("yard_red", v3(-0.08, y, 0), v3(1, y, 0), [[0.0, 0.0], [0.22, 0.0], [0.24, 0.03], [0.24, 0.13], [0.22, 0.16], [0.0, 0.16]], 18)
	k.rod("galv", v3(0, y + 0.2, 0), v3(0, top, 0), 0.02, 8)
	k.rod("cone", v3(0, y - 0.1, -0.22), v3(0, 2.1, -0.22), 0.009, 6)
	k.box("dark", v3(-0.03, 2.0, -0.25), v3(0.03, 2.12, -0.19), 0.01)


# ---------------------------------------------------------------- dispatch and radio

## Where the glass of a dispatcher's screens is, in the console's own space: [across, up, back, turn in degrees, width,
## height].
const CONSOLE_GLASS := [[-0.86, 1.10, 0.02, -26.0, 0.53, 0.31], [-0.29, 1.12, 0.16, -8.0, 0.53, 0.31], [0.29, 1.12, 0.16, 8.0, 0.53, 0.31], [0.86, 1.10, 0.02, 26.0, 0.53, 0.31]]


## A dispatcher's place, 2.1 m wide: worked from -z, four screens in an arc over it. The glass is laid on by
## Dispatch, for all consoles at once.
static func _console(k: StockKit, _a: PackedStringArray) -> void:
	# Two legs that lift it, a modesty panel, the desk with its wings.
	for s: float in [-1.0, 1.0]:
		k.box("charcoal", v3(s * 0.78 - 0.05, 0.0, -0.36), v3(s * 0.78 + 0.05, 0.04, 0.36), 0.006)
		k.box("body_alu", v3(s * 0.78 - 0.045, 0.04, -0.05), v3(s * 0.78 + 0.045, 0.70, 0.07), 0.006)
	k.box("charcoal", v3(-0.98, 0.20, 0.36), v3(0.98, 0.70, 0.385), 0.004)
	k.box("wood_grey", v3(-1.05, 0.715, -0.42), v3(1.05, 0.75, 0.40), 0.008)
	k.box("charcoal", v3(-1.05, 0.70, -0.425), v3(1.05, 0.716, 0.40), 0.003)
	# A low screen of cloth behind, and a tower under the desk.
	k.box("cloth", v3(-1.05, 0.74, 0.40), v3(1.05, 1.02, 0.435), 0.008)
	k.box("body_alu", v3(-1.05, 1.02, 0.397), v3(1.05, 1.035, 0.438), 0.003)
	k.box("dark", v3(-0.62, 0.06, -0.10), v3(-0.42, 0.52, 0.34), 0.008)
	k.box("led_green", v3(-0.60, 0.46, -0.103), v3(-0.585, 0.475, -0.10), 0.0)
	# The rail that carries the screens.
	k.rod("dark", v3(-0.90, 0.90, 0.26), v3(0.90, 0.90, 0.26), 0.018, 8)
	for x: float in [-0.60, 0.60]:
		k.rod("dark", v3(x, 0.75, 0.28), v3(x, 0.92, 0.28), 0.022, 8)
	for g: Array in CONSOLE_GLASS:
		var keep := k.at
		k.at = keep * Transform3D(Basis(Vector3.UP, deg_to_rad(g[3])), v3(g[0], g[1], g[2]))
		k.box("dark", v3(-g[4] / 2 - 0.012, -g[5] / 2 - 0.016, 0.002), v3(g[4] / 2 + 0.012, g[5] / 2 + 0.012, 0.030), 0.005)
		k.box("dark", v3(-0.10, -0.08, 0.03), v3(0.10, 0.08, 0.055), 0.006)
		k.rod("dark", v3(0, 0, 0.05), v3(0, -0.20, 0.10 if absf(g[0]) < 0.5 else 0.22), 0.014, 7)
		k.at = keep
	# Two keyboards, a mouse on its mat, the telephone, the radio's speakers, a gooseneck microphone.
	for q: Array in [[-0.32, -0.22, 5.0], [0.36, -0.22, -5.0]]:
		var keep := k.at
		k.at = keep * Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])), v3(q[0], 0.75, q[1]))
		k.box("dark", v3(-0.21, 0, -0.065), v3(0.21, 0.018, 0.065), 0.005)
		for r in 5:
			k.box("charcoal", v3(-0.20, 0.018, -0.056 + r * 0.023), v3(0.20, 0.023, -0.038 + r * 0.023), 0.002)
		k.at = keep
	k.box("charcoal", v3(0.62, 0.75, -0.32), v3(0.86, 0.753, -0.12), 0.0)
	k.box("dark", v3(0.70, 0.753, -0.26), v3(0.76, 0.782, -0.16), 0.012)
	k.box("dark", v3(-0.96, 0.75, -0.34), v3(-0.74, 0.80, -0.10), 0.012)
	k.box("dark", v3(-0.95, 0.80, -0.33), v3(-0.90, 0.835, -0.11), 0.014)
	k.box("lcd", v3(-0.86, 0.80, -0.16), v3(-0.77, 0.803, -0.11), 0.0)
	for i in 12:
		k.box("ivory", v3(-0.865 + (i % 3) * 0.032, 0.80, -0.31 + (i / 3) * 0.032), v3(-0.843 + (i % 3) * 0.032, 0.805, -0.289 + (i / 3) * 0.032), 0.002)
	for x: float in [-0.12, 0.12]:
		k.box("dark", v3(x - 0.055, 0.75, 0.22), v3(x + 0.055, 0.90, 0.33), 0.008)
		for i in 5:
			k.box("charcoal", v3(x - 0.042, 0.77 + i * 0.022, 0.216), v3(x + 0.042, 0.782 + i * 0.022, 0.22), 0.0)
	k.box("dark", v3(-0.05, 0.75, 0.02), v3(0.05, 0.775, 0.12), 0.008)
	k.pipe("dark", [v3(0, 0.77, 0.07), v3(0.0, 0.88, 0.06), v3(-0.01, 0.95, -0.01), v3(-0.02, 0.96, -0.06)], 0.006, 6)
	k.ball("charcoal", v3(-0.02, 0.96, -0.075), 0.017, 1.0, 8)
	k.box("led_red", v3(-0.012, 0.775, 0.03), v3(0.012, 0.779, 0.045), 0.0)
	_headset(k, v3(0.96, 0.75, 0.12))
	# A cup, papers, and the light that says who is talking.
	k.turn(["#7a2a22", "#254a66", "#d8d2c2"][k.rng.randi() % 3], v3(-0.60, 0.75, -0.30), [[0.0, 0.0], [0.036, 0.0], [0.040, 0.095], [0.035, 0.095], [0.032, 0.02]], 14)
	k.box("sheet_white", v3(0.02, 0.75, -0.34), v3(0.18, 0.756, -0.12), 0.0)
	k.rod("body_alu", v3(1.0, 1.03, 0.42), v3(1.0, 1.52, 0.42), 0.010, 8)
	k.lathe("led_green", v3(1.0, 1.52, 0.42), v3(1.0, 2, 0.42), [[0.0, 0.0], [0.028, 0.0], [0.028, 0.06], [0.0, 0.06]], 12)
	k.lathe("#6a1210", v3(1.0, 1.585, 0.42), v3(1.0, 2, 0.42), [[0.0, 0.0], [0.028, 0.0], [0.028, 0.05], [0.0, 0.055]], 12)


## A headset over a small stand.
static func _headset(k: StockKit, at: Vector3) -> void:
	k.lathe("charcoal", at, at + Vector3.UP, [[0.0, 0.0], [0.05, 0.0], [0.05, 0.012], [0.0, 0.014]], 14)
	k.rod("charcoal", at, at + v3(0, 0.23, 0), 0.007, 6)
	var pts := []
	for i in 9:
		var a := PI * i / 8.0
		pts.append(at + v3(0, 0.15 + sin(a) * 0.085, cos(a) * 0.075))
	k.pipe("dark", pts, 0.007, 6)
	for s: float in [-1.0, 1.0]:
		k.lathe("dark", at + v3(0, 0.14, s * 0.078), at + v3(0, 0.14, s), [[0.0, -0.012], [0.032, -0.012], [0.034, 0.008], [0.0, 0.014]], 14)
	k.pipe("dark", [at + v3(0, 0.13, -0.085), at + v3(-0.05, 0.09, -0.08), at + v3(-0.09, 0.075, -0.045)], 0.003, 5)
	k.ball("charcoal", at + v3(-0.09, 0.075, -0.045), 0.009, 1.0, 7)


## A dispatcher's chair, facing -z: high back, arms, five castors.
static func _chair(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "cloth")
	for i in 5:
		var q := Vector2.from_angle(TAU * i / 5 + 0.3)
		k.bar("dark", v3(0, 0.10, 0), v3(q.x * 0.31, 0.075, q.y * 0.31), 0.045, 0.028)
		k.ball("dark", v3(q.x * 0.31, 0.032, q.y * 0.31), 0.032, 1.0, 8)
	k.rod("worn", v3(0, 0.10, 0), v3(0, 0.37, 0), 0.024, 10)
	k.box("dark", v3(-0.14, 0.36, -0.14), v3(0.14, 0.40, 0.14), 0.01)
	k.box(m, v3(-0.26, 0.40, -0.25), v3(0.26, 0.475, 0.25), 0.03)
	k.box(m, v3(-0.23, 0.58, 0.24), v3(0.23, 1.10, 0.32), 0.035)
	k.box(m, v3(-0.15, 1.13, 0.245), v3(0.15, 1.28, 0.31), 0.028)
	k.bar("dark", v3(0, 0.42, 0.14), v3(0, 0.98, 0.335), 0.06, 0.02)
	for s: float in [-1.0, 1.0]:
		k.pipe("dark", [v3(s * 0.16, 0.42, 0.06), v3(s * 0.30, 0.44, 0.05), v3(s * 0.30, 0.68, 0.02)], 0.013, 6)
		k.box("dark", v3(s * 0.30 - 0.035, 0.68, -0.14), v3(s * 0.30 + 0.035, 0.71, 0.13), 0.01)


## A hand-held radio standing up, in one of its colours.
static func _portable(k: StockKit, a: PackedStringArray) -> void:
	var m := word(a, 1, "dark")
	k.box(m, v3(-0.028, 0.0, -0.019), v3(0.028, 0.125, 0.019), 0.006)
	k.box("lcd", v3(-0.019, 0.075, -0.0205), v3(0.019, 0.103, -0.019), 0.0)
	for i in 5:
		k.box("charcoal", v3(-0.018, 0.018 + i * 0.008, -0.0205), v3(0.018, 0.022 + i * 0.008, -0.019), 0.0)
	k.rod("dark", v3(-0.017, 0.125, 0.004), v3(-0.017, 0.27, 0.004), 0.0055, 7)
	for x: float in [0.004, 0.019]:
		k.rod("charcoal", v3(x, 0.125, 0.0), v3(x, 0.142, 0.0), 0.006, 8)
	k.box("cone", v3(-0.026, 0.126, -0.012), v3(-0.020, 0.132, -0.004), 0.0)


## Radios standing in their charger: how many.
static func _charger(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 6))
	var w := n * 0.085 + 0.04
	k.box("charcoal", v3(-w / 2, 0.0, -0.085), v3(w / 2, 0.052, 0.085), 0.008)
	k.box("dark", v3(-w / 2 + 0.01, 0.052, -0.04), v3(w / 2 - 0.01, 0.075, 0.05), 0.006)
	for i in n:
		var x := -w / 2 + 0.02 + (i + 0.5) * 0.085
		k.box("led_amber" if (i * 7) % 5 == 1 else "led_green", v3(x - 0.006, 0.030, -0.087), v3(x + 0.006, 0.038, -0.085), 0.0)
		if (i * 5) % 7 != 3:
			var keep := k.at
			k.at = keep * Transform3D(Basis(), v3(x, 0.055, 0.0))
			_portable(k, PackedStringArray(["portable", ["dark", "dark", "yard_yellow", "dark"][i % 4]]))
			k.at = keep


## A radio for a truck: its face at -z. `open` with its lid off.
static func _mobile(k: StockKit, a: PackedStringArray) -> void:
	var open := word(a, 1, "") == "open"
	k.box("charcoal", v3(-0.09, 0.0, -0.10), v3(0.09, 0.018 if open else 0.052, 0.12), 0.004)
	if open:
		for s: float in [-1.0, 1.0]:
			k.box("charcoal", v3(s * 0.088 - 0.002, 0.018, -0.10), v3(s * 0.088 + 0.002, 0.052, 0.12), 0.0)
		k.box("pcb", v3(-0.084, 0.020, -0.06), v3(0.084, 0.023, 0.115), 0.0)
		for i in 14:
			var x := k.rng.randf_range(-0.07, 0.06)
			var z := k.rng.randf_range(-0.05, 0.095)
			k.box(["dark", "worn", "body_alu", "dark"][i % 4], v3(x, 0.023, z), v3(x + k.rng.randf_range(0.008, 0.022), 0.023 + k.rng.randf_range(0.004, 0.016), z + k.rng.randf_range(0.008, 0.02)), 0.001)
	k.box("dark", v3(-0.09, 0.0, -0.125), v3(0.09, 0.054, -0.10), 0.006)
	k.box("lcd", v3(-0.045, 0.022, -0.1265), v3(0.03, 0.044, -0.125), 0.0)
	k.lathe("charcoal", v3(0.066, 0.030, -0.125), v3(0.066, 0.030, -1), [[0.0, 0.0], [0.014, 0.0], [0.012, 0.016], [0.0, 0.016]], 12)
	for i in 5:
		k.box("ivory", v3(-0.05 + i * 0.018, 0.008, -0.1265), v3(-0.036 + i * 0.018, 0.015, -0.125), 0.0)


## A tall open rack of repeaters: its front at -z. How high.
static func _radio_rack(k: StockKit, a: PackedStringArray) -> void:
	var h := num(a, 1, 2.1)
	for s: float in [-1.0, 1.0]:
		k.box("dark", v3(s * 0.262 - 0.02, 0.0, -0.05), v3(s * 0.262 + 0.02, h, 0.05), 0.003)
		k.box("dark", v3(s * 0.262 - 0.03, 0.0, -0.28), v3(s * 0.262 + 0.03, 0.05, 0.28), 0.004)
	k.box("dark", v3(-0.28, h - 0.04, -0.05), v3(0.28, h, 0.05), 0.003)
	var y := 0.12
	var i := 0
	var kinds := [0.22, 0.133, 0.133, 0.133, 0.088, 0.133, 0.133, 0.088, 0.044, 0.177, 0.133, 0.088]
	while y + kinds[i % kinds.size()] < h - 0.06:
		var u: float = kinds[i % kinds.size()]
		var face: String = ["charcoal", "dark", "charcoal", "body_alu"][i % 4]
		k.box("charcoal", v3(-0.225, y + 0.004, -0.045), v3(0.225, y + u - 0.004, 0.24), 0.003)
		k.box(face, v3(-0.243, y + 0.002, -0.056), v3(0.243, y + u - 0.002, -0.048), 0.002)
		for s: float in [-1.0, 1.0]:
			k.rod("worn", v3(s * 0.233, y + u / 2, -0.056), v3(s * 0.233, y + u / 2, -0.059), 0.005, 6)
		if u > 0.12:
			for j in 7:
				k.box("dark" if face != "dark" else "charcoal", v3(-0.05 + j * 0.026, y + 0.03, -0.0575), v3(-0.036 + j * 0.026, y + u - 0.03, -0.056), 0.0)
			k.box("lcd", v3(-0.20, y + u - 0.06, -0.0575), v3(-0.10, y + u - 0.03, -0.056), 0.0)
			for j in 3:
				k.box(["led_green", "blink_green", "led_amber"][(i + j) % 3], v3(-0.20 + j * 0.03, y + 0.03, -0.058), v3(-0.19 + j * 0.03, y + 0.04, -0.056), 0.0)
			k.lathe("worn", v3(0.17, y + u / 2, -0.056), v3(0.17, y + u / 2, -1), [[0.0, 0.0], [0.016, 0.0], [0.016, 0.02], [0.0, 0.02]], 10)
		else:
			for j in 8:
				k.box("dark", v3(-0.20 + j * 0.05, y + 0.012, -0.0575), v3(-0.165 + j * 0.05, y + u - 0.014, -0.056), 0.0)
				if j % 3 != 2:
					k.box("blink_green", v3(-0.19 + j * 0.05, y + u - 0.012, -0.058), v3(-0.18 + j * 0.05, y + u - 0.008, -0.056), 0.0)
		y += u
		i += 1
	for j in 5:
		k.pipe("jacket", [v3(-0.20 + j * 0.03, 0.2 + j * 0.25, 0.24), v3(-0.22 + j * 0.02, 0.5 + j * 0.25, 0.30), v3(-0.21 + j * 0.02, h - 0.12 - j * 0.1, 0.28), v3(-0.10 + j * 0.03, h - 0.08 - j * 0.1, 0.24)], 0.008, 6)


## The bottles that keep a repeater's own signal out of its receiver.
static func _cavities(k: StockKit, a: PackedStringArray) -> void:
	var n := int(num(a, 1, 4))
	k.box("dark", v3(-n * 0.10, 0.0, -0.12), v3(n * 0.10, 0.05, 0.12), 0.004)
	for i in n:
		var x := (i - (n - 1) / 2.0) * 0.19
		k.turn("body_alu", v3(x, 0.05, 0), [[0.0, 0.0], [0.085, 0.0], [0.085, 0.95], [0.08, 0.96], [0.0, 0.96]], 20)
		k.rod("copper", v3(x, 1.0, 0), v3(x, 1.14, 0), 0.006, 6)
		k.lathe("worn", v3(x, 1.0, 0), v3(x, 2, 0), [[0.016, 0.0], [0.016, 0.03], [0.0, 0.03]], 8)
		if i:
			k.pipe("jacket", [v3(x - 0.15, 1.01, -0.03), v3(x - 0.15, 1.12, -0.04), v3(x - 0.04, 1.12, -0.04), v3(x - 0.04, 1.01, -0.03)], 0.008, 6)


## Whips and folded dipoles hung on a wall: its back is at z = 0.
static func _antennas(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 1.6)
	for y: float in [0.0, 1.0]:
		k.box("galv", v3(-w / 2, y, -0.03), v3(w / 2, y + 0.04, 0.0), 0.002)
	var n := int(w / 0.22)
	for i in n:
		var x := -w / 2 + (i + 0.5) * w / n
		if i % 3 == 2:
			k.rod("body_alu", v3(x, -0.25, -0.05), v3(x, 1.45, -0.05), 0.014, 8)
			for j in 4:
				var y := 0.0 + j * 0.34
				k.pipe("body_alu", [v3(x, y, -0.05), v3(x + 0.07, y, -0.08), v3(x + 0.07, y + 0.20, -0.08), v3(x, y + 0.20, -0.05)], 0.006, 6)
		else:
			k.lathe("collar" if i % 3 == 0 else "ivory", v3(x, -0.2, -0.05), v3(x, 3, -0.05), [[0.0, 0.0], [0.022, 0.0], [0.022, 0.16], [0.014, 0.17], [0.011, 1.75], [0.0, 1.76]], 10)
			k.lathe("worn", v3(x, -0.2, -0.05), v3(x, 3, -0.05), [[0.023, 0.02], [0.023, 0.13]], 10)


## A tower of three legs, laced, with the city's antennas on it: how high.
static func _tower(k: StockKit, a: PackedStringArray) -> void:
	var h := num(a, 1, 36.0)
	k.box("concrete", v3(-1.3, -0.3, -1.3), v3(1.3, 0.18, 1.3), 0.02)
	var side := func(y: float) -> float: return lerpf(0.92, 0.30, minf(1.0, y / (h * 0.8)))
	var leg := func(i: int, y: float) -> Vector3:
		var q := Vector2.from_angle(TAU * i / 3.0 + PI / 2) * (side.call(y) as float)
		return v3(q.x, 0.18 + y, q.y)
	var n := int(h / 1.2)
	for i in 3:
		for j in n:
			var y0 := h * j / n
			var y1 := h * (j + 1) / n
			var r := lerpf(0.045, 0.026, float(j) / n)
			k.rod("zinc", leg.call(i, y0), leg.call(i, y1), r, 7)
			k.rod("galv", leg.call(i, y0) if j % 2 else leg.call(i, y1), leg.call((i + 1) % 3, y1) if j % 2 else leg.call((i + 1) % 3, y0), 0.013, 5)
			k.rod("galv", leg.call(i, y1), leg.call((i + 1) % 3, y1), 0.012, 5)
			if j % 5 == 0:
				k.lathe("galv", leg.call(i, y0), leg.call(i, y0) + Vector3.UP, [[r, 0.0], [0.085, 0.0], [0.085, 0.035], [r, 0.035]], 10)
	# The climbing side with its safety cable, and the runs of coax.
	for j in int((h - 1.0) / 0.35):
		var y := 3.2 + j * 0.35
		if y < h:
			var m: Vector3 = (leg.call(0, y) as Vector3).lerp(leg.call(1, y), 0.5)
			k.rod("galv", m - v3(0.0, 0, 0.18), m + v3(0.0, 0, 0.18), 0.010, 5)
	for i in 6:
		var pts := []
		for j in 7:
			var y := lerpf(0.5, h - 2.0 - i * 3.6, j / 6.0)
			var m: Vector3 = (leg.call(1, y) as Vector3).lerp(leg.call(2, y), 0.36 + i * 0.05)
			pts.append(m + v3(0, 0, -0.04))
		k.pipe("jacket", pts, 0.016, 6)
	# Whips at the top on a T, dipoles lower down, two dishes, the lamps.
	var top := v3(0, 0.18 + h, 0)
	k.rod("galv", top + v3(-1.1, -0.2, 0), top + v3(1.1, -0.2, 0), 0.035, 8)
	for x: float in [-1.05, 0.0, 1.05]:
		k.lathe("collar", top + v3(x, -0.3, 0), top + v3(x, 9, 0), [[0.0, 0.0], [0.04, 0.0], [0.04, 0.5], [0.028, 0.55], [0.022, 4.6 if x == 0.0 else 3.6], [0.0, 4.62 if x == 0.0 else 3.62]], 10)
	for q: Array in [[h * 0.86, 0], [h * 0.72, 1], [h * 0.60, 2]]:
		var p: Vector3 = leg.call(q[1], q[0])
		var o := v3(p.x, 0, p.z).normalized()
		for y: float in [0.0, 2.2]:
			k.rod("galv", p + v3(0, y, 0), p + o * 0.95 + v3(0, y, 0), 0.022, 7)
		k.rod("body_alu", p + o * 0.95 + v3(0, -0.6, 0), p + o * 0.95 + v3(0, 3.0, 0), 0.030, 8)
		for j in 4:
			var b := p + o * 0.95 + v3(0, -0.35 + j * 0.85, 0)
			k.pipe("body_alu", [b, b + o * 0.22, b + o * 0.22 + v3(0, 0.42, 0), b + v3(0, 0.42, 0)], 0.012, 6)
	for q: Array in [[h * 0.52, 40.0], [h * 0.44, 200.0]]:
		var o := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(q[1]))
		var c := v3(0, q[0], 0) + o * 0.95
		k.lathe("collar", c, c + o, [[0.0, -0.10], [0.16, -0.09], [0.32, -0.02], [0.45, 0.10], [0.46, 0.10], [0.46, 0.26], [0.0, 0.30]], 22)
		k.rod("galv", c - o * 0.1, v3(0, q[0], 0) + o * 0.4, 0.04, 8)
	for y: float in [h * 0.5, h + 0.12]:
		k.lathe("led_red", v3(0.0 if y > h else 0.5, 0.2 + y, 0), v3(0.0 if y > h else 0.5, 99, 0), [[0.0, 0.0], [0.07, 0.0], [0.08, 0.10], [0.05, 0.20], [0.0, 0.22]], 12)
	# The bridge that carries the cable to the building.
	k.rod("galv", v3(0.0, 2.9, 1.0), v3(0.0, 2.9, 9.2), 0.02, 6)


## A cabin of dressed panels for equipment: width, height, depth. Its door is at -z.
static func _shelter(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 3.0) / 2
	var h := num(a, 2, 2.7)
	var d := num(a, 3, 2.4) / 2
	k.box("concrete", v3(-w - 0.15, -0.1, -d - 0.15), v3(w + 0.15, 0.12, d + 0.15), 0.01)
	k.box("precast", v3(-w, 0.12, -d), v3(w, h, d), 0.01)
	k.box("concrete", v3(-w - 0.08, h, -d - 0.08), v3(w + 0.08, h + 0.14, d + 0.08), 0.02)
	k.box("unit_grey", v3(-0.48, 0.14, -d - 0.012), v3(0.48, 2.24, -d + 0.02), 0.004)
	k.box("worn", v3(0.36, 1.08, -d - 0.05), v3(0.42, 1.24, -d - 0.012), 0.004)
	k.box("sheet_yellow", v3(-0.16, 1.55, -d - 0.016), v3(0.16, 1.80, -d - 0.011), 0.0)
	k.text("ink", "RADIO", 0.05, v3(0, 1.70, -d - 0.018))
	k.text("ink", "FREQUENCY", 0.034, v3(0, 1.625, -d - 0.018))
	for s: float in [-1.0, 1.0]:
		k.box("unit_grey", v3(s * w, 0.9, -0.40), v3(s * (w + 0.42), 2.2, 0.40), 0.02)
		for i in 12:
			k.box("dark", v3(s * (w + 0.42), 1.0 + i * 0.09, -0.34), v3(s * (w + 0.424), 1.04 + i * 0.09, 0.34), 0.0)
	k.box("dark", v3(-0.12, 2.40, -d - 0.14), v3(0.12, 2.52, -d), 0.01)


## A standby generator in its housing: length. Its end is at -z.
static func _generator(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 2.6) / 2
	k.box("concrete", v3(-0.70, -0.1, -l - 0.2), v3(0.70, 0.12, l + 0.2), 0.01)
	k.box("dark", v3(-0.50, 0.12, -l), v3(0.50, 0.42, l), 0.008)
	k.box("unit_grey", v3(-0.52, 0.42, -l + 0.02), v3(0.52, 1.52, l - 0.02), 0.03)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.5, 0.5]:
			k.box("unit_grey", v3(s * 0.52 - 0.006, 0.50, z * l * 0.95 - l * 0.42), v3(s * 0.52 + 0.012, 1.44, z * l * 0.95 + l * 0.42), 0.004)
			k.box("dark", v3(s * 0.535 - 0.01, 0.92, z * l * 0.95 + l * 0.30), v3(s * 0.535 + 0.012, 1.02, z * l * 0.95 + l * 0.34), 0.003)
	for i in 12:
		k.box("dark", v3(-0.40, 0.55 + i * 0.07, -l + 0.012), v3(0.40, 0.58 + i * 0.07, -l + 0.022), 0.0)
	k.rod("rusty", v3(0.2, 1.50, l * 0.6), v3(0.2, 1.80, l * 0.6), 0.05, 12)


## A stop of concrete for a parked car's wheels.
static func _bumper(k: StockKit, _a: PackedStringArray) -> void:
	k.box("precast", v3(-0.9, 0.0, -0.08), v3(0.9, 0.12, 0.08), 0.03)


static func _printer(k: StockKit, _a: PackedStringArray) -> void:
	k.box("ivory", v3(-0.24, 0.0, -0.20), v3(0.24, 0.30, 0.22), 0.015)
	k.box("charcoal", v3(-0.20, 0.03, -0.215), v3(0.20, 0.10, -0.20), 0.004)
	k.box("dark", v3(-0.18, 0.16, -0.205), v3(0.18, 0.21, -0.198), 0.0)
	k.box("sheet_white", v3(-0.12, 0.30, -0.12), v3(0.12, 0.306, 0.14), 0.0)
	k.box("lcd", v3(0.12, 0.24, -0.204), v3(0.21, 0.28, -0.199), 0.0)
