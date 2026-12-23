class_name PerfTest
extends RefCounted
## What the game costs to run: the same places, hours, weather and seeds every time, with counts and times
## written to .tmp/perf/<label>.json. `--auto=perf` for all of them, `--quick=1` for three, `--only=a,b` for some,
## `--label=` names the file, `--quality=` picks the preset, `--seconds=` how long each is watched. `--who=1`
## adds what each script takes and `--draws=1` what each part of the picture takes. tools/perf.mjs compares two files.

const SCENES := ["downtown_evening", "arterial_drive", "hospital", "mall", "school", "shop", "tablet", "phone", "storm", "bucket_night", "paving", "radio_site", "console", "yard"]
const QUICK := ["downtown_evening", "arterial_drive", "hospital"]
const WARM := 3.0
const DRIVE_SPEED := 25.0           # metres a second along the arterial

var t: Node
var game: Game
var p: Player
var out := {}
var _first := Clock.new()
var _last := Clock.new()
var _each := Callable()             # moves things along while a scene is watched
var _vp: RID


## Runs before every script of the frame, or after all of them, and notes the time.
class Clock:
	extends Node
	var at := 0
	var fixed := 0
	func _process(_d: float) -> void:
		at = Time.get_ticks_usec()
	func _physics_process(_d: float) -> void:
		fixed = Time.get_ticks_usec()


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p


func call_() -> void:
	var a := GameState.args
	a.devices = "1"
	a.patient = "1"
	t.get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = t.get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	for c: Array in [[_first, -100000], [_last, 100000]]:
		c[0].process_priority = c[1]
		c[0].process_physics_priority = c[1]
		t.add_child(c[0])
	game.crashes.by_chance = false
	var list: Array = QUICK if a.has("quick") else SCENES
	if a.has("only"):
		list = str(a.only).split(",")
	var preset := Graphics.matches()
	for s: String in list:
		t.ok(has_method("_" + s), "there is a scene called " + s)
		if not has_method("_" + s):
			continue
		seed(7)
		game.main.traffic._rng.seed = 99
		game.peds._rng.seed = 99
		game._weather_t = 1.0e9
		_each = Callable()
		var began := Time.get_ticks_msec()
		var ready_: bool = await call("_" + s)
		t.ok(ready_, "%s is set up" % s)
		if not ready_:
			continue
		await _loaded()
		var r := {"load_ms": Time.get_ticks_msec() - began}
		await _wait(WARM)
		r.merge(await _watch(float(a.get("seconds", 10.0)) * (2.5 if s == "arterial_drive" else 1.0)))
		out[s] = r
		_say(s, r)
		if a.has("who"):
			await _who()
		if a.has("draws"):
			await _draws()
		if a.has("pics"):
			await t.pic("perf_" + s)
		if game.devices.busy():
			game.windows.close()
			game.devices.put_away()
		if p.truck:
			game.truck.set_physics_process(true)
			game.truck.speed = 0.0
			game.truck.get_out()
	if not a.has("quick") and not a.has("only"):
		out.chunks = _chunks()
	var label: String = a.get("label", ["low", "medium", "high", "ultra", "custom"][preset])
	var dir := ProjectSettings.globalize_path("res://").path_join("../.tmp/perf")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join(label + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"label": label, "preset": preset, "size": [1920, 1080], "card": RenderingServer.get_video_adapter_name(), "engine": Engine.get_version_info().string, "scenes": out}, "\t"))
	f.close()
	print("PERF written to .tmp/perf/%s.json" % label)


# ---------------------------------------------------------------- the places

func _set_time(hour: float, weather := 0) -> void:
	game.signals.clock = hour * 3600.0
	game.main.sky.hour = hour
	game.main.sky.weather = weather
	game.main.sky.settle()
	game.main.traffic.hour = hour


func _trade(id: String) -> void:
	if game.trade == id and id != "signal":
		return
	for c: Crew in game.crews.values():
		c.give_up()
	game.truck.set_cones(false)
	if id == "signal":
		GameState.trade = "signal"
		p.life = null
	await game.begin("practice") if id == "signal" else await game._begin_crew(game.crews[id], "practice")
	# The same street for its job every time.
	seed(7)
	if game.crews.has(id):
		game.crews[id]._rng.seed = 99


