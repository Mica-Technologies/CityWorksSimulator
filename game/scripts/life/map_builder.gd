class_name MapBuilder
extends RefCounted
## Builds a building from a map file (data/maps/*.json): ground, floors, walls with doors and
## windows, ceilings, lights, stairs, props, and the fire alarm devices.
##
## Map coordinates are metres: x east, z south, y up, origin at the site's north-west corner.

const SURFACE_SHADER := preload("res://shaders/life/surface.gdshader")
const WALL_INTERIOR := 0.14
const WALL_EXTERIOR := 0.3

## name: [pattern, base colour, alt colour, tile size, roughness, and how metallic if it is]
const SURFACES := {
	"paint": [0, Color(0.78, 0.77, 0.73), Color(0.8, 0.8, 0.8), 1.0, 0.85],
	"paint_blue": [0, Color(0.55, 0.66, 0.78), Color(0.5, 0.5, 0.5), 1.0, 0.85],
	"paint_green": [0, Color(0.66, 0.75, 0.62), Color(0.5, 0.5, 0.5), 1.0, 0.85],
	"paint_beige": [0, Color(0.86, 0.8, 0.68), Color(0.5, 0.5, 0.5), 1.0, 0.85],
	"block": [11, Color(0.86, 0.85, 0.8), Color(0.7, 0.69, 0.66), 0.4, 0.8],
	"tile": [1, Color(0.57, 0.55, 0.515), Color(0.41, 0.395, 0.37), 0.6, 0.5],
	"tile_dark": [1, Color(0.35, 0.36, 0.38), Color(0.2, 0.2, 0.2), 0.6, 0.35],
	"vct": [12, Color(0.57, 0.56, 0.515), Color(0.49, 0.48, 0.445), 0.3, 0.45],
	"ceiling": [2, Color(0.80, 0.80, 0.78), Color(0.90, 0.90, 0.89), 0.6, 0.95],
	"plaster": [0, Color(0.89, 0.88, 0.86), Color(0.9, 0.9, 0.9), 1.0, 0.95],
	"carpet": [3, Color(0.3, 0.33, 0.4), Color(0.2, 0.2, 0.2), 1.0, 1.0],
	"carpet_red": [3, Color(0.45, 0.16, 0.16), Color(0.2, 0.2, 0.2), 1.0, 1.0],
	"brick": [4, Color(0.55, 0.27, 0.2), Color(0.72, 0.7, 0.66), 1.0, 0.9],
	"brick_tan": [4, Color(0.74, 0.62, 0.47), Color(0.78, 0.76, 0.72), 1.0, 0.9],
	"brick_brown": [4, Color(0.40, 0.23, 0.17), Color(0.56, 0.52, 0.47), 1.0, 0.9],
	# Plaster over block, with a darker band at the foot of the wall: the alt color.
	"stucco_sand": [10, Color(0.74, 0.62, 0.45), Color(0.47, 0.35, 0.24), 1.0, 0.95],
	"stucco_cream": [10, Color(0.80, 0.74, 0.62), Color(0.58, 0.44, 0.31), 1.0, 0.95],
	"stucco_clay": [10, Color(0.60, 0.41, 0.28), Color(0.40, 0.25, 0.17), 1.0, 0.95],
	"stucco_trim": [0, Color(0.52, 0.36, 0.24), Color(0.5, 0.5, 0.5), 1.0, 0.95],
	"precast": [5, Color(0.76, 0.73, 0.67), Color(0.5, 0.5, 0.5), 40.0, 0.9],
	"concrete": [5, Color(0.62, 0.62, 0.6), Color(0.5, 0.5, 0.5), 1.5, 0.9],
	"wood": [6, Color(0.55, 0.38, 0.22), Color(0.3, 0.2, 0.12), 1.0, 0.6],
	"oak": [9, Color(0.50, 0.33, 0.18), Color(0.36, 0.22, 0.11), 1.0, 0.5],
	"walnut": [9, Color(0.27, 0.15, 0.085), Color(0.16, 0.085, 0.045), 1.0, 0.42],
	"asphalt": [7, Color(0.18, 0.18, 0.19), Color(0.2, 0.2, 0.2), 1.0, 0.95],
	"grass": [8, Color(0.24, 0.36, 0.14), Color(0.34, 0.42, 0.2), 1.0, 1.0],
	"steel_paint": [0, Color(0.17, 0.20, 0.23), Color(0.5, 0.5, 0.5), 1.0, 0.55],
	"metal": [0, Color(0.55, 0.57, 0.6), Color(0.5, 0.5, 0.5), 1.0, 0.5, 0.5],
	"dark": [0, Color(0.12, 0.12, 0.13), Color(0.1, 0.1, 0.1), 1.0, 0.6],
	"white": [0, Color(0.95, 0.95, 0.95), Color(0.9, 0.9, 0.9), 1.0, 0.5],
	"red": [0, Color(0.6, 0.08, 0.06), Color(0.5, 0.5, 0.5), 1.0, 0.5],
}

## Everything of this building hangs under here. In a town each building has its own.
var root: Node3D
## Its automatic doors stand open while its power is off.
var power := true
## Is anyone but the player near this point? Set by the building's crowd.
var people_near: Callable
## Only the outside is built: a building nobody can go into this time.
var shell := false
## The town lays the ground and the road.
var in_town := false
## How high the site lies: the map's own heights are from here.
var base := 0.0
var system: FireSystem
var map: Dictionary
var pending_devices: Array = []
## The site's corner: patterns are laid out from it, not from the middle of a ten-kilometre map.
var origin := Vector3.ZERO
var _materials := {}
var _models := {}      # built props, by model, size and options
var _glass: StandardMaterial3D
var signs: RoomSigns
var ceilings: Ceilings
var joined: Joined
## The floor being built: its walls.
var _walls: Array = []
var _wall_now := {}
var _centre := Vector2.ZERO
var _rooms: Array = []
var _all_rooms: Array = []
var _floor_y := 0.0
## Doorways between rooms (and to the outside, room -1): {a, b, mid, width, top, door}.
var portals: Array = []
## Every fire alarm system in the map, by id. `system` is the first: devices that name no
## system, and devices placed in build mode, join it.
var systems := {}

## A system was created after the map loaded (a new control panel placed in Edit mode).
signal system_added(s: FireSystem)


func _init(world_root: Node3D, fire_system: FireSystem) -> void:
	root = world_root
	system = fire_system
	systems[fire_system.system_id] = fire_system


## The building is gone. This and the helpers hold on to one another, and none of it would ever be freed:
## its plan, every model made for it and all their surfaces.
func let_go() -> void:
	for h: Variant in [joined, ceilings, signs]:
		if h:
			h.builder = null
	joined = null
	ceilings = null
	signs = null
	people_near = Callable()
	portals = []
	map = {}
	# New ones, not emptied: the plan and the fire have some of these lists too.
	_materials = {}
	_models = {}
	_walls = []
	_rooms = []
	_all_rooms = []
	_wall_now = {}
	_devices = []
	pending_devices = []


## Creates the map's systems from its "systems" list (the first is the one passed to _init,
## renamed). A map without the list has one system.
func make_systems(defs: Array) -> void:
	for i in defs.size():
		var def: Dictionary = defs[i]
		var s: FireSystem = system if i == 0 else FireSystem.new()
		if i == 0:
			systems.erase(s.system_id)
		s.system_id = def.get("id", "system%d" % i)
		s.system_name = def.get("name", s.system_name)
		s.load_program(def.get("program", {}))
		if i > 0:
			s.name = "FireSystem_" + s.system_id
			root.add_child(s)
		systems[s.system_id] = s


## A new, empty fire alarm system with an id no other system in the map uses.
func new_system() -> FireSystem:
	var n := systems.size() + 1
	while systems.has("sys%d" % n):
		n += 1
	var s := FireSystem.new()
	s.system_id = "sys%d" % n
	s.system_name = "Fire Alarm System %d" % n
	s.name = "FireSystem_" + s.system_id
	root.add_child(s)
	systems[s.system_id] = s
	system_added.emit(s)
	return s


