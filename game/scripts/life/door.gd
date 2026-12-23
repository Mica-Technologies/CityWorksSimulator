class_name Door
extends Node3D
## A door in an opening. The node sits at the start of the opening, which runs along +X. One leaf,
## or a pair where the opening is wide, swings on E. Doors with a closer shut by themselves once
## nobody is in the way, unless they are propped open. Kitchen swing doors open away from whoever
## walks into them, and automatic sliding doors open for anyone who comes near.

const WOOD := "wood"        # timber leaves with lever handles
const STEEL := "steel"      # painted steel, for outside and plant room doors
const GLASS := "glass"      # glass in a dark metal frame
const SWING := "swing"      # a kitchen door: swings both ways, with a window and kick plates
const SLIDE := "slide"      # automatic: two glass panels part in front of fixed ones

## One leaf: `base` stands on its hinge and faces the way it extends; `turn` is the hinge itself.
## `side` is 1 for the leaf at the start of the opening and -1 for the one at its end.
class Leaf:
	var base: Node3D
	var turn: Node3D
	var body: StaticBody3D
	var width: float
	var side: int
	var arm: Node3D
	var forearm: Node3D

var width := 0.95
var height := 2.1
var glass := false
var style := WOOD
## Which way it swings: the leaf goes to the -Z side at 1, to the +Z side at -1.
var swing := 1
var is_open := false
var closer := false
## A door with a closer that the player has propped open.
var propped := false
## Propped right back against the wall instead of square to it.
var folded := false
var leaves: Array[Leaf] = []
var _hinge: Node3D
var _tween: Tween
## The player the moving leaf is letting past, until they are clear of it.
var _passing: CharacterBody3D
var _slid := 0.0
var _inset := 0.0

const SWING_TIME := 0.45
const SLIDE_TIME := 0.9
## A wider opening than this has a pair of leaves.
const WIDEST_LEAF := 1.25
## The player's radius and a little more: solid again only when it cannot push them.
const CLEARANCE := 0.33
## A closer waits this long after the last person is clear, sweeps the door most of the way, then
## slows down to latch it.
const HOLD_TIME := 2.0
const SWEEP_TIME := 2.0
const LATCH_TIME := 0.9
const LATCH_ANGLE := 10.0
## How far a door folds back against its wall.
const FOLDED := 176.0
## Automatic doors see people this far off, and shut this long after the last one has gone.
const SENSOR := 1.9
const SENSOR_HOLD := 1.6

## The building this door is in: its power, and who is about in it.
var home: MapBuilder

var _clear_for := 0.0
var _look_in := 0.0
var _self_closing := false
## The closer's spindle on the leaf and its shoe on the frame, seen from above (x, z).
const SPINDLE := Vector2(0.3, 0.07)
const SHOE := Vector2(0.58, 0.05)
const ARM := 0.34


func _ready() -> void:
	set_physics_process(false)
	set_process(style in [SLIDE, SWING] or (closer and is_open))


func setup(w: float, h: float, kind: String, swing_dir: int, builder: MapBuilder, o := {}) -> void:
	home = builder
	width = w
	height = h
	style = kind
	glass = kind in [GLASS, SLIDE]
	swing = 1 if swing_dir >= 0 else -1
	if style == SLIDE:
		_build_slider(builder)
		return
	var pair := w > WIDEST_LEAF
	var sides: Array[int] = [1]
	if pair:
		sides.append(-1)
	for side in sides:
		var l := Leaf.new()
		l.side = side
		l.width = w / 2.0 if pair else w
		l.base = Node3D.new()
		l.base.position.x = 0.0 if side > 0 else w
		# Hung on the face of the frame it opens toward, so it can fold flat against the wall.
		_inset = 0.026 if style in [WOOD, STEEL] else 0.0
		if _inset > 0.0:
			l.base.position.z = -swing * (float(o.get("t", 0.15)) / 2.0 + 0.012)
		l.base.rotation.y = 0.0 if side > 0 else PI
		add_child(l.base)
		l.turn = Node3D.new()
		l.base.add_child(l.turn)
		var push := swing * side   # the face people push, away from the way it swings
		l.body = _panel(l.turn, Vector3(l.width / 2.0, h / 2.0, push * _inset), l.width, h)
		_show(l.body, _leaf_mesh(l.width, h, push, pair, o, builder))
		leaves.append(l)
	_hinge = leaves[0].turn
	if style == SWING:
		closer = true


