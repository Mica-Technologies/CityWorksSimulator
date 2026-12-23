class_name MetroCars
extends Node3D
## A train to look at and stand in: five cars that open into each other, doors that slide, and a cab at each end. It shows what a
## MetroTrain is doing; what is done in the cab goes to whoever listens (`crew`).

const FLOOR := 1.08
const WIDE := 1.42
const HALF := 8.86                  # half a car
const ROOF := 3.62
const DOOR := 0.72                  # half a doorway
const HEAD := 3.05                  # its top
const BULK := -7.0                  # the wall behind the cab

const SKIN := Color(0.60, 0.61, 0.62)
const DARK := Color(0.05, 0.055, 0.06)
const INSIDE := Color(0.70, 0.71, 0.69)
const LIT := 0.55

static var _shell := {}
static var _leaf := {}
static var _panes := {}

var train: MetroTrain
var color := Color.RED
var cars: Array[Node3D] = []
var cabs: Array[Dictionary] = []    # by end: 0 the head, 1 the tail
var leaves: Array = []              # by car: [[node, side, door or -1 for all three, way]]
var ajar: Array = []                # by car: the amber lamp over each door that is not shut
var lamps: Array[OmniLight3D] = []
var metro: Metro
var _roll := AudioStreamPlayer3D.new()
var _whine := AudioStreamPlayer3D.new()
var _door := AudioStreamPlayer3D.new()
var _brake := AudioStreamPlayer3D.new()
var _was := [0.0, 0.0]
var _drawn := [-1.0, -1.0]          # how far open they were last put
var _odd := 0                       # doors that stuck or are locked shut when they were last built
var _signs: Array[Label3D] = []
var _t := 0.0


static func make(t: MetroTrain, col: Color, m: Metro) -> MetroCars:
	var c := MetroCars.new()
	c.train = t
	c.color = col
	c.metro = m
	return c


func _ready() -> void:
	for i in MetroTrain.CARS:
		var n := Node3D.new()
		add_child(n)
		cars.append(n)
		var inner := Node3D.new()
		inner.name = "Shell"
		n.add_child(inner)
		var end := i == 0 or i == MetroTrain.CARS - 1
		if i == MetroTrain.CARS - 1:
			inner.rotation.y = PI
		MetroKit.node(inner, _body(end, color))
		var glass := MetroKit.node(inner, _glass(end))
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glass.visibility_range_end = 90.0
		leaves.append([])
		ajar.append([])
		for side: int in [-1, 1]:
			for d in 3:
				var a := MetroKit.node(n, _knob(), Vector3(side * (WIDE + 0.02), HEAD + 0.14, MetroTrain.DOORS[d]), MetroKit.glow(Color(1.0, 0.55, 0.08), 3.0))
				a.visible = false
				ajar[i].append([a, side, d])
		var o := OmniLight3D.new()
		o.position = Vector3(0, 2.9, 0)
		o.omni_range = 9.0
		o.light_energy = 1.1
		o.light_color = Color(0.98, 0.97, 0.92)
		o.light_cull_mask = 0xFFFFF & ~MetroSquares.LAYER
		o.distance_fade_enabled = true
		o.distance_fade_begin = 25.0
		o.distance_fade_length = 10.0
		n.add_child(o)
		lamps.append(o)
		for z: float in [-2.8, 2.8]:
			for y: float in [0.0, PI]:
				_signs.append(MetroKit.words(n, "", Vector3(0, 3.02, z + (0.03 if y == 0.0 else -0.03)), 0.11, Color(1.0, 0.62, 0.15), y))
		# Whoever walks into a shut train bumps into it.
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = 2
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(WIDE * 2.0, 2.4, 17.9)
		cs.shape = bx
		cs.position.y = FLOOR + 1.25
		b.add_child(cs)
		n.add_child(b)
	for e in 2:
		cabs.append(_cab(e))
	for q: Array in [[_roll, _rumble(), 160.0, 9.0], [_whine, _hum(), 120.0, 5.0], [_door, _chime(), 60.0, 4.0], [_brake, _air(), 60.0, 4.0]]:
		var p: AudioStreamPlayer3D = q[0]
		p.stream = q[1]
		p.max_distance = q[2]
		p.unit_size = q[3]
		cars[0 if p in [_whine, _brake] else 2].add_child(p)
	show_(0.0, 0.0)


