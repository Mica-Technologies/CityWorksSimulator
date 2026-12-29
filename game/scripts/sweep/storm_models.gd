class_name StormModels
extends RefCounted
## What the storm work needs beside the truck, at real sizes: the barricades that close a street, a rake, the hand hose
## of the sweeper and the sacks of granules for a spill.

const ORANGE := "#e8500a:0.4:0:0.5"
const WIDE := 1.52                  # half of a Type 3 barricade ten feet long
static var _c := {}


static func _of(name: String, build: Callable) -> ArrayMesh:
	if not _c.has(name):
		var s := Solid.new()
		build.call(s)
		_c[name] = s.mesh()
	return _c[name]


## A Type 3 barricade: three rails five feet high, eight inches each, with stripes six inches wide that slope down to the
## middle of the road. `lean` 1 or -1 is the way they slope. The side that is read is -Z.
static func barricade(lean: int, folded := false) -> ArrayMesh:
	return _of("barricade%d%s" % [lean, folded], func(s: Solid) -> void:
		if folded:
			s.at = Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(0, 0.02, 0))
		for y: float in [0.42, 0.92, 1.42]:
			s.box(Vector3(0, y, 0), Vector3(WIDE, 0.10, 0.012), "decal", 0.004)
			for i in 10:
				var x := -WIDE + 0.152 + i * 0.304
				var l := PackedVector2Array()
				for q: Vector2 in [Vector2(-0.176, -0.1), Vector2(-0.024, -0.1), Vector2(0.176, 0.1), Vector2(0.024, 0.1)]:
					l.append(Vector2(clampf(x + q.x * lean, -WIDE, WIDE), y + q.y))
				if not Solid.ccw(l):
					l.reverse()
				s.wall(l, -0.0150, -0.0125, ORANGE)
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * 1.18, 0.78, 0.030), Vector3(0.022, 0.75, 0.018), "steel", 0.005)
			if not folded:
				s.box(Vector3(e * 1.18, 0.03, 0.0), Vector3(0.025, 0.025, 0.62), "steel", 0.006)
				for z: float in [-0.44, 0.44]:
					s.box(Vector3(e * 1.18, 0.10, z), Vector3(0.20, 0.055, 0.13), "#6b5a3c:0.95", 0.05, 2))


## The words on it: white, four feet by two and a half.
static func closed_sign() -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = _of("closed", func(s: Solid) -> void:
		s.box(Vector3(0, 1.17, -0.022), Vector3(0.61, 0.38, 0.003), "#f2f2ef:0.4:0:0.3", 0.002)
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * 0.585, 1.17, -0.0256), Vector3(0.008, 0.364, 0.0006), "black", 0.0)
			s.box(Vector3(0, 1.17 + e * 0.356, -0.0256), Vector3(0.593, 0.008, 0.0006), "black", 0.0))
	for i in 2:
		var l := Label3D.new()
		l.text = ["ROAD", "CLOSED"][i]
		l.font = UI.road_font()
		l.font_size = 128
		l.pixel_size = 0.205 / 92.0
		l.modulate = Color(0.02, 0.02, 0.02)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(0, 1.17 + (0.15 if i == 0 else -0.15), -0.030)
		l.rotation.y = PI
		l.visibility_range_end = 120.0
		n.add_child(l)
	return n


## A thing for a closure as it stands in the road, or folded beside it.
static func thing(k: String, folded := false) -> Node3D:
	match k:
		"closed", "barricade":
			var n := MeshInstance3D.new()
			n.mesh = barricade(1 if k == "closed" else -1, folded)
			n.set_instance_shader_parameter("dirt", 0.35)
			if k == "closed" and not folded:
				n.add_child(closed_sign())
			return n
	if folded:
		var n := MeshInstance3D.new()
		n.mesh = _of("rolled", func(s: Solid) -> void:
			s.tube([Vector3(-0.42, 0.06, 0), Vector3(0.42, 0.06, 0)], 0.055, "#ef6a0c:0.5", 12)
			s.rod(Vector3(-0.60, 0.05, 0.12), Vector3(0.60, 0.05, 0.12), 0.030, "steel", 8))
		return n
	return WorkZone.sign_("closed")


## Along Z, its head at -Z, as it is held.
static func rake() -> ArrayMesh:
	return _of("rake", func(s: Solid) -> void:
		s.rod(Vector3(0, 0, -0.75), Vector3(0, 0, 0.80), 0.016, "#9a7440:0.6:0:0.5", 10)
		s.box(Vector3(0, 0, -0.78), Vector3(0.21, 0.012, 0.012), "worn", 0.004)
		for i in 9:
			s.rod(Vector3(-0.20 + i * 0.05, 0, -0.78), Vector3(-0.20 + i * 0.05, -0.075, -0.80), 0.005, "worn", 5))


## The end of the hand hose: a bent aluminum pipe with a handle.
static func nozzle() -> ArrayMesh:
	return _of("nozzle", func(s: Solid) -> void:
		s.tube([Vector3(0, -0.34, -0.98), Vector3(0, -0.10, -0.62), Vector3(0, 0.02, -0.20), Vector3(0, 0.04, 0.45)], 0.075, "steel", 14, false)
		s.tube([Vector3(0, 0.03, 0.30), Vector3(0, 0.05, 0.70)], 0.088, "hose", 14, false)
		s.tube([Vector3(-0.09, 0.03, -0.12), Vector3(-0.09, 0.15, -0.12), Vector3(0.09, 0.15, -0.12), Vector3(0.09, 0.03, -0.12)], 0.013, "black", 8))


