class_name MetroLift
extends Node3D
## An elevator of a metro station, between two floors. The map (tools/world/metro.mjs) has the shaft; here are its glass, the doors, the
## car and the buttons. Where the car is follows from one fact, "from this floor to that one, begun at this time of the day", which all
## players share (`Metro.lifts`, the table "metro.lifts"): so nothing has to be sent while it moves.
## What keeps people safe holds here whatever that fact says: the car only moves behind shut doors, a door only opens where the car
## stands, it does not shut on anybody, and nobody stays in the shaft without the car.
## In its own space the door is at Z 0 and whoever waits stands before it, at Z above 0; X is to their right, Y up from the lower floor.

const WIDE := 0.92                  # half the shaft; these are the map's measures too
const DEEP := 2.42
const DOOR := 0.46                  # half the door
const HIGH := 2.1
const IN := 0.685                   # inside, the car is 54 in wide and 80 in deep
const FRONT := -0.17
const BACK := -2.20
const TALL := 2.25

const SPEED := 1.2                  # m/s, and how it gets there
const PULL := 0.8
const SLIDE := 1.4                  # seconds for a door to open or shut
const HOLD := 9.0                   # how long it stands open
const LEAVE := 2.6                  # from the button in the car to the car moving: the doors shut meanwhile
const SEEN := 60.0

const STEEL := Color(0.235, 0.24, 0.245)   # brushed, and never quite clean
const BLUE := Color(0.012, 0.10, 0.42)

var metro: Metro
var station: MetroNet.Station
var id := ""
var rise := 4.0
var street := false
var y := 0.0                        # where the car is, over the lower floor
var open_ := 0.0                    # how far the doors are open
var car := StaticBody3D.new()
var names := PackedStringArray()
var _wish := -1                     # a floor somebody here has asked for while the car was busy
var _from_car := false
var _gates: Array[CollisionShape3D] = []   # what is solid of the doors: at each floor, and the car's own
var _leaves: Array[Node3D] = []     # [lower left, lower right, upper left, upper right, car left, car right]
var _lamps: Array = []              # [what lights up, the floor it asks for, whether it is in the car]
var _arrows: Array = []             # [up, down], for each floor and the car
var _signs: Array[Label3D] = []
var _looks: Array[MeshInstance3D] = []
var _view := Node3D.new()
var _cab := Node3D.new()
var _seat := Node3D.new()
var _bell: AudioStreamPlayer3D
var _said := -1.0
var _was_open := false
var _deep := -1.0
var _rope: MeshInstance3D
var _top := 0.0
static var _shapes := {}


static func make(m: Metro, s: MetroNet.Station, i: int) -> MetroLift:
	var l := MetroLift.new()
	var q: Dictionary = s.lifts[i]
	l.metro = m
	l.station = s
	l.id = "%s:%d" % [s.id, i]
	l.name = "Lift_%s_%d" % [s.id, i]
	l.rise = float(q.high) - float(q.low)
	l.street = q.street
	l.names = PackedStringArray(["Tickets", "Street"] if l.street else ["Trains", "Tickets"])
	var out := Vector3(q.f[0], 0, q.f[1]).normalized()
	l.transform = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(q.p[0], q.low, q.p[2]))
	return l


# ---------------------------------------------------------------- where it is by the clock

static func ride_time(height: float) -> float:
	return height / SPEED + SPEED / PULL


## How far it has come, `t` seconds after it has set off.
static func way(height: float, t: float) -> float:
	var all := ride_time(height)
	t = clampf(t, 0.0, all)
	var up := SPEED / PULL
	if t < up:
		return 0.5 * PULL * t * t
	if t > all - up:
		return height - 0.5 * PULL * (all - t) * (all - t)
	return SPEED * (t - up / 2.0)


## What a fact means at a time of the day: {y, open, busy, moving, at}. `fact` is [from, to, when, wait] or null, with 0 and 1 for the
## floors: at `when` the doors begin to shut, `wait` seconds later the car sets off. From a floor to itself is: open the doors.
static func plan(fact: Variant, now: float, height: float, rest: int, dead := false) -> Dictionary:
	if fact == null:
		return {"y": rest * height, "open": dead, "busy": false, "moving": false, "at": rest, "to": rest}
	var from := int(fact[0])
	var to := int(fact[1])
	var t := fposmod(now - float(fact[2]) + 43200.0, 86400.0) - 43200.0
	if t < -5.0:
		t = 40000.0                     # the clock has been set back, or it was yesterday
	var there := t - (0.0 if from == to else float(fact[3]) + ride_time(height))
	if there < 0.0:
		var gone := t - float(fact[3])
		var up := way(height, gone)
		return {"y": up if to > from else height - up, "open": false, "busy": true, "moving": gone >= 0.0, "at": from, "to": to}
	return {"y": to * height, "open": there < HOLD or dead, "busy": there < HOLD + SLIDE + 0.4, "moving": false, "at": to, "to": to}


