class_name LaneWatch
extends Node
## For the tests: watches every lane that two directions share. No car may touch another there, and none may drive in while
## there is somebody in it from the other end.

var traffic: Traffic
var bad := []                        # what went wrong: [text], each pair of cars once
var most := 0.0                      # the longest any flagged way has stood
var _was := {}
var _seen := {}


static func on(t: Traffic) -> LaneWatch:
	var w := LaneWatch.new()
	w.traffic = t
	t.add_child(w)
	return w


func _physics_process(_d: float) -> void:
	look()


func look() -> void:
	for f: FlagZone in traffic.flags.values():
		if not f.rules[0].flagged:
			continue
		var all := []
		for r in f.rules:
			all.append_array(traffic.lane(r.lane).cars)
			most = maxf(most, r.wait)
		for i in 2:
			var r := f.rules[i]
			var facing := traffic.lane(r.other.lane).cars.filter(func(c: Traffic.Car) -> bool: return c.s > r.other.hold + 1.0 and c.s - c.length < r.other.out)
			for c: Traffic.Car in traffic.lane(r.lane).cars:
				if _was.has(c.uid) and float(_was[c.uid]) <= r.hold + 1.0 and c.s > r.hold + 1.0 and not facing.is_empty():
					_note("%d in" % c.uid, "a %s drove in against a %s" % [c.kind, facing[0].kind])
				_was[c.uid] = c.s
		for i in all.size():
			for k in i:
				if touch(all[i], all[k]):
					_note("%d %d" % [all[k].uid, all[i].uid], "a %s and a %s are in one place, at %.0f and %.0f of lanes %d and %d" % [all[i].kind, all[k].kind, all[i].s, all[k].s, all[i].lane, all[k].lane])


func _note(key: String, text: String) -> void:
	if not _seen.has(key):
		_seen[key] = true
		bad.append(text)


static func _wide(c: Traffic.Car) -> float:
	return 1.15 if c.length > 7.0 else 0.92


## Whether two cars are in one place, by their boxes as they are drawn, less a hand's width.
static func touch(a: Traffic.Car, b: Traffic.Car) -> bool:
	var to := Vector2(b.pos.x - a.pos.x, b.pos.z - a.pos.z)
	if to.length() > (a.length + b.length) / 2.0 + 1.0:
		return false
	var da := Vector2(a.dir.x, a.dir.z).normalized()
	var db := Vector2(b.dir.x, b.dir.z).normalized()
	for x: Vector2 in [da, da.orthogonal(), db, db.orthogonal()]:
		var ra := absf(da.dot(x)) * (a.length / 2.0 - 0.1) + absf(da.orthogonal().dot(x)) * (_wide(a) - 0.1)
		var rb := absf(db.dot(x)) * (b.length / 2.0 - 0.1) + absf(db.orthogonal().dot(x)) * (_wide(b) - 0.1)
		if absf(to.dot(x)) >= ra + rb:
			return false
	return true
