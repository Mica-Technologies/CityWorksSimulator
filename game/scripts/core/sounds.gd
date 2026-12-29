class_name Sounds
extends RefCounted
## Sounds made in code (no recordings): the fire department's siren, an extinguisher's
## discharge and a hose stream. Each is built once and kept.

const RATE := 22050
static var _cache := {}


## A fire engine's wail: up and down over eight seconds, a little rough at the top.
static func siren() -> AudioStreamWAV:
	if _cache.has("siren"):
		return _cache.siren
	var frames := RATE * 8
	var data := PackedByteArray()
	data.resize(frames * 2)
	var g := Loudness.gain("siren")
	var phase := 0.0
	for i in frames:
		var t := float(i) / RATE
		var sweep := 0.5 - 0.5 * cos(TAU * t / 8.0)
		var f := 620.0 + 760.0 * sweep
		phase += TAU * f / RATE
		# A horn's tone: a soft-clipped sine with some of its third harmonic.
		var v := tanh(2.2 * (sin(phase) + 0.25 * sin(3.0 * phase))) * 0.45
		data.encode_s16(i * 2, int(clampf(v * g, -1.0, 1.0) * 32000.0))
	_cache.siren = _wav(data, frames, "siren")
	return _cache.siren


const SIREN_NEAR := 0.0              # as loud as a siren gets, right beside you: its tier's level
const SIREN_CAB := -8.0              # and for those who sit in what it is on
const CARRY := 10.0                  # it is that loud for the first twenty meters, and then grows faint

## Lets a siren be heard as every other one is: clear while it goes by, and faint two streets off. In headphones it is
## loud enough so: it is one steady note, and a real one would hurt.
static func out_loud(a: AudioStreamPlayer3D) -> void:
	a.volume_db = CARRY
	a.max_db = SIREN_NEAR
	a.unit_size = 6.0
	a.max_distance = 350.0


## An engine turning over: a low note with its overtones, and a little roughness that is even all the way round. Noise that
## swells once in a loop is heard as a burst at every turn of it, above all from small speakers, which leave out the hum.
static func motor() -> AudioStreamWAV:
	if _cache.has("motor"):
		return _cache.motor
	var n := RATE / 2
	var hum := PackedFloat32Array()
	hum.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k: Array in [[1, 0.5], [2, 0.42], [3, 0.2], [4, 0.22], [6, 0.1]]:
			v += sin(TAU * 44.0 * k[0] * t + k[0]) * k[1]
		hum[i] = tanh(v * (1.0 + 0.25 * sin(TAU * 22.0 * t))) * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var all := n * 4
	var fade := n / 2
	var x := PackedFloat32Array()
	x.resize(all + fade)
	var rough := 0.0
	for i in x.size():
		rough += (rng.randf_range(-1.0, 1.0) - rough) * 0.04
		x[i] = rough * 0.08
	var data := PackedByteArray()
	data.resize(all * 2)
	var g := Loudness.gain("motor")
	for i in all:
		var r := x[i]
		if i < fade:
			var w := float(i) / fade
			r = x[all + i] * sqrt(1.0 - w) + r * sqrt(w)
		data.encode_s16(i * 2, int(clampf((hum[i % n] + r) * g, -1.0, 1.0) * 32000.0))
	_cache.motor = _wav(data, all, "motor")
	return _cache.motor


## A horn, two notes together; `deep` below 1 for a lorry's.
static func horn(deep: float) -> AudioStreamWAV:
	var key := "horn%.2f" % deep
	if _cache.has(key):
		return _cache[key]
	var data := PackedByteArray()
	data.resize(RATE * 2)
	var g := Loudness.gain(key)
	var a := roundf(400.0 * deep)
	var b := roundf(500.0 * deep)
	for i in RATE:
		var t := float(i) / RATE
		var v := tanh(2.5 * (sin(TAU * a * t) + sin(TAU * b * t) + 0.3 * sin(TAU * 2.0 * a * t))) * 0.4
		data.encode_s16(i * 2, int(clampf(v * g, -1.0, 1.0) * 32000.0))
	_cache[key] = _wav(data, RATE, key)
	return _cache[key]


