class_name MetroDress
extends Node3D
## What makes a station of the metro look like a place: edges, tiles, columns, beams, lamps, signs and all that stands on a platform.
## The map (tools/world/metro.mjs) has the plain walls and floors, everything that can be walked on or bumped into, and the lettering.
## This is laid over it, millimetres in front, and stops nobody. It is worked out on a worker thread for the one station the player is
## at, in pieces of 16 metres, each a single mesh with a simple version for whoever is farther off.
## In the space of a station: X along the platforms, Y up from the top of the rail, Z to the right.

const PL := 1.05                    # these are the map's own measures
const H := 48.0
const ROOF := 4.7
const HALL := 5.3
const BRIDGE := 6.5
const SLOPE := 0.6
const STRIP := 0.62                 # how wide the yellow strip is
const LONG := 16.0
const LIT := 0.5

const STEEL := Color(0.50, 0.51, 0.52)
const IRON := Color(0.07, 0.075, 0.08)
const BLACK := Color(0.025, 0.027, 0.03)
const WHITE := Color(0.80, 0.80, 0.77)
const YELLOW := Color(0.86, 0.55, 0.035)
const STONE := Color(0.44, 0.43, 0.40)
const GLOW := Color(1.0, 0.95, 0.84)

## How stations differ: old ones have glazed tile to the shoulder and a mosaic border, new ones enamel panels.
## Old or not, the field of the wall, its foot, the border, the columns, the floor.
const LOOKS := [
	[true, Color(0.60, 0.57, 0.49), Color(0.045, 0.095, 0.075), Color(0.50, 0.36, 0.13), Color(0.06, 0.12, 0.095), Color(0.36, 0.33, 0.29)],
	[false, Color(0.50, 0.54, 0.55), Color(0.10, 0.12, 0.14), Color(0.50, 0.51, 0.52), Color(0.17, 0.19, 0.21), Color(0.25, 0.26, 0.28)],
	[true, Color(0.60, 0.56, 0.49), Color(0.115, 0.050, 0.035), Color(0.12, 0.19, 0.25), Color(0.14, 0.062, 0.045), Color(0.33, 0.30, 0.28)],
	[false, Color(0.55, 0.49, 0.39), Color(0.12, 0.095, 0.075), Color(0.42, 0.40, 0.36), Color(0.19, 0.165, 0.14), Color(0.31, 0.29, 0.26)],
	[true, Color(0.55, 0.57, 0.55), Color(0.050, 0.075, 0.11), Color(0.46, 0.41, 0.30), Color(0.065, 0.095, 0.135), Color(0.30, 0.31, 0.32)],
]
## Posters: their ground, the big words, the small ones, and a color for the picture.
const POSTERS := [
	[Color(0.05, 0.20, 0.33), "RIVER FAIR", "Saturdays, down by the water", Color(0.85, 0.50, 0.08)],
	[Color(0.60, 0.13, 0.06), "LEARN A TRADE", "The city is hiring. Come by any weekday.", Color(0.85, 0.72, 0.42)],
	[Color(0.07, 0.24, 0.13), "TREES FOR FREE", "Ask for one for your street", Color(0.55, 0.65, 0.12)],
	[Color(0.62, 0.40, 0.05), "FRESH BREAD", "Farmers market, every Sunday", Color(0.35, 0.10, 0.04)],
	[Color(0.18, 0.08, 0.26), "NIGHT AT THE MUSEUM", "Open until ten on Fridays", Color(0.75, 0.70, 0.80)],
	[Color(0.10, 0.11, 0.13), "SEE SOMETHING BROKEN?", "Tell us. Somebody will come and fix it.", Color(0.85, 0.55, 0.04)],
]

var station: MetroNet.Station
var line := {}
var color := Color.RED
var twin := false                   # another station lies below this one: open stairs go down through the platform
var deep := false                   # it is the one below
var island := false
var edge := 0.0                     # where the platform ends, on the track's side
var wall := 0.0                     # where the walls stand
var look: Array = LOOKS[0]
var ready_ := false
var _there := Transform3D.IDENTITY   # from the map to here
var _kits: Array[MetroKit] = []
var _hall: MetroKit
var _street: MetroKit
var _spin := Transform3D.IDENTITY
var _turn := 1.0
var _letters := {}
var _task := -1
var _made: Array = []               # meshes: the platforms, the hall, the ways in
var _below: Array[MeshInstance3D] = []
var _names: Array = []              # [place, height of the letters, way they face]
var _hands: Array = []              # [hour hand, minute hand]
static var _shapes := {}            # shapes used many times, by name
static var _lock := Mutex.new()


static func make(net: MetroNet, s: MetroNet.Station) -> MetroDress:
	var d := MetroDress.new()
	d.station = s
	d.line = net.lines[s.line]
	d.color = Color(str(d.line.color)).srgb_to_linear()
	d.deep = s.below != ""
	d.twin = net.stations.values().any(func(o: MetroNet.Station) -> bool: return o.below == s.id)
	d.island = s.kind == "island"
	d.edge = 4.48 if d.island else 3.62
	d.wall = 8.25 if d.island else 7.22
	var of: MetroNet.Station = net.stations[s.below] if d.deep else s
	d.look = LOOKS[(net.lines[of.line].stations.find(of.id) + (2 if of.line != net.main else 0)) % LOOKS.size()]
	# metro.json gives the middle and the direction of a station in round numbers, up to 2 cm off at its ends. The tracks are exact.
	var p: Array[Vector3] = []
	for e in 2:
		p.append(((net.tracks[s.line + "0"] as MetroNet.Track).at(s.at[0][e]) + (net.tracks[s.line + "1"] as MetroNet.Track).at(s.at[1][e])) / 2.0)
	var way := Vector3(p[1].x - p[0].x, 0.0, p[1].z - p[0].z).normalized()
	d.transform = Transform3D(Basis(way, Vector3.UP, Vector3(-way.z, 0, way.x)), (p[0] + p[1]) / 2.0)
	d._there = d.transform.affine_inverse()
	return d


func _ready() -> void:
	# Letters can only be made here.
	var words := ["STAND BEHIND THE YELLOW LINE", "TRASH", "EMERGENCY", "PHONE", "FIRE", "Touch the screen to start", "TAP", str(line.letter), station.name, station.name.to_upper()]
	for p: Array in POSTERS:
		words.append_array([p[1], p[2]])
	for w: String in words:
		_letters[w] = MetroKit.letters(w)
	_task = WorkerThreadPool.add_task(_work)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(_delta: float) -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for q: Array in _made:
		var mi := MetroKit.node(self, q[0])
		if q[1] and not station.open:
			mi.set_instance_shader_parameter("below", 1.0)
			mi.layers = MetroSquares.LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_below.append(mi)
	_made.clear()
	_clocks()
	for q: Array in _names:
		MetroKit.words(self, station.name, q[0], q[1], Color(0.88, 0.88, 0.88), PI / 2.0 * q[2])
	_names.clear()
	ready_ = true
	set_process(false)


## Whether what lies under the ground is to be seen, and what the clocks show.
func show_(under: bool, clock: float) -> void:
	for mi in _below:
		mi.visible = under
	for q: Array in _hands:
		q[0].rotation.z = -TAU * fposmod(clock / 43200.0, 1.0)
		q[1].rotation.z = -TAU * floorf(fposmod(clock / 3600.0, 1.0) * 60.0) / 60.0


## A place of the map in the space of this station.
func _in(p: Vector3) -> Vector3:
	return _there * p


# ---------------------------------------------------------------- putting it together

func _work() -> void:
	for i in 6:
		_kits.append(_kit())
	_hall = _kit()
	_street = _kit()
	for m: float in [1.0, -1.0]:
		# Both halves are the same, the second one turned round: so everything here is for the side where Z is above 0.
		_turn = m
		_spin = Transform3D(Basis(Vector3.UP, 0.0 if m > 0.0 else PI), Vector3.ZERO)
		_edge()
		_floor()
		_furniture()
		if station.open:
			continue
		_walls()
		_roof()
		if island:
			_columns()
	if station.open:
		_open_platform()
	else:
		_signs()
	_stairs()
	if not deep and not station.open:
		_upstairs()
	_ways()
	for k in _kits:
		_made.append([k.mesh(), true])
	if not _hall.v.is_empty():
		_made.append([_hall.mesh(), true])
	if not _street.v.is_empty():
		_made.append([_street.mesh(), false])
	_kits.clear()
	_hall = null
	_street = null


func _kit() -> MetroKit:
	var k := MetroKit.new()
	k.type = _letters
	return k


## The piece of the station at `x`, counted from the turned side.
func _at(x: float) -> MetroKit:
	var k := _kits[clampi(floori((x * _turn + H) / LONG), 0, 5)]
	k.at = _spin
	k.level = MetroKit.ALL
	return k


## Something long, cut where the pieces are.
func _run(a: float, b: float, each: Callable) -> void:
	var x := a
	while x < b - 0.001:
		var to := minf(b, (floorf((x + H + 0.001) / LONG) + 1.0) * LONG - H)
		each.call(_at((x + to) / 2.0), x, to)
		x = to


func _l(v: float) -> float:
	return 0.0 if station.open else v


## The light under the lamps, which hang every 6 metres.
static func _pool(x: float) -> float:
	return 0.5 + 0.5 * cos(TAU * (x + 45.0) / 6.0)


## What is left of a rectangle [x0, x1, z0, z1] without some others.
static func _less(rect: Array, holes: Array) -> Array:
	var out := [rect]
	for h: Array in holes:
		var next := []
		for q: Array in out:
			if h[0] >= q[1] or h[1] <= q[0] or h[2] >= q[3] or h[3] <= q[2]:
				next.append(q)
				continue
			var l := maxf(q[0], h[0])
			var r := minf(q[1], h[1])
			for p: Array in [[q[0], l, q[2], q[3]], [r, q[1], q[2], q[3]], [l, r, q[2], maxf(q[2], h[2])], [l, r, minf(q[3], h[3]), q[3]]]:
				if p[1] - p[0] > 0.01 and p[3] - p[2] > 0.01:
					next.append(p)
		out = next
	return out


## Openings in the platform, over it, and where stairs stand, on the side being drawn: [x0, x1, z0, z1].
func _wells() -> Array:
	return [[-10.23, -1.5, 0.5, 2.7]] if twin else []


func _shafts() -> Array:
	if deep:
		return [[0.5, 2.7, -2.4, 4.6], [-2.7, -0.5, -4.6, 2.4]]
	var a := 15.0 if twin else 8.0
	var out := []
	for m: float in [1.0, -1.0]:
		var x0 := minf(a * m, (a + 4.75) * m)
		var x1 := maxf(a * m, (a + 4.75) * m)
		out.append([x0, x1, -1.2, 1.2] if island else [x0, x1, 5.3, 7.1])
	return out


## Where elevators go through the platform and the roof over it, the same way.
func _lifts() -> Array:
	var out := []
	for l: Dictionary in station.lifts:
		if l.street:
			continue
		var p := _in(Vector3(l.p[0], l.low, l.p[2])) * Vector3(_turn, 1, _turn)
		var f := signf(_there.basis.x.x * l.f[0] + _there.basis.z.x * l.f[1]) * _turn
		out.append([minf(p.x, p.x - f * MetroLift.DEEP), maxf(p.x, p.x - f * MetroLift.DEEP), p.z - MetroLift.WIDE, p.z + MetroLift.WIDE])
	return out


## A level sheet in squares of about `size`, each corner with its own light.
func _sheet(rect: Array, holes: Array, y: float, up: float, col: Color, what: int, size: float, light: Callable) -> void:
	_run(rect[0], rect[1], func(k: MetroKit, a: float, b: float) -> void:
		for q: Array in _less([a, b, rect[2], rect[3]], holes):
			_level(k, q, y, up, col, what, size, light))


