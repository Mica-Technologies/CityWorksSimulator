class_name FireTrade
extends Node
## The life safety technician's work: the calls, what the hands do at each device, the marks, and the
## working days round it. It answers to the same names as Jobs and Career do for the signal trade, so the
## tablet and the job card can show either.

signal changed
signal finished(result: Dictionary)

const COMPANY := "Lanternfield Life Safety"
const FILE := "user://fire_career.json"
const LEVELS := ["Trainee", "Technician I", "Technician II", "Senior technician", "Life safety specialist"]
const STEPS := [0, 4, 10, 18, 30]
const NEAR := 7.5                   # metres from which a horn can be told from the next one

var game: Game
var open: Array[Dictionary] = []
var active := {}
var money := 2500.0
var done_count := 0
var stars_sum := 0
var minutes := 0.0
var practice := false
# The working days.
var now := Career.START
var standing := 60.0
var orders: Array = []
var on_call := false
var night := false
var today := {}
var week := {}
var record := []                    # what was done where: the newest first
var visits := {}                    # "place kind": the day of the last round of that kind there
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _call_t := 60.0
var _told := 0
var _base: Node3D                   # the empty base of a detector that is gone
var _breaker: Usable
var _six: Usable                    # breaker 6, exit and emergency lights
var _switch: Usable                 # the switch for the rooms' lights
var _cover: Usable
var _last := ""
var _pole: Node3D                   # the detector tester: a pole with a cup on its end
var _cup_mat: StandardMaterial3D
var _tip := Vector3.ZERO


func setup(g: Game) -> void:
	game = g
	_rng.randomize()
	game.main.premises.opened.connect(_opened)
	game.watch.received.connect(_received)
	game.watch.arrived.connect(func(_p: Premises.Place, burning: bool) -> void:
		if not active.is_empty() and not burning:
			deed("engine"))
	GameState.touched.connect(_touched)


func mine() -> bool:
	return game.trade == "fire"


func on() -> bool:
	return mine() and game.started and not practice


func level() -> int:
	var n := 0
	for i in STEPS.size():
		if done_count >= STEPS[i]:
			n = i
	return n


func place() -> Premises.Place:
	return active.get("place")


func wiring() -> FireWiring:
	return game.watch.wiring.get(active.place.id) if not active.is_empty() else null


## The job is planted and the building is up.
func set_up() -> bool:
	return not active.is_empty() and active.place.ready and active.has("fault")


func deed(what: String, info: Variant = null) -> void:
	if not active.is_empty():
		active.deeds.append([what, info])


func did(what: String) -> int:
	return active.deeds.filter(func(d: Array) -> bool: return d[0] == what).size()


# ---------------------------------------------------------------- between sessions

func begin(how: String) -> void:
	practice = how == "practice"
	open.clear()
	if how == "continue":
		restore()
	elif how == "new":
		money = 2500.0
		done_count = 0
		stars_sum = 0
		now = Career.START
		standing = 60.0
		orders = []
		on_call = false
		record = []
		visits = {}
		today = Career._blank()
		week = Career._blank()
	if today.is_empty():
		today = Career._blank()
	if week.is_empty():
		week = Career._blank()
	night = false
	_told = 0
	if not practice:
		game.signals.clock = minute() * 60.0
	fill()


func save() -> void:
	if GameState.automated and not GameState.args.has("saves") or practice:
		return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"money": money, "done": done_count, "stars": stars_sum, "stock": Kit.stock, "map": GameState.map_id,
		"shop": {"now": now, "standing": standing, "orders": orders, "on_call": on_call, "today": today, "week": week, "record": record, "visits": visits}}))


func restore() -> bool:
	if not FileAccess.file_exists(FILE):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not d is Dictionary:
		return false
	money = float(d.get("money", money))
	done_count = int(d.get("done", 0))
	stars_sum = int(d.get("stars", 0))
	for k: String in d.get("stock", {}):
		if Kit.stock.has(k):
			Kit.stock[k] = int(d.stock[k])
	var s: Dictionary = d.get("shop", {})
	now = float(s.get("now", Career.START))
	standing = float(s.get("standing", 60.0))
	orders = []
	for o: Dictionary in s.get("orders", []):
		if Kit.PARTS.has(o.type):
			orders.append({"type": o.type, "n": int(o.n), "due": float(o.due)})
	on_call = s.get("on_call", false)
	today = Career._blank().merged(s.get("today", {}), true)
	week = Career._blank().merged(s.get("week", {}), true)
	record = s.get("record", [])
	visits = s.get("visits", {})
	return true


# ---------------------------------------------------------------- finding work

func fill(_near := Vector3.ZERO, count := 3) -> void:
	var tries := 0
	while open.size() < count and tries < 60:
		tries += 1
		var ids := FireFaults.KINDS.keys().filter(func(k: String) -> bool: return FireFaults.KINDS[k][4] <= level() and k != _last and not places(k).is_empty() and not open.any(func(j: Dictionary) -> bool: return j.kind == k))
		if ids.is_empty():
			break
		open.append(make(ids[_rng.randi() % ids.size()]))
	if not practice and level() > 0:
		for p in game.main.premises.places:
			for k: String in EVERY:
				if open.size() < count + 2 and FireFaults.can(p, k) and days_to(p, k) < 1 and not open.any(func(j: Dictionary) -> bool: return j.kind == k and j.place == p) and not (active.get("kind", "") == k and active.place == p):
					open.append(inspection(p, k))
	changed.emit()


## The rounds the calendar asks for, and every how many days.
const EVERY := {"inspect": 365, "el_month": 30, "el_year": 365}


