class_name Footing
extends RefCounted
## What the ground does to a vehicle that leaves the pavement: it rolls slower, takes longer to stop, holds a turn less and
## shakes, the more the faster it goes. On a street, a walk or a lot it is nothing at all, and whatever the ground is, a
## vehicle can always creep back to the road.
##
## Everything happens in the steps of the physics. On a street that is four looks at a table, ten times a second.

## What is left of the top speed for something light; how it grips; how rough it is.
const FEEL := {
	GroundKind.PAVED: [1.0, 1.0, 0.0], GroundKind.GRAVEL: [0.92, 0.82, 0.35], GroundKind.LAWN: [0.80, 0.70, 0.55],
	GroundKind.EARTH: [0.78, 0.68, 0.80], GroundKind.DESERT: [0.76, 0.72, 0.90], GroundKind.SAND: [0.62, 0.58, 0.55],
	GroundKind.SNOW: [0.58, 0.42, 0.45],
}
const CREEP := 3.0                    # metres a second any of them can do anywhere
const EVERY := 0.1                    # seconds between two looks at the ground

static var snow := 0.0                # how deep it lies where nobody plows, 0 to 1

var car: Node3D
var on := false                       # any wheel is off the pavement
var pace := 1.0                       # of the top speed
var hold := 1.0                       # of the grip
var rough := 0.0
# What it does to the body: up in metres, the nose up and the right side up in radians.
var up := 0.0
var nose := 0.0
var side := 0.0
var secs := 0.0                       # of a rough ride without a rest
var told := false                     # it has just been one for a while
var _way := 0.0
var _due := 0.0
var _rumble: AudioStreamPlayer3D


## The look at the ground, and the ride over it. `light` as Truck.lightness.
func look(delta: float, world: World, light: float, v: float) -> void:
	_due -= delta
	if _due <= 0.0:
		_due = EVERY
		_under(world, car.wheels_at(), light)
	if not on:
		if up != 0.0:
			up = 0.0
			nose = 0.0
			side = 0.0
		secs = 0.0
		if _rumble and _rumble.playing:
			_rumble.stop()
		return
	v = absf(v)
	_way += v * delta
	# Nothing while it stands or creeps to its place, and all of it at thirty miles an hour.
	var much := rough * clampf((v - 1.5) / 12.0, 0.0, 1.3)
	up = much * (0.050 * sin(_way * 0.55) + 0.050 * sin(_way * 1.27 + 1.0))
	nose = much * (0.018 * sin(_way * 0.47 + 2.0) + 0.018 * sin(_way * 1.09))
	side = much * (0.022 * sin(_way * 0.39) + 0.018 * sin(_way * 0.94 + 0.5))
	secs = secs + delta if much > 0.25 else maxf(0.0, secs - delta * 2.0)
	if secs > 2.5:
		secs = -6.0
		told = true
		GameState.deed.emit("rough", null, v)
	_sound(much)


func _under(world: World, wheels: Array[Vector3], light: float) -> void:
	pace = 1.0
	hold = 1.0
	rough = 0.0
	on = false
	if world == null or not GameState.rough_ground:
		return
	var n := float(wheels.size())
	var p := 0.0
	var h := 0.0
	var r := 0.0
	for w in wheels:
		var kind := world.under(w)
		if kind != GroundKind.PAVED:
			on = true
		var f: Array = FEEL[kind]
		p += f[0]
		h += f[1]
		r += f[2]
		if kind != GroundKind.PAVED:
			if kind == GroundKind.LAWN or kind == GroundKind.EARTH:
				p -= 0.06 * Truck.wet     # it goes soft
				h -= 0.18 * Truck.wet
			if snow > 0.0:
				var s: Array = FEEL[GroundKind.SNOW]
				p += (minf(float(s[0]), float(f[0])) - float(f[0])) * snow
				h += (minf(float(s[1]), float(f[1])) - float(f[1])) * snow
	if on:
		# The heavy ones sink in farther.
		pace = 1.0 - (1.0 - p / n) * (1.0 + 0.6 * (1.0 - light))
		hold = h / n
		rough = r / n


## The speed after this step on this ground: `was` before it and `now` after it, as on a street. `top` is what it does there.
func slowed(delta: float, was: float, now: float, top: float) -> float:
	if not on or was == 0.0 and now == 0.0:
		return now
	var most := maxf(CREEP, top * pace)
	if absf(now) > absf(was) and was * now >= 0.0:
		# The nearer it is to what it can do here, the less of the pedal is left.
		return now if absf(was) < CREEP * 0.6 else was + (now - was) * clampf((1.0 - absf(was) / most) * 2.0, 0.0, 1.0)
	# Tires that slip take longer to stop it, and the ground helps a little.
	var out := was + (now - was) * hold
	if absf(was) > CREEP:
		out = move_toward(out, 0.0, delta * (1.0 - pace) * (2.0 + 6.0 * maxf(0.0, absf(was) / most - 1.0)))
	return out


## How fast it turns here, in radians a second, for `yaw` on a street: past what the tires hold it goes wide. A little
## of it is the wheel in the driver's hands.
func turned(yaw: float, v: float) -> float:
	if not on:
		return yaw
	v = absf(v)
	var most := 9.0 * hold / maxf(v, 3.0)
	return clampf(yaw, -most, most) + rough * 0.045 * clampf((v - 3.0) / 14.0, 0.0, 1.0) * (sin(_way * 0.21) + sin(_way * 0.083 + 1.3)) * 0.5


## Set down somewhere else.
func rest() -> void:
	up = 0.0
	nose = 0.0
	side = 0.0
	secs = 0.0
	_due = 0.0


## The body as it leans with the ground, shaken.
func shake(t: Basis) -> Basis:
	return t * Basis(Vector3.RIGHT, nose) * Basis(Vector3.BACK, side) if up != 0.0 else t


## Low, and well under the engine.
func _sound(much: float) -> void:
	if much < 0.03:
		if _rumble and _rumble.playing:
			_rumble.stop()
		return
	if _rumble == null:
		_rumble = AudioStreamPlayer3D.new()
		_rumble.stream = Sounds.tires()
		_rumble.unit_size = 5.0
		_rumble.max_distance = 50.0
		_rumble.pitch_scale = 0.45
		car.add_child(_rumble)
	_rumble.volume_db = lerpf(-18.0, -8.0, clampf(much, 0.0, 1.0))
	if not _rumble.playing:
		_rumble.play(Dice.heard.randf())
