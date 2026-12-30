class_name Sensors
extends RefCounted
## What sees the traffic at a signal that has no wire in the road: cameras, radar, thermal cameras, one
## camera over the middle, sensors the size of a puck in the lanes, and old motion units. Where each is,
## which card in the cabinet it feeds, and what the controller is told when something is wrong with it.
##
## Everything here fails toward a call, as the real ones do, so that nobody is forgotten. What does not
## fail but looks at the wrong place sees nobody, and that is the one that leaves people at a red.

## type: [name, the part, its card, name of the card, what the eye of it is called]
const TYPES := {
	"bullet": ["Nightjar detection camera", "det_camera", "video_card", "Video card"],
	"thermal": ["Ember thermal camera", "det_thermal", "video_card", "Video card"],
	"hybrid": ["Tandem camera and radar", "det_hybrid", "video_card", "Video card"],
	"fisheye": ["Skyperch overhead camera", "det_fisheye", "video_card", "Video card"],
	"radar": ["Quarry stop bar radar", "det_radar", "radar_card", "Radar card"],
	"advance": ["Longsight advance radar", "det_radar", "radar_card", "Radar card"],
	"puck": ["Cairn radio hub", "det_hub", "hub_card", "Radio hub card"],
	"motion": ["Buzzard motion unit", "det_motion", "detector_card", "Detector card"],
}
const SEES := {"loop": "loop in the road", "bullet": "camera on the arm", "thermal": "thermal camera on the arm", "hybrid": "camera and radar on the arm", "fisheye": "camera over the intersection", "radar": "radar on the arm", "puck": "wireless sensor in the lane", "motion": "motion unit"}
static var snowed := 0.0            # the share of cameras with snow on the glass: see Winter
const PICTURE := ["bullet", "thermal", "hybrid", "fisheye"]


const BEFORE := 0.115               # one on a wire is so far before the strap that it hangs on


## Fits out a signal: its list of devices, and which of them and which card each detector belongs to.
static func fit(s: SignalSite) -> void:
	s.sees = str(s.d.get("detection", {}).get("kind", "loop"))
	s.sensors.clear()
	for ap: Dictionary in s.approaches:
		if ap.detectors.is_empty() or s.sees in ["loop", "fisheye", "puck"]:
			continue
		var pulses: bool = ap.detectors.any(func(q: Dictionary) -> bool: return q.mode == "pulse")
		var steady: bool = ap.detectors.any(func(q: Dictionary) -> bool: return q.mode != "pulse")
		if s.sees != "radar":
			_add(s, s.sees, ap, 0.62)
			continue
		if steady:
			_add(s, "radar", ap, 0.36)
		if pulses:
			_add(s, "advance", ap, 0.56)
	if s.sees in ["fisheye", "puck"]:
		_add(s, s.sees, {}, 0.0)