## A system with nothing left on it (its last panel removed) leaves the building. The map's
## first system stays: new devices join it.
signal system_removed(s: FireSystem)


func drop_system(s: FireSystem) -> void:
	if s == system or not systems.has(s.system_id):
		return
	systems.erase(s.system_id)
	system_removed.emit(s)
	s.queue_free()


## The nodes of a group that belong to this building.
func mine(group: String) -> Array:
	return root.get_tree().get_nodes_in_group(group).filter(func(n): return root.is_ancestor_of(n) and not n.is_queued_for_deletion())


var _devices: Array = []
var _devices_at := -1


## Every device of the building, listed again only when one has come or gone somewhere. The list is shared:
## filter it, never change it.
func devices() -> Array:
	if _devices_at != Device.changes:
		_devices_at = Device.changes
		_devices = mine("devices")
	return _devices


func surface(name: String) -> Material:
	if _materials.has(name):
		return _materials[name]
	if name.begins_with("lot_"):
		return Mats.of(name)
	var s: Array = SURFACES.get(name, SURFACES.paint)
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER
	m.set_shader_parameter("origin", origin)
	m.set_shader_parameter("pattern", s[0])
	m.set_shader_parameter("base_color", s[1])
	m.set_shader_parameter("alt_color", s[2])
	m.set_shader_parameter("tile_size", s[3])
	m.set_shader_parameter("base_roughness", s[4])
	m.set_shader_parameter("base_metallic", s[5] if s.size() > 5 else 0.0)
	_materials[name] = m
	return m


## Gives a frame back when this one has had its share, so that a building going up as the player
## drives past does not stop the picture.
var patient := false
var _since := 0


func _breathe() -> void:
	Boot.breathe()
	if patient and Time.get_ticks_usec() - _since > 3500:
		await root.get_tree().process_frame
		_since = Time.get_ticks_usec()


func build(map_data: Dictionary) -> void:
	_since = Time.get_ticks_usec()
	map = map_data
	system.system_name = map.get("name", "Building")
	make_systems(map.get("systems", []))
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.6, 0.75, 0.8, 0.22)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.roughness = 0.05
	_glass.metallic_specular = 1.0
	if shell:
		show_glass(false)

	joined = Joined.new(self)
	ceilings = Ceilings.new(self)
	signs = RoomSigns.new(self)
	if not in_town:
		Props.set_power(true)      # in the city it may be out in the building the player is in
	power = true
	var site: Array = map.get("site", [0, 0, 60, 60])
	_ground(site)
	var laid: Array[Rect2] = []
	for p in map.get("paving", []):
		# Paving laid over other paving sits a little higher: level with it, the two would flicker.
		var over := Rect2(p.rect[0], p.rect[1], p.rect[2] - p.rect[0], p.rect[3] - p.rect[1])
		var under := laid.filter(func(q): return q.intersects(over)).size()
		laid.append(over)
		_slab(Vector3(p.rect[0], base - 0.03, p.rect[1]), Vector3(p.rect[2], base - 0.012 + 0.006 * under + p.get("y", 0.0), p.rect[3]), ("lot_" if in_town and p.get("surface", "concrete") in ["asphalt", "concrete"] else "") + p.get("surface", "concrete"))
	for f in map.get("floors", []):
		await _floor(f)
	for r in map.get("roofs", []):
		_roof(r)
		await _breathe()
	if not shell:
		for s in map.get("stairs", []):
			_stairs(s)
			await _breathe()
		for s in map.get("switchbacks", []):
			await Stairwell.build(self, s)
			await _breathe()
	_place_occluder()
	await _breathe()
	for p in map.get("props", []):
		if not shell or _open_air(p):
			_prop(p)
			await _breathe()
	if in_town and not shell:
		await _gather_indoors()
	await joined.finish()
	pending_devices = map.get("devices", []).duplicate()


## A prop out of doors: over no room.
func _open_air(p: Dictionary) -> bool:
	var b: Array = p.box
	var q := Vector2(b[0] + b[3], b[2] + b[5]) / 2.0
	return not _all_rooms.any(func(e): return q.x > e.rect[0] and q.x < e.rect[2] and q.y > e.rect[1] and q.y < e.rect[3])


## Clear window glass, or from far off (and in a building nobody can enter) dark reflecting glass
## that shows nothing of the rooms behind it.
func show_glass(clear: bool) -> void:
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if clear else BaseMaterial3D.TRANSPARENCY_DISABLED
	_glass.albedo_color = Color(0.6, 0.75, 0.8, 0.22) if clear else Color(0.11, 0.14, 0.16)
	_glass.emission_enabled = not clear
	_glass.emission = Color(1.0, 0.78, 0.48)
	_glass.emission_energy_multiplier = 0.55 * night if not clear else 0.0


## 0 by day, 1 at night: how far lit windows show from across town.
var night := 0.0


## Everything inside the rooms, under one node: hidden in one go when the player is far off.
var indoors: Node3D


func _gather_indoors() -> void:
	indoors = Node3D.new()
	indoors.name = "Indoors"
	root.add_child(indoors)
	for c in root.get_children():
		if c is Node3D and c != indoors and not (c is Door) and not (c is OccluderInstance3D) and _well_inside(c.position):
			root.remove_child(c)
			indoors.add_child(c)
		await _breathe()


## Inside a room and clear of its walls, so the outside walls and what is in them stay.
func _well_inside(p: Vector3) -> bool:
	for e in _all_rooms:
		var r: Array = e.rect
		if p.x > r[0] + 0.12 and p.x < r[2] - 0.12 and p.z > r[1] + 0.12 and p.z < r[3] - 0.12 and p.y > e.y0 - 0.1 and p.y < e.y1 + 0.06:
			return true
	return false


func _ground(site: Array) -> void:
	if in_town:
		_slab(Vector3(site[0], base - 0.4, site[1]), Vector3(site[2], base - 0.02, site[3]), "lot_grass")
		return
	_slab(Vector3(site[0] - 40, -0.5, site[1] - 40), Vector3(site[2] + 40, -0.02, site[3] + 40), "grass")


# ---------------------------------------------------------------- primitives

## A box of the building itself: drawn with the others around it, and stopping people if `collide`.
func _box(lo: Vector3, hi: Vector3, mat: Material, collide := true) -> Dictionary:
	if collide:
		joined.solid(lo, hi)
	var at := Transform3D(Basis.IDENTITY, (lo + hi) / 2.0)
	if mat is ShaderMaterial and mat.get_shader_parameter("pattern") == 9:
		# Joinery: its grain runs from its own middle, so it stays by itself.
		var mi := MeshInstance3D.new()
		mi.mesh = _box_mesh((hi - lo).abs())
		mi.material_override = mat
		mi.position = at.origin
		root.add_child(mi)
		return {}
	return joined.box(at, (hi - lo).abs(), mat)


## The same size of box is the same mesh, so that the renderer can draw all of them at once.
func _box_mesh(size: Vector3) -> BoxMesh:
	if not _models.has(size):
		var bm := BoxMesh.new()
		bm.size = size
		_models[size] = bm
	return _models[size]


## Small things are left out from far off, where they would be a few pixels: a large building has
## thousands of them behind its windows.
static func fade_far(mi: MeshInstance3D) -> void:
	var size := mi.get_aabb().size[mi.get_aabb().size.max_axis_index()]
	if size < 1.6:
		mi.visibility_range_end = (30.0 if size < 0.6 else 50.0) * (0.7 if GameState.g_detail == 0 else 1.0)
		mi.visibility_range_end_margin = 3.0


## What stands behind the walls and floors need not be drawn: each big box adds a face down its
## middle to one occluder for the whole building.
var _occluder_points := PackedVector3Array()
var _occluder_faces := PackedInt32Array()


