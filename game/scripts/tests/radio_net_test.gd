extends Node
## The radio system with no scene: how far it reaches, who gets a channel, what fails to what, that every
## fault shows and is mended only by the right work, and that the instruments give it away.
##   godot --headless --path game res://scenes/radio_net_test.tscn -- --test

var bad := 0
var n := 0


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _fresh() -> RadioNet:
	var net := RadioNet.new()
	ok(net.setup(Maps.find(GameState.map_id).dir), "the map's radio.json is there")
	return net


func _crew(net: RadioNet) -> void:
	for i in 6:
		net.enroll(7100401 + i, "UNIT %d" % (11 + i), "police", [1001, 1011, 1012, 1013, 2001, 6001][i])
	net.enroll(7100450, "ENGINE 11", "fire", 2001)
	net.enroll(7100461, "WORKS 4", "works", 4001)
	net.enroll(7100470, "RADIO 1", "shop", 9001)
	net.enroll(7100490, "UNIT 31", "police", 1001)
	net.fit_in(7100490)
	for k: int in net.radios:
		net.move(k, Vector3(200.0 + (k % 10) * 40.0, 0, 300))


func _ready() -> void:
	_reach()
	_calls()
	_fallback()
	_faults()
	_settings()
	_tools()
	_voice()
	_art()
	_other_counts()
	print("radio: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


## Any number of sites from three up: one is the prime site, and no two repeaters stand at one site while there are more.
func _other_counts() -> void:
	var dir := OS.get_temp_dir().path_join("city_works_radio_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var names := ["pass", "ridge", "harbor", "central", "valley", "southwest", "mesa"]
	for count in range(3, 8):
		var list := range(count).map(func(i: int) -> Dictionary: return {"id": names[i], "name": names[i].capitalize(), "kind": "roof" if names[i] == "central" else "lattice", "p": [i * 900 - 2000, 60, i * 500 - 1000], "ground": 60.0, "height": 40.0})
		var f := FileAccess.open(dir.path_join("radio.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"step": 50.0, "n": 0, "half": 5000.0, "cover": "", "heights": "", "sites": list}))
		f.close()
		var net := RadioNet.new()
		ok(net.setup(dir) and net.sites.size() == count, "%d sites" % count)
		ok(net.prime().id == ("central" if count > 3 else "pass"), "%d sites: the prime one is %s" % [count, net.prime().id])
		var at := net.repeaters.values().map(func(r: Dictionary) -> String: return r.at)
		ok(at.size() == mini(4, count - 1) and not net.prime().id in at and at.all(func(k: String) -> bool: return net.site(k) != null and at.count(k) == 1), "%d sites: repeaters at %s" % [count, at])
		ok(count < 6 or net.repeaters.works.at == "southwest", "%d sites: a repeater stands at the site of its own name" % count)
		_crew(net)
		net.tick(0.1)
	DirAccess.remove_absolute(dir.path_join("radio.json"))
	DirAccess.remove_absolute(dir)


func _reach() -> void:
	var net := _fresh()
	var t := Time.get_ticks_usec()
	var street := net.coverage()
	var each := (Time.get_ticks_usec() - t) / 625.0
	var office := net.coverage("office")
	print("street: hear %.0f %%, talk back %.0f %%.  office: hear %.0f %%, talk back %.0f %%.  %.2f ms a place" % [street.out * 100, street.back * 100, office.out * 100, office.back * 100, each / 1000.0])
	ok(street.out > 0.98 and street.back > 0.95, "all five sites cover the street")
	ok(office.out > 0.92 and office.back > 0.65 and office.back < 0.92, "talking back from an office is the weak side")
	for s in net.sites:
		ok(s.tower >= 8.0 and s.pos.y > 40.0, s.id + " stands on real ground")
		var near := net.strength(s.pos + Vector3(60, 0, 0))
		ok(near.s > 0.9 and near.sound == "clean", s.id + " is loud beside its own tower")
		s.rec.power.breaker = false
		var o := net.coverage("office")
		print("  without %-10s office: hear %.0f %%, talk back %.0f %%" % [s.title, o.out * 100, o.back * 100])
		ok(o.back < office.back - 0.02, "without %s an office talks back worse" % s.id)
		s.rec.power.breaker = true
	ok(net.strength(Vector3(300, 0, 0), "core").out < net.strength(Vector3(300, 0, 0)).out - 20.0, "a building's core costs 22 dB")
	ok(RadioNet.sound(RadioNet.errors(-95)) == "clean" and RadioNet.sound(RadioNet.errors(-109)) == "broken" and RadioNet.sound(RadioNet.errors(-114)) == "bursts" and RadioNet.sound(RadioNet.errors(-119)) == "none", "levels turn into the right sounds")


func _calls() -> void:
	var net := _fresh()
	_crew(net)
	var seen := {"start": 0, "end": 0, "back": []}
	net.call_started.connect(func(_c: Dictionary) -> void: seen.start += 1)
	net.call_ended.connect(func(_c: Dictionary) -> void: seen.end += 1)
	net.call_back.connect(func(r: int, _g: int) -> void: seen.back.append(r))
	var a := net.key_up(7100401)
	ok(a.result == "granted" and a.channel != net.control, "a call gets a voice channel")
	ok(not net.hears(7100450, a.call).is_empty(), "a radio that scans DISPATCH hears it")
	ok(net.hears(7100461, a.call).is_empty(), "public works does not")
	ok(net.key_up(7100450, 1001).result == "busy", "one voice at a time in a group")
	net.key_down(7100401)
	net.tick(0.5)
	ok(net.key_up(7100450, 1001).channel == a.channel, "the group keeps its channel between words")
	net.key_down(7100450)
	for i in 3:
		net.tick(1.0)
	ok(net.calls.is_empty(), "the channel goes back when nobody talks")
	for i in 5:
		ok(net.key_up(7100401 + i).result == "granted", "channel for call %d" % i)
	var w := net.key_up(7100461)
	var s := net.key_up(7100470)
	ok(w.result == "busy" and w.wait == 1, "with five calls up the sixth waits")
	ok(s.result == "busy" and s.wait == 1, "the radio works goes ahead of public works")
	net.key_down(7100403)
	for i in 3:
		net.tick(1.0)
	ok(seen.back == [7100470], "the first in the queue is called back")
	ok(net.key_up(7100470).result == "granted", "and has the channel")
	var e := net.key_up(7100450, 2011, null, true)
	ok(e.result == "granted" and e.call.priority == 1, "an emergency gets a channel when there is none")
	ok(net.key_up(7100461, 1001).result == "denied", "a group that is not in the radio is refused")
	ok(net.key_up(99).result == "denied", "a stranger is refused")
	var c: Dictionary = e.call
	for i in 61:
		net.tick(1.0)
	ok(not c.talking, "a call is cut off after a minute")
	ok(seen.start >= 9 and seen.end >= 5, "calls are told to whoever listens")
	net.radios[7100401].plug.controls = [860.0]
	ok(net.key_up(7100401).result == "out_of_range" and net.shows(7100401).text == "NO SYSTEM", "old control channels find no system")


func _fallback() -> void:
	var net := _fresh()
	_crew(net)
	for i in 3:
		net.tick(1.0)
	ok(net.mode == "wide" and net.alarms().is_empty(), "all well: %s %s" % [net.mode, net.alarms()])
	var far := net.site("southwest")
	net.move(7100401, far.pos + Vector3(80, 0, 0))
	net.move(7100402, far.pos + Vector3(-90, 0, 0))
	net.enroll(7100480, "UNIT 30", "police", 1001)
	net.move(7100480, net.site("northeast").pos + Vector3(50, 0, 0))
	net.move(7100402, far.pos + Vector3(-90, 0, 0))
	net.radios[7100402].group = 1001
	var a := net.key_up(7100401)
	ok(not net.hears(7100480, a.call).is_empty(), "a call crosses the city")
	net.key_down(7100401)
	net.tick(3.0)
	far.rec.link.aim = 5.0
	net.refresh()
	ok(net.mode_of(far) == "site" and net.shows(7100401).text == "SITE TRUNKING", "a lost link leaves the site to trunk alone")
	a = net.key_up(7100401)
	ok(a.result == "granted" and net.hears(7100480, a.call).is_empty() and not net.hears(7100402, a.call).is_empty(), "then only the same site hears")
	net.key_down(7100401)
	net.tick(3.0)
	far.rec.control.on = false
	net.refresh()
	ok(net.shows(7100401).text == "FAILSOFT" and net.mode == "failsoft", "no controller is failsoft")
	net.radios[7100402].group = 1013
	net.radios[7100401].group = _sharing(RadioNet.failsoft_channel(1013))
	a = net.key_up(7100401)
	var b := net.key_up(7100402)
	ok(a.result == "granted" and b.result == "granted" and a.channel == b.channel, "strangers share a channel in failsoft")
	net.key_down(7100401)
	net.key_down(7100402)
	for s in net.sites:
		s.rec.power.breaker = false
	ok(net.key_up(7100401).result == "out_of_range", "with every site off there is nothing")
	net = _fresh()
	ok(not net.lock_out("central", net.control), "the control channel cannot be taken out")
	ok(net.move_control(2) and net.lock_out("central", 1), "unless it is moved first")
	net.lock_out("central", 1, false)
	# A power cut: the generator takes over; without it the batteries last hours.
	var q := net.site("central")
	q.rec.power.utility = false
	for i in 20:
		q.tick(1.0)
	ok(q.rec.power.source == "generator" and q.rec.power.dc == 54.0, "the generator starts in a power cut")
	q.rec.generator.valve = false
	var h := 0.0
	while q.powered() and h < 30.0:
		q.tick(60.0)
		h += 1.0 / 60.0
	print("on battery: %.1f hours" % h)
	ok(h > 7.0 and h < 11.0, "batteries alone last a working day: %.1f h" % h)
	q.rec = q.good.duplicate(true)
	RadioFaults.inject(net, "battery", "central")
	q.rec.power.utility = false
	q.rec.generator.valve = false
	h = 0.0
	while q.powered() and h < 30.0:
		q.tick(10.0)
		h += 1.0 / 360.0
	ok(h < 0.3, "with one block gone, minutes: %.2f h" % h)


func _sharing(ch: int) -> int:
	for g: int in RadioNet.GROUPS:
		if RadioNet.failsoft_channel(g) == ch and g != 1013:
			return g if g < 2000 else 1013
	return 1013


func _faults() -> void:
	for id: String in RadioFaults.LIST:
		var net := _fresh()
		_crew(net)
		var f: Dictionary = RadioFaults.LIST[id]
		var before := JSON.stringify([net.sites.map(func(s: RadioSite) -> Dictionary: return s.rec), net.repeaters, net.radios, net.core])
		var where := RadioFaults.places(net, id)
		ok(not where.is_empty(), id + " has somewhere to happen")
		if where.is_empty():
			continue
		for key: String in ["title", "seen", "find", "fix", "proof"]:
			ok(f.get(key, "") != "", "%s has %s" % [id, key])
		var job := RadioFaults.inject(net, id, where[where.size() / 2])
		ok(not RadioFaults.mended(net, job), id + " is not mended at the start")
		for i in 5:
			net.tick(1.0)
		ok(not RadioFaults.mended(net, job), id + " does not go away by itself")
		RadioFaults.heal(net, job)
		if id == "tower_light":
			net.site(job.at).rec.light.reported = true
		ok(RadioFaults.mended(net, job), id + " can be healed")
		if id == "tower_light":
			net.site(job.at).rec.light.reported = false
		if not id in ["air", "rectifier", "gps"]:
			ok(before == JSON.stringify([net.sites.map(func(s: RadioSite) -> Dictionary: return s.rec), net.repeaters, net.radios, net.core]), id + " leaves nothing behind")
	# The alarm unit gives the ones it can see.
	for a: Array in [["wet_jumper", "rl"], ["crushed_coax", "rl"], ["base_station", "station"], ["gps", "clock"], ["fibre_cut", "link"], ["dish", "link"], ["air", "temp"], ["rectifier", "dc"], ["battery", "battery"], ["generator_fuel", "generator"], ["generator_battery", "generator"], ["door_wire", "door"], ["door_lock", "door"], ["tower_light", "light"], ["controller", "controller"], ["tower_amp", "tta"]]:
		var net := _fresh()
		var job := RadioFaults.inject(net, a[0], RadioFaults.places(net, a[0])[0])
		for i in 2:
			net.tick(1.0)
		ok(net.alarms().any(func(x: Dictionary) -> bool: return x.key == a[1]), "%s sets the %s alarm: %s" % [a[0], a[1], net.site(job.at).alarms()])
	for id: String in ["arrestor", "clock_slip", "noise", "ground_bar", "cavity", "rust"]:
		var net := _fresh()
		RadioFaults.inject(net, id, "southwest")
		net.tick(1.0)
		ok(net.alarms().is_empty(), id + " raises no alarm: it has to be found")


func _settings() -> void:
	var net := _fresh()
	_crew(net)
	for k: int in net.radios:
		ok(net.differences(k).is_empty(), "radio %d starts right" % k)
	for id: String in RadioFaults.LIST:
		if id.begins_with("plug_") or id == "wrong_tone":
			var who: int = RadioFaults.places(net, id)[0]
			var job := RadioFaults.inject(net, id, who)
			ok(not net.differences(who).is_empty(), id + " shows against the template: %s" % [net.differences(who)])
			RadioFaults.heal(net, job)
			ok(net.differences(who).is_empty(), id + " leaves the settings right")
	var works: Dictionary = net.radios[7100461]
	var near := net.site("southwest").pos + Vector3(500, 0, -400)
	ok(net.open_repeater("works", works.plug.plain[0], near).result == "open", "the right tone opens the repeater")
	RadioFaults.inject(net, "wrong_tone", 7100461)
	ok(net.open_repeater("works", works.plug.plain[0], near).reason == "wrong tone", "the wrong one does not")
	RadioFaults.inject(net, "stuck_mic", 7100401)
	net.key_up(7100401)
	net.key_down(7100401)
	for i in 80:
		net.tick(1.0)
	ok(net.calls.any(func(c: Dictionary) -> bool: return c.radio == 7100401 and c.talking), "a stuck microphone holds its channel")


func _tools() -> void:
	var net := _fresh()
	var s := net.site("southwest")
	var sw := RadioTools.sweep(s, "tx")
	print("sweep %.1f dB, return loss %.1f, meter %s" % [sw.worst, s.return_loss("tx"), s.meter(1)])
	ok(sw.worst > 15.0 and sw.worst < 26.0 and sw["pass"], "a good line sweeps 15 to 25 dB")
	ok(s.meter(1).x > 34.0 and s.meter(1).y < 1.0, "37 W up and under one back")
	ok(RadioTools.distance(s, "tx").peak_db < -28.0, "a good line has only small bumps")
	RadioFaults.inject(net, "wet_jumper", "southwest")
	var d := RadioTools.distance(s, "tx")
	print("wet: rl %.1f, meter %s, spike %.1f dB at %.1f m, load %.1f" % [s.return_loss("tx"), s.meter(1), d.peak_db, d.peak_m, s.return_loss("tx", true)])
	ok(s.return_loss("tx") < 7.0 and s.station_watts(1) == 25.0, "a wet jumper folds the transmitter back")
	ok(absf(d.peak_m - 55.2) < 1.5 and d.peak_db > -5.0, "and spikes at the top")
	ok(s.return_loss("tx", true) > 24.0, "with a load on, the cable is good")
	ok(absf(RadioTools.distance(s, "tx", 0.66).peak_m - d.peak_m * 0.75) < 0.5, "the wrong cable speed puts it in the wrong place")
	s.renew("tx.jumper_top")
	RadioFaults.inject(net, "crushed_coax", "southwest")
	d = RadioTools.distance(s, "tx")
	ok(absf(d.peak_m - 29.0) < 0.1 and s.return_loss("tx", true) < 12.0, "a crushed cable is still bad with the load on: %.1f" % s.return_loss("tx", true))
	s.renew("tx.coax")
	var there := s.pos + Vector3(2500, 0, 0)
	var before := net.strength(there)
	var was: float = before.table.southwest
	RadioFaults.inject(net, "tower_amp", "southwest")
	ok(was - float(net.strength(there).table.southwest) > 12.0 and absf(float(net.strength(there).out) - float(before.out)) < 0.1, "a dead tower amplifier is deaf, not dumb")
	ok(RadioTools.sensitivity(s) > -106.0 and RadioTools.sensitivity(s, "shelter") == -118.0, "and the test in the shelter is good")
	s.renew("amp")
	RadioFaults.inject(net, "cavity", "southwest")
	ok(s.meter(3).x < 15.0 and s.meter(2).x > 34.0, "one can off tune is one weak channel: %s" % s.meter(3))
	s.renew("cans.3")
	RadioFaults.inject(net, "noise", "southwest")
	net.hour = 12.0
	var noon := RadioTools.sensitivity(s, "antenna", 12.0)
	ok(RadioTools.sensitivity(s, "antenna", 20.0) > noon + 20.0, "the sign is only on in the evening")
	s.renew("noise")
	# A clock that slips garbles what is strong, somewhere between two sites.
	RadioFaults.inject(net, "clock_slip", "southwest")
	var garbled := 0
	for x in range(-4000, 4001, 400):
		for z in range(-4000, 4001, 400):
			var q := net.strength(Vector3(x, 0, z))
			if q.out > -90.0 and q.bits >= 0.12:
				garbled += 1
	print("garbled places with a slipped clock: %d of 441" % garbled)
	ok(garbled > 5, "a slipped clock garbles strong places")
	s.renew("clock")
	ok(absf(RadioSite.dish_level(3.2) + 58.0) < 0.5 and RadioSite.dish_level(0.0) == -42.0 and RadioSite.dish_level(2.2) < -65.0, "a dish has a false peak")
	RadioFaults.inject(net, "duplexer", "works")
	ok(RadioTools.repeater_sensitivity(net, "works", true) > -101.0 and RadioTools.repeater_sensitivity(net, "works", false) == -118.0, "a duplexer off tune is deaf only while it sends")


func _voice() -> void:
	# A made-up voice: a note with overtones, and hiss between the words.
	var v := PackedFloat32Array()
	for i in 22050 * 2:
		var t := i / 22050.0
		var on := 1.0 if fmod(t, 0.5) < 0.35 else 0.0
		var x := 0.0
		for h in range(1, 14):
			x += sin(TAU * 130.0 * h * (1.0 + 0.04 * sin(t * 5.0)) * t) / h
		v.append(x * 0.18 * on)
	var t0 := Time.get_ticks_usec()
	var clean := RadioVoice.whole(v, 22050, {"bits": 0.0})
	print("digital voice: %.1f ms for a second" % ((Time.get_ticks_usec() - t0) / 2000.0))
	var loud := _rms(clean)
	ok(absi(clean.size() - v.size()) < 3000 and loud > 0.05 and loud < 0.5, "digital speech is as loud as it went in: %.3f" % loud)
	var broken := RadioVoice.whole(v, 22050, {"bits": 0.09})
	var gone := RadioVoice.whole(v, 22050, {"bits": 0.3})
	ok(_rms(broken) < loud and _rms(gone) < loud * 0.75, "it breaks up and fades: %.3f %.3f %.3f" % [loud, _rms(broken), _rms(gone)])
	for name: String in ["permit", "busy", "denied", "out_of_range", "call_back", "emergency", "time_out", "low_battery"]:
		var t := RadioVoice.tone(name)
		ok(t.size() > 1000 and _rms(t) > 0.05, name + " tone")
	var hiss := RadioVoice.whole(v, 22050, {"s": 0.1, "plain": true})
	ok(_rms(hiss) > 0.03, "analogue hiss")
	var back := RadioVoice.unpack(RadioVoice.pack(v))
	var worst := 0.0
	for i in v.size():
		worst = maxf(worst, absf(back[i] - v[i]))
	ok(worst < 0.03, "a byte a sample is near enough: %.4f" % worst)
	ok(RadioVoice.stream(clean).get_length() > 1.9, "it makes a stream")
	var one := RadioVoice.new(16000)
	var sum := 0
	for i in 20:
		sum += one.process(v.slice(i * 800, i * 800 + 800), {"level": true}).size()
	ok(absi(sum - 16000) < 400, "block after block comes to the same length: %d" % sum)
	ok(AudioServer.get_bus_index(RadioVoice.bus()) > 0, "the bus is there")
	if GameState.args.has("wav"):
		for p: Array in [["clean", clean], ["broken", broken], ["hiss", hiss], ["permit", RadioVoice.tone("permit")], ["emergency", RadioVoice.tone("emergency")]]:
			RadioVoice.stream(p[1]).save_to_wav("res://../.tmp/a/radio_%s.wav" % p[0])


func _rms(f: PackedFloat32Array) -> float:
	var s := 0.0
	for x in f:
		s += x * x
	return sqrt(s / maxi(1, f.size()))


## The site as something to walk into: every part answers, and each fault is mended through the same calls
## the player's hands make, and by nothing less.
func _art() -> void:
	const BY := {
		"wet_jumper": [["jumper", "replace"]], "crushed_coax": [["coax", "replace"]], "arrestor": [["arrestor_rx", "replace"]], "tower_amp": [["tower_amp", "replace"]],
		"rectifier": [["rect2", "replace"], ["rect3", "replace"]], "battery": [["block21", "replace"]], "ground_bar": [["ground", "replace"]],
	}
	var net := _fresh()
	for s in net.sites:
		var a := SiteArt.build(net, s.id)
		add_child(a)
		var silent := []
		for k: String in a.uses:
			var u: Usable = a.uses[k]
			ok(Usable.say(u.label) != "", "%s %s has a name" % [s.id, k])
			Usable.say(u.hint)
			Usable.say(u.second_hint)
			if u.probe != "" and a.read(u.probe) == "":
				silent.append(k)
		ok(silent.is_empty(), "%s: every probe reads something: %s" % [s.id, silent])
		var mm := a.find_children("*", "MeshInstance3D", true, false)
		var tris := 0
		for q: MeshInstance3D in mm:
			tris += q.mesh.get_faces().size() / 3
		print("%s: %d parts to use, %d meshes, %d triangles" % [s.id, a.uses.size(), mm.size(), tris])
		a.free()
	for id: String in BY:
		var fresh := _fresh()
		_crew(fresh)
		var job := RadioFaults.inject(fresh, id, "southwest")
		var a := SiteArt.build(fresh, "southwest")
		add_child(a)
		for other: String in BY:
			if other != id:
				for q: Array in BY[other]:
					a.work(q[0], q[1])
		fresh.tick(1.0)
		ok(not RadioFaults.mended(fresh, job), id + " is not mended by the repair of anything else")
		for q: Array in BY[id]:
			a.work(q[0], q[1])
		fresh.tick(1.0)
		ok(RadioFaults.mended(fresh, job), "%s is mended by %s" % [id, BY[id]])
		a.free()
