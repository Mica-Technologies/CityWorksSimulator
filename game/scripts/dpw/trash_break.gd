class_name TrashBreak
extends RefCounted
## What big things are made of. A dresser is a top, two sides, a back and six drawers; whole, they are drawn as one
## mesh at the curb, and in the hopper each is a piece that comes loose, and a board can snap in two once more. Bags,
## cartons and mattresses stay in one piece and spill what is inside. Also the pressed waste itself: the wall at the
## end of the hopper, the slabs on the tipping floor and the bales. TrashCrush moves the pieces.

## Those that are drawn from their parts, whole or broken.
const MADE := ["chair", "dresser", "wood", "sofa", "armchair", "fridge", "washer", "tv", "bottles", "table", "bookcase", "pallet", "bicycle", "bin", "pumpkin", "branches"]
## How each stuff takes the blade: how far it squashes (0 to 1), and how much squeezing (metres) before it snaps.
const GIVES := {"wood": [0.0, 0.05], "metal": [0.85, 9.0], "soft": [0.80, 9.0], "foam": [0.85, 9.0], "glass": [0.0, 0.02], "card": [0.80, 9.0], "spring": [0.70, 9.0], "wet": [0.75, 9.0], "plastic": [0.70, 9.0]}
const PALE := "#d9bb86:0.9:0:0.1"
const PINE := "#cda66c:0.85:0:0.3"
const FOAM := "#e6d79c:0.98:0:0.2"

static var _parts := {}              # "kind0" to "kind3" -> Array[Part]
static var _walls := {}              # the pressed waste: key -> [Solid of the mass, Solid of the scraps, ArrayMesh]
static var _task := {}               # what is being made beside the game: key -> task
static var _lock := Mutex.new()
static var _fresh: Array[Part] = []  # made, and not yet given to the graphics card


class Part:
	## One piece: its shape, where it sits in the whole thing, and what it does under the blade.
	var solid: Solid
	var at := Transform3D.IDENTITY
	var half := Vector3.ONE
	var stuff := "wood"
	var inside := false                # only seen once the thing is broken
	var halves: Array[Part] = []       # what it snaps into
	var _mesh: ArrayMesh

	func mesh() -> ArrayMesh:
		if _mesh == null:
			_mesh = solid.mesh()
			solid = null
		return _mesh


# ---------------------------------------------------------------- asking for them

static func key(kind: String, seed_: int) -> String:
	return "%s%d" % [kind, posmod(seed_, 4)]


## Starts making the pieces of a thing beside the game: called as it goes into the hopper, well before it breaks.
static func want(kind: String, seed_: int) -> void:
	var k := key(kind, seed_)
	if _task.has(k) or _has(_parts, k):
		return
	Solid.material()
	_task[k] = WorkerThreadPool.add_task(First.of("trash", _make.bind(kind, posmod(seed_, 4), k)))


static func parts(kind: String, seed_: int) -> Array:
	var k := key(kind, seed_)
	_finish(k)
	if not _has(_parts, k):
		_make(kind, posmod(seed_, 4), k)
	_lock.lock()
	var out: Array = _parts[k]
	_lock.unlock()
	return out


## The lists are written beside the game, so they are read with the lock too.
static func _has(d: Dictionary, k: String) -> bool:
	_lock.lock()
	var yes := d.has(k)
	_lock.unlock()
	return yes


## Whether the pieces of a thing are made.
static func parts_yet(kind: String, seed_: int) -> bool:
	return _has(_parts, key(kind, seed_))


static func _finish(k: String) -> void:
	if _task.has(k):
		WorkerThreadPool.wait_for_task_completion(_task[k])
		_task.erase(k)


## Waits for whatever is still being made, before the game goes.
static func settle() -> void:
	for k: String in _task.keys():
		_finish(k)


static func _make(kind: String, n: int, k: String) -> void:
	var out: Array[Part] = []
	var i := 0
	for q: Array in _list(kind, n):
		var p := Part.new()
		p.stuff = q[0]
		p.at = q[1]
		p.half = q[2]
		p.solid = Solid.new()
		(q[3] as Callable).call(p.solid, true)
		var more: Dictionary = q[4] if q.size() > 4 else {}
		p.inside = more.get("in", false)
		if more.has("snap"):
			p.halves = _snap(p.half, more.snap, p.stuff, n * 40 + i)
		if not p.solid.v.is_empty():
			out.append(p)
		i += 1
	_lock.lock()
	_parts[k] = out
	for p in out:
		_fresh.append(p)
		_fresh.append_array(p.halves)
	_lock.unlock()


## Gives one piece to the graphics card, so that a sofa does not send all of them the moment it breaks.
static func send_one() -> void:
	if _fresh.is_empty() or not _lock.try_lock():
		return
	var p: Part = _fresh.pop_back()
	_lock.unlock()
	p.mesh()


## Whether the pressed waste of that name is made.
static func pressed_yet(name_: String) -> bool:
	var k := "wall:" + name_
	return _has(_walls, k)


## Draws the whole thing into one mesh.
static func whole(s: Solid, kind: String, n: int) -> void:
	for q: Array in _list(kind, n):
		if q.size() > 4 and (q[4] as Dictionary).get("in", false):
			continue
		s.at = q[1]
		(q[3] as Callable).call(s, false)
	s.at = Transform3D.IDENTITY


# ---------------------------------------------------------------- shapes used more than once

static func _t(x: float, y: float, z: float, b := Basis.IDENTITY) -> Transform3D:
	return Transform3D(b, Vector3(x, y, z))


static func _lumpy(n: int, much: float, often := 6.0) -> Callable:
	var f := FastNoiseLite.new()
	f.seed = n
	f.frequency = often
	return func(q: Vector3) -> Vector3: return q + Vector3(f.get_noise_3dv(q), f.get_noise_3dv(q + Vector3(7, 0, 0)), f.get_noise_3dv(q + Vector3(0, 7, 0))) * much


static func _spring(s: Solid, high: float, r: float) -> void:
	var pts := []
	for i in 41:
		var a := TAU * i / 8.0
		pts.append(Vector3(cos(a) * r, lerpf(-high, high, i / 40.0), sin(a) * r))
	s.tube(pts, 0.0045, "#a9adb0:0.25:0.9:0.3", 4, false)


static func _foam(s: Solid, half: Vector3, n: int, col := FOAM) -> void:
	s.box(Vector3.ZERO, half, col, 0.0, 4, _lumpy(n, 0.09, 5.0))


## Two halves of a board, with a ragged break between them and pale wood inside.
static func _snap(half: Vector3, tone: String, stuff: String, n: int) -> Array[Part]:
	var out: Array[Part] = []
	var order := [0, 1, 2]
	order.sort_custom(func(a: int, b: int) -> bool: return half[a] > half[b])
	var l: float = half[order[0]]
	var w: float = half[order[1]]
	var t: float = half[order[2]]
	var m := Basis.IDENTITY
	for i in 3:
		var a := Vector3.ZERO
		a[order[i]] = 1.0
		m[i] = a
	var r := RandomNumberGenerator.new()
	r.seed = n + 11
	var cut := r.randf_range(-0.25, 0.25) * l
	var teeth := clampi(int(w / 0.02), 3, 9)
	var jag := PackedVector2Array()
	for i in teeth * 2 + 1:
		jag.append(Vector2(cut + (r.randf_range(0.01, 0.06) if i % 2 else -r.randf_range(0.0, 0.05)) * minf(1.0, l * 3.0), lerpf(-w, w, float(i) / (teeth * 2))))
	for e: float in [-1.0, 1.0]:
		var p := Part.new()
		var end := e * l
		var mid := (end + cut) / 2.0
		p.stuff = stuff
		p.half = Vector3.ZERO
		p.half[order[0]] = absf(end - cut) / 2.0
		p.half[order[1]] = w
		p.half[order[2]] = t
		p.at = Transform3D(Basis.IDENTITY, m.x * mid)
		var s := Solid.new()
		s.at = Transform3D(m, m.x * -mid)
		var line := PackedVector2Array([Vector2(end, w), Vector2(end, -w)])
		line.append_array(jag)
		s.wall(line, -t, t, tone)
		if stuff == "wood":
			# The heart of it sticks out further than the paint does.
			var core := PackedVector2Array([Vector2(mid, w * 0.94), Vector2(mid, -w * 0.94)])
			for q in jag:
				core.append(Vector2(q.x - e * r.randf_range(0.004, 0.022), clampf(q.y, -w * 0.94, w * 0.94)))
			s.wall(core, -t * 0.62, t * 0.62, PALE)
			for i in 3 + teeth / 2:
				var y := r.randf_range(-0.85, 0.85) * w
				s.tube([Vector3(cut, y, r.randf_range(-0.4, 0.4) * t), Vector3(cut - e * r.randf_range(0.05, 0.13), y + r.randf_range(-0.02, 0.02), r.randf_range(-1.0, 1.0) * t * 1.6)], [minf(t * 0.7, 0.009), 0.001], PALE, 4)
		p.solid = s
		out.append(p)
	return out


