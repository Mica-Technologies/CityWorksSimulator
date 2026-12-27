class_name LaneWatch
extends Node
## For the tests: watches every lane that two directions share. No car may touch another there, and none may drive in while
## there is somebody in it from the other end.

var traffic: Traffic
var bad := []                        # what went wrong: [text], each pair of cars once
var most := 0.0                      # the longest any flagged way has stood
var _was := {}                       # where each stood the last time it was looked at, and not before that
var _long := {}
var _seen := {}


static func on(t: Traffic) -> LaneWatch:
	var w := LaneWatch.new()
	w.traffic = t
	t.add_child(w)
	return w


func _physics_process(_d: float) -> void:
	look()


func look() -> void:
	# Who was already past the line when a zone was put up, or before the cars came from another computer, did not drive in.
	var before := _was
	_was = {}
	for f: FlagZone in traffic.flags.values():
		if not f.rules[0].flagged:
			continue
		var all := []
		for r in f.rules:
			all.append_array(traffic.lane(r.lane).cars)
			most = maxf(most, r.wait)
			if r.wait > 100.0 and not _long.has(r):
				_long[r] = true
				print("  somebody has waited long:%s" % stuck(f))
		for i in 2:
			var r := f.rules[i]
			var facing := traffic.lane(r.other.lane).cars.filter(func(c: Traffic.Car) -> bool: return c.s > r.other.hold + 1.0 and c.s - c.length < r.other.out)
			for c: Traffic.Car in traffic.lane(r.lane).cars:
				if before.has(c.uid) and float(before[c.uid]) <= r.hold + 1.0 and c.s > r.hold + 1.0 and not facing.is_empty():
					_note("%d in" % c.uid, "%s drove in against %s (%s; %s)" % [FireKit.an(c.kind), FireKit.an(facing[0].kind), how(c), how(facing[0])])
				_was[c.uid] = c.s
		for i in all.size():
			for k in i:
				if touch(all[i], all[k]):
					_note("%d %d" % [all[k].uid, all[i].uid], "%s (%s) and %s (%s) are in one place" % [FireKit.an(all[i].kind), how(all[i]), FireKit.an(all[k].kind), how(all[k])])


## Everywhere at once, not only in a shared lane.
func everywhere() -> void:
	var cells := {}
	for c in traffic.cars:
		var key := Vector2i(floori(c.pos.x / 16.0), floori(c.pos.z / 16.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for a: Traffic.Car in cells.get(key + Vector2i(dx, dz), []):
					if absf(a.pos.y - c.pos.y) < 3.0 and touch(a, c):
						_note("%d %d" % [mini(a.uid, c.uid), maxi(a.uid, c.uid)], "%s (%s) and %s (%s)" % [FireKit.an(a.kind), how(a), FireKit.an(c.kind), how(c)])
		if not cells.has(key):
			cells[key] = []
		cells[key].append(c)


## Where a car is and what it is doing, for whoever reads the list.
func how(c: Traffic.Car) -> String:
	var where := "lane %d at %.0f of %.0f" % [c.lane, c.s, traffic.lane(c.lane).length] if c.link.is_empty() else "crossing %s from %d to %d, %.0f of %.0f" % [c.link.mv, c.link.from, c.link.to, c.s, c.link.length]
	if not c.link.is_empty():
		var l := traffic.lane(c.link.from)
		where += ", " + ("signal " + l.site.aspect(l.ap, c.link.mv == "L" and l.is_left) if l.site != null and not l.ap.is_empty() else ("stop sign" if l.stops else "no sign")) + (", ran it" if c.run >= 0.0 else "")
	return "%s, %.1f m/s%s%s" % [where, c.v, ", %.1f over" % c.lat if absf(c.lat) > 0.2 else "", ", siren" if c.beacon else ""]


## Who is in the shared lane, and what stands before each: for when nobody gets through.
func stuck(f: FlagZone) -> String:
	var out := ""
	for r in f.rules:
		out += " [%s, let %s, early %s%s%s]" % ["STOP" if r.stop else "SLOW", r.let.keys(), r.early.keys(), ", full" if r.full else "", ", its turn" if r.own else ""]
		var l := traffic.lane(r.lane)
		if not l.cars.is_empty() and l.length - l.cars[0].s < 20.0:
			var c: Traffic.Car = l.cars[0]
			out += " at the corner %s %s for %.0f s, to %s, shown %s, %s;" % [c.kind, how(c), c.stopped, l.next[c.want].mv if c.want >= 0 else "nowhere", l.site.aspect(l.ap, l.is_left) if l.site != null and not l.ap.is_empty() else ("a stop sign" if l.stops else "nothing"), "full beyond" if c.want >= 0 and traffic._full(l.next[c.want], c) else "room beyond"]
			for a: Traffic.Car in traffic._on_node.get(l.to, []):
				out += " in it %s %s for %.0f s;" % [a.kind, how(a), a.stopped]
		for c: Traffic.Car in l.cars:
			if c.s < r.hold - 9.0 or c.s - c.length > r.out + 40.0:
				continue
			out += " %d %s (%s, len %.1f, still for %.0f s" % [c.uid, c.kind, how(c), c.length, c.stopped]
			for o: Array in traffic.obstacles:
				var to: Vector3 = o[0] - c.pos
				var ahead := to.dot(c.course)
				if ahead > 0.0 and ahead < 9.0 and absf(to.dot(Vector3(-c.course.z, 0, c.course.x))) < 2.2:
					out += ", something %.1f ahead and %.1f right, %.2f wide" % [ahead, to.dot(Vector3(-c.course.z, 0, c.course.x)), o[1]]
			for a: Cyclists.Rider in traffic.riders.list:
				var to := a.pos - c.pos
				if to.length() < 14.0 and to.dot(c.course) > 0.0:
					out += ", a bicycle %.1f ahead and %.1f right, %.1f m/s, still for %.0f s" % [to.dot(c.course), to.dot(Vector3(-c.course.z, 0, c.course.x)), a.v, a.stopped]
			if traffic._let_by(c) < 20.0:
				out += ", lets somebody by in %.1f" % traffic._let_by(c)
			out += ", steers for %.2f at %.2f)" % [c.dodge, c.lat]
	return out


func again() -> void:
	bad.clear()
	_was.clear()
	_seen.clear()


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
