class_name HighWalls
extends RefCounted
## What hangs on the walls of the crews' shops above a person's reach: windows under the roof, a duct, conduit with
## its lamps, and what each trade puts up there. The pieces are named as in Stock: their back is at z = 0, their front
## looks to -z, and x runs to the viewer's left.

const MINE := ["clerestory", "duct", "conduit", "vinyl", "pennants", "clock", "pegboard", "high_shelf", "long_tools", "louver", "tally", "shop_name", "lanes_board"]

const ZONE := "high walls"

## For each trade: [wall, metres along it from its west or back end, height, piece]. n is the back wall, w the one to
## the office, e the outer one. In a banner "|" starts a new line.
const PLACES := {
	"signals": [
		["n", 2.9, 3.35, "shop_name:SIGNAL SHOP:#1f2a33:2.9"], ["n", 10.55, 3.05, "clock"],
		["w", 3.9, 3.30, "pegboard:2.4:wrenches"], ["w", 7.4, 3.05, "high_shelf:2.6:heads"], ["w", 14.0, 4.25, "vinyl:FLASH IT FIRST|THEN OPEN THE DOOR:#c8501e:4.2:0.8"],
		["e", 9.3, 2.96, "lanes_board:2.0"], ["e", 12.8, 3.10, "tally:213"], ["e", 15.4, 3.60, "pennants:3.6"]],
	"dpw": [
		["n", 9.2, 3.75, "shop_name:STREETS DIVISION:#c8561c:4.4"], ["n", 15.2, 3.60, "flag:1.2"], ["n", 21.4, 3.70, "vinyl:SLOW DOWN|WE LIVE HERE TOO:#e0a51a:4.4:1.1"],
		["w", 4.0, 3.20, "long_tools:shovels"], ["w", 7.8, 3.60, "high_shelf:2.8:cones"], ["w", 11.4, 3.15, "clock"], ["w", 15.6, 3.60, "vinyl:SNOW ON ITS WAY|GREASE THE PLOW:#234a78:4.0:1.0"],
		["e", 9.6, 3.40, "tally:87"], ["e", 13.4, 3.60, "pennants:4.6"]],
	"power": [
		["n", 7.0, 3.55, "shop_name:LINE CREW:#1f3a63:3.2"], ["n", 12.6, 3.50, "vinyl:TEST IT. GROUND IT.|THEN TOUCH IT.:#b3261e:4.4:1.1"],
		["w", 4.1, 3.30, "long_tools:hotsticks"], ["w", 7.9, 3.60, "high_shelf:2.8:insulators"], ["w", 11.4, 3.15, "clock"], ["w", 15.7, 3.50, "flag:1.3"],
		["e", 9.8, 3.40, "tally:341"], ["e", 14.6, 3.60, "vinyl:LOOK UP AND LIVE:#e0a51a:4.2:0.8"]],
	"water": [
		["n", 7.0, 3.85, "shop_name:WATER DEPARTMENT:#1c5a86:4.2"], ["n", 11.0, 3.20, "clock"],
		["w", 3.9, 3.30, "pegboard:2.6:pipe"], ["w", 7.6, 3.30, "high_shelf:2.8:couplings"], ["w", 14.9, 3.30, "vinyl:NO SHORING|NO ENTRY:#c8501e:3.6:1.1"],
		["e", 9.6, 3.40, "tally:126"], ["e", 13.0, 3.60, "pennants:3.8"]],
	"paving": [
		["n", 7.0, 3.70, "shop_name:PAVING CREW:#2b2b2e:3.6"], ["n", 12.8, 3.50, "vinyl:HOT MIX. HOT DAY.|DRINK YOUR WATER.:#1c6a8a:4.2:1.1"],
		["w", 4.1, 3.20, "long_tools:rakes"], ["w", 7.9, 3.60, "high_shelf:2.8:cans"], ["w", 11.4, 3.15, "clock"], ["w", 15.7, 3.60, "pennants:4.2"],
		["e", 10.2, 3.40, "tally:58"], ["e", 14.8, 3.50, "vinyl:BACK UP SLOW|SOMEBODY IS BEHIND YOU:#e0a51a:4.2:1.0"]],
	"cell": [
		["n", 3.4, 3.15, "shop_name:TOWER CREW:#27374a:2.7"],
		["w", 3.9, 3.05, "pegboard:2.4:climbing"], ["w", 7.4, 2.95, "high_shelf:2.4:coax"], ["w", 13.8, 3.15, "vinyl:TIED OFF|EVERY FOOT OF THE WAY:#b3261e:3.8:0.9"],
		["e", 9.4, 3.05, "clock"], ["e", 12.0, 3.05, "tally:402"], ["e", 15.2, 3.40, "pennants:3.2"]]}


