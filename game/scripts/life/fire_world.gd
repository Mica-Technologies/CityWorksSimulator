class_name FireWorld
extends Node3D
## The fire simulation in the building: steps `FireSim` while Sim mode runs (Edit mode freezes
## it), feeds it the doors and devices, and turns its state into flames, smoke, alarms, sprinkler
## spray and water on the floor.
##
## - Detectors and residential alarms get `Device.fire_sense` every step.
## - Sprinkler heads fuse in the model; a fused head flows while every sprinkler control valve
##   is open, and the riser's waterflow switch sees the flow.
## - In Sim mode, fires break out now and then at the map's hot spots; G starts one where the
##   player looks. In "Technician only", the fire department arrives and puts the fire out.

const FIRE_DEPT_UNREPORTED := 600.0     # a passer-by calls it in if no alarm ever sounds
const SIREN_LEAD := 60.0                # the siren is heard this long before they arrive
const EMERGENCY_BATTERY := 5400.0       # emergency lights run 90 minutes on battery
const WEAK_BATTERY := 300.0             # a worn-out one gives five
const BATTERY_WEAR := [2400.0, 9000.0]  # seconds of simulated time between batteries wearing out
const ELECTRICAL_TRIP := 30.0           # kW of fire in an electrical room that takes the power out
const FX_INTERVAL := 0.2

var sim: FireSim
var builder: MapBuilder
var player: Player
var _hear_timer := 0.0
var _let_go := false


## How the player hears each sounder from where they stand: clearly in the same room (or
## outdoors), a little dulled from the next room through an open doorway, and muffled through
## closed doors and walls.
func update_hearing() -> void:
	if player == null or sim == null:
		return
	_bind()
	if not _sounders.any(func(d) -> bool: return is_instance_valid(d) and d._audio.playing):
		return
	var pr := sim.room_at(player.global_position + Vector3(0, 1.0, 0))
	var open_pairs := {}
	for p in sim.portals:
		if p.open or p.burnt:
			open_pairs[Vector2i(mini(p.a, p.b), maxi(p.a, p.b))] = true
	for d in _sounders:
		if not is_instance_valid(d) or not d._audio.playing:
			continue
		if not d.has_meta("room"):
			d.set_meta("room", sim.room_at(d.global_position))
		var dr: int = d.get_meta("room")
		var level := 0
		if pr >= 0 and dr >= 0 and pr != dr:
			level = 1 if open_pairs.has(Vector2i(mini(pr, dr), maxi(pr, dr))) else 2
		elif (pr < 0) != (dr < 0):
			# Indoors from outside or the other way: through the shell.
			level = 2
		d.set_heard_through(level)
var hotspots: Array = []
## The people in the building (stepped with the fire), drawn by Npc nodes in Sim mode.
var crowd: Crowd
var _map: Dictionary
var _seed := 0
var _npcs := {}              # person id -> Npc
var _crowd_hour := -1.0
var _crowd_pending := false
var _nav_region: RID
var nav_map: RID
## Work is under way here: the building stays up however far away the player goes.
var held := false
## The people inside know that the alarm is being tested, and stay where they are.
var people_told := false
## The fire department comes only when somebody sends it (AlarmWatch), not by itself after a while.
var city_sends := false
## The emergency lights and exit signs, each with its battery and lamps.
var egress: Egress
## The player is at this building (always so when it is the only one).
var here := true
var _devices: Array = []
var _sounders: Array = []    # those of them that can make a noise
## The building's mains power. Off: room lights out, emergency lights and exit signs on battery,
## the panel on its standby battery with a trouble, people slower and less sure of the way.
var power_on := true
var power_cause := ""
var _power_off_at := -1.0
## The building's name, for messages about it from across town.
var title := ""
## The scene and the model step together only in Sim mode, unless a test drives `advance`.
var running: bool:
	get:
		return LifeState.live

var _door_nodes: Array = []
var _sensor_devs: Array = []
var _sprinkler_devs: Array = []
var _sensor_state := {}      # Device -> its sensor dict in the model, kept across rebinding
var _sprinkler_state := {}
var _dirty := true
var _accum := 0.0
## The heads' devices have been told that every link is whole.
var _heads_told := false
var _was_running := false
var _fd_timer := -1.0
var _fd_came := false
## The fire department is in the building: fighting what burns and clearing the smoke.
var fd_on_site := false
## The current (or last) fire, for the incident report: where and what it was, and the fire
## times of the first alarm, the first sprinkler, the fire department and the fire out.
var incident := {}
var _was_burning := false
var _fd_put_out := false
const CLASS_NAMES := {"A": "ordinary combustibles (class A)", "B": "oil or fuel (class B)", "C": "live electrical (class C)", "K": "cooking oil (class K)"}
var _siren: AudioStreamPlayer
var _fire_time := 0.0
var _next_random := -1.0
var _fx_timer := 0.0
var _debug: Label3D

# Effects
var _flames := {}            # room and cell -> GPUParticles3D
var _fire_lights := {}       # room -> OmniLight3D
var _smoke_plumes := {}      # room -> GPUParticles3D
var _fog := {}               # room -> FogVolume
var _water := {}             # room -> MeshInstance3D
var _scorch := {}            # room and cell -> Decal
var _fx_rooms := {}          # rooms with smoke, light or water drawn in them
var _sprays := {}            # Device -> Node3D
var _flame_mesh: QuadMesh
var _flame_proc: ParticleProcessMaterial
var _smoke_mesh: QuadMesh
var _smoke_proc: ParticleProcessMaterial
var _spray_mesh: QuadMesh
var _spray_proc: ParticleProcessMaterial
var _scorch_tex: Texture2D
var _hiss: AudioStreamWAV
var _noise := FastNoiseLite.new()
var _t := 0.0


## Stairwells: a room with no floor slab is open to the room below it, so smoke and fire rise
## from one storey to the next. These portals come after the doorways (which track their doors).
func _link_stairwells() -> void:
	var all: Array = builder.rooms()
	for j in all.size():
		var upper: Dictionary = all[j]
		if upper.room.get("floor", "vct") != "none":
			continue
		var ru: Array = upper.rect
		var best := -1
		for i in all.size():
			var lower: Dictionary = all[i]
			if i == j or lower.floor_y >= upper.floor_y - 0.5 or lower.ceil_y < upper.floor_y - 0.6:
				continue
			var rl: Array = lower.rect
			if minf(ru[2], rl[2]) - maxf(ru[0], rl[0]) > 0.5 and minf(ru[3], rl[3]) - maxf(ru[1], rl[1]) > 0.5:
				if best < 0 or lower.floor_y > all[best].floor_y:
					best = i
		if best < 0:
			continue
		var rl: Array = all[best].rect
		var w := minf(minf(ru[2], rl[2]) - maxf(ru[0], rl[0]), minf(ru[3], rl[3]) - maxf(ru[1], rl[1]))
		var mid := Vector3((maxf(ru[0], rl[0]) + minf(ru[2], rl[2])) / 2.0, upper.floor_y,
			(maxf(ru[1], rl[1]) + minf(ru[3], rl[3])) / 2.0)
		sim.add_portal(best, j, mid, w, all[best].ceil_y - all[best].floor_y, false, true)


