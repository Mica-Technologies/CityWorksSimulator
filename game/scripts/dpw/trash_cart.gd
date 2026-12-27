class_name TrashCart
extends RigidBody3D
## A wheeled cart: taken by its handle and rolled, its lid opened, hooked on a tipper or gripped by an arm, or emptied by
## hand. -Z is its front, toward the street; the handle and the wheels are at +Z.

const KINDS := {"96": {"name": "96-gallon cart", "w": 0.34, "d": 0.40, "h": 1.06, "kg": 20.0, "m3": 0.36}, "64": {"name": "64-gallon cart", "w": 0.30, "d": 0.34, "h": 0.96, "kg": 15.0, "m3": 0.24}}

var kind := "96"
var stream := "trash"               # or "recycling" or "green", for yard waste
var things: Array = []              # [kind, kg] of what is in it
var stop: Dictionary = {}
var number := 0
var lid := Node3D.new()
var lid_at := 0.0                   # 0 shut, 1 hanging right back
var lid_want := 0.0
var overfull := false
var tagged := false
var empty := false
var hung := false                   # on a tipper, an arm: something else moves it
var _heap: MeshInstance3D
var _pile: TrashPile
var _left := 0                       # steps until what is in it has come to rest
var _roll := AudioStreamPlayer3D.new()
var _hit := AudioStreamPlayer3D.new()
var _tag: Node3D
static var _made := {}


static func make(kind_: String, stream_: String, things_: Array, number_ := 0) -> TrashCart:
	var c := TrashCart.new()
	c.kind = kind_
	c.stream = stream_
	c.things = things_
	c.number = number_
	var v := 0.0
	for t: Array in things_:
		v += volume(t[0])
	c.overfull = v > float(KINDS[kind_].m3) * 1.12
	return c


static func volume(k: String) -> float:
	var s: Vector3 = TrashItem.KINDS[k].size
	return s.x * s.y * s.z * 0.62


func _ready() -> void:
	add_to_group("carts")
	var d: Dictionary = KINDS[kind]
	collision_layer = Usable.LAYER
	collision_mask = 1 | 2 | 4 | Usable.LAYER
	mass = weight()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, float(d.h) * 0.42, 0.04)
	angular_damp = 1.5
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(float(d.w) * 1.85, float(d.h), float(d.d) * 1.85)
	cs.shape = b
	cs.position.y = float(d.h) / 2.0
	add_child(cs)
	var col := {"trash": "#24432f:0.55:0:0.8", "recycling": "#1e4a86:0.55:0:0.8", "green": "#2f6b35:0.55:0:0.8"}[stream] as String
	# With a third cart for yard waste, green is that one's and the trash goes in a gray one.
	var three: bool = stream == "trash" and (Maps.here().get("trash", {}).get("carts", []) as Array).has("green")
	if three:
		col = "#34373a:0.55:0:0.8"
	var key := kind + stream + ("3" if three else "")
	if not _made.has(key):
		_made[key] = _build(d, col)
	var mi := MeshInstance3D.new()
	mi.mesh = _made[key][0]
	add_child(mi)
	mi.set_instance_shader_parameter("dirt", 0.35 + 0.3 * absf(sin(number * 1.7)))
	lid.position = Vector3(0, float(d.h) + 0.005, float(d.d) + 0.015)
	add_child(lid)
	var lm := MeshInstance3D.new()
	lm.mesh = _made[key][1]
	lid.add_child(lm)
	lm.set_instance_shader_parameter("dirt", 0.4)
	var l := Label3D.new()
	l.text = "%04d" % (number % 10000)
	l.font_size = 48
	l.pixel_size = 0.0014
	l.modulate = Color(0.85, 0.85, 0.82)
	l.outline_size = 0
	l.position = Vector3(0, float(d.h) * 0.60, -float(d.d) * 0.955)
	l.rotation = Vector3(deg_to_rad(4.0), PI, 0)
	l.visibility_range_end = 25.0
	add_child(l)
	if overfull:
		lid_at = 0.22
		lid_want = 0.22
	if overfull:
		_fill()
	_pose_lid()
	for a: AudioStreamPlayer3D in [_roll, _hit]:
		a.unit_size = 3.0
		a.max_distance = 45.0
		add_child(a)
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(func(_b: Node) -> void:
		if linear_velocity.length() > 1.0 and not freeze:
			_hit.stream = TrashSounds.drop("plastic")
			_hit.volume_db = -4.0
			_hit.play())
	if tagged:
		tag()


static func _loft(s: Solid, rings: Array, what: String, inside := false) -> void:
	s.use(what)
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in a.size():
			var m: int = (k + 1) % a.size()
			var o0 := Vector3((a[k] as Vector3).x, 0, (a[k] as Vector3).z).normalized() * (-1.0 if inside else 1.0)
			var e := ((a[m] as Vector3) - (a[k] as Vector3)).cross((b[k] as Vector3) - (a[k] as Vector3)).normalized()
			if e.dot(o0) < 0.0:
				e = -e
			s.quad(a[k], a[m], b[m], b[k], e)


