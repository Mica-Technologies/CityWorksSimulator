class_name RoadModels
extends RefCounted
## The road crew's truck and its tools, built in code at real sizes. The truck is a two-axle patch truck: a cab and a
## frame like the old packer's, tool lockers on the kerb side, the walk-behind machines on the deck and an insulated box of
## hot asphalt at the back, with an arrow board over it. Tools face -Z, their handles towards +Z.

const P := {"cab": "long", "type": "road", "l": 4.10, "w": 1.16, "top": 2.9, "body": [-0.95, 3.10], "floor": 1.08, "axles": [-3.05, 1.45]}
const HOT := Vector3(0, 0.98, 3.42)          # where the shovel goes, at the chute
static var _c := {}


static func cab() -> Array[ArrayMesh]:
	return DutyCab.cab(true)


## The lamps of that cab by what lights them, one mesh each for all trucks.
static func cab_lamps() -> Dictionary:
	if not _c.has("cab_lamps"):
		var out := {}
		var made := DutyCab.lamps()
		for q: Array in [["head", "head"], ["turnl", "left"], ["turnr", "right"], ["marker", "amber"]]:
			out[q[1]] = (made[q[0]] as Solid).mesh()
		_c.cab_lamps = out
	return _c.cab_lamps


static func lamp_mat(group: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = TrashRig.LAMP[group][1]
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = TrashRig.LAMP[group][0]
	m.emission_energy_multiplier = 0.0
	return m


## Puts them on a truck, whose materials by group are `mats`. `head`: the group its headlamps go by, for one that drives
## by other lamps.
static func light_up(on: Node3D, mats: Dictionary, head := "head") -> Dictionary:
	var out := {}
	for group: String in cab_lamps():
		var k := head if group == "head" else group
		if not mats.has(k):
			mats[k] = lamp_mat(group)
		var mi := MeshInstance3D.new()
		mi.mesh = cab_lamps()[group]
		mi.material_override = mats[k]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(mi)
		out[k] = mi
	return out


## The lamps on the body of a road truck, one mesh for all that burn together.
static func body_lamps() -> Dictionary:
	if not _c.has("body_lamps"):
		var by := {}
		var put := func(group: String, at: Vector3, o: Vector3, r: float) -> void:
			if not by.has(group):
				by[group] = Solid.new()
			(by[group] as Solid).turned(at, o, [Vector2(r, 0.0), Vector2(r * 0.96, 0.012), Vector2(r * 0.6, 0.022), Vector2(0.0, 0.026)], "white", 20)
		for e: float in [-1.0, 1.0]:
			put.call("brake", Vector3(e * 1.02, 0.72, 3.10), Vector3.BACK, 0.055)
			put.call("left" if e < 0.0 else "right", Vector3(e * 0.88, 0.72, 3.10), Vector3.BACK, 0.055)
			put.call("back", Vector3(e * 0.74, 0.72, 3.10), Vector3.BACK, 0.055)
			put.call("tail", Vector3(e * 0.60, 0.72, 3.10), Vector3.BACK, 0.055)
			put.call("amber", Vector3(e * 1.165, 1.02, -0.8), Vector3.RIGHT * e, 0.03)
			put.call("tail", Vector3(e * 1.165, 1.02, 2.8), Vector3.RIGHT * e, 0.03)
		by.beacon = Solid.new()
		for e: float in [-1.0, 1.0]:
			by.beacon.turned(Vector3(e * 0.95, 2.42, -0.99), Vector3.UP, [Vector2(0.075, 0.0), Vector2(0.075, 0.02), Vector2(0.068, 0.025), Vector2(0.066, 0.12), Vector2(0.045, 0.145), Vector2(0.0, 0.15)], "white", 22)
		var out := {}
		for group: String in by:
			out[group] = (by[group] as Solid).mesh()
		_c.body_lamps = out
	return _c.body_lamps


## The bulbs of the arrow board, one mesh for all that burn in the same signs: [mesh, those signs, whether at a corner].
static func bulbs() -> Array:
	if not _c.has("bulbs"):
		var by := {}
		for q: Array in lamps():
			var corner: bool = absf(q[0].y - 0.53) > 0.3
			var k := ",".join(q[1]) + ("+" if corner else "")
			if not by.has(k):
				by[k] = [Solid.new(), q[1], corner]
			(by[k][0] as Solid).turned(Vector3(q[0].x, q[0].y, 0), Vector3.BACK, [Vector2(0.062, 0.0), Vector2(0.058, 0.018), Vector2(0.035, 0.030), Vector2(0.0, 0.034)], "white", 18)
		var out := []
		for k: String in by:
			out.append([(by[k][0] as Solid).mesh(), by[k][1], by[k][2]])
		_c.bulbs = out
	return _c.bulbs


## The whole truck as it looks from far away, under a thousand triangles: "road" or "zone". Its lamps and what hangs
## behind a zone truck are not in it.
static func far(kind: String) -> ArrayMesh:
	var name_ := "far_" + kind
	if _c.has(name_):
		return _c[name_]
	var s := Solid.new()
	DutyCab.far(s, P.axles[1], 1.0)
	var w := 1.16
	s.span(Vector3(-w, 0.94, -0.98), Vector3(w, 1.09, 3.08), "orange", 0.0)
	s.span(Vector3(-w, 1.09, -1.02), Vector3(w, 2.05, -0.96), "orange", 0.0)
	s.span(Vector3(-w, 2.37, -1.02), Vector3(w, 2.42, -0.96), "steel", 0.0)
	s.span(Vector3(-w, 0.62, 3.02), Vector3(w, 0.92, 3.10), "black", 0.0)
	s.span(Vector3(0.58, 0.46, -1.31), Vector3(1.13, 1.0, -0.20), "worn", 0.0)
	s.span(Vector3(-1.13, 0.50, -1.31), Vector3(-0.60, 0.98, -0.65), "trim", 0.0)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * 0.62, e * 1.13), 0.96, 0.92), Vector3(maxf(e * 0.62, e * 1.13), 1.0, 1.98), "black", 0.0)
	if kind == "road":
		s.span(Vector3(0.62, 1.09, -0.94), Vector3(w, 2.36, 1.30), "#6d6d69:0.6", 0.0)
		s.span(Vector3(0.60, 2.33, -0.96), Vector3(w + 0.03, 2.37, 1.34), "white", 0.0)
		s.span(Vector3(-0.92, 1.12, 1.90), Vector3(0.92, 2.14, 3.02), "orange", 0.0)
		s.rod(Vector3(-1.02, 1.48, 2.55), Vector3(-1.02, 2.52, 2.55), 0.045, "worn", 6)
		s.span(Vector3(-0.75, 1.09, -0.75), Vector3(0.42, 1.72, 1.10), "#7a5a1c:0.6", 0.0)
		s.span(Vector3(-1.02, 1.09, 1.43), Vector3(-0.78, 2.0, 1.67), "#e8500a:0.5", 0.0)
	else:
		s.span(Vector3(0.66, 1.13, -0.88), Vector3(1.0, 1.98, 2.98), "#d8620e:0.6", 0.0)
		for z: float in [-0.28, 0.28]:
			s.turned(Vector3(-0.80, 1.09, z), Vector3.UP, [Vector2(0.16, 0.0), Vector2(0.10, 0.75), Vector2(0.0, 0.76)], "#e8500a:0.5", 8, true)
		for z: float in [1.02, 1.68]:
			s.turned(Vector3(-0.80, 1.09, z), Vector3.UP, [Vector2(0.29, 0.0), Vector2(0.24, 1.15), Vector2(0.0, 1.16)], "#e8500a:0.5", 8, true)
	s.span(Vector3(-1.10, 2.32, 2.95), Vector3(1.10, 3.38, 3.0), "black", 0.0)
	for x: float in [-0.75, 0.75]:
		s.span(Vector3(x - 0.03, 1.54, 2.91), Vector3(x + 0.03, 2.32, 2.95), "steel", 0.0)
	_c[name_] = s.mesh()
	return _c[name_]


