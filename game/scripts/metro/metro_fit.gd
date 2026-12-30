class_name MetroFit
extends RefCounted
## What a train is fitted out with, in it and on it: benches, poles and straps, frames round the windows, cards and signs, the
## gear under the floor, the front. All of it goes into the one mesh of the car (MetroCars), most only into the version for
## whoever is close (MetroKit.level). In the car's own space, with -Z to the front.

const FLOOR := MetroCars.FLOOR
const WIDE := MetroCars.WIDE
const HALF := MetroCars.HALF
const ROOF := MetroCars.ROOF
const DOOR := MetroCars.DOOR
const HEAD := MetroCars.HEAD
const BULK := MetroCars.BULK
const LIT := MetroCars.LIT
const WALL := WIDE - 0.09           # its inner face
const RUBBER := Color(0.020, 0.021, 0.023)
const STEEL := Color(0.50, 0.51, 0.52)
const PAPER := Color(0.74, 0.74, 0.70)
const INK := Color(0.03, 0.035, 0.05)

## Cards over the windows: their color, big words, small words.
const CARDS := [
	[Color(0.04, 0.16, 0.30), "GIVE UP YOUR SEAT", "Somebody may need it more."],
	[Color(0.62, 0.36, 0.03), "BAG ON YOUR LAP", "A seat is for a person."],
	[Color(0.05, 0.26, 0.16), "SOMETHING WRONG?", "Press the button by the door."],
	[Color(0.36, 0.05, 0.07), "LET THEM OFF FIRST", "Then there is room for you."],
	[Color(0.20, 0.10, 0.30), "MUSIC IN YOUR EARS ONLY", "Not everybody likes that song."],
]


## Something on the wall: +X along it, +Y up, +Z into the car.
static func _on(m: float, y: float, z: float, out := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, m), Vector3.UP, Vector3(-m, 0, 0)), Vector3(m * (WALL - out), y, z))


## The same on the outside.
static func _off(m: float, y: float, z: float, out := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, -m), Vector3.UP, Vector3(m, 0, 0)), Vector3(m * (WIDE + out), y, z))


## A frame of flat bars round an opening `lo` to `hi`, on the plane of `on`.
static func _frame(k: MetroKit, on: Transform3D, lo: Vector2, hi: Vector2, wide: float, deep: float, col: Color, what: int, lit: float) -> void:
	var was := k.at
	k.at = was * on
	for q: Array in [[lo.x - wide, lo.x, lo.y - wide, hi.y + wide], [hi.x, hi.x + wide, lo.y - wide, hi.y + wide], [lo.x, hi.x, lo.y - wide, lo.y], [lo.x, hi.x, hi.y, hi.y + wide]]:
		k.box(Vector3(q[0], q[2], 0.0), Vector3(q[1], q[3], deep), col, what, lit, "f")
	k.at = was


# ---------------------------------------------------------------- where people ride

## Seats side by side: a molded shell, a pad in the color of the line, and a heater under them.
static func bench(k: MetroKit, m: float, z0: float, z1: float, col: Color) -> void:
	var shell := Color(0.23, 0.24, 0.26)
	var pad := col.lerp(Color(0.10, 0.10, 0.12), 0.45)
	var line := []
	for q: Vector2 in [Vector2(1.325, 0.950), Vector2(1.290, 0.957), Vector2(1.264, 0.930), Vector2(1.238, 0.72), Vector2(1.212, 0.54), Vector2(1.178, 0.470), Vector2(1.10, 0.440), Vector2(0.96, 0.446), Vector2(0.888, 0.452), Vector2(0.862, 0.436), Vector2(0.866, 0.408), Vector2(0.90, 0.396), Vector2(1.325, 0.380)]:
		line.append(Vector2(m * q.x, FLOOR + q.y))
	var light := [0.60, 0.62, 0.55, 0.46, 0.36, 0.30, 0.42, 0.54, 0.58, 0.44, 0.24, 0.12, 0.05]
	var many := maxi(1, roundi((z1 - z0) / 0.49))
	var each := (z1 - z0) / many
	k.level = MetroKit.NEAR
	for i in many:
		var a := z0 + i * each + 0.006
		var b := z0 + (i + 1) * each - 0.006
		k.run(line, a, b, shell, MetroKit.PAINT, light, -m)
		k.cap(line, Vector2(m * 1.262, FLOOR + 0.445), a, -1.0, shell, MetroKit.PAINT, 0.25)
		k.cap(line, Vector2(m * 1.262, FLOOR + 0.445), b, 1.0, shell, MetroKit.PAINT, 0.25)
		# The pads, on the back and on the seat, with a soft edge.
		for q: Array in [[2, 5, 0.10], [6, 9, 0.0]]:
			var soft := []
			var glow := []
			for j in range(q[0], q[1]):
				var p: Vector2 = line[j]
				soft.append(p + (Vector2(-m * 0.010, 0.002) if q[0] == 2 else Vector2(0, 0.010)))
				glow.append(light[j] * 0.92)
			soft.push_front(line[q[0]] + (Vector2(m * 0.004, 0.004) if q[0] == 2 else Vector2(m * 0.012, -0.002)))
			soft.append(line[q[1] - 1] + (Vector2(0, -0.012) if q[0] == 2 else Vector2(-m * 0.012, -0.002)))
			glow.push_front(glow[0] * 0.7)
			glow.append(glow[-1] * 0.7)
			k.run(soft, a + 0.030, b - 0.030, pad, MetroKit.PAINT, glow, -m)
			k.cap(soft, soft[0].lerp(soft[-1], 0.5), a + 0.030, -1.0, pad, MetroKit.PAINT, 0.3)
			k.cap(soft, soft[0].lerp(soft[-1], 0.5), b - 0.030, 1.0, pad, MetroKit.PAINT, 0.3)
	k.level = MetroKit.FAR
	k.run([line[1], line[5], line[8], line[11], line[12]], z0, z1, pad, MetroKit.PAINT, [0.6, 0.35, 0.55, 0.2, 0.05], -m)
	k.level = MetroKit.ALL
	# The heater, with its slots, and legs that carry the front.
	var x0 := minf(m * 1.32, m * 1.09)
	var x1 := maxf(m * 1.32, m * 1.09)
	k.box(Vector3(x0, FLOOR, z0 + 0.05), Vector3(x1, FLOOR + 0.36, z1 - 0.05), Color(0.30, 0.31, 0.32), MetroKit.METAL, 0.16, "du")
	k.level = MetroKit.NEAR
	var x := m * 1.0885
	for i in many:
		var a := z0 + i * each
		for y: float in [0.10, 0.135, 0.17, 0.205]:
			k.quad(Vector3(x, FLOOR + y, a + 0.07), Vector3(x, FLOOR + y, a + each - 0.07), Vector3(x, FLOOR + y + 0.014, a + each - 0.07), Vector3(x, FLOOR + y + 0.014, a + 0.07), RUBBER, MetroKit.PAINT, 0.0, Vector3(-m, 0, 0))
	for i in range(1, many, 3):
		var z := z0 + i * each
		k.bent([Vector3(m * 1.09, FLOOR + 0.36, z), Vector3(m * 0.92, FLOOR + 0.40, z), Vector3(m * 0.92, FLOOR + 0.37, z), Vector3(m * 1.09, FLOOR + 0.22, z)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK], STEEL, MetroKit.METAL, 0.2)
		k.bent([Vector3(m * 1.09, FLOOR + 0.36, z - 0.004), Vector3(m * 0.92, FLOOR + 0.40, z - 0.004), Vector3(m * 0.92, FLOOR + 0.37, z - 0.004), Vector3(m * 1.09, FLOOR + 0.22, z - 0.004)], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD], STEEL, MetroKit.METAL, 0.2)
	k.level = MetroKit.ALL
	# A panel at either end keeps the draft of the doors off.
	for z: float in [z0 - 0.012, z1 + 0.012]:
		k.soft(Vector3(minf(m * 1.33, m * 0.875), FLOOR + 0.30, z - 0.011), Vector3(maxf(m * 1.33, m * 0.875), FLOOR + 1.12, z + 0.011), Color(0.40, 0.41, 0.42), MetroKit.PAINT, LIT * 0.7, 0.009)