static func round_(kind: String) -> bool:
	return EVERY.has(kind)


## Days until a round is due. Each building came into the shop's care at a time of its own.
func days_to(p: Premises.Place, kind: String) -> int:
	var key := p.id + " " + kind
	var first: int = -(absi(hash(key)) % int(EVERY[kind] * 0.8)) - (0 if kind != "el_month" else 6)
	return ceili(EVERY[kind] - (day() - float(visits.get(key, first))))


## The buildings a kind of call can come from.
func places(kind: String) -> Array:
	return game.main.premises.places.filter(func(p: Premises.Place) -> bool: return FireFaults.can(p, kind))


func _where(kind: String) -> Premises.Place:
	var l := places(kind)
	if l.is_empty():
		return game.main.premises.places[0]
	if practice:
		var me := game.player.global_position
		l.sort_custom(func(a: Premises.Place, b: Premises.Place) -> bool: return a.gap(me) < b.gap(me))
		return l[0]
	return l[_rng.randi() % l.size()]


## The shop, or the first building in its care.
func home() -> Premises.Place:
	for p in game.main.premises.places:
		if p.d.plan == "life_shop":
			return p
	return game.main.premises.places[0]


func make(kind: String, p: Premises.Place = null) -> Dictionary:
	if round_(kind):
		return inspection(p, kind)
	var k: Array = FireFaults.KINDS[kind]
	return {"kind": kind, "place": p if p else _where(kind), "title": k[0], "text": k[1][_rng.randi() % k[1].size()], "limit": k[2], "pay": float(k[3]), "deeds": [], "info": {}, "tried": {}, "proved": {}}


func inspection(p: Premises.Place = null, kind := "inspect") -> Dictionary:
	var r: Array = ["Yearly inspection", "Our certificate runs out this month. The insurers want the whole fire alarm tested, and it in writing.", 75, 640.0, FireFaults.FOUND.keys()] if kind == "inspect" else EgressWork.ROUNDS[kind]
	var j := {"kind": kind, "place": p if p else _where(kind), "title": r[0], "text": r[1], "limit": r[2], "pay": r[3], "deeds": [], "info": {}, "tried": {}, "proved": {}}
	var flaws: Array = r[4].filter(func(k: String) -> bool: return not Egress.KINDS.has(k) or FireFaults.can(j.place, k))
	if FireFaults.big(j.place):
		j.text += " It is a big building, so three teams share it. Your part is a dozen of each."
	j.info.flaw = flaws[_rng.randi() % flaws.size()]
	return j


func take(j: Dictionary) -> void:
	if not active.is_empty():
		return
	open.erase(j)
	active = j
	minutes = 0.0
	Kit.spent = 0.0
	if j.place.ready:
		_plant()
	changed.emit()


## The building has been put up: what is wrong with it goes in, and the breaker gets its handle.
func _opened(p: Premises.Place) -> void:
	p.fire.egress.tested.connect(func(u: Egress.Unit, good: bool) -> void:
		if mine() and not active.is_empty() and active.place == p:
			EgressWork.finished(self, u, good))
	for q: Dictionary in p.map.get("props", []):
		if q.get("model", "") == "panelboard":
			_handles(p, q)
			break
	if not active.is_empty() and active.place == p:
		_plant()


## The breakers on the front of an electrical panel, and the switch for all the lights beside them.
func _handles(p: Premises.Place, q: Dictionary) -> void:
	var out: Vector3 = MapBuilder.FACES[q.face]
	var lo := Vector3(q.box[0], q.box[1], q.box[2])
	var hi := Vector3(q.box[3], q.box[4], q.box[5])
	var mid := (lo + hi) / 2.0 + out * (absf(out.x) * (hi.x - lo.x) + absf(out.z) * (hi.z - lo.z)) / 2.0 + out * 0.02
	var wide := Vector3(absf(out.x) * 0.10 + absf(out.z) * 0.8, 0.22, absf(out.z) * 0.10 + absf(out.x) * 0.8)
	var e := p.fire.egress
	var hands := func(says: String) -> Callable: return func() -> String: return says if mine() else ""
	mid.y = lo.y + 1.60
	_six = Usable.make(p.root, mid, wide, "Breaker 6, EXIT AND EMERGENCY LIGHTS", func() -> void:
		if mine():
			e.breaker = not e.breaker
			deed("six", e.breaker)
			e._run(0.0, 0.0)
			GameState.toast.emit("120 volts to every exit sign and emergency light." if e.breaker else "Every exit sign and emergency light runs on its battery.", "good" if e.breaker else "warn"), func() -> String: return "" if not mine() else ("Turn it off" if e.breaker else "It is off. Turn it on"))
	_six.second = func() -> void:
		if mine() and not e.breaker:
			game.pass_time(90.0)
			GameState.toast.emit("Ninety minutes later.", "info")
	_six.second_hint = func() -> String: return "Wait ninety minutes" if mine() and not e.breaker else ""
	_six.hold = 1.0
	mid.y = lo.y + 1.34
	_breaker = Usable.make(p.root, mid, wide, "Breaker 14, FIRE ALARM", func() -> void: _throw(p), func() -> String: return _breaker_says(p))
	mid.y = lo.y + 1.08
	_switch = Usable.make(p.root, mid, wide, "Lights, whole building", func() -> void:
		if mine():
			e.switch_lights(not e.lights)
			deed("lights", e.lights), func() -> String: return "" if not mine() else ("Turn them off" if e.lights else "Turn them on"))


