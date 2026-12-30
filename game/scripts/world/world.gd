class_name World
extends Node3D
## The ground, streets and buildings, loaded in squares around the player. Near squares have
## everything; beyond them each has a light version, out to the haze. Files are read and turned into
## meshes on worker threads; the main thread only adds the finished nodes, a few each frame.

const FAR_KEEP := 1.12
## The light versions come this many squares wide, joined into one: hundreds of small meshes cost more to call for
## than to draw. Only near the detailed squares are they apart, so that each can make way for its detailed one.
const BLOCK := 4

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
var hydrants: Hydrants              # how they look, where the map has any
var containers: Containers          # those by the docks and in the yards, likewise


## Lamps under a feeder that is down are out.
static func black_out(lamps: Node) -> void:
	if lamps.has_meta("grid"):
		return
	for l: Node3D in lamps.get_children():
		var p := l.global_position if l.is_inside_tree() else l.position
		l.visible = not GameState.outages.any(func(o: Vector4) -> bool: return Vector2(p.x - o.x, p.z - o.y).length() < o.z) and not (PowerGrid.here and PowerGrid.here.is_out(PowerGrid.here.feeds(p)))


## Lamps that belong to a building or a signal: lit at night, while there is power where they are.
static func street_lamps() -> Node3D:
	var n := Node3D.new()
	n.add_to_group("street_light")
	n.visible = GameState.night > 0.05
	n.ready.connect(black_out.bind(n))
	return n


var deep := false                   # nobody up here to see it: only what is right around is kept

var _near := {}        # key -> Node3D, or true while loading
var _far := {}         # block -> Node3D, its squares apart or joined, or true while loading
var _apart := {}       # square -> its light version, where the block's squares are apart
var _late := {}        # key -> what changed there meanwhile
var _done: Array = []  # finished on a thread, waiting to be added
var _lock := Mutex.new()
var _plain := {}       # key -> the same for a square that is only solid, round the others
var _far_index := {}   # key -> where its light version is in the file
var _seen_from := Vector3.INF       # where the focus was when the squares were last gone through
var _seen_with := Vector3i.ZERO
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
const REACH := {"basin": 90.0, "manhole": 90.0, "valve_box": 60.0, "hydrant": 160.0, "mailbox": 140.0, "bench": 160.0, "bin": 160.0, "bush": 200.0, "sign_stop": 260.0, "sign_post": 220.0, "sign_post_36": 260.0, "sign_post_42": 260.0, "bike_post": 130.0, "park_post": 130.0, "park_meter": 90.0, "park_station": 160.0, "light_acorn": 420.0, "vault_grate": 90.0, "pad_one": 260.0, "pull_box": 80.0, "prv_vault": 160.0, "valve_box_purple": 60.0, "purple_strip": 200.0,
	"river_rail": 210.0, "river_table": 160.0, "river_reeds": 70.0, "river_rock_a": 90.0, "river_rock_b": 90.0, "river_rock_c": 90.0, "river_shrub_a": 170.0, "river_shrub_b": 170.0,
	"cart": 110.0, "agave": 90.0, "dumpster": 180.0, "scrub_creosote_a": 170.0, "scrub_creosote_b": 170.0, "scrub_grass": 110.0, "scrub_yucca": 150.0, "scrub_pads": 114.0, "scrub_rocks": 114.0}
## Things for a close look that are drawn from less far away with little detail, and so without a shadow.
const LITTLE: Array[String] = ["bench", "park_station", "park_meter"]
## How far off the middle of a square is where its `~far` things begin, by the setting for detail.
const PLAINER: Array[float] = [170.0, 230.0, 300.0]
## Poles and transformers that nobody can tell apart from where the simpler ones are drawn: all of a square are one batch there.
const ALIKE := {
	"pole_single_arm": "pole_single", "pole_single_out": "pole_single", "pole_single_end_a": "pole_single", "pole_single_end_b": "pole_single",
	"pole_double": "pole_utility", "pole_end_a": "pole_utility", "pole_end_b": "pole_utility", "pole_utility_pale": "pole_utility", "pole_double_pale": "pole_utility", "pole_end_a_pale": "pole_utility", "pole_end_b_pale": "pole_utility",
	"pole_side_pale": "pole_side", "pole_dense_pale": "pole_dense", "pole_high_swept": "pole_high_bent",
	"line_tx_old": "line_tx", "line_tx_big_old": "line_tx_big",
}
## Trees change all at once in a square as well, but one of them would be seen to: none does that is nearer than this.
const TREES_PLAINER: Array[float] = [100.0, 230.0, 300.0]
## Rocks, reeds, brush and railing by a river are small and many: they turn plain at this on every setting.
const RIVER_PLAINER := 170.0
const PARKED: Array[String] = ["sedan", "suv", "pickup", "van"]
## What the power company and the other crews can take down or put up, besides every kind of pole and what hangs on it.
const POSTS: Array[String] = ["light_cobra", "light_acorn", "pad_one", "pad_three", "pad_gear", "vault_grate", "substation",
	"hydrant", "manhole", "sign_stop"]


