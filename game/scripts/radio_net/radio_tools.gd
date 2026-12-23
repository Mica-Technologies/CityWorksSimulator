class_name RadioTools
extends RefCounted
## What each instrument reads, worked out from the state of a site, a repeater or a radio. The numbers a
## player sees on a screen, and the traces on the analyser, come from here and nowhere else.

const LOW := 806.0
const HIGH := 869.0
const PASS := 18.0
const WARN := 14.0
## How fast a signal goes in each cable, against light. Set the wrong one and the distance is wrong.
const SPEED := {"7/8 in": 0.88, "1/2 in": 0.88, "RG-type": 0.66}


## Watts going up and coming back at the panel meter. `slug` turned round reads the power that comes back.
static func wattmeter(s: RadioSite, channel: int) -> Dictionary:
	var m := s.meter(channel)
	return {"forward": m.x, "back": m.y, "vswr": vswr(s.return_loss("tx"))}


static func vswr(rl: float) -> float:
	var g := pow(10.0, -rl / 20.0)
	return (1.0 + g) / maxf(1.0 - g, 0.02)


## Return loss across the band: {freq, db, worst, pass}. The ripple is the parts beating against each other.
static func sweep(s: RadioSite, line: String, load_on := false, points := 161) -> Dictionary:
	var marks := s.line_marks(line)
	var f := PackedFloat32Array()
	var db := PackedFloat32Array()
	var worst := 99.0
	for i in points:
		var mhz := lerpf(LOW, HIGH, float(i) / (points - 1))
		var re := 0.0
		var im := 0.0
		for k in marks.size():
			var own: float = marks[k].db
			if load_on and marks[k].key in ["antenna", "jumper_top", "amplifier"]:
				own = -40.0
			var mag := pow(10.0, own / 20.0)
			# An antenna is best in the middle of its own band.
			if marks[k].key == "antenna" and not load_on:
				var mid := 852.5 if line == "tx" else 807.5
				mag *= 0.80 + 0.35 * clampf(absf(mhz - mid) / 40.0, 0.0, 1.6)
			var turn := TAU * mhz * 1.0e6 * 2.0 * float(marks[k].m) / (0.88 * RadioNet.LIGHT * 1.0e6) + k * 1.7
			re += mag * cos(turn)
			im += mag * sin(turn)
		var v := -20.0 * log(maxf(sqrt(re * re + im * im), 0.0003)) / log(10.0)
		f.append(mhz)
		db.append(v)
		if (mhz > 850.0 if line == "tx" else mhz < 810.0):
			worst = minf(worst, v)
	return {"freq": f, "db": db, "worst": worst, "pass": worst >= WARN}


## What comes back against how far away it is: {m, db, peak_m, peak_db, name}. `speed` is the cable's, as set.
static func distance(s: RadioSite, line: String, speed := 0.88, load_on := false, points := 241) -> Dictionary:
	var marks := s.line_marks(line)
	var far: float = marks[-1].m + 12.0
	var m := PackedFloat32Array()
	var db := PackedFloat32Array()
	var peak := {"m": 0.0, "db": -99.0, "name": ""}
	for i in points:
		var x := far * i / (points - 1)
		var sum := 0.0
		for k in marks.size():
			var own: float = marks[k].own
			if load_on and marks[k].key in ["antenna", "jumper_top", "amplifier"]:
				own = -42.0
			var at: float = marks[k].m
			var w := (x - at) / 0.62
			sum += pow(10.0, own / 10.0) * exp(-w * w)
		sum += pow(10.0, (-52.0 + 3.0 * sin(x * 7.3) + 2.0 * sin(x * 17.1)) / 10.0)
		m.append(x * speed / 0.88)
		db.append(10.0 * log(sum) / log(10.0))
	for k in marks.size():
		var own: float = marks[k].own if not (load_on and marks[k].key in ["antenna", "jumper_top", "amplifier"]) else -42.0
		# The antenna's own return is meant to be there: it is not a fault until it is over -14.
		if own > peak.db and (marks[k].key != "antenna" or own > -WARN):
			peak = {"m": float(marks[k].m) * speed / 0.88, "db": own, "name": marks[k].name}
	return {"m": m, "db": db, "peak_m": peak.m, "peak_db": peak.db, "name": peak.name}