## Whether another player's fact is one an elevator can have.
static func fits(k: Variant, v: Variant, net: MetroNet) -> bool:
	if not k is String or k.length() > 60 or not k.get_slice(":", 1).is_valid_int() or not net.stations.has(k.get_slice(":", 0)):
		return false
	var i := int(k.get_slice(":", 1))
	if i < 0 or i >= net.stations[k.get_slice(":", 0)].lifts.size():
		return false
	return v == null or v is Array and v.size() == 4 and Fit.whole(v[0], 0, 1) and Fit.whole(v[1], 0, 1) and Fit.num(v[2], 0.0, 86400.0) and Fit.num(v[3], 0.0, 10.0)


func now_() -> Dictionary:
	return plan(metro.lifts.get(id), metro.lift_clock, rise, 1 if street else 0, dead())


## Without power it still brings those in it to the floor it was going to, opens and stays there.
func dead() -> bool:
	return GameState.outages.any(func(o: Vector4) -> bool: return Vector2(global_position.x - o.x, global_position.z - o.y).length() < o.z)


# ---------------------------------------------------------------- the buttons

func _tell(from: int, to: int, wait: float, earlier := 0.0) -> void:
	metro.lifts[id] = [from, to, fposmod(metro.lift_clock - earlier, 86400.0), wait]


## Somebody here wants it at that floor: `inside` from the car, else from the landing.
func press(to: int, inside := false) -> void:
	_beep()
	if dead():
		GameState.toast.emit("The power is out. The doors stay open until it's back." if inside else "The power is out, and the elevator with it. Take the stairs.", "info")
		return
	var p := now_()
	if p.at == to and p.to == to:
		_tell(to, to, 0.0)              # it is here: open the doors, or keep them open
		_wish = -1
		return
	_wish = to
	_from_car = inside
	_grant(p)


## Sends it where somebody here has asked for as soon as it is free. Those in the car need not wait until the doors have been open long.
func _grant(p: Dictionary) -> void:
	if _wish < 0 or dead():
		_wish = -1
		return
	if p.to == _wish:
		if not p.moving and not p.busy or p.open:
			_wish = -1
		return
	if p.busy and not (_from_car and p.open) or p.moving:
		return
	_tell(p.at, _wish, LEAVE if open_ > 0.0 or p.open else 1.2)


## Keeps the doors open, or opens them again.
func hold() -> void:
	_beep()
	var p := now_()
	if p.moving or absf(y - p.at * rise) > 0.02:
		return
	if p.to != p.at:
		_wish = p.to
		_from_car = true
	_tell(p.at, p.at, 0.0)


# ---------------------------------------------------------------- every tick

func local(p: Vector3) -> Vector3:
	return global_transform.affine_inverse() * p


## Whether a place is in the car: between its walls and over its floor.
func aboard(p: Vector3) -> bool:
	var l := local(p)
	return absf(l.x) < IN + 0.05 and l.z > BACK - 0.05 and l.z < -0.10 and l.y > y - 0.35 and l.y < y + 2.0


## Whether anybody stands where the doors shut.
func _in_door(p: Vector3) -> bool:
	var l := local(p)
	return absf(l.x) < DOOR + 0.30 and l.z > -0.52 and l.z < 0.34 and l.y > y - 0.4 and l.y < y + 1.9


func _blocked() -> int:
	var g := metro.game
	if g == null:
		return 0
	var p := g.player
	if p and p.perch.is_empty() and (_in_door(p.global_position) or (p.bike or p.truck) and aboard(p.global_position)):
		return 2
	for m: Variant in Party.mates.values():
		if is_instance_valid(m) and _in_door(m.global_position):
			return 1
	for q in metro.life.people:
		if is_instance_valid(q.who) and _in_door(q.who.global_position):
			return 1
	return 0