## Where a wall starts, the turn of what hangs on it, and how long it is before the first big door in it.
static func wall(base: Dictionary, name: String) -> Array:
	var r: Array = base.shop
	match name:
		"n": return [Vector2(r[0], r[1] + 0.17), 180.0, float(base.bays[-1][0]) - 2.75 - r[0]]
		"w": return [Vector2(r[0] + 0.17, r[1]), -90.0, r[3] - r[1]]
		_: return [Vector2(r[2] - 0.17, r[1]), 90.0, r[3] - r[1]]


static func fit(s: Stage) -> void:
	var base: Dictionary = s.place.map.base
	if not PLACES.has(base.trade):
		return
	var tall: float = base.tall
	# A mesh of its own: it need not be drawn from as far as what stands on the floor, and throws no shadow.
	s.zone(ZONE, true, 60.0)
	for q: Array in PLACES[base.trade]:
		_hang(s, base, q[0], q[1], q[2], q[3])
		if q[3] == "clock":
			_hands(s, base, q)
	# Under the roof: daylight along the outer walls, and what brings air and power.
	var sill := tall - 1.95 if tall > 6.2 else tall - 1.70
	var pane := "clerestory:2.0:%.2f" % (0.72 if tall > 6.2 else 0.50)
	for name: String in ["n", "e"]:
		var l: float = wall(base, name)[2]
		var n := int((l - 0.8) / 2.9)
		for i in n:
			_hang(s, base, name, l * (i + 0.5) / n, sill, pane)
	for name: String in ["w", "e", "n"]:
		var l: float = wall(base, name)[2]
		_hang(s, base, name, l / 2.0, tall - 1.05, "conduit:%.1f:%d" % [l - 1.4, 3 if name == "n" else 4])
	var long: float = wall(base, "n")[2]
	_hang(s, base, "n", long / 2.0, tall - 0.52, "duct:%.1f" % (long - 0.5))
	_hang(s, base, "w", 10.0, tall - 0.62, "louver")
	# The same windows from the yard.
	s.zone("yard", false, 260.0)
	for name: String in ["n", "e"]:
		var w := wall(base, name)
		var n := int((float(w[2]) - 0.8) / 2.9)
		for i in n:
			var t: float = float(w[2]) * (i + 0.5) / n
			if name == "n":
				s.stamp(pane + ":out", w[0].x + t, float(base.shop[1]) - 0.155, 0.0, sill)
			else:
				s.stamp(pane + ":out", float(base.shop[2]) + 0.155, w[0].y + t, -90.0, sill)


static func _hang(s: Stage, base: Dictionary, name: String, along: float, y: float, piece: String) -> void:
	var w := wall(base, name)
	var p: Vector2 = w[0] + (Vector2(along, 0) if name == "n" else Vector2(0, along))
	s.stamp(piece, p.x, p.y, w[1], y)


static func _hands(s: Stage, base: Dictionary, q: Array) -> void:
	var w := wall(base, q[0])
	var p: Vector2 = w[0] + (Vector2(q[1], 0) if q[0] == "n" else Vector2(0, q[1]))
	var c := ClockHands.new()
	c.setup(s, Transform3D(Basis(Vector3.UP, deg_to_rad(w[1])), s.place.at(p.x, q[2], p.y)))
	s.place.builder.indoors.add_child(c)