## Where an exit sign was: a plate, two screws and a pair of capped wires.
func _hang_bracket(p: Premises.Place, u: Egress.Unit) -> void:
	_base = Node3D.new()
	p.root.add_child(_base)
	MapBuilder.orient(_base, u.pos, u.normal)
	var plate := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.11, 0.11, 0.004)
	plate.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.60, 0.61, 0.62)
	m.metallic = 0.8
	m.roughness = 0.45
	plate.material_override = m
	_base.add_child(plate)
	for i in 2:
		var wire := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = 0.004
		c.height = 0.13
		wire.mesh = c
		var wm := StandardMaterial3D.new()
		wm.albedo_color = [Color(0.05, 0.05, 0.06), Color(0.85, 0.85, 0.83)][i]
		wire.material_override = wm
		wire.position = Vector3(0.018 * (i * 2 - 1), -0.055, -0.022)
		wire.rotation = Vector3(-0.35, 0, 0.3 * (i * 2 - 1))
		_base.add_child(wire)
	Usable.make(_base, Vector3.ZERO, Vector3(0.34, 0.26, 0.16), "Bracket of an exit sign", func() -> void:
		if Kit.draw("exit_sign").is_empty():
			GameState.toast.emit("You need an exit sign from the van.", "warn")
			return
		p.fire.egress.hang(u)
		_base.queue_free()
		_base = null
		deed("fitted", "exit_sign")
		GameState.toast.emit("The new sign is up and lit. Press TEST.", "good"), func() -> String: return "Hang the new sign" if Kit.has("exit_sign") else "The sign is gone. It needs a new one from the van")


## The light meter: what falls on the surface in front of it.
func lux(a: Vector3, d: Vector3) -> String:
	for p in game.main.premises.places:
		if p.ready and p.gap(a) < 12.0:
			var q := PhysicsRayQueryParameters3D.create(a, a + d * 4.0, 1)
			var hit: Dictionary = p.root.get_world_3d().direct_space_state.intersect_ray(q)
			return EgressWork.measure(self, p.fire.egress, p, hit.position, hit.normal) if not hit.is_empty() else ""
	return ""


func _plant() -> void:
	var p: Premises.Place = active.place
	var kind: String = active.kind if not round_(active.kind) else active.info.flaw
	p.fire.held = true
	wiring().loaded = ""
	active.fault = FireFaults.plant(p, wiring(), kind, _rng)
	if kind == "pull_latched":
		game.watch.excuse(p)
	if kind == "device_missing":
		_hang_base(p, active.fault)
	if kind == "ex_missing":
		_hang_bracket(p, active.fault.unit)
	if kind == "ex_blocked":
		var u: Egress.Unit = active.fault.unit
		_cover = Usable.make(u.cover, Vector3.ZERO, Vector3(1.25, 0.36, 0.05), "A banner", func() -> void:
			u.cover.queue_free()
			u.cover = null
			deed("uncovered")
			GameState.toast.emit("The banner is down. The front desk will hang it somewhere else.", "good"), "Take it down. It hides an exit sign")
	active.was = p.system.troubles.size() + p.system.supervisories.size()


func _hang_base(p: Premises.Place, f: Dictionary) -> void:
	_base = Node3D.new()
	p.root.add_child(_base)
	_base.global_position = f.pos
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.032
	t.outer_radius = 0.052
	ring.mesh = t
	ring.scale.y = 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.85, 0.80)
	m.roughness = 0.6
	ring.material_override = m
	_base.add_child(ring)
	for i in 4:
		var wire := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0016
		c.bottom_radius = 0.0016
		c.height = 0.10
		wire.mesh = c
		var wm := StandardMaterial3D.new()
		wm.albedo_color = [Color(0.7, 0.05, 0.04), Color(0.06, 0.06, 0.07), Color(0.7, 0.05, 0.04), Color(0.06, 0.06, 0.07)][i]
		wire.material_override = wm
		wire.position = Vector3(0.012 * (i - 1.5), -0.045, 0.004 * (i % 2))
		wire.rotation = Vector3(0.25 * (i - 1.5), 0, 0.22 * (1.5 - i))
		_base.add_child(wire)
	Usable.make(_base, Vector3.ZERO, Vector3(0.24, 0.16, 0.24), "Detector base, empty", func() -> void: _refit(p, f), func() -> String: return "Fit the new detector" if Kit.has("smoke_detector") else "Four wires and no detector. It needs a new one from the van.")


func _refit(p: Premises.Place, f: Dictionary) -> void:
	if Kit.draw("smoke_detector").is_empty():
		GameState.toast.emit("You need a smoke detector from the van.", "warn")
		return
	p.builder.spawn_device(f.id, f.pos, f.normal, 0, p.system)
	_base.queue_free()
	_base = null
	deed("fitted", "smoke_detector")
	GameState.toast.emit("The new detector is on its base. The panel takes it in at the next reset.", "good")


# ---------------------------------------------------------------- what the hands do

func _breaker_says(p: Premises.Place) -> String:
	var w: FireWiring = game.watch.wiring.get(p.id)
	if w == null or not mine():
		return ""
	return "Breaker 14, FIRE ALARM, is off. Turn it on" if not w.breaker else "Breaker 14, FIRE ALARM, is on. Turn it off"


func _throw(p: Premises.Place) -> void:
	var w: FireWiring = game.watch.wiring.get(p.id)
	if w == null or not mine():
		return
	w.breaker = not w.breaker
	w.step()
	deed("breaker", w.breaker)
	GameState.toast.emit("The panel has its 120 volts again." if w.breaker else "The panel is on its batteries.", "good" if w.breaker else "warn")


