class_name Beacon
extends RefCounted
## A flasher over a junction with STOP signs, as the map builder hung it (tools/world/beacons.mjs): red toward everybody who has to stop,
## yellow toward the street that does not. The signs decide, and traffic does not look at it. Nothing in it but a flasher with two
## circuits, one lit while the other is dark: what a lamp does comes from the time of day alone, so it is the same for all players.

var d: Dictionary
var id: int
var at: Vector3
var lamps: Array[Dictionary] = []       # {hanger, leg, red, circuit, way: the way of the traffic it faces}
var powered := true                     # whether the power company has any for it
var tx := -1                            # the transformer that it hangs from, or -1


func _init(from: Dictionary) -> void:
	d = from
	id = int(d.id)
	at = Vector3(d.p[0], d.p[1], d.p[2])
	for h in d.hangers.size():
		for f: Dictionary in d.hangers[h].faces:
			var ap: Dictionary = d.approaches[int(f.leg)]
			lamps.append({"hanger": h, "leg": int(f.leg), "red": f.c == "R", "circuit": int(f.circuit), "way": Vector3(ap.heading[0], 0, ap.heading[1])})


## How far through a flash it is at a time of day in seconds, 0 to 1. No two of them keep step.
func beat(clock: float) -> float:
	return fposmod(clock * float(d.rate) / 60.0 + id * 0.37, 1.0)


## Whether a circuit has power at that point of the flash. The second one is lit while the first is dark.
func on(circuit: int, beat_: float) -> bool:
	return powered and fposmod(beat_ + 0.5 * circuit, 1.0) < float(d.lit)


## What Housings and LampKind want to know of a signal: how old it is and what was in fashion where it hangs.
func fashion() -> Dictionary:
	return {"id": number(), "style": "west" if d.get("west", false) else "span", "era": d.era, "poles": []}


## Its number for whatever is drawn by lot, apart from those of the signals.
func number() -> int:
	return 7000 + id