var _poles: LineCloseup
var _towers: Towers                 # the big lines out in the open


## Whether somebody can take a thing of the builder's down, by the name of its model.
static func post(name_: String) -> bool:
	return name_ in POSTS or name_.begins_with("pole_") or name_.begins_with("line_")


func setup(map: Dictionary) -> void:
	info = map
	chunk = map.chunk
	half = map.half
	Mats.setup()
	if _upright == null:
		_upright = BoxShape3D.new()
		_upright.size = Vector3(0.07, 3.0, 0.07)
	Mats.parking_signs(map.dir)
	Boot.breathe()
	Mats.dress()
	add_child(grass)
	UI.warm()
	Boot.breathe()
	net = Streets.read(map.dir)
	_mow()
	Boot.breathe()
	grid = PowerGrid.open(map.dir, self)
	Boot.breathe()
	if grid:
		var close := LightCloseup.new()
		close.grid = grid
		add_child(close)
		_poles = LineCloseup.new()
		_poles.world = self
		add_child(_poles)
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
		Boot.breathe()
	if _prefabs.has("hydrant"):
		# The map says where they stand, and the game what they look like: see Hydrants.
		hydrants = Hydrants.new(self)
		add_child(hydrants)
		_prefabs["hydrant"] = HydrantShape.of(hydrants.wet, HydrantShape.PLAIN)
		_prefabs["hydrant~far"] = HydrantShape.of(hydrants.wet, HydrantShape.FAR)
		_prefabs["valve_box"] = HydrantShape.lid()
		Boot.breathe()
	for kind: String in GearCloseup.SIZES:
		if _prefabs.has(kind):
			_prefabs[kind] = GearCloseup.shut(kind)
			_prefabs[kind + "~far"] = GearCloseup.shut(kind, true)
			Boot.breathe()
	for kind: String in StreetShape.KINDS:
		if _prefabs.has(kind):
			_prefabs[kind] = StreetShape.of(kind)
			Boot.breathe()
	for kind: String in StopShape.KINDS:
		if _prefabs.has(kind):
			_prefabs[kind] = StopShape.of(kind, false, map)
			if kind == "shelter":
				_prefabs["shelter~far"] = StopShape.of(kind, true, map)
			Boot.breathe()
	if _prefabs.has("container"):
		containers = Containers.new(self)
		add_child(containers)
		_prefabs["container"] = ContainerShape.of(ContainerShape.PLAIN)
		_prefabs["container~far"] = ContainerShape.of(ContainerShape.FAR)
		Boot.breathe()
	if _prefabs.has("backdrop"):
		_beyond(_prefabs.backdrop)
	for kind in PARKED:
		_prefabs["car_" + kind] = Vehicles.plain(kind)
		_prefabs["car_%s~far" % kind] = Vehicles.plain(kind, true)
		Boot.breathe()
	StopLamp.hang(self)
	if grid and not grid.towers.is_empty():
		_towers = Towers.new()
		_towers.world = self
		add_child(_towers)


## The land past the edge of the map. Its shader draws it nearer than it is, so it is never to be left out for being far away.
func _beyond(m: Mesh) -> void:
	var mi := _light_mesh(m)
	mi.name = "Beyond"
	mi.custom_aabb = AABB(Vector3(-half, -500.0, -half) * 4.0, Vector3(half, 1000.0, half) * 8.0)
	add_child(mi)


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
		for part: Array in q[5]:
			part[1].free()
	_rising.clear()
	_done.clear()
	_busy = 0
	CarView.parked = []
	CarView.curb = []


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
		_parked()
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


## Whether all the squares within `r` meters of a place are there. The pavement of a whole junction belongs to one square,
## so what stands on it may be over the border of the next.
func in_place(at: Vector3, r: float) -> bool:
	for x: float in [-r, r]:
		for z: float in [-r, r]:
			var k := key_at(at + Vector3(x, 0, z))
			if _far_index.has(k) and not (_near.get(k) is Node3D):
				return false
	return true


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


static func gone_key(prefab: String, at: Vector3) -> String:
	return "%s %d %d" % [prefab, roundi(at.x * 4.0), roundi(at.z * 4.0)]


## Takes away something the builder put up, or brings it back: a pole that is broken, a cabinet.
func set_shown(prefab: String, at: Vector3, on: bool) -> void:
	var id := gone_key(prefab, at)
	if _poles:
		_poles.leave(at)
	if on:
		grid.set_hidden(id, [])
	else:
		grid.set_hidden(id, [prefab, at])
	var k := key_at(at)
	var root: Variant = _near.get(k)
	if root != null and not root is Node3D:
		_late.get_or_add(k, {}).get_or_add("props", {})[id] = [prefab, at, on]
	if root is Node3D and root.has_node(prefab) and root.get_node(prefab) is MultiMeshInstance3D and root.get_node(prefab).has_meta("data"):
		_hide(root.get_node(prefab), at, on)
	set_standing(at, on)
	if hydrants and prefab == "hydrant":
		hydrants.again()


