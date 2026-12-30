class_name RoadSounds
extends RefCounted
## The noises of the road crew's tools, most of them made in code.


static func loop(what: String) -> AudioStreamWAV:
	var h := TrashSounds.Hiss.new(70)
	match what:
		"spray": return TrashSounds._one("r_spray", 1.0, func(_t: float) -> float: return h.band(0.85), true)
		"blower": return Recordings._of("r_blower", true)
		"saw": return Recordings._of("r_saw", true)
		"jackhammer": return Recordings._of("r_jackhammer", true)
		"plate": return TrashSounds._one("r_plate", 1.0, func(t: float) -> float:
			var u := fmod(t, 1.0 / 25.0)
			return (sin(TAU * 74.0 * u) + 0.5 * sin(TAU * 181.0 * u)) * exp(-u * 60.0) * 1.6 + h.low(0.5) * exp(-u * 90.0) + 0.22 * tanh(3.0 * sin(TAU * 50.0 * t)), true)
		"pour": return TrashSounds._one("r_pour", 1.0, func(t: float) -> float: return h.low(0.2) * (0.7 + 0.3 * sin(TAU * 7.0 * t)), true)
	return Sounds.motor()


static func shot(what: String) -> AudioStreamWAV:
	var h := TrashSounds.Hiss.new(71)
	match what:
		"shovel": return Recordings._of("r_shovel")
		"impact0", "impact1", "impact2": return Recordings._of(what)
		"heap": return TrashSounds._one("r_heap", 0.5, func(t: float) -> float: return h.low(0.35) * exp(-t * 9.0) + 0.7 * sin(TAU * 74.0 * t) * exp(-t * 20.0))
		"drive": return TrashSounds._one("r_drive", 0.7, func(t: float) -> float: return sin(TAU * 312.0 * t) * exp(-t * 8.0) + 0.7 * sin(TAU * 871.0 * t) * exp(-t * 11.0) + 0.5 * sin(TAU * 1930.0 * t) * exp(-t * 16.0) + h.low(0.6) * exp(-t * 70.0))
		"cone": return TrashSounds._one("r_cone", 0.3, func(t: float) -> float: return sin(TAU * 118.0 * t) * exp(-t * 26.0) + h.low(0.4) * exp(-t * 45.0))
		"plate": return TrashSounds.clang()
	return Sounds.small("clunk")
