class_name Npc
extends Node3D

## One person drawn from their Crowd record: a blocky figure that walks, sits at a desk, stands
## about, hurries out and lies where smoke overcame them. It follows the model smoothly between
## the fire model's quarter-second steps. The player walks through it, and the look ray skips it.

## Collision layer of the figures (the player's body and look ray leave it out).
const LAYER := 2

var person: Dictionary
var _figure: Node3D
var _hips: Node3D
var _legs: Array[Node3D] = []     # [thigh pivot, knee pivot] per side
var _arms: Array[Node3D] = []
var _phase := 0.0
var _last := Vector3.INF
var _speed := 0.0
var _carry: Node3D
var _jet: MeshInstance3D


func setup(p: Dictionary) -> Npc:
	person = p
	name = "Npc%d" % p.id
	return self


func _ready() -> void:
	var look: Dictionary = person.look
	var mats := {}
	for k in ["skin", "shirt", "pants", "hair"]:
		var m := StandardMaterial3D.new()
		m.albedo_color = look[k]
		m.roughness = 0.85
		mats[k] = m
	_figure = Node3D.new()
	_figure.scale = Vector3.ONE * look.height
	add_child(_figure)
	_hips = Node3D.new()
	_hips.position.y = 0.92
	_figure.add_child(_hips)
	for side in [-1.0, 1.0]:
		var thigh := Node3D.new()
		thigh.position = Vector3(side * 0.1, 0.0, 0.0)
		_hips.add_child(thigh)
		_box(thigh, Vector3(0.15, 0.46, 0.17), Vector3(0, -0.23, 0), mats.pants)
		var knee := Node3D.new()
		knee.position.y = -0.46
		thigh.add_child(knee)
		_box(knee, Vector3(0.14, 0.46, 0.16), Vector3(0, -0.23, 0), mats.pants)
		_box(knee, Vector3(0.15, 0.08, 0.26), Vector3(0, -0.44, 0.04), mats.hair)   # shoe
		_legs.append(thigh)
		_legs.append(knee)
	_box(_hips, Vector3(0.44, 0.62, 0.25), Vector3(0, 0.33, 0), mats.shirt)
	_box(_hips, Vector3(0.1, 0.1, 0.1), Vector3(0, 0.68, 0), mats.skin)          # neck
	_box(_hips, Vector3(0.24, 0.26, 0.25), Vector3(0, 0.84, 0), mats.skin)       # head
	if not look.bald:
		_box(_hips, Vector3(0.26, 0.08, 0.27), Vector3(0, 0.98, -0.01), mats.hair)
		_box(_hips, Vector3(0.26, 0.16, 0.06), Vector3(0, 0.9, -0.12), mats.hair)
	for side in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * 0.29, 0.6, 0)
		_hips.add_child(shoulder)
		_box(shoulder, Vector3(0.12, 0.58, 0.14), Vector3(0, -0.28, 0), mats.shirt)
		_box(shoulder, Vector3(0.1, 0.1, 0.11), Vector3(0, -0.61, 0), mats.skin)
		_arms.append(shoulder)
	# An extinguisher in the right hand, and its discharge while they squeeze.
	_carry = Node3D.new()
	_carry.position = Vector3(0, -0.62, 0.06)
	_arms[1].add_child(_carry)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.08, 0.06)
	_box(_carry, Vector3(0.13, 0.4, 0.13), Vector3(0, -0.16, 0), red)
	_jet = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = 0.35
	cone.height = 1.6
	_jet.mesh = cone
	var mist := StandardMaterial3D.new()
	mist.albedo_color = Color(0.95, 0.95, 0.92, 0.45)
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_jet.material_override = mist
	_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jet.rotation.x = PI / 2.0
	_jet.position = Vector3(0, 0.85, 1.25)
	add_child(_jet)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	body.add_child(cs)
	add_child(body)
	global_position = person.pos
	rotation.y = person.yaw


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)


