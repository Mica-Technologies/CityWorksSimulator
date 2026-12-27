class_name EngineMate
extends Node3D
## One of the crew. Follows on foot, waits where told, or walks to a place and does a job there.

signal there(m: EngineMate)

var name_ := ""
var role := ""
var game: Game
var order := "follow"                # follow, hold, or go
var goal := Vector3.INF
var body: Human
var point: Usable
var back := 1.9                      # how far behind the player they keep
var _path := PackedVector3Array()
var _house: Premises.Place           # the building they are in, looked up with the way
var _t := 0.0
var _door_t := 0.0
var _v := 0.0
var _far := 0.0


static func make(g: Game, who: String, what: String, seed_: int, act: Callable, hint: Callable) -> EngineMate:
	var m := EngineMate.new()
	m.game = g
	m.name_ = who
	m.role = what
	m.body = Human.make(seed_, "firefighter")
	m.add_child(m.body)
	m.point = Usable.make(m, Vector3(0, 1.1, 0), Vector3(0.5, 1.5, 0.5), "%s, %s" % [who, what], act.bind(m), hint.bind(m))
	return m


func send(to: Vector3) -> void:
	order = "go"
	goal = to
	_t = 0.0


## Comes up behind the player, whatever was in the way.
func catch_up() -> void:
	var p := game.player
	var at := p.global_position + p.global_basis.z * 1.2
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP, at + Vector3.UP, 1, [p.get_rid()])
	global_position = p.global_position if not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty() else at
	_t = 0.0


## The building whose floor plan covers a place, or null.
func _in(at: Vector3) -> Premises.Place:
	for p: Premises.Place in game.main.premises.places:
		if p.ready and p.gap(at) < 1.0 and p.fire.nav_ready():
			return p
	return null


func _find(to: Vector3) -> void:
	_path = PackedVector3Array([to])
	var p := _in(to)
	if p == null:
		p = _in(global_position)
	_house = p
	if p:
		var way := p.fire.crowd.path(global_position, to)
		if way.size() > 1 and way[-1].distance_to(to) < 6.0:
			_path = way.slice(1)
			if _path.is_empty() or _path[-1].distance_to(to) < 3.0 or p.gap(to) > 0.0:
				_path.append(to)


func _process(delta: float) -> void:
	if not visible:
		return
	var me := global_position
	var to := goal
	var near := 0.5
	if order == "follow":
		to = game.player.global_position
		near = back
	_far = Vector2(to.x - me.x, to.z - me.z).length() if to.is_finite() and order != "hold" else 0.0
	if order == "follow" and _far > 70.0:
		# Left far behind: they rode with the engine.
		global_position = to + game.player.global_basis.z * 2.0
		return
	if order == "hold" or _far < near:
		_v = 0.0
		body.stand(delta)
		if order == "go":
			order = "hold"
			there.emit(self)
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.7
		_find(to)
	while _path.size() > 1 and Vector2(_path[0].x - me.x, _path[0].z - me.z).length() < 0.35:
		_path.remove_at(0)
	var step := _path[0] - me
	step.y = 0.0
	_v = move_toward(_v, 3.4 if _far > 6.0 else 1.7, delta * 3.0)
	if step.length() > 0.02:
		me += step.limit_length(_v * delta)
		var y: float = game.main.world.ground(me, me.y, me.y + 1.2)
		# On stairs and floors above, the way itself knows the height.
		me.y = lerpf(global_position.y, _path[0].y if absf(_path[0].y - y) > 1.5 else y, minf(1.0, delta * 8.0))
		global_position = me
		rotation.y = lerp_angle(rotation.y, atan2(-step.x, -step.z), 1.0 - exp(-delta * 8.0))
	body.walk(_v, delta)
	_door_t -= delta
	if _house and _house.ready and _door_t <= 0.0:
		_door_t = 0.2
		for d: Variant in _house.fire.crowd.doors:
			if is_instance_valid(d) and not d.is_open and d._middle().distance_to(me + Vector3.UP) < 1.4 and not d.has_meta("jammed"):
				d.open_for(me)
