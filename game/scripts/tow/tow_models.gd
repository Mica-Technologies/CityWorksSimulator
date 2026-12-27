class_name TowModels
extends RefCounted
## The towing company's two trucks and what they carry, built in code at real sizes. Both stand on the same frame, nose
## along -Z, wheels on y = 0: a flatbed whose bed slides back and tilts to the ground, and a wrecker with a boom.
## The bed is a part of its own, its deck at y = 0 and its head at z = 0.

const P := {"cab": "long", "type": "tow", "l": 4.10, "w": 1.16, "top": 2.9, "body": [-0.95, 5.25], "floor": 1.16, "axles": [-3.05, 2.35]}
const LONG := 6.2                    # the bed
const TOOLS := ["broom", "absorbent", "skates", "dolly", "jump", "jack", "can", "kit", "triangle", "spare", "vest", "strap"]
static var _c := {}


static func cab() -> Array[ArrayMesh]:
	return RoadModels.cab()


## What another player's game asks for by its name, or null.
static func named(k: String) -> ArrayMesh:
	match k:
		"flatbed", "wrecker": return frame(k)
		"bed": return bed()
		"hook": return hook()
		"boomtrue", "boomfalse": return boom(k == "boomtrue")
		"bartrue", "barfalse": return bar(k == "bartrue")
		"far_flatbed", "far_wrecker", "far_bed", "far_boom": return far(k.trim_prefix("far_"))
	return tool(k.trim_prefix("t_")) if k.begins_with("t_") and k.trim_prefix("t_") in TOOLS else null