func _hides(lo: Vector3, hi: Vector3) -> void:
	var a := lo.min(hi)
	var size := (hi - lo).abs()
	var thin := size.min_axis_index()
	var u := (thin + 1) % 3
	var v := (thin + 2) % 3
	if size[u] * size[v] < 1.0 or minf(size[u], size[v]) < 0.4 or size[thin] > 0.6:
		return
	a[thin] += size[thin] / 2.0
	var n := _occluder_points.size()
	for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
		var p := a
		p[u] += size[u] * c[0]
		p[v] += size[v] * c[1]
		_occluder_points.append(p)
	_occluder_faces.append_array([n, n + 1, n + 2, n, n + 2, n + 3])


func _place_occluder() -> void:
	if _occluder_faces.is_empty():
		return
	var o := ArrayOccluder3D.new()
	o.set_arrays(_occluder_points, _occluder_faces)
	var oi := OccluderInstance3D.new()
	oi.occluder = o
	root.add_child(oi)


func _slab(lo: Vector3, hi: Vector3, surf: String, collide := true) -> Dictionary:
	_hides(lo, hi)
	return _box(lo, hi, surface(surf), collide)


# ---------------------------------------------------------------- floors, rooms, walls

func _floor(f: Dictionary) -> void:
	var y: float = f.get("y", 0.0)
	var h: float = f.get("height", 3.0)
	var sum := Vector2.ZERO
	var area := 0.0
	_walls = f.get("walls", [])   # first: a room's daylight depends on its windows
	for room in f.get("rooms", []):
		var rr: Array = room.rect
		var ar: float = (rr[2] - rr[0]) * (rr[3] - rr[1])
		sum += Vector2(rr[0] + rr[2], rr[1] + rr[3]) / 2.0 * ar
		area += ar
	if area > 0.0:
		_centre = sum / area
	_rooms = f.get("rooms", [])
	_floor_y = y
	for room in f.get("rooms", []):
		var ceil_y: float = y + (room.get("ceiling_height", h - 0.05) if room.get("ceiling", "ceiling") != "none" else room.get("ceiling_height", h))
		# A room open to a higher roof (a gym, a warehouse) reaches up to that roof.
		_all_rooms.append({"room": room, "y0": y - 0.2, "y1": maxf(y + h, ceil_y), "floor_y": y, "ceil_y": ceil_y,
			"rect": room.rect, "name": String(room.get("name", "Room"))})
		if room.has("fuel"):
			_all_rooms[-1].fuel = float(room.fuel)
	if shell:
		for w in _walls:
			if w.get("exterior", false):
				await _wall(w, y, h)
		return
	for room in f.get("rooms", []):
		var r: Array = room.rect
		# "floor": "none" leaves the slab out: a stairwell open to the flight below (the map gives
		# its landings as props).
		if room.get("floor", "vct") != "none":
			_slab(Vector3(r[0], y - 0.12, r[1]), Vector3(r[2], y, r[3]), room.get("floor", "vct"))
		if room.get("ceiling", "ceiling") != "none":
			var ch: float = room.get("ceiling_height", h - 0.05)
			var slab := _slab(Vector3(r[0], y + ch, r[1]), Vector3(r[2], y + ch + 0.05, r[3]), Ceilings.surface_for(room))
			ceilings.furnish(room, slab, y + ch, ch)
			_room_probe(r, y, ch)
		elif room.has("light_spacing"):
			# Open to the roof deck: high-bay fixtures hang a little below it.
			var deck: float = room.get("ceiling_height", h)
			ceilings.furnish(room, {}, y + deck, deck)
			_room_probe(r, y, _open_height(r, deck, h))
		elif _is_service(room):
			# Bare rooms under the deck: a strip light, and no probe (they stay as they were).
			ceilings.furnish(room, {}, y + float(room.get("ceiling_height", h)), h)
			_room_probe(r, y, _open_height(r, float(room.get("ceiling_height", h)), h))
		if room.get("ceiling", "ceiling") == "none" and String(room.get("name", "")).to_lower().begins_with("stair") and not _is_service(room) and not room.has("ceiling_height"):
			_room_probe(r, y, _open_height(r, h, h))
		ceilings.wall_lights(room, y)
		await _breathe()
	for w in _walls:
		await _wall(w, y, h)
		await _breathe()
	await _open_boundaries(f.get("walls", []), y)


## Rooms that meet with no wall between them (a lobby opening onto a corridor) are one open
## space for smoke, heat and water: a doorway as wide as the gap and as tall as the ceiling.
func _open_boundaries(walls: Array, y: float) -> void:
	var first := _all_rooms.size() - _rooms.size()
	for i in range(first, _all_rooms.size()):
		await _breathe()
		for j in range(i + 1, _all_rooms.size()):
			var ra: Array = _all_rooms[i].rect
			var rb: Array = _all_rooms[j].rect
			var segs := []
			# Shared vertical edge (constant x) or horizontal edge (constant z).
			for pair in [[ra[2], rb[0]], [rb[2], ra[0]]]:
				if is_equal_approx(pair[0], pair[1]):
					var z0: float = maxf(ra[1], rb[1])
					var z1: float = minf(ra[3], rb[3])
					if z1 - z0 > 0.2:
						segs.append([Vector2(pair[0], z0), Vector2(pair[0], z1)])
			for pair in [[ra[3], rb[1]], [rb[3], ra[1]]]:
				if is_equal_approx(pair[0], pair[1]):
					var x0: float = maxf(ra[0], rb[0])
					var x1: float = minf(ra[2], rb[2])
					if x1 - x0 > 0.2:
						segs.append([Vector2(x0, pair[0]), Vector2(x1, pair[0])])
			var top: float = minf(_all_rooms[i].ceil_y, _all_rooms[j].ceil_y) - y
			for s in segs:
				# Only the walls along this edge can cover it.
				var edge := Rect2(s[0], Vector2.ZERO).expand(s[1]).grow(0.2)
				var along := walls.filter(func(w: Dictionary) -> bool: return edge.intersects(Rect2(Vector2(w.a[0], w.a[1]), Vector2.ZERO).expand(Vector2(w.b[0], w.b[1])).grow(0.05)))
				var length: float = s[0].distance_to(s[1])
				var steps := int(ceil(length / 0.1))
				var run_start := -1.0
				for k in steps + 1:
					var t := minf(k * 0.1, length)
					var p: Vector2 = s[0].lerp(s[1], t / length)
					var open := k < steps and not _wall_covers(along, p)
					if open and run_start < 0.0:
						run_start = t
					elif not open and run_start >= 0.0:
						var w := t - run_start
						if w >= 0.3:
							_bulkhead(i, j, s[0].lerp(s[1], (run_start - 0.1) / length), s[0].lerp(s[1], (t + 0.1) / length))
							var mid: Vector2 = s[0].lerp(s[1], (run_start + t) / 2.0 / length)
							portals.append({"a": i, "b": j, "mid": Vector3(mid.x, y, mid.y), "width": w, "top": top, "door": null})
						run_start = -1.0


## Where a lower ceiling meets a higher one with no wall between: a face closes the step.
func _bulkhead(i: int, j: int, p0: Vector2, p1: Vector2) -> void:
	for k in [i, j]:
		if _all_rooms[k].room.get("ceiling", "ceiling") == "none":
			return
	var lo: float = minf(_all_rooms[i].ceil_y, _all_rooms[j].ceil_y)
	var hi: float = maxf(_all_rooms[i].ceil_y, _all_rooms[j].ceil_y)
	if hi - lo < 0.02:
		return
	var half := Vector2(WALL_INTERIOR / 2.0, 0.0) if is_equal_approx(p0.x, p1.x) else Vector2(0.0, WALL_INTERIOR / 2.0)
	_slab(Vector3(p0.x - half.x, lo - 0.004, p0.y - half.y), Vector3(p1.x + half.x, hi + 0.04, p1.y + half.y), "paint")


func _wall_covers(walls: Array, p: Vector2) -> bool:
	for w in walls:
		var a := Vector2(w.a[0], w.a[1])
		var b := Vector2(w.b[0], w.b[1])
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if (a + ab * t).distance_to(p) < 0.12:
			return true
	return false


