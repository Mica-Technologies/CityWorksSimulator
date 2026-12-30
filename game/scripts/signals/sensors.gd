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
const PANEL := {"radar": 0.165, "advance": 0.125}     # half as wide as a radar is, and half as high
const BEHIND := 0.125               # and the pipe that holds it is so far behind its middle
const BELOW := 0.47                 # a radar on a wire hangs so far under it


## What sees the cars there, in a sentence.
static func seen_by(s: SignalSite) -> String:
	if s.sensors.is_empty():
		return SEES[s.sees]
	return (SEES[s.sees] as String).replace("on the arm", "on the wire" if s.sensors[0].has("wire") else "on the arm" if s.sensors[0].arm >= 0 else "on the pole")


## After a save has been laid over a signal: each device is where it is now, and has wrong with it what was wrong then.
static func tidy(s: SignalSite) -> void:
	var was := s.sensors.map(func(q: Dictionary) -> Array: return [q.get("type"), q.get("approach"), q.get("bad"), q.get("shift")])
	fit(s)
	for i in mini(was.size(), s.sensors.size()):
		var q: Dictionary = s.sensors[i]
		if was[i][0] == q.type and was[i][1] == q.approach:
			if was[i][2] is String:
				q.bad = was[i][2]
			if was[i][3] is Vector2:
				q.shift = was[i][3]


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
		if type == "advance" and int(s.d.detection.make) == 1 and p.get("lum", false) and s.d.style != "ornamental":
			# This make goes on the pole itself, over the arm, where that goes on up to a street light.
			q.erase("foot")
			q.at = Vector3(p.p[0], p.p[1] + a.y + 1.15, p.p[2]) - head * 0.42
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
		# Radar does not mind that the wire moves. A camera does, so it goes on one of the poles.
		if type in ["motion", "radar", "advance"] and not spot.is_empty():
			q.wire = spot
			var on := HeadMounts.on_wire(HeadMounts.wire(s.d, spot[0]), spot[1])
			q.at = on * Vector3(1, 0, 1) + Vector3(0, s.d.p[1] + HeadMounts.HEADS + 0.30, 0) - head * BEFORE if type == "motion" else on - Vector3(0, BELOW, 0) - head * BEHIND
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
			_radar(kit, type, make, f, foot, pipe, "arm" if q.has("foot") else "wire" if q.has("wire") else "pole")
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