static func _stripes(s: Solid, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	var n := int((x1 - x0) / 0.22)
	for i in n:
		s.span(Vector3(x0 + i * 0.22, y0, z), Vector3(x0 + i * 0.22 + 0.11, y1, z + 0.003), "red", 0.0)
		s.span(Vector3(x0 + i * 0.22 + 0.11, y0, z), Vector3(x0 + i * 0.22 + 0.22, y1, z + 0.003), "decal", 0.0)


## The frame behind the cab, with its lockers, mudguards and the rail the bed runs on.
static func frame(kind: String) -> ArrayMesh:
	if _c.has(kind):
		return _c[kind]
	var s := Solid.new()
	RoadModels.under(s, P.axles[1], 4.35, -0.75)
	for e: float in [-1.0, 1.0]:
		var arc := []
		for i in 11:
			var a := lerpf(0.25, PI - 0.25, i / 10.0)
			arc.append(Vector2(2.35 + cos(a) * 0.63, 0.40 + sin(a) * 0.60))
		s.sheet(arc, minf(e * 0.62, e * 1.13), maxf(e * 0.62, e * 1.13), 0.012, "black")
		# Lockers, open to the side.
		var z0 := -0.72 if e > 0.0 else 0.10
		var n := 5 if e > 0.0 else 3
		var step := 0.47 if e > 0.0 else 0.53
		s.span(Vector3(minf(e * 0.60, e * 1.14), 0.42, z0), Vector3(maxf(e * 0.60, e * 1.14), 0.45, z0 + n * step), "red", 0.006)
		s.span(Vector3(minf(e * 0.60, e * 1.14), 0.96, z0), Vector3(maxf(e * 0.60, e * 1.14), 0.99, z0 + n * step), "red", 0.006)
		s.span(Vector3(minf(e * 0.60, e * 0.62), 0.42, z0), Vector3(maxf(e * 0.60, e * 0.62), 0.99, z0 + n * step), "red", 0.0)
		for i in n + 1:
			s.span(Vector3(minf(e * 0.60, e * 1.14), 0.42, z0 + i * step - 0.012), Vector3(maxf(e * 0.60, e * 1.14), 0.99, z0 + i * step + 0.012), "red", 0.004)
		# The box the levers stand in.
		s.span(Vector3(minf(e * 0.60, e * 1.12), 0.66, 2.98), Vector3(maxf(e * 0.60, e * 1.12), 0.98, 3.74), "trim", 0.015)
	s.span(Vector3(-1.10, 0.60, 4.28), Vector3(1.10, 0.82, 4.36), "black", 0.015)
	_stripes(s, -1.10, 1.0, 0.74, 0.80, 4.362)
	# The sleeve the wheel-lift slides in.
	s.span(Vector3(-0.13, 0.36, 2.9), Vector3(0.13, 0.60, 4.40), "frame", 0.012)
	if kind == "flatbed":
		for x: float in [-0.43, 0.43]:
			s.span(Vector3(x - 0.05, 1.05, -0.80), Vector3(x + 0.05, 1.075, 4.35), "worn", 0.0)
	else:
		# A wrecker's body: high sides with doors, and the mast of the boom between them.
		s.span(Vector3(-1.16, 1.02, -0.95), Vector3(1.16, 1.09, 4.30), "worn", 0.01)
		for e: float in [-1.0, 1.0]:
			s.span(Vector3(minf(e * 0.70, e * 1.16), 1.09, -0.92), Vector3(maxf(e * 0.70, e * 1.16), 1.78, 3.70), "red", 0.03)
			for i in 4:
				s.span(Vector3(e * 1.16, 1.16, -0.82 + i * 1.12), Vector3(e * 1.168, 1.70, 0.18 + i * 1.12), "red", 0.004)
				s.box(Vector3(e * 1.175, 1.60, -0.32 + i * 1.12), Vector3(0.008, 0.02, 0.06), "chrome", 0.006)
		s.span(Vector3(-0.34, 1.09, -0.1), Vector3(0.34, 1.65, 0.9), "frame", 0.02)
		s.rod(Vector3(-0.42, 1.55, 0.45), Vector3(0.42, 1.55, 0.45), 0.07, "steel", 16)
		s.rod(Vector3(-0.26, 1.80, 0.15), Vector3(0.26, 1.80, 0.15), 0.12, "worn", 20)
	_c[kind] = s.mesh()
	return _c[kind]


## From far away, a few plain shapes: either truck, and what moves on it, "bed" or "boom".
static func far(what: String) -> ArrayMesh:
	var k := "far_" + what
	if _c.has(k):
		return _c[k]
	var s := Solid.new()
	match what:
		"bed":
			s.span(Vector3(-1.23, -0.12, 0.0), Vector3(1.23, 0.0, LONG), "red", 0.0)
			s.span(Vector3(-1.16, 0.0, 0.05), Vector3(1.16, 0.006, LONG - 0.02), "worn", 0.0)
			s.span(Vector3(-1.17, 0.0, 0.0), Vector3(1.17, 0.26, 0.05), "red", 0.0)
			for x: float in [-1.10, -0.40, 0.40, 1.10]:
				s.span(Vector3(x - 0.03, 0.26, 0.0), Vector3(x + 0.03, 1.08, 0.05), "red", 0.0)
			for y: float in [0.62, 1.08]:
				s.span(Vector3(-1.13, y, 0.0), Vector3(1.13, y + 0.05, 0.05), "red", 0.0)
			s.span(Vector3(-0.27, 0.02, 0.10), Vector3(0.52, 0.32, 0.38), "frame", 0.0)
		"boom":
			s.span(Vector3(-0.12, -0.13, -0.15), Vector3(0.12, 0.13, 2.95), "red", 0.0)
			s.span(Vector3(-0.09, -0.10, 2.95), Vector3(0.09, 0.10, 3.36), "white", 0.0)
		_:
			DutyCab.far(s, P.axles[1], 0.0)
			s.span(Vector3(-0.47, 0.80, -1.2), Vector3(0.47, 1.04, 4.30), "frame", 0.0)
			s.span(Vector3(-1.10, 0.60, 4.28), Vector3(1.10, 0.82, 4.36), "black", 0.0)
			s.span(Vector3(-0.72, 2.66, -1.68), Vector3(0.72, 2.84, -1.42), "#7a3204:0.4", 0.0)
			s.span(Vector3(-1.0, 0.36, 4.36), Vector3(1.0, 0.47, 4.50), "frame", 0.0)
			for e: float in [-1.0, 1.0]:
				var z := Vector2(-0.72, 1.63) if e > 0.0 else Vector2(0.10, 1.69)
				s.span(Vector3(minf(e * 0.60, e * 1.14), 0.42, z.x), Vector3(maxf(e * 0.60, e * 1.14), 0.99, z.y), "red", 0.0)
				s.span(Vector3(minf(e * 0.60, e * 1.12), 0.66, 2.98), Vector3(maxf(e * 0.60, e * 1.12), 0.98, 3.74), "trim", 0.0)
				s.span(Vector3(minf(e * 0.62, e * 1.13), 0.99, 1.80), Vector3(maxf(e * 0.62, e * 1.13), 1.02, 2.90), "black", 0.0)
				if what == "wrecker":
					s.span(Vector3(minf(e * 0.70, e * 1.16), 1.09, -0.92), Vector3(maxf(e * 0.70, e * 1.16), 1.78, 3.70), "red", 0.0)
			if what == "wrecker":
				s.span(Vector3(-1.16, 1.02, -0.95), Vector3(1.16, 1.09, 4.30), "worn", 0.0)
				s.span(Vector3(-0.34, 1.09, -0.1), Vector3(0.34, 1.65, 0.9), "frame", 0.0)
	_c[k] = s.mesh()
	return _c[k]


## The sliding bed: a steel deck with rails, stake pockets, a headboard and the winch at its head.
static func bed() -> ArrayMesh:
	if _c.has("bed"):
		return _c.bed
	var s := Solid.new()
	s.span(Vector3(-1.17, -0.055, 0.0), Vector3(1.17, 0.0, LONG - 0.35), "worn", 0.004)
	# The tail is a wedge, so that a tire can climb it.
	s.plate(PackedVector2Array([Vector2(LONG - 0.36, 0.0), Vector2(LONG, 0.0), Vector2(LONG, -0.018), Vector2(LONG - 0.36, -0.075)]), -1.17, 1.17, "worn")
	for i in 11:
		s.span(Vector3(-1.10, 0.0, 0.55 + i * 0.52), Vector3(1.10, 0.006, 0.57 + i * 0.52), "steel", 0.0)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * 1.17, e * 1.23), -0.13, 0.0), Vector3(maxf(e * 1.17, e * 1.23), 0.045, LONG - 0.10), "red", 0.012)
		s.span(Vector3(e * 0.36 - 0.05, -0.085, 0.10), Vector3(e * 0.36 + 0.05, -0.055, LONG - 0.5), "frame", 0.0)
		for i in 6:
			s.span(Vector3(e * 1.235 - 0.012, -0.05, 0.5 + i * 0.95), Vector3(e * 1.235 + 0.012, 0.03, 0.62 + i * 0.95), "black", 0.0)
		for i in 5:
			s.box(Vector3(e * 1.242, -0.095, 0.95 + i * 1.05), Vector3(0.004, 0.018, 0.045), "#c25a06:0.25", 0.004)
	# Headboard.
	s.span(Vector3(-1.17, 0.0, 0.0), Vector3(1.17, 0.26, 0.05), "red", 0.01)
	for x: float in [-1.10, -0.40, 0.40, 1.10]:
		s.span(Vector3(x - 0.03, 0.24, 0.0), Vector3(x + 0.03, 1.10, 0.05), "red", 0.008)
	for y: float in [0.62, 1.08]:
		s.span(Vector3(-1.13, y, 0.0), Vector3(1.13, y + 0.05, 0.05), "red", 0.008)
	# The winch, with its rope on the drum.
	s.rod(Vector3(-0.24, 0.17, 0.24), Vector3(0.24, 0.17, 0.24), 0.085, "steel", 22)
	for x: float in [-0.26, 0.26]:
		s.rod(Vector3(x - 0.012, 0.17, 0.24), Vector3(x + 0.012, 0.17, 0.24), 0.15, "frame", 22)
	s.span(Vector3(0.27, 0.05, 0.13), Vector3(0.52, 0.29, 0.35), "frame", 0.03)
	s.rod(Vector3(-0.30, 0.17, 0.24), Vector3(-0.42, 0.17, 0.24), 0.05, "red", 14)
	s.rod(Vector3(-1.0, -0.02, LONG - 0.02), Vector3(1.0, -0.02, LONG - 0.02), 0.022, "steel", 12)
	_stripes(s, -1.1, 1.0, -0.10, -0.045, LONG - 0.02)
	_c.bed = s.mesh()
	return _c.bed