## A solid moving panel that passes interaction to this door.
func _panel(parent: Node3D, at: Vector3, w: float, h: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_script(load("res://scripts/life/door_leaf.gd"))
	body.door = self
	body.position = at
	parent.add_child(body)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w - 0.02, h - 0.01, 0.05)
	cs.shape = shape
	body.add_child(cs)
	return body


static func _show(parent: Node3D, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)


# ---------------------------------------------------------------- how they look

## A leaf about its middle, its hinge toward -X. `push` is the side (z) people push it from.
func _leaf_mesh(w: float, h: float, push: int, pair: bool, o: Dictionary, builder: MapBuilder) -> Mesh:
	var lite: bool = o.get("lite", pair or style == SWING)
	var bar: bool = o.get("panic", false)
	var key := "door %s %.3f %.3f %d %s %s" % [style, w, h, push, lite, bar]
	if builder._models.has(key):
		return builder._models[key]
	var k := Props.Parts.new()
	var x1 := w / 2.0 - 0.006
	var y0 := -h / 2.0 + 0.008
	var y1 := h / 2.0 - 0.005
	const T := 0.0225
	if style == GLASS:
		_storefront(k, x1, y0, y1, push, pair)
		var hand_y := 1.02 - h / 2.0
		var facing := Basis.IDENTITY if push < 0 else Basis(Vector3.UP, PI)
		# The word on the bar's touch pad, and the one on the plate behind the pull.
		k.letter("sign", "PUSH", 0.017, Vector3(x1 - 0.30, hand_y, push * (T + 0.0665)), 0.0006, facing)
		k.letter("sign_text", "PULL", 0.016, Vector3(x1 - 0.045, hand_y + 0.30, -push * (T + 0.0006)), 0.0006, facing.rotated(Vector3.UP, PI))
		builder._models[key] = k.mesh(builder)
		return builder._models[key]
	var skin: String = {STEEL: "door_paint", SWING: "steel"}.get(style, "oak")
	if lite:
		var narrow := style != SWING
		var gx1 := x1 - 0.14 if narrow else minf(0.17, x1 - 0.12)
		var gx0 := gx1 - 0.13 if narrow else -gx1
		var gy0 := -0.10 if narrow else 0.18
		var gy1 := y1 - 0.24 if narrow else gy0 + 0.46
		k.box(skin, Vector3(-x1, y0, -T), Vector3(gx0, y1, T), 0.002)
		k.box(skin, Vector3(gx1, y0, -T), Vector3(x1, y1, T), 0.002)
		k.box(skin, Vector3(gx0, y0, -T), Vector3(gx1, gy0, T), 0.0)
		k.box(skin, Vector3(gx0, gy1, -T), Vector3(gx1, y1, T), 0.0)
		k.box("window", Vector3(gx0, gy0, -0.004), Vector3(gx1, gy1, 0.004), 0.0)
		var bead := "steel_dark" if style != WOOD else "alu"
		for z in [-T - 0.004, T - 0.004]:
			k.box(bead, Vector3(gx0 - 0.014, gy0 - 0.014, z), Vector3(gx0 + 0.006, gy1 + 0.014, z + 0.008), 0.002)
			k.box(bead, Vector3(gx1 - 0.006, gy0 - 0.014, z), Vector3(gx1 + 0.014, gy1 + 0.014, z + 0.008), 0.002)
			k.box(bead, Vector3(gx0, gy0 - 0.014, z), Vector3(gx1, gy0 + 0.006, z + 0.008), 0.002)
			k.box(bead, Vector3(gx0, gy1 - 0.006, z), Vector3(gx1, gy1 + 0.014, z + 0.008), 0.002)
	else:
		k.box(skin, Vector3(-x1, y0, -T), Vector3(x1, y1, T), 0.002)
	if style == SWING or o.get("kick", false):
		for z in [-T - 0.002, T]:
			k.box("steel", Vector3(-x1 + 0.03, y0 + 0.02, z), Vector3(x1 - 0.03, y0 + 0.28, z + 0.002), 0.0)
	for y in [y0 + 0.22, 0.0, y1 - 0.22]:
		k.rod("steel", Vector3(-x1 - 0.004, y - 0.05, -push * (T + 0.004)), Vector3(-x1 - 0.004, y + 0.05, -push * (T + 0.004)), 0.007)
	# Hardware: a bar across the push side of an exit, a pull on the other; levers elsewhere.
	var hand := 1.02 - h / 2.0
	if style == SWING:
		pass   # pushed with a shoulder or a tray: no handle
	elif bar and pair:
		_exit_device(k, -x1, x1, hand, y0, y1, push, true)
		_offset_pull(k, x1 - 0.05, hand, -push)
	elif bar:
		_exit_device(k, -x1, x1, hand, y0, y1, push, false)
		_lever(k, x1, hand, -push)
	else:
		for s in [-1, 1]:
			_lever(k, x1, hand, s)
	var m := k.mesh(builder)
	builder._models[key] = m
	return m


