class_name YardWork
extends Node3D
## What a sweeper operator does in the yard when nobody sweeps: the sweeper is washed out and gets new brooms and a filter
## ("service"), or it is looked over all round and what is wrong is put right ("pretrip"). How far it has come is in the job,
## as plain values. With no such job on, there is nothing here and nothing runs.

const KINDS := ["service", "pretrip"]
const RINSES := 4
const LOAD := 1.2                    # cubic metres that still sit in the hopper when it is brought in
## What is looked at on the way round: [where on the truck, how large, its name, what it is when it's fine, what can be wrong,
## what puts that right, how it is then].
const ROUND := {
	"tires": [Vector3(1.16, 0.50, 0.0), Vector3(0.30, 0.95, 0.95), "Right front tire", "Good tread, and hard as it should be.", "This tire is soft.", "Put air in it", "110 pounds. That will hold."],
	"brooms": [Vector3(1.22, 0.45, -1.80), Vector3(0.50, 0.55, 0.70), "Gutter broom", "The bristles are long and even.", "The bristles are worn down to stubs.", "Put a new broom on", "New bristles. They'll reach the bottom of the gutter again."],
	"head": [Vector3(1.20, 0.35, 0.50), Vector3(0.40, 0.50, 0.60), "Pickup head", "The rubber flaps are whole.", "One of the rubber flaps is torn, so the head loses its pull.", "Bolt a new flap on", "The flap sits tight again."],
	"seal": [Vector3(0.0, 1.35, 3.42), Vector3(1.60, 0.40, 0.30), "Seal of the hopper door", "The seal is clean all the way around.", "The seal is full of grit. It would drip all the way across town.", "Scrape it clean", "The door closes tight now."],
	"oil": [Vector3(-1.10, 1.55, -0.42), Vector3(0.40, 0.60, 0.45), "Oil of the fan motor", "The oil is right at the mark.", "It's a quart low.", "Top it up", "Right at the mark."],
	"nozzles": [Vector3(0.0, 0.42, -4.30), Vector3(1.90, 0.40, 0.40), "Spray nozzles", "All of them spray.", "Two of the nozzles are clogged.", "Clean them out", "All of them spray now."],
	"lights": [Vector3(0.86, 0.95, -4.30), Vector3(0.45, 0.35, 0.45), "Lights", "Headlights, signals and beacons all work.", "A turn signal is out.", "Change the bulb", "All the lights work."],
}

var crew: SweepCrew
var game: Game
var held := false                    # the wash-down hose is in the hands
var _n := {}
var _in_hand: MeshInstance3D
var _line: MeshInstance3D
var _line_t := 0.0


func on() -> bool:
	return crew.active.get("kind", "") in KINDS


func info() -> Dictionary:
	return crew.active.info


## Where the job is, and what is wrong with the truck this time.
func plan(j: Dictionary, rng: RandomNumberGenerator) -> void:
	if crew.base() == null:
		return
	j.at = crew.dock()[0]
	j.spot = "Public Works Yard"
	if j.kind == "pretrip":
		var l := ROUND.keys()
		var a: String = l[rng.randi() % l.size()]
		l.erase(a)
		j.bad = [a, l[rng.randi() % l.size()]] if rng.randf() < 0.6 else [a]


## The job is taken: how it stands before anybody has done anything.
func begin() -> void:
	if not on():
		return
	if crew.active.kind == "service":
		info().merge({"prop": false, "rinse": 0, "right": 0, "left": 0, "filter": false})
		crew.truck.load_ = maxf(crew.truck.load_, LOAD)
	else:
		info().seen = {}
	_build()


## It has come back out of a save: the hopper is down, and nothing is in the hands.
func again() -> void:
	if on() and crew.active.kind == "service":
		info().prop = false
		_show()


func end() -> void:
	put_away()
	for n: Variant in _n.values():
		if is_instance_valid(n):
			if n is Usable:
				(n as Usable).retire()
			else:
				n.queue_free()
	_n.clear()
	if is_instance_valid(crew.truck):
		crew.truck.propped = false


func put_away() -> void:
	held = false
	for n: Variant in [_in_hand, _line]:
		if is_instance_valid(n):
			n.queue_free()
	_in_hand = null
	_line = null


# ---------------------------------------------------------------- what can be taken hold of

func _use(k: String, parent: Node3D, at: Vector3, size: Vector3, label: Callable, act: Callable, hint: Callable, hold := 0.8) -> void:
	var u := Usable.make(parent, at, size, func() -> String: return label.call() if on() else "")
	if hold > 0.0:
		u.second = act
		u.second_hint = func() -> String: return hint.call() if on() else ""
		u.hold = hold
	else:
		u.act = act
		u.hint = func() -> String: return hint.call() if on() else ""
	u.reach = 3.2
	_n[k] = u


