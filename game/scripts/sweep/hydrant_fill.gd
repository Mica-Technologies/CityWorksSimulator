class_name HydrantFill
extends Node3D
## Water for a sweeper from a hydrant, when the yard is too far: the driver asks for it, a water crew comes and puts a meter
## and a backflow preventer on, the driver hooks up the fill hose, and the crew opens the hydrant slowly and closes it slowly.
## Somebody playing the water trade is that crew; otherwise one turns up by itself. How far it has come is in the job, as plain
## values. With nobody filling up, this does nothing.

const COMES := 75.0                  # seconds until the crew is there
const FITS := 9.0                    # and until the meter and the backflow preventer are on
const TURN := 6.0                    # to open a hydrant all the way, or to close it: slowly, or the mains take a jolt
const RATE := 9.0                    # gallons a second
const REACH := 6.5                   # metres of hose from the truck
const LET_GO := 1.0                  # the truck may roll so far with the hose on
const FAR := 45.0                    # nobody sees somebody arrive from here
const NEAR := 30.0                   # the water trade is shown another's hydrant this near

var crew: SweepCrew
var game: Game
var held := false                    # the end of the fill hose is in the hands
var asks := {}                       # player -> [hydrant, who opens it (0 is the city's crew), hose on, has enough]
var helps := {}                      # player who asked -> [how far the fittings are on, how far the hydrant is open], from whoever opens it
var _n := {}
var _who: Human
var _line: MeshInstance3D
var _in_hand: MeshInstance3D
var _line_t := 0.0
var _look_t := 0.0
var _hooked := Vector3.INF           # where the truck stood when the hose went on
var _left := Vector3.INF             # where a crew that has finished still packs up
var _away := {}                      # and their van on its way out: {e, side, s, gone, v, t}
var _theirs := {}                    # player who asked -> what stands at their hydrant for me to work
var _told := {}


func _ready() -> void:
	set_process(false)


func on() -> bool:
	return crew.active.get("info", {}).has("fill")


func info() -> Dictionary:
	return crew.active.info.fill


func net() -> WaterNet:
	return game.water.net


func at() -> Vector3:
	return net().hydrant_at(int(crew.active.info.hydrant))


func street() -> String:
	return net().street(int(net().hydrants[int(crew.active.info.hydrant)][5]))


## What comes next: "called" until the crew is there, then "fitting", "hook", "filling", "closing" and "unhook".
func step() -> String:
	if not on():
		return ""
	var i := info()
	if not i.there:
		return "called"
	if i.fit < 1.0:
		return "fitting"
	if not i.hose:
		return "hook"
	return "filling" if not i.full else ("closing" if i.flow > 0.0 else "unhook")


# ---------------------------------------------------------------- finding one

## The nearest hydrant a truck can stand beside, with room for the crew's van ahead of it: its number, or -1.
func pick(from: Vector3) -> int:
	var f := crew.work.open()
	for far: float in [260.0, 700.0]:
		var l := net().hydrants_near(from, far).filter(func(h: int) -> bool: return net().hydrant_at(h).distance_to(from) < far)
		l.sort_custom(func(a: int, b: int) -> bool: return net().hydrant_at(a).distance_squared_to(from) < net().hydrant_at(b).distance_squared_to(from))
		for h: int in l.slice(0, 24):
			if _good(f, h):
				return h
	return -1


## Where a hydrant is on its street: [street, side, how far along].
func _place(h: int) -> Array:
	var e := int(net().pipes[int(net().hydrants[h][5])].e)
	var p := net().hydrant_at(h)
	var q := TrashRoute.beside(crew.work.open().net.edges[e], Vector2(p.x, p.z))
	return [e, 0 if q[1] >= 0.0 else 1, q[0], absf(q[1])]