## An aluminium entrance door: tube stiles and rails with the glass held in slim stops, a tall
## bottom rail, an exit device across the push side and an offset pull on the other.
static func _storefront(k: Props.Parts, x1: float, y0: float, y1: float, push: int, pair: bool) -> void:
	const T := 0.0225
	const STILE := 0.088
	const TOP := 0.10
	const BOTTOM := 0.255
	for x in [-x1, x1 - STILE]:
		k.box("anodized", Vector3(x, y0, -T), Vector3(x + STILE, y1, T), 0.004)
	k.box("anodized", Vector3(-x1 + STILE, y1 - TOP, -T), Vector3(x1 - STILE, y1, T), 0.002)
	k.box("anodized", Vector3(-x1 + STILE, y0, -T), Vector3(x1 - STILE, y0 + BOTTOM, T), 0.002)
	var g0 := Vector2(-x1 + STILE, y0 + BOTTOM)
	var g1 := Vector2(x1 - STILE, y1 - TOP)
	k.box("window", Vector3(g0.x - 0.004, g0.y - 0.004, -0.005), Vector3(g1.x + 0.004, g1.y + 0.004, 0.005), 0.0)
	for z: float in [-1.0, 1.0]:
		# Glazing stops set back from the face, with a black rubber line against the glass.
		var a := minf(z * 0.007, z * 0.017)
		var b := maxf(z * 0.007, z * 0.017)
		var c := minf(z * 0.005, z * 0.010)
		var d := maxf(z * 0.005, z * 0.010)
		const S := 0.014
		k.box("anodized", Vector3(g0.x, g0.y, a), Vector3(g0.x + S, g1.y, b), 0.0)
		k.box("anodized", Vector3(g1.x - S, g0.y, a), Vector3(g1.x, g1.y, b), 0.0)
		k.box("anodized", Vector3(g0.x, g0.y, a), Vector3(g1.x, g0.y + S, b), 0.0)
		k.box("anodized", Vector3(g0.x, g1.y - S, a), Vector3(g1.x, g1.y, b), 0.0)
		k.box("black", Vector3(g0.x + S, g0.y + S, c), Vector3(g0.x + S + 0.005, g1.y - S, d), 0.0)
		k.box("black", Vector3(g1.x - S - 0.005, g0.y + S, c), Vector3(g1.x - S, g1.y - S, d), 0.0)
		k.box("black", Vector3(g0.x + S, g0.y + S, c), Vector3(g1.x - S, g0.y + S + 0.005, d), 0.0)
		k.box("black", Vector3(g0.x + S, g1.y - S - 0.005, c), Vector3(g1.x - S, g1.y - S, d), 0.0)
	# The brush at the bottom, the seal down the meeting edge, the pivots at the hinge side.
	k.box("black", Vector3(-x1 + 0.01, y0 - 0.006, -0.008), Vector3(x1 - 0.01, y0 + 0.004, 0.008), 0.0)
	if pair:
		k.box("black", Vector3(x1, y0 + 0.01, -0.006), Vector3(x1 + 0.005, y1 - 0.01, 0.006), 0.0)
	for y in [y0 + 0.02, y1 - 0.06]:
		k.box("steel", Vector3(-x1 - 0.004, y, -push * T - 0.012), Vector3(-x1 + 0.035, y + 0.04, -push * T + 0.012), 0.004)
	var hand := 1.02 - (y1 - y0 + 0.013) / 2.0
	_exit_device(k, -x1, x1, hand, y0, y1, push, pair)
	_offset_pull(k, x1 - 0.045, hand, -push)
	# The lock cylinder above the pull.
	k.rod("chrome", Vector3(x1 - 0.045, hand + 0.24, -push * T), Vector3(x1 - 0.045, hand + 0.24, -push * (T + 0.007)), 0.017, 18)
	k.rod("brass", Vector3(x1 - 0.045, hand + 0.24, -push * (T + 0.006)), Vector3(x1 - 0.045, hand + 0.24, -push * (T + 0.009)), 0.010, 14)


