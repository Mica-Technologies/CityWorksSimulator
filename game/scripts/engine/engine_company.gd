class_name EngineCompany
extends StreetCrew
## The fire department's engine, out of its station. The alarm comes in, the crew gears up and drives, and what
## is there is worked with the tools of the engine: the fire is the building's own (FireSim), the water comes
## through the city's mains (WaterNet), and the people inside are the ones who were there that day (Crowd).

const CARRY := 2.0                   # seconds to pick somebody up
const NEAR := 75.0
const SLIM := Vector3(3.4, 1.5, 11.0)  # the least room it needs, where there is no better
const HOSE := 61.0                    # the line across behind the cab
const DEEP := 38.0                    # of it, what a fire may be from the door
const NEAR_CAR := 42.0                # the crosslay has to get there, and round to the far side
const WIRE_SAFE := 9.0               # metres from a wire on the ground

var truck: EngineTruck
var pack := AirPack.new()
var coat := false                    # turnout gear and helmet on
var lines := {}                      # attack, supply, fdc: EngineLine
var mates: Array[EngineMate] = []
var visor := EngineVisor.new()
var car: CarFire
var wreck: Wreck
var heard := false                   # the run sheet has been read
var _rack: Usable
var _sheet: Usable
var _desk: DeskPc
var _bell := AudioStreamPlayer.new()
var _breath := AudioStreamPlayer.new()
var _tones := AudioStreamPlayer.new()
var _smoke_t := 0.0
var _alone_t := 0.0
var _late_t := 0.0
var _hydrants := {}                  # usable's name: hydrant
var _flames: GPUParticles3D
var _fumes: GPUParticles3D
var _glow: OmniLight3D
var _burn: AudioStreamPlayer3D
var _fan: Node3D
var unit := Maps.yours("Engine")     # who we are on the radio
var _last_reset := Callable()
var _trail := Vector3.INF
var _fresh := {}                     # the building as it was when the trouble began
var _shell: Traffic.Car              # what burns in the road
var _wrong := []
var _answered := {}                  # buildings that a player's engine has a call at, this one's or another's


func _init() -> void:
	id = "engine"
	title = "Firefighter"
	icon = "flame"
	group = "Emergency services"
	company = "Fire Department, " + unit
	home = Maps.home_of(unit)
	channel = "Fire"
	blurb = "Drive the engine, run the pump, and take the hose in."
	pitch = "You drive and run {unit}, out of {station}. When the tones go, gear up and roll: the signals ahead turn green for you. Read the panel, find a hydrant that works, pull a line and put the fire out. Most calls aren't fires, and you have to get to the bottom of those too."
	levels = ["Recruit", "Firefighter", "Driver-operator", "Lieutenant", "Captain"]
	tools = ["Hands", "Irons", "Voltage detector", "Thermal camera"]
	vehicle = "engine"
	opinion = "What the city thinks of the crew"
	grant = "From the city for the station"
	idle_reading = "No voltage"
	remembers = "the city remembers"
	guide = EngineData.GUIDE
	helper = EngineCoach.new()
	pages = EnginePages.new()


func _wire() -> void:
	pitch = pitch.format({"unit": unit, "station": base().d.name.trim_prefix("Fire ") if base() else "the fire station"})
	# A building that is ours to answer gets no other engine.
	var was := game.watch.held
	game.watch.held = func(p: Premises.Place) -> bool: return mine() and not active.is_empty() and active.get("place") == p or _answered.has(p.id) or was.is_valid() and was.call(p)
	game.main.premises.opened.connect(func(p: Premises.Place) -> void:
		if mine() and p.id == home:
			_house.call_deferred())
	GameState.touched.connect(_touched)
	add_child(visor)
	for a: AudioStreamPlayer in [_bell, _breath, _tones]:
		add_child(a)


func kinds() -> Dictionary:
	return EngineData.KINDS


## Turnout gear is heavy and hot, and heavier with a bottle on the back.
func burden() -> float:
	return 1.6 if coat and pack.worn else (1.3 if coat else 1.0)


func outfit() -> void:
	var old := game.truck
	truck = EngineTruck.make(int(Maps.number(unit, "4")))
	truck.traffic = game.main.traffic
	truck.world = game.main.world
	truck.signals = game.signals
	truck.stuck = _stuck
	game.add_child(truck)
	truck.global_transform = old.global_transform
	truck._basis_y = old.global_rotation.y
	game.truck = truck
	GameState.truck = truck
	old.set_cones(false)
	old.queue_free()
	truck.worked.connect(_worked)
	_fit_truck()
	for q: Array in [["Marsh", "your partner", 4021], ["Tillery", "at the pump", 977]]:
		var m := EngineMate.make(game, q[0], q[1], q[2], _tell, _asks)
		add_child(m)
		m.visible = false
		m.there.connect(_mate_there)
		mates.append(m)


## Why the engine cannot leave: hose is out, or it is pumping.
func _stuck() -> String:
	if lines.values().any(func(l: EngineLine) -> bool: return l.out):
		return "There's still hose on the ground."
	if truck.pump.engaged:
		return "The pump is still engaged."
	if info().get("fan", "") == "hand":
		return "Put the fan back first."
	return ""


func info() -> Dictionary:
	return active.get("info", {})


func place() -> Premises.Place:
	return active.get("place")


func sim() -> FireSim:
	var p := place()
	return p.fire.sim if p and p.ready else null


func inside() -> bool:
	var p := place()
	return p != null and p.ready and p.fire.sim.room_at(game.player.global_position + Vector3.UP) >= 0


# ---------------------------------------------------------------- the station

## The water and the air that are left. A run that is not over starts again, with both full.
func _more() -> Dictionary:
	return {"tank": truck.pump.tank, "air": pack.psi} if truck and active.is_empty() else {}


func _bring_back(d: Dictionary) -> void:
	if truck:
		truck.pump.tank = clampf(float(d.get("tank", EnginePump.TANK)), 0.0, EnginePump.TANK)
	pack.psi = clampf(float(d.get("air", AirPack.FULL)), 0.0, AirPack.FULL)


func berth() -> Array:
	var p := base()
	if p == null:
		return []
	_house()
	return [p.at(29.0, 0.0, 17.5), Vector3(0, 0, 1)]


## The one that stands in the third bay when nobody drives it.
func _rig_out(out_: bool) -> void:
	var s: Stage = game.main.dress.stages.get(home)
	if s == null:
		return
	for r: Dictionary in s.rigs:
		if r.get("player", false) and is_instance_valid(r.node) and r.out != out_:
			r.node.visible = not out_
			r.out = out_
			for c: CollisionShape3D in r.node.find_children("*", "CollisionShape3D", true, false):
				c.disabled = out_


# ---------------------------------------------------------------- what the others in the company see of it

func shared() -> Array:
	return [["engine.calls", func() -> Dictionary: return _answered, Ledger.into(_answered), false, Callable(), func(k: Variant, v: Variant) -> bool: return k is String and game.main.premises.find(k) != null and (v == null or v is bool)]]


## A car that burns in the road.
func in_the_way() -> Array:
	return [-1.4, 1.4].map(func(z: float) -> Array: return [wreck.global_transform * Vector3(0, 0, z), 1.4, true]) if is_instance_valid(wreck) else []


## Somebody else has taken the engine out of its bay.
func look_on(_delta: float) -> void:
	if Engine.get_process_frames() % 30 == 0:
		_rig_out(Party.who.values().any(func(w: Dictionary) -> bool: return w.trade == id))


## The third engine in the station is this one. Boots and pants stand beside it, and the run sheet comes out on the wall by
## the watch office door, clear of the coat racks.
func _house() -> void:
	var p := base()
	if p == null or not p.ready:
		return
	_rig_out(true)
	if is_instance_valid(_rack):
		return
	_rack = Usable.make(p.root, p.at(30.9, 0.32, 19.5), Vector3(1.2, 0.62, 0.7), "Turnout gear", _dress, func() -> String: return "Take it off" if coat else "Put it on")
	_rack.reach = 2.8
	_sheet = Usable.make(p.root, p.at(20.28, 1.35, 25.4), Vector3(0.3, 0.5, 0.6), "Run sheet printer", _read_sheet, func() -> String: return "Read the run sheet" if not active.is_empty() else "Nothing on it")
	_sheet.reach = 2.8
	var k := Solid.new()
	k.span(Vector3(-0.16, -0.10, -0.22), Vector3(0.16, 0.08, 0.22), "dash", 0.02)
	k.span(Vector3(-0.02, 0.06, -0.12), Vector3(0.15, 0.18, 0.12), "decal", 0.002)
	k.node(_sheet, 0.1)
	_desk = null
	for d: DeskPc in game.devices.desks:
		if p.root.is_ancestor_of(d):
			_desk = d
	if _desk == null:
		game.devices._desk(p, [15.3, 0.76, 28.65], "n")
		_desk = game.devices.desks[-1]


func arrive() -> void:
	_house()


## Within reach of the computer in the watch office.
func at_desk() -> bool:
	return game.devices.pc != null or is_instance_valid(_desk) and _desk.global_position.distance_to(game.player.global_position) < 4.0


func _dress() -> void:
	coat = not coat
	helper.saw("coat")
	Sounds.small("rattle")
	GameState.toast.emit("Coat, pants, boots, hood, gloves and helmet." if coat else "Gear off, ready for the next run.", "good")


func _read_sheet() -> void:
	if active.is_empty():
		GameState.toast.emit("No run right now.", "info")
		return
	heard = true
	deed("sheet")
	GameState.toast.emit("%s. %s." % [active.title, spot(active).name], "info")


## The tones, on the speakers of the station.
func ring(j: Dictionary) -> void:
	_tones.stream = EngineSounds.tones()
	if not GameState.automated:
		_tones.play()
	GameState.toast.emit("%s: %s, %s." % [unit, j.title.to_lower(), spot(j).name], "danger")


# ---------------------------------------------------------------- what is on the engine

