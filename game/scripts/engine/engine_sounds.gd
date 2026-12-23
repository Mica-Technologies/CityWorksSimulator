class_name EngineSounds
## What a fire engine and its station sound like, made in code.


static func _loop(key: String, seconds: float, f: Callable) -> AudioStreamWAV:
	var made := Sounds._cache.has(key)
	var s := Sounds._shot(key, seconds, f)
	if not made:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return s


## Up and down three times a second, for the junction ahead.
static func yelp() -> AudioStreamWAV:
	return _loop("e_yelp", 1.0, func(t: float) -> float:
		# The phase is the integral of 1000 - 380 cos(6 pi t).
		var p := TAU * (1000.0 * t - 380.0 * sin(TAU * 3.0 * t) / (TAU * 3.0))
		return tanh(2.2 * (sin(p) + 0.25 * sin(3.0 * p))) * 0.45)


static func air_horn() -> AudioStreamWAV:
	return _loop("e_horn", 0.5, func(t: float) -> float:
		var v := 0.0
		for f: float in [150.0, 186.0, 224.0]:
			v += sin(TAU * f * t) + 0.6 * sin(TAU * 2.0 * f * t) + 0.4 * sin(TAU * 3.0 * f * t)
		return tanh(v * 0.7) * 0.7)


## The station's tones: two notes, then a long one.
static func tones() -> AudioStreamWAV:
	return Sounds._shot("e_tones", 3.2, func(t: float) -> float:
		var f := 853.0 if t < 0.9 else (960.0 if t < 1.8 else 770.0)
		return sin(TAU * f * t) * 0.32 * minf(1.0, minf(fmod(t, 0.9) / 0.02, (3.2 - t) / 0.1)))


## The bell of an air pack that is down to its last third.
static func bell() -> AudioStreamWAV:
	return _loop("e_bell", 0.5, func(t: float) -> float:
		var u := fmod(t, 0.0625)
		return (sin(TAU * 2640.0 * u) * 0.6 + sin(TAU * 4120.0 * u) * 0.3) * exp(-u * 40.0) * 0.5)


## One breath through a regulator: in with a hiss, out with a rattle.
static func breath() -> AudioStreamWAV:
	return _loop("e_breath", 3.4, func(t: float) -> float:
		var in_ := sin(PI * clampf(t / 1.1, 0.0, 1.0))
		var out := sin(PI * clampf((t - 1.5) / 1.3, 0.0, 1.0))
		return (randf() * 2.0 - 1.0) * (in_ * 0.10 + out * 0.05) + sin(TAU * 118.0 * t) * out * 0.03)
