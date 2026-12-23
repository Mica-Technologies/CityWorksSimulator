class_name BaseYard
extends RefCounted
## What the crews' shops have in common: lines on the floor, lamps outside, a fence round the yard. The plans of all of
## them are laid out alike: the office to the west, the shop east of it, the yard behind to the north, a lane past the
## east side.

var s: Stage
var x1 := 40.0                      # the shop's east wall
var z0 := 26.0                      # its back wall, where the yard ends
var z1 := 46.0                      # its front
var w := 49.0                       # the lot
var bays := []


func _init(stage: Stage) -> void:
	s = stage


func plan(east: float, back: float, front: float, wide: float, doors: Array, high: float) -> void:
	x1 = east
	z0 = back
	z1 = front
	w = wide
	bays = doors
	s.zone("shop", true, 95.0)
	for x: float in bays:
		s.stamp("bay_lines:4.7:9.6", x, z1 - 5.4)
	for i in bays.size() - 1:
		s.stand("cones:%d" % (6 + i * 3 % 5), (bays[i] + bays[i + 1]) / 2.0, z1 - 0.55, i * 20.0, Vector3(0.38, 1.0, 0.38))
	s.stamp("ladder:3.2", 16.5, z1 - 1.2, -90.0)
	s.zone("yard", false, 260.0)
	s.fence([Vector2(4.0, z0 + 0.3), Vector2(0.5, z0 + 0.3), Vector2(0.5, 0.5), Vector2(w - 0.5, 0.5), Vector2(w - 0.5, z1 + 0.4)])
	s.lamp(8.0, z0, 3.5, 0.0)
	s.lamp((16.0 + bays[-1]) / 2.0, z0, high, 0.0)
	s.lamp(x1, z0 + 7.0, high, -90.0)
	for i in bays.size() - 1:
		if i % 2 == 0:
			s.lamp((bays[i] + bays[i + 1]) / 2.0, z1, high, 180.0)


## A row of the same or of several pieces along x.
func row(names: Array, x: float, z: float, step: float, yaw: float, size: Vector3, y := 0.0) -> void:
	for i in names.size():
		s.stand(names[i], x + i * step, z, yaw + sin(i * 2.3 + x) * 3.0, size, y)