## Poles by the doors, the rail between them and the straps that hang from it.
static func poles(k: MetroKit, m: float, z0: float, z1: float) -> void:
	var rail := FLOOR + 1.98
	var top := ROOF - 0.15
	for q: Array in [[MetroKit.NEAR, 12], [MetroKit.FAR, 4]]:
		k.level = q[0]
		for z: float in [z0, z1]:
			k.bar(Vector3(m * 0.84, FLOOR, z), Vector3(m * 0.84, top, z), 0.017, STEEL, MetroKit.METAL, LIT * 0.8, q[1])
		k.bar(Vector3(m * 0.84, rail, z0), Vector3(m * 0.84, rail, z1), 0.015, STEEL, MetroKit.METAL, LIT * 0.8, q[1])
	k.level = MetroKit.NEAR
	for z: float in [z0, z1]:
		k.turned(Vector3(m * 0.84, FLOOR, z), Vector3.UP, [Vector2(0.042, 0.0), Vector2(0.042, 0.006), Vector2(0.020, 0.016)], STEEL, MetroKit.METAL, 0.3, 14)
		k.turned(Vector3(m * 0.84, top, z), Vector3.DOWN, [Vector2(0.042, 0.0), Vector2(0.042, 0.006), Vector2(0.020, 0.016)], STEEL, MetroKit.METAL, 0.5, 14)
		k.turned(Vector3(m * 0.84, rail - 0.030, z), Vector3.UP, [Vector2(0.017, 0.0), Vector2(0.024, 0.004), Vector2(0.024, 0.056), Vector2(0.017, 0.060)], STEEL * 0.8, MetroKit.METAL, 0.4, 12)
	var many := floori((z1 - z0 - 0.5) / 0.62)
	for i in many + 1:
		var z := z0 + 0.25 + (z1 - z0 - 0.5) * i / maxf(many, 1.0)
		k.at = Transform3D(Basis(Vector3.BACK, m * 0.05), Vector3(m * 0.84, rail, z))
		k.box(Vector3(-0.019, -0.019, -0.016), Vector3(0.019, 0.019, 0.016), RUBBER, MetroKit.PAINT, 0.2)
		k.box(Vector3(-0.002, -0.150, -0.011), Vector3(0.002, -0.015, 0.011), RUBBER * 1.6, MetroKit.PAINT, 0.2, "ud")
		var ring := [Vector3(0, -0.145, -0.014), Vector3(0, -0.150, 0.014), Vector3(0, -0.235, 0.062), Vector3(0, -0.252, 0.048), Vector3(0, -0.252, -0.048), Vector3(0, -0.235, -0.062), Vector3(0, -0.145, -0.014)]
		k.pipe(ring, 0.0085, Color(0.60, 0.42, 0.03), MetroKit.PAINT, LIT * 0.7, 6)
	k.at = Transform3D.IDENTITY
	k.level = MetroKit.ALL


## The wall between two doorways, from `a` to `b`, as seen from inside: the frame of its window, seams, and cards over it.
static func wall(k: MetroKit, m: float, a: float, b: float, nth: int) -> void:
	k.level = MetroKit.NEAR
	var s := MetroCars.SILL
	var lo := FLOOR + 0.80
	var hi := HEAD - 0.12
	_frame(k, _on(m, 0, 0), Vector2(minf(m * (a + s), m * (b - s)), lo), Vector2(maxf(m * (a + s), m * (b - s)), hi), 0.022, 0.010, RUBBER, MetroKit.PAINT, 0.05)
	if b - a > 3.0:
		# One bar in the middle of a long window, inside and out.
		var z := (a + b) / 2.0
		k.box(Vector3(minf(m * (WALL + 0.02), m * (WALL - 0.010)), lo, z - 0.022), Vector3(maxf(m * (WALL + 0.02), m * (WALL - 0.010)), hi, z + 0.022), RUBBER, MetroKit.PAINT, 0.05)
	# Cards in a rail over the window.
	var room := b - a - 0.30
	var many := maxi(1, floori(room / 1.28))
	for y: float in [3.005, 3.325]:
		k.box(Vector3(minf(m * WALL, m * (WALL - 0.012)), y - 0.009, a + 0.08), Vector3(maxf(m * WALL, m * (WALL - 0.012)), y + 0.009, b - 0.08), STEEL, MetroKit.METAL, LIT * 0.8)
	for i in many:
		var c: Array = CARDS[(nth + i * 2) % CARDS.size()]
		k.at = _on(m, 3.165, a + 0.15 + room * (i + 0.5) / many, 0.004)
		var w := minf(room / many, 1.28) / 2.0 - 0.03
		k.quad(Vector3(-w, -0.146, 0), Vector3(w, -0.146, 0), Vector3(w, 0.146, 0), Vector3(-w, 0.146, 0), PAPER, MetroKit.PAINT, LIT * 0.7, Vector3.BACK)
		k.quad(Vector3(-w, -0.146, 0.001), Vector3(-w + 0.24, -0.146, 0.001), Vector3(-w + 0.17, 0.146, 0.001), Vector3(-w, 0.146, 0.001), c[0], MetroKit.PAINT, LIT * 0.7, Vector3.BACK)
		k.disc(Vector3(-w + 0.095, 0.01, 0.002), Vector3.BACK, 0.052, PAPER, MetroKit.PAINT, LIT * 0.7, 18)
		k.text(Transform3D(Basis.IDENTITY, Vector3(-w + 0.095, 0.01, 0.003)), ["i", "!", "?", "1", "i"][(nth + i * 2) % 5], 0.060, c[0], 0.3)
		k.text(Transform3D(Basis.IDENTITY, Vector3(0.12, 0.045, 0.001)), c[1], 0.050, c[0], 0.3, w * 2.0 - 0.32)
		k.text(Transform3D(Basis.IDENTITY, Vector3(0.12, -0.055, 0.001)), c[2], 0.024, INK, 0.2, w * 2.0 - 0.32)
	k.at = Transform3D.IDENTITY
	k.level = MetroKit.ALL


