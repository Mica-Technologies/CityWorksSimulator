class_name CarFire
extends RefCounted
## A burning car as numbers: how fast it burns, how much of it is hidden under the hood, and what water does.

const TOP := 4200.0                  # kilowatts
const UNDER := 700.0                 # what water from outside cannot reach while the hood is shut

const SOAK := 250.0                  # litres until it is cold all the way through

var q := 900.0
var hood := false                    # forced open
var wet := 0.0                       # litres that hit it
var cool := false                    # soaked, turned over and felt with the camera
var out := false
var _t := 0.0


func burning() -> bool:
	return q > 5.0


func step(dt: float) -> void:
	if out:
		# Hot upholstery lights again if nobody has soaked it.
		_t += dt
		if not cool and _t > 90.0:
			out = false
			q = 40.0
		return
	q = minf(TOP, q + (12.0 + q * 0.006) * dt)


func water(lps: float, dt: float) -> void:
	wet += lps * dt
	if out:
		_t = 0.0
		return
	var floor_ := 0.0 if hood else minf(q, UNDER)
	q = maxf(floor_, q - lps * 26.0 * dt)
	if q <= 5.0:
		q = 0.0
		out = true
		_t = 0.0