## The rush of an extinguisher: broad noise with a low "whump" under it. `bright` (0-1) is how
## hissy it is: CO2 hisses, dry chemical and water are duller.
static func discharge(bright: float) -> AudioStreamWAV:
	var key := "discharge%.1f" % bright
	if _cache.has(key):
		return _cache[key]
	var x := PackedFloat32Array()
	x.resize(RATE + 1600)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lp := 0.0
	var low := 0.0
	var k := lerpf(0.15, 0.7, bright)
	for i in x.size():
		var n := rng.randf_range(-1.0, 1.0)
		lp += (n - lp) * k
		low += (n - low) * 0.02
		x[i] = lp * 0.5 + low * 1.6
	return _finish_loop(key, x, 1600)


## A home alarm's low-battery chirp: one short, high beep.
static func chirp() -> AudioStreamWAV:
	if _cache.has("chirp"):
		return _cache.chirp
	var frames := int(RATE * 0.09)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var g := Loudness.gain("chirp")
	for i in frames:
		var t := float(i) / RATE
		var env := minf(1.0, minf(t, 0.09 - t) / 0.012)
		data.encode_s16(i * 2, int(clampf(sin(TAU * 2400.0 * t) * env * 0.4 * g, -1.0, 1.0) * 32000.0))
	_cache.chirp = _wav(data, frames, "chirp")
	_cache.chirp.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return _cache.chirp


## A phone ringing: two bursts of a two-tone warble, then a rest. Loops.
static func ring() -> AudioStreamWAV:
	if _cache.has("ring"):
		return _cache.ring
	var frames := int(RATE * 2.4)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var g := Loudness.gain("ring")
	for i in frames:
		var t := float(i) / RATE
		var on := t < 0.4 or (t > 0.6 and t < 1.0)
		var u := fmod(t, 0.6)
		var env := minf(1.0, minf(u, 0.4 - u) / 0.01) if on else 0.0
		var hz := 880.0 if fmod(t, 0.1) < 0.05 else 1108.0
		data.encode_s16(i * 2, int((sin(TAU * hz * t) + 0.25 * sin(TAU * hz * 2.0 * t)) * env * 0.3 * g * 32000.0))
	_cache.ring = _wav(data, frames, "ring")
	return _cache.ring


## A hose stream: deep, steady rush of water.
static func hose() -> AudioStreamWAV:
	return discharge(0.0)


## Water from a sprinkler head: a finer rush than a hose's.
static func spray() -> AudioStreamWAV:
	if _cache.has("spray"):
		return _cache.spray
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x := PackedFloat32Array()
	x.resize(RATE + 1600)
	var low := 0.0
	for i in x.size():
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.35
		x[i] = low * 0.6
	return _finish_loop("spray", x, 1600)


static func _wav(data: PackedByteArray, frames: int, key: String) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.resource_name = key
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = frames
	return s


## Rain on the ground and on a roof: a steady wash with a patter of drops in it. Loops.
static func rain() -> AudioStreamWAV:
	if _cache.has("rain"):
		return _cache.rain
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var frames := RATE * 3
	var x := PackedFloat32Array()
	x.resize(frames)
	var low := 0.0
	var high := 0.0
	for i in frames:
		var n := rng.randf_range(-1.0, 1.0)
		low += (n - low) * 0.35
		high += (low - high) * 0.03
		x[i] = (low - high) * 0.32
	for k in 900:
		var at := rng.randi_range(0, frames - 200)
		var f := rng.randf_range(0.12, 0.4)
		var a := rng.randf_range(0.02, 0.12)
		for j in 160:
			x[at + j] += sin(j * f) * a * exp(-j * 0.04)
	return _finish_loop("rain", x, 2400)