func _fit_truck() -> void:
	var z := EngineTruck.PANEL
	for s: float in [-1.0, 1.0]:
		truck._put("crosslay" if s < 0.0 else "crosslay2", Vector3(s * 1.2, 2.58, z + 0.5), Vector3(0.24, 0.30, 0.9), "Crosslay 1, 200 ft of attack line", _attack, func() -> String: return "Rack it" if _out("attack") else "Pull the line")
	truck._put("bed", Vector3(-0.55, 1.15, 5.02), Vector3(0.9, 1.3, 0.2), "Supply line, 800 ft", _supply, func() -> String: return "Roll it up and rack it" if _out("supply") else "Take the end of it")
	truck._put("fdc_line", Vector3(1.27, 1.3, z + 0.45), Vector3(0.12, 0.5, 0.5), "Discharge 2, sprinkler line", _feed, func() -> String: return "Rack it" if _out("fdc") else "Take the end of it")
	truck._put("packs", Vector3(-1.27, 1.5, 0.55), Vector3(0.12, 1.2, 1.0), "Air packs", _pack_, func() -> String: return "Put one on" if not pack.worn else ("Change the bottle" if pack.psi < AirPack.FULL - 200.0 else "Hang it back"))
	truck._put("fan", Vector3(-1.27, 1.5, 4.1), Vector3(0.12, 1.2, 1.0), "Fan", _take_fan, func() -> String: return "Put it back" if info().get("fan", "") != "" else "Take it")
	truck._put("bag", Vector3(1.27, 1.5, 0.55), Vector3(0.12, 1.2, 1.0), "Medical bag", func() -> void:
		if active.is_empty():
			return
		info().bag = not info().get("bag", false)
		_noise(truck.global_position + Vector3.UP, "door"), func() -> String: return "Put it back" if info().get("bag", false) else "Take it")
	truck._put("tape", Vector3(1.27, 1.5, 4.1), Vector3(0.12, 1.2, 1.0), "Barrier tape", func() -> void:
		if not active.is_empty():
			info().tape = true
			GameState.toast.emit("You have the tape.", "info"), "Take a roll")


func _out(k: String) -> bool:
	return lines.has(k) and is_instance_valid(lines[k]) and lines[k].out


func _line(k: String) -> EngineLine:
	if not lines.has(k) or not is_instance_valid(lines[k]):
		lines[k] = EngineLine.make(k, truck, self)
	return lines[k]


func _attack() -> void:
	if active.is_empty():
		return
	if _out("attack"):
		if truck.pump.line_gate and truck.pump.psi > 5.0:
			GameState.toast.emit("It's still charged. Shut Crosslay 1 at the panel first.", "warn")
			return
		_line("attack").roll_up(true)
		return
	if game.player.hands.held != Hands.Held.NONE:
		GameState.toast.emit("Your hands are full. Put down what you hold first.", "warn")
		return
	_line("attack").pull()
	deed("line")


func _supply() -> void:
	if active.is_empty():
		return
	if _out("supply"):
		if _open_hydrant() >= 0:
			GameState.toast.emit("The hydrant is still open.", "warn")
			return
		_line("supply").roll_up(true)
		info().erase("hyd")
		return
	_line("supply").pull()


func _feed() -> void:
	if active.is_empty():
		return
	if _out("fdc"):
		if truck.pump.fdc_gate:
			GameState.toast.emit("Shut Discharge 2 at the panel first.", "warn")
			return
		_line("fdc").roll_up(true)
		_fdc_off()
		return
	_line("fdc").pull()


func _pack_() -> void:
	if not pack.worn:
		pack.worn = true
		pack.refill()
		GameState.toast.emit("Air pack on, %s. %s puts the mask on." % [pack.text(), Keys.title("down")], "good")
	elif pack.psi < AirPack.FULL - 200.0:
		pack.refill()
		GameState.toast.emit("Fresh bottle.", "good")
	else:
		pack.worn = false
		pack.mask = false


func _take_fan() -> void:
	if active.is_empty():
		return
	if info().get("fan", "") != "":
		info().fan = ""
		if is_instance_valid(_fan):
			_fan.queue_free()
	else:
		info().fan = "hand"
		GameState.toast.emit("Set it down outside the front door, blowing in.", "info")


func _mask() -> void:
	if not pack.worn:
		GameState.toast.emit("You need an air pack from the engine.", "warn")
		return
	pack.mask = not pack.mask
	GameState.toast.emit("Mask on. You're on air." if pack.mask else "Mask off.", "info")


func _worked(what: String) -> void:
	helper.saw(what)
	if what == "aboard":
		for m in mates:
			m.visible = false
		if not active.is_empty() and not info().has("rolled"):
			# A run that comes in while they are out somewhere does not start from the station.
			info().rolled = minutes if info().get("at_home", false) else 0.0
	elif what == "off":
		_crew_out()


## The crew climbs down.
func _crew_out() -> void:
	if active.is_empty() or not info().get("scene", false):
		return
	for i in 2:
		var m := mates[i]
		if m.visible:
			continue
		m.visible = true
		m.global_position = _drop(truck.global_transform * Vector3(2.4 if i == 0 else -1.9, 0.5, -2.4 if i == 0 else EngineTruck.PANEL - 1.3))
		m.order = "follow" if i == 0 else "hold"


# ---------------------------------------------------------------- the crew

func _asks(m: EngineMate) -> String:
	return {"follow": "Wait here", "hold": "Come with me", "go": "Come with me"}[m.order]


func _tell(m: EngineMate) -> void:
	command(m, "hold" if m.order == "follow" else "follow")


func command(m: EngineMate, what: String) -> void:
	if not m.visible:
		GameState.toast.emit("%s is still on the engine." % m.name_, "warn")
		return
	match what:
		"follow", "hold":
			m.order = what
			GameState.toast.emit("%s: %s" % [m.name_, "Right behind you." if what == "follow" else "I'll hold here."], "info")
		"hydrant":
			var h := _good_hydrant()
			if h < 0 or _open_hydrant() >= 0:
				GameState.toast.emit("%s: No hydrant to take." % m.name_, "warn")
				return
			m.set_meta("job", h)
			m.send(_drop(net().hydrant_at(h) + Vector3(0.7, 0.4, 0.3)))
			GameState.toast.emit("%s: I've got the hydrant." % m.name_, "good")


func _mate_there(m: EngineMate) -> void:
	if not m.has_meta("job") or active.is_empty():
		return
	var h: int = m.get_meta("job")
	m.remove_meta("job")
	if info().has("hyd"):
		return
	var l := _line("supply")
	if not l.out:
		l.pull()
	l.join(HydrantGear.outlet(game.main.world, h, 0.09), HydrantGear.faces(game.main.world, h))
	info().hyd = h
	_open(h)
	if truck.pump.main_gpm > 5.0:
		GameState.toast.emit("%s: Water's coming. Open your intake." % m.name_, "good")
	m.order = "hold"


func people() -> Array:
	var out := []
	if not active.is_empty() and info().get("scene", false):
		var m := mates[0]
		out.append([m.name_, "Your partner. " + ("With you" if m.order == "follow" else "Holding"), func() -> void: _tell(m)])
		out.append([mates[1].name_, "At the pump. Can take the hydrant for you", func() -> void: command(mates[1], "hydrant")])
	if not active.is_empty() and active.kind == "wires":
		out.append([Maps.agency("power", "The power company"), "Opens the line and tells you when it's dead", call_power])
	return out


func actions(j: Dictionary) -> Array:
	var out := []
	if j.info.get("scene", false) and place() != null and not _out("supply") and j.kind == "room_fire":
		out.append(["Send %s to the hydrant" % mates[1].name_, func() -> void:
			command(mates[1], "hydrant")
			game.windows.close()])
	if j.kind == "wires" and not j.info.has("called"):
		out.append(["Call the power company", call_power, true])
	if ready_to_close() and base() and base().gap(game.player.global_position) > 60.0 and _stuck() == "":
		var back := game.skips.way("Drive back to the station", base().at(base().d.size[0] / 2.0, 0.0, base().d.size[1] / 2.0), func() -> void:
			game.windows.close()
			game.visit(base(), true), true)
		out.append([back.text, back.act, true])
	return out


func hints() -> Array:
	var l := [[Keys.title("down"), "mask off" if pack.mask else "mask on"], [Keys.title("crouch"), "stay low"], ["%s %s" % [Keys.title("keys"), Keys.title("gauge")], "irons, thermal camera"], [Keys.title("tablet"), "tablet and phone"], [Keys.title("torch"), "light"]]
	return l.slice(0 if pack.worn else 1)


func card_line(_j: Dictionary) -> String:
	var a := "Air %s%s" % [pack.text(), ", on" if pack.mask else ""] if pack.worn else ("Full gear, no air pack" if coat else "No gear on")
	if truck and truck.pump.engaged:
		a += ". Pump %d psi, tank %d gal" % [roundi(truck.pump.psi), roundi(truck.pump.tank)]
	return a


func marks() -> Array:
	var out := []
	if base():
		out.append([base().at(30, 0, 40), base().d.name, Color("b23a30")])
	for k: String in _hydrants:
		out.append([net().hydrant_at(_hydrants[k]), "Hydrant", Color("d8a21c")])
	return out


func net() -> WaterNet:
	return game.water.net


# ---------------------------------------------------------------- where

func _near_places() -> Array:
	var me := game.player.global_position if game.started else (base().at(30, 0, 40) if base() else Vector3.ZERO)
	var l: Array = game.main.premises.places.filter(func(p: Premises.Place) -> bool: return p.id != home and p.d.plan != "fire_station" and p.id != Maps.at("headquarters") and FileAccess.file_exists("res://data/life/sites/%s.json" % p.d.plan))
	l.sort_custom(func(a: Premises.Place, b: Premises.Place) -> bool: return a.gap(me) < b.gap(me))
	return l


func _find_place(j: Dictionary) -> void:
	if j.kind in ["car_fire", "wires"]:
		_find_street(j)
		return
	var l := _near_places()
	l = l.filter(_suits.bind(j.kind))
	if l.is_empty():
		return
	# Practice stays round the corner; a career goes over the whole district.
	_put_in(j, l[0] if practice else l[_rng.randi() % mini(l.size(), 5 + level() * 3)])


