class_name RadioSound
extends Node3D
## A radio's loudspeaker: it plays what a Dispatcher sends on the talkgroups it is set to. Carried, it is
## heard in the ear; otherwise from where this node stands, on a desk or in a vehicle.
##
## All radios share a bus that makes them sound like one. How well this radio receives is `quality`:
## 1 is clear, below about 0.7 hiss comes in and the voice drops out, and near 0 there is nothing.

## What this radio let the player hear: for captions that fail as the signal does.
signal heard(talkgroup: String, who: String, text: String, quality: float)
signal finished

const BUS := "Radio"
const RATE := 22050
const DEAF := 0.06                  # below this the receiver stays shut

var carried := true                 # from the next transmission on
var on := true
var quality := 1.0
var volume_db := 0.0
var talkgroups: Array = ["Police", "Fire", "City works"]
var playing := {}                   # the transmission now, or empty
var _voice: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _voice_3d: AudioStreamPlayer3D
var _hiss_3d: AudioStreamPlayer3D
var _left := 0.0
var _gap := 0.0                     # seconds more of this stretch, heard or lost
var _lost := false
var _rng := RandomNumberGenerator.new()
static var _made := {}


func _ready() -> void:
	make_bus()
	Dice.shake(_rng, "radio sound")
	_voice = _flat()
	_hiss = _flat()
	_voice_3d = _placed()
	_hiss_3d = _placed()


func _flat() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS
	add_child(p)
	return p


func _placed() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = BUS
	p.unit_size = 1.6
	p.max_distance = 28.0
	p.attenuation_filter_cutoff_hz = 20500.0
	add_child(p)
	return p


func listen(d: Dispatcher) -> void:
	d.sent.connect(receive)


## Takes a transmission, unless it is off, set to other talkgroups, or on something that matters as much.
func receive(tx: Dictionary) -> void:
	if not on or tx.talkgroup not in talkgroups or quality < DEAF:
		return
	if not playing.is_empty() and int(playing.priority) >= int(tx.priority):
		return
	stop()
	var all := AudioStreamPlaylist.new()
	all.loop = false
	all.shuffle = false
	all.fade_time = 0.0
	var parts: Array[AudioStream] = [tone("chirp")]
	if tx.alert:
		parts.append(tone("alert"))
	var bank: PhraseBank = tx.bank
	parts.append_array(bank.line(tx.voice, tx.parts))
	parts.append(tone("tail"))
	all.stream_count = parts.size()
	for i in parts.size():
		all.set_list_stream(i, parts[i])
	playing = tx
	_left = float(tx.seconds) + 0.1
	_gap = 0.0
	_lost = false
	_set_levels()
	var v: Node = _voice if carried else _voice_3d
	v.stream = all
	v.play()
	var h: Node = _hiss if carried else _hiss_3d
	h.stream = tone("hiss")
	h.play(_rng.randf_range(0.0, 1.0))
	heard.emit(tx.talkgroup, tx.who, tx.text, quality)


func stop() -> void:
	for p: Node in [_voice, _hiss, _voice_3d, _hiss_3d]:
		p.stop()
	playing = {}


func _process(delta: float) -> void:
	if playing.is_empty():
		return
	_left -= delta
	if _left <= 0.0 or not on:
		stop()
		finished.emit()
		return
	_gap -= delta
	if _gap <= 0.0:
		# The worse the signal, the more often a stretch is lost, and the longer it is.
		var bad := clampf((0.72 - quality) / 0.66, 0.0, 1.0)
		_lost = _rng.randf() < pow(bad, 0.8) * 0.92
		_gap = _rng.randf_range(0.04, 0.10 + 0.5 * bad) if _lost else _rng.randf_range(0.06, 0.12 + 0.9 * (1.0 - bad))
	_set_levels()