static func _add(s: SignalSite, type: String, ap: Dictionary, share: float) -> void:
	var q := {"type": type, "approach": -1, "phase": 0, "pole": -1, "arm": -1, "bad": "", "shift": Vector2.ZERO, "card": mini(8, s.sensors.size() + 1), "name": TYPES[type][0]}
	if ap.is_empty():
		# On the pole that carries most, or the nearest to the middle.
		var best := -1.0
		for pi in s.d.poles.size():
			var p: Dictionary = s.d.poles[pi]
			# By where the old pole stood, where there is a new one: the same corner has it.
			var from: Array = p.old[0] if p.has("old") else p.p
			var worth: float = {"mast": 60.0, "strain": 50.0}.get(p.kind, 0.0) + float(p.get("h", 3.0)) - Vector2(from[0] - s.at.x, from[2] - s.at.z).length() * 0.5
			if best < 0.0 or worth > best:
				best = maxf(0.001, worth)
				q.pole = pi
		var p: Dictionary = s.d.poles[q.pole]
		var foot := Vector3(p.p[0], p.p[1], p.p[2])
		var inward := ((s.at - foot) * Vector3(1, 0, 1)).normalized()
		q.out = inward
		var high: bool = p.kind in ["mast", "strain"]
		if type == "fisheye":
			q.at = foot + inward * (1.75 if high else 0.9) + Vector3(0, 8.7 if high else 5.2, 0)
		else:
			q.at = foot + inward * 0.36 + Vector3(0, 5.4 if high else 3.5, 0)
		s.sensors.append(q)
		return
	q.approach = s.approaches.find(ap)
	q.phase = int(ap.phase)
	q.name = "%s, %s %s" % [TYPES[type][0], ap.street, ap.bound]
	var head := Vector3(ap.heading[0], 0, ap.heading[1])
	q.out = -head
	for pi in s.d.poles.size():
		var p: Dictionary = s.d.poles[pi]
		for ai in p.arms.size():
			var a: Dictionary = p.arms[ai]
			if int(a.phase) == q.phase and (q.arm < 0 or _long(p, a) > _long(s.d.poles[q.pole], s.d.poles[q.pole].arms[q.arm])):
				q.pole = pi
				q.arm = ai
	if q.arm >= 0:
		var p: Dictionary = s.d.poles[q.pole]
		var a: Dictionary = p.arms[q.arm]
		var u := _long(p, a) * share
		var y: float = Hardware.swept_y(u, a.len, a.y) if s.d.style == "ornamental" else a.y
		var from: Array = p.old[0] if p.has("old") else p.p
		q.foot = Vector3(from[0], from[1] + y + 0.07, from[2]) + Vector3(a.dir[0], 0, a.dir[1]) * u
		q.at = q.foot + Vector3(0, {"radar": 0.55, "advance": 0.55}.get(type, 1.45), 0)
	else:
		# No arm faces it: beside its heads on their wire, or on the pole farthest ahead of the cars, near their side of the road.
		var stop := Vector3(ap.stop[0], ap.stop[1], ap.stop[2])
		var best := -1e9
		for pi in s.d.poles.size():
			var p: Dictionary = s.d.poles[pi]
			var from: Array = p.old[0] if p.has("old") else p.p
			var to := Vector3(from[0], stop.y, from[2]) - stop
			var worth: float = to.dot(head) - absf(to.dot(head.cross(Vector3.UP))) * 0.7 + (30.0 if p.kind in ["mast", "strain"] else 0.0)
			if worth > best:
				best = worth
				q.pole = pi
		var p: Dictionary = s.d.poles[q.pole]
		q.at = Vector3(p.p[0], p.p[1] + (6.3 if p.kind in ["mast", "strain"] else 3.4), p.p[2]) - head * 0.42
		var spot := HeadMounts.eye_at(s.d, ap, s.sensors.filter(func(o: Dictionary) -> bool: return o.has("wire")).map(func(o: Dictionary) -> Array: return o.wire))
		if type == "motion" and not spot.is_empty():
			q.wire = spot
			q.at = HeadMounts.on_wire(HeadMounts.wire(s.d, spot[0]), spot[1]) * Vector3(1, 0, 1) + Vector3(0, s.d.p[1] + HeadMounts.HEADS + 0.30, 0) - head * BEFORE
	s.sensors.append(q)


## How far an arm reaches from where the pole of the map stands. A new pole is farther back, and its arm longer by as much.
static func _long(p: Dictionary, a: Dictionary) -> float:
	return p.old[1] if p.has("old") else a.len


## Which device a detector's calls come from, or -1 for a loop.
static func of(s: SignalSite, det: Dictionary) -> int:
	if s.sees == "loop":
		return -1
	if s.sees in ["fisheye", "puck"]:
		return 0
	for i in s.sensors.size():
		var q: Dictionary = s.sensors[i]
		if q.approach == det.approach and (s.sees != "radar" or (q.type == "advance") == (det.mode == "pulse")):
			return i
	return 0