## What another player's game makes for itself: the parts of the cab, by their names.
static func names() -> Dictionary:
	var out := {}
	for i in 3:
		out[cab()[i]] = "cab%d" % i
	for k: String in cab_lamps():
		out[cab_lamps()[k]] = k
	for k: String in body_lamps():
		out[body_lamps()[k]] = "on_" + k
	for i in bulbs().size():
		out[bulbs()[i][0]] = "bulb%d" % i
	for k: String in ["road", "zone"]:
		out[far(k)] = "far_" + k
	return out


static func named(k: String) -> ArrayMesh:
	for m: ArrayMesh in names():
		if names()[m] == k:
			return m
	return null


## What is under a truck on this cab: the frame, and behind its steps a tank on the curb side and the batteries on the
## other. `end`: how far back there is room for those. A truck that has its own there gives none.
static func under(s: Solid, rear: float, back: float, end := -INF) -> void:
	DutyCab.frame(s, rear, back)
	var z := -1.31
	if end < z:
		return
	s.rod(Vector3(0.86, 0.74, z), Vector3(0.86, 0.74, end), 0.29, "worn", 28)
	for x: float in [z + 0.10, end - 0.10]:
		s.turned(Vector3(0.86, 0.74, x), Vector3.BACK, [Vector2(0.293, -0.03), Vector2(0.297, -0.03), Vector2(0.297, 0.03), Vector2(0.293, 0.03)], "frame", 28)
	s.span(Vector3(-1.13, 0.50, z), Vector3(-0.60, 0.98, minf(end, z + 0.66)), "trim", 0.025)
	for y: float in [0.60, 0.78]:
		s.span(Vector3(-1.136, y, z + 0.05), Vector3(-1.128, y + 0.012, minf(end, z + 0.66) - 0.05), "steel", 0.0)