func setup(map: Dictionary, map_builder: MapBuilder, p: Player, seed_value := 0) -> FireWorld:
	name = "FireWorld"
	builder = map_builder
	player = p
	_map = map
	title = map.get("name", "")
	_seed = seed_value if seed_value != 0 else int(Time.get_unix_time_from_system())
	sim = FireSim.new(_seed)
	sim.add_rooms(builder.rooms())
	for portal in builder.portals:
		sim.add_portal(portal.a, portal.b, portal.mid, portal.width, portal.top, portal.door != null)
		_door_nodes.append(portal.door)
	_link_stairwells()
	for h in map.get("hotspots", []):
		hotspots.append({"name": h.get("name", "Hot spot"), "pos": Vector3(h.pos[0], h.pos[1], h.pos[2]),
			"class": h.get("class", "A")})
	if hotspots.is_empty():
		# No hot spots given: kitchens and break rooms, on a counter in the middle of the room.
		for r in builder.rooms():
			var n: String = r.name.to_lower()
			if ["kitchen", "break", "pantry", "cafe", "lounge"].any(func(k): return n.contains(k)):
				var rect: Array = r.rect
				hotspots.append({"name": r.name, "pos": Vector3((rect[0] + rect[2]) / 2.0, r.floor_y + 0.9, (rect[1] + rect[3]) / 2.0), "class": "A"})
	return self


func _ready() -> void:
	add_to_group("fire_world")
	_battery_rng.seed = _seed + 31
	_noise.frequency = 1.6
	_build_materials()
	_siren = AudioStreamPlayer.new()
	_siren.stream = Sounds.siren()
	_siren.volume_db = -40.0
	add_child(_siren)
	get_tree().node_added.connect(_on_tree_changed)
	get_tree().node_removed.connect(_on_tree_changed)
	_bake_navigation()
	crowd = Crowd.new().setup(sim, builder, _map, nav_map, _seed + 7)
	builder.add_chairs(crowd.seats)


## The floor plan people walk on: a navigation mesh baked from the walls, floors and furniture
## (door leaves left out, so doorways stay open), over the site. A large building's takes most of a
## second, so it is worked out on another thread, and nobody is about until it is done (`nav_ready`).
func _bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.125
	nm.cell_height = 0.1
	nm.agent_radius = 0.25
	nm.agent_height = 1.7
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = "floor_plan"
	var site: Array = _map.get("site", [0, 0, 40, 40])
	var top := builder.base + 4.0
	for r in sim.rooms:
		top = maxf(top, r.ceil_y + 1.0)
	nm.filter_baking_aabb = AABB(Vector3(site[0] - 2.0, builder.base - 1.0, site[1] - 2.0), Vector3(site[2] - site[0] + 4.0, top + 1.0 - builder.base, site[3] - site[1] + 4.0))
	var src := NavigationMeshSourceGeometryData3D.new()
	var parts := builder.mine("mountable")
	for n in parts:
		n.add_to_group("floor_plan")
	NavigationServer3D.parse_source_geometry_data(nm, src, builder.root)
	for n in parts:
		n.remove_from_group("floor_plan")
	# Each building has its own walking map, so a town of them is no slower to search than one.
	nav_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_active(nav_map, true)
	var map_rid := nav_map
	NavigationServer3D.map_set_cell_size(map_rid, nm.cell_size)
	NavigationServer3D.map_set_cell_height(map_rid, nm.cell_height)
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _baked.bind(nm))


## The region comes to the map with its mesh. One that stands there empty and is given its mesh while the engine still
## works out the empty one on its other thread keeps the empty one for good (Godot 4.8).
func _baked(nm: NavigationMesh) -> void:
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = nm
	region.set_navigation_map(nav_map)
	add_child(region)
	_nav_region = region.get_rid()


## Fills the building for the chosen time of day when Sim starts (and again when the time of
## day is changed); otherwise people carry on where they were.
func start_crowd(force := false) -> void:
	if LifeState.town_clock >= 0.0:
		_start_town_crowd()
		return
	if crowd == null:
		return
	# The navigation map takes the baked mesh a synchronisation or two after the bake (region
	# updates are asynchronous); until then queries see an empty map.
	if not nav_ready():
		_crowd_pending = true
		return
	_crowd_pending = false
	if force or not crowd.started or _crowd_hour != LifeState.start_hour:
		_crowd_hour = LifeState.start_hour
		crowd.enabled = LifeState.people
		crowd.start(crowd.busy_time() if LifeState.start_hour == LifeState.BUSY else LifeState.start_hour * 3600.0)
		if crowd.enabled and crowd.has_people() and not crowd.open_now():
			_toast("%s: the building is closed (%s)." % [crowd.clock_text(), crowd.hours_text().to_lower()])


## In a town every building keeps the town's time.
func _start_town_crowd() -> void:
	if crowd == null:
		return
	if not nav_ready():
		_crowd_pending = true
		return
	_crowd_pending = false
	var off := absf(crowd.clock - LifeState.town_clock)
	if not crowd.started or minf(off, 86400.0 - off) > 240.0:
		crowd.enabled = LifeState.people
		crowd.start(LifeState.town_clock)


func _exit_tree() -> void:
	if nav_map.is_valid():
		NavigationServer3D.free_rid(nav_map)


## Something is going on that must not stop when the player drives away.
func busy() -> bool:
	return held or _fd_timer >= 0.0 or fd_on_site or sim.burning() or _alarm_any() or sim.vent_time > 0.0


## The baked floor plan is in the navigation map: a point on the first room's floor belongs to it.
func nav_ready() -> bool:
	if sim.rooms.is_empty() or not _nav_region.is_valid() or NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return false
	var r: Dictionary = sim.rooms[0]
	var p := Vector3((r.rect[0] + r.rect[2]) / 2.0, r.floor_y, (r.rect[1] + r.rect[3]) / 2.0)
	return NavigationServer3D.map_get_closest_point_owner(nav_map, p) == _nav_region


func _process(delta: float) -> void:
	_hear_timer -= delta
	if _hear_timer <= 0.0:
		_hear_timer = 0.25
		update_hearing()
		_hold_doors()
	if crowd:
		_draw_people(delta)


## So many people at most come into view in one frame: a school has a hundred and fifty of them.
const NEW_FIGURES := 4
## Nearer than this a person moves with every frame; the others a few times a second.
const CLOSE := 14.0
## Indoors a person throws no shadow from farther off.
const SHADOWS := 25.0


