class_name GearCloseup
## What a power crew opens on the ground, as it looks from an arm's length: the green cabinets on their pads with their doors
## shut and open, the plugs on the cables, the switchgear and its fuse, and the small instruments in them. Everything is
## about the foot or the fixing point that PowerModels and LoopModels give it, front to -Z.
##
## Inside, the plate with the bushings lies DEEP behind the doors; what is plugged into it is given by where the doors shut.

const GREEN := "#3a5540:0.46:0.0:0.9"
const GREEN_IN := "#2f4635:0.55:0.0:0.6"
const PLATE := "#8d968f:0.55:0.0:0.8"
const SEAM := "#0b0f0c:0.9:0.0:0.2"
const STEEL := "#9a9ea0:0.38:0.75:0.7"
const EPDM := "#1b1b1d:0.62:0.0:0.6"
const JACKET := "#141416:0.7:0.0:0.8"
const TIN := "#b4b6b4:0.35:0.8:0.5"
const COPPER := "#b06a3a:0.32:0.85:0.4"
const GLASTIC := "#8a3a22:0.55:0.0:0.5"
const EPOXY := "#7d2a1c:0.30:0.0:0.4"
const PORCELAIN := "#8f979b:0.18:0.0:0.4"
const INK := "#111111:0.6:0.0:0.3"
const PAPER := "#dcdcd4:0.45:0.0:0.6"
const DEEP := 0.16

static var _made := {}
static var _drafts := {}             # worked out beside the game, not yet a mesh
static var _shut := {}
static var _lock := Mutex.new()
static var _task := -1


## The mesh of something, made once. Beside the game only its corners are worked out: letters and meshes belong to the
## renderer, which may want the main thread. So nobody ever holds the lock while something is made, and the game doesn't wait.
static func _of(key: Variant, build: Callable) -> ArrayMesh:
	var beside := OS.get_thread_caller_id() != OS.get_main_thread_id()
	_lock.lock()
	var m: ArrayMesh = _made.get(key)
	var s: FineSolid = _drafts.get(key)
	_lock.unlock()
	if m or beside and s:
		return m
	if s == null:
		s = FineSolid.new()
		s.letters_later = beside
		build.call(s)
	if beside:
		_lock.lock()
		_drafts[key] = s
		_lock.unlock()
		return null
	m = s.whole()
	_lock.lock()
	_made[key] = m
	_drafts.erase(key)
	_lock.unlock()
	return m


## Has the large ones made beside the game while the crew is on its way, so that nothing stops when the doors open.
static func ready(three: Array, lines_left: bool, switch: bool, more: Array[Callable] = []) -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	Solid.material()
	_task = WorkerThreadPool.add_task(func() -> void:
		for big: bool in three:
			pad(big, lines_left)
		if switch:
			gear()
		for what in more:
			what.call())


## Hands a mesh to whoever builds in kits: see `finish`.
static func give(kit: Dictionary, m: ArrayMesh) -> void:
	kit["closeup"] = m


## A kit as one mesh, whatever it was built of.
static func finish(kit: Dictionary) -> ArrayMesh:
	var mine: ArrayMesh = kit.get("closeup")
	kit.erase("closeup")
	if mine == null:
		return Hardware.commit(kit)
	if kit.is_empty():
		return mine
	var m: ArrayMesh = mine.duplicate()
	var rest := Hardware.commit(kit)
	for i in rest.get_surface_count():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rest.surface_get_arrays(i))
		m.surface_set_material(m.get_surface_count() - 1, rest.surface_get_material(i))
	return m


# ---------------------------------------------------------------- the cabinets, shut

## By kind of cabinet: half its width, where its walls begin and end, its front and its back, half its slab.
const SIZES := {
	"pad_one": [0.45, 0.08, 0.86, -0.40, 0.40, Vector2(0.60, 0.55)],
	"pad_three": [0.90, 0.10, 1.34, -0.80, 0.10, Vector2(1.10, 1.0)],
	"pad_gear": [0.96, 0.10, 1.41, -0.80, 0.80, Vector2(1.20, 1.0)],
}


static func shut(kind: String, far := false) -> ArrayMesh:
	var key := [kind, far]
	if not _shut.has(key):
		var s := FineSolid.new()
		var q: Array = SIZES[kind]
		_slab(s, q)
		_body(s, kind, q, q[3])
		_front(s, kind, q)
		if kind == "pad_gear":
			s.at = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			_front(s, kind, q)
			s.at = Transform3D.IDENTITY
		_shut[[kind, false]] = s.whole()
		_shut[[kind, true]] = s.plain()
	return _shut[key]


static func _slab(s: FineSolid, q: Array) -> void:
	var o: Vector2 = q[5]
	s.level = FineSolid.NEAR
	s.span(Vector3(-o.x, -0.15, -o.y), Vector3(o.x, q[1], o.y), "concrete", 0.018)
	s.level = FineSolid.FAR
	s.span(Vector3(-o.x, -0.15, -o.y), Vector3(o.x, q[1], o.y), "concrete", 0.0)
	s.level = FineSolid.ALL


