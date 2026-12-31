class_name BusPlay
extends RefCounted
## The bus driver's day, played through in the city by its own walk-through: `bus` is the walk-around, the way out of
## the garage and a short trip with somebody who needs the ramp; `bus_b` is a late trip that asks the signals for help,
## a detour round a closed street, and a breakdown. Only what the walk-through says is done, and the bus is driven with
## the pedals and the wheel. --steps prints every step, --only=<kind> plays one kind,
## --stops=<n> plays the shortest trips it can find, --route=<number> one of that route and --by=<stop> one past that stop.
## --rain, --night, --mix (a bicycle, a stroller, a late ring) and --school (a class rides) set what a trip meets.
## `bus_look` is a trip with all of them on a dry day, driven only close to the stops, and takes a picture of each.

const ROUND := 9.0                   # seconds a bus takes from the line until its tail is out of the way of those who come
const LOOK := 0.25                   # seconds that are driven from one drawn frame to the next, at most

var speed := 6.0 if DisplayServer.get_name() != "headless" else 14.0

var t: Node
var game: Game
var p: Player
var c: BusTrade
var pics := DisplayServer.get_name() != "headless"
var least := 80                       # marks for work that counts as good
var pilot: BusPilot
var _way: Array = []
var _stood := 0.0
var _rail := false
var _went := {}
var _clears := 0.0                   # seconds it has waited on green for the junction to clear
var _hop := false                     # only the last bit to every stop is driven
var _cast := false                    # those of bus_look ride, and nobody else
var _why := ""                        # what it brakes for
var _stuck := false                   # it did not get to a stop
var _seen := ""                       # the light ahead, and for how long it has been that
var _seen_for := 0.0
var _yellow := 0.0                   # seconds it has seen this yellow
var _through := false                # it is going on over the line on this yellow
var _drawn := 0                      # the drawn frame it is in, how many steps that has had, and how long the last one was
var _steps := 0
var _late := 0.0


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.bus


func fast(on: bool) -> void:
	Engine.time_scale = speed if on else 1.0
	Engine.physics_ticks_per_second = int(60 * speed) if on else 60
	Engine.max_physics_steps_per_frame = 6 if on else 8


func wait(seconds: float) -> void:
	fast(true)
	for i in int(seconds * 60.0):
		await t.get_tree().physics_frame
	fast(false)


func bus() -> void:
	t.ok(game.truck is CityBus and c.base().gap(game.truck.global_position) < 1.0, "the bus stands at the garage")
	await view("bu_yard", c.base().at(12.0, 6.0, 78.0), c.base().at(31.0, 1.4, 60.0), 62.0)
	for k: String in ["inspect", "inspect:clean", "inspect:worn"]:
		await job(k)
	await job("short")
	t.ok(c.ai.called > 0, "other buses are about and stop for people")
	print("  other buses made %d stops" % c.ai.called)


func bus_b() -> void:
	for k: String in ["late", "detour", "breakdown"]:
		if not GameState.args.has("only") or GameState.args.only == k:
			await job(k)


## What riders bring, close up.
func bus_look() -> void:
	_hop = true
	_cast = true
	await job("run")
	for k: String in ["class_waits", "class_rides", "rack_load", "rack_full", "rack_take", "stroller_in", "stroller_rides", "stroller_out"]:
		t.ok(_went.has("look_" + k), "look: %s was seen" % k)


