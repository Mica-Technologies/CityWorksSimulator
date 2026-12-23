class_name World
extends Node3D
## The ground, streets and buildings, loaded in squares around the player. Near squares have
## everything; beyond them each has a light version, out to the haze. Files are read and turned into
## meshes on worker threads; the main thread only adds the finished nodes, a few each frame.

const FAR_KEEP := 1.12

var info: Dictionary
## The street network: nodes, edges, lanes and signals, as the builder wrote it.
var net: Dictionary
var chunk := 200.0
var half := 5000.0
var focus := Vector3.ZERO
var foci := Foci.new()              # others, for whom only what is solid is kept
var far_distance := 3200.0
var grass := Grass.new()
var grid: PowerGrid                 # the power company's, where the map has one


## Lamps under a feeder that is down are out.
static func black_out(lamps: Node) -> void:
	if lamps.has_meta("grid"):
		return
	for l: Node3D in lamps.get_children():
		l.visible = not GameState.outages.any(func(o: Vector4) -> bool: return Vector2(l.position.x - o.x, l.position.z - o.y).length() < o.z)


var deep := false                   # nobody up here to see it: only what is right around is kept

var _near := {}        # key -> Node3D, or true while loading
var _far := {}
var _late := {}        # key -> what changed there meanwhile
var _done: Array = []  # finished on a thread, waiting to be added
var _lock := Mutex.new()
var _plain := {}       # key -> the same for a square that is only solid, round the others
var _far_index := {}   # key -> where its light version is in the file
var _seen_from := Vector3.INF       # where the focus was when the squares were last gone through
var _seen_with := Vector3i.ZERO
var _far_from := Vector3.INF         # and when the light ones were
var _far_file: FileAccess
var _far_lock := Mutex.new()
var _prefabs := {}     # name -> [Mesh, reach]
var _look := 0.0
var _shaded := []      # the lamps that throw shadows now
const LAMP_LAYER := 1 << 10
var _busy := 0
var _tasks: Array[int] = []
var _alive := true

## How far each kind of thing is drawn, where it is less than the near squares.
const REACH := {"basin": 90.0, "manhole": 90.0, "valve_box": 60.0, "hydrant": 160.0, "mailbox": 140.0, "bench": 160.0, "bin": 160.0, "bush": 200.0, "sign_stop": 260.0, "sign_post": 220.0, "bike_post": 130.0, "light_acorn": 420.0, "vault_grate": 90.0, "pad_one": 260.0}
## What the power company and the other crews can take down or put up.
const POSTS: Array[String] = ["pole_utility", "pole_single", "line_tx", "line_tx_big", "line_arm", "line_fuse", "line_recloser", "line_tie", "line_riser", "line_cap", "light_cobra", "light_acorn", "pad_one", "pad_three", "vault_grate", "substation",
	"hydrant", "manhole", "sign_stop"]


func setup(map: Dictionary) -> void:
	info = map
	chunk = map.chunk
	half = map.half
	Mats.setup()
	add_child(grass)
	UI.warm()
	net = Streets.read(map.dir)
	grid = PowerGrid.open(map.dir, self)
	if grid:
		var close := LightCloseup.new()
		close.grid = grid
		add_child(close)
	for name: String in net.far:
		var at := name.split("_")
		_far_index[Vector2i(int(at[0]), int(at[1]))] = net.far[name]
	_far_file = FileAccess.open(map.dir.path_join("far.bin"), FileAccess.READ)
	var pf := FileAccess.open(map.dir.path_join("prefabs.bin"), FileAccess.READ)
	for name: String in net.prefabs:
		var at: Array = net.prefabs[name]
		pf.seek(int(at[0]))
		var m := PackFile.open(pf.get_buffer(int(at[1]))).mesh([], {"flat": "house"} if name.begins_with("house") else {})
		_prefabs[name] = m
	for kind: String in ["sedan", "suv", "pickup", "van"]:
		_prefabs["car_" + kind] = Vehicles.mesh(kind)


func _exit_tree() -> void:
	_alive = false
	# Until the threads themselves have ended, not only their work: one that is still on its way out of
	# _load when this is freed brings the program down.
	for id: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()
	for d: Array in _done:
		if d[2]:
			for b: Node in d[2].get_meta("solids", []):
				b.free()
			d[2].free()
	for q: Array in _rising:
		for b: Node in q[2]:
			b.free()
	_rising.clear()
	_done.clear()
	_busy = 0


