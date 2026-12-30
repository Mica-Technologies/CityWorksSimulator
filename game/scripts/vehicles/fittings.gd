class_name Fittings
## The small things that make a truck look like one from an arm's length, drawn into the mesh of whatever carries them:
## chains, straps, latches, hinges, rings, hoses and winches. All of it costs no draw of its own. What only shows from near by
## is left out of the simpler version for farther off, see FineSolid.

const CHAIN := "#a59a76:0.42:0.75:0.7"
const ROPE := "#6d6f70:0.45:0.7:0.8"
const CAST := "#33363a:0.62:0.3:0.9"
const STEEL := "#8f9396:0.42:0.75:0.7"
const INK := "#0d0d0d:0.6:0.0:0.3"
const PAPER := "#e4e3dc:0.5:0.0:0.4"
const WEB := "#d9a10c:0.85:0.0:0.6"


## A place on something that faces `out`, for lettering and labels: there -Z is out and +Y is up.
static func facing(at: Vector3, out: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.9 else Vector3.FORWARD), at)


## Lettering on a side, `cap` metres high.
static func words(s: FineSolid, at: Vector3, out: Vector3, text: String, cap: float, what := INK, most := 0.0) -> void:
	var was := s.at
	s.at = s.at * facing(at, out)
	s.text(what, text, cap, Vector3.ZERO, most)
	s.at = was


## A plate with a line or two on it.
static func plate(s: FineSolid, at: Vector3, out: Vector3, half: Vector2, what: String, rows: Array) -> void:
	var was := s.at
	var l := s.level
	s.level = FineSolid.NEAR
	s.at = s.at * facing(at, out)
	s.label(Vector3(0, 0, -0.0012), half, what, rows)
	s.at = was
	s.level = l


## A line that hangs between two places.
static func hang(a: Vector3, b: Vector3, drop: float, n := 10) -> Array:
	var out := []
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(b, t) - Vector3(0, drop * 4.0 * t * (1.0 - t), 0))
	return out


## A chain along a line: links, each a quarter turn from the last. From farther off it is a rod.
static func chain(s: FineSolid, pts: Array, long := 0.034, thick := 0.0042, what := CHAIN) -> void:
	var was := s.level
	if was != FineSolid.NEAR:
		s.level = FineSolid.FAR
		s.tube(pts, thick * 1.7, what, 4)
	if was == FineSolid.FAR:
		s.level = was
		return
	s.level = FineSolid.NEAR
	var pitch := long - thick * 2.0
	var at := 0.0
	var k := 0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		var d := (b - a) / maxf(l, 0.0001)
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		while at < l:
			var x := side if k % 2 == 0 else d.cross(side)
			var mid := a + d * at
			var ring := []
			for q: Vector2 in [Vector2(-0.5, 0.0), Vector2(-0.32, 0.30), Vector2(0.32, 0.30), Vector2(0.5, 0.0), Vector2(0.32, -0.30), Vector2(-0.32, -0.30), Vector2(-0.5, 0.0)]:
				ring.append(mid + d * q.x * long + x * q.y * long)
			s.tube(ring, thick, what, 4, false)
			at += pitch
			k += 1
		at -= l
	s.level = was


## A ring to tie to, hanging from a strap welded on: `out` is off the surface, `down` the way it lies.
static func ring(s: FineSolid, at: Vector3, out: Vector3, down: Vector3, r := 0.032, what := STEEL) -> void:
	var side := out.cross(down).normalized()
	var line := []
	for i in 13:
		var a := TAU * i / 12.0
		line.append(at + down * (r * 0.75 - cos(a) * r) + side * sin(a) * r + out * 0.012)
	s.tube(line, r * 0.20, what, 5, false)
	s.box(Transform3D(Basis(side, out, side.cross(out)), at + out * 0.010), Vector3(r * 0.55, 0.012, r * 0.34), what, 0.004)


