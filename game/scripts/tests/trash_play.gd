class_name TrashPlay
extends RefCounted
## The sanitation trade, played through in the city by its own walk-through: `trash` is a round with a rear loader and
## the station, `trash_arm` one with the side loader, `trash_front` the dumpsters, `trash_bulky` the sofas,
## `trash_fire` hot ashes, `trash_forms` the other forms of the first calls, `trash_fix` every repair, and `trash_day` the yard, the trucks, saving, the working day and
## the pages. `trash_places` is a look at the stops of any map. `trash_crush` packs a household load and big furniture at the yard, for the pictures. Only what the walk-through says is done. --steps prints every step.

const SPEED := 8.0

var t: Node
var game: Game
var p: Player
var c: Sanitation
var shots := 0
var pics := true


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.sanitation


func wait(seconds: float) -> void:
	Engine.time_scale = SPEED
	Engine.physics_ticks_per_second = int(60 * SPEED)
	Engine.max_physics_steps_per_frame = 32
	for i in int(seconds * 60.0):
		await t.get_tree().physics_frame
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8


func trash() -> void:
	t.ok(game.truck is TrashTruck and c.base().gap(game.truck.global_position) < 1.0, "the truck stands in the yard")
	await wait(1.0)
	await view("sa_yard", c.base().at(50.5, 5.0, 25.0), c.base().at(35.0, 1.2, 9.0), 62.0)
	await job("trash")


## The other forms of what a new hand gets.
func trash_forms() -> void:
	for k: String in Sanitation.FORMS:
		for f: String in Sanitation.FORMS[k]:
			if not GameState.args.has("only") or GameState.args.only == k + ":" + f:
				await job(k + ":" + f)


func trash_arm() -> void:
	await job("recycling")


func trash_front() -> void:
	await job("dumpsters")


func trash_bulky() -> void:
	await job("bulky")


func trash_fire() -> void:
	await job("hot")


## Where this map has its trash: a cart on the arm and a dumpster over the cab, each at a stop of a real round, in the
## alley or behind the shops where the map has those. It needs neither a yard nor a job.
func trash_places() -> void:
	var w: World = game.main.world
	var home := c.base().at(27.0, 0.0, 60.0) if c.base() else Vector3(600, 0, 600)
	var rules: Dictionary = w.info.get("trash", {})
	for q: Array in [["sidekick", "green" if c.kinds().has("green") else "recycling"], ["rearhog", "trash"], ["overlord", "dumpsters"]]:
		var tr := TrashTruck.make(q[0], 1)
		game.main.add_child(tr)
		var r := TrashRoute.new()
		r.truck = tr
		tr.route_node = r
		game.main.add_child(r)
		r.set_process(false)
		var s := {}
		for go in 40:
			t.ok(r.plan(w, home, q[1], Sanitation.SHAPE[q[1]][1], go + 3, tr.p.type), "%s: a round" % q[1])
			for one in r.stops:
				if one.elems[0].want == "take" and one.blocked == "" and (one.has("yard") or w.net.edges[one.edge].cls == "alley" or rules.is_empty()):
					s = one
					break
			if not s.is_empty():
				break
		t.ok(not s.is_empty(), "%s: a stop to look at" % q[1])
		p.frozen = true
		p.global_position = s.at + s.r * 3.0 + Vector3(0, 40, 0)
		for i in 900:
			await t.get_tree().process_frame
			w.focus = s.at
			if i > 4 and w.settled(1):
				break
		r._raise(s)
		await wait(0.5)
		var go := r.stand(s, tr)
		go.at.y = w.ground(go.at, s.at.y)
		tr.put(go.at, go.heading)
		await wait(0.5)
		var k := tr.packer
		var side: Vector3 = tr.global_basis.x
		var fwd: Vector3 = -tr.global_basis.z
		var n: Node3D = s.elems[0].node
		print("  %s at %s: %s" % [q[1], s.address, r.in_the_way(s, tr.p.type) if not s.has("yard") else ""])
		t.ok(n.global_position.y > w.ground(s.at, -99.0) - 0.4 and n.global_position.y < w.ground(s.at, -99.0) + 0.6, "%s: on the ground" % q[1])
		var eye := func(from: Vector3) -> Vector3: return Vector3(from.x, w.ground(from, s.at.y) + 2.6, from.z)
		await view("sa_place_%s" % q[1], eye.call(n.global_position - fwd * 13.0 - side * 4.5), n.global_position + Vector3(0, 1.6, 0), 62.0)
		k.pto = true
		k.throttle = true
		k.auto_pack = false
		if q[0] == "sidekick":
			k.held["out"] = 1.0
			for i in 900:
				await t.get_tree().physics_frame
				var gap := (n.global_position - tr.rig.lift.global_transform * Vector3(0.45, -0.1, 0)).dot(side)
				if gap < 0.12 or k.out > 0.98:
					break
			k.held.clear()
			k.held["grip"] = 1.0
			await wait(3.0)
			t.ok(tr.cart == n, "the belts have the cart")
			k.held.clear()
			k.held["out"] = -1.0
			await wait(0.8)
			k.held.clear()
			k.hold("up", 1.0)
			await wait(2.2)
			await view("sa_place_arm", eye.call(n.global_position + fwd * 10.0 - side * 3.0), tr.global_position + Vector3(0, 2.8, 0), 62.0)
			await wait(6.0)
			t.ok(n.things.is_empty(), "the cart is empty")
		elif q[0] == "overlord":
			for i in 80:
				if (n as TrashDumpster).fits(tr.rig.forks.global_transform):
					break
				tr.put(tr.global_position + fwd * 0.12, go.heading)
				await t.get_tree().physics_frame
			t.ok(n.fits(tr.rig.forks.global_transform), "the forks go into the pockets")
			k.hold("arms", 1.0)
			await wait(12.0)
			t.ok(tr.dumpster == n, "the arms have the dumpster")
			t.ok(w.grid == null or w.grid.low_wire(n.global_position, 1.2) > n.global_position.y + 1.6, "no wire where it goes up")
			await view("sa_place_front", eye.call(tr.global_position - fwd * 15.0 - side * 9.0), tr.global_position + Vector3(0, 3.0, 0), 62.0)
			k.held.clear()
			k.hold("forks", 1.0)
			await wait(10.0)
			t.ok(n.things.is_empty(), "the dumpster is empty")
		tr.queue_free()
		r.clear()
		await t.frames(3)
	p.frozen = false


