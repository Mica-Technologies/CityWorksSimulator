class_name BusLookout
extends RefCounted
## Whether a hard stop was the driver's own doing. It keeps an eye on what is in front of the bus, and knows a moment
## later who came into its way with too little room for a gentle stop: a car that cut in, one ahead that stood on its
## brakes, somebody who stepped off the sidewalk.

const FAR := 45.0                    # metres ahead that it looks
const GENTLE := 2.2                  # m/s2: what the ordinary brake does with people standing
const FRESH := 2.2                   # seconds for which somebody has only just come into the way
const KEEP := 2.5                    # and for which it is remembered
const REACT := 0.8                   # seconds before a foot is on the brake
const APART := 1.8                   # seconds behind the one ahead that is a good distance
const SIDE := 0.5                    # m/s across the way of the bus that is coming into it, not standing there

var bus: CityBus
var traffic: Traffic
var peds: Pedestrians
var why := ""                        # "cut", "ahead" or "walk": who made the last stop a hard one
var _now := 0.0
var _t := 0.0
var _when := -99.0
var _seen := {}                      # who -> [since when in the way, when last seen, came from the side, most speed, when, room then]


func tick(delta: float) -> void:
	_now += delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	if bus.speed < 2.0:
		_seen.clear()
		return
	var nose := bus.global_transform * Vector3(0, 0, bus.rig.nose())
	for c: Traffic.Car in traffic.cars:
		var d := c.pos - nose
		if absf(d.x) < FAR and absf(d.z) < FAR and absf(d.y) < 4.0:
			see(c.uid, c.pos, c.dir * c.v, c.dir, c.length * 0.5, 0.95)
	if peds:
		for w: Pedestrians.Walker in peds.list:
			if w.stage != 2:
				continue
			var d := w.node.global_position - nose
			if absf(d.x) < FAR and absf(d.z) < FAR:
				var way := -w.node.global_basis.z
				see(-w.node.get_instance_id(), w.node.global_position, way * w.pace, way, 0.3, 0.3)
	for k: int in _seen.keys():
		if _now - float(_seen[k][1]) > 0.35:
			_seen.erase(k)


## Somebody near: where, how fast they go, which way they face, half their length and half their width.
func see(who: int, at: Vector3, v: Vector3, dir: Vector3, long: float, wide: float) -> void:
	var h := -bus.global_basis.z
	var r := h.cross(Vector3.UP)
	var d := at - bus.global_transform * Vector3(0, 0, bus.rig.nose())
	var gap := d.dot(h) - absf(dir.dot(h)) * long - absf(dir.dot(r)) * wide
	var side := absf(d.dot(r)) - absf(dir.dot(r)) * long - absf(dir.dot(h)) * wide
	if side > BusRig.W + 0.2 or gap > FAR or d.dot(h) < 0.0:
		return
	var fast := v.dot(h)
	if not _seen.has(who):
		_seen[who] = [_now, _now, false, fast, _now, gap]
	var q: Array = _seen[who]
	q[1] = _now
	# In a turn everybody seems to come from the side: there the driver has to look.
	if absf(v.dot(r)) > SIDE and absf(bus.steer) < 0.12:
		q[2] = true
	if fast >= float(q[3]) - 0.3 or _now - float(q[4]) > 3.0:
		q[3] = fast
		q[4] = _now
		q[5] = gap
	var room := maxf(0.3, gap - 1.5)
	var near := maxf(0.0, bus.speed - maxf(0.0, fast))
	if q[2] and _now - float(q[0]) < FRESH and near * near / (2.0 * room) > GENTLE:
		_when = _now
		why = "walk" if who < 0 else "cut"
		return
	# The one ahead stands on its brakes, and the bus had kept its distance.
	var drop := float(q[3]) - fast
	var rate := drop / maxf(0.05, _now - float(q[4]))
	if drop > 1.5 and rate > 3.0 and float(q[5]) > APART * bus.speed:
		var left := room - REACT * bus.speed + maxf(0.0, fast) * maxf(0.0, fast) / (2.0 * rate)
		if bus.speed * bus.speed / (2.0 * maxf(0.3, left)) > GENTLE:
			_when = _now
			why = "ahead"


## Whether somebody stands or drives right ahead, no farther off than `most` metres.
func behind_somebody(most: float) -> bool:
	var h := -bus.global_basis.z
	var r := h.cross(Vector3.UP)
	var nose := bus.global_transform * Vector3(0, 0, bus.rig.nose())
	for c: Traffic.Car in traffic.cars:
		var d := c.pos - nose
		if d.dot(h) > 0.0 and d.dot(h) - c.length * 0.5 < most and absf(d.dot(r)) < BusRig.W + 0.6 and absf(d.y) < 4.0:
			return true
	return false


## Whether a gentle stop would not have done just now, through no fault of the driver.
func forced() -> bool:
	return _now - _when < KEEP
