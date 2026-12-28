class_name RoadSounds
extends RefCounted
## The noises of the road crew's tools, made in code.


static func loop(what: String) -> AudioStreamWAV:
	var h := TrashSounds.Hiss.new(70)
	match what:
		"spray": return TrashSounds._one("r_spray", 1.0, func(_t: float) -> float: return h.band(0.85), true, 0.45)
		"blower": return TrashSounds._one("r_blower", 1.2, func(t: float) -> float: return h.band(0.6) * 1.4 + 0.30 * sin(TAU * 235.0 * t + 0.6 * sin(TAU * 5.0 * t)) + 0.18 * tanh(3.0 * sin(TAU * 118.0 * t)), true, 0.55)
		"saw": return TrashSounds._one("r_saw", 1.5, func(t: float) -> float: return 0.5 * tanh(2.5 * (sin(TAU * 742.0 * t + 2.0 * sin(TAU * 8.0 * t)) + 0.6 * sin(TAU * 1113.0 * t))) + h.band(0.9) * 1.5 * (0.8 + 0.2 * sin(TAU * 34.0 * t)) + 0.25 * tanh(3.0 * sin(TAU * 62.0 * t)), true, 0.6)
		"plate": return TrashSounds._one("r_plate", 1.0, func(t: float) -> float:
			var u := fmod(t, 1.0 / 25.0)
			return (sin(TAU * 74.0 * u) + 0.5 * sin(TAU * 181.0 * u)) * exp(-u * 60.0) * 1.6 + h.low(0.5) * exp(-u * 90.0) + 0.22 * tanh(3.0 * sin(TAU * 50.0 * t)), true)
		"pour": return TrashSounds._one("r_pour", 1.0, func(t: float) -> float: return h.low(0.2) * (0.7 + 0.3 * sin(TAU * 7.0 * t)), true)
	return Sounds.motor()


static func shot(what: String) -> AudioStreamWAV:
	var h := TrashSounds.Hiss.new(71)
	match what:
		"shovel": return TrashSounds._one("r_shovel", 0.5, func(t: float) -> float: return h.band(0.75) * minf(1.0, t * 25.0) * exp(-t * 8.0) + 0.25 * sin(TAU * 1700.0 * t) * exp(-t * 14.0))
		"heap": return TrashSounds._one("r_heap", 0.5, func(t: float) -> float: return h.low(0.35) * exp(-t * 9.0) + 0.7 * sin(TAU * 74.0 * t) * exp(-t * 20.0))
		"drive": return TrashSounds._one("r_drive", 0.7, func(t: float) -> float: return sin(TAU * 312.0 * t) * exp(-t * 8.0) + 0.7 * sin(TAU * 871.0 * t) * exp(-t * 11.0) + 0.5 * sin(TAU * 1930.0 * t) * exp(-t * 16.0) + h.low(0.6) * exp(-t * 70.0))
		"cone": return TrashSounds._one("r_cone", 0.3, func(t: float) -> float: return sin(TAU * 118.0 * t) * exp(-t * 26.0) + h.low(0.4) * exp(-t * 45.0))
		"plate": return TrashSounds.clang()
	return Sounds.small("clunk")