func key_at(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + half) / chunk), floori((p.z + half) / chunk))


## Whether everything close to the focus is in place.
func settled(ring := 1) -> bool:
	if _all_there(ring):
		return true
	_awaited = Engine.get_process_frames()
	return false


func _all_there(ring: int) -> bool:
	var k := key_at(focus)
	for j in range(-ring, ring + 1):
		for i in range(-ring, ring + 1):
			var q := k + Vector2i(i, j)
			if _far_index.has(q) and not (_near.get(q) is Node3D):
				return false
	return true


func idle() -> bool:
	return _busy == 0


func _process(delta: float) -> void:
	_add_some(3)
	_rise()
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		refresh()
		_lamp_shadows()
	if GameState.night > 0.05:
		var t := fposmod(Time.get_ticks_msec() / 1000.0, 3600.0)
		RenderingServer.global_shader_parameter_set("grid_time", t)
		for l: OmniLight3D in get_tree().get_nodes_in_group("cycling_light"):
			var h: Array = PowerGrid.HEADS[grid.head(l.get_meta("light"))]
			l.light_energy = h[5] * PowerGrid.cycle(grid.light_at(l.get_meta("light")), t)


## The squares near the player that are in place.
func near_squares() -> Array:
	return _near.keys().filter(func(k: Vector2i) -> bool: return _near[k] is Node3D)


## A square that is in place, or null.
func near_square(k: Vector2i) -> Node3D:
	return _near[k] if _near.get(k) is Node3D else null


## Something about the street lights or the lines of a square has changed: they are made again.
func relight(k: Vector2i, lines := false) -> void:
	var root: Variant = _near.get(k)
	if not root is Node3D:
		# On its way in from another thread, which may have looked before this: done once more when it is here.
		if root != null:
			var late: Dictionary = _late.get_or_add(k, {})
			late.lights = lines or late.get("lights", false)
		return
	var was: Node = root.get_node_or_null("Lights")
	if was:
		was.free()
	var n := grid.heads(k, _prefabs)
	n.name = "Lights"
	root.add_child(n)
	if lines:
		root.get_node("Lines").mesh = grid.wires(k)


## Takes away something the builder put up, or brings it back: a pole that is broken, a cabinet.
func set_shown(prefab: String, at: Vector3, on: bool) -> void:
	var id := "%s %d %d" % [prefab, roundi(at.x * 4.0), roundi(at.z * 4.0)]
	if on:
		grid.set_hidden(id, [])
	else:
		grid.set_hidden(id, [prefab, at])
	var k := key_at(at)
	var root: Variant = _near.get(k)
	if root != null and not root is Node3D:
		_late.get_or_add(k, {}).get_or_add("props", {})[id] = [prefab, at, on]
	if root is Node3D and root.has_node(prefab):
		_hide(root.get_node(prefab), at, on)


## The lettering over one place, such as the street names on a sign that has been knocked down: out of sight, or back.
## A square that is loaded meanwhile keeps to it.
var _bare: Array[Vector3] = []

func set_lettering(at: Vector3, on: bool) -> void:
	_bare = _bare.filter(func(p: Vector3) -> bool: return p.distance_squared_to(at) > 0.01)
	if not on:
		_bare.append(at)
	var roots: Array = _rising.map(func(q: Array) -> Node3D: return q[1])
	if _near.get(key_at(at)) is Node3D:
		roots.append(_near[key_at(at)])
	for root: Node3D in roots:
		for c in root.get_children():
			if c.has_meta("lettering") and _over(c.position, at):
				c.visible = on


static func _over(p: Vector3, at: Vector3) -> bool:
	return absf(p.x - at.x) < 0.3 and absf(p.z - at.z) < 0.3


## What changed in a square while it was being loaded.
func _catch_up(k: Vector2i) -> void:
	var late: Dictionary = _late.get(k, {})
	_late.erase(k)
	# Night may have fallen, or the power failed, while it was on its way.
	var lamps: Node3D = _near[k].get_node("Lamps")
	lamps.visible = GameState.night > 0.05
	black_out(lamps)
	if late.has("lights"):
		relight(k, late.lights)
	elif grid:
		_near[k].get_node("Lights").get_child(0).visible = GameState.night > 0.05
	for q: Array in late.get("props", {}).values():
		if _near[k].has_node(q[0]):
			_hide(_near[k].get_node(q[0]), q[1], q[2])


