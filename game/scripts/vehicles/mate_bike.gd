class_name MateBike
extends Node3D
## Another player's work bicycle, as it is seen from here: under them, or on its stand where they left it.

var riding := false
var pace := 0.0
var _way := Glide.make(Transform3D.IDENTITY, 1.2)
var _bars := 0.0
var _lean := 0.0
var _up: Bicycle                    # with them on it
var _left: Bicycle                  # on its stand
var _seed := 0


static func of(seed_: int) -> MateBike:
	var m := MateBike.new()
	m._seed = seed_
	m.top_level = true
	m.visible = false
	return m


func pose(p: Array) -> void:
	if p.is_empty():
		riding = false
		visible = false
		return
	_way.aim(p[0])
	riding = p[1]
	pace = p[2]
	_bars = p[3]
	_lean = p[4]
	if not visible or _way.goal.origin.distance_to(global_position) > 12.0:
		_way.jump(p[0])
		global_transform = _way.at
	visible = true
	if riding and _up == null:
		var h := Human.make(_seed, "worker")
		h.look.hat = "cycle"
		h.look.cap = Color(0.9, 0.9, 0.88)
		if h.look.hair_style in ["afro", "bun", "curly"]:
			h.look.hair_style = "short"
		_up = Bicycle.of_work(h)
		add_child(_up)
	if not riding and _left == null:
		_left = Bicycle.of_work()
		add_child(_left)
		_left.park()
	if _up:
		_up.visible = riding
	if _left:
		_left.visible = not riding


func _process(delta: float) -> void:
	if not visible:
		return
	global_transform = _way.step(delta)
	if riding and _up:
		_up.ride(delta, pace, pace > 1.0, _lean, _bars, GameState.night > 0.05, absf(pace) < 0.15)
