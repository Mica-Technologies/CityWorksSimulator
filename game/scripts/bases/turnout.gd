class_name Turnout
extends Node
## An engine leaving its station: the bay door goes up, its lights come on, the crew climbs in, it pulls out over
## the apron and turns into the street, where it is handed to the traffic. Afterwards it is backed in again.

const MUSTER := 14.0                # seconds from the call until it moves
const BACK := 300.0                 # seconds it stays away
const NEAR := 150.0                 # how near the player has to be for any of this to be played out
const AXLE := 2.85                  # from the middle to its front axle, and to the rear one

var dress: BaseDress
var fire: FireRuns
var tested := false                 # played out in a test too
var state := ""                     # "", muster, out, street, away, home
var rig := {}
var _stage: Stage
var _t := 0.0
var _door: BayDoor
var _path := PackedVector3Array()
var _cum := PackedFloat32Array()
var _s := 0.0
var _v := 0.0
var _start := []                    # [lane, how far along it, the route, where to]
var _trail := PackedFloat32Array()
var _shown := false                 # somebody else plays this one out, and we are shown it
var _to := Transform3D.IDENTITY


## The station that answers a call at `door`, if its building stands and the player is there to see it.
func house(door: Vector3) -> Stage:
	if state != "" or GameState.automated and not tested:
		return null
	var best: Premises.Place = null
	var least := INF
	for p in dress.game.main.premises.places:
		if p.d.plan == "fire_station" or p.id == Maps.at("headquarters"):
			var d: float = p.gap(door)
			if d < least:
				least = d
				best = p
	if best == null or not best.awake or not dress.stages.has(best.id) or best.gap(dress.game.main.premises.focus) > NEAR:
		return null
	return dress.stages[best.id]


## Sends an engine out of a house, into a lane [id, along it, route, goal].
func go(from: Stage, start: Array) -> bool:
	var mine: Array = from.rigs.filter(func(r: Dictionary) -> bool: return r.kind == "engine" and not r.out and not r.get("player", false))
	if mine.is_empty():
		return false
	_stage = from
	rig = mine[0]
	_start = start
	_lay_path()
	state = "muster"
	_t = MUSTER
	_door = _door_of(from)
	if _door:
		_door.want = true
	return true


## Straight out of the bay, then round into the lane.
func _lay_path() -> void:
	var p := _stage.place
	var l := fire.traffic.lane(_start[0])
	var at: Array = Traffic.along(l.pts, l.cum, _start[1])
	var to: Vector3 = at[0]
	var way: Vector3 = at[1]
	var a: Vector3 = rig.node.global_position
	var out := Vector3(a.x, a.y, p.at(0, 0, rig.z + 19.5).z)
	var reach := clampf(out.distance_to(to) * 0.55, 5.0, 14.0)
	_path = PackedVector3Array([a - Vector3(0, 0, AXLE), a, a + Vector3(0, 0, AXLE)])
	for i in range(1, 13):
		_path.append((a + Vector3(0, 0, AXLE)).lerp(out, i / 12.0))
	for i in range(1, 25):
		_path.append(out.bezier_interpolate(out + Vector3(0, 0, reach), to - way * reach, to, i / 24.0))
	_path.append(to + way * AXLE)
	_path.append(to + way * (AXLE + 1.0))
	_cum = PackedFloat32Array([0.0])
	for i in range(1, _path.size()):
		_cum.append(_cum[-1] + _path[i].distance_to(_path[i - 1]))
	_s = AXLE


## The middle of the rig on its path: both axles stay on it, near enough.
func _pose() -> void:
	var f: Vector3 = Traffic.along(_path, _cum, _s + AXLE)[0]
	var r: Vector3 = Traffic.along(_path, _cum, _s - AXLE)[0]
	rig.node.global_transform = Transform3D(Basis.looking_at((f - r).normalized(), Vector3.UP), (f + r) / 2.0)


func _end() -> float:
	return _cum[-1] - 1.0 - AXLE


## Somebody stands in its way.
func _blocked(back: bool) -> bool:
	var g := dress.game
	for q: Vector3 in [g.player.global_position, g.truck.global_position]:
		var to: Vector3 = rig.node.global_basis.inverse() * (q - rig.node.global_position)
		var r := 1.7 if q == g.player.global_position else 2.9
		if absf(to.x) < r and (to.z if back else -to.z) > 3.0 and (to.z if back else -to.z) < 8.5 + r and absf(to.y) < 3.0:
			return true
	return false


## The building is gone, or the game was begun anew.
func drop() -> void:
	if not rig.is_empty() and is_instance_valid(rig.node):
		rig.out = false
		rig.node.visible = true
		rig.node.transform = rig.home
		_solid(true)
	if is_instance_valid(_door):
		_door.want = false
	rig = {}
	state = ""
	_shown = false
	fire.rolling = null


