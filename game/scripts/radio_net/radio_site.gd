class_name RadioSite
extends RefCounted
## One radio site as plain data: what is on the tower, in the shelter and in the ground, and what follows
## from it: how strong each channel leaves, how well the site hears, what its alarm unit says.
## A fault only ever changes a value in `rec`; everything a player sees or measures is worked out from there.

const CHANNELS := 6
## Of one 100 W base station through the combiner, the cable and the antenna, when all is well.
const GOOD_EIRP := 54.9
const FLOOR := -120.0
const COAX := 3.7                   # dB lost in 100 m of the main cable
const JUMPER := 6.9                 # and of the thin one
const CANS_WATTS := 4.3
## What the alarm unit calls each of its points, and how bad it is: 1 look, 2 today, 3 now.
const POINTS := {
	"link": ["SITE LINK DOWN", 3], "link_level": ["LINK LEVEL LOW", 2], "controller": ["SITE CONTROLLER", 3], "clock": ["CLOCK HOLDOVER", 2],
	"rl": ["ANTENNA VSWR", 2], "station": ["BASE STATION", 2], "ac": ["AC POWER FAIL", 2], "rectifier": ["RECTIFIER FAIL", 2], "dc": ["DC VOLTAGE LOW", 3],
	"battery": ["BATTERY FAULT", 2], "generator": ["GENERATOR FAIL", 2], "temp": ["HIGH TEMPERATURE", 2], "air": ["AIR CONDITIONER", 1], "door": ["INTRUSION", 2], "light": ["TOWER LIGHT", 3], "tta": ["TOWER AMPLIFIER", 2],
}

var id := ""
var title := ""
var kind := "lattice"               # lattice, monopole or roof
var number := 1
var pos := Vector3.ZERO             # the ground at the tower's foot, or the roof
var ground := 0.0
var tower := 45.0                   # antenna height over `pos`
var turn := 0.0                     # which way the gate looks
var half := Vector2(7.0, 10.0)      # half the roof it stands on, across and along
var rec := {}
var good := {}                      # the same record when all is well: a new part copies from here
var locked := {}                    # channels a technician has taken out: number -> true
var air_temp := 18.0                # outdoors


static func make(d: Dictionary, n: int) -> RadioSite:
	var s := RadioSite.new()
	s.id = d.id
	s.title = d.name
	s.kind = d.kind
	s.number = n
	s.pos = Vector3(d.p[0], d.p[1], d.p[2])
	s.ground = d.ground
	s.tower = d.height
	s.turn = d.get("turn", 0.0)
	if d.has("half"):
		s.half = Vector2(d.half[0], d.half[1])
	s.rec = _record(s)
	if d.has("road"):
		s.rec.yard.road = Vector2(float(d.road[0]) - s.pos.x, float(d.road[1]) - s.pos.z).length()
	s.good = s.rec.duplicate(true)
	return s


## A part of the antenna line: `rl` is how little it throws back by itself, in dB; `loss` what it eats.
static func _part(name_: String, loss: float, rl: float, length := 0.3) -> Dictionary:
	return {"name": name_, "loss": loss, "rl": rl, "len": length, "state": ""}


static func _line(run: float, receive: bool) -> Dictionary:
	var d := {
		"jumper_low": _part("Shelter jumper", 0.14, 38.0, 2.0),
		"arrestor": _part("Lightning arrestor", 0.10, 36.0, 0.1),
		"coax": _part("Main cable", run * COAX / 100.0, 42.0, run),
		"connector": _part("Top connector", 0.05, 39.0, 0.1),
		"jumper_top": _part("Antenna jumper", 1.8 * JUMPER / 100.0, 37.0, 1.8),
	}
	if receive:
		d.amplifier = _part("Tower-top amplifier", 0.0, 32.0, 0.2)
	d.antenna = _part("Receive antenna" if receive else "Transmit antenna", 0.0, 19.0, 0.2)
	return d


