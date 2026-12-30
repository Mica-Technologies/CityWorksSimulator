class_name Bikes
extends Node3D
## The work bicycles: a rack by the door of every crew's shop, and the one this player takes from theirs. Says where
## the bicycle is, tells the traffic about whoever rides one, and lets the signals see them.

const NEAR := 9.0                   # this close it is what they came on
const SLOTS := 4
const WIDE := 0.72                  # from one place in the rack to the next

var game: Game
var bike := WorkBike.new()
var racks := {}                     # place id -> [where, the way out of it]
var home := ""                      # the shop it belongs to
var _me := Cyclists.Rider.new()
var _others := {}                   # another player's id -> their Cyclists.Rider
var _t := 0.0


func setup(g: Game) -> void:
	game = g
	bike.floor_at = game.main.world.ground
	bike.traffic = game.main.traffic
	add_child(bike)
	game.main.premises.opened.connect(_opened)


## The shop somebody of this trade works out of.
func shop() -> String:
	return game.crew.home if game.crew else Maps.at("signals")


func _opened(p: Premises.Place) -> void:
	if p.id != Maps.at("signals") and not game.crews.values().any(func(c: Crew) -> bool: return c.home == p.id):
		return
	if not racks.has(p.id):
		racks[p.id] = room(p, game.main.world, [bike.get_rid(), game.truck.get_rid()])
	var r := _rack()
	p.root.add_child(r)
	r.global_transform = Transform3D(Basis.looking_at(racks[p.id][1], Vector3.UP), racks[p.id][0])
	if p.id == home and bike.stowed:
		_stand()


## Beside the door, along the front wall, where nothing stands: [where, which way it faces, whether there was room].
static func room(p: Premises.Place, world: World, but: Array[RID] = []) -> Array:
	var out := Vector3(0, 0, 1 if p.map.get("front", "s") != "n" else -1)
	var door := p.door()
	var base: Dictionary = p.map.get("base", {})
	var wall := door.z
	if base.has("building"):
		wall = p.at(0, 0, float(base.building[3])).z
	var b := BoxShape3D.new()
	b.size = Vector3(SLOTS * WIDE + 0.2, 1.1, 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = but
	var ground := func(v: Vector3) -> float: return world.ground(v, v.y, v.y + 1.5)
	for along: float in [4.2, -4.2, 5.2, -5.2, 6.4, 3.6, 7.6, -6.4, 9.0, -8.0, 11.0]:
		for off: float in [1.35, 1.9, 2.6]:
			var at := Vector3(door.x + along, door.y, wall) + out * off
			at.y = ground.call(at)
			q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.85, 0))
			if absf(at.y - door.y) < 0.6 and p.root.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				return [at, out, true]
	var at := Vector3(door.x + 4.2, door.y, wall) + out * 1.4
	at.y = ground.call(at)
	return [at, out, false]


## Hoops of steel tube on a rail, with a place between each two.
func _rack() -> Node3D:
	var n := Node3D.new()
	n.name = "BikeRack"
	var kit := {}
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	n.add_child(body)
	for i in SLOTS + 1:
		var x := (i - SLOTS / 2.0) * WIDE
		var pts := [Vector3(x, 0, 0.20)]
		var rs := [0.022]
		for k in 9:
			var a := PI * k / 8.0
			pts.append(Vector3(x, 0.55 + sin(a) * 0.22, 0.48 - cos(a) * 0.28))
			rs.append(0.022)
		pts.append(Vector3(x, 0, 0.76))
		rs.append(0.022)
		Hardware.tube(kit, "bare", pts, rs, 10)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.05, 0.78, 0.58)
		cs.shape = b
		cs.position = Vector3(x, 0.39, 0.48)
		body.add_child(cs)
	for z: float in [0.20, 0.76]:
		Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, Vector3(0, 0.012, z)), Vector3(SLOTS * WIDE / 2.0 + 0.06, 0.012, 0.035))
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.visibility_range_end = 140.0
	n.add_child(mi)
	return n


## The place in the rack: one each when several work out of the same shop.
func slot(id: String) -> Array:
	var r: Array = racks[id]
	var ids := Party.who.keys() if Party.on else []
	ids.sort()
	var i := maxi(0, ids.find(Party.me())) % SLOTS
	var side: Vector3 = (r[1] as Vector3).cross(Vector3.UP)
	return [r[0] + side * (i - SLOTS / 2.0 + 0.5) * WIDE, r[1]]


func _stand() -> void:
	var s := slot(home)
	bike.put(s[0], s[1])


## Back in the rack for the morning, wherever it was left.
func bring_home() -> void:
	if bike.rider:
		bike.get_off(true)
	home = shop()
	bike.stow()
	if racks.has(home) and game.main.premises.find(home).ready:
		_stand()


## Stands it beside whoever has just come somewhere on it. At its own shop it goes in the rack, and they get off there.
func leave_at(at: Vector3, heading: Vector3) -> void:
	var p: Premises.Place = game.main.premises.find(home)
	if p and p.ready and racks.has(home) and p.gap(at) < 2.0:
		_stand()
		game.player.global_position = bike.beside()
		return
	bike.put(at, heading)


## What the button that leaves out the way there is called.
func skip() -> String:
	return "Skip the ride" if by_bike() else "Skip the drive"


## Whether a trip from here goes by bicycle: riding it, or standing by it with the truck somewhere else.
func by_bike() -> bool:
	if bike.rider:
		return true
	return not bike.stowed and game.player.truck == null and game.player.perch.is_empty() and game.player.global_position.distance_to(bike.global_position) < NEAR and game.truck.global_position.distance_to(game.player.global_position) > 60.0


