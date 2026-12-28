class_name TrashSounds
extends RefCounted
## The noises of the work, made in code: oil under pressure, plates on steel, bags, cardboard, glass and wood.

const RATE := 22050
static var _c := {}
static var _lock := Mutex.new()       # `warm` puts sounds in from its own thread while the game takes others out


static func _of(key: String) -> AudioStreamWAV:
	_lock.lock()
	var s: AudioStreamWAV = _c.get(key)
	_lock.unlock()
	return s


static func _one(key: String, seconds: float, f: Callable, loop := false) -> AudioStreamWAV:
	var made := _of(key)
	if made:
		return made
	var fade := int(RATE * 0.08) if loop else 0
	var n := int(RATE * seconds)
	var x := PackedFloat32Array()
	x.resize(n + fade)
	for i in n + fade:
		x[i] = f.call(float(i) / RATE)
	var most := 0.001
	for v in x:
		most = maxf(most, absf(v))
	var data := PackedByteArray()
	data.resize(n * 2)
	var g := Loudness.gain(key)
	for i in n:
		var v := x[i]
		if i < fade:
			v = lerpf(x[n + i], v, float(i) / fade)
		data.encode_s16(i * 2, int(clampf(v / most * g, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.resource_name = key
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	_lock.lock()
	_c[key] = s
	_lock.unlock()
	return s


class Hiss:
	## Noise through one soft filter: k near 0 is dull, near 1 is bright.
	var r := RandomNumberGenerator.new()
	var a := 0.0
	var b := 0.0
	var kept := 0.0             # what a sound carries over from one moment to the next

	func _init(s: int) -> void:
		r.seed = s

	func low(k: float) -> float:
		a += (r.randf_range(-1.0, 1.0) - a) * k
		return a

	func band(k: float) -> float:
		var n := low(k)
		b += (n - b) * k * 0.4
		return n - b


## A gear pump at work: a whine with its teeth in it. Pitch follows the engine.
static func pump() -> AudioStreamWAV:
	var h := Hiss.new(4)
	return _one("pump", 1.0, func(t: float) -> float: return 0.34 * sin(TAU * 310.0 * t + 0.5 * sin(TAU * 31.0 * t)) + 0.22 * sin(TAU * 620.0 * t) + 0.12 * sin(TAU * 930.0 * t) * (0.6 + 0.4 * sin(TAU * 62.0 * t)) + h.low(0.25) * 0.35, true)


## Steel plates dragging in their slides under load.
static func groan() -> AudioStreamWAV:
	var h := Hiss.new(8)
	return _one("groan", 2.0, func(t: float) -> float:
		var w := 0.6 + 0.4 * sin(TAU * 0.5 * t)
		return tanh(2.2 * (sin(TAU * 58.0 * t + 3.0 * sin(TAU * 1.0 * t)) + 0.6 * sin(TAU * 87.0 * t + 2.0 * sin(TAU * 1.5 * t)) + 0.35 * sin(TAU * 211.0 * t + 5.0 * sin(TAU * 2.0 * t)))) * w * 0.6 + h.low(0.10) * 0.8, true)


## The same oil with a load on it: a whine that climbs. Its pitch is turned up as the plates slow.
static func strain() -> AudioStreamWAV:
	var h := Hiss.new(14)
	return _one("strain", 1.0, func(t: float) -> float: return 0.4 * sin(TAU * 520.0 * t + 0.8 * sin(TAU * 26.0 * t)) + 0.25 * sin(TAU * 1040.0 * t + 0.6 * sin(TAU * 39.0 * t)) + 0.12 * sin(TAU * 1560.0 * t) + h.band(0.7) * 0.25, true)


static func relief() -> AudioStreamWAV:
	var h := Hiss.new(2)
	return _one("relief", 0.9, func(t: float) -> float: return h.band(0.8) * minf(1.0, t * 30.0) * exp(-t * 2.2) + 0.12 * sin(TAU * 1450.0 * t) * exp(-t * 3.0))


static func air() -> AudioStreamWAV:
	var h := Hiss.new(3)
	return _one("air", 0.55, func(t: float) -> float: return h.band(0.9) * minf(1.0, t * 60.0) * exp(-t * 7.0))


static func reverse() -> AudioStreamWAV:
	return _one("reverse", 1.1, func(t: float) -> float: return (tanh(3.0 * sin(TAU * 1240.0 * t)) * 0.5 if t < 0.5 else 0.0) * minf(1.0, minf(t, absf(0.5 - t)) * 200.0), true)


static func buzzer() -> AudioStreamWAV:
	return _one("buzzer", 0.5, func(t: float) -> float: return tanh(4.0 * sin(TAU * 420.0 * t)) * (0.6 if fmod(t, 0.25) < 0.16 else 0.0), true)


static func fire() -> AudioStreamWAV:
	var h := Hiss.new(12)
	var g := RandomNumberGenerator.new()
	g.seed = 3
	return _one("fire", 3.0, func(_t: float) -> float:
		h.kept = h.kept * 0.990 + (g.randf_range(0.4, 1.0) if g.randf() < 0.0009 else 0.0)
		return h.low(0.05) * 1.2 + h.r.randf_range(-1.0, 1.0) * h.kept, true)


static func thud() -> AudioStreamWAV:
	var h := Hiss.new(6)
	return _one("thud", 0.4, func(t: float) -> float: return sin(TAU * (92.0 * t - 60.0 * t * t)) * exp(-t * 11.0) + h.low(0.3) * exp(-t * 26.0) * 0.8)


static func clang() -> AudioStreamWAV:
	var h := Hiss.new(7)
	return _one("clang", 1.0, func(t: float) -> float:
		var v := 0.0
		for q: Vector3 in [Vector3(143.0, 5.0, 0.7), Vector3(331.0, 6.0, 0.5), Vector3(527.0, 7.5, 0.4), Vector3(893.0, 9.0, 0.3), Vector3(1410.0, 14.0, 0.2)]:
			v += sin(TAU * q.x * t) * exp(-t * q.y) * q.z
		return v + h.low(0.5) * exp(-t * 40.0))


## A grain of noises scattered in time: `each` makes one, given its age and a number of its own.
static func _many(key: String, seconds: float, count: int, seed_: int, each: Callable) -> AudioStreamWAV:
	var made := _of(key)
	if made:
		return made
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var at := PackedVector2Array()
	for i in count:
		at.append(Vector2(pow(r.randf(), 1.6) * seconds * 0.75, r.randf()))
	return _one(key, seconds, func(t: float) -> float:
		var v := 0.0
		for q in at:
			var age := t - q.x
			if age > 0.0 and age < 0.4:
				var one: float = each.call(age, q.y)
				v += one
		return v)


static func smash(how: String, turn := 0) -> AudioStreamWAV:
	var h := Hiss.new(20 + turn)
	var n := str(turn % 3)
	match how:
		"bag":
			return _one("bag" + n, 0.5, func(t: float) -> float: return h.band(0.7) * (exp(-t * 60.0) * 2.4 + 0.5 * exp(-t * 7.0) * (0.5 + 0.5 * signf(sin(TAU * (31.0 + turn) * t + 6.0 * sin(TAU * 9.0 * t))))) + sin(TAU * 120.0 * t) * exp(-t * 26.0))
		"card":
			return _many("card" + n, 0.8, 26, 40 + turn, func(a: float, q: float) -> float: return h.band(0.35 + 0.3 * q) * exp(-a * 55.0) * (0.5 + q) + 0.3 * sin(TAU * (150.0 + 160.0 * q) * a) * exp(-a * 40.0))
		"glass":
			return _many("glass" + n, 1.1, 34, 60 + turn, func(a: float, q: float) -> float: return sin(TAU * (2300.0 + 5200.0 * q) * a) * exp(-a * (22.0 + 30.0 * q)) * 0.7 + h.band(0.95) * exp(-a * 120.0) * 0.5)
		"wood":
			return _many("wood" + n, 0.9, 11, 80 + turn, func(a: float, q: float) -> float: return (h.low(0.7) * 1.6 * exp(-a * 90.0) + sin(TAU * (260.0 + 420.0 * q) * a) * exp(-a * 38.0) + 0.5 * sin(TAU * (900.0 + 700.0 * q) * a) * exp(-a * 70.0)) * (0.4 + q))
		"tin":
			return _many("tin" + n, 0.7, 22, 110 + turn, func(a: float, q: float) -> float: return (sin(TAU * (700.0 + 1900.0 * q) * a) * exp(-a * 42.0) + h.band(0.8) * exp(-a * 75.0) * 1.3) * (0.3 + q))
		"wet":
			return _one("wet" + n, 0.7, func(t: float) -> float: return h.low(0.10 + 0.06 * sin(TAU * (7.0 + turn) * t)) * exp(-t * 5.0) * 2.0 + sin(TAU * (95.0 * t - 40.0 * t * t)) * exp(-t * 16.0) + h.band(0.5) * exp(-t * 34.0) * 1.4)
		"creak":
			# Wood or steel giving slowly: a rubbing that sticks and slips, rising.
			return _one("creak" + n, 0.9, func(t: float) -> float:
				h.kept += (34.0 + 50.0 * t + 16.0 * sin(TAU * (2.0 + turn) * t)) / RATE
				var a := fmod(h.kept, 1.0) / (34.0 + 50.0 * t)
				return (sin(TAU * (480.0 + 90.0 * turn) * a) + 0.5 * sin(TAU * 1130.0 * a)) * exp(-a * 210.0) * sin(PI * minf(1.0, t / 0.9)))
		"crack":
			return _many("crack" + n, 0.35, 3, 130 + turn, func(a: float, q: float) -> float: return (h.low(0.85) * 2.2 * exp(-a * 130.0) + sin(TAU * (340.0 + 300.0 * q) * a) * exp(-a * 46.0)) * (0.6 + q))
		"twang":
			return _many("twang" + n, 1.0, 4, 140 + turn, func(a: float, q: float) -> float: return sin(TAU * (240.0 + 420.0 * q) * a + 5.0 * exp(-a * 9.0) * sin(TAU * 31.0 * a)) * exp(-a * 7.0))
		"metal", "gas", "acid", "paint":
			return _many("metal" + n, 1.3, 12, 90 + turn, func(a: float, q: float) -> float: return (sin(TAU * (180.0 + 260.0 * q) * a - 90.0 * a * a) * exp(-a * 9.0) + 0.6 * sin(TAU * (620.0 + 900.0 * q) * a) * exp(-a * 14.0) + h.low(0.5) * exp(-a * 60.0)) * (0.3 + q))
	return _many("soft" + n, 0.9, 9, 70 + turn, func(a: float, q: float) -> float: return h.low(0.12 + 0.1 * q) * exp(-a * 16.0) * 1.6 + 0.6 * sin(TAU * (330.0 + 500.0 * q) * a + 4.0 * sin(TAU * 22.0 * a)) * exp(-a * 12.0) * 0.5)


static func drop(how: String) -> AudioStreamWAV:
	var h := Hiss.new(33)
	match how:
		"bag": return _one("d_bag", 0.35, func(t: float) -> float: return h.band(0.5) * exp(-t * 16.0) + 1.2 * sin(TAU * 70.0 * t) * exp(-t * 22.0))
		"glass": return _many("d_glass", 0.6, 9, 5, func(a: float, q: float) -> float: return sin(TAU * (1900.0 + 2600.0 * q) * a) * exp(-a * 34.0))
		"wood": return _one("d_wood", 0.3, func(t: float) -> float: return sin(TAU * 230.0 * t) * exp(-t * 30.0) + 0.6 * sin(TAU * 510.0 * t) * exp(-t * 40.0) + h.low(0.6) * exp(-t * 80.0))
		"metal", "gas", "acid", "paint": return clang()
		"plastic": return _one("d_plastic", 0.4, func(t: float) -> float: return sin(TAU * 165.0 * t) * exp(-t * 16.0) + 0.6 * sin(TAU * 298.0 * t) * exp(-t * 22.0) + h.low(0.5) * exp(-t * 50.0))
	return thud()


## Hard little wheels on asphalt.
static func roll() -> AudioStreamWAV:
	var h := Hiss.new(50)
	return _one("roll", 1.2, func(t: float) -> float: return h.low(0.16) * (0.75 + 0.25 * sin(TAU * 14.0 * t)) + 0.12 * sin(TAU * 96.0 * t) * h.low(0.02) * 8.0, true)


static var _warming := -1


## Makes the slow ones beside the game, so that the first bag does not make it stumble.
static func warm() -> void:
	if _warming >= 0:
		return
	_warming = WorkerThreadPool.add_task(func() -> void:
		for how: String in ["bag", "card", "glass", "wood", "metal", "soft", "tin", "wet"]:
			for i in 3:
				smash(how, i)
			drop(how)
		for how: String in ["creak", "crack", "twang"]:
			for i in 3:
				smash(how, i)
		strain()
		groan()
		fire())


static func settle() -> void:
	if _warming >= 0:
		WorkerThreadPool.wait_for_task_completion(_warming)
		_warming = -2