func _good(f: DirtField, h: int) -> bool:
	if net().hyd_shut.has(h) or net().broken.has(h) or not net().serves(int(net().hydrants[h][5]), net().hydrants[h][1]):
		return false
	var q := _place(h)
	if f.index.lane_of(q[0], q[1], 0) < 0 or f.net.edges[q[0]].cls in ["ramp", "highway"]:
		return false
	var t := f.index.street(q[0])
	var way := 1.0 if q[1] == 0 else -1.0
	var from := minf(q[2] - 7.0 * way, q[2] + 14.0 * way)
	var to := maxf(q[2] - 7.0 * way, q[2] + 14.0 * way)
	var off: float = q[3] - DirtField.curb_of(f.index, q[0], q[1], q[2])
	return from > t.s0 and to < t.s1 and off > -0.5 and off < 3.5 and not crew.work.parked(q[0], q[1]).any(func(s: float) -> bool: return s > from - 2.5 and s < to + 2.5)


## Where the sweeper stands to fill up: [place, the way it faces].
func stand() -> Array:
	var q := _place(int(crew.active.info.hydrant))
	var way := 1.0 if q[1] == 0 else -1.0
	var s: float = q[2] + crew.truck.inlet.z * way
	return [crew.storm.by_curb(q[0], q[1], s, DirtField.BASE), crew.storm.way(q[0], q[1], s)]


# ---------------------------------------------------------------- the call

## Why nobody can be asked for water now, or "".
func cannot() -> String:
	if crew.active.is_empty() or crew.route == null or crew.truck is VacTruck:
		return "Only a sweeper on a job gets water from a hydrant."
	if on():
		return "The water crew is already on it."
	if crew.truck.tank > crew.truck.cask * 0.75:
		return "The tank is still mostly full."
	return ""


func call_() -> bool:
	var no := cannot()
	if no != "":
		GameState.toast.emit(no, "warn")
		return false
	var h := pick(crew.truck.global_position)
	if h < 0:
		GameState.toast.emit("There's no hydrant near here you could pull up to. Fill up at the yard.", "warn")
		return false
	_pack_up()
	crew.active.info.hydrant = h
	crew.active.info.fill = {"t": 0.0, "mate": _helper(), "there": false, "fit": 0.0, "hose": false, "flow": 0.0, "full": false, "gal": 0.0}
	_told = {}
	var i := info()
	GameState.toast.emit("Dispatch copies. %s to the hydrant on %s." % [("%s is asked" % Party._name(i.mate)) if i.mate else "A water crew is on the way", street()], "info")
	if i.mate:
		i.there = true
		if DispatchLink.desk() not in [0, Party.me()]:
			game.dispatch.link.ask_for("water")
	crew.deed("asked for water")
	again()
	return true


## Who of the others is a water crew.
func _helper() -> int:
	return Party.first("water") if Party.ready_() else 0


## The one who was asked is busy: the city sends somebody else.
func send_another() -> void:
	if on() and info().mate:
		info().mate = 0
		if info().fit <= 0.0:
			info().there = false
			info().t = 0.0
		GameState.toast.emit("Dispatch is sending the city's own water crew.", "info")


func call_off(why := "") -> void:
	if not on() or info().flow > 0.0:
		return
	if why != "":
		GameState.toast.emit(why, "info")
	_drop_hose()
	_done()


## Everything of it that stands in the street, as the job has it: after a call, and out of a save.
func again() -> void:
	_drop_hose()
	_hooked = Vector3.INF
	if on():
		# Whoever was asked may not be in the city any more.
		if info().mate and info().mate != _helper():
			info().mate = 0
		if info().hose:
			_hooked = crew.truck.global_position
		# What comes next points at the hose and at the hydrant, so they stand from the first moment.
		_build()
	set_process(on() or not asks.is_empty())


## Time that is skipped, in seconds.
func pass_(secs: float) -> void:
	if on() and not info().mate:
		info().t += secs


# ---------------------------------------------------------------- while it goes on

func _process(delta: float) -> void:
	_mine(delta)
	_others()
	_show_gear()
	if not on() and _left == Vector3.INF and asks.is_empty():
		set_process(false)


## The cap off while their meter is on, and the wrench on the nut.
func _show_gear() -> void:
	var looks: Hydrants = game.main.world.hydrants
	if looks and (Engine.get_process_frames() % 4 == 0 or not on()):
		looks.gear.put("fill", {int(crew.active.info.hydrant): {"off": true, "wrench": snappedf(info().flow, 0.01)}} if on() and _n.has("rig") else {})


