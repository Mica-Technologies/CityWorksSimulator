class_name RadioVoice
extends RefCounted
## Turns a voice into a radio's: what a digital radio does to speech, what happens to it when the signal
## fails, and the hiss, tail and tones around it. Works on blocks of samples, so the same code serves
## recorded dispatch and live voices, on any thread. One RadioVoice for each stream: it keeps state.
##
##     var v := RadioVoice.new(22050)
##     var out := v.process(block, {"bits": 0.02})            # digital
##     var out := v.process(block, {"s": 0.3, "plain": true}) # an analogue repeater

const RATE := 8000
const FRAME := 160                  # 20 ms, as digital radios send it
const ORDER := 10
const AMP := 0.3

var rate := RATE                    # of what comes in and goes out
var _in := PackedFloat32Array()     # at 8 kHz, waiting to fill a frame
var _pos := 0.0                     # where the next 8 kHz sample falls in the block coming in
var _sum := 0.0
var _count := 0
var _hp_x := 0.0
var _hp_y := 0.0
var _lp := 0.0
var _lp_in := 0.0
var _past := PackedFloat32Array()   # the synthesis filter's memory
var _back := PackedFloat32Array()   # and the analysis filter's
var _k := PackedFloat32Array()      # the last good frame's filter
var _gain := 0.0
var _pitch := 0
var _since := 0
var _bad := 0
var _prev := 0.0
var _agc := 4.0
var _rng := RandomNumberGenerator.new()


func _init(rate_ := RATE, seed_ := 7) -> void:
	rate = rate_
	_rng.seed = seed_
	_past.resize(ORDER)
	_back.resize(ORDER)
	_k.resize(ORDER)


## One block. `how` holds any of: bits (share wrong, for digital), s (0..1, for analogue), plain (analogue),
## level (automatic gain, for a live microphone). Gives back as many samples as came in, give or take a frame.
func process(block: PackedFloat32Array, how := {}) -> PackedFloat32Array:
	_take(block)
	var out := PackedFloat32Array()
	while _in.size() >= FRAME:
		var f := _in.slice(0, FRAME)
		_in = _in.slice(FRAME)
		if how.get("level", false):
			_even(f)
		out.append_array(_plain(f, how.get("s", 1.0)) if how.get("plain", false) else _digital(f, how.get("bits", 0.0)))
	return _give(out)


## A whole recording at once: the key's chirp, the voice through the radio, and the tail.
static func whole(voice: PackedFloat32Array, rate_: int, how := {}) -> PackedFloat32Array:
	var v := RadioVoice.new(rate_, how.get("seed", 7))
	var padded := voice.duplicate()
	padded.resize(voice.size() + int(rate_ * 0.04))
	var out := v.process(padded, how)
	out.append_array(tail(rate_, how.get("plain", false)))
	return out


# ---------------------------------------------------------------- rates and filters

## Down to 8 kHz, each sample the average of those it covers, and through the 300 to 3,000 Hz of a radio.
func _take(block: PackedFloat32Array) -> void:
	var step := float(RATE) / rate
	for x in block:
		_sum += x
		_count += 1
		_pos += step
		while _pos >= 1.0:
			_pos -= 1.0
			var y := _sum / _count if _count else _lp_in
			_lp_in = y
			_sum = 0.0
			_count = 0
			_hp_y = 0.8093 * (_hp_y + y - _hp_x)
			_hp_x = y
			_lp += 0.7021 * (_hp_y - _lp)
			_in.append(_lp)


func _give(at8: PackedFloat32Array) -> PackedFloat32Array:
	if rate == RATE:
		return at8
	var out := PackedFloat32Array()
	var n := int(at8.size() * float(rate) / RATE)
	out.resize(n)
	var step := float(RATE) / rate
	for i in n:
		var p := i * step
		var k := int(p)
		var a := _prev if k == 0 else at8[k - 1]
		out[i] = lerpf(a, at8[mini(k, at8.size() - 1)], p - k)
	if at8.size():
		_prev = at8[-1]
	return out