func _draw_people(delta: float) -> void:
	var show := running and crowd.started
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	var ahead := -cam.global_basis.z if cam else Vector3.FORWARD
	var live := 0
	var made := 0
	_round += 1
	if show:
		for p in crowd.people:
			if p.act == Crowd.Act.AWAY:
				continue
			var n: Npc = _npcs.get(p.id)
			if n == null or n.person != p:
				if made >= NEW_FIGURES:
					continue
				made += 1
				if n:
					n.queue_free()
				n = Npc.new().setup(p)
				builder.root.add_child(n)
				_npcs[p.id] = n
			n.round_ = _round
			live += 1
			# Far off, a floor away or behind the eye, nobody sees whether the legs swing smoothly.
			var to: Vector3 = p.pos - eye
			var far := to.length_squared()
			var wait := 0.0
			if cam and (far > CLOSE * CLOSE or absf(to.y + 1.6) > 2.5):
				wait = 0.25 if to.dot(ahead) < 0.0 else (0.1 if far > 1600.0 else 0.066)
			n.throw_shadow(p.room < 0 or crowd.alarm_time >= 0.0 or far < SHADOWS * SHADOWS)
			n.late += delta
			if n.late >= wait:
				n.sync(n.late, eye if far < 9.0 else Vector3.INF)
				n.late = 0.0
	if live == _npcs.size():
		return
	for id: int in _npcs.keys():
		if _npcs[id].round_ != _round:
			_npcs[id].queue_free()
			_npcs.erase(id)


var _round := 0


## Whether everybody who is in the building is there to be seen: they come a few in a frame.
func peopled() -> bool:
	return crowd == null or not crowd.has_people() or (crowd.started and _npcs.size() == crowd.people.filter(func(p: Dictionary) -> bool: return p.act != Crowd.Act.AWAY).size() and _npcs.values().all(func(n: Npc) -> bool: return n.there()))


## The propped-open doors a door holder reaches.
func held_doors(holder: Device) -> Array:
	return _door_nodes.filter(func(d):
		if not is_instance_valid(d):
			return false
		var off: Vector3 = d._middle() - holder.global_position
		return absf(off.y) < 3.0 and Vector2(off.x, off.z).length() < d.width / 2.0 + 1.2)


## Door holders are magnets: an alarm, or losing the power, lets their doors go.
func _hold_doors() -> void:
	var off := not builder.power or _alarm_any()
	if off == _let_go:
		return
	_let_go = off
	if off:
		_bind()
		for h in _devices:
			if is_instance_valid(h) and h.kind() == "doorholder":
				for d: Door in held_doors(h):
					d.release()


func _alarm_any() -> bool:
	for s in builder.systems.values():
		if s.in_alarm:
			return true
	return false


func _on_tree_changed(n: Node) -> void:
	if n is Device and builder.root.is_ancestor_of(n):
		_dirty = true


# ---------------------------------------------------------------- control

## Starts a fire at a point. Returns false if nothing there can burn (outside, or burnt out).
## A fire at `pos`; its class is the nearest hot spot's when it starts at one (within 1.2 m).
func ignite(pos: Vector3, slow_start := true) -> bool:
	_bind()
	if not sim.ignite(pos, slow_start, class_at(pos)):
		return false
	_schedule_random()
	return true


## Fast-forwards the fire (tests, screenshots): steps the model and the devices `seconds` of
## fire time, whatever the mode.
func advance(seconds: float) -> void:
	_bind()
	var n := int(round(seconds / FireSim.STEP))
	for i in n:
		_tick()
	_update_fx(0.0)


## The sandbox reset (pause menu): fire, smoke, water, scorch and burnt fuel all gone, and
## every fused sprinkler head replaced.
func clear_all() -> void:
	_bind()
	sim.clear()
	for s in _sprinkler_devs:
		if is_instance_valid(s):
			s.fused = false
			s.flowing = false
	for d in _devices:
		if is_instance_valid(d) and d.battery_low:
			d.set_battery_low(false)
	if player and player.hands:
		player.hands.reset_all()
	incident = {}
	_was_burning = false
	_fd_put_out = false
	_fd_timer = -1.0
	_fd_came = false
	fd_on_site = false
	_siren.stop()
	for d in _fdcs():
		d.fdc_connected = false
		d.fdc_by_player = false
		d.fdc_caps_on = true
	_fire_time = 0.0
	set_power(true)
	_tick_devices()
	if crowd.started:
		crowd.start(crowd.clock)
	for k in _scorch.keys():
		_scorch[k].queue_free()
	_scorch.clear()
	_update_fx(0.0)


func _physics_process(delta: float) -> void:
	_t += delta
	if _crowd_pending:
		start_crowd()
	var run := running
	if run != _was_running:
		_was_running = run
		_dirty = true
		if run:
			_schedule_random()
			start_crowd()
	if run:
		_bind()
		_accum += delta * LifeState.fire_speed
		var steps := 0
		while _accum >= FireSim.STEP and steps < 32:
			_accum -= FireSim.STEP
			steps += 1
			if _people_wait:
				_tick_people()
			_tick_fire()
			_people_wait = true
		# The people have their turn in the frame after: a school's fire and its people in one is a frame that is late.
		if _people_wait and steps == 0:
			_tick_people()
		if _accum >= FireSim.STEP:
			_accum = 0.0   # more than a slow machine can keep up with: let it go, or it never catches up
		_mop(delta)
	_fx_timer -= delta
	if _fx_timer <= 0.0:
		if not run:
			# The fire holds still in Edit mode, but the sprinkler system stays live: closing a
			# valve stops the heads and the waterflow, a replaced head stops flowing.
			_bind()
			_pull_device_state()
			sim.water_on = _water_on() or _pumped()
			for s in sim.sprinklers:
				s.flowing = s.fused and sim.water_on
			_tick_devices()
		_fx_timer = FX_INTERVAL
		_update_fx(FX_INTERVAL)
	_flicker()


# ---------------------------------------------------------------- the incident and its aftermath

## A fire starting while no incident is open (or the last one is fully restored) opens one.
func _start_incident(e: Dictionary) -> void:
	# A fire starting while the last one still burns is part of it (it spread, or a second seat);
	# one starting after it went out is a new incident.
	if not incident.is_empty() and not incident.restored and incident.out < 0.0:
		return
	var place: String = sim.rooms[e.room].name
	for h in hotspots:
		if h.pos.distance_to(e.pos) <= 1.2:
			place = h.name
	incident = {"place": place, "cls": e.cls, "start": sim.time, "alarm": -1.0, "head": -1.0,
		"fd": -1.0, "out": -1.0, "out_by": "", "fire_damage": 0.0, "water_damage": 0.0,
		"water0": sim.water_damage, "restored": false}
	_fd_put_out = false