## Whether a kind of call can come from a building.
func _suits(p: Premises.Place, kind: String) -> bool:
	match kind:
		"room_fire": return not EngineData.spots(p.d.plan).is_empty()
		"false_alarm": return FireFaults.can(p, "detector_dusty")
		"pipe": return FireFaults.can(p, "head_fused")
	return true


## A run to one building, for dispatch. Empty when that cannot happen there.
func make_at(kind: String, p: Premises.Place) -> Dictionary:
	if p not in _near_places() or not _suits(p, kind):
		return {}
	var j := make(kind)
	j.info = {}
	_put_in(j, p)
	return j


func _put_in(j: Dictionary, p: Premises.Place) -> void:
	j.place = p
	j.spot = "%s, %s" % [p.d.name, p.d.address]
	j.at = p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0)
	_cause_for(j)


func _cause_for(j: Dictionary) -> void:
	var c := EngineData.causes(j.kind)
	if not c.is_empty():
		j.info.cause = c[_rng.randi() % c.size()]


func _find_street(j: Dictionary) -> void:
	_cause_for(j)
	var t: Traffic = game.main.traffic
	var from: Vector3 = base().at(30, 0, 40) if base() else game.player.global_position
	var grid: PowerGrid = game.main.world.grid
	for n in 500:
		if j.kind == "wires" and grid:
			var i := _rng.randi() % grid.n_poles
			var p := grid.pole_at(i)
			if n < 400 and p.distance_to(from) > 1800.0 or p.distance_to(from) < 80.0:
				continue
			# Whoever calls has to say where.
			if str(t.net.edges[int(grid.poles[i * PowerGrid.POLE + 5])].name) == "":
				continue
			j.at = p
			j.info.front = Vector3(grid.poles[i * PowerGrid.POLE + 3], 0, grid.poles[i * PowerGrid.POLE + 4])
			j.spot = str(t.net.edges[int(grid.poles[i * PowerGrid.POLE + 5])].name)
			return
		var id_: int = _rng.randi() % t.net.lanes.size()
		if t.net.lanes[id_].turn or t.net.edges[int(t.net.lanes[id_].e)].cls not in PavingTrade.LOCAL:
			continue
		var l := t.lane(id_)
		if l.right >= 0 or l.length < 90.0:
			continue
		var s := _rng.randf_range(45.0, l.length - 30.0)
		var a := Traffic.along(l.pts, l.cum, s)
		var p: Vector3 = a[0]
		if n < 400 and (p.distance_to(from) > 1800.0 or p.distance_to(from) < 80.0):
			continue
		j.at = p
		j.info.merge({"lane": id_, "s": s, "dir": a[1]})
		j.spot = str(t.net.edges[l.edge].name)
		return


func go_to(j: Dictionary) -> void:
	# Whoever skips the drive has dressed on the way.
	coat = true
	if j.has("place"):
		await game.visit(j.place, true)
		_park(j.place)
	else:
		await game.reach(spot(j).name, spot(j).at, true)
		# Short of it, with the engine between the traffic and the work.
		if j.info.has("lane"):
			_behind(j)
		else:
			_at_the_kerb(j.at, 22.0)
	j.info.scene = true
	_scene()
	_crew_out()


## In the lane of a burning car, behind it and well within the length of the hose. Traffic that waits there is let go.
func _behind(j: Dictionary) -> void:
	var t: Traffic = game.main.traffic
	var l := t.lane(int(j.info.lane))
	for c: Traffic.Car in t.cars.duplicate():
		if c.pos.distance_to(j.at) < NEAR_CAR:
			t.pull(c)
	for size: Vector3 in [EngineTruck.ROOM, SLIM]:
		for back: float in [22.0, 25.0, 28.0, 31.0, 34.0]:
			var a := Traffic.along(l.pts, l.cum, float(j.info.s) - back)
			if _room_at(_drop(a[0]), a[1], size):
				_stand_at(_drop(a[0]), a[1])
				return
	# Nothing but the road itself: a lane is always wide enough to stop in.
	var last := Traffic.along(l.pts, l.cum, float(j.info.s) - 24.0)
	_stand_at(_drop(last[0]), last[1])


## How much hose it takes to get to the door from an engine that stands there.
static func _to_door(at: Vector3, d: Vector3, door: Vector3) -> float:
	var a := at - d * EngineTruck.PANEL + d.cross(Vector3.UP) * -1.55
	return Vector2(a.x - door.x, a.z - door.z).length()


## What the building takes of the hose from its door on, to the farthest fire there can be.
func _inside(p: Premises.Place) -> float:
	var l := _fires(p) if p.ready and p.fire.nav_ready() else []
	return DEEP if l.is_empty() else _way_to(p, l[-1].pos)


## The lot is fine when there is room on it and the hose gets to the fire from there. If not, the street is better
## when it is nearer: some lots are a long way round from the door.
func _park(p: Premises.Place) -> void:
	var door := p.door()
	var room := _room_at(truck.global_position, -truck.global_basis.z)
	var now := _to_door(truck.global_position, -truck.global_basis.z, door)
	if room and now + _inside(p) < HOSE - 3.0:
		return
	for r: float in [20.0, 35.0, 60.0, 90.0]:
		var q: Array = game.kerbside(door, r, EngineTruck.ROOM)
		if not q.is_empty():
			if not room or _to_door(q[0], q[1], door) < now:
				game.main.traffic.make_room(q[0], q[1], 7.0)
				_stand_at(_drop(q[0]), q[1])
			return


func _stand_at(at: Vector3, d: Vector3) -> void:
	truck.put(at, d)
	game.player.global_position = _drop(at + d.cross(Vector3.UP) * 3.0) + Vector3(0, 0.05, 0)
	game.player.velocity = Vector3.ZERO


## Whether the engine can stand there with room to work round it.
func _room_at(at: Vector3, d: Vector3, size := EngineTruck.ROOM) -> bool:
	var b := BoxShape3D.new()
	b.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [truck.get_rid(), game.player.get_rid()]
	q.transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.z).normalized()), at + Vector3(0, 1.45, 0))
	return game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Stops in the street short of a place, facing it: as near as there is room, but no nearer than `least`.
func _at_the_kerb(door: Vector3, least: float) -> void:
	var t: Traffic = game.main.traffic
	var spots := []
	for id_ in t.net.lanes.size():
		var raw: Dictionary = t.net.lanes[id_]
		if raw.turn or t.net.edges[int(raw.e)].cls not in PavingTrade.LOCAL:
			continue
		var l := t.lane(id_)
		if l.right >= 0 or l.pts[0].distance_to(door) > l.length + 90.0:
			continue
		var s := 8.0
		while s < l.length - 8.0:
			var a := Traffic.along(l.pts, l.cum, s)
			var far_ := (a[0] as Vector3).distance_to(door)
			if far_ < 90.0 and far_ >= least and (door - (a[0] as Vector3)).dot(a[1]) > 0.0:
				spots.append([far_, a[0], a[1]])
			s += 4.0
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q: Array in spots:
		var at := _drop(q[1])
		if _room_at(at, q[2]):
			_stand_at(at, q[2])
			return


func far(j: Dictionary) -> float:
	if j.has("place"):
		return j.place.gap(game.player.global_position)
	return super(j)


func urgent() -> Array:
	return ["room_fire", "false_alarm", "pipe"]


# ---------------------------------------------------------------- the scene

func set_up() -> bool:
	return not active.is_empty() and (not active.has("place") or active.info.get("planted", false))


func _set_the_scene() -> void:
	heard = false
	_wrong = []
	_hydrants.clear()
	if active.has("place"):
		_answered[active.place.id] = true
	truck.greens = 0
	truck._asked.clear()
	truck.pump = EnginePump.new()
	active.info.merge({"searched": {}, "tic": {}, "people": [], "t": 0.0})
	active.info.at_home = base() != null and base().gap(game.player.global_position) < 40.0
	active.info.lead = 60.0 if active.has("place") and active.place.ready else 150.0
	_announce()


func _announce() -> void:
	ring(active)
	if GameState.radio == 0 or GameState.automated or game.air.desk == null:
		return
	var kind: String = {"room_fire": "fire", "false_alarm": "alarm", "pipe": "alarm", "wires": "wires", "car_fire": "run", "medical": "run"}[active.kind]
	var where: String = "%s, %s." % [active.place.d.address, active.place.d.name] if active.has("place") else active.spot
	game.air.desk.say({"talkgroup": "Fire", "unit": unit, "kind": kind, "place": where, "reply": true, "priority": Dispatcher.URGENT, "alert": true})


## The building stands: what is wrong with it begins.
func _plant() -> void:
	var p := place()
	var i := info()
	var fw := p.fire
	if not fw.nav_ready() or p.builder.devices().is_empty():
		return
	fw.held = true
	i.planted = true
	fw._bind()
	_last_reset = func(text: String) -> void:
		if text.begins_with("RESET") and not active.is_empty():
			blame(10, "Reset an alarm system that had operated")
	p.system.event_logged.connect(_last_reset)
	same_dice("trouble")
	match active.kind:
		"room_fire": _light(p)
		"false_alarm": _ring_out(p)
		"pipe": _break_pipe(p)
		"medical": _somebody(_quiet_room(p), Vector3.INF, false)
	_fresh = Kept.take(p)


# ---------------------------------------------------------------- a run half done

func built() -> bool:
	return set_up()


func pack_job() -> Dictionary:
	return EngineKept.pack(self)


func unpack_job(d: Dictionary) -> bool:
	if not d.has("pump"):
		return false
	var planted := info().has("planted")
	super(d)
	if planted:
		info().planted = true
	info().get_or_add("people", [])
	EngineKept.unpack(self, d)
	return true


func unpack_far(d: Dictionary) -> bool:
	if not d.has("pump"):
		return false
	super(d)
	info().get_or_add("people", [])
	EngineKept.near_to_hand(self, d)
	return true


func _way_to(p: Premises.Place, at: Vector3) -> float:
	var way := p.fire.crowd.path(p.door(), at)
	return Crowd.path_length(way) if way.size() > 1 and Vector2(way[-1].x - at.x, way[-1].z - at.z).length() < 4.0 else INF