func _mine(delta: float) -> void:
	if is_instance_valid(_who) and _who.is_visible_in_tree() and _who.skel != null and _who.global_position.distance_squared_to(game.where()) < 2500.0:
		_who.stand(delta)
		if on() and not info().mate and step() in ["fitting", "closing"] or on() and step() == "filling" and info().flow < 1.0:
			_who._to(Human.ARM_R, 0.95, 0.0, 0.15)
			_who._to(Human.FORE_R, 0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.004))
	if not on():
		if _left != Vector3.INF:
			_drive_off(delta)
		return
	var i := info()
	var t := crew.truck
	i.t += delta
	if i.mate:
		if not Party.who.has(i.mate):
			send_another()
		else:
			var h: Array = helps.get(Party.me(), [0.0, 0.0])
			i.fit = h[0]
			i.flow = h[1] if i.hose else 0.0
	elif not i.there:
		# They are not seen to come out of nowhere, unless somebody insists on watching the spot.
		if i.t > COMES and (game.where().distance_to(at()) > FAR or i.t > COMES + 25.0):
			i.there = true
			_tell("there", "The water crew is at the hydrant on %s." % street())
	elif i.fit < 1.0:
		i.fit = minf(1.0, i.fit + delta / FITS)
	else:
		i.flow = move_toward(i.flow, 1.0 if i.hose and not i.full else 0.0, delta / TURN)
	if i.fit >= 1.0:
		_tell("fit", "The meter and the backflow preventer are on. Pull up and hook up your fill hose.")
	if i.hose:
		_tell("open", "Hooked up. They're opening the hydrant slowly, so the mains don't take a jolt." if not i.mate else "Hooked up. %s opens the hydrant from here." % Party._name(i.mate))
		if i.flow > 0.0 and t.tank < t.cask:
			var gal := minf(t.cask - t.tank, RATE * i.flow * delta)
			t.tank += gal
			i.gal += gal
		if t.tank >= t.cask - 0.01 and not i.full:
			enough()
		if i.full and i.flow <= 0.0:
			_tell("shut", "The hydrant is closed. Take the hose off and roll it up.")
		if _hooked != Vector3.INF and t.global_position.distance_to(_hooked) > LET_GO:
			_torn()
	elif t.tank > t.cask * 0.9 and not held:
		call_off("You're full again, so the water crew went home.")
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.4
		_build()
	if held or i.hose:
		_line_t -= delta
		if _line_t <= 0.0:
			_line_t = 0.08 if held else 0.6
			_reel()
	if held and game.player.truck:
		_drop_hose()


## Each of these is said once for a fill.
func _tell(what: String, text: String) -> void:
	if not _told.has(what):
		_told[what] = true
		GameState.toast.emit(text, "good" if what in ["fit", "shut"] else "info")


func enough() -> void:
	if on() and info().hose and not info().full:
		info().full = true
		GameState.toast.emit("%d gallons. %s" % [roundi(crew.truck.tank), "They're closing the hydrant, slowly again." if not info().mate else "Wait until %s has closed the hydrant." % Party._name(info().mate)], "good")


## The truck has gone, and the hose with it.
func _torn() -> void:
	crew.blame(10, "Drove off with the hose still on the hydrant")
	info().hose = false
	info().full = false
	_hooked = Vector3.INF
	_told.erase("open")
	_told.erase("shut")
	_drop_hose()


func _done() -> void:
	var i := info()
	if i.gal > 1.0:
		GameState.toast.emit("%d gallons on the meter. The hose is rolled up, and you're good to go." % roundi(i.gal), "good")
	_left = at() if _n.has("van") else Vector3.INF
	if _left != Vector3.INF:
		var q := _place(int(crew.active.info.hydrant))
		_away = {"e": q[0], "side": q[1], "s": q[2] + 9.6 * (1.0 if q[1] == 0 else -1.0), "gone": 0.0, "v": 0.0, "t": 0.0}
	crew.active.info.erase("fill")
	crew.active.info.erase("hydrant")
	_hooked = Vector3.INF
	_drop_hose()
	if _n.has("rig"):
		_n.rig.queue_free()
		_n.erase("rig")
		_n.erase("hook")
	if _n.has("inlet"):
		_n.inlet.queue_free()
		_n.erase("inlet")
	if _left == Vector3.INF:
		_pack_up()


