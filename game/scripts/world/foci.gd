class_name Foci
extends RefCounted
## The other places where the city has to run besides the one where this player is: on the computer that runs the
## streets for others, wherever they are. The world, the signals and the traffic share one of these. Each keeps a
## `focus` of its own for the player here, whose surroundings are also drawn. The list is empty for one who plays alone.

class Other:
	var id := 0
	var at := Vector3.ZERO
	var facing := Vector3.FORWARD
	var fresh := FRESH              # seconds left in which their streets fill up quickly
	var near: Array = []            # the lanes that are theirs alone: see Traffic
	var sum := 0.0
	var count := 0

const FRESH := 4.0
const JUMP := 250.0

var list: Array[Other] = []


## Somebody is there now.
func put(id: int, at: Vector3, facing: Vector3) -> void:
	for o in list:
		if o.id == id:
			if o.at.distance_squared_to(at) > JUMP * JUMP:
				o.fresh = FRESH
			o.at = at
			o.facing = facing
			return
	var o := Other.new()
	o.id = id
	o.at = at
	o.facing = facing
	list.append(o)


## Only these are left.
func keep(ids: Array) -> void:
	for i in range(list.size() - 1, -1, -1):
		if list[i].id not in ids:
			list.remove_at(i)


## How far a place is from the nearest of all, `here` included, on the map.
func gap(p: Vector3, here: Vector3) -> float:
	var x := p.x - here.x
	var z := p.z - here.z
	if list.is_empty():
		return sqrt(x * x + z * z)
	var best := x * x + z * z
	for o in list:
		x = p.x - o.at.x
		z = p.z - o.at.z
		best = minf(best, x * x + z * z)
	return sqrt(best)


## Which of them a place is nearest to; null when that is `here`.
func whose(p: Vector3, here: Vector3) -> Other:
	var best := Vector2(p.x - here.x, p.z - here.z).length_squared()
	var out: Other = null
	for o in list:
		var d := Vector2(p.x - o.at.x, p.z - o.at.z).length_squared()
		if d < best:
			best = d
			out = o
	return out


func nearest(p: Vector3, here: Vector3) -> Vector3:
	var o := whose(p, here) if not list.is_empty() else null
	return o.at if o else here


## One of them all, each as often as any other: [where, which way they look].
func any(here: Vector3, facing: Vector3, x: float) -> Array:
	var i := int(x * (list.size() + 1))
	return [list[i].at, list[i].facing] if i < list.size() else [here, facing]


## Whether a thing may come or go there without anybody seeing it: `least` metres off, and out of view unless
## it is `far` away.
func unseen(p: Vector3, here: Vector3, facing: Vector3, least: float, far: float, cone := 0.35) -> bool:
	if not _unseen(p, here, facing, least, far, cone):
		return false
	for o in list:
		if not _unseen(p, o.at, o.facing, least, far, cone):
			return false
	return true


static func _unseen(p: Vector3, at: Vector3, facing: Vector3, least: float, far: float, cone: float) -> bool:
	var away := Vector2(p.x - at.x, p.z - at.z)
	var d := away.length()
	return d >= least and (d >= far or away.dot(Vector2(facing.x, facing.z)) <= cone * d)