static func _record(s: RadioSite) -> Dictionary:
	var run := s.tower + (8.0 if s.kind != "roof" else 5.0)
	var stations := {}
	var cans := {}
	for c in range(1, CHANNELS + 1):
		stations[str(c)] = {"name": "Base station %d" % c, "on": true, "set": 100.0, "most": 110.0, "freq_err": 22.0 + 7 * c, "mod_err": 1.6, "settings": true}
		cans[str(c)] = {"name": "Combiner can %d" % c, "off": 0.0, "nut": true}
	return {
		"tx": _line(run, false), "rx": _line(run - 6.0, true),
		"stations": stations, "cans": cans,
		"amp": {"ma": 150.0, "gain": 12.0},
		"splitter": {"loss": 0.0},
		"link": {"kind": "microwave" if s.id in ["northwest", "northeast", "southwest"] else "fibre", "break_m": 0.0, "splice": 0.05, "aim": 0.0, "bolts": true, "length_m": 2600.0 + 410.0 * s.number},
		"clock": {"sats": 8, "ma": 40.0, "delay": 0.0, "hours": 0.0, "wet": false},
		"control": {"on": true},
		"power": {
			"utility": true, "source": "utility", "dc": 54.0, "breaker": true,
			"rectifiers": {"1": {"ok": true}, "2": {"ok": true}, "3": {"ok": true}},
			"strings": {"1": {"health": 1.0, "volts": [13.5, 13.5, 13.5, 13.5]}, "2": {"health": 1.0, "volts": [13.5, 13.5, 13.5, 13.5]}},
			"charge": 1.0,
		},
		"generator": {"valve": true, "battery": 12.7, "running": false, "cranked": 0.0, "failed": false, "auto": true, "fuel": 0.82},
		"air": {"1": {"cap": 40.0, "fan": true, "filter": 0.0}, "2": {"cap": 40.0, "fan": true, "filter": 0.0}, "lead": 1, "temp": 22.0},
		"door": {"open": false, "lock": true, "wire": true, "armed": true},
		"ground": {"bar": true, "ohms": 2.1},
		"light": {"fitted": s.pos.y - s.ground + s.tower > 61.0, "lamp": true, "relay": true, "reported": false},
		"noise": {"floor": FLOOR, "evening": false, "with_load": false, "from": ""},
		"yard": {"gate": true},
	}


# ---------------------------------------------------------------- values by path

## The value at "tx.jumper_top.rl".
func value(path: String, from := {}) -> Variant:
	var at: Variant = rec if from.is_empty() else from
	for k in path.split("."):
		at = at[k]
	return at


func put(path: String, v: Variant) -> void:
	var keys := path.split(".")
	var at: Variant = rec
	for i in keys.size() - 1:
		at = at[keys[i]]
	at[keys[-1]] = v


## A new part in place of the old: everything under `path` goes back to what it was when it was built.
func renew(path: String) -> void:
	var v: Variant = value(path, good)
	put(path, v.duplicate(true) if v is Dictionary or v is Array else v)


# ---------------------------------------------------------------- the antenna lines

## What comes back at the shelter end of a line, in dB below what was sent. Each part throws some back,
## and that is lost twice over on its way: so a lossy cable hides a bad antenna.
func return_loss(line: String, load_on := false) -> float:
	var back := 0.0
	var loss := 0.0
	for k: String in rec[line]:
		var p: Dictionary = rec[line][k]
		var rl: float = p.rl
		if load_on and k in ["antenna", "jumper_top", "amplifier"]:
			rl = 40.0 if k == "antenna" else 60.0
		back += pow(10.0, -(rl + 2.0 * loss) / 10.0)
		loss += 0.0 if load_on and k in ["jumper_top", "amplifier"] else float(p.loss)
	return -10.0 * log(back) / log(10.0)


func line_loss(line: String) -> float:
	var sum := 0.0
	for k: String in rec[line]:
		sum += float(rec[line][k].loss)
	return sum