func _build() -> void:
	var t := crew.truck
	if crew.active.kind == "pretrip":
		for k: String in ROUND:
			var q: Array = ROUND[k]
			var at: Vector3 = q[0] + (Vector3(0, 0, t.axles[0]) if k == "tires" else Vector3.ZERO)
			_use(k, t, at, q[1], func() -> String: return q[2], _check.bind(k), func() -> String: return ["Look it over", q[5], ""][_stage(k)])
		return
	_use("prop", t, Vector3(1.24, 1.35, 1.95), Vector3(0.36, 0.70, 0.50), func() -> String: return "Safety prop" if up() else "", _prop, func() -> String: return "Take it out" if info().prop else "Set it under the hopper", 0.6)
	_use("rinse", t, Vector3(0, 1.45, 3.35), Vector3(1.9, 1.2, 0.7), func() -> String: return "Inside of the hopper" if up() else "", _rinse, func() -> String: return "" if int(info().rinse) >= RINSES else ("Wash it out" if held else "You need the wash-down hose from the water pipe"))
	for e: float in [-1.0, 1.0]:
		var k := "left" if e < 0.0 else "right"
		_use(k, t, Vector3(e * 1.22, 0.45, SweepBody.BROOM.z), Vector3(0.50, 0.55, 0.70), func() -> String: return "%s gutter broom%s" % [k.capitalize(), ["", ", off", ", new"][int(info()[k])]], _broom.bind(k), func() -> String: return ["Take the worn one off", "Put the new one on", ""][int(info()[k])], 1.2)
	_use("filter", t, Vector3(1.12, 2.25, -0.26), Vector3(0.34, 0.80, 0.55), func() -> String: return "Dust filter", _filter, func() -> String: return "" if info().filter else "Put a clean one in", 1.2)
	if is_instance_valid(crew._pipe):
		_use("hose", crew._pipe, Vector3(0.55, 0.85, 0.25), Vector3(0.40, 0.90, 0.40), func() -> String: return "Wash-down hose", _hose, func() -> String: return "Hang it up" if held else "Take it", 0.0)
	var p := MeshInstance3D.new()
	p.mesh = StormModels.prop()
	t.add_child(p)
	p.position = Vector3(1.0, 1.10, 1.95)
	_n.bar = p
	_show()


func _show() -> void:
	if _n.has("bar"):
		_n.bar.visible = info().prop
		crew.truck.propped = info().prop


## Whether the hopper is all the way up.
func up() -> bool:
	return crew.truck.tip and crew.truck._lean > 0.95


func _here() -> bool:
	if crew.in_yard():
		return true
	GameState.toast.emit("Park the sweeper beside the water pipe first.", "warn")
	return false


# ---------------------------------------------------------------- the look all round

## 0 before anybody has looked, 1 when something is wrong with it, 2 when it is fine.
func _stage(k: String) -> int:
	return int(info().seen.get(k, 0))


func _check(k: String) -> void:
	if not on() or _stage(k) == 2:
		return
	var t := crew.truck
	if absf(t.speed) > 0.2 or crew.base().gap(t.global_position) > 1.0:
		GameState.toast.emit("Do that in the yard, with the sweeper parked.", "warn")
		return
	var q: Array = ROUND[k]
	var bad: bool = _stage(k) == 0 and k in crew.active.get("bad", [])
	GameState.toast.emit(q[4] if bad else (q[6] if _stage(k) == 1 else q[3]), "warn" if bad else "good")
	crew._noise(t.to_global(q[0]), "clunk" if _stage(k) == 1 else "click")
	info().seen[k] = 1 if bad else 2


# ---------------------------------------------------------------- the wash and the new brooms

func _prop() -> void:
	if not up():
		return
	info().prop = not info().prop
	crew._noise(crew.truck.to_global(Vector3(1.0, 1.4, 1.95)), "clunk")
	_show()


func _rinse() -> void:
	if not up() or int(info().rinse) >= RINSES:
		return
	if not held:
		GameState.toast.emit("The wash-down hose hangs on the water pipe.", "warn")
		return
	if crew.truck.load_ > 0.05:
		GameState.toast.emit("Let it empty first.", "warn")
		return
	if not info().prop:
		crew.blame(12, "Worked under a raised hopper without the safety prop")
	info().rinse = int(info().rinse) + 1
	crew._noise(crew.truck.to_global(Vector3(0, 1.45, 3.35)), "rattle")
	if int(info().rinse) >= RINSES:
		GameState.toast.emit("Clean down to the steel, and it doesn't smell anymore.", "good")