## Indoors, surfaces must not reflect or be lit by the outdoor sky: a probe per room gives it
## its own reflections and a dim ambient light instead.
var _probes := 0


## How high a room without a ceiling is closed in: as high as the lowest of its four sides, whose walls are as high as the
## storey if they do not say otherwise. Where its probe ended below that, sky lay along the top of a wall.
func _open_height(r: Array, h: float, storey: float) -> float:
	var sides := [storey, storey, storey, storey]
	for w: Dictionary in _walls:
		var a := Vector2(w.a[0], w.a[1])
		var b := Vector2(w.b[0], w.b[1])
		for i in 2:
			var j := 1 - i
			# Along this side, for more than the corner.
			if absf(a[i] - b[i]) > 0.05 or minf(maxf(a[j], b[j]), r[j + 2]) - maxf(minf(a[j], b[j]), r[j]) < 0.3:
				continue
			for e in 2:
				if absf(a[i] - float(r[i + e * 2])) < 0.25:
					sides[i * 2 + e] = maxf(sides[i * 2 + e], float(w.get("height", storey)))
	return maxf(h, sides.min())


func _room_probe(r: Array, y: float, h: float) -> void:
	# One more probe than the renderer has room for (project setting reflection_count) crashes it.
	_probes += 1
	if _probes > (400 if in_town else 120):   # in a town only the nearest are shown (Premises._thin_probes)
		return
	var probe := ReflectionProbe.new()
	probe.size = Vector3(r[2] - r[0] + 0.3, h + 0.2, r[3] - r[1] + 0.3)
	probe.position = Vector3((r[0] + r[2]) / 2.0, y + h / 2.0, (r[1] + r[3]) / 2.0)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.63, 0.62, 0.60)
	probe.ambient_color_energy = 0.45
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.blend_distance = 0.05   # a wide fade would let the sky back in at the walls and floor
	probe.add_to_group("room_probes")
	probe.set_meta("windows", _window_light(r, y))
	probe.set_meta("home", self)
	probe.visible = not in_town   # Premises shows the nearest
	root.add_child(probe)


## How much daylight a room gets, 0 to 1: the windows and glass doors in its outside walls against
## its floor.
func _window_light(r: Array, y: float) -> float:
	var glass := 0.0
	for w in _walls:
		if not w.get("exterior", false):
			continue
		var a := Vector2(w.a[0], w.a[1])
		var dir := (Vector2(w.b[0], w.b[1]) - a).normalized()
		for o in w.get("openings", []):
			var at: Vector2 = a + dir * float(o.at)
			if o.get("type", "door") in ["window", "glassdoor"] and at.x > r[0] - 0.3 and at.x < r[2] + 0.3 and at.y > r[1] - 0.3 and at.y < r[3] + 0.3:
				glass += float(o.w) * (float(o.get("h", 2.15)) - (float(o.get("sill", 0.9)) if o.type == "window" else 0.0))
	return clampf(0.03 + glass / ((r[2] - r[0]) * (r[3] - r[1])) * 7.0, 0.0, 1.0)


## Each ceiling light panel's footprint: {"y": ceiling height, "lo"/"hi": Vector2 corners in x/z}.
var light_panels: Array[Dictionary] = []
## How far a ceiling device keeps from a light panel's edge (its own radius and a little air).
const LIGHT_CLEARANCE := 0.3


const CIRCULATION := ["corridor", "hall", "lobby", "foyer", "vestibule", "stair", "entry", "concourse"]
## Rooms with painted steel doors, and rooms whose doors have a narrow window to see who is behind.
const STEEL_DOORS := ["electrical", "riser", "mechanical", "warehouse", "stair"]
const VISION_DOORS := ["stair", "classroom", "conference", "gym", "cafeteria", "open office", "it room", "break room", "cafe"]
const SELF_CLOSING := ["restroom", "stair", "electrical", "riser", "guest", "custodian", "it room", "fire command"]


## The zone a device at this point reports in: the name of the room it is in (any floor), or
## "EXTERIOR" outside the building.
func zone_at(pos: Vector3) -> String:
	# Walls are built inside the room rects and exterior skins outside them, so a device on a
	# room's wall is inside its rect and one on the building's outside face is not.
	var i := room_index(pos)
	if i < 0:
		return "EXTERIOR"
	var room: Dictionary = _all_rooms[i].room
	return String(room.get("zone", room.get("name", "ZONE"))).to_upper()


## The index in `rooms()` of the room at this point on the floor being built, or -1 (outside).
func _room_index_at(p: Vector2) -> int:
	for i in _all_rooms.size():
		var e: Dictionary = _all_rooms[i]
		var r: Array = e.rect
		if is_equal_approx(e.floor_y, _floor_y) and p.x > r[0] and p.x < r[2] and p.y > r[1] and p.y < r[3]:
			return i
	return -1


## Every room of the building: {name, rect [x0, z0, x1, z1], floor_y, ceil_y}.
func rooms() -> Array:
	return _all_rooms


## The index in `rooms()` of the room around a point (any floor), or -1 outside. Uses the room's
## shape, never a device's zone label, which the player can rename.
func room_index(pos: Vector3) -> int:
	# Where floors overlap, the highest room whose floor is not above the point wins.
	var best := -1
	for i in _all_rooms.size():
		var e: Dictionary = _all_rooms[i]
		var r: Array = e.rect
		if pos.x >= r[0] and pos.x <= r[2] and pos.z >= r[1] and pos.z <= r[3] and pos.y >= e.y0 and pos.y <= e.y1 + 0.2:
			if best < 0 or FireSim._floor_rank(e.floor_y, pos.y) > FireSim._floor_rank(_all_rooms[best].floor_y, pos.y):
				best = i
	return best


func _room_at(p: Vector2) -> Dictionary:
	for room in _rooms:
		var r: Array = room.rect
		if p.x > r[0] and p.x < r[2] and p.y > r[1] and p.y < r[3]:
			return room
	return {}


func _is_service(room: Dictionary) -> bool:
	var n: String = room.get("name", "").to_lower()
	return ["electric", "riser", "storage", "mechanical"].any(func(c): return n.contains(c))


func _is_circulation(room: Dictionary) -> bool:
	if room.has("circulation"):
		return room.circulation
	var n: String = room.get("name", "").to_lower()
	return CIRCULATION.any(func(c): return n.contains(c))


## Which way a door swings: exits open outward (egress), and doors off a corridor open into the
## room, never into the corridor; otherwise into the smaller room.
func _swing_for(mid: Vector2, dir: Vector2, ext: bool) -> int:
	var n := Vector2(-dir.y, dir.x)
	var into := n
	if ext:
		into = _outward(mid, n)
	else:
		var ra := _room_at(mid + n * 0.6)
		var rb := _room_at(mid - n * 0.6)
		if ra.is_empty() or rb.is_empty():
			into = n if rb.is_empty() else -n
		elif _is_circulation(ra) != _is_circulation(rb):
			into = -n if _is_circulation(ra) else n
		else:
			var area := func(r: Dictionary) -> float: return (r.rect[2] - r.rect[0]) * (r.rect[3] - r.rect[1])
			into = n if area.call(ra) <= area.call(rb) else -n
	# The hinge turning +90 degrees moves the leaf toward -n.
	return -1 if into.dot(n) > 0.0 else 1