static func _hide(mmi: MultiMeshInstance3D, at: Vector3, on: bool) -> void:
	var data: PackedFloat32Array = mmi.get_meta("data")
	for i in data.size() / 16:
		var o := i * 16
		if absf(data[o + 3] - at.x) < 0.3 and absf(data[o + 11] - at.z) < 0.3:
			mmi.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(data[o], data[o + 4], data[o + 8]), Vector3(data[o + 1], data[o + 5], data[o + 9]), Vector3(data[o + 2], data[o + 6], data[o + 10])), Vector3(data[o + 3], data[o + 7], data[o + 11])) if on else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at - Vector3(0, 20, 0)))


## Only the lamps nearest the player throw shadows, and a lamp keeps its shadow until another is clearly nearer.
func _lamp_shadows() -> void:
	var most: int = [0, 4, 9][GameState.g_lamp_shadows] if GameState.night > 0.05 else 0
	var near := []
	if most > 0:
		for lamps: Node3D in get_tree().get_nodes_in_group("street_light"):
			for l: Node3D in lamps.get_children():
				if l is OmniLight3D and l.visible and l.shadow_caster_mask != 0xFFFFFFFF:
					var d: float = l.global_position.distance_to(focus) - (6.0 if l in _shaded else 0.0)
					if d < 75.0:
						near.append([d, l])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var now := near.slice(0, most).map(func(q: Array) -> OmniLight3D: return q[1])
	for l: Variant in _shaded:
		if is_instance_valid(l) and l not in now:
			l.shadow_enabled = false
	for l: OmniLight3D in now:
		l.shadow_enabled = true
	_shaded = now


func refresh() -> void:
	if net.has("lines"):
		net.lines.near(focus)
		for o in foci.list:
			net.lines.near(o.at)
	if not foci.list.is_empty() or not _plain.is_empty():
		_refresh_plain()
	var r := 1 if deep else GameState.view_chunks
	var fr := 0 if deep else ceili(far_distance / chunk)
	# Standing about, there is nothing new: every square within reach is there or on its way.
	if _seen_from.distance_squared_to(focus) < 64.0 and _seen_with == Vector3i(r, fr, foci.list.size()):
		return
	# Nor can more be sent for while so many are on their way.
	if _busy >= 12:
		return
	_seen_from = focus
	if _seen_with != Vector3i(r, fr, foci.list.size()):
		_far_from = Vector3.INF
	_seen_with = Vector3i(r, fr, foci.list.size())
	var at := key_at(focus)
	var want: Array = []
	for j in range(-r - 1, r + 2):
		for i in range(-r - 1, r + 2):
			var k := at + Vector2i(i, j)
			if not _near.has(k) and _far_index.has(k):
				var d := _distance(k)
				if d < r * chunk:
					want.append([d, k, true])
	for k: Vector2i in _near.keys():
		if _near[k] is Node3D and _distance(k) > (r + 0.6) * chunk:
			_leave(k)
			if _far.get(k) is Node3D:
				_far[k].visible = true
	# There are a thousand of the light ones, and out in the haze a few steps make no difference.
	if _far_from.distance_squared_to(focus) < 1600.0:
		fr = -1
	else:
		_far_from = focus
	for j in range(-fr, fr + 1):
		for i in range(-fr, fr + 1):
			var k := at + Vector2i(i, j)
			if not _far.has(k) and _far_index.has(k):
				var d := _distance(k)
				if d < far_distance:
					want.append([d + 300.0, k, false])
	for k: Vector2i in _far.keys() if fr >= 0 else []:
		if _far[k] is Node3D and _distance(k) > far_distance * FAR_KEEP:
			_far[k].queue_free()
			_far.erase(k)
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w in want:
		if _busy >= 12:
			_seen_from = Vector3.INF
			_far_from = Vector3.INF
			break
		_busy += 1
		(_near if w[2] else _far)[w[1]] = true
		_tasks.append(WorkerThreadPool.add_task(_load.bind(w[1], w[2]), w[0] < chunk))


## A square the player has left. Where somebody else is near, what is solid in it stays.
func _leave(k: Vector2i) -> void:
	var node: Node3D = _near[k]
	_near.erase(k)
	grass.drop(k)
	if not _plain.has(k) and _gap(k) < PLAIN_KEEP:
		_plain[k] = node
		for c in node.get_children():
			if not c is StaticBody3D:
				c.queue_free()
	else:
		node.queue_free()