## The words and the work for a device under the crosshair, by the tool in the hand.
func offer(c: Node, u: Usable) -> void:
	if not mine() or not c is Device:
		return
	var d := c as Device
	if d.egress and d.egress.of(d):
		EgressWork.offer(self, d.egress.of(d), d.egress, u)
		return
	if Kit.tool == "light":
		u.act = Callable()
		u.hint = ""
		return
	var part := FireKit.part_for(d)
	var held := part != "" and Kit.has(part)
	if Kit.tool == "keys":
		_tester(d, u)
		return
	if Kit.tool == "meter":
		if wired(d) != "":
			u.hint = "Circuit %s" % wired(d)
			u.act = Callable()
		return
	match d.kind():
		"detector":
			u.act = Callable()
			u.hint = "In alarm. It lets go when the panel is reset" if d.latched else ("Full of dust" if d.has_meta("dusty") and active.tried.has(d) else "{keys} takes the tester")
			if held:
				u.act = swap.bind(d)
				u.hint = "Change it for the new one"
			u.second = _clean.bind(d)
			u.second_hint = "Open it and blow it clean"
			u.hold = 2.0
		"hornstrobe", "speakerstrobe", "horn", "pull":
			if wired(d) == "":
				return
			if d.kind() != "pull":
				u.act = Callable()
				u.hint = ""
				if held:
					u.act = swap.bind(d)
					u.hint = "Change it for the new one"
			elif held and not d.latched:
				u.act = swap.bind(d)
				u.hint = "Change it for the new one"
			u.second = _behind.bind(d)
			u.second_hint = "Take it off the box and look at its wires"
			u.hold = 2.0
		"sprinkler":
			if d.fused and not d.flowing:
				u.act = _head.bind(d)
				u.hint = "Fit the new head" if held else "Its link has gone. It needs a new head from the van"
		"extinguisher", "cabinet":
			if not Hands.is_extinguisher_mount(d) or not LifeState.in_sim and not d.ext_present:
				return
			if LifeState.in_sim:
				return
			if d.ext_used() and active.get("tried", {}).has(d):
				u.act = _extinguisher.bind(d)
				u.hint = "Hang the full one" if held else "Empty, and its pin is out. Bring %s from the van" % FireKit.an(Kit.low(part))
			else:
				u.act = _look_at.bind(d)
				u.hint = "Checked. Look again" if active.get("tried", {}).has(d) else "Check the gauge, the pin and the seal"


## The name of a device's circuit, "" when it has none.
func wired(d: Device) -> String:
	var w := of(d)
	return w.of(d) if w else ""


func of(d: Device) -> FireWiring:
	for p in game.main.premises.places:
		if p.ready and p.root.is_ancestor_of(d):
			return game.watch.wiring.get(p.id)
	return null


func reading(c: Node) -> String:
	if not mine() or not c is Device:
		return ""
	if c.egress and c.egress.of(c):
		return c.egress.reading(c.egress.of(c))
	var w := of(c)
	return w.reading(c) if w else ""


## A pole with a cup on the end: canned smoke for a smoke detector, warm air for a heat detector.
func _tester(d: Device, u: Usable) -> void:
	u.act = Callable()
	if d.kind() != "detector":
		u.hint = "The tester is for detectors"
		return
	var warm := Catalogue.sensing(d.device_id) == "heat"
	if d.latched:
		u.hint = "In alarm. It lets go when the panel is reset"
	elif d._smoke_timer > 0.0:
		u.hint = "Warming it" if warm else "Smoke is going in"
	else:
		u.act = _try.bind(d)
		u.hint = "Put warm air on it" if warm else "Put smoke on it"


func _try(d: Device) -> void:
	_mark(d)
	var w := of(d)
	if d.system == null:
		deed("tried", d.device_id)
		GameState.toast.emit("Nothing. Its light stays dark." if not w.lifted.has(w.of(d)) else "Its circuit is lifted at the panel, so nothing comes of it.", "warn")
		return
	d.interact(game.player)


func _mark(d: Device) -> void:
	if not active.is_empty():
		active.tried[d] = true


func swap(d: Device) -> void:
	var part := FireKit.part_for(d)
	if Kit.draw(part).is_empty():
		return
	var w := of(d)
	Kit.take_out(part, {"dead": true} if w.dead.has(d) else ({"dusty": true} if d.has_meta("dusty") else {}))
	deed("changed", w.dead.has(d) or d.has_meta("dusty"))
	d.remove_meta("dusty")
	if not active.is_empty():
		active.proved.erase(d)
	w.mend(d)
	GameState.toast.emit("New %s fitted. Test it before you go." % Kit.low(part), "good")


func _clean(d: Device) -> void:
	_mark(d)
	if not d.has_meta("dusty"):
		deed("cleaned", false)
		GameState.toast.emit("The chamber was clean.", "info")
		return
	d.remove_meta("dusty")
	d.fire_sense(false)
	active.proved.erase(d)
	deed("cleaned", true)
	GameState.toast.emit("A cloud of plaster dust comes out. Test it, and it will be good for years.", "good")


## Off the wall, a look at the terminals, and back.
func _behind(d: Device) -> void:
	_mark(d)
	var w := of(d)
	deed("behind", d.device_id)
	if w.open.has(d):
		w.mend(d)
		GameState.toast.emit("One wire had come off its screw. It is back under it, tight.", "good")
	elif w.ground == d:
		if Kit.draw("wire_kit").is_empty():
			GameState.toast.emit("A wire is pinched under the box, down to the copper. You need a wire kit from the van.", "warn")
			return
		w.ground = null
		w.step()
		GameState.toast.emit("The pinched wire is cut back, joined and clear of the box.", "good")
	else:
		GameState.toast.emit("The wires are tight and nothing touches the box.", "info")