## Where a fire can start: the three places nearest the door, and none that the hose does not get to.
func _fires(p: Premises.Place) -> Array:
	var fw := p.fire
	var l: Array = fw.hotspots.filter(func(h: Dictionary) -> bool: return h.class == "A" and h.pos.y < p.d.origin[1] + 3.4 and fw.sim.room_at(h.pos) >= 0)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _way_to(p, a.pos) < _way_to(p, b.pos))
	return l.slice(0, 1) + l.slice(1, 3).filter(func(h: Dictionary) -> bool: return _way_to(p, h.pos) < DEEP)


func _light(p: Premises.Place) -> void:
	var i := info()
	var fw := p.fire
	var l := _fires(p)
	var h: Dictionary = l[0 if practice else _rng.randi() % l.size()]
	i.origin = h.pos
	i.room = fw.sim.room_at(h.pos)
	i.rooms = _around(fw.sim, i.room)
	# Somebody may have shut the sprinklers, or a life safety technician may have left them so.
	var valves := FireFaults.of_kind(p, ["valve"])
	i.left_shut = valves.any(func(d: Device) -> bool: return not d.valve_open)
	i.impaired = (i.left_shut or practice or _rng.randf() < 0.6) and not valves.is_empty()
	if i.impaired and not i.left_shut:
		valves[0].interact(null)
	# A door between it and the way in, jammed by the heat.
	for k in fw.sim.portals.size():
		var q: Dictionary = fw.sim.portals[k]
		var d: Variant = fw._door_nodes[k] if k < fw._door_nodes.size() else null
		if d is Door and is_instance_valid(d) and not d.is_open and d.style not in [Door.SLIDE, Door.SWING] and (q.a == i.room or q.b == i.room) and q.a >= 0 and q.b >= 0:
			d.set_meta("jammed", true)
			i.jammed = d
			break
	fw.ignite(h.pos)
	var ri: int = i.rooms[1] if i.rooms.size() > 1 else i.room
	_somebody(ri, Vector3.INF, true)
	_use("origin", h.pos, Vector3(1.0, 0.9, 1.0), func() -> String: return "Where it started" if out() else "", Callable(), func() -> String: return "Take the irons to open it up" if out() and Kit.tool != "keys" and did("overhaul") == 0 else "", _overhaul, func() -> String: return "Open it up and soak it" if out() and Kit.tool == "keys" and did("overhaul") == 0 else "", 2.5)


## The rooms a search has to cover: the burning one and those that open onto it, nearest first.
static func _around(s: FireSim, room: int) -> Array:
	var l := [room]
	for q: Dictionary in s.portals:
		var o: int = q.b if q.a == room else (q.a if q.b == room else -1)
		if o >= 0 and o not in l and absf(s.rooms[o].floor_y - s.rooms[room].floor_y) < 0.5 and s.rooms[o].area > 3.0:
			l.append(o)
	# And one farther on, when the fire's own room has a single door.
	if l.size() < 3 and l.size() > 1:
		for q: Dictionary in s.portals:
			var o: int = q.b if q.a == l[1] else (q.a if q.b == l[1] else -1)
			if o >= 0 and o not in l and absf(s.rooms[o].floor_y - s.rooms[room].floor_y) < 0.5 and s.rooms[o].area > 3.0:
				l.append(o)
				break
	return l.slice(0, 4)


func _quiet_room(p: Premises.Place) -> int:
	var best := 0
	var least := INF
	for ri in p.fire.sim.rooms.size():
		var r: Dictionary = p.fire.sim.rooms[ri]
		if r.area < 9.0 or r.floor_y > p.d.origin[1] + 1.0 or ["stair", "electric", "riser", "restroom"].any(func(k: String) -> bool: return r.name.to_lower().contains(k)):
			continue
		var d := _way_to(p, Vector3((r.rect[0] + r.rect[2]) / 2.0, r.floor_y, (r.rect[1] + r.rect[3]) / 2.0))
		if d < least and d > 6.0:
			least = d
			best = ri
	return best


func _ring_out(p: Premises.Place) -> void:
	var i := info()
	var l: Array
	if i.cause == "pull":
		l = FireFaults.of_kind(p, ["pull"])
	else:
		l = FireFaults.smokes(p)
		var want: Array = {"toast": ["kitchen", "break", "cafe", "lounge", "day"], "steam": ["restroom", "locker", "bath", "laundry", "room"], "dust": []}[i.cause]
		var fits := l.filter(func(d: Device) -> bool:
			var ri := _room_of(p, d)
			return ri >= 0 and want.any(func(k: String) -> bool: return p.fire.sim.rooms[ri].name.to_lower().contains(k)))
		if not fits.is_empty():
			l = fits
	var low := l.filter(func(d: Device) -> bool: return d.global_position.y < p.d.origin[1] + 4.2 and _room_of(p, d) >= 0)
	if not low.is_empty():
		l = low
	if l.is_empty():
		l = FireFaults.of_kind(p, ["pull"])
		i.cause = "pull"
	var d: Device = l[_rng.randi() % l.size()]
	i.device = d
	i.room = _room_of(p, d)
	i.rooms = [i.room] if i.room >= 0 else []
	d.latched = true
	p.system.initiate(d, d.alarm_text())


static func _room_of(p: Premises.Place, d: Device) -> int:
	return p.fire.sim.room_at(d.global_position - d.global_transform.basis.z * 0.3 + Vector3.DOWN * 0.1)


func _break_pipe(p: Premises.Place) -> void:
	var i := info()
	var l := FireFaults.of_kind(p, ["sprinkler"]).filter(func(d: Device) -> bool: return FireFaults.indoors(p, d) and d.global_position.y < p.d.origin[1] + 4.5)
	l.sort_custom(func(a: Device, b: Device) -> bool: return a.global_position.distance_to(p.door()) < b.global_position.distance_to(p.door()))
	var d: Device = l[mini(l.size() - 1, 2 + _rng.randi() % 4)]
	i.device = d
	i.room = _room_of(p, d)
	i.rooms = [i.room]
	for v: Device in FireFaults.of_kind(p, ["valve"]):
		if not v.valve_open:
			v.interact(null)
	p.fire._dirty = true
	p.fire._bind()
	var k := p.fire._sprinkler_devs.find(d)
	p.fire.sim.sprinklers[k].fused = true
	d.fused = true


## Somebody who cannot get out by themselves.
func _somebody(ri: int, at: Vector3, down: bool) -> void:
	var p := place()
	var s := p.fire.sim
	if not at.is_finite():
		at = p.fire.crowd.spot_in(ri)
		if not at.is_finite():
			var r: Dictionary = s.rooms[ri]
			at = Vector3((r.rect[0] + r.rect[2]) / 2.0, r.floor_y, (r.rect[1] + r.rect[3]) / 2.0)
	var h := Human.make(hash(p.id) + info().people.size() * 13 + 5)
	var box := Node3D.new()
	add_child(box)
	box.global_position = at
	box.add_child(h)
	if down:
		h.rotation.x = -PI / 2.0
		h.position.y = 0.14
	var who := {"node": box, "body": h, "state": "down", "faint": down, "person": null}
	info().people.append(who)
	var n: int = info().people.size()
	things["who%d" % n] = box
	var u := _use("person%d" % n, at + Vector3(0, 0.45, 0), Vector3(1.3, 0.9, 1.3), func() -> String: return "" if who.state != "down" else ("Somebody on the floor" if down else "He is sitting on the floor"), Callable(), "", func() -> void: _help(who), func() -> String: return "" if who.state != "down" else ("Pick them up and bring them out" if down else _next_care()), CARRY)
	who.use = u
	info().room = ri if active.kind == "medical" else info().get("room", ri)


func _next_care() -> String:
	if not info().get("bag", false):
		return "Bring the medical bag first"
	return ["Ask what happened", "Check pulse, breathing and blood pressure", "Lift him, one on each side"][mini(2, did("care"))]


func _help(who: Dictionary) -> void:
	if who.state != "down":
		return
	if not who.faint:
		if not info().get("bag", false):
			GameState.toast.emit("The medical bag is on the officer's side of the engine.", "warn")
			return
		deed("care")
		GameState.toast.emit(["\"I missed the chair. Nothing hurts, I just can't get my legs under me.\"", "Pulse 78, breathing easy, pressure 128 over 80. No pain anywhere.", "Up on his feet. He sits down, drinks some water, and does not want an ambulance."][mini(2, did("care") - 1)], "good")
		if did("care") >= 3:
			who.state = "safe"
		return
	who.state = "with"
	who.body.rotation.x = 0.0
	who.body.position.y = 0.0
	deed("found")
	GameState.toast.emit("You have them. Get them outside.", "good")


## Those of the crowd who breathed too much smoke can be carried out as well.
func _overcome() -> void:
	var c := place().fire.crowd
	for q: Dictionary in c.people:
		if q.act == Crowd.Act.OVERCOME and not info().people.any(func(w: Dictionary) -> bool: return is_same(w.person, q)):
			_somebody(-1, q.pos, true)
			var w: Dictionary = info().people[-1]
			w.person = q
			q.act = Crowd.Act.RESCUED      # drawn as ours from here on


# ---------------------------------------------------------------- hydrants and the sprinkler connection

func _scene() -> void:
	var i := info()
	if i.has("told"):
		return
	i.told = true
	i.scene_at = i.t
	deed("scene")
	GameState.toast.emit("%s is on the scene." % unit, "good")
	var l := range(net().hydrants.size())
	var at := truck.global_position
	l = l.filter(func(h: int) -> bool: return net().hydrant_at(h).distance_to(at) < 230.0)
	l.sort_custom(func(a: int, b: int) -> bool: return net().hydrant_at(a).distance_squared_to(at) < net().hydrant_at(b).distance_squared_to(at))
	l = l.slice(0, 4)
	i.near_hydrants = l
	if not l.is_empty() and l.size() > 1 and active.kind == "room_fire" and (i.get("dead", _rng.randf() < 0.3)):
		i.planted_dead = l[0]
	_lay_out()