## Metres from the shelter end to the start of each part, with what it throws back.
func line_marks(line: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m := 0.0
	var loss := 0.0
	for k: String in rec[line]:
		var p: Dictionary = rec[line][k]
		out.append({"key": k, "name": p.name, "m": float(p.get("at", m)), "db": -float(p.rl) - 2.0 * loss, "own": -float(p.rl)})
		m += float(p.len)
		loss += float(p.loss)
	return out


# ---------------------------------------------------------------- sending and hearing

func powered() -> bool:
	return rec.power.breaker and float(rec.power.dc) > 43.2


func linked() -> bool:
	return powered() and link_level() > (-66.0 if rec.link.kind == "microwave" else -30.0)


## Light in dBm for fibre, or the radio level of a dish.
func link_level() -> float:
	var l: Dictionary = rec.link
	if l.kind == "fibre":
		return -40.0 if float(l.break_m) > 0.0 else -9.0 - float(l.length_m) * 0.0004 - float(l.splice)
	return dish_level(float(l.aim))


## A dish turned `deg` off its true aim. There is a lower peak on each side that fools the hasty.
static func dish_level(deg: float) -> float:
	var a := absf(deg)
	return maxf(-42.0 - minf(a * a * 9.0, 60.0), maxf(-58.0 - (a - 3.2) * (a - 3.2) * 14.0, -88.0))


## Watts a base station puts out: less when the line throws too much back, or when it is hot.
func station_watts(c: int) -> float:
	var s: Dictionary = rec.stations[str(c)]
	if not s.on or not s.settings or locked.has(c) or not powered() or too_hot(c):
		return 0.0
	var w := minf(float(s.set), float(s.most))
	return minf(w, 25.0) if return_loss("tx") < 7.0 else w


## Later channels go off first, one a degree, so that the control channel lasts.
func too_hot(c: int) -> bool:
	return c > 1 and float(rec.air.temp) > 38.0 + (CHANNELS - c)


func can_loss(c: int) -> float:
	return CANS_WATTS + float(rec.cans[str(c)].off)


## Watts at the panel meter, after the combiner: going up the line and coming back.
func meter(c: int) -> Vector2:
	var f := station_watts(c) * pow(10.0, -can_loss(c) / 10.0)
	return Vector2(f, f * pow(10.0, -return_loss("tx") / 10.0))


## What leaves the antenna on a channel, in dBm.
func eirp(c: int) -> float:
	var w := station_watts(c)
	if w <= 0.0:
		return -999.0
	return GOOD_EIRP + 10.0 * log(w / 100.0) / log(10.0) - float(rec.cans[str(c)].off) - (line_loss("tx") - _good_loss("tx"))


var _losses := {}
func _good_loss(line: String) -> float:
	if not _losses.has(line):
		var sum := 0.0
		for k: String in good[line]:
			sum += float(good[line][k].loss)
		_losses[line] = sum
	return _losses[line]


## How many dB deafer than it should be. What is lost before the tower amplifier counts in full; with the
## amplifier working, the cable below it hardly matters.
func deafness(hour := 12.0) -> float:
	var up := 0.0
	var down := 0.0
	var below := true
	for k: String in rec.rx:
		var more: float = float(rec.rx[k].loss) - float(good.rx[k].loss)
		if k == "amplifier":
			below = false
		if below:
			down += more
		else:
			up += more
	var lift := 0.0
	if float(rec.amp.ma) < 100.0:
		lift = 14.0
	else:
		down = maxf(0.0, down - float(rec.amp.gain) * 0.5)
	return up + down + lift + float(rec.splitter.loss) + maxf(0.0, noise_floor(hour) - FLOOR)


func noise_floor(hour := 12.0) -> float:
	var n: Dictionary = rec.noise
	return FLOOR if n.evening and hour > 7.0 and hour < 17.0 else float(n.floor)


## Seconds late this site's signal leaves, in millionths.
func delay() -> float:
	return float(rec.clock.delay)


# ---------------------------------------------------------------- time passing

## Runs power, air and clock on by `dt` seconds.
func tick(dt: float) -> void:
	_power(dt)
	_air(dt)
	var c: Dictionary = rec.clock
	if int(c.sats) < 4:
		c.hours = float(c.hours) + dt / 3600.0
		if float(c.hours) > 8.0:
			c.delay = float(c.delay) + dt / 3600.0 * 9.0
	elif float(c.hours) > 0.0:
		c.hours = 0.0
		c.delay = good.clock.delay


func _power(dt: float) -> void:
	var p: Dictionary = rec.power
	var g: Dictionary = rec.generator
	if p.utility:
		p.source = "utility"
		if g.running and g.auto:
			g.running = false
		g.failed = g.failed and not can_start()
	elif not g.running and g.auto:
		g.cranked = float(g.cranked) + dt
		if float(g.cranked) > 8.0:
			g.running = can_start()
			g.failed = not g.running
	if g.running:
		g.cranked = 0.0
		if not can_run():
			g.running = false
			g.failed = true
	if not p.utility:
		p.source = "generator" if g.running else "none"
	var good_ones := 0
	for k: String in p.rectifiers:
		good_ones += 1 if p.rectifiers[k].ok else 0
	var amps := 40.0
	var gives := 25.0 * good_ones if p.source != "none" else 0.0
	var ah := 0.0
	for k: String in p.strings:
		ah += 200.0 * float(p.strings[k].health)
	# One dead block drags the whole plant down with it.
	for k: String in p.strings:
		if (p.strings[k].volts as Array).min() < 11.0:
			ah *= 0.016
	if gives >= amps:
		p.charge = minf(1.0, float(p.charge) + (gives - amps) * dt / 3600.0 / maxf(ah, 4.0))
		p.dc = 54.0
	else:
		p.charge = maxf(0.0, float(p.charge) - (amps - gives) * dt / 3600.0 / maxf(ah, 4.0))
		# Down from 50.4 at once, slowly to 47, and then over the edge.
		p.dc = lerpf(42.0, 47.2, smoothstep(0.0, 0.22, p.charge)) + 3.2 * float(p.charge)


func can_start() -> bool:
	return can_run() and float(rec.generator.battery) > 11.0


func can_run() -> bool:
	return rec.generator.valve and float(rec.generator.fuel) > 0.02


func cooling(n: int) -> bool:
	var a: Dictionary = rec.air[str(n)]
	return rec.power.source != "none" and a.fan and float(a.cap) > 30.0 and float(a.filter) < 0.9


## The unit chosen as lead runs. The other stands by until somebody throws the lead switch.
func _air(dt: float) -> void:
	var a: Dictionary = rec.air
	var lead := int(a.lead)
	var to := 48.0
	var slow := 900.0
	if powered() and cooling(lead):
		# Five tons of cooling in one small room: the heat is out of it much sooner than it came.
		to = 22.0
		slow = 300.0
	a.temp = lerpf(a.temp, to if powered() else air_temp, 1.0 - exp(-dt / slow))


## What the alarm unit shows now, by the keys of POINTS.
func alarms() -> Array[String]:
	var out: Array[String] = []
	var p: Dictionary = rec.power
	if not powered():
		return ["link", "dc"]
	if not linked():
		out.append("link")
	elif rec.link.kind == "microwave" and link_level() < -50.0:
		out.append("link_level")
	if not rec.control.on:
		out.append("controller")
	if int(rec.clock.sats) < 4:
		out.append("clock")
	if return_loss("tx") < 9.5:
		out.append("rl")
	for c in range(1, CHANNELS + 1):
		if not locked.has(c) and (station_watts(c) < 60.0 and return_loss("tx") >= 7.0):
			out.append("station")
			break
	if not p.utility:
		out.append("ac")
	for k: String in p.rectifiers:
		if not p.rectifiers[k].ok:
			out.append("rectifier")
			break
	if float(p.dc) < 50.6:
		out.append("dc")
	for k: String in p.strings:
		if (p.strings[k].volts as Array).min() < 11.0:
			out.append("battery")
			break
	if rec.generator.failed:
		out.append("generator")
	if float(rec.air.temp) > 35.0:
		out.append("temp")
	if not cooling(int(rec.air.lead)) and p.source != "none":
		out.append("air")
	if rec.door.armed and (rec.door.open or not rec.door.lock or not rec.door.wire):
		out.append("door")
	if rec.light.fitted and not (rec.light.lamp and rec.light.relay):
		out.append("light")
	if float(rec.amp.ma) < 100.0:
		out.append("tta")
	return out
