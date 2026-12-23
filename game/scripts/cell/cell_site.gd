class_name CellSite
extends RadioSite
## One of the phone carrier's sites as plain data. Power, batteries, generator and fibre are as at any radio
## site; what is its own are three sectors, each with a radio head, a jumper, a connector and an antenna that
## has to point where the plan says. A fault only changes a value in `rec`.

const SECTORS := ["a", "b", "c"]
## Of a good antenna line, in dB returned: a VSWR of 1.2.
const GOOD_RL := 21.0
const PIM_LIMIT := -97.0
## What the laptop calls each alarm.
const SAYS := {
	"link": "FIBER: NO LIGHT", "link_level": "FIBER: LIGHT TOO LOW", "clock": "TIMING: NO SATELLITES", "ac": "AC POWER FAIL", "rectifier": "RECTIFIER FAIL", "dc": "BATTERY VOLTAGE LOW",
	"battery": "BATTERY STRING FAULT", "generator": "GENERATOR FAILED TO START", "temp": "CABINET OVER TEMPERATURE", "radio": "SECTOR %s: RADIO DOES NOT ANSWER", "vswr": "SECTOR %s: HIGH VSWR", "noise": "SECTOR %s: UPLINK NOISE", "level": "SECTOR %s: COVERAGE OFF PLAN", "locked": "SECTOR %s: LOCKED",
}


static func of(d: Dictionary, n: int) -> CellSite:
	var s := CellSite.new()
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
	var r := RadioSite._record(s)
	# Of a radio site's own things only these are here too.
	for k: String in ["tx", "rx", "stations", "cans", "amp", "splitter", "control", "door", "ground"]:
		r.erase(k)
	r.link = {"kind": "fibre", "break_m": 0.0, "splice": 0.05, "dirt": 0.0, "length_m": 900.0 + 340.0 * n}
	r.air = {"fan": true, "filter": 0.12, "temp": 30.0}
	r.light.fitted = false
	r.yard.sign = true
	r.erase("noise")
	r.sectors = {}
	for i in 3:
		r.sectors[SECTORS[i]] = {"radio": true, "breaker": true, "locked": false, "rl": GOOD_RL - 0.6 * i, "state": "", "clean": true, "tight": true, "tilt": 0.0, "swing": 0.0, "bolts": true, "plan_tilt": [4, 5, 3][(n + i) % 3], "plan": (n * 20 + i * 120) % 360}
	s.rec = r
	if d.has("road"):
		r.yard.road = Vector2(float(d.road[0]) - s.pos.x, float(d.road[1]) - s.pos.z).length()
	s.good = r.duplicate(true)
	return s


func link_level() -> float:
	var l: Dictionary = rec.link
	return -40.0 if float(l.break_m) > 0.0 else -6.4 - float(l.length_m) * 0.0004 - float(l.splice) - float(l.dirt)


func linked() -> bool:
	return powered() and link_level() > -18.0


## Volts standing against volts going out: 1.0 is perfect.
func vswr(k: String) -> float:
	var g := pow(10.0, -float(rec.sectors[k].rl) / 20.0)
	return (1.0 + g) / (1.0 - g)


## What a dirty or loose joint makes out of two strong signals, in dBm.
func pim(k: String) -> float:
	var s: Dictionary = rec.sectors[k]
	return -112.0 + (0.0 if s.clean else 21.0) + (0.0 if s.tight else 8.0)


## Its radio has power and is not locked: somebody in front of the antenna is in the beam.
func sending(k: String) -> bool:
	var s: Dictionary = rec.sectors[k]
	return powered() and s.radio and s.breaker and not s.locked and linked()


## How far below plan a sector works, in dB; 200 when it does not work at all.
func down(k: String) -> float:
	if not sending(k):
		return 200.0
	var s: Dictionary = rec.sectors[k]
	return (9.0 if float(s.rl) < 10.0 else 0.0) + (10.0 if pim(k) > PIM_LIMIT else 0.0)


func off_plan(k: String) -> bool:
	var s: Dictionary = rec.sectors[k]
	return absf(s.tilt) > 0.6 or absf(s.swing) > 5.0


func cool() -> bool:
	return rec.air.fan and float(rec.air.filter) < 0.85


func _air(dt: float) -> void:
	rec.air.temp = lerpf(rec.air.temp, (30.0 if cool() else 66.0) if powered() else air_temp, 1.0 - exp(-dt / 500.0))


## By the keys of SAYS, with a sector's letter after a dot.
func alarms() -> Array[String]:
	var out: Array[String] = []
	var p: Dictionary = rec.power
	if not powered():
		return ["link", "dc"]
	if link_level() < -30.0:
		out.append("link")
	elif not linked():
		out.append("link_level")
	if int(rec.clock.sats) < 4:
		out.append("clock")
	if not p.utility:
		out.append("ac")
	if p.rectifiers.values().any(func(q: Dictionary) -> bool: return not q.ok):
		out.append("rectifier")
	if float(p.dc) < 50.6:
		out.append("dc")
	if p.strings.values().any(func(q: Dictionary) -> bool: return (q.volts as Array).min() < 11.0):
		out.append("battery")
	if rec.generator.failed:
		out.append("generator")
	if float(rec.air.temp) > 52.0:
		out.append("temp")
	for k: String in SECTORS:
		var s: Dictionary = rec.sectors[k]
		if s.locked:
			out.append("locked." + k)
		elif not s.radio or not s.breaker:
			out.append("radio." + k)
		else:
			if float(s.rl) < 10.0:
				out.append("vswr." + k)
			if pim(k) > PIM_LIMIT:
				out.append("noise." + k)
			if off_plan(k):
				out.append("level." + k)
	return out


static func words(alarm: String) -> String:
	var q := alarm.split(".")
	return SAYS[q[0]] % q[1].to_upper() if q.size() > 1 else str(SAYS[q[0]])
