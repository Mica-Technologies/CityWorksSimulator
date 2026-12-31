extends Node
## Every sound of the game, found by SoundList, measured against its tier in data/loudness.json (docs/sound.md):
##   godot --headless --path game res://scenes/sounds_test.tscn -- --test
##   ... -- --test --set      works out the gains again, after a sound or a tier has changed, and writes them down
## A sound without a tier fails, and so does one that is off it by 3 dB, one that is cut off at the top, a loop that clicks
## or bursts, and a piercing note. The voices are measured as the radio's bus lets them out. For sirens see siren_test.gd.

const EVEN := ["motor", "m_truck_idle", "m_truck", "m_bus_idle", "hum", "tires", "rolling", "metro_whine", "discharge0.0"]
const PIERCING := 2600.0                                      # Hz: a clear note above it hurts
const HIGH := ["s_bike_bell", "freewheel", "fare_coins", "d_glass", "glass0", "glass1", "glass2"]     # small and short, and glass is glass

var fails := 0
var checks := 0


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var made := {}
	for q: Array in SoundList.all():
		var s: AudioStreamWAV = q[1]
		ok(s != null and s.resource_name != "", "%s: it has a name to look it up by" % q[0])
		if s and s.resource_name != "" and not made.has(s.resource_name):
			made[s.resource_name] = s
	if GameState.args.has("set"):
		_write_gains(made)
	else:
		_levels(made)
		_loops(made)
		_code()
		await _net()
		await _out()
		_slider()
		await _radio()
		print("sounds: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _levels(made: Dictionary) -> void:
	print("  due    is    note, share   seconds  peak  sound")
	for key: String in made:
		if key.begins_with("radio_"):
			continue
		var x := _heard_at(made[key])
		var is_ := Loudness.loud(x)
		var due := Loudness.due(key)
		var top := 0.0
		for v in x:
			top = maxf(top, absf(v))
		var note := Loudness.note(x)
		print("  %4.0f %6.1f  %5.0f Hz %3.0f%%  %5.2f  %5.1f  %s (%s)" % [due, is_, note[0], note[1] * 100.0, x.size() / 22050.0, linear_to_db(top), key, Loudness.table().sounds.get(key, ["no tier"])[0]])
		ok(due < 0.0, "%s: it has a tier in data/loudness.json" % key)
		ok(due == 0.0 or absf(is_ - due) <= 3.0, "%s: it is %.1f dB, and its tier %.0f" % [key, is_, due])
		ok(top < 0.97, "%s: it isn't cut off at the top: %.2f" % [key, top])
		ok(note[0] < PIERCING or note[1] < 0.4 or key in HIGH, "%s: no piercing note: %.0f Hz" % [key, note[0]])
	for key: String in Loudness.table().sounds:
		ok(made.has(key) or key in ["radio_recordings"], "%s: it is in data/loudness.json, and nothing makes it" % key)


## At the rate Loudness measures by. Recordings have twice as many samples.
func _heard_at(s: AudioStreamWAV) -> PackedFloat32Array:
	var x := RadioVoice.samples(s)
	if s.mix_rate < 40000:
		return x
	var out := PackedFloat32Array()
	out.resize(x.size() / 2)
	for i in out.size():
		out[i] = (x[i * 2] + x[i * 2 + 1]) / 2.0
	return out


func _write_gains(made: Dictionary) -> void:
	var t := Loudness.table()
	for key: String in made:
		if FileAccess.file_exists("res://sounds/real/%s.wav" % key):
			continue                 # tools/sounds/build.mjs has put it there
		if t.sounds.has(key) and not key.begins_with("radio_"):
			var q: Array = t.sounds[key]
			t.sounds[key] = [q[0], snappedf((float(q[1]) if q.size() > 1 else 0.0) + float(t.tiers[q[0]]) - Loudness.loud(RadioVoice.samples(made[key])), 0.1)]
		elif not t.sounds.has(key):
			print("no tier yet: ", key)
	var rows: Array = t.sounds.keys().map(func(k: String) -> String: return "\t\t%s: %s" % [JSON.stringify(k), JSON.stringify(t.sounds[k])])
	var f := FileAccess.open(Loudness.FILE, FileAccess.WRITE)
	f.store_string("{\n\t\"about\": %s,\n\t\"tiers\": %s,\n\t\"sounds\": {\n%s\n\t}\n}\n" % [JSON.stringify(t.about), JSON.stringify(t.tiers, "", false), ",\n".join(rows)])


## No loop has a jump where it starts again, and what should be even is even.
func _loops(made: Dictionary) -> void:
	for key: String in made:
		if made[key].loop_mode != AudioStreamWAV.LOOP_FORWARD:
			continue
		var x := RadioVoice.samples(made[key])
		var most := 0.0
		for i in x.size() - 1:
			most = maxf(most, absf(x[i + 1] - x[i]))
		ok(absf(x[0] - x[-1]) <= most * 1.05 + 0.0005, "%s: no click where it starts again: %.4f, %.4f inside" % [key, absf(x[0] - x[-1]), most])
		if key in EVEN:
			var l := Loudness.levels(Loudness.heard(_heard_at(made[key])), 0.05)
			ok(l.max() - l.min() < 6.0, "%s: it's even, with no bursts: %.0f to %.0f dB" % [key, l.min(), l.max()])


## Nothing in the code turns a sound up beyond its tier.
func _code() -> void:
	var r := RegEx.create_from_string("\\.(volume_db|max_db) = [1-9][0-9.]*")
	for f in SoundList.scripts():
		for m in r.search_all(FileAccess.get_file_as_string(f)):
			ok(false, "%s: %s. Give the sound a higher tier instead" % [f.get_file(), m.get_string()])


## The highest level of a bus over half a second, in dB.
func _peak(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	await get_tree().create_timer(0.3).timeout
	var most := -200.0
	var by := Dice.msec() + 500
	while Dice.msec() < by:
		await get_tree().process_frame
		most = maxf(most, AudioServer.get_bus_peak_volume_left_db(i, 0))
	return most


## The net under it all: a note as loud as can be, right at the ear.
func _net() -> void:
	AudioServer.set_bus_mute(0, false)
	var x := PackedFloat32Array()
	x.resize(22050)
	for i in x.size():
		x[i] = sin(TAU * 3000.0 * i / RATE_) * 0.99
	var ear := Camera3D.new()
	add_child(ear)
	ear.current = true
	var a := AudioStreamPlayer3D.new()
	a.stream = RadioVoice.stream(x, 22050, true)
	a.volume_db = 24.0
	a.max_db = 6.0
	a.unit_size = 50.0
	add_child(a)
	a.play()
	var at := await _peak("City")
	ok(a.max_db <= 0.0 and at < -7.0, "a note at full strength is held down: %.1f dB" % at)
	a.queue_free()
	# The street in a storm, with a siren and a truck backing up, is under the limit, so nothing is pushed down by it.
	var all := []
	for s: AudioStreamWAV in [Sounds.rain(), Sounds.siren(), TrashSounds.reverse(), Sounds.motor()]:
		var p := AudioStreamPlayer.new()
		p.stream = s
		add_child(p)
		p.play()
		all.append(p)
	at = await _peak("City")
	var hum := await _peak("Engines")
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("City"), 0, false)
	var free_ := await _peak("City")
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("City"), 0, true)
	print("  a storm, a siren, and a truck backing up, all at the ear: %.1f dB, %.1f without the limit; its engine %.1f dB" % [at, free_, hum])
	ok(free_ < -8.0, "a busy street hardly reaches the limit, so it isn't pushed down: %.1f dB" % free_)
	ok(hum > -60.0, "engines are on a bus of their own: %.1f dB" % hum)
	for p: AudioStreamPlayer in all:
		p.queue_free()