static func _level(k: MetroKit, q: Array, y: float, up: float, col: Color, what: int, size: float, light: Callable) -> void:
	var nx := maxi(1, roundi((q[1] - q[0]) / size))
	var nz := maxi(1, roundi((q[3] - q[2]) / size))
	var n := [Vector3.UP * up, Vector3.UP * up, Vector3.UP * up, Vector3.UP * up]
	for i in nx:
		for j in nz:
			var x0 := lerpf(q[0], q[1], float(i) / nx)
			var x1 := lerpf(q[0], q[1], (i + 1.0) / nx)
			var z0 := lerpf(q[2], q[3], float(j) / nz)
			var z1 := lerpf(q[2], q[3], (j + 1.0) / nz)
			k.bent([Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)], n, col, what, [light.call(x0, z0), light.call(x1, z0), light.call(x1, z1), light.call(x0, z1)])


## An upright sheet that looks to -Z, with a light for each height: `rows` are [y, light].
func _upright(a: float, b: float, z: float, rows: Array, col: Color, what: int) -> void:
	var n := [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	_run(a, b, func(k: MetroKit, x0: float, x1: float) -> void:
		var many := maxi(1, roundi((x1 - x0) / 3.0))
		for i in many:
			var p := lerpf(x0, x1, float(i) / many)
			var q := lerpf(x0, x1, (i + 1.0) / many)
			for j in rows.size() - 1:
				var f0 := 0.90 + 0.16 * _pool(p)
				var f1 := 0.90 + 0.16 * _pool(q)
				k.bent([Vector3(p, rows[j][0], z), Vector3(q, rows[j][0], z), Vector3(q, rows[j + 1][0], z), Vector3(p, rows[j + 1][0], z)], n, col, what, [_l(rows[j][1] * f0), _l(rows[j][1] * f1), _l(rows[j + 1][1] * f1), _l(rows[j + 1][1] * f0)]))


## A shape that many stations use many times. `fill` draws it into an empty kit.
static func _shape(id: String, fill: Callable, type := {}) -> MetroKit:
	_lock.lock()
	if not _shapes.has(id):
		var k := MetroKit.new()
		k.type = type
		fill.call(k)
		_shapes[id] = k
	var out: MetroKit = _shapes[id]
	_lock.unlock()
	return out


func _put(x: float, y: float, z: float, id: String, fill: Callable, yaw := 0.0) -> void:
	_at(x).stamp(_shape(id, fill, _letters), Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)))


# ---------------------------------------------------------------- the edge and the floor

func _edge() -> void:
	var e := edge
	var m := 1.0 if island else -1.0    # from the platform to the track
	var l := _l(LIT)
	# The rounded lip of the platform. Doors open 3 cm from it: it is no farther out than it was.
	var lip := []
	for q: Vector2 in [Vector2(-0.10, 0.013), Vector2(0.014, 0.013), Vector2(0.027, 0.007), Vector2(0.032, -0.006), Vector2(0.032, -0.125), Vector2(0.006, -0.150)]:
		lip.append(q)
	_run(-H, H, func(k: MetroKit, a: float, b: float) -> void:
		var was := k.at
		# `run` draws along Z: turned so that this is along the platform.
		k.at = was * Transform3D(Basis(Vector3(0, 0, m), Vector3.UP, Vector3(-m, 0, 0)), Vector3(0, PL, e))
		var z0 := -m * a
		var z1 := -m * b
		k.run(lip, minf(z0, z1), maxf(z0, z1), STONE * 1.25, MetroKit.CONCRETE, [l, l, l * 0.8, l * 0.6, l * 0.42, l * 0.2])
		k.at = was
		k.level = MetroKit.NEAR
		# Joints in it, and the bolts that hold it.
		var x := ceilf(a / 2.0) * 2.0
		while x < b - 0.01:
			k.box(Vector3(x - 0.004, PL - 0.125, minf(e - 0.1 * m, e + 0.0335 * m)), Vector3(x + 0.004, PL + 0.0142, maxf(e - 0.1 * m, e + 0.0335 * m)), BLACK, MetroKit.PAINT, l * 0.2, "d")
			for q: float in [0.35, 1.65]:
				k.disc(Vector3(x + q, PL - 0.065, e + 0.0335 * m), Vector3(0, 0, m), 0.012, IRON, MetroKit.METAL, l * 0.3, 8)
			x += 2.0
		k.level = MetroKit.ALL)
	# The yellow strip, in tiles.
	var z0 := e - 0.10 * m
	var z1 := e - (STRIP + 0.012) * m
	_sheet([-H, H, minf(z0, z1), maxf(z0, z1)], [], PL + 0.015, 1.0, YELLOW, MetroKit.DOMES, 1.5, func(x: float, _z: float) -> float: return _l(0.42 + 0.16 * _pool(x)))
	_run(-H, H, func(k: MetroKit, a: float, b: float) -> void:
		k.quad(Vector3(a, PL + 0.015, z1), Vector3(b, PL + 0.015, z1), Vector3(b, PL + 0.004, z1 - 0.012 * m), Vector3(a, PL + 0.004, z1 - 0.012 * m), YELLOW * 0.7, MetroKit.PAINT, l * 0.8, Vector3.UP)
		k.level = MetroKit.NEAR
		var x := ceilf(a / 1.2) * 1.2
		while x < b - 0.01:
			k.quad(Vector3(x - 0.004, PL + 0.0158, z0), Vector3(x + 0.004, PL + 0.0158, z0), Vector3(x + 0.004, PL + 0.0158, z1), Vector3(x - 0.004, PL + 0.0158, z1), BLACK, MetroKit.PAINT, l * 0.3, Vector3.UP)
			x += 1.2
		k.level = MetroKit.ALL)
	# What the train sees of it: a wall in the shadow under the lip, with a place to duck into, and the cables along it.
	var f := e + 0.006 * m
	var down := _l(0.05)
	_run(-H, H, func(k: MetroKit, a: float, b: float) -> void:
		k.bent([Vector3(a, -0.5, f), Vector3(b, -0.5, f), Vector3(b, PL - 0.13, f), Vector3(a, PL - 0.13, f)], [Vector3(0, 0, m), Vector3(0, 0, m), Vector3(0, 0, m), Vector3(0, 0, m)], Color(0.30, 0.285, 0.26), MetroKit.CONCRETE, [down, down, _l(0.26), _l(0.26)])
		for y: float in [0.62, 0.70]:
			k.bar(Vector3(a, y, f + 0.022 * m), Vector3(b, y, f + 0.022 * m), 0.017, IRON * 1.4, MetroKit.PAINT, _l(0.2), 5)
		k.level = MetroKit.NEAR
		var x := ceilf(a / 2.0) * 2.0 + 1.0
		while x < b - 0.01:
			k.box(Vector3(x - 0.02, 0.58, minf(f, f + 0.045 * m)), Vector3(x + 0.02, 0.74, maxf(f, f + 0.045 * m)), STEEL * 0.6, MetroKit.METAL, _l(0.2))
			x += 2.0
		k.level = MetroKit.ALL
		# The way out for whoever has fallen: rungs up the wall.
		x = ceilf((a + 40.0) / 16.0) * 16.0 - 40.0 + 0.6
		if x < b - 0.6:
			for j in 4:
				k.bar(Vector3(x - 0.22, -0.05 + j * 0.27, f + 0.055 * m), Vector3(x + 0.22, -0.05 + j * 0.27, f + 0.055 * m), 0.013, YELLOW, MetroKit.PAINT, _l(0.2), 5))


func _floor() -> void:
	var l := _l(LIT)
	var light := func(x: float, z: float) -> float:
		var row := 2.6 if island else 4.72
		return _l(0.27 + 0.21 * _pool(x) * maxf(0.0, 1.0 - absf(z - row) / 3.2) + 0.05 * maxf(0.0, 1.0 - absf(z - row) / 4.0))
	var inner := edge - 0.64 if island else edge + 0.64
	var a := 0.0 if island else inner
	var b := inner if island else wall
	var base: Color = look[5]
	var dark := base * 0.42
	# A dark border along the strip, and along the wall.
	var z0 := inner - 0.32 if island else inner
	_sheet([-H, H, z0, z0 + 0.32], [], PL + 0.004, 1.0, dark, MetroKit.TERRAZZO, 3.0, light)
	if island:
		_sheet([-H, H, a, z0], _wells() + _lifts(), PL + 0.004, 1.0, base, MetroKit.TERRAZZO, 1.5, light)
	else:
		_sheet([-H, H, z0 + 0.32, b - 0.16], _lifts(), PL + 0.004, 1.0, base, MetroKit.TERRAZZO, 1.5, light)
		_sheet([-H, H, b - 0.16, b], _lifts(), PL + 0.004, 1.0, dark, MetroKit.TERRAZZO, 3.0, light)
	_run(-H, H, func(k: MetroKit, x0: float, x1: float) -> void:
		k.level = MetroKit.NEAR
		var x := ceilf((x0 + 0.01) / 12.0) * 12.0
		while x < x1 - 0.01:
			# A joint across, in a brass frame, where the building may move.
			for q: Array in _less([x - 0.03, x + 0.03, a, b], _wells() + _lifts()):
				k.box(Vector3(q[0], PL, q[2]), Vector3(q[1], PL + 0.007, q[3]), Color(0.30, 0.23, 0.11), MetroKit.METAL, l * 0.8, "dlrfb")
				k.box(Vector3(q[0] + 0.022, PL, q[2]), Vector3(q[1] - 0.022, PL + 0.0078, q[3]), BLACK, MetroKit.PAINT, l * 0.2, "dlrfb")
			x += 12.0
		k.level = MetroKit.ALL)
	# Drains, and what to do in letters on the floor.
	for x: float in [-37.4, -13.4, 13.4, 37.4]:
		_put(x, PL + 0.004, edge + (-1.15 if island else 1.15), "drain" + ("open" if station.open else ""), func(k: MetroKit) -> void:
			k.level = MetroKit.NEAR
			k.quad(Vector3(-0.15, 0.001, -0.15), Vector3(0.15, 0.001, -0.15), Vector3(0.15, 0.001, 0.15), Vector3(-0.15, 0.001, 0.15), STEEL * 0.7, MetroKit.METAL, l * 0.8, Vector3.UP)
			for i in 7:
				var z := -0.114 + i * 0.038
				k.quad(Vector3(-0.12, 0.002, z - 0.009), Vector3(0.12, 0.002, z - 0.009), Vector3(0.12, 0.002, z + 0.009), Vector3(-0.12, 0.002, z + 0.009), BLACK * 0.5, MetroKit.PAINT, 0.0, Vector3.UP))
	for x: float in [-30.0, -6.0, 18.0, 42.0]:
		var k := _at(x)
		# Read by whoever faces the track.
		var on := Basis(Vector3.RIGHT, -PI / 2.0) if not island else Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI / 2.0)
		k.text(Transform3D(on, Vector3(x, PL + 0.0055, z0 + 0.16)), "STAND BEHIND THE YELLOW LINE", 0.10, Color(0.75, 0.72, 0.62), l * 0.9)


# ---------------------------------------------------------------- walls