## The walls from `from` to the back, the lid, and what is bolted to them.
static func _body(s: FineSolid, kind: String, q: Array, from: float) -> void:
	var w: float = q[0]
	var y0: float = q[1]
	var y1: float = q[2]
	var back: float = q[4]
	s.level = FineSolid.FAR
	s.span(Vector3(-w, y0, from), Vector3(w, y1, back), GREEN, 0.0)
	s.span(Vector3(-w - 0.03, y1 - 0.02, q[3] - 0.03), Vector3(w + 0.03, y1 + 0.04, back + 0.03), GREEN, 0.0)
	s.level = FineSolid.NEAR
	# Water stands on the concrete, so the steel goes at the foot first.
	s.span(Vector3(-w, y0, from), Vector3(w, y1, back), GREEN, 0.006)
	for e: float in [-1.0, 1.0]:
		s.rusty(Vector3(e * (w + 0.0012), y0, from), Vector3(e * (w + 0.0012), y0, back), 0.15, Vector3(e, 0, 0), GREEN)
	s.rusty(Vector3(-w, y0, back + 0.0012), Vector3(w, y0, back + 0.0012), 0.15, Vector3.BACK, GREEN)
	# The lid: a pan with rolled edges that sheds the rain, a little higher in the middle.
	var lx := w + 0.032
	var z0: float = q[3] - 0.035
	var z1 := back + 0.032
	s.span(Vector3(-lx, y1 - 0.045, z0), Vector3(lx, y1 + 0.018, z1), GREEN, 0.014)
	s.span(Vector3(-lx + 0.02, y1 + 0.01, z0 + 0.02), Vector3(lx - 0.02, y1 + 0.036, z1 - 0.02), GREEN, 0.024)
	for x: float in [-1.0, 1.0]:
		for z: float in [lerpf(q[3], back, 0.24), lerpf(q[3], back, 0.80)]:
			s.bolt(Vector3(x * w, y1 - 0.10, z), Vector3(x, 0, 0), 0.013, GREEN)
	s.level = FineSolid.ALL
	if kind == "pad_three":
		# The tank behind, with the fins that cool it.
		s.span(Vector3(-0.8, 0.10, 0.1), Vector3(0.8, 1.2, 0.7), GREEN, 0.0)
		for i in 13:
			var x := -0.75 + i * 0.125
			s.span(Vector3(x - 0.008, 0.2, 0.7), Vector3(x + 0.008, 1.1, 0.87), GREEN, 0.0)
		s.level = FineSolid.NEAR
		s.span(Vector3(-0.77, 1.06, 0.70), Vector3(0.77, 1.12, 0.76), GREEN, 0.012)
		s.span(Vector3(-0.77, 0.18, 0.70), Vector3(0.77, 0.24, 0.76), GREEN, 0.012)
		s.level = FineSolid.ALL


## Two doors with their hinges outside, the lock between them, and what is stuck on.
static func _front(s: FineSolid, kind: String, q: Array) -> void:
	var w: float = q[0]
	var y0: float = q[1] + 0.035
	var y1: float = float(q[2]) - 0.05
	var z: float = q[3]
	s.level = FineSolid.NEAR
	s.span(Vector3(-w + 0.008, y0 - 0.008, z - 0.001), Vector3(w - 0.008, y1 + 0.006, z + 0.004), SEAM, 0.0)
	for e: float in [-1.0, 1.0]:
		var x0 := e * 0.004
		var x1 := e * (w - 0.014)
		s.span(Vector3(minf(x0, x1), y0, z - 0.014), Vector3(maxf(x0, x1), y1, z), GREEN, 0.005)
		s.rusty(Vector3(x0 + e * 0.005, y0 + 0.004, z - 0.0145), Vector3(x1 - e * 0.005, y0 + 0.004, z - 0.0145), 0.10, Vector3.FORWARD, GREEN)
		for y: float in ([0.22, 0.78] if kind == "pad_one" else [0.14, 0.5, 0.86]):
			var p := Vector3(e * (w - 0.006), lerpf(y0, y1, y), z - 0.017)
			s.rod(p - Vector3(0, 0.035, 0), p + Vector3(0, 0.035, 0), 0.0085, GREEN, 8)
			s.rod(p - Vector3(0, 0.012, 0), p + Vector3(0, 0.012, 0), 0.0092, SEAM, 8)
			s.box(p + Vector3(-e * 0.026, 0, 0.0015), Vector3(0.020, 0.032, 0.002), GREEN, 0.0015)
	# The pocket with the bolt that needs a five-sided wrench, and the lock through its hasp.
	var h := lerpf(y0, y1, 0.52)
	s.box(Vector3(-0.055, h, z - 0.0145), Vector3(0.034, 0.062, 0.003), GREEN, 0.003)
	s.box(Vector3(-0.055, h, z - 0.0165), Vector3(0.026, 0.053, 0.002), SEAM, 0.0)
	s.tube([Vector3(-0.055, h + 0.028, z - 0.014), Vector3(-0.055, h + 0.028, z - 0.027)], 0.0135, STEEL, 5)
	s.box(Vector3(-0.055, h - 0.016, z - 0.024), Vector3(0.0025, 0.013, 0.010), STEEL, 0.001)
	s.tube([Vector3(-0.064, h - 0.040, z - 0.028), Vector3(-0.064, h - 0.022, z - 0.028), Vector3(-0.059, h - 0.014, z - 0.028), Vector3(-0.051, h - 0.014, z - 0.028), Vector3(-0.046, h - 0.022, z - 0.028), Vector3(-0.046, h - 0.040, z - 0.028)], 0.0028, STEEL, 6)
	s.box(Vector3(-0.055, h - 0.050, z - 0.028), Vector3(0.016, 0.014, 0.0085), "#a9842f:0.35:0.8:0.6", 0.003)
	s.level = FineSolid.ALL
	var by := 0.26 if kind == "pad_one" else 0.45
	var big := Vector2(0.095, 0.095) if kind == "pad_one" else Vector2(0.15, 0.15)
	s.warning(Vector3(by, lerpf(y0, y1, 0.66), z - 0.0150), big)
	s.level = FineSolid.NEAR
	var note := Vector3(-by, lerpf(y0, y1, 0.82), z - 0.0150)
	s.label(note, Vector2(0.075, 0.030) if kind == "pad_one" else Vector2(0.12, 0.050), PAPER, [["CALL BEFORE YOU DIG", 0.011 if kind == "pad_one" else 0.018, 0.010 if kind == "pad_one" else 0.018, "#8a1a12:0.5:0.0:0.3"], ["KEEP 10 FEET CLEAR IN FRONT", 0.008 if kind == "pad_one" else 0.013, -0.012 if kind == "pad_one" else -0.02, INK]])
	s.level = FineSolid.ALL