## A roll of thunder, far or near.
static func thunder(near: bool) -> AudioStreamWAV:
	var key := "thunder near" if near else "thunder"
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 if near else 9
	var frames := RATE * 5
	var data := PackedByteArray()
	data.resize(frames * 2)
	var low := 0.0
	var lower := 0.0
	var swell := 0.0
	var g := Loudness.gain(key)
	for i in frames:
		var t := float(i) / RATE
		if i % 2200 == 0:
			swell = rng.randf_range(0.35, 1.0)
		var env := minf(t / (0.02 if near else 0.4), 1.0) * exp(-t * 0.75)
		var n := rng.randf_range(-1.0, 1.0)
		low += (n - low) * (0.06 if near else 0.025)
		lower += (low * swell - lower) * 0.05
		var crack := low * exp(-t * 7.0) * 1.6 if near else 0.0
		data.encode_s16(i * 2, int(clampf((lower * 7.0 + crack) * env * g, -1.0, 1.0) * 32000.0))
	_cache[key] = _wav(data, frames, key)
	return _cache[key]


## Joins a sound's end to its start and stores it as a loop.
static func _finish_loop(key: String, x: PackedFloat32Array, fade: int) -> AudioStreamWAV:
	var n := x.size() - fade
	var data := PackedByteArray()
	data.resize(n * 2)
	var g := Loudness.gain(key)
	for i in n:
		var v := x[i]
		if i < fade:
			v = lerpf(x[n + i], v, float(i) / fade)
		data.encode_s16(i * 2, int(clampf(v * g, -1.0, 1.0) * 32000.0))
	var s := _wav(data, n, key)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	_cache[key] = s
	return s


static func _shot(key: String, seconds: float, f: Callable) -> AudioStreamWAV:
	if not _cache.has(key):
		var frames := int(RATE * seconds)
		var data := PackedByteArray()
		data.resize(frames * 2)
		var g := Loudness.gain(key)
		for i in frames:
			data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE) * g, -1.0, 1.0) * 32000.0))
		_cache[key] = _wav(data, frames, key)
		_cache[key].loop_mode = AudioStreamWAV.LOOP_DISABLED
	return _cache[key]