## On the sidewalk short of the stop line, looking over the junction.
func _corner(n: int, hour: float, weather := 0) -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(hour, weather)
	var town := game.signals.sites.filter(func(s: SignalSite) -> bool: return s.d.district == "downtown")
	var s: SignalSite = town[n]
	await game.arrive(s, false)
	var a: Dictionary = s.approaches[0]
	var h := Vector3(a.heading[0], 0, a.heading[1])
	var side := 0.0
	for l: Dictionary in a.lanes:
		side = maxf(side, l.o)
	var at := Vector3(a.stop[0], a.stop[1], a.stop[2]) - h * 26.0 + h.cross(Vector3.UP) * (side + 4.5)
	_stand(at, atan2(-h.x, -h.z), 0.03)
	return true


func _stand(at: Vector3, yaw: float, pitch := 0.0) -> void:
	at.y = game.main.world.ground(at, at.y, at.y + 2.5) + 0.05
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.face(yaw, pitch)


func _downtown_evening() -> bool:
	return await _corner(20, 17.2)


func _storm() -> bool:
	return await _corner(20, 17.2, SkyDome.STORM)


## Down the busiest long street, on rails: the same metres at the same speed whatever the frame rate.
func _arterial_drive() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(14.0)
	var tr: Traffic = game.main.traffic
	var way := _straight_way(tr, 1000.0)
	if way.is_empty():
		return false
	var pts: PackedVector3Array = way[0]
	var cum: PackedFloat32Array = way[1]
	await game._travel("the avenue", pts[0], false, func() -> Array: return [pts[0], (pts[1] - pts[0]).normalized()])
	game.truck.get_in(p)
	game.truck.set_physics_process(false)
	var s := [0.0]
	_each = func(d: float) -> void:
		s[0] = minf(s[0] + d * DRIVE_SPEED, cum[-1] - 1.0)
		var at := Traffic.along(pts, cum, s[0])
		game.truck.global_transform = Transform3D(Basis.looking_at(at[1], Vector3.UP), at[0])
		game.truck.speed = DRIVE_SPEED
	return true


## The lanes straight on from the busiest edge that has a kilometre of them.
func _straight_way(tr: Traffic, want: float) -> Array:
	var ids := range(tr.net.lanes.size()).filter(func(i: int) -> bool: return not tr.net.lanes[i].turn)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var x: float = tr.net.edges[int(tr.net.lanes[a].e)].vol
		var y: float = tr.net.edges[int(tr.net.lanes[b].e)].vol
		return x > y or x == y and a < b)
	for first: int in ids.slice(0, 400):
		var pts := PackedVector3Array()
		var seen := {}
		var l := tr.lane(first)
		var far := 0.0
		while l != null and not seen.has(l.id) and far < want:
			seen[l.id] = true
			pts.append_array(l.pts)
			far += l.length
			var on: Traffic.Lane = null
			for w: Dictionary in l.next:
				if w.mv == "T":
					pts.append_array(w.pts)
					far += w.length
					on = tr.lane(w.to)
					break
			l = on
		if far < want:
			continue
		var clean := PackedVector3Array([pts[0]])
		var cum := PackedFloat32Array([0.0])
		for q in pts:
			if q.distance_to(clean[-1]) > 0.5:
				cum.append(cum[-1] + q.distance_to(clean[-1]))
				clean.append(q)
		return [clean, cum]
	return []


## In a building, at a place of its plan, looking at another.
func _inside(id: String, from: Vector3, to: Vector3, hour := 11.0) -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(hour)
	return await _in_place(id, from, to)


func _in_place(id: String, from: Vector3, to: Vector3) -> bool:
	var pl: Premises.Place = game.main.premises.find(id)
	if pl == null:
		return false
	await game.visit(pl, false)
	await _until(func() -> bool: return pl.ready, 60.0)
	p.global_position = pl.at(from.x, from.y + 0.05, from.z)
	p.velocity = Vector3.ZERO
	var d := to - from
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	return pl.ready


func _hospital() -> bool:
	return await _inside("hospital", Vector3(26, 0, 37), Vector3(74, 0, 27))


func _mall() -> bool:
	return await _inside("mall", Vector3(33, 0, 35), Vector3(110, 0, 35))


func _school() -> bool:
	return await _inside("school", Vector3(78, 0, 28), Vector3(86, 0, 60))


func _shop() -> bool:
	return await _inside("signals", Vector3(17, 0, 35), Vector3(31, 0, 20))


func _yard() -> bool:
	await _trade("sanitation")
	_set_time(9.0)
	var pl: Premises.Place = game.main.premises.find("dpw")
	await game.visit(pl, false)
	return await _until(func() -> bool: return pl.ready, 60.0)


func _tablet() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(11.0)
	await game.arrive(game.signals.sites[0], false)
	game.windows._tab = "Map"
	game.windows.show_("tablet")
	await t.frames(20)
	return game.devices.slate.up


