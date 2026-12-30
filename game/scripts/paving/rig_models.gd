class_name RigModels
## The paving train by name, each thing made once. The machines themselves are in RigBodies, their seats in RigStation, and
## what is only seen from close by in RigCloseup.

## All that Show may ask for by name; "at_" is where somebody sits on it.
const KINDS := ["mill", "broom", "tack", "paver", "roller", "dump", "dump_bed", "dump_load", "dump_gate", "heap", "roll_drum", "roll_wheel", "roll_brush", "kettle", "kettle_hand", "plate", "at_mill", "at_broom", "at_tack", "at_paver", "at_roller"]
static var _done := {}


static func mesh(kind: String) -> ArrayMesh:
	if not _done.has(kind) and kind.begins_with("at_"):
		_done[kind] = RigStation.mesh(kind.trim_prefix("at_"))
	if not _done.has(kind) and kind.begins_with("roll_"):
		_done[kind] = RigBodies.roll(kind)
	if not _done.has(kind):
		_done[kind] = RigBodies.mesh(kind)
	return _done[kind]


## What turns on a machine, about its own middle: [mesh, where, whether it is the tool and not a wheel].
static func rolls(kind: String) -> Array:
	match kind:
		"roller":
			return [[mesh("roll_drum"), Vector3(0, 0.62, -1.62), false], [mesh("roll_drum"), Vector3(0, 0.62, 1.62), false]]
		"broom":
			var out := [[mesh("roll_brush"), Vector3(0, 0.40, -2.2), true]]
			for x: float in [-0.78, 0.78]:
				for z: float in [-0.95, 1.15]:
					out.append([mesh("roll_wheel"), Vector3(x, 0.44, z), false])
			return out
	return []