func _walls() -> void:
	var w := wall
	var old: bool = look[0]
	var field: Color = look[1]
	var foot: Color = look[2]
	var trim: Color = look[3]
	var face := MetroKit.TILE if old else MetroKit.PANEL
	if island:
		# Behind the tracks: nobody dusts down there.
		_upright(-H, H, w - 0.012, [[-0.5, 0.05], [0.5, 0.14], [PL + 0.05, 0.26]], Color(0.20, 0.19, 0.175), MetroKit.CONCRETE)
	var low := PL + 0.05 if island else PL
	_upright(-H, H, w - 0.024, [[low, 0.27], [2.0, 0.42]], foot, face)
	_upright(-H, H, w - 0.024, [[2.0, 0.42], [2.3, 0.46]], field, face)
	_upright(-H, H, w - 0.024, [[3.1, 0.52], [3.7, 0.50], [ROOF, 0.24]], field, face)
	# The band with the name: the map's letters stand in front of it.
	_upright(-H, H, w - 0.058, [[2.36, 0.52], [3.04, 0.56]], color, MetroKit.PANEL if not old else MetroKit.TILE)
	var deep_ := [[2.30, 2.36, 0.064], [3.04, 3.10, 0.064]]
	_run(-H, H, func(k: MetroKit, a: float, b: float) -> void:
		for q: Array in deep_:
			k.box(Vector3(a, q[0], w - q[2]), Vector3(b, q[1], w), trim, MetroKit.MOSAIC if old else MetroKit.METAL, 0.50, "blr")
		# A cap on the foot of the wall, a skirting under it, and a molding under the roof.
		k.box(Vector3(a, 1.97, w - 0.050), Vector3(b, 2.035, w), foot * 1.5 if old else trim, MetroKit.PAINT if old else MetroKit.METAL, 0.46, "blr")
		if not island:
			k.box(Vector3(a, PL, w - 0.045), Vector3(b, PL + 0.14, w), BLACK * 1.6, MetroKit.TILE, 0.28, "bdlr")
		k.box(Vector3(a, ROOF - 0.16, w - 0.10), Vector3(b, ROOF, w), field * 0.85, MetroKit.PAINT, 0.30, "bulr")
		k.box(Vector3(a, ROOF - 0.24, w - 0.055), Vector3(b, ROOF - 0.16, w), field * 0.85, MetroKit.PAINT, 0.34, "bulr"))
	if not island:
		# The wall at the end of the platform, beside the tunnel.
		for e: float in [-1.0, 1.0]:
			var k := _at(e * (H - 0.1))
			var n := Vector3(-e, 0, 0)
			for q: Array in [[PL, 2.0, foot, 0.27, 0.42], [2.0, ROOF - 0.16, field, 0.44, 0.36]]:
				var x := e * (H - 0.02)
				k.bent([Vector3(x, q[0], 4.36), Vector3(x, q[0], w), Vector3(x, q[1], w), Vector3(x, q[1], 4.36)], [n, n, n, n], q[2], face, [q[3], q[3], q[4], q[4]])
			k.box(Vector3(minf(e * H, e * (H - 0.045)), 1.97, 4.36), Vector3(maxf(e * H, e * (H - 0.045)), 2.035, w), foot * 1.5 if old else trim, MetroKit.PAINT if old else MetroKit.METAL, 0.46, "b")
			k.soft(Vector3(e * (H - 0.02) - 0.03, PL, 4.33), Vector3(e * (H - 0.02) + 0.03, ROOF, 4.39), YELLOW * 0.8, MetroKit.PAINT, 0.4, 0.01, "ud")
	# Frames with posters between the names. The other wall shows them to whoever waits.
	var spots := [-42.5, -26.0, -17.5, -9.0, 9.0, 17.5, 26.0, 42.5] if island else [-44.6, -3.2, 3.2, 44.6]
	for i in spots.size():
		if _lifts().any(func(q: Array) -> bool: return not island and spots[i] + 0.7 > q[0] and spots[i] - 0.7 < q[1]):
			continue
		_poster(spots[i], w - 0.066, i + (2 if _turn < 0.0 else 0))
	# Pilasters break up the long wall.
	if old:
		for x: float in [-47.7, -36.0, -24.0 if island else -21.6, -12.0 if island else -19.8, 12.0 if island else 19.8, 24.0 if island else 21.6, 36.0, 47.7]:
			var k := _at(x)
			for q: Array in [[low, 2.30], [3.10, ROOF - 0.24]]:
				k.soft(Vector3(x - 0.16, q[0], w - 0.075), Vector3(x + 0.16, q[1], w), foot if q[0] < 2.0 else field * 0.9, MetroKit.TILE, 0.44, 0.014, "bdu")


func _poster(x: float, z: float, i: int) -> void:
	var p: Array = POSTERS[posmod(i + station.name.length(), POSTERS.size())]
	var k := _at(x)
	var was := k.at
	# To whoever looks at the wall, X is the other way.
	k.at = was * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 2.52, z))
	var l := 0.52
	k.quad(Vector3(-0.62, -0.92, 0.012), Vector3(0.62, -0.92, 0.012), Vector3(0.62, 0.92, 0.012), Vector3(-0.62, 0.92, 0.012), p[0], MetroKit.PAINT, l, Vector3.BACK)
	for q: Array in [[-0.67, -0.61, -0.97, 0.97], [0.61, 0.67, -0.97, 0.97], [-0.61, 0.61, -0.97, -0.91], [-0.61, 0.61, 0.91, 0.97]]:
		k.box(Vector3(q[0], q[2], -0.05), Vector3(q[1], q[3], 0.032), STEEL * 0.75, MetroKit.METAL, l * 0.8, "f")
	# The picture: a few plain shapes.
	match i % 3:
		0:
			k.disc(Vector3(0.12, 0.16, 0.014), Vector3.BACK, 0.34, p[3], MetroKit.PAINT, l, 28)
			for j in 3:
				k.quad(Vector3(-0.61, -0.30 + j * 0.09, 0.015 + j * 0.001), Vector3(0.61, -0.30 + j * 0.09, 0.015 + j * 0.001), Vector3(0.61, -0.12 + j * 0.05, 0.015 + j * 0.001), Vector3(-0.61, -0.22 + j * 0.11, 0.015 + j * 0.001), (p[0] as Color).lerp(p[3], 0.25 + 0.2 * j), MetroKit.PAINT, l, Vector3.BACK)
		1:
			for j in 5:
				var h: float = [0.35, 0.62, 0.48, 0.78, 0.55][j]
				k.quad(Vector3(-0.50 + j * 0.205, -0.30, 0.014), Vector3(-0.32 + j * 0.205, -0.30, 0.014), Vector3(-0.32 + j * 0.205, -0.30 + h, 0.014), Vector3(-0.50 + j * 0.205, -0.30 + h, 0.014), (p[3] as Color) * (0.6 + 0.1 * j), MetroKit.PAINT, l, Vector3.BACK)
		2:
			for j in 4:
				k.disc(Vector3(-0.27 + (j % 2) * 0.54, 0.40 - floorf(j / 2.0) * 0.46, 0.014), Vector3.BACK, 0.20, (p[3] as Color) * (1.0 - 0.17 * j), MetroKit.PAINT, l, 20)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0, -0.50, 0.018)), p[1], 0.15, WHITE, l, 1.10)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0, -0.68, 0.018)), p[2], 0.048, WHITE, l * 0.9, 1.08)
	k.level = MetroKit.NEAR
	k.disc(Vector3(-0.53, -0.82, 0.014), Vector3.BACK, 0.035, color, MetroKit.PAINT, l, 16)
	k.quad(Vector3(-0.46, -0.826, 0.014), Vector3(0.55, -0.826, 0.014), Vector3(0.55, -0.816, 0.014), Vector3(-0.46, -0.816, 0.014), WHITE * 0.7, MetroKit.PAINT, l, Vector3.BACK)
	k.level = MetroKit.ALL
	k.at = was


# ---------------------------------------------------------------- overhead

func _roof() -> void:
	var shafts := _shafts() + _lifts()
	var row := 2.6 if island else 4.72
	var light := func(x: float, z: float) -> float: return 0.15 + 0.17 * _pool(x) * maxf(0.0, 1.0 - absf(z - row) / 2.6) + (0.05 if absf(z - row) < 1.0 else 0.0)
	var col := Color(0.42, 0.41, 0.38) if look[0] else Color(0.30, 0.31, 0.33)
	_sheet([-H, H, 0.0, wall], shafts, ROOF - 0.008, -1.0, col, MetroKit.CONCRETE, 1.5, light)
	# Beams, midway between the lamps, and over the columns.
	var x := -42.0
	while x < 43.0:
		var parts := _less([x - 0.17, x + 0.17, 0.0, wall], shafts)
		for q: Array in parts:
			if q[1] - q[0] < 0.33:
				continue
			var k := _at(x)
			k.soft(Vector3(q[0], ROOF - 0.26, q[2]), Vector3(q[1], ROOF, q[3]), col * 1.1, MetroKit.CONCRETE, 0.30, 0.03, "ufb")
			if not island and q[3] > wall - 0.1:
				k.soft(Vector3(q[0] - 0.02, ROOF - 0.52, wall - 0.30), Vector3(q[1] + 0.02, ROOF - 0.26, wall), col * 1.1, MetroKit.CONCRETE, 0.32, 0.03, "ub")
		x += 6.0
	# The duct with its grilles, over the edge of the platform where no stairs come through, and pipes beside it.
	var d := edge + (0.42 if island else -0.42)
	_run(-H, H, func(k: MetroKit, a: float, b: float) -> void:
		k.soft(Vector3(a, 4.12, d - 0.26), Vector3(b, 4.38, d + 0.26), Color(0.36, 0.37, 0.38), MetroKit.METAL, 0.26, 0.012, "lr")
		k.bar(Vector3(a, 4.36, d - 0.50), Vector3(b, 4.36, d - 0.50), 0.035, Color(0.40, 0.03, 0.02), MetroKit.PAINT, 0.30, 7)
		for q: Array in [[0.44, 0.022], [0.51, 0.022], [0.58, 0.016]]:
			k.bar(Vector3(a, 4.40, d + q[0]), Vector3(b, 4.40, d + q[0]), q[1], STEEL * 0.8, MetroKit.METAL, 0.28, 5)
		var s := ceilf((a + 0.01) / 2.0) * 2.0
		while s < b - 0.01:
			k.level = MetroKit.NEAR
			# Seams, hangers, sprinklers and grilles.
			k.box(Vector3(s - 0.018, 4.108, d - 0.272), Vector3(s + 0.018, 4.392, d + 0.272), Color(0.42, 0.43, 0.44), MetroKit.METAL, 0.27)
			if int(s) % 4 == 0:
				for z: float in [d - 0.285, d + 0.285]:
					k.bar(Vector3(s + 0.5, 4.08, z), Vector3(s + 0.5, ROOF, z), 0.006, STEEL, MetroKit.METAL, 0.25, 4)
				k.box(Vector3(s + 0.48, 4.07, d - 0.30), Vector3(s + 0.52, 4.09, d + 0.63), STEEL * 0.8, MetroKit.METAL, 0.22)
				k.bar(Vector3(s + 1.2, 4.36, d - 0.50), Vector3(s + 1.2, 4.25, d - 0.50), 0.010, STEEL, MetroKit.METAL, 0.3, 6)
				k.disc(Vector3(s + 1.2, 4.25, d - 0.50), Vector3.DOWN, 0.028, STEEL, MetroKit.METAL, 0.3, 10)
			else:
				k.box(Vector3(s + 0.40, 4.106, d - 0.17), Vector3(s + 1.30, 4.12, d + 0.17), STEEL * 0.9, MetroKit.METAL, 0.26, "u")
				for j in 7:
					var z := d - 0.135 + j * 0.045
					k.quad(Vector3(s + 0.43, 4.105, z - 0.012), Vector3(s + 1.27, 4.105, z - 0.012), Vector3(s + 1.27, 4.105, z + 0.012), Vector3(s + 0.43, 4.105, z + 0.012), BLACK, MetroKit.PAINT, 0.05, Vector3.DOWN)
			k.level = MetroKit.ALL
			s += 2.0)
	# A housing round each lamp of the map.
	x = -45.0
	while x < H:
		if not shafts.any(func(q: Array) -> bool: return x + 1.3 > q[0] and x - 1.3 < q[1] and row + 0.3 > q[2] and row - 0.3 < q[3]):
			_lamp(x, row)
		x += 6.0
	# Cameras look down the platform.
	for c: float in [-26.0, 26.0]:
		_put(c, ROOF, row + 0.9 * (1.0 if island else -1.0), "camera", func(k: MetroKit) -> void:
			k.turned(Vector3.ZERO, Vector3.DOWN, [Vector2(0.10, 0.0), Vector2(0.10, 0.05), Vector2(0.085, 0.06)], WHITE, MetroKit.PAINT, 0.4, 14)
			k.turned(Vector3.ZERO, Vector3.DOWN, [Vector2(0.080, 0.05), Vector2(0.075, 0.09), Vector2(0.05, 0.125), Vector2(0.0, 0.14)], BLACK, MetroKit.METAL, 0.3, 12))


