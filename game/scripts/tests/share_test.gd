extends Node3D
## What players share, without a window and without a network: three copies of the city's state in one program, the
## host's and two that have joined, which are told only what would go over the network.
##   godot --headless --path game res://scenes/share_test.tscn -- --test
## Every trade's table goes there and back, a late joiner gets all of it, two who change one thing at once end up
## alike, whoever leaves takes their mess along, and the scenes of a job are put up the same on the other side.

var checks := 0
var fails := 0


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL  ", what)


## One player's city.
class City:
	var id := 1
	var works := Works.new()
	var world := World.new()
	var traffic := Traffic.new()
	var power := PowerTrade.new()
	var water := WaterTrade.new()
	var radio := RadioWorld.new()
	var cell := CellWorld.new()
	var inbox: Array = []            # [from, what came]

	func _init(id_: int, dir: String) -> void:
		id = id_
		world.grid = PowerGrid.open(dir, world)
		water.net.setup(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json"))))
		radio.ready_ = radio.net.setup(dir)
		for i in 4:
			radio.net.enroll(7100401 + i, "UNIT %d" % i, "police", 1001)
		radio.remember()
		cell.ready_ = cell.net.setup(dir)
		for q: Dictionary in (cell.net as CellNet).small:
			cell.cells[q.id] = SmallCell.on(q)
		cell.remember()
		var l := works.facts
		l.me = id
		for t: Array in works._streets(traffic, world, power) + water.shared() + radio.shared("radio") + cell.shared("cell"):
			l.table.callv(t)

	func free_all() -> void:
		for c: SmallCell in cell.cells.values():
			c.free()
		for n: Node in [works, world, traffic, power, water, radio, cell]:
			n.free()

	## All of it, as it is now.
	func state() -> Dictionary:
		var out := {}
		for k: String in works.facts.tables:
			var t: Dictionary = works.facts.tables[k]
			var now: Dictionary = t.read.call()
			var l := {}
			for q: Variant in now:
				l[q] = works.facts._like(t, q, now[q])
			out[k] = l
		return out


var sides: Array = []
var sent := 0


static func _wire(v: Variant) -> Variant:
	return Party._unpack(Party._pack(v))


func _post(from: int, to: int, l: Array) -> void:
	if not l.is_empty():
		sent += Party._pack(l).size()
		for s: City in sides:
			if s.id == to or to == 0 and s.id != from:
				s.inbox.append([from, _wire(l)])


## A quarter of a second: everybody looks what they have changed, and reads what came.
func _beat() -> void:
	for s: City in sides:
		if s.id == 1:
			_post(1, 0, s.works.facts.host_takes(1, []))
		else:
			_post(s.id, 1, s.works.facts.changes(true))
	for s: City in sides:
		var l := s.inbox
		s.inbox = []
		for q: Array in l:
			if s.id == 1:
				_post(1, 0, s.works.facts.host_takes(q[0], q[1]))
			else:
				s.works.facts.hear(q[1])


func _settle() -> void:
	for i in 4:
		_beat()


func _alike(what: String) -> void:
	var a: Dictionary = (sides[0] as City).state()
	for s: City in sides.slice(1):
		var b := s.state()
		for k: String in a:
			if a[k] != b[k]:
				ok(false, "%s: %s of player %d is %s, the host has %s" % [what, k, s.id, b[k].keys(), a[k].keys()])
				return
	ok(true, what)


func _ready() -> void:
	var dir: String = Maps.find(GameState.map_id).dir
	for i in 2:
		sides.append(City.new(i + 1, dir))
	_quiet()
	_trades()
	_late(dir)
	_at_once()
	_put_back()
	_leaves()
	_chance()
	for s: City in sides:
		s.free_all()
	sides.clear()
	await _scenes()
	print("share: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails else 0)


func _quiet() -> void:
	_settle()
	ok(sent == 0, "nothing is sent while nothing happens (%d bytes)" % sent)
	var t := Time.get_ticks_usec()
	for i in 20:
		(sides[0] as City).works.facts.changes()
	print("looking for changes takes %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	var s: RadioSite = (sides[0] as City).radio.net.sites[0]
	s.rec.power.dc = float(s.rec.power.dc) - 0.02
	_settle()
	ok(sent == 0, "a battery that sags a little is not news")


## Each trade: the host does something and the other sees it; the other puts it right and the host sees that.
func _trades() -> void:
	var h: City = sides[0]
	var j: City = sides[1]
	# Water.
	h.water.net.turn(40, 0.0)
	h.water.net.hyd_open[7] = 0.5
	h.water.net.hyd_shut[7] = true
	h.water.net.losses[12] = 900.0
	h.water.net.dirt[12] = 0.8
	h.water.diffuser[7] = true
	_settle()
	ok(j.water.net.opening(40) == 0.0 and j.water.net.hyd_open.get(7) == 0.5 and j.water.net.losses.get(12) == 900.0 and j.water.diffuser.has(7), "a shut valve, an open hydrant and a break are seen")
	ok(j.water.net.cut_off(int(h.water.net.valves[40][3])) == h.water.net.cut_off(int(h.water.net.valves[40][3])), "and the same mains are without water")
	j.water.net.turn(40, 1.0)
	j.water.net.losses.erase(12)
	j.water.net.hyd_open.erase(7)
	_settle()
	ok(h.water.net.opening(40) == 1.0 and not h.water.net.losses.has(12) and not h.water.net.hyd_open.has(7), "the other mends the main, and the host has it")
	_alike("water")
	# Power.
	var hg := h.world.grid
	var jg := j.world.grid
	var good := hg.fault.find(PowerGrid.OK)
	var dead := hg.fault.find(PowerGrid.DEAD)
	hg.set_out("job", [3], [])
	hg.set_fault(good, PowerGrid.DEAD)
	hg.cut["%d-%d" % [5, 6]] = "0"
	h.world.set_shown("pole_utility", hg.pole_at(9), false)
	_settle()
	ok(jg.live == hg.live and jg.live.count(0) > 0, "an outage takes the same %d transformers off" % hg.live.count(0))
	ok(jg.fault[good] == PowerGrid.DEAD and jg.cut.has("5-6") and jg.hidden.size() == 1, "a dead lamp, a wire that is down and a pole that is gone are seen")
	jg.set_out("job", [], [2, 3])
	jg.set_fault(good, PowerGrid.OK)
	jg.set_fault(dead, PowerGrid.OK)
	jg.set_head(4, 1)
	j.power.swapped[4] = 1
	_settle()
	ok(hg.fault[good] == PowerGrid.OK and hg.fault[dead] == PowerGrid.OK and hg.head(4) == 1 and h.power.swapped.has(4), "the other mends lamps and fits a new one, and the host has it")
	ok(hg.live == jg.live and hg._out.size() == 2, "each has an outage of their own")
	hg.set_out("job")
	jg.set_out("job")
	hg.cut.clear()
	h.world.set_shown("pole_utility", hg.pole_at(9), true)
	_settle()
	ok(hg.live.count(0) == 0 and jg.live.count(0) == 0 and jg.cut.is_empty() and jg.hidden.is_empty(), "the lights are on again for both")
	_alike("power")
	# Radio.
	var a: RadioSite = h.radio.net.sites[1]
	var b: RadioSite = j.radio.net.sites[1]
	a.rec.tx.coax.state = "crushed"
	a.rec.door.open = true
	a.rec.power.rectifiers["1"].ok = false
	a.locked[2] = true
	h.radio.net.radios[7100402].stuck = true
	h.radio.net.repeaters.values()[0].on = false
	_settle()
	ok(b.rec.tx.coax.state == "crushed" and b.rec.door.open and not b.rec.power.rectifiers["1"].ok and b.locked.has(2), "what is broken at a radio site is broken for the other")
	ok(j.radio.net.radios[7100402].get("stuck") == true and not j.radio.net.repeaters.values()[0].on, "and so are a radio and a repeater")
	b.renew("tx.coax")
	b.renew("power.rectifiers")
	b.locked.clear()
	j.radio.net.radios[7100402].stuck = false
	j.radio.net.repeaters.values()[0].on = true
	_settle()
	ok(a.rec.tx.coax.state == a.good.tx.coax.state and a.rec.power.rectifiers["1"].ok and a.locked.is_empty() and h.radio.net.repeaters.values()[0].on, "their repair reaches the host")
	ok(a.station_watts(1) == b.station_watts(1), "and the transmitter puts out the same: %.0f W" % a.station_watts(1))
	_alike("radio")
	# Cell.
	var c: RadioSite = h.cell.net.sites[0]
	var d: RadioSite = j.cell.net.sites[0]
	c.rec.link.dirt = 13.5
	c.rec.sectors.a.breaker = false
	var small: SmallCell = h.cell.cells.values()[0]
	small.rec.breaker = false
	_settle()
	ok(is_equal_approx(d.rec.link.dirt, 13.5) and not d.rec.sectors.a.breaker and not j.cell.cells.values()[0].rec.breaker, "a cell site and a small cell are down for both")
	d.renew("link")
	d.rec.sectors.a.breaker = true
	j.cell.cells.values()[0].rec.breaker = true
	_settle()
	ok(c.rec.link.dirt == c.good.link.dirt and c.rec.sectors.a.breaker and small.rec.breaker, "and up again when the other has mended them")
	_alike("cell")
	# Closed lanes: paving, the road crew and anybody's cones.
	h.traffic.closed[17] = 42.0
	_settle()
	ok(j.traffic.closed.get(17) == 42.0, "a lane closed by one is closed for all")
	h.traffic.closed.erase(17)
	_settle()
	ok(j.traffic.closed.is_empty(), "and opens for all")
	_alike("lanes")


## Somebody comes when a lot has been done.
func _late(dir: String) -> void:
	var h: City = sides[0]
	h.water.net.turn(11, 0.0)
	h.world.grid.set_out("job", [2], [])
	h.radio.net.sites[0].rec.air.filter = 0.9
	(sides[1] as City).traffic.closed[5] = 10.0
	_settle()
	var s := City.new(3, dir)
	s.water.net.turn(99, 0.0)
	h.works.facts.host_takes(1, [])
	s.works.facts.load_(_wire(h.works.facts.snapshot()))
	sides.append(s)
	_alike("one who comes late has it all")
	ok(s.water.net.opening(99) == 1.0, "and nothing that the host does not have")
	ok(s.world.grid.live == h.world.grid.live, "with the same lights out")
	var was := sent
	_settle()
	ok(sent == was, "and that by itself is not news to anybody")


## Two hands on one thing, before either has heard of the other.
func _at_once() -> void:
	var h: City = sides[0]
	var a: City = sides[1]
	var b: City = sides[2]
	a.water.net.turn(60, 0.0)
	b.water.net.turn(60, 0.5)
	h.water.net.turn(60, 0.25)
	_settle()
	_alike("three who turn one valve at once end up alike")
	a.water.net.turn(60, 0.75)
	_beat()
	a.water.net.turn(60, 0.9)
	b.water.net.turn(60, 0.1)
	_settle()
	_alike("and when one of them goes on turning")
	h.water.net.turn(60, 1.0)
	_settle()
	_alike("and when it is open again")


## A trade that resets the whole of it after a job leaves the others' work alone.
func _put_back() -> void:
	var h: City = sides[0]
	var a: City = sides[1]
	h.water.net.turn(70, 0.0)
	a.water.net.turn(71, 0.0)
	_settle()
	a.water.net.reset()
	a.works.facts.put_back("water")
	_settle()
	ok(h.water.net.opening(70) == 0.0 and a.water.net.opening(70) == 0.0 and h.water.net.opening(71) == 1.0, "one job's clearing up leaves another's valve shut")
	_alike("clearing up")


func _leaves() -> void:
	var h: City = sides[0]
	var b: City = sides[2]
	b.traffic.closed[31] = 5.0
	b.world.grid.set_out("job", [], [8])
	b.world.grid.set_head(12, 2)
	b.power.swapped[12] = 2
	h.traffic.closed[32] = 6.0
	_settle()
	sides.erase(b)
	_post(1, 0, h.works.facts.gone(3))
	_settle()
	ok(not h.traffic.closed.has(31) and h.traffic.closed.has(32) and not h.world.grid._out.has("job@3"), "whoever leaves opens their lane and their lights come on")
	ok(h.world.grid.head(12) == 2, "but the lamp they fitted stays")
	_alike("after one has left")
	b.free_all()


## Anything, in any order, at any time.
func _chance() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 400:
		var s: City = sides[r.randi() % sides.size()]
		match r.randi() % 6:
			0: s.water.net.turn(r.randi() % 6, [0.0, 0.5, 1.0][r.randi() % 3])
			1: s.traffic.closed[r.randi() % 4] = float(r.randi() % 50)
			2: s.traffic.closed.erase(r.randi() % 4)
			3: s.world.grid.set_fault(r.randi() % 200, r.randi() % 4)
			4: s.radio.net.sites[r.randi() % 3].rec.air.filter = r.randf()
			5: s.radio.net.sites[r.randi() % 3].renew("air")
		if r.randf() < 0.5:
			_beat()
	_settle()
	_alike("after 400 things done by two at random")


# ---------------------------------------------------------------- what stands in the street

## Sends a scene to the other side as the network would. How many shapes and materials had to be asked for.
func _send(from: Show, roots: Array, to: Shown, first: bool) -> int:
	var d := from.changes(roots)
	if first:
		to.put(_wire(from.all()))
	else:
		to.drop(_wire(d.gone))
		to.put(_wire(d.new))
		to.move(_wire(d.rest), true)
		to.move(_wire(d.going), true)
	var n := 0
	while true:
		var ask := to.ask()
		if ask.is_empty():
			return n
		for k: String in ask:
			n += 1
			var q: Array = _wire([k, from.pack(k)])
			to.got(q[0], q[1])
	return n


func _scenes() -> void:
	var a := Node3D.new()
	add_child(a)
	a.position = Vector3(100, 0, 50)
	var to := Shown.new()
	add_child(to)
	var show_ := Show.new()
	# Plain things: a cone, a sign with words, a lamp, a crowd of one shape.
	var cone := WorkZone.cone()
	a.add_child(cone)
	var sign_ := WorkZone.sign_("ahead")
	a.add_child(sign_)
	sign_.position.x = 4.0
	var own := MeshInstance3D.new()
	own.mesh = BoxMesh.new()
	(own.mesh as BoxMesh).size = Vector3(1, 2, 3)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.2, 0.4, 0.6)
	paint.albedo_texture = ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	own.material_override = paint
	a.add_child(own)
	var patch := RoadPatch.make(a, Transform3D(Basis.IDENTITY, Vector3(100, 0, 55)), 71)
	var strip := RoadStrip.make(a, PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 20)]), [0.0], Color.WHITE)
	var panel := RoadPanel.make(a, Transform3D(Basis.IDENTITY, Vector3(90, 0, 50)), Vector2(0.6, 3.0))
	var slot := RoadSlot.make(a, [PackedVector3Array([Vector3(0, 0, 0), Vector3(3, 0, 0)])], RoadSlot.LOOP)
	var who := Human.make(5, "worker")
	a.add_child(who)
	var hose := HoseLine.new()
	a.add_child(hose)
	hose.points.append(Vector3(100, 0, 52))
	hose._redraw(Vector3(104, 0, 52))
	var smoke := TrashFx.stream(a, Vector3(0, 1, 0), "smoke")
	smoke.emitting = true
	await get_tree().process_frame
	var asked := _send(show_, [a], to, true)
	await get_tree().process_frame
	print("%d nodes, %d shapes and materials asked for" % [to.nodes.size(), asked])
	ok(to.wants.is_empty() and to._states.is_empty(), "all that was asked for has come")
	ok(_same(show_, to), "the scene stands on the other side as it does here")
	var box: MeshInstance3D = to.nodes[int(own.get_instance_id())]
	ok(box.mesh is BoxMesh and box.mesh.size == Vector3(1, 2, 3) and box.material_override.albedo_color == paint.albedo_color and box.material_override.albedo_texture != null, "a box keeps its size, its color and its picture")
	ok(box.global_position.is_equal_approx(own.global_position), "in the same place")
	var hole: RoadPatch = to.nodes[int(patch.get_instance_id())]
	ok(hole.deep == patch.deep and hole.dirt == patch.dirt, "a pothole is the same one")
	ok((to.nodes[int(who.get_instance_id())] as Human).role == "worker", "a person is the same person")
	var line: MeshInstance3D = to.nodes[int(hose.get_instance_id())]
	ok(line.mesh.get_aabb().size.x > 3.9 and (line.material_override as StandardMaterial3D).albedo_color == hose._mat.albedo_color, "a hose lies where it was laid")
	ok((to.nodes[int(smoke.get_instance_id())] as GPUParticles3D).emitting, "and what smokes there smokes here")
	hose.set_process(false)
	hose.set_physics_process(false)
	var quiet := show_.changes([a])
	ok(quiet.new.is_empty() and quiet.gone.is_empty() and quiet.going.is_empty(), "nothing more is sent while nothing moves")
	# Work on it.
	for i in 300:
		patch.blow(patch.worst(patch.dirt, true), 1.0 / 60.0)
	for i in 60:
		strip.spray(Vector3(100, 0, 50 + i * 0.05), Vector3(0, 0, 1), 0.05)
	panel.lay(true)
	panel.spray(Vector3(90, 0, 50), 0.5)
	slot.work("saw", Vector3(100.5, 0, 50), 0.5)
	own.position.z = 7.0
	var gone := int(cone.get_instance_id())
	cone.queue_free()
	_send(show_, [a], to, false)
	await get_tree().process_frame
	_send(show_, [a], to, false)
	ok(hole.dirt == patch.dirt and hole.clean() > 0.5, "the hole is blown out there as well: %.2f" % hole.clean())
	ok((to.nodes[int(strip.get_instance_id())] as RoadStrip)._strokes == strip._strokes, "the paint is where it was sprayed")
	var plate: RoadPanel = to.nodes[int(panel.get_instance_id())]
	ok(plate.coat == panel.coat and plate._plate.visible, "the template lies there with its paint")
	ok((to.nodes[int(slot.get_instance_id())] as RoadSlot).stage == slot.stage, "the saw cut is as long")
	ok(is_equal_approx(box.position.z, 7.0), "what was moved has moved")
	ok(not to.nodes.has(gone), "and what was picked up is gone")
	a.queue_free()
	to.queue_free()
	await get_tree().process_frame
	await _trucks()
	_refuse()