const RATE_ := 22050.0

## What the loudest things are where they come out: as loud as their tier, and never above the top of it.
func _out() -> void:
	Premises._sound_bus()
	for q: Array in [["City", EngineSounds.air_horn()], ["City", Sounds.train_horn()], ["City", Sounds.horn(0.62)], ["City", Sounds.siren()], ["City", PoliceSounds.whistle("stop")],
			["Alarms", Tones.get_tone("horn_code3", true)], ["Alarms", Tones.get_tone("horn_steady", true)], ["Alarms", Tones.get_tone("home_t3", true)], ["Alarms", Tones.get_tone("voice_whoop", true)], ["Alarms", Tones.get_tone("gong", true)]]:
		var i := AudioServer.get_bus_index(q[0])
		var x := await _heard(q[0], [q[1]])
		var is_: float = Loudness.loud(x) + AudioServer.get_bus_volume_db(i)
		var due := Loudness.due(q[1].resource_name) + AudioServer.get_bus_volume_db(i)
		print("  out of %s, %s: %.1f dB, due %.0f" % [q[0], q[1].resource_name, is_, due])
		ok(is_ < -11.5 and absf(is_ - due) <= 4.0, "out of %s, %s: %.1f dB, and it should be %.0f" % [q[0], q[1].resource_name, is_, due])
		if q[0] == "Alarms":
			# What stands over somebody for minutes keeps little of what hurts most.
			var sharp := _above(x, 3500.0)
			print("    above 3.5 kHz: %.1f dB under the whole" % -sharp)
			ok(sharp < -12.0, "%s: little of it is above 3.5 kHz: %.1f dB" % [q[1].resource_name, sharp])