static func bed() -> ArrayMesh:
	if _c.has("bed"):
		return _c.bed
	var s := Solid.new()
	under(s, P.axles[1], 3.05, -0.20)
	var w := 1.16
	s.span(Vector3(-w, 1.02, -0.98), Vector3(w, 1.09, 1.86), "worn", 0.01)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * w, e * (w - 0.05)), 0.94, -0.98), Vector3(maxf(e * w, e * (w - 0.05)), 1.09, 3.08), "orange", 0.01)
		# Mudguards over the drive wheels.
		var arc := []
		for i in 11:
			var a := lerpf(0.25, PI - 0.25, i / 10.0)
			arc.append(Vector2(1.45 + cos(a) * 0.63, 0.40 + sin(a) * 0.60))
		s.sheet(arc, minf(e * 0.62, e * 1.13), maxf(e * 0.62, e * 1.13), 0.012, "black")
	# Headboard, with its rail.
	s.span(Vector3(-w, 1.09, -1.02), Vector3(w, 2.05, -0.96), "orange", 0.012)
	for i in 5:
		s.span(Vector3(-0.95 + i * 0.44, 1.18, -0.97), Vector3(-0.83 + i * 0.44, 1.98, -0.945), "orange", 0.01)
	s.tube([Vector3(-w + 0.04, 2.0, -0.99), Vector3(-w + 0.04, 2.40, -0.99), Vector3(w - 0.04, 2.40, -0.99), Vector3(w - 0.04, 2.0, -0.99)], 0.024, "steel", 10)
	# The lockers on the kerb side: open shelves, two high and five long.
	var x0 := 0.62
	s.span(Vector3(x0, 1.09, -0.94), Vector3(x0 + 0.03, 2.32, 1.30), "white", 0.006)
	for y: float in [1.09, 1.70, 2.30]:
		s.span(Vector3(x0, y, -0.94), Vector3(w, y + 0.03, 1.30), "white", 0.006)
	for i in 6:
		var z := -0.94 + i * 0.442
		s.span(Vector3(x0, 1.09, z), Vector3(w, 2.33 if i in [0, 5] else 1.71, z + 0.025), "white", 0.006)
	s.span(Vector3(x0 - 0.02, 2.33, -0.96), Vector3(w + 0.03, 2.36, 1.34), "white", 0.010)
	# The box of hot mix: insulated sides, a roof in two doors, a burner and its stack.
	var hb := PackedVector2Array([Vector2(1.90, 1.12), Vector2(1.90, 2.12), Vector2(2.98, 2.12), Vector2(3.10, 1.66), Vector2(3.10, 1.12)])
	s.plate(hb, -0.92, 0.92, "orange")
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * 0.02, e * 0.90), 2.12, 1.92), Vector3(maxf(e * 0.02, e * 0.90), 2.17, 2.96), "steel", 0.012)
		s.rod(Vector3(e * 0.50, 2.19, 2.10), Vector3(e * 0.50, 2.19, 2.60), 0.012, "black", 8)
		s.span(Vector3(minf(e * 0.921, e * 0.935), 1.30, 2.05), Vector3(maxf(e * 0.921, e * 0.935), 1.95, 2.85), "orange", 0.006)
		s.span(Vector3(minf(e * 0.95, e * 1.16), 0.98, 1.90), Vector3(maxf(e * 0.95, e * 1.16), 1.04, 3.08), "worn", 0.006)
	s.span(Vector3(-1.10, 1.12, 2.10), Vector3(-0.93, 1.50, 2.70), "black", 0.02)
	s.tube([Vector3(-1.02, 1.48, 2.55), Vector3(-1.02, 2.45, 2.55), Vector3(-1.02, 2.52, 2.62)], 0.045, "worn", 12)
	# The chute at the back, with its apron.
	s.span(Vector3(-0.42, 1.06, 3.08), Vector3(0.42, 1.12, 3.40), "worn", 0.008)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * 0.42, e * 0.44), 1.06, 3.08), Vector3(maxf(e * 0.42, e * 0.44), 1.30, 3.40), "worn", 0.006)
	# Bumper, plates of red and white, hitch.
	s.span(Vector3(-w, 0.62, 3.02), Vector3(w, 0.86, 3.10), "black", 0.015)
	for i in 10:
		s.span(Vector3(-1.10 + i * 0.22, 0.80, 3.102), Vector3(-0.99 + i * 0.22, 0.85, 3.105), "red", 0.0)
		s.span(Vector3(-0.99 + i * 0.22, 0.80, 3.102), Vector3(-0.88 + i * 0.22, 0.85, 3.105), "decal", 0.0)
	s.box(Vector3(0, 0.58, 3.14), Vector3(0.09, 0.05, 0.08), "steel", 0.02)
	# A rack for the cones on the driver's side of the box.
	s.tube([Vector3(-1.12, 1.09, 1.25), Vector3(-1.12, 1.72, 1.25), Vector3(-0.68, 1.72, 1.25), Vector3(-0.68, 1.09, 1.25)], 0.016, "steel", 8)
	_c.bed = s.mesh()
	return _c.bed