# ---------------------------------------------------------------- the cabinets, open

## A cabinet with its doors open. `lines_left`: the high side is on the left as one stands before it. Without its slab if it
## has been knocked off that.
static func pad(three: bool, lines_left: bool, loose := false) -> ArrayMesh:
	return _of(["pad", three, lines_left, loose], func(s: FineSolid) -> void:
		var kind := "pad_three" if three else "pad_one"
		var q: Array = SIZES[kind]
		var w: float = q[0]
		var h := 1.2 if three else 0.72
		var plate: float = q[3] + DEEP
		if not loose:
			_slab(s, q)
		_body(s, kind, q, plate)
		_room(s, q, DEEP)
		_doors(s, q, not three)
		# The side of the lines, with two wells for the plugs, and the side of the houses.
		var hv := 1.0 if lines_left else -1.0
		var inside := w * 0.98
		s.box(Vector3(0, 0.1 + h * 0.52, plate - DEEP * 0.42), Vector3(0.0035, h * 0.40, DEEP * 0.40), GLASTIC, 0.001)
		var row := 0.1 + h * 0.52
		var wells: Array = [0.74, 0.34] if lines_left else [0.72, 0.40]
		for i in 2:
			var p := Vector3(hv * (0.88 if three else 0.44) * float(wells[i]), row, plate)
			s.turned(p, Vector3.FORWARD, [Vector2(0.050, 0.0), Vector2(0.050, 0.006), Vector2(0.038, 0.008)], STEEL, 18)
			s.turned(p, Vector3.FORWARD, [Vector2(0.034, 0.006), Vector2(0.034, 0.028), Vector2(0.021, 0.075), Vector2(0.016, 0.078), Vector2(0.0, 0.070)], EPOXY, 16)
			for k in 3:
				var a := TAU * k / 3.0 + 0.5
				s.bolt(p + Vector3(cos(a) * 0.042, sin(a) * 0.042, -0.006), Vector3.FORWARD, 0.0045)
			s.label(p + Vector3(0, 0.074 if three else 0.066, -0.001), Vector2(0.026, 0.011), PAPER, [["H1" + "AB"[i], 0.013, 0.0, INK]])
		# The copper bar along the foot that everything is grounded to.
		var bar := Vector3(0, 0.1 + h * 0.10, plate - 0.022)
		s.box(bar, Vector3(inside * 0.93, 0.011, 0.004), COPPER, 0.001)
		for i in 9:
			s.bolt(bar + Vector3((i - 4) * inside * 0.215, 0, -0.004), Vector3.FORWARD, 0.0055)
		for e: float in [-0.86, 0.86]:
			s.box(bar + Vector3(e * inside, 0, 0.012), Vector3(0.012, 0.011, 0.010), STEEL, 0.001)
		for i in 3:
			_spade(s, Vector3(-hv * (0.88 if three else 0.44) * (0.25 + 0.25 * i), 0.1 + h * 0.62, plate), 0.1 - h * 0.02, i == 1, three, ["X1", "X0", "X3"][i])
		# A valve to draw oil, a glass to see how high it stands, and one that opens before the tank does.
		var side := -hv * w
		var tap := Vector3(side * 0.90, 0.1 + h * 0.20, plate)
		s.rod(tap, tap + Vector3(0, 0, -0.045), 0.010, "#a9842f:0.4:0.75:0.8", 10)
		s.rod(tap + Vector3(0, 0.022, -0.030), tap + Vector3(0, -0.022, -0.030), 0.013, "#a9842f:0.4:0.75:0.8", 8)
		s.rod(tap + Vector3(0, 0.022, -0.030), tap + Vector3(0, 0.030, -0.030), 0.019, "red", 10)
		var eye := Vector3(side * 0.90, 0.1 + h * 0.62, plate)
		s.turned(eye, Vector3.FORWARD, [Vector2(0.021, 0.0), Vector2(0.021, 0.008), Vector2(0.015, 0.010), Vector2(0.014, 0.005), Vector2(0.0, 0.005)], STEEL, 14)
		s.box(eye + Vector3(0, -0.005, -0.0055), Vector3(0.011, 0.006, 0.0008), "#a5701a:0.1:0.0:0.1", 0.0)
		var valve := Vector3(side * 0.90, 0.1 + h * 0.90, plate)
		s.rod(valve, valve + Vector3(0, 0, -0.030), 0.014, "#a9842f:0.4:0.75:0.6", 6)
		s.tube([valve + Vector3(0, 0, -0.034), valve + Vector3(0, -0.014, -0.040), valve + Vector3(0, -0.028, -0.034)], 0.0018, STEEL, 5)
		# Its plate: what the maker says about it.
		var np := Vector3(-hv * w * 0.62, 0.1 + h * 0.87, plate - 0.003)
		s.box(np, Vector3(0.070, 0.043, 0.0015), TIN, 0.001)
		var rows := [["OSSERLY TRANSFORMER", 0.0085, 0.030], ["300 KVA  3 PHASE  60 HZ" if three else "50 KVA  1 PHASE  60 HZ", 0.007, 0.014], ["12470 - 208Y/120" if three else "7200 - 240/120", 0.007, 0.001], ["OIL 212 GAL" if three else "OIL 41 GAL", 0.006, -0.012], ["LESS THAN 1 PPM PCB", 0.006, -0.025]]
		for r: Array in rows:
			s.text(INK, r[0], r[1], np + Vector3(0, r[2], -0.0024), 0.128)
		for x: float in [-0.064, 0.064]:
			for y: float in [-0.037, 0.037]:
				s.bolt(np + Vector3(x, y, -0.0015), Vector3.FORWARD, 0.0025))