func _track_incident() -> void:
	var burning := sim.burning()
	if incident.is_empty() or incident.restored:
		_was_burning = burning
		return
	var t := sim.time
	if incident.alarm < 0.0:
		for s in builder.systems.values():
			if s.in_alarm and not s.drill:
				incident.alarm = t
	if incident.head < 0.0 and sim.flowing_heads() > 0:
		incident.head = t
	if _was_burning and not burning:
		incident.out = t
		if _fd_put_out:
			incident.out_by = "the fire department"
		elif player and player.hands and player.hands.last_spray >= t - 3.0:
			incident.out_by = "you"
		elif crowd and crowd.last_staff_spray >= t - 3.0:
			incident.out_by = "a member of staff"
		elif sim.flowing_heads() > 0:
			incident.out_by = "the sprinklers"
		else:
			incident.out_by = "nobody: it burned itself out"
	elif burning and not _was_burning:
		incident.out = -1.0   # alight again
	_was_burning = burning
	incident.fire_damage = sim.fire_damage()
	incident.water_damage = sim.water_damage - incident.water0
	if incident.out >= 0.0 and not burning and aftermath().all(func(a): return a[1]):
		incident.restored = true
		_toast("The building is back in order after the fire.")


## What the technician must put right after a fire: [what, done].
func aftermath() -> Array:
	var devs := builder.devices()
	var list := []
	list.append(["Fire out", not sim.burning()])
	list.append(["Smoke cleared", sim.rooms.all(func(r): return r.smoke_v < 0.5)])
	list.append(["Fused sprinkler heads replaced", not devs.any(func(d): return d.kind() == "sprinkler" and d.fused)])
	list.append(["Sprinkler control valves open", _water_on()])
	if not power_on or incident.get("power_off", -1.0) >= 0.0:
		list.append(["Building power restored", power_on])
	if devs.any(func(d): return d.kind() == "fdc"):
		list.append(["Fire department connection capped", devs.all(func(d): return d.kind() != "fdc" or (d.fdc_caps_on and not d.fdc_connected))])
	list.append(["Fire alarm panel reset", builder.systems.values().all(func(s): return not s.in_alarm and s.supervisories.is_empty())])
	var mounts := devs.filter(func(d): return Hands.is_extinguisher_mount(d))
	if not mounts.is_empty():
		list.append(["Extinguishers recharged and back on their mounts", mounts.all(func(d): return d.ext_present and not d.ext_used())])
	if devs.any(func(d): return HoseLine.is_hose_source(d)):
		list.append(["Hoses rolled up, valves closed", builder.mine("hose_lines").all(func(h): return not h.out and not h.valve_open)])
	list.append(["Water mopped up", sim.rooms.all(func(r): return r.water_mm < 0.3)])
	return list


## The incident report's text.
func report_text() -> String:
	if incident.is_empty():
		return "No fire yet in this session."
	var i := incident
	var lines := PackedStringArray()
	var since := func(t: float) -> String:
		return "%d min %02d s after it started" % [int((t - i.start) / 60.0), int(t - i.start) % 60] if t >= 0.0 else "-"
	lines.append("Where:  %s" % i.place)
	lines.append("What burned:  %s" % CLASS_NAMES.get(i.cls, i.cls))
	lines.append("Alarm:  %s" % (since.call(i.alarm) if i.alarm >= 0.0 else "no alarm sounded"))
	lines.append("First sprinkler:  %s" % (since.call(i.head) if i.head >= 0.0 else "none opened"))
	if i.get("called", -1.0) >= 0.0:
		lines.append("911 call:  %s" % since.call(i.called))
	lines.append("Fire department:  %s" % (since.call(i.fd) if i.fd >= 0.0 else "did not come"))
	lines.append("Fire out:  %s" % ((since.call(i.out) + ", by " + i.out_by) if i.out >= 0.0 else "STILL BURNING"))
	if i.get("power_off", -1.0) >= 0.0:
		lines.append("Power lost:  %s (%s)%s" % [since.call(i.power_off), i.power_cause,
			("; restored " + since.call(i.power_on)) if i.get("power_on", -1.0) >= 0.0 else ""])
	lines.append("Damage:  $%s fire, $%s water" % [_money(i.fire_damage), _money(i.water_damage)])
	if crowd and crowd.started and crowd.has_people():
		var c := crowd.counts()
		var people := "%d out, %d overcome, %d carried out by the fire department, %d still inside" % [c.out, c.overcome, c.rescued, c.inside]
		if c.inside == 0 and c.overcome == 0 and crowd.alarm_time >= 0.0 and crowd.last_out_time >= 0.0:
			people += "  (everyone out %d min %02d s after the alarm)" % [int((crowd.last_out_time - crowd.alarm_time) / 60.0), int(crowd.last_out_time - crowd.alarm_time) % 60]
		lines.append("People:  " + people)
	lines.append("")
	lines.append("AFTERMATH" + ("  -  building restored" if i.restored else ""))
	for a in aftermath():
		lines.append("%s  %s" % ["[x]" if a[1] else "[  ]", a[0]])
	return "
".join(lines)


static func _money(v: float) -> String:
	var s := str(int(round(v)))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func class_at(pos: Vector3) -> String:
	for h in hotspots:
		if h.pos.distance_to(pos) <= 1.2:
			return h.class
	return "A"


func _schedule_random() -> void:
	var f: Array = LifeState.FIRE_FREQUENCIES[LifeState.fire_frequency]
	_next_random = sim.rng.randf_range(f[1], f[2]) if LifeState.fire_frequency > 0 else -1.0


# ---------------------------------------------------------------- binding devices

func _bind() -> void:
	if not _dirty:
		return
	_dirty = false
	_kinds.clear()
	_devices = builder.devices()
	_sounders = _devices.filter(func(d: Device) -> bool: return d._audio != null)
	if crowd:
		crowd.bind_devices(_devices)
	if not power_on:
		_update_emergency()
		if crowd:
			crowd.dark = dark_rooms()
	sim.clear_devices()
	_heads_told = false
	_sensor_devs.clear()
	_sprinkler_devs.clear()
	var alive := {}
	for d in _devices:
		var dev: Device = d
		var face: Vector3 = -dev.global_transform.basis.z
		var room := sim.room_at(dev.global_position + face * 0.15)
		if room < 0:
			room = sim.room_at(dev.global_position)
		var pos := dev.global_position
		if room >= 0:
			pos.y = minf(pos.y, sim.rooms[room].ceil_y - 0.02)
		if dev.kind() == "sprinkler":
			var s: Dictionary = _sprinkler_state.get(dev, {})
			if s.is_empty():
				sim.add_sprinkler(pos, room, dev.fused)
				s = sim.sprinklers[-1]
			else:
				s.pos = pos
				s.room = room
				sim.sprinklers.append(s)
			_sprinkler_state[dev] = s
			_sprinkler_devs.append(dev)
			alive[dev] = true
		else:
			var type := Catalogue.sensing(dev.device_id)
			if type == "":
				continue
			var s: Dictionary = _sensor_state.get(dev, {})
			if s.is_empty():
				sim.add_sensor(pos, room, type, face)
				s = sim.sensors[-1]
			else:
				s.pos = pos
				s.room = room
				s.dir = face
				sim.sensors.append(s)
			_sensor_state[dev] = s
			_sensor_devs.append(dev)
			alive[dev] = true
	for table in [_sensor_state, _sprinkler_state]:
		for k in table.keys():
			if not alive.has(k):
				table.erase(k)
	for k in _sprays.keys():
		if not alive.has(k):
			_sprays[k].queue_free()
			_sprays.erase(k)