## The boom, along +Z from its hinge, and the part that slides out of it.
static func boom(inner: bool) -> ArrayMesh:
	var k := "boom%s" % inner
	if not _c.has(k):
		var s := Solid.new()
		if inner:
			s.span(Vector3(-0.085, -0.095, 0.2), Vector3(0.085, 0.095, 3.25), "white", 0.012)
			s.rod(Vector3(-0.10, 0.03, 3.25), Vector3(0.10, 0.03, 3.25), 0.10, "steel", 20)
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(e * 0.11 - 0.012, -0.10, 3.05), Vector3(e * 0.11 + 0.012, 0.13, 3.38), "red", 0.01)
		else:
			s.span(Vector3(-0.12, -0.13, -0.15), Vector3(0.12, 0.13, 2.95), "red", 0.015)
			s.rod(Vector3(0, -0.16, 0.9), Vector3(0, -0.30, 0.9), 0.05, "frame", 12)
		_c[k] = s.mesh()
	return _c[k]


## The wheel-lift's bar across, with the two arms that go round the tires.
static func bar(arms: bool) -> ArrayMesh:
	var k := "bar%s" % arms
	if not _c.has(k):
		var s := Solid.new()
		if arms:
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(e * 0.78 - 0.14, -0.045, 0.30), Vector3(e * 0.78 + 0.14, 0.045, 0.38), "yellow", 0.012)
				s.span(Vector3(e * 0.96 - 0.03, -0.045, -0.05), Vector3(e * 0.96 + 0.03, 0.045, 0.38), "yellow", 0.012)
		else:
			s.span(Vector3(-1.0, -0.055, -0.40), Vector3(1.0, 0.055, -0.28), "frame", 0.012)
			s.span(Vector3(-0.09, -0.06, -2.6), Vector3(0.09, 0.06, -0.30), "worn", 0.01)
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(e * 0.78 - 0.14, -0.045, -0.40), Vector3(e * 0.78 + 0.14, 0.07, -0.30), "yellow", 0.012)
		_c[k] = s.mesh()
	return _c[k]


