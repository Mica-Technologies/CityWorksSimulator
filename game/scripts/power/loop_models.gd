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
	GearCloseup.give(k, DigCloseup.pit())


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
	GearCloseup.give(k, DigCloseup.digger(up))