func _lamp(x: float, z: float) -> void:
	_put(x, ROOF, z, "lamp", func(k: MetroKit) -> void:
		var c := Color(0.62, 0.62, 0.60)
		for m: float in [1.0, -1.0]:
			# Reflectors that slope away from the tubes, and an edge.
			k.bent([Vector3(-1.26, -0.05, m * 0.125), Vector3(1.26, -0.05, m * 0.125), Vector3(1.26, -0.135, m * 0.20), Vector3(-1.26, -0.135, m * 0.20)], [Vector3(0, -0.6, -m), Vector3(0, -0.6, -m), Vector3(0, -0.6, -m), Vector3(0, -0.6, -m)], c, MetroKit.PAINT, [1.0, 1.0, 0.75, 0.75])
			k.soft(Vector3(-1.27, -0.145, minf(m * 0.198, m * 0.214)), Vector3(1.27, 0.0, maxf(m * 0.198, m * 0.214)), c * 0.7, MetroKit.METAL, 0.42, 0.005, "u")
			k.box(Vector3(minf(m * 1.24, m * 1.28), -0.145, -0.21), Vector3(maxf(m * 1.24, m * 1.28), 0.0, 0.21), c * 0.7, MetroKit.METAL, 0.45, "u")
		k.level = MetroKit.NEAR
		for i in 5:
			k.box(Vector3(-1.006 + i * 0.5, -0.135, -0.19), Vector3(-0.994 + i * 0.5, -0.122, 0.19), c, MetroKit.METAL, 0.7))


# ---------------------------------------------------------------- columns, benches and the rest

func _columns() -> void:
	var x := -42.0
	var nth := 0
	while x < 43.0:
		if not _wells().any(func(q: Array) -> bool: return x + 0.6 > q[0] and x - 0.6 < q[1]) and not _wells_far(x) and not (deep and absf(x) < 4.0):
			_put(x, 0.0, 2.6, "column%s" % LOOKS.find(look) + station.line, _column.bind(look, color))
			var k := _at(x)
			# The name, for whoever looks out of a train.
			var was := k.at
			k.at = was * Transform3D(Basis.IDENTITY, Vector3(x, PL + 1.53, 2.6 + 0.276))
			k.soft(Vector3(-0.21, -0.10, -0.004), Vector3(0.21, 0.10, 0.008), BLACK * 1.4, MetroKit.PAINT, 0.5, 0.004, "f")
			k.text(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0095)), station.name, 0.062, WHITE, 0.6, 0.38)
			k.at = was
			if nth == 1 or nth == 6:
				# On the side of the middle: what one needs when something is wrong.
				k.at = was * Transform3D(Basis(Vector3.UP, PI), Vector3(x, PL, 2.6 - 0.27))
				_help(k)
				k.at = was
		nth += 1
		x += 12.0


## The other well of the crossing, seen from the turned side: its columns are left out by the map as well.
func _wells_far(x: float) -> bool:
	return twin and x + 0.6 > 1.5 - 3.0 and x - 0.6 < 10.23


static func _column(k: MetroKit, look_: Array, col: Color) -> void:
	var old: bool = look_[0]
	var c: Color = look_[4]
	var w := 0.268
	var what := MetroKit.TILE if old else MetroKit.PAINT
	for q: Array in [[PL + 0.24, PL + 1.68, c, 0.38], [PL + 2.02, ROOF - 0.42, look_[1] if old else c, 0.44]]:
		k.soft(Vector3(-w, q[0], -w), Vector3(w, q[1], w), q[2], what, q[3], 0.05 if old else 0.055, "ud")
	# Plinth, band and head.
	k.soft(Vector3(-w - 0.045, PL, -w - 0.045), Vector3(w + 0.045, PL + 0.20, w + 0.045), BLACK * 2.2 if old else STEEL * 0.7, MetroKit.PAINT if old else MetroKit.METAL, 0.32, 0.018, "d")
	k.soft(Vector3(-w - 0.02, PL + 0.19, -w - 0.02), Vector3(w + 0.02, PL + 0.25, w + 0.02), BLACK * 2.2 if old else STEEL * 0.7, MetroKit.PAINT if old else MetroKit.METAL, 0.36, 0.018, "d")
	k.soft(Vector3(-w - 0.004, PL + 1.70, -w - 0.004), Vector3(w + 0.004, PL + 2.0, w + 0.004), col, what, 0.5, 0.04, "ud")
	for y: float in [PL + 1.67, PL + 2.0]:
		k.soft(Vector3(-w - 0.012, y, -w - 0.012), Vector3(w + 0.012, y + 0.03, w + 0.012), look_[3], MetroKit.MOSAIC if old else MetroKit.METAL, 0.5, 0.012)
	k.soft(Vector3(-w - 0.03, ROOF - 0.44, -w - 0.03), Vector3(w + 0.03, ROOF - 0.36, w + 0.03), c * 1.3, MetroKit.PAINT, 0.42, 0.02)
	k.soft(Vector3(-w - 0.08, ROOF - 0.37, -w - 0.08), Vector3(w + 0.08, ROOF, w + 0.08), c * 1.3, MetroKit.PAINT, 0.36, 0.03, "u")


## A phone to the control room and a fire extinguisher, on whatever is behind: +Z to the reader, Y from the floor.
func _help(k: MetroKit) -> void:
	k.stamp(_shape("help", func(o: MetroKit) -> void:
		var blue := Color(0.015, 0.06, 0.30)
		var l := 0.5
		o.soft(Vector3(-0.15, 1.12, 0.0), Vector3(0.15, 1.72, 0.10), blue, MetroKit.PAINT, l, 0.016, "f")
		o.text(Transform3D(Basis.IDENTITY, Vector3(0, 1.655, 0.1015)), "EMERGENCY", 0.040, WHITE, 0.7, 0.26)
		o.text(Transform3D(Basis.IDENTITY, Vector3(0, 1.60, 0.1015)), "PHONE", 0.040, WHITE, 0.7, 0.26)
		o.level = MetroKit.NEAR
		o.box(Vector3(-0.115, 1.17, 0.100), Vector3(0.115, 1.565, 0.103), STEEL, MetroKit.METAL, l, "f")
		for j in 5:
			o.box(Vector3(-0.06, 1.44 + j * 0.018, 0.103), Vector3(0.06, 1.448 + j * 0.018, 0.1035), BLACK, MetroKit.PAINT, 0.1, "f")
		o.turned(Vector3(0, 1.32, 0.103), Vector3.BACK, [Vector2(0.040, 0.0), Vector2(0.040, 0.008), Vector2(0.030, 0.014), Vector2(0.0, 0.016)], Color(0.55, 0.02, 0.015), MetroKit.PAINT, 0.6, 16)
		o.level = MetroKit.ALL
		# A blue lamp says where it is.
		o.turned(Vector3(0, 1.72, 0.05), Vector3.UP, [Vector2(0.045, 0.0), Vector2(0.045, 0.07), Vector2(0.03, 0.10), Vector2(0.0, 0.108)], Color(0.10, 0.28, 1.0), MetroKit.LAMP, 0.7, 12)
		# The extinguisher in its cabinet.
		o.box(Vector3(-0.16, 0.30, 0.0), Vector3(0.16, 0.98, 0.012), BLACK, MetroKit.PAINT, 0.2, "f")
		for q: Array in [[-0.18, -0.15, 0.28, 1.00], [0.15, 0.18, 0.28, 1.00], [-0.15, 0.15, 0.28, 0.31], [-0.15, 0.15, 0.93, 1.00]]:
			o.box(Vector3(q[0], q[2], 0.0), Vector3(q[1], q[3], 0.17), Color(0.50, 0.03, 0.02), MetroKit.PAINT, l * 0.9, "f")
		o.text(Transform3D(Basis.IDENTITY, Vector3(0, 0.965, 0.1715)), "FIRE", 0.034, WHITE, 0.7)
		o.turned(Vector3(0, 0.33, 0.085), Vector3.UP, [Vector2(0.066, 0.0), Vector2(0.070, 0.02), Vector2(0.070, 0.36), Vector2(0.055, 0.42), Vector2(0.022, 0.45), Vector2(0.022, 0.50)], Color(0.62, 0.025, 0.02), MetroKit.PAINT, l, 12)
		o.level = MetroKit.NEAR
		o.box(Vector3(-0.012, 0.82, 0.06), Vector3(0.012, 0.86, 0.15), BLACK, MetroKit.METAL, l)
		o.pipe([Vector3(0.02, 0.84, 0.10), Vector3(0.085, 0.80, 0.12), Vector3(0.090, 0.55, 0.12), Vector3(0.080, 0.45, 0.13)], 0.009, BLACK, MetroKit.PAINT, 0.3, 6)
		o.box(Vector3(-0.045, 0.50, 0.150), Vector3(0.045, 0.62, 0.1565), WHITE, MetroKit.PAINT, l, "f")
		o.level = MetroKit.ALL, _letters), Transform3D.IDENTITY)


func _clear(t: float, w: float) -> bool:
	if not station.open:
		return true
	return not station.ways.any(func(q: Dictionary) -> bool:
		var mouth := _in(MetroNet.v3(q.hall)).x
		var e := 1.0 if mouth < 0.0 else -1.0
		return t + w > minf(mouth - 2.0, mouth + e * 12.0) and t - w < maxf(mouth + 2.0, mouth + e * 12.0))


func _furniture() -> void:
	var l := _l(LIT)
	var z := 0.0 if island else 6.82
	var open := "open" if station.open else ""
	for t: float in [-41.0, -35.0, -28.5, 28.5, 35.0, 41.0]:
		if _clear(t * _turn, 1.0):
			# Against the wall, or one half of a pair back to back.
			_put(t, PL, z, "bench%s%s" % [island, open], _bench.bind(l, island), 0.0 if island else PI)
	for t: float in [-31.6, 31.6]:
		if (not island or _turn > 0.0) and _clear(t * _turn, 0.4):
			_put(t, PL, z, "bin" + open, _bin.bind(l), 0.0 if island else PI)
	for t: float in [-24.6, 24.6]:
		if _clear(t * _turn, 0.8):
			_put(t, PL, 0.0 if island else 7.17, "case%s%s" % [island, open], _case.bind(l, island), 0.0 if island else PI)
	if not island:
		for t: float in [-38.0, 38.0]:
			var k := _at(t)
			k.at = k.at * Transform3D(Basis(Vector3.UP, PI), Vector3(t, PL, wall - 0.05))
			_help(k)


## Slats of varnished wood on cast legs. The seat is to +Z; the map has the plain one inside it.
static func _bench(k: MetroKit, l: float, pair: bool) -> void:
	var wood := Color(0.30, 0.145, 0.055)
	var a := 0.06
	var b := 0.46 if pair else 0.52
	for i in 3:
		var q0 := a + (b - a) * (i + 0.1) / 3.0
		var q1 := a + (b - a) * (i + 0.9) / 3.0
		k.soft(Vector3(-0.962, 0.424, q0 - 0.006), Vector3(0.962, 0.476, q1 + 0.006), wood * (0.92 + 0.08 * i), MetroKit.PAINT, l, 0.012)
	for y: float in [0.62, 0.78]:
		k.soft(Vector3(-0.962, y - 0.006, a - 0.006), Vector3(0.962, y + 0.126, a + 0.037), wood * (1.0 if y > 0.7 else 0.9), MetroKit.PAINT, l, 0.012)
	for x: float in [-0.80, 0.80]:
		k.soft(Vector3(x - 0.036, 0.0, -0.04 if not pair else 0.0), Vector3(x + 0.036, 0.055, b + 0.02), IRON, MetroKit.METAL, l * 0.5, 0.012, "d")
		k.soft(Vector3(x - 0.034, 0.05, b - 0.07), Vector3(x + 0.034, 0.434, b + 0.004), IRON, MetroKit.METAL, l * 0.7, 0.014, "ud")
		k.soft(Vector3(x - 0.034, 0.36, 0.0), Vector3(x + 0.034, 0.424, b + 0.004), IRON, MetroKit.METAL, l * 0.7, 0.012)
		k.soft(Vector3(x - 0.034, 0.0, -0.034 if not pair else 0.0), Vector3(x + 0.034, 0.93, 0.055), IRON, MetroKit.METAL, l * 0.7, 0.012, "d")
		# An arm to push oneself up by.
		k.level = MetroKit.NEAR
		k.pipe([Vector3(x, 0.72, 0.05), Vector3(x, 0.70, 0.30), Vector3(x, 0.66, b - 0.06), Vector3(x, 0.44, b - 0.03)], 0.016, IRON, MetroKit.METAL, l * 0.9, 8)
		for i in 3:
			k.disc(Vector3(x, 0.4765, a + (b - a) * (i + 0.5) / 3.0), Vector3.UP, 0.011, STEEL, MetroKit.METAL, l, 8)
		for y: float in [0.68, 0.84]:
			k.disc(Vector3(x, y, a + 0.0375), Vector3.BACK, 0.011, STEEL, MetroKit.METAL, l, 8)
		k.level = MetroKit.ALL