## A latch in a door: a tray let into it, the paddle to pull and the lock.
static func latch(s: FineSolid, at: Vector3, out: Vector3, wide := 0.062) -> void:
	var was := s.at
	var l := s.level
	s.at = s.at * facing(at, out)
	s.box(Vector3(0, 0, -0.002), Vector3(wide, 0.040, 0.004), "chrome", 0.003)
	s.level = FineSolid.NEAR
	s.box(Vector3(0, 0.002, -0.0055), Vector3(wide - 0.012, 0.028, 0.0008), "#3a3c3e:0.5:0.6:0.5", 0.0)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 0.006, -0.0095)), Vector3(wide - 0.018, 0.019, 0.003), "chrome", 0.0025)
	s.rod(Vector3(wide * 0.62, -0.017, -0.004), Vector3(wide * 0.62, -0.017, -0.010), 0.0065, "steel", 10)
	s.box(Vector3(wide * 0.62, -0.017, -0.0102), Vector3(0.0008, 0.004, 0.0004), INK, 0.0)
	s.at = was
	s.level = l


## A hinge along a line, with its pin and the leaves screwed on.
static func hinge(s: FineSolid, a: Vector3, b: Vector3, out: Vector3, r := 0.007, what := STEEL) -> void:
	s.rod(a, b, r, what, 8)
	var d := (b - a).normalized()
	var side := d.cross(out).normalized()
	var l := s.level
	s.level = FineSolid.NEAR
	for i in 3:
		s.rod(a.lerp(b, (i + 1) / 4.0) - d * 0.0008, a.lerp(b, (i + 1) / 4.0) + d * 0.0008, r * 1.06, INK, 8)
	for e: float in [-1.0, 1.0]:
		for t: float in [0.2, 0.8]:
			s.bolt(a.lerp(b, t) + side * e * r * 2.6, out, r * 0.5, what)
	s.level = l


## A hose in its fittings, from one place to another.
static func hose(s: FineSolid, pts: Array, r := 0.011, what := "hose") -> void:
	s.tube(pts, r, what, 7)
	var l := s.level
	s.level = FineSolid.NEAR
	for q: Array in [[pts[0], pts[1]], [pts[-1], pts[-2]]]:
		var d := ((q[1] as Vector3) - (q[0] as Vector3)).normalized()
		s.rod(q[0], (q[0] as Vector3) + d * r * 3.0, r * 1.45, STEEL, 6)
		s.rod((q[0] as Vector3) + d * r * 3.0, (q[0] as Vector3) + d * r * 5.5, r * 1.22, STEEL, 8)
	s.level = l


## A flat strap along a line, `way` across it. Its edges are sewn.
static func strap(s: FineSolid, pts: Array, way: Vector3, half := 0.025, what := WEB) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := (b - a).normalized()
		var o := d.cross(way).normalized()
		s.box(Transform3D(Basis(way, o, way.cross(o)), (a + b) / 2.0), Vector3(half, 0.0016, a.distance_to(b) / 2.0 + 0.001), what, 0.0)


## A strap rolled up, its axis along `axis`.
static func roll(s: FineSolid, mid: Vector3, axis: Vector3, r: float, half := 0.025, what := WEB) -> void:
	var line := []
	for i in 7:
		line.append(Vector2(r - 0.004 * (i % 2), lerpf(-half, half, i / 6.0)))
	s.turned(mid, axis, line, what, 20)
	for e: float in [-1.0, 1.0]:
		var l := []
		for i in 9:
			l.append(Vector2(r * (1.0 - i / 8.0), half * e - 0.0015 * e * (i % 2)))
		if e < 0.0:
			l.reverse()
		s.turned(mid, axis, l, what, 20, true)


