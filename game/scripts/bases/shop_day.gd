class_name ShopDay
extends Node
## The signal technician's day at the shop. It starts at the desk, with the truck in its bay, the keys on their board
## and what the shop has on its shelves; it ends when the truck is back in. Practice, lessons and tests start at a
## signal and know nothing of this.

const CREDIT := 0.25                # of a new one's price, for a bad part that goes back to its maker

var game: Game
var from_shop := false              # working days start and end here
var shelf := {}                     # what the shop has, besides what is on the truck
var signed := false                 # the truck's keys are in the pocket
var _rack: Node3D
var _t := 0.0


func setup(g: Game) -> void:
	game = g
	from_shop = not GameState.automated
	game.main.premises.opened.connect(_fit)
	game.truck.why_not = no_keys


func place() -> Premises.Place:
	return game.main.premises.find(Maps.at("signals"))


## A working day of the signal trade, run from the shop.
func on() -> bool:
	return from_shop and game.crew == null and game.career.on()


func here(p: Vector3) -> bool:
	var s := place()
	return s != null and s.gap(p) < 2.0


func at_shop() -> bool:
	return here(game.where())


func truck_in() -> bool:
	return here(game.truck.global_position)


## At the desk's computer, or where a test without one would be.
func at_desk() -> bool:
	return on() and at_shop() and (game.devices.pc != null or not game.devices.on())


func no_keys() -> String:
	return "The truck keys are on the board, by the door to the office." if on() and not signed and truck_in() else ""


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if on() and not signed and not game._moving and not truck_in():
		signed = true


# ---------------------------------------------------------------- the start and the end of the day

## Where the truck stands: the first bay or the last, whichever is free. Empty: neither.
func berth(p: Premises.Place) -> Array:
	return bay(p, game.get_world_3d().direct_space_state, [game.truck.get_rid(), game.player.get_rid()])


static func bay(p: Premises.Place, space: PhysicsDirectSpaceState3D, but: Array[RID]) -> Array:
	var bays: Array = p.map.base.bays
	var b := BoxShape3D.new()
	b.size = Vector3(2.5, 1.5, 7.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = but
	for i: int in [0, bays.size() - 1]:
		var at := p.at(bays[i][0], 0.0, bays[i][1])
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.3, 0))
		if not Party.taken(at, Vector3(0, 0, 1)) and space.intersect_shape(q, 1).is_empty():
			return [at, Vector3(0, 0, 1)]
	return []


## The morning: by the desk, with the computer in view.
func start() -> void:
	signed = false
	await game.visit(place(), false)
	_stand(Vector3(10.7, 0.05, 33.3), Vector3(13.2, 1.0, 32.4))
	game.windows._tab = "Today"


## Back from the street without the drive: beside the truck in its bay.
func come_back() -> void:
	game.windows.close()
	var rode := game.bikes.by_bike()
	await game.visit(place(), true)
	var p := place()
	var at := game.truck.global_position - p.at(0, 0, 0)
	if not rode and at.z > 24.0 and at.z < 36.0:
		_stand(Vector3(at.x + (2.1 if at.x < 24.0 else -2.1), 0.05, 28.6), Vector3(16.0, 1.4, 26.4))
	game.windows._tab = "Today"


func _stand(at: Vector3, look: Vector3) -> void:
	var p := place()
	game.player.global_position = p.at(at.x, at.y, at.z)
	game.player.velocity = Vector3.ZERO
	var to := p.at(look.x, look.y, look.z) - game.player.global_position - Vector3(0, Player.EYE, 0)
	game.player.face(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))


func greet() -> void:
	GameState.toast.emit(("Good morning. " if game.career.minute() < 720.0 else "Welcome back. ") + "Today's calls are on the computer at your desk.", "info")


## Where the board with the truck's keys hangs.
func keys_at() -> Vector3:
	var k := ShopSignals.KEYS
	return place().at(k.x + 0.03, k.y, k.z)


func take_keys() -> void:
	signed = not signed
	GameState.toast.emit("You have the keys to Truck 1." if signed else "The keys are back on the board.", "good" if signed else "info")


## The other one of the city's two trucks: the pickup for a day on the ground, or the bucket truck.
func swap() -> void:
	var up := game.truck.kind == "crew"
	if up:
		game.truck.be_bucket()
	else:
		game.truck.be_pickup()
	signed = true
	GameState.toast.emit("You have the bucket truck. The parts are on board." if up else "You have the pickup. The parts are under its cap. It has no bucket, so nothing high up today.", "good")


# ---------------------------------------------------------------- the shelves

