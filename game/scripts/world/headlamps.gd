class_name Headlamps
## How the headlights of everything on the road shine. Set in one place, so that no truck blinds its own driver.


## A real lamp is aimed: what is close by gets its spill, and the middle of the beam goes far down the road. So this one
## falls off slower than a bare bulb would, and starts out weaker. It lights the road 25 m ahead as a bulb of 12 does.
## `own`: somebody sits behind it, for whom every post and bumper ahead would be a mirror.
static func lit(l: SpotLight3D, own := true) -> SpotLight3D:
	l.light_energy = 0.67
	l.spot_attenuation = 0.1
	if own:
		l.light_specular = 0.0
	return l