# ---------------------------------------------------------------- the things themselves

## Each part: [stuff, where, half its size, draw(solid, loose), {snap: its colour when it can break again, in: only
## seen from inside}]. `loose` is false when it is drawn as part of the whole.
static func _list(k: String, n: int) -> Array:
	var z: Vector3 = TrashItem.KINDS[k].size
	var h := z / 2.0
	var r := RandomNumberGenerator.new()
	r.seed = n * 31 + 5
	var out := []
	var board := func(half: Vector3, c: String, round_ := 0.006, div := 3) -> Callable:
		return func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, half, c, round_, div)
	var slab := func(at: Variant, half: Vector3, c: String, round_ := 0.006) -> void:
		out.append(["wood", at if at is Transform3D else Transform3D(Basis.IDENTITY, at), half, board.call(half, c, round_), {"snap": c}])
	match k:
		"chair":
			var c := ["#7a4a24:0.45:0:0.4", "#b88a52:0.45:0:0.4", "#d8d4ca:0.5:0:0.5", "#33241a:0.4:0:0.4"][n] as String
			out.append(["wood", _t(0, 0.02, -0.01), Vector3(0.21, 0.018, 0.21), board.call(Vector3(0.21, 0.018, 0.21), c, 0.015, 4), {"snap": c}])
			var back := func(s: Solid, _l: bool) -> void:
				var o := Vector3(0, -h.y * 0.52, -0.195)
				for x: float in [-0.171, 0.171]:
					s.tube([Vector3(x, 0.0, 0.17) + o, Vector3(x * 1.05, h.y - 0.03, 0.215) + o], [0.021, 0.016], c, 8)
				s.box(Vector3(0, h.y - 0.06, 0.205) + o, Vector3(0.20, 0.045, 0.012), c, 0.01, 4)
				s.box(Vector3(0, 0.08, 0.182) + o, Vector3(0.18, 0.014, 0.010), c, 0.005, 3)
				for x: float in [-0.11, -0.04, 0.04, 0.11]:
					s.tube([Vector3(x, 0.08, 0.183) + o, Vector3(x, h.y - 0.08, 0.205) + o], 0.008, c, 6)
			out.append(["wood", _t(0, h.y * 0.52, 0.195), Vector3(0.20, h.y * 0.46, 0.025), back, {"snap": c}])
			for x: float in [-0.18, 0.18]:
				for e: float in [-1.0, 1.0]:
					var leg := func(s: Solid, _l: bool) -> void: s.tube([Vector3(x * 0.02, -h.y / 2.0, e * 0.012), Vector3(-x * 0.02, h.y / 2.0, -e * 0.012)], [0.016, 0.021], c, 8)
					out.append(["wood", _t(x * 0.98, -h.y / 2.0, e * 0.19), Vector3(0.018, h.y / 2.0, 0.018), leg, {"snap": c}])
				var rung := func(s: Solid, _l: bool) -> void: s.tube([Vector3(0, 0, -0.19), Vector3(0, 0, 0.19)], 0.010, c, 6)
				out.append(["wood", _t(x, -h.y + 0.17, 0.0), Vector3(0.010, 0.010, 0.19), rung])
		"dresser":
			var c := ["#573a26:0.42:0:0.4", "#d9d5cc:0.5:0:0.5", "#9a6a38:0.45:0:0.4", "#3a2a20:0.4:0:0.4"][n] as String
			slab.call(Vector3(0, h.y - 0.018, 0), Vector3(h.x, 0.018, h.z), c, 0.01)
			for e: float in [-1.0, 1.0]:
				var side := func(s: Solid, _l: bool) -> void:
					s.box(Vector3.ZERO, Vector3(0.014, h.y - 0.055, h.z - 0.02), c, 0.006, 4)
					for f: float in [-1.0, 1.0]:
						s.box(Vector3(-e * 0.02, -h.y + 0.052, f * (h.z - 0.05)), Vector3(0.025, 0.035, 0.025), c, 0.008)
				out.append(["wood", _t(e * (h.x - 0.034), 0.017, 0.0), Vector3(0.014, h.y - 0.055, h.z - 0.02), side, {"snap": c}])
			slab.call(Vector3(0, 0.017, h.z - 0.022), Vector3(h.x - 0.05, h.y - 0.06, 0.005), "#8a6a45:0.85:0:0.4", 0.0)
			slab.call(Vector3(0, -h.y + 0.085, 0.0), Vector3(h.x - 0.05, 0.012, h.z - 0.03), c)
			# The frame between the drawers.
			slab.call(Vector3(0, 0.0, -h.z + 0.035), Vector3(0.022, h.y - 0.07, 0.012), c)
			for i in 6:
				var p := Vector3((-0.5 + (i % 2)) * (z.x * 0.47), -h.y + 0.20 + (i / 2) * 0.235, -h.z + 0.005)
				if n == 1 and i == 5:
					var hole := func(s: Solid, l: bool) -> void:
						if not l:
							s.box(Vector3.ZERO, Vector3(z.x * 0.22, 0.10, 0.004), "#0c0a08:0.95", 0.0)
					out.append(["wood", _t(p.x, p.y, p.z + 0.01), Vector3(0.1, 0.1, 0.01), hole])
					continue
				var w := z.x * 0.222
				var drawer := func(s: Solid, l: bool) -> void:
					var o := Vector3(0, 0, -0.17 if l else 0.0)
					s.box(o, Vector3(w, 0.105, 0.012), c, 0.008, 3)
					s.turned(o + Vector3(0, 0, -0.012), Vector3.FORWARD, [Vector2(0.008, 0.0), Vector2(0.008, 0.014), Vector2(0.018, 0.020), Vector2(0.014, 0.032), Vector2(0.0, 0.035)], "#b08d3c:0.25:0.8:0.2", 10)
					if l:
						for e: float in [-1.0, 1.0]:
							s.box(Vector3(e * (w - 0.02), -0.015, 0.0), Vector3(0.007, 0.075, 0.165), PINE, 0.0)
						s.box(Vector3(0, -0.015, 0.165), Vector3(w - 0.02, 0.075, 0.007), PINE, 0.0)
						s.box(Vector3(0, -0.085, 0.0), Vector3(w - 0.02, 0.004, 0.165), "#b98f58:0.9:0:0.4", 0.0)
						if i % 2 == 0:
							s.box(_t(0.03, -0.055, 0.03, Basis(Vector3.UP, 0.4)), Vector3(0.11, 0.022, 0.09), ["#6a2f3a:0.95:0:0.2", "#35506e:0.95:0:0.2", "#8a8456:0.95:0:0.2"][i / 2], 0.0, 4, _lumpy(i + 2, 0.05, 9.0))
				out.append(["wood", _t(p.x, p.y, p.z), Vector3(w, 0.105, 0.165), drawer, {"snap": c}])
		"wood":
			for i in 9:
				var l := h.x * r.randf_range(0.6, 1.0)
				var c := ["#c29a62:0.85:0:0.5", "#a8804c:0.88:0:0.5", "#d3b27c:0.85:0:0.4", "#6f7f86:0.7:0:0.5"][r.randi() % 4] as String
				var at := Transform3D(Basis(Vector3.UP, r.randf_range(-0.12, 0.12)) * Basis(Vector3.BACK, r.randf_range(-0.03, 0.03)), Vector3(r.randf_range(-0.12, 0.12), -h.y + 0.022 + (i / 4) * 0.07, -h.z + 0.06 + (i % 4) * 0.085))
				slab.call(at, Vector3(l, [0.019, 0.030][i % 2], [0.044, 0.036][i % 2]), c, 0.003)
		"branches":
			for i in 11:
				var l := h.x * r.randf_range(0.62, 1.0)
				var c := ["#5a4632:0.9:0:0.5", "#6b5840:0.9:0:0.5", "#4c4a34:0.9:0:0.5"][r.randi() % 3] as String
				var thick := r.randf_range(0.010, 0.022)
				var bend := r.randf_range(-0.05, 0.05)
				var stick := func(s: Solid, _l: bool) -> void:
					s.tube([Vector3(-l, 0, 0), Vector3(-l * 0.2, bend, 0.01), Vector3(l * 0.4, bend * 0.6, -0.01), Vector3(l, 0, 0)], [thick, thick * 0.9, thick * 0.7, thick * 0.35], c, 6)
					# Twigs with a few dry leaves on them.
					for q in 3:
						var x := l * (0.25 + 0.25 * q)
						var tip := Vector3(x + 0.09, 0.05 * (1 if q % 2 else -1), 0.05 * (q - 1))
						s.tube([Vector3(x, bend * 0.5, 0), tip], 0.004, c, 4)
						s.box(_t(tip.x, tip.y, tip.z, Basis(Vector3(1, 0.4, 0.2).normalized(), q + i)), Vector3(0.030, 0.001, 0.014), ["#5f6b2c:0.9", "#8a7a34:0.9", "#7c5a26:0.9"][(q + i) % 3], 0.0)
				var at := Transform3D(Basis(Vector3.UP, r.randf_range(-0.10, 0.10) + (PI if i % 3 == 0 else 0.0)) * Basis(Vector3.BACK, r.randf_range(-0.05, 0.05)), Vector3(r.randf_range(-0.08, 0.08), -h.y + 0.03 + (i / 4) * 0.085, -h.z + 0.07 + (i % 4) * 0.075))
				out.append(["wood", at, Vector3(l, thick, thick), stick])
		"sofa", "armchair":
			_couch(out, h, z, n, k == "sofa", r)
		"fridge":
			_fridge(out, h, n)
		"washer":
			_washer(out, h)
		"tv":
			var shell := func(s: Solid, _l: bool) -> void:
				s.box(Vector3.ZERO, Vector3(h.x, h.y - 0.05, 0.020), "#0d0d0f:0.35:0:0.3", 0.008, 5)
				s.box(Vector3(0, -0.05, 0.035), Vector3(h.x * 0.55, h.y * 0.5, 0.02), "#0d0d0f:0.6:0:0.4", 0.01, 3)
				for x: float in [-0.35, 0.35]:
					s.box(Vector3(x, -h.y - 0.015, -0.01), Vector3(0.018, 0.012, h.z), "#0d0d0f:0.4", 0.006)
					s.box(Vector3(x, -h.y, 0.0), Vector3(0.018, 0.03, 0.015), "#0d0d0f:0.4", 0.006)
			out.append(["plastic", _t(0, 0.03, 0.012), Vector3(h.x, h.y - 0.05, 0.045), shell])
			for e: float in [-1.0, 1.0]:
				var pane := func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(h.x / 2.0 - 0.009, h.y - 0.075, 0.002), "#030406:0.05:0.2:0.1", 0.0, 3)
				out.append(["glass", _t(e * (h.x / 2.0 - 0.009), 0.035, -0.0115), Vector3(h.x / 2.0 - 0.009, h.y - 0.075, 0.003), pane, {"snap": "#0a0f14:0.04:0.3:0.1"}])
				var card := func(s: Solid, _l: bool) -> void:
					s.box(Vector3.ZERO, Vector3(0.11, 0.08, 0.002), "#1c5a34:0.4:0.1:0.2", 0.0)
					for i in 6:
						s.box(Vector3(-0.08 + 0.032 * i, 0.03 * (i % 3) - 0.03, -0.008), Vector3(0.010, 0.012, 0.008), ["#101012:0.5", "#b0b4b8:0.3:0.7", "#2a5d9a:0.4"][i % 3], 0.0)
				out.append(["plastic", _t(e * 0.2, -0.05, 0.03), Vector3(0.11, 0.08, 0.01), card, {"in": true}])
		"bottles":
			var glass := ["#123a1c:0.06:0.1:0", "#3a1c08:0.06:0.1:0", "#8fa6a4:0.05:0.1:0"]
			var bottle := func(s: Solid, p: Vector3, g: String) -> void:
				s.turned(p, Vector3.UP, [Vector2(0.0, -0.05), Vector2(0.036, -0.05), Vector2(0.036, 0.05), Vector2(0.030, 0.085), Vector2(0.014, 0.12), Vector2(0.013, 0.165), Vector2(0.016, 0.17), Vector2(0.0, 0.172)], g, 12)
			var case_ := func(s: Solid, l: bool) -> void:
				s.box(Vector3(0, -0.05, 0), Vector3(h.x, h.y - 0.05, h.z), "#a77f55:0.9:0:0.6", 0.006, 4)
				for i in 12:
					var g: String = glass[r.randi() % 3]
					if not l:
						bottle.call(s, Vector3(-0.14 + (i % 4) * 0.093, 0.0, -0.09 + (i / 4) * 0.09), g)
			out.append(["card", Transform3D.IDENTITY, Vector3(h.x, h.y - 0.05, h.z), case_])
			for i in 5:
				var one := func(s: Solid, _l: bool) -> void: bottle.call(s, Vector3(0, -0.06, 0), glass[i % 3])
				out.append(["glass", _t(-0.14 + (i % 4) * 0.093, 0.06, -0.09 + (i / 2) * 0.09), Vector3(0.036, 0.11, 0.036), one, {"in": true, "snap": glass[i % 3]}])
		"table":
			var c := ["#8a5a30:0.35:0:0.4", "#e0ddd4:0.4:0:0.5", "#5a3a24:0.35:0:0.4", "#b98c54:0.4:0:0.4"][n] as String
			var top := func(s: Solid, _l: bool) -> void:
				s.box(Vector3.ZERO, Vector3(h.x, 0.016, h.z), c, 0.010, 6)
				s.box(Vector3(0, 0.0165, 0), Vector3(0.0015, 0.0005, h.z), "#1a120c:0.9", 0.0)
			out.append(["wood", _t(0, h.y - 0.016, 0), Vector3(h.x, 0.016, h.z), top, {"snap": c}])
			for e: float in [-1.0, 1.0]:
				slab.call(Vector3(0, h.y - 0.080, e * (h.z - 0.08)), Vector3(h.x - 0.12, 0.045, 0.010), c)
				slab.call(Vector3(e * (h.x - 0.10), h.y - 0.080, 0.0), Vector3(0.010, 0.045, h.z - 0.10), c)
				for f: float in [-1.0, 1.0]:
					var leg := func(s: Solid, _l: bool) -> void:
						s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, -h.y + 0.016), Vector2(0.018, -h.y + 0.016), Vector2(0.016, -h.y + 0.08), Vector2(0.030, -0.10), Vector2(0.034, 0.06), Vector2(0.022, 0.12), Vector2(0.034, 0.16), Vector2(0.034, h.y - 0.04), Vector2(0.0, h.y - 0.04)], c, 10)
					out.append(["wood", _t(e * (h.x - 0.09), -0.018, f * (h.z - 0.075)), Vector3(0.030, h.y - 0.02, 0.030), leg, {"snap": c}])
		"bookcase":
			var c := ["#c9a26a:0.5:0:0.4", "#e2e0d8:0.45:0:0.5", "#6b4427:0.45:0:0.4", "#2c211a:0.4:0:0.4"][n] as String
			for e: float in [-1.0, 1.0]:
				slab.call(Vector3(e * (h.x - 0.010), 0, 0), Vector3(0.010, h.y, h.z), c)
			for i in 6:
				var y := lerpf(-h.y + 0.05, h.y - 0.012, i / 5.0)
				slab.call(_t(0, y, 0.005, Basis(Vector3.BACK, 0.05 if i == 3 else 0.0)), Vector3(h.x - 0.022, 0.010, h.z - 0.008), c)
			slab.call(Vector3(0, 0, h.z - 0.004), Vector3(h.x - 0.012, h.y - 0.01, 0.003), "#b09468:0.9:0:0.4", 0.0)
			for i in 4:
				var col := ["#7a1f1c:0.7:0:0.2", "#1f3f66:0.7:0:0.2", "#2f5a36:0.7:0:0.2", "#c2a552:0.7:0:0.2"][i] as String
				var book := func(s: Solid, _l: bool) -> void:
					s.box(Vector3.ZERO, Vector3(0.018, 0.115, 0.080), col, 0.002)
					s.box(Vector3(0, 0, -0.003), Vector3(0.014, 0.112, 0.080), "#e8e0c8:0.95:0:0.2", 0.0)
				var y := lerpf(-h.y + 0.05, h.y - 0.012, 1.0 / 5.0)
				out.append(["card", _t(-h.x + 0.05 + i * 0.041, y + 0.126, 0.02, Basis(Vector3.BACK, -0.10 if i == 3 else 0.0)), Vector3(0.018, 0.115, 0.080), book])
		"pallet":
			var c := ["#b8976a:0.92:0:0.7", "#8f7d68:0.95:0:0.9", "#c2a272:0.9:0:0.6", "#9c8465:0.95:0:0.8"][n] as String
			for e: float in [-1.0, 0.0, 1.0]:
				slab.call(Vector3(0, 0, e * (h.z - 0.022)), Vector3(h.x, h.y - 0.022, 0.020), c, 0.003)
			for i in 7:
				var x := lerpf(-h.x + 0.05, h.x - 0.05, i / 6.0)
				if not (n == 1 and i == 4):
					slab.call(_t(x, h.y - 0.010, 0, Basis(Vector3.UP, 0.03 * sin(i * 3.1 + n))), Vector3(0.045, 0.009, h.z), c, 0.002)
			for x: float in [-h.x + 0.05, 0.0, h.x - 0.05]:
				slab.call(Vector3(x, -h.y + 0.010, 0), Vector3(0.045, 0.009, h.z), c, 0.002)
		"bicycle":
			_bicycle(out, h, n)
		"bin":
			var c := "#8f979a:0.38:0.7:0.9"
			var can := func(s: Solid, _l: bool) -> void:
				var line := [Vector2(0.0, -0.33), Vector2(0.215, -0.33), Vector2(0.215, -0.35), Vector2(0.222, -0.35)]
				for i in 9:
					line.append(Vector2(lerpf(0.222, 0.262, i / 8.0) + (0.007 if i % 2 else 0.0), lerpf(-0.31, 0.29, i / 8.0)))
				line.append_array([Vector2(0.274, 0.30), Vector2(0.266, 0.31), Vector2(0.256, 0.30), Vector2(0.212, -0.31), Vector2(0.0, -0.31)])
				s.turned(Vector3.ZERO, Vector3.UP, line, c, 26)
				for e: float in [-1.0, 1.0]:
					s.tube([Vector3(e * 0.25, 0.12, -0.06), Vector3(e * 0.295, 0.10, -0.05), Vector3(e * 0.295, 0.10, 0.05), Vector3(e * 0.25, 0.12, 0.06)], 0.006, c, 6)
			out.append(["metal", _t(0, -0.02, 0), Vector3(0.262, 0.33, 0.262), can])
			var lid := func(s: Solid, _l: bool) -> void:
				s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.285, -0.025), Vector2(0.285, 0.0), Vector2(0.20, 0.022), Vector2(0.12, 0.030), Vector2(0.0, 0.034)], c, 26)
				s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.280, -0.025), Vector2(0.20, 0.012), Vector2(0.0, 0.022)], c, 26)
				s.tube([Vector3(-0.05, 0.03, 0), Vector3(-0.04, 0.055, 0), Vector3(0.04, 0.055, 0), Vector3(0.05, 0.03, 0)], 0.007, c, 6)
			out.append(["metal", _t(0.01, h.y - 0.055, 0, Basis(Vector3.BACK, 0.06)), Vector3(0.285, 0.03, 0.285), lid])
		"pumpkin":
			# Five wedges, ribbed outside, pale and stringy inside.
			var skin := ["#d2620c:0.42:0:0.2", "#c9560a:0.45:0:0.2", "#dc7414:0.40:0:0.2", "#b9540f:0.45:0:0.3"][n] as String
			for i in 5:
				var a0 := TAU * i / 5.0
				var wedge := func(s: Solid, l: bool) -> void:
					_wedge(s, h, a0, a0 + TAU / 5.0, skin, l)
					if i == 0:
						s.tube([Vector3(0, h.y * 0.55, 0), Vector3(0.004, h.y * 0.95, 0), Vector3(0.022, h.y * 1.18, 0.01)], [0.020, 0.013, 0.016], "#5c6a30:0.8:0:0.3", 8)
				out.append(["wet", Transform3D.IDENTITY, h * 0.62, wedge])
			for i in 2:
				var guts := func(s: Solid, _l: bool) -> void:
					_foam(s, Vector3(0.07, 0.02, 0.05), 20 + i, "#e09a38:0.25:0:0.1")
					for q in 9:
						s.box(_t(-0.06 + 0.015 * q, 0.022 + 0.006 * (q % 3), 0.03 * sin(q * 2.3)), Vector3(0.008, 0.002, 0.005), "#efe6c4:0.4:0:0.1", 0.0)
				out.append(["wet", _t(0.04 * (i * 2 - 1), 0, 0), Vector3(0.07, 0.025, 0.05), guts, {"in": true}])
		_: _inside(out, k, n, h)
	return out


