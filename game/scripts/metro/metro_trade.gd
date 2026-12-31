class_name MetroTrade
extends Crew
## The metro train operator: signs on at the yard, checks a train, takes it out and runs it to the timetable, stop by stop.
## The trains, signals and clock are MetroSim's; this is what the operator does in the cab, what goes wrong, and the marks.

## The names of stations and lines are the map's: see MetroNet.runs(). "weft" is the relief on the other line, where there is one.
const KINDS := {
	"first": ["First run out", ["Your first solo. Bring a train out of the yard and take it as far as {first}.", "We need one more train for the rush. Take it out; someone will relieve you at {first}."], 24, 260, 0, "An ordinary run"],
	"relief": ["Take over a train", ["The operator on the {to}bound finishes at {meet}. Take the train down to {yard}.", "Relief needed at {meet}. It's a straight run to the end of the line."], 20, 240, 0, "An ordinary run"],
	"trip": ["Full run {from}", ["Take a train out of the yard and run the whole {line} up to {out}."], 38, 420, 0, "An ordinary run"],
	"door": ["Relief run, door trouble", ["The operator says a door has been slow all morning. Keep an eye on it.", "Take over {to}bound at {meet}. There's a note about a door."], 24, 380, 1, "A door jammed in its track"],
	"held": ["Relief run, signal trouble", ["Take over {to}bound at {meet}. Signals have been acting up past {past}."], 24, 380, 1, "A track circuit showing a train that isn't there"],
	"round": ["Round trip", ["Out of the yard, up to {out}, turn around and come back. A full round of the {line}."], 66, 760, 1, "An ordinary run"],
	"weft": ["Relief on the {other}", ["We're short on the {other}. Pick up the {other_to}bound at {other_meet} and take it to {other_end}."], 24, 340, 1, "An ordinary run"],
	"alarm": ["Relief run, rider needs help", ["Take over {to}bound at {meet}. It's packed and it's warm in there."], 24, 420, 2, "A rider who felt sick"],
	"slow": ["Relief run, track work", ["Crews are working on the track {to} of {work}. Watch for the speed boards."], 24, 380, 2, "An ordinary run"],
	"brake": ["Relief run, sluggish train", ["The last operator says the train feels heavy, like something is holding it back."], 26, 460, 2, "Brakes dragging on one car"],
	"power": ["Relief run, power trouble", ["The power department is chasing a breaker {power}. Take the {to}bound at {meet}."], 26, 460, 3, "A breaker that tripped at the substation"],
}
const FAULTS := ["door", "held", "alarm", "brake", "power"]
const YARD := ["first", "trip", "round"]
const SAFE := 35

var metro: Metro
var runs := {}                      # where the runs go, on this map
var _kinds := {}
var cab := {}                       # what is set in the cab: key, lights, tested
var _repeat := 0.0
var _hold := 0.0
var _held := ""
var _fix: Usable
var _sick: Human
var _gauges_: Array[Usable] = []
var _pc: DeskPc
var _paper: Usable
var _horn := AudioStreamPlayer.new()
var _buzz := AudioStreamPlayer.new()


func _init() -> void:
	id = "metro"
	title = "Metro train operator"
	group = "Transit"
	icon = "train"
	company = Maps.agency("metro", "City Metro")
	blurb = "Drive the trains under the city, stop by stop and on time."
	pitch = "Sign on at the yard, check your train and take it out. Watch the signals, stop at the mark, open the right doors and leave on time. When something breaks between stations, it's up to you."
	channel = "Metro control"
	levels = ["Student operator", "Operator", "Senior operator", "Line instructor", "Chief operator"]
	tools = ["Hands", "", ""]
	parts = {}
	vehicle = "van"
	opinion = "Riders' opinion"
	grant = "From the transit agency for next week"
	remembers = "riders remember"
	helper = MetroCoach.new()
	guide = [
		["Stuck?", "Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\n\"Skip the drive\" on the Jobs page takes you there. You work with your hands and the cab, so there are no tools to carry. {train_stand} gets you out of the seat.\nWhen something is wrong with the signals, the power or the time, ask Metro control: it's under Calls on your phone ({phone}).\nIf you can't get out of a spot, press Esc and choose \"Put me back by the van\"."],
		["The handle", "One handle does it all. Forward gives power, 1 to 4. The middle is coast. Back gives brakes, 1 to 4. Brake 2 is a comfortable stop from any speed; Brake 4 is as hard as a normal stop gets. {train_stop} is the emergency brake: people fall over, so save it for emergencies."],
		["Signals and the cab limit", "The line is cut into blocks, and only one train may be in each. Green: at least two blocks are clear. Yellow: the next signal is red. Red: stop. The LIMIT in the cab works all that out for you and never goes above what the curve allows. Stay over it for more than a few seconds and the train brakes by itself. Pass a red signal and it trips: the emergency brake comes on and you have to call control."],
		["Stopping at the mark", "Stop with the cab at the yellow S5 board, within 3 feet. Begin with Brake 2 when the display says so, ease to Brake 1 near the end, and let it roll the last few feet."],
		["Doors", "Check which side the platform is on before you touch a door button. Opening the side over the tracks is the worst mistake an operator can make. Before you close, look at the platform cameras. The train won't take power until every door is shut."],
		["Time", "The display on your job card shows when to leave. Never leave early: people plan around it. A minute late is better than a second early."],
		["Turning back", "At the end of the line, take your key out, walk through the train to the other cab and put it in there. The back is now the front."],
		["When something goes wrong", "A door that won't close: find the one with the amber light and lock it out of use. A rider's alarm: go on to the next station, never stop in the tunnel. Brakes dragging: read the gauge in each car and cut out the one that stays up. Power gone: coast, stop if you have to, and call control. Then write it up on the run sheet."],
	]


func _wire() -> void:
	metro = game.main.metro
	if metro.net:
		runs = metro.net.runs(Maps.here().get("metro", {}))
		for k: String in KINDS:
			if k == "weft" and not runs.has("other"):
				continue
			var q: Array = KINDS[k].duplicate()
			q[0] = q[0].format(runs.words)
			q[1] = q[1].map(func(t: String) -> String: return t.format(runs.words))
			_kinds[k] = q
		helper.lessons = MetroCoach.LESSONS.duplicate(true)
		helper.lessons.metro_first[1] = helper.lessons.metro_first[1].format(runs.words)
	add_child(_horn)
	add_child(_buzz)
	_horn.stream = Sounds.train_horn()
	_horn.pitch_scale = 1.35
	_buzz.stream = Sounds.small("beep")