## What stands at the scene: the hydrants to be used, and what has happened in the street.
func _lay_out() -> void:
	var i := info()
	var l: Array = i.near_hydrants
	if i.has("planted_dead"):
		net().hyd_shut[i.planted_dead] = true
	for k in l.size():
		var h: int = l[k]
		_hydrants["hyd%d" % k] = h
		_use("hyd%d" % k, net().hydrant_at(h) + Vector3(0, 0.55, 0), Vector3(0.6, 1.1, 0.6), "Fire hydrant", _couple.bind(h), _hyd_says.bind(h), _wrench.bind(h), _wrench_says.bind(h), 2.0)
	if active.kind == "car_fire":
		_burn_car()
	elif active.kind == "wires":
		_drop_wire()
	elif active.kind == "room_fire":
		_use("fanspot", place().door() + Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0), func() -> String: return "" if info().get("fan", "") != "hand" else "Front door", _set_fan, func() -> String: return "" if info().get("fan", "") != "hand" else "Set the fan here")


func _hyd_says(h: int) -> String:
	if info().get("hyd", -1) == h:
		return "" if net().hyd_open.has(h) else "Take the line off"
	return "Screw the supply line on" if _out("supply") and _line("supply").nozzle_held else "The supply line is on the back of the engine"


func _couple(h: int) -> void:
	var l := _line("supply")
	if info().get("hyd", -1) == h:
		if not net().hyd_open.has(h):
			info().erase("hyd")
			l.nozzle_held = true
			GameState.toast.emit("Line off.", "info")
		return
	if not l.out or not l.nozzle_held:
		GameState.toast.emit("Bring the supply line from the back of the engine.", "warn")
		return
	l.join(HydrantGear.outlet(game.main.world, h, 0.09), HydrantGear.faces(game.main.world, h))
	info().hyd = h
	if things.has("flush%d" % h):
		(things["flush%d" % h] as Gush).power = 0.0
	_noise(net().hydrant_at(h), "clunk")


func _wrench_says(h: int) -> String:
	if info().get("hyd", -1) != h:
		return "" if _known(h) or info().has("hyd") else "Flush it"
	return "Shut it" if net().hyd_open.has(h) else "Open it all the way"


## Whether it has shown yet if there is water in it.
func _known(h: int) -> bool:
	return info().get("flushed", {}).has(h) or info().get("dry", {}).has(h)


## A moment of water before the line goes on: it clears out grit, and shows a dead hydrant while there is nothing to undo.
func _flush(h: int) -> void:
	var was := net().hyd_open.has(h)
	net().hyd_open[h] = 1.0
	var gives := net().flow(h) > 5.0
	if not was:
		net().hyd_open.erase(h)
	if gives:
		info().get_or_add("flushed", {})[h] = true
		_noise(net().hydrant_at(h), "clunk")
		_spurt(h)
		GameState.toast.emit("Water, and it runs clear. Shut again, ready for the line.", "good")
	else:
		_is_dead(h)
		GameState.toast.emit("Nothing comes. This hydrant is dead. Go to the next one.", "warn")


## Out of the open side of the hydrant for a couple of seconds, and the street stays wet for a while.
func _spurt(h: int) -> void:
	var g := Gush.new()
	g.up = false
	g.power = 0.55
	var out := Vector3(net().hydrants[h][3], 0, net().hydrants[h][4])
	_stand("flush%d" % h, g, net().hydrant_at(h))
	g.global_transform = Transform3D(Basis.looking_at(out, Vector3.UP), net().hydrant_at(h) + Vector3(0, 0.42, 0) + out * 0.24)
	var w := g.create_tween()
	w.tween_interval(2.5)
	w.tween_callback(func() -> void: g.power = 0.0)
	w.tween_interval(20.0)
	w.tween_callback(func() -> void:
		things.erase("flush%d" % h)
		g.queue_free())


func _is_dead(h: int) -> void:
	info().get_or_add("dry", {})[h] = true
	deed("dead_hydrant")


func _wrench(h: int) -> void:
	if info().get("hyd", -1) != h:
		if _wrench_says(h) != "":
			_flush(h)
		return
	if net().hyd_open.has(h):
		net().hyd_open.erase(h)
		_feed_pump()
		GameState.toast.emit("Hydrant shut.", "info")
		return
	_open(h)


func _open(h: int) -> void:
	net().hyd_open[h] = 1.0
	_feed_pump()
	if truck.pump.main_gpm <= 5.0:
		net().hyd_open.erase(h)
		_is_dead(h)
		GameState.toast.emit("Nothing comes. This hydrant is dead. Take the line to the next one.", "warn")
	else:
		deed("hydrant", h)
		GameState.toast.emit("Water. %d psi at the hydrant." % roundi(truck.pump.main_psi), "good")


## The line on its hydrant, the wrench on its nut, and the cap off one that is being flushed.
func _show_gear() -> void:
	var looks: Hydrants = game.main.world.hydrants
	if looks == null or Engine.get_process_frames() % 4:
		return
	var all := {}
	if not active.is_empty():
		var h: int = info().get("hyd", -1)
		if h >= 0:
			all[h] = {"hose": true, "wrench": float(net().hyd_open.get(h, 0.0))}
		for k: String in things:
			if k.begins_with("flush") and is_instance_valid(things[k]) and (things[k] as Gush).power > 0.0:
				all.get_or_add(int(k.substr(5)), {}).merge({"off": true, "wrench": 1.0})
	looks.gear.put(id, all)


func _open_hydrant() -> int:
	var h: int = info().get("hyd", -1)
	return h if h >= 0 and net().hyd_open.has(h) else -1


## The nearest hydrant that has not shown itself to be dead.
func _good_hydrant() -> int:
	for h: int in info().get("near_hydrants", []):
		if not info().get("dry", {}).has(h):
			return h
	return -1


func _feed_pump() -> void:
	var h := _open_hydrant()
	var q := truck.pump
	q.main_gpm = net().flow(h) if h >= 0 else 0.0
	q.main_psi = net().psi(int(net().hydrants[h][5]), net().hydrants[h][1]) if h >= 0 else 0.0


func _fdc_off() -> void:
	var p := place()
	if p == null or not p.ready:
		return
	for d: Device in FireFaults.of_kind(p, ["fdc"]):
		if d.fdc_by_player:
			d.fdc_connected = false
			d.fdc_by_player = false
	info().erase("fdc")


func _set_fan() -> void:
	if info().get("fan", "") != "hand":
		return
	info().fan = "set"
	info().fan_t = 0.0
	if not out():
		blame(8, "Blew air in before the fire was knocked down")
	deed("fan")
	_stand_fan()


func _stand_fan() -> void:
	_fan = Node3D.new()
	var k := Solid.new()
	k.turned(Vector3(0, 0.38, 0), Vector3.BACK, [Vector2(0.34, -0.12), Vector2(0.36, 0.0), Vector2(0.34, 0.12), Vector2(0.31, 0.12), Vector2(0.31, -0.12), Vector2(0.34, -0.12)], "red", 28)
	for a in 6:
		k.rod(Vector3(0, 0.38, 0), Vector3(cos(a * TAU / 6.0) * 0.31, 0.38 + sin(a * TAU / 6.0) * 0.31, 0.03), 0.018, "steel", 6)
	k.span(Vector3(-0.3, 0.0, -0.2), Vector3(0.3, 0.05, 0.2), "frame", 0.01)
	k.node(_fan, 0.2)
	add_child(_fan)
	things.fan_body = _fan
	_fan.global_position = _drop(place().door())
	# Every door on the way is propped, so that the air has somewhere to go.
	for q: Variant in place().fire.crowd.doors:
		if is_instance_valid(q) and (q._middle().distance_to(place().door()) < 4.0 or _door_of(q, info().room)):
			if not q.is_open:
				q.open_for(_fan.global_position)
			q.propped = true


func _door_of(d: Door, ri: int) -> bool:
	var k := place().fire._door_nodes.find(d)
	return k >= 0 and (sim().portals[k].a == ri or sim().portals[k].b == ri)


# ---------------------------------------------------------------- what the hands do in a building

func offer(c: Node, u: Usable) -> void:
	if active.is_empty() or place() == null:
		return
	var i := info()
	if c is Device:
		_offer_device(c, u)
		return
	var d: Variant = c.get("door")
	if d is Door and d.has_meta("jammed") and not d.is_open:
		u.act = func() -> void: GameState.toast.emit("It's jammed. Take the irons to it.", "warn")
		u.hint = "Jammed" if Kit.tool != "keys" else ""
		if Kit.tool == "keys":
			u.act = Callable()
			u.second = _force.bind(d)
			u.second_hint = "Force it with the halligan"
			u.hold = 2.5


func _force(d: Door) -> void:
	d.remove_meta("jammed")
	deed("forced")
	_noise(d._middle(), "crash")
	d.open_for(game.player.global_position)


func _offer_device(d: Device, u: Usable) -> void:
	var i := info()
	match d.kind():
		"panel", "annunciator":
			u.second = func() -> void:
				if not _done_inside():
					GameState.toast.emit("Finish here first.", "warn")
					return
				deed("handed")
				GameState.toast.emit("Note left at the panel: what operated, and that nothing has been reset. The life safety company is on its way.", "good")
			u.second_hint = "Leave a note for the life safety company" if did("handed") == 0 else ""
			u.hold = 1.0
		"fdc":
			u.act = func() -> void:
				var l := _line("fdc")
				if i.get("fdc", false):
					return
				if not l.out or not l.nozzle_held:
					GameState.toast.emit("The sprinkler line is on the officer's side of the pump.", "warn")
					return
				l.join(d.global_position)
				i.fdc = true
				i.fdc_dev = d
				d.fdc_caps_on = false
				deed("fdc")
				_noise(d.global_position, "clunk")
			u.hint = "Your line is on it" if i.get("fdc", false) else ("Connect the line" if _out("fdc") else "Bring the sprinkler line from the engine")
		"valve":
			u.second = func() -> void:
				deed("valve_noted")
				GameState.toast.emit("Written down: the sprinkler valve was %s when you got here." % ("shut" if i.get("impaired", false) else "open"), "good")
			u.second_hint = "Write down how it was found" if active.kind == "room_fire" and did("valve_noted") == 0 else ""
			u.hold = 0.6
		"detector", "detectorstrobe", "sprinkler", "pull":
			if i.get("device") == d:
				u.act = Callable()
				u.hint = "Tripped" if d.kind() != "sprinkler" else ("Water everywhere" if d.flowing else "Broken")
				u.second = _look_into
				u.second_hint = "Look closely" if did("clue") == 0 else ""
				u.hold = 1.2


