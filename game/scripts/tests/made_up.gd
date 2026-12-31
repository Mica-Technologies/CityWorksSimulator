class_name MadeUp
extends RefCounted
## A signal for a kind of call that no signal of a small map can have: a copy of one that is there, given a track, a bicycle
## path or another way of seeing traffic. Only the tests use it.

const SEES := {"fish_dead": "fisheye", "puck_flat": "puck", "puck_hub": "puck", "radar_dead": "radar", "radar_aim": "radar", "cam_dead": "bullet", "cam_dirty": "bullet", "cam_aim": "bullet", "zones": "bullet", "loop": "loop"}


## What it is made from, changed for the call; empty where nothing is known to help.
static func plan(kind: String, from: Dictionary) -> Dictionary:
	var d := from.duplicate(true)
	if SEES.has(kind):
		d.detection.kind = SEES[kind]
	elif kind.begins_with("rail"):
		d.rail = {"x": 0, "phase": int(d.approaches[0].phase), "omit": [], "room": 20.0, "green": 16.0}
		# One tied to a railroad always has batteries, so it has a cabinet for them.
		if d.cabinet.has("bbs"):
			d.cabinet.bbs = true
	elif kind == "transfer":
		d.cabinet.bbs = false
	elif kind == "bike_min":
		# A path beside the street of phase 2, with a face of its own.
		var a: Dictionary = d.approaches.filter(func(q: Dictionary) -> bool: return int(q.phase) == 2)[0]
		var h := Vector3(a.heading[0], 0, a.heading[1])
		var wide := 0.0
		for l: Dictionary in a.lanes:
			wide = maxf(wide, l.o)
		var at := Vector3(a.stop[0], a.stop[1] + 0.15, a.stop[2]) + h.cross(Vector3.UP) * (wide + 5.0)
		d.bike = {"parents": [2, 6], "width": 30.0, "water": [1.0, 0.0], "min": 10.5, "walks": []}
		d.bikes = [{"leg": a.leg, "h": a.heading.duplicate(), "pole": d.poles.size(), "y": 2.85, "size": 20, "sign": "R10-40a", "dist": 24.0}]
		d.poles.append({"p": [at.x, at.y, at.z], "kind": "bike", "corner": null, "arms": [], "extras": [], "h": 3.5})
	else:
		return {}
	d.name = "%s (made up)" % d.name
	return d


## The same, ready to run. It is made from a corner of two streets that both go straight on, as many as there are.
static func site(kind: String, sites: Array[SignalSite], now: float) -> SignalSite:
	for s in sites:
		if s.approaches.size() == 4 and s.d.poles.any(func(p: Dictionary) -> bool: return p.kind == "mast") and not s.d.has("rail") and not s.d.has("bike"):
			var d := plan(kind, s.d)
			return SignalSite.new(d, now) if not d.is_empty() else null
	return null