func kinds() -> Dictionary:
	return _kinds if not _kinds.is_empty() else KINDS


func alike(kind: String) -> Array:
	return FAULTS if kind in FAULTS else []


func train() -> MetroTrain:
	return active.get("t")


func seated() -> bool:
	return train() != null and metro.ride.get("seat", -1) >= 0 and metro.ride.cars.train == train()


func aboard() -> bool:
	return train() != null and not metro.ride.is_empty() and metro.ride.cars.train == train()


# ---------------------------------------------------------------- where the work is

func depot() -> Dictionary:
	return metro.net.data.depot


func _find_place(j: Dictionary) -> void:
	var other: bool = j.kind == "weft"
	j.line = runs.other if other else runs.line
	j.info.legs = 0
	if j.kind in YARD:
		var n: int = _rng.randi() % depot().board.size()
		j.yard = n
		j.way = -1
		j.from = runs.yard
		j.to = runs.first if j.kind == "first" else (runs.yard if j.kind == "round" else runs.out)
		j.spot = "%s yard, track %d" % [runs.words.yard, n + 1]
		j.at = MetroNet.v3(depot().spawn)
	else:
		j.way = 1
		j.from = runs.other_meet if other else runs.meet
		j.to = runs.other_end if other else runs.yard
		var s: MetroNet.Station = metro.net.stations[j.from]
		j.spot = "%s, %sbound platform" % [s.name, runs.words.other_to if other else runs.words.to]
		j.at = meeting(j)


## Where the operator waits for the train: at the head of it, on its side of the platform.
func meeting(j: Dictionary) -> Vector3:
	var s: MetroNet.Station = metro.net.stations[j.from]
	return s.place(39.0 * int(j.way), 1.07, 3.4 * int(j.way))


func turn_up(driven: bool) -> bool:
	if metro.net == null or depot().is_empty():
		return false
	_leave_train()
	var s: MetroNet.Station = metro.net.stations[depot().station]
	var park := MetroNet.v3(s.ways[0].p)
	await game._travel("%s yard" % s.name, park, driven, func() -> Array: return game.kerbside(park))
	var f := MetroNet.v3(depot().spawn_face)
	await metro.put(MetroNet.v3(depot().spawn), atan2(-f.x, -f.z))
	_furnish()
	return true


func home_at() -> Vector3:
	return super() if metro.net == null or depot().is_empty() else MetroNet.v3((metro.net.stations[depot().station] as MetroNet.Station).ways[0].p)


## The way on foot from the crew room to a train: out by the door, along the walkway and up beside its first door. The next
## place on it that has not been reached yet.
func to_train() -> Vector3:
	var d: Dictionary = depot()
	var b: Dictionary = d.board[int(active.yard)]
	var along := Vector3(d.d[0], 0, d.d[1])
	var walk := MetroNet.v3(d.walk)
	var foot := MetroNet.v3(b.foot)
	var door := MetroNet.v3(d.door)
	var over := along.cross(Vector3.UP)
	var list := [door - over * 2.2 * signf(over.dot(walk - MetroNet.v3(d.spawn))), door, walk, foot - along * along.dot(foot - walk), foot, MetroNet.v3(b.p)]
	var at := game.player.global_position
	var i: int = active.info.get("way", 0)
	for k in range(i, list.size()):
		if Vector2(at.x - list[k].x, at.z - list[k].z).length() < 1.1:
			i = mini(k + 1, list.size() - 1)
	active.info.way = i
	return list[i]


func _leave_train() -> void:
	if not metro.ride.is_empty():
		metro.ride = {}
		game.player.perch = {}


func _furnish() -> void:
	if is_instance_valid(_pc):
		return
	_pc = DeskPc.new()
	_pc.game = game
	metro.add_child(_pc)
	_pc.global_position = MetroNet.v3(depot().desk)
	var f := MetroNet.v3(depot().desk_face)
	_pc.global_basis = Basis.looking_at(f, Vector3.UP)
	game.devices.desks.append(_pc)
	_pc.tree_exited.connect(func() -> void: game.devices.desks.erase(_pc))
	var side := f.cross(Vector3.UP)
	var at := MetroNet.v3(depot().desk) + side * 0.62 + f * 0.12
	var k := MetroKit.new()
	k.box(Vector3(-0.15, 0.0, -0.11), Vector3(0.15, 0.012, 0.11), Color(0.42, 0.26, 0.12), MetroKit.PAINT, 0.5)
	k.box(Vector3(-0.13, 0.012, -0.10), Vector3(0.13, 0.016, 0.10), Color(0.92, 0.92, 0.88), MetroKit.PAINT, 0.5)
	var n := MetroKit.node(metro, k.mesh(), at)
	_paper = Usable.make(n, Vector3(0, 0.03, 0), Vector3(0.36, 0.10, 0.28), "Run sheet", _take_sheet, func() -> String: return "Sign on and take it" if active.has("yard") and did("sheet") == 0 else "")
	# The desk has no monitor of its own.
	var m := MetroKit.new()
	m.box(Vector3(-0.36, 0.10, 0.18), Vector3(0.22, 0.46, 0.21), Color(0.05, 0.05, 0.055), MetroKit.PAINT, 0.2)
	m.box(Vector3(-0.11, 0.0, 0.17), Vector3(-0.03, 0.12, 0.22), Color(0.05, 0.05, 0.055), MetroKit.PAINT, 0.2)
	MetroKit.node(_pc, m.mesh())


func _take_sheet() -> void:
	if not active.has("yard"):
		GameState.toast.emit("You have no run from the yard. Pick one on the computer.", "info")
	elif did("sheet") == 0:
		deed("sheet")
		GameState.toast.emit("Signed on. Your train is on track %d." % (int(active.yard) + 1), "good")


func go_to(j: Dictionary) -> void:
	_leave_train()
	if j.has("yard"):
		await turn_up(true)
		return
	var s: MetroNet.Station = metro.net.stations[j.from]
	var way: Dictionary = (metro.net.stations[s.below] if s.below != "" else s).ways[0]
	var at := MetroNet.v3(way.p)
	await game._travel(s.name, at, true, func() -> Array: return game.kerbside(at))
	# No use standing about: the clock goes on to a minute before the train.
	if not Party.on:
		var next := _next_train(j)
		if next and _eta(next, j) > 75.0:
			game.pass_time((_eta(next, j) - 60.0) / 60.0)
			metro._clock(0.0)
	var look := s.r * int(j.way) - s.d * int(j.way)
	await metro.put(meeting(j), atan2(-look.x, -look.z))


# ---------------------------------------------------------------- the scene