## Round a doorway, inside: a post on either side, the map of the line over it, and the button to call the driver.
static func doorway(k: MetroKit, m: float, d: float, col: Color) -> void:
	k.level = MetroKit.NEAR
	for e: float in [-1.0, 1.0]:
		var z := d + e * (DOOR + 0.022)
		k.box(Vector3(minf(m * WALL, m * (WALL - 0.014)), FLOOR, z - 0.022), Vector3(maxf(m * WALL, m * (WALL - 0.014)), HEAD + 0.03, z + 0.022), STEEL * 0.85, MetroKit.METAL, LIT * 0.6, "d")
	k.box(Vector3(minf(m * WALL, m * (WALL - 0.014)), HEAD, d - DOOR), Vector3(maxf(m * WALL, m * (WALL - 0.014)), HEAD + 0.03, d + DOOR), STEEL * 0.85, MetroKit.METAL, LIT * 0.6)
	# The line with its stops.
	k.at = _on(m, 3.215, d, 0.003)
	k.quad(Vector3(-0.66, -0.105, 0), Vector3(0.66, -0.105, 0), Vector3(0.66, 0.105, 0), Vector3(-0.66, 0.105, 0), PAPER, MetroKit.PAINT, LIT * 0.75, Vector3.BACK)
	k.quad(Vector3(-0.58, -0.055, 0.001), Vector3(0.58, -0.055, 0.001), Vector3(0.58, -0.035, 0.001), Vector3(-0.58, -0.035, 0.001), col, MetroKit.PAINT, LIT * 0.7, Vector3.BACK)
	for i in 11:
		var x := -0.58 + 0.116 * i
		k.disc(Vector3(x, -0.045, 0.002), Vector3.BACK, 0.016 if i % 5 else 0.021, INK, MetroKit.PAINT, 0.1, 12)
		k.disc(Vector3(x, -0.045, 0.003), Vector3.BACK, 0.010 if i % 5 else 0.014, Color.WHITE * 0.8, MetroKit.PAINT, LIT, 12)
		var on := k.at
		k.at = on * Transform3D(Basis(Vector3.BACK, 0.75), Vector3(x + 0.004, -0.014, 0.002))
		var long: float = [0.105, 0.075, 0.120, 0.090, 0.066, 0.110, 0.082, 0.125, 0.070, 0.096, 0.112][i]
		k.quad(Vector3(0, -0.004, 0), Vector3(long, -0.004, 0), Vector3(long, 0.004, 0), Vector3(0, 0.004, 0), INK * 3.0, MetroKit.PAINT, 0.2, Vector3.BACK)
		k.at = on
	# The call button, on the post to the right of the doors.
	k.at = _on(m, FLOOR + 1.42, d + m * (DOOR + 0.115), 0.0)
	k.soft(Vector3(-0.048, -0.085, 0.0), Vector3(0.048, 0.085, 0.022), Color(0.45, 0.025, 0.02), MetroKit.PAINT, LIT * 0.7, 0.008)
	k.turned(Vector3(0, -0.030, 0.020), Vector3.BACK, [Vector2(0.026, 0.0), Vector2(0.026, 0.006), Vector2(0.020, 0.008), Vector2(0.020, 0.004), Vector2(0.0, 0.007)], STEEL, MetroKit.METAL, 0.4, 14)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0.0225)), "CALL", 0.022, Color.WHITE, 0.6)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0, 0.018, 0.0225)), "THE DRIVER", 0.010, Color.WHITE, 0.6)
	k.at = Transform3D.IDENTITY
	k.level = MetroKit.ALL


## Overhead: a bright edge along the lamps, joints in the panels, slots for the air and a speaker here and there.
static func ceiling(k: MetroKit, from: float, to: float) -> void:
	var y := ROOF - 0.14
	k.level = MetroKit.NEAR
	for m: float in [-1.0, 1.0]:
		for x: float in [0.525, 0.715]:
			k.box(Vector3(m * x - 0.009, y - 0.052, from), Vector3(m * x + 0.009, y, to), STEEL, MetroKit.METAL, LIT * 0.7, "u")
	var z := from + 1.1
	while z < to - 0.5:
		for m: float in [-1.0, 1.0]:
			k.quad(Vector3(m * 0.715, y - 0.001, z - 0.004), Vector3(m * 0.80, y - 0.001, z - 0.004), Vector3(m * 0.80, y - 0.001, z + 0.004), Vector3(m * 0.715, y - 0.001, z + 0.004), RUBBER * 4.0, MetroKit.PAINT, 0.1, Vector3.DOWN)
			k.quad(Vector3(m * 0.80, y - 0.001, z - 0.004), Vector3(m * WALL, y - 0.121, z - 0.004), Vector3(m * WALL, y - 0.121, z + 0.004), Vector3(m * 0.80, y - 0.001, z + 0.004), RUBBER * 4.0, MetroKit.PAINT, 0.1, Vector3(-m * 0.2, -1, 0))
		k.quad(Vector3(-0.516, y - 0.001, z - 0.004), Vector3(0.516, y - 0.001, z - 0.004), Vector3(0.516, y - 0.001, z + 0.004), Vector3(-0.516, y - 0.001, z + 0.004), RUBBER * 4.0, MetroKit.PAINT, 0.1, Vector3.DOWN)
		for x: float in [-0.30, -0.27, 0.27, 0.30]:
			k.quad(Vector3(x - 0.007, y - 0.0015, z + 0.12), Vector3(x + 0.007, y - 0.0015, z + 0.12), Vector3(x + 0.007, y - 0.0015, z + 1.55), Vector3(x - 0.007, y - 0.0015, z + 1.55), RUBBER, MetroKit.PAINT, 0.02, Vector3.DOWN)
		k.turned(Vector3(0, y, z + 0.6), Vector3.DOWN, [Vector2(0.085, 0.0), Vector2(0.085, 0.006), Vector2(0.075, 0.009), Vector2(0.072, 0.004), Vector2(0.0, 0.004)], Color(0.40, 0.40, 0.40), MetroKit.PAINT, LIT * 0.5, 18)
		z += 1.75
	k.level = MetroKit.ALL


