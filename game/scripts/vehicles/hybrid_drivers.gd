class_name HybridDrivers
extends RefCounted
## How drivers read a pedestrian hybrid beacon (Hybrid): dark or flashing yellow, they drive; yellow, they stop if they still can; at
## two steady reds they wait; at the reds in turn they stop at the line first, and then go once nobody is in their way.
## Nothing here is left to chance, and nobody ever loses patience with a red.

const CLOSE := 3.0               # m from the line: who stands so near to it has stopped there
const LOOKS := 0.8               # s to look both ways before going on


## Whether this car has to wait at the line, `g` meters ahead of its nose. Whoever is in the road is seen to before this.
static func holds(t: Traffic, c: Traffic.Car, s: SignalSite, g: float) -> bool:
	if g < -0.6:
		return false                 # over the line already: off the crosswalk is the best place to be
	match s.aspect({}):
		"Y":
			return not _too_late(t, c, g, Hybrid.left(s.ctl))
		"R":
			_look(c, s, g)
			# It has only just turned, and nobody stops in that. The walk is a second away.
			return not (s.ctl.hy == Hybrid.RED and c.v > 3.0 and g < t._hard(c))
		"FR":
			_look(c, s, g)
			return c.halted != _round(s) or c.stopped < LOOKS
	return false


static func _too_late(t: Traffic, c: Traffic.Car, g: float, left: float) -> bool:
	var brake := c.v * c.v / (2.0 * 3.0 * maxf(c.grip, 0.3)) + c.v * 0.2
	return c.v > 0.5 and g < t._hard(c) + 0.3 or c.v > 3.0 and g < brake and g < c.v * (left + 0.2)


## Who stands at the line has made the stop that this round asks for: at the steady reds or at the ones in turn.
static func _look(c: Traffic.Car, s: SignalSite, g: float) -> void:
	if c.v < 0.3 and g < CLOSE:
		c.halted = _round(s)


## One number for each round of each beacon.
static func _round(s: SignalSite) -> int:
	return s.id * 100000 + s.ctl.hy_n