func _set_the_scene() -> void:
	cab = {"key": false, "lights": false, "tested": false, "end": 0}
	active.t = null
	active.stops = []               # how each one went: {id, off, late}
	active.excused = 0.0
	active.stage = 0
	active.said = ""                # what control has said last
	if active.has("yard"):
		var t := metro.sim.in_yard("yard%d" % (int(active.yard) + 1), runs.line)
		t.open[0] = true
		t.doors[0] = 1.0
		t.lit = true
		active.t = t
		active.seen = {}
	if active.kind == "slow":
		var l: Array = metro.net.lines[runs.line].stations
		var a: float = metro.net.stations[runs.work].at[0][1]
		var gap: float = float(metro.net.stations[l[l.find(runs.work) + 1]].at[0][0]) - a
		var from := a + minf(260.0, gap * 0.35)
		metro.boards([[runs.line + "0", from, from + minf(330.0, gap * 0.45), 15]])


# ---------------------------------------------------------------- a job half done

func built() -> bool:
	return true


## Where the train stands in the yard, along its way out.
static func _berthed(t: MetroTrain) -> float:
	return t.path.legs[0][0].length - 157.0 if t.path.legs[0][0].kind == "yard" else -INF


## The other trains run on by the clock, so one that is between stations when the game is left stands at the last platform
## again, or in the yard. The time that takes is not held against anybody.
func pack_job() -> Dictionary:
	var d := {"job": Unfinished.slim(active), "city": {}, "cab": cab.duplicate()}
	var t := train()
	if t == null or t.ai:
		return d
	var own: Dictionary = d.job
	d.wire = metro.sim.wire(t, cab.key)
	d.rest = t.rest
	d.wire[17] = -4
	if t.state == "run":
		var i := -1
		for k in t.path.stops.size():
			if t.path.stops[k].get("done", false):
				i = k
		var at: float = t.path.stops[i].x if i >= 0 else _berthed(t)
		if i < 0 and at < 0.0:
			return {}
		var w := t.path.where(at)
		d.wire[5] = w[0].id
		d.wire[6] = w[1]
		d.wire[7] = 0.0
		d.wire[8] = 0.0
		d.wire[11] = maxi(i, 0)
		if i >= 0:
			d.wire[9] = "stop"
			d.wire[12] = 2 if t.path.stops[i].side > 0 else 1
		own.excused += metro.sim.time - float(active.get("stood", metro.sim.time))
		own.looked = false
		if active.kind in FAULTS and active.stage in [2, 3]:
			# The block that was red stays the one: nearer to the end of the line there may be no other to take.
			own.stage = 2 if active.kind == "held" else 1
			d.wire[15] = []
			for k: String in ["from", "wait", "door"] + (["car"] if active.kind == "alarm" else []):
				own.info.erase(k)
	d.ride = [metro.ride.c, metro.ride.x, metro.ride.z, metro.ride.seat] if aboard() else []
	return d


func unpack_job(d: Dictionary) -> bool:
	super(d)
	cab = d.cab.duplicate()
	if not d.has("wire"):
		return true
	if train():
		metro.sim.remove(train())
	metro.awake = true
	metro._clock(0.0)
	var t := metro.sim.hear(null, d.wire)
	if t == null:
		return false
	# The timetable may have had this very train under way already. It stands where it was left, not where that one is.
	var x := t.path.find(d.wire[5], d.wire[6])
	if x < 0.0:
		return false
	t.x = x
	t.away = false
	t.ai = false
	t.keyed = false
	t.rest = d.rest
	t.doors = t.open.map(func(yes: bool) -> float: return 1.0 if yes else 0.0)
	active.t = t
	metro.sim.trains.assign(metro.sim.trains.filter(func(o: MetroTrain) -> bool: return o == t or not o.ai or not metro.sim._touch(o, t)))
	metro.sim._occupy()
	if active.kind == "brake" and active.stage == 1:
		t.weak = int(active.info.get("car", -1))
	elif active.kind == "held" and active.stage in [2, 3]:
		metro.sim.stop_here[active.info.red.res] = "track circuit"
	elif active.kind == "held" and active.stage == 4:
		_past_the_red(t)
	elif active.kind == "power" and active.stage in [2, 3]:
		metro.sim.dead = [[runs.line + "0", -1e9, 1e9]]
	if t.state == "yard" and d.ride.is_empty():
		active.info.way = 0
	else:
		_board_again(t, d.ride if not d.ride.is_empty() else [0, 0.0, -6.0, -1])
	return true


## Back in the train, once the tunnel round it is there.
func _board_again(t: MetroTrain, at: Array) -> void:
	var on := t.car(int(at[0]))
	await metro.put(on * Vector3(at[1], MetroCars.FLOOR, at[2]), on.basis.get_euler().y)
	if t != train():
		return
	metro.awake = true
	metro._near(game.player.global_position)
	if not metro.shown.has(t):
		return
	metro.get_on(metro.shown[t], int(at[0]), at[1], at[2])
	if int(at[3]) >= 0:
		metro.sit(int(at[3]))
	if active.stage == 2 and active.kind == "door" and not t.stuck.is_empty():
		active.info.door = t.stuck[0]
		_door_fix(t)
	elif active.stage == 2 and active.kind == "alarm":
		t.alarm = int(active.info.car)
		_alarm_fix(t)


func _clear_the_scene() -> void:
	metro.sim.stop_here.clear()
	metro.sim.dead.clear()
	if active.kind in ["slow", "held"]:
		metro.boards([])
	var t := train()
	if t:
		if t.state == "yard":
			if aboard():
				metro.get_off(MetroNet.v3(depot().board[int(active.yard)].p))
			metro.sim.remove(t)
		else:
			metro.sim.give_back(t)
	if seated():
		metro.stand_up()
	_done_with_fix()
	for u in _gauges_:
		if is_instance_valid(u):
			u.queue_free()
	_gauges_.clear()
	_buzz.stop()
	_horn.stop()


func _done_with_fix() -> void:
	if is_instance_valid(_fix):
		_fix.queue_free()
	_fix = null
	if is_instance_valid(_sick):
		_sick.queue_free()
	_sick = null


# ---------------------------------------------------------------- every frame

func _work(delta: float) -> void:
	_buzzer()
	if active.is_empty():
		return
	if not active.has("yard") and train() == null:
		_meet()
	var t := train()
	if t == null:
		return
	if active.has("yard") and aboard():
		active.seen[metro.ride.c] = true
	if seated() and not t.ai and cab.key and not game.player.frozen:
		_keys(t, delta)
	elif _horn.playing:
		_horn.stop()
	if not t.ai:
		_watch_train(t)
		_trouble(t, delta)