## The board of lamps over the box. Its lamps are separate, so that they can flash.
static func board() -> ArrayMesh:
	if not _c.has("board"):
		var s := Solid.new()
		s.span(Vector3(-1.10, 0.0, -0.05), Vector3(1.10, 1.06, 0.0), "black", 0.02)
		for x: float in [-0.75, 0.75]:
			s.span(Vector3(x - 0.03, -0.78, -0.09), Vector3(x + 0.03, 0.90, -0.05), "steel", 0.008)
		_c.board = s.mesh()
	return _c.board


## Lamps of the board: where, and in which signs they burn: "left", "right", "bar".
static func lamps() -> Array:
	var out := []
	for i in 7:
		var x := -0.93 + i * 0.31
		var u: Array = ["left", "right"]
		if i in [0, 6]:
			u = ["left", "bar"] if i == 0 else ["right", "bar"]
		out.append([Vector2(x, 0.53), u + (["bar"] if i in [1, 2, 3, 4, 5] else [])])
	for q: Array in [[1, 0.18], [2, 0.36]]:
		for y: float in [-1.0, 1.0]:
			out.append([Vector2(-0.93 + float(q[0]) * 0.31, 0.53 + y * float(q[1])), ["left"]])
			out.append([Vector2(0.93 - float(q[0]) * 0.31, 0.53 + y * float(q[1])), ["right"]])
	return out


# ---------------------------------------------------------------- the tools

static func _bars(s: Solid, w: float, y: float, z: float, from: Vector3) -> void:
	# Handlebars, up and back from the machine.
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(e * from.x, from.y, from.z), Vector3(e * w, y * 0.62, lerpf(from.z, z, 0.55)), Vector3(e * w, y, z), Vector3(e * w, y + 0.01, z + 0.12)], 0.014, "black", 8)
		s.rod(Vector3(e * w, y + 0.01, z + 0.02), Vector3(e * w, y + 0.012, z + 0.15), 0.019, "rubber", 10)
	s.rod(Vector3(-w, y * 0.72, lerpf(from.z, z, 0.68)), Vector3(w, y * 0.72, lerpf(from.z, z, 0.68)), 0.012, "black", 8)