func _head(d: Device) -> void:
	if Kit.draw("sprinkler_head").is_empty():
		GameState.toast.emit("You need a sprinkler head from the van.", "warn")
		return
	d.interact(game.player)
	deed("fitted", "sprinkler_head")


func _look_at(d: Device) -> void:
	_mark(d)
	deed("checked", d.device_id)
	GameState.toast.emit("The needle is in the red and the pin is out: it has been used." if d.ext_used() else "Needle in the green, pin in, seal unbroken. You sign the tag.", "warn" if d.ext_used() else "good")


func _extinguisher(d: Device) -> void:
	var part := FireKit.part_for(d)
	if Kit.draw(part).is_empty():
		GameState.toast.emit("You need a %s from the van." % Kit.low(part), "warn")
		return
	d.recharge()
	Kit.take_out(part, {"empty": true})
	deed("fitted", part)
	GameState.toast.emit("A full one hangs there now, tag signed. The empty one goes back for refilling.", "good")


func _battery(d: Device) -> void:
	if Kit.draw("elight_battery").is_empty():
		GameState.toast.emit("You need an emergency light battery from the van.", "warn")
		return
	d.set_battery_low(false)
	d.get_tree().call_group("fire_world", "batteries_changed")
	Kit.take_out("elight_battery", {"worn": true})
	active.get("proved", {}).erase(d)
	deed("fitted", "elight_battery")
	GameState.toast.emit("New battery in. Press TEST once more.", "good")


func fit_batteries(w: FireWiring) -> String:
	if Kit.draw("panel_battery").is_empty():
		return "You need a pair of panel batteries from the van."
	Kit.take_out("panel_battery", {"worn": true} if w.worn else {})
	deed("changed", w.worn)
	w.worn = false
	w.loaded = ""
	w.step()
	return "New batteries in, dated today. Load-test them."


func _touched(c: Node) -> void:
	if active.is_empty() or not c is Device:
		return
	var d := c as Device
	_mark(d)
	if d.kind() == "valve" and d.valve_open:
		active.info.shut = true
	if d.kind() == "valve" and d.valve_open and not game.watch.on_test(active.place.id):
		deed("untold")


# ---------------------------------------------------------------- alarms

func _received(p: Premises.Place, on_test: bool) -> void:
	if active.is_empty() or active.place != p:
		return
	active.info.heard = true
	if not on_test:
		deed("false_alarm")


func tell_people(p: Premises.Place, yes: bool) -> void:
	p.fire.people_told = yes


## Finds out what has been proved to work: seen in alarm, heard, or tested.
func _look() -> void:
	var p: Premises.Place = active.place
	var s := p.system
	var me := game.player.global_position
	var loud := s.audible_active() and p.gap(me) < 5.0
	if loud and not active.info.get("rang", false):
		if not p.fire.people_told and p.fire.crowd and p.fire.crowd.counts().inside > 0 and active.kind != "pull_latched":
			deed("emptied")
	active.info.rang = loud
	for d: Device in p.builder.devices():
		match d.kind():
			"detector", "pull", "riser":
				if d.latched and s.in_alarm and d.system and not s.zone_option(d.zone_label(), "disabled"):
					active.proved[d] = true
			"valve":
				if not d.valve_open:
					active.info.shut = true
				elif active.info.get("shut", false):
					active.proved[d] = true
			"horn", "hornstrobe", "speaker", "speakerstrobe":
				if loud and Vector2(d.global_position.x - me.x, d.global_position.z - me.z).length() < NEAR:
					active.tried[d] = true
					if s.audible_for(d) and d.system:
						active.proved[d] = true
	if wiring().loaded == "good":
		active.proved.batteries = true


## The tester in the hand, with its cup over the detector that is pointed at.
func _hold(delta: float) -> void:
	var pl := game.player
	var show_ := Kit.tool == "keys" and pl.truck == null and pl.close_up == null and pl.cam.current and not game.windows.busy()
	if _pole == null:
		if not show_:
			return
		_pole = _make_pole()
		add_child(_pole)
	if show_ and not _pole.visible:
		_tip = Vector3.ZERO
	_pole.visible = show_
	if not show_:
		return
	var b := pl.cam.global_basis
	var eye := pl.cam.global_position
	var hand := eye + b.x * 0.34 - b.y * 0.42 - b.z * 0.42
	var want := hand - b.z * 0.75 + b.y * 0.55 + Vector3.UP * 0.1
	var smoke := false
	var d: Device = pl.target.info.get("of") as Device if pl.target and is_instance_valid(pl.target) else null
	if d and d.kind() == "detector":
		want = d.global_position - Vector3(0, 0.075, 0)
		smoke = d._smoke_timer > 0.0
	_tip = want if _tip == Vector3.ZERO else _tip.lerp(want, 1.0 - exp(-14.0 * delta))
	var way := _tip - hand
	var up := way.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var rod: Node3D = _pole.get_child(0)
	rod.global_transform = Transform3D(Basis(side, up * way.length(), side.cross(up)), hand + way * 0.5)
	(_pole.get_child(1) as Node3D).global_position = _tip
	_cup_mat.albedo_color.a = lerpf(_cup_mat.albedo_color.a, 0.92 if smoke else 0.34, 1.0 - exp(-3.0 * delta))