## A touch-bar exit device: a channel across the door, the pad people lean on over the half away
## from the hinge, end cap and latch case; with rods to the head and the floor on a pair.
static func _exit_device(k: Props.Parts, x0: float, x1: float, y: float, y0: float, y1: float, s: int, rods: bool) -> void:
	const T := 0.0225
	var layer := func(mat: String, xa: float, ya: float, za: float, xb: float, yb: float, zb: float, soft: float) -> void:
		k.box(mat, Vector3(xa, ya, minf(s * za, s * zb)), Vector3(xb, yb, maxf(s * za, s * zb)), soft)
	var case_x := x1 - 0.083
	layer.call("steel", x0 + 0.03, y - 0.031, T, case_x, y + 0.031, T + 0.034, 0.004)
	for dy in [-0.019, 0.013]:   # grooves along the channel
		layer.call("steel_dark", x0 + 0.075, y + dy, T + 0.033, case_x - 0.40, y + dy + 0.006, T + 0.0348, 0.0)
	layer.call("steel_dark", x0 + 0.022, y - 0.035, T, x0 + 0.072, y + 0.035, T + 0.040, 0.008)
	var pad := maxf(x0 + 0.10, case_x - 0.40)
	layer.call("black", pad - 0.006, y - 0.029, T + 0.03, case_x - 0.004, y + 0.029, T + 0.052, 0.003)
	layer.call("satin", pad, y - 0.026, T + 0.045, case_x - 0.010, y + 0.026, T + 0.066, 0.007)
	layer.call("steel", case_x, y - 0.075, T, x1 - 0.012, y + 0.075, T + 0.046, 0.008)
	layer.call("steel_dark", case_x + 0.012, y - 0.062, T + 0.045, x1 - 0.024, y - 0.058, T + 0.0468, 0.0)
	if rods:
		var rx := (case_x + x1 - 0.012) / 2.0
		var z := s * (T + 0.016)
		k.rod("steel", Vector3(rx, y + 0.07, z), Vector3(rx, y1 - 0.05, z), 0.0065, 10)
		k.rod("steel", Vector3(rx, y0 + 0.05, z), Vector3(rx, y - 0.07, z), 0.0065, 10)
		for at in [y1 - 0.075, y0 + 0.01, (y + y1) / 2.0]:
			layer.call("steel", rx - 0.017, at, T, rx + 0.017, at + (0.03 if at == (y + y1) / 2.0 else 0.065), T + 0.028, 0.004)