## The end of a car by the way through to the next one: a frame, ribs of the bellows, a handrail, and the extinguisher.
static func end(k: MetroKit, z: float) -> void:
	k.level = MetroKit.NEAR
	var o := signf(z)
	for m: float in [-1.0, 1.0]:
		k.box(Vector3(minf(m * 0.46, m * 0.505), FLOOR, z - 0.012), Vector3(maxf(m * 0.46, m * 0.505), 3.14, z + 0.012), STEEL * 0.85, MetroKit.METAL, LIT * 0.6)
		for i in 4:
			var q := z + o * (0.02 + 0.04 * i)
			k.bar(Vector3(m * 0.462, FLOOR, q), Vector3(m * 0.462, 3.1, q), 0.013, RUBBER * 2.0, MetroKit.PAINT, 0.12, 6)
		k.pipe([Vector3(m * 0.60, FLOOR + 0.85, z), Vector3(m * 0.60, FLOOR + 0.87, z - o * 0.05), Vector3(m * 0.60, FLOOR + 1.35, z - o * 0.05), Vector3(m * 0.60, FLOOR + 1.37, z)], 0.012, STEEL, MetroKit.METAL, LIT * 0.7, 8)
	k.box(Vector3(-0.505, 3.10, z - 0.012), Vector3(0.505, 3.145, z + 0.012), STEEL * 0.85, MetroKit.METAL, LIT * 0.6)
	k.at = Transform3D(Basis(Vector3(-o, 0, 0), Vector3.UP, Vector3(0, 0, -o)), Vector3(0, 0, z - o * 0.002))
	extinguisher(k, Vector3(-0.92, FLOOR + 1.05, 0.0), LIT * 0.7)
	_plate(k, Vector3(0.92, FLOOR + 1.62, 0.0), Vector2(0.17, 0.105), Color(0.03, 0.14, 0.30), [["HOLD ON", 0.038, 0.040], ["The train may stop", 0.021, -0.015], ["without a warning.", 0.021, -0.050]], Color.WHITE)
	k.at = Transform3D.IDENTITY
	k.level = MetroKit.ALL


## A red bottle in its bracket on a wall behind it, its middle at `p`.
static func extinguisher(k: MetroKit, p: Vector3, lit: float) -> void:
	var c := p + Vector3(0, 0, 0.075)
	var red := Color(0.42, 0.02, 0.015)
	k.turned(c - Vector3(0, 0.21, 0), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.052, 0.0), Vector2(0.058, 0.010), Vector2(0.058, 0.32), Vector2(0.050, 0.352), Vector2(0.024, 0.375), Vector2(0.020, 0.40)], red, MetroKit.PAINT, lit, 16)
	k.turned(c - Vector3(0, 0.09, 0), Vector3.UP, [Vector2(0.0585, 0.0), Vector2(0.0585, 0.12)], PAPER, MetroKit.PAINT, lit, 16)
	k.box(c + Vector3(-0.012, 0.19, -0.02), c + Vector3(0.012, 0.225, 0.055), RUBBER, MetroKit.PAINT, 0.1)
	k.box(c + Vector3(-0.010, 0.235, -0.02), c + Vector3(0.010, 0.247, 0.075), STEEL, MetroKit.METAL, lit)
	k.pipe([c + Vector3(0.012, 0.20, 0.0), c + Vector3(0.060, 0.17, 0.02), c + Vector3(0.072, 0.02, 0.02), c + Vector3(0.070, -0.12, 0.02)], 0.009, RUBBER, MetroKit.PAINT, 0.1, 6)
	for y: float in [-0.13, 0.08]:
		k.turned(c + Vector3(0, y, 0), Vector3.UP, [Vector2(0.061, 0.0), Vector2(0.061, 0.018)], STEEL * 0.6, MetroKit.METAL, lit, 16)
		k.box(p + Vector3(-0.03, y, 0.0), p + Vector3(0.03, y + 0.018, 0.03), STEEL * 0.6, MetroKit.METAL, lit)


## A small sign with rows of [words, height, place up].
static func _plate(k: MetroKit, p: Vector3, half: Vector2, col: Color, rows: Array, ink := INK, lit := 0.4) -> void:
	k.box(p + Vector3(-half.x, -half.y, 0.0), p + Vector3(half.x, half.y, 0.004), col, MetroKit.PAINT, lit, "f")
	for r: Array in rows:
		k.text(Transform3D(Basis.IDENTITY, p + Vector3(0, r[2], 0.005)), r[0], r[1], ink, lit, half.x * 1.86)


# ---------------------------------------------------------------- outside

## The outside of the wall between two doorways: ribs in the steel, the frame of the window, seams, a grab iron at the end.
static func skin(k: MetroKit, m: float, a: float, b: float, window: bool) -> void:
	k.level = MetroKit.NEAR
	for i in 7:
		var y := FLOOR - 0.10 + 0.092 * i
		var p := [Vector2(m * WIDE, y - 0.022), Vector2(m * (WIDE + 0.009), y - 0.009), Vector2(m * (WIDE + 0.009), y + 0.009), Vector2(m * WIDE, y + 0.022)]
		k.run(p, a + 0.05, b - 0.05, MetroCars.SKIN * 0.95, MetroKit.METAL, 0.05, -m)
	if window:
		var s := MetroCars.SILL
		_frame(k, _off(m, 0, 0), Vector2(minf(-m * (a + s), -m * (b - s)), FLOOR + 0.80), Vector2(maxf(-m * (a + s), -m * (b - s)), HEAD - 0.12), 0.026, 0.008, RUBBER, MetroKit.PAINT, 0.0)
	for z: float in [a + 0.02, b - 0.02]:
		k.quad(Vector3(m * (WIDE + 0.001), FLOOR - 0.24, z - 0.004), Vector3(m * (WIDE + 0.001), FLOOR - 0.24, z + 0.004), Vector3(m * (WIDE + 0.001), ROOF - 0.24, z + 0.004), Vector3(m * (WIDE + 0.001), ROOF - 0.24, z - 0.004), RUBBER, MetroKit.PAINT, 0.0, Vector3(m, 0, 0))
	# A gutter over all of it.
	k.box(Vector3(minf(m * WIDE, m * (WIDE + 0.022)), ROOF - 0.235, a), Vector3(maxf(m * WIDE, m * (WIDE + 0.022)), ROOF - 0.215, b), MetroCars.SKIN * 0.7, MetroKit.METAL, 0.03)
	k.level = MetroKit.ALL