## What is in the things that stay whole: it spills out when they burst.
static func _inside(out: Array, k: String, n: int, h: Vector3) -> void:
	var put := func(stuff: String, half: Vector3, draw: Callable, x := 0.0, y := 0.0, z := 0.0) -> void:
		out.append([stuff, _t(x, y, z), half, draw, {"in": true}])
	match k:
		"bag", "bag_white":
			var q := [
				["metal", Vector3(0.037, 0.055, 0.037), func(s: Solid, _l: bool) -> void: _tin(s, ["#b8322a:0.35:0.2", "#2f6a3a:0.35:0.2", "#d6b23c:0.35:0.2", "#3a62a0:0.35:0.2"][n])],
				["card", Vector3(0.095, 0.14, 0.030), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.095, 0.14, 0.030), ["#d8b02a:0.6", "#b8402c:0.6", "#3f77a8:0.6", "#5f9a4a:0.6"][n], 0.0, 4)],
				["plastic", Vector3(0.075, 0.12, 0.055), func(s: Solid, _l: bool) -> void: _jug(s)],
				["card", Vector3(0.07, 0.06, 0.07), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.06, 0.05, 0.06), "#dedcd2:0.95:0:0.2", 0.0, 4, _lumpy(n + 4, 0.10, 11.0))],
				["wet", Vector3(0.09, 0.03, 0.07), func(s: Solid, _l: bool) -> void: _scraps(s, n)],
			]
			for i in (4 if k == "bag" else 3):
				var e: Array = q[(i + n) % q.size()]
				put.call(e[0], e[1], e[2], h.x * 0.5 * sin(i * 2.1 + n), h.y * 0.2 * cos(i * 1.7), h.z * 0.5 * cos(i * 2.9))
		"bag_leaf":
			for i in 3:
				put.call("foam", Vector3(0.12, 0.05, 0.10), func(s: Solid, _l: bool) -> void:
					var r := RandomNumberGenerator.new()
					r.seed = i + n * 7
					_foam(s, Vector3(0.09, 0.035, 0.07), 30 + i, "#5e4318:0.95:0:0.6")
					for q in 26:
						s.box(Transform3D(Basis.from_euler(Vector3(r.randf() * 6.0, r.randf() * 6.0, r.randf() * 6.0)), Vector3(r.randf_range(-0.12, 0.12), r.randf_range(-0.03, 0.05), r.randf_range(-0.1, 0.1))), Vector3(0.032, 0.0015, 0.022), ["#8a5a1e:0.9", "#9c4d1c:0.9", "#6b6a24:0.9", "#b98a2c:0.9"][q % 4], 0.0), 0.0, 0.2 * i - 0.2, 0.0)
		"carton":
			for i in 2:
				put.call("card", Vector3(0.20, 0.13, 0.006), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.20, 0.13, 0.003), ["#a77f55:0.9:0:0.6", "#c9b48a:0.9:0:0.4"][i], 0.0, 5, func(q: Vector3) -> Vector3: return q + Vector3(0, 0, 0.03 * sin(q.x * 9.0 + i))), 0.1 * i, 0.12, 0.0)
			put.call("card", Vector3(0.08, 0.06, 0.08), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.07, 0.05, 0.07), "#cbb089:0.95:0:0.2", 0.0, 4, _lumpy(n + 14, 0.11, 10.0)))
		"flats":
			for i in 4:
				put.call("card", Vector3(h.x * 0.8, h.z * 0.8, 0.012), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(h.x * 0.8, h.z * 0.8, 0.005), ["#a77f55:0.9:0:0.6", "#b48c60:0.9:0:0.6", "#c9c2b6:0.85:0:0.6", "#93704a:0.9:0:0.6"][i], 0.0, 6, func(q: Vector3) -> Vector3: return q + Vector3(0, 0, 0.05 * sin(q.x * 6.0 + i * 1.3))), 0.05 * i, 0.02 * i, 0.0)
				(out[-1] as Array)[1] = _t(0.05 * i, 0.02 * i, 0.0, Basis(Vector3.RIGHT, PI / 2.0))
		"mattress":
			for i in 6:
				put.call("spring", Vector3(0.05, 0.10, 0.05), func(s: Solid, _l: bool) -> void: _spring(s, 0.10, 0.042), -0.5 + 0.2 * i, 0.08, 0.35 * sin(i * 2.4))
			for i in 4:
				put.call("foam", Vector3(0.15, 0.06, 0.11), func(s: Solid, _l: bool) -> void: _foam(s, Vector3(0.15, 0.06, 0.11), 50 + i), -0.4 + 0.27 * i, 0.10, 0.3 * cos(i * 2.1))
			for i in 2:
				put.call("soft", Vector3(0.26, 0.02, 0.10), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.26, 0.006, 0.10), ["#cfcbbd:0.9:0:0.6", "#b9c3cc:0.9:0:0.6"][i], 0.0, 6, func(q: Vector3) -> Vector3: return q + Vector3(0, 0.05 * sin(q.x * 9.0), 0)), 0.3 * (i * 2 - 1), 0.12, 0.0)
		"cans":
			var paint := ["#c8231c:0.25:0.5", "#1d5fae:0.25:0.5", "#d8d8d4:0.25:0.6", "#2f8a4c:0.25:0.5", "#e0a818:0.25:0.5"]
			for i in 9:
				put.call("metal", Vector3(0.033, 0.060, 0.033), func(s: Solid, _l: bool) -> void: _tin(s, paint[(i + n) % 5]), 0.17 * sin(i * 2.4), 0.05 * cos(i * 1.3), 0.17 * cos(i * 2.4))
		"battery":
			for i in 2:
				put.call("metal", Vector3(0.09, 0.07, 0.006), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.09, 0.07, 0.003), "#54565a:0.6:0.5:0.5", 0.0, 3), 0.0, 0.0, 0.04 * i)