## Takes the picture of whatever of that is to be seen now.
func _look() -> void:
	if not _cast or c.riders == null or c.sheet.finished():
		return
	var b := c.bus
	var n := -b.half()
	var at := func(x: float, y: float, z: float) -> Vector3: return b.to_global(Vector3(x, y, z))
	var there := c.riders.at_stop(c.sheet.next) and b.speed == 0.0
	var class_: Array = c.riders.people.filter(func(r: Passenger) -> bool: return r.brings == "school")
	if there and class_.size() == BusRiders.RUSH and class_.all(func(r: Passenger) -> bool: return r.state == Passenger.WAITING) and once("look_class_waits"):
		var mid: Vector3 = class_[4].global_position
		await view("bu_look_class_waits", mid + b.global_basis * Vector3(1.0, 1.7, -5.5), mid + Vector3.UP * 0.9, 55.0)
	if class_.size() == BusRiders.RUSH and class_.all(func(r: Passenger) -> bool: return r.state == Passenger.RIDING) and once("look_class_rides"):
		await view("bu_look_class_rides", at.call(0.0, 2.15, n + 1.6), at.call(0.0, 1.2, 1.5), 75.0)
	for r: Passenger in c.riders.people.duplicate():
		if r.brings == "bike":
			if r.state == Passenger.LOADING and r.path.is_empty() and once("look_rack_load"):
				await view("bu_look_rack_load", at.call(4.2, 2.0, n - 4.2), at.call(0.2, 0.9, n - 0.6), 50.0)
			elif r.racked and r.state == Passenger.RIDING and once("look_rack_full"):
				await view("bu_look_rack_full", at.call(-2.6, 1.5, n - 3.4), at.call(0.0, 0.9, n), 50.0)
				await shot("bu_look_rack_cab")
			elif r.state == Passenger.UNLOADING and r.path.is_empty() and once("look_rack_take"):
				await view("bu_look_rack_take", at.call(4.2, 2.0, n - 4.2), at.call(0.2, 0.9, n - 0.6), 50.0)
		elif r.brings == "stroller":
			if r.state == Passenger.BOARDING and once("look_stroller_in"):
				await view("bu_look_stroller_in", at.call(4.6, 1.7, n - 0.8), at.call(1.2, 0.8, n + 1.0), 50.0)
			elif r.state == Passenger.RIDING and once("look_stroller_rides"):
				await view("bu_look_stroller_rides", at.call(0.55, 1.9, n + 1.9), b.rig.to_global(b.rig.bay.at) + Vector3.UP * 0.7, 70.0)
			elif r.state == Passenger.LEAVING and once("look_stroller_out"):
				await view("bu_look_stroller_out", at.call(4.6, 1.7, n - 0.8), at.call(1.2, 0.8, n + 1.0), 50.0)


func shot(name_: String) -> void:
	if pics:
		await t.pic(name_)