## A radar: a flat, nearly square panel with round corners, in two halves that are clipped together all round. On its back is a yoke
## that turns on the pipe or tube it is held by, and its cable leaves from below in a loop. `on`: "arm" for a pipe up from its clamp there,
## "wire" for one that comes down (what draws the wire has that), "pole" for a tube from a bracket with two bands.
static func _radar(kit: Dictionary, type: String, make: int, f: Transform3D, foot: Vector3, pipe: String, on: String) -> void:
	var w: float = PANEL[type]
	var body := "ivory" if make == 2 else "white"
	var c := f * Transform3D(Basis(Vector3.RIGHT, -0.10 if type == "radar" else -0.04), Vector3.ZERO)
	# From its back to its face, which is toward -Z.
	var rings := [[w - 0.045, w - 0.045, 0.030, 0.036], [w - 0.022, w - 0.022, 0.045, 0.026], [w - 0.014, w - 0.014, 0.050, 0.006], [w, w, 0.058, 0.005], [w, w, 0.058, -0.005], [w - 0.012, w - 0.012, 0.050, -0.006], [w - 0.018, w - 0.018, 0.046, -0.020], [w - 0.036, w - 0.036, 0.034, -0.027]]
	Hardware._shell(kit, body + "+", c, rings, 4, true)
	var face := Hardware._plate_ring(c, Vector2(w - 0.036, w - 0.036), 0.034, -0.027, 4)
	for i in range(1, face.size() - 1):
		Hardware._quad(kit, body + "+", face[0], face[i], face[i + 1], face[0], -1, 0.0)
	Hardware.box(kit, body + "-", c, Vector3(w - 0.006, w - 0.006, 0.027))
	# The clips of the seam.
	for i in 4:
		var side := Basis(Vector3.BACK, TAU * i / 4.0)
		for x: float in [-0.55, 0.0, 0.55]:
			Hardware.box(kit, "alu+", c * Transform3D(side, side * Vector3(x * w, w, 0)), Vector3(0.007, 0.004, 0.009))
	# The yoke: a plate on the back, two cheeks with a bolt through them, and a block round the pipe.
	var hold := f * Vector3(0, 0, BEHIND)
	Hardware.box(kit, "alu", c * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.040)), Vector3(0.062, 0.062, 0.005))
	for x: float in [-0.034, 0.034]:
		Hardware.box(kit, "alu", f * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0.082)), Vector3(0.0035, 0.034, 0.046))
		for y: float in [-0.048, 0.048]:
			Hardware.box(kit, "galv+", c * Transform3D(Basis.IDENTITY, Vector3(x * 1.35, y, 0.047)), Vector3(0.006, 0.006, 0.004))
	Hardware.box(kit, "alu", Transform3D(f.basis, hold), Vector3(0.031, 0.036, 0.031))
	Hardware.tube(kit, "galv+", [f * Vector3(-0.047, 0.012, 0.092), f * Vector3(0.047, 0.012, 0.092)], [0.007, 0.007], 6)
	# The plug under it, and the loop that the rain drips from.
	var out := c * Vector3(0.05, -w + 0.030, 0.030)
	Hardware.tube(kit, "dark", [out, c * Vector3(0.05, -w - 0.045, 0.034)], [0.014, 0.011], 8)
	var start := c * Vector3(0.05, -w - 0.04, 0.034)
	var end := foot - Vector3(0, 0.12, 0) if on == "pole" else hold + f.basis.x * 0.024 - Vector3(0, w * 0.45, 0)
	var sag := minf(start.y, end.y) - 0.19
	var loop: Array = []
	var thick: Array = []
	for i in 9:
		var t := i / 8.0
		loop.append(start.bezier_interpolate(Vector3(start.x, sag, start.z) + f.basis.x * 0.20, Vector3(end.x, sag, end.z) - f.basis.x * 0.16, end, t))
		thick.append(0.006)
	Hardware.tube(kit, "cable", loop, thick, 5)
	match on:
		"arm":
			_riser(kit, pipe, hold + Vector3(0, 0.06, 0), foot)
		"pole":
			# `foot` is on the skin of the pole, whose middle is the middle of everything here.
			var far := foot * Vector3(1, 0, 1)
			var away := far.normalized()
			var level := Basis.looking_at(-away, Vector3.UP)
			Hardware.box(kit, "alu", Transform3D(level, foot + away * 0.012), Vector3(0.038, 0.105, 0.014))
			Hardware.tube(kit, "alu", [foot, foot + away * 0.05, hold], [0.026, 0.026, 0.026], 10)
			for y: float in [-0.075, 0.075]:
				Hardware.band(kit, "alu", foot.y + y, far.length())
			# A box for its plug a quarter of the way round, with what is left of the cable coiled up under it.
			var by := away.rotated(Vector3.UP, 1.25)
			var box := by * (far.length() + 0.040) + Vector3(0, foot.y - 0.22, 0)
			var flat := Basis.looking_at(-by, Vector3.UP)
			Hardware.box(kit, "galv", Transform3D(flat, box), Vector3(0.055, 0.075, 0.038))
			Hardware.band(kit, "alu", box.y, far.length())
			var coil: Array = [end]
			var thin: Array = [0.006]
			for i in 11:
				var turn := TAU * i / 10.0
				coil.append(by * (far.length() + 0.014) + flat.x * 0.085 * sin(turn) + Vector3(0, box.y - 0.075 - 0.13 + 0.12 * cos(turn), 0))
				thin.append(0.006)
			Hardware.tube(kit, "cable", coil, thin, 5)