func _same(from: Show, to: Shown) -> bool:
	var sum := 0
	for id: int in from._was:
		if not to.nodes.has(id) or from._was[id][2] != [] and to.nodes[id].get_meta("kind") != from._was[id][2][0]:
			return false
		var st: Array = from._was[id][2]
		if not st.is_empty() and st[0] == "mesh":
			var a: Mesh = instance_from_id(id).mesh
			var b: Mesh = to.nodes[id].mesh
			if b == null or a.get_surface_count() != b.get_surface_count() or not a.get_aabb().is_equal_approx(b.get_aabb()):
				print("      ", a, " is not ", b)
				return false
			sum += 1
	return sum > 0


## The vehicles that are not in the traffic, whole.
func _trucks() -> void:
	for kind: String in TrashModels.KINDS + ["paver", "roller"]:
		var n: Node3D
		if kind in TrashModels.KINDS:
			n = TrashRig.make(kind)
		else:
			n = Node3D.new()
			var mi := MeshInstance3D.new()
			mi.mesh = RigModels.mesh(kind)
			n.add_child(mi)
		add_child(n)
		var to := Shown.new()
		add_child(to)
		var show_ := Show.new()
		var asked := _send(show_, [n], to, true)
		ok(to.wants.is_empty() and _same(show_, to), "%s stands on the other side, %d nodes, %d asked for" % [kind, to.nodes.size(), asked])
		n.position = Vector3(3, 0, 4)
		_send(show_, [n], to, false)
		ok(to.nodes[int(n.get_instance_id())].position.is_equal_approx(n.position), "%s drives on" % kind)
		n.queue_free()
		to.queue_free()
		await get_tree().process_frame


## Nothing but shapes and paint is ever made from what comes over the network.
func _refuse() -> void:
	var to := Shown.new()
	add_child(to)
	for c: String in ["GDScript", "PackedScene", "Shader", "Node", "FileAccess", "AudioStreamWAV"]:
		ok(not Show.allowed(c), "a %s is not made on somebody's word" % c)
	ok(to._build({"class": "GDScript", "props": {}}) == null, "and nothing comes of it")
	var m: Resource = to._build({"shader": "user://x.gdshader", "params": {}})
	ok(m is ShaderMaterial and m.shader == null, "a shader is only taken from the game itself")
	ok(to._find("res://scripts/game.gd") == null and to._find("res://../x.png") == null, "and so is a picture")
	var l := Ledger.new()
	var t := {}
	l.table("t", func() -> Dictionary: return t, Ledger.into(t))
	l.me = 2
	l.hear([["t", 1, 5, 1], ["none", 1, 1, 1], ["t"], 7, null])
	ok(t == {1: 5}, "nonsense is passed over")
	to.queue_free()
