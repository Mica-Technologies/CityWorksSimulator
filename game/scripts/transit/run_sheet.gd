class_name RunSheet
extends RefCounted
## One trip on the timetable: the stops in order with their times, what happened at each, and the marks for it.
## Times are seconds from when the trip is due out. It knows nothing of the street, so it can be tested alone.

const EARLY := 30.0                 # leaving a timepoint more than this ahead of time is running early
const LATE := 300.0                 # and more than this behind is late
const PRIORITY := 60.0              # behind by this much, a bus may ask the signals for help
const HAPPENED := ["state", "came", "went", "gap", "missed", "carried", "skip", "timepoint"]
const CLOSE := 0.45                 # metres from the kerb that anybody can step across

var number := ""
var to := ""
var color := Color.WHITE
var leave := 0.0                    # when the trip is due out, seconds of the day
var list: Array[Dictionary] = []    # {stop, name, d, t, timepoint, state, came, went, gap, on, off, missed, carried, skip}
var next := 0                       # the stop to be served next
var excused := 0.0                  # delay that was not the driver's doing, seconds


## A trip over part of a direction: from stop `a` up to and with stop `b`.
static func of(net: TransitNet, route: Dictionary, dir: int, a := 0, b := -1) -> RunSheet:
	var r := RunSheet.new()
	r.number = route.number
	r.color = Color.html(route.color)
	var q: Dictionary = route.dirs[dir]
	r.to = q.to
	if b < 0:
		b = q.stops.size() - 1
	for i in range(a, b + 1):
		var x: Dictionary = q.stops[i]
		r.list.append({"stop": int(x.stop), "name": net.stops[int(x.stop)].name, "d": float(x.d) - float(q.stops[a].d), "t": float(x.t) - float(q.stops[a].t), "timepoint": x.timepoint or i == a or i == b, "state": "", "came": -1.0, "went": -1.0, "gap": -1.0, "on": 0, "off": 0, "missed": 0, "carried": 0, "skip": false})
	return r


func finished() -> bool:
	return next >= list.size()


func current() -> Dictionary:
	return {} if finished() else list[next]


## The stop after the next one that is not skipped, or the end.
func _step() -> void:
	next += 1
	while next < list.size() and list[next].skip:
		list[next].state = "skipped"
		next += 1


## Leaves stops out, for a detour.
func skip(from: int, to_: int) -> void:
	for i in range(from, to_ + 1):
		list[i].skip = true
		list[i].timepoint = false
	if next < list.size() and list[next].skip:
		next -= 1
		_step()


## Whether the bus has come to the next stop. The clock is below nothing on the way to the first one, so the time does
## not say.
func here() -> bool:
	return current().get("state", "") == "here"


func arrive(t: float, gap: float) -> void:
	var s := current()
	if s.is_empty() or s.state == "here":
		return
	s.came = t
	s.gap = gap
	s.state = "here"


func depart(t: float) -> void:
	var s := current()
	if s.is_empty():
		return
	s.went = t
	s.state = "served" if s.state == "here" else "passed"
	_step()


## Goes by without stopping: `waiting` people were left there and `bell` had rung to get off.
func passed(t: float, waiting: int, bell: int) -> void:
	var s := current()
	s.missed = waiting
	s.carried = bell
	depart(t)


## How far behind the timetable, in seconds, when `d` metres along the trip at `t`. Ahead is negative.
func late(t: float, d: float) -> float:
	return t - due_at(d)


func due_at(d: float) -> float:
	if list.is_empty():
		return 0.0
	for i in range(1, list.size()):
		if d <= list[i].d:
			var a := list[i - 1]
			var b := list[i]
			return lerpf(a.t, b.t, clampf((d - a.d) / maxf(b.d - a.d, 1.0), 0.0, 1.0))
	return list[-1].t


