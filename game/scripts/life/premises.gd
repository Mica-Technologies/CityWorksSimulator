class_name Premises
extends Node3D
## The buildings of the city that can be gone into. Each is built as the player comes near, a little in
## every frame, and is taken down again once they are well away and nothing goes on in it.

const BUILD := 420.0        # metres from the lot
const DROP := 560.0
const SEE_IN := 70.0        # nearer than this the rooms show through the glass
const WAKE := 90.0          # nearer than this people go about their day
const SPARE := 445.0        # beyond this one is taken down early while the graphics card holds too much
## Video memory the game means to stay under at each preset, in MB, at 1920 by 1080.
const MOST := [900.0, 1200.0, 1600.0, 2000.0]

class Place:
	var id := ""
	var d: Dictionary           # from the map
	var map: Dictionary         # its plan, moved to where it stands
	var root: Node3D
	var system: FireSystem
	var builder: MapBuilder
	var fire: FireWorld
	var wiring: FireWiring
	var kept := {}              # how it was left, while it is down
	var seed := 0               # the same people live and work in it as long as the game runs
	var ready := false
	var near := false
	var awake := false
	var glass := -1.0
	var seen := 0               # when somebody was last close to it
	var lamps_off := false      # somebody has turned the rooms' lights off

	func rect() -> Rect2:
		return Rect2(d.origin[0], d.origin[2], d.size[0], d.size[1])

	func gap(p: Vector3) -> float:
		var r := rect()
		return Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)).length()

	var south := true           # the street it opens on is to the south of it

	## In front of the building, by the street. `back` is how far in from the street.
	func gate(back := 0.0) -> Vector3:
		return at(d.size[0] / 2.0, 0.0, d.size[1] - back if south else back)

	## Just outside the door people come in by.
	func door() -> Vector3:
		if ready and fire.crowd and not fire.crowd.exits.is_empty():
			var from := gate()
			var s: Array = map.spawn.pos
			if fire.sim.room_at(Vector3(s[0], s[1] + 1.0, s[2])) < 0:
				from = Vector3(s[0], s[1], s[2])
			var best: Vector3 = fire.crowd.exits[0].outside
			for e: Dictionary in fire.crowd.exits:
				if absf(e.outside.y - d.origin[1]) < 1.5 and e.outside.distance_to(from) < best.distance_to(from):
					best = e.outside
			return best
		return gate(12.0)

	## A point of the plan, in the world.
	func at(x: float, y: float, z: float) -> Vector3:
		return Vector3(d.origin[0] + x, d.origin[1] + y, d.origin[2] + z)


## A place has just been built: whatever is wrong with it can be put in.
signal opened(p: Place)

var places: Array[Place] = []
var focus := Vector3.ZERO
var sky: SkyDome
var dress: BaseDress           # fits out the shops and stations
var wanted := Callable()       # whether somebody has a job in it, or another player is there: then it stays up
var _t := 0.0
var _lit := Vector2(-9, -9)


func setup(list: Array, edges: Array = []) -> void:
	add_to_group("sky")
	_sound_bus()
	for d: Dictionary in list:
		var p := Place.new()
		p.id = d.id
		p.d = d
		p.south = _faces_south(d, edges)
		places.append(p)


## Which end of the lot its street runs along. The map's `side` is left or right of the way the street is drawn, so
## it only tells north from south together with that.
static func _faces_south(d: Dictionary, edges: Array) -> bool:
	if not d.has("e") or int(d.e) >= edges.size():
		return int(d.get("side", -1)) < 0
	var pts: Array = edges[int(d.e)].pts
	var x: float = d.origin[0] + d.size[0] / 2.0
	var near := [INF, INF]
	for i in range(0, pts.size() - 3, 2):
		for k in 2:
			var q := Vector2(x, d.origin[2] + d.size[1] * k)
			near[k] = minf(near[k], q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(pts[i], pts[i + 1]), Vector2(pts[i + 2], pts[i + 3]))))
	return near[1] < near[0]