# ---------------------------------------------------------------- round the others

const PLAIN := 200.0
const PLAIN_KEEP := 300.0

## Nobody looks at those squares here. People and wrecks in them need something to stand on, and no more is loaded.
func _refresh_plain() -> void:
	for o in foci.list:
		var at := key_at(o.at)
		for j in range(-2, 3):
			for i in range(-2, 3):
				var k := at + Vector2i(i, j)
				if _busy < 12 and not _plain.has(k) and not _near.has(k) and _far_index.has(k) and _apart(k, o.at) < PLAIN:
					_busy += 1
					_plain[k] = true
					_tasks.append(WorkerThreadPool.add_task(_load_plain.bind(k)))
	for k: Vector2i in _plain.keys():
		# Once the whole square is here there is no need of this one.
		if _plain[k] is Node3D and (_near.get(k) is Node3D or _gap(k) > PLAIN_KEEP):
			_plain[k].queue_free()
			_plain.erase(k)


func _load_plain(k: Vector2i) -> void:
	var node: Node3D = null
	if _alive:
		var f := _file(k)
		node = Node3D.new()
		node.set_meta("solids", _solids(k, f, f.instances()))
		node.set_meta("labels", [])
	_lock.lock()
	_done.append([k, true, node, true])
	_lock.unlock()


## From the nearest of the others to a square.
func _gap(k: Vector2i) -> float:
	var best := INF
	for o in foci.list:
		best = minf(best, _apart(k, o.at))
	return best


## From the focus to the nearest side of a square.
func _distance(k: Vector2i) -> float:
	return _apart(k, focus)


func _apart(k: Vector2i, p: Vector3) -> float:
	var x := k.x * chunk - half
	var z := k.y * chunk - half
	return Vector2(maxf(maxf(x - p.x, p.x - x - chunk), 0.0), maxf(maxf(z - p.z, p.z - z - chunk), 0.0)).length()


func _add_some(n: int) -> void:
	if _tasks.is_empty() and _done.is_empty():
		return
	_lock.lock()
	# Of the near squares only one in a frame: their ground goes to the physics as well.
	var some := []
	while some.size() < n and not _done.is_empty():
		some.append(_done.pop_front())
		if some[-1][1]:
			break
	_lock.unlock()
	# The pool keeps a task until somebody has waited for it.
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	for d: Array in some:
		_busy -= 1
		# Whether it is still wanted is for the next look round.
		_seen_from = Vector3.INF
		var k: Vector2i = d[0]
		if d[1]:
			d[2].visible = false
			add_child(d[2])
			_rising.append([k, d[2], d[2].get_meta("solids"), d[2].get_meta("labels").duplicate(), d.size() > 3])
		else:
			add_child(d[2])
			_far[k] = d[2]
			d[2].visible = not (_near.get(k) is Node3D)


## Squares that are in the tree, still out of sight, while what is solid in them and their lettering are put in: [square,
## node, bodies to come, labels to come]. Making a body ready to be hit takes milliseconds and cannot be done on
## another thread, so it is a piece at a time, and each square a good way ahead of the player.
var _rising: Array = []
var _awaited := -9                  # the frame in which somebody last stood waiting for the squares around the player
const RISE := 1000                  # microseconds in a frame

func _rise() -> void:
	if _rising.is_empty():
		return
	var from := Time.get_ticks_usec()
	var most := RISE if Engine.get_process_frames() - _awaited > 2 else 30000
	while not _rising.is_empty() and Time.get_ticks_usec() - from < most:
		var q: Array = _rising[0]
		if not q[2].is_empty():
			q[1].add_child(q[2].pop_back())
		elif not q[3].is_empty():
			# Lettering is laid out on the main thread: fonts are not safe on the others.
			var sign_ := _label(q[3].pop_back())
			sign_.set_meta("lettering", true)
			sign_.visible = not _bare.any(func(p: Vector3) -> bool: return _over(sign_.position, p))
			q[1].add_child(sign_)
		else:
			_rising.pop_front()
			_in_place(q[0], q[1], q[4])


func _in_place(k: Vector2i, node: Node3D, plain: bool) -> void:
	node.remove_meta("solids")
	if plain:
		_plain[k] = node
		return
	node.visible = true
	_near[k] = node
	_catch_up(k)
	grass.add(k, node.get_meta("lawns"))
	if _far.get(k) is Node3D:
		_far[k].visible = false


