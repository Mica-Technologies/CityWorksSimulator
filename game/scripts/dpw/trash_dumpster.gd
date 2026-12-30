class_name TrashDumpster
extends StaticBody3D
## A steel dumpster for a front loader: pockets down its sides for the forks, plastic lids, castors. -Z is the side the
## truck comes from; the pockets run along Z.

const YARDS := {4: [1.83, 1.25, 1.25], 6: [1.83, 1.55, 1.45], 8: [1.83, 1.75, 1.75]}   # wide, deep, high
const FULL := 10                     # so many things and its lids no longer shut
const PAINT := ["#2a5a3c:0.5:0:1.0", "#27496e:0.5:0:1.0", "#5c3a22:0.55:0:1.0"]

var yards := 4
var things: Array = []
var stop: Dictionary = {}
var number := 0
var ridden := false
var locked := false                  # a gate or a car in the way is told of by the route
var _lids: Array[Node3D] = []
var _pile: TrashPile
var _rest: Array = []                # what is left in it after a part has slid out, as let_go() gives it
var _hold := Transform3D.IDENTITY


static func make(yards_: int, things_: Array, number_ := 0) -> TrashDumpster:
	var d := TrashDumpster.new()
	d.yards = yards_
	d.things = things_
	d.number = number_
	return d


func _ready() -> void:
	add_to_group("dumpsters")
	collision_layer = Usable.LAYER | 2
	collision_mask = 0
	var q: Array = YARDS[yards]
	var w: float = q[0] / 2.0
	var d: float = q[1] / 2.0
	var h: float = q[2]
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(w * 2.0 - 0.02, h, d * 2.0)
	cs.shape = b
	cs.position.y = h / 2.0 + 0.12
	add_child(cs)
	var y := 0.14
	var body := MeshInstance3D.new()
	body.mesh = TrashCloseup.mesh("dumpster:%d:%d" % [yards, number % 3])
	add_child(body)
	body.set_instance_shader_parameter("dirt", 0.62)
	var m := MeshInstance3D.new()
	m.name = "Heap"
	# With its lids shut nobody sees what is in it; a full one holds them open.
	if things.size() >= FULL:
		m.mesh = TrashFx.heap(0.5 * w * d * 4.0 * 0.7, number, d / w)
		var box := m.mesh.get_aabb()
		m.position.y = y + h * 0.55
		m.scale = Vector3((w - 0.04) * 2.0 / box.size.x, h * 0.42 / box.size.y, (d - 0.04) * 2.0 / box.size.z)
		add_child(m)
	else:
		m.free()
	for e: float in [-1.0, 1.0]:
		var n := Node3D.new()
		n.position = Vector3(e * w / 2.0, y + h + 0.03, d)
		n.rotation.x = _shut()
		add_child(n)
		var l := MeshInstance3D.new()
		l.mesh = TrashCloseup.mesh("dumplid:%d" % yards)
		n.add_child(l)
		l.set_instance_shader_parameter("dirt", 0.55)
		_lids.append(n)


## How its lids stand while nobody tips it.
func _shut() -> float:
	return 0.16 if things.size() >= FULL else 0.0


func weight() -> float:
	var k := 90.0 + yards * 32.0
	for t: Array in things:
		k += float(t[1])
	return k


func interaction_text() -> String:
	return "%d-yard dumpster, %s" % [yards, "empty" if things.is_empty() else "%s lb" % Hud.money(weight() * TransferStation.LB)]


## Whether forks at `t` are in its pockets.
func fits(t: Transform3D) -> bool:
	if ridden:
		return false
	var at := global_transform.affine_inverse() * t
	var d: float = float(YARDS[yards][1]) / 2.0
	return absf(at.origin.x) < 0.16 and at.origin.z > -d - 0.55 and at.origin.z < -d + 0.25 and absf(at.origin.y - 0.69) < 0.20 and at.basis.z.z < -0.985


func taken(t: TrashTruck) -> void:
	ridden = true
	_hold = t.rig.forks.global_transform.affine_inverse() * global_transform
	collision_layer = 0
	_stow()


## What is in it, for when the lids fall open: laid in while it is lifted and nobody can look inside.
func _stow() -> void:
	if things.is_empty() or _pile:
		return
	var q: Array = YARDS[yards]
	if has_node("Heap"):
		get_node("Heap").queue_free()
	_pile = TrashPile.box(float(q[0]) / 2.0 - 0.05, float(q[1]) / 2.0 - 0.05, 0.14 + float(q[2]) * (0.04 if things.size() < 12 else 0.24))
	_pile.stow(self, things.slice(maxi(0, things.size() - [6, 9, 13, 16][TrashCrush.level()])), number)
	if things.size() >= 12:
		var s := Solid.new()
		var y := 0.14 + float(q[2]) * 0.24
		s.span(Vector3(-float(q[0]) / 2.0 + 0.03, y - 0.06, -float(q[1]) / 2.0 + 0.03), Vector3(float(q[0]) / 2.0 - 0.03, y, float(q[1]) / 2.0 - 0.03), "#0b0b0c:0.9", 0.0)
		s.node(self, 0.0).name = "Under"


func ride(t: Transform3D) -> void:
	global_transform = t * _hold
	if _pile and _pile.awake and global_basis.y.y > 0.5:
		for i in 2:
			_pile.step(1.0 / 60.0)
	var over := global_basis.y.y
	for n in _lids:
		n.rotation.x = clampf(remap(over, 0.2, -0.6, _shut(), 2.2), _shut(), 2.2)


func set_down() -> void:
	ridden = false
	collision_layer = Usable.LAYER | 2
	for n in _lids:
		n.rotation.x = _shut()
	# What is still in it is laid in anew when it is lifted again.
	for e: Array in _rest:
		if is_instance_valid(e[1]):
			e[1].queue_free()
	_rest = []


## How much room things take up as they lie: the boxes round them, cubic metres.
static func bulk(kind: String) -> float:
	var z: Vector3 = TrashItem.KINDS[kind].size
	return z.x * z.y * z.z


## Empties it bit by bit: see TrashCart.let_go(). Once `most` cubic metres are out, but for one thing at least, the
## others stay where they are.
func let_go(most := INF) -> Array:
	var out := _rest if not _rest.is_empty() else _all()
	_rest = []
	var sum := 0.0
	for i in out.size():
		sum += bulk(out[i][0][0])
		if i > 0 and sum > most:
			_rest = out.slice(i)
			out = out.slice(0, i)
			break
	things = _rest.map(func(e: Array) -> Array: return e[0])
	things.reverse()
	return out


func _all() -> Array:
	if _pile:
		# What does not go under the lids is one of those that nobody sees.
		for q in _pile.bodies:
			if q.p.y + q.reach(Vector3.UP) > 0.14 + float(YARDS[yards][2]):
				q.node.visible = false
	var seen := _pile.bodies.map(func(q: TrashPile.Body) -> Node3D: return q.node) if _pile else []
	_pile = null
	var out := []
	for t in pour():
		out.append([t, null])
	for i in mini(seen.size(), out.size()):
		out[out.size() - 1 - i][1] = seen[seen.size() - 1 - i]
	out.reverse()
	return out


func pour() -> Array:
	var out := things
	things = []
	for n: String in ["Heap", "Under"]:
		if has_node(n):
			get_node(n).queue_free()
	return out
