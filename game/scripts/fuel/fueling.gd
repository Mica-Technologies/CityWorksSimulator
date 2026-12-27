class_name Fueling
extends Node
## Fuel for whatever the player drives: watches the tank go down, says so in good time, stops the engine when it is
## empty, and lets the player fill it at a pump. The numbers are in Fuel and the pumps come from FuelStation. Off in
## practice and in tests, unless a test asks for it.
##
## It looks at the truck twice a second. Only while a nozzle is out of its boot does it work every frame.

const TICK := 0.5
const HOSE := 4.7                   # metres from the pump to the filler
const LEASH := 7.0                  # how far somebody can walk off with the nozzle
const JUMP := 45.0                  # farther than a truck goes between two looks: the drive was skipped
const MILE := 1609.0
const SEATED := ["metro", "dispatch"]      # they work from a train and from a desk: their van is always ready
const ROUND := 1.3                  # streets are not straight

var game: Game
var fuel := Fuel.new()
var view := FuelHud.new()
var forced := false                 # a test has turned it on
var levels := {}                    # what each vehicle of this trade had left: key -> Fuel.pack
var nozzle := {}                    # what is out of its boot: {pump, kind, inn, flow, gal, each}
var truck: Truck                    # the one the numbers are for
var filler: Usable
var waiting := false                # help is on its way
var _live := false
var _key := ""
var _t := 0.0
var _at := Vector3.INF
var _free := false                  # the next jump is not a drive: the night has gone by
var _said := 0
var _uses: Array[Usable] = []
var _hand: Node3D
var _hose: MeshInstance3D
var _drawn := Vector3.INF
var _noise := AudioStreamPlayer.new()
var _run := AudioStreamPlayer.new()
var _short := false                 # too tired of waiting: the rest goes in at once


func _ready() -> void:
	view.of = self
	add_child(view)
	add_child(_noise)
	add_child(_run)
	_noise.volume_db = -12.0
	_run.volume_db = -20.0
	game.main.premises.opened.connect(_fit)
	game.jobs.finished.connect(func(_r: Dictionary) -> void: save())
	for c: Crew in game.crews.values():
		c.finished.connect(func(_r: Dictionary) -> void: save())


func on() -> bool:
	return GameState.fuel > 0 and game.trade not in SEATED and game.started and (forced or not GameState.automated and not game.work.practice)


# ---------------------------------------------------------------- between sessions

## The tanks belong to the trade's own vehicles, so they are kept beside its career, and with the host's in a shared
## company. The name ends as a career's does: only such files are passed on.
static func file(trade: String) -> String:
	return "user://fuel_%s_career.json" % trade


func save() -> void:
	if not _live or not game.keeper.on():
		return
	_note()
	Saves.save(file(game.trade), {"tanks": levels})


func _open() -> void:
	levels = {}
	if game.work.practice or GameState.automated and not game.keeper.forced:
		return
	# On the first morning of a new career there is nothing to carry on from.
	if game.work.done_count == 0 and float(game.desk.now) <= Career.START + 0.5:
		return
	var d: Variant = Saves.open(file(game.trade)).get("tanks")
	if d is Dictionary:
		for k: String in d:
			if d[k] is Dictionary:
				levels[k] = d[k]


func _note() -> void:
	if _key != "":
		levels[_key] = fuel.pack()


# ---------------------------------------------------------------- the truck in hand

## Which of Fuel.TANKS a truck has.
static func sort_of(t: Truck, trade: String) -> String:
	if t.burns != "":
		return t.burns
	if t is TrashTruck:
		return "trash"
	if t is PlowTruck:
		return "plow"
	if t is RoadTruck:
		return "road"
	if t is EngineTruck:
		return "engine"
	if t.kind == "service":
		return "electric" if trade == "cell" else "van"
	if t.kind == "crew":
		return "pickup"
	return t.kind if Fuel.TANKS.has(t.kind) else "bucket"