static func _bin(k: MetroKit, l: float) -> void:
	k.soft(Vector3(-0.285, 0.0, -0.285), Vector3(0.285, 0.05, 0.285), BLACK, MetroKit.PAINT, l * 0.4, 0.01, "d")
	k.soft(Vector3(-0.29, 0.045, -0.29), Vector3(0.29, 0.86, 0.29), Color(0.40, 0.41, 0.42), MetroKit.METAL, l * 0.72, 0.045, "ud")
	k.soft(Vector3(-0.305, 0.85, -0.305), Vector3(0.305, 0.93, 0.305), IRON, MetroKit.PAINT, l * 0.8, 0.025)
	k.turned(Vector3(0, 0.93, 0), Vector3.UP, [Vector2(0.20, 0.0), Vector2(0.20, 0.012), Vector2(0.155, 0.018), Vector2(0.145, 0.004), Vector2(0.0, 0.003)], BLACK * 0.6, MetroKit.PAINT, l * 0.5, 20)
	k.level = MetroKit.NEAR
	for m: float in [1.0, -1.0]:
		var was := k.at
		k.at = was * Transform3D(Basis(Vector3.UP, 0.0 if m > 0.0 else PI), Vector3.ZERO)
		k.box(Vector3(-0.21, 0.10, 0.288), Vector3(0.21, 0.80, 0.294), Color(0.45, 0.46, 0.47), MetroKit.METAL, l * 0.8, "f")
		k.quad(Vector3(-0.21, 0.55, 0.295), Vector3(0.21, 0.55, 0.295), Vector3(0.21, 0.68, 0.295), Vector3(-0.21, 0.68, 0.295), Color(0.03, 0.10, 0.05), MetroKit.PAINT, l, Vector3.BACK)
		k.text(Transform3D(Basis.IDENTITY, Vector3(0, 0.615, 0.296)), "TRASH", 0.060, WHITE, l)
		k.turned(Vector3(0.17, 0.42, 0.294), Vector3.BACK, [Vector2(0.014, 0.0), Vector2(0.014, 0.005), Vector2(0.0, 0.006)], BLACK, MetroKit.METAL, l, 10)
		k.at = was


## A case with glass round the map of the line, and a lamp over it.
static func _case(k: MetroKit, l: float, pair: bool) -> void:
	var y := 0.75
	var f := 0.075 if pair else 0.10
	for q: Array in [[-0.70, -0.605, y - 0.06, y + 1.66], [0.605, 0.70, y - 0.06, y + 1.66], [-0.605, 0.605, y - 0.06, y + 0.025], [-0.605, 0.605, y + 1.575, y + 1.66]]:
		k.soft(Vector3(q[0], q[2], -f if pair else -0.05), Vector3(q[1], q[3], f), STEEL * 0.8, MetroKit.METAL, l * 0.9, 0.012)
	k.soft(Vector3(-0.74, y + 1.655, -f - 0.05 if pair else -0.05), Vector3(0.74, y + 1.745, f + 0.06), IRON * 1.3, MetroKit.METAL, l * 0.8, 0.02)
	for m: float in ([1.0, -1.0] if pair else [1.0]):
		k.quad(Vector3(-0.58, y + 1.654, m * (f + 0.008)), Vector3(0.58, y + 1.654, m * (f + 0.008)), Vector3(0.58, y + 1.654, m * (f + 0.044)), Vector3(-0.58, y + 1.654, m * (f + 0.044)), GLOW, MetroKit.LAMP, 0.8, Vector3.DOWN)
		k.level = MetroKit.NEAR
		k.turned(Vector3(0.652, y + 0.80, m * f), Vector3(0, 0, m), [Vector2(0.014, 0.0), Vector2(0.014, 0.006), Vector2(0.0, 0.007)], BLACK, MetroKit.METAL, l, 10)
		k.level = MetroKit.ALL
	if pair:
		for x: float in [-0.65, 0.65]:
			k.bar(Vector3(x, 0.0, 0), Vector3(x, y - 0.05, 0), 0.050, STEEL * 0.8, MetroKit.METAL, l * 0.7, 12)
			k.turned(Vector3(x, 0, 0), Vector3.UP, [Vector2(0.10, 0.0), Vector2(0.10, 0.012), Vector2(0.055, 0.02)], STEEL * 0.7, MetroKit.METAL, l * 0.7, 14)


# ---------------------------------------------------------------- signs that hang

## The round badge of the line. `on` has its middle, +Z to the reader.
func _badge(k: MetroKit, on: Transform3D, r: float, l: float) -> void:
	var was := k.at
	k.at = was * on
	k.disc(Vector3.ZERO, Vector3.BACK, r, WHITE, MetroKit.PAINT, l * 1.2, 24)
	k.disc(Vector3(0, 0, 0.001), Vector3.BACK, r * 0.88, color, MetroKit.PAINT, l * 1.2, 24)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.002)), str(line.letter), r * 1.05, WHITE, l * 1.3)
	k.at = was


## A casing round one of the map's boards, whose lettering stays in front: `x` along, `z0` to `z1` across, `y0` to `y1` up, `half` as
## thick as the board. A stripe in the line's color runs along the foot.
func _board(k: MetroKit, x: float, z0: float, z1: float, y0: float, y1: float, half: float, l: float, stripe := true) -> void:
	var o := half + 0.022
	for q: Array in [[z0 - 0.05, z1 + 0.05, y1, y1 + 0.045], [z0 - 0.05, z1 + 0.05, y0 - 0.045, y0], [z0 - 0.05, z0, y0, y1], [z1, z1 + 0.05, y0, y1]]:
		k.soft(Vector3(x - o, q[2], q[0]), Vector3(x + o, q[3], q[1]), STEEL * 0.55, MetroKit.METAL, l * 0.9, 0.010)
	if stripe:
		for m: float in [1.0, -1.0]:
			k.quad(Vector3(x + m * (half + 0.004), y0, z0), Vector3(x + m * (half + 0.004), y0, z1), Vector3(x + m * (half + 0.004), y0 + 0.035, z1), Vector3(x + m * (half + 0.004), y0 + 0.035, z0), color, MetroKit.PAINT, l * 1.1, Vector3(m, 0, 0))


func _hanger(k: MetroKit, x: float, z: float, y0: float, y1: float, l: float) -> void:
	k.bar(Vector3(x, y0, z), Vector3(x, y1, z), 0.030, STEEL * 0.8, MetroKit.METAL, l * 0.8, 10)
	k.turned(Vector3(x, y1, z), Vector3.DOWN, [Vector2(0.075, 0.0), Vector2(0.075, 0.012), Vector2(0.032, 0.03)], STEEL * 0.7, MetroKit.METAL, l * 0.7, 12)


## Which way the sign points, as an arrow beside the name: +X to the reader's right.
func _arrow(k: MetroKit, on: Transform3D, right: bool, l: float) -> void:
	var m := 1.0 if right else -1.0
	var was := k.at
	k.at = was * on
	var c := WHITE
	k.quad(Vector3(-0.09 * m, -0.016, 0), Vector3(0.05 * m, -0.016, 0), Vector3(0.05 * m, 0.016, 0), Vector3(-0.09 * m, 0.016, 0), c, MetroKit.PAINT, l * 1.2, Vector3.BACK)
	k.quad(Vector3(0.10 * m, 0.0, 0), Vector3(0.025 * m, 0.075, 0), Vector3(0.025 * m, -0.075, 0), Vector3(0.10 * m, 0.0, 0), c, MetroKit.PAINT, l * 1.2, Vector3.BACK)
	k.at = was


func _signs() -> void:
	_turn = 1.0
	_spin = Transform3D.IDENTITY
	for x: float in [-22.0, 22.0]:
		var k := _at(x)
		for s: Array in ([[-3.4, 3.4, 3.55, 3.97, 0.0]] if island else [[3.7, 6.7, 3.55, 3.95, 1.0], [-6.7, -3.7, 3.55, 3.95, -1.0]]):
			_board(k, x, s[0], s[1], s[2], s[3], 0.05, 0.55)
			for z: float in ([-2.6, 2.6] if island else [s[0] + 0.5, s[1] - 0.5]):
				_hanger(k, x, z, s[3] + 0.04, ROOF, 0.4)
			for m: float in [1.0, -1.0]:
				var b := Basis(Vector3(0, 0, -m), Vector3.UP, Vector3(m, 0, 0))
				if island:
					_badge(k, Transform3D(b, Vector3(x + m * 0.0555, 3.775, 0.0)), 0.135, 0.55)
					for z: float in [-3.17, 3.17]:
						# To the edge on that side: right or left for whoever reads it.
						_arrow(k, Transform3D(b, Vector3(x + m * 0.0555, 3.775, z)), z * -m > 0.0, 0.55)
				else:
					_badge(k, Transform3D(b, Vector3(x + m * 0.0555, 3.765, (s[0] + s[1]) / 2.0 + m * 1.30)), 0.125, 0.55)
	for x: float in [-31.0, 31.0]:
		var k := _at(x)
		for m: float in [1.0, -1.0]:
			var z := m * (2.0 if island else 5.0)
			_screen(k, x, z, 3.5, ROOF, 0.45)
	# A clock over the middle of the platform.
	for x: float in ([-36.5, 36.5] if island else [-25.6, 25.6]):
		for z: float in ([0.0] if island else [4.72, -4.72]):
			_clock_at(_at(x), x, z)


## Round one of the screens with the next trains.
func _screen(k: MetroKit, x: float, z: float, y: float, top: float, l: float) -> void:
	_board(k, x, z - 1.4, z + 1.4, y, y + 0.56, 0.07, l, false)
	k.soft(Vector3(x - 0.10, y + 0.60, z - 1.25), Vector3(x + 0.10, y + 0.68, z + 1.25), IRON * 1.3, MetroKit.METAL, l, 0.02)
	for q: float in [-1.1, 1.1]:
		_hanger(k, x, z + q, y + 0.66, top, l)
	for m: float in [1.0, -1.0]:
		k.quad(Vector3(x + m * 0.093, y - 0.028, z - 0.05), Vector3(x + m * 0.093, y - 0.028, z + 0.05), Vector3(x + m * 0.093, y - 0.018, z + 0.05), Vector3(x + m * 0.093, y - 0.018, z - 0.05), color, MetroKit.PAINT, 0.9, Vector3(m, 0, 0))


const CLOCK := 3.86
var _dials: Array[Vector3] = []


func _clock_at(k: MetroKit, x: float, z: float) -> void:
	_dials.append(Vector3(x, CLOCK, z))
	_hanger(k, x, z, CLOCK + 0.24, ROOF, 0.4)
	k.stamp(_shape("clock", func(o: MetroKit) -> void:
		o.turned(Vector3(-0.07, 0, 0), Vector3.RIGHT, [Vector2(0.245, 0.0), Vector2(0.262, 0.012), Vector2(0.262, 0.128), Vector2(0.245, 0.14)], IRON, MetroKit.METAL, 0.5, 28)
		for m: float in [1.0, -1.0]:
			var on := Transform3D(Basis(Vector3(0, 0, -m), Vector3.UP, Vector3(m, 0, 0)), Vector3(m * 0.062, 0, 0))
			o.at = on
			o.disc(Vector3.ZERO, Vector3.BACK, 0.246, Color(0.86, 0.84, 0.76), MetroKit.PAINT, 0.95, 28)
			o.level = MetroKit.NEAR
			for i in 60:
				var big := i % 5 == 0
				o.at = on * Transform3D(Basis(Vector3.BACK, TAU * i / 60.0), Vector3(0, 0, 0.001))
				o.quad(Vector3(-0.007 if big else -0.002, 0.185 if big else 0.212, 0), Vector3(0.007 if big else 0.002, 0.185 if big else 0.212, 0), Vector3(0.007 if big else 0.002, 0.228, 0), Vector3(-0.007 if big else -0.002, 0.228, 0), BLACK, MetroKit.PAINT, 0.4, Vector3.BACK)
			o.level = MetroKit.ALL
			o.at = Transform3D.IDENTITY), Transform3D(Basis.IDENTITY, Vector3(x, CLOCK, z)))