## They get in, wait for a gap and pull out ahead of the sweeper, which wants the gutter back. Around the corner they are gone.
func _drive_off(delta: float) -> void:
	var a := _away
	var van: Node3D = _n.get("van")
	if not is_instance_valid(van) or game.where().distance_to(_left) > FAR * 1.5:
		_pack_up()
		return
	a.t += delta
	if a.t > 1.0 and is_instance_valid(_who):
		_who.queue_free()
		_n.erase("who")
		_who = null
	if a.t < 1.5:
		return
	var way := 1.0 if a.side == 0 else -1.0
	if a.v == 0.0 and a.t < 10.0:
		for c: Traffic.Car in game.main.traffic.cars:
			var by := van.to_local(c.pos)
			if c.v > 0.5 and absf(by.x) < 4.5 and by.z > -8.0 and by.z < 22.0:
				return
	a.v = minf(9.0, a.v + 2.0 * delta)
	a.gone += a.v * delta
	a.s += a.v * delta * way
	var t := crew.work.open().index.street(a.e)
	if a.s < t.s0 or a.s > t.s1 or a.gone > 90.0:
		_pack_up()
		return
	var lane: float = DirtField.curb_of(crew.work.open().index, a.e, a.side, a.s) - t.first - t.shift[a.side][t.cell(a.s)]
	var to := crew.storm.by_curb(a.e, a.side, a.s, lerpf(1.35, lane, smoothstep(0.0, 16.0, a.gone)))
	var f := to - van.global_position
	van.global_position = to
	f.y = 0.0
	if f.length() > 0.02:
		van.global_basis = Basis.looking_at(f.normalized())


## The crew and all that is theirs are gone.
func _pack_up() -> void:
	for n: Variant in _n.values():
		if is_instance_valid(n):
			if n is Usable:
				(n as Usable).retire()
			else:
				n.queue_free()
	_n.clear()
	_who = null
	_left = Vector3.INF


## The job is over: nothing of it is left.
func end() -> void:
	_drop_hose()
	_pack_up()
	_told = {}
	_hooked = Vector3.INF
	set_process(not asks.is_empty())


# ---------------------------------------------------------------- what stands there

func _build() -> void:
	var t := crew.truck
	if not _n.has("inlet") and is_instance_valid(t):
		var u := Usable.make(t, t.inlet, Vector3(0.30, 0.42, 0.36), func() -> String: return "Fill hose" if step() == "hook" else "", _take, func() -> String: return "Hang it back up" if held else "Take the end of it")
		u.reach = 3.0
		_n.inlet = u
	if not info().there or game.where().distance_to(at()) > 160.0:
		return
	var world: World = game.main.world
	if world.ground(at(), -99.0) < -90.0:
		return
	var h: Array = net().hydrants[int(crew.active.info.hydrant)]
	var face := Vector3(h[3], 0, h[4])
	if not info().mate and not _n.has("van"):
		var q := _place(int(crew.active.info.hydrant))
		var way := 1.0 if q[1] == 0 else -1.0
		var s: float = q[2] + 9.6 * way
		var van := MeshInstance3D.new()
		van.mesh = Vehicles.mesh("service")
		van.set_instance_shader_parameter("dirt", 0.2)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.98, 1.9, 5.8)
		cs.shape = box
		cs.position.y = 1.15
		body.add_child(cs)
		van.add_child(body)
		add_child(van)
		van.global_position = _ground(crew.storm.by_curb(q[0], q[1], s, 1.35))
		van.global_basis = Basis.looking_at(crew.storm.way(q[0], q[1], s))
		_n.van = van
		_who = Human.make(int(crew.active.info.hydrant) * 7 + 3, "worker")
		add_child(_who)
		var along := crew.storm.way(q[0], q[1], q[2])
		_who.global_position = _ground(at() + along * 0.85)
		_who.global_basis = Basis.looking_at(-along)
		_n.who = _who
	if info().fit > 0.0 and not _n.has("rig"):
		var n := MeshInstance3D.new()
		n.mesh = StormModels.meter()
		add_child(n)
		n.global_position = at()
		n.global_basis = Basis.looking_at(face)
		var u := Usable.make(n, Vector3(0, 0.55, -0.62), Vector3(0.5, 0.5, 0.7), func() -> String: return "" if step() == "" else "Meter and backflow preventer", _at_rig, _rig_hint)
		u.reach = 3.0
		_n.rig = n
		_n.hook = u