## A tubular pull standing off the door on two posts, bent back at both ends.
static func _offset_pull(k: Props.Parts, x: float, y: float, s: int) -> void:
	const T := 0.0225
	var z := s * (T + 0.062)
	var lo := y - 0.15
	var hi := y + 0.15
	k.rod("satin", Vector3(x - 0.03, lo + 0.03, z), Vector3(x - 0.03, hi - 0.03, z), 0.0125, 14)
	for e in [[lo, 0.03], [hi, -0.03]]:
		k.rod("satin", Vector3(x - 0.03, e[0] + e[1], z), Vector3(x - 0.018, e[0] + e[1] * 0.25, z - s * 0.012), 0.0125, 14)
		k.rod("satin", Vector3(x - 0.018, e[0] + e[1] * 0.25, z - s * 0.012), Vector3(x, e[0], s * T), 0.0125, 14)
		k.rod("satin", Vector3(x, e[0], s * T), Vector3(x, e[0], s * (T + 0.006)), 0.020, 16)


static func _lever(k: Props.Parts, x1: float, y: float, s: int) -> void:
	k.rod("chrome", Vector3(x1 - 0.07, y, s * 0.0225), Vector3(x1 - 0.07, y, s * 0.032), 0.027, 16)
	k.rod("chrome", Vector3(x1 - 0.07, y, s * 0.03), Vector3(x1 - 0.07, y, s * 0.072), 0.009, 10)
	k.rod("chrome", Vector3(x1 - 0.065, y, s * 0.072), Vector3(x1 - 0.185, y, s * 0.072), 0.009, 10)


## The metal frame round an opening `w` wide in a wall `t` thick, its start at the origin.
static func frame_mesh(w: float, h: float, t: float, mat: String, builder: MapBuilder) -> Mesh:
	var key := "door frame %.3f %.3f %.3f %s" % [w, h, t, mat]
	if not builder._models.has(key):
		var k := Props.Parts.new()
		var z := t / 2.0 + 0.012
		if mat == "anodized":
			k.box("satin", Vector3(-0.004, 0, -0.065), Vector3(w + 0.004, 0.011, 0.065), 0.005)
			for gz in [-0.04, -0.02, 0.0, 0.02, 0.04]:
				k.box("steel_dark", Vector3(0, 0.0105, gz - 0.003), Vector3(w, 0.0115, gz + 0.003), 0.0)
		k.box(mat, Vector3(-0.05, 0, -z), Vector3(0.006, h + 0.05, z), 0.003)
		k.box(mat, Vector3(w - 0.006, 0, -z), Vector3(w + 0.05, h + 0.05, z), 0.003)
		k.box(mat, Vector3(0.006, h - 0.004, -z), Vector3(w - 0.006, h + 0.05, z), 0.003)
		builder._models[key] = k.mesh(builder)
	return builder._models[key]