## The doors of a car: those that move together are one mesh for each side and way. Only a car with a door that does something
## else has them one by one.
func _hang(i: int) -> void:
	for l: Array in leaves[i]:
		l[0].queue_free()
	leaves[i].clear()
	var odd := (train.stuck + train.cut).any(func(q: Array) -> bool: return q[0] == i)
	for side: int in [-1, 1]:
		for w: int in [-1, 1]:
			for d: int in ([0, 1, 2] if odd else [-1]):
				var l := MetroKit.node(cars[i], _door_leaf(side, w, color, d))
				var p := MetroKit.node(l, _pane(side, d))
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				p.visibility_range_end = 90.0
				leaves[i].append([l, side, d, w])


func _set_doors() -> void:
	var t := train
	var odd := hash([t.stuck, t.cut])
	if leaves[0].is_empty() or odd != _odd:
		_odd = odd
		for i in cars.size():
			_hang(i)
	elif _drawn == t.doors:
		return
	_drawn = t.doors.duplicate()
	for i in cars.size():
		for l: Array in leaves[i]:
			var open: float = t.doors[0 if l[1] < 0 else 1]
			if l[2] >= 0 and _has(t.stuck, i, l[1], l[2]):
				open = maxf(open, 0.45)
			if l[2] >= 0 and _has(t.cut, i, l[1], l[2]):
				open = 0.0
			(l[0] as Node3D).position.z = float(l[3]) * DOOR * 0.98 * open
		for a: Array in ajar[i]:
			a[0].visible = t.doors[0 if a[1] < 0 else 1] > 0.02 and not _has(t.cut, i, a[1], a[2]) or _has(t.stuck, i, a[1], a[2])


static func _has(list: Array, i: int, side: int, d: int) -> bool:
	return list.any(func(q: Array) -> bool: return q[0] == i and q[1] == side and q[2] == d)


# ---------------------------------------------------------------- every frame

## `late` is how long ago the train was last stepped.
func show_(late: float, delta: float) -> void:
	var t := train
	var x := t.x
	t.x = minf(t.path.length, x + t.v * late + 0.5 * t.a * late * late)
	for i in cars.size():
		cars[i].global_transform = t.car(i)
	t.x = x
	_set_doors()
	for s in 2:
		if t.doors[s] > 0.0 and _was[s] <= 0.0 or t.doors[s] < 1.0 and _was[s] >= 1.0:
			_door.play()
		_was[s] = t.doors[s]
	var fast := clampf(t.v / 22.0, 0.0, 1.0)
	_loop(_roll, fast > 0.01, -26.0 + 26.0 * sqrt(fast), 0.55 + 0.7 * fast)
	_loop(_whine, fast > 0.01 and absf(t.push) > 0.05, -22.0 + 12.0 * minf(1.0, absf(t.push)), 0.35 + 1.9 * fast)
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_slow()


func _loop(p: AudioStreamPlayer3D, on: bool, db: float, pitch: float) -> void:
	if on and not p.playing:
		p.play()
	elif not on and p.playing:
		p.stop()
	p.volume_db = db
	p.pitch_scale = pitch


func _slow() -> void:
	var t := train
	var to: MetroNet.Station = metro.net.last(t.line, t.way)
	var s := t.next_stop()
	var text := "%s to %s" % [metro.net.lines[t.line].name, to.name]
	if not s.is_empty():
		text = ("This is %s" if t.at_stop() == s and t.v < 0.5 else "Next: %s") % metro.net.stations[s.id].name
	if t.state == "yard":
		text = "Not in service"
	for l in _signs:
		l.text = text
	for o in lamps:
		o.visible = t.lit
	for e in 2:
		_gauges(cabs[e], e == 0)


func psi() -> float:
	return clampf(-train.push / 1.2, 0.0, 1.3) * 72.0 if train.v > 0.0 or train.notch < 0 or train.ai else 40.0


func _gauges(c: Dictionary, head: bool) -> void:
	var t := train
	var on: bool = head and (t.ai or metro.key_in(t))
	(c.beam as SpotLight3D).visible = head and metro.lights_on(t)
	(c.white as Node3D).visible = head and metro.lights_on(t)
	(c.red as Node3D).visible = not head
	(c.sign as Label3D).text = "%s  %s" % [metro.net.lines[t.line].letter, metro.net.last(t.line, t.way).name if head else ""]
	if not on:
		c.speed.text = ""
		c.code.text = ""
		c.more.text = ""
		c.doors.text = ""
		return
	c.speed.text = "%d" % roundi(t.v / MetroNet.MPH)
	c.code.text = "LIMIT %d" % int(t.code) if t.tripped == "" else "TRIPPED"
	c.code.modulate = Color(1.0, 0.25, 0.2) if t.over > 0.0 or t.penalty or t.tripped != "" else Color(0.4, 1.0, 0.5)
	c.more.text = "%s\nBRAKE %d psi\nPOWER %s" % [handle(t), roundi(psi()), "OFF" if t.dead else "600 V"]
	c.doors.text = "DOORS CLOSED" if t.shut() else "DOOR OPEN"
	c.doors.modulate = Color(0.4, 1.0, 0.5) if t.shut() else Color(1.0, 0.6, 0.1)