## Under the floor and on the roof: boxes, tanks and pipes, frames with springs, and wheels with a flange.
static func under(k: MetroKit, front: float) -> void:
	var dark := Color(0.075, 0.075, 0.075)
	for m: float in [-1.0, 1.0]:
		for q: Array in [[-3.9, -2.6, 0.62], [-2.4, -1.5, 0.55], [-0.6, 1.1, 0.66], [1.4, 2.0, 0.50], [2.3, 3.9, 0.62]]:
			k.soft(Vector3(minf(m * 1.33, m * 0.9), FLOOR - 0.10 - q[2], q[0]), Vector3(maxf(m * 1.33, m * 0.9), FLOOR - 0.10, q[1]), dark * (1.0 + 0.3 * q[2]), MetroKit.METAL, 0.02, 0.025)
			k.level = MetroKit.NEAR
			var x := m * 1.333
			for z: float in [q[0] + 0.12, q[1] - 0.12]:
				k.box(Vector3(minf(x, x + m * 0.014), FLOOR - 0.42, z - 0.018), Vector3(maxf(x, x + m * 0.014), FLOOR - 0.33, z + 0.018), STEEL * 0.6, MetroKit.METAL, 0.02)
			for y: float in [0.30, 0.335, 0.37]:
				k.box(Vector3(minf(x, x + m * 0.008), FLOOR - y, q[0] + 0.24), Vector3(maxf(x, x + m * 0.008), FLOOR - y + 0.014, q[1] - 0.24), dark * 2.2, MetroKit.METAL, 0.02)
			k.level = MetroKit.ALL
	for z: float in [-6.1, 6.1]:
		k.soft(Vector3(-0.55, 0.34, z - 0.30), Vector3(0.55, 0.62, z + 0.30), dark, MetroKit.METAL, 0.0, 0.04)
		for x: float in [-0.80, 0.80]:
			var s := signf(x)
			# The frame along the wheels, lower in the middle, on two springs.
			k.soft(Vector3(minf(x * 1.16, x * 1.34), 0.42, z - 1.45), Vector3(maxf(x * 1.16, x * 1.34), 0.60, z + 1.45), dark * 1.3, MetroKit.METAL, 0.01, 0.03)
			k.level = MetroKit.NEAR
			k.soft(Vector3(minf(x * 1.18, x * 1.32), 0.28, z - 0.42), Vector3(maxf(x * 1.18, x * 1.32), 0.46, z + 0.42), dark * 1.3, MetroKit.METAL, 0.01, 0.03)
			for w: float in [-0.20, 0.20]:
				for i in 3:
					k.turned(Vector3(x * 1.25, 0.60 + 0.060 * i, z + w), Vector3.UP, [Vector2(0.056, 0.0), Vector2(0.074, 0.018), Vector2(0.056, 0.036)], dark * 2.0, MetroKit.METAL, 0.01, 8)
			k.level = MetroKit.ALL
			for w: float in [-1.05, 1.05]:
				var c := Vector3(x, 0.40, z + w)
				k.level = MetroKit.NEAR
				k.turned(c - Vector3(s * 0.075, 0, 0), Vector3(s, 0, 0), [Vector2(0.428, 0.0), Vector2(0.428, 0.024), Vector2(0.400, 0.034), Vector2(0.400, 0.135), Vector2(0.350, 0.135), Vector2(0.140, 0.085), Vector2(0.0, 0.085)], Color(0.27, 0.26, 0.25), MetroKit.METAL, 0.0, 20)
				k.soft(Vector3(minf(x * 1.14, x * 1.38), 0.29, z + w - 0.13), Vector3(maxf(x * 1.14, x * 1.38), 0.51, z + w + 0.13), dark * 1.6, MetroKit.METAL, 0.01, 0.03)
				k.turned(Vector3(x * 1.38, 0.40, z + w), Vector3(s, 0, 0), [Vector2(0.085, 0.0), Vector2(0.080, 0.014), Vector2(0.0, 0.018)], STEEL * 0.5, MetroKit.METAL, 0.01, 14)
				k.level = MetroKit.FAR
				k.turned(c - Vector3(s * 0.06, 0, 0), Vector3(s, 0, 0), [Vector2(0.40, 0.0), Vector2(0.40, 0.12), Vector2(0.0, 0.12)], Color(0.27, 0.26, 0.25), MetroKit.METAL, 0.0, 10)
				k.level = MetroKit.ALL
		# The shoe on the third rail.
		k.level = MetroKit.NEAR
		k.box(Vector3(1.08, 0.24, z - 0.10), Vector3(1.44, 0.27, z + 0.10), STEEL * 0.5, MetroKit.METAL)
		k.level = MetroKit.ALL
	# Two air conditioners on the roof.
	for z: float in [-3.4, 3.4]:
		k.soft(Vector3(-0.92, ROOF - 0.02, z - 1.25), Vector3(0.92, ROOF + 0.17, z + 1.25), MetroCars.SKIN * 0.55, MetroKit.METAL, 0.02, 0.05)
		k.level = MetroKit.NEAR
		for w: float in [-0.62, 0.62]:
			k.turned(Vector3(0, ROOF + 0.17, z + w), Vector3.UP, [Vector2(0.40, 0.0), Vector2(0.39, 0.03), Vector2(0.35, 0.03), Vector2(0.34, 0.005), Vector2(0.0, 0.005)], dark * 1.5, MetroKit.METAL, 0.01, 20)
		k.level = MetroKit.ALL