## The walls, floor and lintel of the room behind the doors.
static func _room(s: FineSolid, q: Array, deep: float) -> void:
	var w: float = q[0]
	var y0: float = q[1]
	var y1: float = q[2]
	var z: float = q[3]
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * w, e * (w - 0.010)), y0, z), Vector3(maxf(e * w, e * (w - 0.010)), y1, z + deep), GREEN, 0.002)
		# A turned-in edge that the door shuts on, with its rubber.
		s.span(Vector3(minf(e * w, e * (w - 0.026)), y0, z), Vector3(maxf(e * w, e * (w - 0.026)), y1, z + 0.004), GREEN, 0.0015)
	s.span(Vector3(-w, y0, z), Vector3(w, y0 + 0.030, z + 0.006), GREEN, 0.002)
	s.span(Vector3(-w, y1 - 0.050, z), Vector3(w, y1, z + 0.010), GREEN, 0.002)
	s.use(PLATE)
	s.quad(Vector3(w - 0.01, y0, z + deep - 0.0015), Vector3(w - 0.01, y1, z + deep - 0.0015), Vector3(-w + 0.01, y1, z + deep - 0.0015), Vector3(-w + 0.01, y0, z + deep - 0.0015), Vector3.FORWARD)
	# The cables come up out of a hole in the slab.
	s.use(SEAM)
	s.quad(Vector3(w - 0.05, y0 + 0.003, z + 0.02), Vector3(w - 0.05, y0 + 0.003, z + deep), Vector3(-w + 0.05, y0 + 0.003, z + deep), Vector3(-w + 0.05, y0 + 0.003, z + 0.02), Vector3.UP)


## Both doors folded back: what one sees is their inside.
static func _doors(s: FineSolid, q: Array, small: bool) -> void:
	var w: float = q[0]
	var y0: float = float(q[1]) + 0.035
	var y1: float = float(q[2]) - 0.05
	var mid := (y0 + y1) / 2.0
	var half := (y1 - y0) / 2.0
	for e: float in [-1.0, 1.0]:
		var was := s.at
		s.at = was * Transform3D(Basis(Vector3.UP, e * 0.55), Vector3(e * w, mid, q[3]))
		var dw := w * 0.485
		var x := e * dw
		s.box(Vector3(x, 0, 0), Vector3(dw, half, 0.0025), GREEN_IN, 0.0)
		for p: Array in [[Vector3(x, half - 0.008, -0.009), Vector3(dw, 0.008, 0.010)], [Vector3(x, -half + 0.008, -0.009), Vector3(dw, 0.008, 0.010)], [Vector3(x - dw + 0.008, 0, -0.009), Vector3(0.008, half, 0.010)], [Vector3(x + dw - 0.008, 0, -0.009), Vector3(0.008, half, 0.010)]]:
			s.box(p[0], p[1], GREEN_IN, 0.002)
		s.level = FineSolid.NEAR
		# A hat of folded steel across the back of it to keep it flat.
		s.box(Vector3(x, -half * 0.42, -0.010), Vector3(dw - 0.02, 0.030, 0.009), GREEN_IN, 0.005)
		for k: float in [-0.7, 0.0, 0.7]:
			s.turned(Vector3(x + k * dw, -half * 0.42, -0.019), Vector3.FORWARD, [Vector2(0.006, 0.0), Vector2(0.005, 0.0015), Vector2(0.0, 0.002)], GREEN_IN, 8)
		for y: float in ([-0.6, 0.6] if small else [-0.75, 0.0, 0.75]):
			s.rod(Vector3(e * 0.004, y * half - 0.035, -0.004), Vector3(e * 0.004, y * half + 0.035, -0.004), 0.0085, STEEL, 8)
		if e > 0.0:
			# The bar of the latch, and the plan of the loop in its pocket.
			s.box(Vector3(x + dw - 0.045, 0.0, -0.013), Vector3(0.012, 0.075, 0.004), STEEL, 0.002)
			s.tube([Vector3(x + dw - 0.045, 0.03, -0.010), Vector3(x + dw - 0.045, 0.03, -0.030)], 0.011, STEEL, 5)
			s.box(Vector3(x, half * 0.35, -0.006), Vector3(dw * 0.52, half * 0.30, 0.0035), "#b9b9ae:0.6:0.0:0.6", 0.002)
			s.box(Vector3(x, half * 0.38, -0.0105), Vector3(dw * 0.47, half * 0.30, 0.0008), PAPER, 0.0)
			for k in 4:
				s.box(Vector3(x + (0.1 - 0.05 * (k % 2)) * dw, half * (0.55 - 0.09 * k), -0.0118), Vector3(dw * (0.30 - 0.05 * (k % 2)), 0.0014, 0.0002), INK, 0.0)
		else:
			var k := minf(dw * 0.62, 0.15)
			s.label(Vector3(x, half * 0.40, -0.0032), Vector2(k, k * 0.62), PAPER, [])
			s.label(Vector3(x, half * 0.40 + k * 0.36, -0.0036), Vector2(k * 0.95, k * 0.21), "#a81410:0.45:0.0:0.4", [["DANGER", k * 0.24, 0.0, PAPER]])
			s.text(INK, "LIVE PARTS INSIDE", k * 0.13, Vector3(x, half * 0.40 - k * 0.04, -0.0042), k * 1.8)
			s.text(INK, "TEST BEFORE YOU TOUCH", k * 0.11, Vector3(x, half * 0.40 - k * 0.32, -0.0042), k * 1.8)
		s.level = FineSolid.ALL
		s.at = was


