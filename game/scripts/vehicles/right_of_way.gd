class_name RightOfWay
extends RefCounted
## What a player's siren is to the other drivers: a car that is not there, in the lane the vehicle is in. Whoever is
## ahead of it in that lane pulls over, as for the city's own engines and patrol cars. One for each vehicle with a siren.

const OFTEN := 0.25                  # seconds between two looks at which lane that is
const WIDE := 4.0                    # metres from the middle of a lane that still count as in it

static var sounding := ""            # what this player drives with its siren on just now, "" for nothing: the others hear of it

var flag := Traffic.Car.new()
var own := true                      # this player's, not another's whose streets are run from here
var _t := 0.0
var _on := false


func _init(kind := "police", length := 4.7) -> void:
	flag.kind = kind
	flag.length = length
	flag.lane = -1


## Every frame. Costs nothing while the siren is off.
func step(delta: float, on: bool, t: Traffic, at: Transform3D, speed: float) -> void:
	if not on or t == null:
		if _on:
			off(t)
		return
	_on = true
	if own:
		sounding = flag.kind
	_t -= delta
	if _t > 0.0:
		return
	_t = OFTEN
	flag.pos = at.origin
	flag.dir = -at.basis.z
	flag.v = speed
	var best := WIDE
	flag.lane = -1
	for q: Array in t._near:
		var l := t.lane(q[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(at.origin, l.pts[i], l.pts[i + 1])
			var far := Vector2(p.x - at.origin.x, p.z - at.origin.z).length()
			if far < best and (l.pts[i + 1] - l.pts[i]).normalized().dot(flag.dir) > 0.65:
				best = far
				flag.lane = l.id
				flag.s = l.cum[i] + l.pts[i].distance_to(p)
	if flag.lane < 0:
		t.beacons.erase(flag)
	elif flag not in t.beacons:
		t.beacons.append(flag)


func off(t: Traffic) -> void:
	_t = 0.0
	if _on and own:
		sounding = ""
	_on = false
	if t:
		t.beacons.erase(flag)