## Where the hose goes in, and how large that is to point at.
static func filler_at(t: Truck, sort: String) -> Vector3:
	var side: int = Fuel.TANKS[sort][6]
	if t is TrashTruck:
		# On the tank behind the step. A side loader's arm hangs before all of it but the front end.
		var p := (t as TrashTruck).p
		return Vector3(side * 1.162, 0.75, float(p.axles[0]) + (1.02 if (t as TrashTruck).kind == "sidekick" else 1.50))
	if t is PlowTruck:
		return Vector3(side * 1.162, 0.75, -0.55)
	if t is CompactTruck:
		return Vector3(side * 0.642, 0.57, 1.42)       # on the tank behind the rear wheel
	if t is SweeperTruck:
		return Vector3(side * 1.055, 0.70, -0.50)      # on the round tank before the pickup head
	if t is RoadTruck:
		return Vector3(side * 1.162, 0.75, float(RoadTruck.P.axles[0]) + 1.55)
	if t is TowTruck:
		return Vector3(side * 1.162, 0.75, float(TowTruck.P.axles[0]) + 1.55)
	if t is EngineTruck:
		return Vector3(side * 1.24, 0.80, 3.5)
	if t is CityBus:
		return Vector3(side * 1.29, 1.05, (t as CityBus).half() - 1.4)      # under the windows, behind the rear wheel
	if sort == "cruiser":
		return Vector3(side * 0.960, 0.90, 1.50)
	if t.kind == "parking":
		return Vector3(side * 0.838, 0.80, 1.52)
	if t.kind == "ambulance":
		return Vector3(side * 1.21, 0.80, -0.35)
	if t.kind == "crew":
		return Vector3(side * 1.0, 0.95, 1.10)
	if t.kind == "service":
		return Vector3(side * 1.012, 0.74, -0.85)
	return Vector3(side * 1.165, 0.83, -0.55)


## [whether machinery runs off the engine, how much harder than an empty truck on a dry road it works].
static func doing(t: Truck) -> Array:
	if t is TrashTruck:
		var p := (t as TrashTruck).packer
		return [p.pto, p.gross() / float((t as TrashTruck).p.kg)]
	if t is SweeperTruck:
		return [(t as SweeperTruck).fan or (t as SweeperTruck).tip, 1.0 + 0.25 * (t as SweeperTruck).load_ / (t as SweeperTruck).room]
	if t is PlowTruck:
		var w := t as PlowTruck
		var down := w.blade != "up"
		return [down or w.spreading or w.brining, 1.0 + 0.3 * w.hopper / PlowTruck.HOPPER + (0.6 if down else 0.0)]
	if t is TowTruck:
		return [not (t as TowTruck).levers.is_empty(), 1.0 + 0.2 * (t as TowTruck).cargo.size()]
	if t is EngineTruck:
		return [(t as EngineTruck).pump.engaged, 1.0]
	return [t.raised, 1.0]


## What has to be switched off before the hose goes in, or "".
static func running(t: Truck) -> String:
	if not doing(t)[0]:
		return ""
	if t is TrashTruck:
		return "Switch the packer's pump off first."
	if t is VacTruck:
		return "Turn the blower off and lower the tank first."
	if t is SweeperTruck:
		return "Turn the fan off and lower the hopper first."
	if t is PlowTruck:
		return "Lift the blade and stop the spreader first."
	if t is TowTruck:
		return "Let go of the lever first."
	return "Take the pump out of gear first." if t is EngineTruck else "Bring the bucket down first."


func _process(delta: float) -> void:
	_t -= delta
	if not nozzle.is_empty():
		_pump(delta)
	if _t > 0.0:
		return
	_t = TICK
	var live := on()
	if live != _live:
		_switch(live)
	if not live or game._moving or waiting:
		return
	fuel.setting = GameState.fuel
	if game.truck != truck or _key.get_slice(":", 1) != truck.kind:
		_take_over(game.truck)
	_watch()