func _phone() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(11.0)
	await game.arrive(game.signals.sites[0], false)
	p.global_position += Vector3(0, 0.3, 14)
	await t.frames(10)
	game.devices.take_phone()
	game.devices.phone.show_app("Map")
	await t.frames(20)
	return game.devices.phone.up


func _paving() -> bool:
	await _trade("paving")
	_set_time(10.0)
	var w := game.paving
	Kit.reset()
	w.take(w.make("overlay"))
	await w.go_to(w.active)
	game.truck.set_cones(true)
	if not await _until(func() -> bool: return w.lay != null and not w.rigs.is_empty(), 20.0):
		return false
	# Swept and tacked already, so that the paver, the roller and their people are there.
	w.lay.dust.fill(0.0)
	w.lay.tack.fill(1.0)
	if not await _until(func() -> bool: return w.rigs.has("paver"), 20.0):
		return false
	w.get_on(w.rigs.paver)
	return w.riding != null


func _bucket_night() -> bool:
	await _trade("power")
	_set_time(21.5)
	var w := game.power
	var play := PowerTest.new(t)
	Kit.reset()
	w.take(w.make("light_lamp"))
	w.helper.turn(true)
	await t.frames(4)
	for i in 60:
		if game.truck.raised and not game.truck.moving():
			break
		w.helper.refresh()
		if w.helper.step.is_empty():
			break
		await play.obey(w.helper.step, "light_lamp")
		await t.frames(3)
	w.helper.turn(false)
	game.windows.close()
	_set_time(21.5)
	p.face(p.rotation.y + PI, -0.12)
	return game.truck.raised


func _radio_site() -> bool:
	await _trade("radio")
	_set_time(13.0)
	var w := game.radio
	Kit.reset()
	for i in 60:
		w.take(w.make("wet_jumper"))
		if w.active.get("where", "") == w.world.sites.keys()[0]:
			break
		w.give_up()
	if not w.active.has("where"):
		return false
	await w.go_to(w.active)
	return true


func _console() -> bool:
	await _trade("dispatch")
	_set_time(17.0)
	await game.go_to_base()
	var pl: Premises.Place = game.crew.base()
	if not await _until(func() -> bool: return pl.ready and not game.devices.desks.is_empty(), 60.0):
		return false
	game.crew.arrive()
	await t.frames(30)
	if p.target and p.target.info.has("computer"):
		p.use()
	await t.frames(60)
	var c := game.crew as DispatchTrade
	for k: String in ["crash_pole", "wires"]:
		c.answer(c.ring_in(k))
	return true


# ---------------------------------------------------------------- watching

func _until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await t.get_tree().process_frame
	return false


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await t.get_tree().process_frame


## Every square, building and lawn that is going to be there is there.
func _loaded() -> void:
	await t.frames(3)
	var w: World = game.main.world
	await _until(func() -> bool: return w.settled(1) and w.idle() and w._done.is_empty() and game.main.premises.settled() and w.grass.settled() and game.signals._pending.is_empty(), 60.0)


## What has joined the tree since the last frame, for the frames that come late.
var _added: Array[Node] = []

func _note(n: Node) -> void:
	_added.append(n)


func _tally() -> String:
	var by := {}
	for n in _added:
		if is_instance_valid(n) and n.get_parent() and not n.get_parent() in _added:
			var k := _name_of(n) if n.get_script() else n.get_class()
			k += " of " + (_name_of(n.get_parent()) if n.get_parent().get_script() else str(n.get_parent().name))
			by[k] = by.get(k, 0) + 1
	return str(by)


## Shaders made ready since the start: for the canvas, meshes, surfaces, draws and specializations.
static func _pipes() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(m: Performance.Monitor) -> int: return int(Performance.get_monitor(m)))