## `jump` is set when the clock has been moved on: then the car is where it would be by now, and whoever is in it with it.
func tick(delta: float, jump := false) -> void:
	var p := now_()
	var was := y
	var goal: float = p.y
	if jump:
		y = goal
		open_ = 1.0 if p.open else 0.0
	elif open_ <= 0.0:
		y = move_toward(y, goal, delta * SPEED * 1.6)
	var here: bool = absf(y - goal) < 0.005 and not p.moving
	var want := 1.0 if p.open and here else 0.0
	var who := 0
	if want < open_ or open_ > 0.0:
		who = _blocked()
	if who > 0 and open_ > 0.0:
		if want == 0.0 and who == 2 and here:
			# The doors have felt them, and everybody's open again, for a moment.
			if p.to != p.at:
				_wish = p.to
				_from_car = true
			_tell(p.at, p.at, 0.0, HOLD - 3.0)
		want = 1.0
	open_ = move_toward(open_, want, delta / SLIDE)
	if y != was or jump:
		_carry(y - was)
		car.position.y = y
	_guard()
	# Only solid once nobody is near it any more.
	var solid := open_ < 0.2 and (who == 0 or open_ <= 0.0)
	var level := 0 if y < rise / 2.0 else 1
	for i in 2:
		_gates[i].disabled = not (solid or i != level)
	_gates[2].disabled = not solid
	if who == 0:
		_grant(p)
	_show(p, here, level)


## Whoever stands in it goes along.
func _carry(up: float) -> void:
	var p := metro.game.player if metro.game else null
	if p == null or up == 0.0 or not p.perch.is_empty():
		return
	var l := local(p.global_position)
	if absf(l.x) < IN + 0.05 and l.z > BACK - 0.05 and l.z < -0.10 and l.y > y - up - 0.35 and l.y < y - up + 2.0:
		p.global_position.y += up


## In the shaft without the car, as after a save or a jump from somewhere else: out to the nearer floor.
func _guard() -> void:
	var p := metro.game.player if metro.game else null
	if p == null or p.truck or not p.perch.is_empty():
		return
	var l := local(p.global_position)
	if absf(l.x) > WIDE or l.z > -0.12 or l.z < -DEEP or l.y < -0.6 or l.y > rise + 2.8 or aboard(p.global_position):
		return
	p.global_position = global_transform * Vector3(0, (0.0 if l.y < rise / 2.0 else rise) + 0.05, 0.9)
	p.velocity = Vector3.ZERO


# ---------------------------------------------------------------- what is solid

