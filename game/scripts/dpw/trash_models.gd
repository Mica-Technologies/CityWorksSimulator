class_name TrashModels
extends RefCounted
## The four trucks of the sanitation yard, built in code at their real sizes. Nose along -Z, wheels on y = 0, +X is
## the kerb side. Every moving part is a mesh of its own about its own hinge.

const KINDS := ["rearhog", "sidekick", "overlord", "packmule"]
## w and l are halves; kg is empty weight; cycle is one whole pack in seconds; hz is the front of the body.
const SPEC := {
	"rearhog": {"name": "Drumhollin RearHog 25", "chassis": "Hollenrook HR low cab", "type": "rear", "cab": "low", "l": 4.80, "w": 1.24, "top": 3.42, "body": [-2.22, 2.77], "floor": 1.18, "m3": 19.1, "hopper": 3.0,
		"kg": 15400.0, "payload": 8000.0, "cycle": 17.0, "psi": 2500.0, "axles": [-3.50, 1.05, 2.38], "colour": "green", "price": 0, "note": "Twenty-five yards, loaded by hand and by a cart tipper at the back. Takes everything: bags, sofas, fridges."},
	"sidekick": {"name": "Marrowby SideReach 28", "chassis": "Hollenrook HR low cab", "type": "side", "cab": "low", "l": 4.90, "w": 1.24, "top": 3.62, "body": [-0.75, 4.30], "floor": 1.18, "m3": 21.4, "hopper": 3.06,
		"kg": 15900.0, "payload": 9000.0, "cycle": 13.0, "psi": 2500.0, "axles": [-3.60, 1.35, 2.68], "colour": "blue", "price": 0, "note": "One person and a joystick. The arm reaches eight feet to the curb and empties a cart in eight seconds."},
	"overlord": {"name": "Drumhollin Overlord 28", "chassis": "Hollenrook HR low cab", "type": "front", "cab": "low", "l": 5.10, "w": 1.24, "top": 3.72, "body": [-0.55, 4.65], "floor": 1.18, "m3": 21.4, "hopper": 8.4,
		"kg": 17200.0, "payload": 9000.0, "cycle": 20.0, "psi": 2500.0, "axles": [-3.80, 1.60, 2.93], "colour": "tan", "price": 2600, "note": "Forks for the steel dumpsters behind the shops. The arms lift one 25 feet up, so watch the wires."},
	"packmule": {"name": "Drumhollin PackPony 16", "chassis": "Hollenrook HR conventional", "type": "rear", "cab": "long", "l": 4.10, "w": 1.16, "top": 3.02, "body": [-0.92, 2.22], "floor": 1.10, "m3": 12.2, "hopper": 2.2,
		"kg": 10400.0, "payload": 5400.0, "cycle": 28.0, "psi": 2000.0, "axles": [-3.05, 1.55], "colour": "cream", "price": 700, "note": "An old sixteen-yard packer with levers. Slow, and it leaks, but it fits down streets the others can't."},
}
const TYRE := 0.52


# ---------------------------------------------------------------- shared parts

## A lorry wheel about its own middle, the outside to +X.
static func wheel(twin: bool) -> ArrayMesh:
	var s := Solid.new()
	for k in (2 if twin else 1):
		var x := -k * 0.33
		var line := []
		for q: Array in [[0.29, -0.125], [0.40, -0.140], [0.475, -0.138], [0.508, -0.120], [TYRE, -0.088], [TYRE, 0.088], [0.508, 0.120], [0.475, 0.138], [0.40, 0.140], [0.29, 0.125]]:
			line.append(Vector2(q[0], q[1] + x))
		s.turned(Vector3.ZERO, Vector3.RIGHT, line, "rubber", 40)
		# Tread: grooves round it and lugs at the shoulders.
		for g: float in [-0.055, 0.0, 0.055]:
			s.turned(Vector3.ZERO, Vector3.RIGHT, [Vector2(TYRE + 0.0015, x + g - 0.006), Vector2(TYRE + 0.0015, x + g + 0.006)], "#060606:0.95", 40)
		for i in 36:
			var a := TAU * i / 36.0
			for e: float in [-0.105, 0.105]:
				s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(x + e, cos(a) * 0.507, sin(a) * 0.507)), Vector3(0.020, 0.012, 0.022), "rubber", 0.0)
	var o := 0.0
	# The rim: a deep dish on a drive wheel, a domed one in front.
	if twin:
		s.turned(Vector3.ZERO, Vector3.RIGHT, [Vector2(0.300, 0.125), Vector2(0.300, 0.105), Vector2(0.275, 0.095), Vector2(0.262, -0.055), Vector2(0.15, -0.085), Vector2(0.15, -0.02), Vector2(0.135, 0.075), Vector2(0.10, 0.095), Vector2(0.0, 0.10)], "rim", 32)
		o = -0.075
	else:
		s.turned(Vector3.ZERO, Vector3.RIGHT, [Vector2(0.300, 0.125), Vector2(0.300, 0.110), Vector2(0.272, 0.100), Vector2(0.262, 0.055), Vector2(0.21, 0.110), Vector2(0.13, 0.135), Vector2(0.115, 0.135), Vector2(0.105, 0.185), Vector2(0.085, 0.20), Vector2(0.0, 0.205)], "rim", 32)
		o = 0.115
	for i in 10:
		var a := TAU * i / 10.0
		var r := 0.205 if twin else 0.165
		s.rod(Vector3(o - 0.02, cos(a) * r, sin(a) * r), Vector3(o + 0.028, cos(a) * r, sin(a) * r), 0.016, "steel", 6)
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0
		s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(o + (0.022 if twin else -0.045), cos(a) * 0.238, sin(a) * 0.238)), Vector3(0.004, 0.016, 0.028), "#0a0a0a:0.9", 0.004)
	return s.mesh()


static func _chassis(s: Solid, p: Dictionary, back: float) -> void:
	var l: float = p.l
	var front: float = float(p.axles[0])
	for x: float in [-0.43, 0.43]:
		s.box(Vector3(x, 0.93, (-l + 0.35 + back) / 2.0), Vector3(0.045, 0.13, (back + l - 0.35) / 2.0), "frame", 0.012)
	for z in range(int((back + l) / 0.95)):
		s.span(Vector3(-0.42, 0.85, -l + 0.7 + z * 0.95), Vector3(0.42, 1.00, -l + 0.80 + z * 0.95), "frame", 0.01)
	for z: float in p.axles:
		var steer := z == front
		s.rod(Vector3(-0.92, TYRE, z), Vector3(0.92, TYRE, z), 0.062, "frame", 12)
		if not steer:
			s.turned(Vector3(0, TYRE, z), Vector3.BACK, [Vector2(0.0, -0.20), Vector2(0.13, -0.18), Vector2(0.19, -0.08), Vector2(0.20, 0.05), Vector2(0.14, 0.16), Vector2(0.0, 0.19)], "frame", 18)
			s.rod(Vector3(0, 0.62, z - 1.3), Vector3(0, 0.60, z - 0.2), 0.05, "steel", 10)
		for x: float in [-0.52, 0.52]:
			for i in 4:
				s.box(Vector3(x, 0.60 + i * 0.022, z), Vector3(0.045, 0.009, 0.58 - i * 0.10), "frame", 0.003)
	# Fuel and air on the kerb side, batteries and the step on the other.
	var z0: float = front + 0.95
	s.rod(Vector3(0.86, 0.74, z0), Vector3(0.86, 0.74, z0 + 1.15), 0.29, "chrome" if p.cab == "low" else "worn", 28)
	for z: float in [z0 + 0.22, z0 + 0.92]:
		s.turned(Vector3(0.86, 0.74, z), Vector3.BACK, [Vector2(0.293, -0.03), Vector2(0.297, -0.03), Vector2(0.297, 0.03), Vector2(0.293, 0.03)], "frame", 28)
	s.span(Vector3(-1.13, 0.50, z0), Vector3(-0.60, 0.98, z0 + 0.72), "trim", 0.025)
	s.span(Vector3(-1.15, 0.52, z0 + 0.05), Vector3(-1.13, 0.55, z0 + 0.67), "steel", 0.004)
	s.span(Vector3(-1.15, 0.72, z0 + 0.05), Vector3(-1.13, 0.75, z0 + 0.67), "steel", 0.004)
	for i in 2:
		s.rod(Vector3(-0.78, 0.62, z0 + 0.86 + i * 0.3), Vector3(-0.78, 0.62, z0 + 1.12 + i * 0.3 + 0.35), 0.115, "frame", 16)