## One of the lugs for the houses: a bushing through the tank, a flag of tinned copper with holes, and the cables on it.
static func _spade(s: FineSolid, p: Vector3, foot: float, neutral: bool, big: bool, name_: String) -> void:
	s.turned(p, Vector3.FORWARD, [Vector2(0.036, 0.0), Vector2(0.036, 0.006), Vector2(0.026, 0.009), Vector2(0.022, 0.030), Vector2(0.026, 0.034), Vector2(0.018, 0.040), Vector2(0.0, 0.040)], STEEL if neutral else PORCELAIN, 16)
	s.rod(p + Vector3(0, 0, -0.035), p + Vector3(0, 0, -0.058), 0.012, TIN, 10)
	s.box(p + Vector3(0, -0.034, -0.062), Vector3(0.024, 0.054, 0.005), TIN, 0.002)
	s.label(p + Vector3(0, 0.054, -0.001), Vector2(0.018, 0.010), PAPER, [[name_, 0.012, 0.0, INK]])
	for k in (2 if big else 1):
		var z := -0.071 if k == 0 else -0.053
		for x: float in ([-0.012, 0.012] if big else [0.0]):
			var top := p + Vector3(x, -0.040, z)
			s.box(top, Vector3(0.0095, 0.028, 0.0035), TIN, 0.002)
			for y: float in [-0.013, 0.013]:
				s.bolt(top + Vector3(0, y, -0.0035), Vector3.FORWARD, 0.0052)
			s.rod(top + Vector3(0, -0.026, 0), top + Vector3(0, -0.062, 0), 0.0095, TIN, 10)
			var out := Vector3(x * 1.8, 0, 0)
			var line := [top + Vector3(0, -0.060, 0), top + out + Vector3(0, -0.12, 0.004), Vector3(top.x + out.x * 1.4, lerpf(foot, top.y, 0.3), top.z + 0.010), Vector3(top.x + out.x, foot, top.z + 0.022)]
			s.tube(line, 0.0125, JACKET, 10)
			if neutral:
				s.tube([line[0], (line[0] as Vector3).lerp(line[1], 0.55)], 0.0133, "white", 10)
	if neutral:
		# The strap that ties the middle one to the tank.
		s.tube([p + Vector3(0.020, -0.060, -0.060), p + Vector3(0.050, -0.075, -0.045), p + Vector3(0.055, -0.090, 0.0)], 0.004, COPPER, 6)


# ---------------------------------------------------------------- what is plugged in

## The plug of a high cable, on its bushing or parked on a stand beside it.
static func elbow(on: bool, down: float) -> ArrayMesh:
	return _of(["elbow", on, snappedf(down, 0.01)], func(s: FineSolid) -> void:
		var z := DEEP - 0.030
		if not on:
			# The stand it is parked on: a bracket on the tank with a dead bushing.
			s.box(Vector3(0, 0, DEEP - 0.012), Vector3(0.036, 0.030, 0.003), STEEL, 0.001)
			s.box(Vector3(0, -0.026, DEEP - 0.036), Vector3(0.030, 0.003, 0.026), STEEL, 0.001)
			s.turned(Vector3(0, 0, DEEP - 0.014), Vector3.FORWARD, [Vector2(0.026, 0.0), Vector2(0.026, 0.022), Vector2(0.018, 0.045)], EPOXY, 14)
			z -= 0.038
		# The nose that goes over the bushing, with the ring one checks it by.
		s.turned(Vector3(0, 0, z), Vector3.FORWARD, [Vector2(0.024, -0.002), Vector2(0.030, 0.0), Vector2(0.0315, 0.006), Vector2(0.029, 0.010), Vector2(0.028, 0.060), Vector2(0.031, 0.072), Vector2(0.031, 0.098), Vector2(0.026, 0.110), Vector2(0.014, 0.116), Vector2(0.0, 0.117)], EPDM, 18)
		s.turned(Vector3(0, 0, z - 0.011), Vector3.FORWARD, [Vector2(0.0295, 0.0), Vector2(0.0295, 0.005)], "#c9a21c:0.5:0.0:0.4", 18)
		# The eye that the stick pulls it by.
		var f := z - 0.112
		s.tube([Vector3(-0.013, 0, f + 0.006), Vector3(-0.014, 0, f - 0.012), Vector3(-0.007, 0, f - 0.024), Vector3(0.007, 0, f - 0.024), Vector3(0.014, 0, f - 0.012), Vector3(0.013, 0, f + 0.006)], 0.0035, STEEL, 7)
		# The leg: thick where the cable is pressed on, thin at the seal.
		var x := z - 0.084
		s.turned(Vector3(0, 0.026, x), Vector3.DOWN, [Vector2(0.0, 0.0), Vector2(0.020, 0.002), Vector2(0.027, 0.010), Vector2(0.029, 0.045), Vector2(0.0285, 0.105), Vector2(0.024, 0.150), Vector2(0.0205, 0.190), Vector2(0.0215, 0.196), Vector2(0.0205, 0.202), Vector2(0.017, 0.206)], EPDM, 16)
		# The cap of the test point, and the ear with the wire to ground.
		s.turned(Vector3(0, -0.055, x - 0.024), Vector3.FORWARD, [Vector2(0.011, 0.0), Vector2(0.011, 0.012), Vector2(0.007, 0.016), Vector2(0.0, 0.016)], "#2b2b2e:0.5:0.0:0.4", 10)
		s.box(Vector3(0.030, -0.095, x), Vector3(0.007, 0.007, 0.003), EPDM, 0.002)
		var foot := -down * 1.24
		s.tube([Vector3(0.032, -0.096, x), Vector3(0.036, -0.13, x - 0.004), Vector3(0.022, -0.19, x - 0.004), Vector3(0.020, foot * 0.80, DEEP - 0.045), Vector3(0.040, foot * 0.80, DEEP - 0.028)], 0.0016, COPPER, 5)
		s.tube([Vector3(0, -0.165, x), Vector3(0, -0.215, x + 0.004), Vector3(0.004, foot * 0.82, DEEP - 0.050), Vector3(0, foot, DEEP - 0.050)], 0.0150, JACKET, 12)
		s.box(Vector3(0, -0.232, x + 0.005), Vector3(0.0165, 0.010, 0.0165), "#a81410:0.5:0.0:0.4", 0.006))