func _make_pole() -> Node3D:
	var n := Node3D.new()
	var rod := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.009
	c.bottom_radius = 0.013
	c.height = 1.0
	c.radial_segments = 14
	rod.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.60, 0.10)
	m.roughness = 0.45
	rod.material_override = m
	n.add_child(rod)
	var cup := MeshInstance3D.new()
	var q := CylinderMesh.new()
	q.top_radius = 0.082
	q.bottom_radius = 0.066
	q.height = 0.13
	q.cap_top = false
	q.radial_segments = 28
	cup.mesh = q
	_cup_mat = StandardMaterial3D.new()
	_cup_mat.albedo_color = Color(0.93, 0.95, 0.97, 0.34)
	_cup_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cup_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cup_mat.roughness = 0.2
	cup.material_override = _cup_mat
	n.add_child(cup)
	for i: MeshInstance3D in [rod, cup]:
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _process(delta: float) -> void:
	if not mine() or not game.started or game._moving:
		return
	_hold(delta)
	if not practice:
		_day(delta / 60.0)
	if active.is_empty():
		_call_t -= delta
		if _call_t < 0.0:
			_call_t = _rng.randf_range(180.0, 420.0)
			if open.size() < 4:
				var n := open.size()
				fill(Vector3.ZERO, n + 1)
				if open.size() > n:
					GameState.toast.emit("New call: %s at %s." % [open[-1].title.to_lower(), open[-1].place.d.address], "info")
		return
	minutes += delta / 60.0
	_t -= delta
	if _t > 0.0 or not set_up():
		return
	_t = 0.15
	_look()
	EgressWork.step(self, active.place.fire.egress)
	if active.kind == "detector_dusty":
		_dust(0.15)


## Dust drifts in a dirty chamber until it looks like smoke.
func _dust(dt: float) -> void:
	var d: Device = active.fault.dev
	if not is_instance_valid(d) or not d.has_meta("dusty") or d.latched or d.system == null or active.place.gap(game.player.global_position) > 30.0:
		return
	var t: float = d.get_meta("dusty") + dt
	d.set_meta("dusty", t)
	if t > 150.0:
		d.set_meta("dusty", 0.0)
		d.fire_sense(true)
		d.fire_sense(false)


# ---------------------------------------------------------------- the end of a job

func normal(p: Premises.Place) -> bool:
	return p.ready and not p.system.in_alarm and not p.system.has_off_normal() and game.watch.wiring[p.id].lifted.is_empty()


func proved(d: Variant) -> bool:
	return active.proved.has(d)


## The device that has to be seen to work after the repair: [words, done], or nothing.
func _test() -> Array:
	var p: Premises.Place = active.place
	var f: Dictionary = active.fault
	var d: Variant = f.get("dev")
	match active.kind:
		"batteries", "ac_power": return ["Batteries load-tested at the panel", proved("batteries")]
		"zone_disabled": return ["A detector in that zone tested", FireFaults.smokes(p).any(func(q: Device) -> bool: return q.zone_label() == f.zone and proved(q))]
		"device_missing":
			var n := FireFaults.there(p, f)
			return ["The new detector tested", n != null and proved(n)]
		"detector_dusty": return ["That detector tested with smoke", proved(d)]
		"nac_dead", "nac_open": return ["Heard it sound in an alarm", proved(d)]
		"valve_closed", "head_fused": return ["Waterflow tested at the riser", FireFaults.of_kind(p, ["riser"]).any(proved)]
		"ground": return ["That circuit tested in an alarm", proved(d)]
	return []


## A big building is shared out between teams. What falls to this one: the `n` nearest to the thing that is
## wrong, or to the panel.
func share(list: Array, n: int) -> Array:
	if list.size() <= n:
		return list
	if not active.has("middle"):
		var f: Variant = active.fault.get("dev")
		var panel := FireFaults.of_kind(active.place, ["panel"])
		active.middle = (f as Device).global_position if is_instance_valid(f) else (panel[0].global_position if not panel.is_empty() else active.place.door())
	var far := func(x: Variant) -> float:
		var at: Vector3 = x.pos if x is Egress.Unit else x.global_position
		return Vector3(at.x - active.middle.x, (at.y - active.middle.y) * 6.0, at.z - active.middle.z).length_squared()
	var all := list.duplicate()
	all.sort_custom(func(a: Variant, b: Variant) -> bool: return far.call(a) < far.call(b))
	return all.slice(0, n)


## The team's share of what a yearly inspection looks at.
func round_list(what: String) -> Array:
	var p: Premises.Place = active.place
	match what:
		"detector": return share(FireFaults.of_kind(p, ["detector"]), 12)
		"pull": return share(FireFaults.of_kind(p, ["pull"]), 4)
		"horn": return share(FireFaults.sounders(p), 12)
		"hand": return share(FireFaults.mounts(p), 6)
	return []


func _count(list: Array, in_: Dictionary) -> int:
	return list.filter(func(d: Device) -> bool: return in_.has(d)).size()