## A straight wall from a to b (x, z) with openings: doors, windows, glass doors.
func _wall(w: Dictionary, y: float, h: float) -> void:
	_wall_now = w
	var a := Vector2(w.a[0], w.a[1])
	var b := Vector2(w.b[0], w.b[1])
	var ext: bool = w.get("exterior", false)
	var t: float = w.get("thickness", WALL_EXTERIOR if ext else WALL_INTERIOR)
	var wh: float = w.get("height", h)
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var inside: String = w.get("surface", "paint")
	var outside: String = w.get("outside", "brick" if ext else inside)
	if ext and in_town:
		outside = Scenery.look().outside.get(outside, outside)
	var openings: Array = w.get("openings", []).duplicate()
	openings.sort_custom(func(p, q): return p.at < q.at)
	var cursor := 0.0
	for o in openings:
		var ow: float = o.get("w", 0.95)
		var start: float = o.at - ow / 2.0
		_wall_piece(a, dir, cursor, start, y, y + wh, t, inside, outside, ext)
		var top: float = o.get("h", 2.15)
		var type: String = o.get("type", "door")
		var sill: float = o.get("sill", 0.9) if type == "window" else 0.0
		if top < wh:
			_wall_piece(a, dir, start, start + ow, y + top, y + wh, t, inside, outside, ext)
		if sill > 0.0:
			_wall_piece(a, dir, start, start + ow, y, y + sill, t, inside, outside, ext)
		var mid: Vector2 = a + dir * float(o.at)
		var door: Door = null
		match type:
			"window":
				_glass_pane(mid, dir, ow, y + sill, y + top, ext)
			"glassdoor":
				door = _door(mid, dir, ow, y, top, t, true, ext, o)
			"door":
				door = _door(mid, dir, ow, y, top, t, false, ext, o)
			"overhead":
				# A rolled-down loading dock door: a steel panel across the opening, shut.
				var across := Vector2(absf(dir.y), absf(dir.x)) * 0.06
				var e0 := mid - dir * ow / 2.0
				var e1 := mid + dir * ow / 2.0
				_slab(Vector3(minf(e0.x, e1.x) - across.x, y, minf(e0.y, e1.y) - across.y),
					Vector3(maxf(e0.x, e1.x) + across.x, y + top, maxf(e0.y, e1.y) + across.y), "metal")
			"bay":
				# One that opens, for vehicles. Its panels run back into the building.
				var bay := BayDoor.new().setup(self, ow - 0.06, top - 0.04, o.get("color", "red"))
				var out := _outward(mid, Vector2(-dir.y, dir.x))
				bay.position = Vector3(mid.x, y, mid.y)
				bay.rotation.y = atan2(-out.x, -out.y)
				root.add_child(bay)
				_door_frame(mid, dir, ow, y, top, t, "frame_paint")
		if type not in ["window", "overhead", "bay"]:
			# Smoke, heat, fire and water pass between rooms through doorways.
			var n := Vector2(-dir.y, dir.x)
			portals.append({"a": _room_index_at(mid + n * 0.6), "b": _room_index_at(mid - n * 0.6),
				"mid": Vector3(mid.x, y, mid.y), "width": door.clear_width() if door else ow, "top": top, "door": door})
			if door == null:
				_door_frame(mid, dir, ow, y, top, t, "frame_paint")
			_room_sign(w, mid, dir, ow, t, y, top, float(o.at), length, openings, o)
		cursor = start + ow
		# A corridor wall has a dozen doors in it.
		await _breathe()
	_wall_piece(a, dir, cursor, length, y, y + wh, t, inside, outside, ext, length)


## Which way a wall faces the weather: the side with no room on it. Between a high room and a low
## one that is the low side (the wall shows above its roof). A building with wings has walls that
## face its own middle, so the middle only decides where the rooms do not.
func _outward(mid: Vector2, n: Vector2) -> Vector2:
	var tops := []
	for q in [mid + n * 0.6, mid - n * 0.6]:
		var top := -1.0
		for room in _rooms:
			var r: Array = room.rect
			if q.x > r[0] and q.x < r[2] and q.y > r[1] and q.y < r[3]:
				top = maxf(top, room.get("ceiling_height", 3.0))
		tops.append(top)
	if absf(tops[0] - tops[1]) > 0.5:
		return n if tops[0] < tops[1] else -n
	return n if (mid + n).distance_to(_centre) >= (mid - n).distance_to(_centre) else -n


func _wall_piece(a: Vector2, dir: Vector2, s0: float, s1: float, y0: float, y1: float, t: float, inside: String, outside: String, ext: bool, wall_len := -1.0) -> void:
	if s1 - s0 < 0.005 or y1 - y0 < 0.005:
		return
	var p0 := a + dir * s0
	var p1 := a + dir * s1
	var n := Vector2(-dir.y, dir.x)
	# The outside skin goes on the side away from the middle of the building.
	var mid2 := (p0 + p1) / 2.0
	n = _outward(mid2, n)
	if s0 <= 0.001:
		p0 -= dir * _past_end(p0, dir, t)
	if wall_len > 0.0 and s1 >= wall_len - 0.001:
		p1 += dir * _past_end(p1, dir, t)
	var lo2 := p0.min(p1)
	var hi2 := p0.max(p1)
	var half := Vector2(abs(n.x), abs(n.y)) * t / 2.0
	lo2 -= half
	hi2 += half
	_hides(Vector3(lo2.x, y0, lo2.y), Vector3(hi2.x, y1, hi2.y))
	if not ext:
		# Its top would else lie in the floor above and show through it.
		y1 -= 0.004
	var lo := Vector3(lo2.x, y0, lo2.y)
	var hi := Vector3(hi2.x, y1, hi2.y)
	_box(lo, hi, surface(inside), false)
	var skinned := ext and outside != inside
	joined.solid(lo, hi, Vector3(n.x, 0, n.y) if skinned else Vector3.ZERO)
	if skinned:
		# The building's outside face: a thin skin on the side given by `outside_side`.
		var size := hi - lo
		if abs(n.x) > 0.5:
			size.x = 0.02
		else:
			size.z = 0.02
		joined.box(Transform3D(Basis.IDENTITY, (lo + hi) / 2.0 + Vector3(n.x, 0, n.y) * (t / 2.0 + 0.011)), size, surface(outside), false)


## How far a wall runs on past its end so the corner closes: into the wall it meets, stopping just
## short of that wall's far face (level with it, the two would flicker); not at all where another
## wall carries straight on.
func _past_end(at: Vector2, dir: Vector2, t: float) -> float:
	var past := t / 2.0
	for w in _walls:
		if is_same(w, _wall_now):
			continue
		var a := Vector2(w.a[0], w.a[1])
		var b := Vector2(w.b[0], w.b[1])
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) > 0.01:
			continue
		var along := absf((b - a).normalized().dot(dir))
		if along < 0.1:
			past = float(w.get("thickness", WALL_EXTERIOR if w.get("exterior", false) else WALL_INTERIOR)) / 2.0 - 0.003
		else:
			return 0.0
	return past