static func _wheel(s: Solid, at: Vector3, r: float, w := 0.035) -> void:
	s.turned(at, Vector3.RIGHT, [Vector2(r * 0.62, -w), Vector2(r * 0.94, -w), Vector2(r, -w * 0.6), Vector2(r, w * 0.6), Vector2(r * 0.94, w), Vector2(r * 0.62, w)], "rubber", 22)
	s.turned(at, Vector3.RIGHT, [Vector2(0.0, -w * 0.7), Vector2(r * 0.64, -w * 0.7), Vector2(r * 0.64, w * 0.7), Vector2(0.0, w * 0.7)], "rim", 18)


static func _motor(s: Solid, at: Vector3, col := "#c9281c:0.4:0:0.6") -> void:
	s.box(at, Vector3(0.14, 0.11, 0.15), "black", 0.02)
	s.box(at + Vector3(0, 0.15, 0.01), Vector3(0.13, 0.055, 0.14), col, 0.035, 2)
	s.turned(at + Vector3(-0.14, 0.01, 0), Vector3.LEFT, [Vector2(0.10, 0.0), Vector2(0.10, 0.05), Vector2(0.075, 0.065), Vector2(0.0, 0.065)], "trim", 18)
	s.box(at + Vector3(0.16, 0.04, 0.02), Vector3(0.04, 0.06, 0.07), "steel", 0.012)
	for i in 5:
		s.box(at + Vector3(0.02, -0.03 + i * 0.022, -0.16), Vector3(0.07, 0.004, 0.02), "steel", 0.0)