static func handle(t: MetroTrain) -> String:
	if t.emergency:
		return "EMERGENCY"
	if t.penalty:
		return "BRAKES ON"
	return "COAST" if t.notch == 0 else ("POWER %d" % t.notch if t.notch > 0 else "BRAKE %d" % -t.notch)


# ---------------------------------------------------------------- shapes

static func _side(k: MetroKit, m: float, from: float, to: float, y0: float, y1: float, col: Color, what := MetroKit.METAL) -> void:
	k.quad(Vector3(m * WIDE, y0, from), Vector3(m * WIDE, y0, to), Vector3(m * WIDE, y1, to), Vector3(m * WIDE, y1, from), col, what, 0.06, Vector3(m, 0, 0))
	var i := m * (WIDE - 0.09)
	k.quad(Vector3(i, y0, from), Vector3(i, y0, to), Vector3(i, y1, to), Vector3(i, y1, from), INSIDE, MetroKit.PAINT, LIT, Vector3(-m, 0, 0))


## A car: with `cab`, its front has a cab and a nose; otherwise both ends are open to the next.
static func _body(cab: bool, col: Color) -> ArrayMesh:
	var key := "%s %s" % [cab, col.to_html()]
	if _shell.has(key):
		return _shell[key]
	var k := MetroKit.new()
	var front := -HALF
	# Doorways with walls between, and a window in each wall.
	var edges := [front]
	for d: float in MetroTrain.DOORS:
		edges.append(d - DOOR)
		edges.append(d + DOOR)
	edges.append(HALF)
	for m: float in [-1.0, 1.0]:
		for i in range(0, edges.size(), 2):
			var a: float = edges[i]
			var b: float = edges[i + 1]
			_side(k, m, a, b, FLOOR - 0.25, FLOOR + 0.62, SKIN)
			_side(k, m, a, b, FLOOR + 0.62, FLOOR + 0.80, col, MetroKit.PAINT)
			var w := 0.18
			_side(k, m, a, a + w, FLOOR + 0.80, HEAD - 0.12, SKIN)
			_side(k, m, b - w, b, FLOOR + 0.80, HEAD - 0.12, SKIN)
			_side(k, m, a, b, HEAD - 0.12, ROOF - 0.22, SKIN)
			# The edges of the wall where the doors slide.
			for e: Array in [[a, -1.0], [b, 1.0]]:
				k.quad(Vector3(m * WIDE, FLOOR, e[0]), Vector3(m * (WIDE - 0.09), FLOOR, e[0]), Vector3(m * (WIDE - 0.09), HEAD, e[0]), Vector3(m * WIDE, HEAD, e[0]), SKIN * 0.8, MetroKit.METAL, 0.2, Vector3(0, 0, e[1]))
		for d: float in MetroTrain.DOORS:
			_side(k, m, d - DOOR, d + DOOR, HEAD, ROOF - 0.22, SKIN)
			k.box(Vector3(minf(m * WIDE, m * (WIDE - 0.14)), FLOOR - 0.25, d - DOOR), Vector3(maxf(m * WIDE, m * (WIDE - 0.14)), FLOOR, d + DOOR), DARK, MetroKit.METAL, 0.1)
			k.box(Vector3(m * (WIDE - 0.4) - 0.24, FLOOR, d - DOOR), Vector3(m * (WIDE - 0.4) + 0.24, FLOOR + 0.004, d + DOOR), Color(0.75, 0.55, 0.06), MetroKit.DOMES, LIT * 0.8, "dlrfb")
		# The roof comes round in two bends.
		k.quad(Vector3(m * WIDE, ROOF - 0.22, front), Vector3(m * WIDE, ROOF - 0.22, HALF), Vector3(m * (WIDE - 0.42), ROOF, HALF), Vector3(m * (WIDE - 0.42), ROOF, front), SKIN * 0.7, MetroKit.METAL, 0.03, Vector3(m, 1, 0))
		k.quad(Vector3(m * (WIDE - 0.09), ROOF - 0.26, front), Vector3(m * (WIDE - 0.09), ROOF - 0.26, HALF), Vector3(m * 0.8, ROOF - 0.14, HALF), Vector3(m * 0.8, ROOF - 0.14, front), INSIDE, MetroKit.PAINT, LIT, Vector3(-m, -1, 0))
		k.box(Vector3(m * 0.62 - 0.09, ROOF - 0.18, (BULK if cab else -8.3)), Vector3(m * 0.62 + 0.09, ROOF - 0.135, 8.3), Color(1, 0.98, 0.92), MetroKit.LAMP, 0.8, "u")
	k.quad(Vector3(-WIDE + 0.42, ROOF, front), Vector3(WIDE - 0.42, ROOF, front), Vector3(WIDE - 0.42, ROOF, HALF), Vector3(-WIDE + 0.42, ROOF, HALF), SKIN * 0.6, MetroKit.METAL, 0.03, Vector3.UP)
	k.quad(Vector3(-0.8, ROOF - 0.14, front), Vector3(0.8, ROOF - 0.14, front), Vector3(0.8, ROOF - 0.14, HALF), Vector3(-0.8, ROOF - 0.14, HALF), INSIDE, MetroKit.PAINT, LIT, Vector3.DOWN)
	k.quad(Vector3(-WIDE, FLOOR, front), Vector3(WIDE, FLOOR, front), Vector3(WIDE, FLOOR, HALF), Vector3(-WIDE, FLOOR, HALF), Color(0.16, 0.18, 0.20), MetroKit.FLOOR, LIT, Vector3.UP)
	k.box(Vector3(-WIDE + 0.1, 0.45, front + 0.3), Vector3(WIDE - 0.1, FLOOR - 0.02, HALF - 0.3), DARK, MetroKit.PAINT, 0.02)
	# Trucks and wheels.
	for z: float in [-6.1, 6.1]:
		k.box(Vector3(-1.05, 0.30, z - 1.45), Vector3(1.05, 0.55, z + 1.45), DARK, MetroKit.METAL)
		for w: float in [-1.05, 1.05]:
			for x: float in [-0.80, 0.80]:
				k.bar(Vector3(x - 0.06, 0.40, z + w), Vector3(x + 0.06, 0.40, z + w), 0.40, Color(0.30, 0.29, 0.28), MetroKit.METAL, 0.0, 14)
				k.quad(Vector3(x * 1.08, 0.12, z + w - 0.28), Vector3(x * 1.08, 0.12, z + w + 0.28), Vector3(x * 1.08, 0.68, z + w + 0.28), Vector3(x * 1.08, 0.68, z + w - 0.28), Color(0.22, 0.21, 0.20), MetroKit.METAL, 0.0, Vector3(x, 0, 0))
	# Seats along the walls between the doors, poles by the doors.
	for m: float in [-1.0, 1.0]:
		for q: Array in [[-4.75, -0.85], [0.85, 4.75], [6.5, 8.3]] + ([] if cab else [[-8.3, -6.5]]):
			k.box(Vector3(minf(m * 1.32, m * 0.86), FLOOR + 0.38, q[0]), Vector3(maxf(m * 1.32, m * 0.86), FLOOR + 0.45, q[1]), col.lerp(Color(0.2, 0.2, 0.22), 0.45), MetroKit.PAINT, LIT)
			k.box(Vector3(minf(m * 1.32, m * 1.24), FLOOR + 0.45, q[0]), Vector3(maxf(m * 1.32, m * 1.24), FLOOR + 0.92, q[1]), col.lerp(Color(0.2, 0.2, 0.22), 0.45), MetroKit.PAINT, LIT)
			k.box(Vector3(minf(m * 1.32, m * 1.0), FLOOR, q[0] + 0.05), Vector3(maxf(m * 1.32, m * 1.0), FLOOR + 0.38, q[1] - 0.05), Color(0.3, 0.31, 0.32), MetroKit.METAL, LIT * 0.6)
			for z: float in [q[0], q[1]]:
				k.bar(Vector3(m * 0.84, FLOOR, z), Vector3(m * 0.84, ROOF - 0.15, z), 0.017, Color(0.75, 0.76, 0.77), MetroKit.METAL, LIT)
			k.bar(Vector3(m * 0.84, FLOOR + 1.98, q[0]), Vector3(m * 0.84, FLOOR + 1.98, q[1]), 0.015, Color(0.75, 0.76, 0.77), MetroKit.METAL, LIT)
	# The board with the next stop.
	for z: float in [-2.8, 2.8]:
		k.box(Vector3(-0.75, 2.92, z - 0.028), Vector3(0.75, 3.12, z + 0.028), DARK, MetroKit.PAINT, 0.1)
	for z: float in ([HALF] if cab else [HALF, -HALF]):
		var o := signf(z)
		# The way through to the next car, in a bellows.
		for m: float in [-1.0, 1.0]:
			for f: float in [1.0, -1.0]:
				k.quad(Vector3(m * 0.46, FLOOR - 0.25, z), Vector3(m * WIDE, FLOOR - 0.25, z), Vector3(m * WIDE, ROOF - 0.2, z), Vector3(m * 0.46, ROOF - 0.2, z), INSIDE if f * o < 0 else SKIN * 0.7, MetroKit.PAINT, LIT if f * o < 0 else 0.03, Vector3(0, 0, f))
			k.quad(Vector3(m * 0.46, FLOOR, z), Vector3(m * 0.46, FLOOR, z + o * 0.16), Vector3(m * 0.46, 3.1, z + o * 0.16), Vector3(m * 0.46, 3.1, z), DARK * 1.6, MetroKit.PAINT, LIT * 0.5, Vector3(-m, 0, 0))
			k.quad(Vector3(m * 0.5, FLOOR, z), Vector3(m * 0.5, FLOOR, z + o * 0.16), Vector3(m * 0.5, 3.1, z + o * 0.16), Vector3(m * 0.5, 3.1, z), DARK, MetroKit.PAINT, 0.02, Vector3(m, 0, 0))
		k.quad(Vector3(-0.46, 3.1, z), Vector3(0.46, 3.1, z), Vector3(0.46, ROOF - 0.1, z), Vector3(-0.46, ROOF - 0.1, z), INSIDE, MetroKit.PAINT, LIT, Vector3(0, 0, -o))
		k.quad(Vector3(-0.46, 3.1, z), Vector3(0.46, 3.1, z), Vector3(0.46, 3.1, z + o * 0.16), Vector3(-0.46, 3.1, z + o * 0.16), DARK, MetroKit.PAINT, LIT * 0.5, Vector3.DOWN)
		k.quad(Vector3(-0.46, FLOOR, z), Vector3(0.46, FLOOR, z), Vector3(0.46, FLOOR, z + o * 0.16), Vector3(-0.46, FLOOR, z + o * 0.16), Color(0.3, 0.3, 0.3), MetroKit.METAL, LIT, Vector3.UP)
	if cab:
		_nose(k, col)
	_shell[key] = k.mesh()
	return _shell[key]