## Whether anybody runs into the post of a sign at a place: not while it lies on the ground.
func set_standing(at: Vector3, on: bool) -> void:
	for squares: Dictionary in [_near, _plain]:
		var root: Variant = squares.get(key_at(at))
		if not root is Node3D:
			continue
		for b in (root as Node3D).get_children():
			if b is StaticBody3D and b.has_meta("posts"):
				for o: int in (b as StaticBody3D).get_shape_owners():
					if _over((b as StaticBody3D).shape_owner_get_transform(o).origin, at):
						(b as StaticBody3D).shape_owner_set_disabled(o, not on)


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
		set_standing(q[1], q[2])
	if hydrants and _near[k].has_node("hydrant"):
		hydrants.caught_up(_near[k].get_node("hydrant"))


## Takes one thing out of those that are drawn together near by, or puts it back: for whoever draws it in more detail. Returns
## what draws them and where the thing stands, or nothing.
func step_aside(prefab: String, at: Vector3) -> Array:
	var root := near_square(key_at(at))
	var mmi := root.get_node_or_null(prefab) as MultiMeshInstance3D if root else null
	if mmi == null or not mmi.has_meta("data"):
		return []
	var data: PackedFloat32Array = mmi.get_meta("data")
	for i in data.size() / 16:
		var o := i * 16
		if absf(data[o + 3] - at.x) < 0.3 and absf(data[o + 11] - at.z) < 0.3:
			mmi.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at - Vector3(0, 20, 0)))
			return [mmi, i, _placed(data, o)]
	return []


static func _hide(mmi: MultiMeshInstance3D, at: Vector3, on: bool) -> void:
	var data: PackedFloat32Array = mmi.get_meta("data")
	for i in data.size() / 16:
		var o := i * 16
		if absf(data[o + 3] - at.x) < 0.3 and absf(data[o + 11] - at.z) < 0.3:
			_move(mmi, i, _placed(data, o) if on else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at - Vector3(0, 20, 0)))


## Moves one of many, and its simpler version with it.
static func _move(mmi: MultiMeshInstance3D, i: int, to: Transform3D) -> void:
	mmi.multimesh.set_instance_transform(i, to)
	if mmi.has_meta("far"):
		(mmi.get_meta("far") as MultiMesh).set_instance_transform(i + int(mmi.get_meta("first", 0)), to)


## The parked cars near the eye are drawn in full, by CarView, and taken out of their square meanwhile.
var _close_up := {}                 # [square, kind, number] -> what CarView has of it
var _park_eye := Vector3.INF
var _park_reach := 0.0

func _parked() -> void:
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else focus
	var reach := CarView.reach(cam)
	if eye.distance_to(_park_eye) < 2.0 and absf(reach - _park_reach) < 1.0:
		return
	_park_eye = eye
	_park_reach = reach
	var now := {}
	var room := {}
	var at := Vector2(eye.x, eye.z)
	for k: Vector2i in _near:
		if not _near[k] is Node3D or not Rect2(k.x * chunk - half, k.y * chunk - half, chunk, chunk).grow(reach).has_point(at):
			continue
		for kind: String in PARKED:
			var mmi: MultiMeshInstance3D = _near[k].get_node_or_null("car_" + kind)
			if mmi == null:
				continue
			var data: PackedFloat32Array = mmi.get_meta("data")
			for i in data.size() / 16:
				var o := i * 16
				if Vector3(data[o + 3], data[o + 7], data[o + 11]).distance_squared_to(eye) > reach * reach or room.get(kind, 0) > CarView.MOST / 2:
					continue
				room[kind] = room.get(kind, 0) + 1
				var id := [k, kind, i]
				if _close_up.has(id):
					now[id] = _close_up[id]
					continue
				now[id] = [kind, _placed(data, o), Color(data[o + 12], data[o + 13], data[o + 14], data[o + 15])]
				_move(mmi, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), now[id][1].origin - Vector3(0, 20, 0)))
	for id: Array in _close_up:
		if not now.has(id) and _near.get(id[0]) is Node3D:
			_move(_near[id[0]].get_node("car_" + id[1]), id[2], _close_up[id][1])
	_close_up = now
	CarView.parked = now.values()


var keeps: Array[Callable] = []     # each says of a place whether the car parked there is somebody's job: that one stays