func _watch(seconds: float) -> Dictionary:
	var ms := PackedFloat32Array()
	var sum := {}
	var top := {}
	var n := 0
	var fixed := Engine.get_physics_frames()
	var fixed_us := 0.0
	var end := Time.get_ticks_usec() + int(seconds * 1.0e6)
	var was := Time.get_ticks_usec()
	var hits := 0
	var late := []
	var pipes := _pipes()
	_added.clear()
	t.get_tree().node_added.connect(_note)
	while was < end:
		await t.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - was) / 1000.0
		was = now
		ms.append(dt)
		if dt > 33.4:
			hits += 1
			if ms.size() > 1:
				var up: Array = game.main.premises.places.filter(func(q: Premises.Place) -> bool: return q.root != null and not q.ready).map(func(q: Premises.Place) -> String: return q.id)
				late.append([dt, (now - end) / 1.0e6 + seconds, " (building %s)" % ", ".join(up) if not up.is_empty() else "", "%d nodes in %s, pipelines %s" % [_added.size(), _tally(), range(5).map(func(i: int) -> int: return _pipes()[i] - pipes[i])]])
		_added.clear()
		pipes = _pipes()
		if _each.is_valid():
			_each.call(minf(dt / 1000.0, 0.1))
		# The scripts of the frame before: this runs ahead of this frame's.
		var row := {
			"script_ms": maxf(0.0, (_last.at - _first.at) / 1000.0),
			"draw_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(_vp) + RenderingServer.get_frame_setup_time_cpu(),
			"gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(_vp),
			"draws": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"shadow_draws": RenderingServer.viewport_get_render_info(_vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"tris": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		}
		if _last.fixed > _first.fixed:
			fixed_us = maxf(fixed_us, float(_last.fixed - _first.fixed))
		for k: String in row:
			sum[k] = sum.get(k, 0.0) + row[k]
			top[k] = maxf(top.get(k, 0.0), row[k])
		n += 1
	ms = ms.slice(1)
	var all := 0.0
	for x in ms:
		all += x
	ms.sort()
	var slow := ms.slice(int(ms.size() * 0.99))
	var low := 0.0
	for x in slow:
		low += x
	var r := {
		"frames": ms.size(), "frame_ms": all / ms.size(), "low1_ms": low / maxi(1, slow.size()), "worst_ms": ms[-1], "over_33ms": hits,
		"physics_script_ms_max": fixed_us / 1000.0, "physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"physics_steps": Engine.get_physics_frames() - fixed,
		"draws_max": top.draws, "tris_max": top.tris, "script_ms_max": top.script_ms,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"texture_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, "buffer_mb": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		"bodies": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
	}
	for k: String in sum:
		r[k] = sum[k] / n
	t.get_tree().node_added.disconnect(_note)
	late.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	if not late.is_empty():
		print("  LATE ", "\n        ".join(late.slice(0, 8).map(func(l: Array) -> String: return "%d ms at %.1f s%s, %s" % l)))
	return r


var _headed := false

func _say(s: String, r: Dictionary) -> void:
	const COLS := [["frame_ms", 2], ["low1_ms", 1], ["worst_ms", 0], ["script_ms", 2], ["draw_cpu_ms", 2], ["gpu_ms", 2], ["draws", 0], ["shadow_draws", 0], ["tris", 0], ["objects", 0], ["nodes", 0], ["orphans", 0], ["static_mb", 0], ["video_mb", 0], ["load_ms", 0]]
	if not _headed:
		_headed = true
		var head := "PERF " + "scene".rpad(17)
		for c: Array in COLS:
			head += str(c[0]).lpad(13)
		print(head)
	var line := "PERF " + s.rpad(17)
	for c: Array in COLS:
		line += String.num(r[c[0]], c[1]).lpad(13)
	print(line)


## How long a detailed square takes to make on a worker thread, and to put in on the main one.
func _chunks() -> Dictionary:
	var w: World = game.main.world
	var k := w.key_at(p.global_position)
	var made := []
	var put := []
	for i in 9:
		var q := k + Vector2i(i % 3 - 1, i / 3 - 1)
		if not w._far_index.has("%d_%d" % [q.x, q.y]):
			continue
		var t0 := Time.get_ticks_usec()
		var n := w._near_node(q)
		var t1 := Time.get_ticks_usec()
		t.add_child(n)
		for l: Dictionary in n.get_meta("labels"):
			n.add_child(w._label(l))
		put.append((Time.get_ticks_usec() - t1) / 1000.0)
		made.append((t1 - t0) / 1000.0)
		n.free()
	var mean := func(l: Array) -> float: return l.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxi(1, l.size())
	var r := {"make_ms": mean.call(made), "make_ms_max": made.max(), "put_ms": mean.call(put), "put_ms_max": put.max()}
	print("PERF a square of the map: %s" % [r])
	return r


# ---------------------------------------------------------------- where it goes

## What each script takes in a frame: every node's work is done here for a while instead, by the clock.
func _who() -> void:
	var list: Array[Node] = []
	var fixed: Array[Node] = []
	for n: Node in t.get_tree().root.find_children("*", "", true, false):
		if n == t or n is Clock or n.get_script() == null or not n.can_process():
			continue
		if n.is_processing() and n.has_method("_process"):
			list.append(n)
		if n.is_physics_processing() and n.has_method("_physics_process"):
			fixed.append(n)
	for n in list:
		n.set_process(false)
	var took := {}
	const FRAMES := 240
	for i in FRAMES:
		await t.get_tree().process_frame
		for n in list:
			if not is_instance_valid(n) or not n.is_inside_tree():
				continue
			var k: String = _name_of(n)
			var t0 := Time.get_ticks_usec()
			n._process(1.0 / 60.0)
			var d := Time.get_ticks_usec() - t0
			if not took.has(k):
				took[k] = [0, 0, 0]
			took[k][0] += d
			took[k][1] = maxi(took[k][1], d)
			took[k][2] += 1
	for n in list:
		if is_instance_valid(n):
			n.set_process(true)
	for n in fixed:
		if is_instance_valid(n):
			n.set_physics_process(false)
	for i in FRAMES / 2:
		await t.get_tree().physics_frame
		for n in fixed:
			if not is_instance_valid(n) or not n.is_inside_tree():
				continue
			var k: String = _name_of(n) + " (60 a second)"
			var t0 := Time.get_ticks_usec()
			n._physics_process(1.0 / 60.0)
			var d := Time.get_ticks_usec() - t0
			if not took.has(k):
				took[k] = [0, 0, 0]
			took[k][0] += d * 2
			took[k][1] = maxi(took[k][1], d)
			took[k][2] += 2
	for n in fixed:
		if is_instance_valid(n):
			n.set_physics_process(true)
	var names := took.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return took[a][0] > took[b][0])
	for k: String in names.slice(0, 16):
		print("  WHO %s  %.3f ms a frame, at most %.2f, %d of them" % [k.rpad(34), took[k][0] / 1000.0 / FRAMES, took[k][1] / 1000.0, roundi(took[k][2] / float(FRAMES))])