## The ratchet of a strap: two cheeks, the spool and the handle with its grip.
static func ratchet(s: FineSolid, at: Transform3D) -> void:
	var was := s.at
	s.at = s.at * at
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * 0.031, 0.012, 0.0), Vector3(0.0018, 0.013, 0.055), STEEL, 0.001)
		s.turned(Vector3(e * 0.033, 0.018, -0.020), Vector3.RIGHT * e, [Vector2(0.020, 0.0), Vector2(0.020, 0.003), Vector2(0.0, 0.003)], STEEL, 12)
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(e * 0.0365, 0.033, 0.0325)), Vector3(0.0018, 0.008, 0.057), STEEL, 0.001)
	s.rod(Vector3(-0.034, 0.018, -0.020), Vector3(0.034, 0.018, -0.020), 0.010, WEB, 10)
	s.rod(Vector3(-0.034, 0.012, 0.045), Vector3(0.034, 0.012, 0.045), 0.005, STEEL, 6)
	s.rod(Vector3(-0.042, 0.048, 0.085), Vector3(0.042, 0.048, 0.085), 0.009, "black", 10)
	s.at = was


## A drum with wire rope wound on it, between two plates, its motor on one side and the clutch on the other. The drum lies
## across, `half` wide.
static func winch(s: FineSolid, mid: Vector3, half: float, r: float) -> void:
	var was := s.level
	var coil := []
	var n := int(half * 2.0 / 0.017)
	for i in n:
		var x := lerpf(-half, half, float(i) / n)
		var p := half * 2.0 / n
		# The top layer stops short, where the last of the rope was wound.
		var up := r if x < half * 0.35 else r - 0.013
		for q: Vector2 in [Vector2(-0.006, 0.05), Vector2(0.0, 0.5), Vector2(-0.006, 0.95)]:
			coil.append(Vector2(up + q.x, x + p * q.y))
	s.level = FineSolid.NEAR if was != FineSolid.FAR else was
	s.turned(mid, Vector3.RIGHT, coil, ROPE, 18)
	if was == FineSolid.ALL:
		s.level = FineSolid.FAR
		s.rod(mid - Vector3(half, 0, 0), mid + Vector3(half, 0, 0), r, ROPE, 10)
	s.level = was
	for e: float in [-1.0, 1.0]:
		var o := Vector3.RIGHT * e
		var p := mid + o * half
		s.turned(p, o, [Vector2(r * 1.62, 0.0), Vector2(r * 1.66, 0.003), Vector2(r * 1.66, 0.011), Vector2(r * 1.58, 0.015), Vector2(r * 0.7, 0.015), Vector2(r * 0.62, 0.030), Vector2(0.0, 0.030)], CAST, 24)
		s.turned(p, -o, [Vector2(r * 1.62, 0.0), Vector2(r, 0.0)], CAST, 24)
		s.box(p + Vector3(e * 0.022, -r * 0.95, 0), Vector3(0.007, r * 0.95, r * 1.25), CAST, 0.003)
		s.box(p + Vector3(e * 0.040, -r * 1.86, 0), Vector3(0.030, 0.006, r * 1.35), CAST, 0.003)
		for i in 6:
			var a := TAU * i / 6.0
			s.bolt(p + o * 0.015 + Vector3(0, cos(a), sin(a)) * r * 1.25, o, 0.007)
		for z: float in [-1.0, 1.0]:
			s.bolt(p + Vector3(e * 0.050, -r * 1.80, z * r * 1.1), Vector3.UP, 0.009)
	# The gears in their case, with ribs, and the motor with two hoses.
	var g := mid + Vector3(half + 0.030, 0, 0)
	s.turned(g, Vector3.RIGHT, [Vector2(r * 1.25, 0.0), Vector2(r * 1.30, 0.008), Vector2(r * 1.30, 0.070), Vector2(r * 1.15, 0.088), Vector2(r * 0.80, 0.092), Vector2(r * 0.72, 0.185), Vector2(r * 0.62, 0.195), Vector2(0.0, 0.195)], CAST, 20)
	s.level = FineSolid.NEAR if was != FineSolid.FAR else was
	for i in 12:
		var a := TAU * i / 12.0
		var o := Vector3(0, cos(a), sin(a))
		s.box(Transform3D(Basis(Vector3.RIGHT, a), g + Vector3(0.040, 0, 0) + o * r * 1.30), Vector3(0.026, 0.008, 0.004), CAST, 0.002)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		s.bolt(g + Vector3(0.195, cos(a) * r * 0.42, sin(a) * r * 0.42), Vector3.RIGHT, 0.007)
	s.level = was
	for z: float in [-0.35, 0.35]:
		hose(s, [g + Vector3(0.150, r * 0.55, z * r), g + Vector3(0.155, r * 1.25, z * r), g + Vector3(0.14, r * 1.45, z * r - r * 0.7), g + Vector3(0.10, r * 0.5, z * r - r * 1.9), g + Vector3(0.08, -r * 1.7, z * r - r * 2.0)], 0.010)
	# The clutch: a sleeve and a red handle.
	var c := mid - Vector3(half + 0.030, 0, 0)
	s.turned(c, Vector3.LEFT, [Vector2(r * 0.85, 0.0), Vector2(r * 0.85, 0.035), Vector2(r * 0.55, 0.045), Vector2(r * 0.55, 0.080), Vector2(0.0, 0.084)], CAST, 18)
	s.rod(c + Vector3(-0.060, 0, 0), c + Vector3(-0.066, r * 1.35, -r * 0.75), 0.007, STEEL, 7)
	s.turned(c + Vector3(-0.066, r * 1.35, -r * 0.75), Vector3(0, 0.87, -0.49), [Vector2(0.0, -0.018), Vector2(0.014, -0.012), Vector2(0.017, 0.0), Vector2(0.014, 0.012), Vector2(0.0, 0.018)], "red", 10)