## The small noises of a cabinet: click, clunk, beep, door, rattle, relay, unplug, wrench, zap.
static func small(what: String) -> AudioStreamWAV:
	match what:
		"click": return _shot("s_click", 0.05, func(t: float) -> float: return (randf() * 2.0 - 1.0) * exp(-t * 190.0) * 0.6 + sin(TAU * 1900.0 * t) * exp(-t * 120.0) * 0.3)
		"clunk": return _shot("s_clunk", 0.22, func(t: float) -> float: return (randf() * 2.0 - 1.0) * exp(-t * 90.0) * 0.5 + sin(TAU * 170.0 * t) * exp(-t * 26.0) * 0.7)
		"relay": return _shot("s_relay", 0.16, func(t: float) -> float: return (randf() * 2.0 - 1.0) * (exp(-t * 130.0) + (exp(-(t - 0.045) * 150.0) if t > 0.045 else 0.0)) * 0.6 + sin(TAU * 420.0 * t) * exp(-t * 50.0) * 0.4)
		"beep": return _shot("s_beep", 0.07, func(t: float) -> float: return sin(TAU * 1200.0 * t) * minf(1.0, minf(t, 0.07 - t) / 0.012) * 0.06)
		"door": return _shot("s_door", 0.7, func(t: float) -> float: return (randf() * 2.0 - 1.0) * (exp(-t * 60.0) * 0.5 + (exp(-(t - 0.5) * 45.0) * 0.7 if t > 0.5 else 0.0)) + sin(TAU * 95.0 * t) * (exp(-(t - 0.5) * 14.0) * 0.6 if t > 0.5 else 0.0))
		"rattle": return _shot("s_rattle", 0.3, func(t: float) -> float: return (randf() * 2.0 - 1.0) * exp(-fmod(t, 0.075) * 130.0) * 0.45)
		"unplug": return _shot("s_unplug", 0.12, func(t: float) -> float:
			var u := t if t < 0.045 else t - 0.045
			return ((randf() * 2.0 - 1.0) * exp(-u * 380.0) * 0.20 + sin(TAU * 640.0 * u) * exp(-u * 130.0) * 0.14) * (0.6 if t < 0.045 else 1.0))
		"wrench": return _shot("s_wrench", 0.42, func(t: float) -> float:
			var u := fmod(t, 0.07)
			return ((randf() * 2.0 - 1.0) * exp(-u * 330.0) * 0.12 + sin(TAU * 1100.0 * u) * exp(-u * 150.0) * 0.07) * minf(1.0, (0.42 - t) / 0.1))
		"zap": return _shot("s_zap", 0.35, func(t: float) -> float: return (randf() * 2.0 - 1.0) * signf(sin(TAU * 120.0 * t)) * exp(-t * 9.0) * 0.8)
		"crash": return _shot("s_crash", 1.5, func(t: float) -> float: return (randf() * 2.0 - 1.0) * (exp(-t * 14.0) * 0.9 + exp(-t * 4.0) * 0.16) + sin(TAU * (70.0 - 25.0 * t) * t) * exp(-t * 11.0) * 0.9 + sin(TAU * 410.0 * t) * sin(TAU * 233.0 * t) * exp(-t * 9.0) * 0.35 + (sin(TAU * (3100.0 + 900.0 * sin(t * 90.0)) * t) * 0.12 * exp(-fmod(t * 11.0, 1.0) * 5.0) * exp(-t * 2.6) if t > 0.09 else 0.0))
		"fall": return _shot("s_fall", 1.2, func(t: float) -> float: return sin(TAU * 62.0 * t) * exp(-t * 9.0) * 0.8 + (sin(TAU * 247.0 * t) + sin(TAU * 391.0 * t) * 0.7 + sin(TAU * 683.0 * t) * 0.4) * exp(-t * 4.5) * 0.28 + (randf() * 2.0 - 1.0) * exp(-t * 28.0) * 0.7)
		"skid": return _shot("s_skid", 1.3, func(t: float) -> float: return tanh(3.0 * (sin(TAU * (760.0 - 120.0 * t) * t + 2.0 * sin(TAU * 31.0 * t)) + 0.5 * sin(TAU * 1190.0 * t + 3.0 * sin(TAU * 23.0 * t)) + (randf() - 0.5) * 0.9)) * 0.28 * minf(1.0, minf(t / 0.05, (1.3 - t) / 0.35)))
		"ring": return _shot("s_ring", 2.6, func(t: float) -> float: return (sin(TAU * 2310.0 * t) * 0.6 + sin(TAU * 2352.0 * t) * 0.4) * minf(1.0, t / 0.15) * exp(-t * 1.5) * 0.5)
		"tick": return _shot("s_tick", 0.03, func(t: float) -> float: return sin(TAU * 990.0 * t) * exp(-t * 180.0) * 0.5)
	return chirp()


## A push button at a crosswalk that speaks, looped: "here" is one short tick a second, and "walk" nine a second with most
## of their sound at 880 Hz. MUTCD 4K.03 and 4K.04.
static func crossing(what: String) -> AudioStreamWAV:
	if what != "walk" and what != "here":
		return crossing("here")
	var key := "crossing_" + what
	if not _cache.has(key):
		var s: AudioStreamWAV
		if key == "crossing_walk":
			s = _shot(key, 1.0 / 9.0, func(t: float) -> float: return (sin(TAU * 880.0 * t) * 0.62 + sin(TAU * 1760.0 * t) * 0.18 + sin(TAU * 2640.0 * t) * 0.10) * minf(1.0, t / 0.0008) * exp(-t * 62.0))
		else:
			s = _shot(key, 1.0, func(t: float) -> float: return (sin(TAU * 880.0 * t) * 0.45 + sin(TAU * 1320.0 * t) * 0.12) * minf(1.0, t / 0.002) * exp(-t * 45.0) if t < 0.12 else 0.0)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return _cache[key]