## What comes out of the card for each detector, from what is really in the lane.
static func filter(s: SignalSite) -> void:
	for i in s.ctl.detectors.size():
		var d: Dictionary = s.ctl.detectors[i]
		if d.has("seen"):
			d.on = d.seen
		if i >= s.carded():
			continue
		var card: Dictionary = s.cab.cards[s.card_of(i)]
		if not card.in or card.bad.has("dead"):
			d.on = false
			continue
		if card.bad.has("stuck") or d.get("open_loop", false):
			d.on = true                # an open loop fails to a constant call
			continue
		if d.sensor < 0:
			continue
		if snowed > 0.0 and s.sees in PICTURE and fposmod(s.id * 0.618, 1.0) < snowed:
			d.on = true                # snow on the glass
		match s.sensors[d.sensor].bad:
			"dead", "dirty": d.on = true
			"aim", "zones": d.on = false
		if d.get("flat", false):
			d.on = false


## Fault to mend by hand at the device itself.
static func reachable(bad: String) -> bool:
	return bad in ["dead", "dirty", "aim"]


## Keeps the zones where they are drawn now. True when they lie on the lanes.
static func save_zones(s: SignalSite, i: int) -> bool:
	var q: Dictionary = s.sensors[i]
	var good: bool = (q.shift as Vector2).length() < 0.8
	if q.bad in ["", "zones"]:
		q.bad = "" if good else "zones"
	return good


# ---------------------------------------------------------------- how they look