## The hands of a clock on the wall: they show the time of the game.
class ClockHands:
	extends Node3D
	var game: Game
	var _hour: MeshInstance3D
	var _minute: MeshInstance3D
	var _due := 0.0

	func setup(s: Stage, at: Transform3D) -> void:
		game = Party.game
		transform = at
		_hour = _hand(s, 0.105, 0.011, -0.060)
		_minute = _hand(s, 0.158, 0.007, -0.064)

	func _hand(s: Stage, l: float, w: float, z: float) -> MeshInstance3D:
		var k := StockKit.new()
		k.box("ink", Vector3(-w, -0.03, z - 0.002), Vector3(w, l, z), 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = k.whole()
		mi.material_override = s.mat
		mi.visibility_range_end = 40.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		return mi

	func _process(delta: float) -> void:
		_due -= delta
		if _due > 0.0 or game == null:
			return
		_due = 2.0
		show_time(game.signals.clock / 3600.0)

	## Clockwise for who looks at it: about +z, as the face looks to -z.
	func show_time(hours: float) -> void:
		_hour.rotation.z = TAU * fposmod(hours, 12.0) / 12.0
		_minute.rotation.z = TAU * fposmod(hours, 1.0)


# ---------------------------------------------------------------- the pieces

static func v3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func num(a: PackedStringArray, i: int, other: float) -> float:
	return float(a[i]) if a.size() > i else other


static func word(a: PackedStringArray, i: int, other: String) -> String:
	return a[i] if a.size() > i else other


## A window under the roof, its sill at 0: width, height. "out" is the side in the weather.
static func _clerestory(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.0) / 2.0
	var h := num(a, 2, 0.72)
	var out := word(a, 3, "") == "out"
	k.quad("cab_glass" if out else "#c3d3dc", v3(-w, 0, -0.012), v3(w, 0, -0.012), v3(w, h, -0.012), v3(-w, h, -0.012), v3(0, 0, -1))
	for x: float in [-w, -w / 3.0, w / 3.0, w]:
		k.box("alu", v3(x - 0.028, -0.03, -0.045), v3(x + 0.028, h + 0.03, 0.0), 0.003)
	for y: float in [0.0, h]:
		k.box("alu", v3(-w - 0.028, y - 0.028, -0.047), v3(w + 0.028, y + 0.028, 0.0), 0.003)
	k.box("precast", v3(-w - 0.10, -0.09, -0.085), v3(w + 0.10, -0.03, 0.0), 0.004)
	if not out:
		# The middle one tips open by its catch.
		k.box("worn", v3(-0.04, h - 0.075, -0.062), v3(0.04, h - 0.045, -0.045), 0.003)


## A round duct in wound steel along a wall, its middle at 0: length. Grilles look down and out.
static func _duct(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 8.0) / 2.0
	const R := 0.19
	const Z := -0.36
	var line := [[0.0, 0.0], [R, 0.0]]
	var n := int(l * 2.0 / 0.45)
	for i in range(1, n):
		var x := l * 2.0 * i / n
		line.append_array([[R, x - 0.012], [R + 0.006, x], [R, x + 0.012]])
	line.append_array([[R, l * 2.0], [0.0, l * 2.0]])
	k.lathe("galv", v3(-l, 0, Z), v3(l, 0, Z), line, 18)
	var m := maxi(2, roundi(l * 2.0 / 2.6))
	for i in m:
		var x := -l + l * 2.0 * (i + 0.5) / m
		k.lathe("zinc", v3(x - 0.02, 0, Z), v3(x + 1.0, 0, Z), [[R, 0.0], [R + 0.010, 0.0], [R + 0.010, 0.04], [R, 0.04]], 18)
		k.box("zinc", v3(x - 0.02, -0.02, Z + R), v3(x + 0.02, 0.02, 0.0), 0.002)
		k.rod("zinc", v3(x, R, Z), v3(x, R + 0.21, Z), 0.006, 6)
	for i in m - 1:
		var x := -l + l * 2.0 * (i + 1.0) / m
		var keep := k.at
		k.at = keep * Transform3D(Basis(Vector3.RIGHT, 0.75), v3(x, 0, Z))
		k.box("zinc", v3(-0.24, -0.075, -R - 0.022), v3(0.24, 0.075, -R + 0.03), 0.004)
		for j in 5:
			k.box("dark", v3(-0.215, -0.056 + j * 0.025, -R - 0.025), v3(0.215, -0.044 + j * 0.025, -R - 0.021), 0.0)
		k.at = keep


## Pipe with wire in it along a wall, its middle at 0: length, and how many lamps look down from it.
static func _conduit(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 8.0) / 2.0
	var n := int(num(a, 2, 3))
	for y: float in [0.0, 0.055]:
		k.rod("galv", v3(-l, y, -0.03), v3(l, y, -0.03), 0.0135, 8)
	var m := maxi(2, roundi(l * 2.0 / 1.8))
	for i in m + 1:
		var x := -l + 0.05 + (l * 2.0 - 0.1) * i / m
		k.box("zinc", v3(x - 0.012, -0.035, -0.047), v3(x + 0.012, 0.09, 0.0), 0.002)
	for i in n:
		var x := -l + l * 2.0 * (i + 0.5) / n
		k.box("galv", v3(x - 0.06, -0.045, -0.068), v3(x + 0.06, 0.10, 0.0), 0.004)
		k.rod("galv", v3(x, 0.02, -0.06), v3(x, 0.02, -0.24), 0.012, 8)
		k.lathe("charcoal", v3(x, 0.05, -0.30), v3(x, -1.0, -0.30), [[0.0, 0.0], [0.055, 0.0], [0.065, 0.05], [0.13, 0.11], [0.145, 0.15], [0.137, 0.15], [0.122, 0.115]], 18)
		k.lathe("lens", v3(x, -0.075, -0.30), v3(x, -1.0, -0.30), [[0.122, 0.0], [0.09, 0.012], [0.0, 0.018]], 18)


## Vinyl on the wall with a rope through its eyes, its foot at 0: lines, color, width, height.
static func _vinyl(k: StockKit, a: PackedStringArray) -> void:
	var lines := word(a, 1, "").split("|")
	var paint := word(a, 2, "#c8501e")
	var w := num(a, 3, 3.6) / 2.0
	var h := num(a, 4, 1.0)
	var dark := Color.html(paint).get_luminance() < 0.32
	# It hangs a little loose.
	const N := 16
	var bulge := func(x: float) -> float: return -0.014 - 0.012 * sin(x / w * 5.0) * sin(x / w * 5.0)
	for i in N:
		var x0 := -w + w * 2.0 * i / N
		var x1 := -w + w * 2.0 * (i + 1) / N
		k.quad(paint, v3(x0, 0, bulge.call(x0)), v3(x1, 0, bulge.call(x1)), v3(x1, h, bulge.call(x1)), v3(x0, h, bulge.call(x0)), v3(0, 0, -1))
	var ink := "sheet_white" if dark else "ink"
	for y: float in [0.05, h - 0.062]:
		k.box(ink, v3(-w + 0.06, y, -0.030), v3(w - 0.06, y + 0.012, -0.0285), 0.0)
	var room := (h - 0.22) / lines.size()
	for i in lines.size():
		k.text(ink, lines[i], room * (0.66 if i == 0 else 0.56), v3(0, h - 0.11 - room * (i + 0.5), -0.031), w * 2.0 - 0.4)
	for sx: float in [-1.0, 0.0, 1.0]:
		for y: float in [0.03, h - 0.03]:
			var p := v3(sx * (w - 0.03), y, -0.030)
			k.lathe("brass", p, p + v3(0, 0, -1), [[0.007, 0.0], [0.016, 0.0], [0.016, 0.003], [0.007, 0.004]], 10)
		k.rod("ivory", v3(sx * (w - 0.03), h - 0.03, -0.030), v3(sx * (w - 0.03) + sx * 0.05, h + 0.09, -0.010), 0.004, 5)
		k.lathe("worn", v3(sx * (w - 0.03) + sx * 0.05, h + 0.09, 0), v3(sx * (w - 0.03) + sx * 0.05, h + 0.09, -1), [[0.006, 0.0], [0.006, 0.03], [0.012, 0.032], [0.0, 0.036]], 6)


## Small flags on a slack line, its ends at 0: length.
static func _pennants(k: StockKit, a: PackedStringArray) -> void:
	var l := num(a, 1, 4.0) / 2.0
	var hang := func(x: float) -> Vector3: return v3(x, -0.30 * (1.0 - x * x / (l * l)), -0.03)
	var n := int(l * 2.0 / 0.24)
	for i in n:
		var p: Vector3 = hang.call(-l + l * 2.0 * i / n)
		var q: Vector3 = hang.call(-l + l * 2.0 * (i + 1) / n)
		k.rod("ivory", p, q, 0.004, 5)
		var foot := (p + q) / 2.0 + v3(0, -0.26, -0.012 - 0.01 * (i % 3))
		k.tri(["sheet_orange", "sheet_white", "sheet_yellow"][i % 3], [p.lerp(q, 0.08), p.lerp(q, 0.92), foot], [v3(0, 0, -1), v3(0, 0, -1), v3(0, 0, -1)])
	for s: float in [-1.0, 1.0]:
		k.lathe("worn", v3(s * l, 0, 0), v3(s * l, 0, -1), [[0.007, 0.0], [0.007, 0.03], [0.018, 0.034], [0.0, 0.040]], 8)


## A plain round clock, its middle at 0. Its hands are put on by themselves.
static func _clock(k: StockKit, _a: PackedStringArray) -> void:
	k.lathe("charcoal", v3(0, 0, 0), v3(0, 0, -1), [[0.0, 0.0], [0.205, 0.0], [0.215, 0.015], [0.215, 0.060], [0.205, 0.070], [0.195, 0.064], [0.195, 0.052]], 32)
	k.lathe("pvc_white", v3(0, 0, -0.040), v3(0, 0, -1), [[0.196, 0.0], [0.196, 0.012], [0.0, 0.012]], 32)
	for i in 60:
		var a := TAU * i / 60.0
		var d := v3(sin(a), cos(a), 0)
		var big := i % 5 == 0
		k.bar("ink", d * (0.160 if big else 0.175) + v3(0, 0, -0.0535), d * 0.186 + v3(0, 0, -0.0535), 0.009 if big else 0.003, 0.002)
	for i in 4:
		var a := TAU * i / 4.0
		k.text("ink", str([12, 3, 6, 9][i]), 0.034, v3(-sin(a) * 0.128, cos(a) * 0.128, -0.055))
	k.lathe("ink", v3(0, 0, -0.052), v3(0, 0, -1), [[0.012, 0.0], [0.012, 0.016], [0.0, 0.018]], 12)


## The name of the shop on a board of its own, its foot at 0: text, color, width.
static func _shop_name(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 3, 3.0) / 2.0
	const H := 0.62
	k.box("galv", v3(-w - 0.02, -0.02, -0.030), v3(w + 0.02, H + 0.02, 0.0), 0.004)
	k.box(word(a, 2, "#1f2a33"), v3(-w, 0, -0.036), v3(w, H, -0.028), 0.003)
	for y: float in [0.045, H - 0.060]:
		k.box("sheet_white", v3(-w + 0.05, y, -0.0375), v3(w - 0.05, y + 0.015, -0.036), 0.0)
	k.text("sheet_white", word(a, 1, ""), 0.29, v3(0, H / 2.0, -0.0385), w * 2.0 - 0.36)
	for sx: float in [-1.0, 1.0]:
		k.lathe("worn", v3(sx * (w - 0.06), H / 2.0, -0.036), v3(sx * (w - 0.06), H / 2.0, -1), [[0.016, 0.0], [0.013, 0.006], [0.0, 0.008]], 8)


## How long nobody has been hurt, on cards that are turned by hand; its foot at 0: days.
static func _tally(k: StockKit, a: PackedStringArray) -> void:
	k.box("sheet_green", v3(-0.62, 0, -0.024), v3(0.62, 0.86, 0.0), 0.004)
	k.box("sheet_white", v3(-0.59, 0.03, -0.0255), v3(0.59, 0.60, -0.023), 0.0)
	k.text("sheet_white", "SAFETY FIRST", 0.12, v3(0, 0.73, -0.026), 1.1)
	k.text("ink", "THIS SHOP HAS WORKED", 0.050, v3(0, 0.545, -0.027), 1.1)
	k.text("ink", "DAYS WITH NOBODY HURT", 0.050, v3(0, 0.085, -0.027), 1.1)
	var d := word(a, 1, "100").lpad(3, "0")
	for i in 3:
		var x := 0.23 - i * 0.23
		k.box("ink", v3(x - 0.095, 0.17, -0.034), v3(x + 0.095, 0.46, -0.0255), 0.003)
		k.text("sheet_white", d[i], 0.19, v3(x, 0.315, -0.0350))
		for s: float in [-1.0, 1.0]:
			k.lathe("worn", v3(x + s * 0.05, 0.445, -0.034), v3(x + s * 0.05, 0.445, -1), [[0.008, 0.0], [0.008, 0.012], [0.0, 0.013]], 8)


## The plan of a crossing as the signal shop keeps it: its foot at 0, its width.
static func _lanes_board(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.0) / 2.0
	var h := w * 1.3
	k.box("alu", v3(-w - 0.03, -0.03, -0.022), v3(w + 0.03, h + 0.03, 0.0), 0.004)
	k.box("#2f5d44", v3(-w, 0, -0.025), v3(w, h, -0.020), 0.0)
	var c := v3(0, h * 0.46, -0.027)
	k.box("charcoal", v3(-w * 0.94, c.y - 0.19, -0.0265), v3(w * 0.94, c.y + 0.19, -0.025), 0.0)
	k.box("charcoal", v3(-0.19, 0.05, -0.0268), v3(0.19, h - 0.20, -0.025), 0.0)
	for s: float in [-1.0, 1.0]:
		for i in 7:
			var t := 0.26 + i * 0.09
			if t + 0.05 < w * 0.94:
				k.box("sheet_yellow", v3(s * t - 0.025, c.y - 0.006, -0.0280), v3(s * t + 0.025, c.y + 0.006, -0.0265), 0.0)
			if t + 0.05 < h * 0.44 - 0.12:
				k.box("sheet_yellow", v3(-0.006, c.y + s * t - 0.025, -0.0280), v3(0.006, c.y + s * t + 0.025, -0.0265), 0.0)
		k.box("sheet_white", v3(s * 0.225 - 0.012, c.y - 0.19 if s > 0.0 else c.y, -0.0280), v3(s * 0.225 + 0.012, c.y if s > 0.0 else c.y + 0.19, -0.0265), 0.0)
	for i in 8:
		# Numbered magnets for the phases.
		var q := Vector2.from_angle(TAU * (i + 0.5) / 8.0) * 0.33
		k.lathe("sheet_white" if i % 2 else "sheet_orange", v3(q.x, c.y + q.y, -0.026), v3(q.x, c.y + q.y, -1), [[0.045, 0.0], [0.045, 0.006], [0.0, 0.007]], 16)
		k.text("ink", str(i + 1), 0.042, v3(q.x, c.y + q.y, -0.0340))
	k.text("sheet_white", "PHASES BY NUMBER", 0.075, v3(0, h - 0.10, -0.027), w * 1.8)


## A fan in the wall behind slats, its middle at 0.
static func _louver(k: StockKit, _a: PackedStringArray) -> void:
	k.box("zinc", v3(-0.42, -0.26, -0.05), v3(0.42, 0.26, 0.0), 0.004)
	k.box("dark", v3(-0.38, -0.22, -0.056), v3(0.38, 0.22, -0.048), 0.0)
	for i in 8:
		var y := -0.20 + i * 0.055
		k.quad("zinc", v3(-0.38, y, -0.085), v3(0.38, y, -0.085), v3(0.38, y + 0.05, -0.056), v3(-0.38, y + 0.05, -0.056), v3(0, 0.5, -0.87))


## Punched board with the tools of a trade on hooks, its foot at 0: width, whose.
static func _pegboard(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.4) / 2.0
	const H := 0.92
	var whose := word(a, 2, "wrenches")
	k.box("ivory", v3(-w, 0, -0.018), v3(w, H, -0.010), 0.0)
	for y: float in [0.0, H - 0.03]:
		k.box("wood", v3(-w - 0.01, y, -0.026), v3(w + 0.01, y + 0.03, 0.0), 0.002)
	for s: float in [-1.0, 1.0]:
		k.box("wood", v3(s * w - 0.015, 0, -0.026), v3(s * w + 0.015, H, 0.0), 0.002)
	for i in int(w * 2.0 / 0.10):
		for j in 8:
			var p := v3(-w + 0.06 + i * 0.10, 0.09 + j * 0.10, -0.0185)
			k.quad("dark", p + v3(-0.005, -0.005, 0), p + v3(0.005, -0.005, 0), p + v3(0.005, 0.005, 0), p + v3(-0.005, 0.005, 0), v3(0, 0, -1))
	var n := int(w * 2.0 / 0.17)
	for i in n:
		var x := -w + 0.12 + (w * 2.0 - 0.24) * i / maxf(n - 1, 1.0)
		var big := 1.0 - 0.45 * i / n
		k.rod("worn", v3(x, 0.80, -0.018), v3(x, 0.805, -0.065), 0.004, 5)
		match whose:
			"wrenches":
				_wrench(k, v3(x, 0.79, -0.045), 0.62 * big, i % 3 == 2)
			"pipe":
				if i % 3 == 0:
					_pipe_wrench(k, v3(x, 0.79, -0.05), 0.66 * big + 0.10)
				else:
					_wrench(k, v3(x, 0.79, -0.045), 0.58 * big, true)
			_:
				# Ropes, slings and rings for who goes up.
				var tone: String = ["sheet_orange", "pvc_blue", "ivory", "sheet_red"][i % 4]
				if i % 2:
					for r in 3:
						_line(k, tone, [v3(x - 0.012 * r, 0.80, -0.05), v3(x - 0.05 - 0.01 * r, 0.52, -0.055 - 0.008 * r), v3(x, 0.26 - 0.03 * r, -0.05), v3(x + 0.05 + 0.01 * r, 0.52, -0.055 - 0.008 * r), v3(x + 0.012 * r, 0.80, -0.05)], 0.007, 5)
				else:
					for r in 3:
						var y := 0.755 - r * 0.115
						_line(k, "worn", [v3(x - 0.028, y + 0.04, -0.05), v3(x - 0.028, y - 0.03, -0.05), v3(x, y - 0.055, -0.05), v3(x + 0.028, y - 0.03, -0.05), v3(x + 0.028, y + 0.04, -0.05), v3(x, y + 0.055, -0.05), v3(x - 0.028, y + 0.04, -0.05)], 0.006, 5)


## Rods end to end: thin enough that their joints need no balls.
static func _line(k: StockKit, mat: String, pts: Array, r: float, segs: int) -> void:
	for i in pts.size() - 1:
		k.rod(mat, pts[i], pts[i + 1], r, segs)


## A wrench hanging from its upper end at p: how long, and whether it has a jaw below or a ring.
static func _wrench(k: StockKit, p: Vector3, l: float, ring: bool) -> void:
	k.lathe("worn", p + v3(0, 0, 0.006), p + v3(0, 0, -1), [[0.012, 0.0], [0.024, 0.0], [0.024, 0.012], [0.012, 0.012]], 12)
	k.box("worn", p + v3(-0.011, -l + 0.03, -0.004), p + v3(0.011, -0.02, 0.004), 0.002)
	if ring:
		k.lathe("worn", p + v3(0, -l, 0.007), p + v3(0, -l, -1), [[0.018, 0.0], [0.034, 0.0], [0.034, 0.014], [0.018, 0.014]], 12)
	else:
		for s: float in [-1.0, 1.0]:
			k.bar("worn", p + v3(s * 0.008, -l + 0.035, 0), p + v3(s * 0.030, -l - 0.030, 0), 0.018, 0.012)


static func _pipe_wrench(k: StockKit, p: Vector3, l: float) -> void:
	k.box("yard_red", p + v3(-0.016, -l + 0.12, -0.010), p + v3(0.016, 0.0, 0.010), 0.004)
	k.box("worn", p + v3(-0.024, -l, -0.012), p + v3(0.020, -l + 0.13, 0.012), 0.003)
	k.box("worn", p + v3(0.022, -l + 0.02, -0.010), p + v3(0.045, -l + 0.16, 0.010), 0.003)
	k.box("worn", p + v3(-0.030, -l - 0.022, -0.012), p + v3(0.075, -l + 0.004, 0.012), 0.004)
	k.lathe("worn", p + v3(0.012, -l + 0.125, 0), p + v3(0.012, 1, 0), [[0.0, 0.0], [0.020, 0.0], [0.020, 0.022], [0.0, 0.022]], 10)


## A shelf on brackets with what is not needed every day, its board at 0: width, what.
static func _high_shelf(k: StockKit, a: PackedStringArray) -> void:
	var w := num(a, 1, 2.6) / 2.0
	var what := word(a, 2, "cans")
	k.box("ply", v3(-w, -0.022, -0.42), v3(w, 0.0, -0.005), 0.002)
	k.box("wood", v3(-w, 0.0, -0.42), v3(w, 0.035, -0.402), 0.002)
	var n := maxi(2, roundi(w * 2.0 / 0.9)) + 1
	for i in n:
		var x := -w + 0.12 + (w * 2.0 - 0.24) * i / (n - 1)
		k.box("yard_grey", v3(x - 0.015, -0.36, -0.014), v3(x + 0.015, -0.022, 0.0), 0.002)
		k.box("yard_grey", v3(x - 0.015, -0.040, -0.38), v3(x + 0.015, -0.022, 0.0), 0.002)
		k.bar("yard_grey", v3(x, -0.33, -0.010), v3(x, -0.034, -0.34), 0.012, 0.022)
	var x := -w + 0.20
	var i := 0
	var keep := k.at
	while x < w - 0.12:
		var step := 0.34
		var lean := k.rng.randf_range(-0.25, 0.25)
		match what:
			"heads":
				# Single sections and boxes of lamps.
				if i % 3 == 1:
					_box_of(k, x, 0.15, 0.26, i)
				else:
					k.box("yard_yellow" if i % 2 else "gloss_black", v3(x - 0.15, 0.004, -0.33), v3(x + 0.15, 0.36, -0.13), 0.012)
					var tint: String = ["#4a0c0a", "#4d3408", "#0a3a26"][i % 3]
					k.lathe(tint, v3(x, 0.18, -0.33), v3(x, 0.18, -1), [[0.128, 0.0], [0.09, 0.014], [0.0, 0.02]], 20)
					k.lathe("dark", v3(x, 0.18, -0.33), v3(x, 0.18, -1), [[0.130, 0.0], [0.140, 0.0], [0.140, 0.05], [0.130, 0.05]], 20)
				step = 0.36
			"cones":
				if i % 3 == 2:
					_box_of(k, x, 0.17, 0.28, i)
				else:
					k.at = keep * Transform3D(Basis(Vector3.UP, lean), v3(x, 0.0, -0.21))
					for j in 3:
						k.lathe("cone", v3(0, 0.03 + j * 0.045, 0), v3(0, 9, 0), [[0.105, 0.0], [0.022, 0.40], [0.0, 0.40]], 14)
					k.box("cone", v3(-0.135, 0.0, -0.135), v3(0.135, 0.03, 0.135), 0.004)
					k.at = keep
			"insulators":
				k.at = keep * Transform3D(Basis(), v3(x, 0.0, -0.21))
				if i % 4 == 3:
					k.at = keep
					_box_of(k, x, 0.16, 0.24, i)
				else:
					var line := [[0.0, 0.0], [0.045, 0.0], [0.045, 0.03]]
					for j in 4:
						line.append_array([[0.050, 0.05 + j * 0.055], [0.098 - j * 0.008, 0.055 + j * 0.055], [0.048, 0.085 + j * 0.055]])
					line.append_array([[0.038, 0.29], [0.0, 0.30]])
					k.turn("glaze" if i % 2 else "glaze_grey", Vector3.ZERO, line, 16)
				k.at = keep
				step = 0.27
			"couplings":
				if i % 3 == 2:
					_box_of(k, x, 0.16, 0.22, i)
				else:
					var r := 0.10 + 0.03 * (i % 2)
					k.lathe("ductile" if i % 2 else "pvc_blue", v3(x, r + 0.02, -0.33), v3(x, r + 0.02, 1), [[r * 0.75, 0.0], [r + 0.02, 0.0], [r + 0.02, 0.03], [r, 0.035], [r, 0.20], [r + 0.02, 0.205], [r + 0.02, 0.235], [r * 0.75, 0.235], [r * 0.75, 0.0]], 18)
			"coax":
				var r := 0.17
				for j in 3:
					k.lathe("jacket", v3(x, 0.0 + j * 0.036, -0.21), v3(x, 9, -0.21), [[r - 0.05, 0.0], [r - 0.01, 0.004], [r, 0.018], [r - 0.01, 0.034], [r - 0.05, 0.036]], 20)
				for t: float in [0.6, 2.7, 4.8]:
					k.box("tape", v3(x + cos(t) * (r - 0.02) - 0.02, 0.0, -0.21 + sin(t) * (r - 0.02) - 0.02), v3(x + cos(t) * (r - 0.02) + 0.02, 0.115, -0.21 + sin(t) * (r - 0.02) + 0.02), 0.003)
				if i % 2:
					_box_of(k, x, 0.13, 0.20, i, 0.112)
				step = 0.40
			_:
				k.lathe(["pvc_white", "yard_red", "ink", "galv"][i % 4], v3(x, 0.0, -0.21), v3(x, 9, -0.21), [[0.0, 0.0], [0.105, 0.0], [0.118, 0.26], [0.124, 0.26], [0.124, 0.28], [0.0, 0.285]], 18)
				k.lathe("sheet_white", v3(x, 0.06, -0.21), v3(x, 9, -0.21), [[0.110, 0.0], [0.117, 0.13]], 18)
				step = 0.29
		x += step
		i += 1


## A carton with its tape: half its width, and its height, from `y` up.
static func _box_of(k: StockKit, x: float, half: float, h: float, i: int, y := 0.0) -> void:
	k.box("card" if i % 2 else "card_dark", v3(x - half, y, -0.36), v3(x + half, y + h, -0.08), 0.004)
	k.box("tape", v3(x - 0.025, y + h * 0.6, -0.3615), v3(x + 0.025, y + h + 0.001, -0.359), 0.0)
	k.box("paper", v3(x - half * 0.7, y + h * 0.18, -0.3615), v3(x - half * 0.7 + 0.09, y + h * 0.18 + 0.06, -0.359), 0.0)


## Long tools lying on pegs, one above the other, the lowest at 0: which.
static func _long_tools(k: StockKit, a: PackedStringArray) -> void:
	var which := word(a, 1, "shovels")
	var h := 1.05
	for x: float in [-0.95, 0.95]:
		k.box("wood", v3(x - 0.045, -0.08, -0.03), v3(x + 0.045, h, 0.0), 0.003)
	for i in 6:
		var y := i * 0.185
		for x: float in [-0.95, 0.95]:
			_line(k, "worn", [v3(x, y - 0.022, -0.03), v3(x, y - 0.024, -0.13), v3(x, y + 0.012, -0.145)], 0.008, 6)
		var p := v3(0, y, -0.085)
		var s := 1.0 if i % 2 else -1.0
		match which:
			"hotsticks":
				var l := 1.55 - 0.08 * i
				k.rod("sheet_yellow", p + v3(-l, 0, 0), p + v3(l, 0, 0), 0.017, 10)
				for t: float in [-0.62, -0.60, 0.30]:
					k.lathe("cone", p + v3(t * l, 0, 0), p + v3(9, 0, 0), [[0.0175, 0.0], [0.022, 0.004], [0.022, 0.030], [0.0175, 0.034]], 10)
				k.lathe("worn", p + v3(s * l, 0, 0), p + v3(s * 9, 0, 0), [[0.021, -0.04], [0.021, 0.02], [0.010, 0.03], [0.010, 0.10], [0.0, 0.10]], 10)
				_line(k, "worn", [p + v3(s * (l + 0.09), 0, 0), p + v3(s * (l + 0.12), 0.045, 0), p + v3(s * (l + 0.075), 0.065, 0)], 0.007, 6)
			"rakes":
				k.rod("body_alu" if i % 2 else "oak", p + v3(-1.0, 0, 0), p + v3(1.0, 0, 0), 0.015, 8)
				if i % 2:
					k.box("worn", p + v3(s * 1.0 - 0.05, -0.085, -0.012), p + v3(s * 1.0 + 0.05, 0.085, 0.0), 0.003)
				else:
					k.box("worn", p + v3(s * 1.0 - 0.012, -0.085, -0.020), p + v3(s * 1.0 + 0.012, 0.085, 0.004), 0.003)
					for j in 7:
						k.rod("worn", p + v3(s * 1.0, -0.078 + j * 0.026, -0.010), p + v3(s * 1.07, -0.078 + j * 0.026, -0.018), 0.004, 5)
			_:
				k.rod("oak", p + v3(-0.80, 0, 0), p + v3(0.95, 0, 0) if s > 0.0 else p + v3(0.80, 0, 0), 0.016, 8)
				if s < 0.0:
					k.rod("oak", p + v3(-0.95, 0, 0), p + v3(-0.80, 0, 0), 0.016, 8)
				# A blade at one end and a grip at the other.
				k.box("yard_grey" if i % 3 else "yard_green", p + v3(s * 1.13 - 0.18, -0.082, -0.012), p + v3(s * 1.13 + 0.14, 0.082, -0.002), 0.004)
				k.rod("dark", p + v3(-s * 0.90, -0.06, 0), p + v3(-s * 0.90, 0.06, 0), 0.013, 8)