func view(name_: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
	if not pics:
		return
	var cam := Camera3D.new()
	cam.attributes = p.cam.attributes
	cam.near = 0.05
	cam.far = p.cam.far
	game.add_child(cam)
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.current = true
	var was := game.hud.visible
	game.hud.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud.visible = false
	await t.pic(name_)
	game.hud.process_mode = Node.PROCESS_MODE_INHERIT
	game.hud.visible = was
	p.cam.current = true
	cam.queue_free()


func job(kind: String) -> void:
	kind = Forms.ask(kind)
	c._rng.seed = int(GameState.args.get("seed", 5))
	c.most = int(GameState.args.get("stops", 99))
	if GameState.args.has("night") or GameState.args.has("rain"):
		# It stays like this.
		game._weather_t = 1.0e9
		if GameState.args.has("night"):
			game.signals.clock = floorf(game.signals.clock / 86400.0) * 86400.0 + 21.5 * 3600.0
			game.main.sky.hour = 21.5
			game.main.traffic.hour = 21.5
		if GameState.args.has("rain"):
			game.main.sky.weather = SkyDome.STORM
		game.main.sky.settle()
	var j := c.make(kind)
	if GameState.args.has("route"):
		# A trip of that route, by way of that stop when one is named.
		var by := int(GameState.args.get("by", -1))
		for i in 3000:
			var other := c.make(kind)
			if other.get("route", "") == GameState.args.route and (by < 0 or range(int(other.a) + 1, int(other.b) + 1).any(func(k: int) -> bool: return int(c.net.route(other.route).dirs[int(other.dir)].stops[k].stop) == by)):
				j = other
				break
	if GameState.args.has("stops") and j.has("legs"):
		# The quickest of a good many.
		for i in 40:
			var other := c.make(kind)
			if other.has("legs") and c._cost(other.legs) < c._cost(j.legs):
				j = other
	t.ok(c.spot(j).name != "", "%s: there is a trip" % kind)
	t.ok(Forms.of(j, c.forms()) == Forms.only and Fit.job(j, "bus", game), "%s, form \"%s\": it is that form, and may be sent" % [kind, Forms.only])
	j.sure = true
	if GameState.args.has("mix"):
		j.mix = true
	if GameState.args.has("school") and j.has("legs"):
		var open: Array = range(1, int(j.b) - int(j.a) + 1).filter(func(i: int) -> bool: return not i in j.get("skips", []))
		j.school = [open[0], open[mini(3, open.size() - 1)]]
	c.take(j)
	if _cast:
		var nobody := {"seed": 0, "dest": 3, "need": "", "ask": {}}
		c.riders.plan = c.sheet.list.map(func(_x: Dictionary) -> Array: return [])
		c.riders.plan[1] = [nobody.merged({"seed": 4242, "brings": "bike"}, true), nobody.merged({"seed": 731, "need": "kneel", "brings": "stroller"}, true)]
		for k in BusRiders.RUSH:
			c.riders.plan[2].append(nobody.merged({"seed": 90 + k * 13, "dest": 4, "brings": "school"}, true))
		c.riders._runner = -1
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % kind)
	if c.sheet:
		print("  %s: route %s, %d stops, %d minutes%s" % [j.title, j.route, c.sheet.list.size(), roundi(c.sheet.list[-1].t / 60.0), ", closed at " + str(c.net.net.edges[int(j.shut[0])].name) if j.has("shut") else ""])
	_went = {}
	_stuck = false
	if GameState.args.has("steps"):
		_tell()
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 1500:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		# As long as people come and go there is something to wait for.
		var key: String = st.id + str(st.do) + (str(c.riders.aboard().size()) if c.riders and st.id == "wait" else "")
		if key != last and GameState.args.has("steps"):
			print("    %5.0f  %s: %s | %s" % [float(c.active.info.t), st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > (160 if st.act[0] == "wait" else 12):
			t.ok(false, "%s: stuck at %s: %s (speed %.1f, held \"%s\", beside %s)" % [kind, st.id, st.do, c.bus.speed, c.bus.sys.held(), c.bus.beside(c.next_stop()) if not c.next_stop().is_empty() else Vector2.ZERO])
			await shot("bu_stuck_" + kind)
			break
		await obey(st, kind)
		await _look()
		if _stuck:
			# It has said where. Trying again only takes as long again.
			c.give_up()
			return
	await wait(0.5)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [kind, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	if c.sheet:
		var gone: Array = c.sheet.list.filter(func(s: Dictionary) -> bool: return s.missed > 0 or s.carried > 0)
		t.ok(gone.is_empty(), "%s: nobody is left behind" % kind)
		print("    stops: ", c.sheet.list.map(func(s: Dictionary) -> String: return "%s %.0f/%.0f %.2fm" % [s.state, s.went, s.t, s.gap]))
	if kind == "late":
		t.ok(c.did("priority") > 0, "a late bus asked a signal for help")
	var r := c.close("")
	print("  %s: %d of 100, %d stars, %.1f of %d minutes %s" % [kind, r.total, r.stars, r.minutes, j.limit, r.notes])
	t.ok(r.total >= least, "%s: by the walk-through it is good work (%d)" % [kind, r.total])
	t.ok(not r.notes.any(func(q: Array) -> bool: return "over the curb" in str(q[1])), "%s: the back wheels stay off the curb" % kind)
	t.ok(c.active.is_empty() and c.sheet == null and c.riders == null, "%s: it is filed and put away" % kind)
	t.ok(game.main.traffic.closed.is_empty(), "%s: the street is open again" % kind)


## Frames that take long, and what was being done.
var _timed := false

func _slow() -> void:
	var was := [Time.get_ticks_usec()]
	t.get_tree().process_frame.connect(func() -> void:
		var now := Time.get_ticks_usec()
		if now - was[0] > 250000:
			print("      . a frame of %d ms " % ((now - was[0]) / 1000), "with \"%s\", at %.1f m/s" % [c.helper.step.get("id", ""), c.bus.speed if c.bus else 0.0])
		was[0] = now)


## What went wrong on the way, and where.
func _tell() -> void:
	var b := c.bus
	var here := func() -> String: return "at %.0f, %.0f, %.1f m/s, wheel %.2f, %.0f m to the line" % [b.global_position.x, b.global_position.z, b.speed, b.steer, c.watch.left]
	if not _timed:
		_timed = true
		_slow()
	var told := {}
	c.watch.wrong.connect(func(_n: int, text: String) -> void:
		if told.has(text) and Dice.msec() - told[text] < 3000:
			return
		told[text] = Dice.msec()
		print("      ! ", text, " ", here.call(), ", wheels at ", [Vector2(1.1, b.rig.q.front), Vector2(-1.1, b.rig.q.front), Vector2(1.1, b.rig.q.rear), Vector2(-1.1, b.rig.q.rear)].map(func(v: Vector2) -> String: return "%.2f" % (b._g(b.to_global(Vector3(v.x, 0, v.y)), b.global_position.y + 1.4) - b.global_position.y)), ", heading ", -b.global_basis.z))
	b.jolted.connect(func(what: String, how: float) -> void:
		print("      ! jolt, ", what, " %.1f " % how, here.call(), ", %.1f m to go for %s" % [pilot.stop_at - pilot.at - float(b.rig.q.front) + b.rig.nose(), _brakes_for()] if pilot else ""))
	b.hit.connect(func(v: float) -> void:
		var hit := b.get_last_slide_collision()
		var n: Node = hit.get_collider() if hit else null
		print("      ! hit at %.1f " % v, n.name if n else "nothing", " (", n.get_parent().get_script().get_global_name() if n and n.get_parent().get_script() else (n.get_parent().get_path() if n else ""), ", ", n.global_position if n else Vector3.ZERO, " layer ", n.collision_layer if n else 0, " shape ", hit.get_collider_shape().global_position if hit and hit.get_collider_shape() is Node3D else hit.get_collider_shape() if hit else null, ") at ", b.to_local(hit.get_position()) if hit else Vector3.ZERO, " which is ", hit.get_position() if hit else Vector3.ZERO, " ", here.call(), ", heading ", -b.global_basis.z)
		_near(9.0))


## Who is close to the front of the bus.
func _near(reach: float) -> void:
	var b := c.bus
	for a: Traffic.Car in game.main.traffic.cars:
		if a.pos.distance_to(b.to_global(Vector3(0, 0, b.rig.nose()))) < reach:
			print("          near: ", a.kind, " %.1f m/s, across %.2f, " % [a.v, a.dir.dot(-b.global_basis.z)], b.to_local(a.pos), " in a turn" if not a.link.is_empty() else "", " stopped %.0f s, dodge %.1f, held %s, trouble %.0f, lane %d at %.0f, %.1f beside it, turns %s of %.1f m at %s from %s, backs up %.1f, calls %d" % [a.stopped, a.dodge, a.held, a.trouble, a.lane, a.s, a.lat, a.link.get("mv", "-"), a.link.get("length", 0.0), a.link.get("node", -1), a.link.get("from", "?"), a.back, a.calls.size()], ", my light ", c.watch._showed)


func once(name_: String) -> bool:
	if _went.has(name_):
		return false
	_went[name_] = true
	return true


func obey(st: Dictionary, kind: String) -> void:
	var b := c.bus
	match st.act[0]:
		"use":
			if st.id == "in":
				b.get_in(p)
				await t.frames(2)
				if once("cab"):
					p.face(0.0, -0.14)
					await shot("bu_%s_cab" % kind)
				return
			var u := b.point(st.act[1])
			if b.driver == null:
				var out := (u.global_position - b.global_position)
				out.y = 0.0
				var side := b.global_basis.x if absf(u.position.x) > 1.2 else -b.global_basis.z * signf(-u.position.z)
				var from := u.global_position + side * 1.5
				from.y = game.main.world.ground(from, b.global_position.y - 1.0, b.global_position.y + 2.0) + 0.05
				p.global_position = from
				p.velocity = Vector3.ZERO
				var d := u.global_position - from - Vector3(0, 1.6, 0)
				p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
			else:
				var d := b.rig.global_basis.inverse() * (u.global_position - b.rig.to_global(b.rig.eye()))
				p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
			await t.frames(3)
			await t.get_tree().physics_frame
			await t.get_tree().physics_frame
			if b.driver == null:
				p._find()
			if p.target != u:
				var eye := p.cam.global_position
				var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + (u.global_position - eye) * 1.02, 3 | Usable.LAYER, [p.get_rid()]))
				print("  %s from %s, %.1f m from it, bus at %s, in between: %s, others' at %s" % [st.act[1], p.global_position, eye.distance_to(u.global_position), b.global_position, hit.get("collider"), Party.mates.values().map(func(m: Mate) -> Vector3: return m.truck_at.origin)])
			t.ok(p.target == u, "%s can be pointed at: %s" % [st.act[1], p.target.label if p.target else "nothing"])
			if st.act[1] in ["tire", "ramp", "seat"]:
				await shot("bu_%s_%s" % [kind, st.act[1]])
			u.act.call()
			await t.frames(2)
		"key":
			if st.id == "answer":
				await shot("bu_question")
				c.answer_rider(st.act[2])
			elif st.id == "card":
				if once("card"):
					game.windows._tab = "Defects"
					game.windows.show_("tablet")
					await t.frames(3)
					await shot("bu_card")
					game.windows.close()
				c.active.info.card.clear()
				for k: String in c.active.info.get("found", []):
					c.active.info.card[k] = true
			elif st.id == "hand":
				c.hand_in()
			elif st.id in ["leave", "out"]:
				b.get_out()
			elif st.id == "safe":
				Input.action_press("back", 0.6)
				for i in 40:
					if b.speed == 0.0:
						break
					await wait(0.5)
				Input.action_release("back")
			elif st.act.size() > 2:
				b.push(st.act[2])
				if st.act[2] == "ramp" and b.sys.ramp_want and once("ramp"):
					await wait(6.5)
					await view("bu_ramp", b.to_global(Vector3(6.5, 2.4, -b.half() - 4.0)), b.to_global(Vector3(1.4, 1.0, -b.half() + 1.0)), 50.0)
				if st.act[2] == "call":
					await shot("bu_%s_fixed" % kind)
			await wait(0.2)
		"wait":
			await wait(0.5)
			if st.id == "wait" and once("board"):
				await view("bu_%s_board" % kind, b.to_global(Vector3(5.5, 2.2, -b.half() - 5.0)), b.to_global(Vector3(1.0, 1.4, -b.half() + 2.0)), 55.0)
		"drive", "drive_home":
			if st.act[0] == "drive_home" and once("home"):
				await shot("bu_%s_empty" % kind)
			await c.go_to(c.active)
			_for = -1
			await t.frames(4)
			if st.act[0] == "drive_home":
				var q := c.berth()
				b.put(q[0], q[1])
				b.get_in(p)
		"drive_on":
			var i: int = st.act[2]
			if c.phase() == "out" and (c.watch.lane == null or c.far(c.active) > 700.0 and b.speed == 0.0):
				# Out of the gate and on to the street, then the way there is skipped.
				if once("gate") and c.watch.lane == null:
					Input.action_press("forward", 0.2)
					await wait(3.5)
					Input.action_release("forward")
					t.ok(b.speed > 1.0, "%s: it pulls out" % kind)
					await shot("bu_%s_gate" % kind)
				await c.go_to(c.active)
				_for = -1
				await t.frames(6)
				return
			await drive_to(i, kind)


## By the wheel and the pedals to a stop, minding signals, tracks and whoever is in front.
func drive_to(i: int, kind: String) -> void:
	var b := c.bus
	var s: Dictionary = c.net.stops[int(c.sheet.list[i].stop)]
	fast(true)
	var from := c.sheet.next
	var secs := 0.0
	var still := 0
	# On the way to the same stop still, it keeps to its line, also in the middle of a junction.
	if _for != i or pilot and pilot.bus != b:
		pilot = null
		_way = []
	_for = i
	# So long that only a bus that is stuck takes longer: a detour of two kilometers has a lot of corners and lights.
	var limit := 600.0
	while secs < limit:
		await t.get_tree().physics_frame
		secs += 1.0 / 60.0
		if c.trouble() != "" and secs > 1.0 and (b.speed == 0.0 or c.clear_of_corner()) or c.riders.asking != null:
			break
		if _hop and not c.sheet.here() and c.far(c.active) > 160.0:
			for a: String in ["forward", "back", "left", "right", "jump"]:
				Input.action_release(a)
			fast(false)
			await c.go_to(c.active)
			await t.frames(6)
			fast(true)
			pilot = null
			_way = []
			continue
		if c.path.is_empty() or c.watch.lane == null:
			# In the middle of a junction it goes on along its line.
			if pilot == null:
				_give("forward", "back", 0.0)
				continue
		var now := c.path.map(func(g: Array) -> int: return TransitNet.key(g))
		if pilot == null or not now.is_empty() and (now[0] not in _way or _way.slice(_way.find(now[0])) != now):
			pilot = BusPilot.new(b, c.net.line(c.path))
			_way = now
			limit = maxf(limit, 600.0 + 0.25 * (pilot.cum[-1] - 1000.0))
			var near := pilot.find(s.p)
			var here := pilot.place(near)
			if Vector2(here[0].x - s.p.x, here[0].z - s.p.z).length() < 12.0:
				var over: float = (s.p - here[0]).dot(here[1].cross(Vector3.UP)) - BusRig.W - 0.38
				pilot.pull = [near - 27.0, near - 12.0, over, near + 2.0]
			pilot.at = pilot.find(b.global_transform * Vector3(0, 0, float(b.rig.q.front)), 0.0, 400.0)
		var stop := INF
		if not pilot.pull.is_empty():
			stop = float(pilot.pull[3]) - 0.6 + absf(b.rig.nose() - b.rig.front_door().z)
		# Tracks close behind a junction: it eases off for them before it is on that street.
		var light := minf(_light(), pilot.at + float(b.rig.q.front) - b.rig.nose() + c.tracks() - 10.0)
		var ahead := _ahead()
		pilot.stop_at = minf(stop, minf(light, ahead))
		_why = "the stop" if pilot.stop_at == stop else "the light (%s)" % c.watch.light() if light < ahead else "somebody"
		var q := pilot.steer()
		_give("forward", "back", q[0])
		_give("left", "right", q[1])
		# Somebody has pulled in close in front.
		var room := pilot.stop_at - (pilot.at + float(b.rig.q.front) - b.rig.nose())
		if b.speed > 2.0 and b.speed * b.speed > 2.0 * 2.3 * maxf(0.1, room):
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		var turn := c.next_turn()
		if not turn.is_empty() and turn[2] < 50.0 and turn[2] > 0.0:
			var side := -1 if turn[0] == "Left" else 1
			if b.sys.turn != side:
				b.push("left" if side < 0 else "right")
		elif stop - pilot.at < 45.0 and b.sys.turn != 1 and b.speed > 3.0:
			b.push("right")
		if c.active.info.get("asking", false) and once("tsp"):
			await shot("bu_%s_priority" % kind)
			fast(true)
		still = still + 1 if absf(b.speed) < 0.1 else 0
		if still == 120 and c.watch.left < 3.0 and c.watch.left > 0.0 and c.watch.light() == "R":
			var parked: bool = game.main.traffic.obstacles.any(func(o: Array) -> bool: return o.size() > 2 and o[2] and (o[0] as Vector3).distance_to(b.global_position) < b.half())
			t.ok(not parked, "%s: at a red light the bus counts as waiting, not as parked" % kind)
		if still % 3600 == 0 and still > 0 and GameState.args.has("steps"):
			print("      ! stands for a minute at %.0f, %.0f, %.1f beside its line, for %s" % [b.global_position.x, b.global_position.z, pilot.off, _brakes_for()])
			_near(24.0)
		if b.speed == 0.0 and absf(stop - pilot.at) < 8.0 and c.riders.at_stop(i):
			break
	if GameState.args.has("steps") and pilot:
		print("          pulled in at %s: %s, at %.1f of %.1f, pull %s" % [s.name, b.beside(s), pilot.at, pilot.stop_at, pilot.pull])
	for a: String in ["forward", "back", "left", "right", "jump"]:
		Input.action_release(a)
	fast(false)
	_stuck = secs >= limit
	if _stuck and pilot:
		print("      stuck %.1f m beside its line, waiting for %s; %s" % [pilot.off, _why, _brakes_for()])
		_near(24.0)
	t.ok(not _stuck, "%s: from stop %d it gets to %s (%.0f s; at %.0f of %.0f, light \"%s\", %.0f m to the line)" % [kind, from, s.name, secs, pilot.at if pilot else 0.0, pilot.stop_at if pilot else 0.0, c.watch.light(), c.watch.left])


func _give(plus: String, minus: String, k: float) -> void:
	Input.action_release(minus if k >= 0.0 else plus)
	Input.action_press(plus if k >= 0.0 else minus, absf(k))


## Where the line on the road is that it has to stop at, or nowhere.
func _light() -> float:
	var w := c.watch
	var b := c.bus
	# The game measures once a drawn frame, and a slow machine draws one for every second that is driven. By that the line would
	# seem to move on ahead of the nose, so it is measured again for every step.
	w._measure()
	if Engine.get_process_frames() != _drawn:
		_drawn = Engine.get_process_frames()
		_late = _steps / 60.0
		_steps = 0
		# Lights and cars stand still within a drawn frame, so with --fixed-fps it goes no faster than a few looks a second allow.
		if _late > LOOK * 1.1:
			speed = maxf(1.0, speed * LOOK / _late)
			fast(true)
	_steps += 1
	if w.lane == null:
		return INF
	var nose := pilot.at + float(b.rig.q.front) - b.rig.nose()
	if not w.lane.rail.is_empty():
		var to: float = float(w.lane.rail.at) - w.s
		if to > 60.0 or to < 0.0:
			_rail = false
		elif w.lane.rail.x.closed or not _rail:
			if b.speed == 0.0 and to < 14.0 and not w.lane.rail.x.closed:
				_rail = true
			return nose + to - 7.0
	# Past the line it goes on, but not from a stand just over it while the light is red.
	if w.left > 90.0 or w.left < -0.8 or w.left < -0.3 and (b.speed > 0.5 or w.light() != "R"):
		_stood = 0.0
		return INF
	var see := w.light()
	_seen_for = _seen_for + 1.0 / 60.0 if see == _seen else 0.0
	_seen = see
	var line := nose + w.left - 0.9
	var q := c.next_turn()
	var left: bool = not q.is_empty() and q[0] == "Left" and q[2] < 90.0
	if b.speed == 0.0 and w.left < 12.0:
		_stood += 1.0 / 60.0
	_yellow = _yellow + 1.0 / 60.0 if see == "Y" else 0.0
	_through = _through and see == "Y"
	match w.told():
		Officer.STOP: return line
		Officer.GO: see = "G"
		Officer.HOLD: see = "R" if left else "G"
	# On a new green whoever is still on the way out from the street across goes first.
	if see in ["G", "GA", "FY"] and b.speed < 1.0 and w.left > 0.0 and _clears < 15.0 and _still_out():
		_clears += 1.0 / 60.0
		return line
	if see == "R":
		_clears = 0.0
	match see:
		"R": return line
		"Y":
			# On if it cannot stop with ease and is there before the red. The light may have changed a drawn frame ago.
			var ends: float = w.lane.site.ctl.prog.yellow[int(w.lane.ap.phase)] - _yellow - _late
			# Once it has made up its mind to go it does not stop for the length of one drawn frame.
			# It makes it up only with a little to spare: to be there just as it turns red is to be too late. It slows down for a turn.
			_through = w.left <= b.speed * b.speed / 3.8 and (w.left < 0.0 or pilot.secs_to(w.left + (-4.0 if _through else 2.0)) < ends)
			return INF if _through else line
		"G", "FY":
			return line if left and w.left < 40.0 and _oncoming() else INF
		"", "FR":
			return line if _stood < 2.5 or _crossing() and _stood < 20.0 else INF
		"none":
			# To the left on a street without either: those who come the other way go first.
			if left and not w.lane.stops and w.left < 40.0 and (_oncoming() or _stood < 40.0 and _may_come()):
				return line
			return line if w.lane.stops and (_stood < 1.5 or _crossing() and _stood < 40.0) else INF
	return INF


## Whether somebody from the street across is in the junction yet.
func _still_out() -> bool:
	var l := c.watch.lane
	var way := -c.bus.global_basis.z
	return game.main.traffic.cars.any(func(a: Traffic.Car) -> bool:
		if a.link.is_empty() or a.link.node != l.to or a.link.mv == "R" or a.link.length - a.s < 1.0:
			return false
		var from: PackedVector3Array = a.link.pts
		return absf((from[1] - from[0]).normalized().dot(way)) < 0.6)


func _oncoming() -> bool:
	var b := c.bus
	return game.main.traffic.cars.any(func(a: Traffic.Car) -> bool:
		var to := b.global_basis.inverse() * (a.pos - b.global_position)
		return a.dir.dot(-b.global_basis.z) < -0.6 and -to.z > 0.0 and -to.z < maxf(75.0, a.v * ROUND) and absf(to.x) < 16.0 and a.v > 1.0)


## Somebody across who stands at the corner or in it, and would set off straight on just as the bus does.
func _may_come() -> bool:
	var l := c.watch.lane
	var way := -c.bus.global_basis.z
	for a: Traffic.Car in game.main.traffic.cars:
		if a.dir.dot(way) > -0.6 or a.stopped > 20.0:
			continue
		if not a.link.is_empty():
			if a.link.node == l.to and a.link.mv != "L":
				return true
			continue
		var o: Traffic.Lane = game.main.traffic.lane(a.lane)
		if o.to == l.to and o.length - a.s < 12.0 and a.want >= 0 and a.want < o.next.size() and o.next[a.want].mv != "L":
			return true
	return false


func _crossing() -> bool:
	var b := c.bus
	return game.main.traffic.cars.any(func(a: Traffic.Car) -> bool:
		var to := b.global_basis.inverse() * (a.pos - b.global_position)
		return absf(a.dir.dot(-b.global_basis.z)) < 0.7 and -to.z > 6.0 and -to.z < 40.0 and absf(to.x) < 35.0 and a.v > 1.0)


var _faced := 0.0
var _facing := 0.0                   # seconds somebody has been nose to nose with it, or nearly
var _for := -1                       # the stop it is on its way to
var _let := 0.0                      # seconds it has stood waiting for a gap to pull out into

var _rule := ""                      # and who that is
var _who: Traffic.Car

func _is(rule: String, a: Traffic.Car) -> void:
	_rule = rule
	_who = a


func _brakes_for() -> String:
	var a := _who
	if _why != "somebody" or a == null:
		return _why
	var to := c.bus.global_basis.inverse() * (a.pos - c.bus.global_position)
	return "a %s %s: %.1f across, %.1f ahead, %.1f m/s, %.1f of our way%s%s, my light \"%s\" for %.1f s" % [a.kind, _rule, to.x, -to.z + c.bus.rig.nose(), a.v, a.dir.dot(-c.bus.global_basis.z), ", %.0f of %.0f m through a turn %s" % [a.s, a.link.length, a.link.mv] if not a.link.is_empty() else "", ", backing up" if a.back > 0.0 else "", _seen, _seen_for]


## The back of whoever is in front.
## Whether somebody who comes the other way keeps to the lane beside, and will pass clear of the bus.
func _goes_by(a: Traffic.Car, across: float, far: float) -> bool:
	var way := c.bus.global_basis.inverse() * a.dir
	return a.link.is_empty() and way.z > 0.97 and absf(across + way.x / way.z * far) > 2.35


func _ahead() -> float:
	var met := false
	var facing := false
	var b := c.bus
	var out := INF
	# Over to one side only when nobody is beside it there.
	var over: float = (b.global_basis.inverse() * (pilot.place(pilot.at + 9.0)[0] - b.global_position)).x
	# From a stand it takes a while to get over, so it waits for a longer gap behind, and stands still until there is one.
	var stands := b.speed < 0.3
	var gap := (3.0 if _let < 45.0 else 1.5) if stands else 1.0
	var beside := false
	pilot.free = true
	for a: Traffic.Car in game.main.traffic.cars:
		var by := b.global_basis.inverse() * (a.pos - b.global_position)
		if by.x < -1.0 and by.x > -4.5 and a.dir.dot(-b.global_basis.z) > 0.3 and by.z > -b.half() - 5.0 and by.z < b.half() + 6.0 + a.v * 1.5:
			pilot.free = false
		# Whoever waits in the lane that comes the other way is no reason to: the bus's line keeps clear of that.
		if absf(over) > 0.7 and a.dir.dot(-b.global_basis.z) > -0.7 and by.x * over > 0.0 and absf(by.x) < 5.0 and by.z > -b.half() - 3.0 and by.z < b.half() + 3.0 + a.v * gap and (a.v > 0.5 or by.z < 2.0):
			# Under way it slows down for that gently: whoever stands in the aisle should not fall over.
			out = pilot.at + float(b.rig.q.front) - b.rig.nose() + (0.0 if stands else maxf(1.0, b.speed * b.speed / 3.0))
			beside = true
			_is("beside", a)
	_let = _let + 1.0 / 60.0 if beside and stands else (_let if stands else 0.0)
	for a: Traffic.Car in game.main.traffic.cars:
		var to := b.global_basis.inverse() * (a.pos - b.global_position)
		var far := -to.z + b.rig.nose()
		if far > 0.0 and far < 70.0 and absf(to.x) < 2.5 + (0.4 if a.kind in ["bus", "truck"] else 0.0) and a.dir.dot(-b.global_basis.z) > -0.3:
			# Somebody driving on leaves more room than somebody who has stopped.
			# Cars are moved on once a drawn frame: it keeps far enough behind not to run into one before that.
			var back := pilot.at + float(b.rig.q.front) - b.rig.nose() + far - a.length * 0.5 - 3.6 + a.v * a.v / 8.0 - b.speed * _late
			if back < out:
				out = back
				_is("in front", a)
		elif far > -2.0 and far < 32.0 and absf(to.x) < 32.0 and a.dir.dot(-b.global_basis.z) > -0.7:
			# Round the corner, where the line goes.
			var s := pilot.find(a.pos, pilot.at + 3.0, 32.0)
			var there: Vector3 = pilot.place(s)[0]
			if Vector2(there.x - a.pos.x, there.z - a.pos.z).length() < 2.4 and s > pilot.at + 3.2:
				# Somebody who drives on the same way leaves room behind them here too.
				var back := s - a.length * 0.5 - 3.0 + (a.v * a.v / 8.0 if a.dir.dot(-b.global_basis.z) > 0.8 else 0.0)
				if back < out:
					out = back
					_is("round the corner", a)
		elif far > 0.0 and far < (9.0 + b.speed * b.speed / 4.0 if not a.link.is_empty() else 9.0) and absf(to.x) < 2.6 and not _goes_by(a, to.x, far):
			facing = true
			# Nose to nose while it swings round a corner, or somebody who turns across and is not out of the way yet: it
			# stops, and lets the other go first, who may take a while to find a way round. After half a minute that one
			# has none, and it goes on until it is past.
			if _faced < 8.0 and _facing < 30.0:
				if pilot.at + float(b.rig.q.front) - b.rig.nose() + far - a.length * 0.5 - 1.5 < out:
					out = pilot.at + float(b.rig.q.front) - b.rig.nose() + far - a.length * 0.5 - 1.5
					_is("nose to nose", a)
				_faced += 1.0 / 60.0 if b.speed == 0.0 else 0.0
				met = true
		# Somebody on a way across who will be in front in a moment.
		if not a.link.is_empty() and a.v > 1.0 and far > -2.0 and far < 26.0 and absf(a.dir.dot(-b.global_basis.z)) < 0.8:
			for t_: float in [0.5, 1.0, 1.6]:
				# By the way it takes: whoever turns into the lane beside the bus's is not in its way.
				var on: Array = Traffic.along(a.link.pts, a.link.cum, a.s + a.v * t_)
				var p: Vector3 = b.global_basis.inverse() * (on[0] - on[1] * a.length * 0.5 - b.global_position)
				var f := -p.z + b.rig.nose()
				if absf(p.x) < 2.6 and f > 0.0 and f < 22.0:
					if pilot.at + float(b.rig.q.front) - b.rig.nose() + maxf(0.0, f - 4.0) < out:
						out = pilot.at + float(b.rig.q.front) - b.rig.nose() + maxf(0.0, f - 4.0)
						_is("coming across", a)
	_facing = _facing + 1.0 / 60.0 if facing else 0.0
	if not met:
		_faced = maxf(0.0, _faced - 1.0 / 60.0)
	return out