## What still has to be true before the report can be filed: [text, done], and a third when it may be left.
func checks() -> Array:
	if active.is_empty():
		return []
	if not set_up():
		return [["Get to %s" % active.place.d.address, false]]
	var p: Premises.Place = active.place
	var w := wiring()
	var list := []
	if active.kind in EgressWork.ROUNDS:
		list = EgressWork.rows(self, p.fire.egress)
	elif active.kind == "inspect":
		var det := round_list("detector")
		var pull := round_list("pull")
		var horn := round_list("horn")
		var hand := round_list("hand")
		var water := FireFaults.of_kind(p, ["riser", "valve"])
		list.append(["Detectors tested, %d of %d" % [_count(det, active.tried), det.size()], _count(det, active.tried) >= det.size(), true])
		list.append(["Pull stations tested, %d of %d" % [_count(pull, active.proved), pull.size()], _count(pull, active.proved) >= pull.size(), true])
		list.append(["Horns and strobes looked at in alarm, %d of %d" % [_count(horn, active.tried), horn.size()], _count(horn, active.tried) >= horn.size(), true])
		list.append(["Extinguishers checked, %d of %d" % [_count(hand, active.tried), hand.size()], _count(hand, active.tried) >= hand.size(), true])
		list.append(["Waterflow and valve switch tested", _count(water, active.proved) >= water.size(), true])
		list.append(["Panel batteries load-tested", w.loaded != "" or proved("batteries"), true])
	else:
		list.append(["The fault is put right", FireFaults.fixed(p, w, active.fault)])
		if Egress.KINDS.has(active.kind):
			list.append_array(EgressWork.rows(self, p.fire.egress))
		var t := _test()
		if not t.is_empty():
			list.append(t)
		list.append(["Log book signed at the panel", active.info.get("signed", false), true])
	list.append(["Panel normal, breakers and lights on, in service", p.fire.egress.breaker and p.fire.egress.lights and wiring().breaker and normal(p) and not game.watch.on_test(p.id) and FireFaults.of_kind(p, ["riser"]).all(func(d: Device) -> bool: return not d.test_valve_open)])
	return list


func ready_to_close() -> bool:
	var l := checks()
	# An inspection may leave things out, and pays for it. One that has hardly begun is not a report.
	if round_(active.get("kind", "")) and l.filter(func(x: Array) -> bool: return x[1]).size() <= l.size() / 2:
		return false
	return set_up() and l.all(func(x: Array) -> bool: return x[1] or x.size() > 2)


## Four causes to choose from, with the true one among them.
func choices() -> Array:
	if active.kind == "inspect":
		return FireFaults.FOUND.keys()
	if active.kind == "el_year":
		return ["none", "el_90", "elight_battery", "el_lamp", "el_charger"]
	if active.kind == "el_month":
		return EgressWork.ROUNDS.el_month[4]
	var out := [active.kind]
	var rest := FireFaults.CAUSES.keys().filter(func(k: String) -> bool: return k != active.kind)
	while out.size() < 4:
		var k: String = rest[_rng.randi() % rest.size()]
		if k not in out:
			out.append(k)
	out.sort()
	return out


static func cause(k: String) -> String:
	return FireFaults.FOUND[k] if FireFaults.FOUND.has(k) and not FireFaults.CAUSES.has(k) else FireFaults.CAUSES[k]


## Marks out of a hundred, and why.
func close(said: String) -> Dictionary:
	var notes := []
	var p: Premises.Place = active.place
	var fixed := FireFaults.fixed(p, wiring(), active.fault)
	# How the building was treated.
	var care := 35
	if did("engine") > 0:
		care -= 28
		notes.append([-28, "A fire engine came for nothing"])
	elif did("false_alarm") > 0:
		care -= 18
		notes.append([-18, "Set off an alarm without telling the monitoring station"])
	if did("emptied") > 0:
		care -= 8
		notes.append([-8, "Everybody walked out: nobody had told them it was a test"])
	if did("untold") > 0:
		care -= 6
		notes.append([-6, "Shut the sprinkler valve without a word to anyone"])
	care = maxi(0, care)
	var total := care
	var most := 5
	if care < 18:
		most = 2
	if round_(active.kind):
		var worth: Array = {"inspect": [9, 5, 6, 5, 5, 5], "el_month": [22, 13], "el_year": [13, 13, 9]}[active.kind]
		var l := checks()
		for i in worth.size():
			if l[i][1]:
				total += worth[i]
			else:
				notes.append([-worth[i], "Not done: %s" % str(l[i][0]).to_lower()])
		var flaw: String = active.info.flaw
		if said == flaw and fixed:
			total += 15
			notes.append([15, "Found it: %s" % cause(flaw).to_lower() if flaw != "none" else "A sound system, and you said so"])
		elif said == flaw:
			total += 6
			notes.append([6, "Found, but not put right: %s" % cause(flaw).to_lower()])
		elif fixed:
			total += 7
			notes.append([7, "All is right, but the report should say: %s" % cause(flaw).to_lower()])
		else:
			most = mini(most, 3)
			notes.append([-15, "Missed: %s" % cause(flaw).to_lower()])
	else:
		var right := 20
		if did("panel") == 0 and not Egress.KINDS.has(active.kind):
			right -= 8
			notes.append([-8, "Never looked at the panel"])
		var waste: int = active.deeds.filter(func(d: Array) -> bool: return d[0] == "changed" and not d[1]).size()
		if waste > 0:
			right -= mini(9, waste * 3)
			notes.append([-mini(9, waste * 3), "%d good part%s changed without need" % [waste, "" if waste == 1 else "s"]])
		total += right
		if said == active.kind:
			total += 20
			notes.append([20, "Named the true cause: %s" % cause(said).to_lower()])
		else:
			notes.append([0, "The true cause was: %s" % cause(active.kind).to_lower()])
		if active.info.get("signed", false):
			total += 10
		else:
			notes.append([-10, "The log book at the panel was not signed"])
	var time := maxi(0, 15 - int(maxf(0.0, minutes / active.limit - 1.0) * 20.0))
	if time < 15:
		notes.append([time - 15, "Took %d minutes; the target was %d" % [int(minutes), active.limit]])
	total += time
	var stars := mini(most, 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1))))
	var bill := 450.0 if did("engine") > 0 else 0.0
	if bill > 0.0:
		notes.append([0, "The fire department's bill for a false alarm, $%d, comes to the shop" % int(bill)])
	var pay: float = active.pay * [0.5, 0.75, 0.9, 1.0, 1.1][stars - 1]
	var r := {"kind": active.kind, "fixed": fixed, "title": active.title, "place": p, "total": total, "stars": stars, "notes": notes, "pay": pay, "parts": Kit.spent, "bill": bill, "minutes": minutes, "was": level(), "said": said}
	if not practice:
		money += pay - Kit.spent - bill
		done_count += 1
		stars_sum += stars
		today.money += pay - Kit.spent - bill
		if round_(active.kind):
			today.inspections += 1
			visits[p.id + " " + active.kind] = day()
			today.found += int(active.info.flaw != "none" and said == active.info.flaw)
		else:
			today.calls += 1
			today.stars += stars
		standing = clampf(standing + (stars - 2.5) * 1.2, 0.0, 100.0)
		record.push_front("%s, week %d. %s. %s." % [weekday(), day() / 7 + 1, active.title, cause(said)])
		record.resize(mini(record.size(), 30))
	r.level = level()
	_last = active.kind
	_put_away(p)
	save()
	finished.emit(r)
	changed.emit()
	return r