## The Alarms slider: off is off, and all the way up they are still held.
func _slider() -> void:
	var was := GameState.alarm_db
	GameState.alarm_db = -40.0
	var off := GameState.alarms_at()
	GameState.alarm_db = 6.0
	var up := GameState.alarms_at()
	GameState.alarm_db = was
	ok(off <= -80.0 and up <= 0.0, "the slider for alarms goes from off, %.0f dB, to no more than they are, %.0f" % [off, up])


## How much of a sound is above a pitch, in dB against all of it. Four filters in a row, and there is half left at the pitch.
func _above(x: PackedFloat32Array, hz: float) -> float:
	var c := 1.0 / tan(PI * hz / RATE_)
	var y := x
	for q: float in [0.5412, 1.3066]:
		var a0 := c * c + c / q + 1.0
		var b1 := (2.0 - 2.0 * c * c) / a0
		var b2 := (c * c - c / q + 1.0) / a0
		var out := PackedFloat32Array()
		out.resize(y.size())
		for i in range(2, y.size()):
			out[i] = c * c / a0 * (y[i] - 2.0 * y[i - 1] + y[i - 2]) - b1 * out[i - 1] - b2 * out[i - 2]
		y = out
	var part := 0.0
	var all := 1e-12
	for i in x.size():
		part += y[i] * y[i]
		all += x[i] * x[i]
	return 10.0 * log(part / all + 1e-12) / log(10.0)


## What comes out of a radio: speech, which all else is measured by, and the radio's own tones.
func _radio() -> void:
	RadioSound.make_bus()
	var bank := PhraseBank.new()
	ok(bank.open(), "the phrases are there")
	Speech.wanted = true
	var all := {}
	const SAID := ["Unit 12, respond to a two-car crash, Elm Street at Bridge Street.", "There are wires on the ground. Use caution.", "10-4, on our way. Time 14:05."]
	for v: String in bank.phrases.voices:
		for t: String in SAID:
			bank.prepare(v, [t])
		var until := Time.get_ticks_msec() + 20000
		while not bank.ready(v, [SAID[-1]]) and Time.get_ticks_msec() < until:
			await get_tree().process_frame
		all["voice, " + v] = SAID.map(func(t: String) -> AudioStream: return (bank.line(v, [t]) + [null])[0]).filter(func(s: AudioStream) -> bool: return s != null)
		ok(all["voice, " + v].size() == SAID.size(), "%s can be heard: %s" % [v, Speech.trouble])
	for k: String in ["chirp", "alert", "tail"]:
		all[k] = [RadioSound.tone(k)]
	# There are some fifty voices, so eight are heard at a time, each on a bus of its own that is like the radio's.
	var got := {}
	var radio := AudioServer.get_bus_index(RadioSound.BUS)
	var buses := []
	for n in 8:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Radio, copy %d" % n)
		AudioServer.set_bus_send(i, "Master")
		AudioServer.set_bus_volume_db(i, AudioServer.get_bus_volume_db(radio))
		for e in AudioServer.get_bus_effect_count(radio):
			AudioServer.add_bus_effect(i, AudioServer.get_bus_effect(radio, e).duplicate())
			AudioServer.set_bus_effect_enabled(i, e, AudioServer.is_bus_effect_enabled(radio, e))
		buses.append(AudioServer.get_bus_name(i))
	var left := all.keys()
	var hear := func(bus: String) -> void:
		while not left.is_empty():
			var k: String = left.pop_front()
			got[k] = await _heard(bus, all[k])
	for b: String in buses:
		hear.call(b)
	while got.size() < all.size():
		await get_tree().process_frame
	for k: String in all:
		var x: PackedFloat32Array = got[k]
		var is_ := Loudness.spoken(x) if k.begins_with("voice") else Loudness.loud(x)
		var due: float = Loudness.table().tiers.speech if k.begins_with("voice") else Loudness.due("radio_" + k)
		print("  radio, %s: %.1f dB, due %.0f" % [k, is_, due])
		ok(absf(is_ - due) <= 3.0, "radio, %s: %.1f dB, and its tier %.0f" % [k, is_, due])


## Plays sounds on a bus, one after another, and gives what its effects let out.
func _heard(on: String, sounds: Array) -> PackedFloat32Array:
	var bus := AudioServer.get_bus_index(on)
	var cap := AudioEffectCapture.new()
	cap.buffer_length = 8.0
	AudioServer.add_bus_effect(bus, cap)
	var x := PackedFloat32Array()
	var step := AudioServer.get_mix_rate() / RATE_
	for s: AudioStream in sounds:
		var p := AudioStreamPlayer.new()
		p.bus = on
		p.stream = s
		add_child(p)
		cap.clear_buffer()
		p.play()
		await get_tree().create_timer(minf(s.get_length(), 4.0) + 0.25).timeout
		var b := cap.get_buffer(cap.get_frames_available())
		for i in int(b.size() / step):
			x.append(b[int(i * step)].x)
		p.queue_free()
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	return x