## The way back to the truck, when the call turns out to need it.
func to_truck() -> void:
	var t := game.truck
	await game._travel("the %s" % (game.crew.vehicle if game.crew else "truck"), t.global_position, true, func() -> Array: return [t.global_position + t.global_basis.x * 0.9, -t.global_basis.z])


## New parts can be had for the bag at the shop, and from the truck's own stock beside the truck.
func at_stock() -> bool:
	if bike.global_position.distance_to(game.truck.global_position) < 12.0:
		return true
	# Where the parts room is kept count of, it is the truck's own parts that go in the bag.
	if game.shop_day.on() and not game.shop_day.truck_in():
		return false
	var p: Premises.Place = game.main.premises.find(home)
	return p != null and p.gap(bike.global_position) < 6.0


func says(j: Dictionary) -> String:
	return BikeBag.says(game.trade, str(j.get("kind", "")), game.crew.vehicle if game.crew else "truck")


# ---------------------------------------------------------------- what everybody else makes of it

## A bicycle on its stand in the road is something to go round.
func obstacles() -> Array:
	return [] if bike.stowed or bike.rider else [[bike.global_position, 0.6, true]]


func _physics_process(delta: float) -> void:
	if game == null or not game.started:
		return
	var riders: Cyclists = game.main.traffic.riders
	riders.guests.clear()
	if bike.rider:
		_follow(_me, bike.global_position, -bike.global_basis.z, bike.speed, delta)
		riders.guests.append(_me)
	for id: int in Party.mates:
		var m: Mate = Party.mates[id]
		if is_instance_valid(m) and m.wheels.riding:
			if not _others.has(id):
				_others[id] = Cyclists.Rider.new()
			_follow(_others[id], m.wheels.global_position, -m.wheels.global_basis.z, m.wheels.pace, delta)
			riders.guests.append(_others[id])
	_t -= delta
	if _t < 0.0:
		_t = 0.2
		for r in riders.guests:
			wait_at(r, game.signals.awake, riders)
	if bike.rider and bike.speed > 0.0:
		_wrecked()


static func _follow(r: Cyclists.Rider, at: Vector3, dir: Vector3, v: float, delta: float) -> void:
	r.pos = at
	r.dir = Vector3(dir.x, 0, dir.z).normalized()
	r.course = r.dir
	r.v = maxf(v, 0.0)
	r.stopped = r.stopped + delta if r.v < 0.1 else 0.0


## A car thrown about by a crash comes this way.
func _wrecked() -> void:
	for e in game.crashes.events:
		for w: Variant in e.wrecks:
			if is_instance_valid(w) and w is Wreck and w.linear_velocity.length() > 3.0 and w.global_position.distance_to(bike.global_position) < 2.2:
				bike.tumble("A wrecked car slid into you.")
				return


## Somebody who has stopped at the line is seen as any other rider is: by the detector of a bicycle lane or path, with
## the longer green that goes with it, or in the lane they stand in.
static func wait_at(r: Cyclists.Rider, sites: Array, riders: Cyclists) -> bool:
	if r.v > 0.3:
		return false
	var nose := r.pos + r.dir * Cyclists.LONG
	for s: SignalSite in sites:
		if Hybrid.is_one(s.d) or s.at.distance_squared_to(r.pos) > 4900.0:
			continue
		for leg: Dictionary in riders.traffic.net.nodes[int(s.d.node)].legs:
			var t := riders.track(int(leg.e) * 2 + 1 - int(leg.end))
			if t == null or t.kind == "" or t.site != s:
				continue
			var end := t.pts[-1]
			var f := end - t.pts[-2]
			var to := end - nose
			if Vector2(f.x, f.z).normalized().dot(Vector2(r.dir.x, r.dir.z)) > 0.6 and Vector2(to.x, to.z).length() < 3.2 and absf(to.y) < 2.0:
				if t.cross >= 0:
					var p := int(s.d.crosswalks[t.cross].phase)
					if s.cab.mode == Cabinet.NORMAL and s.ctl.state == Controller.RUN and s.ctl.prog.ped_use[p] and s.ctl.ped[p] != Controller.WALK:
						s.ctl.ped_button[p] = 1
				else:
					riders._ask(s, t.ap, true)
				return true
		for ap: Dictionary in s.approaches:
			var h := Vector3(ap.heading[0], 0, ap.heading[1])
			var to := nose - Vector3(ap.stop[0], ap.stop[1], ap.stop[2])
			var ahead := to.dot(h)
			if h.dot(r.dir) < 0.7 or ahead < -3.4 or ahead > 1.4 or absf(to.y) > 2.5:
				continue
			var across := to.dot(Vector3(-h.z, 0, h.x))
			var near := 1e9
			var ph := int(ap.phase)
			for l: Dictionary in ap.lanes:
				if absf(across - float(l.o)) < near:
					near = absf(across - float(l.o))
					ph = int(l.get("phase", ap.phase))
			if near > 3.2:
				continue
			riders._ask(s, ap if ph == int(ap.phase) else {"phase": ph, "detectSymbol": ap.get("detectSymbol", false)}, true)
			return true
	return false


# ---------------------------------------------------------------- with others

## What goes to the other players with where this one is: [the bicycle, ridden, how fast, the bars, how far over].
func pose() -> Array:
	return [] if bike.stowed else [bike.global_transform, bike.rider != null, bike.speed, bike.steer, bike.lean]