# ---------------------------------------------------------------- building power

## Cuts or restores the building's power. Restoring does not hold while an electrical room still
## burns: the next step trips it again.
func set_power(on: bool, cause := "") -> void:
	if on == power_on:
		return
	power_on = on
	power_cause = "" if on else cause
	_power_off_at = -1.0 if on else sim.time
	for s in builder.systems.values():
		s.set_ac_power(on)
	for l in builder.mine("room_lights"):
		l.visible = on
	if here:
		Props.set_power(on)
	if egress and not egress.lights:
		egress.switch_lights(false)
	builder.power = on
	get_tree().call_group("sky", "refresh")
	if not incident.is_empty() and not incident.restored:
		if not on and incident.get("power_off", -1.0) < 0.0:
			incident.power_off = sim.time
			incident.power_cause = cause
		elif on and incident.get("power_off", -1.0) >= 0.0:
			incident.power_on = sim.time
	_update_emergency()
	if crowd:
		crowd.dark = dark_rooms()


## Mean seconds between power cuts the weather causes (a line down), and how long they last.
const STORM_CUTS := [0.0, 0.0, 5400.0, 600.0]
const STORM_REPAIR := [180.0, 600.0]
var _weather_rng := RandomNumberGenerator.new()
var _line_back := -1.0


func _weather_power() -> void:
	if power_on:
		_line_back = -1.0
		var mean: float = STORM_CUTS[LifeState.weather]
		if mean > 0.0 and _weather_rng.randf() < FireSim.STEP / mean:
			set_power(false, "the storm brought a power line down")
			_line_back = sim.time + _weather_rng.randf_range(STORM_REPAIR[0], STORM_REPAIR[1])
			_toast("The storm knocked the power out")
	elif _line_back >= 0.0 and sim.time >= _line_back:
		_line_back = -1.0
		set_power(true)
		_toast("The power is back")


func _power_step() -> void:
	_weather_power()
	if power_on:
		for ri: int in sim.touched:
			if sim.rooms[ri].q >= ELECTRICAL_TRIP and sim.rooms[ri].name.to_lower().contains("electric"):
				set_power(false, "fire in the %s" % sim.rooms[ri].name.to_lower())
				_toast("The power went out: fire in the %s" % sim.rooms[ri].name.to_lower())
				return
	elif egress:
		# Once a second is often enough to see which lights have gone out.
		if crowd and fmod(sim.time, 1.0) < FireSim.STEP:
			crowd.dark = dark_rooms()
	elif _power_off_at >= 0.0 and sim.time - _power_off_at < EMERGENCY_BATTERY:
		if sim.time - _power_off_at >= WEAK_BATTERY and _devices.any(func(d): return is_instance_valid(d) and d.battery_low and d.emergency_lit):
			batteries_changed()
			_toast("An emergency light went out: its battery was worn out")
	elif _power_off_at >= 0.0 and _emergency_alive():
		_update_emergency()
		if crowd:
			crowd.dark = dark_rooms()
		_toast("The emergency lights' batteries have run out")


## A battery was replaced: a light that had gone out in a power cut comes back.
func batteries_changed() -> void:
	if not power_on:
		_update_emergency()
		if crowd:
			crowd.dark = dark_rooms()


var _battery_rng := RandomNumberGenerator.new()
var _next_battery := -1.0


## Now and then a home alarm's or emergency light's battery wears out (with random fires on, and
## never on a career job, whose faults are its own).
func _wear_batteries() -> void:
	if LifeState.fire_frequency == 0 or LifeState.on_job or not running:
		return
	if _next_battery < 0.0:
		_next_battery = _battery_rng.randf_range(BATTERY_WEAR[0], BATTERY_WEAR[1])
	_next_battery -= FireSim.STEP
	if _next_battery > 0.0:
		return
	_next_battery = -1.0
	var good := _devices.filter(func(d): return is_instance_valid(d) and d.has_battery() and not d.battery_low)
	if good.is_empty():
		return
	var d: Device = good[_battery_rng.randi() % good.size()]
	d.set_battery_low(true)
	if d.kind() == "residential":
		var ri := sim.room_at(d.global_position)
		_toast("Something is chirping%s: a low battery" % (" in %s" % sim.rooms[ri].name if ri >= 0 else ""))


func _emergency_alive() -> bool:
	return _devices.any(func(d): return is_instance_valid(d) and d.is_emergency_light() and d.emergency_lit)


func _update_emergency() -> void:
	var off_for := sim.time - _power_off_at if _power_off_at >= 0.0 else 0.0
	for d in _devices:
		if is_instance_valid(d) and d.is_emergency_light():
			d.set_emergency(not power_on and off_for < (WEAK_BATTERY if d.battery_low else EMERGENCY_BATTERY))
			if d.battery_low and not power_on and off_for >= WEAK_BATTERY:
				d.battery_failed_test = true   # it has shown itself: ready for a new battery


## Rooms with no light at all: the power is off and no working emergency light is in the room or
## within reach of its doorway. Empty while the power is on.
func dark_rooms() -> Dictionary:
	var dark := {}
	if power_on:
		return dark
	var lit := {}
	for d in _devices:
		if is_instance_valid(d) and d.is_emergency_light() and d.emergency_lit:
			var ri := sim.room_at(d.global_position + Vector3.DOWN * 0.5)
			if ri < 0:
				ri = sim.room_at(d.global_position)
			if ri >= 0:
				lit[ri] = true
	for ri in sim.rooms.size():
		if not lit.has(ri):
			dark[ri] = true
	return dark


var _kinds := {}


## The devices of one kind, listed again only when a device came or went.
func _of_kind(k: String) -> Array:
	_bind()
	if not _kinds.has(k):
		_kinds[k] = _devices.filter(func(d): return is_instance_valid(d) and d.kind() == k)
	return _kinds[k].filter(func(d): return is_instance_valid(d) and not d.is_queued_for_deletion())


func _fdcs() -> Array:
	return _of_kind("fdc")


## A supply line on a fire department connection pumps into the system side of the control
## valves: the heads (and standpipes) get water even with a valve shut, at more pressure.
func _pumped() -> bool:
	return _fdcs().any(func(d): return d.fdc_connected)


func _water_on() -> bool:
	# Every sprinkler control valve must be open for water to reach the heads.
	for d in _of_kind("valve"):
		if not d.valve_open:
			return false
	return true


# ---------------------------------------------------------------- stepping

func _tick() -> void:
	if _people_wait:
		_tick_people()
	_tick_fire()
	_tick_people()


var _people_wait := false        # the fire has had its step, and they have not had theirs