## Takes away the parked cars whose middle is in a box on the ground, until this part of the city is loaded again. Says
## how many there were.
func clear_parked(where: Transform3D, size: Vector2) -> int:
	var back := where.affine_inverse()
	var n := 0
	for k: Vector2i in _near:
		if not _near[k] is Node3D or not Rect2(k.x * chunk - half, k.y * chunk - half, chunk, chunk).grow(size.length()).has_point(Vector2(where.origin.x, where.origin.z)):
			continue
		for kind: String in PARKED:
			var mmi: MultiMeshInstance3D = _near[k].get_node_or_null("car_" + kind)
			if mmi == null:
				continue
			var data: PackedFloat32Array = mmi.get_meta("data")
			var some := false
			for i in data.size() / 16:
				var o := i * 16
				var at := Vector3(data[o + 3], data[o + 7], data[o + 11])
				var p := back * at
				if absf(p.x) > size.x / 2.0 or absf(p.z) > size.y / 2.0 or absf(p.y) > 6.0:
					continue
				if keeps.any(func(q: Callable) -> bool: return q.is_valid() and q.call(at)):
					continue
				some = true
				n += 1
				# So far down that nobody comes near it.
				data[o + 7] -= 5000.0
				_move(mmi, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at - Vector3(0, 5000, 0)))
				_close_up.erase([k, kind, i])
				for b in _near[k].get_children():
					if b is StaticBody3D and b.has_meta("boxes"):
						for s: int in (b as StaticBody3D).get_shape_owners():
							if (b as StaticBody3D).shape_owner_get_transform(s).origin.distance_to(at + Vector3(0, 0.78, 0)) < 0.05:
								(b as StaticBody3D).shape_owner_set_disabled(s, true)
			if some:
				mmi.set_meta("data", data)
	if n > 0:
		CarView.parked = _close_up.values()
	return n


static func _placed(data: PackedFloat32Array, o: int) -> Transform3D:
	return Transform3D(Basis(Vector3(data[o], data[o + 4], data[o + 8]), Vector3(data[o + 1], data[o + 5], data[o + 9]), Vector3(data[o + 2], data[o + 6], data[o + 10])), Vector3(data[o + 3], data[o + 7], data[o + 11]))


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
	var fr := 0 if deep else ceili(far_distance / chunk / BLOCK)
	# Standing about, there is nothing new: every square within reach is there or on its way.
	if _seen_from.distance_squared_to(focus) < 64.0 and _seen_with == Vector3i(r, fr, foci.list.size()):
		return
	# Nor can more be sent for while so many are on their way.
	if _busy >= 12:
		return
	_seen_from = focus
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
			if _apart.has(k):
				_apart[k].visible = true
	var mid := Vector2i((Vector2(at) / BLOCK).floor())
	for j in range(-fr, fr + 1):
		for i in range(-fr, fr + 1):
			var k := mid + Vector2i(i, j)
			var d := _distance(k * BLOCK, BLOCK)
			if d >= far_distance or _far.has(k) and not _far[k] is Node3D:
				continue
			var joined: bool = _far.has(k) and _far[k] is MeshInstance3D
			if not _far.has(k) and _any(k) or joined and d < (r + 1.0) * chunk or _far.has(k) and not joined and d > (r + 2.0) * chunk:
				want.append([d + 300.0, k, false])
	for k: Vector2i in _far.keys():
		if _far[k] is Node3D and _distance(k * BLOCK, BLOCK) > far_distance * FAR_KEEP:
			_drop_block(k)
			_far.erase(k)
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w in want:
		if _busy >= 12:
			_seen_from = Vector3.INF
			break
		_busy += 1
		if w[2]:
			_near[w[1]] = true
		elif _far.has(w[1]):
			_changing[w[1]] = _far[w[1]]     # the old one stays until the new one is there
			_far[w[1]] = true
		else:
			_far[w[1]] = true
		_tasks.append(WorkerThreadPool.add_task(First.of("near" if w[2] else "far", _load.bind(w[1], w[2], not w[2] and w[0] - 300.0 > (r + 1.5) * chunk)), w[0] < chunk))


var _changing := {}    # block -> what is shown of it while it is made anew

func _drop_block(k: Vector2i) -> void:
	var old: Node3D = _changing.get(k) if _changing.has(k) else _far[k]
	_changing.erase(k)
	for i in BLOCK * BLOCK:
		_apart.erase(k * BLOCK + Vector2i(i % BLOCK, i / BLOCK))
	old.queue_free()


func _any(k: Vector2i) -> bool:
	for i in BLOCK * BLOCK:
		if _far_index.has(k * BLOCK + Vector2i(i % BLOCK, i / BLOCK)):
			return true
	return false


## From the focus to the nearest side of a square, or of several.
func _distance(k: Vector2i, wide := 1) -> float:
	return _from(k, focus, wide)


func _from(k: Vector2i, p: Vector3, wide := 1) -> float:
	var x := k.x * chunk - half
	var z := k.y * chunk - half
	var w := chunk * wide
	return Vector2(maxf(maxf(x - p.x, p.x - x - w), 0.0), maxf(maxf(z - p.z, p.z - z - w), 0.0)).length()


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
				if _busy < 12 and not _plain.has(k) and not _near.has(k) and _far_index.has(k) and _from(k, o.at) < PLAIN:
					_busy += 1
					_plain[k] = true
					_tasks.append(WorkerThreadPool.add_task(First.of("plain", _load_plain.bind(k))))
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
		best = minf(best, _from(k, o.at))
	return best