func _glass_pane(mid: Vector2, dir: Vector2, w: float, y0: float, y1: float, ext: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh(Vector3(w, y1 - y0, 0.02))
	mi.material_override = _glass
	mi.position = Vector3(mid.x, (y0 + y1) / 2.0, mid.y)
	mi.rotation.y = -atan2(dir.y, dir.x)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# A dark metal frame with mullions about a metre apart, and a sill that sheds rain outside.
	var frame := surface("dark")
	var turn := Transform3D(Basis(Vector3.UP, mi.rotation.y), Vector3(mid.x, 0, mid.y))
	var bar := func(lo: Vector3, hi: Vector3, mat: Material) -> void:
		joined.box(turn * Transform3D(Basis.IDENTITY, (lo + hi) / 2.0), (hi - lo).abs(), mat, false)
	const BAR := 0.05
	var hw := w / 2.0
	for yy in [y0 + BAR / 2.0, y1 - BAR / 2.0]:
		bar.call(Vector3(-hw, yy - BAR / 2.0, -0.05), Vector3(hw, yy + BAR / 2.0, 0.05), frame)
	var panes := maxi(1, roundi(w / 1.1))
	for i in panes + 1:
		var x := clampf(-hw + w * i / panes, -hw + BAR / 2.0, hw - BAR / 2.0)
		bar.call(Vector3(x - BAR / 2.0, y0 + BAR, -0.045), Vector3(x + BAR / 2.0, y1 - BAR, 0.045), frame)
	if not ext:
		return
	var n := Vector2(-dir.y, dir.x)
	var out := 1.0 if _outward(mid, n) == n else -1.0
	bar.call(Vector3(-hw - 0.05, y0 - 0.07, 0.05 * out), Vector3(hw + 0.05, y0 + 0.004, (WALL_EXTERIOR / 2.0 + 0.06) * out), surface("precast"))


## Doors that shut themselves: the building's outside doors, stairs, restrooms, guest rooms and the
## rooms that stay locked or fire-rated, and any door the map has shut. "closer" on an opening overrides.
func _has_closer(mid: Vector2, dir: Vector2, glass: bool, ext: bool, o: Dictionary) -> bool:
	if o.has("closer"):
		return o.closer
	if ext or glass or o.get("open") == false or o.get("w", 0.95) > Door.WIDEST_LEAF:
		return true
	var n := Vector2(-dir.y, dir.x) * 0.6
	for r in [_room_at(mid + n), _room_at(mid - n)]:
		var name: String = r.get("name", "").to_lower()
		if SELF_CLOSING.any(func(c): return name.contains(c)):
			return true
	return false


func _door(mid: Vector2, dir: Vector2, w: float, y: float, h: float, t: float, glass: bool, ext: bool, o: Dictionary) -> Door:
	var n := Vector2(-dir.y, dir.x) * 0.6
	var names: String = (_room_at(mid + n).get("name", "") + " " + _room_at(mid - n).get("name", "")).to_lower()
	var style: String = o.get("style", Door.GLASS if glass else (Door.STEEL if ext or STEEL_DOORS.any(func(c): return names.contains(c)) else Door.WOOD))
	var look := {"t": t, "lite": o.get("lite", w > Door.WIDEST_LEAF or style == Door.SWING or VISION_DOORS.any(func(c): return names.contains(c))),
		"panic": o.get("panic", ext or names.contains("stair") or (w > Door.WIDEST_LEAF and not names.contains("office")))}
	if ext and style == Door.STEEL:
		look.lite = o.get("lite", false)
	var swing: int = o.get("swing", _swing_for(mid, dir, ext))
	var self_closing := _has_closer(mid, dir, glass, ext, o)
	var automatic := style in [Door.SLIDE, Door.SWING]
	var open: bool = o.get("open", not self_closing or (w > Door.WIDEST_LEAF and not ext)) and not automatic and not shell
	var door := Door.new()
	door.setup(w, h, style, swing, self, look)
	door.position = Vector3(mid.x, y, mid.y) - Vector3(dir.x, 0, dir.y) * (w / 2.0)
	door.rotation.y = -atan2(dir.y, dir.x)
	root.add_child(door)
	_door_frame(mid, dir, w, y, h, t, "anodized" if door.glass else "frame_paint")
	if self_closing:
		door.add_closer()
		door.propped = open
	if open:
		door.call_deferred("toggle")
	return door


func _door_frame(mid: Vector2, dir: Vector2, w: float, y: float, h: float, t: float, mat: String) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Door.frame_mesh(w, h, t, mat, self)
	mi.position = Vector3(mid.x, y, mid.y) - Vector3(dir.x, 0, dir.y) * (w / 2.0)
	mi.rotation.y = -atan2(dir.y, dir.x)
	root.add_child(mi)


## The sign beside a doorway, for the room people go into by it: off a corridor or lobby that is
## the room, between two rooms the smaller one. None on the building's outside doors.
func _room_sign(wall: Dictionary, mid: Vector2, dir: Vector2, w: float, t: float, y: float, top: float, at: float, length: float, openings: Array, o: Dictionary) -> void:
	var n := Vector2(-dir.y, dir.x)
	var ra := _room_at(mid + n * 0.6)
	var rb := _room_at(mid - n * 0.6)
	if ra.is_empty() or rb.is_empty() or o.get("sign") == false:
		return
	var area := func(r: Dictionary) -> float: return (r.rect[2] - r.rect[0]) * (r.rect[3] - r.rect[1])
	var stairs := [ra.name.to_lower().begins_with("stair"), rb.name.to_lower().begins_with("stair")]
	var into_a: bool = area.call(ra) <= area.call(rb)
	if stairs[0] != stairs[1]:
		into_a = stairs[0]
	elif _is_circulation(ra) != _is_circulation(rb):
		into_a = not _is_circulation(ra)
	elif _is_circulation(ra):
		return   # corridor to lobby: no name needed
	# How much clear wall there is each way before the next opening, a wall that joins on this side,
	# or the end.
	var from := at
	var to := length - at
	for q in openings:
		if q != o:
			var edge: float = absf(float(q.at) - at) - float(q.get("w", 0.95)) / 2.0 - 0.06
			if q.at > at:
				to = minf(to, edge)
			else:
				from = minf(from, edge)
	var a := Vector2(wall.a[0], wall.a[1])
	for other in _walls:
		if is_same(other, wall):
			continue
		for e in [Vector2(other.a[0], other.a[1]), Vector2(other.b[0], other.b[1])]:
			var along: float = (e - a).dot(dir)
			if absf((e - a).dot(n)) < 0.05 and along > 0.0 and along < length:
				if along > at:
					to = minf(to, along - at - 0.12)
				else:
					from = minf(from, at - along - 0.12)
	signs.beside(mid, dir, -n if into_a else n, w / 2.0, t, y, top, from, to, ra if into_a else rb)


func _roof(r: Dictionary) -> void:
	var rect: Array = r.rect
	var y: float = r.y
	_slab(Vector3(rect[0] - 0.2, y, rect[1] - 0.2), Vector3(rect[2] + 0.2, y + 0.3, rect[3] + 0.2), r.get("surface", "concrete"))
	# Seen only by the shadows: a cap reaching down over the tops of the walls, or sunlight slips
	# through the hairline between wall and roof.
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(rect[2] - rect[0] + 0.7, 0.4, rect[3] - rect[1] + 0.7)
	cap.mesh = cm
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	cap.position = Vector3((rect[0] + rect[2]) / 2.0, y, (rect[1] + rect[3]) / 2.0)
	root.add_child(cap)
	var par: float = r.get("parapet", 0.6)
	if par > 0.0:
		var s: String = r.get("edge", "brick")
		if in_town:
			s = Scenery.look().edge.get(s, s)
		# A little proud of the roof slab it stands on, so their faces never coincide.
		var lo := Vector2(rect[0] - 0.212, rect[1] - 0.212)
		var hi := Vector2(rect[2] + 0.212, rect[3] + 0.212)
		_slab(Vector3(lo.x, y, lo.y), Vector3(hi.x, y + 0.3 + par, lo.y + 0.25), s)
		_slab(Vector3(lo.x, y, hi.y - 0.25), Vector3(hi.x, y + 0.3 + par, hi.y), s)
		_slab(Vector3(lo.x, y, lo.y), Vector3(lo.x + 0.25, y + 0.3 + par, hi.y), s)
		_slab(Vector3(hi.x - 0.25, y, lo.y), Vector3(hi.x, y + 0.3 + par, hi.y), s)


## A straight flight: rect [x0, z0, x1, z1], climbing toward `dir` (n, s, e, w) from y0 to y1.
func _stairs(s: Dictionary) -> void:
	var r: Array = s.rect
	var y0: float = s.from
	var y1: float = s.to
	var steps := int(ceil((y1 - y0) / 0.18))
	var rise := (y1 - y0) / steps
	var dir: String = s.dir
	for i in steps:
		var f0 := float(i) / steps
		var f1 := float(i + 1) / steps
		var lo := Vector3(r[0], y0, r[1])
		var hi := Vector3(r[2], y0 + rise * (i + 1), r[3])
		match dir:
			"n":
				lo.z = r[3] - (r[3] - r[1]) * f1
				hi.z = r[3] - (r[3] - r[1]) * f0
			"s":
				lo.z = r[1] + (r[3] - r[1]) * f0
				hi.z = r[1] + (r[3] - r[1]) * f1
			"e":
				lo.x = r[0] + (r[2] - r[0]) * f0
				hi.x = r[0] + (r[2] - r[0]) * f1
			"w":
				lo.x = r[2] - (r[2] - r[0]) * f1
				hi.x = r[2] - (r[2] - r[0]) * f0
		lo.y = y0 + rise * i - 0.02 if i > 0 else y0
		_slab(lo, hi, s.get("surface", "concrete"), false)
	_ramp(r, y0, y1, dir)


## The player walks on an invisible ramp: a capsule cannot climb the steps themselves.
func _ramp(r: Array, y0: float, y1: float, dir: String) -> void:
	var run := Vector3(r[2] - r[0], 0, r[3] - r[1])
	var length: float = run.z if dir in ["n", "s"] else run.x
	var width: float = run.x if dir in ["n", "s"] else run.z
	var slope := Vector2(length, y1 - y0)
	var ramp := StaticBody3D.new()
	ramp.add_to_group("mountable")   # people's floor plan is baked from this group
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.1, slope.length())
	cs.shape = shape
	ramp.add_child(cs)
	ramp.position = Vector3((r[0] + r[2]) / 2.0, (y0 + y1) / 2.0 - 0.02, (r[1] + r[3]) / 2.0)
	var yaw: float = {"n": 0.0, "s": PI, "w": PI / 2.0, "e": -PI / 2.0}[dir]
	ramp.rotation = Vector3(atan2(y1 - y0, length), yaw, 0)
	ramp.rotation_order = EULER_ORDER_YXZ
	root.add_child(ramp)