func _look_into() -> void:
	if did("clue") == 0:
		deed("clue")
		helper.saw("clue")
	GameState.toast.emit(EngineData.clue(info().cause), "info")


func _overhaul() -> void:
	if not out() or Kit.tool != "keys" or did("overhaul") > 0:
		return
	deed("overhaul")
	deed("clue")
	_noise(info().origin if info().has("origin") else active.at, "crash")
	GameState.toast.emit(EngineData.clue(info().cause), "info")


func _touched(c: Node) -> void:
	if mine() and not active.is_empty() and c is Device and place() and place().ready and place().root.is_ancestor_of(c):
		if c.kind() in ["panel", "annunciator", "keypad"]:
			deed("panel")


## The fire is out and the search is over, as far as this call has them.
func _done_inside() -> bool:
	match active.kind:
		"room_fire": return out() and did("overhaul") > 0
		"false_alarm": return did("clue") > 0
		"pipe": return did("clue") > 0 and sim() != null and sim().flowing_heads() == 0
	return true


## The thermal camera: the warmest thing near where it points.
func lux(a: Vector3, d: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(a, a + d * 14.0, 3, [game.player.get_rid()])
	var hit := game.get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = hit.position - d * 0.15 if not hit.is_empty() else a + d * 14.0
	var c := 20.0
	if car and wreck and is_instance_valid(wreck) and at.distance_to(wreck.global_position) < 3.2:
		c = 60.0 + car.q * 0.2 if car.burning() else (38.0 if car.cool else 140.0)
		if car.out and car.wet > CarFire.SOAK:
			car.cool = true
			deed("cooled")
		return _degrees(c)
	var s := sim()
	if s == null:
		return _degrees(c)
	for w: Dictionary in info().people:
		if w.state == "down" and is_instance_valid(w.node) and Geometry3D.get_closest_point_to_segment(w.node.global_position + Vector3.UP * 0.3, a, at).distance_to(w.node.global_position + Vector3.UP * 0.3) < 0.9:
			return "Somebody is there"
	# The room they stand in has been looked at too, when the view goes out through its door.
	var here := s.room_at(a)
	if here >= 0 and a.distance_to(at) > 1.5:
		info().tic[here] = true
	var ri := s.room_at(at)
	if ri < 0:
		return _degrees(c)
	info().tic[ri] = true
	c = s.temp_at(ri, at)
	for cell: Dictionary in s.rooms[ri].cells:
		var gap := Vector2(cell.x - at.x, cell.z - at.z).length()
		if gap < 1.5:
			c = maxf(c, minf(900.0, 120.0 + cell.q * 3.0) if cell.burning else (90.0 if cell.wet <= 0.0 and out() and did("overhaul") == 0 and info().has("origin") and gap < 1.0 and Vector2(cell.x - info().origin.x, cell.z - info().origin.z).length() < 1.0 else c))
	return _degrees(c)


static func _degrees(c: float) -> String:
	return "%d°F" % roundi(c * 1.8 + 32.0)


# ---------------------------------------------------------------- the street

func _burn_car() -> void:
	var i := info()
	same_dice("car")
	car = CarFire.new()
	var c := Traffic.Car.new()
	_shell = c
	c.kind = ["sedan", "suv", "sedan"][_rng.randi() % 3]
	c.length = Vehicles.LENGTH[c.kind]
	c.paint = Color(0.055, 0.050, 0.048)   # scorched before anybody got here
	c.dir = i.dir
	var side: Vector3 = (i.dir as Vector3).cross(Vector3.UP)
	c.pos = _drop(active.at + side * 0.8)
	wreck = Wreck.of(c)
	add_child(wreck)
	# It stands where it stopped: nothing may roll it away from under the hose.
	wreck.freeze = true
	things.car = wreck
	_flames = TrashFx.stream(wreck, Vector3(0, 0.9, -1.2), "flame", Vector3(0.7, 0.2, 0.9))
	_fumes = TrashFx.stream(wreck, Vector3(0, 1.4, -1.0), "smoke", Vector3(0.7, 0.2, 0.9))
	_flames.emitting = true
	_fumes.emitting = true
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.5, 0.18)
	_glow.omni_range = 14.0
	_glow.position = Vector3(0, 1.8, -1.0)
	wreck.add_child(_glow)
	_burn = AudioStreamPlayer3D.new()
	_burn.stream = TrashSounds.fire()
	_burn.unit_size = 6.0
	wreck.add_child(_burn)
	_burn.play()
	var hood := c.pos + (i.dir as Vector3) * (c.length / 2.0 - 0.3) + Vector3(0, 0.8, 0)
	_use("hood", hood, Vector3(1.9, 1.0, 1.3), "Hood", Callable(), func() -> String: return "" if car.hood else ("Take the irons" if Kit.tool != "keys" else ""), func() -> void:
		if Kit.tool != "keys" or car.hood:
			return
		if car.q > 1400.0:
			GameState.toast.emit("Too hot. Knock it down first.", "warn")
			return
		car.hood = true
		deed("hood")
		_open_hood()
		_noise(hood, "crash"), func() -> String: return "Force the hood" if Kit.tool == "keys" and not car.hood else "", 2.0)
	_use("bystander", _drop(active.at - (i.dir as Vector3) * 11.0 + side * 3.2) + Vector3(0, 1.1, 0), Vector3(0.7, 1.7, 0.7), "The driver", func() -> void:
		deed("asked")
		GameState.toast.emit("\"I was alone in it. It started to smell, then smoke came out of the hood.\"", "info"), func() -> String: return "Ask if anybody is still in it" if did("asked") == 0 else "")
	var h := Human.make(hash(active.spot))
	_stand("driver", h, _drop(active.at - (i.dir as Vector3) * 11.0 + side * 3.2))
	h.rotation.y = atan2(-(i.dir as Vector3).x, -(i.dir as Vector3).z)
	things.cause_use = _use("under", hood + Vector3(0, 0.15, 0), Vector3(2.05, 1.2, 1.6), func() -> String: return "Under the hood" if car.out and car.hood else "", Callable(), "", func() -> void:
		if car.out and car.hood:
			_look_into(), func() -> String: return "Look for the cause" if car.out and car.hood and did("clue") == 0 else "", 1.0)
	# It stands out of the bodywork on every side, however tall the car is, and is no use before the hood is up.
	(things.under as Usable).collision_layer = 0
	for u: Usable in [things.hood, things.under]:
		u.rotation.y = atan2((i.dir as Vector3).x, (i.dir as Vector3).z)


func _open_hood() -> void:
	_hood_up(_shell)
	# Out of the way of what is under it.
	(things.hood as Usable).collision_layer = 0
	(things.under as Usable).collision_layer = Usable.LAYER


## The hood stands open on its hinges, with what is left of the engine under it.
func _hood_up(c: Traffic.Car) -> void:
	var tall := c.kind == "suv"
	var at := Vector3(0, 1.06 if tall else 0.90, -c.length / 2.0 + (0.98 if tall else 1.10))
	var bay := Solid.new()
	bay.span(Vector3(-0.68, -0.10, -0.84), Vector3(0.68, 0.022, 0.0), "rubber", 0.01)
	bay.span(Vector3(-0.26, 0.0, -0.66), Vector3(0.24, 0.075, -0.16), "trim", 0.02)
	bay.span(Vector3(-0.60, 0.0, -0.40), Vector3(-0.36, 0.06, -0.14), "black", 0.012)
	bay.span(Vector3(0.34, 0.0, -0.62), Vector3(0.58, 0.055, -0.22), "black", 0.03)
	bay.tube([Vector3(-0.44, 0.06, -0.20), Vector3(-0.30, 0.10, -0.42), Vector3(0.10, 0.09, -0.74)], 0.012, "rubber", 6)
	bay.tube([Vector3(0.30, 0.05, -0.76), Vector3(0.26, 0.09, -0.50), Vector3(0.46, 0.07, -0.30)], 0.022, "rubber", 8)
	var under := bay.node(wreck, 0.9)
	under.position = at + Vector3(0, 0.055, 0)
	under.rotation.x = -0.14
	var lid := Solid.new()
	lid.span(Vector3(-0.72, 0.0, -0.94), Vector3(0.72, 0.03, 0.0), "black", 0.012)
	var up := lid.node(wreck, 0.9)
	up.position = at + Vector3(0, 0.07, 0)
	up.rotation.x = 1.0


func _drop_wire() -> void:
	var i := info()
	var f: Vector3 = i.front if (i.front as Vector3).length() > 0.5 else Vector3(1, 0, 0)
	var foot := _drop(active.at)
	var end := _drop(foot + f * 4.5 + f.cross(Vector3.UP) * 2.0)
	i.wire = end
	var k := Solid.new()
	k.tube([foot + Vector3(0, 9.0, 0) + f * 0.3 - end, foot + Vector3(0, 6.2, 0) + f * 1.5 - end, foot + Vector3(0, 1.6, 0) + f * 3.2 - end, _drop(foot + f * 3.9 + f.cross(Vector3.UP) * 0.6) + Vector3(0, 0.03, 0) - end, Vector3(0, 0.03, 0)], 0.014, "black", 8)
	var n := Node3D.new()
	k.node(n, 0.0)
	_stand("wire", n, end)
	var o := OmniLight3D.new()
	o.light_color = Color(0.6, 0.75, 1.0)
	o.omni_range = 6.0
	o.light_energy = 0.0
	o.position.y = 0.2
	n.add_child(o)
	things.arc = o
	i.live = true
	var u := _use("wire_use", end + Vector3(0, 0.2, 0), Vector3(1.4, 0.6, 1.4), "Wire on the ground", Callable(), "Stay away from it", Callable(), "")
	u.reach = 14.0
	u.info.reading = func() -> String: return "HIGH VOLTAGE" if info().get("live", false) else "No voltage"
	_use("why", foot - f * 0.4 + Vector3(0, 0.5, 0), Vector3(1.0, 1.4, 1.0), "Foot of the pole", Callable(), func() -> String: return "" if not info().get("live", false) else "Wait until the line is dead", func() -> void:
		if not info().get("live", false):
			_look_into(), func() -> String: return "See why it came down" if not info().get("live", false) and did("clue") == 0 else "", 1.0)
	for q in 3:
		var a := TAU * q / 3.0 + 0.5
		var at := _drop(end + Vector3(cos(a), 0, sin(a)) * 11.5)
		_use("tape%d" % q, at + Vector3(0, 0.9, 0), Vector3(0.7, 1.8, 0.7), "Barrier tape", _tape.bind(q, at), func() -> String: return "" if info().get("tapes", {}).has(q) else ("Tie it here" if info().get("tape", false) else "The tape is on the officer's side of the engine"))