func _keys(t: MetroTrain, delta: float) -> void:
	_repeat -= delta
	var to := 0
	if Input.is_action_pressed("train_power"):
		to = 1
	elif Input.is_action_pressed("train_brake"):
		to = -1
	if to == 0:
		_repeat = 0.0
	elif _repeat <= 0.0:
		_repeat = 0.28 if Input.is_action_just_pressed("train_power") or Input.is_action_just_pressed("train_brake") else 0.15
		notch(t.notch + to)
	if Input.is_action_just_pressed("train_stop"):
		_emergency(t)
	var side := "left" if Input.is_action_pressed("train_left") else ("right" if Input.is_action_pressed("train_right") else "")
	if side != _held:
		_held = side
		_hold = 0.0
	elif side != "" and _hold >= 0.0:
		_hold += delta
		if _hold > 0.45:
			_hold = -1.0
			press_doors(side)
	if Input.is_action_pressed("train_horn") != _horn.playing:
		if _horn.playing:
			_horn.stop()
		else:
			_horn.play()


## Moves the handle.
func notch(to: int) -> void:
	var t := train()
	to = clampi(to, -4, 4)
	if to == t.notch:
		return
	t.notch = to
	Sounds.small("click")
	if t.emergency and to == -4 and t.v == 0.0:
		t.emergency = false
	game.hud._t = 0.0
	if to > 0 and not t.shut() and t.v == 0.0:
		GameState.toast.emit("No power: a door is still open.", "warn")
	if metro.shown.has(t) and to < 0:
		metro.shown[t].hiss()


func _emergency(t: MetroTrain) -> void:
	if t.emergency or t.v == 0.0:
		return
	t.emergency = true
	t.notch = -4
	GameState.toast.emit("Emergency brake!", "danger")
	if t.tripped == "" and not active.has("danger"):
		blame(5, "Pulled the emergency brake when Brake 4 would have done")


func _buzzer() -> void:
	var t := train() if not active.is_empty() else null
	var on := t != null and seated() and not t.ai and (t.over > 0.0 or t.penalty or t.tripped != "" and t.v > 0.0 or t.alarm >= 0 and did("fixed") == 0 and fmod(metro.sim.time, 3.0) < 0.6)
	if on and not _buzz.playing:
		_buzz.play()


# ---------------------------------------------------------------- taking over a train

## The next train this operator could take over, however far off.
func _next_train(j: Dictionary) -> MetroTrain:
	var best: MetroTrain = null
	for t in metro.sim.trains:
		if t.ai and t.line == j.line and t.way == int(j.way) and _eta(t, j) > 8.0 and (best == null or _eta(t, j) < _eta(best, j)):
			best = t
	return best


func _eta(t: MetroTrain, j: Dictionary) -> float:
	for i in t.path.stops.size():
		if t.path.stops[i].id == j.from:
			return metro.sim.due(t, i, false) - metro.sim.time if not t.path.stops[i].get("done", false) else -1.0
	return -1.0


## On the platform: the next train that comes in is theirs.
func _meet() -> void:
	var s: MetroNet.Station = metro.net.stations[active.from]
	var l := s.to_local(game.player.global_position)
	if absf(l.x) > 52.0 or absf(l.z) > 8.0 or absf(l.y - 1.05) > 1.5:
		return
	var t := _next_train(active)
	if t == null:
		return
	active.t = t
	t.trip.fixed = true
	GameState.toast.emit("Your train is %s away. Wait near the front of the platform." % _span(_eta(t, active)), "info")


static func _span(seconds: float) -> String:
	return "less than a minute" if seconds < 50.0 else ("about a minute" if seconds < 90.0 else "about %d minutes" % roundi(seconds / 60.0))


## What the trains have to say.
func heard(t: MetroTrain, what: String, info: Variant) -> void:
	if active.is_empty() or t != train():
		return
	if t.ai:
		if what == "arrived" and info == active.from:
			t.trip.hold = true
			GameState.toast.emit("\"She's all yours. Have a good run.\" Get in at the front car.", "good")
		return
	match what:
		"penalty":
			blame(10, "Too fast for too long: the train braked by itself")
		"released":
			GameState.toast.emit("Brakes released. Carry on.", "info")
		"tripped":
			blame(SAFE, "Passed a red signal")
			GameState.toast.emit("You passed a red signal. The train has tripped. Call control on the radio.", "danger")


# ---------------------------------------------------------------- the cab

func cab_hint(c: MetroCars, e: int, what: String) -> String:
	var t := train()
	if t == null or c.train != t or active.is_empty():
		return ""
	if t.ai and not (what == "seat" or what == "key" and t.trip.get("hold", false)):
		return ""
	var head := e == 0
	match what:
		"seat": return "" if metro.ride.get("seat", -1) == e else "Sit down"
		"key":
			if cab.key:
				return "Take the key out" if head else "The key is in the other cab"
			return "Put the key in and set it to forward"
		"lights": return "" if not head else ("Turn them off" if cab.lights else "Turn them on")
		"test": return "" if not head or not cab.key else ("Passed" if cab.tested else "Test the brakes")
		"left", "right": return "" if not head or not cab.key else ("Close them" if t.open[0 if what == "left" else 1] else "Open them")
		"monitor": return "Check the platform" if head and t.v == 0.0 else ""
		"radio": return "Call control"
		"speaker": return "Make an announcement"
		"sheet": return _sheet_hint()
		"handle": return "Emergency brake" if head and t.v > 0.0 else ""
	return ""


func _sheet_hint() -> String:
	if active.kind in FAULTS and did("fixed") > 0 and did("written") == 0:
		return "Write up what went wrong"
	return "Sign it" if finished_run() and did("signed") == 0 else "Read it"


func cab_use(c: MetroCars, e: int, what: String) -> void:
	var t := train()
	if t == null or c.train != t or active.is_empty():
		GameState.toast.emit("This isn't your train.", "info")
		return
	if cab_hint(c, e, what) == "":
		return
	match what:
		"seat":
			metro.sit(e)
		"key":
			_key(t, e)
		"lights":
			cab.lights = not cab.lights
		"test":
			_test(t)
		"left", "right":
			press_doors(what)
		"monitor":
			_look_at_platform(t)
		"radio":
			call_control()
		"speaker":
			_announce(t)
		"sheet":
			_sheet(t)
		"handle":
			_emergency(t)
	game.hud._t = 0.0