func find(id: String) -> Place:
	for p in places:
		if p.id == id:
			return p
	return null


## Everything near the focus is up. For tests, pictures and arriving somewhere.
func settled() -> bool:
	return places.all(func(p: Place) -> bool: return p.gap(focus) > BUILD or p.ready)


func _process(delta: float) -> void:
	LifeState.town_clock = fposmod((sky.hour if sky else 10.0) * 3600.0, 86400.0)
	LifeState.weather = sky.weather if sky else 0
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	for p in places:
		_look(p)
	_ease(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	_thin_probes()
	if sky and (absf(_lit.x - sky.daylight) > 0.02 or _lit.y != GameState.night):
		refresh()


## The renderer holds 48 rooms' reflections at once (project setting reflection_count) and crashes on one more, and a hidden probe keeps its
## place in there. A hospital has twice that. So the rooms' own probes are never shown: they say what each
## room needs, and this many real ones go to the rooms nearest the eye. A floor away counts as far.
const PROBES := 44
var _probe_eye := Vector3.INF
var _probe_near := []
var _pool: Array[ReflectionProbe] = []
var _at := {}                       # room probe -> the real one that stands in for it


func _thin_probes() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var up := places.filter(func(p: Place) -> bool: return p.ready and p.near).map(func(p: Place) -> String: return p.id)
	if eye.distance_to(_probe_eye) < 1.5 and up == _probe_near:
		return
	_probe_eye = eye
	_probe_near = up
	var all := []
	for p in places:
		if p.ready and p.near:
			for q: ReflectionProbe in p.builder.mine("room_probes"):
				var d := ((eye - q.global_position).abs() - q.size / 2.0).max(Vector3.ZERO)
				all.append([Vector3(d.x, d.y * 4.0, d.z).length(), q])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var want := {}
	for i in mini(PROBES, all.size()):
		want[all[i][1]] = true
	var free_: Array[ReflectionProbe] = []
	for k: Variant in _at.keys():
		if not is_instance_valid(k) or not want.has(k):
			_at[k].visible = false
			free_.append(_at[k])
			_at.erase(k)
	for r in _pool:
		if not r.visible and not free_.has(r):
			free_.append(r)
	for q: ReflectionProbe in want:
		if _at.has(q):
			continue
		var r: ReflectionProbe = free_.pop_back() if not free_.is_empty() else null
		if r == null:
			r = q.duplicate(0)
			add_child(r)
			_pool.append(r)
		r.size = q.size
		r.global_position = q.global_position
		_at[q] = r
		_same(q)
		r.visible = true


## The real probe takes on the light of the room it stands in for.
func _same(q: ReflectionProbe) -> void:
	var r: ReflectionProbe = _at.get(q)
	if r:
		r.ambient_color = q.ambient_color
		r.ambient_color_energy = q.ambient_color_energy
		r.intensity = q.intensity


func _look(p: Place) -> void:
	var far := p.gap(focus)
	if p.root == null:
		if far < BUILD:
			_build(p)
		return
	if not p.ready:
		return
	if far > DROP and not _held(p):
		take_down(p)
		return
	var near := far < SEE_IN + (12.0 if p.near else 0.0)
	if near:
		p.seen = Time.get_ticks_msec()
	if near != p.near or not is_equal_approx(p.glass, GameState.night):
		p.near = near
		p.glass = GameState.night
		p.builder.night = GameState.night
		p.builder.indoors.visible = near
		p.builder.show_glass(near)
	var awake := far < WAKE + (15.0 if p.awake else 0.0) or p.fire.busy()
	if awake != p.awake:
		p.awake = awake
		p.root.process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED
		if awake:
			p.fire.start_crowd()
	var pl := GameState.player
	if pl and far < 25.0 and pl.fire_world != p.fire:
		if pl.fire_world and is_instance_valid(pl.fire_world):
			pl.fire_world.here = false
		pl.fire_world = p.fire
		pl.map_builder = p.builder
		p.fire.here = true
		Props.set_power(p.fire.power_on)


## Over what the graphics card may hold, the building nobody has been near for longest goes first, one at a time.
## None goes that would be built again at once.
func _ease(held: float) -> void:
	if held < MOST[clampi(GameState.quality, 0, 3)]:
		return
	var first: Place = null
	for p in places:
		if p.ready and p.gap(focus) > SPARE and (first == null or p.seen < first.seen) and not _held(p):
			first = p
	if first:
		take_down(first)


## Something goes on in it, or somebody is counting on it.
func _held(p: Place) -> bool:
	return p.fire.busy() or wanted.is_valid() and wanted.call(p)


## Takes a building down and remembers how it was left. All that was made for it goes with it.
func take_down(p: Place) -> void:
	p.kept = Kept.take(p)
	for q: Variant in _at.keys():
		if is_instance_valid(q) and p.root.is_ancestor_of(q):
			_at[q].visible = false
			_at.erase(q)
	if GameState.player and GameState.player.fire_world == p.fire:
		GameState.player.fire_world = null
		GameState.player.map_builder = null
	p.root.process_mode = Node.PROCESS_MODE_DISABLED
	p.root.queue_free()
	p.root = null
	p.wiring = null
	p.ready = false
	p.near = false
	p.awake = false
	p.builder.let_go()
	# As before it was ever built: its plan alone is some megabytes.
	p.map = {}
	p.fire = null
	p.system = null


func _build(p: Place) -> void:
	p.map = moved(JSON.parse_string(FileAccess.get_file_as_string("res://data/life/sites/%s.json" % p.d.plan)), Vector3(p.d.origin[0], p.d.origin[1], p.d.origin[2]))
	p.map.name = p.d.name
	if dress:
		dress.before(p)
	Egress.dress(p.map, p.id)
	p.root = Node3D.new()
	p.root.name = p.id.to_pascal_case()
	add_child(p.root)
	var root := p.root
	p.system = FireSystem.new()
	root.add_child(p.system)
	var b := MapBuilder.new(root, p.system)
	b.in_town = true
	b.patient = not GameState.automated or GameState.args.has("patient")
	b.base = p.d.origin[1]
	b.origin = Vector3(p.d.origin[0], p.d.origin[1], p.d.origin[2])
	p.builder = b
	await b.build(p.map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(root):
		return
	await b.place_devices(get_world_3d().direct_space_state)
	if dress:
		await dress.fit(p)
		if not is_instance_valid(root):
			return
	if p.seed == 0:
		p.seed = 7 if GameState.automated else int(Time.get_unix_time_from_system())
	p.fire = FireWorld.new().setup(p.map, b, GameState.player, p.seed)
	p.fire.here = false
	root.add_child(p.fire)
	b.indoors.visible = false
	b.show_glass(false)
	root.process_mode = Node.PROCESS_MODE_DISABLED
	for body: CollisionObject3D in root.find_children("*", "CollisionObject3D", true, false):
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	await _far_away(b)
	if not is_instance_valid(root):
		return
	p.glass = -1.0
	p.ready = true
	_light(p)
	opened.emit(p)
	if not p.kept.is_empty():
		Kept.put(p, p.kept)
		p.kept = {}
	_look(p)


## A small thing is not drawn from far off, and the sun gives it no shadow indoors: a hospital has thousands
## of them, most behind walls. With sun shadows on Low nothing under a roof throws one, not even a fire engine: the
## roof's own lies there already.
static func _far_away(b: MapBuilder) -> void:
	for g: GeometryInstance3D in b.root.find_children("*", "GeometryInstance3D", true, false):
		await b._breathe()
		if not is_instance_valid(g):
			continue
		if GameState.g_shadows == 0 and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (b.indoors.is_ancestor_of(g) or b._well_inside(g.global_position + Vector3.UP * 0.2)):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g is MultiMeshInstance3D:
			continue
		var s := (g.global_basis * g.get_aabb().size).abs()
		var long := maxf(s.x, maxf(s.y, s.z))
		if long < 0.45 or long < 1.6 and b.indoors.is_ancestor_of(g):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g.visibility_range_end > 0.0:
			continue
		if long < 0.45:
			g.visibility_range_end = 20.0
		elif long < 1.3:
			g.visibility_range_end = 36.0
		elif long < 2.6:
			g.visibility_range_end = 70.0


## The daylight has changed, or a building's power has: each room's own light goes with it.
func refresh() -> void:
	if sky == null:
		return
	_lit = Vector2(sky.daylight, GameState.night)
	for p in places:
		if p.ready:
			_light(p)


const DAY_FILL := 0.62
const LAMP_FILL := 0.42


func _light(p: Place) -> void:
	for q: ReflectionProbe in p.builder.mine("room_probes"):
		var fill := DAY_FILL * sky.daylight * float(q.get_meta("windows", 0.0))
		var lamps := p.builder.power and not p.lamps_off
		if lamps:
			fill = maxf(LAMP_FILL, fill) + 0.25 * minf(LAMP_FILL, fill)
		q.ambient_color = Color(0.80, 0.86, 0.95).lerp(Color(0.63, 0.62, 0.60), 1.0 if lamps else 0.0)
		q.ambient_color_energy = maxf(fill, 0.0035)
		q.intensity = clampf(fill / LAMP_FILL, 0.02, 1.0)
		_same(q)


## Alarms have a bus of their own: a short, bright room round them, and a limit on how loud many of them get.
static func _sound_bus() -> void:
	if AudioServer.get_bus_index("Alarms") >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Alarms")
	AudioServer.set_bus_send(i, "Master")
	var r := AudioEffectReverb.new()
	r.room_size = 0.45
	r.damping = 0.35
	r.wet = 0.18
	r.dry = 0.95
	r.spread = 0.8
	AudioServer.add_bus_effect(i, r)
	var soft := AudioEffectLowPassFilter.new()
	soft.cutoff_hz = 4500.0
	soft.resonance = 0.7
	soft.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(i, soft)
	GameState.limit("Alarms", -3.0)
	AudioServer.set_bus_volume_db(i, GameState.alarms_at())


## The plan with everything in it moved to where the building stands.
static func moved(m: Dictionary, by: Vector3) -> Dictionary:
	var point := func(p: Array) -> void:
		p[0] += by.x
		p[1] += by.y
		p[2] += by.z
	var flat := func(r: Array) -> void:
		for i in r.size():
			r[i] += by.x if i % 2 == 0 else by.z
	flat.call(m.site)
	point.call(m.spawn.pos)
	for h: Dictionary in m.get("hotspots", []):
		point.call(h.pos)
	if m.get("occupancy", {}).has("assembly"):
		flat.call(m.occupancy.assembly)
	for k: String in ["paving", "roofs", "stairs", "switchbacks"]:
		for q: Dictionary in m.get(k, []):
			flat.call(q.rect)
			for y: String in ["from", "to"] + (["y"] if k == "roofs" else []):
				if q.has(y):
					q[y] += by.y
	for f: Dictionary in m.floors:
		f.y = f.get("y", 0.0) + by.y
		for r: Dictionary in f.rooms:
			flat.call(r.rect)
			for l: Array in r.get("wall_lights", []):
				l[0] += by.x
				l[2] += by.z
		for w: Dictionary in f.walls:
			flat.call(w.a)
			flat.call(w.b)
	for p: Dictionary in m.get("props", []):
		for i in 6:
			p.box[i] += [by.x, by.y, by.z][i % 3]
	for d: Dictionary in m.get("devices", []):
		point.call(d.at)
		if d.has("label_at"):
			point.call(d.label_at)
	return m