func _add_some(n: int) -> void:
	if _tasks.is_empty() and _done.is_empty():
		return
	_lock.lock()
	# Of the near squares only one in a frame: their ground goes to the physics as well. Not while somebody waits for them.
	var some := []
	var waited := Engine.get_process_frames() - _awaited <= 2
	if waited:
		n = 3 if Boot.on else 24      # the loading screen goes on moving meanwhile
	while some.size() < n and not _done.is_empty():
		some.append(_done.pop_front())
		if some[-1][1] and not waited:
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
			_rising.append([k, d[2], d[2].get_meta("solids"), d[2].get_meta("labels").duplicate(), d.size() > 3, []])
		else:
			add_child(d[2])
			if _changing.has(k):
				_drop_block(k)
			_far[k] = d[2]
			for c: Node3D in d[2].get_children():
				var q: Vector2i = c.get_meta("square")
				_apart[q] = c
				c.visible = not (_near.get(q) is Node3D)


## Squares that are in the tree, still out of sight, while what is solid in them and their lettering are put in: [square,
## node, bodies to come, labels to come, parts of signs to come]. Making a body ready to be hit takes milliseconds and cannot be done on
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
		elif not q[5].is_empty():
			# A sign goes in a part at a time: a line of letters takes up to a millisecond to lay out.
			var part: Array = q[5].pop_back()
			part[0].add_child(part[1])
		elif not q[3].is_empty():
			# Lettering is laid out on the main thread: fonts are not safe on the others.
			var sign_ := _label(q[3].pop_back())
			sign_.set_meta("lettering", true)
			sign_.visible = not _bare.any(func(p: Vector3) -> bool: return _over(sign_.position, p))
			for c in sign_.get_children():
				sign_.remove_child(c)
				q[5].append([sign_, c])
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
	_park_eye = Vector3.INF
	if _apart.has(k):
		_apart[k].visible = false


# ---------------------------------------------------------------- on worker threads

func _load(k: Vector2i, near: bool, joined: bool) -> void:
	var node: Node3D = null
	if _alive:
		node = _near_node(k) if near else _far_node(k, joined)
	_lock.lock()
	_done.append([k, near, node])
	_lock.unlock()


func _far_node(k: Vector2i, joined: bool) -> Node3D:
	var root: Node3D = null if joined else Node3D.new()
	var files: Array[PackFile] = []
	for i in BLOCK * BLOCK:
		var q := k * BLOCK + Vector2i(i % BLOCK, i / BLOCK)
		var at: Array = _far_index.get(q, [])
		if at.is_empty():
			continue
		_far_lock.lock()
		_far_file.seek(int(at[0]))
		var bytes := _far_file.get_buffer(int(at[1]))
		_far_lock.unlock()
		files.append(PackFile.open(bytes))
		if not joined:
			var one := _light_mesh(files[-1].mesh())
			one.set_meta("square", q)
			root.add_child(one)
	return _light_mesh(PackFile.joined(files)) if joined else root