## The cab: its front with a windshield, the wall behind it, a desk and a seat.
static func _nose(k: MetroKit, col: Color) -> void:
	var z := -HALF
	for f: float in [1.0, -1.0]:
		var out := Vector3(0, 0, f)
		var c := Color(0.13, 0.14, 0.15) if f > 0 else col
		var l := LIT * 0.35 if f > 0 else 0.03
		var i := z + (0.08 if f > 0 else 0.0)
		k.quad(Vector3(-WIDE, FLOOR - 0.35, i), Vector3(WIDE, FLOOR - 0.35, i), Vector3(WIDE, FLOOR + 0.82, i), Vector3(-WIDE, FLOOR + 0.82, i), c, MetroKit.PAINT, l, out)
		k.quad(Vector3(-WIDE, 3.02, i), Vector3(WIDE, 3.02, i), Vector3(WIDE - 0.3, ROOF - 0.02, i), Vector3(-WIDE + 0.3, ROOF - 0.02, i), c if f > 0 else DARK, MetroKit.PAINT, l, out)
		for m: float in [-1.0, 1.0]:
			k.quad(Vector3(m * WIDE, FLOOR + 0.82, i), Vector3(m * (WIDE - 0.14), FLOOR + 0.82, i), Vector3(m * (WIDE - 0.14), 3.02, i), Vector3(m * WIDE, 3.02, i), c if f > 0 else DARK, MetroKit.PAINT, l, out)
	# The wall between the cab and the car, with the doorway on the right.
	for f: float in [1.0, -1.0]:
		var i := BULK + 0.03 * f
		for q: Array in [[-WIDE + 0.08, 0.32, FLOOR, ROOF - 0.15], [1.02, WIDE - 0.08, FLOOR, ROOF - 0.15], [0.32, 1.02, FLOOR + 1.98, ROOF - 0.15]]:
			k.quad(Vector3(q[0], q[2], i), Vector3(q[1], q[2], i), Vector3(q[1], q[3], i), Vector3(q[0], q[3], i), INSIDE * (0.45 if f < 0 else 1.0), MetroKit.PAINT, LIT * (0.4 if f < 0 else 1.0), Vector3(0, 0, f))
	# The desk, sloped toward the seat.
	k.box(Vector3(-WIDE + 0.1, FLOOR, z + 0.1), Vector3(WIDE - 0.1, FLOOR + 0.72, z + 0.62), Color(0.11, 0.12, 0.13), MetroKit.PAINT, 0.18)
	k.quad(Vector3(-WIDE + 0.1, FLOOR + 0.72, z + 0.62), Vector3(WIDE - 0.1, FLOOR + 0.72, z + 0.62), Vector3(WIDE - 0.1, FLOOR + 0.94, z + 0.22), Vector3(-WIDE + 0.1, FLOOR + 0.94, z + 0.22), Color(0.14, 0.15, 0.16), MetroKit.PAINT, 0.2, Vector3(0, 1, 0.5))
	k.box(Vector3(-0.72, FLOOR + 0.40, -7.86), Vector3(-0.20, FLOOR + 0.50, -7.36), Color(0.10, 0.11, 0.16), MetroKit.PAINT, 0.2)
	k.box(Vector3(-0.72, FLOOR + 0.50, -7.42), Vector3(-0.20, FLOOR + 1.08, -7.32), Color(0.10, 0.11, 0.16), MetroKit.PAINT, 0.2)
	k.bar(Vector3(-0.46, FLOOR, -7.6), Vector3(-0.46, FLOOR + 0.4, -7.6), 0.05, Color(0.4, 0.4, 0.4), MetroKit.METAL, 0.15)


