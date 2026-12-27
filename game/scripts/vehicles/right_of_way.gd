class_name RightOfWay
extends RefCounted
## What a player's siren is to the other drivers: a car that is not there, in the lane the vehicle is in. Whoever is
## ahead of it in that lane pulls over, as for the city's own engines and patrol cars. One for each vehicle with a siren.

const OFTEN := 0.25                  # seconds between two looks at which lane that is
const WIDE := 4.0                    # metres from the middle of a lane that still count as in it
const IN := 1.6                      # and that leave no doubt about it

static var sounding := ""            # what this player drives with its siren on just now, "" for nothing: the others hear of it

var flag := Traffic.Car.new()
var own := true                      # this player's, not another's whose streets are run from here
var _t := 0.0
var _on := false
var _far := 0.0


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
	# Most often it is the lane of the last look, and then the others need no look at all.
	if flag.lane < 0 or not _fits(t.lane(flag.lane), at.origin, IN):
		flag.lane = -1
		var best := WIDE
		for q: Array in t._near:
			if _fits(t.lane(q[0]), at.origin, best):
				best = _far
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


## Puts the flag in this lane when it runs the same way less than `than` metres off.
func _fits(l: Traffic.Lane, at: Vector3, than: float) -> bool:
	var found := false
	for i in l.pts.size() - 1:
		var p := Geometry3D.get_closest_point_to_segment(at, l.pts[i], l.pts[i + 1])
		var far := Vector2(p.x - at.x, p.z - at.z).length()
		if far < than and (l.pts[i + 1] - l.pts[i]).normalized().dot(flag.dir) > 0.65:
			than = far
			_far = far
			flag.lane = l.id
			flag.s = l.cum[i] + l.pts[i].distance_to(p)
			var way := (l.pts[i + 1] - l.pts[i]).normalized()
			flag.lat = (at.x - p.x) * -way.z + (at.z - p.z) * way.x      # how far right of the middle of the lane it is
			found = true
	return found
