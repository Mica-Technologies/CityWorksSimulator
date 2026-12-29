class_name Cruiser
extends RefCounted
## The shape of the city's patrol car, "police" to Vehicles: a tall wagon with a push bar, a lamp at each windshield
## pillar, plain steel wheels, and the department's paint. The player's, the ones in the traffic and the ones in the yard
## are this one. What flashes, and the number of a car, are put on by whoever has it.

const BLUE := "#15306b"
const NAVY := "tone:0d1a3a"                  # in front of the doors and behind them; the doors and the roof are white
const GOLD := "#d9a010"
const COLORS := [BLUE, GOLD, BLUE]           # stripe, line and letters, unless the map says otherwise
const BAR := Vector3(0, 1.805, 0.10)         # the middle of the light bar's foot


static func _col(i: int) -> Color:
	return Color.html(Maps.livery("police", COLORS)[i]).srgb_to_linear()


## The dark ends of the car: a deep shade of the stripe where the map has a color of its own.
static func _dark() -> String:
	var own: Array = Maps.livery("police", COLORS)
	return NAVY if own == COLORS else "tone:" + Color.html(own[0]).darkened(0.45).to_html(false)


static func shape() -> Dictionary:
	var l: float = Vehicles.LENGTH.police / 2.0
	return {"l": l, "w": 0.965, "sill": 0.30, "r": 0.385, "axles": [-l + 0.92, l - 1.00], "lean": 0.17, "taper": 0.08, "mirrors": "trim", "masked": true, "tone": [_dark(), -l + 1.39, l - 1.385, true],
		"belt": [[-l, 0.945], [-l + 0.10, 1.045], [-l + 0.50, 1.09], [-l + 1.10, 1.12], [l - 0.9, 1.15], [l, 1.12]],
		"roof": [[-l + 1.08, 1.10], [-l + 1.50, 1.43], [-l + 1.92, 1.69], [-l + 2.45, 1.765], [l - 0.62, 1.745], [l - 0.30, 1.56], [l - 0.03, 1.11]],
		"screen": [-l + 1.08, -l + 1.87], "back": [l - 0.42, l - 0.03], "glass": [-l + 1.50, l - 0.42], "posts": [0.075, l - 1.30], "seams": [[-l + 1.39, 0.0], [0.07, -0.14], [l - 1.385, -0.14]]}


static func mesh() -> ArrayMesh:
	var kit := {}
	build(kit)
	return Fleet._commit(kit)


