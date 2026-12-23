class_name Npc
extends Node3D

## One person drawn from their Crowd record: someone who walks, sits at a desk, stands
## about, hurries out and lies where smoke overcame them. It follows the model smoothly between
## the fire model's quarter-second steps. The player walks through it, and the look ray skips it.

## Collision layer of the figures (the player's body and look ray leave it out).
const LAYER := 2

var person: Dictionary
var _figure: Node3D
var _who: Human
var _last := Vector3.INF
var _speed := 0.0
var _carry: Node3D
var _jet: MeshInstance3D
## The last frame FireWorld counted them in, and the time since they were last moved.
var round_ := 0
var late := 0.0


func setup(p: Dictionary) -> Npc:
	person = p
	name = "Npc%d" % p.id
	return self


func _ready() -> void:
	_figure = Node3D.new()
	add_child(_figure)
	_who = Human.make(person.look.seed, person.look.role)
	_who.rotation.y = PI      # this class faces +Z
	_figure.add_child(_who)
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


## Few people ever hold one, so it is made when it is first wanted.
func _take_up() -> void:
	# An extinguisher in the right hand, and its discharge while they squeeze.
	_carry = Node3D.new()
	add_child(_carry)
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
	if person.ext != "" and _carry == null:
		_take_up()
	if _carry:
		_carry.visible = person.ext != ""
		_carry.position = to_local(_who.hand()) + Vector3(0, -0.05, 0)
		_jet.visible = person.spraying and person.ext != ""
		if _jet.visible:
			_jet.scale = Vector3.ONE * randf_range(0.9, 1.1)
	if person.spraying:
		_who.aim(delta)
		return
	var overcome: bool = person.act == Crowd.Act.OVERCOME
	# Lying down: the whole figure tips over onto its back.
	_figure.rotation.x = lerp_angle(_figure.rotation.x, -PI / 2.0 if overcome else 0.0, 1.0 - exp(-delta * 4.0))
	_figure.position.y = lerpf(_figure.position.y, 0.14 if overcome else 0.0, 1.0 - exp(-delta * 4.0))
	if overcome:
		_who.lie(delta)
		return
	if person.sitting and _speed < 0.2:
		_who.sit(delta)
		return
	_who.walk(_speed if _speed > 0.15 else 0.0, delta)
