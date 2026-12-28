class_name Tones
## The sounds of the alarm system, worked out in code: horns, the panel's sounder, chimes, the gong.
## Each is one round of its pattern, looped without a seam.

const RATE := 22050
static var _made := {}


static func get_tone(name: String, loop := true) -> AudioStreamWAV:
	if name == "":
		return null
	var key := name + ("|" if loop else "")
	if not _made.has(key):
		_made[key] = _make(name, loop)
	return _made[key]


## An electronic horn: a hard note with its overtones, trembling a little. A real one is at 3 kHz, where ears hurt first. This
## one is lower, for those who work under it.
static func _horn(t: float) -> float:
	var f := TAU * t * 2200.0 + 1.6 * sin(TAU * 118.0 * t)
	return 0.30 * sin(f) + 0.26 * sin(f * 0.5) + 0.05 * sin(f * 1.5 + 0.6) + 0.08 * sin(TAU * 118.0 * t) * sin(f * 0.75)


static func _piezo(t: float) -> float:
	return 0.42 * sin(TAU * 2350.0 * t) + 0.05 * sin(TAU * 4700.0 * t)


## The sounder of a panel: one plain note, lower than a real one's and softly cut, for whoever stands at the keys.
static func _sounder(t: float, on: Array) -> float:
	for q: Array in on:
		if t >= q[0] and t < q[1]:
			return sin(TAU * 1350.0 * t) * minf(1.0, minf(t - q[0], q[1] - t) / 0.012)
	return 0.0


## 1 inside the "on" part of a pattern of [start, end] pairs, with soft edges.
static func _gate(t: float, on: Array) -> float:
	for q: Array in on:
		if t >= q[0] and t < q[1]:
			return clampf(minf(t - q[0], q[1] - t) / 0.010, 0.0, 1.0)
	return 0.0


const T3 := [[0.0, 0.5], [1.0, 1.5], [2.0, 2.5]]
const T4 := [[0.0, 0.1], [0.2, 0.3], [0.4, 0.5], [0.6, 0.7]]


static func _make(name: String, loop: bool) -> AudioStreamWAV:
	var seconds := 1.0
	var f := func(_t: float) -> float: return 0.0
	match name:
		"telephone":
			# A desk telephone: two notes in turn, for a second in every three and a half.
			seconds = 3.5
			f = func(t: float) -> float:
				var n := 1010.0 if fmod(t * 18.0, 1.0) < 0.5 else 1265.0
				return (0.16 * sin(TAU * n * t) + 0.05 * sin(TAU * n * 2.0 * t)) * _gate(t, [[0.0, 1.0]])
		"horn_code3":
			seconds = 4.0
			f = func(t: float) -> float: return _horn(t) * _gate(t, T3)
		"horn_march":
			f = func(t: float) -> float: return _horn(t) * _gate(t, [[0.0, 0.25], [0.5, 0.75]])
		"horn_steady":
			f = func(t: float) -> float: return _horn(t)
		"voice_whoop":
			# The slow whoop: up from 500 to 1200 in three and a half seconds, then a breath.
			seconds = 4.0
			f = func(t: float) -> float:
				var p := TAU * (500.0 * t + 700.0 * t * t / 7.0)
				return (0.4 * sin(p) + 0.12 * sin(2.0 * p) + 0.06 * sin(3.0 * p)) * _gate(t, [[0.0, 3.5]])
		"voice_chime":
			seconds = 4.0
			f = func(t: float) -> float:
				var v := 0.0
				for i in 3:
					var s := t - i * 0.8
					if s >= 0.0:
						var n: float = [784.0, 659.3, 523.3][i]
						v += (0.34 * sin(TAU * n * s) + 0.10 * sin(TAU * n * 2.76 * s) * exp(-6.0 * s)) * exp(-2.4 * s) * minf(1.0, s / 0.004)
				return v
		"home_t3":
			seconds = 4.0
			f = func(t: float) -> float: return _piezo(t) * _gate(t, T3)
		"home_t4":
			seconds = 5.7
			f = func(t: float) -> float: return _piezo(t) * _gate(t, T4)
		"gong":
			# A clapper on a steel bell nine times in two seconds.
			seconds = 2.0
			f = func(t: float) -> float:
				var s := fmod(t, 2.0 / 9.0)
				var v := 0.0
				for q: Array in [[612.0, 0.26, 3.0], [1480.0, 0.20, 5.0], [2390.0, 0.13, 8.0], [3720.0, 0.08, 13.0]]:
					# What is left of the blow before rings on under this one.
					v += q[1] * (sin(TAU * q[0] * s) * exp(-q[2] * s) + 0.5 * sin(TAU * q[0] * (s + 2.0 / 9.0)) * exp(-q[2] * (s + 2.0 / 9.0)))
				return v
		"panel_alarm":
			seconds = 0.5
			f = func(t: float) -> float: return 0.080 * _sounder(t, [[0.0, 0.25]])
		"panel_trouble":
			seconds = 4.0
			f = func(t: float) -> float: return 0.060 * _sounder(t, [[0.0, 0.35]])
		"panel_reset":
			seconds = 0.5
			f = func(t: float) -> float: return 0.060 * _sounder(t, [[0.0, 0.06], [0.12, 0.18]])
		"pull":
			seconds = 0.25
			var rng := RandomNumberGenerator.new()
			rng.seed = 4
			f = func(t: float) -> float:
				var v := 0.0
				for at: float in [0.0, 0.07]:
					if t >= at:
						v += rng.randf_range(-0.3, 0.3) * exp(-(t - at) * 90.0) + 0.18 * sin(TAU * 420.0 * (t - at)) * exp(-(t - at) * 60.0)
				return v
		_:
			push_warning("no such tone: " + name)
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var g := Loudness.gain(name)
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE) * g, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.resource_name = name
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w
