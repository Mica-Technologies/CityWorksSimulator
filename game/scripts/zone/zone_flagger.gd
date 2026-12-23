class_name ZoneFlagger
extends Node3D
## Somebody else with a paddle, at one end of a street that is down to one lane. Shows what the rule for that end says:
## STOP with a palm up, or SLOW and a wave.

var rule: FlagZone.Rule
var _who: Human
var _paddle: Node3D
var _turn := 0.0
var _t := 0.0


static func make(parent: Node3D, at: Vector3, face: Vector3, seed_: int, r: FlagZone.Rule) -> ZoneFlagger:
	var f := ZoneFlagger.new()
	f.rule = r
	parent.add_child(f)
	f.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP), at)
	f._who = Human.make(seed_, "worker")
	f.add_child(f._who)
	f._paddle = ZoneModels.paddle()
	f.add_child(f._paddle)
	return f


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	# From far away the paddle is all there is to see, and it turns only now and then.
	var close := cam != null and cam.global_position.distance_squared_to(global_position) < 6400.0
	var to := 0.0 if rule.stop else PI
	if not close and _turn == to:
		return
	_turn = move_toward(_turn, to, delta * 7.0)
	if _who.skel != null:
		_who.stand(delta)
		_who._to(Human.ARM_R, 1.35, 0.0, 0.35)
		_who._to(Human.FORE_R, 0.12)
		if rule.stop:
			_who._to(Human.ARM_L, 1.75, 0.0, -0.45)
			_who._to(Human.FORE_L, 0.35)
		else:
			_who._to(Human.ARM_L, 0.75, 0.0, -0.55 + 0.28 * sin(_t * 4.0))
			_who._to(Human.FORE_L, 0.9 + 0.5 * sin(_t * 4.0))
		_paddle.global_position = _who.hand() + Vector3(0, 0.77, 0)
	else:
		_paddle.position = Vector3(0.34, 2.0, -0.5)
	_paddle.rotation.y = _turn