# ---------------------------------------------------------------- on worker threads

func _load(k: Vector2i, near: bool) -> void:
	var node: Node3D = null
	if _alive:
		node = _near_node(k) if near else _far_node(k)
	_lock.lock()
	_done.append([k, near, node])
	_lock.unlock()


func _far_node(k: Vector2i) -> Node3D:
	var at: Array = _far_index[k]
	_far_lock.lock()
	_far_file.seek(int(at[0]))
	var bytes := _far_file.get_buffer(int(at[1]))
	_far_lock.unlock()
	var mi := MeshInstance3D.new()
	mi.mesh = PackFile.open(bytes).mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _file(k: Vector2i) -> PackFile:
	return PackFile.open(FileAccess.get_file_as_bytes(info.dir.path_join("chunks/%d_%d.bin" % [k.x, k.y])))


func _near_node(k: Vector2i) -> Node3D:
	var f := _file(k)
	var root := Node3D.new()
	# What lies flat takes shadows but need not cast them.
	var flat := MeshInstance3D.new()
	const FLAT: Array[String] = ["ground", "asphalt", "concrete", "kerb", "grass", "tactile", "water", "paint_white", "paint_yellow", "paint_green", "sealant", "wire"]
	flat.mesh = f.mesh(FLAT)
	root.set_meta("lawns", Grass.lawns(flat.mesh, f.head.surfaces.map(func(s: Dictionary) -> String: return s.mat).filter(func(m: String) -> bool: return m in FLAT)))
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flat)
	var built := MeshInstance3D.new()
	built.mesh = f.mesh(["facade", "flat"])
	if built.mesh.get_surface_count() > 0:
		root.add_child(built)
	else:
		built.free()
	var inst := f.instances()
	for name: String in inst:
		if not _prefabs.has(name):
			continue
		var data: PackedFloat32Array = inst[name]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _prefabs[name]
		mm.instance_count = data.size() / 16
		mm.buffer = data
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if REACH.has(name):
			mmi.visibility_range_end = REACH[name] + 140.0
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if REACH[name] < 100.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if name in POSTS:
			mmi.name = name
			mmi.set_meta("data", data)
			for h: Array in (grid.hidden_things() if grid else []):
				if h[0] == name:
					_hide(mmi, h[1], false)
		if name.begins_with("light_") or name == "line_arm":
			mmi.layers = LAMP_LAYER
		root.add_child(mmi)
	root.set_meta("labels", f.head.get("labels", []))
	var lamps := Node3D.new()
	lamps.name = "Lamps"
	lamps.add_to_group("street_light")
	if grid:
		var lit := grid.heads(k, _prefabs)
		lit.name = "Lights"
		root.add_child(lit)
		var lines := MeshInstance3D.new()
		lines.name = "Lines"
		lines.mesh = grid.wires(k)
		lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lines)
	for spec: Array in [] if grid else [["light_cobra", 2.9, 8.9, 32.0, 13.0], ["light_acorn", 0.0, 3.9, 22.0, 9.0]]:
		var data: PackedFloat32Array = inst.get(spec[0], PackedFloat32Array())
		for i in data.size() / 16:
			var o := i * 16
			var l := OmniLight3D.new()
			l.position = Vector3(data[o + 3] - data[o + 2] * spec[1], data[o + 7] + spec[2] - 0.25, data[o + 11] - data[o + 10] * spec[1])
			l.omni_range = spec[3]
			l.omni_attenuation = 1.1
			l.light_energy = spec[4]
			l.light_color = Color(1.0, 0.80, 0.56)
			l.light_specular = 0.6
			# A lamp does not stand in its own light.
			l.shadow_caster_mask = 0xFFFFF & ~LAMP_LAYER
			l.shadow_bias = 0.2
			l.shadow_normal_bias = 4.0
			l.shadow_opacity = 0.92
			l.distance_fade_enabled = true
			l.distance_fade_begin = 170.0
			l.distance_fade_length = 60.0
			lamps.add_child(l)
	root.add_child(lamps)
	root.set_meta("solids", _solids(k, f, inst))
	return root