static var _pointers: Array[Mesh] = []


## The hands move, so they are things of their own.
func _clocks() -> void:
	if _pointers.is_empty():
		for q: Array in [[0.010, 0.125, 0.0], [0.006, 0.195, 0.003]]:
			var k := MetroKit.new()
			k.box(Vector3(-q[0], -0.035, q[2]), Vector3(q[0], q[1], q[2] + 0.002), BLACK, MetroKit.PAINT, 0.4, "f")
			_pointers.append(k.mesh())
	for p in _dials:
		for m: float in [1.0, -1.0]:
			var on := Node3D.new()
			on.transform = Transform3D(Basis(Vector3(0, 0, -m), Vector3.UP, Vector3(m, 0, 0)), p + Vector3(m * 0.065, 0, 0))
			add_child(on)
			var two := []
			for q in _pointers:
				var mi := MetroKit.node(on, q)
				mi.set_instance_shader_parameter("below", 1.0)
				mi.layers = MetroSquares.LAYER
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 40.0
				two.append(mi)
				_below.append(mi)
			_hands.append(two)
	_dials.clear()


# ---------------------------------------------------------------- stairs

## Steps from (x0, y0) at the foot to (x1, y1) at the head, between z0 and z1: worn edges, round rails and a skirting.
static func _flight(k: MetroKit, x0: float, y0: float, x1: float, y1: float, z0: float, z1: float, l: float, rails := true) -> void:
	var n := maxi(2, ceili((y1 - y0) / 0.17))
	var s := signf(x1 - x0)
	for i in n:
		var x := lerpf(x0, x1, float(i) / n)
		var y := lerpf(y0, y1, (i + 1.0) / n)
		var c := YELLOW * 0.85 if i == 0 or i == n - 1 else BLACK * 1.8
		k.level = MetroKit.ALL
		k.box(Vector3(minf(x - s * 0.010, x + s * 0.055), y - 0.045, z0 + 0.02), Vector3(maxf(x - s * 0.010, x + s * 0.055), y + 0.010, z1 - 0.02), c, MetroKit.PAINT, l * 0.95, "dfb" + ("r" if s > 0.0 else "l"))
		k.level = MetroKit.NEAR
		for j: float in [0.018, 0.034]:
			k.quad(Vector3(x + s * j, y + 0.0108, z0 + 0.05), Vector3(x + s * (j + 0.006), y + 0.0108, z0 + 0.05), Vector3(x + s * (j + 0.006), y + 0.0108, z1 - 0.05), Vector3(x + s * j, y + 0.0108, z1 - 0.05), STEEL * 0.5, MetroKit.PAINT, l * 0.8, Vector3.UP)
	k.level = MetroKit.ALL
	if not rails:
		return
	for q: Array in [[z0, 1.0], [z1, -1.0]]:
		var z: float = q[0] + q[1] * 0.09
		var a := Vector3(x0, y0 + 0.95, z)
		var b := Vector3(x1, y1 + 0.95, z)
		k.pipe([a - Vector3(s * 0.30, 0.0, 0) + Vector3(0, -0.02, 0), a, b, b + Vector3(s * 0.30, 0.0, 0)], 0.034, STEEL, MetroKit.METAL, l * 1.1, 10)
		k.level = MetroKit.NEAR
		for e: Array in [[a, -1.0], [b, 1.0]]:
			# The ends turn down, so that no sleeve catches on them.
			var p: Vector3 = e[0] + Vector3(s * 0.30 * e[1], -0.02 if e[1] < 0.0 else 0.0, 0)
			k.pipe([p, p + Vector3(s * 0.05 * e[1], -0.03, 0), p + Vector3(s * 0.05 * e[1], -0.16, 0)], 0.030, STEEL, MetroKit.METAL, l, 10)
		for i in 5:
			var t := i / 4.0
			var p := Vector3(lerpf(x0, x1, t) + 0.02, lerpf(y0, y1, t), z)
			k.bar(p, p + Vector3(0, 0.93, 0), 0.030, STEEL * 0.9, MetroKit.METAL, l * 0.9, 8)
			k.turned(p + Vector3(0, 0.0, 0), Vector3.UP, [Vector2(0.06, 0.0), Vector2(0.06, 0.012), Vector2(0.034, 0.03)], STEEL * 0.7, MetroKit.METAL, l * 0.8, 10)
		k.level = MetroKit.ALL


func _stairs() -> void:
	if station.steps.is_empty():
		return
	_turn = 1.0
	_spin = Transform3D.IDENTITY
	for q: Array in station.steps:
		var a := _in(q[0])
		var b := _in(q[1])
		var s := signf(b.x - a.x)
		# The map tells of a place a step before the foot, and one past the head.
		var x0 := a.x + s * 0.6
		var x1 := b.x - s * 0.6
		var k := _at((x0 + x1) / 2.0)
		if b.y < a.y:
			# Down to the other line: from the opening in the platform.
			_flight(k, b.x + signf(a.x - b.x) * 0.67, PL - 6.6, a.x - signf(a.x - b.x) * 0.67, PL, b.z - 1.1, b.z + 1.1, LIT, false)
			var x := signf(a.x) * 6.0
			for z: float in [b.z - 1.1, b.z + 1.1]:
				_parapet(_at(x), Vector3(signf(a.x) * 10.23, PL, z), Vector3(signf(a.x) * 1.5, PL, z), LIT)
			_parapet(_at(x), Vector3(signf(a.x) * 1.5, PL, b.z - 1.1), Vector3(signf(a.x) * 1.5, PL, b.z + 1.1), LIT)
			continue
		var w := 1.1 if station.open else (1.2 if island else 0.9)
		_flight(k, x0, PL, x0 + s * ((BRIDGE if station.open else HALL) - PL) / SLOPE, BRIDGE if station.open else HALL, a.z - w, a.z + w, _l(LIT))


## A steel wall round an opening gets posts, a rail on top and a foot.
func _parapet(k: MetroKit, a: Vector3, b: Vector3, l: float) -> void:
	var d := (b - a).normalized()
	var long := a.distance_to(b)
	k.pipe([a + Vector3.UP * 1.075, b + Vector3.UP * 1.075], 0.055, STEEL, MetroKit.METAL, l * 1.05, 10)
	var was := k.at
	k.at = was * Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), a)
	for m: float in [0.0, PI]:
		var on := k.at
		k.at = on * Transform3D(Basis(Vector3.UP, m), Vector3(0.0 if m == 0.0 else long, 0, 0))
		k.quad(Vector3(0, 0.0, 0.106), Vector3(long, 0.0, 0.106), Vector3(long, 0.13, 0.106), Vector3(0, 0.13, 0.106), BLACK * 2.0, MetroKit.PAINT, l * 0.6, Vector3.BACK)
		k.quad(Vector3(0, 0.13, 0.105), Vector3(long, 0.13, 0.105), Vector3(long, 1.04, 0.105), Vector3(0, 1.04, 0.105), look[4], MetroKit.PANEL, l * 0.9, Vector3.BACK)
		k.at = on
	k.at = was


# ---------------------------------------------------------------- the hall over the platforms

func _upstairs() -> void:
	var k := _hall
	k.at = Transform3D.IDENTITY
	var w := 7.5 if island else 7.2
	var y := HALL
	var c := HALL + 2.9
	var half := 17.0
	var ways := []
	for q: Dictionary in station.ways:
		var h := _in(MetroNet.v3(q.hall))
		var e := _in(MetroNet.v3(q.foot)).z
		ways.append([h.x, e, _in(MetroNet.v3(q.foot)).x, q])
		half = maxf(half, absf(h.x) + 2.6)
	var shafts := _shafts()
	if not island:
		shafts.append_array([[shafts[0][0], shafts[0][1], -7.1, -5.3], [shafts[1][0], shafts[1][1], -7.1, -5.3]])
	var old: bool = look[0]
	var face := MetroKit.TILE if old else MetroKit.PANEL
	var pool := func(x: float, z: float) -> float:
		return (0.5 + 0.5 * cos(TAU * (x + half - 2.0) / 6.0)) * maxf(0.0, 1.0 - absf(absf(z) - 4.2) / 2.8)
	var x := -half
	while x < half - 0.01:
		# In strips, so that the floor and the roof have their pools of light.
		var to := minf(half, x + 6.0)
		for q: Array in _less([x, to, -w, w], shafts + _lifts()):
			_level(k, q, y + 0.004, 1.0, look[5], MetroKit.TERRAZZO, 1.5, func(p: float, z: float) -> float: return 0.30 + 0.22 * pool.call(p, z))
		_level(k, [x, to, -w, w], c - 0.008, -1.0, Color(0.42, 0.41, 0.38) if old else Color(0.30, 0.31, 0.33), MetroKit.CONCRETE, 1.5, func(p: float, z: float) -> float: return 0.18 + 0.18 * pool.call(p, z))
		x = to
	x = -half + 5.0
	while x < half - 0.5:
		for q: Array in _less([x - 0.14, x + 0.14, -w, w], _lifts()):
			if q[1] - q[0] > 0.27:
				k.soft(Vector3(q[0], c - 0.20, q[2]), Vector3(q[1], c, q[3]), Color(0.44, 0.43, 0.40), MetroKit.CONCRETE, 0.32, 0.03, "ufb")
		x += 6.0
	x = -half + 2.0
	while x < half:
		for z: float in [-4.2, 4.2]:
			k.stamp(_shape("lamp", Callable()), Transform3D(Basis.IDENTITY.scaled(Vector3(0.84, 0.72, 1.0)), Vector3(x, c, z)))
		x += 6.0
	var spot := _tickets(ways, shafts, half, w)
	# The walls: a tiled foot and a border, open where the passages go off.
	for m: float in [1.0, -1.0]:
		k.at = Transform3D(Basis(Vector3.UP, 0.0 if m > 0.0 else PI), Vector3.ZERO)
		var holes := []
		for q: Array in ways:
			if signf(q[1]) == m:
				holes.append([q[0] * m - 2.1, q[0] * m + 2.1, -100.0, 100.0])
		for p: Array in _less([-half, half, 0.0, 1.0], holes):
			var full := [spot.x * m] if spot.y == m else []
			for l: Array in _lifts():
				if not island and signf(l[2]) == m:
					full.append((l[0] + l[1]) / 2.0 * m)
			_hall_wall(k, p[0], p[1], w, y, c, face, m, full)
		for q: Array in holes:
			# A frame round the mouth of the passage.
			for e: Array in [[q[0], 1.0], [q[1], -1.0]]:
				k.soft(Vector3(minf(e[0], e[0] - e[1] * 0.14), y, w - 0.06), Vector3(maxf(e[0], e[0] - e[1] * 0.14), y + 2.70, w + 0.04), look[4], MetroKit.PAINT, 0.45, 0.02, "d")
		# The short walls.
		k.at = Transform3D(Basis(Vector3.UP, PI / 2.0 if m > 0.0 else -PI / 2.0), Vector3.ZERO)
		_hall_wall(k, -w, w, half, y, c, face, 0.0)
	k.at = Transform3D.IDENTITY
	for q: Array in shafts:
		var far: float = q[0] if absf(q[0]) > absf(q[1]) else q[1]
		for z: float in [q[2], q[3]]:
			if absf(z) < w - 0.4:
				_parapet(k, Vector3(q[0], y, z), Vector3(q[1], y, z), LIT)
		_parapet(k, Vector3(far, y, q[2]), Vector3(far, y, q[3]), LIT)
	if spot.y != 0.0:
		k.at = Transform3D(Basis(Vector3.UP, PI if spot.y > 0.0 else 0.0), Vector3(spot.x, y, spot.y * (w - 0.7)))
		_machines(k)
		k.at = Transform3D.IDENTITY
	for q: Array in ways:
		_gates(k, q[0], signf(q[1]) * (w - 0.1), y, signf(q[1]), LIT, [-2.0, -1.0, 0.0, 1.0, 2.0], 0.12, 0.75)
		_passage(k, q, w, y, face)


