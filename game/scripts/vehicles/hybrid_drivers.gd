class_name HybridDrivers
extends RefCounted
## How drivers read a pedestrian hybrid beacon (Hybrid): dark or flashing yellow, they drive; yellow, they stop if they still can; at
## two steady reds they wait; at the reds in turn they stop at the line first, and then go once nobody is in their way.
## Nothing here is left to chance, and nobody ever loses patience with a red.

const CLOSE := 3.0               # m from the line: who stands so near to it has stopped there
const LOOKS := 0.8               # s to look both ways before going on


## Whether a car or a bicycle has to wait at the line, `g` meters ahead of its nose. `hard` and `soft`: within how many meters it can stop,
## with all its might and as one usually does. Whoever is in the road is seen to besides this.
static func holds(c: Variant, s: SignalSite, g: float, hard: float, soft: float) -> bool:
	if g < -0.6:
		return false                 # over the line already: off the crosswalk is the best place to be
	match s.aspect({}):
		"Y":
			return not (c.v > 0.5 and g < hard + 0.3 or c.v > 3.0 and g < soft and g < c.v * (Hybrid.left(s.ctl) + 0.2))
		"R":
			_look(c, s, g)
			# It has only just turned, and nobody stops in that. The walk is a second away.
			return not (s.ctl.hy == Hybrid.RED and c.v > 3.0 and g < hard)
		"FR":
			_look(c, s, g)
			return c.halted != _round(s)
	return false


## Who stands at the line has made the stop that this round asks for: at the steady reds or at the ones in turn.
static func _look(c: Variant, s: SignalSite, g: float) -> void:
	if c.stopped >= LOOKS and g < CLOSE:
		c.halted = _round(s)


## One number for each round of each beacon.
static func _round(s: SignalSite) -> int:
	return s.id * 100000 + s.ctl.hy_n