static func _glass(cab: bool) -> ArrayMesh:
	if _panes.has(cab):
		return _panes[cab]
	var k := MetroKit.new()
	var edges := [-HALF]
	for d: float in MetroTrain.DOORS:
		edges.append(d - DOOR)
		edges.append(d + DOOR)
	edges.append(HALF)
	for m: float in [-1.0, 1.0]:
		for i in range(0, edges.size(), 2):
			var a: float = edges[i] + 0.18
			var b: float = edges[i + 1] - 0.18
			var x := m * (WIDE - 0.045)
			k.quad(Vector3(x, FLOOR + 0.8, a), Vector3(x, FLOOR + 0.8, b), Vector3(x, HEAD - 0.12, b), Vector3(x, HEAD - 0.12, a), Color.WHITE, 0, 0.0, Vector3(m, 0, 0))
	if cab:
		k.quad(Vector3(-WIDE + 0.14, FLOOR + 0.82, -HALF + 0.04), Vector3(WIDE - 0.14, FLOOR + 0.82, -HALF + 0.04), Vector3(WIDE - 0.14, 3.02, -HALF + 0.04), Vector3(-WIDE + 0.14, 3.02, -HALF + 0.04), Color.WHITE, 0, 0.0, Vector3.FORWARD)
	_panes[cab] = k.mesh(true)
	return _panes[cab]