## The service monitor on one base station, straight into it.
static func station(s: RadioSite, channel: int) -> Dictionary:
	var st: Dictionary = s.rec.stations[str(channel)]
	# Into the monitor's own load, so that the antenna does not come into it.
	var w := minf(float(st.set), float(st.most)) if st.on and st.settings and s.powered() else 0.0
	return {"mhz": RadioNet.FREQ[channel - 1], "watts": w, "error_hz": float(st.freq_err), "mod": float(st.mod_err), "nac": RadioNet.NAC, "bits": 0.0 if float(st.mod_err) < 5.0 else 0.021, "good": w >= 90.0 and absf(st.freq_err) < 100.0 and float(st.mod_err) < 5.0}


## The service monitor on a radio, on one of its plain channels or on the trunked system.
static func radio(r: Dictionary, plain := -1) -> Dictionary:
	if r.dead:
		return {"mhz": 0.0, "watts": 0.0, "error_hz": 0.0, "code": "", "nac": "", "deviation": 0.0, "mod": 0.0, "good": false}
	var d := {"watts": r.watts * 1.02, "error_hz": r.freq_err, "code": "", "nac": "", "deviation": 0.0, "mod": 1.9, "id": r.plug.id}
	if plain >= 0:
		var c: Dictionary = r.plug.plain[plain]
		d.merge({"mhz": c.send, "code": c.code, "deviation": 2.3, "watts": c.power * 0.98}, true)
	else:
		d.merge({"mhz": RadioNet.FREQ[0] - RadioNet.SPLIT, "nac": r.plug.nac}, true)
	d.good = absf(r.freq_err) < 400.0
	return d


## The meter behind a mobile, in watts: {up, back}. `load_on` puts a 50 ohm load on the roof mount.
static func mobile(r: Dictionary, load_on := false) -> Dictionary:
	var c: Dictionary = r.car
	var up: float = r.watts if c.fuse and not r.dead else 0.0
	var bad := maxf(0.0, float(c.coax) - 1.0) + (0.0 if load_on else float(c.whip))
	return {"up": up, "back": up * clampf(0.008 + bad * 0.028, 0.0, 0.5)}


## The weakest signal a site's receivers still understand. `at` is antenna, or shelter to leave out the tower.
static func sensitivity(s: RadioSite, at := "antenna", hour := 12.0) -> float:
	if not s.powered():
		return 0.0
	if at == "shelter":
		return -118.0 + float(s.rec.splitter.loss)
	return -118.0 + s.deafness(hour)


static func repeater_sensitivity(net: RadioNet, id: String, sending: bool) -> float:
	return -118.0 + (net.desense(id) if sending else 0.0)


## The noise and signals in the receive band: {mhz, dbm, floor}. Whoever is talking shows as a block.
static func spectrum(net: RadioNet, s: RadioSite, points := 201) -> Dictionary:
	var f := PackedFloat32Array()
	var d := PackedFloat32Array()
	var base := s.noise_floor(net.hour)
	for i in points:
		var mhz := lerpf(805.5, 809.5, float(i) / (points - 1))
		var n := base + 2.4 * sin(i * 12.9898 + net.clock * 9.0) * sin(i * 4.1 + net.clock * 5.0)
		if s.rec.noise.from == "sign" and base > -118.0:
			n += 7.0 * maxf(0.0, sin(mhz * 21.0)) - 3.0
		for c in net.calls:
			if c.talking:
				var x := absf(mhz - (RadioNet.FREQ[c.channel - 1] - RadioNet.SPLIT))
				if x < 0.03:
					n = maxf(n, float(c.back) + 9.0 - x * 300.0)
		f.append(mhz)
		d.append(n)
	return {"mhz": f, "dbm": d, "floor": base}


## Everything the hand meters read, by what they are put on.
static func meters(s: RadioSite) -> Dictionary:
	var r := s.rec
	return {
		"dc": r.power.dc, "blocks": {"1": r.power.strings["1"].volts, "2": r.power.strings["2"].volts}, "generator": r.generator.battery,
		"ohms": r.ground.ohms, "amp_ma": r.amp.ma, "clock_ma": r.clock.ma, "satellites": r.clock.sats, "delay": r.clock.delay,
		"light": s.link_level(), "break_m": r.link.break_m, "capacitor": r.air[str(int(r.air.lead))].cap, "temp": r.air.temp,
	}