static func _arch(z: float, r: float, y0: float, z0: float, z1: float, top: float) -> PackedVector2Array:
	# An outline in (z, y) of a panel with a wheel arch cut from below.
	var out := PackedVector2Array([Vector2(z0, y0), Vector2(z0, top), Vector2(z1, top), Vector2(z1, y0)])
	var h := y0 - TYRE
	var a0 := asin(clampf(h / r, -1.0, 1.0))
	for i in 15:
		var a := lerpf(a0, PI - a0, i / 14.0)
		out.append(Vector2(z + cos(a) * r, TYRE + sin(a) * r))
	return out


## The arms go to the pillar beside the windshield: its foot is at `z` less 0.13, and it leans back by `lean` on the way up.
static func _mirrors(s: Solid, w: float, z: float, y: float, lean: float) -> void:
	for k: float in [-1.0, 1.0]:
		var x := k * (w + 0.26)
		s.tube([Vector3(k * (w - 0.065), y + 0.36, z - 0.13 + lean * 0.85), Vector3(x, y + 0.40, z), Vector3(x, y - 0.42, z), Vector3(k * (w - 0.03), y - 0.38, z - 0.11)], 0.014, "trim", 8)
		s.box(Vector3(x, y + 0.08, z), Vector3(0.105, 0.215, 0.045), "trim", 0.035)
		Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(x, y + 0.08, z + 0.0465)), Vector2(0.088, 0.190), 0.12, w)
		s.box(Vector3(x, y - 0.25, z), Vector3(0.10, 0.085, 0.045), "trim", 0.035)
		Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(x, y - 0.25, z + 0.0465)), Vector2(0.080, 0.066), 0.35, w)


static func _seat(s: Solid, x: float, y: float, z: float, lean := 0.14) -> void:
	s.box(Vector3(x, y - 0.22, z), Vector3(0.20, 0.14, 0.20), "trim", 0.03)
	s.box(Vector3(x, y, z), Vector3(0.25, 0.075, 0.25), "seat", 0.06, 3)
	s.box(Transform3D(Basis(Vector3.RIGHT, lean), Vector3(x, y + 0.42, z + 0.21 + lean * 0.42)), Vector3(0.24, 0.37, 0.06), "seat", 0.055, 3)
	s.box(Transform3D(Basis(Vector3.RIGHT, lean), Vector3(x, y + 0.85, z + 0.216 + lean * 0.85)), Vector3(0.13, 0.08, 0.045), "seat", 0.04, 2)
	s.box(Vector3(x - 0.02, y + 0.42, z + 0.19), Vector3(0.022, 0.40, 0.006), "#2b2c2f:0.8", 0.0)