func _ground(p: Vector3) -> Vector3:
	p.y = game.main.world.ground(p, p.y, p.y + 2.5)
	return p


func _rig_hint() -> String:
	match step():
		"hook": return "Connect the fill hose" if held else "Bring the fill hose from the sweeper"
		"filling": return "Tell them that's enough"
		"unhook": return "Take the hose off"
		"closing": return "Wait until it's closed"
	return ""


func _at_rig() -> void:
	match step():
		"hook":
			if not held:
				GameState.toast.emit("The fill hose is on the right side of the sweeper, behind the cab.", "warn")
				return
			if not _near():
				GameState.toast.emit("The hose doesn't reach. Move the sweeper closer.", "warn")
				return
			_drop_hose()
			info().hose = true
			_hooked = crew.truck.global_position
			crew._noise(at(), "clunk")
		"filling": enough()
		"closing": GameState.toast.emit("There's still pressure on it. Wait until the hydrant is closed.", "warn")
		"unhook":
			crew._noise(at(), "clunk")
			_done()


func _near() -> bool:
	return crew.truck.to_global(crew.truck.inlet).distance_to(at()) < REACH


func _take() -> void:
	if held:
		_drop_hose()
		return
	if step() != "hook":
		return
	if crew.storm.held != "":
		GameState.toast.emit("Your hands are full.", "warn")
		return
	held = true
	_in_hand = MeshInstance3D.new()
	_in_hand.mesh = StormModels.nozzle()
	game.player.cam.add_child(_in_hand)
	_in_hand.position = Vector3(0.26, -0.36, -0.50)
	_line_t = 0.0


func _drop_hose() -> void:
	held = false
	if is_instance_valid(_in_hand):
		_in_hand.queue_free()
	_in_hand = null
	if is_instance_valid(_line):
		_line.queue_free()
	_line = null


func _reel() -> void:
	if not is_instance_valid(_line):
		_line = MeshInstance3D.new()
		_line.mesh = ImmediateMesh.new()
		_line.material_override = HoseLine.paint(Color(0.10, 0.22, 0.42))
		_line.top_level = true
		add_child(_line)
	var from := crew.truck.to_global(crew.truck.inlet)
	var to: Vector3 = game.player.cam.global_transform * Vector3(0.26, -0.40, 0.10) if held else at() + Vector3(0, 0.43, 0) + Vector3(net().hydrants[int(crew.active.info.hydrant)][3], 0, net().hydrants[int(crew.active.info.hydrant)][4]) * 0.95
	var low := minf(crew.truck.global_position.y, at().y) + 0.05
	var pts := PackedVector3Array()
	for i in 15:
		var u := i / 14.0
		var p := from.lerp(to, u)
		p.y = maxf(low, lerpf(from.y, to.y, u) - 1.4 * sin(PI * u))
		pts.append(p)
	HoseLine.draw(_line.mesh as ImmediateMesh, pts, 0.034)
	_line.set_meta("hose", [pts, Color(0.10, 0.22, 0.42), 0.034])


## What cars keep clear of.
func obstacles() -> Array:
	return [[(_n.van as Node3D).global_position, 1.2, true]] if _n.has("van") and is_instance_valid(_n.van) else []


# ---------------------------------------------------------------- with others in the city

## Whether what a save has of it can be.
static func fits(d: Variant) -> bool:
	return d is Dictionary and d.size() == 8 and ["there", "hose", "full"].all(func(k: String) -> bool: return d.get(k) is bool) and ["fit", "flow"].all(func(k: String) -> bool: return Fit.share_of(d.get(k))) and Fit.num(d.get("t"), 0.0, 1e7) and Fit.num(d.get("gal"), 0.0, 1e6) and Fit.num(d.get("mate"), 0, 1 << 40)


