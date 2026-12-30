class_name Npc
extends Node3D

## One person drawn from their Crowd record: someone who walks, sits at a desk, stands
## about, hurries out and lies where smoke overcame them. It follows the model smoothly between
## the fire model's quarter-second steps. It has no body to bump into: the player walks through it, and nobody who goes by
## pushes them off their spot or comes between a tool and what it is held on. Where there is room they step round the
## player. Only the figure does: the record goes where it would have gone, so a seed gives the same day all the same.

const BERTH := 0.75                 # metres kept from the middle of the player
const AHEAD := 1.9                  # and how far before the player somebody begins to step aside

var person: Dictionary
var _figure: Node3D
var _who: Human
var _last := Vector3.INF
var _at := Vector3.INF              # where the record has them, smoothed
var _aside := Vector3.ZERO
var _side := 0.0                    # the side they have chosen: 1 right, -1 left, 0 not yet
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
	global_position = person.pos
	rotation.y = person.yaw


## Whether there is a body to see: it is made on another thread.
func there() -> bool:
	return _who != null and _who.ready_


## Across a building nobody makes out a shadow on its floor, and a school has a hundred and fifty of them to draw.
func throw_shadow(on: bool) -> void:
	if _who and _who.shade != on:
		_who.shade = on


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
## `eye` is the player's, or INF when they are nowhere near.
func sync(delta: float, eye := Vector3.INF) -> void:
	var target: Vector3 = person.pos
	if _at == Vector3.INF:
		_at = global_position
	if _at.distance_to(target) > 2.5:
		_at = target
		_aside = Vector3.ZERO
	else:
		_at = _at.lerp(target, 1.0 - exp(-delta * 10.0))
	if eye != Vector3.INF or _aside != Vector3.ZERO:
		_step_aside(delta, eye, target)
	global_position = _at + _aside
	rotation.y = lerp_angle(rotation.y, person.yaw, 1.0 - exp(-delta * 8.0))
	if _last != Vector3.INF and delta > 0.0:
		var v := Vector2(global_position.x - _last.x, global_position.z - _last.z).length() / delta
		_speed = lerpf(_speed, v, 1.0 - exp(-delta * 6.0))
	_last = global_position
	_pose(delta)


func _step_aside(delta: float, eye: Vector3, target: Vector3) -> void:
	var want := Vector3.ZERO
	var d := (_at - eye) * Vector3(1, 0, 1)
	var up := eye.y - _at.y
	if eye != Vector3.INF and d.length() < AHEAD and up > 0.5 and up < 2.2 and person.act != Crowd.Act.OVERCOME and not person.sitting:
		var way := (target - _at) * Vector3(1, 0, 1)
		if way.length() < 0.01:
			# Somebody who stands there makes room when the player comes right up to them.
			if d.length() < BERTH and d.length() > 0.01:
				want = _as_far(d.normalized() * (BERTH - d.length()))
		else:
			way = way.normalized()
			var right := way.cross(Vector3.UP)
			var off := d.dot(right)
			if absf(off) < BERTH or _side != 0.0:
				if _side == 0.0:
					# Whichever side has more room right beside the player, where they will pass.
					_side = 1.0 if off >= 0.0 else -1.0
					var by := way * -d.dot(way)
					var full := right * (_side * BERTH - off)
					var there := _as_far(full, by).length()
					if there < full.length() - 0.05 and _as_far(right * (-_side * BERTH - off), by).length() > there:
						_side = -_side
				# With too little room they go as far aside as they can, and the rest of the way right through.
				want = _as_far(right * (_side * maxf(BERTH, off * _side) - off) * smoothstep(AHEAD, BERTH, absf(d.dot(way))))
	else:
		_side = 0.0
	_aside = _aside.lerp(want, 1.0 - exp(-delta * 9.0))
	if want == Vector3.ZERO and _aside.length() < 0.01:
		_aside = Vector3.ZERO


## As much of a step aside as there is room for before a wall or a shelf.
func _as_far(step: Vector3, along := Vector3.ZERO) -> Vector3:
	var far := step.length()
	if far < 0.05:
		return step
	var way := step / far
	var from := _at + along + Vector3(0, 0.9, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * (far + 0.25), 1))
	return step if hit.is_empty() else way * clampf(from.distance_to(hit.position) - 0.25, 0.0, far)


func _pose(delta: float) -> void:
	if person.ext != "" and _carry == null:
		_take_up()
	if _carry:
		_carry.visible = person.ext != ""
		_carry.position = to_local(_who.hand()) + Vector3(0, -0.05, 0)
		_jet.visible = person.spraying and person.ext != ""
		if _jet.visible:
			_jet.scale = Vector3.ONE * Dice.looks.randf_range(0.9, 1.1)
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