static func _tin(s: Solid, col: String) -> void:
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, -0.052), Vector2(0.026, -0.055), Vector2(0.033, -0.046), Vector2(0.033, -0.015), Vector2(0.033, 0.015), Vector2(0.033, 0.044), Vector2(0.027, 0.055)], col, 14)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.028, 0.055), Vector2(0.025, 0.051), Vector2(0.0, 0.051)], "#c4c8cb:0.25:0.8:0.2", 14)


static func _jug(s: Solid) -> void:
	s.box(Vector3(0, -0.02, 0), Vector3(0.070, 0.085, 0.052), "#e4e8e8:0.3:0:0.4", 0.02, 4)
	s.turned(Vector3(0, 0.06, 0), Vector3.UP, [Vector2(0.052, 0.0), Vector2(0.024, 0.035), Vector2(0.022, 0.05)], "#e4e8e8:0.3:0:0.4", 12)
	s.turned(Vector3(0, 0.11, 0), Vector3.UP, [Vector2(0.024, 0.0), Vector2(0.024, 0.014), Vector2(0.0, 0.016)], "#2a62b0:0.4", 12)
	s.tube([Vector3(0.05, 0.05, 0), Vector3(0.082, 0.03, 0), Vector3(0.082, -0.03, 0), Vector3(0.064, -0.05, 0)], 0.010, "#e4e8e8:0.3:0:0.4", 6)