## The yellow plug that ties a dead cable to ground, and its cable to the bar at the foot.
static func ground(down: float) -> ArrayMesh:
	return _of(["ground", snappedf(down, 0.01)], func(s: FineSolid) -> void:
		const YELLOW := "#d9a80f:0.5:0.0:0.6"
		s.turned(Vector3(0, 0, DEEP - 0.045), Vector3.FORWARD, [Vector2(0.022, 0.0), Vector2(0.031, 0.002), Vector2(0.028, 0.045), Vector2(0.030, 0.060), Vector2(0.026, 0.085), Vector2(0.0, 0.092)], YELLOW, 18)
		s.tube([Vector3(-0.012, 0, DEEP - 0.13), Vector3(-0.012, 0, DEEP - 0.15), Vector3(0, 0, DEEP - 0.160), Vector3(0.012, 0, DEEP - 0.15), Vector3(0.012, 0, DEEP - 0.13)], 0.0032, STEEL, 6)
		var z := DEEP - 0.105
		s.tube([Vector3(0, 0.0, z), Vector3(0, -0.05, z), Vector3(0, -0.085, z)], [0.024, 0.020, 0.013], YELLOW, 14)
		s.tube([Vector3(0, -0.08, z), Vector3(0.02, -0.12, z - 0.01), Vector3(0.075, -down * 0.72, z + 0.01), Vector3(0.10, -down + 0.03, DEEP - 0.010)], 0.0115, YELLOW, 10)
		# The clamp, with the bolt that the stick turns.
		var c := Vector3(0.10, -down, DEEP - 0.010)
		s.box(c, Vector3(0.018, 0.024, 0.012), "#a9842f:0.4:0.75:0.6", 0.004)
		s.rod(c + Vector3(0, 0, -0.010), c + Vector3(0, 0, -0.046), 0.006, STEEL, 8)
		s.tube([c + Vector3(-0.009, 0, -0.044), c + Vector3(-0.009, 0, -0.060), c + Vector3(0.009, 0, -0.060), c + Vector3(0.009, 0, -0.044)], 0.003, STEEL, 6))


## Tells whether a fault went through: a little window with a flag behind it.
static func flag(tripped: bool) -> ArrayMesh:
	return _of(["flag", tripped], func(s: FineSolid) -> void:
		s.rod(Vector3(0, 0, DEEP + 0.02), Vector3(0, 0, 0.0), 0.007, STEEL, 8)
		s.turned(Vector3(0, 0, 0.012), Vector3.FORWARD, [Vector2(0.0, 0.0), Vector2(0.024, 0.0), Vector2(0.027, 0.004), Vector2(0.027, 0.046), Vector2(0.024, 0.050), Vector2(0.019, 0.050), Vector2(0.018, 0.043)], "#26272a:0.5:0.0:0.5", 22)
		s.turned(Vector3(0, 0, 0.012), Vector3.FORWARD, [Vector2(0.018, 0.043), Vector2(0.0, 0.0431)], "#e23a10:0.35:0.0:0.0" if tripped else "#e6e6e0:0.35:0.0:0.0", 22)
		s.text("#ffffff:0.4:0.0:0.0" if tripped else INK, "F" if tripped else "OK", 0.014, Vector3(0, 0, -0.0320))
		s.tube([Vector3(0, -0.027, 0.0), Vector3(0, -0.040, 0.0), Vector3(0, -0.044, -0.008)], 0.003, STEEL, 6))


## The oil's temperature: a black pointer for now, and a red one that stays where it was hottest.
static func dial(hot: bool) -> ArrayMesh:
	return _of(["dial", hot], func(s: FineSolid) -> void:
		s.rod(Vector3(0, 0, DEEP + 0.03), Vector3(0, 0, 0.0), 0.011, "#a9842f:0.4:0.75:0.6", 8)
		face(s, Vector3.ZERO, 0.052, ["0", "60", "120", "180", "240", "300"], "°F", 0.825 if hot else -0.15, 2.1 if hot else 0.225))