func _prop(p: Dictionary) -> void:
	if p.has("model"):
		_model(p)
		return
	var b: Array = p.box
	var lo := Vector3(minf(b[0], b[3]), minf(b[1], b[4]), minf(b[2], b[5]))
	var hi := Vector3(maxf(b[0], b[3]), maxf(b[1], b[4]), maxf(b[2], b[5]))
	var surf: String = p.get("surface", "wood")
	var h := hi.y - lo.y
	if surf == "wood" and h >= 0.65 and h <= 0.9 and p.get("collide", true):
		_table(lo, hi)
		return
	_slab(lo, hi, surf, p.get("collide", true))


## A prop with a "model" is furniture from Props, filling the box and facing "face". The box
## still blocks the way unless "collide" is false; a booth "bench" stops the player only, so
## people's floor plan runs up to the seats.
func _model(p: Dictionary) -> void:
	var b: Array = p.box
	var lo := Vector3(minf(b[0], b[3]), minf(b[1], b[4]), minf(b[2], b[5]))
	var hi := Vector3(maxf(b[0], b[3]), maxf(b[1], b[4]), maxf(b[2], b[5]))
	var face: String = p.get("face", "n")
	var size := hi - lo
	var seen := Vector3(size.z, size.y, size.x) if face in ["e", "w"] else size   # from the front
	var solid: bool = p.get("collide", true)
	var holder: Node3D = StaticBody3D.new() if solid else Node3D.new()
	if solid:
		if not p.model == "booth_bench":
			holder.add_to_group("mountable")
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = seen
		if p.model == "workbench":
			shape.size.y = minf(seen.y, 0.90)    # what stands on it can be reached
		cs.shape = shape
		cs.position.y = shape.size.y / 2.0
		holder.add_child(cs)
	var key := "%s %s %s" % [p.model, seen.snappedf(0.001), p.get("opts", {})]
	if not _models.has(key):
		_models[key] = Props.build(p.model, seen, p.get("opts", {}), self)
	var mi := MeshInstance3D.new()
	mi.mesh = _models[key]
	fade_far(mi)
	holder.add_child(mi)
	holder.position = Vector3((lo.x + hi.x) / 2.0, lo.y, (lo.z + hi.z) / 2.0)
	holder.rotation.y = {"n": 0.0, "s": PI, "e": -PI / 2.0, "w": PI / 2.0}[face]
	root.add_child(holder)
	if p.model == "pendant":
		var l := SpotLight3D.new()   # the shade keeps it off the ceiling
		l.position = Vector3(0, 0.05, 0)
		l.rotation.x = -PI / 2.0
		l.spot_range = 3.4
		l.spot_angle = 62.0
		l.spot_angle_attenuation = 0.7
		l.light_energy = 0.9
		l.light_color = Color(1.0, 0.76, 0.48)
		l.light_specular = 0.3
		l.light_volumetric_fog_energy = 0.0
		l.add_to_group("room_lights")
		holder.add_child(l)