## All of a square that can be walked on or run into.
func _solids(k: Vector2i, f: PackFile, inst: Dictionary) -> Array[StaticBody3D]:
	var solids: Array[StaticBody3D] = _ground(f.faces(), Vector2(k) * chunk - Vector2(half, half))
	var body := StaticBody3D.new()
	solids.append(body)
	var b := f.boxes()
	for i in b.size() / 7:
		var o := i * 7
		_solid(body, Vector3(b[o], b[o + 1], b[o + 2]), Vector3(b[o + 3], b[o + 4], b[o + 5]) * 2.0, b[o + 6])
	for name in ["car_sedan", "car_suv", "car_pickup", "car_van", "light_cobra", "light_acorn", "hydrant", "pad_one", "tree_maple_a", "tree_maple_b", "tree_oak", "tree_birch", "tree_pine", "shelter"]:
		if not inst.has(name):
			continue
		var data: PackedFloat32Array = inst[name]
		var parked: bool = name.begins_with("car_")
		for i in data.size() / 16:
			var o := i * 16
			var at := Vector3(data[o + 3], data[o + 7], data[o + 11])
			if parked:
				var size := Vector3(1.86, 1.5, Vehicles.LENGTH[name.substr(4)])
				_solid(body, at + Vector3(0, 0.78, 0), size, atan2(data[o + 2], data[o + 10]))
			else:
				_solid(body, at + Vector3(0, 1.5, 0), Vector3(0.36, 3.0, 0.36), 0.0)
	return solids


## What is solid of the ground and the walls, in several bodies by where it is, so that they can be put in one by one.
const QUARTERS := 3
func _ground(tri: PackedVector3Array, corner: Vector2) -> Array[StaticBody3D]:
	var parts: Array[PackedVector3Array] = []
	parts.resize(QUARTERS * QUARTERS)
	for i in range(0, tri.size(), 3):
		var mid := (tri[i] + tri[i + 1] + tri[i + 2]) / 3.0
		var x := clampi(int((mid.x - corner.x) / chunk * QUARTERS), 0, QUARTERS - 1)
		var z := clampi(int((mid.z - corner.y) / chunk * QUARTERS), 0, QUARTERS - 1)
		parts[z * QUARTERS + x].append_array(tri.slice(i, i + 3))
	var out: Array[StaticBody3D] = []
	for p in parts:
		if p.is_empty():
			continue
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(p)
		var body := StaticBody3D.new()
		body.shape_owner_add_shape(body.create_shape_owner(body), shape)
		out.append(body)
	return out


func _solid(body: StaticBody3D, at: Vector3, size: Vector3, yaw: float) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var o := body.create_shape_owner(body)
	body.shape_owner_set_transform(o, Transform3D(Basis(Vector3.UP, yaw), at))
	body.shape_owner_add_shape(o, box)


## Lettering: shop signs, street-name blades and speed limits.
func _label(l: Dictionary) -> Node3D:
	var at := Vector3(l.p[0], l.p[1], l.p[2])
	var f := Vector3(l.f[0], 0, l.f[1])
	var root := Node3D.new()
	root.transform = Transform3D(Basis.looking_at(-f, Vector3.UP), at)
	match l.k:
		"shop":
			var t := _text(l.t, 0.46 if float(l.w) > 6.0 else 0.36, [Color(0.93, 0.9, 0.82), Color(0.95, 0.78, 0.3), Color(0.9, 0.9, 0.9)][int(l.c) % 3], 190.0)
			t.font = UI.sign_font(int(l.c) % 3)
			var width := UI.sign_font(int(l.c) % 3).get_string_size(l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * t.pixel_size
			if width > float(l.w):
				t.pixel_size *= float(l.w) / width
			root.add_child(t)
		"street":
			SignArt.blade(root, l.t)
		"speed":
			SignArt.speed(root, l.t)
			if l.has("big"):
				root.scale = Vector3(1.25, 1.2, 1.0)
		"allway":
			SignArt.all_way(root)
		"bike":
			SignArt.bike(root, l.t)
		"stop":
			StopArt.stop(root, l)
		"buslane":
			StopArt.lane(root)
		"busend":
			StopArt.lane_ends(root)
	return root


func _text(text: String, height: float, color: Color, reach: float) -> Label3D:
	var t := Label3D.new()
	t.text = text
	t.font_size = 64
	t.pixel_size = height / 46.0
	t.modulate = color
	t.outline_size = 0
	t.shaded = true
	t.double_sided = false
	t.visibility_range_end = reach
	return t


## The height of the ground (or a road, or a bridge) under a point, by a ray; `y` where there is none.
func ground(p: Vector3, y := 0.0, top := 300.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, 0, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else y