## Kitchen scraps: peel, crusts, a chop bone and something green.
static func _scraps(s: Solid, n: int) -> void:
	_foam(s, Vector3(0.06, 0.015, 0.045), 60 + n, "#5a4a20:0.35:0:0.2")
	for i in 3:
		var a := TAU * i / 3.0 + n
		s.tube([Vector3(0.05, 0.03, 0), Vector3(0.05 + cos(a) * 0.045, 0.028, sin(a) * 0.045), Vector3(0.05 + cos(a) * 0.09, 0.005, sin(a) * 0.09)], [0.010, 0.014, 0.004], "#d8b42c:0.5:0:0.2", 6)
	s.box(_t(-0.05, 0.03, 0.03, Basis(Vector3.UP, 0.6)), Vector3(0.035, 0.012, 0.030), "#c08a48:0.9:0:0.2", 0.008)
	s.box(_t(-0.04, 0.025, -0.04), Vector3(0.045, 0.006, 0.035), "#4f8a30:0.5:0:0.2", 0.0, 4, _lumpy(n + 3, 0.05, 14.0))


static func _wedge(s: Solid, h: Vector3, a0: float, a1: float, skin: String, loose: bool) -> void:
	var at := func(a: float, t: float, r: float) -> Vector3:
		# Round, dented at the stem and ribbed.
		var c := cos(t) * (1.0 + 0.055 * absf(cos(a * 5.0))) * r
		return Vector3(cos(a) * c * h.x, (sin(t) * 0.92 - 0.24 * pow(absf(sin(t)), 6.0) * signf(t)) * h.y * r, sin(a) * c * h.z)
	s.use(skin)
	var across := 8
	var up := 9
	for i in across:
		for j in up:
			var p := []
			var nn := []
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var v: Vector3 = at.call(lerpf(a0, a1, float(q.x) / across), lerpf(-PI / 2.0, PI / 2.0, float(q.y) / up), 1.0)
				p.append(v)
				nn.append((v / h).normalized())
			s.quad4(p, nn)
	if not loose:
		return
	for a: float in [a0, a1]:
		var out := Vector3(-sin(a), 0, cos(a)) * (1.0 if a == a1 else -1.0)
		for j in up:
			var t0 := lerpf(-PI / 2.0, PI / 2.0, float(j) / up)
			var t1 := lerpf(-PI / 2.0, PI / 2.0, float(j + 1) / up)
			s.use("#eca43c:0.35:0:0.1")
			s.quad(at.call(a, t0, 1.0), at.call(a, t1, 1.0), at.call(a, t1, 0.74), at.call(a, t0, 0.74), out)
	s.use("#d98a2a:0.3:0:0.1")
	for i in 4:
		for j in 6:
			var p := []
			var nn := []
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var v: Vector3 = at.call(lerpf(a0, a1, float(q.x) / 4.0), lerpf(-PI / 2.0, PI / 2.0, float(q.y) / 6.0), 0.74)
				p.append(v)
				nn.append(-(v / h).normalized())
			s.quad4(p, nn)


