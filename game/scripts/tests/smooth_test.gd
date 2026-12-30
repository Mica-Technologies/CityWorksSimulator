extends Node3D
## Movement between the steps of the physics, without a window:
##   godot --headless --path game res://scenes/smooth_test.tscn -- --test
## A body moves by the same amount in every picture at any frame rate, is in its true place in every step, and is at
## once where it is put. The same for the truck and the player themselves, for what comes over the network, and every
## signal still runs ten times a second though they take turns.

const SPEED := 20.0

var fails := 0
var checks := 0


## Goes straight ahead and turns, a step at a time.
class Mover:
	extends CharacterBody3D
	var smooth := Smooth.make(self)
	var v := SPEED
	var turn := 0.0
	var off := 0.0                    # how far it ever was from its true place at the start of a step
	var _true := Vector3.INF
	func _physics_process(delta: float) -> void:
		if _true != Vector3.INF:
			off = maxf(off, position.distance_to(_true))
		position.z -= v * delta
		rotation.y += turn * delta
		_true = position


## Level ground everywhere.
class Flat:
	extends World
	func _process(_d: float) -> void:
		pass
	func ground(_p: Vector3, _y := 0.0, _top := 300.0) -> float:
		return 0.0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	process_priority = 1000           # it looks when everything has moved
	check(ProjectSettings.get_setting("physics/common/physics_jitter_fix") == 0.0, "the engine does not shift the steps about by itself")
	for fps: int in [144, 120, 75, 45]:
		await _even(fps)
	await _put()
	await _truck()
	await _on_foot()
	_glide()
	_signals()
	await _from_afar()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## How far the steps between pictures are from even, on average and at worst.
func _watch(n: Node3D, v: Callable, pictures: int) -> Vector2:
	var sum := 0.0
	var most := 0.0
	await get_tree().process_frame
	await _after()
	var was := n.global_position
	for i in pictures:
		await _after()
		var off := absf(n.global_position.distance_to(was) / (float(v.call()) * get_process_delta_time()) - 1.0)
		was = n.global_position
		sum += off / pictures
		most = maxf(most, off)
	return Vector2(sum, most)


signal drawn
func _after() -> void:
	await drawn


func _process(_d: float) -> void:
	drawn.emit()


func _even(fps: int) -> void:
	Engine.max_fps = fps
	var m := Mover.new()
	m.turn = 1.0
	add_child(m)
	for i in 20:
		await get_tree().process_frame
	var on := await _watch(m, func() -> float: return SPEED, 120)
	check(on.y < 0.03, "%d pictures a second: every step is even (%.1f%% off, %.1f%% at worst)" % [fps, on.x * 100.0, on.y * 100.0])
	check(m.off < 0.001, "%d: every step of the physics starts from the true place (%.4f m)" % [fps, m.off])
	Smooth.on = false
	var off := await _watch(m, func() -> float: return SPEED, 120)
	Smooth.on = true
	check(off.x > on.x + 0.1, "%d: and without it they are not (%.0f%%)" % [fps, off.x * 100.0])
	m.queue_free()


## Put somewhere else, it is there in the next picture and nowhere in between.
func _put() -> void:
	Engine.max_fps = 144
	var m := Mover.new()
	add_child(m)
	for i in 12:
		await get_tree().process_frame
	for how: String in ["picture", "step"]:
		for i in 7:
			var to := Vector3(500.0 * (i + 1), 3.0, -40.0)
			await (get_tree().process_frame if how == "picture" else get_tree().physics_frame)
			m.transform = Transform3D(Basis(Vector3.UP, 2.0), to)
			var astray := 0
			for k in 6:
				await _after()
				astray += int(absf(m.position.x - to.x) > 0.001 or absf(m.rotation.y - 2.0) > 0.001 or m.position.z > to.z + 0.001 or m.position.z < to.z - 2.5)
			check(astray == 0, "put down in a %s: it is there at once (%d astray)" % [how, astray])
	m.v = 0.0
	for i in 12:
		await get_tree().process_frame
	var still := m.transform
	await _after()
	check(m.transform == still and m.smooth._from == m.smooth._to, "at a stand it rests")
	# A little nudge is taken too.
	m.position.x += 0.05
	await _after()
	check(is_equal_approx(m.position.x, still.origin.x + 0.05), "a nudge is kept")
	m.queue_free()