static func build(kit: Dictionary) -> void:
	var p := shape()
	var l: float = p.l
	Vehicles.body(kit, p)
	Fleet._nose(kit, l, 0.95, 0.62, 0.97, 0.43, false, "", _dark())
	for s: float in [-1.0, 1.0]:
		for z: float in p.axles:
			steel_wheel(kit, Vector3(s * 0.835, p.r, z), p.r, 0.235)
			Coachwork._flare(kit, s * 0.957, p.r, z, 0.437)
		Coachwork.pillow(kit, "trim", Vector3(s * 0.955 - 0.025, 0.33, -1.02), Vector3(s * 0.955 + 0.025, 0.44, 0.95), 0.015, 0.012, 2)
		Hardware.tube(kit, "trim", [Vector3(s * 0.64, 1.735, -0.30), Vector3(s * 0.64, 1.79, -0.18), Vector3(s * 0.64, 1.79, l - 0.95), Vector3(s * 0.64, 1.725, l - 0.80)], [0.016, 0.016, 0.016, 0.016], 6)
		# The lamp an officer turns by hand, at the foot of the pillar.
		Hardware.tube(kit, "trim", [Vector3(s * 0.80, 1.23, -1.02), Vector3(s * 0.90, 1.27, -1.08)], [0.014, 0.014], 6)
		Coachwork.lathe(kit, "steel", Vector3(s * 0.92, 1.29, -1.02), Vector3(0, 0, -1), [[0.0, -0.03], [0.05, 0.0], [0.075, 0.07], [0.075, 0.10]], 14)
		Coachwork.lathe(kit, "col:dfe6ea", Vector3(s * 0.92, 1.29, -1.02), Vector3(0, 0, -1), [[0.070, 0.094], [0.045, 0.104], [0.0, 0.108]], 14)
		Coachwork.lathe(kit, "tail", Vector3(s * 0.74, 0.50, l + 0.072), Vector3.BACK, [[0.036, 0.0], [0.034, 0.008], [0.0, 0.010]], 10)
		Coachwork.lathe(kit, "steel", Vector3(s * 0.56, 0.31, l - 0.06), Vector3.BACK, [[0.042, 0.0], [0.042, 0.12], [0.034, 0.12], [0.034, 0.02], [0.0, 0.02]], 12)
	# The push bar: two uprights with a rubber face each, and rails between them round the grille.
	var f := -l - 0.17
	for x: float in [-0.33, 0.33]:
		Coachwork.pillow(kit, "trim", Vector3(x - 0.035, 0.40, f - 0.045), Vector3(x + 0.035, 0.98, f + 0.055), 0.02, 0.012, 2)
		Vehicles.block(kit, "trim", Vector3(x - 0.028, 0.44, f - 0.058), Vector3(x + 0.028, 0.94, f - 0.040))
	for y: float in [0.50, 0.90]:
		Hardware.tube(kit, "trim", [Vector3(-0.33, y, f), Vector3(0.33, y, f)], [0.022, 0.022], 8)
	for s: float in [-1.0, 1.0]:
		Hardware.tube(kit, "trim", [Vector3(s * 0.33, 0.90, f), Vector3(s * 0.62, 0.88, f + 0.03), Vector3(s * 0.70, 0.80, f + 0.055), Vector3(s * 0.70, 0.58, f + 0.055), Vector3(s * 0.62, 0.50, f + 0.03), Vector3(s * 0.33, 0.50, f)], [0.018, 0.018, 0.018, 0.018, 0.018, 0.018], 8)
	# Behind: the bumper, the valance, the handle and the wiper of the door, its plate in a frame.
	Coachwork.pillow(kit, _dark(), Vector3(-0.90, 0.42, l - 0.12), Vector3(0.90, 0.62, l + 0.075), 0.06, 0.025)
	Coachwork.pillow(kit, "trim", Vector3(-0.90, 0.62, l - 0.10), Vector3(0.90, 0.640, l + 0.060), 0.05, 0.006, 2)
	Coachwork.pillow(kit, "trim", Vector3(-0.82, 0.29, l - 0.12), Vector3(0.82, 0.43, l + 0.05), 0.05, 0.02)
	Vehicles.block(kit, "trim", Vector3(-0.20, 0.645, l - 0.002), Vector3(0.20, 0.83, l + 0.003))
	Coachwork.pillow(kit, "trim", Vector3(-0.16, 0.838, l - 0.01), Vector3(0.16, 0.870, l + 0.022), 0.01, 0.008, 2)
	Hardware.tube(kit, "trim", [Vector3(0.0, 1.155, l - 0.035), Vector3(-0.38, 1.19, l - 0.060)], [0.010, 0.007], 5)
	# The light bar: a dark foot on two stands, red lenses on the driver's side and blue on the other, clear at its ends.
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "trim", BAR + Vector3(s * 0.46 - 0.03, -0.05, -0.06), BAR + Vector3(s * 0.46 + 0.03, 0.01, 0.06))
		for i in 2:
			var x := s * (0.147 + i * 0.287)
			Coachwork.pillow(kit, "col:6a0c0e" if s < 0.0 else "col:0c1f6e", BAR + Vector3(x - 0.138, 0.030, -0.13), BAR + Vector3(x + 0.138, 0.105, 0.13), 0.03, 0.02)
	Coachwork.pillow(kit, "trim", BAR + Vector3(-0.60, 0.0, -0.14), BAR + Vector3(0.60, 0.035, 0.14), 0.04, 0.01, 2)
	# A whip on the roof and a low one behind it.
	Coachwork.lathe(kit, "trim", Vector3(0.36, 1.745, 1.30), Vector3.UP, [[0.030, 0.0], [0.022, 0.03], [0.004, 0.035], [0.003, 0.52], [0.0, 0.52]], 8)
	_paint(kit, l)