## Brings a quiet microphone up and a loud one down: down at once, up slowly, and never on silence.
func _even(f: PackedFloat32Array) -> void:
	var sq := 0.0
	var top := 0.0
	for x in f:
		sq += x * x
		top = maxf(top, absf(x))
	var rms := sqrt(sq / f.size())
	var to := _agc
	if rms > 0.003:
		var want := clampf(0.159 / rms, 0.25, 16.0)
		to = want if want < _agc else _agc + (want - _agc) * 0.06
	if top * to > 0.885:
		to = 0.885 / top
	for i in f.size():
		f[i] *= lerpf(_agc, to, float(i) / f.size())
	_agc = to


static func _soft(x: float) -> float:
	x = clampf(x, -1.4, 1.4)
	return x - x * x * x / 12.0


# ---------------------------------------------------------------- analogue

## An FM channel: hiss that comes up as the signal goes down, and holes in it at the edge.
func _plain(f: PackedFloat32Array, s: float) -> PackedFloat32Array:
	var noise := 0.02 if s >= 0.3 else minf(0.6, 0.02 + (0.3 - s) * 2.0)
	if s < 0.25 and _rng.randf() < (0.25 - s) * 2.4:
		noise = 1.0
	for i in f.size():
		f[i] = _soft(f[i] * (1.0 - noise) * 1.6 + _rng.randf_range(-1.0, 1.0) * noise * 0.5)
	return f


# ---------------------------------------------------------------- digital

## A frame through a voice coder: the shape of the throat and the note of the voice are sent, not the sound.
## With bits wrong the last good frame is said again, then fades: the warble and the holes of a digital radio.
func _digital(f: PackedFloat32Array, bits: float) -> PackedFloat32Array:
	# The code mends about one bit in forty; past that whole frames are lost.
	var lost := _rng.randf() < clampf((bits - 0.018) * 9.0, 0.0, 0.94)
	var odd := not lost and _rng.randf() < clampf((bits - 0.008) * 5.0, 0.0, 0.35)
	var res := PackedFloat32Array()
	res.resize(FRAME)
	if not lost:
		_bad = 0
		_study(f, res)
		if odd:
			# A wrong bit in the pitch or the shape: a chirp.
			_pitch = int(clampf((_pitch if _pitch else 60) * _rng.randf_range(0.55, 1.7), 20, 140))
			var dull := _rng.randf_range(0.72, 1.0)
			for i in ORDER:
				_k[i] *= pow(dull, i + 1)
			_gain *= _rng.randf_range(0.5, 1.1)
	else:
		_bad += 1
		_gain *= 0.8 if _bad < 4 else 0.3
		if _bad > 1 and _pitch:
			_pitch = clampi(_pitch + _rng.randi_range(-3, 3), 20, 140)
	# Its own buzz for a voiced sound and hiss for the rest, with some of the real voice so that words stay words.
	var own := 0.0 if lost else 0.62
	var out := PackedFloat32Array()
	out.resize(FRAME)
	var buzz := sqrt(float(maxi(_pitch, 1))) * _gain
	for i in FRAME:
		var e := 0.0
		if _pitch > 0:
			_since += 1
			if _since >= _pitch:
				_since = 0
				e = buzz
			e += _rng.randf_range(-1.0, 1.0) * _gain * 0.18
		else:
			e = _rng.randf_range(-1.7, 1.7) * _gain
		e = lerpf(e, res[i], own)
		for j in ORDER:
			e -= _k[j] * _past[j]
		if not is_finite(e) or absf(e) > 4.0:
			e = clampf(e, -4.0, 4.0) if is_finite(e) else 0.0
		for j in range(ORDER - 1, 0, -1):
			_past[j] = _past[j - 1]
		_past[0] = e
		# Sixteen bits are more than it needs: the coarseness is part of the sound.
		out[i] = _soft(roundf(e * 1.5 * 200.0) / 200.0)
	return out