## The cabs. Returns the paint of the outside, the glass and the inside.
static func cab(p: Dictionary) -> Array[ArrayMesh]:
	var s := Solid.new()
	var g := Solid.new()
	var i := Solid.new()
	var l: float = p.l
	var low: bool = p.cab == "low"
	var w := 1.16 if low else 1.02
	var paint := "white" if p.type != "rear" or low else "cream"
	var f := -l if low else -l + 1.52           # where the glass stands
	var b := f + (2.00 if low else 1.42)        # the back wall
	var sill := 0.60 if low else 0.95
	var belt := 1.78 if low else 1.72
	var roof := 2.86 if low else 2.66
	var lean := 0.17 if low else 0.24
	var ax: float = p.axles[0]
	var post := f + (1.36 if low else 1.17)      # behind the driver's shoulder, not beside their eyes
	var back := f + (1.50 if low else 1.42)      # and what is behind it: glass in a low cab, the wall in the other
	# Sides: the door and the panel round the wheel, then pillars and rails over them.
	for k: float in [-1.0, 1.0]:
		var line := _arch(ax, 0.63, sill, f + 0.02, b, belt) if low else PackedVector2Array([Vector2(f, sill), Vector2(f, belt), Vector2(b, belt), Vector2(b, sill)])
		s.plate(line, k * (w - 0.05), k * w, paint)
		s.box(Vector3(k * (w - 0.025), belt, (f + b) / 2.0), Vector3(0.028, 0.022, (b - f) / 2.0 - 0.01), "trim", 0.01)
		var top := w - 0.07
		for q: Array in [[f + 0.03, f + 0.03 + lean, 0.055], [post, post + 0.01, 0.045], [b - 0.05, b - 0.05, 0.05]]:
			s.tube([Vector3(k * (w - 0.03), belt, q[0]), Vector3(k * top, roof - 0.10, q[1])], q[2], paint, 10)
		s.span(Vector3(k * (w - 0.055), belt, post + 0.02), Vector3(k * (w - 0.05), roof - 0.1, back), paint, 0.0)
		s.box(Vector3(k * (top - 0.005), roof - 0.10, (f + lean + b) / 2.0), Vector3(0.05, 0.05, (b - f - lean) / 2.0), paint, 0.03)
		# Side glass.
		g.use("screen")
		var gx := k * (w - 0.045)
		var tx := k * (top - 0.02)
		g.quad(Vector3(gx, belt, f + 0.05), Vector3(gx, belt, post), Vector3(tx, roof - 0.12, post), Vector3(tx, roof - 0.12, f + 0.05 + lean), Vector3.RIGHT * k)
		if low:
			g.quad(Vector3(gx, belt, back), Vector3(gx, belt, b - 0.08), Vector3(tx, roof - 0.12, b - 0.08), Vector3(tx, roof - 0.12, back), Vector3.RIGHT * k)
		# Door seams, handle, grab rail and the low step.
		var d0 := f + 0.10
		var d1 := post + 0.03
		for z: float in [d0, d1]:
			s.span(Vector3(k * w - k * 0.002, sill + (0.55 if low else 0.05), z - 0.006), Vector3(k * w + k * 0.0015, belt - 0.02, z + 0.006), "#0a0a0b:0.9", 0.0)
		s.box(Vector3(k * (w + 0.012), belt - 0.17, d1 - 0.13), Vector3(0.012, 0.020, 0.075), "trim", 0.008)
		s.tube([Vector3(k * w, belt - 0.42, d1 + 0.08), Vector3(k * (w + 0.06), belt - 0.38, d1 + 0.08), Vector3(k * (w + 0.06), roof - 0.36, d1 + 0.08), Vector3(k * (w - 0.03), roof - 0.32, d1 + 0.08)], 0.014, "chrome", 8)
		s.span(Vector3(k * (w - 0.24), 0.36, d0 + (0.80 if low else 0.1)), Vector3(k * (w + 0.02), 0.42, f + 1.13), "steel", 0.01)
		if not low:
			s.span(Vector3(k * (w - 0.24), 0.66, d0 + 0.1), Vector3(k * (w + 0.02), 0.72, f + 1.0), "steel", 0.01)
			s.span(Vector3(k * 0.62, 0.36, d0 + 0.2), Vector3(k * 0.66, 1.0, d0 + 0.28), "frame", 0.01)
	# Roof with a drip edge, five marker lamps and an air horn.
	s.box(Vector3(0, roof - 0.045, (f + lean + b) / 2.0 - 0.02), Vector3(w - 0.05, 0.065, (b - f - lean) / 2.0 + 0.04), paint, 0.055, 2)
	for x: float in [-0.88, -0.26, 0.0, 0.26, 0.88]:
		s.box(Vector3(x * (w / 1.16), roof + 0.015, f + lean + 0.03), Vector3(0.055, 0.022, 0.025), "#c25a06:0.25", 0.012)
	s.tube([Vector3(-0.45, roof + 0.07, b - 0.55), Vector3(-0.45, roof + 0.07, f + lean + 0.42), Vector3(-0.45, roof + 0.07, f + lean + 0.30)], [0.022, 0.026, 0.060], "chrome", 14)
	s.span(Vector3(-0.47, roof, b - 0.6), Vector3(-0.43, roof + 0.07, b - 0.5), "trim", 0.0)
	# The back wall with its small window.
	s.box(Vector3(0, (sill + 0.4 + belt) / 2.0 + 0.1, b - 0.03), Vector3(w - 0.03, (belt - sill - 0.4) / 2.0 + 0.1, 0.03), paint, 0.01)
	for k: float in [-1.0, 1.0]:
		s.span(Vector3(k * 0.42, belt + 0.18, b - 0.06), Vector3(k * (w - 0.05), roof - 0.08, b), paint, 0.0)
	s.span(Vector3(-0.44, belt + 0.62, b - 0.06), Vector3(0.44, roof - 0.08, b), paint, 0.0)
	g.quad(Vector3(-0.44, belt + 0.18, b - 0.01), Vector3(0.44, belt + 0.18, b - 0.01), Vector3(0.44, belt + 0.64, b - 0.01), Vector3(-0.44, belt + 0.64, b - 0.01), Vector3.BACK)
	# The windscreen, in two flat panes on the old one.
	g.quad(Vector3(-w + 0.06, belt - 0.12, f + 0.015), Vector3(w - 0.06, belt - 0.12, f + 0.015), Vector3(w - 0.12, roof - 0.10, f + lean + 0.02), Vector3(-w + 0.12, roof - 0.10, f + lean + 0.02), Vector3(0, 0.2, -1).normalized())
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, roof - 0.105, f + lean)), Vector3(w - 0.06, 0.05, 0.04), paint, 0.02)
	if not low:
		s.tube([Vector3(0, belt - 0.12, f), Vector3(0, roof - 0.12, f + lean)], 0.022, "trim", 8)
	for k: float in [-0.80, 0.04]:
		var foot := Vector3(k * (w - 0.06), belt - 0.09, f - 0.012)
		s.tube([foot, foot + Vector3(w * 0.48, 0.025, 0.002)], 0.007, "trim", 6)
		s.tube([foot + Vector3(w * 0.18, 0.018, 0.006), foot + Vector3(w * 0.84, 0.050, 0.010)], 0.008, "black", 6)
	if low:
		# The front: one tall panel with a grille, lamps in a steel bumper.
		s.box(Vector3(0, 1.17, f + 0.03), Vector3(w - 0.02, 0.50, 0.045), paint, 0.035, 2)
		s.box(Vector3(0, 1.27, f - 0.022), Vector3(0.60, 0.21, 0.012), "trim", 0.01)
		for k in 6:
			s.box(Vector3(0, 1.10 + k * 0.066, f - 0.036), Vector3(0.575, 0.013, 0.012), "steel", 0.006)
		s.box(Vector3(0, 1.62, f - 0.018), Vector3(w - 0.10, 0.014, 0.008), "trim", 0.004)
		s.box(Vector3(0, 0.665, f - 0.05), Vector3(w + 0.03, 0.165, 0.11), "steel", 0.04, 2)
		s.box(Vector3(0, 0.665, f - 0.165), Vector3(0.30, 0.10, 0.008), "trim", 0.01)
		for k: float in [-0.34, 0.34]:
			s.tube([Vector3(k, 0.50, f - 0.14), Vector3(k, 0.44, f - 0.22), Vector3(k, 0.50, f - 0.24)], 0.022, "red", 8)
	else:
		# Bonnet, fenders, a tall grille and round lamps.
		var taper := func(q: Vector3) -> Vector3:
			var t := clampf((q.z + 0.80) / 1.60, 0.0, 1.0)
			return Vector3(q.x * lerpf(0.86, 1.0, t), q.y + (lerpf(-0.09, 0.0, t) if q.y > 0.0 else 0.0) - 0.05 * absf(q.x) * maxf(0.0, q.y) * 2.0, q.z)
		s.box(Vector3(0, 1.30, -l + 0.82), Vector3(0.66, 0.40, 0.80), paint, 0.10, 5, taper)
		s.box(Vector3(0, 1.24, -l + 0.02), Vector3(0.50, 0.36, 0.05), "chrome", 0.03)
		for k in 9:
			s.box(Vector3(-0.40 + k * 0.10, 1.24, -l - 0.035), Vector3(0.028, 0.31, 0.012), "trim", 0.006)
		for k: float in [-1.0, 1.0]:
			var out := PackedVector2Array()
			for n in 13:
				var a := PI * n / 12.0
				out.append(Vector2(ax - cos(a) * 0.76, TYRE + 0.10 + sin(a) * 0.62))
			for n in 13:
				var a := PI * (12 - n) / 12.0
				out.append(Vector2(ax - cos(a) * 0.64, TYRE + 0.08 + sin(a) * 0.54))
			s.plate(out, k * 0.62, k * 1.08, paint)
			s.rod(Vector3(k * 0.80, 1.02, -l + 0.16), Vector3(k * 0.80, 1.02, -l + 0.02), 0.125, "chrome", 20)
		s.box(Vector3(0, 0.62, -l - 0.06), Vector3(1.10, 0.14, 0.05), "worn", 0.02)
		s.turned(Vector3(-0.83, 1.30, -l + 0.95), Vector3.UP, [Vector2(0.0, 0.26), Vector2(0.13, 0.25), Vector2(0.15, 0.20), Vector2(0.13, 0.15), Vector2(0.13, -0.16), Vector2(0.0, -0.18)], "chrome", 20)
	_mirrors(s, w, f + 0.16, belt + 0.42, lean)
	# Inside: floor, dash, wheel, seats, liners.
	var side := 1.0 if p.type == "side" else -1.0     # where the driver sits
	var sx := side * (0.58 if low else 0.50)
	var fl := (1.02 if low else 1.12)
	i.span(Vector3(-w + 0.06, fl - 0.05, f + 0.05), Vector3(w - 0.06, fl, b - 0.06), "trim", 0.0)
	if low:
		i.span(Vector3(-0.28, fl, f + 0.3), Vector3(0.28, fl + 0.34, b - 0.1), "trim", 0.05)
	i.box(Vector3(0, belt - 0.30, f + 0.26), Vector3(w - 0.07, 0.17, 0.20), "dash", 0.06, 2)
	i.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(sx, belt - 0.11, f + 0.40)), Vector3(0.24, 0.10, 0.05), "dash", 0.03)
	i.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(sx, belt - 0.079, f + 0.454)), Vector3(0.205, 0.072, 0.004), "screen", 0.0)
	i.tube([Vector3(sx, fl + 0.05, f + 0.30), Vector3(sx, belt - 0.085, f + 0.595)], 0.035, "trim", 10)
	# Behind the short cab's seats is the wall: they stand closer to it, and straighter.
	for x: float in [sx, -sx]:
		_seat(i, x, fl + 0.40, f + (1.12 if low else 1.02), 0.14 if low else 0.05)
	for k: float in [-1.0, 1.0]:
		i.box(Vector3(k * (w - 0.075), (fl + belt) / 2.0 + 0.02, (f + b) / 2.0), Vector3(0.022, (belt - fl) / 2.0 - 0.01, (b - f) / 2.0 - 0.07), "dash", 0.015)
		i.box(Vector3(k * (w - 0.12), fl + 0.36, (f + b) / 2.0 + (-0.40 if low else 0.08)), Vector3(0.035, 0.03, 0.24), "seat", 0.02)
		i.tube([Vector3(k * (w - 0.075), belt + 0.02, f + 0.08), Vector3(k * (w - 0.14), roof - 0.14, f + 0.08 + lean)], 0.05, "liner", 8)
		i.span(Vector3(k * (w - 0.12), belt, post - 0.02), Vector3(k * (w - 0.07), roof - 0.14, back), "liner", 0.01)
	i.span(Vector3(-w + 0.10, roof - 0.15, f + lean), Vector3(w - 0.10, roof - 0.115, b - 0.05), "liner", 0.01)
	i.span(Vector3(-w + 0.06, fl, b - 0.075), Vector3(w - 0.06, belt + 0.205, b - 0.06), "liner", 0.0)
	i.span(Vector3(-0.45, belt + 0.615, b - 0.075), Vector3(0.45, roof - 0.12, b - 0.062), "liner", 0.0)
	for k: float in [-1.0, 1.0]:
		i.span(Vector3(k * 0.45, belt + 0.20, b - 0.075), Vector3(k * (w - 0.08), roof - 0.12, b - 0.062), "liner", 0.0)
	i.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(sx + 0.02, roof - 0.168, f + lean + 0.15)), Vector3(0.27, 0.008, 0.075), "seat", 0.006)
	# The machine's box beside the driver.
	var cx := sx - side * 0.42
	i.box(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(cx, belt - 0.22, f + 0.66)), Vector3(0.135, 0.075, 0.20), "trim", 0.03)
	i.box(Vector3(cx, belt - 0.42, f + 0.70), Vector3(0.05, 0.16, 0.06), "trim", 0.02)
	i.box(Transform3D(Basis(Vector3.UP, side * 0.25) * Basis(Vector3.RIGHT, -0.10), Vector3(sx - side * 0.40, belt + 0.10, f + 0.36)), Vector3(0.155, 0.105, 0.018), "trim", 0.014)
	_dash_parts(i, p.type in ["rear", "side", "front"], Vector3(sx, fl, f), belt, w, cx)
	if p.type in ["rear", "side", "front"]:
		# What the packer says, by the pillar.
		var on := readout(p)
		i.box(on, Vector3(0.115, 0.075, 0.012), "trim", 0.010)
		i.box(on.translated_local(Vector3(0, 0, 0.0125)), Vector3(0.106, 0.066, 0.001), "screen", 0.0)
		i.rod(on.origin + Vector3(0, -0.06, -0.01), on.origin + Vector3(0, -0.30, -0.04), 0.012, "trim", 8)
	return [s.mesh(), g.mesh(Solid.glass()), i.mesh()]