static func _box(body: StaticBody3D, lo: Vector3, hi: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = hi - lo
	cs.shape = b
	cs.position = (lo + hi) / 2.0
	body.add_child(cs)
	return cs


func _ready() -> void:
	y = now_().y
	for i in 2:
		var b := StaticBody3D.new()
		add_child(b)
		b.position.y = i * rise
		_gates.append(_box(b, Vector3(-DOOR - 0.02, 0, -0.10), Vector3(DOOR + 0.02, HIGH + 0.02, -0.04)))
	add_child(car)
	car.position.y = y
	_box(car, Vector3(-IN - 0.03, -0.12, BACK - 0.03), Vector3(IN + 0.03, 0.0, -0.10))
	_box(car, Vector3(-IN - 0.03, TALL, BACK - 0.03), Vector3(IN + 0.03, TALL + 0.1, -0.10))
	for m: float in [-1.0, 1.0]:
		_box(car, Vector3(minf(m * IN, m * (IN + 0.1)), 0, BACK - 0.03), Vector3(maxf(m * IN, m * (IN + 0.1)), TALL, -0.10))
		_box(car, Vector3(minf(m * DOOR, m * (IN + 0.1)), 0, FRONT), Vector3(maxf(m * DOOR, m * (IN + 0.1)), TALL, -0.10))
	_box(car, Vector3(-IN - 0.03, 0, BACK - 0.1), Vector3(IN + 0.03, TALL, BACK))
	_box(car, Vector3(-DOOR, HIGH, FRONT), Vector3(DOOR, TALL, -0.10))
	_gates.append(_box(car, Vector3(-DOOR, 0, FRONT + 0.02), Vector3(DOOR, HIGH, -0.11)))
	add_child(_view)
	car.add_child(_cab)
	car.add_child(_seat)
	_seat.position.y = -MetroCars.FLOOR      # where another player's place in it is counted from: see Metro.car_of
	_build()
	_bell = AudioStreamPlayer3D.new()
	_bell.max_distance = 25.0
	_bell.unit_size = 4.0
	car.add_child(_bell)
	_bell.position.y = 2.2
	tick(0.0, true)


## The car, for somebody else who rides in it.
func seat() -> Node3D:
	return _seat


# ---------------------------------------------------------------- what is seen

static func _shape(name_: String, fill: Callable, glass := false) -> ArrayMesh:
	if not _shapes.has(name_):
		var k := MetroKit.new()
		fill.call(k)
		_shapes[name_] = k.mesh(glass)
	return _shapes[name_]


func _mesh(parent: Node3D, m: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MetroKit.node(parent, m, at)
	mi.visibility_range_end = SEEN
	if not street:
		mi.set_instance_shader_parameter("below", 1.0)
		mi.layers = MetroSquares.LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_looks.append(mi)
	return mi


## A person in a wheelchair, white on blue: `on` has the middle of the plate, +X right and +Z to the reader.
static func symbol(k: MetroKit, on: Transform3D, size: float, lit := 0.4) -> void:
	var was := k.at
	k.at = was * on * Transform3D(Basis.from_scale(Vector3(size, size, 1.0)), Vector3.ZERO)
	var white := MetroDress.WHITE
	k.quad(Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0), BLUE, MetroKit.PAINT, lit, Vector3.BACK)
	k.disc(Vector3(-0.09, 0.33, 0.002), Vector3.BACK, 0.075, white, MetroKit.PAINT, lit, 14)
	var bar := func(a: Vector2, b: Vector2, w: float) -> void:
		var s := (b - a).normalized().orthogonal() * w / 2.0
		k.quad(Vector3(a.x - s.x, a.y - s.y, 0.002), Vector3(b.x - s.x, b.y - s.y, 0.002), Vector3(b.x + s.x, b.y + s.y, 0.002), Vector3(a.x + s.x, a.y + s.y, 0.002), white, MetroKit.PAINT, lit, Vector3.BACK)
	bar.call(Vector2(-0.08, 0.24), Vector2(-0.05, -0.08), 0.09)
	bar.call(Vector2(-0.07, 0.10), Vector2(0.14, 0.10), 0.06)
	bar.call(Vector2(-0.06, -0.05), Vector2(0.18, -0.05), 0.08)
	bar.call(Vector2(0.16, -0.03), Vector2(0.27, -0.30), 0.07)
	bar.call(Vector2(0.25, -0.30), Vector2(0.36, -0.26), 0.06)
	for i in 11:
		var a := deg_to_rad(125.0 + i * 20.0)
		var b := deg_to_rad(125.0 + (i + 1) * 20.0)
		bar.call(Vector2(-0.02, -0.14) + Vector2(cos(a), sin(a)) * 0.24, Vector2(-0.02, -0.14) + Vector2(cos(b), sin(b)) * 0.24, 0.055)
	k.at = was


static func _arrow(k: MetroKit, up: float) -> void:
	var c := Color(1.0, 0.55, 0.10)
	k.quad(Vector3(-0.032, -0.028 * up, 0), Vector3(0.032, -0.028 * up, 0), Vector3(0, 0.030 * up, 0), Vector3(0, 0.030 * up, 0), c, MetroKit.LAMP, 0.4, Vector3.BACK)


## The frame round a door, the plate with the button, the lamp over it, and the grooved sill.
static func _landing(k: MetroKit, l: float) -> void:
	var steel := STEEL
	for m: float in [1.0, -1.0]:
		k.soft(Vector3(minf(m * DOOR, m * (WIDE + 0.02)), 0.0, -0.005), Vector3(maxf(m * DOOR, m * (WIDE + 0.02)), 2.42, 0.035), steel * 0.95, MetroKit.METAL, l, 0.012, "df")
		k.box(Vector3(minf(m * DOOR, m * (DOOR + 0.012)), 0.0, -0.04), Vector3(maxf(m * DOOR, m * (DOOR + 0.012)), HIGH, 0.0), steel * 0.6, MetroKit.METAL, l * 0.7, "bdu")
	k.soft(Vector3(-DOOR, HIGH, -0.005), Vector3(DOOR, 2.42, 0.035), steel * 0.95, MetroKit.METAL, l, 0.012, "lrf")
	k.box(Vector3(-DOOR, -0.02, -0.10), Vector3(DOOR, 0.004, 0.0), steel * 0.7, MetroKit.METAL, l * 0.9, "d")
	k.level = MetroKit.NEAR
	for i in 4:
		k.quad(Vector3(-DOOR, 0.0045, -0.085 + i * 0.022), Vector3(DOOR, 0.0045, -0.085 + i * 0.022), Vector3(DOOR, 0.0045, -0.077 + i * 0.022), Vector3(-DOOR, 0.0045, -0.077 + i * 0.022), MetroDress.BLACK, MetroKit.PAINT, l * 0.2, Vector3.UP)
	k.level = MetroKit.ALL
	# Over the door a dark window for the floor and the arrows; beside it the button, at 42 inches.
	k.box(Vector3(-0.20, 2.17, 0.035), Vector3(0.20, 2.33, 0.041), MetroDress.BLACK, MetroKit.PAINT, l * 0.3, "f")
	k.soft(Vector3(0.62, 0.92, 0.033), Vector3(0.76, 1.22, 0.043), steel * 0.75, MetroKit.METAL, l, 0.004, "f")
	k.turned(Vector3(0.69, 1.067, 0.043), Vector3.BACK, [Vector2(0.030, 0.0), Vector2(0.030, 0.007), Vector2(0.024, 0.009)], MetroDress.IRON, MetroKit.METAL, l, 20)
	symbol(k, Transform3D(Basis.IDENTITY, Vector3(0.69, 1.55, 0.037)), 0.20, l)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0.69, 1.40, 0.038)), "ELEVATOR", 0.030, MetroDress.BLACK, l, 0.20)