func _set_levels() -> void:
	var bad := clampf((0.85 - quality) / 0.8, 0.0, 1.0)
	var voice := volume_db - 5.0 * bad - (70.0 if _lost or quality < DEAF else 0.0)
	var hiss := volume_db + (lerpf(-58.0, -26.0, sqrt(bad)) if quality >= DEAF else -80.0) + (3.0 if _lost else 0.0)
	_voice.volume_db = voice
	_voice_3d.volume_db = voice
	_hiss.volume_db = hiss
	_hiss_3d.volume_db = hiss


# ---------------------------------------------------------------- the sound of a radio

## The bus: a small loudspeaker's narrow band, a compressor that evens the voices out, and a trace of the
## coarse, slightly hollow sound that a digital voice coder leaves.
static func make_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, "Master")
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = 300.0
	low.resonance = 0.6
	low.db = AudioEffectFilter.FILTER_24DB
	var press := AudioEffectCompressor.new()
	press.threshold = -26.0
	press.ratio = 5.0
	press.attack_us = 400.0
	press.release_ms = 90.0
	press.gain = 18.0          # it listens to the peaks, so it takes a lot off
	var coarse := AudioEffectDistortion.new()
	coarse.mode = AudioEffectDistortion.MODE_LOFI
	coarse.drive = 0.52
	coarse.keep_hf_hz = 16000.0
	var hollow := AudioEffectChorus.new()
	hollow.voice_count = 2
	hollow.dry = 0.85
	hollow.wet = 0.32
	for v in 2:
		hollow.set_voice_delay_ms(v, [3.1, 5.3][v])
		hollow.set_voice_depth_ms(v, 0.35)
		hollow.set_voice_rate_hz(v, [2.3, 3.7][v])
		hollow.set_voice_level_db(v, 0.0)
		hollow.set_voice_pan(v, 0.0)
		hollow.set_voice_cutoff_hz(v, 6000.0)
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = 3400.0
	high.resonance = 0.6
	high.db = AudioEffectFilter.FILTER_24DB
	var limit := AudioEffectHardLimiter.new()
	limit.pre_gain_db = 10.0    # speech comes out at its tier: see docs/sound.md
	limit.ceiling_db = -4.0
	for e: AudioEffect in [low, press, coarse, hollow, high, limit]:
		AudioServer.add_bus_effect(i, e)


static func set_volume(db: float) -> void:
	make_bus()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), db)


## Tones made in code: "chirp" (the system gives the channel), "alert" (a station is called), "tail" (the
## receiver shuts) and "hiss", which goes round without a seam.
static func tone(name_: String) -> AudioStreamWAV:
	if _made.has(name_):
		return _made[name_]
	var secs: float = {"chirp": Dispatcher.KEY_UP, "alert": Dispatcher.ALERT, "tail": Dispatcher.TAIL, "hiss": 2.0}[name_]
	var n := int(secs * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var g := Loudness.gain("radio_" + name_)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var soft := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match name_:
			"chirp":
				# Three quick beeps, then a breath before the voice.
				var k := int(t / 0.055)
				var u := fmod(t, 0.055)
				if k < 3 and u < 0.032:
					v = 0.13 * sin(TAU * 910.0 * t) * clampf(minf(u, 0.032 - u) / 0.004, 0.0, 1.0)
			"alert":
				# Two long notes, the second higher.
				var second := t >= 0.9
				var u := t - 0.9 if second else t
				var len_ := 1.15 if second else 0.88
				if u < len_:
					v = 0.16 * sin(TAU * (1153.0 if second else 788.0) * t) * clampf(minf(u, len_ - u) / 0.012, 0.0, 1.0)
			"tail":
				soft += (rng.randf_range(-1.0, 1.0) - soft) * 0.6
				v = soft * 0.20 * clampf(t / 0.004, 0.0, 1.0) * (1.0 if t < 0.07 else exp(-(t - 0.07) * 55.0))
			"hiss":
				v = rng.randf_range(-0.7, 0.7)
		data.encode_s16(i * 2, int(clampf(v * g, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.resource_name = "radio_" + name_
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if name_ == "hiss":
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	_made[name_] = w
	return w