## Weld along a line: a low bead.
static func bead(s: FineSolid, a: Vector3, b: Vector3, r := 0.004, what := "#77756f:0.55:0.5:0.9") -> void:
	s.tube([a, b], r, what, 5, false)


## A work lamp on its bracket: LEDs in a finned case, looking along `way`.
static func work_lamp(s: FineSolid, at: Vector3, way: Vector3, half := Vector2(0.055, 0.040)) -> void:
	var was := s.at
	var l := s.level
	s.at = s.at * facing(at, way)
	s.box(Vector3(0, 0, 0.012), Vector3(half.x, half.y, 0.020), CAST, 0.006)
	s.box(Vector3(0, 0, -0.0088), Vector3(half.x - 0.007, half.y - 0.007, 0.0012), "#c9ccc8:0.12:0.3:0.2", 0.0)
	s.level = FineSolid.NEAR
	for x in 3:
		for y in 2:
			s.turned(Vector3((x - 1) * half.x * 0.58, (y - 0.5) * half.y * 0.85, -0.0102), Vector3.FORWARD, [Vector2(half.y * 0.32, 0.0), Vector2(half.y * 0.20, 0.0004), Vector2(0.0, 0.0008)], "#eef0ea:0.08:0.5:0.0", 10)
	for i in 5:
		s.box(Vector3((i - 2) * half.x * 0.42, 0, 0.038), Vector3(0.002, half.y * 0.85, 0.008), CAST, 0.0)
	s.level = l
	s.box(Vector3(0, -half.y - 0.012, 0.018), Vector3(half.x * 0.35, 0.014, 0.004), CAST, 0.002)
	s.at = was


## A looking glass that faces +Z of `on`, `half` its size. It bends a little, or much for the small wide one, so that it
## shows the sky, the road and the side of the truck at once: see the end of dpw.gdshaderinc. `flank` is how far from the
## middle of the truck its side is, for a mirror out on its arm; without it there are no lanes in the picture either.
## `up` is how far its picture is tipped, so that the horizon is in it for eyes above it.
static func mirror(s: Solid, on: Transform3D, half: Vector2, bend := 0.12, flank := 0.0, up := 0.0) -> void:
	var was := s.at
	s.at = s.at * on
	s.use("mirror")
	s._u.y = flank
	const N := 4
	var most := maxf(half.x, half.y)
	for i in N:
		for j in N:
			var p := []
			var q := []
			for c: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var at := (c / N * 2.0 - Vector2.ONE) * half
				p.append(Vector3(at.x, at.y, 0.0))
				q.append(Vector3(at.x / most * bend, at.y / most * bend + up, 1.0).normalized())
			s.quad4(p, q)
	s._last = ""
	s.at = was
