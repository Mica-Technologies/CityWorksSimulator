class_name LoopModels
## What only the work on buried lines puts in the street, about its foot with the front to -Z, like PowerModels.


## The switchgear with its two street doors open: blades and fuses behind a clear guard.
static func gear_open(k: Dictionary) -> void:
	GearCloseup.give(k, GearCloseup.gear())


static func fuse(k: Dictionary, blown: bool) -> void:
	GearCloseup.give(k, GearCloseup.fuse(blown))


## The oil's temperature: a black pointer for now, and a red one that stays where it was hottest.
static func dial(k: Dictionary, hot: bool) -> void:
	GearCloseup.give(k, GearCloseup.dial(hot))


static func burned(k: Dictionary, down: float) -> void:
	PowerModels.elbow(k, true, down)
	for q: Array in [[Vector3(0.006, 0.0, 0.055), 0.034], [Vector3(-0.004, -0.045, 0.046), 0.031]]:
		PowerModels._rod(k, "black", q[0] - Vector3(0, 0.03, 0), q[0] + Vector3(0, 0.03, 0), q[1], 9)
	# The tracks down the plate behind it.
	Hardware.tube(k, "black", [Vector3(0.03, 0.03, 0.124), Vector3(0.05, -0.05, 0.124), Vector3(0.042, -0.12, 0.124), Vector3(0.065, -0.20, 0.124)], [0.010, 0.006, 0.005, 0.002], 6)


## A yellow grounding elbow and its cable down to the bar at the bottom.
static func ground(k: Dictionary, down: float) -> void:
	GearCloseup.give(k, GearCloseup.ground(down))


## The hole: dark earth inside a rim of what the bucket pushed up, which also keeps the grass out of it, and a heap
## beside it.
static func pit(k: Dictionary) -> void:
	PowerModels._box(k, "wood", Vector3(0, 0.055, 0), Vector3(0.92, 0.055, 0.60))
	PowerModels._box(k, "charcoal", Vector3(0, 0.112, 0), Vector3(0.66, 0.002, 0.34))
	var dice := RandomNumberGenerator.new()
	dice.seed = 6
	for i in 26:
		var u := i / 26.0 * TAU
		var at := Vector3(clampf(cos(u) * 1.25, -0.84, 0.84), 0.0, clampf(sin(u) * 0.85, -0.52, 0.52)) + Vector3(dice.randf_range(-0.05, 0.05), 0, dice.randf_range(-0.05, 0.05))
		var w := dice.randf_range(0.17, 0.27)
		Hardware.tube(k, "wood", [at - Vector3(0, 0.03, 0), at + Vector3(0, 0.10, 0), at + Vector3(dice.randf_range(-0.03, 0.03), dice.randf_range(0.15, 0.24), 0)], [w, w * 0.85, w * 0.25], 7)
	for i in 9:
		var a := i * 2.4
		var r := 0.16 * i
		Hardware.tube(k, "wood", [Vector3(1.55 + cos(a) * r * 0.45, -0.02, sin(a) * r * 0.5), Vector3(1.55 + cos(a) * r * 0.40, 0.34 - r * 0.16, sin(a) * r * 0.42)], [0.42, 0.10], 9)


## The two torn ends, or a new length between two splices.
static func cable(k: Dictionary, whole: bool) -> void:
	if whole:
		Hardware.tube(k, "black", [Vector3(-0.70, 0.13, 0), Vector3(-0.3, 0.15, 0.03), Vector3(0.3, 0.15, 0.03), Vector3(0.70, 0.13, 0)], [0.022, 0.022, 0.022, 0.022], 10)
		for x: float in [-0.34, 0.34]:
			PowerModels._rod(k, "charcoal", Vector3(x - 0.16, 0.15, 0.03), Vector3(x + 0.16, 0.15, 0.03), 0.040, 12)
		return
	for s: float in [-1.0, 1.0]:
		Hardware.tube(k, "black", [Vector3(s * 0.70, 0.13, 0), Vector3(s * 0.45, 0.16, 0.02), Vector3(s * 0.20, 0.28, 0.06)], [0.022, 0.022, 0.022], 10)
		for i in 5:
			var d := Vector3(-s * 0.09, 0.05 + 0.02 * sin(i * 2.1), 0.045 * cos(i * 2.1))
			Hardware.tube(k, "copper", [Vector3(s * 0.20, 0.28, 0.06), Vector3(s * 0.20, 0.28, 0.06) + d], [0.005, 0.003], 5)


## A small digger on rubber tracks, its boom toward the hole. `up`: the bucket is out of it.
static func digger(k: Dictionary, up: bool) -> void:
	for s: float in [-1.0, 1.0]:
		PowerModels._box(k, "charcoal", Vector3(s * 0.62, 0.24, 2.7), Vector3(0.17, 0.22, 0.86))
		for z: float in [1.95, 3.45]:
			PowerModels._rod(k, "charcoal", Vector3(s * 0.62 - 0.17, 0.24, z), Vector3(s * 0.62 + 0.17, 0.24, z), 0.22, 16)
	PowerModels._box(k, "dull", Vector3(0, 0.40, 2.7), Vector3(0.48, 0.10, 0.5))
	PowerModels._box(k, "w_orange", Vector3(0, 0.78, 2.95), Vector3(0.74, 0.28, 0.72))
	PowerModels._box(k, "charcoal", Vector3(0, 1.10, 2.85), Vector3(0.26, 0.06, 0.24))
	PowerModels._box(k, "charcoal", Vector3(0, 1.38, 3.06), Vector3(0.24, 0.26, 0.05))
	for x: float in [-0.62, 0.62]:
		for z: float in [2.4, 3.5]:
			PowerModels._rod(k, "charcoal", Vector3(x, 1.0, z), Vector3(x, 2.25, z), 0.028, 8)
	PowerModels._box(k, "w_orange", Vector3(0, 2.28, 2.95), Vector3(0.70, 0.04, 0.64))
	var lift := 0.85 if up else 0.0
	var a := Vector3(0, 0.85, 2.15)
	var b := Vector3(0, 2.25 + lift * 0.4, 1.35)
	var c := Vector3(0, 2.05 + lift, 0.55)
	var d := Vector3(0, 0.72 + lift, 0.22)
	Hardware.tube(k, "w_orange", [a, b, c], [0.13, 0.12, 0.09], 8)
	Hardware.tube(k, "w_orange", [c + Vector3(0, 0.18, 0.1), c, d], [0.08, 0.09, 0.07], 8)
	PowerModels._rod(k, "bare", a + Vector3(0, 0.1, -0.15), b - Vector3(0, 0.35, -0.05), 0.03, 10)
	PowerModels._rod(k, "bare", b + Vector3(0, 0.16, -0.1), c + Vector3(0, 0.18, 0.1), 0.026, 10)
	# The bucket and its teeth.
	PowerModels._box(k, "charcoal", d + Vector3(0, -0.22, 0.05), Vector3(0.24, 0.20, 0.03), Basis(Vector3.RIGHT, 0.35))
	PowerModels._box(k, "charcoal", d + Vector3(0, -0.42, -0.08), Vector3(0.24, 0.02, 0.17), Basis(Vector3.RIGHT, -0.3))
	for x: float in [-0.23, 0.23]:
		PowerModels._box(k, "charcoal", d + Vector3(x, -0.28, -0.06), Vector3(0.012, 0.16, 0.13))
	for i in 4:
		PowerModels._box(k, "bare", d + Vector3(-0.18 + i * 0.12, -0.47, -0.27), Vector3(0.018, 0.012, 0.05))