static func _couch(out: Array, h: Vector3, z: Vector3, n: int, long: bool, r: RandomNumberGenerator) -> void:
	var c := ["#5a4634:0.95:0:0.5", "#7b2f2a:0.95:0:0.4", "#56646b:0.95:0:0.5", "#7d7a4c:0.95:0:0.5"][n] as String
	var seats := 3 if long else 1
	var plump := func(q: Vector3) -> Vector3: return q * (1.0 + 0.10 * (1.0 - clampf(Vector2(q.x / 0.30, q.z / 0.30).length(), 0.0, 1.0)))
	# The frame and the back break across the middle: whole, the first half draws both.
	var bw := h.x - 0.03
	var kw := h.x - 0.05
	for e: float in [-1.0, 1.0]:
		var base := func(s: Solid, l: bool) -> void:
			if not l:
				if e < 0.0:
					s.box(Vector3(bw / 2.0, 0, 0), Vector3(bw, 0.14, h.z - 0.05), c, 0.03, 8)
			else:
				s.box(Vector3.ZERO, Vector3(bw / 2.0, 0.14, h.z - 0.05), c, 0.03, 6)
				# Laths, webbing and springs at the break.
				for q: float in [-0.28, 0.0, 0.28]:
					s.box(_t(-e * (bw / 2.0 + 0.06), -0.06, q, Basis(Vector3.UP, q * 0.6)), Vector3(0.12, 0.022, 0.028), PINE, 0.0)
				s.box(Vector3(-e * (bw / 2.0 + 0.003), 0, 0), Vector3(0.004, 0.115, h.z - 0.09), FOAM, 0.0)
				for q: float in [-0.18, 0.02, 0.2]:
					var was := s.at
					s.at = was * _t(-e * (bw / 2.0 + 0.05), 0.05, q, Basis(Vector3.BACK, e * 0.8))
					_spring(s, 0.09, 0.04)
					s.at = was
			for f: float in [-1.0, 1.0]:
				var foot := Vector3(e * (h.x - 0.12 - bw / 2.0), -0.21, f * (h.z - 0.14) - 0.02)
				s.rod(foot, foot + Vector3(0, 0.08, 0), 0.025, "#24170e:0.4", 8)
		out.append(["soft", _t(e * bw / 2.0, -h.y + 0.21, 0.02), Vector3(bw / 2.0, 0.14, h.z - 0.05), base])
		var back := func(s: Solid, l: bool) -> void:
			if not l:
				if e < 0.0:
					s.box(Vector3(kw / 2.0, 0, 0), Vector3(kw, h.y - 0.09, 0.10), c, 0.07, 8)
				return
			s.box(Vector3.ZERO, Vector3(kw / 2.0, h.y - 0.09, 0.10), c, 0.05, 6)
			s.box(Vector3(-e * (kw / 2.0 - 0.01), 0, 0), Vector3(0.03, h.y - 0.14, 0.075), FOAM, 0.0, 4, _lumpy(n + 5, 0.06, 7.0))
			s.box(_t(-e * (kw / 2.0 + 0.05), 0.12, 0.0, Basis(Vector3.BACK, 0.25)), Vector3(0.10, 0.022, 0.022), PINE, 0.0)
			s.box(_t(-e * (kw / 2.0 + 0.03), -0.16, 0.0, Basis(Vector3.BACK, -0.2)), Vector3(0.09, 0.022, 0.022), PINE, 0.0)
		var tilt := Basis(Vector3.RIGHT, 0.16)
		out.append(["soft", _t(e * kw / 2.0, 0.08, h.z - 0.14, tilt), Vector3(kw / 2.0, h.y - 0.09, 0.10), back])
		var arm := func(s: Solid, l: bool) -> void:
			s.box(Vector3.ZERO, Vector3(0.10, 0.27, h.z - 0.02), c, 0.085, 5)
			if l:
				s.box(Vector3(-e * 0.095, -0.02, 0.02), Vector3(0.012, 0.20, h.z - 0.10), FOAM, 0.0, 4, _lumpy(n + 9, 0.04, 6.0))
				s.box(Vector3(-e * 0.10, -0.12, 0.0), Vector3(0.015, 0.02, h.z - 0.05), PINE, 0.0)
		out.append(["soft", _t(e * (h.x - 0.10), -h.y + 0.32, 0.0), Vector3(0.10, 0.27, h.z - 0.02), arm])
	var w := (z.x - 0.42) / seats
	for i in seats:
		var x := -z.x / 2.0 + 0.21 + w * (i + 0.5)
		var turn := Basis(Vector3.BACK, r.randf_range(-0.05, 0.05))
		if not (n == 2 and i == 1):
			var seat := func(s: Solid, l: bool) -> void:
				s.box(Vector3.ZERO, Vector3(w / 2.0 - 0.008, 0.075, h.z - 0.15), c, 0.06, 4, plump)
				if l:
					s.box(Vector3(0.06, 0.055, -0.05), Vector3(0.10, 0.05, 0.05), FOAM, 0.0, 4, _lumpy(i + 70, 0.07, 9.0))
			out.append(["soft", _t(x, -h.y + 0.42, -0.08, turn), Vector3(w / 2.0 - 0.008, 0.075, h.z - 0.15), seat])
		var pad := func(s: Solid, l: bool) -> void:
			s.box(Vector3.ZERO, Vector3(w / 2.0 - 0.012, 0.20, 0.075), c, 0.065, 4)
			if l:
				s.box(Vector3(-0.05, 0.02, -0.055), Vector3(0.05, 0.11, 0.045), FOAM, 0.0, 4, _lumpy(i + 80, 0.07, 9.0))
		out.append(["soft", _t(x, 0.17, h.z - 0.29, Basis(Vector3.RIGHT, 0.24)), Vector3(w / 2.0 - 0.012, 0.20, 0.075), pad])
	# A tear with the filling coming out, seen at the curb already.
	var tear := func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.09, 0.02, 0.05), "#e6dfc8:0.98:0:0.3", 0.018, 4)
	out.append(["foam", _t(h.x * 0.55, -h.y + 0.50, -h.z * 0.35), Vector3(0.09, 0.02, 0.05), tear])
	for i in (4 if long else 2):
		var x := (i - (1.5 if long else 0.5)) * h.x * 0.45
		out.append(["foam", _t(x, 0.0, 0.0), Vector3(0.13, 0.06, 0.10), func(s: Solid, _l: bool) -> void: _foam(s, Vector3(0.13, 0.06, 0.10), 90 + i), {"in": true}])
		out.append(["spring", _t(x + 0.1, -0.05, 0.05), Vector3(0.05, 0.10, 0.05), func(s: Solid, _l: bool) -> void: _spring(s, 0.10, 0.042), {"in": true}])
		out.append(["wood", _t(x, -0.1, 0.1, Basis(Vector3.UP, i * 0.9)), Vector3(0.28, 0.022, 0.028), func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.28, 0.022, 0.028), PINE, 0.002), {"in": true, "snap": PINE}])


static func _fridge(out: Array, h: Vector3, n: int) -> void:
	var c := ["#e3e4e2:0.28:0:0.6", "#d8d2bb:0.30:0:0.7", "#a9adb0:0.30:0.6:0.5", "#7d8a52:0.32:0:0.7"][n] as String
	var hb := h - Vector3(0, 0.03, 0.045)
	var shell := func(s: Solid, l: bool) -> void:
		if not l:
			s.box(Vector3.ZERO, hb, c, 0.018, 6)
		else:
			# Open at the front, with its white liner and foam between.
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * (hb.x - 0.022), 0, 0), Vector3(0.022, hb.y, hb.z), c, 0.010, 6)
				s.box(Vector3(e * (hb.x - 0.046), 0, -0.01), Vector3(0.003, hb.y - 0.04, hb.z - 0.02), "#eef0ee:0.35:0:0.2", 0.0, 5)
				s.box(Vector3(0, e * (hb.y - 0.022), 0), Vector3(hb.x - 0.04, 0.022, hb.z), c, 0.010, 5)
			s.box(Vector3(0, 0, hb.z - 0.02), Vector3(hb.x - 0.04, hb.y - 0.04, 0.018), c, 0.006, 6)
			s.box(Vector3(0, 0, hb.z - 0.042), Vector3(hb.x - 0.045, hb.y - 0.045, 0.003), "#eef0ee:0.35:0:0.2", 0.0, 5)
			s.box(Vector3(0, hb.y - 0.50, 0.0), Vector3(hb.x - 0.045, 0.022, hb.z - 0.03), "#eef0ee:0.35:0:0.2", 0.0, 4)
		s.box(Vector3(0, -h.y + 0.015, -h.z + 0.015), Vector3(h.x - 0.03, 0.035, 0.02), "trim", 0.004)
		s.box(Vector3(0, -0.22, h.z - 0.040), Vector3(h.x - 0.05, 0.45, 0.006), "#101010:0.6:0.4", 0.0, 4)
		for i in 9:
			s.rod(Vector3(-h.x + 0.08, -0.57 + i * 0.09, h.z - 0.027), Vector3(h.x - 0.08, -0.57 + i * 0.09, h.z - 0.027), 0.005, "#101010:0.6", 6)
	out.append(["metal", _t(0, 0.02, 0.035), hb, shell])
	for q: Array in [[h.y - 0.27, 0.245, h.y - 0.40, 0.09], [-0.26, h.y - 0.30, 0.12, 0.16]]:
		var hy: float = q[1]
		var door := func(s: Solid, l: bool) -> void:
			s.box(Vector3.ZERO, Vector3(h.x - 0.004, hy, 0.030), c, 0.022, 5)
			s.box(Vector3(h.x - 0.07, float(q[2]) - float(q[0]), -0.050), Vector3(0.014, q[3], 0.016), "#c9ccce:0.2:0.8:0.2", 0.01)
			if l:
				s.box(Vector3(0, 0, 0.034), Vector3(h.x - 0.05, hy - 0.04, 0.006), "#eef0ee:0.35:0:0.2", 0.0, 4)
				for i in (3 if hy > 0.3 else 1):
					s.box(Vector3(0, -hy + 0.12 + i * 0.28, 0.060), Vector3(h.x - 0.08, 0.030, 0.028), "#dfe6e8:0.2:0:0.2", 0.004, 3)
		out.append(["metal", _t(0, q[0], -h.z + 0.032), Vector3(h.x - 0.004, hy, 0.040), door])
	for i in 3:
		var shelf := func(s: Solid, _l: bool) -> void:
			for q in 9:
				s.rod(Vector3(-0.29 + q * 0.0725, 0, -0.24), Vector3(-0.29 + q * 0.0725, 0, 0.24), 0.003, "#dfe3e6:0.2:0.7:0.2", 4)
			for e: float in [-0.24, 0.0, 0.24]:
				s.rod(Vector3(-0.30, 0, e), Vector3(0.30, 0, e), 0.005, "#dfe3e6:0.2:0.7:0.2", 5)
		out.append(["metal", _t(0, -0.5 + 0.28 * i, 0.0), Vector3(0.30, 0.008, 0.24), shelf, {"in": true}])
	var pump := func(s: Solid, _l: bool) -> void:
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, -0.09), Vector2(0.08, -0.085), Vector2(0.10, -0.04), Vector2(0.10, 0.03), Vector2(0.07, 0.08), Vector2(0.0, 0.095)], "#0e0e10:0.45:0.2:0.6", 14)
		s.tube([Vector3(0.05, 0.08, 0), Vector3(0.14, 0.10, 0.02), Vector3(0.20, 0.02, 0.05), Vector3(0.26, 0.05, -0.03)], 0.006, "copper", 6)
	out.append(["wood", _t(0, -h.y + 0.14, 0.18), Vector3(0.10, 0.09, 0.10), pump, {"in": true}])
	var crisper := func(s: Solid, _l: bool) -> void:
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * 0.26, 0, 0), Vector3(0.004, 0.09, 0.17), "#cfe0e4:0.12:0:0.2", 0.0, 3)
			s.box(Vector3(0, 0, e * 0.17), Vector3(0.26, 0.09, 0.004), "#cfe0e4:0.12:0:0.2", 0.0, 3)
		s.box(Vector3(0, -0.088, 0), Vector3(0.26, 0.004, 0.17), "#cfe0e4:0.12:0:0.2", 0.0, 3)
	out.append(["plastic", _t(0, -h.y + 0.30, 0), Vector3(0.26, 0.09, 0.17), crisper, {"in": true}])