func _switch(live: bool) -> void:
	_live = live
	if live:
		if not forced or levels.is_empty():
			_open()
	else:
		hang_up()
		if is_instance_valid(truck):
			truck.dry = false
			truck.fuel = 1.0
		if is_instance_valid(filler):
			filler.queue_free()
		truck = null
		_key = ""
	_uses = _uses.filter(func(u: Variant) -> bool: return is_instance_valid(u))
	for u in _uses:
		u.collision_layer = Usable.LAYER if live else 0


## Another vehicle: its own tank, and its own filler.
func _take_over(t: Truck) -> void:
	hang_up()
	_note()
	truck = t
	fuel.sort = sort_of(t, game.trade)
	_key = "%s:%s" % [fuel.sort, t.kind]
	fuel.unpack(levels.get(_key, {}))
	_at = t.global_position
	_said = 0
	if is_instance_valid(filler):
		filler.queue_free()
	var at := filler_at(t, fuel.sort)
	filler = Usable.make(t, at, Vector3(0.16, 0.30, 0.30), _filler_name, _filler_use, _filler_hint)
	filler.second = call_for_help
	filler.second_hint = func() -> String: return help_words() if needs_help() else ""
	filler.hold = 0.8
	filler.reach = 2.8
	var kit := {}
	Hardware.tube(kit, "blue" if fuel.takes() == "electric" else ("w_green" if fuel.takes() == "diesel" else "black"), [Vector3(-fuel.side() * 0.07, 0, 0), Vector3(fuel.side() * 0.012, 0, 0)], [0.052, 0.050], 14)
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.visibility_range_end = 25.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	filler.add_child(mi)
	_tell_truck()


## Twice a second: how far it went, and what that took.
func _watch() -> void:
	var at := truck.global_position
	var far := Vector2(at.x - _at.x, at.z - _at.z).length() if _at.is_finite() else 0.0
	_at = at
	var how := doing(truck)
	if far > JUMP:
		if _free:
			_free = false
		elif truck.dry:
			# Nobody gets anywhere on an empty tank, so somebody has been out with a few gallons.
			_pay(fuel.help("on the way"))
			GameState.toast.emit("You had fuel brought out before you set off: $%.0f." % fuel.receipts[-1].cost, "info")
		else:
			fuel.skipped(far * ROUND / MILE, how[1])
	elif truck.driver != null and not truck.dry:
		_free = _free and far < 0.5
		fuel.burn(far / MILE, TICK / 3600.0, how[0], how[1])
	elif how[0] and not truck.dry:
		fuel.burn(0.0, TICK / 3600.0, true, how[1])
	_tell_truck()
	_nudge()


func _tell_truck() -> void:
	truck.fuel = fuel.level
	var no := fuel.stopped() != ""
	if no == truck.dry:
		return
	truck.dry = no
	if no:
		if truck is TrashTruck:
			(truck as TrashTruck).packer.pto = false
		_play("die")


# ---------------------------------------------------------------- telling them

func _nudge() -> void:
	var n := 4 if fuel.stopped() != "" else fuel.state()
	if n < _said:
		_said = n
	if n == _said or truck.driver == null and n < 4:
		return
	_said = n
	var low := "The battery" if fuel.takes() == "electric" else "The tank"
	var text: String = ""
	match n:
		1: text = "%s is getting low: about %s left. %s" % [low, miles(), _where()]
		2: text = "%s is nearly empty: about %s left. %s" % [low, miles(), _where()]
		3, 4:
			if fuel.stopped() == "drain":
				text = "The engine has died. There's %s in the tank, and it runs on %s. Open Fuel on your phone to call for help." % [Fuel.NAMES["gas" if fuel.takes() == "diesel" else "diesel"], Fuel.NAMES[fuel.takes()]]
			else:
				text = "You're out of %s. Coast to the curb, then open Fuel on your phone and have some brought out." % ("charge" if fuel.takes() == "electric" else Fuel.NAMES[fuel.takes()])
	GameState.toast.emit(text, "info" if n == 1 else "warn")
	Phone.note("Reminder", text, game.signals.clock)
	game.devices.phone.buzz()