## What a dash has beside its gauges: vents, a line along it, the glove box, and the day's papers on the other seat. A
## truck without a packer has the switches for its lamps and a microphone on the box in the middle. `o`: how far to the
## side the driver sits, the floor, and where the glass stands.
static func _dash_parts(i: Solid, packs: bool, o: Vector3, belt: float, w: float, cx: float) -> void:
	var z := o.z + 0.46
	var side := signf(o.x)
	for x: float in [-w + 0.17, w - 0.17, cx - side * 0.215]:
		i.span(Vector3(x - 0.057, belt - 0.255, z - 0.01), Vector3(x + 0.057, belt - 0.190, z + 0.004), "trim", 0.0)
		i.span(Vector3(x - 0.049, belt - 0.248, z + 0.004), Vector3(x + 0.049, belt - 0.197, z + 0.005), "#08090a:0.9", 0.0)
		for k in 3:
			i.span(Vector3(x - 0.049, belt - 0.240 + k * 0.016, z + 0.005), Vector3(x + 0.049, belt - 0.236 + k * 0.016, z + 0.009), "grey", 0.0)
	i.span(Vector3(-w + 0.10, belt - 0.277, z - 0.004), Vector3(w - 0.10, belt - 0.271, z + 0.002), "steel", 0.0)
	i.span(Vector3(-o.x - 0.195, belt - 0.405, z - 0.004), Vector3(-o.x + 0.195, belt - 0.288, z + 0.002), "#0d0e10:0.9", 0.0)
	i.box(Vector3(-o.x, belt - 0.3465, z + 0.002), Vector3(0.188, 0.0515, 0.008), "dash", 0.006)
	i.span(Vector3(-o.x - 0.040, belt - 0.318, z + 0.010), Vector3(-o.x + 0.040, belt - 0.304, z + 0.015), "trim", 0.0)
	var pad := Transform3D(Basis(Vector3.UP, 0.25), Vector3(-o.x, o.y + 0.480, o.z + 1.06))
	i.box(pad, Vector3(0.112, 0.004, 0.155), "#6d4a2c:0.8", 0.003)
	i.box(pad.translated_local(Vector3(0, 0.005, 0.008)), Vector3(0.102, 0.001, 0.140), "decal", 0.0)
	i.box(pad.translated_local(Vector3(0, 0.008, -0.140)), Vector3(0.045, 0.004, 0.010), "steel", 0.0)
	for k in 7:
		i.box(pad.translated_local(Vector3(-0.012 if k % 3 else 0.0, 0.0062, -0.100 + k * 0.030)), Vector3(0.072 if k % 3 else 0.085, 0.0003, 0.002), "#7d8288:0.9", 0.0)
	if packs:
		return
	var on := Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(cx, belt - 0.22, o.z + 0.66)).translated_local(Vector3(0, 0.075, 0))
	for k in 6:
		var at := on.translated_local(Vector3(-0.078 + (k % 3) * 0.078, 0.0, -0.075 + (k / 3) * 0.075))
		i.box(at, Vector3(0.026, 0.004, 0.030), "#0a0b0c:0.5", 0.0)
		i.box(at.translated_local(Vector3(0, 0.006, 0)) * Transform3D(Basis(Vector3.RIGHT, 0.2 if k % 2 else -0.2), Vector3.ZERO), Vector3(0.019, 0.005, 0.023), "grey", 0.004)
		i.box(at.translated_local(Vector3(0, 0.0135 if k % 2 else 0.0085, -0.015)), Vector3(0.008, 0.001, 0.002), ["#e08a1e:0.4", "#e08a1e:0.4", "#d8dadb:0.4", "#d8dadb:0.4", "#58b36a:0.4", "#c8331f:0.4"][k], 0.0)
	var mic := on.translated_local(Vector3(0.03, 0.014, 0.095))
	i.box(mic, Vector3(0.028, 0.013, 0.040), "black", 0.010)
	for k in 4:
		i.box(mic.translated_local(Vector3(0, 0.0135, -0.018 + k * 0.009)), Vector3(0.016, 0.0008, 0.002), "grey", 0.0)
	var cord := []
	for k in 41:
		var q := k / 40.0
		var a := TAU * 7.0 * q
		cord.append(mic * Vector3(-0.028 - q * 0.075 + cos(a) * 0.006, -0.004 + sin(a) * 0.006 + 0.004, -0.02 + sin(PI * q) * 0.05))
	i.tube(cord, 0.0028, "black", 4, false)


## The small screen that says how the machine stands: a garbage truck has it by the pillar, for its camera has the
## screen in the middle; on the others it is that one.
static func readout(p: Dictionary) -> Transform3D:
	var q := places(p)
	var side: float = q.side
	if p.type in ["rear", "side", "front"]:
		return Transform3D(Basis(Vector3.UP, -side * 0.35) * Basis(Vector3.RIGHT, -0.25), Vector3((q.rim as Vector3).x + side * 0.345, float(q.belt) + 0.10, float(q.front) + 0.40))
	return Transform3D(Basis(Vector3.UP, side * 0.25) * Basis(Vector3.RIGHT, -0.10), q.screen)


## Where the driver's eyes, the steering wheel, the control box and the screen are.
static func places(p: Dictionary) -> Dictionary:
	var low: bool = p.cab == "low"
	var f: float = -float(p.l) + (0.0 if low else 1.52)
	var side := 1.0 if p.type == "side" else -1.0
	var sx := side * (0.58 if low else 0.50)
	var belt := 1.78 if low else 1.72
	return {"eye": Vector3(sx, (2.30 if low else 2.13), f + 1.05), "rim": Vector3(sx, belt - 0.075, f + 0.61), "box": Vector3(sx - side * 0.42, belt - 0.14, f + 0.66), "screen": Vector3(sx - side * 0.40, belt + 0.10, f + 0.36), "side": side, "front": f, "belt": belt, "w": 1.16 if low else 1.02, "dash": Vector3(sx, belt - 0.077, f + 0.4565)}


## A rim that is fatter where the thumbs lie, three flat spokes, and a padded hub with a ring round the horn button.
static func steering() -> ArrayMesh:
	var s := Solid.new()
	var ring := []
	var fat := []
	for k in 33:
		var a := TAU * k / 32.0
		ring.append(Vector3(cos(a) * 0.225, sin(a) * 0.225, 0))
		fat.append(0.0185 if absf(sin(a) - 0.42) < 0.22 else 0.016)
	s.tube(ring, fat, "trim", 8, false)
	s.box(Vector3(0, -0.004, 0.0), Vector3(0.078, 0.062, 0.024), "trim", 0.022, 3)
	s.turned(Vector3(0, 0.0, 0.022), Vector3.BACK, [Vector2(0.041, 0.0), Vector2(0.040, 0.004), Vector2(0.036, 0.005), Vector2(0.034, 0.003), Vector2(0.0, 0.0065)], "black", 18)
	for a: float in [0.35, PI - 0.35, -PI / 2.0]:
		var out := Vector3(cos(a), sin(a), 0)
		s.box(Transform3D(Basis(out, Vector3.BACK.cross(out), Vector3.BACK), out * 0.142 - Vector3(0, 0, 0.004)), Vector3(0.078, 0.017, 0.007), "trim", 0.006)
		s.box(Transform3D(Basis(out, Vector3.BACK.cross(out), Vector3.BACK), out * 0.142 + Vector3(0, 0, 0.0035)), Vector3(0.050, 0.008, 0.001), "worn", 0.0)
	s.turned(Vector3(0, 0, -0.020), Vector3.FORWARD, [Vector2(0.040, 0.0), Vector2(0.030, 0.05), Vector2(0.028, 0.06)], "black", 14)
	return s.mesh()


static func _skin_line(p: Dictionary) -> PackedVector2Array:
	return Solid.rounded(float(p.w) - 0.035, p.floor, float(p.top) - 0.02, 0.20, 0.035)