## A round instrument that faces -Z: its numbers from the lower left round to the lower right, a black pointer and a red one
## that stays behind, each as an angle from the top, clockwise.
static func face(s: FineSolid, p: Vector3, r: float, numbers: Array, unit: String, now: float, most: float) -> void:
	s.turned(p, Vector3.FORWARD, [Vector2(0.0, -0.004), Vector2(r * 0.96, -0.004), Vector2(r, 0.002), Vector2(r, r * 0.42), Vector2(r * 0.95, r * 0.47), Vector2(r * 0.88, r * 0.47), Vector2(r * 0.86, r * 0.36)], STEEL, 28)
	var z := r * 0.36
	s.turned(p, Vector3.FORWARD, [Vector2(r * 0.86, z), Vector2(0.0, z + 0.00005)], "#ecece6:0.4:0.0:0.1", 28)
	s.level = FineSolid.NEAR
	var marks := (numbers.size() - 1) * 5
	for k in marks + 1:
		var a := 2.25 - 4.5 * k / marks
		var long := r * (0.075 if k % 5 == 0 else 0.045)
		var way := Vector3(sin(a), cos(a), 0.0)
		s.box(Transform3D(Basis(Vector3.BACK, -a), p + way * (r * 0.80 - long) + Vector3(0, 0, -z - 0.0003)), Vector3(r * (0.014 if k % 5 == 0 else 0.008), long, 0.0002), INK, 0.0)
	for k in numbers.size():
		var a := 2.25 - 4.5 * k / (numbers.size() - 1)
		s.text(INK, numbers[k], r * 0.13, p + Vector3(sin(a), cos(a), 0) * r * 0.52 + Vector3(0, 0, -z - 0.0004))
	s.text(INK, unit, r * 0.13, p + Vector3(0, -r * 0.42, -z - 0.0004))
	s.level = FineSolid.ALL
	for q: Array in [["#c01a12:0.5:0.0:0.0", most, 0.003], [INK, now, 0.006]]:
		var turn := Basis(Vector3.BACK, q[1])
		s.box(Transform3D(turn, p + turn * Vector3(0, r * 0.26, 0) + Vector3(0, 0, -z - float(q[2]))), Vector3(r * 0.026, r * 0.42, 0.0005), q[0], 0.0)
	s.turned(p + Vector3(0, 0, -z), Vector3.FORWARD, [Vector2(r * 0.09, 0.0), Vector2(r * 0.09, 0.008), Vector2(0.0, 0.009)], INK, 10)


# ---------------------------------------------------------------- the switchgear

const GEAR_DEEP := 0.30

## A stack of sheds that holds something live away from the steel, along -Z or down.
static func _insulator(s: FineSolid, p: Vector3, way: Vector3, l: float, r: float, what := PORCELAIN) -> void:
	var line := [Vector2(r * 0.55, 0.0)]
	var many := maxi(3, roundi(l / 0.040))
	for k in many:
		var y := l * (k + 0.5) / many
		line.append_array([Vector2(r * 0.55, y - l * 0.36 / many), Vector2(r, y), Vector2(r * 0.95, y + l * 0.10 / many), Vector2(r * 0.55, y + l * 0.22 / many)])
	line.append_array([Vector2(r * 0.55, l), Vector2(0.0, l)])
	s.turned(p, way, line, what, 11)


## The end of a high cable in the switchgear: sheds, a lug, and the cable down through the floor.
static func _ending(s: FineSolid, p: Vector3, foot: float) -> void:
	s.box(p + Vector3(0, -0.018, 0), Vector3(0.013, 0.026, 0.004), TIN, 0.002)
	s.bolt(p + Vector3(0, -0.006, -0.004), Vector3.FORWARD, 0.007)
	_insulator(s, p + Vector3(0, -0.040, 0), Vector3.DOWN, 0.15, 0.032, "#77797c:0.6:0.0:0.4")
	s.tube([p + Vector3(0, -0.185, 0), p + Vector3(0, -0.24, 0.0), p + Vector3(0, -0.28, 0.0)], [0.021, 0.021, 0.015], EPDM, 12)
	s.tube([p + Vector3(0, -0.27, 0), Vector3(p.x, foot, p.z + 0.02)], 0.0150, JACKET, 12)