static func _ring(w: float, d: float, y: float, r: float) -> Array:
	return Array(Solid.rounded(w, -d, d, r, 0.0, 4)).map(func(p: Vector2) -> Vector3: return Vector3(p.x, y, p.y))


static func _build(d: Dictionary, col: String) -> Array:
	var s := Solid.new()
	var w: float = d.w
	var dd: float = d.d
	var h: float = d.h
	var low := 0.78
	_loft(s, [_ring(w * low, dd * low, 0.06, 0.05), _ring(w * low + 0.01, dd * low + 0.01, 0.10, 0.05), _ring(w * 0.96, dd * 0.96, h - 0.09, 0.055), _ring(w * 0.96 + 0.018, dd * 0.96 + 0.018, h - 0.085, 0.06), _ring(w * 0.96 + 0.022, dd * 0.96 + 0.022, h - 0.02, 0.06), _ring(w * 0.97, dd * 0.97, h, 0.055), _ring(w * 0.92, dd * 0.92, h, 0.05)], col)
	_loft(s, [_ring(w * 0.92, dd * 0.92, h, 0.05), _ring(w * low - 0.015, dd * low - 0.015, 0.09, 0.04)], col, true)
	s.box(Vector3(0, 0.075, 0), Vector3(w * low - 0.01, 0.015, dd * low - 0.01), col, 0.01)
	# Ribs pressed into the front and sides, the bar a tipper catches, and where a gripper's belts go.
	for x: float in [-0.5, 0.0, 0.5]:
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.075), Vector3(x * w, h * 0.33, -dd * 0.86)), Vector3(0.012, h * 0.17, 0.010), col, 0.006)
	s.rod(Vector3(-w * 0.55, h * 0.72, -dd * 0.93), Vector3(w * 0.55, h * 0.72, -dd * 0.93), 0.014, "steel", 10)
	for x: float in [-0.62, 0.62]:
		s.box(Vector3(x * w, h * 0.72, -dd * 0.90), Vector3(0.018, 0.045, 0.035), col, 0.008)
	# Handle.
	s.tube([Vector3(-w * 0.80, h - 0.05, dd * 0.94), Vector3(-w * 0.80, h - 0.015, dd + 0.075), Vector3(w * 0.80, h - 0.015, dd + 0.075), Vector3(w * 0.80, h - 0.05, dd * 0.94)], 0.015, col, 10)
	# Wheels at the back, in their hollows.
	s.rod(Vector3(-w * 0.98, 0.125, dd * 0.80), Vector3(w * 0.98, 0.125, dd * 0.80), 0.010, "steel", 8)
	for e: float in [-1.0, 1.0]:
		var line := [Vector2(0.03, -0.028), Vector2(0.095, -0.028), Vector2(0.122, -0.022), Vector2(0.125, 0.0), Vector2(0.122, 0.022), Vector2(0.095, 0.028), Vector2(0.03, 0.028), Vector2(0.0, 0.028)]
		s.turned(Vector3(e * (w * 0.90), 0.125, dd * 0.80), Vector3.RIGHT * e, line, "rubber", 22)
		for i in 5:
			var a := TAU * i / 5.0
			s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(e * (w * 0.90 + 0.030), 0.125 + cos(a) * 0.055, dd * 0.80 + sin(a) * 0.055)), Vector3(0.003, 0.032, 0.009), "grey", 0.002)
	var l := Solid.new()
	# The lid about its hinge, reaching forward: a shallow dome with a lip.
	var arch := func(p: Vector3) -> Vector3:
		var q := Vector2(p.x / w, (p.z + dd) / dd)
		return p + Vector3(0, 0.035 * clampf(1.0 - q.length_squared() * 0.9, 0.0, 1.0), 0)
	l.box(Vector3(0, 0.022, -dd - 0.015), Vector3(w * 1.015, 0.016, dd * 1.03), col, 0.014, 6, arch)
	for x: float in [-0.45, 0.45]:
		l.box(Vector3(x * w, 0.058, -dd), Vector3(0.012, 0.010, dd * 0.62), col, 0.006, 3)
	for x: float in [-0.55, 0.55]:
		l.box(Vector3(x * w, 0.008, 0.006), Vector3(0.045, 0.020, 0.022), col, 0.010)
	l.box(Vector3(0, 0.012, -dd * 2.03), Vector3(w * 0.4, 0.010, 0.022), col, 0.008)
	return [s.mesh(), l.mesh()]


func weight() -> float:
	var k: float = KINDS[kind].kg
	for t: Array in things:
		k += float(t[1])
	return k