static func _leaf(k: MetroKit, l: float) -> void:
	k.soft(Vector3(-0.2285, 0.008, -0.0175), Vector3(0.2285, HIGH + 0.03, 0.0175), STEEL * 1.12, MetroKit.METAL, l, 0.004)
	# A narrow window, so that one sees who is coming.
	for s: float in [1.0, -1.0]:
		k.quad(Vector3(-0.06, 1.05, s * 0.0185), Vector3(0.06, 1.05, s * 0.0185), Vector3(0.06, 1.75, s * 0.0185), Vector3(-0.06, 1.75, s * 0.0185), Color(0.05, 0.06, 0.065), MetroKit.PAINT, l * 0.9, Vector3(0, 0, s))


static func _inside(k: MetroKit, of: Color) -> void:
	var l := 0.55
	var steel := STEEL
	k.box(Vector3(-IN - 0.03, -0.10, BACK - 0.03), Vector3(IN + 0.03, 0.0, -0.11), Color(0.17, 0.17, 0.18), MetroKit.TERRAZZO, l * 0.75)
	k.box(Vector3(-IN - 0.03, TALL, BACK - 0.03), Vector3(IN + 0.03, TALL + 0.08, -0.11), steel * 0.8, MetroKit.PAINT, 0.6)
	# Walls of brushed steel over a colored foot, with a rail on three sides at 34 inches.
	for m: float in [1.0, -1.0]:
		k.box(Vector3(minf(m * IN, m * (IN + 0.03)), 0.0, BACK - 0.03), Vector3(maxf(m * IN, m * (IN + 0.03)), TALL, -0.11), steel, MetroKit.METAL, l * 0.9, "ud")
		k.quad(Vector3(m * (IN - 0.003), 0.10, BACK), Vector3(m * (IN - 0.003), 0.10, FRONT), Vector3(m * (IN - 0.003), 0.78, FRONT), Vector3(m * (IN - 0.003), 0.78, BACK), of * 0.42, MetroKit.PANEL, l * 0.8, Vector3(-m, 0, 0))
		k.pipe([Vector3(m * IN, 0.86, BACK + 0.12), Vector3(m * (IN - 0.055), 0.86, BACK + 0.12), Vector3(m * (IN - 0.055), 0.86, -0.92), Vector3(m * IN, 0.86, -0.92)], 0.019, steel * 1.1, MetroKit.METAL, l, 10)
		k.box(Vector3(minf(m * DOOR, m * (IN + 0.03)), 0.0, FRONT), Vector3(maxf(m * DOOR, m * (IN + 0.03)), TALL, FRONT + 0.045), steel * 0.9, MetroKit.METAL, l * 0.9, "ud")
	k.box(Vector3(-DOOR, HIGH, FRONT), Vector3(DOOR, TALL, FRONT + 0.045), steel * 0.9, MetroKit.METAL, l * 0.9, "u")
	k.box(Vector3(-IN, 0.0, BACK - 0.03), Vector3(IN, TALL, BACK), steel * 1.08, MetroKit.METAL, l * 0.9, "ud")
	k.quad(Vector3(-IN, 0.10, BACK + 0.003), Vector3(IN, 0.10, BACK + 0.003), Vector3(IN, 0.78, BACK + 0.003), Vector3(-IN, 0.78, BACK + 0.003), of * 0.42, MetroKit.PANEL, l * 0.8, Vector3.BACK)
	k.pipe([Vector3(-0.56, 0.86, BACK), Vector3(-0.56, 0.86, BACK + 0.055), Vector3(0.56, 0.86, BACK + 0.055), Vector3(0.56, 0.86, BACK)], 0.019, steel * 1.1, MetroKit.METAL, l, 10)
	# Two panels of light in the ceiling.
	for z: float in [-0.72, -1.62]:
		k.box(Vector3(-0.42, TALL - 0.02, z - 0.28), Vector3(0.42, TALL, z + 0.28), MetroDress.GLOW, MetroKit.LAMP, 0.55, "u")
		k.box(Vector3(-0.45, TALL - 0.012, z - 0.31), Vector3(0.45, TALL, z + 0.31), steel * 0.6, MetroKit.METAL, l, "u")
	# The panel with the buttons, on the right as one comes in. Turned so that +Z looks across the car.
	var was := k.at
	k.at = was * _panel()
	k.soft(Vector3(-0.15, -0.36, 0.0), Vector3(0.15, 0.40, 0.014), steel * 0.7, MetroKit.METAL, l, 0.005, "f")
	k.box(Vector3(-0.10, 0.22, 0.014), Vector3(0.10, 0.34, 0.017), MetroDress.BLACK, MetroKit.PAINT, 0.2, "f")
	for q: Array in BUTTONS:
		var p := Vector3(-0.075, q[0], 0.014)
		k.turned(p, Vector3.BACK, [Vector2(0.024, 0.0), Vector2(0.024, 0.007), Vector2(0.018, 0.009)], MetroDress.IRON if q[1] >= 0 else Color(0.03, 0.22, 0.07), MetroKit.METAL, l, 18)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0.045, BUTTONS[2][0], 0.0155)), "OPEN DOORS", 0.016, MetroDress.BLACK, l, 0.15)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0, -0.29, 0.0155)), "Hold on to the rail", 0.014, MetroDress.BLACK, l, 0.24)
	k.at = was
	# What hangs over it: a yoke, and the shoes on the rails.
	k.box(Vector3(-IN - 0.03, TALL + 0.08, -1.28), Vector3(IN + 0.03, TALL + 0.20, -1.12), MetroDress.IRON, MetroKit.PAINT, 0.3)