func trash_fix() -> void:
	for k: String in Sanitation.REPAIRS:
		if not GameState.args.has("only") or GameState.args.only == k:
			await job(k)


## A picture from beside the truck or anywhere: the player's own view is put back after it.
func view(name_: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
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


func at_truck(v: Vector3) -> Vector3:
	return c.truck.to_global(v)


func job(kind: String) -> void:
	kind = Forms.ask(kind)
	Kit.reset()
	var from := Time.get_ticks_msec()
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	var j := c.make(kind)
	t.ok(c.spot(j).name != "", "%s: there is a place for it" % kind)
	print("  %s: %s, planned in %d ms" % [kind, c.spot(j).name, Time.get_ticks_msec() - from])
	t.ok(Forms.of(j, c.forms()) == Forms.only and Fit.job(j, "sanitation", game), "%s, form \"%s\": it is that form, and may be sent" % [kind, Forms.only])
	c.take(j)
	t.ok(c.suited(), "%s: a truck that can do it" % kind)
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % kind)
	if c.route:
		print("  %d stops on %s: %s" % [c.route.stops.size(), ", ".join(c.route.streets), " ".join(c.route.stops.map(func(s: Dictionary) -> String: return "/".join(s.elems.map(func(e: Dictionary) -> String: return "%s:%s" % [e.what, e.want])) + (" (car)" if s.blocked != "" else "")))])
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 1800:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		var key: String = st.id + str(st.do)
		if GameState.args.has("steps") and key != last:
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > (70 if st.id == "creep" or st.act[0] in ["key", "wait"] else 24):
			var k := c.truck.packer
			t.ok(false, "%s: stuck at %s: %s (gate %.2f eject %.2f kg %.0f out %.2f up %.2f grip %.2f arms %.2f forks %.2f stop %s pto %s faults %s)" % [kind, st.id, st.do, k.gate, k.eject, k.kg, k.out, k.up, k.grip, k.arms, k.forks, k.stop, k.pto, k.faults])
			if c.truck.p.type == "side" and c.route and c.route.next():
				print("    the belts at ", c.truck.to_local(c.truck.rig.lift.global_transform * Vector3(0.45, -0.1, 0)), ", carts at ", c.route.next().elems.map(func(e: Dictionary) -> Vector3: return c.truck.to_local(e.node.global_position) if is_instance_valid(e.node) else Vector3.ZERO))
			await t.pic("sa_stuck_%s" % kind)
			break
		await obey(st, kind)
		if st.id == "grip" and c.truck.cart == null and c.truck.packer.grip > 0.75:
			print("    the belts at ", c.truck.to_local(c.truck.rig.lift.global_transform * Vector3(0.45, -0.1, 0)), " ", c.route.next().elems.map(func(e: Dictionary) -> Vector3: return c.truck.to_local(e.node.global_position) if is_instance_valid(e.node) else Vector3.ZERO))
	await wait(0.6)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [kind, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	if c.route:
		t.ok(c.route.count("done") == c.route.stops.size() or kind == "hot", "%s: %d of %d stops done" % [kind, c.route.count("done"), c.route.stops.size()])
	var said := kind if kind in Sanitation.REPAIRS else ""
	var r := c.close(said)
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [kind, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 80, "%s: by the walk-through it is good work (%d)" % [kind, r.total])
	t.ok(c.active.is_empty() and c.route == null, "%s: it is filed" % kind)


func hold(what: String, way: float) -> void:
	var k := c.truck.packer
	var no := k.hold(what, way)
	if no != "":
		print("    ", what, ": ", no)
	await wait({"out": 0.12, "grip": 0.12, "forks": 0.12, "arms": 0.35 if way < 0.0 else 0.7}.get(what, 0.4))
	k.held.erase(what)


## Puts the player beside a place, facing it.
func stand_by(at: Vector3, from: Vector3) -> void:
	from.y = game.main.world.ground(from, at.y - 1.0, at.y + 2.0) + 0.05
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - from - Vector3(0, 1.6, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame


func obey(st: Dictionary, kind: String) -> void:
	var truck := c.truck
	var k := truck.packer
	var hands := TrashHands.of(p)
	var verb: String = st.act[0]
	var s := c.route.next() if c.route else {}
	Kit.tool = "keys" if verb == "second" else "hands"
	match st.id if not (st.id == "clear" and truck.p.type != "front" or st.id == "look" and verb != "read") else "":
		"in":
			truck.get_in(p)
			await t.frames(2)
			return
		"out", "out2":
			truck.speed = 0.0
			truck.get_out()
			await wait(0.2)
			return
		"near", "line":
			await t.frames(2)
			var first: bool = not s.up
			if Vector2(s.at.x - truck.global_position.x, s.at.z - truck.global_position.z).length() > 90.0:
				await c.go_to(c.active)
			var q := c.at_stop(s)
			# Set down there and not driven: not on top of a car that is just passing.
			game.main.traffic.make_room(q[0], q[1], float(truck.p.l))
			truck.put(q[0], q[1])
			await wait(0.3)
			if st.id == "near" and truck.p.type == "front":
				truck.get_in(p)
			elif st.id == "line" and truck.driver == null:
				truck.get_in(p)
			if pics and s.n in [1, 2] and (first or s.n == 1) and not s.has("pic"):
				s.pic = true
				await view("sa_%s_stop%d" % [kind, s.n], at_truck(Vector3(6.5, 2.6, float(truck.p.l) + 5.5)), at_truck(Vector3(0.6, 1.2, 1.0)), 58.0)
				if truck.driver:
					p.face(0.0, -0.12)
					await t.pic("sa_%s_cab%d" % [kind, s.n])
			return
		"creep":
			var d: Node3D = s.elems[0].node
			if truck.global_position.distance_to(d.global_position) > 20.0:
				await c.go_to(c.active)
				truck.get_in(p)
				return
			truck.speed = 0.0
			var ahead := -truck.global_basis.z
			var side := truck.global_basis.x
			var off := (d.global_position - truck.global_position).dot(side)
			truck.put(truck.global_position + ahead * 0.16 + side * clampf(off, -0.2, 0.2), Vector3(-d.global_basis.z.x, 0, -d.global_basis.z.z) * -1.0)
			await t.get_tree().physics_frame
			return
		"clear":
			truck.put(truck.global_position + truck.global_basis.z * 2.0, -truck.global_basis.z)
			await wait(0.3)
			return
		"hook":
			await stand_by(at_truck(Vector3(0, 0.8, truck.rig.q.sill.x)), at_truck(Vector3(0, 0, float(truck.rig.q.sill.x) + 1.7)))
			await wait(0.4)
			p._find()
			# Somebody may be driving by just there.
			for i in 3:
				if p.target == null:
					print("    in the way: ", c.truck.to_local(p.global_position), " ", p._ahead() if p.has_method("_ahead") else "")
					await wait(2.0)
					await stand_by(at_truck(Vector3(0, 0.8, truck.rig.q.sill.x)), at_truck(Vector3(0, 0, float(truck.rig.q.sill.x) + 1.7)))
					await wait(0.2)
					p._find()
			if not s.has("tried"):
				s.tried = true
				t.ok(p.target != null and Usable.say(p.target.label) == "Cart tipper", "the tipper can be pointed at with the cart in hand: %s" % (Usable.say(p.target.label) if p.target else "nothing"))
			truck._tip()
			if s.n == 1:
				await wait(2.2)
				await view("sa_tip", at_truck(Vector3(4.6, 2.2, float(truck.p.l) + 3.6)), at_truck(Vector3(0, 1.4, float(truck.rig.q.sill.x))), 50.0)
			await wait(1.0)
			return
		"back", "set":
			var at: Vector3 = s.at + s.t * float(s.slid)
			if st.id == "set":
				at = c.route.clear_of_car(s, truck)
				await stand_by(at, at + s.r * 0.9)
			else:
				await stand_by(at + s.r * 0.1, at - s.r * 0.75)
			await wait(0.6)
			hands.park()
			await wait(0.2)
			return
		"take", "return", "car":
			await stand_by(st.at.global_position + Vector3(0, 0.9, 0), st.at.global_position + s.r * 0.95)
			p._find()
			if not s.has("seen"):
				s.seen = true
				var on := hands.aimed()
				for i in 3:
					if on == null:
						await wait(2.0)
						await stand_by(st.at.global_position + Vector3(0, 0.9, 0), st.at.global_position + s.r * 0.95)
						p._find()
						on = hands.aimed()
				t.ok(on == st.at, "the cart can be pointed at: %s" % on)
			hands.take_cart(st.at)
			await t.frames(2)
			return
		"lid":
			await stand_by(st.at.global_position + Vector3(0, 0.9, 0), st.at.global_position + s.r * 0.95)
			st.at.open(true)
			await wait(0.8)
			if shots < 2:
				shots += 1
				await t.pic("sa_%s_lid%d" % [kind, shots])
			return
		"tag":
			await stand_by(st.at.global_position + Vector3(0, 0.9, 0), st.at.global_position + s.r * 0.95)
			hands.tag_it(st.at)
			await t.frames(2)
			if not c.active.info.has("tagpic"):
				c.active.info.tagpic = true
				await t.pic("sa_%s_tag" % kind)
			return
		"pick", "spill":
			await stand_by(st.at.global_position, st.at.global_position - s.r * 0.9)
			hands.grab(st.at)
			await t.frames(2)
			return
		"throw":
			if truck.p.type == "side":
				var over := Vector3(float(truck.p.w) + 0.02, 1.9, k.ram_from() + 0.4)
				await stand_by(at_truck(over), at_truck(Vector3(over.x + 1.3, 0, over.z)))
				await wait(0.4)
				p._find()
				t.ok(p.target != null and p.target.act.is_valid() and Usable.say(p.target.label) == "Hopper", "the hopper can be reached over the side: %s" % (Usable.say(p.target.label) if p.target else "nothing"))
				truck._put_in()
				await wait(0.8)
				return
			if hands.item and hands.dragging:
				hands.item.global_position = at_truck(Vector3(0, 0.8, float(truck.rig.q.sill.x) + 0.4 + hands.item.half()))
			await stand_by(at_truck(truck.hopper_mid()), at_truck(Vector3(0, 0, float(truck.rig.q.sill.x) + 1.3 + (hands.item.half() if hands.item and hands.dragging else 0.0))))
			if hands.item and hands.dragging:
				hands.item.global_position = p.global_position - p.global_basis.z * 0.9 + Vector3(0, 0.8, 0)
			await wait(0.3)
			t.ok(hands.item != null, "it is still in hand at the hopper")
			var it := hands.item
			truck._put_in()
			await wait(0.8)
			if is_instance_valid(it) and not it.is_queued_for_deletion():
				print("    not in: ", it.kind, " ", it.kg, " at ", truck.to_local(it.global_position), " still ", it.still, " in hand ", hands.item == it, " full ", k.hopper_full(), " moving ", truck.moving_plates())
			return
		"packing", "running", "tip":
			if pics and k.step == 2 and k.sweep < 0.6 and not c.active.info.has("crush"):
				c.active.info.crush = true
				await view("sa_%s_crush" % kind, at_truck(Vector3(0.7, 2.35, float(truck.p.l) + 1.9)), at_truck(truck.hopper_mid() - Vector3(0, 0.4, 0.3)), 62.0)
			await wait(0.5)
			return
		"full", "look":
			c.helper.go_on()
			if st.id == "full":
				k.kg *= 0.3
				k.m3 *= 0.3
			return
		"scale", "leave":
			if truck.global_position.distance_to(c.station.global_position) > 90.0:
				await c.go_to(c.active)
				truck.get_in(p)
			var q := c.station.place("scale" if st.id == "scale" else "leave")
			truck.put(q.origin, -q.basis.z)
			await wait(0.3)
			await view("sa_%s_%s" % [kind, st.id], c.station.to_global(Vector3(-5.5, 3.0, 4.5) if st.id == "scale" else Vector3(-20.5, 2.6, -2.0)), c.station.to_global(Vector3(-14.0, 1.8, -14.0)), 62.0)
			return
		"bay":
			var q := c.station.place("bay")
			truck.put(q.origin, -q.basis.z)
			await wait(0.3)
			return
		"eject", "rest":
			var had := k.kg
			await hold("eject", 1.0)
			await wait(0.6 if k.kg == had else 0.0)
			k.hold("eject", 1.0)
			await wait(2.0)
			k.held.erase("eject")
			if k.kg < had * 0.5 and not c.active.info.has("tippic") and k.kg > 0.0:
				c.active.info.tippic = true
				if c.phase() == "fire":
					await view("sa_burn", at_truck(Vector3(7.0, 2.6, float(truck.p.l) + 7.0)), at_truck(Vector3(0, 1.4, float(truck.p.l) + 0.6)), 58.0)
				else:
					await view("sa_%s_floor" % kind, c.station.to_global(Vector3(-3.0, 3.2, -44.5)), c.station.to_global(Vector3(9.0, 1.5, -41.0)), 70.0)
			return
		"open":
			# Goes along the streets until there is room.
			for l: Array in game.main.traffic._near:
				var lane: Traffic.Lane = game.main.traffic.lane(l[0])
				if lane.right >= 0 or lane.length < 60.0 or lane.pts[0].distance_to(truck.global_position) > 260.0:
					continue
				for along in range(20, int(lane.length) - 20, 6):
					var q: Array = Traffic.along(lane.pts, lane.cum, along)
					truck.put(q[0] + (q[1] as Vector3).cross(Vector3.UP) * 1.2, q[1])
					await t.get_tree().physics_frame
					if c.clear_place(at_truck(Vector3(0, 0, float(truck.p.l) + 1.5))):
						return
			t.ok(false, "there is an open place within reach")
			return
		"call":
			c.call_911()
			t.ok(c.active.info.sent, "an engine sets out")
			return
		"away":
			truck.put(truck.global_position - truck.global_basis.z * 14.0, -truck.global_basis.z)
			await wait(0.5)
			return
		"engine":
			await wait(4.0)
			if game.fire.at_door() and not c.active.info.has("enginepic"):
				c.active.info.enginepic = true
				var at: Vector3 = c.active.info.dump
				await view("sa_engine", at - truck.global_basis.x * 4.5 + truck.global_basis.z * 11.0 + Vector3(0, 3.5, 0), at + Vector3(0, 1.0, 0), 62.0)
			return
		"soap":
			pass
	match verb:
		"key":
			var what: String = st.act[1]
			if st.act.size() > 2 and st.act[2] != 0:
				await hold(what, st.act[2])
				if what == "arms" and k.arms > 0.55 and k.arms < 0.75 and not c.active.info.has("armpic"):
					c.active.info.armpic = true
					await view("sa_arms", at_truck(Vector3(8.0, 3.2, -11.0)), at_truck(Vector3(0, 2.8, -3.0)), 60.0)
				if what == "up" and k.up > 0.5 and not c.active.info.has("armpic"):
					c.active.info.armpic = true
					await view("sa_arm", at_truck(Vector3(5.6, 2.5, -7.0)), at_truck(Vector3(1.2, 1.8, -1.3)), 56.0)
			else:
				truck._push(what)
				await wait(0.4)
		"wait": await wait(1.0)
		"fetch":
			var part: String = st.id.trim_prefix("get_")
			t.ok(Kit.load_up(part), "there is a %s in the tool box" % part)
			await t.frames(1)
		"use", "second":
			if st.at is Usable:
				var u: Usable = st.at
				var out := Vector3(signf(truck.to_local(u.global_position).x), 0, 0) * 1.35
				if u == truck._hopper_u:
					out = Vector3(0, 0, 1.4) if truck.p.type == "rear" else Vector3(1.4, 0, 0)
				await stand_by(u.global_position, u.global_position + truck.global_basis * out)
				await wait(0.15)
				if not c.active.info.has("fixpic") and st.id in ["fit", "valve", "clear", "wipe"]:
					c.active.info.fixpic = true
					await t.pic("sa_fix_%s" % kind)
				await t.act(u, Usable.say(u.label))
			else:
				t.ok(false, "%s: do not know how to %s" % [kind, st.id])
		"read": c.helper.go_on()
		_: t.ok(false, "%s: do not know %s (%s)" % [kind, st.id, verb])
	await t.frames(2)


# ---------------------------------------------------------------- the yard and the days

func trash_day() -> void:
	for k: String in Sanitation.YARD:
		if k == c.driving:
			continue
		var u: Usable = c._rigs[k].find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n is Usable)[0]
		var out := c._rigs[k].global_basis.x.normalized() * signf((u.global_position - c._rigs[k].global_position).dot(c._rigs[k].global_basis.x)) as Vector3
		await stand_by(u.global_position, u.global_position + out * 1.3)
		await wait(0.1)
		await t.act(u, "the %s's door" % k)
		await t.frames(4)
		t.ok(c.driving == k and game.truck.kind == k and game.truck == c.truck, "the %s is taken" % k)
		t.ok(c._rigs.size() == 3 and not c._rigs.has(k), "and the others stand there")
	c.choose("rearhog")
	await t.frames(4)
	# Out of the yard by itself: the wheel and the pedals.
	c.truck.get_in(p)
	await t.frames(4)
	await t.pic("sa_cab")
	var from := c.truck.global_position
	Input.action_press("forward")
	await wait(3.0)
	Input.action_release("forward")
	t.ok(c.truck.global_position.distance_to(from) > 3.0, "it drives off: %.1f m" % c.truck.global_position.distance_to(from))
	c.truck.speed = 0.0
	c.truck.get_out()
	# The pages.
	for page: String in ["Jobs", "Map", "Trucks", "Guide"]:
		game.windows._tab = page
		game.windows.show_("tablet")
		await t.frames(4)
		await t.pic("sa_page_%s" % page.to_lower())
	game.windows.close()
	# A career: kept, and brought back.
	await game._begin_crew(c, "new")
	t.ok(c.open.size() == 3 and c.open.all(func(j: Dictionary) -> bool: return c.KINDS[j.kind][4] == 0 and c.spot(j).name != ""), "three jobs for a beginner: %s" % [c.open.map(func(j: Dictionary) -> String: return j.kind)])
	t.ok(c.choose("overlord") != "", "the front loader is not for a beginner")
	c.done_count = 12
	c.fill()
	c.choose("sidekick")
	c.tons = 41.5
	var kept: Dictionary = JSON.parse_string(JSON.stringify(c._more()))
	c.done_count = 0
	c.tons = 0.0
	c.choose("rearhog")
	c._bring_back(kept)
	c.done_count = 12
	t.ok(c.tons == 41.5 and c.driving == "sidekick" and c.truck.kind == "sidekick", "and is as it was")
	c.pass_(200.0)
	await game.next_day()
	t.ok(c.day() == 1 and c.base().gap(c.truck.global_position) < 1.0, "the next morning the truck stands in the yard")
	for page: String in ["Office", "Parts"]:
		game.windows._tab = page
		game.windows.show_("tablet")
		await t.pic("sa_page_%s" % page.to_lower())
	game.windows.close()


# ---------------------------------------------------------------- what the plates do to it

const DOOR_X := 7.0
const LOADS := {
	"household": ["bag", "bag_white", "carton", "bag", "bottles", "bin", "pumpkin", "bag_white", "cans"],
	"couch": ["sofa"], "dresser": ["dresser"], "mattress": ["mattress"], "fridge": ["fridge"], "rest": ["bookcase", "table", "bicycle", "tv"],
}

## Packs loads on the rear loader and one on the side loader, seen from every place there is. --only=couch does one.
func trash_crush() -> void:
	var only: String = GameState.args.get("only", "")
	for name_: String in LOADS:
		if only == "" or only == name_:
			await _pack(name_, LOADS[name_])
	if only == "" or only == "side":
		c.choose("sidekick")
		await t.frames(4)
		t.ok(c.truck.kind == "sidekick", "the side loader is out")
		await _pack("side", ["bag", "bag_white", "carton", "bottles", "bag", "bin", "bag_white", "chair"])
	if only == "" or only == "pile":
		await _lie()
	if only == "" or only == "tip":
		await _tip_out()


## How trash lies in every truck a quarter, half and nearly full, in a cart and as it falls out of it.
func _lie() -> void:
	var mix := ["bag", "bag_white", "carton", "bag", "bag_leaf", "bag_white", "bottles", "bag", "chair", "bag_white", "flats", "cans", "bin", "bag"]
	for kind: String in ["rearhog", "packmule", "sidekick", "overlord"]:
		c.choose(kind)
		await t.frames(4)
		var tr := c.truck
		var k := tr.packer
		k.pto = true
		k.throttle = true
		k.kg = 2500.0
		k.m3 = 5.0
		await stand_by(at_truck(Vector3(0.4, 1.0, 5.0)), at_truck(Vector3(3.2, 0.0, -1.0)))
		tr.watch.begin(0)
		var n := 0
		for part: float in [0.25, 0.5, 0.9]:
			while k.hopper_full() < part and n < 60:
				var i := TrashItem.make(mix[n % mix.size()], n * 5 + 1)
				tr._loose().add_child(i)
				i.global_position = tr.to_global(tr.hopper_mid() + Vector3(-0.6 + 0.4 * (n % 4), 0.6, 0.0))
				i.rotation = Vector3(n, n * 2.0, n * 0.7)
				tr.load_(i)
				n += 1
				for q in 8:
					await t.get_tree().physics_frame
			await wait(3.0)
			var spots := tr.watch.spots().size()
			for q in spots:
				tr.watch.go(q)
				await t.pic("cr_pile_%s_%d_%d" % [kind, part * 100, q])
			await _calls("%s %d%%" % [kind, part * 100])
			t.ok(tr.rig.crush.pile.worst() < 0.06, "%s at %d%%: %d things, nothing inside another: %.3f m" % [kind, part * 100, n, tr.rig.crush.pile.worst()])
		if kind != "rearhog":
			var no := k.press("pack")
			for q in 4000:
				if k.cycle == "" or (k.step >= 2 if k.type == "rear" else k.ram > 0.3):
					break
				await t.get_tree().physics_frame
			for m in 3:
				await wait(1.6)
				print("  %s: %s %s, step %d, slide %.2f, sweep %.2f, ram %.2f, faults %s" % [kind, no, k.cycle, k.step, k.slide, k.sweep, k.ram, k.faults])
				tr.watch.go(0)
				await t.pic("cr_pile_%s_sweep_%d" % [kind, m])
		tr.watch.end()
	await _pour()


## What each watching spot asks of the graphics card: all of it, without the trash, and without the truck.
func _calls(name_: String) -> void:
	var tr := c.truck
	var line := ""
	for q in tr.watch.spots().size():
		tr.watch.go(q)
		var got := []
		for hide: Array in [[], [tr.rig.crush], [tr]]:
			for n: Node3D in hide:
				n.visible = false
			await t.frames(4)
			got.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			for n: Node3D in hide:
				n.visible = true
		line += "  %s: %d, %d, %d" % [tr.watch.spots()[q][0], got[0], got[1], got[2]]
	print("  calls %s (all, no trash, no truck)%s" % [name_, line])


## A cart opened and tipped, and a dumpster over the front loader.
func _pour() -> void:
	c.choose("overlord")
	await t.frames(4)
	var tr := c.truck
	var k := tr.packer
	var things := []
	for n in 24:
		things.append([["bag", "bag_white", "carton", "bag", "flats", "bag_leaf"][n % 6], 8.0])
	var d := TrashDumpster.make(6, things, 3)
	tr._loose().add_child(d)
	k.pto = true
	k.throttle = true
	d.global_transform = Transform3D(tr.global_basis, tr.global_position)
	tr.dumpster = d
	var y := (tr.rig.forks.global_position - tr.global_position).y
	d.global_transform = tr.rig.forks.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -y - 0.05 + 0.1, -float(TrashDumpster.YARDS[6][1]) / 2.0 - 0.25))
	d.taken(tr)
	for q in 160:
		d._pile.step(1.0 / 60.0)
	k.arms = 1.0
	k.forks = 1.0
	for n in 5:
		await wait(0.30)
		await view("cr_pour_front_%d" % n, at_truck(Vector3(3.4, 4.6, -3.6)), at_truck(tr.hopper_mid() + Vector3(0, 0.6, 0)), 62.0)
	c.choose("sidekick")
	await t.frames(4)
	tr = c.truck
	k = tr.packer
	k.pto = true
	k.throttle = true
	var bin := TrashCart.make("96", "trash", [["bag", 9.0], ["bag_white", 6.0], ["carton", 3.0], ["bag", 8.0], ["bag_white", 5.0], ["bag_leaf", 7.0]], 77)
	tr._loose().add_child(bin)
	tr.hook(bin)
	k.grip = 1.0
	k.out = 0.4
	for n in 8:
		for q in 24:
			k.up = minf(1.0, k.up + 1.0 / 90.0)
			await t.get_tree().physics_frame
		await view("cr_pour_side_%d" % n, at_truck(Vector3(2.6, 4.9, -4.6)), at_truck(tr.hopper_mid() + Vector3(0.3, 0.9, 0)), 60.0)
	t.ok(tr._falling.is_empty() and not k.hopper.is_empty(), "the arm has emptied the cart into the hopper: %d things" % k.hopper.size())
	c.choose("rearhog")
	await t.frames(4)
	tr = c.truck
	tr.packer.pto = true
	tr.packer.throttle = true
	var cart := TrashCart.make("96", "trash", [["bag", 9.0], ["bag_white", 6.0], ["bag", 8.0], ["carton", 3.0], ["bag_white", 5.0], ["bag", 7.0]], 1234)
	tr._loose().add_child(cart)
	cart.global_position = at_truck(Vector3(2.4, 0.1, 5.4))
	cart.open(true)
	await wait(1.2)
	await view("cr_cart_open", cart.global_position + Vector3(0.5, 1.75, 0.5), cart.global_position + Vector3(0, 0.95, 0), 50.0)
	tr.hook(cart)
	tr.packer.press("tip")
	for n in 7:
		await wait(0.55)
		await view("cr_pour_rear_%d" % n, at_truck(Vector3(1.9, 2.5, 6.4)), at_truck(Vector3(0.0, 1.35, 4.2)), 60.0)