## A new shop has one truckload in reserve.
func fresh() -> void:
	shelf = {}
	for k: String in Game.signal_parts:
		shelf[k] = int(Game.signal_parts[k][2])


func pack() -> Dictionary:
	return shelf.duplicate()


func unpack(d: Dictionary) -> void:
	fresh()
	for k: String in d:
		if shelf.has(k):
			shelf[k] = int(d[k])


func have(k: String) -> int:
	return int(shelf.get(k, 0)) if on() else 0


## An order has come. In a day that starts at the shop it is put on the shelf, except what a courier brings.
func deliver(k: String, n: int, rush: bool) -> void:
	if on() and not rush:
		shelf[k] = int(shelf.get(k, 0)) + n
		GameState.toast.emit("Delivered to the shop: %d x %s." % [n, Kit.low(k)], "good")
		return
	Kit.stock[k] = Kit.stock.get(k, 0) + n
	GameState.toast.emit("Delivered to the truck: %d x %s." % [n, Kit.low(k)], "good")


func short(k: String) -> int:
	return maxi(0, int(Kit.PARTS[k][2]) - int(Kit.stock.get(k, 0)))


## Carries what the truck is short of out to it. Returns how many things went.
func load_truck(k := "") -> int:
	if not on() or not truck_in():
		return 0
	var n := 0
	for q: String in Kit.stock if k == "" else [k]:
		var m := mini(short(q), have(q))
		shelf[q] = have(q) - m
		Kit.stock[q] += m
		n += m
	if n > 0:
		game.jobs.save()
	return n


## A part in the hands goes where it belongs: new and good ones on the shelf, bad ones back to the maker.
func hand_in(i: int) -> void:
	var item: Dictionary = Kit.carried[i]
	var good: bool = item.new or item.get("tested", false)
	if good:
		shelf[item.type] = have(item.type) + 1
		GameState.toast.emit("Back on the shelf.", "good")
	elif item.has("tested"):
		var back := roundf(Kit.PARTS[item.type][1] * CREDIT)
		game.jobs.money += back
		game.career.today.money += back
		GameState.toast.emit("Sent back to the maker for repair. Credit: $%s." % Hud.money(back), "good")
	else:
		return
	Kit.carried.remove_at(i)
	Kit.chosen = clampi(Kit.chosen, 0, maxi(0, Kit.carried.size() - 1))
	game.jobs.save()


# ---------------------------------------------------------------- what can be used here

func _fit(p: Premises.Place) -> void:
	if p.id != Maps.at("signals") or not p.map.has("base"):
		return
	_rack = Node3D.new()
	_rack.name = "ShopDay"
	p.root.add_child(_rack)
	var k := ShopSignals.KEYS
	Usable.make(_rack, p.at(k.x + 0.03, k.y, k.z), Vector3(0.08, 0.42, 0.54), func() -> String: return "Truck keys" if not signed else "Hook for Truck 1", func() -> void:
		if on():
			take_keys(), func() -> String: return "" if not on() else ("Take the keys to Truck 1" if not signed else "Hang the keys up"))
	var hooks: Usable = _rack.get_child(0)
	hooks.second = func() -> void:
		if on() and truck_in():
			swap()
	hooks.second_hint = func() -> String: return "" if not on() or not truck_in() else ("Take the pickup today" if game.truck.kind != "crew" else "Take the bucket truck today")
	for at: Array in [[Vector3(13.8, 1.1, 21.44), Vector3(3.9, 1.7, 0.08)], [Vector3(12.16, 1.1, 22.7), Vector3(0.08, 1.8, 2.0)]]:
		Usable.make(_rack, p.at(at[0].x, at[0].y, at[0].z), at[1], "Shop shelves", func() -> void:
			if on():
				game.windows.show_("shelf"), func() -> String: return "Get parts for the truck" if on() else "")


# ---------------------------------------------------------------- pages