func _hall_wall(k: MetroKit, a: float, b: float, z: float, y: float, c: float, face: int, side: float, full := []) -> void:
	var n := [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	for q: Array in [[y, y + 1.05, look[2], 0.30, 0.44, 0.018], [y + 1.05, c - 0.5, look[1], 0.46, 0.46, 0.018]]:
		if side == 0.0 and q[1] > c - 0.6:
			q[1] = c
		k.bent([Vector3(a, q[0], z - q[5]), Vector3(b, q[0], z - q[5]), Vector3(b, q[1], z - q[5]), Vector3(a, q[1], z - q[5])], n, q[2], face, [q[3], q[3], q[4], q[4]])
	k.box(Vector3(a, y + 1.02, z - 0.045), Vector3(b, y + 1.09, z), look[3], MetroKit.MOSAIC if look[0] else MetroKit.METAL, 0.48, "blr")
	k.box(Vector3(a, y, z - 0.045), Vector3(b, y + 0.14, z), BLACK * 1.6, MetroKit.PAINT, 0.3, "bdlr")
	if b - a > 9.0 and side != 0.0:
		for q: Array in [[0.16, 1], [0.84, 4]]:
			var x := lerpf(a, b, q[0])
			if not full.any(func(at: float) -> bool: return absf(x - at) < 2.4):
				_poster_on(k, x, y + 1.68, z - 0.02, q[1])


func _poster_on(k: MetroKit, x: float, y: float, z: float, i: int) -> void:
	# The same as on the platform, drawn into this kit.
	var kits := _kits
	var spin := _spin
	var all := k.at
	_kits = [k, k, k, k, k, k]
	_spin = all * Transform3D(Basis.IDENTITY, Vector3(0, y - 2.52, 0))
	_poster(x, z, i)
	_kits = kits
	_spin = spin
	k.at = all


## Where the map has a dark block for the ticket machines: on the first stretch of wall that is clear. [along, side]
static func _tickets(ways: Array, shafts: Array, half: float, w: float) -> Vector2:
	for m: float in [1.0, -1.0]:
		for t: float in [0.0, 4.0, -4.0, 5.5, -5.5, 7.0, -7.0, 8.5, -8.5, 10.0, -10.0]:
			if absf(t) >= half - 1.7 or ways.any(func(q: Array) -> bool: return signf(q[1]) == m and absf(q[0] - t) <= 4.0):
				continue
			if shafts.any(func(s: Array) -> bool: return s[1] >= t - 1.7 and s[0] <= t + 1.7 and (s[3] >= w - 2.0 if m > 0.0 else s[2] <= 2.0 - w)):
				continue
			return Vector2(t, m)
	return Vector2(0.0, 0.0)


func _machines(k: MetroKit) -> void:
	var l := LIT
	k.soft(Vector3(-1.56, 0.0, -0.60), Vector3(1.56, 0.10, 0.012), BLACK * 1.5, MetroKit.PAINT, 0.25, 0.01, "df")
	k.soft(Vector3(-1.56, 1.44, -0.60), Vector3(1.56, 1.98, 0.040), color, MetroKit.PAINT, l, 0.03, "fd")
	for x: float in [-1.0, 0.0, 1.0]:
		k.soft(Vector3(x - 0.47, 0.10, -0.60), Vector3(x + 0.47, 1.44, 0.030), STEEL * 0.92, MetroKit.METAL, l * 0.85, 0.025, "fdu")
		k.box(Vector3(x - 0.25, 0.92, 0.028), Vector3(x + 0.13, 1.30, 0.034), BLACK, MetroKit.PAINT, 0.2, "f")
		k.quad(Vector3(x - 0.225, 0.945, 0.0345), Vector3(x + 0.105, 0.945, 0.0345), Vector3(x + 0.105, 1.275, 0.0345), Vector3(x - 0.225, 1.275, 0.0345), Color(0.10, 0.28, 0.42), MetroKit.LAMP, 0.25, Vector3.BACK)
		k.level = MetroKit.NEAR
		k.text(Transform3D(Basis.IDENTITY, Vector3(x - 0.06, 1.235, 0.0355)), "Touch the screen to start", 0.022, Color.WHITE, 0.95, 0.30)
		for j in 6:
			var p := Vector3(x - 0.205 + (j % 2) * 0.155, 1.12 - floorf(j / 2.0) * 0.075, 0.0353)
			k.quad(p, p + Vector3(0.135, 0, 0), p + Vector3(0.135, 0.058, 0), p + Vector3(0, 0.058, 0), [color, Color(0.55, 0.56, 0.55)][j % 2 if j < 4 else 1], MetroKit.PAINT, 0.9, Vector3.BACK)
		# Where a card goes, and coins, bills, and what comes out.
		k.soft(Vector3(x + 0.20, 1.12, 0.028), Vector3(x + 0.40, 1.30, 0.052), BLACK * 1.5, MetroKit.PAINT, l, 0.008, "f")
		k.disc(Vector3(x + 0.30, 1.215, 0.0525), Vector3.BACK, 0.045, Color(0.12, 0.45, 0.20), MetroKit.LAMP, 0.2, 18)
		k.text(Transform3D(Basis.IDENTITY, Vector3(x + 0.30, 1.145, 0.053)), "TAP", 0.022, WHITE, 0.8)
		k.box(Vector3(x + 0.24, 1.00, 0.028), Vector3(x + 0.36, 1.05, 0.040), IRON, MetroKit.METAL, l * 0.8, "f")
		k.box(Vector3(x + 0.297, 1.005, 0.040), Vector3(x + 0.303, 1.045, 0.0405), Color.BLACK, MetroKit.PAINT, 0.0, "f")
		k.box(Vector3(x + 0.21, 0.88, 0.028), Vector3(x + 0.39, 0.95, 0.042), IRON, MetroKit.METAL, l * 0.8, "f")
		k.box(Vector3(x + 0.23, 0.912, 0.042), Vector3(x + 0.37, 0.918, 0.0425), Color(0.1, 0.6, 0.2), MetroKit.LAMP, 0.4, "f")
		k.soft(Vector3(x - 0.25, 0.48, 0.028), Vector3(x + 0.25, 0.70, 0.050), IRON, MetroKit.METAL, l * 0.6, 0.012, "f")
		k.box(Vector3(x - 0.20, 0.52, 0.050), Vector3(x + 0.20, 0.66, 0.0505), Color.BLACK, MetroKit.PAINT, 0.02, "f")
		k.turned(Vector3(x + 0.40, 0.40, 0.030), Vector3.BACK, [Vector2(0.018, 0.0), Vector2(0.018, 0.006), Vector2(0.0, 0.007)], IRON, MetroKit.METAL, l, 10)
		k.level = MetroKit.ALL


## Cabinets of the fare gates over the map's plain ones: brushed steel, a dark top, a reader that glows, and an arrow or a bar.
func _gates(k: MetroKit, x: float, z: float, y: float, m: float, l: float, at: Array, w: float, long: float) -> void:
	for t: float in at:
		k.at = Transform3D(Basis(Vector3.UP, 0.0 if m > 0.0 else PI), Vector3(x + t, y, z))
		k.stamp(_shape("gate%.2f%s" % [w, station.open], func(o: MetroKit) -> void:
			o.soft(Vector3(-w - 0.012, 0.0, -long - 0.012), Vector3(w + 0.012, 0.10, long + 0.012), BLACK * 1.6, MetroKit.PAINT, l * 0.5, 0.01, "d")
			o.soft(Vector3(-w - 0.008, 0.10, -long - 0.008), Vector3(w + 0.008, 0.955, long + 0.008), STEEL, MetroKit.METAL, l * 0.8, 0.05, "du")
			o.soft(Vector3(-w - 0.016, 0.95, -long - 0.02), Vector3(w + 0.016, 1.02, long + 0.02), BLACK * 1.8, MetroKit.PAINT, l * 0.9, 0.02)
			for e: float in [1.0, -1.0]:
				var on := o.at
				o.at = Transform3D(Basis(Vector3.UP, 0.0 if e > 0.0 else PI), Vector3.ZERO)
				# To the street a green arrow, to the trains as well: these go both ways.
				o.quad(Vector3(-0.055, 0.66, long + 0.010), Vector3(0.055, 0.66, long + 0.010), Vector3(0.055, 0.82, long + 0.010), Vector3(-0.055, 0.82, long + 0.010), BLACK, MetroKit.PAINT, l * 0.3, Vector3.BACK)
				var g := Color(0.06, 0.85, 0.25)
				o.quad(Vector3(0, 0.80, long + 0.011), Vector3(0.042, 0.745, long + 0.011), Vector3(-0.042, 0.745, long + 0.011), Vector3(0, 0.80, long + 0.011), g, MetroKit.LAMP, 0.3, Vector3.BACK)
				o.quad(Vector3(-0.013, 0.685, long + 0.011), Vector3(0.013, 0.685, long + 0.011), Vector3(0.013, 0.75, long + 0.011), Vector3(-0.013, 0.75, long + 0.011), g, MetroKit.LAMP, 0.3, Vector3.BACK)
				# The reader on top.
				o.soft(Vector3(-0.075, 1.015, long - 0.30), Vector3(0.075, 1.045, long - 0.10), IRON, MetroKit.PAINT, l, 0.01, "d")
				o.disc(Vector3(0, 1.0455, long - 0.20), Vector3.UP, 0.050, Color(0.10, 0.35, 0.85), MetroKit.LAMP, 0.2, 18)
				o.disc(Vector3(0, 1.046, long - 0.20), Vector3.UP, 0.040, BLACK, MetroKit.PAINT, l * 0.5, 18)
				o.text(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 1.0465, long - 0.20)), "TAP", 0.024, WHITE, 0.8)
				o.level = MetroKit.NEAR
				# Panels with their locks, on the flanks.
				for s: float in [1.0, -1.0]:
					var f := s * (w + 0.009)
					for q: Array in [[0.08, 0.16, long - 0.10, 0.18], [0.08, 0.80, long - 0.10, 0.82], [0.08, 0.16, 0.10, 0.82], [long - 0.12, 0.16, long - 0.10, 0.82]]:
						o.quad(Vector3(f, q[1], q[0]), Vector3(f, q[1], q[2]), Vector3(f, q[3], q[2]), Vector3(f, q[3], q[0]), BLACK, MetroKit.PAINT, l * 0.3, Vector3(s, 0, 0))
				o.level = MetroKit.ALL
				o.at = on, _letters), Transform3D.IDENTITY)
	k.at = Transform3D.IDENTITY