func _build_slider(builder: MapBuilder) -> void:
	closer = true
	var pw := width / 4.0
	var top := height - 0.20
	var fixed := Props.Parts.new()
	for x in [0.0, width - pw]:
		_pane(fixed, x, x + pw, 0.0, top, -0.05)
	# The operator's housing over the opening, with a sensor on each face.
	fixed.box("anodized", Vector3(0.0, top, -0.11), Vector3(width, height, 0.11), 0.004)
	for z in [-0.135, 0.11]:
		fixed.box("black", Vector3(width / 2.0 - 0.11, top + 0.03, z), Vector3(width / 2.0 + 0.11, top + 0.09, z + 0.025), 0.006)
	_show(self, fixed.mesh(builder))
	for x in [pw / 2.0, width - pw / 2.0]:
		var wall := StaticBody3D.new()
		wall.add_to_group("mountable")   # the floor plan people walk on goes round it
		wall.position = Vector3(x, height / 2.0, -0.05)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(pw, height, 0.05)
		cs.shape = shape
		wall.add_child(cs)
		add_child(wall)
	for side: int in [1, -1]:
		var l := Leaf.new()
		l.side = side
		l.width = pw
		l.base = self
		l.turn = Node3D.new()
		add_child(l.turn)
		l.body = _panel(l.turn, Vector3(width / 2.0 - side * pw / 2.0, top / 2.0, 0.03), pw, top)
		var k := Props.Parts.new()
		_pane(k, -pw / 2.0, pw / 2.0, -top / 2.0 + 0.01, top / 2.0, 0.0)
		k.box("red", Vector3(-0.09, -0.02, -0.008), Vector3(0.09, 0.05, 0.008), 0.0)   # the decal that keeps people from walking into it
		_show(l.body, k.mesh(builder))
		leaves.append(l)