## Finds the filter, the loudness and the note of one frame, and leaves what the filter does not explain in `res`.
func _study(f: PackedFloat32Array, res: PackedFloat32Array) -> void:
	var r := PackedFloat32Array()
	r.resize(ORDER + 1)
	for lag in ORDER + 1:
		var sum := 0.0
		for i in range(lag, FRAME):
			sum += f[i] * f[i - lag]
		r[lag] = sum
	var a := PackedFloat32Array()
	a.resize(ORDER)
	var err := r[0] * 1.002 + 1.0e-7
	for i in ORDER:
		var acc := r[i + 1]
		for j in i:
			acc += a[j] * r[i - j]
		var k := -acc / err
		var old := a.duplicate()
		a[i] = k
		for j in i:
			a[j] = old[j] + k * old[i - 1 - j]
		err *= 1.0 - k * k
	# Each frame's figures are sent in few steps.
	var wide := 1.0
	for i in ORDER:
		wide *= 0.992
		_k[i] = roundf(a[i] * wide * 24.0) / 24.0 if i > 1 else a[i] * wide
	var sq := 0.0
	for i in FRAME:
		var e := f[i]
		for j in ORDER:
			e += _k[j] * (f[i - 1 - j] if i > j else _back[j - i])
		res[i] = e
		sq += e * e
	for j in ORDER:
		_back[j] = f[FRAME - 1 - j]
	_gain = sqrt(sq / FRAME)
	# The note: the lag at which the frame is most like itself, from 57 to 400 Hz.
	var best := 0.0
	var at := 0
	var lag := 20
	while lag < 140:
		var sum := 0.0
		var i := lag
		while i < FRAME:
			sum += f[i] * f[i - lag]
			i += 2
		sum *= 2.0 * FRAME / (FRAME - lag)
		if sum > best:
			best = sum
			at = lag
		lag += 1 if lag < 60 else 2
	_pitch = at if r[0] > 1.0e-5 and best > r[0] * 0.38 else 0


# ---------------------------------------------------------------- tones

## The noises a radio makes by itself: permit, busy, denied, out_of_range, call_back, emergency, time_out, low_battery.
static func tone(name: String, rate_ := 22050) -> PackedFloat32Array:
	match name:
		"permit": return beeps(rate_, [[1800, 35], [0, 25], [1800, 35], [0, 25], [1800, 35]])
		"busy": return beeps(rate_, [[480, 220, 620], [0, 200], [480, 220, 620]])
		"denied": return beeps(rate_, [[310, 450]])
		"out_of_range": return beeps(rate_, [[310, 160], [0, 90], [310, 160], [0, 90], [310, 160]])
		"call_back": return beeps(rate_, [[1050, 60], [0, 30], [1400, 60], [0, 30], [1050, 60], [0, 30], [1400, 60]])
		"emergency": return beeps(rate_, [[900, 130], [1350, 130], [900, 130], [1350, 130], [900, 130], [1350, 130]])
		"time_out": return beeps(rate_, [[700, 700]])
		"low_battery": return beeps(rate_, [[1200, 60], [0, 60], [900, 90]])
	return PackedFloat32Array()