## Moves and poses the figure toward its record: smoothly over short distances, at once when
## it has been carried off (a rescue, a fast-forward).
func sync(delta: float) -> void:
	var target: Vector3 = person.pos
	if global_position.distance_to(target) > 2.5:
		global_position = target
	else:
		global_position = global_position.lerp(target, 1.0 - exp(-delta * 10.0))
	rotation.y = lerp_angle(rotation.y, person.yaw, 1.0 - exp(-delta * 8.0))
	if _last != Vector3.INF and delta > 0.0:
		var v := Vector2(global_position.x - _last.x, global_position.z - _last.z).length() / delta
		_speed = lerpf(_speed, v, 1.0 - exp(-delta * 6.0))
	_last = global_position
	_pose(delta)


func _pose(delta: float) -> void:
	_carry.visible = person.ext != ""
	_jet.visible = person.spraying and person.ext != ""
	if _jet.visible:
		_jet.scale = Vector3.ONE * randf_range(0.9, 1.1)
	if person.spraying:
		# Squeezing: the extinguisher held out in front, aimed low.
		_hips.position.y = lerpf(_hips.position.y, 0.92, 1.0 - exp(-delta * 6.0))
		_set_limbs(0.0, 0.0, -0.6, -1.2, delta)
		return
	var overcome: bool = person.act == Crowd.Act.OVERCOME
	# Lying down: the whole figure tips over onto its back.
	_figure.rotation.x = lerp_angle(_figure.rotation.x, -PI / 2.0 if overcome else 0.0, 1.0 - exp(-delta * 4.0))
	_figure.position.y = lerpf(_figure.position.y, 0.14 if overcome else 0.0, 1.0 - exp(-delta * 4.0))
	if overcome:
		_set_limbs(0.0, 0.0, 0.0, 0.0, delta)
		return
	if person.sitting and _speed < 0.2:
		# On a chair at desk height: thighs level, shins down, hips at seat height.
		_hips.position.y = lerpf(_hips.position.y, 0.48, 1.0 - exp(-delta * 6.0))
		for i in 2:
			_legs[i * 2].rotation.x = lerpf(_legs[i * 2].rotation.x, -PI / 2.0, 1.0 - exp(-delta * 6.0))
			_legs[i * 2 + 1].rotation.x = lerpf(_legs[i * 2 + 1].rotation.x, PI / 2.0, 1.0 - exp(-delta * 6.0))
		for a in _arms:
			a.rotation.x = lerpf(a.rotation.x, -0.9, 1.0 - exp(-delta * 6.0))
		return
	_hips.position.y = lerpf(_hips.position.y, 0.92, 1.0 - exp(-delta * 6.0))
	if _speed > 0.15:
		var stride := clampf(_speed / 1.3, 0.4, 1.4)
		_phase += delta * _speed * 4.2
		var s := sin(_phase)
		_set_limbs(s * 0.55 * stride, -s * 0.55 * stride, -s * 0.5 * stride, s * 0.5 * stride, delta, 0.25 * stride)
	else:
		_phase = 0.0
		_set_limbs(0.0, 0.0, 0.04, -0.04, delta)


func _set_limbs(l: float, r: float, la: float, ra: float, delta: float, bend := 0.0) -> void:
	var k := 1.0 - exp(-delta * 14.0)
	_legs[0].rotation.x = lerpf(_legs[0].rotation.x, l, k)
	_legs[2].rotation.x = lerpf(_legs[2].rotation.x, r, k)
	# Knees bend backwards on the leg that swings through.
	_legs[1].rotation.x = lerpf(_legs[1].rotation.x, bend * (1.0 + sin(_phase)), k)
	_legs[3].rotation.x = lerpf(_legs[3].rotation.x, bend * (1.0 - sin(_phase)), k)
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, la, k)
	_arms[1].rotation.x = lerpf(_arms[1].rotation.x, ra, k)