## The first page on the desk's computer: what the day holds, and what to do before driving off.
func today(w: Windows, v: VBoxContainer) -> void:
	var c := game.career
	var b := w._scroll(v)
	b.add_child(UI.label("%s at the shop" % c.weekday(), 24, UI.TEXT, true))
	var need: Array = Kit.stock.keys().filter(func(k: String) -> bool: return short(k) > 0 and have(k) > 0)
	b.add_child(UI.check("Truck loaded" if need.is_empty() else "Load the truck: %d kinds of part are low, and the parts room has them" % need.size(), need.is_empty()))
	b.add_child(UI.check("Truck keys taken" if signed else "Take the truck keys from the board, by the shop door", signed))
	b.add_child(UI.label("Calls", 20, UI.TEXT, true))
	if not game.jobs.active.is_empty():
		b.add_child(w._words("You're on a call: %s, %s." % [game.jobs.active.title.to_lower(), game.jobs.active.site.d.name], 17, UI.AMBER))
	elif game.jobs.open.is_empty():
		b.add_child(w._words("No calls are waiting.", 17, UI.MUTED))
	for j: Dictionary in game.jobs.open:
		_row(w, b, "%s, %s" % [j.title, j.site.d.name], "%s away, $%s" % [Hud.distance(w._far(j.site)), Hud.money(j.pay)], "Take it", func() -> void: game.jobs.take(j))
	b.add_child(UI.label("Inspections due", 20, UI.TEXT, true))
	var late := c.overdue()
	if late.is_empty():
		b.add_child(w._words("None today.", 17, UI.MUTED))
	for s: SignalSite in late.slice(0, 5):
		_row(w, b, s.d.name, "%d days since the last" % roundi(c.wear(s) * Career.EVERY), "Inspect", func() -> void: game.jobs.take(c.inspection(s)), game.jobs._busy(s))
	if late.size() > 5:
		b.add_child(w._words("%d more are on the Office page." % (late.size() - 5), 17, UI.MUTED))
	b.add_child(UI.label("On order", 20, UI.TEXT, true))
	if c.orders.is_empty():
		b.add_child(w._words("Nothing. Order parts on the Parts page.", 17, UI.MUTED))
	for o: Dictionary in c.orders:
		b.add_child(w._words("%d x %s, %s" % [o.n, Kit.low(o.type), c.when(o.due)], 17, UI.MUTED))


func _row(w: Windows, b: VBoxContainer, name_: String, more: String, does: String, act: Callable, off := false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(w._words(name_, 18))
	row.add_child(UI.label(more, 17, UI.MUTED))
	if game.jobs.active.is_empty():
		var go := w._button(does, func() -> void:
			act.call()
			w._tab = "Jobs"
			w.show_("tablet"))
		go.disabled = off
		row.add_child(go)
	b.add_child(row)


## The parts room: what is on the shelves against what the truck has, and what is in the hands.
func shelves(w: Windows) -> void:
	var v := w._panel("Parts room", 1080, 760)
	var here_ := truck_in()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	top.add_child(w._words("Fill up the truck before you leave. What you use on a call comes off the truck." if here_ else "The truck isn't at the shop. Bring it back to load it.", 17, UI.MUTED))
	var all := w._button("Load everything it needs", func() -> void:
		var n := load_truck()
		GameState.toast.emit("Loaded %d parts on the truck." % n, "good")
		w.show_("shelf"), true)
	all.disabled = not here_ or not Kit.stock.keys().any(func(k: String) -> bool: return short(k) > 0 and have(k) > 0)
	all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(all)
	if game.jobs.active.get("info", {}).get("crate", false):
		var crate := w._button("Load the new signal heads for %s" % game.jobs.active.site.d.name, func() -> void:
			game.jobs.load_crate()
			GameState.toast.emit("The new heads are on the truck.", "good")
			w.show_("shelf"), true)
		crate.disabled = not here_
		v.add_child(crate)
	if not Kit.carried.is_empty():
		v.add_child(UI.label("In your hands", 20, UI.TEXT, true))
	for i in Kit.carried.size():
		var item: Dictionary = Kit.carried[i]
		var row := HBoxContainer.new()
		row.add_child(w._words(Kit.title(item)))
		if item.new or item.has("tested"):
			row.add_child(w._button("Put on the shelf" if item.new or item.tested else "Send for repair", func() -> void:
				hand_in(i)
				w.show_("shelf")))
		else:
			row.add_child(UI.label("Test it on the bench first", 17, UI.MUTED))
		v.add_child(row)
	var b := w._scroll(v)
	b.add_theme_constant_override("separation", 4)
	for k: String in Kit.stock:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 44
		row.add_theme_constant_override("separation", 14)
		row.add_child(w._words(Kit.PARTS[k][0], 18))
		var n := UI.label("%d on the shelf" % have(k), 18, UI.TEXT if have(k) > 0 else UI.MUTED)
		n.custom_minimum_size.x = 140
		row.add_child(n)
		var t := UI.label("truck %d of %d" % [Kit.stock[k], Kit.PARTS[k][2]], 18, UI.TEXT if short(k) == 0 else UI.AMBER)
		t.custom_minimum_size.x = 130
		row.add_child(t)
		var go := w._button("Load", func() -> void:
			load_truck(k)
			w.show_("shelf"))
		go.disabled = not here_ or mini(short(k), have(k)) <= 0
		row.add_child(go)
		b.add_child(row)