## Made anew from its numbers each time: a copy of one that is there has to ask the renderer for them, and a thread
## that asks waits for the main one, which may be waiting for the thread.
static func _many(mesh: Mesh, data: PackedFloat32Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = data.size() / 16
	mm.buffer = data
	return mm


## A box with room for poles wherever these stand.
static func _around(data: PackedFloat32Array) -> AABB:
	var box := AABB(Vector3(data[3], data[7], data[11]), Vector3.ZERO)
	for i in range(16, data.size(), 16):
		box = box.expand(Vector3(data[i + 3], data[i + 7], data[i + 11]))
	return AABB(box.position - Vector3(2.5, 1, 2.5), box.size + Vector3(5, 16, 5))


## How far from the middle of all of them the outermost of some things stands. What the engine measures is the way to the middle.
static func spread(data: PackedFloat32Array) -> float:
	if data.size() < 16:
		return 0.0
	var box := AABB(Vector3(data[3], data[7], data[11]), Vector3.ZERO)
	for i in range(16, data.size(), 16):
		box = box.expand(Vector3(data[i + 3], data[i + 7], data[i + 11]))
	var middle := box.get_center()
	var most := 0.0
	for i in range(0, data.size(), 16):
		most = maxf(most, middle.distance_to(Vector3(data[i + 3], data[i + 7], data[i + 11])))
	return most


static func _light_mesh(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _file(k: Vector2i) -> PackFile:
	return PackFile.open(FileAccess.get_file_as_bytes(info.dir.path_join("chunks/%d_%d.bin" % [k.x, k.y])))


func _near_node(k: Vector2i) -> Node3D:
	var f := _file(k)
	var root := Node3D.new()
	# What lies flat takes shadows but need not cast them.
	var flat := MeshInstance3D.new()
	const FLAT: Array[String] = ["ground", "asphalt", "concrete", "kerb", "grass", "tactile", "water", "river", "paint_white", "paint_yellow", "paint_green", "paint_blue", "sealant", "wire"]
	flat.mesh = f.mesh(FLAT)
	root.set_meta("lawns", Grass.lawns(f))
	root.set_meta("under", GroundKind.of(f, Vector2(k) * chunk - Vector2(half, half), chunk))
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flat)
	var built := MeshInstance3D.new()
	built.mesh = f.mesh(["facade", "flat", "stone"])
	if built.mesh.get_surface_count() > 0:
		root.add_child(built)
	else:
		built.free()
	# The plates of the parking signs: too small to see from the next street but one, or to throw a shadow worth drawing.
	var plates := f.mesh(["parking"])
	if plates.get_surface_count() > 0:
		var signs := MeshInstance3D.new()
		signs.name = "parking_signs"
		signs.mesh = plates
		signs.visibility_range_end = REACH.park_post + 140.0
		signs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(signs)
	var inst := f.instances()
	var homes := PackedVector2Array()       # where its houses stand, for whoever asks for an address
	var alike := {}                         # the simpler model that some share -> where all of them stand, their batch, how many of it are taken
	for name: String in inst:
		var one: String = ALIKE.get(name, name)
		if _prefabs.has(name) and _prefabs.has(one + "~far") and (one != name or one in ALIKE.values()):
			var all: PackedFloat32Array = alike[one].data if alike.has(one) else PackedFloat32Array()
			alike[one] = {"data": all + inst[name], "batch": null, "used": 0}
	for name: String in inst:
		if name.begins_with("house_"):
			for i in inst[name].size() / 16:
				homes.append(Vector2(inst[name][i * 16 + 3], inst[name][i * 16 + 11]))
		# The little things on a few poles are not worth it on the lowest setting.
		if not _prefabs.has(name) or GameState.g_detail == 0 and name in ["line_weather", "line_radio"]:
			continue
		var data: PackedFloat32Array = inst[name] if name != "hydrant" else hydrants.fit(inst[name])
		if name == "container":
			data = Containers.fit(data)
		var mm := _many(_prefabs[name], data)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var far: float = REACH.get(name, 0.0)
		if GameState.g_detail == 0 and name in LITTLE:
			far *= 0.65
		# Some things have a simpler version for the squares farther off, which takes the place of the other as a whole.
		var one: String = ALIKE.get(name, name)
		var plain: Mesh = _prefabs.get((one if alike.has(one) else name) + "~far")
		var share: Dictionary = alike.get(one, {})
		if not share.is_empty():
			# The engine measures to the middle of a batch: with one box for all of them they change at the same moment.
			mmi.custom_aabb = _around(share.data)
			mmi.set_meta("first", share.used)
			share.used += data.size() / 16
		if share.get("batch") != null:
			mmi.set_meta("far", share.batch)
			mmi.visibility_range_end = PLAINER[clampi(GameState.g_detail, 0, PLAINER.size() - 1)]
			if GameState.g_detail < 2:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif plain != null:
			var mm2 := _many(plain, share.get("data", data))
			var off := MultiMeshInstance3D.new()
			off.multimesh = mm2
			if not share.is_empty():
				share.batch = mm2
				mm2.set_meta("data", share.data)
				off.custom_aabb = mmi.custom_aabb
			mmi.set_meta("far", mm2)
			mmi.visibility_range_end = PLAINER[clampi(GameState.g_detail, 0, PLAINER.size() - 1)]
			off.visibility_range_begin = mmi.visibility_range_end
			if name.begins_with("river_"):
				mmi.visibility_range_end = RIVER_PLAINER
				off.visibility_range_begin = RIVER_PLAINER
			if name.begins_with("tree_"):
				mmi.visibility_range_end = TREES_PLAINER[clampi(GameState.g_detail, 0, TREES_PLAINER.size() - 1)] + spread(data)
				# The middles of the two are not quite the same: for a step both are there, and never neither.
				off.visibility_range_begin = mmi.visibility_range_end - 2.0
			elif name == "container":
				# Hundreds to a square, and the plain one has the same picture on it.
				mmi.visibility_range_end = Containers.PLAINER[clampi(GameState.g_detail, 0, 2)] + spread(data)
				off.visibility_range_begin = mmi.visibility_range_end
			if far > 0.0:
				off.visibility_range_end = far + 140.0
			root.add_child(off)
			if far > 0.0 and far < 115.0:
				# Low things throw no shadow, near by or far off.
				off.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif GameState.g_detail < 2:
				# The simple one throws the shadow of the other too: there it is hard to tell them apart.
				var shade := MultiMeshInstance3D.new()
				shade.multimesh = mm2
				shade.custom_aabb = mmi.custom_aabb
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shade.visibility_range_end = mmi.visibility_range_end
				root.add_child(shade)
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif far > 0.0:
			mmi.visibility_range_end = far + 140.0
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far < 115.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if name.begins_with("car_"):
			mmi.name = name
			mmi.set_meta("data", data)
		if name == "container":
			mmi.name = name
			Containers.sort(mmi, data)
		if post(name):
			mmi.name = name
			mmi.set_meta("data", data)
			for h: Array in (grid.hidden_things() if grid else []):
				var what: String = h[0]
				if what == name:
					_hide(mmi, h[1], false)
		if name.begins_with("light_") or name == "line_arm":
			mmi.layers = LAMP_LAYER
			if plain != null:
				for c: MultiMeshInstance3D in root.get_children().slice(-2 if GameState.g_detail < 2 else -1):
					c.layers = LAMP_LAYER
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
	for spec: Array in [] if grid else [["light_cobra", 2.9, 8.9, 32.0, 7.5], ["light_acorn", 0.0, 3.9, 22.0, 5.5]]:
		var data: PackedFloat32Array = inst.get(spec[0], PackedFloat32Array())
		for i in data.size() / 16:
			var o := i * 16
			var l := OmniLight3D.new()
			var out: float = spec[1]
			var up: float = spec[2]
			l.position = Vector3(data[o + 3] - data[o + 2] * out, data[o + 7] + up - 0.25, data[o + 11] - data[o + 10] * out)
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
	root.set_meta("homes", homes)
	root.set_meta("solids", _solids(k, f, inst))
	return root


const SOLID: Array[String] = ["car_sedan", "car_suv", "car_pickup", "car_van", "light_cobra", "light_acorn", "hydrant", "pad_one", "pylon"]

## All of a square that can be walked on or run into: these, every tree, and what the builder put boxes round.
func _solids(k: Vector2i, f: PackFile, inst: Dictionary) -> Array[StaticBody3D]:
	var solids: Array[StaticBody3D] = _ground(f.faces(), Vector2(k) * chunk - Vector2(half, half))
	var b := f.boxes()
	for i in b.size() / 7:
		var o := i * 7
		_solid(solids, Vector3(b[o], b[o + 1], b[o + 2]), Vector3(b[o + 3], b[o + 4], b[o + 5]) * 2.0, b[o + 6])
	for name: String in inst:
		if not name in SOLID and not name.begins_with("tree_"):
			continue
		var data: PackedFloat32Array = inst[name]
		var parked: bool = name.begins_with("car_")
		for i in data.size() / 16:
			var o := i * 16
			var at := Vector3(data[o + 3], data[o + 7], data[o + 11])
			if parked:
				var size := Vector3(1.86, 1.5, Vehicles.LENGTH[name.substr(4)])
				_solid(solids, at + Vector3(0, 0.78, 0), size, atan2(data[o + 2], data[o + 10]))
			else:
				_solid(solids, at + Vector3(0, 1.5, 0), Vector3(0.36, 3.0, 0.36), 0.0)
	# A shelter is open to the street: what stops somebody is its wall at the back, its seat and the pane or the posts at its ends.
	var stops: PackedFloat32Array = inst.get("shelter", PackedFloat32Array())
	for o in range(0, stops.size(), 16):
		var t := _placed(stops, o)
		for q: Array in StopShape.walls(StopShape.south(info)):
			_solid(solids, t * (q[0] as Vector3), q[1], atan2(stops[o + 2], stops[o + 10]))
	_posts(solids, inst)
	return solids


## The posts of the signs. They stand by themselves, where a look down at the ground does not find them, and have one
## shape between them.
const UPRIGHT: Array[String] = ["sign_stop", "sign_stop_wide", "sign_post", "sign_post_36", "sign_post_42", "park_post"]
static var _upright: BoxShape3D = null

func _posts(solids: Array[StaticBody3D], inst: Dictionary) -> void:
	var down: Array = grid.hidden_things() if grid else []
	var body: StaticBody3D = null
	for name in UPRIGHT:
		var data: PackedFloat32Array = inst.get(name, PackedFloat32Array())
		for o in range(0, data.size(), 16):
			if body == null or body.get_shape_owners().size() >= BOXES:
				body = StaticBody3D.new()
				body.collision_layer = 2
				body.collision_mask = 0
				body.set_meta("posts", true)
				solids.append(body)
			var at := Vector3(data[o + 3], data[o + 7], data[o + 11])
			var one := body.create_shape_owner(body)
			body.shape_owner_set_transform(one, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.5, 0)))
			body.shape_owner_add_shape(one, _upright)
			if down.any(func(h: Array) -> bool: return h[0] == name and _over(h[1], at)):
				body.shape_owner_set_disabled(one, true)