## The way under the street: foot and border along its walls, a beam now and then.
func _passage(k: MetroKit, q: Array, w: float, y: float, face: int) -> void:
	var m := signf(q[1])
	var a := w
	var b := absf(q[1]) + 1.2
	# Turned so that the passage runs along +Z from the hall.
	k.at = Transform3D(Basis(Vector3.UP, 0.0 if m > 0.0 else PI), Vector3(q[0], 0, 0))
	var out := signf(q[2] - q[0]) * m            # where the stairs go up from its end
	_level(k, [-2.1, 2.1, a, b], y + 0.004, 1.0, look[5], MetroKit.TERRAZZO, 1.5, func(_x: float, _z: float) -> float: return 0.40)
	for s: float in [1.0, -1.0]:
		var to := b - 2.4 if s == out else b
		if to < a + 0.2:
			continue
		var f := s * (2.1 - 0.016)
		if s != out and station.lifts.any(func(l: Dictionary) -> bool: return l.street and absf(_in(Vector3(l.p[0], 0, l.p[2])).z - q[1]) < 1.0):
			# The door of the elevator to the street, in a frame of its own.
			var n := Vector3(-s, 0, 0)
			var e := absf(q[1])
			for r: Array in [[a, e - 0.93, y, y + 1.05, look[2], 0.40], [a, e - 0.93, y + 1.05, y + 2.7, look[1], 0.42], [e + 0.93, b, y, y + 1.05, look[2], 0.40], [e + 0.93, b, y + 1.05, y + 2.7, look[1], 0.42], [e - 0.93, e + 0.93, y + 2.42, y + 2.7, look[1], 0.42]]:
				if r[1] - r[0] > 0.02:
					k.quad(Vector3(f, r[2], r[0]), Vector3(f, r[2], r[1]), Vector3(f, r[3], r[1]), Vector3(f, r[3], r[0]), r[4], face, r[5], n)
			continue
		for r: Array in [[y + 0.0, y + 1.05, look[2], 0.30, 0.40], [y + 1.05, y + 2.7, look[1], 0.42, 0.42]]:
			var n := Vector3(-s, 0, 0)
			k.bent([Vector3(f, r[0], a), Vector3(f, r[0], to), Vector3(f, r[1], to), Vector3(f, r[1], a)], [n, n, n, n], r[2], face, [r[3], r[3], r[4], r[4]])
		for r: Array in [[y + 1.02, y + 1.09, look[3], MetroKit.MOSAIC if look[0] else MetroKit.METAL, 0.45], [y, y + 0.14, BLACK * 1.6, MetroKit.PAINT, 0.28]]:
			k.box(Vector3(minf(s * 2.055, s * 2.1), r[0], a), Vector3(maxf(s * 2.055, s * 2.1), r[1], to), r[2], r[3], r[4], "fb" + ("r" if s > 0.0 else "l"))
	k.at = Transform3D.IDENTITY


# ---------------------------------------------------------------- the ways in from the street, and stations in the open

func _ways() -> void:
	var k := _street
	for q: Dictionary in station.ways:
		var top := _in(MetroNet.v3(q.stair))
		var foot := _in(MetroNet.v3(q.foot))
		var s := signf(top.x - foot.x)
		k.at = Transform3D.IDENTITY
		if station.open:
			_flight(k, top.x, top.y, foot.x, BRIDGE, top.z - 1.2, top.z + 1.2, 0.0)
		else:
			_flight(k, foot.x, HALL, top.x, top.y, top.z - 1.2, top.z + 1.2, 0.10)
			_entrance(k, top, s)
		# Yellow domes warn of the first step down, or of the stairs themselves.
		k.box(Vector3(minf(top.x + s * 0.30, top.x + s * 0.92), top.y, top.z - 1.15), Vector3(maxf(top.x + s * 0.30, top.x + s * 0.92), top.y + 0.010, top.z + 1.15), YELLOW, MetroKit.DOMES, 0.0, "d")


## Copings on the walls round the steps, a rail on them, and a canopy with the station's name.
func _entrance(k: MetroKit, top: Vector3, s: float) -> void:
	k.at = Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(top.x, top.y, top.z))
	# From here +X is out to the street and the steps go down to -X.
	var a := -5.56
	for z: float in [-1.28, 1.28]:
		k.soft(Vector3(a - 0.05, 1.09, z - 0.13), Vector3(0.06, 1.19, z + 0.13), STONE * 1.2, MetroKit.PAINT, 0.0, 0.02)
		k.soft(Vector3(-0.10, -0.1, z - 0.115), Vector3(0.035, 1.10, z + 0.115), STONE, MetroKit.CONCRETE, 0.0, 0.02, "du")
		k.box(Vector3(a, 0.0, minf(z, z + signf(z) * 0.10)), Vector3(0.0, 0.16, maxf(z, z + signf(z) * 0.10)), STONE * 0.7, MetroKit.PAINT, 0.0, "d")
		# Enamel panels on the outside, in the color of the line at the top.
		var f := z + signf(z) * 0.088
		k.quad(Vector3(a, 0.16, f), Vector3(0, 0.16, f), Vector3(0, 0.86, f), Vector3(a, 0.86, f), look[4], MetroKit.PANEL, 0.0, Vector3(0, 0, signf(z)))
		k.quad(Vector3(a, 0.86, f), Vector3(0, 0.86, f), Vector3(0, 1.09, f), Vector3(a, 1.09, f), color, MetroKit.PAINT, 0.0, Vector3(0, 0, signf(z)))
		# The posts of the canopy, round ones over the map's.
		for x: float in [-5.1, -0.1]:
			k.bar(Vector3(x, 1.10, z), Vector3(x, 3.02, z), 0.074, IRON, MetroKit.METAL, 0.0, 12)
			k.turned(Vector3(x, 1.19, z), Vector3.UP, [Vector2(0.125, 0.0), Vector2(0.125, 0.02), Vector2(0.076, 0.07)], IRON, MetroKit.METAL, 0.0, 14)
			for m: float in [1.0, -1.0]:
				k.bar(Vector3(x, 2.62, z), Vector3(x + m * 0.42, 2.99, z), 0.022, IRON, MetroKit.METAL, 0.0, 8)
	k.soft(Vector3(a - 0.05, 1.09, -1.36), Vector3(a + 0.21, 1.19, 1.36), STONE * 1.2, MetroKit.PAINT, 0.0, 0.02)
	# The roof: a curved sheet over the flat one, ribs under it.
	var mid := -2.5
	var arc := []
	for i in 9:
		var t := lerpf(-1.0, 1.0, i / 8.0)
		arc.append(Vector2(t * 1.72, 3.10 + 0.34 * (1.0 - t * t)))
	var was := k.at
	k.at = was * Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(mid, 0, 0))
	k.run(arc, -3.42, 3.42, Color(0.09, 0.10, 0.105), MetroKit.METAL, 0.0)
	k.cap(arc, Vector2(0, 3.10), -3.42, -1.0, Color(0.09, 0.10, 0.105), MetroKit.METAL)
	k.cap(arc, Vector2(0, 3.10), 3.42, 1.0, Color(0.09, 0.10, 0.105), MetroKit.METAL)
	k.at = was
	for z: float in [-1.70, 1.70]:
		k.soft(Vector3(mid - 3.44, 2.98, z - 0.05), Vector3(mid + 3.44, 3.15, z + 0.05), color, MetroKit.PAINT, 0.0, 0.03)
	for x: float in [-3.40, 3.40]:
		k.soft(Vector3(mid + x - 0.05, 2.98, -1.72), Vector3(mid + x + 0.05, 3.15, 1.72), color, MetroKit.PAINT, 0.0, 0.03)
	k.level = MetroKit.NEAR
	for i in 6:
		var x := mid - 2.75 + i * 1.1
		k.box(Vector3(x - 0.02, 2.93, -1.6), Vector3(x + 0.02, 3.0, 1.6), IRON, MetroKit.METAL, 0.0, "u")
	k.level = MetroKit.ALL
	# The name over the steps, to the street and to either side.
	k.soft(Vector3(mid + 3.46, 2.62, -1.45), Vector3(mid + 3.53, 3.02, 1.45), BLACK * 1.6, MetroKit.PAINT, 0.05, 0.02)
	k.text(Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(mid + 3.532, 2.82, -0.20)), station.name.to_upper(), 0.19, WHITE, 0.35, 2.1)
	_badge(k, Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(mid + 3.532, 2.82, 1.20)), 0.14, 0.35)
	k.at = Transform3D.IDENTITY


## A board with the name that is thick enough to hide the post it hangs on.
func _name(k: MetroKit, x: float, half: float, y0: float, y1: float, high: float) -> void:
	k.soft(Vector3(x - 0.122, y0, -half - 0.03), Vector3(x + 0.122, y1, half + 0.03), color, MetroKit.PAINT, 0.12, 0.03)
	for m: float in [1.0, -1.0]:
		_names.append([Vector3(x + m * 0.127, (y0 + y1) / 2.0, 0), high, m])
		_badge(k, Transform3D(Basis(Vector3(0, 0, -m), Vector3.UP, Vector3(m, 0, 0)), Vector3(x + m * 0.1235, (y0 + y1) / 2.0, m * (half - 0.16))), 0.115, 0.3)


## A platform under the sky: posts with feet and arms, ribs under the canopy, and its gutter.
func _open_platform() -> void:
	_turn = 1.0
	_spin = Transform3D.IDENTITY
	var st := station.steps[0] as Array if not station.steps.is_empty() else [Vector3.INF, Vector3.INF]
	var a := _in(st[0]).x
	var b := _in(st[1]).x
	var mouth := _in(MetroNet.v3(station.ways[0].hall)).x
	var y := PL + 3.2
	var x := -30.0
	while x < 31.0:
		if not (x > minf(a, b) - 0.4 and x < maxf(a, b) + 0.4 or absf(x - mouth) < 2.0):
			var k := _at(x)
			k.soft(Vector3(x - 0.115, PL, -0.115), Vector3(x + 0.115, y, 0.115), IRON, MetroKit.METAL, 0.0, 0.03, "ud")
			k.soft(Vector3(x - 0.21, PL, -0.21), Vector3(x + 0.21, PL + 0.03, 0.21), IRON * 1.3, MetroKit.METAL, 0.0, 0.01, "d")
			for m: float in [1.0, -1.0]:
				k.bar(Vector3(x, y - 0.75, m * 0.09), Vector3(x, y - 0.06, m * 1.5), 0.035, IRON, MetroKit.METAL, 0.0, 8)
				k.level = MetroKit.NEAR
				for e: float in [1.0, -1.0]:
					k.turned(Vector3(x + e * 0.16, PL + 0.03, m * 0.16), Vector3.UP, [Vector2(0.02, 0.0), Vector2(0.02, 0.018), Vector2(0.0, 0.02)], STEEL, MetroKit.METAL, 0.0, 6)
				k.level = MetroKit.ALL
			_name(k, x, 1.6, PL + 2.33, PL + 2.67, 0.2)
		x += 10.0
	x = -33.0
	while x < 34.0:
		var k := _at(x)
		k.soft(Vector3(x - 0.05, y - 0.11, -2.55), Vector3(x + 0.05, y, 2.55), IRON * 1.3, MetroKit.METAL, 0.0, 0.015, "u")
		x += 2.0
	for z: float in [-2.63, 2.63]:
		_run(-34.05, 34.05, func(k: MetroKit, p: float, q: float) -> void:
			k.soft(Vector3(p, y - 0.05, z - 0.06), Vector3(q, y + 0.14, z + 0.06), color, MetroKit.PAINT, 0.0, 0.035, "lr"))
	for e: float in [-34.03, 34.03]:
		_at(e).soft(Vector3(e - 0.05, y - 0.05, -2.68), Vector3(e + 0.05, y + 0.14, 2.68), color, MetroKit.PAINT, 0.0, 0.03)
	for t: float in [-40.0, 40.0]:
		var k := _at(t)
		_name(k, t, 1.7, PL + 2.18, PL + 2.62, 0.24)
		k.bar(Vector3(t, PL, 0), Vector3(t, PL + 2.16, 0), 0.088, IRON, MetroKit.METAL, 0.0, 12)
		k.turned(Vector3(t, PL, 0), Vector3.UP, [Vector2(0.17, 0.0), Vector2(0.17, 0.025), Vector2(0.09, 0.06)], IRON, MetroKit.METAL, 0.0, 14)
	var h := -18.0 if a > 0.0 else 18.0
	_board(_at(h), h, -2.5, 2.5, PL + 2.75, PL + 3.1, 0.05, 0.1)
	for m: float in [1.0, -1.0]:
		_badge(_at(h), Transform3D(Basis(Vector3(0, 0, -m), Vector3.UP, Vector3(m, 0, 0)), Vector3(h + m * 0.0555, PL + 2.93, 0)), 0.12, 0.3)
	var n := -26.0 if a > 0.0 else 26.0
	for m: float in [1.0, -1.0]:
		_screen(_at(n), n, m * 1.45, PL + 2.45, y, 0.0)
	# The gates on the bridge.
	var foot := _in(MetroNet.v3(station.ways[0].foot))
	_gates(_street, mouth, foot.z - 4.0, BRIDGE, 1.0, 0.0, [-1.6, -0.55, 0.55, 1.6], 0.10, 0.70)