static func _pane(k: Props.Parts, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	for x in [x0, x1 - 0.05]:
		k.box("anodized", Vector3(x, y0, z - 0.02), Vector3(x + 0.05, y1, z + 0.02), 0.003)
	for y in [[y0, y0 + 0.10], [y1 - 0.06, y1]]:
		k.box("anodized", Vector3(x0 + 0.05, y[0], z - 0.02), Vector3(x1 - 0.05, y[1], z + 0.02), 0.003)
	k.box("window", Vector3(x0 + 0.04, y0 + 0.09, z - 0.005), Vector3(x1 - 0.04, y1 - 0.05, z + 0.005), 0.0)


## Fit a closer: its body on the side the door swings away from, an arm folding out to the frame.
func add_closer() -> void:
	closer = true
	if style in [SWING, SLIDE]:
		return   # theirs is out of sight
	if _closer_mat == null:
		_closer_mat = StandardMaterial3D.new()
		_closer_mat.albedo_color = Color(0.55, 0.55, 0.54)
		_closer_mat.metallic = 0.6
		_closer_mat.roughness = 0.45
	var mat := _closer_mat
	for l in leaves:
		var s := swing * l.side
		l.body.add_child(_bar(Vector3(0.27, 0.055, 0.045), mat, Vector3(SPINDLE.x - l.width / 2.0, height / 2.0 - 0.085, 0.047 * s)))
		l.body.add_child(_bar(Vector3(0.03, 0.05, 0.03), mat, Vector3(SPINDLE.x - l.width / 2.0, height / 2.0 - 0.05, SPINDLE.y * s)))
		l.base.add_child(_bar(Vector3(0.07, 0.03, 0.035), mat, Vector3(SHOE.x, height - 0.02, (SHOE.y + _inset) * s)))
		l.arm = _arm_bar(l.base, mat, height - 0.036)
		l.forearm = _arm_bar(l.base, mat, height - 0.044)
	_set_angle(0.0)


## Every closer is the same: one material, and one mesh for each of its parts.
static var _closer_mat: StandardMaterial3D
static var _bars := {}


static func _bar(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not _bars.has(size):
		_bars[size] = BoxMesh.new()
		_bars[size].size = size
	mi.mesh = _bars[size]
	mi.material_override = mat
	mi.position = pos
	return mi


static func _arm_bar(parent: Node3D, mat: Material, y: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position.y = y
	pivot.add_child(_bar(Vector3(ARM, 0.007, 0.02), mat, Vector3(ARM / 2.0, 0, 0)))
	parent.add_child(pivot)
	return pivot


# ---------------------------------------------------------------- how they move

func _set_angle(a: float) -> void:
	for l in leaves:
		l.turn.rotation.y = a * l.side
		if l.arm == null:
			continue
		# Two equal links between the spindle, which moves with the leaf, and the shoe.
		var s := swing * l.side
		var shoe := Vector2(SHOE.x, (SHOE.y + _inset) * s)
		l.arm.visible = absf(a) < 1.75   # unhooked to fold the door right back
		l.forearm.visible = l.arm.visible
		var from := Vector2(SPINDLE.x, (SPINDLE.y + _inset) * s).rotated(-a * l.side)
		var span := shoe - from
		var reach := minf(span.length(), ARM * 1.999)
		var elbow := from + span * 0.5 + span.normalized().orthogonal() * sqrt(ARM * ARM - reach * reach / 4.0) * -s
		l.arm.position.x = from.x
		l.arm.position.z = from.y
		l.arm.rotation.y = -(elbow - from).angle()
		l.forearm.position.x = shoe.x
		l.forearm.position.z = shoe.y
		l.forearm.rotation.y = -(elbow - shoe).angle()


func _set_slide(x: float) -> void:
	_slid = x
	for l in leaves:
		l.turn.position.x = -x * l.side


## The width people can walk through.
func clear_width() -> float:
	return width / 2.0 if style == SLIDE else width


## The player's hand on the door. An open door with a closer shuts by itself, so using it props
## it open or lets it go.
func use(from := Vector3.INF) -> void:
	if home.shell:
		return
	if style == SLIDE:
		return
	if style == SWING:
		if not is_open:
			open_for(from)
	elif closer and is_open:
		_clear_for = HOLD_TIME
		if not propped:
			propped = true
		elif not folded and _inset > 0.0:
			folded = true
			_let_player_past()
			_glide(FOLDED)
		else:
			propped = false
			if folded:
				folded = false
				_let_player_past()
				_glide(92.0)
	else:
		toggle()


## Somebody at `from` opens it: a door that swings both ways goes away from them.
func open_for(from: Vector3) -> void:
	if is_open:
		return
	if style == SWING and from.is_finite():
		swing = 1 if (global_transform.affine_inverse() * from).z > 0.0 else -1
	toggle()


func _glide(degrees: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_angle, _hinge.rotation.y, deg_to_rad(degrees) * swing, SWING_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## A magnet holding it open has let go: it shuts as soon as nobody is in the way.
func release() -> void:
	if closer and is_open and propped:
		propped = false
		_clear_for = HOLD_TIME
		if folded:
			folded = false
			_glide(92.0)
		set_process(true)


func let_close() -> void:
	if closer and is_open and not propped and not _in_use():
		_self_closing = true
		toggle()


func _middle() -> Vector3:
	return global_transform * Vector3(width / 2.0, 0, 0)


## Somebody in the doorway or a hose line through it keeps the door open.
func _in_use() -> bool:
	var mid := _middle()
	var m := Vector2(mid.x, mid.z)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and absf(player.global_position.y - mid.y) < 1.5 \
			and (Vector2(player.global_position.x, player.global_position.z).distance_to(m) < width / 2.0 + 0.4 \
			or touches(player.global_position)):
		return true
	if home.people_near.is_valid() and home.people_near.call(mid, width / 2.0 + 0.5):
		return true
	for h in get_tree().get_nodes_in_group("hose_lines"):
		var pts: PackedVector3Array = PackedVector3Array(h.points)
		pts.append(h.nozzle_at)
		for i in range(1, pts.size()):
			if absf(pts[i].y - mid.y) < 2.0 and Geometry2D.get_closest_point_to_segment(m, Vector2(pts[i - 1].x, pts[i - 1].z),
					Vector2(pts[i].x, pts[i].z)).distance_to(m) < width / 2.0:
				return true
	return false


## Anyone in front of an automatic door's sensors, on either side.
func _seen() -> bool:
	if home.shell:
		return false
	if not home.power:
		return true
	var mid := _middle()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and absf(player.global_position.y - mid.y) < 1.5 \
			and Vector2(player.global_position.x - mid.x, player.global_position.z - mid.z).length() < SENSOR + 0.4:
		return true
	return (home.people_near.is_valid() and home.people_near.call(mid, SENSOR)) or _in_use()


## The player walking into a swing door pushes it open.
func _pushed() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return
	var at := global_transform.affine_inverse() * player.global_position
	var going := global_transform.basis.inverse() * player.velocity
	if absf(at.y) < 1.5 and at.x > -0.1 and at.x < width + 0.1 and absf(at.z) < 0.75 and going.z * -signf(at.z) > 0.4:
		open_for(player.global_position)


func _process(delta: float) -> void:
	if style == SLIDE:
		_look_in -= delta
		if _look_in > 0.0:
			return
		_look_in = 0.12
		if _seen():
			_clear_for = 0.0
			if not is_open:
				toggle()
		elif is_open:
			_clear_for += 0.12
			if _clear_for >= SENSOR_HOLD:
				toggle()
		return
	if style == SWING and not is_open:
		_pushed()
		return
	if not closer or not is_open:
		set_process(false)
		return
	if propped or (_tween and _tween.is_running()):
		return
	_clear_for = 0.0 if _in_use() else _clear_for + delta
	if _clear_for >= (0.3 if style == SWING else HOLD_TIME):
		let_close()


func toggle() -> void:
	is_open = not is_open
	_clear_for = 0.0
	if is_open:
		_self_closing = false
	else:
		propped = false
		folded = false
	set_process(style in [SLIDE, SWING] or (closer and is_open))
	_let_player_past()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if style == SLIDE:
		_tween.tween_method(_set_slide, _slid, width / 4.0 - 0.03 if is_open else 0.0, SLIDE_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	var now := _hinge.rotation.y
	if _self_closing and style == SWING:
		# Back through the middle and a little past it, then still.
		_tween.tween_method(_set_angle, now, 0.0, 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_callback(func(): _self_closing = false)
	elif _self_closing:
		var latch := minf(absf(now), deg_to_rad(LATCH_ANGLE)) * swing
		_tween.tween_method(_set_angle, now, latch, SWEEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_method(_set_angle, latch, 0.0, LATCH_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween.tween_callback(func(): _self_closing = false)
	else:
		_tween.tween_method(_set_angle, now, deg_to_rad(92.0) * swing if is_open else 0.0, SWING_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## People step around a door as they open it. Here the leaf swings past the player instead of
## shoving them back, and turns solid again once it has stopped and they are clear of it.
func _let_player_past() -> void:
	if _passing:
		return
	_passing = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _passing:
		for l in leaves:
			_passing.add_collision_exception_with(l.body)
		set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_passing):
		if _self_closing and touches(_passing.global_position):
			toggle()   # they catch it on the way in
			return
		if (_tween and _tween.is_running()) or touches(_passing.global_position):
			return
		for l in leaves:
			_passing.remove_collision_exception_with(l.body)
	_passing = null
	set_physics_process(false)


## Would somebody standing at this point be in a leaf?
func touches(at: Vector3) -> bool:
	for l in leaves:
		var p := l.body.global_transform.affine_inverse() * at
		if absf(p.y) <= height / 2.0 + 1.75 \
				and Vector2(maxf(absf(p.x) - l.width / 2.0, 0.0), maxf(absf(p.z) - 0.025, 0.0)).length() < CLEARANCE:
			return true
	return false


func interaction_text() -> String:
	if home.shell:
		return "Locked: this building is not part of the game you started"
	match style:
		SLIDE:
			return ""
		SWING:
			return "" if is_open else "[E] Push the door"
	var what := "doors" if leaves.size() > 1 else "door"
	if closer and is_open:
		if propped:
			return "[E] Let %s close" % what if folded or _inset == 0.0 else "[E] Fold %s right back" % what
		return "[E] Prop %s open" % what
	return "[E] %s %s" % ["Close" if is_open else "Open", what]