## What is solid of the ground and the walls, in several bodies by where it is, so that they can be put in one by one.
const QUARTERS := 5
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
		body.set_meta("land", true)
		body.shape_owner_add_shape(body.create_shape_owner(body), shape)
		out.append(body)
	return out


## A body with hundreds of boxes takes ten milliseconds to put in, so there are several with some each.
const BOXES := 24

func _solid(bodies: Array[StaticBody3D], at: Vector3, size: Vector3, yaw: float) -> void:
	var body: StaticBody3D = null if bodies.is_empty() else bodies[-1]
	if body == null or not body.has_meta("boxes") or body.get_shape_owners().size() >= BOXES:
		body = StaticBody3D.new()
		body.set_meta("boxes", true)
		bodies.append(body)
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
	if l.k in ["speed", "bike", "buslane", "busend", "allway"]:
		root.position += f * SignArt.BEFORE
	match l.k:
		"shop":
			var t := _text(l.t, 0.46 if float(l.w) > 6.0 else 0.36, [Color(0.93, 0.9, 0.82), Color(0.95, 0.78, 0.3), Color(0.9, 0.9, 0.9)][int(l.c) % 3], 190.0)
			t.font = UI.sign_font(int(l.c) % 3)
			var width := UI.sign_font(int(l.c) % 3).get_string_size(l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * t.pixel_size
			if width > float(l.w):
				t.pixel_size *= float(l.w) / width
			if l.has("ink"):
				# Letters fixed to a pale wall.
				t.modulate = [Color(0.30, 0.09, 0.05), Color(0.05, 0.19, 0.21), Color(0.13, 0.10, 0.08)][int(l.c) % 3]
			if l.has("h"):
				# The name of a hotel, lit by itself and read from far off.
				t.pixel_size = minf(float(l.h) / 46.0, float(l.w) / t.font.get_string_size(l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)
				t.visibility_range_end = 190.0 + float(l.h) * 260.0
				t.shaded = false
			root.add_child(t)
		"street":
			SignArt.name_plate(root, l if l.has("c") else SignArt.spec(l.t))
		"speed":
			SignArt.speed(root, l.t, int(l.get("size", 0)))
		"allway":
			SignArt.all_way(root)
		"sign":
			SignArt.divided(root, l)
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


## What the ground is at a place (GroundKind). A floor or a slab the game itself has put there is as good as a street.
func under(p: Vector3) -> int:
	var k := key_at(p)
	var kind := _told_of(k, p)
	if kind == GroundKind.NONE:
		return GroundKind.PAVED      # nothing is here yet
	if kind == GroundKind.PAVED:
		return kind
	# Near the edge of a square the street may be the next one's.
	var x := p.x + half - k.x * chunk
	var z := p.z + half - k.y * chunk
	var i := -1 if x < GroundKind.OVER else (1 if x > chunk - GroundKind.OVER else 0)
	var j := -1 if z < GroundKind.OVER else (1 if z > chunk - GroundKind.OVER else 0)
	if i != 0 and _told_of(k + Vector2i(i, 0), p) == GroundKind.PAVED or j != 0 and _told_of(k + Vector2i(0, j), p) == GroundKind.PAVED or i != 0 and j != 0 and _told_of(k + Vector2i(i, j), p) == GroundKind.PAVED:
		return GroundKind.PAVED
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.4, 0), p - Vector3(0, 1.0, 0), 1))
	return kind if hit.is_empty() or hit.collider.has_meta("land") else GroundKind.PAVED