## "2 min late", "on time", "1 min early".
static func words(behind: float) -> String:
	if behind >= 60.0:
		return "%d min late" % int(behind / 60.0)
	if behind < -EARLY:
		return "%d min early" % ceili(-behind / 60.0)
	return "on time"


## How much longer to wait before leaving a timepoint on time.
func hold(t: float) -> float:
	var s := current()
	return maxf(0.0, s.t - t) if not s.is_empty() and s.timepoint else 0.0


## Marks for the trip, out of 40, with [points, words] for what cost some.
func mark(notes: Array, defects := {}) -> int:
	var out := [0]
	var add := func(n: int, most: int, text: String) -> void:
		if n > 0:
			out[0] += mini(n, most)
			notes.append([-mini(n, most), text])
	var left := 0
	var carried := 0
	var early := 0
	var behind := 0
	var wide := 0
	var stops_ := 0
	var gaps := 0.0
	var points := 0
	var held_up := 0
	for s in list:
		left += int(s.missed)
		carried += int(s.carried)
		if s.gap >= 0.0:
			stops_ += 1
			gaps += s.gap
			if s.gap > CLOSE:
				wide += 1
		if s.timepoint and s.state in ["served", "passed"] and not is_same(s, list[-1]) and s.went < s.t - EARLY:
			early += 1
		if s.timepoint and s.state in ["served", "here"]:
			points += 1
			if s.came - excused > s.t + LATE:
				behind += 1
			elif s.came > s.t + LATE:
				held_up += 1
	add.call(left * 5, 15, "Left %d %s waiting at the stop" % [left, "person" if left == 1 else "people"])
	add.call(carried * 4, 8, "Drove past the stop %d %s had rung for" % [carried, "rider" if carried == 1 else "riders"])
	add.call(early * 6, 12, "Left %d %s early" % [early, "timepoint" if early == 1 else "timepoints"])
	add.call(behind * 3, 6, "More than 5 minutes late at %d %s" % [behind, "timepoint" if behind == 1 else "timepoints"])
	add.call(wide * 2, 8, "Stopped too far from the curb %d %s" % [wide, "time" if wide == 1 else "times"])
	if behind == 0 and held_up > 0:
		notes.append([0, "Behind at %d %s, and that wasn't your doing" % [held_up, "timepoint" if held_up == 1 else "timepoints"]])
	elif behind + early == 0 and points > 1:
		notes.append([0, "On time at %s" % ("both timepoints" if points == 2 else "all %d timepoints" % points)])
	if stops_ > 0 and wide == 0 and gaps / stops_ < 0.3:
		notes.append([0, "Close to the curb every time"])
	add.call(int(defects.get("missed", 0)) * 4, 8, "Missed %d %s on the walk-around" % [defects.get("missed", 0), "defect" if int(defects.get("missed", 0)) == 1 else "defects"])
	add.call(int(defects.get("wrong", 0)) * 2, 4, "Wrote up something that was fine")
	return maxi(0, 40 - int(out[0]))


## The trip as the driver's display and the paper paddle show it: [name, due, what happened, timepoint].
func rows() -> Array:
	return list.map(func(s: Dictionary) -> Array:
		var how := ""
		match s.state:
			"served": how = words(s.went - s.t) if s.timepoint else "served"
			"passed": how = "passed"
			"skipped": how = "not served"
			"here": how = "at the stop"
		return [s.name, leave + s.t, how, s.timepoint])


## What came of each stop, for the save.
func kept() -> Dictionary:
	return {"next": next, "excused": excused, "list": list.map(func(s: Dictionary) -> Dictionary:
		var q := {}
		for k: String in HAPPENED:
			q[k] = s[k]
		return q)}


func keep(d: Dictionary) -> void:
	next = int(d.next)
	excused = float(d.excused)
	for i in mini(list.size(), d.list.size()):
		list[i].merge(d.list[i], true)


func pack() -> Dictionary:
	return {"number": number, "to": to, "leave": leave, "next": next, "list": list}