## The switchgear with its two street doors open: on the right the blades of the switch, on the left what the fuse goes into.
static func gear() -> ArrayMesh:
	return _of("gear", func(s: FineSolid) -> void:
		var q: Array = SIZES.pad_gear
		var plate: float = q[3] + GEAR_DEEP
		_slab(s, q)
		_body(s, "pad_gear", q, plate)
		s.at = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		_front(s, "pad_gear", q)
		s.at = Transform3D.IDENTITY
		_room(s, q, GEAR_DEEP)
		_doors(s, q, false)
		s.box(Vector3(0, 0.76, plate - GEAR_DEEP / 2.0), Vector3(0.006, 0.64, GEAR_DEEP / 2.0 - 0.01), PLATE, 0.001)
		var live := plate - 0.17
		for i in 3:
			var x := 0.24 + i * 0.25
			# A blade between two posts, hinged below, its jaw and the horn that breaks the arc above.
			for y: float in [0.70, 1.12]:
				_insulator(s, Vector3(x, y, plate), Vector3.FORWARD, 0.15, 0.040)
				s.box(Vector3(x, y, live + 0.012), Vector3(0.022, 0.030, 0.006), COPPER, 0.002)
			for e: float in [-0.010, 0.010]:
				s.box(Vector3(x + e, 0.905, live - 0.018), Vector3(0.0028, 0.235, 0.014), COPPER, 0.001)
			for y: float in [0.70, 1.115]:
				s.rod(Vector3(x - 0.020, y, live - 0.018), Vector3(x + 0.020, y, live - 0.018), 0.007, STEEL, 8)
			s.box(Vector3(x, 1.17, live - 0.016), Vector3(0.026, 0.045, 0.030), "#3a3230:0.7:0.0:0.4", 0.006)
			_ending(s, Vector3(x, 0.665, live), 0.10)
			s.label(Vector3(x, 1.265, plate - 0.004), Vector2(0.022, 0.020), ["#a81410:0.5:0.0:0.4", "#dcdcd4:0.5:0.0:0.4", "#17407e:0.5:0.0:0.4"][i], [["ABC"[i], 0.026, 0.0, INK if i == 1 else PAPER]])
			if i < 2:
				s.box(Vector3(x + 0.125, 0.86, live), Vector3(0.0025, 0.42, 0.10), GLASTIC, 0.001)
		# The shaft that throws all three at once.
		s.rod(Vector3(0.05, 0.80, live + 0.055), Vector3(0.92, 0.80, live + 0.055), 0.012, STEEL, 10)
		for i in 3:
			s.rod(Vector3(0.24 + i * 0.25, 0.80, live + 0.055), Vector3(0.24 + i * 0.25, 0.84, live - 0.010), 0.007, GLASTIC, 8)
		# The clips for the fuse, the bar it is fed from, and the cable it feeds.
		for y: float in [0.62, 1.10]:
			_insulator(s, Vector3(-0.38, y, plate), Vector3.FORWARD, 0.15, 0.042)
			s.box(Vector3(-0.38, y, live + 0.014), Vector3(0.030, 0.034, 0.005), COPPER, 0.002)
			for e: float in [-1.0, 1.0]:
				s.box(Transform3D(Basis(Vector3.UP, e * 0.18), Vector3(-0.38 + e * 0.036, y, live - 0.024)), Vector3(0.0022, 0.022, 0.034), COPPER, 0.001)
		s.box(Vector3(-0.38, 1.18, live + 0.014), Vector3(0.014, 0.060, 0.004), COPPER, 0.001)
		s.box(Vector3(-0.50, 1.24, live + 0.014), Vector3(0.38, 0.018, 0.004), COPPER, 0.001)
		_ending(s, Vector3(-0.38, 0.565, live + 0.004), 0.10)
		for x: float in [-0.80, -0.20]:
			_insulator(s, Vector3(x, 1.24, plate), Vector3.FORWARD, 0.15, 0.036)
		for x: float in [-0.68, -0.10]:
			s.box(Vector3(x, 0.80, live + 0.01), Vector3(0.0025, 0.46, 0.11), GLASTIC, 0.001)
		s.label(Vector3(-0.80, 0.62, plate - 0.003), Vector2(0.075, 0.055), PAPER, [["FUSE THE SAME SIZE ONLY", 0.012, 0.028, INK], ["40E  15.5 KV", 0.018, -0.004, "#a81410:0.5:0.0:0.3"], ["TARNWICK SWITCHGEAR", 0.009, -0.036, INK]])
		s.box(Vector3(0, 0.150, plate - 0.022), Vector3(0.90, 0.014, 0.004), COPPER, 0.001)
		for i in 11:
			s.bolt(Vector3((i - 5) * 0.165, 0.150, plate - 0.026), Vector3.FORWARD, 0.0065))


static func fuse(blown: bool) -> ArrayMesh:
	return _of(["fuse", blown], func(s: FineSolid) -> void:
		var z := GEAR_DEEP - 0.17 + 0.06 - 0.028
		s.turned(Vector3(0, -0.19, z), Vector3.UP, [Vector2(0.0275, 0.0), Vector2(0.0275, 0.38)], "#c9b98e:0.32:0.0:0.5", 18)
		for y: float in [-0.235, 0.235]:
			s.turned(Vector3(0, y - 0.045, z), Vector3.UP, [Vector2(0.024, 0.0), Vector2(0.031, 0.003), Vector2(0.031, 0.087), Vector2(0.024, 0.090), Vector2(0.0, 0.090)] if y > 0.0 else [Vector2(0.0, 0.0), Vector2(0.024, 0.0), Vector2(0.031, 0.003), Vector2(0.031, 0.087), Vector2(0.024, 0.090)], TIN, 18)
			s.turned(Vector3(0, y, z), Vector3.UP, [Vector2(0.0322, -0.020), Vector2(0.0322, 0.020)], COPPER, 18)
		s.label(Vector3(0, 0.02, z - 0.0285), Vector2(0.018, 0.075), PAPER, [["40E", 0.016, 0.045, "#a81410:0.5:0.0:0.2"], ["15.5 KV", 0.009, 0.015, INK], ["TARNWICK", 0.009, -0.035, INK]])
		# The ring for the stick.
		s.tube([Vector3(0, 0.27, z - 0.02), Vector3(-0.018, 0.282, z - 0.045), Vector3(-0.012, 0.292, z - 0.068), Vector3(0.012, 0.292, z - 0.068), Vector3(0.018, 0.282, z - 0.045), Vector3(0, 0.27, z - 0.02)], 0.0042, STEEL, 7)
		if blown:
			# The pin has come out at the bottom, and the tube is scorched above it.
			s.rod(Vector3(0, -0.278, z), Vector3(0, -0.330, z), 0.0085, "#d03a18:0.45:0.0:0.2", 10)
			s.turned(Vector3(0, -0.19, z), Vector3.UP, [Vector2(0.0281, 0.0), Vector2(0.0281, 0.055), Vector2(0.0277, 0.080)], "#15110e:0.95:0.0:0.4", 18))