func _truck() -> void:
	var w := Flat.new()
	add_child(w)
	var y := Truck.new()
	y.world = w
	add_child(y)
	var p := Player.new()
	add_child(p)
	GameState.player = p
	y.put(Vector3(0, 0, 0), Vector3.FORWARD)
	y.get_in(p)
	y.speed = 20.0
	Engine.max_fps = 120
	Input.action_press("forward")
	for i in 20:
		await get_tree().process_frame
	var e := await _watch(y, func() -> float: return y.speed, 120)
	check(e.y < 0.03, "the truck moves evenly (%.1f%% at worst)" % [e.y * 100.0])
	e = await _watch(p.cam, func() -> float: return y.speed, 120)
	check(e.y < 0.03, "and so does the view from its seat (%.1f%%)" % [e.y * 100.0])
	check(p.cam.global_position.distance_to(y.global_transform * y.eyes) < 0.001, "which stays in the seat")
	y.put(Vector3(800, 0, 200), Vector3.RIGHT)
	await _after()
	check(y.global_position.distance_to(Vector3(800, 0, 200)) < 0.4 and p.cam.global_position.distance_to(y.global_transform * y.eyes) < 0.001, "put down across the city, it and the view are there")
	Input.action_release("forward")
	y.speed = 0.0
	y.get_out()
	check(p.global_position.distance_to(y.global_position) < 4.0, "and so is the driver who gets out")
	y.queue_free()
	p.queue_free()
	w.queue_free()
	await get_tree().process_frame


func _on_foot() -> void:
	var p := Player.new()
	add_child(p)
	p.set_physics_process(false)
	p.global_position = Vector3(5, 1, 5)
	await _after()
	p.face(1.2)
	await _after()
	check(is_equal_approx(p.rotation.y, 1.2), "the player on foot turns with the mouse, at once")
	p.queue_free()


## Word of another player's truck comes fifteen times a second and not quite on time.
func _glide() -> void:
	var g := Glide.make(Transform3D.IDENTITY, 1.2)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var t := 0.0
	var next := 0.0
	var worst := 0.0
	var was := 0.0
	for i in 1200:
		t += 1.0 / 120.0
		if t >= next:
			next = t + 1.0 / 15.0 + r.randf_range(-0.008, 0.008)
			g.aim(Transform3D(Basis.IDENTITY, Vector3(t * SPEED, 0, 0)))
		var x := g.step(1.0 / 120.0).origin.x
		if i > 240:
			worst = maxf(worst, absf((x - was) * 120.0 / SPEED - 1.0))
		was = x
	check(worst < 0.45, "another player's truck keeps its pace (%.0f%% off at worst)" % [worst * 100.0])
	check(absf(was - t * SPEED) < SPEED * 0.12, "and is not far behind (%.1f m)" % [t * SPEED - was])
	for i in 60:
		g.step(1.0 / 60.0)
	g.aim(g.goal)
	for i in 60:
		g.step(1.0 / 60.0)
	check(g.at.origin.distance_to(g.goal.origin) < SPEED * 0.03 and g.there(), "it comes to rest")


func _signals() -> void:
	var map := Maps.find(GameState.map_id)
	if map.is_empty():
		return
	var net: Dictionary = Streets.read(map.dir)
	var s := Signals.new()
	s.set_process(false)
	add_child(s)
	s.setup(net, 36000.0)
	for q in s.sites.slice(0, 30):
		q.awake = true
		q.visited = true
		q.ctl.power_up()
		s.awake.append(q)
	s.focus = Vector3(1e6, 0, 0)
	s._look = 1e9
	var from := s.awake.map(func(q: SignalSite) -> float: return q.ctl.clock)
	var most := 0
	for i in 1200:
		var before: int = s._turn
		s._process(1.0 / 120.0)
		most = maxi(most, s._turn - before)
	var bad := 0
	for i in s.awake.size():
		var gone := fposmod(s.awake[i].ctl.clock - float(from[i]), 86400.0)
		bad += int(absf(gone - 10.0) > 0.25)
	check(bad == 0, "every signal has run ten seconds in ten seconds (%d have not)" % bad)
	check(absf(fposmod(s.clock - 36000.0, 86400.0) - 10.0) < 0.15, "and so has the clock (%.2f)" % (s.clock - 36000.0))
	check(most <= 4, "never more than a few in one picture (%d of %d)" % [most, s.awake.size()])
	s.queue_free()
	_slowly(net)
	_side_by_side(net)


