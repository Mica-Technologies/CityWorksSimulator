class_name Patient
extends RefCounted
## How somebody is, as plain data stepped over time: heart, blood pressure, breathing, oxygen, blood sugar,
## temperature, pain and how awake they are. One hidden number, `s`, is how bad the trouble is, from 0 for well to
## 1 for critical; it grows by itself, and what is given takes it down or does not. The numbers a medic can measure
## follow it a little behind. Nothing here is drawn, and nothing is medical advice: it is a game's simple picture.
##
## Everybody is an adult, and nobody dies in it: a heart that has stopped stays stopped until the hospital takes over.

const WELL := {"hr": 78.0, "sys": 124.0, "dia": 78.0, "rr": 15.0, "spo2": 98.0, "sugar": 105.0, "temp": 98.4, "pain": 0.0, "awake": 1.0}
const LAG := 18.0                   # seconds for a number to follow what is behind it
const CPR_ROUND := 90.0             # seconds of compressions wanted between two shocks

var kind := ""
var c := {}                         # the row of MedicKit.CONDITIONS
var name_ := ""
var woman := false
var age := 50
var s := 0.0
var began := 0.0                    # how bad it was at first
var t := 0.0
var given := {}                     # treatment -> when it was first given, in seconds
var times := {}                     # and how often
var now := {}                       # the numbers as they are
var least := 100.0                  # the lowest oxygen since the crew came
var waiting := true                 # nobody is there yet: it does not get much worse meanwhile
var rhythm := "sinus"
# A heart that has stopped.
var stopped := false
var back := false                   # and beats again
var pressing := false               # somebody does compressions this moment
var flow := 0.0                     # how much blood they move, 0 to 1
var pressed := 0.0                  # seconds of compressions since the last shock
var shocks := 0
var good := 0                       # shocks that counted
var takes := 1                      # and how many it takes
var _low := 0.0                     # seconds with almost no flow


static func make(kind_: String, seed_: int) -> Patient:
	var p := Patient.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash("patient %d %s" % [seed_, kind_])
	p.kind = kind_
	p.c = MedicKit.CONDITIONS[kind_]
	p.woman = r.randf() < 0.5
	p.age = r.randi_range(int(p.c.age[0]), int(p.c.age[1]))
	var first: Array = MedicKit.WOMEN if p.woman else MedicKit.MEN
	p.name_ = "%s %s" % [first[r.randi() % first.size()], MedicKit.LAST[r.randi() % MedicKit.LAST.size()]]
	p.s = clampf(float(p.c.s) + r.randf_range(-0.04, 0.04), 0.0, 1.0) if float(p.c.s) > 0.0 else 0.0
	p.began = p.s
	p.takes = 1 + r.randi() % 2
	p.stopped = p.c.get("stopped", false)
	p.rhythm = p.c.get("rhythm", "sinus")
	p.now = p._aims()
	p.least = p.now.spo2
	return p


func has(what: String) -> bool:
	return given.has(what)


## How far a treatment has begun to work, 0 to 1.
func _works(what: String, minutes: float) -> float:
	return 1.0 - exp(-(t - float(given[what])) / 60.0 / maxf(minutes, 0.01)) if given.has(what) else 0.0


## Gives something. What it does comes with time; what it should not have been given for shows at once.
func give(what: String) -> void:
	times[what] = int(times.get(what, 0)) + 1
	if given.has(what):
		return
	given[what] = t
	s = clampf(s + float(c.get("harm", {}).get(what, 0.0)), 0.0, 1.0)


func can_swallow() -> bool:
	return not stopped and now.awake >= 0.5


func bleeding() -> bool:
	return c.get("bleeds", false) and not given.has("dressing")


## Where the numbers are on their way to.
func _aims() -> Dictionary:
	var v := {}
	var worst: Dictionary = c.get("worst", {})
	for k: String in WELL:
		v[k] = lerpf(WELL[k], float(worst.get(k, WELL[k])), s)
	# What helps whoever gets it, whatever the trouble is.
	if v.rr > 6.0:
		v.spo2 += (99.5 - v.spo2) * 0.6 * _works("oxygen", 0.6)
	v.spo2 = lerpf(v.spo2, maxf(v.spo2, 97.0), _works("bvm", 0.4))
	if c.get("breath", false):
		v.rr -= 2.5 * _works("sit_up", 0.5)
		v.spo2 += 1.0 * _works("sit_up", 0.5)
	if v.sys < 112.0:
		v.sys += 9.0 * _works("iv", 3.0) + 5.0 * _works("flat", 0.5)
	v.pain *= (1.0 - 0.45 * _works("splint", 0.7)) * (1.0 - 0.2 * _works("cold", 3.0))
	if kind != "allergy":
		v.hr += 26.0 * _works("epi", 1.0)
		v.sys += 20.0 * _works("epi", 1.0)
	if kind != "asthma":
		v.hr += 14.0 * _works("neb", 2.0)
	if kind != "sugar":
		v.sugar += 40.0 * _works("glucose", 6.0) + 90.0 * _works("dextrose", 1.5)
	v.spo2 = clampf(v.spo2, 40.0, 100.0)
	v.sugar = maxf(v.sugar, 20.0)
	v.rr = maxf(v.rr, 0.0)
	return v