func tables() -> Array:
	var hydrants := func() -> int: return net().hydrants.size()
	return [["sweep.asks", func() -> Dictionary:
		var me: int = Party.me()
		if on() and info().mate:
			asks[me] = [int(crew.active.info.hydrant), int(info().mate), info().hose, info().full]
		else:
			asks.erase(me)
		return asks, _hear_ask, false, Callable(), func(k: Variant, v: Variant) -> bool:
			return k is int and (v == null or v is Array and v.size() == 4 and Fit.whole(v[0], 0, hydrants.call() - 1) and v[1] is int and v[2] is bool and v[3] is bool)],
		["sweep.helps", func() -> Dictionary: return helps, Ledger.into(helps), false, Callable(), func(k: Variant, v: Variant) -> bool:
			return k is int and (v == null or v is Array and v.size() == 2 and Fit.share_of(v[0]) and Fit.share_of(v[1]))]]


func _hear_ask(k: int, v: Variant) -> void:
	if v == null:
		asks.erase(k)
		if _theirs.has(k):
			for n: Node in _theirs[k]:
				n.queue_free()
			_theirs.erase(k)
			if float(helps.get(k, [0.0])[0]) >= 1.0 and game.trade == "water":
				_thanks(k)
		helps.erase(k)
		return
	var new := not asks.has(k)
	asks[k] = v
	if k == Party.me():
		return
	set_process(true)
	if new and v[1] == Party.me() and game.trade == "water":
		game.asked_at = net().hydrant_at(v[0])
		GameState.toast.emit("%s's sweeper is out of water. Open the hydrant on %s for them. It's on your map." % [Party._name(k), net().street(int(net().hydrants[v[0]][5]))], "warn")


func _thanks(k: int) -> void:
	GameState.toast.emit("%s has water again and is back to sweeping." % Party._name(k), "good")
	if not game.crew.practice:
		game.crew.money += 60.0
		game.crew.today.money += 60.0


## For the one in the water trade who was asked: the fittings and the hydrant, near their hands.
func _others() -> void:
	for k: int in asks.keys():
		if not Party.who.has(k):
			_hear_ask(k, null)
			continue
		var v: Array = asks[k]
		var near: bool = v[1] == Party.me() and k != Party.me() and game.trade == "water" and game.where().distance_to(net().hydrant_at(v[0])) < NEAR
		if near == _theirs.has(k):
			continue
		if near:
			var h: Array = net().hydrants[v[0]]
			var u := Usable.make(self, Vector3.ZERO, Vector3(0.55, 0.75, 0.55), func() -> String: return "Hydrant for %s's sweeper" % Party._name(k) if asks.has(k) else "")
			u.global_position = net().hydrant_at(v[0]) + Vector3(h[3], 0, h[4]) * 0.55 + Vector3(0, 0.5, 0)
			u.second = help.bind(k)
			u.second_hint = help_hint.bind(k)
			u.hold = 0.8
			u.reach = 3.0
			_theirs[k] = [u]
		else:
			for n: Node in _theirs[k]:
				n.queue_free()
			_theirs.erase(k)


func help_hint(k: int) -> String:
	if not asks.has(k):
		return ""
	var h: Array = helps.get(k, [0.0, 0.0])
	if h[0] < 1.0:
		return "Put the meter on" if h[0] <= 0.0 else "Put the backflow preventer on"
	if not asks[k][2]:
		return "Wait for their hose"
	if not asks[k][3]:
		return "Open it a little more, %d%% open" % roundi(h[1] * 100.0) if h[1] < 1.0 else "All the way open. Wait until they're full"
	return "Close it a little more, %d%% open" % roundi(h[1] * 100.0) if h[1] > 0.0 else "Closed. They can take the hose off"


## One turn of the work at somebody's hydrant. It takes four to open it, and as many to close it.
func help(k: int) -> void:
	if not asks.has(k):
		return
	var h: Array = helps.get(k, [0.0, 0.0]).duplicate()
	if h[0] < 1.0:
		h[0] = minf(1.0, h[0] + 0.5)
	elif not asks[k][2]:
		return
	else:
		h[1] = clampf(h[1] + (-0.25 if asks[k][3] else 0.25), 0.0, 1.0)
	helps[k] = h
	crew._noise(net().hydrant_at(asks[k][0]), "clunk")
