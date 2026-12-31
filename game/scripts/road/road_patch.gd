class_name RoadPatch
extends Node3D
## A pothole and its repair, cell by cell: loose stone and water to blow out, tack to spray on, hot asphalt thrown in by
## the shovel, and a plate compactor that presses it down. What is thrown in stands a quarter higher than it will lie,
## a layer that is too thick will not press tight, and asphalt that has gone cold will not either.

const N := 48
const SIZE := 1.6
const CELL := SIZE / N
const LOOSE := 1.28                  # loose asphalt stands this much higher than pressed
const LIFT := 0.055                  # the thickest layer that presses tight, in metres
const COLD := 85.0

var deep := PackedFloat32Array()     # how deep the hole is, metres
var dirt := PackedFloat32Array()     # loose stone and water in it, 0 to 1
var tack := PackedFloat32Array()
var fill := PackedFloat32Array()     # new asphalt, as thick as it would be when tight
var tight := PackedFloat32Array()    # 0 loose to 1 pressed
var mask := PackedFloat32Array()
var heat := 0.0                      # of what is in it, Celsius
var holes := 0                       # cells in the hole
var volume := 0.0                    # cubic metres of tight asphalt it takes
var rim := 0.3                       # about how far it reaches
var _image: Image
var _tex: ImageTexture
var _stale := false
var _mat: ShaderMaterial


## `way`: "deep" is narrow and takes more layers, "wide" is a shallow place where the top has come off, and "old" is one
## that was filled before, with the pieces of that still in it.
static func make(parent: Node3D, at: Transform3D, seed_: int, big := 1.0, way := "") -> RoadPatch:
	var r := RoadPatch.new()
	r._dig(seed_, big * {"deep": 0.88, "wide": 1.28}.get(way, 1.0), {"deep": 1.5, "wide": 0.66}.get(way, 1.0))
	if way == "old":
		# More than 1 is not loose stone but clumps of the old patch, which no blower moves.
		for o in N * N:
			if r.dirt[o] > 0.0:
				r.dirt[o] += 1.6
	parent.add_child(r)
	r.global_transform = at
	return r