static func _shell(s: Solid, p: Dictionary, z0: float, z1: float, ribs: int) -> void:
	var line := _skin_line(p)
	var col: String = p.colour
	s.skin(line, z0, z1, col)
	var inner := Solid.rounded(float(p.w) - 0.075, float(p.floor) + 0.04, float(p.top) - 0.06, 0.18, 0.03)
	s.skin(inner, z0, z1, "worn", true)
	for k in ribs:
		var z := lerpf(z0 + 0.05, z1 - 0.05, float(k) / (ribs - 1))
		var fat := 0.05 if k in [0, ribs - 1] else 0.032
		s.skin(line, z - fat, z + fat, col, false, false, 0.028)
		for e: float in [-1.0, 1.0]:
			# The ring's own edges.
			for n in line.size():
				var a := line[n]
				var b := line[(n + 1) % line.size()]
				var d := (b - a).normalized()
				var m := Vector2(d.y, -d.x) * 0.028
				s.quad(Vector3(a.x, a.y, z + e * fat), Vector3(b.x, b.y, z + e * fat), Vector3(b.x + m.x, b.y + m.y, z + e * fat), Vector3(a.x + m.x, a.y + m.y, z + e * fat), Vector3.BACK * e)
	# Sills along the frame, and a guard rail between the wheels.
	for k: float in [-1.0, 1.0]:
		s.span(Vector3(k * 0.36, 1.03, z0 + 0.02), Vector3(k * 0.50, float(p.floor) + 0.02, z1 - 0.02), "frame", 0.01)
		s.span(Vector3(k * (float(p.w) - 0.10), float(p.floor) - 0.10, z0 + 0.05), Vector3(k * (float(p.w) - 0.03), float(p.floor) + 0.02, z1 - 0.02), col, 0.02)


static func _guards(s: Solid, p: Dictionary) -> void:
	# Mudguards and flaps over the driven wheels.
	var ax: Array = p.axles.slice(1)
	for k: float in [-1.0, 1.0]:
		var line := []
		var a0: float = ax[0]
		var a1: float = ax[-1]
		for n in 7:
			var a := PI - 0.35 - (PI / 2.0 - 0.35) * n / 6.0
			line.append(Vector2(a0 + cos(a) * 0.60, TYRE + sin(a) * 0.585))
		for n in 7:
			var a := PI / 2.0 - (PI / 2.0 - 0.35) * n / 6.0
			line.append(Vector2(a1 + cos(a) * 0.60, TYRE + sin(a) * 0.585))
		s.sheet(line, k * 0.56, k * 1.21, 0.012, "trim")
		s.span(Vector3(k * 0.60, 0.22, a1 + 0.66), Vector3(k * 1.20, 0.74, a1 + 0.675), "rubber", 0.0)


# ---------------------------------------------------------------- the machine: rear loaders

## Where a rear loader's plates run, all in the truck's own space, as (z, y).
static func rear(p: Dictionary) -> Dictionary:
	var k := 1.0 if p.body[1] > 2.5 else 0.90
	var z: float = p.body[1]
	var y: float = p.floor
	return {"k": k, "hinge": Vector2(z, float(p.top) - 0.08), "up": Vector2(z + 0.38 * k, y + 1.57 * k), "down": Vector2(z + 0.95 * k, y + 0.44 * k), "len": 0.98 * k, "r": 1.03 * k, "in": deg_to_rad(-45.0), "out": deg_to_rad(86.0), "x": 1.015 if k == 1.0 else 0.95,
		"sill": Vector2(z + 1.99 * k, y - 0.22 * k)}


static func trough(p: Dictionary) -> Array:
	var q := rear(p)
	var line := [Vector2(p.body[1], float(p.floor) + 0.02)]
	for i in 13:
		var a := lerpf(-0.62, 0.84, i / 12.0)
		line.append((q.down as Vector2) + Vector2(sin(a), -cos(a)) * float(q.r))
	line.append(q.sill)
	return line


static func tailgate(p: Dictionary) -> ArrayMesh:
	var s := Solid.new()
	var q := rear(p)
	var k: float = q.k
	var z: float = p.body[1]
	var y: float = p.floor
	var t: float = p.top
	var col: String = p.colour
	s.at = Transform3D(Basis.IDENTITY, Vector3(0, -q.hinge.y, -q.hinge.x))
	var side := PackedVector2Array()
	for v: Array in [[0.02, t - 0.02], [0.90, t + 0.04], [1.30, t - 0.06], [1.62, t - 0.42], [1.76, y + 1.30 * k], [1.80, y + 0.80 * k], [2.00, y + 0.18 * k], [2.01, y - 0.24 * k], [1.86, y - 0.36 * k], [1.30, y - 0.66 * k], [0.62, y - 0.68 * k], [0.02, y - 0.10]]:
		side.append(Vector2(z + float(v[0]) * (k if v[0] > 0.1 else 1.0), v[1]))
	var x: float = q.x
	var w: float = p.w
	for e: float in [-1.0, 1.0]:
		var liner := PackedVector2Array()
		for v in side:
			liner.append(v.lerp(Vector2(z + 1.0 * k, y + 0.6), 0.02))
		if e < 0.0:
			s.plate(side, e * x, e * (w - 0.055), col)
			s.plate(liner, e * (x - 0.004), e * x, "worn")
		else:
			# The curb side has a window of wired glass, level with where the plates press.
			var o := window_at(p)
			for part in _round_window(side, o):
				s.plate(part, x, w - 0.055, col)
			for part in _round_window(liner, o):
				s.plate(part, x - 0.004, x, "worn")
			_window_frame(s, o, x - 0.004, w - 0.03, w - 0.075)
		# Stiffeners: along the edge and across, with a grab rail and a riding step.
		for r: Array in [[0.06, y - 0.05, 0.06, t - 0.08], [0.62, y - 0.60 * k, 0.40, t - 0.05], [1.72, y - 0.35 * k, 1.60, t - 0.50]]:
			if e > 0.0 and r[0] == 0.62:
				r = [1.22, y - 0.55 * k, 1.16, t - 0.10]     # behind the window, not across it
			var a := Vector3(e * (w - 0.04), r[1], z + float(r[0]) * k)
			var b := Vector3(e * (w - 0.04), r[3], z + float(r[2]) * k)
			var d := (b - a).normalized()
			s.box(Transform3D(Basis(Vector3.RIGHT * 1.0, atan2(d.z, d.y)), (a + b) / 2.0), Vector3(0.030, a.distance_to(b) / 2.0, 0.045), col, 0.012)
		var rail := [Vector3(e * (w - 0.05), y + 0.40 * k, z + 1.93 * k), Vector3(e * (w + 0.03), y + 0.44 * k, z + 1.96 * k), Vector3(e * (w + 0.03), y + 1.10 * k, z + 1.86 * k), Vector3(e * (w - 0.05), y + 1.14 * k, z + 1.80 * k)]
		s.tube(rail, 0.017, "yellow", 8)
		s.span(Vector3(e * (w - 0.42), 0.44, z + 1.80 * k), Vector3(e * w, 0.48, z + 2.12 * k), "steel", 0.006)
		for i in 5:
			s.span(Vector3(e * (w - 0.40), 0.48, z + (1.83 + i * 0.06) * k), Vector3(e * (w - 0.02), 0.492, z + (1.85 + i * 0.06) * k), "steel", 0.0)
		s.span(Vector3(e * (w - 0.09), 0.44, z + 1.90 * k), Vector3(e * (w - 0.05), y - 0.20, z + 1.96 * k), "frame", 0.006)
	# The hood over the plates, the trough under them and the sill, worn bright.
	s.sheet([Vector2(z + 0.02, t - 0.03), Vector2(z + 0.90 * k, t + 0.03), Vector2(z + 1.30 * k, t - 0.07), Vector2(z + 1.62 * k, t - 0.43), Vector2(z + 1.74 * k, y + 1.36 * k)], -x, x, 0.02, col)
	s.box(Vector3(0, y + 1.34 * k, z + 1.755 * k), Vector3(x, 0.045, 0.03), "yellow", 0.012)
	s.sheet(trough(p), -x, x, 0.024, "worn")
	var lip: Vector2 = q.sill
	s.box(Vector3(0, lip.y - 0.035, lip.x + 0.015), Vector3(w - 0.06, 0.05, 0.035), "worn", 0.018)
	s.box(Vector3(0, lip.y - 0.30, lip.x - 0.09), Vector3(w - 0.06, 0.15, 0.03), col, 0.01)
	s.box(Vector3(0, y - 0.62 * k, z + 1.0 * k), Vector3(x, 0.03, 0.42 * k), "frame", 0.01)
	# Red and white across the back.
	for i in 12:
		var a := -w + 0.08 + i * (2.0 * w - 0.16) / 12.0
		s.span(Vector3(a, lip.y - 0.42, lip.x - 0.058), Vector3(a + (2.0 * w - 0.16) / 12.0, lip.y - 0.34, lip.x - 0.052), "red" if i % 2 == 0 else "white", 0.0)
		s.span(Vector3(a, t - 0.60, z + 1.70 * k), Vector3(a + (2.0 * w - 0.16) / 12.0, t - 0.52, z + 1.715 * k), "red" if i % 2 == 0 else "white", 0.0)
	# A tray for tools and the fixed shield in front of the slide.
	s.sheet([Vector2(z + 0.06, t - 0.06), Vector2(z + 0.30 * k, y + 1.70 * k)], -x, x, 0.02, "worn")
	return s.mesh()