static func hook() -> ArrayMesh:
	if not _c.has("hook"):
		var s := Solid.new()
		var pts := [Vector3(0, 0, 0.10), Vector3(0, 0, 0.03)]
		for i in 9:
			var a := lerpf(PI / 2.0, -PI * 0.85, i / 8.0)
			pts.append(Vector3(0, -0.045 + sin(a) * 0.045, -0.035 + cos(a) * 0.045 - 0.01))
		s.tube(pts, 0.013, "red", 10)
		s.rod(Vector3(0, 0, 0.09), Vector3(0, 0, 0.18), 0.018, "steel", 10)
		# The bridle: two short chains to either side.
		for e: float in [-1.0, 1.0]:
			s.tube([Vector3(0, -0.05, -0.05), Vector3(e * 0.16, -0.08, -0.12), Vector3(e * 0.34, -0.03, -0.20)], 0.009, "steel", 6)
		_c.hook = s.mesh()
	return _c.hook


## A tool as it is held or stands in its locker: long ones along -Z.
static func tool(name_: String) -> ArrayMesh:
	var k := "t_" + name_
	if _c.has(k):
		return _c[k]
	var s := Solid.new()
	match name_:
		"broom":
			s.rod(Vector3(0, 0.05, -0.62), Vector3(0, 0.0, 0.75), 0.014, "tan", 10)
			s.box(Vector3(0, 0.02, -0.66), Vector3(0.24, 0.022, 0.035), "red", 0.01)
			for i in 12:
				s.span(Vector3(-0.23 + i * 0.039, -0.07, -0.695), Vector3(-0.205 + i * 0.039, 0.0, -0.625), "black", 0.0)
		"absorbent":
			s.box(Vector3(0, 0.17, 0), Vector3(0.14, 0.17, 0.08), "white", 0.04, 3)
			s.span(Vector3(-0.11, 0.10, -0.083), Vector3(0.11, 0.24, -0.080), "blue", 0.0)
		"skates":
			for i in 2:
				s.span(Vector3(-0.13, 0.02 + i * 0.09, -0.21), Vector3(0.13, 0.05 + i * 0.09, 0.21), "yellow", 0.012)
				for z: float in [-0.20, 0.15]:
					s.span(Vector3(-0.13, 0.05 + i * 0.09, z), Vector3(0.13, 0.085 + i * 0.09, z + 0.05), "yellow", 0.012)
		"dolly":
			for e: float in [-1.0, 1.0]:
				s.rod(Vector3(-0.24, 0.12, e * 0.17), Vector3(0.24, 0.12, e * 0.17), 0.022, "steel", 10)
				for z: float in [-0.17, 0.17]:
					s.rod(Vector3(e * 0.26 - 0.03, 0.10, z), Vector3(e * 0.26 + 0.03, 0.10, z), 0.10, "rubber", 18)
		"jump":
			s.box(Vector3(0, 0.14, 0), Vector3(0.15, 0.13, 0.09), "red", 0.03, 2)
			s.tube([Vector3(-0.09, 0.26, 0), Vector3(-0.07, 0.33, 0), Vector3(0.07, 0.33, 0), Vector3(0.09, 0.26, 0)], 0.014, "black", 8)
			s.box(Vector3(0.05, 0.17, -0.093), Vector3(0.045, 0.03, 0.004), "screen", 0.0)
			for e: float in [-1.0, 1.0]:
				s.tube([Vector3(e * 0.14, 0.08, 0), Vector3(e * 0.20, 0.03, -0.06), Vector3(e * 0.17, 0.12, -0.10)], 0.009, "red" if e > 0.0 else "black", 8)
		"jack":
			s.box(Vector3(0, 0.07, 0), Vector3(0.11, 0.05, 0.22), "red", 0.02)
			for e: float in [-1.0, 1.0]:
				s.rod(Vector3(e * 0.12 - 0.015, 0.05, -0.16), Vector3(e * 0.12 + 0.015, 0.05, -0.16), 0.045, "frame", 16)
			s.rod(Vector3(0, 0.12, -0.12), Vector3(0, 0.16, -0.12), 0.045, "steel", 14)
			s.rod(Vector3(0, 0.10, 0.18), Vector3(0, 0.42, 0.24), 0.014, "steel", 8)
			s.box(Vector3(0.0, 0.17, 0.05), Vector3(0.035, 0.05, 0.09), "yellow", 0.015)
		"can":
			s.box(Vector3(0, 0.17, 0), Vector3(0.09, 0.16, 0.13), "red", 0.03, 2)
			s.tube([Vector3(0, 0.33, -0.07), Vector3(0, 0.38, -0.12), Vector3(0, 0.36, -0.24)], 0.018, "yellow", 10)
			s.span(Vector3(-0.015, 0.33, -0.04), Vector3(0.015, 0.38, 0.10), "red", 0.01)
		"kit":
			s.box(Vector3(0, 0.05, 0), Vector3(0.12, 0.05, 0.17), "black", 0.02, 2)
			s.rod(Vector3(0.07, 0.11, 0.18), Vector3(0.07, 0.11, -0.62), 0.005, "steel", 6)
			s.box(Vector3(-0.05, 0.12, -0.04), Vector3(0.05, 0.02, 0.07), "blue", 0.012)
		"triangle":
			var q := [Vector3(-0.21, 0.04, 0), Vector3(0.21, 0.04, 0), Vector3(0, 0.42, 0)]
			for i in 3:
				s.rod(q[i], q[(i + 1) % 3], 0.022, "#ee2a10:0.3:0:0.2", 8)
			s.span(Vector3(-0.17, 0.0, -0.10), Vector3(0.17, 0.025, 0.10), "black", 0.01)
		"spare":
			s.turned(Vector3(0, 0.34, 0), Vector3.RIGHT, [Vector2(0.20, -0.09), Vector2(0.32, -0.10), Vector2(0.335, -0.07), Vector2(0.335, 0.07), Vector2(0.32, 0.10), Vector2(0.20, 0.09)], "rubber", 32)
			s.turned(Vector3(0, 0.34, 0), Vector3.RIGHT, [Vector2(0.20, -0.02), Vector2(0.12, 0.03), Vector2(0.0, 0.03)], "rim", 28)
			s.turned(Vector3(0, 0.34, 0), Vector3.LEFT, [Vector2(0.20, 0.02), Vector2(0.0, -0.01)], "rim", 28)
		"vest":
			s.span(Vector3(-0.015, 0.0, -0.17), Vector3(0.015, 0.55, 0.17), "#c8e60a:0.7", 0.012)
			for z: float in [-0.10, 0.10]:
				s.span(Vector3(-0.018, 0.0, z - 0.02), Vector3(0.018, 0.55, z + 0.02), "#e8e8e8:0.3", 0.0)
		"strap":
			s.span(Vector3(-0.025, 0.0, -0.05), Vector3(0.025, 0.02, 0.05), "yellow", 0.004)
	_c[k] = s.mesh()
	return _c[k]