static func _washer(out: Array, h: Vector3) -> void:
	const W := "#e6e7e6:0.28:0:0.6"
	var shell := func(s: Solid, l: bool) -> void:
		if not l:
			s.box(Vector3.ZERO, h - Vector3(0, 0, 0.01), W, 0.02, 6)
			return
		var b := h - Vector3(0, 0, 0.01)
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * (b.x - 0.006), 0, 0), Vector3(0.006, b.y, b.z), W, 0.0, 6)
			s.box(Vector3(0, 0, e * (b.z - 0.006)), Vector3(b.x, b.y, 0.006), W, 0.0, 6)
		s.box(Vector3(0, -b.y + 0.006, 0), Vector3(b.x, 0.006, b.z), "worn", 0.0, 4)
	out.append(["metal", _t(0, 0, 0.01), h - Vector3(0, 0, 0.01), shell])
	var lid := func(s: Solid, l: bool) -> void:
		if l:
			s.box(Vector3.ZERO, Vector3(h.x, 0.012, h.z - 0.01), W, 0.006, 5)
	out.append(["metal", _t(0, h.y - 0.012, 0.01), Vector3(h.x, 0.012, h.z - 0.01), lid])
	var panel := func(s: Solid, _l: bool) -> void:
		s.box(Vector3.ZERO, Vector3(h.x - 0.01, 0.06, 0.008), "#b8bcc0:0.3", 0.004, 4)
		for x: float in [0.12, 0.20]:
			s.rod(Vector3(x, 0, -0.004), Vector3(x, 0, -0.026), 0.022, "#d6d8da:0.3", 14)
	out.append(["plastic", _t(0, h.y - 0.07, -h.z + 0.004), Vector3(h.x - 0.01, 0.06, 0.016), panel])
	var door := func(s: Solid, _l: bool) -> void:
		s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.235, 0.0), Vector2(0.235, 0.022), Vector2(0.215, 0.035), Vector2(0.175, 0.028), Vector2(0.165, 0.012)], "#c4c8cb:0.2:0.6:0.3", 28)
		s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.168, 0.010), Vector2(0.12, 0.028), Vector2(0.0, 0.034)], "#0a0e12:0.05:0.2:0", 28)
	out.append(["glass", _t(0, -0.02, -h.z + 0.01), Vector3(0.235, 0.235, 0.03), door, {"snap": "#c4c8cb:0.2:0.6:0.3"}])
	var drum := func(s: Solid, _l: bool) -> void:
		s.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.17, -0.17), Vector2(0.24, -0.16), Vector2(0.245, -0.08), Vector2(0.24, 0.0), Vector2(0.245, 0.08), Vector2(0.24, 0.15), Vector2(0.0, 0.17)], "#c8ccd0:0.22:0.85:0.2", 22)
		s.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.235, -0.155), Vector2(0.235, 0.145), Vector2(0.0, 0.16)], "#6e7276:0.3:0.8:0.3", 22)
		for a in 3:
			s.box(_t(0.21 * cos(a * TAU / 3.0), 0.21 * sin(a * TAU / 3.0), 0.0, Basis(Vector3.BACK, a * TAU / 3.0)), Vector3(0.022, 0.018, 0.13), "#d8dadc:0.3:0.6:0.2", 0.008)
	out.append(["metal", _t(0, -0.02, 0.02), Vector3(0.245, 0.245, 0.17), drum, {"in": true}])
	var stone := func(s: Solid, _l: bool) -> void: s.box(Vector3.ZERO, Vector3(0.20, 0.07, 0.10), "concrete", 0.012, 3)
	out.append(["wood", _t(0, h.y - 0.16, 0.12), Vector3(0.20, 0.07, 0.10), stone, {"in": true}])
	var motor := func(s: Solid, _l: bool) -> void:
		s.rod(Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.065, "#2a2c30:0.5:0.4", 14)
		s.rod(Vector3(-0.055, 0, 0), Vector3(0.055, 0, 0), 0.070, "copper", 14)
	out.append(["wood", _t(0.08, -h.y + 0.12, 0.05), Vector3(0.09, 0.07, 0.07), motor, {"in": true}])


static func _bicycle(out: Array, h: Vector3, n: int) -> void:
	var c := ["#b0201c:0.3:0.3", "#1f5fa8:0.3:0.3", "#2a7a4a:0.3:0.3", "#d8a020:0.3:0.3"][n] as String
	var low := -h.y + 0.33
	var rear := Vector3(0.50, low, 0)
	var front := Vector3(-0.50, low, 0)
	var crank := Vector3(0.09, low - 0.05, 0)
	var seat := Vector3(0.24, h.y - 0.16, 0)
	var head := Vector3(-0.32, h.y - 0.20, 0)
	var neck := Vector3(-0.36, h.y - 0.36, 0)
	var frame := func(s: Solid, _l: bool) -> void:
		for q: Array in [[crank, seat, 0.016], [seat, head, 0.016], [crank, neck, 0.019], [head, neck, 0.021]]:
			s.tube([q[0], (q[0] as Vector3).lerp(q[1], 0.5), q[1]], q[2], c, 8)
		for e: float in [-1.0, 1.0]:
			var o := Vector3(0, 0, e * 0.045)
			s.tube([crank + o * 0.6, rear + o], 0.009, c, 6)
			s.tube([seat + Vector3(-0.02, -0.06, 0) + o * 0.3, rear + o], 0.008, c, 6)
			s.tube([neck + o * 0.4, front + o], 0.010, c, 6)
			s.tube([crank + o * 0.5, crank + Vector3(e * 0.10, -0.11, e * 0.07)], 0.009, "steel", 6)
			s.box(crank + Vector3(e * 0.10, -0.115, e * 0.115), Vector3(0.045, 0.010, 0.035), "black", 0.004)
		s.turned(crank + Vector3(0, 0, 0.035), Vector3.BACK, [Vector2(0.03, 0.0), Vector2(0.085, 0.0), Vector2(0.085, 0.004), Vector2(0.03, 0.004)], "worn", 18)
		s.tube([crank + Vector3(0, 0.085, 0.037), rear + Vector3(0, 0.035, 0.037), rear + Vector3(0.035, 0, 0.037), rear + Vector3(0, -0.035, 0.037), crank + Vector3(0, -0.085, 0.037)], 0.006, "#1a1613:0.6:0.5", 4)
	out.append(["metal", Transform3D.IDENTITY, Vector3(0.50, 0.30, 0.06), frame])
	for at: Vector3 in [rear, front]:
		var wheel := func(s: Solid, _l: bool) -> void:
			var ring := []
			var rim := []
			for i in 25:
				var a := TAU * i / 24.0
				ring.append(Vector3(cos(a) * 0.315, sin(a) * 0.315, 0))
				rim.append(Vector3(cos(a) * 0.290, sin(a) * 0.290, 0))
			s.tube(ring, 0.017, "rubber", 6, false)
			s.tube(rim, 0.011, "chrome", 5, false)
			for i in 16:
				var a := TAU * i / 16.0
				s.rod(Vector3(0, 0, 0.022 * (1.0 if i % 2 else -1.0)), Vector3(cos(a) * 0.29, sin(a) * 0.29, 0), 0.0016, "steel", 3)
			s.rod(Vector3(0, 0, -0.035), Vector3(0, 0, 0.035), 0.018, "steel", 8)
		out.append(["metal", Transform3D(Basis.IDENTITY, at), Vector3(0.32, 0.32, 0.03), wheel])
	var bars := func(s: Solid, _l: bool) -> void:
		s.tube([Vector3(0.10, 0.02, -0.27), Vector3(0.0, 0.05, -0.20), Vector3(-0.02, 0.03, 0.0), Vector3(0.0, 0.05, 0.20), Vector3(0.10, 0.02, 0.27)], 0.011, "chrome", 7)
		for e: float in [-1.0, 1.0]:
			s.tube([Vector3(0.12, 0.012, e * 0.275), Vector3(0.05, 0.035, e * 0.237)], 0.016, "rubber", 7)
		s.rod(Vector3(-0.02, 0.03, 0), Vector3(0.01, -0.12, 0), 0.012, "chrome", 7)
	out.append(["metal", _t(head.x - 0.02, h.y - 0.09, 0), Vector3(0.07, 0.05, 0.27), bars])
	var saddle := func(s: Solid, _l: bool) -> void:
		s.box(Vector3(0.03, 0.02, 0), Vector3(0.10, 0.025, 0.065), "#141416:0.7:0:0.4", 0.022, 3)
		s.box(Vector3(-0.09, 0.02, 0), Vector3(0.07, 0.018, 0.022), "#141416:0.7:0:0.4", 0.016, 2)
		s.rod(Vector3(0, 0.0, 0), Vector3(-0.02, -0.12, 0), 0.012, "steel", 7)
	out.append(["soft", _t(seat.x + 0.02, h.y - 0.05, 0), Vector3(0.12, 0.035, 0.065), saddle])