## The front, seen from the track: a molded mask with the windshield set in it, lamps in round housings, the coupler under it.
static func nose(k: MetroKit, col: Color) -> void:
	var z := -HALF
	var out := z - MASK
	var dark := MetroCars.DARK
	# The apron, a crease across it, and the skirt under that.
	k.soft(Vector3(-WIDE, FLOOR - 0.05, out), Vector3(WIDE, FLOOR + 0.80, z + 0.02), col, MetroKit.PAINT, 0.03, 0.075, "b")
	k.soft(Vector3(-WIDE + 0.03, FLOOR - 0.36, out + 0.02), Vector3(WIDE - 0.03, FLOOR - 0.03, z + 0.02), dark * 1.4, MetroKit.PAINT, 0.02, 0.05, "b")
	# Over the glass and beside it.
	k.soft(Vector3(-WIDE + 0.01, 3.03, out), Vector3(WIDE - 0.01, ROOF - 0.20, z + 0.02), dark, MetroKit.PAINT, 0.03, 0.07, "b")
	k.soft(Vector3(-WIDE + 0.36, ROOF - 0.28, out + 0.01), Vector3(WIDE - 0.36, ROOF + 0.005, z + 0.02), dark, MetroKit.PAINT, 0.03, 0.07, "b")
	for m: float in [-1.0, 1.0]:
		k.soft(Vector3(minf(m * WIDE, m * (WIDE - 0.125)), FLOOR + 0.72, out), Vector3(maxf(m * WIDE, m * (WIDE - 0.125)), 3.12, z + 0.02), dark, MetroKit.PAINT, 0.03, 0.05, "b")
	k.level = MetroKit.NEAR
	# Rubber round the glass.
	k.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, out + 0.05))
	_frame(k, Transform3D.IDENTITY, Vector2(-WIDE + 0.145, FLOOR + 0.82), Vector2(WIDE - 0.145, 3.01), 0.022, 0.012, RUBBER, MetroKit.PAINT, 0.0)
	k.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, out))
	# Round lamps: the white one below, the red one above it.
	for m: float in [-1.0, 1.0]:
		for q: Array in [[LAMP_Y, 0.105], [TAIL_Y, 0.062]]:
			k.turned(Vector3(m * LAMP_X, q[0], 0.0), Vector3.BACK, [Vector2(float(q[1]) + 0.022, 0.0), Vector2(float(q[1]) + 0.020, 0.014), Vector2(q[1], 0.018), Vector2(float(q[1]) * 0.86, 0.004)], STEEL, MetroKit.METAL, 0.04, 22)
		# Rails to pull oneself up by, and a step.
		var x := m * 1.24
		k.pipe([Vector3(x, FLOOR + 0.02, -0.03), Vector3(x, FLOOR + 0.05, 0.05), Vector3(x, FLOOR + 0.62, 0.05), Vector3(x, FLOOR + 0.65, -0.03)], 0.013, STEEL, MetroKit.METAL, 0.04, 8)
		k.soft(Vector3(m * 1.10 - 0.16, FLOOR - 0.30, -0.02), Vector3(m * 1.10 + 0.16, FLOOR - 0.27, 0.10), STEEL * 0.6, MetroKit.METAL, 0.02, 0.008)
		# The arm of a wiper on each half, at rest.
		k.turned(Vector3(m * 0.34, FLOOR + 0.755, 0.0), Vector3.BACK, [Vector2(0.030, 0.0), Vector2(0.028, 0.020), Vector2(0.0, 0.026)], RUBBER, MetroKit.PAINT, 0.02, 12)
		k.pipe([Vector3(m * 0.34, FLOOR + 0.755, 0.02), Vector3(m * 0.02, FLOOR + 0.90, -0.02)], 0.008, RUBBER, MetroKit.PAINT, 0.02, 6)
		k.box(Vector3(minf(-m * 0.24, m * 0.30), FLOOR + 0.888, -0.045), Vector3(maxf(-m * 0.24, m * 0.30), FLOOR + 0.903, -0.022), RUBBER, MetroKit.PAINT, 0.02)
	# Two thin lines and the seam of the hatch in the apron.
	for y: float in [FLOOR + 0.12, FLOOR + 0.15]:
		k.box(Vector3(-0.80, y, 0.0), Vector3(0.80, y + 0.012, 0.0015), PAPER, MetroKit.PAINT, 0.03, "f")
	_frame(k, Transform3D.IDENTITY, Vector2(-0.55, FLOOR + 0.24), Vector2(0.55, FLOOR + 0.70), 0.006, 0.0012, RUBBER, MetroKit.PAINT, 0.0)
	for x: float in [-0.48, 0.48]:
		k.turned(Vector3(x, FLOOR + 0.47, 0.0), Vector3.BACK, [Vector2(0.022, 0.0), Vector2(0.020, 0.004), Vector2(0.0, 0.003)], STEEL, MetroKit.METAL, 0.03, 12)
	# Ribs that keep one car from climbing another.
	for i in 3:
		k.soft(Vector3(-0.62, FLOOR - 0.20 + 0.055 * i, -0.02), Vector3(0.62, FLOOR - 0.175 + 0.055 * i, 0.055), dark * 2.0, MetroKit.METAL, 0.02, 0.008)
	k.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, z))
	# The coupler: a shank, a square head with its cone and its cup, and a hose on either side.
	var iron := Color(0.12, 0.115, 0.11)
	k.level = MetroKit.ALL
	k.soft(Vector3(-0.075, 0.52, -0.25), Vector3(0.075, 0.64, 0.34), iron, MetroKit.METAL, 0.02, 0.03)
	k.soft(Vector3(-0.19, 0.42, 0.32), Vector3(0.19, 0.74, 0.44), iron * 1.3, MetroKit.METAL, 0.02, 0.03)
	k.level = MetroKit.NEAR
	k.turned(Vector3(-0.085, 0.58, 0.44), Vector3.BACK, [Vector2(0.066, 0.0), Vector2(0.045, 0.06), Vector2(0.018, 0.10), Vector2(0.0, 0.10)], STEEL * 0.7, MetroKit.METAL, 0.02, 16)
	k.turned(Vector3(0.085, 0.58, 0.44), Vector3.BACK, [Vector2(0.078, 0.0), Vector2(0.076, 0.012), Vector2(0.064, 0.012), Vector2(0.040, -0.04), Vector2(0.0, -0.04)], STEEL * 0.7, MetroKit.METAL, 0.02, 16)
	for m: float in [-1.0, 1.0]:
		k.pipe([Vector3(m * 0.34, 0.80, 0.02), Vector3(m * 0.36, 0.72, 0.14), Vector3(m * 0.36, 0.56, 0.17), Vector3(m * 0.33, 0.44, 0.12), Vector3(m * 0.28, 0.42, 0.05)], 0.018, RUBBER, MetroKit.PAINT, 0.01, 8)
	k.level = MetroKit.ALL
	k.at = Transform3D.IDENTITY


const MASK := 0.10                  # how far the front stands out before the end of the car
const LAMP_X := 1.02
const LAMP_Y := FLOOR + 0.30
const TAIL_Y := FLOOR + 0.60


## Half a door, its closed edge at z = 0 and the rest on the side `w`: rubber round the glass and along the edge, a stiffened foot,
## and inside a word of advice.
static func leaf(k: MetroKit, side: int, x: float, w: int) -> void:
	k.level = MetroKit.NEAR
	for f: float in [-1.0, 1.0]:
		var into := f * side < 0.0
		var on := Transform3D(Basis(Vector3(0, 0, -f), Vector3.UP, Vector3(f, 0, 0)), Vector3(x + f * 0.018, 0, 0))
		var l := LIT * 0.6 if into else 0.04
		var a := minf(-f * w * 0.09, -f * w * (DOOR - 0.09))
		var b := maxf(-f * w * 0.09, -f * w * (DOOR - 0.09))
		_frame(k, on, Vector2(a, FLOOR + 0.80), Vector2(b, HEAD - 0.12), 0.018, 0.007, RUBBER, MetroKit.PAINT, 0.03)
		var was := k.at
		k.at = was * on
		k.soft(Vector3(a - 0.02, FLOOR + 0.03, 0.0), Vector3(b + 0.02, FLOOR + 0.20, 0.005), STEEL * 0.8, MetroKit.METAL, l * 0.6, 0.003, "f")
		k.soft(Vector3(a - 0.01, FLOOR + 0.26, 0.0), Vector3(b + 0.01, FLOOR + 0.57, 0.004), (MetroCars.INSIDE if into else MetroCars.SKIN) * 0.92, MetroKit.METAL, l * 0.85, 0.003, "f")
		if into and w > 0:
			_plate(k, Vector3((a + b) / 2.0, FLOOR + 0.70, 0.0), Vector2(0.15, 0.030), Color(0.62, 0.44, 0.03), [["HANDS CLEAR", 0.030, 0.0]])
		k.at = was
	k.bar(Vector3(x, FLOOR + 0.01, 0), Vector3(x, HEAD - 0.01, 0), 0.021, RUBBER, MetroKit.PAINT, 0.05, 8)
	k.level = MetroKit.ALL


# ---------------------------------------------------------------- round the driver