## A full body tipped at the station: slabs come out and break up, the loader pushes them, and the baler works.
func _tip_out() -> void:
	var tr := c.truck
	var k := tr.packer
	var q := c.station.place("bay")
	tr.put(q.origin, -q.basis.z)
	await stand_by(c.station.to_global(Vector3(1.0, 1.0, -44.0)), c.station.to_global(Vector3(-3.0, 0.1, -44.0)))
	await wait(2.0)
	k.kg = 7000.0
	k.m3 = 11.8
	k.pto = true
	k.stop = false
	k.throttle = true
	k.key = true
	k.hold("gate", 1.0)
	await wait(14.0)
	k.held.erase("gate")
	t.ok(k.gate > 0.95, "tip: the tailgate is up")
	k.hold("eject", 1.0)
	for n in 5:
		for i in 260:
			await t.get_tree().physics_frame
		await view("cr_tip_%d" % n, c.station.to_global(Vector3(1.8, 2.3, -46.5)), c.station.to_global(Vector3(DOOR_X, 1.2, -43.5)), 62.0)
	k.held.erase("eject")
	var heap := c.station._heaps[0] if not c.station._heaps.is_empty() else null
	t.ok(heap != null and heap.get_children().any(func(n: Node) -> bool: return n.has_meta("chunk")), "tip: chunks lie on the heap")
	tr.put(c.station.to_global(Vector3(7.0, 0.0, -20.0)), c.station.global_basis.z)
	await wait(8.0)
	await view("cr_tip_push", c.station.to_global(Vector3(-2.0, 3.4, -45.0)), c.station.to_global(Vector3(6.5, 1.0, -50.0)), 65.0)
	for n in 3:
		await view("cr_baler_%d" % n, c.station.to_global(Vector3(16.4, 1.9, -47.6)), c.station.to_global(Vector3(20.2, 1.1, -46.0)), 72.0)
		await wait(4.0)


