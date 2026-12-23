class_name FireParty
extends Node3D
## Two firefighters off the engine. They walk in by the front door, read the panel, and walk back.

const PACE := 1.35
const LOOK := 14.0                  # seconds they stand at the panel

var place: Premises.Place
var world: World
var done := false
var _way := PackedVector3Array()
var _long := 0.0
var _who: Array = []                # [figure, metres along the way, going back, seconds still to stand]
var _shut := []                     # doors to close behind them


func setup(p: Premises.Place, w: World, from: Vector3) -> FireParty:
	place = p
	world = w
	var crowd := p.fire.crowd
	var panel := FireFaults.of_kind(p, ["panel"])
	if crowd == null or panel.is_empty():
		done = true
		return self
	var at := p.fire.crowd._front_of(panel[0])
	var in_ := crowd.path(from, at)
	if in_.size() < 2 or in_[-1].distance_to(at) > 2.5:
		done = true
		return self
	_way = PackedVector3Array([from])
	_way.append_array(in_)
	_long = Crowd.path_length(_way)
	for i in 2:
		var h := Human.make(hash(p.id) + i * 7 + 3, "firefighter")
		add_child(h)
		_who.append([h, -1.7 * i, false, LOOK + i * 1.5])
	return self


func _process(delta: float) -> void:
	if done:
		return
	var home := 0
	for q: Array in _who:
		var h: Human = q[0]
		var stop := _long - (0.0 if q == _who[0] else 1.3)
		var v := PACE
		if not q[2] and q[1] >= stop:
			v = 0.0
			q[3] -= delta
			q[2] = q[3] <= 0.0
		elif q[2] and q[1] <= 0.0:
			h.visible = false
			home += 1
			continue
		q[1] += (-v if q[2] else v) * delta
		var at := _along(q[1])
		var on := _along(q[1] + (-0.4 if q[2] else 0.4)) - at
		at.y = world.ground(at, at.y, at.y + 1.6)
		h.visible = q[1] > 0.0
		h.global_position = at
		if Vector2(on.x, on.z).length() > 0.05:
			h.rotation.y = lerp_angle(h.rotation.y, atan2(-on.x, -on.z), 1.0 - exp(-delta * 7.0))
		if v > 0.0:
			h.walk(v, delta)
			_doors(at)
		else:
			h.stand(delta)
	for d: Variant in _shut.duplicate():
		if not is_instance_valid(d):
			_shut.erase(d)
		elif _who.all(func(q: Array) -> bool: return q[0].global_position.distance_to(d._middle()) > 2.2):
			_shut.erase(d)
			if d.is_open:
				if d.closer:
					d.let_close()
				else:
					d.toggle()
	done = home == _who.size()


func _along(s: float) -> Vector3:
	s = clampf(s, 0.0, _long)
	for i in _way.size() - 1:
		var l := _way[i].distance_to(_way[i + 1])
		if s <= l:
			return _way[i].lerp(_way[i + 1], s / maxf(l, 0.001))
		s -= l
	return _way[-1]


func _doors(at: Vector3) -> void:
	for d: Variant in place.fire.crowd.doors:
		if is_instance_valid(d) and not d.is_open and d._middle().distance_to(at + Vector3.UP) < 1.5:
			d.open_for(at)
			_shut.append(d)