static func slide(p: Dictionary) -> ArrayMesh:
	# About the lower hinge; the panel runs up and forward from it.
	var s := Solid.new()
	var q := rear(p)
	var k: float = q.k
	var d := ((q.up as Vector2) - (q.down as Vector2)).normalized()
	var turn := Basis(Vector3.RIGHT, atan2(d.x, d.y))
	var x: float = q.x - 0.03
	s.at = Transform3D(turn, Vector3.ZERO)
	s.box(Vector3(0, 0.30 * k, 0), Vector3(x, 0.30 * k, 0.045), "worn", 0.012)
	for e in 5:
		s.box(Vector3(-x + 0.12 + e * (2.0 * x - 0.24) / 4.0, 0.32 * k, 0.075), Vector3(0.022, 0.26 * k, 0.045), "yellow", 0.008)
	s.box(Vector3(0, 0.58 * k, 0.05), Vector3(x, 0.05, 0.075), "yellow", 0.015)
	s.box(Vector3(0, 0.10 * k, 0.065), Vector3(x, 0.045, 0.05), "yellow", 0.015)
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * (x + 0.005), 0.32 * k, 0.0), Vector3(0.028, 0.34 * k, 0.09), "rod", 0.008)
	s.rod(Vector3(-x, 0, 0), Vector3(x, 0, 0), 0.052, "steel", 16)
	return s.mesh()


static func sweep(p: Dictionary) -> ArrayMesh:
	# About the hinge, hanging straight down; the face that works is toward -Z.
	var s := Solid.new()
	var q := rear(p)
	var n: float = q.len
	var x: float = q.x - 0.035
	s.sheet([Vector2(0.0, -0.03), Vector2(0.03, -n * 0.4), Vector2(0.015, -n * 0.8), Vector2(-0.05, -n)], -x, x, 0.035, "worn")
	for e in 5:
		var a := -x + 0.10 + e * (2.0 * x - 0.20) / 4.0
		s.plate(PackedVector2Array([Vector2(0.03, -0.02), Vector2(0.17, -0.10), Vector2(0.19, -n * 0.45), Vector2(0.0, -n * 0.96), Vector2(0.03, -n * 0.5)]), a - 0.018, a + 0.018, "yellow")
	s.box(Vector3(0, -n + 0.02, -0.035), Vector3(x, 0.04, 0.03), "steel", 0.012)
	for e in 9:
		s.box(Vector3(-x + 0.10 + e * (2.0 * x - 0.2) / 8.0, -n - 0.005, -0.05), Vector3(0.045, 0.035, 0.022), "steel", 0.008)
	s.rod(Vector3(-x, 0, 0), Vector3(x, 0, 0), 0.062, "yellow", 16)
	return s.mesh()


static func blade(p: Dictionary) -> ArrayMesh:
	# The plate inside the body: about the middle of the floor, its face toward +Z.
	var s := Solid.new()
	var w := float(p.w) - 0.12
	var h := float(p.top) - float(p.floor) - 0.22
	s.sheet([Vector2(-0.34, h), Vector2(-0.16, h * 0.74), Vector2(-0.02, h * 0.4), Vector2(0.0, 0.03)], -w, w, 0.03, "worn")
	for e in 5:
		var a := -w + 0.12 + e * (2.0 * w - 0.24) / 4.0
		s.plate(PackedVector2Array([Vector2(-0.02, 0.02), Vector2(-0.04, h * 0.4), Vector2(-0.36, h), Vector2(-0.52, h * 0.7), Vector2(-0.60, 0.02)]), a - 0.02, a + 0.02, "yellow")
	s.span(Vector3(-w, 0.0, -0.75), Vector3(w, 0.08, 0.0), "yellow", 0.02)
	return s.mesh()


static func tipper(p: Dictionary) -> ArrayMesh:
	# Hangs behind the sill about the shaft it turns on.
	var s := Solid.new()
	s.rod(Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0), 0.032, "steel", 12)
	for e: float in [-0.24, 0.24]:
		s.sheet([Vector2(0.0, 0.0), Vector2(0.07, -0.06), Vector2(0.07, -0.52)], e - 0.03, e + 0.03, 0.03, "yellow")
	s.box(Vector3(0, -0.20, 0.10), Vector3(0.29, 0.13, 0.016), "yellow", 0.006)
	for i in 5:
		s.box(Vector3(-0.22 + i * 0.11, -0.055, 0.125), Vector3(0.022, 0.045, 0.012), "steel", 0.005)
	s.box(Vector3(0, -0.50, 0.10), Vector3(0.29, 0.03, 0.02), "steel", 0.008)
	return s.mesh()


# ---------------------------------------------------------------- the machine: side loader

static func rail(top: float) -> Array:
	# The line the lift runs on, (x out from the mast, y), and how it bends over at the top.
	var line := []
	for i in 6:
		line.append(Vector2(0.0, lerpf(0.62, top - 0.42, i / 5.0)))
	for i in range(1, 9):
		var a := deg_to_rad(118.0) * i / 8.0
		line.append(Vector2(-0.40 + cos(a) * 0.40, top - 0.42 + sin(a) * 0.40))
	return line


static func mast(p: Dictionary) -> ArrayMesh:
	var s := Solid.new()
	var line := rail(float(p.top) + 0.12)
	for z: float in [-0.20, 0.20]:
		var pts := []
		for v: Vector2 in line:
			pts.append(Vector3(v.x - 0.05, v.y, z))
		s.tube(pts, 0.036, "yellow", 8)
	for y: float in [0.70, 1.35, 2.0, 2.65]:
		s.box(Vector3(-0.06, y, 0), Vector3(0.025, 0.045, 0.20), "yellow", 0.01)
	# The beam it goes out on.
	s.box(Vector3(-1.25, 0.72, 0), Vector3(1.22, 0.075, 0.075), "rod", 0.01)
	s.box(Vector3(-0.06, 0.60, 0), Vector3(0.09, 0.09, 0.24), "yellow", 0.02)
	return s.mesh()


static func grabber(side: float) -> ArrayMesh:
	# One of the two arms that close round a cart, about its own pin; +X is away from the truck.
	var s := Solid.new()
	var pts := []
	for i in 9:
		var t := i / 8.0
		pts.append(Vector3(0.05 + t * 0.60, 0, side * (0.02 + sin(t * PI * 0.92) * 0.20)))
	for y: float in [-0.09, 0.09]:
		var q := []
		for v: Vector3 in pts:
			q.append(v + Vector3(0, y, 0))
		s.tube(q, 0.020, "yellow", 8)
	var belt := []
	for i in pts.size():
		belt.append((pts[i] as Vector3) - Vector3(0, 0, side * 0.028))
	for i in belt.size() - 1:
		var a: Vector3 = belt[i]
		var b: Vector3 = belt[i + 1]
		var d := (b - a).normalized()
		s.box(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (a + b) / 2.0), Vector3(a.distance_to(b) / 2.0 + 0.008, 0.085, 0.009), "rubber", 0.004)
	s.rod(Vector3(0.05, -0.14, 0), Vector3(0.05, 0.14, 0), 0.03, "steel", 12)
	return s.mesh()


static func carriage() -> ArrayMesh:
	var s := Solid.new()
	s.box(Vector3(0.02, 0, 0), Vector3(0.035, 0.17, 0.26), "yellow", 0.015)
	for z: float in [-0.20, 0.20]:
		for y: float in [-0.12, 0.12]:
			s.rod(Vector3(-0.05, y, z - 0.045), Vector3(-0.05, y, z + 0.045), 0.036, "steel", 12)
	s.box(Vector3(0.06, 0, 0), Vector3(0.02, 0.10, 0.20), "rubber", 0.01)
	return s.mesh()


