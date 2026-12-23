class_name FrameLog
extends Node
## Notes how long every frame takes, and how evenly something moves from one picture to the next. Used by the
## drive in play_test.gd; any play-through can add one, call `begin` and later `report`.
##   Frame times come from the clock, not from the delta the engine hands out, which it smooths.

const SPIKE := 1.5                   # times the median: seen as a catch in the movement
const HITCH := 3.0                   # and this is felt

var subject: Node3D                  # what should move evenly
var pace := Callable()               # how fast it is going, metres a second
var on := false
var times := PackedFloat32Array()    # milliseconds, frame by frame
var scripts := PackedFloat32Array()  # of which the scripts took this much
var steps := PackedFloat32Array()    # how far it moved, over how far it should have: 1 is even
var _first := Mark.new()
var _was := 0
var _at := Vector3.INF


## Runs before every other script of a frame.
class Mark:
	extends Node
	var at := 0
	var fixed := 0
	var fixed_sum := 0

	func _init() -> void:
		process_priority = -100000
		process_physics_priority = -100000

	func _process(_d: float) -> void:
		at = Time.get_ticks_usec()

	func _physics_process(_d: float) -> void:
		fixed = Time.get_ticks_usec()


func _init() -> void:
	process_priority = 100000
	process_physics_priority = 100000


func _ready() -> void:
	add_child(_first)


func begin() -> void:
	times.clear()
	scripts.clear()
	steps.clear()
	_was = 0
	_at = Vector3.INF
	_first.fixed_sum = 0
	on = true


func _physics_process(_d: float) -> void:
	_first.fixed_sum += Time.get_ticks_usec() - _first.fixed


func _process(delta: float) -> void:
	if not on:
		return
	var now := Time.get_ticks_usec()
	if _was > 0:
		times.append((now - _was) / 1000.0)
		scripts.append((now - _first.at + _first.fixed_sum) / 1000.0)
	_was = now
	_first.fixed_sum = 0
	if subject == null:
		return
	var v: float = absf(pace.call())
	var at := subject.global_position
	if _at != Vector3.INF and v > 5.0:
		steps.append(Vector2(at.x - _at.x, at.z - _at.z).length() / (v * delta))
	_at = at


static func share(a: PackedFloat32Array, part: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[clampi(int(b.size() * part), 0, b.size() - 1)]


## {median, p95, p99, worst, over, hitches, script_*, still, uneven}: times in milliseconds. `over` and `hitches`
## count the frames longer than SPIKE and HITCH medians; `still` is the share of pictures in which it had not moved
## at all, and `uneven` how far a step is from what it should be, on average.
func report() -> Dictionary:
	on = false
	var mid := share(times, 0.5)
	var r := {"frames": times.size(), "median": mid, "p95": share(times, 0.95), "p99": share(times, 0.99), "worst": share(times, 1.0), "over": 0, "hitches": 0,
		"script": share(scripts, 0.5), "script_p99": share(scripts, 0.99), "script_worst": share(scripts, 1.0), "still": 0.0, "uneven": 0.0}
	for t in times:
		r.over += int(t > mid * SPIKE)
		r.hitches += int(t > mid * HITCH)
	for s in steps:
		r.still += float(s < 0.02) / steps.size()
		r.uneven += absf(s - 1.0) / steps.size()
	return r


static func say(r: Dictionary) -> String:
	return "%d frames, median %.1f ms, 95%% %.1f, 99%% %.1f, worst %.1f; over 1.5x %d, over 3x %d; scripts %.1f ms, 99%% %.1f, worst %.1f; stood still in %.0f%% of pictures, steps off by %.0f%%" % [
		r.frames, r.median, r.p95, r.p99, r.worst, r.over, r.hitches, r.script, r.script_p99, r.script_worst, r.still * 100.0, r.uneven * 100.0]