func _told_of(k: Vector2i, p: Vector3) -> int:
	# While a square is still on its way there is no more than a note of it.
	var node: Variant = _near.get(k)
	if not node is Node3D:
		node = _plain.get(k)
	if not node is Node3D or not node.has_meta("under"):
		return GroundKind.NONE
	return GroundKind.read(node.get_meta("under"), Vector2(p.x + half - k.x * chunk, p.z + half - k.y * chunk), chunk)


## The height of the ground (or a road, or a bridge) under a point, by a ray; `y` where there is none.
## No grass grows through the first of a way that goes off over the lawn beside a sidewalk: the ground under it is still lawn there.
func _mow() -> void:
	# The slabs that shelters and benches at bus stops stand on.
	for q: Dictionary in StopShape.lines(info).get("stops", []):
		for w: Array in [["shade", -2, 2, -1, 1], ["seat", -1, 2, 0, 0]]:
			if q.has(w[0]):
				var h := Vector2(q.h[0], q.h[1])
				for i in range(w[1], w[2] + 1):
					for j in range(w[3], w[4] + 1):
						grass.bare.append(Rect2(Vector2(q[w[0]][0], q[w[0]][2]) + h * i + Vector2(-h.y, h.x) * (j * 0.75 - 0.1), Vector2.ZERO).grow(0.5))
	for q: Dictionary in net.get("riverwalk", {}).get("walks", []):
		if q.w > 2.9:
			continue
		var gone := 0.0
		for i in range(3, q.pts.size(), 3):
			var a := Vector2(q.pts[i - 3], q.pts[i - 1])
			var b := Vector2(q.pts[i], q.pts[i + 2])
			var n := ceili(a.distance_to(b))
			for k in n:
				var p := a.lerp(b, (k + 0.5) / n)
				grass.bare.append(Rect2(p, Vector2.ZERO).grow(q.w / 2.0 + 0.1))
			gone += a.distance_to(b)
			if gone > 9.0:
				break


func ground(p: Vector3, y := 0.0, top := 300.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, 0, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else y