func _key(t: MetroTrain, e: int) -> void:
	Sounds.small("clunk")
	if cab.key:
		if e != 0:
			return
		if t.v > 0.0:
			GameState.toast.emit("Stop first.", "warn")
			return
		cab.key = false
		cab.lights = false
		t.notch = -4
		return
	if t.ai:
		# Relief: the train is theirs from now on.
		t.ai = false
		metro.sim.skip[t.line + str(t.chain)] = true
		t.trip.erase("hold")
		t.want = 0.0
		t.notch = -4
		t.push = 0.0
		cab.lights = true
		cab.tested = true
		var s := t.at_stop()
		active.opened = metro.sim.time
		active.busy_until = metro.sim.time + 3.0
		active.looked = false
		if not s.is_empty():
			t.trip.i = t.path.stops.find(s)
		active.owed = maxf(0.0, metro.sim.time + 25.0 - metro.sim.due(t, t.trip.i))
		_start_trouble(t)
	if e == 1:
		if not turning():
			GameState.toast.emit("That's the back of the train. The front cab is at the other end.", "info")
			return
		t.rest = metro.sim.rest_of(t)
		metro.sim.turn(t)
		active.info.legs = 1
		active.owed = maxf(0.0, metro.sim.time + 40.0 - t.trip.start)
		active.opened = metro.sim.time
		active.busy_until = metro.sim.time + 5.0
		active.looked = false
		t.state = "stop"
	cab.key = true
	cab.end = 0
	t.notch = -4


## At the far end of a round trip, with the key still to go to the other cab.
func turning() -> bool:
	var t := train()
	return active.kind == "round" and int(active.info.legs) == 0 and t != null and t.v == 0.0 and t.path.stops[-1].get("done", false)


func _test(t: MetroTrain) -> void:
	if t.notch != -4:
		GameState.toast.emit("Set the handle to Brake 4 first.", "warn")
		return
	cab.tested = true
	deed("tested")
	metro.shown[t].hiss()
	GameState.toast.emit("Brake test: 72 psi in all five cars, and it holds. Passed.", "good")


func press_doors(side: String) -> void:
	var t := train()
	var i := 0 if side == "left" else 1
	if t.v > 0.0:
		GameState.toast.emit("The doors are locked while the train moves.", "warn")
		return
	if t.open[i]:
		_close(t, i)
		return
	if t.state == "yard":
		t.open[i] = true
		return
	var s := t.at_stop()
	if s.is_empty() or absf(t.x - s.x) > 3.2:
		if s.is_empty() or t.x < s.x:
			GameState.toast.emit("Not at the platform yet. Roll up to the yellow S5 board.", "warn")
		else:
			GameState.toast.emit("Too far past the mark: the last doors are off the platform. Call control.", "warn")
		return
	t.open[i] = true
	if (s.side > 0) != (i == 1):
		blame(SAFE, "Opened the doors on the side with no platform")
		GameState.toast.emit("Wrong side! Close them now.", "danger")
		return
	if s.get("done", false):
		return
	s.done = true
	t.trip.i = t.path.stops.find(s)
	t.trip.came = metro.sim.time
	t.state = "stop"
	var late: float = metro.sim.time - metro.sim.due(t, t.trip.i, false) - active.excused - active.get("owed", 0.0)
	active.stops.append({"id": s.id, "off": t.x - s.x, "late": late})
	active.opened = metro.sim.time
	active.busy_until = metro.sim.time + _rng.randf_range(8.0, 14.0)
	active.looked = false
	metro.life.doors(t)
	if s.id == active.to and not turning():
		GameState.toast.emit("%s. This is as far as you go." % metro.net.stations[s.id].name, "good")
	elif turning():
		GameState.toast.emit("%s, end of the line. Take your key and walk to the other cab." % metro.net.stations[s.id].name, "good")


func _close(t: MetroTrain, i: int) -> void:
	if t.state != "yard":
		var right: bool = not t.at_stop().is_empty() and (t.at_stop().side > 0) == (i == 1)
		if right and metro.sim.time < active.get("busy_until", 0.0):
			blame(4, "Closed the doors on people getting on")
			t.load = maxi(5, t.load - 3)
		elif right and not active.get("looked", false):
			blame(3, "Closed the doors without checking the platform")
	t.open[i] = false
	if active.kind == "door" and active.stage == 1 and t.at_stop() == t.path.stops[mini(active.info.at, t.path.stops.size() - 1)]:
		var side := -1 if i == 0 else 1
		var c := 1 + _rng.randi() % 3
		active.info.door = [c, side, _rng.randi() % 3]
		t.stuck = [active.info.door]
		active.stage = 2
		active.info.from = metro.sim.time
		GameState.toast.emit("The doors aren't all closed.", "warn")
		_door_fix(t)


## What stands under the picture of the platform cameras, and whether it is something to wait for.
func camera_words(t: MetroTrain) -> Array:
	if active.is_empty() or t != train() or t.v > 0.0 or t.at_stop().is_empty():
		return ["NO PLATFORM", false]
	if not t.stuck.is_empty():
		return ["CAR %d: DOOR OPEN" % (t.stuck[0][0] + 1), true]
	if t.shut():
		return ["ALL DOORS CLOSED", false]
	return ["PEOPLE GETTING ON", true] if metro.sim.time < active.get("busy_until", 0.0) else ["PLATFORM CLEAR", false]


## The run sheet on its clip: when to leave each of the next stations.
func sheet_words(t: MetroTrain) -> String:
	if active.is_empty() or t != train() or float(t.trip.get("start", INF)) > 1e9:
		return "Checks first.\nControl gives you\nyour time."
	var out := []
	for k in range(t.trip.i, mini(int(t.trip.i) + 9, t.path.stops.size())):
		out.append("%s  %s" % [_exact(metro.sim.due(t, k)), metro.net.stations[t.path.stops[k].id].name])
	return "\n".join(out)


func _look_at_platform(t: MetroTrain) -> void:
	var busy: bool = metro.sim.time < active.get("busy_until", 0.0)
	GameState.toast.emit("People are still getting on." if busy else ("Platform clear." if t.stuck.is_empty() else "Car %d has a door that isn't closed." % (t.stuck[0][0] + 1)), "info" if busy else "good")
	if not busy:
		active.looked = true


func _announce(t: MetroTrain) -> void:
	var s := t.next_stop()
	var line := "This is a %s train to %s." % [metro.net.lines[t.line].name, metro.net.last(t.line, t.way).name]
	if t.v == 0.0 and t.at_stop().is_empty():
		line = "We're being held for a moment. We should be moving again shortly. Thanks for waiting."
	elif not s.is_empty():
		var st: MetroNet.Station = metro.net.stations[s.id]
		line = ("This is %s. " if t.at_stop() == s else "Next stop: %s. ") % st.name + ("Change here for the other line. " if metro.net.meets(s.id) else "") + "Doors open on the %s." % ("right" if s.side > 0 else "left")
	deed("said")
	GameState.toast.emit("You: \"%s\"" % line, "info")