## The open box behind the cab that a side or front loader is filled through.
static func hopper_box(s: Solid, p: Dictionary, z0: float, z1: float, top: float) -> void:
	var w := float(p.w) - 0.02
	var y: float = p.floor
	var col: String = p.colour
	var o := window_at(p)
	for k: float in [-1.0, 1.0]:
		if k < 0.0:
			s.plate(PackedVector2Array([Vector2(z0, y - 0.05), Vector2(z0, top - 0.10), Vector2(z0 + 0.12, top), Vector2(z1, top), Vector2(z1, y - 0.05)]), k * (w - 0.05), k * w, col)
			s.span(Vector3(k * (w - 0.058), y, z0 + 0.03), Vector3(k * (w - 0.052), top - 0.02, z1), "worn", 0.0)
		else:
			# The curb side has a window of wired glass in it.
			var a := o.position
			var b := o.end
			s.plate(PackedVector2Array([Vector2(z0, y - 0.05), Vector2(z0, top - 0.10), Vector2(z0 + 0.12, top), Vector2(a.x, top), Vector2(a.x, y - 0.05)]), w - 0.05, w, col)
			s.plate(PackedVector2Array([Vector2(b.x, y - 0.05), Vector2(b.x, top), Vector2(z1, top), Vector2(z1, y - 0.05)]), w - 0.05, w, col)
			s.plate(PackedVector2Array([Vector2(a.x, y - 0.05), Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, y - 0.05)]), w - 0.05, w, col)
			s.plate(PackedVector2Array([Vector2(a.x, b.y), Vector2(a.x, top), Vector2(b.x, top), Vector2(b.x, b.y)]), w - 0.05, w, col)
			for q: Array in [[z0 + 0.03, y, a.x, top - 0.02], [b.x, y, z1, top - 0.02], [a.x, y, b.x, a.y], [a.x, b.y, b.x, top - 0.02]]:
				s.span(Vector3(w - 0.058, q[1], q[0]), Vector3(w - 0.052, q[3], q[2]), "worn", 0.0)
			_window_frame(s, o, w - 0.055, w + 0.018, w - 0.03)
		for i in 4:
			var z := lerpf(z0 + 0.05, z1 - 0.05, i / 3.0)
			s.span(Vector3(k * w, y, z - 0.03), Vector3(k * (w + 0.03), top - 0.04, z + 0.03), col, 0.01)
		s.rod(Vector3(k * (w - 0.025), top, z0 + 0.12), Vector3(k * (w - 0.025), top, z1), 0.035, col, 10)
		s.span(Vector3(k * 0.36, 1.03, z0 + 0.02), Vector3(k * 0.50, y + 0.02, z1), "frame", 0.0)
	s.span(Vector3(-w, y - 0.05, z0 - 0.03), Vector3(w, top - 0.08, z0 + 0.03), col, 0.01)
	s.span(Vector3(-w + 0.05, y, z0 + 0.03), Vector3(w - 0.05, top - 0.12, z0 + 0.036), "worn", 0.0)
	s.span(Vector3(-w, y - 0.05, z0), Vector3(w, y, z1), "worn", 0.0)


## An outline with a window cut out of it, in four pieces.
static func _round_window(line: PackedVector2Array, o: Rect2) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for r: Rect2 in [Rect2(-20, -20, o.position.x + 20, 40), Rect2(o.end.x, -20, 40, 40), Rect2(o.position.x, -20, o.size.x, o.position.y + 20), Rect2(o.position.x, o.end.y, o.size.x, 40)]:
		out.append_array(Geometry2D.intersect_polygons(line, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])))
	return out


## The frame round it from x0 to x1, and the wire in the glass at `at`.
static func _window_frame(s: Solid, o: Rect2, x0: float, x1: float, at: float) -> void:
	var a := o.position
	var b := o.end
	for q: Array in [[a.x - 0.03, a.y - 0.03, b.x + 0.03, a.y + 0.012], [a.x - 0.03, b.y - 0.012, b.x + 0.03, b.y + 0.03], [a.x - 0.03, a.y, a.x + 0.012, b.y], [b.x - 0.012, a.y, b.x + 0.03, b.y]]:
		s.span(Vector3(x0, q[1], q[0]), Vector3(x1, q[3], q[2]), "trim", 0.004)
	for i in 5:
		var z := lerpf(a.x, b.x, (i + 1) / 6.0)
		s.rod(Vector3(at, a.y, z), Vector3(at, b.y, z), 0.0012, "steel", 4)
	for i in 5:
		var h := lerpf(a.y, b.y, (i + 1) / 6.0)
		s.rod(Vector3(at, h, a.x), Vector3(at, h, b.x), 0.0012, "steel", 4)


## The window in the curb side of the hopper, as (z, y): of a rear loader where the plates press, of the others by the
## body, clear of the arm.
static func window_at(p: Dictionary) -> Rect2:
	if p.type == "rear":
		var k: float = rear(p).k
		return Rect2(float(p.body[1]) + 0.12 * k, float(p.floor) - 0.36 * k, 0.98 * k, 1.10 * k)
	var z0 := hopper_front(p)
	var z1: float = float(p.body[0]) + 0.04
	var a := lerpf(z0 + 0.05, z1 - 0.05, 2.0 / 3.0) + 0.07
	return Rect2(a, float(p.floor) + 0.22, z1 - 0.12 - a, 0.95)


static func window(p: Dictionary) -> ArrayMesh:
	var o := window_at(p)
	var s := Solid.new()
	var x := float(p.w) - (0.080 if p.type == "rear" else 0.035)
	s.span(Vector3(x - 0.006, o.position.y, o.position.x), Vector3(x, o.end.y, o.end.x), "white", 0.0)
	if p.type == "rear":
		# It hangs on the tailgate.
		var q := rear(p)
		var t := Transform3D(Basis.IDENTITY, Vector3(0, -(q.hinge as Vector2).y, -(q.hinge as Vector2).x))
		for i in s.v.size():
			s.v[i] = t * s.v[i]
	return s.mesh(Solid.glass())


static func ram(p: Dictionary) -> ArrayMesh:
	# The packing plate of a side or front loader; its face is at z = 0, toward +Z.
	var s := Solid.new()
	var w := float(p.w) - 0.10
	var h := 1.05
	s.box(Vector3(0, h / 2.0 + 0.02, -0.03), Vector3(w, h / 2.0, 0.03), "worn", 0.01)
	s.box(Vector3(0, h + 0.03, -0.06), Vector3(w, 0.05, 0.07), "yellow", 0.015)
	s.box(Vector3(0, 0.05, -0.06), Vector3(w, 0.05, 0.07), "yellow", 0.015)
	for e in 4:
		s.box(Vector3(-w + 0.25 + e * (2.0 * w - 0.5) / 3.0, h / 2.0, 0.012), Vector3(0.05, h / 2.0 - 0.08, 0.016), "steel", 0.008)
	return s.mesh()


## The cover that is drawn out behind that plate, from the hopper's front wall: a metre of it, from z = 0 toward -Z,
## to be made as long as the plate has gone. Nothing stiff fits there, for the driver sits on the other side of the wall.
static func cover(p: Dictionary) -> ArrayMesh:
	var s := Solid.new()
	var w := float(p.w) - 0.10
	s.span(Vector3(-w, 1.03, -1.0), Vector3(w, 1.07, 0.0), "worn", 0.0)
	return s.mesh()


## Where the hopper of a side or front loader begins.
static func hopper_front(p: Dictionary) -> float:
	return -2.62 if p.type == "side" else -2.86


static func back_door(p: Dictionary) -> ArrayMesh:
	# The domed door of a side or front loader, about its top hinge.
	var s := Solid.new()
	var line := _skin_line(p)
	var col: String = p.colour
	var y: float = float(p.top) - 0.08
	s.at = Transform3D(Basis.IDENTITY, Vector3(0, -y, 0))
	s.skin(line, 0.03, 0.30, col)
	s.skin(line, 0.03, 0.10, col, false, false, 0.03)
	var mid := Vector2(0, (float(p.floor) + float(p.top)) / 2.0)
	var rings := [[1.0, 0.30], [0.90, 0.40], [0.62, 0.47], [0.0, 0.49]]
	s.use(col)
	for i in 3:
		for k in line.size():
			var a := line[k] - mid
			var b := line[(k + 1) % line.size()] - mid
			var q := [[a, i], [b, i], [b, i + 1], [a, i + 1]]
			var pts := []
			var nn := []
			for e: Array in q:
				var r: Array = rings[e[1]]
				var v: Vector2 = mid + (e[0] as Vector2) * float(r[0])
				pts.append(Vector3(v.x, v.y, r[1]))
				nn.append(Vector3((e[0] as Vector2).x * float(r[0]) * 0.35, (e[0] as Vector2).y * float(r[0]) * 0.35, 1.0).normalized())
			s.quad4(pts, nn)
	for x: float in [-0.62, 0.62]:
		s.span(Vector3(x - 0.04, float(p.floor) + 0.10, 0.42), Vector3(x + 0.04, float(p.top) - 0.20, 0.50), col, 0.02)
	for i in 12:
		var w := float(p.w) - 0.16
		var a := -w + i * w / 6.0
		s.span(Vector3(a, float(p.floor) + 0.16, 0.455), Vector3(a + w / 6.0, float(p.floor) + 0.27, 0.505), "red" if i % 2 == 0 else "white", 0.0)
	s.span(Vector3(-0.9, float(p.floor) - 0.16, 0.02), Vector3(0.9, float(p.floor) - 0.05, 0.22), "frame", 0.02)
	return s.mesh()


# ---------------------------------------------------------------- the machine: front loader

