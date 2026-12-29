extends Node3D
## People out for a walk along the river, without a window:
##   godot --headless --path game res://scenes/strollers_test.tscn -- --test
## A few come when the player is near, keep to the walk, turn at its end, and are gone once nobody is there.

var fails := 0
var checks := 0


## Ground at the height of the walk everywhere.
class Flat:
	extends World
	func _process(_d: float) -> void:
		pass
	func ground(_p: Vector3, y := 0.0, _top := 300.0) -> float:
		return y


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL ", what)


func _ready() -> void:
	var w := Flat.new()
	var pts := []
	for i in 80:
		pts.append_array([10.0, 5.0, i * 5.0])
	w.net = {"riverwalk": {"walks": [{"kind": "paved", "w": 4.5, "pts": pts}, {"kind": "path", "w": 2.2, "pts": pts}]}}
	var s := Strollers.new()
	add_child(s)
	s.setup(w)
	s.hour = 17.0
	check(s._lines.size() == 1, "only the walk itself, not the paths to it")
	var most := 0
	var off := 0.0
	var out := 0.0
	for i in 3000:
		s.near(Vector3(10, 5, 40), 0.1)
		most = maxi(most, s.list.size())
		for q in s.list:
			off = maxf(off, absf(q.node.position.x - 10.0))
			out = maxf(out, maxf(-q.node.position.z, q.node.position.z - 395.0))
	check(most > 0 and most <= Strollers.MOST, "a few of them: %d" % most)
	check(off < 2.25 - 0.4, "none leaves the walk: %.2f m from its middle" % off)
	check(out < 0.5, "none goes on past its end: %.2f m" % out)
	s.near(Vector3(900, 5, 40), 0.1)
	check(s.list.is_empty(), "nobody is left once the player has gone")
	for i in 100:
		s.near(Vector3(900, 5, 40), 0.1)
	check(s.list.is_empty(), "and nobody comes where there is no river")
	s.hour = 3.0
	for i in 100:
		s.near(Vector3(10, 5, 40), 0.1)
	check(s.list.is_empty(), "nor in the middle of the night")
	var none := Strollers.new()
	add_child(none)
	w.net = {}
	none.setup(w)
	none.near(Vector3.ZERO, 0.1)
	check(none.list.is_empty(), "a map without a riverwalk has none")
	w.free()
	print("strollers: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails else 0)
