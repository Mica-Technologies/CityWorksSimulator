class_name Talk
extends Node
## The microphone: opened only while the player is in somebody's company and has turned voice on, and sent only
## while the key is held. Speech is made small enough for any network: 12,000 samples a second, a byte each.

signal spoke(packet: PackedByteArray)

const RATE := 12000
const PACKET := 480                 # samples: a twenty-fifth of a second

var on := false                     # the key is held
var level := 0.0                    # how loud, for the light on the screen
var _mic := AudioStreamPlayer.new()
var _tap: AudioEffectCapture
var _left := PackedFloat32Array()
var _tail := PackedVector2Array()    # what the last look did not use up
var _at := 0.0
var _open := false


func open(yes: bool) -> void:
	if yes == _open:
		return
	_open = yes
	if not yes:
		_mic.stop()
		return
	if _tap == null:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Microphone")
		_tap = AudioEffectCapture.new()
		_tap.buffer_length = 0.3
		AudioServer.add_bus_effect(i, _tap)
		AudioServer.set_bus_mute(i, true)
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = &"Microphone"
		add_child(_mic)
	_tap.clear_buffer()
	_drop()
	_mic.play()


func _drop() -> void:
	level = 0.0
	_left.clear()
	_tail.clear()
	_at = 0.0


func _process(_delta: float) -> void:
	if not _open:
		return
	var n := _tap.get_frames_available()
	if n <= 0:
		return
	var f := _tap.get_buffer(n)
	if on:
		take(f, AudioServer.get_mix_rate())
	else:
		_drop()


## Down to our own rate, the samples in between averaged, and sent on in packets. Sound comes in lengths that are
## no whole number of ours: the rest is kept for the next time, or every look would leave a gap to be heard.
func take(f: PackedVector2Array, rate: float) -> void:
	f = _tail + f
	var step := rate / RATE
	var i := _at
	while i + step < f.size():
		var sum := 0.0
		var a := int(i)
		var b := maxi(a + 1, int(i + step))
		for k in range(a, b):
			sum += f[k].x + f[k].y
		_left.append(sum / (2.0 * (b - a)))
		i += step
	_tail = f.slice(int(i))
	_at = i - int(i)
	while _left.size() >= PACKET:
		var part := _left.slice(0, PACKET)
		_left = _left.slice(PACKET)
		level = 0.0
		for x in part:
			level = maxf(level, absf(x))
		spoke.emit(press(part))


## Takes the next `most` samples from everybody who talks, one over the other, as a radio gives them. Where two together
## are too loud for it they are held down, and not cut off.
static func mix(held: Dictionary, most: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for id: Variant in held:
		out.resize(maxi(out.size(), mini(most, held[id].size())))
	if out.is_empty():
		return out
	for id: Variant in held.keys():
		var l: PackedFloat32Array = held[id]
		for i in mini(out.size(), l.size()):
			out[i] += l[i]
		if l.size() > out.size():
			held[id] = l.slice(out.size())
		else:
			held.erase(id)
	for i in out.size():
		var a := absf(out[i])
		if a > 0.8:
			out[i] = signf(out[i]) * (0.8 + 0.2 * (1.0 - exp(-(a - 0.8) * 5.0)))
	return out


## A byte a sample, finer near nothing (mu-law).
static func press(s: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(s.size())
	for i in s.size():
		var x := clampf(s[i], -1.0, 1.0)
		out[i] = int(roundf(127.0 * signf(x) * log(1.0 + 255.0 * absf(x)) / log(256.0))) + 128
	return out


static func open_up(b: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(b.size())
	for i in b.size():
		var y := (b[i] - 128) / 127.0
		out[i] = signf(y) * (pow(256.0, absf(y)) - 1.0) / 255.0
	return out