func _tape(q: int, at: Vector3) -> void:
	var i := info()
	if not i.get("tape", false) or i.get_or_add("tapes", {}).has(q):
		return
	i.tapes[q] = at
	_post(q, at)
	if i.tapes.size() == 3:
		_ribbon()
		deed("taped")


## One of the posts.
func _post(q: int, at: Vector3) -> void:
	var k := Solid.new()
	k.rod(Vector3.ZERO, Vector3(0, 1.1, 0), 0.02, "yellow", 8)
	k.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.16, 0.0), Vector2(0.14, 0.05), Vector2(0.0, 0.06)], "black", 16)
	var n := Node3D.new()
	k.node(n, 0.1)
	_stand("post%d" % q, n, at)


func _ribbon() -> void:
	var i := info()
	var s := Solid.new()
	for a in 3:
		var from: Vector3 = i.tapes[a] - i.wire + Vector3(0, 1.0, 0)
		var to: Vector3 = i.tapes[(a + 1) % 3] - i.wire + Vector3(0, 1.0, 0)
		var mid := (from + to) / 2.0 - Vector3(0, 0.12, 0)
		var side := (to - from).cross(Vector3.UP).normalized()
		var wide := Vector3(0, 0.038, 0)
		s.use("yellow")
		# A flat ribbon that sags a little, with a face each way.
		for q2: Array in [[from, mid], [mid, to]]:
			s.quad(q2[0] - wide, q2[1] - wide, q2[1] + wide, q2[0] + wide, side)
			s.quad(q2[1] - wide, q2[0] - wide, q2[0] + wide, q2[1] + wide, -side)
	var m := Node3D.new()
	s.node(m, 0.0)
	_stand("tape", m, i.wire)


func call_power() -> void:
	var i := info()
	if active.is_empty() or active.kind != "wires" or i.has("called"):
		return
	i.called = i.t
	deed("called")
	GameState.toast.emit("%s: \"We see it. Keep everybody back. We'll open the line and call you when it is dead.\"" % Maps.agency("power", "The power company"), "info")


# ---------------------------------------------------------------- every frame

## Nothing burns any more.
func out() -> bool:
	if active.is_empty():
		return false
	if active.kind == "car_fire":
		return car != null and car.out
	return info().get("knocked", false) and sim() != null and not sim().burning()


func _work(delta: float) -> void:
	var p := game.player
	if truck == null:
		return
	_show_gear()
	var on_foot := p.truck == null and not p.frozen and p.close_up == null
	if on_foot and not GameState.automated and Input.is_action_just_pressed("down"):
		_mask()
	if on_foot and not GameState.automated and Input.is_action_just_pressed("mop") and _out("attack") and lines.attack.nozzle_held:
		lines.attack.fog = not lines.attack.fog
	var hands := p.hands
	var spraying := hands.held == Hands.Held.NOZZLE and hands.hose is EngineLine and hands.squeezing()
	truck.pump.step(delta, spraying, sim().flowing_heads() if sim() and truck.pump.fdc_gate else 0)
	if _out("attack"):
		lines.attack.valve_open = truck.pump.line_gate
	_breathe(delta, spraying)
	if active.is_empty():
		visor.smoke = 0.0
		visor.heat = 0.0
		return
	var i := info()
	i.t += delta
	if active.has("place") and not i.has("planted") and active.place.ready:
		_plant()
	if i.get("planted", false) and float(i.lead) > 0.0 and active.kind == "room_fire":
		# It had been burning for a while before anybody called.
		i.lead -= 2.0
		place().fire.advance(2.0)
	if car and wreck and is_instance_valid(wreck):
		_car_step(delta, spraying)
	if i.has("called") and i.get("live", false) and i.t - float(i.called) > (6.0 if GameState.automated else 45.0):
		i.live = false
		deed("dead")
		GameState.toast.emit("%s: \"The line is open and grounded. It is dead. Thank you, %s.\"" % [Maps.agency("power", "The power company"), unit], "good")
	if things.has("arc") and is_instance_valid(things.arc):
		var spit: bool = i.get("live", false) and (fmod(i.t, 2.3) < 0.18)
		(things.arc as OmniLight3D).light_energy = (0.8 if i.get("live", false) else 0.0) if GameState.reduce_flashing else (4.0 if spit else 0.0)
	if i.get("live", false) and i.has("wire") and p.truck == null and p.global_position.distance_to(i.wire) < WIRE_SAFE - 3.0:
		blame(35, "Walked up to a live wire")
	_carry(delta)
	if i.get("fan", "") == "set" and sim():
		i.fan_t += delta
		sim().ventilate(2.0)
		if i.fan_t > 20.0 and did("vented") == 0:
			deed("vented")
	_rules(delta, spraying)


func _breathe(delta: float, spraying: bool) -> void:
	var p := game.player
	var effort := 0.25
	if p.velocity.length() > 0.5:
		effort = 0.6
	if spraying or p.velocity.length() > 3.5 or info().get("people", []).any(func(w: Dictionary) -> bool: return w.state == "with"):
		effort = 1.0
	if pack.breathe(delta, effort):
		GameState.toast.emit("Your low-air bell is ringing. Start for the door now.", "danger")
	visor.mask = 1.0 if pack.mask and p.truck == null else 0.0
	for q: Array in [[_bell, pack.ringing(), "bell"], [_breath, pack.good() and p.truck == null, "breath"]]:
		var a: AudioStreamPlayer = q[0]
		if a.stream == null and q[1]:
			a.stream = EngineSounds.bell() if q[2] == "bell" else EngineSounds.breath()
		if a.playing != q[1]:
			a.playing = q[1]


func _carry(delta: float) -> void:
	var p := game.player
	for w: Dictionary in info().people:
		if not is_instance_valid(w.node):
			continue
		var box: Node3D = w.node
		match w.state:
			"down":
				if w.faint:
					w.body.lie(delta)
				else:
					w.body.sit(delta, 0.05)
			"with":
				var to := p.global_position + p.global_basis.z * 0.75 + p.global_basis.x * 0.35
				var v := (to - box.global_position).length() / maxf(delta, 0.001)
				box.global_position = box.global_position.lerp(to, 1.0 - exp(-delta * 9.0))
				box.rotation.y = lerp_angle(box.rotation.y, p.rotation.y, 1.0 - exp(-delta * 6.0))
				w.body.walk(minf(v, 1.6) if p.velocity.length() > 0.3 else 0.0, delta)
				if place() and not inside() and p.global_position.distance_to(place().door()) > 2.5:
					w.state = "safe"
					deed("rescued")
					GameState.toast.emit("They are out, and breathing. The ambulance crew takes over.", "good")
			"safe":
				if w.faint:
					w.body.sit(delta)
				else:
					w.body.stand(delta)


func _car_step(delta: float, spraying: bool) -> void:
	car.step(delta)
	if spraying and game.player.hands.can_spray():
		var at := game.player.hands.aim_point()
		if at.distance_to(wreck.global_position + Vector3.UP * 0.6) < 3.4:
			if car.burning():
				_first_water()
			car.water(lines.attack.nozzle().lps, delta)
	_flames.emitting = car.q > 30.0
	_flames.amount_ratio = clampf(car.q / 2500.0, 0.1, 1.0)
	_fumes.amount_ratio = clampf(car.q / 2500.0, 0.12, 1.0)
	_fumes.emitting = car.burning() or not car.cool
	_glow.light_energy = clampf(car.q / 700.0, 0.0, 5.0) * (1.0 if GameState.reduce_flashing else 0.9 + 0.1 * sin(info().t * 7.0) * sin(info().t * 3.1))
	_burn.volume_db = -26.0 + minf(16.0, car.q * 0.008)
	if car.out and did("out") == 0:
		deed("out")
		GameState.toast.emit("The car is out. Keep water on it.", "good")
	if car.burning() and game.player.truck == null and game.player.global_position.distance_to(wreck.global_position) < 5.0:
		if not coat:
			blame(15, "Went up to a burning car without turnout gear")
		elif not pack.good():
			blame(10, "Breathed the smoke of a burning car")


func _first_water() -> void:
	if not info().has("water_at"):
		info().water_at = info().t
		deed("water")