func _pack(name_: String, list: Array) -> void:
	var tr := c.truck
	var k := tr.packer
	var rear := k.type == "rear"
	var crush := tr.rig.crush
	c.truck.speed = 0.0
	if not k.pto:
		k.press("pto")
	k.throttle = true
	k.kg = maxf(k.kg, 1500.0)
	k.m3 = maxf(k.m3, 3.2)
	await stand_by(at_truck(Vector3(0.4, 1.0, 5.0 if rear else -1.0)), at_truck(Vector3(1.4, 0.0, 6.6) if rear else Vector3(3.2, 0.0, -1.0)))
	for n in list.size():
		var i := TrashItem.make(list[n], n * 7 + 2)
		tr._loose().add_child(i)
		i.global_position = at_truck(Vector3(-0.55 + 0.36 * (n % 4), 1.4, 5.4))
		tr.toss(i)
		for q in 50:
			await t.get_tree().physics_frame
	for q in 60:
		await t.get_tree().physics_frame
	t.ok(k.hopper.size() == list.size(), "%s: all of it lies in the hopper: %d of %d" % [name_, k.hopper.size(), list.size()])
	t.ok(tr.watch.begin(0) == "", "%s: it can be watched: %s" % [name_, tr.watch.why_not()])
	await t.pic("cr_%s_0" % name_)
	TrashCrush.most = 0
	var before := Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)
	k.press("pack")
	var marks: Array = [[1, 0.55, 2], [1, 0.95, 0], [2, 0.7, 0], [2, 0.42, 3], [2, 0.12, 0], [3, 0.6, 0], [3, 0.3, 2], [3, 0.05, 0]] if rear else [[0, 0.35, 0], [0, 0.55, 1], [0, 0.72, 2], [0, 0.86, 1], [0, 0.97, 0]]
	var calls := 0.0
	var worst := 0
	var sum := 0
	var ticks := 0
	for m: Array in marks:
		for q in 4000:
			var at: float = (k.sweep if m[0] == 2 else k.slide) if rear else k.ram
			if k.cycle == "" or k.step > int(m[0]) or (k.step == int(m[0]) and (at <= m[1] if rear else at >= m[1])):
				break
			await t.get_tree().physics_frame
			worst = maxi(worst, crush.took)
			sum += crush.took
			ticks += 1
			calls = maxf(calls, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tr.watch.go(m[2])
		await t.pic("cr_%s_%d%s" % [name_, marks.find(m) + 1, ["a", "b", "c", "d"][m[2]]])
	print("  %s: %d pieces at most, %.3f ms a step, %.3f at worst, %d draw calls, bodies %d before, %d now" % [name_, TrashCrush.most, sum / 1000.0 / maxi(1, ticks), worst / 1000.0, int(calls), int(before), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))])
	t.ok(TrashCrush.most <= TrashCrush.CAP[TrashCrush.level()], "%s: no more pieces than allowed" % name_)
	tr.watch.end()
	t.ok(not p.frozen and p.cam.current, "%s: back to the player's own eyes" % name_)
	for q in 4000:
		if k.cycle == "":
			break
		await t.get_tree().physics_frame
	if name_ in ["household", "side"]:
		# Once more from the wheel, with the hopper in the corner of the view.
		for n in 4:
			tr.load_(_near_item(tr, ["bag", "chair", "bag_white", "carton"][n], n))
		tr.get_in(p)
		p.face(0.35 if rear else -0.35, -0.28)
		k.press("pack")
		for q in 4000:
			if k.cycle == "" or (k.step == 2 and k.sweep < 0.5 if rear else k.ram > 0.7):
				break
			await t.get_tree().physics_frame
		await t.frames(20)
		await t.pic("cr_%s_cab" % name_)
		for q in 4000:
			if k.cycle == "":
				break
			await t.get_tree().physics_frame
		tr.get_out()
	for n in 3:
		if k.hopper.is_empty():
			break
		k.press("pack")
		for q in 4000:
			if k.cycle == "":
				break
			await t.get_tree().physics_frame
	t.ok(k.hopper.is_empty(), "%s: it has all gone in" % name_)


func _near_item(tr: TrashTruck, kind: String, n: int) -> TrashItem:
	var i := TrashItem.make(kind, n + 3)
	tr._loose().add_child(i)
	i.global_position = tr.to_global(tr.hopper_mid() + Vector3(-0.6 + 0.4 * n, 0, 0))
	return i