## A shut cabinet with nobody near it is looked at less often. What another player does to it still shows from across
## the street: it goes the way it comes over the network, and the camera stands sixty meters off.
func _from_afar() -> void:
	Engine.max_fps = 60
	var map: Dictionary = Maps.all()[0]
	var theirs: SignalSite
	var mine: SignalSite
	for d: Dictionary in Streets.read(map.dir).signals:
		theirs = SignalSite.new(d.duplicate(true), 36000.0)
		if not theirs.cab.battery.is_empty():
			mine = SignalSite.new(d.duplicate(true), 36000.0)
			break
	if not mine:
		check(false, "a signal with a battery cabinet")
		return
	var c := Cabinet3D.new(mine)
	add_child(c)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = c.global_position + Vector3(60, 2, 0)
	cam.make_current()
	await get_tree().create_timer(0.7).timeout
	check(not c._close and c._in == null, "nobody is at the cabinet")
	theirs.cab.utility = false
	theirs.cab.sw.police_flash = true
	for i in 600:
		theirs.tick()
	check(theirs.cab.mode == Cabinet.FLASH and theirs.cab.source() == "battery", "theirs flashes on its battery")
	Share.into_site(mine, Share.site(theirs))
	c.follow([false, true])
	await get_tree().create_timer(0.7).timeout
	check(mine.cab.mode == Cabinet.FLASH, "the signal here flashes too")
	check(absf(c._police.rotation.y - deg_to_rad(125.0)) < 0.01, "the police panel stands open (%.2f)" % c._police.rotation.y)
	check(c._batt.text.begins_with("ON BATT"), "the battery cabinet says that it carries the signal (%s)" % c._batt.text)
	check(c._lamps.all(func(q: Array) -> bool: return q[0].emission_enabled == q[1].call()), "the lamps outside are as theirs")
	check(c._toggles.all(func(t: Array) -> bool: return absf(t[0].rotation.y - (-0.6 if t[1].call() else 0.6) * t[2]) < 0.05), "and so are the police switches")
	c.follow([true, true])
	await get_tree().create_timer(1.2).timeout
	check(absf(c._door.rotation.y - deg_to_rad(118.0)) < 0.01 and c._in != null, "the big door stands open, with everything in it")
	c.follow([false, false])
	theirs.cab.utility = true
	theirs.cab.sw.police_flash = false
	theirs.tick()
	Share.into_site(mine, Share.site(theirs))
	await get_tree().create_timer(1.5).timeout
	check(absf(c._door.rotation.y) < 0.01 and absf(c._police.rotation.y) < 0.01 and c._in == null, "both are shut again")
	check(c._batt.text.begins_with("READY") and c._lamps.all(func(q: Array) -> bool: return q[0].emission_enabled == q[1].call()), "and it is back on the city's power (%s)" % c._batt.text)
	c.queue_free()
	cam.queue_free()


## Signals that only run, and are neither drawn nor sent to sleep.
class Unseen:
	extends Signals
	func refresh(_all := false) -> void:
		pass


## After a jump across the map the signals run forward on several threads. Each comes out just as it does alone.
func _side_by_side(net: Dictionary) -> void:
	var made := []
	for way in 2:
		var s := Unseen.new()
		s.set_process(false)
		add_child(s)
		s.setup(net, 36000.0)
		for q: SignalSite in s.sites.slice(0, 40):
			q.awake = true
			q.ctl.power_up()
			q.catch_up = 900
			q.ctl.clock = 36000.0 - 90.0
			s.awake.append(q)
			s._pending.append(q)
		Dice.again(11)
		if way == 0:
			s.finish()
		else:
			for q: SignalSite in s._pending:
				var luck := RandomNumberGenerator.new()
				luck.seed = Dice.city.randi()
				s.run_ahead(q, 5000, luck)
		made.append(s.awake.map(func(q: SignalSite) -> String:
			var c := q.ctl
			return var_to_str([q.catch_up, q.cab.mode, c.state, c.state_t, c.clock, c.phase, c.iv, c.t, c.green_t, c.max_t, c.lc, c.offset, c.ped, c.ped_t, c.call, c.out, c.log, c.detectors, q.cab.volts])))
		var idle := s.awake.filter(func(q: SignalSite) -> bool: return q.catch_up > 0 or q.ctl.state != Controller.RUN).size()
		check(idle == 0, "%s: every signal runs (%d do not)" % [["side by side", "one after the other"][way], idle])
		s.queue_free()
	var other := range(made[0].size()).filter(func(i: int) -> bool: return made[0][i] != made[1][i]).size()
	check(made[0].size() == 40 and other == 0, "on several threads each signal comes out as it does alone (%d do not)" % other)


## A slow computer runs only a few steps of them forward in a picture. The signal ahead still comes on in seconds, though
## many others came awake with it, and all of them do in the end and keep the city's time.
func _slowly(net: Dictionary) -> void:
	var s := Signals.new()
	s.set_process(false)
	add_child(s)
	s.setup(net, 36000.0)
	s.ahead = 0
	s._look = 1e9
	var many := s.sites.slice(0, 30)
	var last: SignalSite = many[-1]
	s.focus = last.at
	for q: SignalSite in many:
		q.awake = true
		q.visited = true
		q.ctl.power_up()
		q.catch_up = 900
		q.ctl.clock = 36000.0 - 90.0
		s.awake.append(q)
		s._pending.append(q)
	for i in 300:
		s._process(1.0 / 30.0)
	check(last.catch_up == 0 and last.ctl.state == Controller.RUN, "the signal ahead is on after ten seconds (%d steps to go)" % last.catch_up)
	for i in 6000:
		s._process(1.0 / 30.0)
	var left := many.filter(func(q: SignalSite) -> bool: return q.catch_up > 0).size()
	check(left == 0, "and all the others after a while (%d are not)" % left)
	var off := many.map(func(q: SignalSite) -> float: return absf(q.ctl.clock - s.clock))
	check(off.max() < 0.15, "and they keep the city's time (%.2f s off)" % off.max())
	s.queue_free()