func _dig(seed_: int, big: float, down := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for a: PackedFloat32Array in [deep]:
		a.resize(N * N)
	dirt.resize(N * N)
	tack.resize(N * N)
	fill.resize(N * N)
	tight.resize(N * N)
	mask.resize(N * N)
	deep.resize(N * N)
	var rx := rng.randf_range(0.30, 0.40) * big
	var rz := rng.randf_range(0.24, 0.32) * big
	rim = maxf(rx, rz)
	var most := rng.randf_range(0.055, 0.075) * down
	var p := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	for i in N:
		for k in N:
			var x := (k + 0.5) * CELL - SIZE / 2.0
			var z := (i + 0.5) * CELL - SIZE / 2.0
			var a := atan2(z, x)
			var edge := 1.0 + 0.13 * sin(a * 3.0 + p[0]) + 0.09 * sin(a * 5.0 + p[1]) + 0.05 * sin(a * 9.0 + p[2])
			var d := Vector2(x / rx, z / rz).length() / edge
			var o := i * N + k
			if d < 1.0:
				deep[o] = most * (1.0 - pow(d, 5.0)) * (0.82 + 0.18 * sin(x * 19.0 + p[0]) * sin(z * 23.0 + p[1])) + 0.008
				dirt[o] = 0.55 + 0.45 * rng.randf()
				holes += 1
				volume += deep[o] * CELL * CELL
			mask[o] = 1.0 - smoothstep(0.98, 1.10, d)


func _ready() -> void:
	_image = Image.create(N, N, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_image)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/road_hole.gdshader")
	_mat.set_shader_parameter("depth_tex", _tex)
	_mat.set_shader_parameter("size", SIZE)
	var q := PlaneMesh.new()
	q.size = Vector2(SIZE, SIZE)
	q.subdivide_width = N - 1
	q.subdivide_depth = N - 1
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _mat
	mi.position.y = 0.004
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 0.2
	add_child(mi)
	_draw()


func _process(delta: float) -> void:
	heat = move_toward(heat, 15.0, delta * maxf(0.0, heat - 10.0) / 420.0)
	if _stale:
		_stale = false
		_draw()


## How high the surface stands over the road at a cell: less than 0 is a hole.
func height(o: int) -> float:
	var h := -deep[o] + fill[o] * lerpf(LOOSE, 1.0, tight[o])
	return h + dirt[o] * minf(0.018, deep[o] * 0.4) if fill[o] < 0.001 else h


func _draw() -> void:
	for i in N:
		for k in N:
			var o := i * N + k
			var h := height(o)
			var new_ := maxf(clampf(fill[o] / 0.006, 0.0, 1.0), 0.6 * clampf(dirt[o] - 1.0, 0.0, 1.0))
			_image.set_pixel(k, i, Color(h, new_, tight[o] if new_ > 0.5 else maxf(tack[o], minf(dirt[o], 1.0) * 0.35), maxf(mask[o], new_ if h > 0.002 or mask[o] > 0.2 else 0.0)))
	_tex.update(_image)


## Every cell within `r` of a place in the world, with how near it is (1 at the middle).
func _around(at: Vector3, r: float, do: Callable) -> void:
	var p := to_local(at)
	var k0 := maxi(0, int((p.x - r + SIZE / 2.0) / CELL))
	var k1 := mini(N - 1, int((p.x + r + SIZE / 2.0) / CELL))
	var i0 := maxi(0, int((p.z - r + SIZE / 2.0) / CELL))
	var i1 := mini(N - 1, int((p.z + r + SIZE / 2.0) / CELL))
	for i in range(i0, i1 + 1):
		for k in range(k0, k1 + 1):
			var d := Vector2((k + 0.5) * CELL - SIZE / 2.0 - p.x, (i + 0.5) * CELL - SIZE / 2.0 - p.z).length() / r
			if d < 1.0:
				do.call(i * N + k, 1.0 - d)
	_stale = true


func near(at: Vector3, more := 0.5) -> bool:
	var p := to_local(at)
	return Vector2(p.x, p.z).length() < rim + more and absf(p.y) < 0.6


func blow(at: Vector3, delta: float) -> void:
	_around(at, 0.34, func(o: int, k: float) -> void:
		if dirt[o] <= 1.0:
			dirt[o] = maxf(0.0, dirt[o] - delta * 1.5 * minf(1.0, k * 2.0)))


## Whether pieces of an old patch still lie in it.
func clumps() -> bool:
	for v in dirt:
		if v > 1.0:
			return true
	return false


## A shovelful of the old patch comes out.
func dig(at: Vector3) -> void:
	_around(at, 0.36, func(o: int, k: float) -> void:
		if k > 0.12:
			dirt[o] = minf(dirt[o], 0.8))


func spray(at: Vector3, delta: float) -> void:
	_around(at, 0.17, func(o: int, k: float) -> void:
		if mask[o] > 0.3:
			tack[o] = minf(1.3, tack[o] + delta * 2.6 * minf(1.0, k * 2.0)))


## A shovelful: it lands in a heap and rolls into what is lower.
func drop(at: Vector3, m3: float, hot: float) -> void:
	var p := to_local(at)
	var there := total()
	heat = (heat * there + hot * m3) / maxf(there + m3, 0.00001)
	var w := PackedFloat32Array()
	w.resize(N * N)
	var sum := [0.0]
	_around(to_global(Vector3(p.x, 0, p.z)), 0.24, func(o: int, k: float) -> void:
		w[o] = pow(k, 0.7)
		sum[0] += w[o])
	if sum[0] <= 0.0:
		return
	for o in N * N:
		if w[o] > 0.0:
			var add := m3 * w[o] / float(sum[0]) / (CELL * CELL)
			tight[o] = tight[o] * fill[o] / (fill[o] + add)
			fill[o] += add
	_roll(14)


## Loose stone does not stand steeper than it can.
func _roll(times: int) -> void:
	for t in times:
		for i in range(1, N - 1):
			for k in range(1, N - 1):
				var o := i * N + k
				if fill[o] < 0.002 or tight[o] > 0.6:
					continue
				var h := height(o)
				for n: int in [o - 1, o + 1, o - N, o + N]:
					var d := h - height(n)
					if d > CELL * 0.55:
						var go := minf(fill[o] * 0.5, (d - CELL * 0.45) * 0.22)
						tight[n] = tight[n] * fill[n] / (fill[n] + go)
						fill[o] -= go
						fill[n] += go
						h -= go * LOOSE
	_stale = true


## The plate goes over it: it presses, and carries what stands high into what is low.
func tamp(at: Vector3, yaw: float, delta: float) -> void:
	var p := to_local(at)
	var c := cos(yaw)
	var s := sin(yaw)
	var warm := clampf((heat - 60.0) / (COLD - 60.0), 0.05, 1.0)
	var under: Array[int] = []
	var top := -1.0
	for i in N:
		for k in N:
			var x := (k + 0.5) * CELL - SIZE / 2.0 - p.x
			var z := (i + 0.5) * CELL - SIZE / 2.0 - p.z
			if absf(x * c - z * s) < 0.25 and absf(x * s + z * c) < 0.28:
				var o := i * N + k
				if fill[o] > 0.001:
					under.append(o)
					top = maxf(top, height(o))
	if under.is_empty():
		return
	var mean := 0.0
	for o in under:
		mean += height(o)
	mean /= under.size()
	for o in under:
		var thick := fill[o] * (1.0 - tight[o]) + 0.0001
		var most := 1.0 if fill[o] * (1.0 - minf(tight[o], 0.9)) < LIFT or tight[o] > 0.8 else 0.86
		if height(o) > mean - 0.012:
			tight[o] = move_toward(tight[o], maxf(tight[o], most), delta * 0.55 * warm * minf(1.0, LIFT / thick))
		# What is still loose is dragged level.
		if tight[o] < 0.97:
			var want := (mean - height(o)) * minf(1.0, delta * 2.2) * (1.1 - tight[o])
			fill[o] = maxf(0.0, fill[o] + want)
	_stale = true


# ---------------------------------------------------------------- how it stands

func total() -> float:
	var t := 0.0
	for v in fill:
		t += v
	return t * CELL * CELL


func _mean(a: PackedFloat32Array) -> float:
	var t := 0.0
	for o in N * N:
		if deep[o] > 0.0:
			t += minf(1.0, a[o])
	return t / maxi(1, holes)


func clean() -> float:
	return 1.0 - _mean(dirt)


func tacked() -> float:
	return _mean(tack)


func pressed() -> float:
	var t := 0.0
	var n := 0
	for o in N * N:
		if fill[o] > 0.004 and deep[o] > 0.0:
			t += tight[o]
			n += 1
	return t / n if n > holes / 2 else 0.0


## How far the middle of it stands over the road, in millimetres: [mean, the most it is off].
func level() -> Array:
	var t := 0.0
	var off := 0.0
	var n := 0
	for o in N * N:
		if deep[o] > 0.02:
			var h := height(o) * 1000.0
			t += h
			off += absf(h)
			n += 1
	return [t / maxi(1, n), off / maxi(1, n)]


## The thickest layer that lies loose, metres.
func layer() -> float:
	var t := 0.0
	for o in N * N:
		t = maxf(t, fill[o] * (1.0 - tight[o]))
	return t


## Where in the hole the surface is lowest, in the world.
func lowest() -> Vector3:
	var best := 9.0
	var at := 0
	for o in N * N:
		if deep[o] > 0.015 and height(o) < best:
			best = height(o)
			at = o
	return place(at)


func place(o: int) -> Vector3:
	return to_global(Vector3((o % N + 0.5) * CELL - SIZE / 2.0, 0, (o / N + 0.5) * CELL - SIZE / 2.0))


## The place in the hole where `a` is greatest, or least.
func worst(a: PackedFloat32Array, most: bool) -> Vector3:
	var at := 0
	var best := -9.0
	for o in N * N:
		if deep[o] > 0.0 and (fill[o] > 0.001 or not is_same(a, tight)):
			var v := a[o] if most else -a[o]
			if v > best:
				best = v
				at = o
	return place(at)


## Where the plate is wanted next: the loosest place in the hole, and then whatever still lies loose, beside it too.
func unpressed() -> Vector3:
	if pressed() < 0.94:
		return worst(tight, false)
	var at := 0
	for o in N * N:
		if fill[o] * (1.0 - tight[o]) > fill[at] * (1.0 - tight[at]):
			at = o
	return place(at)


func full() -> float:
	return total() / volume


func done() -> bool:
	return pressed() > 0.93 and full() > 0.9 and level()[0] > -9.0