static func tool(name: String) -> ArrayMesh:
	if _c.has(name):
		return _c[name]
	var s := FineSolid.new()
	match name:
		"striper":
			# Two wheels behind, one in front; the gun hangs on the right with a pointer out ahead.
			s.box(Vector3(0, 0.30, 0.05), Vector3(0.20, 0.025, 0.48), "yellow", 0.012)
			for e: float in [-1.0, 1.0]:
				_wheel(s, Vector3(e * 0.28, 0.165, 0.34), 0.165)
				s.rod(Vector3(e * 0.20, 0.30, 0.34), Vector3(e * 0.24, 0.165, 0.34), 0.016, "steel", 8)
			_wheel(s, Vector3(0, 0.12, -0.50), 0.12)
			s.box(Vector3(0, 0.22, -0.44), Vector3(0.05, 0.09, 0.04), "yellow", 0.01)
			_motor(s, Vector3(0, 0.45, -0.12), "yellow")
			s.turned(Vector3(-0.02, 0.33, 0.24), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.145, 0.0), Vector2(0.15, 0.02), Vector2(0.15, 0.34), Vector2(0.145, 0.36), Vector2(0.14, 0.34)], "white", 26)
			s.turned(Vector3(-0.02, 0.33, 0.24), Vector3.UP, [Vector2(0.143, 0.30), Vector2(0.0, 0.302)], "decal", 26)
			s.tube([Vector3(0.10, 0.50, 0.10), Vector3(0.28, 0.60, 0.0), Vector3(0.40, 0.42, 0.02), Vector3(0.38, 0.24, 0.02)], 0.011, "hose", 8)
			s.box(Vector3(0.28, 0.30, 0.02), Vector3(0.12, 0.014, 0.018), "steel", 0.004)
			s.box(Vector3(0.38, 0.20, 0.02), Vector3(0.022, 0.075, 0.03), "steel", 0.008)
			s.box(Vector3(0.38, 0.115, 0.02), Vector3(0.012, 0.018, 0.012), "copper", 0.003)
			s.rod(Vector3(0.38, 0.30, -0.02), Vector3(0.38, 0.20, -0.85), 0.007, "red", 6)
			s.rod(Vector3(0.38, 0.20, -0.85), Vector3(0.38, 0.03, -0.90), 0.004, "red", 6)
			_bars(s, 0.24, 0.98, 0.80, Vector3(0.18, 0.32, 0.42))
		"saw":
			s.box(Vector3(0, 0.34, 0.0), Vector3(0.19, 0.03, 0.36), "#d8761a:0.4:0:0.7", 0.012)
			for z: float in [-0.28, 0.28]:
				for e: float in [-1.0, 1.0]:
					_wheel(s, Vector3(e * 0.20, 0.09, z), 0.09, 0.025)
					s.rod(Vector3(e * 0.16, 0.32, z), Vector3(e * 0.18, 0.09, z), 0.012, "steel", 8)
			_motor(s, Vector3(-0.02, 0.50, -0.02), "#d8761a:0.4:0:0.6")
			# The blade and its guard, on the right.
			s.turned(Vector3(0.27, 0.19, -0.02), Vector3.RIGHT, [Vector2(0.0, -0.002), Vector2(0.205, -0.002), Vector2(0.205, 0.002), Vector2(0.0, 0.002)], "chrome", 40)
			var g := PackedVector2Array()
			for i in 17:
				var a := PI * i / 16.0
				g.append(Vector2(-0.02 + cos(a) * 0.245, 0.19 + sin(a) * 0.245))
			g.append(Vector2(-0.265, 0.14))
			g.append(Vector2(0.225, 0.14))
			s.plate(g, 0.285, 0.300, "#d8761a:0.4:0:0.7")
			s.plate(g, 0.236, 0.246, "#d8761a:0.4:0:0.7")
			s.turned(Vector3(0.300, 0.19, -0.02), Vector3.RIGHT, [Vector2(0.045, 0.0), Vector2(0.045, 0.02), Vector2(0.0, 0.022)], "steel", 16)
			s.box(Vector3(-0.02, 0.66, 0.24), Vector3(0.16, 0.13, 0.09), "#3b6f9e:0.3", 0.04, 2)
			s.tube([Vector3(0.10, 0.58, 0.18), Vector3(0.24, 0.50, 0.10), Vector3(0.27, 0.40, 0.02)], 0.007, "hose", 6)
			s.rod(Vector3(0.27, 0.33, -0.28), Vector3(0.27, 0.20, -0.80), 0.006, "red", 6)
			_wheel(s, Vector3(0.27, 0.05, -0.82), 0.05, 0.008)
			_bars(s, 0.20, 0.98, 0.78, Vector3(0.15, 0.35, 0.32))
		"plate":
			RigCloseup.compactor(s, RigBodies.PAINT)
		"shovel", "shovel_full":
			s.rod(Vector3(0, 0.0, 0.02), Vector3(0, 0.16, 1.12), 0.016, "#9a7440:0.6:0:0.5", 10)
			s.tube([Vector3(-0.06, 0.165, 1.13), Vector3(-0.06, 0.18, 1.24), Vector3(0.06, 0.18, 1.24), Vector3(0.06, 0.165, 1.13)], 0.013, "red", 8)
			s.sheet([Vector2(-0.36, 0.0), Vector2(-0.10, -0.028), Vector2(0.03, 0.0)], -0.125, 0.125, 0.005, "worn")
			for e: float in [-1.0, 1.0]:
				s.box(Transform3D(Basis(Vector3.FORWARD, 0.6 * e), Vector3(e * 0.127, 0.008, -0.17)), Vector3(0.004, 0.026, 0.18), "worn", 0.002)
			if name == "shovel_full":
				for i in 5:
					var a := i * 1.3
					s.box(Transform3D(Basis.from_euler(Vector3(a, a * 2.0, a)), Vector3(sin(a) * 0.04, 0.035 + 0.012 * (i % 3), -0.18 + cos(a * 1.7) * 0.07)), Vector3(0.07, 0.035, 0.08), "#0c0c0d:0.7", 0.03, 2)
		"blower":
			s.box(Vector3(0, 0.0, 0.10), Vector3(0.10, 0.12, 0.14), "#c9441c:0.4:0:0.5", 0.05, 2)
			s.turned(Vector3(0.0, 0.0, -0.02), Vector3.FORWARD, [Vector2(0.085, 0.0), Vector2(0.075, 0.05), Vector2(0.045, 0.12), Vector2(0.038, 0.62), Vector2(0.030, 0.86), Vector2(0.026, 0.86), Vector2(0.026, 0.5)], "black", 18)
			s.tube([Vector3(0, 0.10, 0.20), Vector3(0, 0.20, 0.12), Vector3(0, 0.20, 0.0), Vector3(0, 0.11, -0.03)], 0.016, "black", 10)
		"tack":
			# A can on a hose with a wand.
			s.rod(Vector3(0, 0, 0.16), Vector3(0, -0.02, -0.72), 0.008, "copper", 8)
			s.turned(Vector3(0, -0.02, -0.72), Vector3.FORWARD, [Vector2(0.008, 0.0), Vector2(0.020, 0.02), Vector2(0.022, 0.05), Vector2(0.0, 0.05)], "black", 12)
			s.box(Vector3(0, 0.01, 0.20), Vector3(0.018, 0.045, 0.09), "black", 0.012)
			s.tube([Vector3(0, 0.0, 0.28), Vector3(0.05, -0.16, 0.36), Vector3(-0.20, -0.30, 0.30), Vector3(-0.30, -0.26, 0.20)], 0.009, "hose", 8)
			s.turned(Vector3(-0.32, -0.66, 0.16), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.10, 0.0), Vector2(0.105, 0.02), Vector2(0.105, 0.34), Vector2(0.06, 0.40), Vector2(0.03, 0.42), Vector2(0.0, 0.42)], "steel", 20)
		"sealer":
			# The wand of the melter: a hot hose, a lagged pipe and a shoe that wipes the bead.
			s.rod(Vector3(0, 0, 0.22), Vector3(0, -0.01, -0.86), 0.017, "black", 10)
			s.turned(Vector3(0, -0.01, -0.86), Vector3(0, -0.5, -1).normalized(), [Vector2(0.017, 0.0), Vector2(0.040, 0.03), Vector2(0.046, 0.05), Vector2(0.0, 0.05)], "steel", 14)
			s.box(Vector3(0, 0.03, 0.10), Vector3(0.020, 0.030, 0.11), "red", 0.012)
			s.tube([Vector3(0, 0.0, 0.22), Vector3(0.04, -0.10, 0.45), Vector3(0.12, -0.45, 0.62), Vector3(0.2, -0.9, 0.7)], 0.022, "hose", 10)
		"wire":
			s.turned(Vector3(0, 0, -0.04), Vector3.RIGHT, [Vector2(0.0, -0.07), Vector2(0.13, -0.07), Vector2(0.13, -0.06), Vector2(0.10, -0.055), Vector2(0.10, 0.055), Vector2(0.13, 0.06), Vector2(0.13, 0.07), Vector2(0.0, 0.07)], "#8d2412:0.5", 24)
			s.rod(Vector3(-0.14, 0, -0.04), Vector3(0.14, 0, -0.04), 0.012, "steel", 8)
			s.tube([Vector3(-0.13, 0, -0.04), Vector3(-0.13, 0.10, 0.10), Vector3(0.13, 0.10, 0.10), Vector3(0.13, 0, -0.04)], 0.009, "black", 8)
		"gun":
			s.box(Vector3(0, 0.0, 0.03), Vector3(0.018, 0.028, 0.09), "steel", 0.008)
			s.box(Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0, -0.07, 0.09)), Vector3(0.016, 0.06, 0.022), "black", 0.008)
			s.rod(Vector3(0, 0.005, -0.05), Vector3(0, -0.02, -0.42), 0.007, "steel", 8)
			s.box(Vector3(0, -0.022, -0.44), Vector3(0.014, 0.020, 0.018), "yellow", 0.004)
			s.tube([Vector3(0, -0.12, 0.11), Vector3(0.03, -0.35, 0.20), Vector3(0.10, -0.75, 0.35)], 0.010, "hose", 8)
		"driver":
			# A post driver: a heavy pipe shut at the top, with two handles.
			s.turned(Vector3(0, -0.32, 0), Vector3.UP, [Vector2(0.040, 0.0), Vector2(0.048, 0.0), Vector2(0.048, 0.56), Vector2(0.056, 0.57), Vector2(0.056, 0.66), Vector2(0.0, 0.665)], "red", 20)
			for e: float in [-1.0, 1.0]:
				s.tube([Vector3(e * 0.05, 0.16, 0), Vector3(e * 0.13, 0.14, 0), Vector3(e * 0.13, -0.18, 0), Vector3(e * 0.05, -0.20, 0)], 0.012, "black", 8)
		"wrench":
			s.box(Vector3(0, 0, 0.0), Vector3(0.012, 0.004, 0.13), "chrome", 0.003)
			s.turned(Vector3(0, -0.012, -0.15), Vector3.UP, [Vector2(0.012, 0.0), Vector2(0.026, 0.0), Vector2(0.026, 0.024), Vector2(0.012, 0.024)], "chrome", 16)
		"template":
			s.span(Vector3(-0.40, -0.012, -0.24), Vector3(0.40, 0.012, -0.18), "steel", 0.004)
			s.span(Vector3(-0.40, -0.012, 0.18), Vector3(0.40, 0.012, 0.24), "steel", 0.004)
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(minf(e * 0.34, e * 0.40), -0.012, -0.24), Vector3(maxf(e * 0.34, e * 0.40), 0.012, 0.24), "steel", 0.004)
			for i in 3:
				s.box(Vector3(-0.2 + i * 0.2, 0.013, -0.21), Vector3(0.05, 0.002, 0.012), "decal", 0.0)
		"post":
			# A length of steel U-post, with holes all the way.
			s.box(Vector3(0, 0, 0), Vector3(0.022, 1.85, 0.003), "#3f6b48:0.55:0.2:0.5", 0.001)
			for e: float in [-1.0, 1.0]:
				s.box(Transform3D(Basis(Vector3.UP, e * 0.9), Vector3(e * 0.033, 0, 0.012)), Vector3(0.016, 1.85, 0.003), "#3f6b48:0.55:0.2:0.5", 0.001)
			for i in 36:
				s.box(Vector3(0, -1.78 + i * 0.102, -0.0032), Vector3(0.005, 0.005, 0.001), "#0a0a0a:0.9", 0.0)
		"scrap_tire":
			# The tread of a truck tire that has come off: a strip that curls, with threads of steel at its ends.
			for i in 7:
				var a := -0.42 + i * 0.14
				s.box(Transform3D(Basis(Vector3.RIGHT, a * 0.9), Vector3(0.02 * sin(i * 2.0), 0.05 + a * a * 0.42, a * 1.05)), Vector3(0.105, 0.014, 0.085), "#141414:0.85", 0.01)
				for e: float in [-0.06, 0.0, 0.06]:
					s.box(Transform3D(Basis(Vector3.RIGHT, a * 0.9), Vector3(e + 0.02 * sin(i * 2.0), 0.068 + a * a * 0.42, a * 1.05)), Vector3(0.018, 0.007, 0.05), "#1c1c1c:0.9", 0.003)
			for i in 5:
				s.rod(Vector3(-0.08 + i * 0.04, 0.13, 0.50), Vector3(-0.10 + i * 0.05, 0.18 + 0.02 * (i % 2), 0.60), 0.002, "steel", 4)
		"scrap_ladder":
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * 0.21, 0.04, 0), Vector3(0.014, 0.036, 1.45), "#b9bdc0:0.35:0.7:0.4", 0.003)
				s.box(Vector3(e * 0.21, 0.04, 1.44), Vector3(0.022, 0.044, 0.05), "#d3561c:0.6", 0.006)
			for i in 9:
				s.rod(Vector3(-0.20, 0.04, -1.28 + i * 0.32), Vector3(0.20, 0.04, -1.28 + i * 0.32), 0.014, "#b9bdc0:0.35:0.7:0.4", 8)
		"scrap_board":
			s.box(Vector3(0, 0.022, 0), Vector3(0.045, 0.019, 0.92), "#b08a58:0.8:0:0.6", 0.004)
			for i in 2:
				s.rod(Vector3(0.012 * (i * 2 - 1), 0.03, 0.80 - i * 0.05), Vector3(0.012 * (i * 2 - 1), 0.085, 0.80 - i * 0.05), 0.0022, "steel", 5)
		"gravel":
			for i in 46:
				var a := i * 2.4
				var r := 0.42 * sqrt(i / 46.0)
				var b := 0.012 + 0.010 * absf(sin(i * 5.1))
				s.box(Transform3D(Basis.from_euler(Vector3(i * 1.1, i * 0.7, i * 1.9)), Vector3(cos(a) * r, b * 0.7, sin(a) * r)), Vector3(b, b * 0.8, b * 1.2), ["#7b766c:0.9", "#8f897d:0.9", "#67625a:0.9"][i % 3], b * 0.4)
		"can":
			s.turned(Vector3(0, -0.18, 0), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.142, 0.0), Vector2(0.148, 0.02), Vector2(0.148, 0.33), Vector2(0.155, 0.335), Vector2(0.155, 0.36), Vector2(0.0, 0.362)], "white", 26)
			s.tube([Vector3(-0.15, 0.14, 0), Vector3(-0.13, 0.26, 0.05), Vector3(0.13, 0.26, 0.05), Vector3(0.15, 0.14, 0)], 0.005, "steel", 6)
	_c[name] = s.mesh()
	return _c[name]