func _broom(k: String) -> void:
	if not _here() or int(info()[k]) >= 2:
		return
	if crew.truck.brooms:
		GameState.toast.emit("Lift the brooms first.", "warn")
		return
	info()[k] = int(info()[k]) + 1
	crew._noise(crew.truck.to_global(Vector3(-1.2 if k == "left" else 1.2, 0.5, SweepBody.BROOM.z)), "clunk")
	if int(info()[k]) == 2:
		GameState.toast.emit("The new broom is on, and the pin is in.", "good")


func _filter() -> void:
	if not _here() or info().filter:
		return
	info().filter = true
	crew._noise(crew.truck.to_global(Vector3(1.1, 2.2, -0.26)), "clunk")
	GameState.toast.emit("A clean filter. The fan can breathe again.", "good")


func _hose() -> void:
	if held:
		put_away()
		return
	if not _here():
		return
	held = true
	_in_hand = MeshInstance3D.new()
	_in_hand.mesh = StormModels.nozzle()
	game.player.cam.add_child(_in_hand)
	_in_hand.position = Vector3(0.26, -0.36, -0.50)
	_line = MeshInstance3D.new()
	_line.mesh = ImmediateMesh.new()
	_line.material_override = HoseLine.paint(Color(0.10, 0.35, 0.16))
	_line.top_level = true
	add_child(_line)
	_line_t = 0.0


func work_on(delta: float) -> void:
	if not held:
		return
	if game.player.truck or not on():
		put_away()
		return
	_line_t -= delta
	if _line_t > 0.0 or not is_instance_valid(crew._pipe):
		return
	_line_t = 0.08
	var from: Vector3 = crew._pipe.to_global(Vector3(0.55, 0.80, 0.25))
	var to: Vector3 = game.player.cam.global_transform * Vector3(0.26, -0.40, 0.10)
	var pts := PackedVector3Array()
	for i in 13:
		var u := i / 12.0
		var p := from.lerp(to, u)
		p.y = maxf(from.y - 0.74, lerpf(from.y, to.y, u) - 1.4 * sin(PI * u))
		pts.append(p)
	HoseLine.draw(_line.mesh as ImmediateMesh, pts, 0.022)
	_line.set_meta("hose", [pts, Color(0.10, 0.35, 0.16), 0.022])


# ---------------------------------------------------------------- how it stands

func checks() -> Array:
	var i := info()
	if crew.active.kind == "pretrip":
		var bad: Array = crew.active.get("bad", [])
		var seen: int = ROUND.keys().filter(func(k: String) -> bool: return _stage(k) > 0).size()
		return [["Looked over: %d of %d" % [seen, ROUND.size()], seen == ROUND.size()],
			["Everything you found is fixed", seen == ROUND.size() and bad.all(func(k: String) -> bool: return _stage(k) == 2)]]
	return [["Hopper washed out", int(i.rinse) >= RINSES], ["Both gutter brooms changed", int(i.left) >= 2 and int(i.right) >= 2], ["Dust filter changed", i.filter],
		["Wash-down hose hung up", not held], ["Brooms up, hopper down, everything off", crew.truck.stowed()]]


func card() -> String:
	if crew.active.kind == "pretrip":
		return "Looked over: %d of %d" % [ROUND.keys().filter(func(k: String) -> bool: return _stage(k) > 0).size(), ROUND.size()]
	return "Done: %d of 3" % [int(int(info().rinse) >= RINSES) + int(int(info().left) >= 2 and int(info().right) >= 2) + int(info().filter)]


## The next thing to do, for the walk-through: [what, the thing to take hold of]. ["", null] when all of it is done.
func next() -> Array:
	var i := info()
	if crew.active.kind == "pretrip":
		for k: String in ROUND:
			if _stage(k) < 2:
				return [k, _n.get(k)]
		return ["", null]
	if int(i.rinse) < RINSES:
		if not up():
			return ["raise", null]
		if crew.truck.load_ > 0.05:
			return ["empties", null]
		if not i.prop:
			return ["prop", _n.get("prop")]
		return ["rinse" if held else "hose", _n.get("rinse" if held else "hose")]
	if held:
		return ["hang", _n.get("hose")]
	if i.prop:
		return ["unprop", _n.get("prop")]
	if crew.truck.tip or crew.truck._lean > 0.02:
		return ["lower", null]
	for k: String in ["right", "left"]:
		if int(i[k]) < 2:
			return [k, _n.get(k)]
	return ["", null] if i.filter else ["filter", _n.get("filter")]
