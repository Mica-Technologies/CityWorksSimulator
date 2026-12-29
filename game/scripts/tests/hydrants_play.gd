class_name HydrantsPlay
extends RefCounted
## The hydrants of a city: that the color of each is the class a flow test finds, that they stand where the map has them, that
## one near the eye is drawn once and not twice, and what is on them while the water department and a sweeper's crew work.
## Run with --auto=hydrants. In a window, --pics=1 takes pictures of the work.

var t: Node
var g: Game
var w: WaterTrade
var hy: Hydrants
var cam: Camera3D


func _init(test: Node) -> void:
	t = test
	g = test.game
	w = g.water
	hy = g.main.world.hydrants


func call_() -> void:
	t.ok(hy != null, "the city has hydrants")
	_colors()
	_places()
	await _close()
	for k: String in ["flow_test", "hydrant_hit", "hydrant_seat", "rusty", "valve_shut", "curb_shut"]:
		await _work(k)


func _colors() -> void:
	var n := WaterNet.new()
	n.setup(g.main.world.net)
	var classes := [0, 0, 0, 0]
	var wrong := 0
	for h in n.hydrants.size():
		classes[hy.shows(h)] += 1
		if h % 7:
			continue
		# As the trade does it: the pressure at rest, the next one wide open, and the pressure then.
		var p := int(n.hydrants[h][5])
		var next := n.partner(h)
		var rest := n.psi(p, n.hydrants[h][1])
		n.hyd_open[next] = 1.0
		var found := WaterNet.class_of(WaterNet.at_twenty(rest, n.psi(p, n.hydrants[h][1]), n.flow(next)))
		n.hyd_open.erase(next)
		wrong += int(found != hy.shows(h))
	t.ok(wrong == 0, "a flow test agrees with the color of a hydrant: %d do not" % wrong)
	print("  light blue %d, green %d, orange %d, red %d" % classes)
	t.ok(WaterNet.class_of(1500.0) == 0 and WaterNet.class_of(1499.0) == 1 and WaterNet.class_of(999.0) == 2 and WaterNet.class_of(499.0) == 3, "the classes begin at 1500, 1000 and 500 gallons a minute")
	for k in 4:
		t.ok(WaterTrade.CLASSES[k][1] == [1500.0, 1000.0, 500.0, 0.0][k], "%s is said the same in the guide" % WaterTrade.CLASSES[k][0])


func _places() -> void:
	var off := 0.0
	var lean := 0.0
	for h in hy.net.hydrants.size():
		var q := hy.place(h)
		var p := hy.net.hydrant_at(h)
		off = maxf(off, q.origin.distance_to(p))
		lean = maxf(lean, rad_to_deg(q.basis.y.angle_to(Vector3.UP)))
	t.ok(off < 0.03 and lean < 3.0, "they stand where the map has them: %.3f m off, %.1f degrees out of plumb at most" % [off, lean])


func _close() -> void:
	var h := hy.net.hydrants.size() / 2
	var p := hy.net.hydrant_at(h)
	await _go(p)
	var was: int = GameState.g_detail
	GameState.g_detail = 2
	hy.look(p)
	t.ok(hy._on.has(h) and _sunk(h), "one near the eye is drawn in full, and its square leaves it out")
	g.main.world.set_shown("hydrant", p, false)
	hy.look(p)
	t.ok(not hy._on.has(h) and _sunk(h), "one that is taken away is drawn by neither")
	g.main.world.set_shown("hydrant", p, true)
	hy.look(p)
	t.ok(hy._on.has(h) and _sunk(h), "and it is back when it is put back")
	hy.look(p + Vector3(500, 0, 0))
	t.ok(not hy._on.has(h) and not _sunk(h), "from far off its square draws it again")
	GameState.g_detail = 0
	hy.look(p)
	t.ok(hy._on.is_empty(), "the lowest setting draws none in full")
	GameState.g_detail = was
	hy.wear(h, Hydrants.FRONT_OFF, Hydrants.UNTESTED)
	var c := hy.color(h)
	t.ok(roundi(c.r) == Hydrants.UNTESTED and roundi(c.a) & Hydrants.FRONT_OFF, "what is said to be off it is told to its square")
	hy.wear(h, 0)
	c = hy.color(h)
	t.ok(roundi(c.r) == hy.shows(h) and not (roundi(c.a) & Hydrants.FRONT_OFF), "and no longer after")