func miles() -> String:
	var m := fuel.range_()
	return "%d miles" % roundi(m) if m >= 1.5 else ("a mile" if m > 0.6 else "a few blocks")


func _where() -> String:
	var s := nearest()
	return "%s is %s away." % [s.d.name, Hud.distance(far(s))] if s else ""


func far(p: Premises.Place) -> float:
	return p.gap(game.where())


func nearest() -> Premises.Place:
	var out: Premises.Place = null
	for p: Premises.Place in game.main.premises.places:
		if p.d.plan == FuelStation.PLAN and (out == null or far(p) < far(out)):
			out = p
	return out


func home() -> Premises.Place:
	return game.crew.base() if game.crew else game.main.premises.find(Maps.at("signals"))


## The nearest station ringed on the map, with its price, and every other one as a dot.
func mark(m: StreetMap) -> void:
	if not _live:
		return
	var font := UI.display_font()
	var near := nearest()
	for p: Premises.Place in game.main.premises.places:
		if p.d.plan != FuelStation.PLAN:
			continue
		var at := m._to(p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0))
		m.draw_circle(at, 7.0, Color(0.1, 0.1, 0.12))
		m.draw_circle(at, 5.0, Color("e2a33c"))
		if p != near:
			continue
		m.draw_arc(at, 14.0, 0, TAU, 32, Color(0.1, 0.1, 0.12), 5.0, true)
		m.draw_arc(at, 14.0, 0, TAU, 32, Color("e2a33c"), 2.5, true)
		var text := "%s, $%.2f" % [p.d.name, price(p)]
		m.draw_string_outline(font, at + Vector2(18, -9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color.WHITE)
		m.draw_string(font, at + Vector2(18, -9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.1, 0.12))


## What the company card pays there for what this truck takes.
func price(p: Premises.Place, kind := "") -> float:
	return Fuel.price(kind if kind != "" else fuel.takes(), p.id) if p.d.plan == FuelStation.PLAN else 0.0


# ---------------------------------------------------------------- at the pump

func _fit(p: Premises.Place) -> void:
	_uses = _uses.filter(func(u: Variant) -> bool: return is_instance_valid(u))
	if p.d.plan == FuelStation.PLAN:
		FuelGuests.fit(p, game.main.traffic)
	for q: FuelStation.Pump in FuelStation.pumps(p):
		var right := q.out.cross(Vector3.UP)
		for i in q.kinds.size():
			var kind: String = q.kinds[i]
			# Gasoline hangs at the left as somebody faces the pump, diesel at the right, the plug on the pump's side.
			var x: float = 0.0 if q.kinds.size() == 1 else [0.38, -0.38, -0.60][i]
			var u := Usable.make(p.root, q.at + right * x - q.out * (0.37 if x == -0.60 else 0.02), Vector3(0.20, 0.55, 0.20), _nozzle_name.bind(q, kind), _nozzle_use.bind(q, kind), _nozzle_hint.bind(q, kind))
			u.second = fill_now.bind(q, kind)
			u.second_hint = func() -> String: return "Fill it up and skip the wait" if nozzle.is_empty() or nozzle.pump == q else ""
			u.hold = 0.5
			u.collision_layer = Usable.LAYER if _live else 0
			q.uses[kind] = u
			_uses.append(u)
		q.show = Label3D.new()
		q.show.font = UI.mono_font()
		q.show.font_size = 40
		q.show.pixel_size = 0.0011
		q.show.outline_size = 0
		q.show.modulate = Color(0.75, 1.0, 0.8)
		q.show.position = q.at + Vector3(0, 0.10, 0) + q.out * 0.004
		q.show.rotation.y = atan2(q.out.x, q.out.z)
		q.show.visibility_range_end = 9.0
		q.show.text = "FREE" if q.home else "READY"
		p.root.add_child(q.show)


static func _cap(kind: String) -> String:
	return "Charger" if kind == "electric" else Fuel.NAMES[kind].capitalize()


func _nozzle_name(q: FuelStation.Pump, kind: String) -> String:
	if q.home:
		return "%s, company %s" % [_cap(kind), "power" if kind == "electric" else "fuel"]
	return "%s, $%.2f a %s" % [_cap(kind), price(q.place, kind), "kilowatt hour" if kind == "electric" else "gallon"]


func _nozzle_hint(q: FuelStation.Pump, kind: String) -> String:
	if nozzle.is_empty():
		return "Take the plug" if kind == "electric" else "Take the nozzle"
	return "Hang it up" if nozzle.pump == q and nozzle.kind == kind else "Hang the other one up first"


func _nozzle_use(q: FuelStation.Pump, kind: String) -> void:
	if nozzle.is_empty():
		take(q, kind)
	elif nozzle.pump == q and nozzle.kind == kind:
		hang_up()
	else:
		GameState.toast.emit("Hang the other nozzle up first.", "info")


func take(q: FuelStation.Pump, kind: String) -> bool:
	var p := game.player
	if not _live or waiting:
		return false
	if p.hands.held != Hands.Held.NONE or not game.upkeep.eating.is_empty():
		GameState.toast.emit("Put down what you're carrying first.", "info")
		return false
	nozzle = {"pump": q, "kind": kind, "inn": false, "flow": false, "gal": 0.0, "each": price(q.place, kind)}
	_short = false
	(q.hung[kind] as Node3D).visible = false
	_hand = FuelHud.nozzle(kind)
	p.cam.add_child(_hand)
	_hose = MeshInstance3D.new()
	_hose.material_override = Hardware.mat("black")
	_hose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.place.root.add_child(_hose)
	_hose.global_transform = Transform3D.IDENTITY
	_drawn = Vector3.INF
	_play("clunk")
	if kind != fuel.takes() and GameState.help >= 1:
		GameState.toast.emit("That's %s. The label on your filler says %s." % [Fuel.NAMES[kind], Fuel.NAMES[fuel.takes()]], "info")
	return true


## Why the hose will not go in from this pump, or "".
func cannot(q: FuelStation.Pump, kind: String) -> String:
	if not is_instance_valid(filler) or not is_instance_valid(truck):
		return "Bring your truck to the pump first."
	var to := q.at - filler.global_position
	to.y = 0.0
	if Vector2(truck.global_position.x - q.at.x, truck.global_position.z - q.at.z).length() > 12.0:
		return "Bring your truck to the pump first."
	if to.dot(truck.global_basis.x * fuel.side()) <= 0.0:
		return "Your filler is on the other side. Turn around, or use the other side of the pumps."
	if to.dot(q.out) >= 0.0:
		return "That's the far side of the pump. Use the nozzles that face your truck."
	if to.length() > HOSE:
		return "The hose doesn't reach. Pull up closer to the pump."
	if truck.driver != null:
		return "Turn the engine off and get out first."
	var why := running(truck)
	if why != "":
		return why
	if not Fuel.fits(kind, fuel.takes()):
		return "That doesn't fit. Your %s takes %s." % [Fuel.TANKS[fuel.sort][0], Fuel.NAMES[fuel.takes()]]
	if fuel.level > 0.995:
		return "It's already %s." % ("charged" if kind == "electric" else "full")
	return ""


func _filler_name() -> String:
	if fuel.takes() == "electric":
		return "Charging port, %d%% charged" % roundi(fuel.level * 100.0)
	return "Fuel filler: %s only, %d%% full" % [Fuel.NAMES[fuel.takes()], roundi(fuel.level * 100.0)]


func _filler_hint() -> String:
	if nozzle.is_empty():
		return ""
	if not nozzle.inn:
		return "Plug it in" if nozzle.kind == "electric" else "Put the nozzle in"
	return "Take it out" if not nozzle.flow else "Stop and take it out"


func _filler_use() -> void:
	if nozzle.is_empty():
		return
	if nozzle.inn:
		_out()
	else:
		put_in()


func put_in() -> bool:
	var why := cannot(nozzle.pump, nozzle.kind)
	if why != "":
		GameState.toast.emit(why, "info")
		return false
	nozzle.inn = true
	nozzle.flow = true
	_drawn = Vector3.INF
	_hand.get_parent().remove_child(_hand)
	filler.add_child(_hand)
	_hand.transform = Transform3D(Basis(Vector3.UP, fuel.side() * PI / 2.0), Vector3(fuel.side() * 0.17, 0.02, 0.0))
	(_hand.get_node("Fingers") as Node3D).visible = false
	_play("clunk")
	_run.stream = FuelHud.flowing()
	if nozzle.kind != "electric":
		_run.play()
	return true


func _out() -> void:
	nozzle.inn = false
	nozzle.flow = false
	_drawn = Vector3.INF
	_run.stop()
	_hand.get_parent().remove_child(_hand)
	game.player.cam.add_child(_hand)
	_hand.transform = FuelHud.HELD
	(_hand.get_node("Fingers") as Node3D).visible = true
	_play("clunk")


## Every frame while a nozzle is out.
func _pump(delta: float) -> void:
	var q: FuelStation.Pump = nozzle.pump
	var p := game.player
	if not is_instance_valid(q.show) or not is_instance_valid(truck) or game._moving:
		hang_up()
		return
	if p.truck != null:
		hang_up()
		GameState.toast.emit("You hang the nozzle up before you drive off.", "info")
		return
	if not nozzle.inn and p.global_position.distance_to(q.at) > LEASH:
		hang_up()
		GameState.toast.emit("The hose only reaches so far. You hang it back up.", "info")
		return
	_string(q)
	if not nozzle.flow:
		return
	var want: float = Fuel.RATE[fuel.setting] * delta * (3.0 if nozzle.kind == "electric" else 1.0)
	var went := fuel.pour(nozzle.kind, want)
	nozzle.gal = float(nozzle.gal) + went
	q.show.text = counter()
	if went < want - 0.0001:
		nozzle.flow = false
		_run.stop()
		_play("click")
		GameState.toast.emit("Click. It's %s." % ("fully charged" if nozzle.kind == "electric" else "full. Hang the nozzle up"), "good")


## What another player sees of it: the nozzle, wherever it is, and its hose.
func scenery() -> Array:
	return [_hand, _hose].filter(func(n: Variant) -> bool: return is_instance_valid(n))


func counter() -> String:
	var gal: float = nozzle.gal
	return "%6.2f %s\n%s" % [gal, Fuel.unit(nozzle.kind), "   FREE" if nozzle.pump.home else "$%6.2f" % (gal * float(nozzle.each))]


## Back in its boot, and the card is charged for what has gone in.
func hang_up() -> void:
	if nozzle.is_empty():
		return
	var n := nozzle
	nozzle = {}
	_run.stop()
	_play("clunk")
	for x: Node in [_hand, _hose]:
		if is_instance_valid(x):
			x.queue_free()
	_hand = null
	_hose = null
	if is_instance_valid(n.pump.hung[n.kind]):
		n.pump.hung[n.kind].visible = true
	if is_instance_valid(n.pump.show):
		n.pump.show.text = "FREE" if n.pump.home else "READY"
	if float(n.gal) < 0.05:
		return
	_settle(n.pump, n.kind, n.gal)


func _settle(q: FuelStation.Pump, kind: String, gal: float) -> void:
	var r := fuel.paid(kind, gal, 0.0 if q.home else price(q.place, kind), q.place.d.name)
	_pay(r)
	GameState.toast.emit("%s. %s" % [r.what.capitalize() if kind == "electric" else r.what.left(1).to_upper() + r.what.substr(1), "It's the company's own, so there's nothing to pay." if q.home else "$%.2f on the company card." % r.cost], "good")
	if fuel.foul():
		GameState.toast.emit("That was %s, and this runs on %s. Don't start it: open Fuel on your phone and have the tank drained." % [Fuel.NAMES[kind], Fuel.NAMES[fuel.takes()]], "warn")
	_tell_truck()
	save()


## All of it at once, from the pump the truck stands at. The clock runs on by a few minutes instead.
func fill_now(q: FuelStation.Pump, kind: String) -> bool:
	if not nozzle.is_empty() and (nozzle.pump != q or nozzle.kind != kind):
		return false
	var why := cannot(q, kind)
	if why != "":
		GameState.toast.emit(why, "info")
		return false
	# What has gone in already is on the same receipt.
	var had := float(nozzle.get("gal", 0.0))
	if not nozzle.is_empty():
		nozzle.gal = 0.0
		hang_up()
	var gal := had + fuel.pour(kind, fuel.tank())
	_play("click")
	game.pass_time(minf(25.0, 2.0 + gal / (4.0 if kind == "electric" else 10.0)))
	_settle(q, kind, gal)
	return true


## The company's money, for the trade in hand.
func _pay(r: Dictionary) -> void:
	game.work.money -= r.cost
	if game.desk.today.has("money"):
		game.desk.today.money -= r.cost


# ---------------------------------------------------------------- help

func needs_help() -> bool:
	return _live and (fuel.stopped() != "" or fuel.foul() or fuel.state() >= 2)


## What it is and costs, for a button.
func help_words() -> String:
	var how := "drain" if fuel.stopped() == "drain" else ("early" if fuel.foul() else "empty")
	var each: float = Fuel.CALL[how] * Fuel.SHARE[fuel.setting] + Fuel.CANS * fuel.tank() * Fuel.price(fuel.takes()) * Fuel.SHARE[fuel.setting]
	return "%s, about $%d and %d minutes" % [{"empty": "Have a charge brought out" if fuel.takes() == "electric" else "Have fuel brought out", "drain": "Have the tank drained", "early": "Have the tank drained"}[how], roundi(each), roundi(Fuel.MINUTES[how])]


## Somebody comes out with a can or a pump. It takes a while and it is not cheap, and it always works.
func call_for_help() -> bool:
	if not needs_help() or waiting or game._moving:
		return false
	if absf(truck.speed) > 0.5:
		GameState.toast.emit("Stop somewhere safe first.", "info")
		return false
	if not game.player.perch.is_empty():
		GameState.toast.emit("Come down from the bucket first.", "info")
		return false
	hang_up()
	waiting = true
	if game.windows.busy():
		game.windows.close()
	game.windows.open_ = "wait"
	game.player.frozen = true
	var how := "drain" if fuel.stopped() == "drain" else ("early" if fuel.foul() else "empty")
	var long: float = Fuel.MINUTES[how]
	for i in 10:
		view.wait("Waiting for the fuel truck", roundi(long * (10 - i) / 10.0))
		game.pass_time(long / 10.0)
		# In a shared city the clock is everybody's, so it is waited out for a little instead.
		await get_tree().create_timer(0.02 if GameState.automated else (1.5 if Party.on else 0.4)).timeout
	view.wait("", 0)
	var r := fuel.help(game.main.map.name)
	_pay(r)
	game.player.frozen = false
	game.windows.close()
	waiting = false
	_said = 0
	_tell_truck()
	_play("clunk")
	GameState.toast.emit("%s: $%.0f. You're good to go, but fill up soon." % [r.what, r.cost], "good")
	save()
	return true


# ---------------------------------------------------------------- the day

## The next working day. Nobody starts it on an empty tank.
func morning() -> void:
	if not _live:
		return
	fuel.receipts = []
	_free = true
	_at = truck.global_position if is_instance_valid(truck) else Vector3.INF
	if fuel.level < Fuel.LOW[fuel.setting] * 0.5 or fuel.foul():
		fuel.level = maxf(fuel.level, 0.4)
		fuel.wrong = 0.0
		fuel.since = 0.0
	if is_instance_valid(truck):
		_tell_truck()
	save()


## What was bought, on the page that ends the day.
func day_done(v: VBoxContainer) -> void:
	if not _live:
		return
	var rows := []
	for r: Dictionary in fuel.receipts:
		rows.append(["Fuel" if rows.is_empty() else "", receipt(r)])
	if rows.is_empty():
		rows.append(["Fuel", "None bought. The %s is %d%% full" % ["battery" if fuel.takes() == "electric" else "tank", roundi(fuel.level * 100.0)]])
	game.windows._facts(v, rows)
	save()


static func receipt(r: Dictionary) -> String:
	return "%s, %s, %s" % [r.what, r.where, "free" if r.cost <= 0.0 else "$%.2f" % r.cost]


## Beside a pump that fits, for whoever skips the drive to a station: [where, which way it faces], or nothing.
## Not for a call there: the pumps are left free.
func bay(p: Premises.Place) -> Array:
	if game.crew and is_same(game.crew.active.get("place"), p):
		return []
	return room(p) if _live and p.d.plan == FuelStation.PLAN and is_instance_valid(game.truck) else []


## Where the truck has room beside one of the pumps there.
func room(p: Premises.Place) -> Array:
	var t := game.truck
	var sort := sort_of(t, game.trade)
	var kind: String = Fuel.TANKS[sort][1]
	var side: int = Fuel.TANKS[sort][6]
	var f := filler_at(t, sort)
	var b := BoxShape3D.new()
	b.size = Vector3(2.7, 1.5, (t as CityBus).half() * 2.0 + 0.4 if t is CityBus else (9.6 if t is EngineTruck or t is TrashTruck else 7.6))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [t.get_rid()]
	# The outer lanes first: there is more room to pull out of those.
	var list := FuelStation.pumps(p).filter(func(m: FuelStation.Pump) -> bool: return kind in m.kinds)
	for m: FuelStation.Pump in list:
		if FuelGuests.taken(m.at, 9.0):
			continue
		var h := Vector3.UP.cross(-m.out * side)
		var at := m.at + m.out * (absf(f.x) + 1.55) + h * f.z
		at.y = game.main.world.ground(at, p.d.origin[1], p.d.origin[1] + 3.0)
		q.transform = Transform3D(Basis.looking_at(h, Vector3.UP), at + Vector3(0, 1.3, 0))
		if game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return [at, h]
	return []


# ---------------------------------------------------------------- what is heard and drawn

func _play(what: String) -> void:
	_noise.stream = FuelHud.dying() if what == "die" else Sounds.small(what)
	_noise.play()


## The hose, from the top of the pump to the hand or the filler, hanging a little. Drawn anew only when an end has moved.
func _string(q: FuelStation.Pump) -> void:
	var b := _hand.global_transform * FuelHud.TAIL
	if b.distance_squared_to(_drawn) < 0.0004:
		return
	_drawn = b
	var a: Vector3 = q.from[nozzle.kind]
	var low := minf(a.y, b.y) - 0.35
	var mid := Vector3((a.x + b.x) / 2.0, maxf(q.at.y - 1.1, low), (a.z + b.z) / 2.0)
	_hose.mesh = FuelHud.hose(a, mid, b)
	if Party.on:
		_hose.set_meta("hose", [FuelHud.hangs(a, mid, b), Color(0.02, 0.02, 0.02), FuelHud.HOSE])
