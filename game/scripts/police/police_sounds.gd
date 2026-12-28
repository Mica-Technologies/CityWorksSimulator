class_name PoliceSounds
extends RefCounted
## A whistle with a pea in it, made in code: one blast to stop, two short ones to go. It is blown right at the player's ears,
## so it is lower and rounder than a real one, and starts softly.


static func whistle(what: String) -> AudioStreamWAV:
	var h := TrashSounds.Hiss.new(31)
	# The pea makes the note tremble some twenty-six times a second.
	var note := func(t: float) -> float: return (sin(TAU * 2050.0 * t + 0.9 * sin(TAU * 26.0 * t)) + 0.22 * sin(TAU * 1025.0 * t) + h.low(0.25) * 0.20) * (0.86 + 0.14 * sin(TAU * 26.0 * t))
	var blow := func(t: float, secs: float) -> float: return smoothstep(0.0, 0.05, t) * smoothstep(0.0, 0.09, secs - t)
	match what:
		"stop": return TrashSounds._one("p_stop", 0.5, func(t: float) -> float: return note.call(t) * blow.call(t, 0.5))
		"go": return TrashSounds._one("p_go", 0.52, func(t: float) -> float:
			var u := fmod(t, 0.30)
			return note.call(t) * blow.call(u, 0.20))
	return TrashSounds._one("p_short", 0.24, func(t: float) -> float: return note.call(t) * blow.call(t, 0.24))