# ---------------------------------------------------------------- for others in the city

## How it stands, for those who are shown it: [station, which engine, state, where, door open, siren].
func seen() -> Array:
	if state == "" or _shown or not is_instance_valid(rig.get("node")):
		return []
	return [_stage.place.id, _stage.rigs.find(rig), state, rig.node.global_transform, _door != null and _door.want, fire.wail]


## Shows what somebody else plays out. Nothing: it is over.
func follow(d: Array) -> void:
	if d.size() < 6 or not dress.stages.has(d[0]) or int(d[1]) < 0 or int(d[1]) >= dress.stages[d[0]].rigs.size():
		if _shown:
			drop()
		return
	var from: Stage = dress.stages[d[0]]
	var r: Dictionary = from.rigs[int(d[1])]
	if not _shown or not is_same(r, rig):
		drop()
		_shown = true
		_stage = from
		rig = r
		_door = _door_of(from)
		_to = rig.node.global_transform
	var was := state
	state = d[2]
	rig.out = state != "muster"
	rig.node.visible = state != "away"
	_solid(state != "away")
	fire.rolling = rig.node if state in ["muster", "out"] else null
	fire.wail = d[5]
	if _door:
		_door.want = d[4]
	_to = d[3]
	if was == "away" or was == "":
		rig.node.global_transform = _to


func _door_of(from: Stage) -> BayDoor:
	var out: BayDoor = null
	for d: Node in from.root.get_children():
		if d is BayDoor and absf(d.position.x - rig.node.position.x) < 1.0 and (out == null or d.position.z > out.position.z):
			out = d
	return out


func _solid(on: bool) -> void:
	for b: CollisionShape3D in rig.node.find_children("*", "CollisionShape3D", true, false):
		b.disabled = not on


func _process(delta: float) -> void:
	if state == "":
		return
	if not is_instance_valid(rig.node) or not dress.stages.has(_stage.place.id):
		rig = {}
		state = ""
		_shown = false
		fire.rolling = null
		return
	if _shown:
		rig.node.global_transform = rig.node.global_transform.interpolate_with(_to, 1.0 - exp(-delta * 10.0))
		return
	_t -= delta
	match state:
		"muster":
			fire.rolling = rig.node
			fire.wail = false
			if _t <= 0.0 and (_door == null or _door.open > 0.98 or _t < -8.0):
				state = "out"
				rig.out = true
				_v = 0.0
		"out":
			var left := _end() - _s
			var top := 3.2 if _s < 16.0 else 6.5
			_v = move_toward(_v, 0.0 if _blocked(false) else top, delta * (5.0 if _blocked(false) else 1.3))
			_s = minf(_end(), _s + _v * delta)
			fire.wail = _s > 10.0
			_pose()
			if left <= 0.05 and fire.take(_start, _v):
				rig.node.visible = false
				_solid(false)
				fire.rolling = null
				state = "away"
				_t = BACK
		"away":
			if _t < BACK - 10.0 and _door and _door.want and _t > 0.0:
				_door.want = false
			if _t <= 0.0 and fire.engine == null:
				_come_back()
		"home":
			if _door and _door.open < 0.98 and _t > -10.0:
				return
			var slow := 0.9 if _s < 9.0 else 2.2
			_v = move_toward(_v, 0.0 if _blocked(true) else slow, delta * (4.0 if _blocked(true) else 0.8))
			_s = maxf(AXLE, _s - _v * delta)
			_pose()
			if _s <= AXLE:
				rig.node.transform = rig.home
				rig.out = false
				if _door:
					_door.want = false
				rig = {}
				state = ""


## It is put back while nobody looks; somebody near then sees it back in.
func _come_back() -> void:
	var g := dress.game
	var cam := g.get_viewport().get_camera_3d()
	var street: Vector3 = _path[-1]
	if cam and cam.global_position.distance_to(street) < 130.0 and cam.is_position_in_frustum(street + Vector3(0, 1.5, 0)):
		return
	for c in fire.traffic.cars:
		if c.pos.distance_to(street) < 14.0:
			return
	rig.node.visible = true
	_solid(true)
	state = "home"
	_t = 0.0
	_v = 0.0
	_s = _end()
	_pose()
	if _door:
		_door.want = true


## What cars have to stop for while it crosses the walk and turns.
func obstacles() -> Array:
	if state not in ["out", "home"] or _s < 16.0:
		return []
	var t: Transform3D = rig.node.global_transform
	return [-3.4, 0.0, 3.4].map(func(z: float) -> Array: return [t * Vector3(0, 0, z), 1.5])