func _sheet(t: MetroTrain) -> void:
	if active.kind in FAULTS and did("fixed") > 0 and did("written") == 0:
		deed("written")
		GameState.toast.emit("Written up for the shop: what failed, which car and when.", "good")
	elif finished_run() and did("signed") == 0:
		if cab.key:
			GameState.toast.emit("Take your key out first.", "warn")
			return
		deed("signed")
		GameState.toast.emit("Run sheet signed.", "good")
	else:
		var i: int = t.trip.i
		var out := []
		for k in range(i, mini(i + 3, t.path.stops.size())):
			if float(t.trip.start) < 1e9:
				out.append("%s %s" % [metro.net.stations[t.path.stops[k].id].name, Hud.clock(metro.sim.due(t, k))])
		GameState.toast.emit("Leave times: " + ", ".join(out) if not out.is_empty() else "Checks first. Control gives you a time when you call.", "info")


## The train is where this run ends, with its doors open.
func finished_run() -> bool:
	var t := train()
	if t == null or t.ai or active.stops.is_empty() or t.v > 0.0:
		return false
	return active.stops[-1].id == active.to and t.at_stop().get("id", "") == active.to and not turning() and (active.kind != "round" or int(active.info.legs) == 1)


# ---------------------------------------------------------------- the radio

func people() -> Array:
	return [["Metro control", "Signals, power and the timetable", call_control]]


func control(text: String) -> void:
	active.said = text
	GameState.toast.emit("Control: \"%s\"" % text, "info")


## What the walk round before a run still lacks.
func not_ready() -> String:
	var t := train()
	if active.seen.size() < MetroTrain.CARS:
		return "walk through all five cars"
	if not cab.key:
		return "put your key in"
	if not cab.lights:
		return "turn the headlights on"
	if not cab.tested:
		return "test the brakes"
	if not t.shut():
		return "close the doors"
	return ""


func call_control() -> void:
	var t := train()
	if active.is_empty() or t == null:
		GameState.toast.emit("Control: \"Nothing for you right now.\"", "info")
		return
	deed("called")
	if t.tripped != "":
		if t.v > 0.0:
			control("Stop your train first.")
			return
		t.tripped = ""
		t.emergency = false
		metro.sim.stop_here.clear()
		_past_the_red(t)
		control("That was a red signal. We'll talk about it when you're back. The line ahead is clear now: go on, slowly.")
		return
	if t.state == "yard":
		var lack := not_ready()
		if lack != "":
			control("Finish your checks first: %s." % lack)
			return
		var start := metro.sim.departure(runs.line, -1, metro.sim.time + 125.0)
		metro.sim.book(t, start)
		_start_trouble(t)
		control("Morning. You're the %s from %s. Your signal is coming up: take her to the platform." % [Hud.clock(start), runs.words.yard])
		return
	var s := t.at_stop()
	if not s.is_empty() and not s.get("done", false) and t.v == 0.0 and t.x > s.x + 3.2:
		s.done = true
		active.stops.append({"id": s.id, "off": 9.0, "late": 0.0})
		t.trip.i = mini(t.path.stops.find(s) + 1, t.path.stops.size() - 1)
		control("You're past the platform. Don't back up. Tell your riders and go on to the next station.")
		return
	match active.kind:
		"held":
			if active.stage == 2:
				active.stage = 3
				active.info.wait = metro.sim.time + 22.0
				control("We see it. The track circuit says there's a train in there, but there isn't. Stay put while we check.")
				return
		"power":
			if active.stage == 2:
				active.stage = 3
				active.info.wait = metro.sim.time + 40.0
				control("A breaker tripped at the substation. The power department is on it. Sit tight and tell your riders.")
				return
		"brake":
			if active.stage == 1:
				control("Sounds like brakes dragging. At the next stop, read the gauge in each car. Cut out the one that stays up.")
				return
		"alarm":
			if active.stage == 2:
				control("Understood. Don't stop in the tunnel. Medics will meet you at the next station.")
				return
		"door":
			if active.stage == 2:
				control("Find the door with the amber light on and lock it out of use. Then you can go.")
				return
	if t.why != "" and t.room < 40.0:
		control("There's a train ahead of you. You'll get a signal in a moment.")
	else:
		control("You're clear. Keep to your times.")


# ---------------------------------------------------------------- what the operator does with the train

func _watch_train(t: MetroTrain) -> void:
	if t.v == 0.0 and (t.state == "stop" or t.x <= _berthed(t) + 0.5):
		active.stood = metro.sim.time
	if t.v > 0.05:
		if t.state == "stop":
			_left(t)
		if t.worst > 1.3 and not t.emergency and t.tripped == "":
			blame(2, "Threw people around with a hard start or stop")
		if active.kind == "alarm" and active.stage == 2:
			active.info.moved = true
	elif t.state == "run" and active.kind == "alarm" and active.stage == 2 and t.at_stop().is_empty() and t.room > 60.0:
		blame(8, "Stopped between stations with a sick rider on board")
	t.worst = 0.0


func _left(t: MetroTrain) -> void:
	var i: int = t.trip.i
	var early: float = metro.sim.due(t, i) - metro.sim.time
	if early > 3.0:
		blame(5, "Left %s %d seconds early" % [metro.net.stations[t.path.stops[i].id].name, roundi(early)])
	t.trip.i = mini(i + 1, t.path.stops.size() - 1)
	t.state = "run"
	t.load = maxi(4, int(lerpf(t.load, metro.sim.crowd(t.line), 0.4)))


## Seconds until the train may leave: the clock, and the doors have been open long enough.
func to_go(t: MetroTrain) -> float:
	return maxf(metro.sim.due(t, t.trip.i) - metro.sim.time, 0.0)


# ---------------------------------------------------------------- what goes wrong

func _start_trouble(t: MetroTrain) -> void:
	active.info.at = mini(int(t.trip.i) + (1 if active.has("yard") else 1 + _rng.randi() % 2), t.path.stops.size() - 2)
	active.stage = 1
	if active.kind == "brake":
		t.weak = _rng.randi() % MetroTrain.CARS
		active.info.car = t.weak