## The hose on its hook, about its middle, seen from the side.
static func coil() -> ArrayMesh:
	return _of("coil", func(s: Solid) -> void:
		var l := []
		for i in 41:
			var a := TAU * i / 16.0
			l.append(Vector3(-0.05 + 0.04 * i / 16.0, cos(a) * 0.25, sin(a) * 0.23))
		s.tube(l, 0.055, "hose", 10)
		s.rod(Vector3(-0.12, 0.17, 0), Vector3(0.12, 0.17, 0), 0.022, "steel", 8))


static func sack() -> ArrayMesh:
	return _of("sack", func(s: Solid) -> void:
		s.box(Vector3(0, 0, 0), Vector3(0.17, 0.07, 0.27), "#c9b48c:0.9", 0.06, 3)
		s.box(Vector3(0, 0.0705, 0), Vector3(0.11, 0.001, 0.15), "blue", 0.0))


## The end of the suction tube of the vacuum truck, about its middle, with a ring to hold it by.
static func tube() -> ArrayMesh:
	return _of("tube", func(s: Solid) -> void:
		s.tube([Vector3(0, -0.72, 0), Vector3(0, 0.62, 0)], 0.100, "steel", 20, false)
		s.turned(Vector3(0, 0.50, 0), Vector3.UP, [Vector2(0.101, -0.04), Vector2(0.125, -0.03), Vector2(0.125, 0.03), Vector2(0.101, 0.04)], "worn", 20)
		var ring := []
		for i in 25:
			ring.append(Vector3(cos(TAU * i / 24.0) * 0.235, 0.24, sin(TAU * i / 24.0) * 0.235))
		s.tube(ring, 0.015, "black", 7, false)
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			s.rod(Vector3(cos(a) * 0.10, 0.24, sin(a) * 0.10), Vector3(cos(a) * 0.23, 0.24, sin(a) * 0.23), 0.010, "black", 6))


## The remote of the boom, as it hangs on its hook.
static func remote() -> ArrayMesh:
	return _of("remote", func(s: Solid) -> void:
		s.box(Vector3(0, -0.02, 0), Vector3(0.026, 0.085, 0.055), "yellow", 0.012)
		for i in 6:
			s.box(Vector3(0.028, 0.03 - (i / 2) * 0.04, -0.022 + (i % 2) * 0.044), Vector3(0.005, 0.011, 0.013), "black" if i else "red", 0.003))


## The nozzle of the jetting hose along -Z, on a length of the hose with a guide to hold.
static func jet() -> ArrayMesh:
	return _of("jet", func(s: Solid) -> void:
		s.tube([Vector3(0, 0, 0.42), Vector3(0, 0, -0.34)], 0.021, "#d9651a:0.55", 10)
		s.turned(Vector3(0, 0, -0.34), Vector3.FORWARD, [Vector2(0.024, 0.0), Vector2(0.040, 0.03), Vector2(0.040, 0.10), Vector2(0.022, 0.155), Vector2(0.0, 0.165)], "steel", 16)
		s.rod(Vector3(0, 0, -0.02), Vector3(0, 0, 0.24), 0.034, "black", 12))


## What a water crew puts on a hydrant before anybody fills a truck there: a gate, a meter and a backflow preventer in one
## run on a leg. The hydrant is at the origin, and it sticks out toward -Z.
static func meter() -> ArrayMesh:
	return _of("meter", func(s: Solid) -> void:
		s.rod(Vector3(0, 0.43, -0.14), Vector3(0, 0.43, -0.96), 0.036, "#8a6a2c:0.35:0.8", 14)
		s.turned(Vector3(0, 0.43, -0.165), Vector3.FORWARD, [Vector2(0.0, 0.0), Vector2(0.090, 0.0), Vector2(0.090, 0.05), Vector2(0.036, 0.06)], "steel", 18)
		s.box(Vector3(0, 0.45, -0.36), Vector3(0.075, 0.075, 0.075), "#1f5c8c:0.45", 0.02)
		s.turned(Vector3(0, 0.525, -0.36), Vector3.UP, [Vector2(0.060, 0.0), Vector2(0.060, 0.03), Vector2(0.0, 0.034)], "white", 18)
		s.box(Vector3(0, 0.43, -0.64), Vector3(0.060, 0.080, 0.135), "#7c6428:0.4:0.7", 0.02)
		for z: float in [-0.72, -0.56]:
			s.rod(Vector3(0, 0.51, z), Vector3(0, 0.56, z), 0.014, "steel", 8)
			s.box(Vector3(0, 0.568, z), Vector3(0.034, 0.005, 0.010), "red", 0.003)
		s.turned(Vector3(0, 0.43, -0.93), Vector3.FORWARD, [Vector2(0.036, 0.0), Vector2(0.056, 0.01), Vector2(0.056, 0.06), Vector2(0.0, 0.06)], "red", 18)
		for e: float in [-1.0, 1.0]:
			s.rod(Vector3(0, 0.38, -0.64), Vector3(e * 0.16, 0.0, -0.70), 0.012, "steel", 8))


## The bar that keeps a raised hopper up while somebody works behind it, from its foot.
static func prop() -> ArrayMesh:
	return _of("prop", func(s: Solid) -> void:
		s.box(Vector3(0, 0.40, 0), Vector3(0.028, 0.40, 0.028), "yellow", 0.005)
		for y: float in [0.03, 0.77]:
			s.box(Vector3(0, y, 0), Vector3(0.05, 0.03, 0.05), "red", 0.006))
