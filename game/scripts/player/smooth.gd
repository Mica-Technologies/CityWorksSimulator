class_name Smooth
extends Node
## Keeps a body that is moved in the physics steps moving evenly on any screen. The steps come sixty times a second;
## a screen may want a picture a hundred and twenty times, or at moments that do not fit. Between two steps the body
## is shown part of the way from where the last one found it to where it left it, and it is back in its true place
## before the next one.
##
## It is the body itself that is moved, so the camera, the lamps, the wheels and whoever asks where it is all agree
## within a picture. Whatever else moves the body, to put it somewhere, is noticed and taken as it is: nothing has
## to say so. Standing still costs a comparison.

const JUMP := 2.0                    # farther than this in one step is not driving: 120 m a second
static var on := true                # tests compare with and without

var body: Node3D
var turns := true                    # its turning too: not for the player on foot, whom the mouse turns at once
var steer := 0.0                     # as shown, for a body that steers
var _from := Transform3D.IDENTITY    # where the last step found it, and left it
var _to := Transform3D.IDENTITY
var _seen := Transform3D.IDENTITY    # where it was put for the picture
var _stepped := false
var _steers := false
var _steer_from := 0.0


static func make(of: Node3D, turns_ := true) -> Smooth:
	var s := Smooth.new()
	s.body = of
	s.turns = turns_
	s._steers = of is Truck
	# Before anything else looks at it, in the steps and in the pictures.
	s.process_priority = -1000
	s.process_physics_priority = -1000
	of.add_child(s, false, Node.INTERNAL_MODE_BACK)
	return s


func _ready() -> void:
	_from = body.transform
	_to = _from
	_seen = _from


func _same(a: Transform3D, b: Transform3D) -> bool:
	return a == b if turns else a.origin == b.origin


func _place(t: Transform3D) -> void:
	if turns:
		body.transform = t
	else:
		body.position = t.origin
	_seen = t


## Before a step: the body goes back to where the last one left it.
func _physics_process(_delta: float) -> void:
	if _stepped or not _same(body.transform, _seen):
		_to = body.transform         # a second step in one picture, or somebody has put it here
	elif not _same(_seen, _to):
		_place(_to)
	_from = _to
	_stepped = true
	if _steers:
		_steer_from = (body as Truck).steer


## Before a picture.
func _process(_delta: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	if _steers:
		steer = lerpf(_steer_from, (body as Truck).steer, f) if on else (body as Truck).steer
	if _stepped:
		_stepped = false
		_to = body.transform
		_seen = _to
		if not on or _from.origin.distance_squared_to(_to.origin) > JUMP * JUMP:
			_from = _to
	elif not _same(body.transform, _seen):
		_to = body.transform
		_from = _to
		_seen = _to
	if _same(_from, _to):
		return
	_place(_from.interpolate_with(_to, f) if turns else Transform3D(_to.basis, _from.origin.lerp(_to.origin, f)))