static func _name_of(n: Node) -> String:
	var s: Script = n.get_script()
	return str(s.get_global_name()) if s.get_global_name() != &"" else s.resource_path.get_file() + ":" + n.get_class()


## What each part of the picture adds: hidden one at a time.
func _draws() -> void:
	var w: World = game.main.world
	var parts := {}
	var add := func(k: String, n: Node) -> void:
		if not parts.has(k):
			parts[k] = []
		if n.visible:
			parts[k].append(n)
	for k: Vector2i in w._far:
		if w._far[k] is Node3D:
			add.call("far squares", w._far[k])
	for k: Vector2i in w._near:
		if w._near[k] is Node3D:
			for c: Node in w._near[k].get_children():
				if c is MultiMeshInstance3D:
					add.call("prefab " + _prefab(w, c), c)
					add.call("ALL prefabs", c)
				elif c is MeshInstance3D:
					add.call("near ground" if c.get_index() == 0 else ("near lines" if c.name == "Lines" else "near buildings"), c)
				elif c is Node3D and not c is StaticBody3D:
					add.call("street lights" if c.name == "Lights" or c.is_in_group("street_light") else "labels", c)
	for n: Node in game.main.get_children() + game.get_children():
		if n is Node3D and n != w and n != game and n != p and not n is WorldEnvironment:
			add.call(_name_of(n) if n.get_script() else n.get_class(), n)
	for k: Vector2i in w.grass._tiles:
		if w.grass._tiles[k] is Node:
			add.call("grass", w.grass._tiles[k])
	add.call("the sun", game.main.sky._sun)
	var base := await _count()
	var rows := []
	for k: String in parts:
		if parts[k].is_empty():
			continue
		for n: Node3D in parts[k]:
			n.visible = false
		var now := await _count()
		for n: Variant in parts[k]:
			if is_instance_valid(n):
				n.visible = true
		rows.append([k, base[0] - now[0], base[1] - now[1], base[2] - now[2], parts[k].size()])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("  DRAWS all: %d draws, %d triangles, %.2f ms" % base)
	for r: Array in rows.slice(0, 26):
		print("  DRAWS %s  %5d draws  %8d triangles  %.2f ms, %d nodes" % [str(r[0]).rpad(28), r[1], r[2], r[3], r[4]])


func _prefab(w: World, n: MultiMeshInstance3D) -> String:
	for k: String in w._prefabs:
		if w._prefabs[k] == n.multimesh.mesh:
			return k
	return "?"


func _count() -> Array:
	await t.frames(4)
	var a := [0.0, 0.0, 0.0]
	for i in 6:
		await t.frames(1)
		a[0] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) / 6.0
		a[1] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 6.0
		a[2] += RenderingServer.viewport_get_measured_render_time_gpu(_vp) / 6.0
	return a