func _tick_fire() -> void:
	if _dirty:
		_bind()
	for i in _door_nodes.size():
		var door: Door = _door_nodes[i]
		sim.portals[i].open = door == null or not is_instance_valid(door) or door.is_open
	_pull_device_state()
	sim.pumped = _pumped()
	sim.water_on = _water_on() or sim.pumped
	if player and player.hands:
		player.hands.fire_step(self, FireSim.STEP)
	sim.step()
	for e in sim.events:
		match e.type:
			"door_burnt":
				_toast("A door has burned through")
			"ignited":
				_start_incident(e)
	sim.events.clear()
	_tick_devices()
	_fire_department()
	_power_step()


func _tick_people() -> void:
	_people_wait = false
	crowd.step(_alarm_any() and not (people_told and not sim.burning()), fd_on_site)
	for e in crowd.events:
		_toast(e)
	crowd.events.clear()
	for n in crowd.news:
		_toast(n)
	crowd.news.clear()
	_track_incident()
	_random_fires()
	_wear_batteries()


func _pull_device_state() -> void:
	if sim.heads_idle:
		return   # every head is whole
	for i in _sprinkler_devs.size():
		var dev = _sprinkler_devs[i]
		var s: Dictionary = sim.sprinklers[i]
		if s.fused and is_instance_valid(dev) and not dev.fused:
			# The head was replaced.
			s.fused = false
			s.flowing = false
			s.link_t = FireSim.T_AMB


func _tick_devices() -> void:
	for i in _sensor_devs.size():
		var dev = _sensor_devs[i]
		if is_instance_valid(dev):
			dev.fire_sense(sim.sensors[i].active)
	var flow := false
	var idle := sim.heads_idle
	for i in 0 if idle and _heads_told else _sprinkler_devs.size():
		var dev = _sprinkler_devs[i]
		if not is_instance_valid(dev):
			continue
		var s: Dictionary = sim.sprinklers[i]
		dev.fused = s.fused
		dev.flowing = s.flowing
		flow = flow or s.flowing
	_heads_told = idle
	for d in _of_kind("riser"):
		d.set_sprinkler_flow(flow)


## The fire department answers a real alarm (or a passer-by's call) once per incident: 5, 8 or
## 10 minutes after the alarm by level, the siren heard for the last minute. They pump the fire
## department connection, put out whatever still burns, clear the smoke and leave, taking their
## supply line off and leaving the connection's caps for the technician.
func _fire_department() -> void:
	var burning := sim.burning()
	_fire_time = _fire_time + FireSim.STEP if burning else 0.0
	if fd_on_site:
		if burning:
			sim.extinguish_all()
			_fd_put_out = true
		elif sim.vent_time <= 0.0:
			fd_on_site = false
			var had_line := false
			for d in _fdcs():
				if d.fdc_connected and not d.fdc_by_player:
					d.fdc_connected = false
					had_line = true
			_fd_came = false if city_sends else _fd_came
			_toast("The fire department has left.%s" % (" Put the caps back on the fire department connection." if had_line else ""))
		return
	if city_sends:
		return
	var alarm := crowd != null and crowd.called_911
	if alarm and not incident.is_empty() and incident.get("called", -1.0) < 0.0:
		incident.called = sim.time
	for s in builder.systems.values():
		alarm = alarm or (s.in_alarm and not s.drill)
	if _fd_timer < 0.0:
		if _fd_came:
			if not alarm and not burning:
				_fd_came = false   # the incident is over
			return
		if alarm:
			_fd_timer = LifeState.FIRE_DEPT_DELAY[LifeState.sim_level]
		elif burning and _fire_time >= FIRE_DEPT_UNREPORTED:
			_fd_timer = 60.0
		return
	_fd_timer -= FireSim.STEP
	if _fd_timer <= SIREN_LEAD:
		if not _siren.playing:
			_siren.play()
			_toast("Sirens: the fire department is on its way")
		_siren.volume_db = lerpf(-30.0, -12.0, 1.0 - maxf(_fd_timer, 0.0) / SIREN_LEAD)
	if _fd_timer > 0.0:
		return
	fd_arrive()


## A fire nobody's panel has reported: someone telephones, or a passer-by sees the smoke.
func needs_help() -> bool:
	return not fd_on_site and sim.burning() and (crowd != null and crowd.called_911 or _fire_time >= FIRE_DEPT_UNREPORTED)


func fd_arrive() -> void:
	var burning := sim.burning()
	_fd_timer = -1.0
	_fd_came = true
	fd_on_site = true
	_siren.stop()
	if not burning and (incident.is_empty() or incident.restored):
		# Nothing is on fire. They walk through once, and go.
		sim.ventilate(45.0)
		return
	sim.ventilate(600.0)
	for d in _fdcs():
		if not d.fdc_connected:
			d.fdc_connected = true
			d.fdc_by_player = false
			d.fdc_caps_on = false
	if not incident.is_empty() and incident.fd < 0.0:
		incident.fd = sim.time
	if burning:
		sim.extinguish_all()
		_fd_put_out = true
		_toast("The fire department has put the fire out and is clearing the smoke. Restore the systems: replace fused heads, open the valves, reset the panel.")
	else:
		_toast("The fire department found the fire out and is clearing the smoke.")


func _random_fires() -> void:
	# No fire breaks out on its own in the middle of a career job.
	if LifeState.fire_frequency == 0 or LifeState.on_job or not running or hotspots.is_empty() or sim.burning():
		return
	if _next_random < 0.0:
		_schedule_random()
	_next_random -= FireSim.STEP
	if _next_random <= 0.0:
		# A random hot spot that can still burn.
		var start := sim.rng.randi() % hotspots.size()
		for k in hotspots.size():
			var spot: Dictionary = hotspots[(start + k) % hotspots.size()]
			if sim.ignite(spot.pos, true, spot.class):
				break
		_schedule_random()


func _mop(delta: float) -> void:
	if not Input.is_action_pressed("mop") or not LifeState.mouse_captured():
		return
	var left := sim.mop(player.global_position + Vector3(0, 0.1, 0), delta)
	player.mop_feedback(left)


func water_under(pos: Vector3) -> float:
	return sim.water_at(pos + Vector3(0, 0.1, 0))


func _toast(text: String) -> void:
	if not here:
		text = "%s: %s" % [title, text]
	get_tree().call_group("hud", "toast", text)