## Draws one on its pole. `f` has its nose along -Z, toward the traffic; `foot` is where it is held.
static func draw(kit: Dictionary, q: Dictionary, make: int, f: Transform3D, foot: Vector3, key: String) -> void:
	var pipe := "galv" if key == "galv" else "black"
	var type: String = q.type
	match type:
		"bullet", "thermal", "hybrid":
			_riser(kit, pipe, f.origin - Vector3(0, 0.10, 0), foot)
			var c := f * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3.ZERO)
			var body := "white" if type != "thermal" else "alu"
			if type == "bullet" and make != 1:
				Hardware.tube(kit, body, [c * Vector3(0, 0, 0.19), c * Vector3(0, 0, 0.17), c * Vector3(0, 0, -0.20)], [0.048, 0.056, 0.056], 14)
				Hardware.box(kit, body, c * Transform3D(Basis.IDENTITY, Vector3(0, 0.063, -0.05)), Vector3(0.066, 0.004, 0.22))
				for x: float in [-0.063, 0.063]:
					Hardware.box(kit, body, c * Transform3D(Basis.IDENTITY, Vector3(x, 0.040, -0.05)), Vector3(0.003, 0.025, 0.22))
				Hardware.tube(kit, "dark", [c * Vector3(0, 0, -0.199), c * Vector3(0, 0, -0.204)], [0.045, 0.045], 14)
			else:
				Hardware.box(kit, body, c, Vector3(0.062, 0.058, 0.20))
				Hardware.box(kit, body, c * Transform3D(Basis.IDENTITY, Vector3(0, 0.068, -0.03)), Vector3(0.074, 0.004, 0.235))
				Hardware.box(kit, "dark", c * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.202)), Vector3(0.046, 0.042, 0.003))
				if type == "thermal":
					# A small lens of germanium, and fins that lose the heat of the electronics.
					Hardware.tube(kit, "copper", [c * Vector3(0, 0, -0.203), c * Vector3(0, 0, -0.216)], [0.024, 0.022], 14)
					for z: float in [0.02, 0.06, 0.10, 0.14]:
						Hardware.box(kit, body, c * Transform3D(Basis.IDENTITY, Vector3(0, 0, z)), Vector3(0.075, 0.050, 0.004))
			if type == "hybrid":
				# The radar is a flat box under the camera.
				Hardware.box(kit, "white", c * Transform3D(Basis.IDENTITY, Vector3(0, -0.115, -0.08)), Vector3(0.085, 0.042, 0.075))
				Hardware.box(kit, "charcoal", c * Transform3D(Basis.IDENTITY, Vector3(0, -0.115, -0.157)), Vector3(0.076, 0.034, 0.003))
			# The cable leaves behind in a loop, so that rain drips off it before the pipe.
			Hardware.tube(kit, "cable", [c * Vector3(0, -0.02, 0.19), c * Vector3(0.0, -0.05, 0.27), f * Vector3(0.02, -0.26, 0.20), f * Vector3(0.0, -0.24, 0.05), f * Vector3(0, -0.12, 0.01)], [0.007, 0.007, 0.007, 0.007, 0.007], 6)
		"radar", "advance":
			_riser(kit, pipe, f.origin - Vector3(0, 0.02, 0) - f.basis.z * -0.05, foot)
			var c := f * Transform3D(Basis(Vector3.RIGHT, -0.10 if type == "radar" else -0.04), Vector3.ZERO)
			var w := 0.17 if type == "radar" else 0.115
			Hardware.box(kit, "white", c, Vector3(w, 0.135, 0.030))
			Hardware.box(kit, "ivory" if make == 2 else "white", c * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.034)), Vector3(w - 0.014, 0.121, 0.005))
			Hardware.box(kit, "alu", c * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.045)), Vector3(0.045, 0.07, 0.016))
			Hardware.tube(kit, "cable", [c * Vector3(0.05, -0.13, 0.01), c * Vector3(0.05, -0.24, 0.03), f * Vector3(0.01, -0.22, 0.05)], [0.007, 0.007, 0.007], 6)
		"fisheye":
			# A bell at the end of a pipe bent like a cane.
			var p := f.origin
			var back := (foot - p) * Vector3(1, 0, 1)
			var top := p.y + 0.62
			Hardware.tube(kit, pipe, [foot, Vector3(foot.x, top - 0.45, foot.z), Vector3(foot.x, top - 0.12, foot.z) - back * 0.10, Vector3(p.x, top, p.z) + back * 0.55, Vector3(p.x, top - 0.06, p.z) + back * 0.12, Vector3(p.x, top - 0.30, p.z), p + Vector3(0, 0.12, 0)], [0.030, 0.030, 0.030, 0.030, 0.030, 0.030, 0.030], 10)
			for y: float in [0.05, 0.75]:
				Hardware.tube(kit, "alu", [foot + Vector3(0, y, 0), foot + Vector3(0, y + 0.05, 0)], [0.045, 0.045], 10)
			Hardware.tube(kit, "white", [p + Vector3(0, 0.17, 0), p + Vector3(0, 0.13, 0), p + Vector3(0, 0.03, 0), p - Vector3(0, 0.03, 0)], [0.045, 0.085, 0.135, 0.150], 20)
			Hardware.tube(kit, "dark", [p - Vector3(0, 0.03, 0), p - Vector3(0, 0.055, 0), p - Vector3(0, 0.075, 0)], [0.070, 0.060, 0.030], 16)
		"puck":
			Hardware.box(kit, "white", f, Vector3(0.115, 0.155, 0.048))
			Hardware.box(kit, "alu", f * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.085)), Vector3(0.04, 0.10, 0.04))
			for x: float in [-0.07, 0.07]:
				Hardware.tube(kit, "dark", [f * Vector3(x, -0.155, 0), f * Vector3(x, -0.36, 0)], [0.011, 0.009], 8)
		"motion":
			Hardware.tube(kit, pipe, [foot, f.origin + f.basis.z * 0.10], [0.022, 0.022], 8)
			Hardware.tube(kit, "ivory", [f * Vector3(0, 0, 0.13), f * Vector3(0, 0, 0.02), f * Vector3(0, 0, -0.12)], [0.055, 0.075, 0.098], 14)
			Hardware.tube(kit, "charcoal", [f * Vector3(0, 0, -0.119), f * Vector3(0, 0, -0.124)], [0.088, 0.088], 14)


## A pipe up from its clamp on the arm.
static func _riser(kit: Dictionary, key: String, top: Vector3, foot: Vector3) -> void:
	var up := Vector3(top.x, foot.y, top.z)
	Hardware.tube(kit, key, [foot, top] if foot.distance_to(up) < 0.3 else [foot, up, top], [0.024, 0.024] if foot.distance_to(up) < 0.3 else [0.024, 0.024, 0.024], 8)
	if foot.distance_to(up) < 0.3:
		Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, foot + Vector3(0, 0.02, 0)), Vector3(0.05, 0.035, 0.05))