func _trouble(t: MetroTrain, _delta: float) -> void:
	var now := metro.sim.time
	match active.kind:
		"held":
			if active.stage == 1 and t.state == "run" and t.trip.i > active.info.at:
				for b: Dictionary in t.path.parts:
					# Between stations, where the train has to stand in the tunnel.
					if b.what == "line" and b.a > t.x + 850.0 and t.path.stops.all(func(s: Dictionary) -> bool: return b.a > s.x + 60.0 or b.a < s.x - 160.0):
						metro.sim.stop_here[b.res] = "track circuit"
						active.info.red = b
						active.stage = 2
						break
			elif active.stage == 2 and t.v == 0.0 and not active.info.has("from") and t.why == active.info.red.res and t.room < 60.0:
				active.info.from = now
			elif active.stage == 3 and now > active.info.wait:
				active.stage = 4
				metro.sim.stop_here.clear()
				_past_the_red(t)
				deed("fixed")
				active.excused += now - float(active.info.get("from", now)) + 80.0
				control("The block is empty: we checked. Go ahead past that signal, no more than 15 until the next one.")
		"power":
			if active.stage == 1 and t.state == "run" and t.trip.i > active.info.at and t.x > t.path.stops[active.info.at].x + 260.0:
				active.stage = 2
				active.info.from = now
				metro.sim.dead = [[runs.line + "0", -1e9, 1e9]]
				GameState.toast.emit("The third rail is dead: no power.", "warn")
			elif active.stage == 3 and now > active.info.wait:
				active.stage = 4
				metro.sim.dead.clear()
				deed("fixed")
				active.excused += now - active.info.from + 30.0
				control("Power's back on. You can go when your signal is clear.")
		"alarm":
			if active.stage == 1 and t.state == "run" and t.trip.i > active.info.at and t.x > t.path.stops[active.info.at].x + 220.0:
				active.stage = 2
				t.alarm = 1 + _rng.randi() % 3
				active.info.car = t.alarm
				GameState.toast.emit("A rider pulled the alarm in car %d." % (t.alarm + 1), "danger")
				_alarm_fix(t)
			elif active.stage == 2 and t.state == "stop" and not active.info.has("from"):
				active.info.from = now
		"brake":
			if active.stage == 1 and _gauges_.is_empty() and metro.shown.has(t):
				_brake_gauges(t)
			if t.state == "stop" and not active.info.has("from"):
				active.info.from = now


## Fifteen miles an hour as far as the end of the block that was red.
func _past_the_red(t: MetroTrain) -> void:
	var b: Dictionary = active.info.get("red", {})
	if b.is_empty():
		return
	var w := t.path.where((float(b.a) + float(b.b)) / 2.0)
	var half := (float(b.b) - float(b.a)) / 2.0
	metro.sim.set_slow([[w[0].id, w[1] - half, w[1] + half, 15]])


func _car(t: MetroTrain, i: int) -> Node3D:
	return metro.shown[t].cars[i]


func _door_fix(t: MetroTrain) -> void:
	var d: Array = active.info.door
	_fix = Usable.make(_car(t, d[0]), Vector3(d[1] * 1.28, MetroCars.FLOOR + 1.1, MetroTrain.DOORS[d[2]]), Vector3(0.3, 2.0, 1.4), "Car %d, door that won't close" % (d[0] + 1))
	_fix.second = func() -> void:
		t.stuck.clear()
		t.cut.append(d)
		active.stage = 4
		deed("fixed")
		Sounds.small("clunk")
		active.excused += metro.sim.time - active.info.from + 40.0
		GameState.toast.emit("A bottle cap was wedged in the track. The door is locked shut and tagged.", "good")
		_done_with_fix()
	_fix.second_hint = "Push it shut and lock it out of use"
	_fix.hold = 2.5


func _alarm_fix(t: MetroTrain) -> void:
	var i: int = active.info.car
	_sick = Human.make(_rng.randi())
	_car(t, i).add_child(_sick)
	_sick.position = Vector3(-0.95, MetroCars.FLOOR, 1.6)
	_sick.rotation.y = -PI / 2.0
	_fix = Usable.make(_car(t, i), Vector3(-1.2, MetroCars.FLOOR + 1.35, 1.0), Vector3(0.35, 0.5, 1.4), "Rider's alarm, car %d" % (i + 1))
	_fix.second = func() -> void:
		if t.v > 0.0 or t.at_stop().is_empty():
			GameState.toast.emit("Get the train to a platform first.", "warn")
			return
		t.alarm = -1
		active.stage = 4
		deed("fixed")
		active.excused += metro.sim.time - float(active.info.get("from", metro.sim.time)) + 40.0
		GameState.toast.emit("She felt faint. The station's people have her now, and the alarm is reset.", "good")
		_done_with_fix()
	_fix.second_hint = "Help the rider and reset the alarm"
	_fix.hold = 3.0


func _brake_gauges(t: MetroTrain) -> void:
	for i in MetroTrain.CARS:
		var u := Usable.make(_car(t, i), Vector3(1.26, MetroCars.FLOOR + 1.45, 1.08), Vector3(0.16, 0.34, 0.34), "Brake gauge, car %d" % (i + 1), _read_gauge.bind(t, i), "Read it")
		var k := MetroKit.new()
		k.box(Vector3(0.0, -0.13, -0.13), Vector3(0.06, 0.13, 0.13), Color(0.82, 0.83, 0.80), MetroKit.PAINT, 0.6)
		MetroKit.node(u, k.mesh())
		MetroKit.words(u, "BRAKE", Vector3(-0.004, 0.06, 0), 0.05, Color(0.1, 0.1, 0.1), -PI / 2.0)
		u.second = _cut_out.bind(t, i)
		u.second_hint = "Cut out this car's brakes"
		u.hold = 2.0
		_gauges_.append(u)


func _read_gauge(t: MetroTrain, i: int) -> void:
	if t.v > 0.0 and i == t.weak:
		pass
	deed("read", i)
	GameState.toast.emit("Car %d: %s" % [i + 1, "38 psi, and it won't come down. The brakes are dragging." if i == t.weak else "0 psi with the brakes released. Normal."], "warn" if i == t.weak else "info")


func _cut_out(t: MetroTrain, i: int) -> void:
	if t.v > 0.0:
		GameState.toast.emit("Not while the train is moving.", "warn")
		return
	if i != t.weak:
		blame(8, "Cut out good brakes on car %d" % (i + 1))
		return
	t.weak = -1
	active.stage = 4
	deed("fixed")
	active.excused += metro.sim.time - float(active.info.get("from", metro.sim.time)) + 40.0
	GameState.toast.emit("The brakes on car %d are cut out. The other four are plenty." % (i + 1), "good")