static func _door_leaf(side: int, w: int, col: Color, which: int) -> ArrayMesh:
	var key := "%d %d %d %s" % [side, w, which, col.to_html()]
	if not _leaf.has(key):
		var k := MetroKit.new()
		var x := side * (WIDE - 0.045)
		var a := minf(0.0, w * DOOR)
		var b := maxf(0.0, w * DOOR)
		for n: int in ([0, 1, 2] if which < 0 else [which]):
			k.at.origin.z = MetroTrain.DOORS[n]
			for f: float in [-1.0, 1.0]:
				var i := x + f * 0.018
				var inside := f * side < 0
				for q: Array in [[FLOOR, FLOOR + 0.62, SKIN * 0.95], [FLOOR + 0.62, FLOOR + 0.80, col], [HEAD - 0.12, HEAD, SKIN * 0.95]]:
					k.quad(Vector3(i, q[0], a), Vector3(i, q[0], b), Vector3(i, q[1], b), Vector3(i, q[1], a), INSIDE if inside else q[2], MetroKit.METAL, LIT if inside else 0.06, Vector3(f, 0, 0))
				for z: Array in [[a, a + 0.09], [b - 0.09, b]]:
					k.quad(Vector3(i, FLOOR + 0.8, z[0]), Vector3(i, FLOOR + 0.8, z[1]), Vector3(i, HEAD - 0.12, z[1]), Vector3(i, HEAD - 0.12, z[0]), INSIDE if inside else SKIN * 0.95, MetroKit.METAL, LIT if inside else 0.06, Vector3(f, 0, 0))
			k.box(Vector3(x - 0.02, FLOOR, -0.012), Vector3(x + 0.02, HEAD, 0.012), DARK, MetroKit.PAINT, 0.1)
		_leaf[key] = k.mesh()
	return _leaf[key]


static func _pane(side: int, which: int) -> ArrayMesh:
	var key := "pane %d %d" % [side, which]
	if not _leaf.has(key):
		var k := MetroKit.new()
		for n: int in ([0, 1, 2] if which < 0 else [which]):
			k.at.origin.z = MetroTrain.DOORS[n]
			k.quad(Vector3(side * (WIDE - 0.045), FLOOR + 0.8, -0.3), Vector3(side * (WIDE - 0.045), FLOOR + 0.8, 0.3), Vector3(side * (WIDE - 0.045), HEAD - 0.12, 0.3), Vector3(side * (WIDE - 0.045), HEAD - 0.12, -0.3), Color.WHITE, 0, 0.0, Vector3(side, 0, 0))
		_leaf[key] = k.mesh(true)
	return _leaf[key]