const BUTTONS := [[0.10, 1], [0.0, 0], [-0.13, -1]]     # height on the panel, and the floor each is for; -1 opens the doors


## Where the panel in the car is: its middle at 44 inches.
static func _panel() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(IN, 1.12, -0.52))


func _build() -> void:
	var l := 0.0 if street else 0.45
	var of := Color(str(metro.net.lines[station.line].color)).srgb_to_linear()
	var tops := [3.65, 2.9] if not street else [2.45, 2.95]
	for i in 2:
		var lit := 0.42 if street and i == 0 else l
		_mesh(_view, _shape("landing%.2f" % lit, _landing.bind(lit)), Vector3(0, i * rise, 0))
		for m: float in [-1.0, 1.0]:
			_leaves.append(_mesh(_view, _shape("leaf%.2f" % lit, _leaf.bind(lit)), Vector3(m * 0.23, i * rise, -0.07)))
		if not (street and i == 0):
			var high: float = tops[i]
			_mesh(_view, _shape("glass%.2f" % high, func(k: MetroKit) -> void:
				for m: float in [1.0, -1.0]:
					k.quad(Vector3(m * (WIDE - 0.02), 0.1, -0.04), Vector3(m * (WIDE - 0.02), 0.1, -DEEP + 0.05), Vector3(m * (WIDE - 0.02), high, -DEEP + 0.05), Vector3(m * (WIDE - 0.02), high, -0.04), Color.WHITE)
				k.quad(Vector3(-WIDE + 0.05, 0.1, -DEEP + 0.02), Vector3(WIDE - 0.05, 0.1, -DEEP + 0.02), Vector3(WIDE - 0.05, high, -DEEP + 0.02), Vector3(-WIDE + 0.05, high, -DEEP + 0.02), Color.WHITE), true), Vector3(0, i * rise, 0))
		_told(_view, Vector3(0, i * rise + 2.25, 0.043), i, 0.0)
		var b := Usable.make(_view, Vector3(0.69, i * rise + 1.08, 0.06), Vector3(0.20, 0.36, 0.08), "Elevator", press.bind(i), "Call it to this floor")
		b.reach = 2.2
		_glow(_view, Transform3D(Basis.IDENTITY, Vector3(0.69, i * rise + 1.067, 0.053)), 0.024, i, false)
	# Rails for the car, up both sides of the shaft.
	var rail := _mesh(_view, _shape("rails", func(k: MetroKit) -> void:
		for m: float in [1.0, -1.0]:
			k.box(Vector3(minf(m * 0.76, m * 0.83), 0.0, -1.205), Vector3(maxf(m * 0.76, m * 0.83), 1.0, -1.195), STEEL * 0.7, MetroKit.METAL, 0.2, "ud")
			k.box(Vector3(minf(m * 0.83, m * 0.84), 0.0, -1.24), Vector3(maxf(m * 0.83, m * 0.84), 1.0, -1.16), STEEL * 0.6, MetroKit.METAL, 0.2, "ud")), Vector3(0, -0.3, 0))
	rail.scale.y = rise + tops[1] + 0.25
	_rope = _mesh(_view, _shape("rope", func(k: MetroKit) -> void:
		for x: float in [-0.06, 0.0, 0.06]:
			k.bar(Vector3(x, 0, -1.2), Vector3(x, 1, -1.2), 0.007, MetroDress.IRON, MetroKit.METAL, 0.15, 5)))
	_top = rise + tops[1]
	_mesh(_cab, _shape("car%s" % of, _inside.bind(of)))
	for m: float in [-1.0, 1.0]:
		_leaves.append(_mesh(_cab, _shape("leaf0.55", _leaf.bind(0.55)), Vector3(m * 0.23, 0, -0.125)))
	var panel := Node3D.new()
	panel.transform = _panel()
	_cab.add_child(panel)
	_told(panel, Vector3(0, 0.28, 0.019), 2, 0.7)
	for q: Array in BUTTONS:
		var to: int = q[1]
		var u := Usable.make(panel, Vector3(0.0, q[0], 0.03), Vector3(0.28, 0.085, 0.06), names[to] if to >= 0 else "Doors", press.bind(to, true) if to >= 0 else hold, "Go to this floor" if to >= 0 else "Open them, or keep them open")
		u.reach = 1.9
		if to >= 0:
			MetroKit.words(panel, names[to], Vector3(0.045, q[0], 0.017), 0.024, Color(0.05, 0.05, 0.06))
			_glow(panel, Transform3D(Basis.IDENTITY, Vector3(-0.075, q[0], 0.0235)), 0.018, to, true)
	if street:
		_out_there()