## The walls of the cab: panels with their screws, a ledge for the arm, a heater, a blind, and what hangs on the wall behind.
static func cab(k: MetroKit) -> void:
	var z := -HALF
	var l := MetroCars.CAB_LIT
	var dark := MetroCars.CAB
	var pad := Color(0.055, 0.060, 0.068)
	for m: float in [-1.0, 1.0]:
		# A padded ledge under the window.
		k.soft(Vector3(minf(m * WALL, m * (WALL - 0.085)), FLOOR + 0.715, z + 0.66), Vector3(maxf(m * WALL, m * (WALL - 0.085)), FLOOR + 0.775, BULK - 0.05), pad, MetroKit.PAINT, l * 0.9, 0.022)
		k.level = MetroKit.NEAR
		k.at = _on(m, 0, 0)
		var a := minf(m * (z + 0.70), m * (BULK - 0.06))
		var b := maxf(m * (z + 0.70), m * (BULK - 0.06))
		var mid := (a + b) / 2.0
		for q: Array in [[a, mid - 0.004], [mid + 0.004, b]]:
			k.soft(Vector3(q[0], FLOOR + 0.24, 0.0), Vector3(q[1], FLOOR + 0.69, 0.010), dark * 1.25, MetroKit.PAINT, l, 0.006, "f")
			for x: float in [q[0] + 0.03, q[1] - 0.03]:
				for y: float in [0.27, 0.66]:
					k.disc(Vector3(x, FLOOR + y, 0.0105), Vector3.BACK, 0.007, STEEL * 0.7, MetroKit.METAL, l, 8)
		# The heater along the floor.
		k.soft(Vector3(a, FLOOR, 0.0), Vector3(b, FLOOR + 0.20, 0.055), Color(0.20, 0.21, 0.22), MetroKit.METAL, l * 0.7, 0.010, "f")
		var n := 26
		for i in n:
			var x := lerpf(a + 0.06, b - 0.06, float(i) / (n - 1))
			k.quad(Vector3(x - 0.012, FLOOR + 0.05, 0.0555), Vector3(x + 0.012, FLOOR + 0.05, 0.0555), Vector3(x + 0.012, FLOOR + 0.15, 0.0555), Vector3(x - 0.012, FLOOR + 0.15, 0.0555), RUBBER, MetroKit.PAINT, 0.0, Vector3.BACK)
		k.at = Transform3D.IDENTITY
		# The handle by which the side window slides.
		var x1 := m * (WALL - 0.012)
		k.pipe([Vector3(m * WALL, FLOOR + 1.18, -7.80), Vector3(x1 - m * 0.022, FLOOR + 1.19, -7.80), Vector3(x1 - m * 0.022, FLOOR + 1.36, -7.80), Vector3(m * WALL, FLOOR + 1.37, -7.80)], 0.009, STEEL, MetroKit.METAL, l, 8)
		k.level = MetroKit.ALL
	# A blind rolled up over the windshield, with its cord, and a grille with a dome lamp in the ceiling.
	k.level = MetroKit.NEAR
	k.bar(Vector3(-1.22, 2.965, z + 0.20), Vector3(0.10, 2.965, z + 0.20), 0.026, Color(0.10, 0.11, 0.11), MetroKit.PAINT, l * 0.8, 12)
	k.quad(Vector3(-1.20, 2.86, z + 0.175), Vector3(0.08, 2.86, z + 0.175), Vector3(0.08, 2.965, z + 0.175), Vector3(-1.20, 2.965, z + 0.175), Color(0.085, 0.095, 0.095), MetroKit.PAINT, l * 0.7, Vector3.BACK)
	k.bar(Vector3(-1.20, 2.86, z + 0.175), Vector3(0.08, 2.86, z + 0.175), 0.008, STEEL, MetroKit.METAL, l, 8)
	for x: float in [-1.235, 0.115]:
		k.box(Vector3(x - 0.012, 2.93, z + 0.13), Vector3(x + 0.012, 3.0, z + 0.23), STEEL * 0.7, MetroKit.METAL, l)
	k.pipe([Vector3(-0.56, 2.86, z + 0.175), Vector3(-0.56, 2.80, z + 0.18)], 0.002, PAPER, MetroKit.PAINT, l, 5)
	k.turned(Vector3(-0.56, 2.80, z + 0.18), Vector3.DOWN, [Vector2(0.004, 0.0), Vector2(0.012, 0.012), Vector2(0.010, 0.026), Vector2(0.0, 0.030)], RUBBER * 2.0, MetroKit.PAINT, l, 10)
	var top := ROOF - 0.14
	k.turned(Vector3(0.0, top, -7.85), Vector3.DOWN, [Vector2(0.125, 0.0), Vector2(0.125, 0.012), Vector2(0.108, 0.018)], STEEL * 0.7, MetroKit.METAL, l, 22)
	k.turned(Vector3(0.0, top - 0.010, -7.85), Vector3.DOWN, [Vector2(0.108, 0.0), Vector2(0.090, 0.022), Vector2(0.050, 0.034), Vector2(0.0, 0.038)], Color(0.55, 0.55, 0.50), MetroKit.PAINT, 0.35, 22)
	for i in 9:
		var x := -0.62 + i * 0.022
		k.quad(Vector3(x, top - 0.001, -8.05), Vector3(x + 0.012, top - 0.001, -8.05), Vector3(x + 0.012, top - 0.001, -7.65), Vector3(x, top - 0.001, -7.65), RUBBER, MetroKit.PAINT, 0.0, Vector3.DOWN)
	# On the wall behind: a cabinet for the breakers, the extinguisher, a hook with a vest, a card of signals.
	k.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, BULK - 0.032))
	k.soft(Vector3(0.52, FLOOR + 0.95, 0.0), Vector3(1.24, FLOOR + 1.85, 0.030), Color(0.22, 0.235, 0.245), MetroKit.METAL, l, 0.010, "f")
	k.soft(Vector3(0.545, FLOOR + 0.975, 0.028), Vector3(1.215, FLOOR + 1.825, 0.040), Color(0.25, 0.265, 0.275), MetroKit.METAL, l * 1.1, 0.006, "f")
	for y: float in [1.10, 1.70]:
		k.bar(Vector3(1.222, FLOOR + y - 0.04, 0.036), Vector3(1.222, FLOOR + y + 0.04, 0.036), 0.009, STEEL * 0.7, MetroKit.METAL, l, 8)
	k.turned(Vector3(0.60, FLOOR + 1.40, 0.040), Vector3.BACK, [Vector2(0.024, 0.0), Vector2(0.022, 0.006), Vector2(0.0, 0.006)], STEEL, MetroKit.METAL, l, 14)
	k.box(Vector3(0.594, FLOOR + 1.36, 0.045), Vector3(0.606, FLOOR + 1.44, 0.056), STEEL, MetroKit.METAL, l)
	_plate(k, Vector3(0.90, FLOOR + 1.66, 0.040), Vector2(0.17, 0.055), Color(0.62, 0.44, 0.03), [["BREAKERS", 0.032, 0.013], ["600 volts behind this door", 0.014, -0.027]], INK, 0.25)
	_plate(k, Vector3(0.90, FLOOR + 1.20, 0.040), Vector2(0.21, 0.13), PAPER, [["BEFORE YOU LEAVE THE CAB", 0.020, 0.095], ["1   Handle to full brake", 0.0155, 0.050], ["2   Key out, and in your pocket", 0.0155, 0.018], ["3   Lights as you found them", 0.0155, -0.014], ["4   Look along the train", 0.0155, -0.046], ["5   Shut this door behind you", 0.0155, -0.078]], INK, 0.22)
	extinguisher(k, Vector3(-0.10, FLOOR + 0.42, 0.0), l)
	k.pipe([Vector3(-0.06, FLOOR + 1.72, 0.0), Vector3(-0.06, FLOOR + 1.70, 0.05), Vector3(-0.06, FLOOR + 1.74, 0.06)], 0.006, STEEL, MetroKit.METAL, l, 6)
	var vest := Color(0.42, 0.55, 0.02)
	k.soft(Vector3(-0.19, FLOOR + 1.10, 0.010), Vector3(0.07, FLOOR + 1.68, 0.052), vest, MetroKit.PAINT, l * 1.4, 0.020)
	for y: float in [1.24, 1.38]:
		k.box(Vector3(-0.192, FLOOR + y, 0.008), Vector3(0.072, FLOOR + y + 0.045, 0.0545), Color(0.55, 0.56, 0.56), MetroKit.METAL, l * 1.3)
	k.at = Transform3D.IDENTITY
	# The frame of the door to the car, on both sides of the wall.
	for f: float in [-1.0, 1.0]:
		var c := (STEEL * 0.6) if f < 0.0 else STEEL * 0.85
		var li := l if f < 0.0 else LIT * 0.6
		var i := BULK + 0.03 * f
		for q: Array in [[0.28, 0.33, 0.0, 2.02], [1.01, 1.06, 0.0, 2.02], [0.33, 1.01, 1.97, 2.02]]:
			k.box(Vector3(q[0], FLOOR + q[2], minf(i, i + f * 0.016)), Vector3(q[1], FLOOR + q[3], maxf(i, i + f * 0.016)), c, MetroKit.METAL, li)
	for x: float in [0.32, 1.02]:
		k.quad(Vector3(x, FLOOR, BULK - 0.03), Vector3(x, FLOOR, BULK + 0.03), Vector3(x, FLOOR + 1.98, BULK + 0.03), Vector3(x, FLOOR + 1.98, BULK - 0.03), STEEL * 0.7, MetroKit.METAL, 0.25, Vector3(1.0 if x < 0.6 else -1.0, 0, 0))
	# What passengers see of that wall.
	k.at = Transform3D(Basis.IDENTITY, Vector3(0, 0, BULK + 0.032))
	_plate(k, Vector3(-0.50, FLOOR + 1.62, 0.0), Vector2(0.20, 0.115), Color(0.03, 0.14, 0.30), [["CREW ONLY", 0.040, 0.040], ["Please let the driver drive.", 0.020, -0.035]], Color.WHITE)
	k.at = Transform3D.IDENTITY
	k.level = MetroKit.ALL