func step(seconds: float) -> void:
	while seconds > 0.0:
		var d := minf(seconds, 1.0)
		seconds -= d
		_step(d)


func _step(d: float) -> void:
	t += d
	if stopped:
		_no_pulse(d)
		return
	# Per minute: what the trouble does by itself, and what has been done about it.
	var rate := float(c.get("worse", 0.0))
	for k: String in c.get("fx", {}):
		rate += float(c.fx[k][0]) * _works(k, float(c.fx[k][1]))
	var top := minf(1.0, began + 0.08) if waiting else 1.0
	var low := float(c.get("floor", 0.0))
	if back:
		rate = 0.0
	if rate < 0.0:
		s = maxf(minf(s, low), s + rate * d / 60.0)
	else:
		s = minf(maxf(s, top), s + rate * d / 60.0)
	var to := _aims()
	if back:
		to = {"hr": 94.0, "sys": 102.0, "dia": 64.0, "rr": 9.0, "spo2": 97.0 if has("bvm") or has("oxygen") else 90.0, "sugar": 128.0, "temp": 97.8, "pain": 0.0, "awake": 0.08}
	var k := 1.0 - exp(-d / LAG)
	for q: String in to:
		now[q] = lerpf(float(now[q]), float(to[q]), k)
	if not waiting:
		least = minf(least, now.spo2)


## No pulse: only compressions move any blood, and a heart left without it stops quivering.
func _no_pulse(d: float) -> void:
	flow = move_toward(flow, (0.42 if has("epi") else 0.35) if pressing else 0.0, d / (45.0 if pressing else 60.0))
	if pressing:
		pressed += d
	if flow < 0.12 and not waiting:
		_low += d
		if _low > 420.0:
			rhythm = "asystole"
	now.merge({"hr": 0.0, "sys": 0.0, "dia": 0.0, "rr": 0.0, "spo2": 0.0, "awake": 0.0, "pain": 0.0}, true)
	least = 80.0


## The monitor's advice: there is something here a shock can stop.
func shockable() -> bool:
	return stopped and rhythm == "vf"


## A shock. It works on a quivering heart that has had blood through it, not on a still one. True when it beats again.
func shock() -> bool:
	shocks += 1
	if not shockable():
		return false
	if good == 0 and flow > 0.1 or good > 0 and pressed >= CPR_ROUND:
		good += 1
	pressed = 0.0
	if good < takes:
		return false
	stopped = false
	back = true
	rhythm = "sinus"
	flow = 0.0
	pressing = false
	s = 0.6
	now.merge({"hr": 88.0, "sys": 88.0, "dia": 54.0, "rr": 6.0, "spo2": 86.0, "sugar": 128.0, "temp": 97.8, "pain": 0.0, "awake": 0.05}, true)
	return true


## Clearly better than when the crew came, or clearly worse.
func better() -> bool:
	return back or not stopped and (s < began - 0.06 or began <= 0.2)


func worse() -> bool:
	return not stopped and not back and s > began + 0.1


# ---------------------------------------------------------------- in words

func aware() -> String:
	var a: float = now.awake
	return "Alert" if a >= 0.85 else ("Drowsy, answers when spoken to" if a >= 0.5 else ("Only stirs when touched" if a >= 0.2 else "Does not respond"))


func who() -> String:
	return "%s, %d" % [name_, age]


## What the monitor calls it.
func rhythm_name() -> String:
	if rhythm == "vf":
		return "Ventricular fibrillation"
	if rhythm == "asystole":
		return "Asystole"
	if rhythm == "afib":
		return "Atrial fibrillation"
	return "Sinus tachycardia" if now.hr > 100.0 else ("Sinus bradycardia" if now.hr < 55.0 else "Sinus rhythm")


## A measurement as the meter shows it.
func read(what: String) -> String:
	match what:
		"rhythm": return ("%s, %d" % [rhythm_name(), roundi(now.hr)]) if not stopped else rhythm_name()
		"bp": return "%d/%d" % [roundi(now.sys), roundi(now.dia)] if not stopped else "No reading"
		"spo2": return "%d%%" % roundi(now.spo2) if not stopped else "No reading"
		"sugar": return "%d mg/dL" % roundi(now.sugar)
		"breaths": return "%d a minute" % roundi(now.rr)
		"temp": return "%.1f °F" % now.temp
	return ""