func _go(p: Vector3) -> void:
	g.player.global_position = p + Vector3(1.5, 0.1, 1.5)
	g.main.focus_on(p)
	for i in 600:
		await t.get_tree().process_frame
		if not hy._find(hy.at(p)).is_empty():
			return


## Whether its square leaves it out. Without a screen nothing keeps where it is drawn.
func _sunk(h: int) -> bool:
	var q := hy._find(h)
	if q.is_empty():
		return false
	if DisplayServer.get_name() == "headless":
		return hy._on.has(h) or g.main.world.grid and g.main.world.grid.hidden.has(World.gone_key("hydrant", hy.net.hydrant_at(h)))
	return (q[0] as MultiMeshInstance3D).multimesh.get_instance_transform(q[1]).basis.x.length() < 0.01


## A call, done by its walk-through, with a look at the hydrant after each step.
func _work(kind: String) -> void:
	Kit.reset()
	var j := w.make(kind)
	if not j.has("spot"):
		print("  no place here for %s" % kind)
		return
	w.take(j)
	await w.go_to(j)
	w.helper.turn(true)
	var hand := WaterTest.new(t)
	var c: WaterCoach = w.helper
	var h: int = j.info.hyd[0]
	var seen := {}
	var last := ""
	var same := 0
	var n := 0
	var end := Time.get_ticks_msec() + 150000
	while Time.get_ticks_msec() < end:
		await t.frames(4)
		c.refresh()
		if c.step.is_empty():
			continue
		if c.step.id != last:
			last = c.step.id
			same = 0
			n += 1
		same += 1
		if last == "report" or same > 24:
			break
		await hand._do(c)
		await t.frames(5)
		for o: int in j.info.hyd:
			for k: String in hy.gear._on.get(o, {}):
				seen[k] = true
		if roundi(hy.color(h).a) & Hydrants.OUT:
			seen["ring"] = true
		if hy.color(h).r == float(Hydrants.UNTESTED):
			seen["bare"] = true
		if GameState.args.has("pics") and same <= 2:
			await _pic(j, "%s_%02d_%s_%d" % [kind, n, last, same])
	t.ok(last == "report", "%s is done to the report (%s)" % [kind, last])
	for k: String in {"flow_test": ["bare", "wrench", "diffuser"], "hydrant_hit": ["ring"], "hydrant_seat": ["wrench"], "rusty": ["wrench"]}.get(kind, []):
		t.ok(seen.has(k), "%s: the %s is seen" % [kind, k])
	if last == "report":
		if kind == "flow_test":
			t.ok(roundi(hy.color(h).r) == w.right_class() and w.right_class() == hy.shows(h), "it is painted the color that it has in the city")
		w.close(kind)
	else:
		w.give_up()
	Kit.tool = "hands"
	await t.frames(12)
	t.ok(hy._worn.is_empty() and hy.gear._on.is_empty(), "%s: nothing is left on a hydrant after" % kind)


func _pic(j: Dictionary, name_: String) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 40.0
		cam.near = 0.05
		cam.attributes = g.main.sky.lens
		g.main.add_child(cam)
	var before := t.get_viewport().get_camera_3d()
	var spots: Array = [["", j.info.hyd[0]]]
	if j.kind == "flow_test":
		spots.append(["_next", j.info.hyd[1]])
	for q: Array in spots:
		var at := hy.place(q[1])
		cam.look_at_from_position(at * Vector3(-1.1, 1.25, -1.9), at * Vector3(0, 0.45, -0.25))
		if w.things.has("lid"):
			var l: Vector3 = w.things.lid.global_position
			cam.look_at_from_position(l + Vector3(1.2, 1.1, 1.0), l)
		cam.current = true
		await t.pic("hyd_" + name_ + q[0])
	if before:
		before.current = true
