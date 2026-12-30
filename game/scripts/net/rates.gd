class_name Rates
extends RefCounted
## How much another computer may send, by the kind of message: so many a second, and so many at once. What is over
## that is dropped before anything looks at it. Whoever goes on far over it is to be put out.
##
## `at once` is what can have piled up while this computer was busy, building a street or loading: twenty seconds of
## what has to arrive, less of what is sent again anyway. The host speaks for everybody, and may send for them all.

const KINDS := {
	"voice": [40.0, 120.0], "pose": [25.0, 60.0], "cars": [150.0, 300.0], "folk": [10.0, 30.0], "riders": [10.0, 30.0], "wrecks": [10.0, 30.0], "moves": [80.0, 240.0],
	"clock": [4.0, 40.0], "doing": [4.0, 60.0], "chat": [2.0, 15.0], "trade": [2.0, 20.0], "loading": [2.0, 20.0], "hello": [1.0, 5.0], "task": [1.0, 10.0],
	"site": [60.0, 900.0], "place": [60.0, 900.0], "facts": [8.0, 160.0], "scene": [15.0, 300.0], "want": [40.0, 800.0], "shape": [40.0, 900.0],
	"way": [15.0, 300.0], "station": [15.0, 200.0], "engine": [6.0, 60.0], "train": [2.0, 60.0], "cross": [4.0, 60.0], "books": [3.0, 60.0], "add": [3.0, 60.0],
	"took": [6.0, 120.0], "save": [2.0, 60.0], "desk": [15.0, 300.0], "tow": [6.0, 60.0], "ems": [6.0, 60.0], "crash": [2.0, 10.0], "air": [4.0, 40.0],
}
const OTHER := [10.0, 100.0]        # a kind that is not listed
const LONG := 8                     # seconds far over it, one after another, until somebody is put out

var dropped := {}                    # peer -> {kind: how many}
var _left := {}                      # peer -> {kind: [how many are left, as of when]}
var _over := {}                      # peer -> [which second, how many were dropped in it, how many such seconds]


## Whether one more of them may come in.
func take(from: int, kind: String, now: float) -> bool:
	if not KINDS.has(kind):
		kind = "other"
	var rule: Array = KINDS.get(kind, OTHER)
	var times := Party.MOST if from == 1 else 1
	var l: Dictionary = _left.get_or_add(from, {})
	var q: Variant = l.get(kind)
	if q == null:
		q = [rule[1] * times, now]
		l[kind] = q
	q[0] = minf(rule[1] * times, q[0] + (now - q[1]) * rule[0] * times)
	q[1] = now
	if q[0] >= 1.0:
		q[0] -= 1.0
		return true
	_drop(from, kind, int(now), rule[0] * times)
	return false


## A second counts when as many again were dropped in it as are allowed. A computer that was busy finds all that came
## meanwhile at once, and that is one second.
func _drop(from: int, kind: String, second: int, rate: float) -> void:
	var d: Dictionary = dropped.get_or_add(from, {})
	d[kind] = int(d.get(kind, 0)) + 1
	var o: Array = _over.get_or_add(from, [second, 0, 0])
	if second != o[0]:
		o[2] = maxi(0, int(o[2]) - (second - int(o[0]) - 1))
		o[0] = second
		o[1] = 0
	o[1] += 1
	if o[1] == maxi(10, int(rate)):
		o[2] += 1


func far(from: int) -> bool:
	return _over.has(from) and int(_over[from][2]) >= LONG


func forget(from: int) -> void:
	_left.erase(from)
	_over.erase(from)
	dropped.erase(from)


func clear() -> void:
	_left.clear()
	_over.clear()
	dropped.clear()