## The driver's seat: cushion, back and headrest with a seam, arms that fold up, and a pedestal in a rubber boot.
static func seat(k: MetroKit, x: float, z: float, l: float) -> void:
	var cloth := Color(0.065, 0.080, 0.120)
	var side := Color(0.040, 0.044, 0.052)
	var y := FLOOR + 0.45
	k.at = Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	k.soft(Vector3(-0.255, -0.055, -0.27), Vector3(0.255, 0.050, 0.23), side, MetroKit.PAINT, l, 0.045)
	k.soft(Vector3(-0.185, 0.0, -0.265), Vector3(0.185, 0.072, 0.20), cloth, MetroKit.PAINT, l * 1.2, 0.030)
	k.level = MetroKit.NEAR
	for m: float in [-1.0, 1.0]:
		k.soft(Vector3(minf(m * 0.175, m * 0.255), 0.0, -0.25), Vector3(maxf(m * 0.175, m * 0.255), 0.090, 0.20), side, MetroKit.PAINT, l, 0.036)
	k.level = MetroKit.ALL
	k.at = Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(x, y + 0.04, z + 0.20))
	k.soft(Vector3(-0.245, 0.0, 0.0), Vector3(0.245, 0.62, 0.090), side, MetroKit.PAINT, l, 0.045)
	k.soft(Vector3(-0.170, 0.03, -0.030), Vector3(0.170, 0.58, 0.040), cloth, MetroKit.PAINT, l * 1.2, 0.030)
	k.soft(Vector3(-0.140, 0.665, -0.015), Vector3(0.140, 0.815, 0.060), side, MetroKit.PAINT, l, 0.018)
	k.soft(Vector3(-0.105, 0.690, -0.024), Vector3(0.105, 0.790, 0.0), cloth, MetroKit.PAINT, l * 1.2, 0.010)
	k.level = MetroKit.NEAR
	for m: float in [-1.0, 1.0]:
		k.soft(Vector3(minf(m * 0.165, m * 0.245), 0.05, -0.050), Vector3(maxf(m * 0.165, m * 0.245), 0.54, 0.050), side, MetroKit.PAINT, l, 0.036)
		k.bar(Vector3(m * 0.07, 0.58, 0.03), Vector3(m * 0.07, 0.70, 0.03), 0.007, STEEL, MetroKit.METAL, l, 8)
		k.soft(Vector3(minf(m * 0.262, m * 0.315), 0.205, -0.32), Vector3(maxf(m * 0.262, m * 0.315), 0.245, 0.03), side, MetroKit.PAINT, l, 0.018)
		k.turned(Vector3(m * 0.246, 0.225, 0.03), Vector3(m, 0, 0), [Vector2(0.034, 0.0), Vector2(0.034, 0.022), Vector2(0.0, 0.026)], RUBBER, MetroKit.PAINT, l, 12)
	k.box(Vector3(-0.168, 0.30, -0.0315), Vector3(0.168, 0.304, -0.0295), side * 0.5, MetroKit.PAINT, 0.0)
	k.at = Transform3D(Basis.IDENTITY, Vector3(x, FLOOR, z))
	for i in 5:
		k.turned(Vector3(0, 0.14 + 0.05 * i, 0), Vector3.UP, [Vector2(0.105, 0.0), Vector2(0.130, 0.025), Vector2(0.105, 0.050)], RUBBER, MetroKit.PAINT, l * 0.4, 18)
	k.soft(Vector3(-0.20, 0.04, -0.20), Vector3(0.20, 0.14, 0.20), Color(0.16, 0.165, 0.17), MetroKit.METAL, l * 0.7, 0.012)
	for m: float in [-0.16, 0.16]:
		k.box(Vector3(m - 0.02, 0.0, -0.32), Vector3(m + 0.02, 0.04, 0.30), STEEL * 0.7, MetroKit.METAL, l * 0.7)
	k.pipe([Vector3(0.21, 0.32, -0.16), Vector3(0.29, 0.33, -0.20)], 0.007, STEEL, MetroKit.METAL, l, 6)
	k.turned(Vector3(0.29, 0.33, -0.20), Vector3(0.9, 0.1, -0.4), [Vector2(0.0, -0.012), Vector2(0.014, -0.006), Vector2(0.014, 0.010), Vector2(0.0, 0.016)], RUBBER, MetroKit.PAINT, l, 10)
	k.level = MetroKit.FAR
	k.bar(Vector3.ZERO, Vector3(0, 0.40, 0), 0.10, RUBBER, MetroKit.PAINT, 0.05, 6)
	k.level = MetroKit.ALL
	k.at = Transform3D.IDENTITY