## The things on top of what is in it, piled as they were thrown in. Made when somebody opens it or lifts it, or when
## the lid does not close over them.
func _fill() -> void:
	if _pile:
		for q in _pile.bodies:
			if is_instance_valid(q.node):
				q.node.queue_free()
		_pile = null
	if _heap:
		_heap.queue_free()
		_heap = null
	if things.is_empty():
		return
	var d: Dictionary = KINDS[kind]
	_pile = TrashPile.box(float(d.w) * 0.86, float(d.d) * 0.86, 0.11)
	var top := things.slice(maxi(0, things.size() - 5))
	_pile.stow(self, top, number)
	for q in _pile.bodies:
		q.node.visible = false
	_left = 130


func _settle() -> void:
	for i in mini(_left, 18):
		_pile.step(1.0 / 40.0)
	_left -= 18
	if _left > 0:
		return
	_left = 0
	var d: Dictionary = KINDS[kind]
	# Only the upper ones are there: they lie on those that nobody sees. And they never stand out of a closed lid.
	var dy := float(d.h) + (0.16 if overfull else -0.07) - _pile.top()
	if things.size() <= _pile.bodies.size():
		dy = minf(dy, 0.0)
	var y := INF
	for q in _pile.bodies:
		q.p.y += dy
		var low := q.p.y - q.reach(Vector3.UP)
		q.node.visible = low > 0.05
		_pile.show(q)
		if q.node.visible:
			y = minf(y, low)
	if y < INF and y > 0.2:
		var s := Solid.new()
		var fit := lerpf(0.78, 0.92, minf(1.0, y / float(d.h))) - 0.05
		s.box(Vector3(0, y + 0.06, 0), Vector3(float(d.w) * fit, 0.03, float(d.d) * fit), "#0b0b0c:0.9", 0.02)
		_heap = s.node(self, 0.2)


func _pose_lid() -> void:
	lid.rotation.x = lid_at * deg_to_rad(262.0)


func _process(delta: float) -> void:
	if _left > 0 and _pile:
		_settle()
	if not is_equal_approx(lid_at, lid_want):
		var was := lid_at
		lid_at = move_toward(lid_at, lid_want, delta * 1.9)
		_pose_lid()
		if lid_at == lid_want and was != lid_at:
			_hit.stream = TrashSounds.drop("plastic")
			_hit.volume_db = -8.0
			_hit.play()


func words() -> String:
	return {"recycling": "Recycling cart", "green": "Yard waste cart"}.get(stream, "Trash cart") + " %04d" % number


func interaction_text() -> String:
	if tagged:
		return words() + ", tagged: not taken"
	return "[E] Take the handle: %s%s" % [words(), ", empty" if empty else ", %.0f lb" % (weight() * TransferStation.LB)]


func interact(p: Player) -> void:
	TrashHands.of(p).take_cart(self)


func open(on: bool) -> void:
	if on and _pile == null:
		_fill()
	lid_want = 1.0 if on else (0.22 if overfull and not things.is_empty() else 0.0)


## What is in it that should not be: the kind, or nothing.
func wrong() -> String:
	for t: Array in things:
		var d: Dictionary = TrashItem.KINDS[t[0]]
		if d.has("no"):
			return t[0]
		if stream == "recycling" and d.get("stream", "") != "recycling" or stream == "green" and not d.has("green"):
			return t[0]
	return ""


func tag() -> void:
	tagged = true
	if _tag == null:
		_tag = TrashItem.tag_node()
		_tag.position = Vector3(0.06, float(KINDS[kind].h) - 0.02, float(KINDS[kind].d) + 0.10)
		_tag.rotation.y = PI
		add_child(_tag)


## Empties it bit by bit: what was in it, the uppermost first, each with what is seen of it, for whoever lets it fall.
func let_go() -> Array:
	var seen := _pile.bodies.map(func(q: TrashPile.Body) -> Node3D: return q.node) if _pile else []
	_pile = null
	_left = 0
	var out := []
	for t in pour():
		out.append([t, null])
	for i in mini(seen.size(), out.size()):
		out[out.size() - 1 - i][1] = seen[seen.size() - 1 - i]
	out.reverse()
	return out


## Empties it: what was in it comes back as a list.
func pour() -> Array:
	var out := things
	things = []
	empty = true
	overfull = false
	_fill()
	mass = weight()
	return out


## The mouth, while it hangs upside down.
func mouth() -> Vector3:
	return global_transform * Vector3(0, float(KINDS[kind].h), 0)


func hang(on: bool) -> void:
	if on and _pile == null:
		_fill()
	hung = on
	freeze = on
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	collision_layer = 0 if on else Usable.LAYER
	collision_mask = 0 if on else (1 | 2 | 4 | Usable.LAYER)


func rolling(v: float) -> void:
	if v > 0.15:
		if not _roll.playing:
			_roll.stream = TrashSounds.roll()
			_roll.play()
		_roll.volume_db = lerpf(-24.0, -6.0, clampf(v / 2.5, 0.0, 1.0))
		_roll.pitch_scale = 0.8 + 0.25 * v
	elif _roll.playing:
		_roll.stop()
