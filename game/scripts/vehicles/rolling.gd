class_name Rolling
extends RefCounted
## How far round the wheels of a vehicle have come and how they are steered, worked out from how it has moved, and how
## that is told to its shaders. A body is one mesh with its wheels in it: car_wheel.gdshader turns them about their
## hubs. What it has to know travels in the parts of an instance's color and custom data that were free:
##   color.a    the front wheels, in turns: 0 to 1 when nobody is at the wheel; -(blur + turns) when nobody is and
##              they go fast; 2 + blur + turns with a driver. A plain 1 is what a color has by itself: at rest, empty.
##   custom.r   1 for the headlamps, and half of how far the back wheels are ahead of the front ones
##   custom.a   1 for the right blinker, and half of how the front wheels are steered, in radians to the left
## car.gdshaderinc reads them. Whoever knows nothing of all this writes the lamps and the paint as ever.

const MOST := 0.6                    # radians the front wheels are steered
const JUMP := 4.0                    # metres from one picture to the next: it was put there
const SOFTEST := 6.0                 # steps of blur

## [the radius of its wheels, from axle to axle] of those that have no outline to ask.
const GAUGE := {"bus": [0.48, 6.3], "truck": [0.46, 5.35], "tow": [0.46, 5.65], "engine": [0.52, 5.3], "ladder": [0.52, 8.2], "ambulance": [0.42, 4.65], "bucket": [0.42, 4.8]}

static var _gauges := {}

var front := 0.0                     # turns, forward counts up
var back := 0.0
var steer := 0.0                     # radians, to the left
var blur := 0.0                      # 0 to 1: they go round too fast for the eye
var _was := Transform3D.IDENTITY
var _new := true


## The same by whatever name it goes: "bucket:up" has the wheels of "bucket".
static func gauge(kind: String) -> Array:
	kind = kind.get_slice(":", 0)
	if not _gauges.has(kind):
		if GAUGE.has(kind):
			_gauges[kind] = GAUGE[kind]
		else:
			var p := Vehicles.shape(kind)
			_gauges[kind] = [p.r, float(p.axles[-1]) - float(p.axles[0])] if p.has("axles") else [0.36, 2.9]
	return _gauges[kind]


## It has gone `far` metres the way it points, or back when that is less than nothing, in `delta` seconds. An axle that
## is held does not turn, however far it goes.
func roll(kind: String, far: float, delta: float, hold_front := false, hold_back := false) -> void:
	var by := far / (TAU * float(gauge(kind)[0]))
	if not hold_front:
		front = fposmod(front + by, 1.0)
	if not hold_back:
		back = fposmod(back + by, 1.0)
	# With five spokes to a wheel, more than a tenth of a turn from one picture to the next looks like going backwards.
	var fast := 0.0 if hold_front and hold_back else clampf((absf(by) - 0.035) / 0.055, 0.0, 1.0)
	blur = move_toward(blur, fast, delta * 6.0)


## Where it stands in this picture. How it is steered shows in how it turns as it goes: standing, that stays.
func go(kind: String, at: Transform3D, delta: float, hold_front := false, hold_back := false) -> void:
	var to := at.origin - _was.origin
	if _new or to.length_squared() > JUMP * JUMP:
		_new = false
		_was = at
		return
	var ahead := -at.basis.z
	var far := to.dot(ahead)
	roll(kind, far, delta, hold_front, hold_back)
	if absf(far) > 0.002:
		var turned := (-_was.basis.z).signed_angle_to(ahead, Vector3.UP)
		var want := clampf(atan(float(gauge(kind)[1]) * turned / far), -MOST, MOST)
		steer = lerpf(steer, want, 1.0 - exp(-absf(far) * 2.5))
	_was = at


## The paint with that in it, for `someone` at the wheel or for nobody.
func coat(c: Color, someone: bool) -> Color:
	var soft := roundf(blur * SOFTEST)
	c.a = 2.0 + soft + front if someone else (front if soft == 0.0 else -(soft + front))
	return c


## The lamps with that in them.
func lamps(l: Color) -> Color:
	return Color(l.r + fposmod(back - front, 1.0) * 0.5, l.g, l.b, l.a + clampf(steer, -0.8, 0.8) * 0.5)