# ---------------------------------------------------------------- pressed waste

## A block of it, the middle of its foot at the origin: `half` its size, `face` the side that is all things and not
## only colour (+1 toward +Z, -1 toward -Z, 0 for every side). `more` things are stuck in it. Made beside the game
## when it is asked for early with `ahead`.
static func pressed(name_: String, half: Vector3, face: int, more: int, n: int, ahead := false) -> ArrayMesh:
	var k := "wall:" + name_
	if ahead:
		if not _task.has(k) and not _has(_walls, k):
			Solid.material()
			TrashFx.waste()
			_task[k] = WorkerThreadPool.add_task(First.of("trash", _press.bind(k, half, face, more, n)))
		return null
	_finish(k)
	if not _has(_walls, k):
		_press(k, half, face, more, n)
	_lock.lock()
	var q: Array = _walls[k]
	_lock.unlock()
	if q[2] == null:
		var m: ArrayMesh = (q[0] as Solid).mesh(TrashFx.waste())
		var s: Solid = q[1]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s.v
		a[Mesh.ARRAY_NORMAL] = s.n
		a[Mesh.ARRAY_COLOR] = s.c
		a[Mesh.ARRAY_TEX_UV] = s.u
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(1, Solid.material())
		q[0] = null
		q[1] = null
		q[2] = m
		return m
	return q[2]


static func _press(k: String, half: Vector3, face: int, more: int, n: int) -> void:
	var f := FastNoiseLite.new()
	f.seed = n + 5
	f.frequency = 1.6
	f.fractal_octaves = 3
	var deep := minf(0.16, half.z * 0.4)
	var rough := func(v: Vector3) -> Vector3:
		var o := Vector3.ZERO
		if face == 0:
			o = Vector3(f.get_noise_3dv(v * 1.6), f.get_noise_3dv(v * 1.6 + Vector3(5, 0, 0)), f.get_noise_3dv(v * 1.6 + Vector3(0, 5, 0))) * 0.20 * minf(1.0, half.y * 2.0)
		elif signf(v.z) == float(face):
			o.z = f.get_noise_3dv(v * 1.4) * deep * 2.0 * smoothstep(0.0, half.z, absf(v.z))
		return v + o
	var mass := Solid.new()
	mass.box(Vector3(0, half.y, 0), half, "white", 0.0, 10, rough)
	var r := RandomNumberGenerator.new()
	r.seed = n
	var s := Solid.new()
	for i in more:
		# A place on one of its sides, and which way is out there.
		var side := 2 if face != 0 else [0, 0, 1, 2, 2][r.randi() % 5] as int
		var out := Vector3.ZERO
		out[side] = float(face) if face != 0 else (1.0 if side == 1 or r.randf() < 0.5 else -1.0)
		var at := Vector3(r.randf_range(-0.92, 0.92) * half.x, r.randf_range(-0.92, 0.92) * half.y, r.randf_range(-0.92, 0.92) * half.z)
		at[side] = out[side] * half[side]
		at = (rough.call(at) as Vector3) + Vector3(0, half.y, 0)
		var b := Basis(Quaternion(Vector3.UP, out)) if absf(out.y) < 0.99 else Basis.IDENTITY
		b = Basis.from_euler(Vector3(r.randf_range(-0.35, 0.35), r.randf_range(-0.35, 0.35), r.randf_range(-0.35, 0.35))) * b * Basis(Vector3.UP, r.randf() * TAU)
		s.at = Transform3D(b, at)
		scrap(s, r)
	_lock.lock()
	_walls[k] = [mass, s, null]
	_lock.unlock()


## Something flattened, lying in the plane of the drawing's own x and z.
static func scrap(s: Solid, r: RandomNumberGenerator) -> void:
	var n := r.randi() % 1000
	match r.randi() % 16:
		0, 1, 2, 3, 4:
			var c := ["#101012:0.24:0:0.3", "#131416:0.26:0:0.3", "#dcdcd6:0.34:0:0.6", "#e4e3dd:0.36:0:0.6", "#1b2a20:0.28:0:0.3", "#2a4f86:0.3:0:0.3"][r.randi() % 6] as String
			s.box(Vector3.ZERO, Vector3(r.randf_range(0.14, 0.26), r.randf_range(0.03, 0.06), r.randf_range(0.12, 0.20)), c, 0.0, 6, _lumpy(n, 0.09, 6.0))
		5, 6, 7:
			var c := ["#a77f55:0.9:0:0.6", "#b48c60:0.9:0:0.6", "#93704a:0.9:0:0.6", "#c9c2b6:0.85:0:0.6"][r.randi() % 4] as String
			var bend := r.randf_range(4.0, 11.0)
			s.box(Vector3.ZERO, Vector3(r.randf_range(0.12, 0.28), 0.004, r.randf_range(0.10, 0.20)), c, 0.0, 6, func(q: Vector3) -> Vector3: return q + Vector3(0, 0.03 * sin(q.x * bend + n) + 0.02 * sin(q.z * bend * 1.4), 0))
		8, 9, 10:
			var c := ["#573a26:0.6:0:0.4", "#d9d5cc:0.6:0:0.5", "#9a6a38:0.6:0:0.4", "#c29a62:0.85:0:0.5"][r.randi() % 4] as String
			var l := r.randf_range(0.12, 0.34)
			var w := r.randf_range(0.02, 0.07)
			s.box(Vector3.ZERO, Vector3(l, 0.009, w), c, 0.0)
			for i in 3:
				s.tube([Vector3(l - 0.01, 0, (i - 1) * w * 0.6), Vector3(l + r.randf_range(0.03, 0.10), 0.01, (i - 1) * w * 0.7)], [0.008, 0.001], PALE, 4)
		11, 12:
			var c := ["#c8231c:0.3:0.5", "#1d5fae:0.3:0.5", "#c4c8cb:0.3:0.7", "#2f8a4c:0.3:0.5"][r.randi() % 4] as String
			s.box(Vector3.ZERO, Vector3(0.036, 0.012, 0.056), c, 0.0, 3, _lumpy(n, 0.03, 18.0))
		13:
			_foam(s, Vector3(r.randf_range(0.06, 0.13), 0.03, r.randf_range(0.05, 0.09)), n)
		14:
			s.box(Vector3.ZERO, Vector3(r.randf_range(0.08, 0.2), 0.012, r.randf_range(0.05, 0.10)), ["#7b2f2a:0.95:0:0.4", "#35506e:0.95:0:0.4", "#8a8456:0.95:0:0.4"][r.randi() % 3], 0.0, 5, _lumpy(n, 0.07, 9.0))
		15:
			s.box(Vector3.ZERO, Vector3(r.randf_range(0.10, 0.2), 0.006, r.randf_range(0.10, 0.16)), ["#e3e4e2:0.3:0.1:0.6", "#a9adb0:0.3:0.6:0.5"][r.randi() % 2], 0.0, 5, _lumpy(n, 0.09, 7.0))