func _put_away(p: Premises.Place) -> void:
	if p.ready:
		FireFaults.heal(p, game.watch.wiring[p.id])
		if active.has("fault") and active.kind == "device_missing" and FireFaults.there(p, active.fault) == null:
			p.builder.spawn_device(active.fault.id, active.fault.pos, active.fault.normal, 0, p.system)
		p.fire.held = false
		p.fire.people_told = false
	if is_instance_valid(_base):
		_base.queue_free()
	active = {}


func give_up() -> void:
	if active.is_empty():
		return
	var p: Premises.Place = active.place
	_put_away(p)
	if not practice:
		money -= 150.0
		standing = clampf(standing - 3.0, 0.0, 100.0)
	changed.emit()


# ---------------------------------------------------------------- the working days

func day() -> int:
	return int(now / 1440.0)


func minute() -> float:
	return fposmod(now, 1440.0)


func weekday() -> String:
	return Career.DAYS[day() % 7]


func _day(m: float) -> void:
	var was := minute()
	now += m
	if not night:
		var late := m if was >= Career.END or was < Career.START - 30.0 else maxf(0.0, was + m - Career.END)
		today.over += late
		money -= late * Career.OVERTIME
	for o: Dictionary in orders.duplicate():
		if o.due <= now:
			orders.erase(o)
			Kit.stock[o.type] = Kit.stock.get(o.type, 0) + o.n
			GameState.toast.emit("Delivered to the van: %d x %s." % [o.n, Kit.low(o.type)], "good")
			changed.emit()
	if not night and _told < 1 and minute() >= Career.END:
		_told = 1
		GameState.toast.emit("End of the shift. Clock out from the tablet when you are done.", "info")


func pass_(m: float) -> void:
	if not active.is_empty():
		minutes += m * 0.5
	if on():
		_day(m)


func shift_over() -> bool:
	return night or minute() >= Career.END or minute() < Career.START - 30.0


func can_leave() -> String:
	return "" if active.is_empty() else "Finish the call in hand first."


func order(type: String, rush: bool) -> void:
	orders.append({"type": type, "n": maxi(1, Kit.PARTS[type][2]), "due": now + 90.0 if rush else (day() + (3 if day() % 7 == 4 else 1)) * 1440.0 + Career.START})
	if rush:
		money -= Career.RUSH
	changed.emit()


func coming(type: String) -> Dictionary:
	for o: Dictionary in orders:
		if o.type == type:
			return o
	return {}


func when(at: float) -> String:
	var d := int(at / 1440.0) - day()
	return ("today " if d <= 0 else ("tomorrow " if d == 1 else Career.DAYS[int(at / 1440.0) % 7] + " ")) + Hud.clock(fposmod(at, 1440.0) * 60.0)


func clock_out() -> Dictionary:
	var r := today.duplicate()
	r.day = weekday()
	r.on_call = on_call
	r.open = open.size()
	standing = clampf(standing - maxf(0.0, open.size() - 2) * 0.8, 0.0, 100.0)
	for k: String in today:
		week[k] += today[k]
	r.standing = standing
	if day() % 7 == 4:
		var grant := roundf((900.0 + standing * 22.0) / 50.0) * 50.0
		r.week = week.duplicate()
		r.week.grant = grant
		money += grant
		week = Career._blank()
	today = Career._blank()
	return r


## The telephone at night: an alarm that will not stop.
func sleep() -> Dictionary:
	if not on_call or _rng.randf() > 0.6:
		return {}
	var j := make(["pull_latched", "head_fused", "detector_dusty", "el_breaker"][_rng.randi() % 3])
	j.at = (day() + 1) * 1440.0 + _rng.randf_range(60.0, 285.0)
	return j


func answer(j: Dictionary) -> void:
	night = true
	on_call = false
	_to(j.at)
	j.pay *= 1.5
	take(j)


func leave(j: Dictionary) -> void:
	standing = clampf(standing - 6.0, 0.0, 100.0)
	open.push_front(j)


func morning() -> void:
	var d := day()
	if minute() > Career.START - 1.0:
		d += 1
	while d % 7 > 4:
		d += 1
	night = false
	_to(d * 1440.0 + Career.START)
	_told = 0
	on_call = level() > 0 and _rng.randf() < 0.4
	fill()
	_day(0.0)
	save()
	changed.emit()


func _to(at: float) -> void:
	now = at
	game.signals.clock = minute() * 60.0
	for s in game.signals.awake:
		s.ctl.clock = game.signals.clock
