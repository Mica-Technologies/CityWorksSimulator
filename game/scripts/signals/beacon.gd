class_name Beacon
extends RefCounted
## A flasher over a junction with STOP signs, as the map builder hung it (tools/world/beacons.mjs): red toward everybody who has to stop,
## yellow toward the street that does not. The signs decide, and traffic does not look at it. Nothing in it but a flasher with two
## circuits, one lit while the other is dark: what a lamp does comes from the time of day alone, so it is the same for all players.
## A technician can be sent to it, so it has what is asked of a signal as well: `id`, `at`, `d` and `notes`.

## Its number among all places that a technician is sent to begins here. Signals have those below.
const FIRST := 7000

var d: Dictionary
var n: int                              # which one on this map, from 0
var id: int                             # FIRST and that
var at: Vector3
var lamps: Array[Dictionary] = []       # {hanger, leg, red, circuit, way: the way of the traffic it faces}
var powered := true                     # whether the power company has any for it
var tx := -1                            # the transformer that it hangs from, or -1
var notes: Array[String] = []
## What differs from how it was hung, and nothing else: {flasher: {in, bad}, turned: {hanger: angle}, door: true, lamps: {number: bad},
## leds: {number: true}}. A lamp is "dead", "part" when some of its LEDs are, or "out" of its housing. `leds` are those changed for new ones.
## `bad` of the flasher is as in a cabinet: "1" or "2" for a circuit that gives nothing, "stuck1" or "stuck2" for one that never lets go.
var state := {}


func _init(from: Dictionary) -> void:
	d = from
	n = int(d.id)
	id = FIRST + n
	at = Vector3(d.p[0], d.p[1], d.p[2])
	for h in d.hangers.size():
		for f: Dictionary in d.hangers[h].faces:
			var ap: Dictionary = d.approaches[int(f.leg)]
			lamps.append({"hanger": h, "leg": int(f.leg), "red": f.c == "R", "circuit": int(f.circuit), "way": Vector3(ap.heading[0], 0, ap.heading[1])})


## How far through a flash it is at a time of day in seconds, 0 to 1. No two of them keep step.
func beat(clock: float) -> float:
	return fposmod(clock * float(d.rate) / 60.0 + n * 0.37, 1.0)


## Whether a circuit has power at that point of the flash. The second one is lit while the first is dark.
func on(circuit: int, beat_: float) -> bool:
	if not powered:
		return false
	if state.has("flasher"):
		var f: Dictionary = state.flasher
		if not f.in or f.bad.has(str(circuit + 1)):
			return false
		if f.bad.has("stuck%d" % (circuit + 1)):
			return true
	return fposmod(beat_ + 0.5 * circuit, 1.0) < float(d.lit)


## The same for one lamp, which may have failed by itself.
func lit(i: int, beat_: float) -> bool:
	return lamp(i) not in ["dead", "out"] and on(lamps[i].circuit, beat_)


## What is wrong with a lamp, or "".
func lamp(i: int) -> String:
	return state.get("lamps", {}).get(i, "")


## A build of LampKind.
func kind(i: int) -> int:
	return LampKind.NEW if state.get("leds", {}).has(i) else LampKind.most(id, fashion())


## The flasher in its box, as a part that can be pulled.
func flasher() -> Dictionary:
	return state.get("flasher", {"in": true, "bad": {}})


## How far a hanger has been turned out of line.
func turned(h: int) -> float:
	return state.get("turned", {}).get(h, 0.0)


## A lamp on a hanger that is turned, or -1.
func turned_any() -> int:
	return lamps.find_custom(func(l: Dictionary) -> bool: return turned(l.hanger) != 0.0)


## The circuits that have lamps on them.
func circuits() -> Array:
	return [0, 1].filter(func(c: int) -> bool: return lamps.any(func(l: Dictionary) -> bool: return l.circuit == c))


## Whether all of it is as it should be, but for the power and the door. A new LED in place of a bulb is nothing wrong.
func fine() -> bool:
	return state.keys().all(func(k: String) -> bool: return k in ["door", "leds"])


## What is only another way of saying that nothing is wrong is left out.
static func tidy(s: Dictionary) -> Dictionary:
	if s.has("flasher") and s.flasher.in and s.flasher.bad.is_empty():
		s.erase("flasher")
	for k: String in ["turned", "lamps", "leds"]:
		if s.has(k) and s[k].is_empty():
			s.erase(k)
	if not s.get("door", true):
		s.erase("door")
	return s


## Whether that can be the state of this one: it may come from another computer or out of a file.
func fits(s: Variant) -> bool:
	if not s is Dictionary or s.size() > 5:
		return false
	for k: Variant in s:
		var v: Variant = s[k]
		if not k is String:
			return false
		match k:
			"door":
				if not v is bool:
					return false
			"flasher":
				if not (v is Dictionary and v.size() == 2 and v.get("in") is bool and v.get("bad") is Dictionary and v.bad.size() <= 4 and v.bad.keys().all(func(b: Variant) -> bool: return b is String and b in ["1", "2", "stuck1", "stuck2"] and v.bad[b] is bool)):
					return false
			"lamps", "leds":
				if not (v is Dictionary and v.keys().all(func(i: Variant) -> bool: return Fit.whole(i, 0, lamps.size() - 1)) and v.values().all(func(a: Variant) -> bool: return a is String and a in ["dead", "part", "out"] if k == "lamps" else a is bool)):
					return false
			"turned":
				if not (v is Dictionary and v.keys().all(func(h: Variant) -> bool: return Fit.whole(h, 0, d.hangers.size() - 1)) and v.values().all(func(a: Variant) -> bool: return Fit.num(a, -PI, PI))):
					return false
			_: return false
	return true


## What Housings and LampKind want to know of a signal: how old it is and what was in fashion where it hangs.
func fashion() -> Dictionary:
	return {"id": number(), "style": "west" if d.get("west", false) else "span", "era": d.era, "poles": []}


## Its number for whatever is drawn by lot, apart from those of the signals.
func number() -> int:
	return id