## A few lines on the fire for the F3 overlay.
func debug_text() -> String:
	var lines := PackedStringArray()
	lines.append("FIRE  t=%.0fs  x%.0f  %.0f kW  heads flowing %d  water %s  fire dmg $%.0f  water dmg $%.0f" % [
		sim.time, LifeState.fire_speed, sim.total_q(), sim.flowing_heads(),
		"ON" if sim.water_on else "OFF", sim.fire_damage(), sim.water_damage])
	if crowd.started and crowd.has_people():
		var c := crowd.counts()
		lines.append("PEOPLE %s  inside %d  out %d  overcome %d  rescued %d" % [crowd.clock_text(), c.inside, c.out, c.overcome, c.rescued])
	if _fd_timer >= 0.0:
		lines.append("Fire department in %.0fs" % _fd_timer)
	elif fd_on_site:
		lines.append("Fire department on site%s" % ("  (pumping the FDC)" if sim.pumped else ""))
	elif LifeState.fire_frequency > 0 and running and not sim.burning():
		lines.append("Next random fire in %.0fs" % _next_random)
	for r in sim.rooms:
		if r.q > 0.0 or r.smoke_v > 0.5 or r.water_mm > 0.05:
			lines.append("%-12s %6.0f kW  layer %.2fm %4.0fC  smoke %.3f  water %.1fmm%s" % [
				r.name, r.q, sim.depth(r), sim.layer_temp(r), sim.density(r), r.water_mm,
				"  FLASHOVER" if r.flashover else ""])
	return "\n".join(lines)


# ---------------------------------------------------------------- effects

func _build_materials() -> void:
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 64
	dot.height = 64
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = g

	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.vertex_color_use_as_albedo = true
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.albedo_texture = dot
	fm.disable_receive_shadows = true
	_flame_mesh = QuadMesh.new()
	_flame_mesh.size = Vector2(0.26, 0.62)
	_flame_mesh.material = fm
	_flame_proc = ParticleProcessMaterial.new()
	_flame_proc.direction = Vector3.UP
	_flame_proc.spread = 6.0
	_flame_proc.gravity = Vector3(0, 0.6, 0)
	_flame_proc.initial_velocity_min = 0.8
	_flame_proc.initial_velocity_max = 1.4
	_flame_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_flame_proc.scale_min = 0.6
	_flame_proc.scale_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.7))
	sc.add_point(Vector2(0.35, 1.0))
	sc.add_point(Vector2(1, 0.15))
	var sct := CurveTexture.new()
	sct.curve = sc
	_flame_proc.scale_curve = sct
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(2.0, 1.5, 0.6, 0.55), Color(1.8, 0.7, 0.15, 0.6), Color(0.9, 0.18, 0.03, 0.35), Color(0.15, 0.03, 0.0, 0.0)])
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	rt.use_hdr = true
	_flame_proc.color_ramp = rt

	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_texture = dot
	sm.roughness = 1.0
	_smoke_mesh = QuadMesh.new()
	_smoke_mesh.size = Vector2(1.1, 1.1)
	_smoke_mesh.material = sm
	_smoke_proc = ParticleProcessMaterial.new()
	_smoke_proc.direction = Vector3.UP
	_smoke_proc.spread = 18.0
	_smoke_proc.initial_velocity_min = 0.5
	_smoke_proc.initial_velocity_max = 0.9
	_smoke_proc.gravity = Vector3.ZERO
	_smoke_proc.damping_min = 0.2
	_smoke_proc.damping_max = 0.4
	_smoke_proc.scale_min = 0.8
	_smoke_proc.scale_max = 1.6
	var ss := Curve.new()
	ss.add_point(Vector2(0, 0.4))
	ss.add_point(Vector2(1, 1.6))
	var sst := CurveTexture.new()
	sst.curve = ss
	_smoke_proc.scale_curve = sst
	var sramp := Gradient.new()
	sramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	sramp.colors = PackedColorArray([Color(0.2, 0.19, 0.18, 0.0), Color(0.24, 0.23, 0.22, 0.6), Color(0.3, 0.3, 0.3, 0.0)])
	var srt := GradientTexture1D.new()
	srt.gradient = sramp
	_smoke_proc.color_ramp = srt

	var wm := StandardMaterial3D.new()
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.75, 0.85, 1.0, 0.5)
	wm.albedo_texture = dot
	wm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.vertex_color_use_as_albedo = true
	_spray_mesh = QuadMesh.new()
	_spray_mesh.size = Vector2(0.012, 0.16)
	_spray_mesh.material = wm
	_spray_proc = ParticleProcessMaterial.new()
	_spray_proc.direction = Vector3.DOWN
	_spray_proc.spread = 70.0
	_spray_proc.initial_velocity_min = 2.0
	_spray_proc.initial_velocity_max = 4.0
	_spray_proc.gravity = Vector3(0, -9.8, 0)
	_spray_proc.particle_flag_align_y = true
	_spray_proc.scale_min = 0.6
	_spray_proc.scale_max = 1.4
	_spray_proc.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT

	var scorch_g := Gradient.new()
	scorch_g.set_color(0, Color(0.02, 0.015, 0.01, 0.95))
	scorch_g.set_color(1, Color(0.05, 0.04, 0.03, 0.0))
	scorch_g.add_point(0.6, Color(0.04, 0.03, 0.02, 0.75))
	var st := GradientTexture2D.new()
	st.fill = GradientTexture2D.FILL_RADIAL
	st.fill_from = Vector2(0.5, 0.5)
	st.fill_to = Vector2(1.0, 0.5)
	st.gradient = scorch_g
	_scorch_tex = st

	_hiss = _make_hiss()


## A loop of filtered noise: water spraying from a sprinkler head.
func _make_hiss() -> AudioStreamWAV:
	var rate := 22050
	var frames := rate
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	for i in frames:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35
		var v := int(clampf(lp * 0.6, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = frames
	return s


func _update_fx(_dt: float) -> void:
	var live_flames := {}
	for ri: int in sim.touched:
		var r: Dictionary = sim.rooms[ri]
		for ci in r.cells.size():
			var c: Dictionary = r.cells[ci]
			if not c.burning and c.fuel >= c.fuel0 * 0.85:
				continue
			var key := Vector2i(ri, ci)
			if c.burning and c.q > 1.0:
				live_flames[key] = true
				_flame(key, r, c)
			if c.fuel < c.fuel0 * 0.85 and not _scorch.has(key):
				_add_scorch(key, r, c)
			elif _scorch.has(key):
				var burnt: float = 1.0 - c.fuel / c.fuel0
				_scorch[key].modulate = Color(1, 1, 1, clampf(burnt * 3.0, 0.3, 1.0))
	for ri in sim.rooms.size():
		var r: Dictionary = sim.rooms[ri]
		var any: bool = r.smoke_v > 0.0 or r.q > 1.0 or r.water_mm > 0.2
		if any or _fx_rooms.has(ri):
			_room_fx(ri, r)
			if any:
				_fx_rooms[ri] = true
			else:
				_fx_rooms.erase(ri)
	for key: Vector2i in _flames.keys():
		if not live_flames.has(key):
			_flames[key].queue_free()
			_flames.erase(key)
	for i in _sprinkler_devs.size():
		var dev = _sprinkler_devs[i]
		if is_instance_valid(dev) and (dev.flowing or not _sprays.is_empty()):
			_spray(dev, dev.flowing)
	if _debug_on:
		get_tree().call_group("hud", "set_fire_debug", debug_text())


var _debug_on := false


func toggle_debug() -> bool:
	_debug_on = not _debug_on
	if not _debug_on:
		get_tree().call_group("hud", "set_fire_debug", "")
	return _debug_on


func _flame(key: Vector2i, r: Dictionary, c: Dictionary) -> void:
	var p: GPUParticles3D = _flames.get(key)
	if p == null:
		p = GPUParticles3D.new()
		p.draw_pass_1 = _flame_mesh
		p.process_material = _flame_proc.duplicate()
		p.amount = 72
		p.lifetime = 0.8
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 3, 2))
		p.position = Vector3(c.x, c.base_y - 0.25, c.z)
		add_child(p)
		_flames[key] = p
	# Flame height from the heat release (Heskestad), from a hand-sized flicker to about 1.2 m.
	var d := sqrt(4.0 * float(c.area) / PI)
	var height := clampf(0.235 * pow(float(c.q), 0.4) - 0.4 * d, 0.35, 1.6)
	var pm: ParticleProcessMaterial = p.process_material
	var spread := clampf(sqrt(float(c.q) / (FireSim.Q_PEAK_CELL * float(c.area))), 0.15, 1.0)
	pm.emission_box_extents = Vector3(r.cw * 0.4 * spread, 0.05, r.cd * 0.4 * spread)
	pm.initial_velocity_min = height / p.lifetime * 0.7
	pm.initial_velocity_max = height / p.lifetime * 1.1
	p.amount_ratio = clampf(0.3 + spread, 0.3, 1.0)