static func _knob() -> ArrayMesh:
	if not _leaf.has("knob"):
		var k := MetroKit.new()
		k.box(Vector3(-0.03, -0.05, -0.09), Vector3(0.03, 0.05, 0.09), Color.WHITE)
		_leaf.knob = k.mesh()
	return _leaf.knob


# ---------------------------------------------------------------- the cabs

## What can be worked at one end, and what it shows. `at` places are in the cab's own space: -Z is out through the windshield.
func _cab(e: int) -> Dictionary:
	var root := Node3D.new()
	cars[0 if e == 0 else MetroTrain.CARS - 1].get_node("Shell").add_child(root)
	var z := -HALF
	var screen := MetroKit.new()
	screen.quad(Vector3(-0.80, FLOOR + 0.80, z + 0.56), Vector3(-0.12, FLOOR + 0.80, z + 0.56), Vector3(-0.12, FLOOR + 1.12, z + 0.40), Vector3(-0.80, FLOOR + 1.12, z + 0.40), Color(0.015, 0.02, 0.025), MetroKit.PAINT, 0.05, Vector3(0, 0.4, 1))
	screen.box(Vector3(-0.82, FLOOR + 0.74, z + 0.36), Vector3(-0.10, FLOOR + 1.12, z + 0.395), Color(0.08, 0.085, 0.09), MetroKit.PAINT, 0.1)
	screen.box(Vector3(0.18, FLOOR + 0.98, z + 0.24), Vector3(0.86, FLOOR + 1.36, z + 0.28), Color(0.08, 0.085, 0.09), MetroKit.PAINT, 0.1)
	MetroKit.node(root, screen.mesh())
	var c := {"root": root}
	var tilt := -0.46
	var put := func(text: String, x: float, up: float, h: float, col: Color) -> Label3D:
		var l := MetroKit.words(root, text, Vector3(x, FLOOR + 0.80 + up, z + 0.565 - up * 0.5), h, col)
		l.rotation.x = tilt
		return l
	c.speed = put.call("", -0.62, 0.17, 0.12, Color(0.92, 0.95, 1.0))
	c.code = put.call("", -0.62, 0.045, 0.042, Color(0.4, 1.0, 0.5))
	c.more = put.call("", -0.30, 0.20, 0.032, Color(0.85, 0.88, 0.92))
	c.doors = put.call("", -0.30, 0.045, 0.032, Color(0.4, 1.0, 0.5))
	# What the cameras along the platform see.
	c.monitor = MetroKit.words(root, "", Vector3(0.52, FLOOR + 1.17, z + 0.29), 0.034, Color(0.7, 0.85, 0.8))
	c.sign = MetroKit.words(root, "", Vector3(0, 3.2, z - 0.02), 0.20, Color(1.0, 0.65, 0.2), PI)
	var lamp := func(col: Color, y: float, power: float) -> Node3D:
		var n := Node3D.new()
		root.add_child(n)
		for m: float in [-1.0, 1.0]:
			MetroKit.node(n, _knob(), Vector3(m * 1.05, y, z - 0.02), MetroKit.glow(col, power)).scale = Vector3(4.0, 1.5, 0.5)
		return n
	c.white = lamp.call(Color(1.0, 0.96, 0.85), FLOOR + 0.35, 5.0)
	c.red = lamp.call(Color(1.0, 0.05, 0.03), FLOOR + 0.62, 2.5)
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, FLOOR + 0.4, z - 0.3)
	beam.spot_range = 90.0
	beam.spot_angle = 24.0
	beam.light_energy = 9.0
	beam.light_color = Color(1.0, 0.95, 0.84)
	root.add_child(beam)
	c.beam = beam
	c.seat = Vector3(-0.46, 0, -7.62)
	# The things to work. What they do is up to the metro and whoever drives.
	var w := {}
	for q: Array in [
			["seat", Vector3(-0.46, FLOOR + 0.62, -7.58), Vector3(0.56, 0.5, 0.56)],
			["handle", Vector3(-0.98, FLOOR + 0.92, z + 0.46), Vector3(0.20, 0.26, 0.24)],
			["key", Vector3(0.02, FLOOR + 0.90, z + 0.44), Vector3(0.16, 0.18, 0.20)],
			["lights", Vector3(0.24, FLOOR + 0.87, z + 0.44), Vector3(0.14, 0.14, 0.16)],
			["test", Vector3(0.42, FLOOR + 0.87, z + 0.44), Vector3(0.14, 0.14, 0.16)],
			["left", Vector3(0.60, FLOOR + 0.87, z + 0.44), Vector3(0.14, 0.14, 0.16)],
			["right", Vector3(0.78, FLOOR + 0.87, z + 0.44), Vector3(0.14, 0.14, 0.16)],
			["monitor", Vector3(0.52, FLOOR + 1.17, z + 0.27), Vector3(0.68, 0.38, 0.06)],
			["radio", Vector3(1.10, FLOOR + 1.02, z + 0.40), Vector3(0.18, 0.32, 0.18)],
			["speaker", Vector3(-1.18, FLOOR + 1.16, z + 0.34), Vector3(0.16, 0.22, 0.16)],
			["sheet", Vector3(1.10, FLOOR + 1.40, -7.55), Vector3(0.10, 0.36, 0.28)]]:
		var u := Usable.make(root, q[1], q[2], metro.says.bind(self, e, q[0]), metro.uses.bind(self, e, q[0]), metro.does.bind(self, e, q[0]))
		u.reach = 2.2
		w[q[0]] = u
	var g := MetroKit.new()
	g.bar(Vector3(-0.98, FLOOR + 0.80, z + 0.46), Vector3(-0.98, FLOOR + 1.0, z + 0.46), 0.018, Color(0.6, 0.6, 0.6), MetroKit.METAL, 0.2)
	g.box(Vector3(-1.05, FLOOR + 0.98, z + 0.42), Vector3(-0.91, FLOOR + 1.03, z + 0.50), Color(0.05, 0.05, 0.05), MetroKit.PAINT, 0.15)
	c.lever = MetroKit.node(root, g.mesh())
	var b := MetroKit.new()
	for q: Array in [[0.02, Color(0.6, 0.6, 0.6)], [0.24, Color(0.9, 0.9, 0.8)], [0.42, Color(0.2, 0.4, 0.9)], [0.60, Color(0.1, 0.7, 0.3)], [0.78, Color(0.1, 0.7, 0.3)]]:
		b.box(Vector3(q[0] - 0.035, FLOOR + 0.80, z + 0.40), Vector3(q[0] + 0.035, FLOOR + 0.90, z + 0.48), q[1], MetroKit.PAINT, 0.3)
	b.box(Vector3(1.04, FLOOR + 0.88, z + 0.36), Vector3(1.14, FLOOR + 1.14, z + 0.42), Color(0.06, 0.06, 0.065), MetroKit.PAINT, 0.2)
	b.box(Vector3(-1.24, FLOOR + 1.06, z + 0.30), Vector3(-1.12, FLOOR + 1.26, z + 0.36), Color(0.06, 0.06, 0.065), MetroKit.PAINT, 0.2)
	b.box(Vector3(1.14, FLOOR + 1.24, -7.67), Vector3(1.16, FLOOR + 1.56, -7.43), Color(0.85, 0.85, 0.80), MetroKit.PAINT, 0.35)
	MetroKit.node(root, b.mesh())
	for q: Array in [[0.02, "KEY"], [0.24, "LIGHTS"], [0.42, "TEST"], [0.60, "L DOORS"], [0.78, "R DOORS"]]:
		var l := MetroKit.words(root, q[1], Vector3(q[0], FLOOR + 0.745, z + 0.63), 0.022, Color(0.85, 0.85, 0.85))
		l.rotation.x = -0.3
	c.use = w
	return c


# ---------------------------------------------------------------- noises

static func _rumble() -> AudioStreamWAV:
	return Sounds.tires()


static func _hum() -> AudioStreamWAV:
	var s := Sounds._shot("metro_whine", 1.0, func(t: float) -> float: return sin(TAU * 220.0 * t) * 0.24 + sin(TAU * 440.0 * t) * 0.16 + sin(TAU * 660.0 * t) * 0.10 + sin(TAU * 1320.0 * t) * 0.05)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return s


static func _chime() -> AudioStreamWAV:
	return Sounds._shot("metro_chime", 1.1, func(t: float) -> float: return sin(TAU * 880.0 * t) * exp(-t * 5.0) * 0.35 + (sin(TAU * 698.0 * t) * exp(-(t - 0.32) * 4.5) * 0.35 if t > 0.32 else 0.0))


static func _air() -> AudioStreamWAV:
	return Sounds._shot("metro_air", 0.9, func(t: float) -> float: return (randf() * 2.0 - 1.0) * exp(-t * 4.0) * 0.4)


func hiss() -> void:
	_brake.play()
