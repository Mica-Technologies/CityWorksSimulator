class_name BucketSpot
extends RefCounted
## Where to leave the bucket truck for work up in the air: the nearest place from which the boom gets there, and from which the
## cones can keep cars out from under it. It lays the zone out in thought at one place after another, best first.

const DEAR := {"": 0.0, "flag": 15.0, "turns": 15.0, "ahead": 40.0, "tight": 1000.0}   # what a zone costs, in meters farther away
const MOST := 24                     # places looked at, and more only while none of them will do
const LAST := 80
const ROOM := Vector3(2.5, 1.4, 8.6)


## [where, which way it faces, what came of it], or nothing. `to` is the work and `high` where the bucket is then. With a tree
## it takes a frame for each place, and with `rest` that many seconds between two, for somebody who plays on meanwhile.
static func find(truck: Truck, to: Vector3, high: Vector3, tree: SceneTree = null, rest := 0.0) -> Array:
	var best := []
	var least := 1e9
	var seen: Array[Vector3] = []
	for q: Array in _places(truck, to):
		if q[0] >= least or seen.size() >= (LAST if least >= DEAR.tight else MOST):
			break
		if seen.any(func(p: Vector3) -> bool: return p.distance_to(q[1]) < 3.5) or not _fits(truck, q[1], q[2]):
			continue
		seen.append(q[1])
		var how := BucketZone.trial(truck, q[1], q[2], high)
		var cost: float = q[0] + DEAR[how]
		if cost < least:
			least = cost
			best = [q[1], q[2], how]
		if tree:
			if rest > 0.0:
				await tree.create_timer(rest).timeout
			else:
				await tree.process_frame
			if not is_instance_valid(truck):
				return []
	return best


## Every place in reach, the best first: [cost, where, which way]. At the curb, beside the parked cars, or in the lane itself,
## also on past its end into the junction, which is where many signal heads hang.
static func _places(truck: Truck, to: Vector3) -> Array:
	var t := truck.traffic
	var out := []
	for e: Array in t._near:
		var l := t.lane(e[0])
		if absf(l.pts[0].y - to.y) > 14.0 and absf(l.pts[-1].y - to.y) > 14.0:
			continue
		# Beside a lane that is only for turning right it is the lane at the curb, up to where that one begins.
		var last := l.length
		if l.right >= 0:
			var bay := t.lane(l.right)
			last = bay.starts - 6.0 if bay.starts > 0.0 and bay.right < 0 else 0.0
		var a := -Game.OUT
		while a <= l.length + Game.OUT:
			var s := a
			a += 2.0
			var on: Array = Traffic.along(l.pts, l.cum, clampf(s, 0.0, l.length))
			var h := Vector3(on[1].x, 0, on[1].z).normalized()
			var mid: Vector3 = on[0] + h * (s - clampf(s, 0.0, l.length))
			if Vector2(mid.x - to.x, mid.z - to.z).length() > Truck.REACH + 2.0:
				continue
			for over: float in [1.5, -0.6, 0.0]:
				if over != 0.0 and (s < 5.0 or s > last - 5.0):
					continue
				var at := mid + h.cross(Vector3.UP) * over
				var far := Vector2(at.x - to.x, at.z - to.z).length()
				if far > Truck.REACH - 0.5 or far < 1.0:
					continue
				var cost := far + (6.0 if far > Truck.REACH - 2.5 else 0.0) + (0.0 if over > 0.0 else 12.0 if over < 0.0 else 20.0)
				if far < 3.0:
					cost += 8.0          # the boom gets there, only not as handily
				if s < 5.0 or s > l.length - 3.0:
					cost += 8.0
				out.append([cost, at, h])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return out


## Whether nothing stands there. Cars that only drive by make room.
static func _fits(truck: Truck, at: Vector3, h: Vector3) -> bool:
	at.y = truck.world.ground(at, at.y, at.y + 2.0)
	var b := BoxShape3D.new()
	b.size = ROOM
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	var out: Array[RID] = [truck.get_rid()]
	for c in truck.traffic._boxes:
		out.append(c.get_rid())
	q.exclude = out
	q.transform = Transform3D(Basis.looking_at(h, Vector3.UP), at + Vector3(0, 1.3, 0))
	return truck.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