## Over the roof on the street, a sign to be found by, to both sides and to the front; and in the hall a plate at the passage to it.
func _out_there() -> void:
	var m := _mesh(_view, _shape("roof", func(k: MetroKit) -> void:
		for q: Array in [[0.0, Vector3(0, 0, 1.03)], [PI / 2.0, Vector3(1.07, 0, -0.6)], [-PI / 2.0, Vector3(-1.07, 0, -0.6)]]:
			var on := Transform3D(Basis(Vector3.UP, q[0]), q[1] + Vector3(0, 3.36, 0))
			var was := k.at
			k.at = on
			k.soft(Vector3(-0.62, -0.26, -0.05), Vector3(0.62, 0.26, 0.0), BLUE, MetroKit.PAINT, 0.12, 0.01)
			symbol(k, Transform3D(Basis.IDENTITY, Vector3(-0.36, 0, 0.002)), 0.42, 0.35)
			k.text(Transform3D(Basis.IDENTITY, Vector3(0.22, 0.03, 0.003)), "METRO", 0.13, MetroDress.WHITE, 0.4, 0.66)
			k.text(Transform3D(Basis.IDENTITY, Vector3(0.22, -0.12, 0.003)), "ELEVATOR", 0.075, MetroDress.WHITE, 0.4, 0.66)
			k.at = was), Vector3(0, rise, 0))
	m.visibility_range_end = 140.0
	for w: Dictionary in station.ways:
		var hall := MetroNet.v3(w.hall)
		var to := station.to_local(global_position)
		var h := station.to_local(hall)
		if signf(h.z) != signf(to.z):
			continue
		# Beside the mouth of the passage, on the wall of the hall, for whoever comes from the trains.
		var side := signf(h.z)
		var n := Node3D.new()
		add_child(n)
		var along := h.x + 2.75 * (signf(to.x - h.x) if to.x != h.x else 1.0)
		for q: Dictionary in station.lifts:
			var o := station.to_local(Vector3(q.p[0], 0, q.p[2]) - Vector3(q.f[0], 0, q.f[1]) * DEEP / 2.0)
			if not q.street and signf(o.z) == signf(h.z) and absf(o.z) > 3.0 and absf(o.x - along) < 1.9:
				along = 2.0 * h.x - along          # another elevator stands before the wall there
		n.global_position = station.place(along, 5.3 + 2.2, side * ((7.5 if station.kind == "island" else 7.2) - 0.045))
		n.global_basis = Basis.looking_at(station.r * side, Vector3.UP)
		var left := signf(n.to_local(hall).x)
		var mi := MetroKit.node(n, _shape("way%d" % int(left), func(k: MetroKit) -> void:
			k.soft(Vector3(-0.34, -0.30, -0.02), Vector3(0.34, 0.30, 0.0), BLUE, MetroKit.PAINT, 0.45, 0.008, "f")
			symbol(k, Transform3D(Basis.IDENTITY, Vector3(-0.12 * left, 0.08, 0.002)), 0.36, 0.5)
			k.text(Transform3D(Basis.IDENTITY, Vector3(0, -0.17, 0.003)), "ELEVATOR", 0.062, MetroDress.WHITE, 0.55, 0.6)
			k.text(Transform3D(Basis.IDENTITY, Vector3(0, -0.245, 0.003)), "to the street", 0.042, MetroDress.WHITE, 0.5, 0.6)
			var x := 0.21 * left
			k.quad(Vector3(x - 0.05 * left, 0.02, 0.003), Vector3(x + 0.06 * left, 0.08, 0.003), Vector3(x + 0.06 * left, 0.08, 0.003), Vector3(x - 0.05 * left, 0.14, 0.003), MetroDress.WHITE, MetroKit.PAINT, 0.5, Vector3.BACK)))
		mi.set_instance_shader_parameter("below", 1.0)
		mi.layers = MetroSquares.LAYER
		mi.visibility_range_end = SEEN
		_looks.append(mi)
		mi.set_meta("below", true)