## What the job forbids: smoke without air, working alone, heat, and staying after the bell.
func _rules(delta: float, spraying: bool) -> void:
	var p := game.player
	var i := info()
	var s := sim()
	visor.smoke = 0.0
	visor.heat = 0.0
	if s == null:
		return
	var eye := p.cam.global_position
	var ri := s.room_at(eye)
	var smoke := s.smoke_at(ri, eye)
	var heat := s.temp_at(ri, eye)
	visor.smoke = clampf(smoke * 9.0, 0.0, 1.0)
	visor.heat = clampf((heat - 70.0) / 250.0, 0.0, 1.0) * (0.3 if GameState.reduce_flashing else 1.0)
	if spraying and p.hands.last_spray >= s.time - 1.0 and s.burning():
		_first_water()
	if ri < 0:
		_smoke_t = 0.0
		_alone_t = 0.0
		return
	var bad := smoke > 0.03 or s.burning() and ri == int(i.get("room", -1))
	if bad and not pack.good():
		_smoke_t += delta
		if _smoke_t > 2.5:
			blame(20 if pack.worn and pack.psi <= 0.0 else 15, "Ran out of air in the smoke" if pack.worn and pack.psi <= 0.0 else "Went into smoke without air")
		if _smoke_t > 25.0:
			_smoke_t = 0.0
			_pulled_out()
	else:
		_smoke_t = maxf(0.0, _smoke_t - delta)
	if bad and not coat:
		blame(15, "Went into a fire without turnout gear")
	if s.burning() or smoke > 0.03:
		var m := mates[0]
		_alone_t = _alone_t + delta if not m.visible or m.global_position.distance_to(p.global_position) > 9.0 else 0.0
		if _alone_t > 12.0:
			if m.visible and m.order == "follow":
				# Told to come along and held up on the way: that is nobody's fault, and they find another way round.
				m.catch_up()
				_alone_t = 0.0
			else:
				blame(15, "Worked alone inside")
	if s.burning() and ri == int(i.get("room", -1)) and not i.has("water_at") and not (_out("attack") and lines.attack.nozzle_held and lines.attack.charged()):
		blame(8, "Went into the burning room without water")
	if heat > 190.0 and not p.low:
		blame(5, "Stood up in the heat")
	if pack.ringing() and bad:
		_late_t += delta
		if _late_t > 90.0:
			blame(8, "Stayed inside after the low-air bell")
	else:
		_late_t = 0.0


## It has gone wrong, and the partner brings the player out.
func _pulled_out() -> void:
	var at := place().door()
	at.y = game.main.world.ground(at, at.y, at.y + 2.0) + 0.05
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	pack.mask = false
	GameState.toast.emit("%s drags you out. Breathe, and change your bottle." % mates[0].name_, "danger")


func _look() -> void:
	var i := info()
	if not i.get("scene", false) and truck.driver == null and truck.global_position.distance_to(active.at) < (NEAR_CAR if active.kind == "car_fire" else NEAR) + (active.place.d.size[0] / 2.0 if active.has("place") else 0.0):
		i.scene = true
		_scene()
		_crew_out()
	if not i.get("scene", false) and truck.driver != null and absf(truck.speed) > 6.0:
		i.drove = true
		if truck.lights and truck.siren != "":
			i.ran_hot = true
	if truck.cones and did("coned") == 0:
		deed("coned")
	if truck.pump.psi > 190.0 and truck.pump.nozzle_gpm > 0.0 and did("hard") == 0:
		deed("hard")
		GameState.toast.emit("The line kicks. Too much pressure: bring the throttle down.", "warn")
	if is_instance_valid(i.get("jammed")) and i.jammed.is_open:
		i.jammed.remove_meta("jammed")
	_feed_pump()
	var p := place()
	if p == null or not p.ready or not i.get("planted", false):
		return
	var s := sim()
	if active.kind == "room_fire":
		_overcome()
		if not i.get("knocked", false) and float(i.lead) <= 0.0 and not s.burning():
			i.knocked = true
			deed("out")
			i.out_by = p.fire.incident.get("out_by", "")
			GameState.toast.emit("Fire is out. Search, vent, and open it up.", "good")
		if s.flowing_heads() > 0:
			i.flowed = true
	# The connection feeds the system only with the pump behind it.
	if i.has("fdc_dev") and is_instance_valid(i.fdc_dev):
		var fed: bool = i.get("fdc", false) and truck.pump.feeds_fdc()
		if i.fdc_dev.fdc_connected != fed:
			i.fdc_dev.fdc_connected = fed
			i.fdc_dev.fdc_by_player = fed
			if fed:
				deed("fed")
	var who: Array = [game.player.global_position]
	if mates[0].visible:
		who.append(mates[0].global_position)
	for at: Vector3 in who:
		var ri := s.room_at(at + Vector3.UP)
		if ri in i.get("rooms", []):
			i.searched[ri] = float(i.searched.get(ri, 0.0)) + 0.15


func searched(ri: int) -> bool:
	return float(info().searched.get(ri, 0.0)) >= 1.8


func searched_all() -> bool:
	return info().get("rooms", []).all(func(ri: int) -> bool: return searched(ri))


func packed() -> bool:
	return not lines.values().any(func(l: EngineLine) -> bool: return l.out) and not truck.pump.engaged and _open_hydrant() < 0


# ---------------------------------------------------------------- what it needs, and the marks

func checks() -> Array:
	var i := info()
	var scene := ["On the scene", i.get("scene", false)]
	match active.kind:
		"room_fire":
			var l := [["Panel read", did("panel") > 0], ["Fire out", out()], ["Everybody accounted for: %d of %d rooms searched" % [i.get("rooms", []).filter(func(ri: int) -> bool: return searched(ri)).size(), i.get("rooms", []).size()], searched_all() and i.people.all(func(w: Dictionary) -> bool: return w.state == "safe")],
				["Smoke cleared with the fan", did("vented") > 0], ["Opened up and checked for fire in the walls", did("overhaul") > 0 and i.tic.has(i.get("room", -1))]]
			if i.get("flowed", false):
				l.append(["Sprinklers shut down", sim() == null or sim().flowing_heads() == 0])
			l.append(["Handed over at the panel", did("handed") > 0])
			l.append(["Hose racked and hydrant shut", packed()])
			return l
		"false_alarm":
			return [scene, ["Panel read", did("panel") > 0], ["Found what set it off", did("clue") > 0], ["No heat around it", i.get("rooms", []).all(func(ri: int) -> bool: return i.tic.has(ri))], ["Handed over at the panel", did("handed") > 0]]
		"pipe":
			return [scene, ["Panel read", did("panel") > 0], ["Water found, and no fire with it", did("clue") > 0 and i.tic.has(i.get("room", -1))], ["Water shut off", sim() != null and i.get("planted", false) and sim().flowing_heads() == 0], ["Handed over at the panel", did("handed") > 0]]
		"medical":
			return [scene, ["Asked, checked and back on his feet", did("care") >= 3]]
		"car_fire":
			return [scene, ["Cones out", truck.cones or did("coned") > 0], ["Driver asked who was in the car", did("asked") > 0], ["Fire out", out()], ["Hood open and cause found", did("clue") > 0], ["Cold all the way through", did("cooled") > 0], ["Hose racked", packed()]]
		"wires":
			return [scene, ["Cones out", truck.cones or did("coned") > 0], ["Taped off", did("taped") > 0], ["Power company called", did("called") > 0], ["The line is dead", did("dead") > 0], ["Found why it came down", did("clue") > 0]]
	return []


func choices() -> Array:
	return EngineData.causes(active.kind)


func alike(_kind: String) -> Array:
	return []


func cause(k: String) -> String:
	return EngineData.says(k)


## What was done in a way it should not be: [points, text].
func wrongs() -> Array:
	var i := info()
	var l := []
	if active.kind in ["room_fire", "car_fire"]:
		# Not where the sprinklers had it out before the line was in, nor where there is no hydrant to go to.
		if did("hydrant") == 0 and active.kind == "room_fire" and i.has("water_at") and _good_hydrant() >= 0:
			l.append([6, "Fought it on tank water alone"])
		if i.has("water_at") and i.has("scene_at") and float(i.water_at) - float(i.scene_at) > 360.0:
			l.append([5, "It took %d minutes to get water on the fire" % int((float(i.water_at) - float(i.scene_at)) / 60.0)])
		if active.kind == "room_fire" and i.get("impaired", false) and did("valve_noted") == 0:
			l.append([4, "The sprinkler valve was shut, and the report doesn't say so"])
		if did("hard") > 0:
			l.append([3, "Too much pressure on the line"])
	if active.kind != "medical" and i.has("drove") and not i.get("ran_hot", false):
		l.append([3, "Drove there without lights and siren"])
	if i.has("rolled") and float(i.rolled) > 4.0:
		l.append([3, "Took %d minutes to leave the station" % int(i.rolled)])
	return l


func close(said: String) -> Dictionary:
	var i := info()
	var r := {"blames": [], "wrong": wrongs(), "cause": null, "minutes": minutes, "limit": active.limit, "records": 10 if at_desk() else 5, "why": "Filed the report from the engine. The station's computer has the whole form", "true_cause": ""}
	for d: Array in active.deeds:
		if d[0] == "blame":
			r.blames.append(d[1])
	if i.has("cause"):
		r.cause = said == i.cause
		r.true_cause = cause(i.cause)
	var m := EngineMarks.sum(r)
	if i.get("left_shut", false):
		m.notes.append([0, "The sprinklers had been left shut before this run. That's why it got so big"])
	if did("rescued") > 0:
		m.notes.append([0, "%d brought out alive" % did("rescued")])
	return _book(said, m.total, m.stars, m.notes)


func _clear_the_scene() -> void:
	var i := info()
	for l: Variant in lines.values():
		if is_instance_valid(l):
			if l.out:
				l.roll_up(true)
			l.queue_free()
	lines.clear()
	var h: int = i.get("hyd", -1)
	if h >= 0:
		net().hyd_open.erase(h)
	if i.has("planted_dead"):
		net().hyd_shut.erase(i.planted_dead)
	if game.main.world.hydrants:
		game.main.world.hydrants.gear.put(id, {})
	truck.pump = EnginePump.new()
	if truck.driver == null:
		truck.set_cones(false)
		truck.set_lights(false)
	var p := place()
	if p:
		_answered.erase(p.id)
	if p and p.ready:
		if _last_reset.is_valid() and p.system.event_logged.is_connected(_last_reset):
			p.system.event_logged.disconnect(_last_reset)
		if is_instance_valid(i.get("jammed")):
			i.jammed.remove_meta("jammed")
		if i.get("planted", false):
			p.fire.clear_all()
			FireFaults.heal(p, game.watch.wiring[p.id])
			for d: Device in FireFaults.of_kind(p, ["detector", "detectorstrobe"]):
				d.latched = false
			p.system.reset()
			game.watch.excuse(p)
			p.fire.held = false
	for m in mates:
		m.visible = false
		m.order = "hold"
	car = null
	wreck = null
	_flames = null
	_hydrants.clear()
	visor.smoke = 0.0
	visor.heat = 0.0
	pack.mask = false
	_tidy()