## A locomotive's horn: five notes at once. Loops.
static func train_horn() -> AudioStreamWAV:
	if not _cache.has("train_horn"):
		_shot("train_horn", 1.0, func(t: float) -> float:
			var v := 0.0
			for f: float in [311.0, 370.0, 415.0, 494.0, 622.0]:
				v += sin(TAU * f * t) + 0.45 * sin(TAU * 2.0 * f * t) + 0.25 * sin(TAU * 3.0 * f * t)
			return tanh(v * 0.55) * 0.6)
		_cache.train_horn.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return _cache.train_horn


## The bell at a crossing. Loops, three strokes a second.
static func bell() -> AudioStreamWAV:
	if not _cache.has("bell"):
		_shot("bell", 0.34, func(t: float) -> float: return (sin(TAU * 1290.0 * t) * 0.5 + sin(TAU * 2110.0 * t) * 0.3 + sin(TAU * 3370.0 * t) * 0.15) * exp(-t * 11.0) * 0.7)
		_cache.bell.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return _cache.bell


## A step: the dull thud of a heel, and right after it the sole with a little scuff. No note rings in it. Three of each, and
## different by what it falls on.
static func step(on: String, i: int) -> AudioStreamWAV:
	# How bright the scuff is, how strong, how long it lasts, and how deep the thud goes, in Hz.
	var q: Array = {"pavement": [0.16, 0.55, 0.020, 92.0], "grass": [0.10, 1.10, 0.026, 60.0], "gravel": [0.30, 1.60, 0.022, 70.0],
		"snow": [0.22, 1.30, 0.030, 55.0], "floor": [0.12, 0.60, 0.014, 105.0], "metal": [0.20, 0.45, 0.018, 128.0]}[on]
	var h := TrashSounds.Hiss.new(hash(on) + i)
	var sole := 0.030 + 0.006 * i
	var body := func(t: float, by: float) -> float: return smoothstep(0.0, 0.006, t) * exp(-t / by) if t > 0.0 else 0.0
	return TrashSounds._one("step_%s%d" % [on, i], 0.09, func(t: float) -> float:
		h.kept += (h.low(q[0]) - h.kept) * 0.35
		var thud: float = sin(TAU * q[3] * t * (1.0 - 2.2 * t)) * body.call(t, 0.016) * 0.13
		return (thud + h.kept * q[1] * (0.8 * body.call(t, q[2]) + 0.6 * body.call(t - sole, q[2]))) * smoothstep(0.09, 0.07, t))


## The hum of a live cabinet: 120 hertz and its overtones. Loops.
static func hum() -> AudioStreamWAV:
	if not _cache.has("hum"):
		_shot("hum", 1.0, func(t: float) -> float: return sin(TAU * 120.0 * t) * 0.22 + sin(TAU * 240.0 * t) * 0.10 + sin(TAU * 360.0 * t) * 0.05 + sin(TAU * 60.0 * t) * 0.08)
		_cache.hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return _cache.hum


## A bicycle bell: two strokes of the thumb.
static func bike_bell() -> AudioStreamWAV:
	return _shot("s_bike_bell", 1.1, func(t: float) -> float:
		var v := 0.0
		for at: float in [0.0, 0.16]:
			if t > at:
				v += (sin(TAU * 2480.0 * (t - at)) * 0.5 + sin(TAU * 3910.0 * (t - at)) * 0.28 + sin(TAU * 5230.0 * (t - at)) * 0.12) * exp(-(t - at) * 6.5)
		return v * 0.42)


## The clicking of a back wheel that turns with the pedals still. Loops: sixteen clicks a second.
static func freewheel() -> AudioStreamWAV:
	if not _cache.has("freewheel"):
		_shot("freewheel", 0.5, func(t: float) -> float: return ((randf() * 2.0 - 1.0) * 0.5 + sin(TAU * 3300.0 * t) * 0.4) * exp(-fmod(t, 0.0625) * 420.0) * 0.5)
		_cache.freewheel.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return _cache.freewheel


## Tires on the road. Loops.
static func tires() -> AudioStreamWAV:
	if _cache.has("tires"):
		return _cache.tires
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var x := PackedFloat32Array()
	x.resize(RATE + 2000)
	var low := 0.0
	for i in x.size():
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.12
		x[i] = low * 0.8
	return _finish_loop("tires", x, 2000)