## The window that tells the floor, with an arrow up and one down.
func _told(parent: Node3D, at: Vector3, _which: int, size: float) -> void:
	var s := 1.0 if size == 0.0 else size
	var t := MetroKit.words(parent, "", at + Vector3(0.028 * s, 0, 0), (0.055 if s == 1.0 else 0.044) * s, Color(1.0, 0.62, 0.18))
	t.visibility_range_end = 18.0
	_signs.append(t)
	var two := []
	for up: float in [1.0, -1.0]:
		var mi := _mesh(parent, _shape("arrow%d" % int(up), _arrow.bind(up)), at + Vector3(-0.145 * s, 0, 0))
		mi.scale = Vector3.ONE * s
		two.append(mi)
	_arrows.append(two)


func _glow(parent: Node3D, on: Transform3D, r: float, to: int, inside: bool) -> void:
	var mi := _mesh(parent, _shape("glow%.3f" % r, func(k: MetroKit) -> void: k.disc(Vector3.ZERO, Vector3.BACK, r, Color(1.0, 0.70, 0.28), MetroKit.LAMP, 0.35, 18)))
	mi.transform = on
	_lamps.append([mi, to, inside])


func _show(p: Dictionary, here: bool, level: int) -> void:
	var slide := smoothstep(0.0, 1.0, open_) * 0.455
	for i in 6:
		var m := -1.0 if i % 2 == 0 else 1.0
		_leaves[i].position.x = m * (0.23 + (slide if i >= 4 or i / 2 == level else 0.0))
	_rope.position.y = y + TALL + 0.2
	_rope.scale.y = maxf(0.01, _top - y - TALL - 0.2)
	var dark: bool = dead()
	var word := "" if dark and not p.moving else names[level]
	for t in _signs:
		if t.text != word:
			t.text = word
	for two: Array in _arrows:
		two[0].visible = p.busy and p.to > p.at and not here or p.moving and p.to > p.at
		two[1].visible = p.busy and p.to < p.at and not here or p.moving and p.to < p.at
	for q: Array in _lamps:
		q[0].visible = _wish == q[1] and _from_car == q[2] or p.busy and p.to != p.at and p.to == q[1]
	# One stroke going up, two going down.
	if open_ > 0.0 and not _was_open and _said >= 0.0:
		_ring(y >= _said)
	if open_ <= 0.0 and p.moving:
		_said = p.at * rise
	elif _said < 0.0:
		_said = y
	_was_open = open_ > 0.0
	if street:
		# The deeper, the less of the day reaches it.
		var deep := clampf((rise - y - 0.4) / 2.5, 0.0, 1.0)
		if deep == _deep:
			return
		_deep = deep
		for n: Node in _cab.get_children():
			if n is MeshInstance3D:
				n.set_instance_shader_parameter("below", deep)


## What lies under the ground is only drawn where it can be seen.
func show_(under: bool) -> void:
	for mi in _looks:
		if mi.has_meta("below"):
			mi.visible = under
	if not street:
		_view.visible = under
		_cab.visible = under


func _ring(up: bool) -> void:
	_bell.stream = Sounds.small("chime" if up else "chimes")
	_bell.volume_db = -8.0
	_bell.play()


func _beep() -> void:
	_bell.stream = Sounds.small("click")
	_bell.volume_db = -6.0
	_bell.play()