static func fork_pivot(_p: Dictionary) -> Vector2:
	return Vector2(-2.30, 2.12)


static func fork_shaft(p: Dictionary) -> Vector2:
	return Vector2(-float(p.l) - 0.62, 0.72)


static func arms(p: Dictionary) -> ArrayMesh:
	# Both arms and the shaft between them, about the pivot behind the cab.
	var s := Solid.new()
	var c := fork_pivot(p)
	var f := fork_shaft(p)
	var l: float = p.l
	s.at = Transform3D(Basis.IDENTITY, Vector3(0, -c.y, -c.x))
	for k: float in [-1.0, 1.0]:
		var line := [c, Vector2(c.x - 0.30, 2.62), Vector2(-l + 1.0, 2.74), Vector2(-l - 0.10, 2.62), Vector2(-l - 0.42, 2.22), Vector2(-l - 0.60, 1.30), f]
		s.sheet(line, k * 1.20, k * 1.31, 0.23, "tan")
		s.sheet(line, k * 1.195, k * 1.315, 0.12, "yellow")
		s.rod(Vector3(k * 1.10, c.y, c.x), Vector3(k * 1.36, c.y, c.x), 0.13, "steel", 20)
		s.rod(Vector3(k * 1.18, f.y, f.x), Vector3(k * 1.34, f.y, f.x), 0.12, "steel", 20)
	s.rod(Vector3(-1.2, f.y, f.x), Vector3(1.2, f.y, f.x), 0.065, "worn", 16)
	return s.mesh()


static func forks() -> ArrayMesh:
	# About the shaft, reaching forward.
	var s := Solid.new()
	for k: float in [-0.98, 0.98]:
		s.plate(PackedVector2Array([Vector2(0.10, 0.09), Vector2(0.10, -0.09), Vector2(-1.25, -0.055), Vector2(-1.32, -0.02), Vector2(-1.25, 0.0)]), k - 0.035, k + 0.035, "worn")
		s.box(Vector3(k, 0, 0), Vector3(0.09, 0.12, 0.12), "yellow", 0.03)
	s.rod(Vector3(-1.05, 0, 0), Vector3(1.05, 0, 0), 0.085, "yellow", 16)
	s.box(Vector3(0, 0.30, 0.04), Vector3(0.85, 0.02, 0.03), "rubber", 0.01)
	return s.mesh()


# ---------------------------------------------------------------- everything that does not move

static func hull(p: Dictionary) -> ArrayMesh:
	var s := Solid.new()
	var z0: float = p.body[0]
	var z1: float = p.body[1]
	_chassis(s, p, z1 + (-0.04 if p.type == "rear" else 0.42))
	_guards(s, p)
	_shell(s, p, z0, z1, 6 if p.type != "rear" else (6 if z1 > 2.5 else 5))
	var w: float = p.w
	var t: float = p.top
	var line := _skin_line(p)
	var low: bool = p.cab == "low"
	var cab_back: float = -float(p.l) + (2.0 if low else 2.94)
	match p.type:
		"rear":
			s.wall(line, z0, z0 + 0.04, p.colour)
			# Between the cab and the body: oil tank with its glass, the exhaust, hoses going back.
			s.span(Vector3(-0.95, 1.08, cab_back + 0.10), Vector3(-0.35, 1.95, z0 - 0.08), "trim", 0.04)
			s.rod(Vector3(-0.90, 1.35, cab_back + 0.09), Vector3(-0.90, 1.75, cab_back + 0.09), 0.018, "#c7a03a:0.1", 8)
			for k: float in [-1.0, 1.0]:
				s.tube([Vector3(k * (w - 0.18), t - 0.02, z0), Vector3(k * (w - 0.18), t + 0.02, z0 + 0.2), Vector3(k * (w - 0.18), t + 0.02, z1 - 0.1)], 0.020, "hose", 8)
				s.tube([Vector3(k * (w - 0.24), t - 0.02, z0), Vector3(k * (w - 0.24), t + 0.02, z0 + 0.2), Vector3(k * (w - 0.24), t + 0.02, z1 - 0.1)], 0.020, "hose", 8)
				s.box(Vector3(k * (w - 0.26), t - 0.03, z1 - 0.06), Vector3(0.10, 0.09, 0.07), "frame", 0.02)
		"side":
			hopper_box(s, p, hopper_front(p), z0 + 0.04, 3.05)
			s.sheet([Vector2(z0 - 0.02, 3.05), Vector2(z0 + 0.06, t - 0.03)], -w + 0.05, w - 0.05, 0.03, p.colour)
			# The arm's own frame, under the hopper.
			for z: float in [-1.95, -1.35]:
				s.span(Vector3(-1.05, 0.55, z - 0.05), Vector3(1.10, 0.66, z + 0.05), "frame", 0.01)
			s.span(Vector3(0.30, 0.60, -1.78), Vector3(1.16, 0.84, -1.52), "yellow", 0.02)
			s.span(Vector3(-1.16, 1.24, -2.86), Vector3(-0.55, 2.10, -2.66), "trim", 0.03)
		"front":
			hopper_box(s, p, hopper_front(p), z0 + 0.04, 3.30)
			s.sheet([Vector2(z0 - 0.02, 3.30), Vector2(z0 + 0.10, t - 0.03)], -w + 0.05, w - 0.05, 0.03, p.colour)
			# A shield over the cab for what misses, and the arms' bearings.
			s.sheet([Vector2(-2.86, 3.30), Vector2(-3.02, 3.02), Vector2(-3.6, 2.98)], -w + 0.10, w - 0.10, 0.02, p.colour)
			var c := fork_pivot(p)
			for k: float in [-1.0, 1.0]:
				s.span(Vector3(k * 0.60, c.y - 0.16, c.x - 0.16), Vector3(k * 1.19, c.y + 0.16, c.x + 0.16), "frame", 0.03)
				s.span(Vector3(k * 1.06, 1.0, c.x - 0.13), Vector3(k * 1.19, c.y, c.x + 0.13), "frame", 0.02)
	# Exhaust stack with a heat shield, beside the cab.
	var ex := Vector3(-w + 0.18 if p.type != "side" else -w + 0.10, 0, cab_back + (0.14 if p.type == "rear" and low else (0.16 if not low else 0.10)))
	if p.type != "front":
		s.tube([ex + Vector3(0.2, 0.95, 0), ex + Vector3(0, 1.10, 0), ex + Vector3(0, 1.55, 0), ex + Vector3(0, t + 0.05, 0), ex + Vector3(0, t + 0.20, 0.10)], [0.055, 0.055, 0.055, 0.055, 0.058], "chrome", 14)
		s.rod(ex + Vector3(0, 1.45, 0), ex + Vector3(0, 2.5, 0), 0.095, "worn", 18)
		for k in 8:
			s.rod(ex + Vector3(0, 1.52 + k * 0.125, 0), ex + Vector3(0, 1.55 + k * 0.125, 0), 0.100, "#0b0b0c:0.9", 18)
	# Side underrun rails, a broom and a shovel on the body, a tool box.
	var g0: float = float(p.axles[0]) + (2.15 if low else 1.95)
	var g1: float = float(p.axles[1]) - 0.75
	if g1 - g0 > 0.5 and p.type != "side":
		for k: float in [-1.0, 1.0]:
			for y: float in [0.56, 0.82]:
				s.span(Vector3(k * 1.12, y - 0.045, g0), Vector3(k * 1.15, y + 0.045, g1), "steel", 0.01)
			for z: float in [g0 + 0.2, g1 - 0.2]:
				s.span(Vector3(k * 1.04, 0.50, z - 0.03), Vector3(k * 1.12, 1.10, z + 0.03), "frame", 0.0)
	if p.type == "rear":
		var bz := lerpf(z0, z1, 0.45)
		s.rod(Vector3(w + 0.055, 1.42, bz - 0.85), Vector3(w + 0.055, 1.42, bz + 0.60), 0.014, "#8a6a3c:0.7", 8)
		s.box(Vector3(w + 0.055, 1.42, bz + 0.72), Vector3(0.03, 0.17, 0.045), "#2c4a7a:0.9", 0.01)
		s.rod(Vector3(w + 0.055, 1.62, bz - 0.75), Vector3(w + 0.055, 1.62, bz + 0.45), 0.015, "#8a6a3c:0.7", 8)
		s.box(Vector3(w + 0.055, 1.62, bz + 0.62), Vector3(0.012, 0.12, 0.17), "steel", 0.01)
		for z: float in [bz - 0.5, bz + 0.25]:
			s.span(Vector3(w, 1.36, z - 0.02), Vector3(w + 0.085, 1.68, z + 0.02), "trim", 0.0)
	return s.mesh()
