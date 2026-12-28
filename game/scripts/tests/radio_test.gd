extends Node
## Tests of the spoken dispatcher:
##   godot --headless --path game res://scenes/radio_test.tscn -- --test [--render] [--map=merrimack]
## Every phrase has its recording, the talkgroups keep in order, and with --render six whole exchanges are
## recorded from the radio's bus, in real time and in silence, to .tmp/radio.

var fails := 0
var checks := 0
var map_id := GameState.map_id
var world: Dictionary
var log_: Array[Dictionary] = []    # {t, c, who, text, secs, priority}
var now := 0.0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 40:
			print("FAIL  ", what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_id = a.trim_prefix("--map=")
	world = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s/world.json" % map_id))
	_vocabulary()
	_kinds()
	_messages()
	_queues()
	_long_day()
	_quiet()
	_crashes()
	await _radio()
	if "--render" in OS.get_cmdline_user_args():
		await _render()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Two crashes at the same place in the same moment are still two on the air.
func _crashes() -> void:
	var c := Crashes.new()
	check(c._open(null, "angle").nr != c._open(null, "angle").nr, "every crash has its own number")
	c.free()


func make(facts := Callable()) -> Dispatcher:
	var d := Dispatcher.new()
	add_child(d)
	d.set_process(false)
	check(d.setup(map_id, facts), "the recordings open")
	d._rng.seed = 5
	now = 0.0
	log_.clear()
	d.sent.connect(func(tx: Dictionary) -> void: log_.append({"t": now, "c": tx.talkgroup, "who": tx.who, "text": tx.text, "secs": tx.seconds, "priority": tx.priority}))
	return d


func run(d: Dispatcher, secs: float) -> void:
	for i in int(secs * 10.0):
		now += 0.1
		d.tick(0.1)


func names(list: Array, key: String) -> Array:
	var out := {}
	for q: Dictionary in list:
		out[q[key]] = true
	return out.keys()


func fill(text: String, lists: Dictionary) -> Array:
	var a := text.find("{")
	if a < 0:
		return [text]
	var word := text.substr(a + 1, text.find("}") - a - 1)
	var out := []
	for v: String in lists[word]:
		out.append_array(fill(text.replace("{%s}" % word, v), lists))
	return out


# ---------------------------------------------------------------- every phrase, from the phrase list itself

func _vocabulary() -> void:
	var d := make()
	var p: Dictionary = d.bank.phrases
	var clocks := []
	for q in 96:
		clocks.append("%02d:%02d" % [q / 4, q % 4 * 15])
	var lists: Dictionary = p.lists.duplicate()
	lists.merge({
		"clock": clocks, "five": range(288).map(func(m: int) -> String: return "%02d:%02d" % [m / 12, m % 12 * 5]),
		"n": range(2, 31).map(func(n: int) -> String: return str(n)), "place": names(world.signals, "name"), "street": names(world.edges, "name"),
		"crossing": names(world.rail.crossings, "street"), "premises": world.premises.map(func(q: Dictionary) -> String: return "%s, %s" % [q.address, q.name]),
	})
	var count := 0
	for c: String in Dispatcher.ALL:
		var units := d.units(c)
		lists.unit = units
		lists.engine = units.filter(func(u: String) -> bool: return u.begins_with("Engine"))
		var desk: Dictionary = p.every_desk.duplicate()
		desk.merge(p.desk[c], true)
		for k: String in desk:
			for way: String in desk[k]:
				for t: String in fill(way, lists):
					count += 1
					check(d.bank.has(d.talk.voice_of(c, ""), t), "recorded: %s desk, %s" % [c, t])
		var crew: Dictionary = p.every_crew.duplicate()
		crew.merge(p.crew[c], true)
		for u: String in units:
			lists.unit = [u]
			for k: String in crew:
				for way: String in crew[k]:
					for t: String in fill(way, lists):
						count += 1
						check(d.bank.has(d.talk.voice_of(c, u), t), "recorded: %s, %s" % [u, t])
		for s: String in lists.place:
			check(d.talk.at(c, s).size() == 1, "%s says %s in one breath" % [c, s])
	# Every recording opens, and is as long as the list says.
	var clips := 0
	for voice: String in p.voices:
		for t: String in d.bank.texts(voice):
			var s := d.bank.stream(voice, t)
			clips += 1
			check(s != null and absf(s.get_length() - d.bank.seconds(voice, t)) < 0.03, "opens: %s, %s" % [voice, t])
	print("%d phrases, %d recordings" % [count, clips])
	check(RadioTalk.time(871.0) == "14:30." and RadioTalk.time(1439.0) == "00:00.", "the nearest time that is recorded")
	d.free()


func _kinds() -> void:
	var d := make()
	for k: String in Jobs.KINDS:
		check(Dispatcher.SIGNAL_CALLS.has(k), "a call for " + k)
	for k: String in Dispatcher.SIGNAL_CALLS.values():
		check(d.bank.phrases.desk["City works"].has(k), "words for " + k)
	d.free()


## Every kind of message can be said by whoever picks it from a menu, and a half-filled one is refused.
func _messages() -> void:
	var talk := RadioTalk.new()
	check(talk.bank.open(map_id), "the words work without a dispatcher")
	var a: String = world.signals[20].name
	var count := 0
	for c: String in Dispatcher.ALL:
		for from: String in [""] + talk.bank.phrases.channels[c].units.keys():
			var all := talk.kinds(c, from)
			for k: String in all:
				var way: String = all[k].text
				var msg := {"talkgroup": c, "from": from, "kind": k, "n": 3, "hour": 14.5}
				if "unit" in all[k].needs:
					msg.unit = "Engine 4, Ladder 2" if "{company}" in way else ("Engine 4" if "{engine}" in way else ("Signal 1" if "{signal_unit}" in way else ("Line 5" if "{line_unit}" in way else talk.bank.phrases.channels[c].units.keys()[0])))
				if "place" in all[k].needs:
					check(talk.build(msg).is_empty(), "%s, %s wants a place" % [c, k])
					msg.place = world.rail.crossings[0].street if "{crossing}" in way else a
				var t := talk.build(msg)
				count += 1
				check(not t.is_empty() and t.seconds > 0.5 and not "{" in t.text, "can be said: %s, %s, %s" % [c, from, k])
	check(talk.build({"talkgroup": "Police", "kind": "nonsense"}).is_empty() and talk.build({"talkgroup": "Police", "kind": "crash_rear", "unit": "Unit 99", "place": a}).is_empty(), "nonsense is refused")
	print("%d messages from a menu" % count)
	var d := make()
	d.chatter = false
	check(d.say({"talkgroup": "Police", "unit": "Unit 12", "kind": "crash_pole", "place": a, "code": "wires", "hour": 9.1, "reply": true}), "a message goes on the air")
	run(d, 40.0)
	check(log_.size() == 2 and log_[0].text == "Unit 12, respond to a car into a signal pole, %s. There are wires on the ground. Use caution. 09:05." % a and log_[1].who == "Unit 12", "as it was put, and answered")
	d.free()


# ---------------------------------------------------------------- order on the air

func _in_order(what: String) -> void:
	var until := {}
	for l in log_:
		check(float(l.t) >= float(until.get(l.c, 0.0)) - 0.001, "%s: nobody talks over another: %s" % [what, l.text])
		until[l.c] = float(l.t) + float(l.secs)


func _said(d: Dispatcher, c: String, text: String) -> int:
	assert(d != null)
	for i in log_.size():
		if log_[i].c == c and text in log_[i].text:
			return i
	return -1


func _queues() -> void:
	var a: String = world.signals[0].name
	var b: String = world.signals[40].name
	# What matters more goes first, but never into the middle of an exchange.
	var d := make()
	d.chatter = false
	d.signal_state(a, "flash")
	run(d, 0.3)
	d.signal_state(b, "fixed")
	var id := d.crash(b, "pole")
	run(d, 90.0)
	check(_said(d, "Police", "in flash, " + a) == 0, "the first is first")
	check(_said(d, "Police", "into a signal pole") > 0 and _said(d, "Police", "into a signal pole") < _said(d, "Police", "working again"), "an emergency goes before news")
	var i := _said(d, "Police", "into a signal pole")
	check(log_[i + 1].who == d.incidents[id].units[0] and log_[i + 2].who == "Dispatch", "call, answer, copy")
	_in_order("priority")
	# The stages of a call stay in order, however fast they come.
	log_.clear()
	d.on_scene(id, "pole")
	d.update(id, "put_flash")
	d.clear(id)
	run(d, 120.0)
	check(_said(d, "Police", "signal pole is down") >= 0 and _said(d, "Police", "signal pole is down") < _said(d, "Police", "directing traffic") and _said(d, "Police", "directing traffic") < _said(d, "Police", "Back in service"), "a call goes in order")
	check(d.incidents.is_empty() and d._state.values().all(func(s: int) -> bool: return s == 0), "every unit is free again")
	d.free()
	# A call that was heard is followed to its end, however long the channel is taken.
	d = make()
	d.chatter = false
	id = d.crash(a, "angle")
	run(d, 30.0)
	for k in 8:
		d.crash(world.signals[k + 90].name, "pole")
	d.clear(id)
	run(d, 700.0)
	check(log_.any(func(l: Dictionary) -> bool: return "back in service" in l.text), "the end of a call is not lost")
	d.free()
	# Old news is dropped, and so is the rest of a call that nobody heard of.
	d = make()
	d.chatter = false
	for k in 12:
		d.signal_state(world.signals[k].name, "fixed")
	var late := d.crash(a, "rear")
	for k in 30:
		d.crash(world.signals[k + 50].name, "pole")
	d.on_scene(late, "two")
	run(d, 900.0)
	check(_said(d, "Police", "rear end") < 0 and _said(d, "Police", "Two cars.") < 0 and not d.incidents.has(late), "a call too old to matter is let go whole")
	check(log_.filter(func(l: Dictionary) -> bool: return "working again" in l.text).is_empty(), "old news is dropped")
	check(d.waiting("Police") == 0, "the queue empties")
	_in_order("backlog")
	d.free()
	# Talk that belongs to no call goes stale as well, once other such talk has been heard.
	d = make()
	d.chatter = false
	d.signal_state(a, "fixed")
	run(d, 20.0)
	check(log_.size() > 0, "the news is heard")
	for k in 12:
		d.crash(world.signals[k + 50].name, "pole")
	d.signal_state(b, "fixed")
	run(d, 900.0)
	check(log_.filter(func(l: Dictionary) -> bool: return "working again" in l.text).size() == 1, "and later news that has waited too long is not")
	d.free()
	# A forgotten call falls silent.
	d = make()
	d.chatter = false
	id = d.crash(a, "angle")
	d.clear(id, true)
	run(d, 60.0)
	check(log_.is_empty() and d.incidents.is_empty(), "a call taken back is not heard")
	# Places without a recording of their own.
	check(d.talk.at("Police", "Elm Street at North River Road").size() == 1 and d.talk.at("Police", "North River Road at Elm Street").size() == 1, "either street first")
	check(d.talk.at("Police", "East Kelley Street at South Pinard Street") == ["East Kelley Street,", "cross street,", "South Pinard Street,"], "a corner with no signal")
	d.free()


func _long_day() -> void:
	# Six hours with everything happening at random: nothing without a voice, nobody over another.
	var box := {"m": 0.0}
	var d := make(func() -> Dictionary: return {"hour": fmod(6.0 + box.m / 60.0, 24.0), "raining": int(box.m) % 2 == 0, "dark": [world.signals[3].name, world.signals[9].name], "flash": [world.signals[4].name], "train": world.rail.crossings[0].street, "waiting": int(box.m) % 5})
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var ids := []
	var cuts := []
	var home: Dictionary = world.premises[0]
	for step in 2160:
		var s: String = world.signals[r.randi() % world.signals.size()].name
		if r.randf() < 0.14:
			match r.randi() % 13:
				0: ids.append(d.crash(s, ["angle", "rear", "pole", "train"][r.randi() % 4], {"cars": r.randi_range(2, 4), "middle": r.randf() < 0.5}))
				1: ids.append(d.fire_alarm(home.address, home.name, ["", "smoke", "heat", "pull", "flow", "caller"][r.randi() % 6], r.randf() < 0.3))
				2: ids.append(d.engine_run(s, ["run", "assist", "wires", "train"][r.randi() % 4]))
				3: d.signal_call(Jobs.KINDS.keys()[r.randi() % Jobs.KINDS.size()], s, ["Signal shop", "Signal 1", "Signal 2"][r.randi() % 3], true, r.randf() < 0.2)
				4: d.signal_done(s, ["Signal 1", "Signal 2"][r.randi() % 2])
				5: d.signal_state(s, ["dark", "flash", "fixed"][r.randi() % 3])
				6: cuts.append(d.power_out(s, r.randi_range(0, 9)))
				7: d.building_notice(home.address, home.name, ["drill", "impaired", "restored"][r.randi() % 3])
				8: d.train_on(world.rail.crossings[r.randi() % world.rail.crossings.size()].street)
				9: d.battery_flat(s)
				10: [d.storm, d.storm_over][r.randi() % 2].call()
				11, 12:
					if not cuts.is_empty():
						d.power_back(cuts.pop_back())
		for id: int in ids.duplicate():
			if not d.incidents.has(id):
				ids.erase(id)
				continue
			var i: Dictionary = d.incidents[id]
			if r.randf() < 0.10:
				if i.state == "going":
					d.on_scene(id, ["", "two", "many", "pole", "train"][r.randi() % 5] if i.channel == "Police" else ["", "nothing", "smoke", "fire"][r.randi() % 4])
				elif r.randf() < 0.5:
					if i.channel == "Police":
						d.update(id, ["put_flash", "lane"][r.randi() % 2])
					else:
						d.update(id, ["empty", "out", "held", "false"][r.randi() % 4])
						d.engine_held_up(id, s)
				else:
					d.clear(id)
		run(d, 10.0)
		box.m += 10.0 / 60.0
	check(d.talk.missing.is_empty(), "nothing lacks a recording: %s" % [d.talk.missing.slice(0, 5)])
	check(log_.all(func(l: Dictionary) -> bool: return l.text != "" and l.who != "" and l.secs > 0.8 and not "{" in l.text), "every line has words and a voice")
	_in_order("long day")
	print("%d transmissions in six busy hours" % log_.size())
	d.free()


func _quiet() -> void:
	# With nothing to tell, only radio checks and what the desk knows itself.
	var d := make()
	run(d, 7200.0)
	check(log_.size() > 20 and log_.size() < 400, "some talk in quiet times, not much: %d" % log_.size())
	for l in log_:
		check(["radio check", "loud and clear", "status", "in service", "available", "opy", "no calls are waiting"].any(func(w: String) -> bool: return w in l.text), "nothing made up: " + l.text)
	d.free()
	d = make(func() -> Dictionary: return {"hour": 14.27, "raining": false, "dark": [], "flash": [], "waiting": 3})
	run(d, 3600.0)
	for l in log_:
		check(not ["rain", "dark", "in flash", "train", "out across", "no signal calls"].any(func(w: String) -> bool: return w in l.text), "only what is so: " + l.text)
	check(_said(d, "Police", "The time is 14:15") >= 0 or _said(d, "Fire", "The time is 14:15") >= 0, "a time check")
	check(_said(d, "City works", "3 signal calls are waiting") >= 0, "how many calls wait")
	d.free()


# ---------------------------------------------------------------- the radio

func _recorder() -> AudioEffectRecord:
	RadioSound.make_bus()
	var i := AudioServer.get_bus_index(RadioSound.BUS)
	var r := AudioEffectRecord.new()
	r.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(i, r)
	return r


func _loud(w: AudioStreamWAV, from := 0.0, to := 1.0) -> float:
	var step := 4 if w.stereo else 2
	var n := w.data.size() / step
	var sum := 0.0
	var k := 0
	for i in range(int(n * from), int(n * to), 3):
		sum += pow(w.data.decode_s16(i * step) / 32768.0, 2)
		k += 1
	return 10.0 * log(sum / maxf(k, 1) + 1e-12) / log(10.0)


func _radio() -> void:
	var d := make()
	d.chatter = false
	var r := RadioSound.new()
	add_child(r)
	r.listen(d)
	var rec := _recorder()
	var levels := {}
	var lost := {}
	for place: String in ["ear", "desk"]:
		r.carried = place == "ear"
		if place == "desk":
			var ear := Camera3D.new()
			add_child(ear)
			ear.make_current()
			r.position = Vector3(0, 0, -1)
		for q: float in [1.0, 0.4, 0.0]:
			if place == "desk" and q == 0.4:
				continue
			r.quality = q
			await get_tree().create_timer(0.4).timeout    # what was playing dies away first
			d.chatter = false
			rec.set_recording_active(true)
			d._now.Police.next = 0.0
			d._bare("Police", "storm", Dispatcher.ROUTINE)
			d.tick(0.1)
			check(r.playing.is_empty() == (q == 0.0), "it plays unless it is deaf (%s, %.1f)" % [place, q])
			# How much of the time its speech is lost. The draw is the same every time.
			r._rng.seed = 5
			var by := Time.get_ticks_msec() + 4000
			var frames := 0
			var gone := 0
			while Time.get_ticks_msec() < by:
				await get_tree().process_frame
				if not r.playing.is_empty():
					frames += 1
					gone += int((r._voice if place == "ear" else r._voice_3d).volume_db < -60.0)
			lost[place + str(q)] = float(gone) / maxi(frames, 1)
			rec.set_recording_active(false)
			var w := rec.get_recording()
			levels[place + str(q)] = _loud(w) if w != null else -120.0
			r.stop()
			d.tick(60.0)
	print("radio levels, dBFS: ", levels)
	check(levels["ear1.0"] > -35.0, "a carried radio is heard")
	check(levels["desk1.0"] > -45.0, "a radio on a desk is heard")
	check(levels["ear0.0"] < -65.0, "with no signal there is nothing")
	check(lost["ear1.0"] == 0.0 and lost["ear0.4"] > 0.10 and lost["ear0.4"] < 0.85, "a poor signal loses speech, and not all of it: %.0f%%, and %.0f%% with a good one" % [lost["ear0.4"] * 100.0, lost["ear1.0"] * 100.0])
	check(levels["ear0.4"] < levels["ear1.0"] - 0.5, "and what is left is fainter")
	# It goes from start to finish by itself, and is ready for the next.
	r.carried = true
	r.quality = 1.0
	d._bare("Fire", "quiet", Dispatcher.ROUTINE)
	d.tick(0.1)
	var t := Time.get_ticks_msec()
	await r.finished
	check(absf((Time.get_ticks_msec() - t) / 1000.0 - d.bank.seconds("fire", "All companies, no calls are waiting.") - Dispatcher.KEY_UP - Dispatcher.TAIL) < 0.5, "as long as it should be")
	AudioServer.remove_bus_effect(AudioServer.get_bus_index(RadioSound.BUS), AudioServer.get_bus_effect_count(AudioServer.get_bus_index(RadioSound.BUS)) - 1)
	r.queue_free()
	d.queue_free()


func _render() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../.tmp/radio").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	var home: Dictionary = world.premises[0]
	var s := names(world.signals, "name")
	var scenes := {
		"1_crash": ["Police", 1.0, func(d: Dispatcher) -> void:
			var id := d.crash("Elm Street at Lowell Street", "angle", {"middle": true})
			d.on_scene(id, "two")
			d.update(id, "put_flash")
			d.clear(id)],
		"2_pole": ["Police", 1.0, func(d: Dispatcher) -> void:
			var id := d.crash("South Fern Avenue at South Oak Street", "pole")
			d.on_scene(id, "pole")
			d.clear(id)],
		"3_fire": ["Fire", 1.0, func(d: Dispatcher) -> void:
			var id := d.fire_alarm(home.address, home.name, "smoke", true)
			d.on_scene(id, "fire")
			d.update(id, "empty")
			d.update(id, "out")
			d.clear(id)],
		"4_engine": ["Fire", 0.6, func(d: Dispatcher) -> void:
			var id := d.engine_run("Valley Street at East Westland Street")
			d.engine_held_up(id, "Bridge Street at Exit 3")
			d.clear(id)],
		"5_storm": ["City works", 1.0, func(d: Dispatcher) -> void:
			d.storm()
			var id := d.power_out("Belcourt Road at West Spruce Terrace", 5)
			d.battery_flat("Granite Street at Tri-City Turnpike ramp")
			d.power_back(id)
			d.signal_call("surge", "Belcourt Road at West Smyth Terrace", "Signal 1", true)
			d.signal_done("Belcourt Road at West Smyth Terrace")],
		"6_weak": ["Police", 0.35, func(d: Dispatcher) -> void:
			d.signal_state(s[7], "dark")
			d.power_out(s[11], 4)
			d.train_on(world.rail.crossings[0].street)],
	}
	for name_: String in scenes:
		var box := {"hour": 14.55}
		var d := make(func() -> Dictionary: return box)
		d.chatter = false
		var r := RadioSound.new()
		add_child(r)
		r.talkgroups = [scenes[name_][0]]
		r.quality = scenes[name_][1]
		r.listen(d)
		var rec := _recorder()
		scenes[name_][2].call(d)
		var text := PackedStringArray()
		r.heard.connect(func(c: String, who: String, words: String, _q: float) -> void: text.append("%6.1f  %s, %s: %s" % [now, c, who, words]))
		rec.set_recording_active(true)
		var last := Time.get_ticks_usec()
		while d.waiting(scenes[name_][0]) > 0 or not r.playing.is_empty():
			await get_tree().process_frame
			var t := Time.get_ticks_usec()
			now += (t - last) / 1e6
			box.hour += (t - last) / 3.6e9
			d.tick((t - last) / 1e6)
			last = t
		await get_tree().create_timer(0.3).timeout
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav(out.path_join(name_ + ".wav"))
		FileAccess.open(out.path_join(name_ + ".txt"), FileAccess.WRITE).store_string("\n".join(text) + "\n")
		AudioServer.remove_bus_effect(AudioServer.get_bus_index(RadioSound.BUS), AudioServer.get_bus_effect_count(AudioServer.get_bus_index(RadioSound.BUS)) - 1)
		print("%s: %.0f s, %d transmissions" % [name_, now, text.size()])
		r.queue_free()
		d.queue_free()
