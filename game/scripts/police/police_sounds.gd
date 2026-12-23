class_name PoliceSounds
extends RefCounted
## A whistle with a pea in it, made in code: one long blast to stop, two short ones to go.


static func whistle(what: String) -> AudioStreamWAV:
	var h := TrashSounds.Hiss.new(31)
	# The pea chops the note some thirty times a second.
	var note := func(t: float) -> float: return (sin(TAU * 2850.0 * t + 1.2 * sin(TAU * 34.0 * t)) * 0.42 + sin(TAU * 3120.0 * t) * 0.16 + h.band(0.9) * 0.25) * (0.68 + 0.32 * sin(TAU * 34.0 * t))
	match what:
		"stop": return TrashSounds._one("p_stop", 0.9, func(t: float) -> float: return note.call(t) * minf(1.0, minf(t / 0.02, (0.9 - t) / 0.08)), false)
		"go": return TrashSounds._one("p_go", 0.62, func(t: float) -> float:
			var u := fmod(t, 0.34)
			return note.call(t) * clampf(minf(u / 0.015, (0.22 - u) / 0.03), 0.0, 1.0), false)
	return TrashSounds._one("p_short", 0.25, func(t: float) -> float: return note.call(t) * minf(1.0, minf(t / 0.015, (0.25 - t) / 0.04)), false)