## [[Hz, milliseconds, a second Hz], ...] with soft ends. 0 Hz is a gap.
static func beeps(rate_: int, list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for b: Array in list:
		var n := int(rate_ * float(b[1]) / 1000.0)
		var edge := minf(rate_ * 0.005, n / 2.0)
		for i in n:
			if float(b[0]) <= 0.0:
				out.append(0.0)
				continue
			var x := sin(TAU * float(b[0]) * i / rate_)
			if b.size() > 2:
				x = (x + sin(TAU * float(b[2]) * i / rate_)) * 0.5
			out.append(x * AMP * minf(1.0, minf(i, n - i) / edge))
	return out


## A station's name in Morse, as every repeater has to send now and then.
static func morse(text: String, rate_ := 22050) -> PackedFloat32Array:
	const CODE := {"A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.", "G": "--.", "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..", "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--", "Z": "--..",
		"0": "-----", "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....", "6": "-....", "7": "--...", "8": "---..", "9": "----."}
	var list := []
	for ch in text.to_upper():
		if ch == " ":
			list.append([0, 66 * 4])
			continue
		for m: String in CODE.get(ch, ""):
			list.append([700, 66 if m == "." else 198])
			list.append([0, 66])
		list.append([0, 132])
	return beeps(rate_, list)


## The end of a transmission: a burst of noise dying away on an analogue channel, a small click on a digital one.
static func tail(rate_ := 22050, plain := false, seed_ := 3) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out := PackedFloat32Array()
	var n := int(rate_ * (0.15 if plain else 0.035))
	var y := 0.0
	for i in n:
		y += 0.55 * (rng.randf_range(-1.0, 1.0) - y)
		out.append(y * (0.34 if plain else 0.10) * (1.0 - float(i) / n))
	return out


static func hiss(seconds: float, rate_ := 22050, loud := 0.2, seed_ := 5) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out := PackedFloat32Array()
	out.resize(int(seconds * rate_))
	var y := 0.0
	for i in out.size():
		y += 0.6 * (rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * loud
	return out


# ---------------------------------------------------------------- for the engine

static func stream(samples: PackedFloat32Array, rate_ := 22050, loop := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in samples.size():
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate_
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w


static func samples(w: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var wide := 2 if w.stereo else 1
	if w.format == AudioStreamWAV.FORMAT_16_BITS:
		out.resize(w.data.size() / 2 / wide)
		for i in out.size():
			out[i] = w.data.decode_s16(i * 2 * wide) / 32768.0
	return out


## One of the radio's own tones, ready to play.
static func sounded(tone_: String) -> AudioStreamWAV:
	var x := tone(tone_)
	var g := Loudness.gain("net_" + tone_)
	for i in x.size():
		x[i] *= g
	var w := stream(x)
	w.resource_name = "net_" + tone_
	return w


## A bus that makes whatever plays on it sound as if it came from a radio's small speaker. `small` is a
## handheld, otherwise a console or a truck. Made once; ask again for its name.
static func bus(small := true) -> StringName:
	var name := &"RadioSmall" if small else &"RadioDesk"
	if AudioServer.get_bus_index(name) >= 0:
		return name
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, name)
	AudioServer.set_bus_send(i, &"Voices" if AudioServer.get_bus_index(&"Voices") >= 0 else &"Master")
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 420.0 if small else 260.0
	hp.resonance = 0.6
	var peak := AudioEffectEQ6.new()
	peak.set_band_gain_db(3, 5.0 if small else 2.0)
	peak.set_band_gain_db(4, 2.0)
	var push := AudioEffectDistortion.new()
	push.mode = AudioEffectDistortion.MODE_OVERDRIVE
	push.drive = 0.10 if small else 0.03
	push.post_gain = -2.0
	var press := AudioEffectCompressor.new()
	press.threshold = -18.0
	press.ratio = 5.0
	press.gain = 4.0
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 3600.0 if small else 4200.0
	for e: AudioEffect in [hp, peak, push, press, lp]:
		AudioServer.add_bus_effect(i, e)
	return name


# ---------------------------------------------------------------- one byte a sample, for sending over a network

static func pack(f: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(f.size())
	for i in f.size():
		var s := int(clampf(f[i], -1.0, 1.0) * 32767.0)
		var sign := 0x80 if s < 0 else 0
		s = mini(absi(s), 32635) + 0x84
		var e := 7
		var mask := 0x4000
		while e > 0 and not s & mask:
			mask >>= 1
			e -= 1
		out[i] = ~(sign | (e << 4) | ((s >> (e + 3)) & 15)) & 0xff
	return out


static func unpack(b: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(b.size())
	for i in b.size():
		var u := ~b[i] & 0xff
		var s := ((((u & 15) << 3) + 0x84) << ((u >> 4) & 7)) - 0x84
		out[i] = (-s if u & 0x80 else s) / 32768.0
	return out