## A plain black wheel of pressed steel with holes round it and a bright cap.
static func steel_wheel(kit: Dictionary, at: Vector3, r: float, w: float) -> void:
	var s := signf(at.x)
	var way := Vector3(s, 0, 0)
	var h := w / 2.0
	Vehicles.hub(kit, at, r)
	Coachwork.tyre(kit, at, r, w)
	Coachwork.lathe(kit, "wheel:4", at, way, [[r * 0.70, h - 0.012], [r * 0.67, h + 0.004], [r * 0.61, h - 0.045], [r * 0.40, h - 0.050], [r * 0.28, h - 0.010], [0.0, h - 0.010]], 20)
	for i in 10:
		var a := TAU * i / 10.0
		Coachwork.lathe(kit, "wheel:6", at + Vector3(0, sin(a), cos(a)) * r * 0.51, way, [[r * 0.055, h - 0.044], [0.0, h - 0.044]], 7)
	Coachwork.lathe(kit, "wheel:1", at, way, [[r * 0.24, h - 0.010], [r * 0.22, h + 0.012], [r * 0.10, h + 0.022], [0.0, h + 0.022]], 14)
	Coachwork.lathe(kit, "wheel:3", at, -way, [[r * 0.70, h - 0.03], [0.0, h - 0.03]], 12)
	kit.erase(Vehicles.HUB)


## A band that rises to the back and its thin line of gold, the name of the department, and a badge on the front doors.
static func _paint(kit: Dictionary, l: float) -> void:
	var blue := _col(0)
	var gold := _col(1)
	var sheet := func(c: Color) -> Color: return Color(c, Fleet.SHEETING)
	for s: float in [-1.0, 1.0]:
		for q: Array in [[blue, 0.0, 0.105], [gold, 0.120, 0.138]]:
			for z: Array in [[-1.03, 0.94, 0.545, 0.545]]:
				var c := [Vector3(s * 0.968, z[2] + q[1], z[0]), Vector3(s * 0.968, z[3] + q[1], z[1]), Vector3(s * 0.968, z[3] + q[2], z[1]), Vector3(s * 0.968, z[2] + q[2], z[0])]
				if s < 0.0:
					c.reverse()
				Fleet._tint(kit, sheet.call(q[0]), c[0], c[1], c[2], c[3])
		Fleet._text(kit, "POLICE", 0.215, Fleet.out(s, 0.968, 0.835, 0.42), _col(2), 1.05)
		Fleet._text(kit, "CITY OF " + Maps.city().to_upper(), 0.050, Fleet.out(s, 0.9705, 0.597, 0.0), Color(0.9, 0.9, 0.86), 1.5)
		badge(kit, Fleet.out(s, 0.968, 0.875, -0.60), 0.125)
	Fleet._text(kit, "POLICE", 0.105, Transform3D(Basis.IDENTITY, Vector3(0, 0.965, l + 0.004)), Color(0.9, 0.9, 0.86), 0.70)
	Fleet._text(kit, "HOLLENROOK", 0.036, Transform3D(Basis.IDENTITY, Vector3(-0.42, 0.735, l + 0.004)), Color(0.62, 0.64, 0.66))
	Fleet._text(kit, "HL 9", 0.036, Transform3D(Basis.IDENTITY, Vector3(0.42, 0.735, l + 0.004)), Color(0.62, 0.64, 0.66))


## A shield with a star in it, nobody's in particular.
static func badge(kit: Dictionary, by: Transform3D, r: float) -> void:
	var blue := _col(0)
	var gold := _col(1)
	var line := func(k: float) -> Array: return [Vector2(0, 0.98), Vector2(0.42, 0.82), Vector2(0.80, 0.86), Vector2(0.78, 0.10), Vector2(0.60, -0.42), Vector2(0.0, -1.0), Vector2(-0.60, -0.42), Vector2(-0.78, 0.10), Vector2(-0.80, 0.86), Vector2(-0.42, 0.82)].map(func(p: Vector2) -> Vector2: return p * r * k)
	Fleet._flat(kit, gold, by, line.call(1.0))
	Fleet._flat(kit, blue, by.translated_local(Vector3(0, 0, 0.0009)), line.call(0.88))
	for i in 5:
		var a := TAU * i / 5.0
		var tip := Vector2(sin(a), cos(a)) * r * 0.52 + Vector2(0, r * 0.10)
		var side := Vector2(cos(a), -sin(a)) * r * 0.17
		var foot := Vector2(0, r * 0.10)
		Fleet._flat(kit, gold, by.translated_local(Vector3(0, 0, 0.0018)), [tip, foot + side, foot - side])