# ---------------------------------------------------------------- the job card and the report

func set_up() -> bool:
	return not active.is_empty() and cab.has("key")


func checks() -> Array:
	var out := []
	if active.has("yard"):
		out.append(["Sign on and take the run sheet", did("sheet") > 0])
		out.append(["Check the train", active.t != null and (active.t.state != "yard" or not_ready() == "")])
	else:
		out.append(["Take over the train at %s" % metro.net.stations[active.from].name, train() != null and not train().ai or did("signed") > 0])
	if active.kind == "round":
		out.append(["Run to %s and change ends" % runs.words.out, int(active.info.legs) > 0])
	if active.kind in FAULTS:
		out.append(["Deal with whatever goes wrong", did("fixed") > 0])
		out.append(["Write it up on the run sheet", did("written") > 0])
	out.append(["Bring the train to %s" % metro.net.stations[active.to].name, not active.stops.is_empty() and active.stops[-1].id == active.to and (active.kind != "round" or int(active.info.legs) > 0)])
	out.append(["Take your key and sign the run sheet", did("signed") > 0])
	return out


func card_line(_j: Dictionary) -> String:
	var t := train()
	if t == null or t.ai or float(t.trip.get("start", INF)) > 1e9:
		return ""
	var s: Dictionary = t.path.stops[mini(t.trip.i, t.path.stops.size() - 1)]
	var name_: String = metro.net.stations[s.id].name
	if t.state == "stop":
		if finished_run() or turning():
			return name_
		var left := to_go(t)
		return "%s: leave at %s%s" % [name_, _exact(metro.sim.due(t, t.trip.i)), " (%d s)" % ceili(left) if left > 0.0 else ", now"]
	var d: float = s.x - t.x
	return "%d mph, limit %d. %s\nNext: %s, %s, due %s" % [roundi(t.v / MetroNet.MPH), int(t.code), MetroCars.handle(t).capitalize(), name_, ("%d ft" % roundi(d * 3.281) if absf(d) < 60.0 else Hud.distance(d)), _exact(metro.sim.due(t, t.trip.i, false))]


static func _exact(at: float) -> String:
	var s := int(fposmod(at, 86400.0))
	return "%d:%02d:%02d" % [(s / 3600 + 11) % 12 + 1, s / 60 % 60, s % 60]


## The number at the foot of the view while they drive and look away from the panel, which shows it better.
func dial() -> String:
	return "" if metro.facing(0.72) else "%d / %d mph" % [roundi(train().v / MetroNet.MPH), int(train().code)] if mine() and seated() and cab.get("key", false) and not train().ai else ""


func hints() -> Array:
	if metro == null or metro.ride.is_empty():
		return []
	if seated() and cab.get("key", false) and not train().ai:
		return [[Keys.both("train_power", "train_brake"), "power, brake"], [Keys.both("train_left", "train_right"), "doors (hold)"], [Keys.title("train_stop"), "emergency brake"], [Keys.title("train_horn"), "horn"], [Keys.title("train_stand"), "stand up"]]
	if metro.ride.seat >= 0:
		return [[Keys.title("use"), "use"], [Keys.title("train_stand"), "stand up"]]
	return [[Keys.title("tablet"), "phone"], [Keys.title("run"), "walk faster"]]


# ---------------------------------------------------------------- what the others in the company see of it

## The train somebody drives runs as they drive it, for everybody: with its doors, and with whoever rides along.
func shared() -> Array:
	var m: Metro = game.main.metro
	return [["metro.trains", _trains_now, m.hear, false, MetroSim.gist, func(k: Variant, v: Variant) -> bool:
		return k is int and (v == null or (m.heard_.has(k) or m.heard_.size() < 16) and m.sim._sound(v))],
		["metro.lifts", func() -> Dictionary: return m.lifts, Ledger.into(m.lifts), true, Callable(), MetroLift.fits.bind(m.net)]] if m.net else []


func _trains_now() -> Dictionary:
	var out: Dictionary = game.main.metro.heard_.duplicate()
	var t := train() if mine() and not active.is_empty() else null
	if t != null and not t.ai:
		out[Party.works.facts.me] = metro.sim.wire(t, cab.key)
	return out


func marks() -> Array:
	var out := []
	for s: MetroNet.Station in metro.net.stations.values():
		if s.below == "":
			out.append([s.c, s.name, Color(str(metro.net.lines[s.line].color))])
	return out


## Out of 100: safety 35, the work 20 (40 where there was nothing to find out), the cause 20, the time 15, the records 10.
func close(said: String) -> Dictionary:
	var notes := []
	var safe := SAFE
	for d: Array in active.deeds:
		if d[0] == "blame":
			safe -= int(d[1][0])
			notes.append([-int(d[1][0]), d[1][1]])
	safe = maxi(0, safe)
	var fault: bool = active.kind in FAULTS
	# The stops: how near the mark.
	var good := 0.0
	var n: int = active.stops.size()
	var far := 0.0
	for s: Dictionary in active.stops:
		var off := absf(s.off)
		far = maxf(far, off)
		good += 1.0 if off <= 1.0 else clampf(1.0 - (off - 1.0) / 2.5, 0.0, 1.0)
	good = good / n if n > 0 else 0.0
	var most := 20 if fault else 40
	var work_ := roundi(most * good)
	if work_ < most:
		notes.append([work_ - most, "Stops off the mark, the worst by %d ft" % roundi(far * 3.281)])
	else:
		notes.append([0, "Every stop within 3 feet of the mark"])
	var total := safe + work_
	if fault:
		if said == active.kind:
			total += 20
			notes.append([20, "Found the real cause: %s" % cause(said).to_lower()])
		else:
			notes.append([0, "The real cause was: %s" % cause(active.kind).to_lower()])
	# The time: a stop counts as late from half a minute on.
	var late := 0
	var worst := 0.0
	for s: Dictionary in active.stops:
		if s.late > 30.0:
			late += 1
			worst = maxf(worst, s.late)
	var time := 15 - roundi(15.0 * minf(1.0, late / maxf(1.0, n) * clampf(worst / 120.0, 0.4, 1.0)))
	if late > 0:
		notes.append([time - 15, "Late at %d of %d stops, by %d seconds at most" % [late, n, roundi(worst)]])
	total += time
	var paper := (5 if did("signed") > 0 else 0) + (5 if not fault or did("written") > 0 else 0)
	if paper < 10:
		notes.append([paper - 10, "The run sheet isn't complete"])
	total += paper
	var stars := mini(2 if safe < 15 else 5, 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1))))
	return _book(said, total, stars, notes)