func _add_scorch(key: Vector2i, r: Dictionary, c: Dictionary) -> void:
	var dc := Decal.new()
	dc.texture_albedo = _scorch_tex
	dc.size = Vector3(r.cw * 1.5, 1.0, r.cd * 1.5)
	dc.position = Vector3(c.x, c.base_y - 0.2, c.z)
	dc.albedo_mix = 0.95
	dc.cull_mask = 1
	add_child(dc)
	_scorch[key] = dc


func _room_fx(ri: int, r: Dictionary) -> void:
	# Fire light and rising smoke at the fire.
	var light: OmniLight3D = _fire_lights.get(ri)
	if r.q > 1.0:
		if light == null:
			light = OmniLight3D.new()
			light.light_color = Color(1.0, 0.55, 0.22)
			light.shadow_enabled = true
			light.light_volumetric_fog_energy = 1.5
			add_child(light)
			_fire_lights[ri] = light
		light.position = Vector3(r.centroid.x, r.base_y + 0.8, r.centroid.y)
		light.omni_range = clampf(3.0 + sqrt(r.q) * 0.25, 3.0, 12.0)
		light.set_meta("energy", clampf(sqrt(r.q) / 5.0, 0.3, 7.0))
		var plume: GPUParticles3D = _smoke_plumes.get(ri)
		if plume == null:
			plume = GPUParticles3D.new()
			plume.draw_pass_1 = _smoke_mesh
			plume.process_material = _smoke_proc
			plume.amount = 48
			plume.lifetime = 3.2
			plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			plume.visibility_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 4, 6))
			add_child(plume)
			_smoke_plumes[ri] = plume
		plume.position = Vector3(r.centroid.x, r.base_y + 0.6, r.centroid.y)
		plume.amount_ratio = clampf(r.q / 400.0, 0.15, 1.0)
	else:
		if light:
			light.queue_free()
			_fire_lights.erase(ri)
		if _smoke_plumes.has(ri):
			_smoke_plumes[ri].queue_free()
			_smoke_plumes.erase(ri)
	# The hot smoke layer under the ceiling.
	var fog: FogVolume = _fog.get(ri)
	var depth := sim.depth(r)
	var dens := sim.density(r)
	if depth > 0.05 and dens > 0.001:
		if fog == null:
			fog = FogVolume.new()
			fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
			var fm := FogMaterial.new()
			fm.albedo = Color(0.32, 0.31, 0.3)
			fm.edge_fade = 0.15
			fog.material = fm
			add_child(fog)
			_fog[ri] = fog
		var rect: Array = r.rect
		fog.size = Vector3(rect[2] - rect[0], depth, rect[3] - rect[1])
		fog.position = Vector3((rect[0] + rect[2]) / 2.0, r.ceil_y - depth / 2.0, (rect[1] + rect[3]) / 2.0)
		var fmat: FogMaterial = fog.material
		fmat.density = clampf(dens * 8.0, 0.02, 6.0)
		# Hot smoke glows a little from the fire under it.
		var hot := clampf((sim.layer_temp(r) - 200.0) / 500.0, 0.0, 1.0)
		fmat.emission = Color(0.05, 0.05, 0.05).lerp(Color(0.6, 0.2, 0.05), hot)
	elif fog:
		fog.queue_free()
		_fog.erase(ri)
	# Water on the floor.
	var w: MeshInstance3D = _water.get(ri)
	if r.water_mm > 0.2:
		if w == null:
			w = MeshInstance3D.new()
			var pm := PlaneMesh.new()
			var rect: Array = r.rect
			pm.size = Vector2(rect[2] - rect[0] - 0.1, rect[3] - rect[1] - 0.1)
			w.mesh = pm
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0.16, 0.2, 0.25, 0.3)
			mat.metallic = 0.4
			mat.roughness = 0.03
			mat.metallic_specular = 1.0
			w.material_override = mat
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.position = Vector3((rect[0] + rect[2]) / 2.0, r.floor_y + 0.004, (rect[1] + rect[3]) / 2.0)
			add_child(w)
			_water[ri] = w
		(w.material_override as StandardMaterial3D).albedo_color.a = clampf(0.25 + r.water_mm / 10.0, 0.25, 0.7)
	elif w:
		w.queue_free()
		_water.erase(ri)


func _flicker() -> void:
	# A slow, gentle flicker: no fast flashing (the game opens with a photosensitivity warning).
	for ri in _fire_lights:
		var l: OmniLight3D = _fire_lights[ri]
		var base: float = l.get_meta("energy", 1.0)
		l.light_energy = base * (0.85 + 0.15 * _noise.get_noise_2d(_t * 2.0, float(ri) * 10.0))


func _spray(dev: Device, on: bool) -> void:
	var node: Node3D = _sprays.get(dev)
	if on and node == null:
		node = Node3D.new()
		node.position = dev.global_position + Vector3(0, -0.06, 0)
		var p := GPUParticles3D.new()
		p.draw_pass_1 = _spray_mesh
		p.process_material = _spray_proc
		p.amount = 220
		p.lifetime = 0.6
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-3, -3.5, -3), Vector3(6, 4, 6))
		node.add_child(p)
		var a := AudioStreamPlayer3D.new()
		a.stream = _hiss
		a.unit_size = 4.0
		a.volume_db = -4.0
		node.add_child(a)
		add_child(node)
		a.play()
		_sprays[dev] = node
	elif not on and node:
		node.queue_free()
		_sprays.erase(dev)
