class_name TowWatch
extends Node
## For the tests: watches the traffic around a tow scene. No car may be in one place with another, with the truck or with
## a car that is being hauled.

const NEAR := 60.0

var trade: TowTrade
var bad := []                        # what went wrong: [text], each pair once
var passed := {}                     # the cars that came by
var _seen := {}
var _n := 0


static func on(c: TowTrade) -> TowWatch:
	var w := TowWatch.new()
	w.trade = c
	c.add_child(w)
	return w


func _physics_process(_d: float) -> void:
	_n += 1
	if _n % 4 or trade.active.is_empty() or not trade.ready_() or trade.at_yard(trade.truck.global_position) or trade.game._moving:
		return
	var here: Vector3 = trade.active.at
	var near: Array = trade.game.main.traffic.cars.filter(func(c: Traffic.Car) -> bool: return Vector2(c.pos.x - here.x, c.pos.z - here.z).length() < NEAR and absf(trade.place_of(c.pos).y) < 14.0)
	var still := [_box("the truck", trade.truck.to_global(Vector3(0, 0, 0.6 + trade.truck.slide / 2.0)), -trade.truck.global_basis.z, 9.2 + trade.truck.slide)]
	for c in trade.cases:
		if is_instance_valid(c) and is_instance_valid(c.car) and c.where == "road" and not c.over():
			still.append(_box("the wreck", c.car.global_position, -c.car.global_basis.z, c.car.length - 0.3))
	for i in near.size():
		var a: Traffic.Car = near[i]
		if a.v > 1.0:
			passed[a.uid] = true
		for k in i:
			# How cars cross each other at a corner is not up to the tow: that is told, and does not fail.
			if (not a.link.is_empty() or not near[k].link.is_empty()) and LaneWatch.touch(a, near[k]):
				var key := "x %d %d" % [mini(a.uid, near[k].uid), maxi(a.uid, near[k].uid)]
				if not _seen.has(key):
					_seen[key] = true
					print("  at the corner: %s and %s are in one place" % [_say(a), _say(near[k])])
			elif LaneWatch.touch(a, near[k]):
				_note("%d %d" % [mini(a.uid, near[k].uid), maxi(a.uid, near[k].uid)], "%s and %s are in one place, %s, at %s" % [_say(a), _say(near[k]), "going the same way" if a.dir.dot(near[k].dir) > 0.0 else "head on", trade.place_of(a.pos)])
		for q: Traffic.Car in still:
			if LaneWatch.touch(a, q):
				_note("%d %s" % [a.uid, q.kind], "%s is in one place with %s, at %s" % [_say(a), q.kind, trade.place_of(a.pos)])


func _say(c: Traffic.Car) -> String:
	return "a %s in lane %d%s (%.1f m/s, %.1f m to the side%s)" % [c.kind, c.lane, ", closed" if trade.game.main.traffic.closed.has(c.lane) else "", c.v, c.lat, ", crossing" if not c.link.is_empty() else ""]


static func _box(what: String, at: Vector3, way: Vector3, long: float) -> Traffic.Car:
	var c := Traffic.Car.new()
	c.kind = what
	c.pos = at
	c.dir = (way * Vector3(1, 0, 1)).normalized()
	c.length = long
	return c


func _note(key: String, text: String) -> void:
	if not _seen.has(key):
		_seen[key] = true
		bad.append(text)