## A wooden table or desk: a top on four legs. It still blocks the whole box (people and the
## navigation mesh walk around it, as before), but reads as furniture, not a crate.
func _table(lo: Vector3, hi: Vector3) -> void:
	var body := StaticBody3D.new()
	body.add_to_group("mountable")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = hi - lo
	cs.shape = shape
	body.add_child(cs)
	body.position = (lo + hi) / 2.0
	root.add_child(body)
	var size := hi - lo
	var key := "table %s" % size.snappedf(0.001)
	if not _models.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half := size / 2.0
		var part := func(a: Vector3, b: Vector3) -> void:
			st.append_from(_box_mesh(b - a), 0, Transform3D(Basis.IDENTITY, (a + b) / 2.0))
		part.call(Vector3(-half.x, half.y - 0.04, -half.z), half)
		var leg := 0.05
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var c := Vector3(sx * (half.x - 0.06), 0.0, sz * (half.z - 0.06))
				part.call(Vector3(c.x - leg / 2.0, -half.y, c.z - leg / 2.0), Vector3(c.x + leg / 2.0, half.y - 0.04, c.z + leg / 2.0))
		st.set_material(surface("oak"))
		_models[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _models[key]
	body.add_child(mi)


## A chair at every seat people use (Crowd's seats, beside tables and desks; booths have their
## own benches), facing in. One MultiMesh to a room, which is left out from far off like the rest of the furniture and
## gets simpler by itself before that; no collision, so the floor plan people walk on is unchanged. The map's "chairs"
## picks the style: "dining" or the stacking kind.
func add_chairs(seats: Dictionary) -> void:
	var model: Mesh
	for ri in seats:
		var xforms: Array[Transform3D] = []
		for s in seats[ri]:
			if not s.get("bench", false) and not s.get("own", false):
				xforms.append(Transform3D(Basis(Vector3.UP, float(s.yaw)), s.pos))
		if xforms.is_empty():
			continue
		if model == null:
			model = Props.chair(map.get("chairs", ""), self)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = model
		mm.instance_count = xforms.size()
		var room := AABB(xforms[0].origin, Vector3.ZERO)
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
			room = room.expand(xforms[i].origin)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Chairs"
		mmi.multimesh = mm
		mmi.visibility_range_end = CHAIRS_TO + room.size.length() / 2.0
		mmi.visibility_range_end_margin = 3.0
		(indoors if indoors and _well_inside(xforms[0].origin + Vector3.UP * 0.2) else root).add_child(mmi, true)


const CHAIRS_TO := 36.0              # metres, as Premises has it for things of their size


# ---------------------------------------------------------------- devices

const FACES := {
	"n": Vector3.FORWARD, "s": Vector3.BACK, "e": Vector3.RIGHT, "w": Vector3.LEFT,
	"down": Vector3.DOWN, "up": Vector3.UP,
}


## Mounts the map's devices. Needs the physics world in place: call after a physics frame.
func place_devices(space: PhysicsDirectSpaceState3D) -> void:
	_since = Time.get_ticks_usec()
	for d in pending_devices:
		await _breathe()
		if not Catalogue.devices.has(d.id):
			push_warning("unknown device %s" % d.id)
			continue
		var at := _vec(d.at)
		# Maps name a face ("n", "down"); saved layouts store the exact normal.
		var normal: Vector3 = _vec(d.normal) if d.has("normal") else FACES.get(d.get("face", "s"), Vector3.BACK)
		var hit := snap_to_surface(space, at, normal)
		if normal.y < -0.9 and not hit.is_empty():
			var moved := clear_of_lights(hit.position)
			if not d.has("normal"):
				moved = ceilings.mid_tile(Catalogue.get_device(d.id).get("kind", ""), moved)
			if moved != hit.position:
				var again := snap_to_surface(space, Vector3(moved.x, at.y, moved.z), normal)
				if not again.is_empty():
					hit = again
			if not d.has("normal"):
				hit = _apart(space, hit, normal)
			_hung[_hung_key(hit.position)] = true
		if hit.is_empty():
			push_warning("device %s at %s found no surface" % [d.id, at])
			continue
		var sys: FireSystem = systems.get(d.get("system", ""), system)
		var dev := spawn_device(d.id, mount_point(hit), hit.normal, int(d.get("sound", 0)), sys)
		if d.get("unlinked", false):
			dev.link_to(null)
		if d.has("zone"):
			dev.zone = String(d.zone).to_upper()
		if d.has("candela"):
			dev.set_candela(int(d.candela))
		if d.get("battery_low", false):
			dev.set_battery_low(true)
		if d.has("label_at"):
			# Ceiling and floor devices get their plate on a nearby wall.
			var lnormal: Vector3 = _vec(d.label_normal) if d.has("label_normal") else FACES.get(d.get("label_face", "s"), Vector3.BACK)
			var lhit := snap_to_surface(space, _vec(d.label_at), lnormal)
			if not lhit.is_empty():
				_name_plate(dev, d.label, mount_point(lhit), lhit.normal)
		elif d.has("label"):
			# On an exterior wall the plate sits on the brick skin, like the device.
			_name_plate(dev, d.label, mount_point(hit), hit.normal)
	pending_devices.clear()


## Where something already hangs from a ceiling, by squares this wide.
var _hung := {}
const APART := 0.3


static func _hung_key(p: Vector3) -> Vector3i:
	return Vector3i((p / APART).round())


func _crowded(p: Vector3) -> bool:
	for x in range(-1, 2):
		for z in range(-1, 2):
			if _hung.has(_hung_key(p) + Vector3i(x, 0, z)):
				return true
	return false


## A detector planned on the very spot of a sprinkler head would sit inside it, where nobody could see or
## test it: it goes a step to the side, in the same room and on the same ceiling.
func _apart(space: PhysicsDirectSpaceState3D, hit: Dictionary, normal: Vector3) -> Dictionary:
	var at: Vector3 = hit.position
	if not _crowded(at):
		return hit
	for step: Vector3 in [Vector3(0.75, 0, 0), Vector3(-0.75, 0, 0), Vector3(0, 0, 0.75), Vector3(0, 0, -0.75)]:
		var to := at + step
		if _crowded(to) or _clear_step(to) != to or room_index(to + normal * 0.5) != room_index(at + normal * 0.5):
			continue
		var there := snap_to_surface(space, to, normal)
		if not there.is_empty() and absf(there.position.y - at.y) < 0.02:
			return there
	return hit


## A ceiling device's spot moved off any light panel it would sit on: out past the panel's
## nearer long edge, so heads and detectors sit beside the fixtures, never in them.
func clear_of_lights(at: Vector3) -> Vector3:
	var from := at
	for i in 6:
		var moved := _clear_step(at)
		if moved == at:
			return at
		at = moved
	return at if _clear_step(at) == at else from


## The lamps on the ceilings, by squares: a hospital has more than a thousand, and each of its sprinklers asks.
const OVER := 3.0
var _over_at := {}                  # square: the numbers of the lamps that reach into it, in order
var _over_n := 0


## The lamps that a point may be under, by number. More than one storey may be among them.
func lights_near(x: float, z: float) -> Array:
	while _over_n < light_panels.size():
		var lp := light_panels[_over_n]
		var pad := Vector2.ONE * maxf(LIGHT_CLEARANCE, 0.25)
		var a := Vector2i(((lp.lo - pad) / OVER).floor())
		var b := Vector2i(((lp.hi + pad) / OVER).floor())
		for i in range(a.x, b.x + 1):
			for k in range(a.y, b.y + 1):
				(_over_at.get_or_add(Vector2i(i, k), []) as Array).append(_over_n)
		_over_n += 1
	return _over_at.get(Vector2i(floori(x / OVER), floori(z / OVER)), [])


func _clear_step(at: Vector3) -> Vector3:
	var l := lights_near(at.x, at.z)
	var n := 0
	while n < l.size():
		var now := _aside(at, light_panels[l[n]])
		n += 1
		if now != at:
			at = now
			# Aside, and perhaps into the next square: on with those there that come after this one.
			var after: int = l[n - 1]
			l = lights_near(at.x, at.z)
			n = l.bsearch(after, false)
	for lp in ceilings.beams:
		at = _aside(at, lp)
	return at


func _aside(at: Vector3, lp: Dictionary) -> Vector3:
	if absf(lp.y - at.y) > 0.5:
		return at
	var pad: float = lp.get("pad", LIGHT_CLEARANCE)
	var lo: Vector2 = lp.lo - Vector2.ONE * pad
	var hi: Vector2 = lp.hi + Vector2.ONE * pad
	if at.x <= lo.x or at.x >= hi.x or at.z <= lo.y or at.z >= hi.y:
		return at
	var c: Vector2 = (lp.lo + lp.hi) / 2.0
	var size: Vector2 = lp.hi - lp.lo
	if size.x < size.y:
		# Narrow in x: step aside in x.
		at.x = hi.x + 0.02 if at.x >= c.x else lo.x - 0.02
	else:
		at.z = hi.y + 0.02 if at.z >= c.y else lo.y - 0.02
	return at


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## Where a device goes for a ray hit: on the hit point, or, on an exterior wall's outside face,
## on the thin brick/siding skin that sits just outside the wall's collider.
static func mount_point(hit: Dictionary) -> Vector3:
	var pos: Vector3 = hit.position
	if Joined.skin_at(hit).dot(hit.normal) > 0.9:
		return pos + hit.normal * SKIN_OUTSET
	return pos


const SKIN_OUTSET := 0.022


static func snap_to_surface(space: PhysicsDirectSpaceState3D, at: Vector3, normal: Vector3) -> Dictionary:
	# Only walls, floors and ceilings count: skip doors, devices and anything else in the way.
	var q := PhysicsRayQueryParameters3D.create(at + normal * 0.6, at - normal * 1.5)
	q.collide_with_areas = false
	var skip: Array[RID] = []
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.collider as Node).is_in_group("mountable"):
			return hit
		skip.append(hit.rid)
	return {}


func _name_plate(dev: Device, text: String, pos: Vector3, normal: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.0011
	l.width = 1000
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(0.12, 0.12, 0.12)
	l.outline_size = 0
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# The plate belongs to its device: it goes when the device is removed, and is saved with it.
	dev.add_child(l)
	dev.plate = {"text": text, "at": [pos.x, pos.y, pos.z], "normal": [normal.x, normal.y, normal.z]}
	var base := pos + normal * 0.01
	l.global_position = base + Vector3.DOWN * (0.32 if dev.kind() != "pull" else 0.28)
	l.look_at(l.global_position - normal, Vector3.UP)


func spawn_device(id: String, pos: Vector3, normal: Vector3, sound := 0, sys: FireSystem = null) -> Device:
	var dev := Device.new().setup(id, sys if sys else system, sound)
	dev.zone = zone_at(pos)
	(indoors if indoors and room_index(pos) >= 0 else root).add_child(dev)
	orient(dev, pos, normal)
	root.set_meta("devices", null)      # the list of them that Share keeps is an old one now
	return dev


static func orient(node: Node3D, pos: Vector3, normal: Vector3) -> void:
	var up := Vector3.UP
	if abs(normal.y) > 0.9:
		up = Vector3.FORWARD
	node.global_position = pos
	# look_at points -Z at the target: the device faces out of the surface.
	node.look_at(pos + normal, up)
	if normal.y < -0.9:
		node.rotate_object_local(Vector3.FORWARD, PI)
