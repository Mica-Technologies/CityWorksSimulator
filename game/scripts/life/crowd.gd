class_name Crowd
extends RefCounted
## The people in the building, as plain data stepped with the fire model (FireWorld._tick, a
## quarter second of fire time per step) from their own seeded random numbers, so a seed always
## gives the same day and a test can fast-forward it. Npc nodes only draw them.
##
## - The day: the clock runs with fire time. Staff arrive around opening time and work at their
##   desks, with trips to the break room, the restroom and each other's rooms; visitors come and
##   go during open hours; nights are empty. The map's "occupancy" says when and how many.
## - The alarm: people notice it by the horns they hear (clearly in their own room or the next
##   one, muffled further away) and the strobes in their room, then finish what they are doing
##   first: 30 to 120 s, less with a strobe in the room, more where they only hear it muffled.
##   Some ignore horns alone until a strobe, smoke, the fire or other people leaving tells them.
## - Leaving: the nearest exit they know (staff know them all; visitors know the way they came
##   in and exits whose exit sign they can see), then the assembly point. Smoke at head height
##   slows them and builds a dose; a full dose overcomes them where they are, and the fire
##   department carries them out.

const STEP := FireSim.STEP
const WALK := 1.25          # m/s, an unhurried walk
const HURRY := 1.5          # m/s, leaving the building
const HEAD := 1.6           # m, eye and nose height standing
const DOOR_PAUSE := 1.2     # s to open a door
const REACT_MIN := 30.0     # s, pre-movement delay after noticing the alarm
const REACT_MAX := 120.0
const IGNORE_HORNS := 0.15  # share of people who take no notice of horns alone
## Smoke: density (FireSim units) that slows people to a shuffle, and that overcomes them after
## a minute; gas hotter than HOT_GAS at head height adds to the dose.
const DENSE_SMOKE := 0.25
const DOSE_DENSITY := 0.15
const HOT_GAS := 60.0
const RESCUE_START := 45.0  # s after the fire department arrives before the first rescue
const RESCUE_EACH := 25.0   # s per person carried out

## Where each person is in their day.
enum Act { AWAY, GOING, STAYING, LEAVING_ALARM, OUT, OVERCOME, RESCUED }

var people: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
## Seconds since midnight.
var clock := 10.0 * 3600.0
var enabled := true
var started := false
var occupancy: Dictionary = {}
var exits: Array[Dictionary] = []    # {portal, inside: Vector3, outside: Vector3, sign: bool}
var assembly := Vector3.ZERO
var nav_map: RID
var sim: FireSim
var builder: MapBuilder
var _leaving := {}                   # room -> people leaving on the alarm, this step
var doors: Array = []                # Door per portal (null where there is none)
var portals: Array = []
var seats := {}                      # room index -> [{pos, yaw, taken}]
var alarm_time := -1.0               # sim time the building's alarm first sounded
## Seconds the last finished evacuation took: -1 none yet, -2 not everyone got out unaided.
var last_evac := -1.0
## Rooms with an exit sign in them: people there, or next door, can see one.
var sign_rooms := {}
## Fire in a room past this (kW): people run from it and route around it.
const FLAMES := 20.0
const RUN := 1.4
var last_out_time := -1.0
var fd_arrived := -1.0
var called_911 := false
## Fire time a member of staff last put an extinguisher on the fire (the report credits them).
var last_staff_spray := -1.0
## What people did about a fire, for toasts: FireWorld takes them.
var news: Array[String] = []
var pulls: Array = []
var mounts: Array = []
## Tests pick what the first person to see a fire does: "report", "fight_right" (an extinguisher
## that works on it) or "fight_nearest" (whatever is closest); "" leaves it to chance.
var test_choice := ""
## Tests: rooms read as having no strobe, to compare reactions.
var test_no_strobes := false
## Rooms without a strobe react this much later; muffled horns (not in the room or the next) more.
const NO_STROBE := 1.3
const MUFFLED := 1.6
## Seeing others leave cuts what is left of someone's delay to this share, once.
const SOCIAL := 0.5
## Rooms with no light (the power is off and no emergency light covers them): FireWorld sets it.
var dark := {}
const DARK_SPEED := 0.55
const DARK_MISROUTE := 0.4
var _signals := {}                   # room -> {"clear": bool, "strobe": bool}
var _any_audible := false
## Rooms where some alarm can be heard, at least muffled (joined by doorways to a room where
## one sounds, on the same storey).
var _heard := {}
## Room -> the rooms joined to it by a doorway (built on first use from the portals).
var _next_rooms := {}
var _signal_timer := 0.0
var _next_id := 0


func setup(fire_sim: FireSim, map_builder: MapBuilder, map: Dictionary, navigation_map: RID, seed_value: int) -> Crowd:
	sim = fire_sim
	builder = map_builder
	builder.people_near = _anyone_near
	nav_map = navigation_map
	rng.seed = seed_value
	occupancy = map.get("occupancy", {})
	portals = builder.portals
	_next_rooms.clear()
	for p in portals:
		doors.append(p.door)
	_find_exits(map)
	_find_seats(map)
	return self


func has_people() -> bool:
	return not occupancy.is_empty()


# ---------------------------------------------------------------- the building's layout

func _find_exits(map: Dictionary) -> void:
	for i in portals.size():
		var p: Dictionary = portals[i]
		if p.door == null or (p.a >= 0 and p.b >= 0):
			continue
		var inside_room: int = p.a if p.a >= 0 else p.b
		var r: Dictionary = sim.rooms[inside_room]
		# Out through the room's wall the doorway is in.
		var edges := [absf(p.mid.x - r.rect[0]), absf(p.mid.x - r.rect[2]), absf(p.mid.z - r.rect[1]), absf(p.mid.z - r.rect[3])]
		var dirs := [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
		var out: Vector3 = dirs[edges.find(edges.min())]
		exits.append({"portal": i, "room": inside_room, "inside": p.mid - out * 1.0, "outside": p.mid + out * 2.0, "sign": false})
	var a: Array = occupancy.get("assembly", [])
	if a.size() >= 2:
		assembly = Vector3(a[0], builder.base, a[1])
	elif not exits.is_empty():
		assembly = exits[0].outside + (exits[0].outside - exits[0].inside).normalized() * 12.0


## The devices people use: pull stations, extinguishers, and exit signs (visitors find exits
## with a sign over or beside them).
func bind_devices(devices: Array) -> void:
	pulls = devices.filter(func(d): return d.kind() == "pull")
	_sounders = devices.filter(func(d): return Catalogue.is_notifier(d.device_id) or d.kind() == "residential")
	mounts = devices.filter(func(d): return Hands.is_extinguisher_mount(d))
	mark_signed_exits(devices)


func mark_signed_exits(devices: Array) -> void:
	sign_rooms.clear()
	for d in devices:
		if is_instance_valid(d) and d.kind() == "exitsign":
			var ri := sim.room_at(d.global_position + Vector3.DOWN * 0.3)
			if ri >= 0:
				sign_rooms[ri] = true
	for e in exits:
		e.sign = false
		var mid: Vector3 = portals[e.portal].mid
		for d in devices:
			if d.kind() == "exitsign" and Vector2(d.global_position.x, d.global_position.z).distance_to(Vector2(mid.x, mid.z)) < 3.0:
				e.sign = true


## Seats in front of desks and tables: props about desk height that stand on the floor. Metal
## ones are kitchen counters and machines, which people stand at.
func _find_seats(map: Dictionary) -> void:
	for p in map.get("props", []):
		var b: Array = p.get("box", [])
		if b.size() < 6:
			continue
		var h: float = b[4] - b[1]
		if h < 0.65 or h > 0.9:
			continue
		var lo := Vector2(minf(b[0], b[3]), minf(b[2], b[5]))
		var hi := Vector2(maxf(b[0], b[3]), maxf(b[2], b[5]))
		var centre := (lo + hi) / 2.0
		var ri := sim.room_at(Vector3(centre.x, b[1] + 0.1, centre.y))
		if ri < 0 or b[1] > sim.rooms[ri].floor_y + 0.1 or p.get("surface", "wood") == "metal":
			continue
		var long_x := (hi.x - lo.x) >= (hi.y - lo.y)
		var n := maxi(1, int((hi.x - lo.x if long_x else hi.y - lo.y) / 1.2))
		# A desk against a wall is sat at from its front only.
		var front: float = {"n": -1.0, "w": -1.0, "s": 1.0, "e": 1.0}[p.get("face", "n")]
		for side in ([front] if p.get("opts", {}).get("seats", "") == "front" else [-1.0, 1.0]):
			for k in n:
				var t := (k + 0.5) / n
				var pos: Vector3
				if long_x:
					pos = Vector3(lerpf(lo.x, hi.x, t), b[1], (lo.y if side < 0 else hi.y) + side * 0.5)
				else:
					pos = Vector3((lo.x if side < 0 else hi.x) + side * 0.5, b[1], lerpf(lo.y, hi.y, t))
				if sim.room_at(pos + Vector3.UP * 0.5) != ri:
					continue
				var yaw := atan2(centre.x - pos.x, centre.y - pos.z)
				if not seats.has(ri):
					seats[ri] = []
				seats[ri].append({"pos": pos, "yaw": yaw, "taken": false, "bench": p.get("model", "") in ["booth_table", "lunch_table"], "own": p.get("opts", {}).get("own", false)})


func room_named(names: Array) -> Array:
	var out := []
	for i in sim.rooms.size():
		var n: String = sim.rooms[i].name.to_lower()
		if names.any(func(k): return n.contains(String(k).to_lower())):
			out.append(i)
	return out


## A point a person can stand on in a room (the navigation mesh's, at floor level), or INF.
func spot_in(ri: int) -> Vector3:
	var r: Dictionary = sim.rooms[ri]
	for attempt in 16:
		var p := Vector3(rng.randf_range(r.rect[0] + 0.6, r.rect[2] - 0.6), r.floor_y + 0.05, rng.randf_range(r.rect[1] + 0.6, r.rect[3] - 0.6))
		var q := NavigationServer3D.map_get_closest_point(nav_map, p)
		if absf(q.y - r.floor_y) < 0.3 and Vector2(q.x, q.z).distance_to(Vector2(p.x, p.z)) < 0.4 and sim.room_at(q + Vector3.UP * 0.5) == ri \
				and not _on_bench(ri, q) and reachable(q):
			return q
	return Vector3.INF


## Booth benches are part of the floor plan (people slide in along them), but nobody stands there.
func _on_bench(ri: int, p: Vector3) -> bool:
	return seats.get(ri, []).any(func(s): return s.bench and s.pos.distance_to(p) < 0.8)


## Whether a point on the floor plan connects to the building's way out. The plan is baked from
## the surfaces of things, so a tall closed box (racking, a cabinet) leaves a walkable pocket
## inside it that leads nowhere: nobody should start there.
func reachable(p: Vector3) -> bool:
	if exits.is_empty():
		return true
	var to: Vector3 = exits[0].outside
	var pts := path(p, to)
	return pts.size() >= 2 and pts[-1].distance_to(to) < 1.5


var _query: NavigationPathQueryParameters3D
var _answer := NavigationPathQueryResult3D.new()


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	# No limit on the search: the way out of a large building crosses more of the floor plan than
	# the default allows, and a path cut short ends at a wall.
	if _query == null:
		_query = NavigationPathQueryParameters3D.new()
		_query.path_search_max_polygons = 0
		_query.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_NONE
	_query.map = nav_map
	_query.start_position = from
	_query.target_position = to
	NavigationServer3D.query_path(_query, _answer)
	return _answer.path


static func path_length(pts: PackedVector3Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()):
		n += pts[i - 1].distance_to(pts[i])
	return n


# ---------------------------------------------------------------- the day

func _hours(key: String, fallback: float) -> float:
	return float(occupancy.get(key, fallback)) * 3600.0


## Day events since the last call (the clock passing staff arrival, opening, closing), as
## messages for the player; the caller clears it.
var events: Array[String] = []


static func hhmm(seconds: float) -> String:
	var m := int(fposmod(seconds, 86400.0) / 60.0)
	return "%02d:%02d" % [m / 60, m % 60]


func open_all_day() -> bool:
	return _hours("close", 17.0) - _hours("open", 8.0) >= 86400.0


## The building's hours, for the HUD: "Open 11:00-22:00" or "Open 24 hours".
func hours_text() -> String:
	if open_all_day():
		return "Open 24 hours"
	return "Open %s-%s" % [hhmm(_hours("open", 8.0)), hhmm(_hours("close", 17.0))]


## The day's timetable, one line each, for the Sim picker.
func timetable() -> String:
	if open_all_day():
		return "Open 24 hours: staff on shift and guests in all day and night."
	var o := _hours("open", 8.0)
	var c := _hours("close", 17.0)
	return "Staff arrive %s-%s, open %s-%s (visitors come and go), staff leave by %s, empty at night." % [
		hhmm(o - 1800.0), hhmm(o), hhmm(o), hhmm(c), hhmm(c + 2700.0)]


func _day_events(before: float) -> void:
	if open_all_day() or not has_people() or not enabled:
		return
	var o := _hours("open", 8.0)
	var c := _hours("close", 17.0)
	var marks := [[o - 1800.0, "Staff are arriving"],
		[o, "Open: visitors come and go until %s" % hhmm(c)],
		[c, "Closed: the last visitors leave, staff go home by about %s" % hhmm(c + 2700.0)],
		[c + 2700.0, "The building is empty for the night"]]
	for m in marks:
		var t := fposmod(float(m[0]), 86400.0)
		if (before < t and clock >= t) or (clock < before and (t > before or t <= clock)):
			events.append("%s  %s" % [hhmm(t), m[1]])


## Seconds since midnight in the middle of the open hours (to the quarter hour).
func busy_time() -> float:
	var mid := (_hours("open", 8.0) + _hours("close", 17.0)) / 2.0
	return round(mid / 900.0) * 900.0


func open_now(t := -1.0) -> bool:
	var c := clock if t < 0.0 else t
	return c >= _hours("open", 8.0) and c < _hours("close", 17.0)


## Fills the building for the time of day `seconds` (since midnight): staff at their desks if
## they would be in, visitors in the visiting rooms; everyone else away.
func start(seconds: float) -> void:
	for p in people:
		_drop_extinguisher(p)
	clock = fposmod(seconds, 86400.0)
	people.clear()
	alarm_time = -1.0
	last_out_time = -1.0
	fd_arrived = -1.0
	called_911 = false
	last_staff_spray = -1.0
	news.clear()
	for list in seats.values():
		for s in list:
			s.taken = false
	started = true
	if not enabled or occupancy.is_empty() or exits.is_empty():
		return
	var work_rooms := room_named(occupancy.get("work_rooms", ["office"]))
	var open_s := _hours("open", 8.0)
	var close_s := _hours("close", 17.0)
	var n_staff := int(occupancy.get("staff", 4))
	for i in n_staff:
		var p := _new_person("staff")
		p.arrive = open_s - rng.randf_range(0.0, 1800.0)
		p.leave = close_s + rng.randf_range(0.0, 2700.0)
		var ri: int = work_rooms[i % work_rooms.size()] if not work_rooms.is_empty() else exits[0].room
		p.room = ri
		_give_desk(p, ri)
		if clock >= p.arrive and clock < p.leave:
			_place(p, p.home)
			p.act = Act.STAYING
			p.sitting = p.home_seat
			p.timer = rng.randf_range(60.0, 1800.0)
	if open_now():
		var stay := float(occupancy.get("visit_minutes", 25.0)) * 60.0
		var n := int(round(float(occupancy.get("visitors_per_hour", 4.0)) * stay / 3600.0))
		for i in n:
			var v := _new_person("visitor")
			var to := _visit_spot(v)
			if to == Vector3.INF:
				people.erase(v)
				continue
			_place(v, to)
			v.act = Act.STAYING
			v.sitting = v.seat != null
			v.yaw = v.home_yaw
			v.timer = rng.randf_range(60.0, stay)


func _new_person(role: String) -> Dictionary:
	var seed_ := rng.randi()
	var kind := "" if role == "visitor" else "office"
	var p := {
		"id": _next_id, "role": role, "act": Act.AWAY, "pos": Vector3.ZERO, "yaw": 0.0,
		"path": PackedVector3Array(), "path_i": 0, "then": "", "timer": 0.0, "room": -1,
		"home": Vector3.INF, "home_yaw": 0.0, "home_seat": false, "sitting": false, "seat": null,
		"arrive": 0.0, "leave": 0.0, "entry": rng.randi_range(0, exits.size() - 1),
		"noticed": false, "react_at": -1.0, "cued": false, "ignores_horns": rng.randf() < IGNORE_HORNS,
		"dose": 0.0, "speed": 1.0, "door_wait": 0.0, "close_behind": [], "out_at": -1.0,
		"moving": false, "gone": false, "hold": false, "task": "", "task_dev": null,
		"ext": "", "ext_charge": 0.0, "ext_mount": null, "spraying": false, "fire_at": Vector3.ZERO,
		"look": {"seed": seed_, "role": kind, "height": Look.of(seed_, kind).tall},
	}
	# The front door is how most people come in.
	if exits.size() > 1 and rng.randf() < 0.8:
		p.entry = _main_exit()
	_next_id += 1
	people.append(p)
	return p


func _main_exit() -> int:
	var named: int = occupancy.get("main_exit", -1)
	if named >= 0 and named < exits.size():
		return named
	# The widest exit door is the front door.
	var best := 0
	for i in exits.size():
		if portals[exits[i].portal].width > portals[exits[best].portal].width:
			best = i
	return best


## A seat someone can get to: the navigation mesh reaches it (not squeezed against a wall).
func _seat_ok(s: Dictionary) -> bool:
	if s.has("ok"):
		return s.ok
	var q := NavigationServer3D.map_get_closest_point(nav_map, s.pos)
	s.ok = Vector2(q.x, q.z).distance_to(Vector2(s.pos.x, s.pos.z)) < 0.25 and absf(q.y - s.pos.y) < 0.3
	return s.ok


func _give_desk(p: Dictionary, ri: int) -> void:
	for s in seats.get(ri, []):
		if not s.taken and _seat_ok(s):
			s.taken = true
			p.home = NavigationServer3D.map_get_closest_point(nav_map, s.pos)
			p.home_yaw = s.yaw
			p.home_seat = true
			return
	p.home = spot_in(ri)
	p.home_yaw = rng.randf_range(-PI, PI)
	if p.home == Vector3.INF:
		p.home = exits[0].inside


func _visit_spot(p: Dictionary) -> Vector3:
	var rooms := room_named(occupancy.get("visit_rooms", ["lobby", "conference"]))
	if rooms.is_empty():
		return Vector3.INF
	var ri: int = rooms[rng.randi() % rooms.size()]
	p.room = ri
	for s in seats.get(ri, []):
		if not s.taken and _seat_ok(s) and rng.randf() < 0.6:
			s.taken = true
			p.seat = s
			p.home_yaw = s.yaw
			return NavigationServer3D.map_get_closest_point(nav_map, s.pos)
	return spot_in(ri)


func _place(p: Dictionary, at: Vector3) -> void:
	p.pos = at
	p.path = PackedVector3Array()
	p.path_i = 0


func _go(p: Dictionary, to: Vector3, then: String, act := Act.GOING) -> bool:
	if to == Vector3.INF:
		return false
	var pts := path(p.pos, to)
	if pts.size() < 2 and p.pos.distance_to(to) > 0.5:
		return false
	p.path = pts
	p.path_i = 1
	p.then = then
	p.act = act
	p.sitting = false
	return true


func inside(p: Dictionary) -> bool:
	return p.act in [Act.GOING, Act.STAYING, Act.LEAVING_ALARM, Act.OVERCOME] and _room_of(p) >= 0


# ---------------------------------------------------------------- stepping

## One step of fire time: the clock, the day's comings and goings, the alarm, smoke and moving.
## Works out one more room's ways out while nothing is happening, so an alarm finds them ready.
func _plan_ahead() -> void:
	while _planned < sim.rooms.size() and _ways.has(_planned):
		_planned += 1
		_found.clear()
		_next_exit = 0
	if _planned >= sim.rooms.size():
		return
	var r: Dictionary = sim.rooms[_planned]
	var at := Vector3((r.rect[0] + r.rect[2]) / 2.0, r.floor_y, (r.rect[1] + r.rect[3]) / 2.0)
	if _next_exit < exits.size():
		_way_to(_next_exit, at, _found)
		_next_exit += 1
	if _next_exit >= exits.size():
		_keep_ways(_planned, at, _found)
		_found = []
		_next_exit = 0
		_planned += 1


var _planned := 0
var _next_exit := 0              # of the room whose turn it is
var _found := []                 # the ways out of it so far


func step(alarm: bool, fd_on_site: bool) -> void:
	if not started:
		return
	var before := clock
	clock = fposmod(clock + STEP * LifeState.day_pace, 86400.0)
	_day_events(before)
	if alarm and alarm_time < 0.0:
		alarm_time = sim.time
		_signal_timer = 0.0   # read the horns and strobes now, not up to a second late
	if fd_on_site and fd_arrived < 0.0:
		fd_arrived = sim.time
	_signal_timer -= STEP
	if _signal_timer <= 0.0:
		_signal_timer = 1.0
		_read_signals()
	elif alarm_time < 0.0:
		_plan_ahead()
	if enabled and not occupancy.is_empty() and not exits.is_empty() and alarm_time < 0.0:
		_arrivals()
	# Who is on their way out, by room, for the others to see (built once a step).
	_leaving.clear()
	for q in people:
		if q.act == Act.LEAVING_ALARM:
			var qr := _room_of(q)
			if not _leaving.has(qr):
				_leaving[qr] = []
			_leaving[qr].append(q)
	var rescue_order := 0
	for p in people:
		if p.act == Act.AWAY or p.act == Act.RESCUED:
			continue
		if p.act == Act.OVERCOME:
			if fd_arrived >= 0.0 and sim.time >= fd_arrived + RESCUE_START + RESCUE_EACH * rescue_order:
				p.act = Act.RESCUED
				_place(p, assembly + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-2, 2)))
				p.out_at = sim.time
			rescue_order += 1
			continue
		_smoke(p)
		if p.act == Act.OVERCOME or p.hold:
			continue
		if p.spraying:
			_spray(p)
			continue
		if p.task == "" and alarm_time < 0.0 and (p.act == Act.STAYING or p.act == Act.GOING):
			_see_fire(p)
		if p.task == "call" and p.act == Act.STAYING:
			_calling(p)
			continue
		if (alarm_time >= 0.0 or p.noticed) and p.act != Act.OUT and p.task == "":
			_alarm(p, fd_on_site)
		_move_step(p)
	for k in range(people.size() - 1, -1, -1):
		if people[k].gone:
			people.remove_at(k)
	if not alarm and not fd_on_site and not sim.burning() and (alarm_time >= 0.0 or (called_911 and fd_arrived >= 0.0)):
		_all_clear()


## Everybody has left on the alarm already: a career is opened again in the middle of it.
func clear_out() -> void:
	alarm_time = sim.time
	for p in people:
		if p.act not in [Act.GOING, Act.STAYING, Act.LEAVING_ALARM]:
			continue
		_drop_extinguisher(p)
		if p.seat != null:
			p.seat.taken = false
			p.seat = null
		p.act = Act.OUT
		p.sitting = false
		p.task = ""
		p.out_at = sim.time
		_place(p, assembly + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-2, 2)))
	last_out_time = sim.time


## The alarm is over and the fire department has gone: people go back in, staff to their desks
## and visitors on their way; anyone the fire department carried out is gone for the day.
func _all_clear() -> void:
	if alarm_time >= 0.0 and has_people():
		var c := counts()
		last_evac = (last_out_time - alarm_time) if c.inside == 0 and c.overcome == 0 and c.rescued == 0 and last_out_time >= alarm_time else -2.0
	alarm_time = -1.0
	fd_arrived = -1.0
	called_911 = false
	for p in people:
		_drop_extinguisher(p)
		p.task = ""
		p.spraying = false
		p.noticed = false
		p.cued = false
		p.react_at = -1.0
		p.dose = 0.0
		match p.act:
			Act.OUT, Act.LEAVING_ALARM:
				var in_: bool = p.role == "staff" and clock < float(p.leave)
				if not _go(p, p.home if in_ else exits[p.entry].outside, "work" if in_ else "leave"):
					p.act = Act.AWAY
					p.gone = p.role == "visitor"
			Act.RESCUED, Act.OVERCOME:
				p.act = Act.AWAY
				p.gone = p.role == "visitor"
				p.leave = 0.0


func _arrivals() -> void:
	for p in people:
		if p.role != "staff":
			continue
		if p.act == Act.AWAY and clock >= p.arrive and clock < p.arrive + 3600.0 and clock < p.leave:
			_enter(p)
			_go(p, p.home, "work")
		elif p.act == Act.STAYING and clock >= p.leave:
			if not _go(p, exits[p.entry].outside, "leave"):
				p.act = Act.AWAY
	if open_now():
		var rate := float(occupancy.get("visitors_per_hour", 4.0)) / 3600.0
		if rng.randf() < rate * STEP:
			var v := _new_person("visitor")
			_enter(v)
			if not _go(v, _visit_spot(v), "visit"):
				v.gone = true


## Comes in at the person's entrance (from just outside it).
func _enter(p: Dictionary) -> void:
	_place(p, NavigationServer3D.map_get_closest_point(nav_map, exits[p.entry].outside))


## What a person does when they reach where they were going, or their stay runs out.
func _next(p: Dictionary) -> void:
	match p.then:
		"work", "back":
			p.act = Act.STAYING
			p.sitting = p.home_seat
			p.yaw = p.home_yaw
			p.timer = rng.randf_range(600.0, 3000.0)
		"trip":
			p.act = Act.STAYING
			p.timer = rng.randf_range(60.0, 480.0)
		"visit":
			p.act = Act.STAYING
			p.sitting = p.seat != null
			if p.seat != null:
				p.yaw = p.home_yaw
			p.timer = rng.randf_range(300.0, float(occupancy.get("visit_minutes", 25.0)) * 120.0)
		"leave":
			p.act = Act.AWAY
			if p.seat != null:
				p.seat.taken = false
				p.seat = null
			if p.role == "visitor":
				p.gone = true
		"take_ext":
			_take_extinguisher(p)
		"spray":
			p.spraying = true
			p.act = Act.STAYING
		"return_ext":
			_return_extinguisher(p)
		"pull":
			var pull: Device = p.task_dev
			if is_instance_valid(pull) and not pull.latched and alarm_time < 0.0:
				pull.interact(null)
				news.append("A member of %s pulled the fire alarm" % ("staff" if p.role == "staff" else "the public"))
			p.task = ""
			_evacuate(p)
		"exit":
			if not _go(p, assembly + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-3, 3)), "assemble", Act.LEAVING_ALARM):
				if not _go(p, assembly, "assemble", Act.LEAVING_ALARM):
					p.door_wait = 2.0     # no way out: look again, but not four times a second
		"assemble":
			p.act = Act.OUT
			p.out_at = sim.time
			last_out_time = sim.time


func _stay(p: Dictionary) -> void:
	p.timer -= STEP
	if p.timer > 0.0:
		return
	if p.role == "visitor":
		if p.seat != null:
			p.seat.taken = false
			p.seat = null
		if not _go(p, exits[p.entry].outside, "leave"):
			p.gone = true      # shut in where no way leads out: rather gone than stuck for good
		return
	if p.then == "trip":
		_go(p, p.home, "back")
		return
	# A trip: the break room, the restroom or someone else's room.
	var choices := room_named(["break", "kitchen", "restroom", "toilet", "copy", "office", "conference", "lobby"])
	choices.erase(p.room)
	if choices.is_empty():
		p.timer = 1800.0
		return
	var to := spot_in(choices[rng.randi() % choices.size()])
	if not _go(p, to, "trip"):
		p.timer = 600.0


func _move_step(p: Dictionary) -> void:
	p.moving = false
	if p.act == Act.STAYING:
		_stay(p)
		return
	if p.act == Act.OUT or p.act == Act.AWAY:
		return
	if p.door_wait > 0.0:
		p.door_wait -= STEP
		return
	var speed: float = (HURRY if p.act == Act.LEAVING_ALARM else WALK) * p.speed * p.look.height
	if p.act == Act.LEAVING_ALARM:
		var ri := _room_of(p)
		if ri >= 0 and sim.rooms[ri].q >= FLAMES:
			speed *= RUN   # running from the fire
	var left := speed * STEP
	while left > 0.0 and p.path_i < p.path.size():
		var to: Vector3 = p.path[p.path_i]
		if _door_in_way(p, to):
			return
		var d: Vector3 = to - p.pos
		var dist := Vector2(d.x, d.z).length()
		if dist > 0.01:
			p.yaw = atan2(d.x, d.z)
		if dist <= left:
			p.pos = to
			p.path_i += 1
			left -= dist
		else:
			p.pos += d * (left / dist)
			left = 0.0
		p.moving = true
	_close_doors_behind(p)
	if p.path_i >= p.path.size():
		_next(p)


## The doorways near each two-metre square of floor, so nobody checks every door in the building.
var _doors_by_square := {}


## A shut door on the next stretch of the path: the person stops and opens it.
func _door_in_way(p: Dictionary, to: Vector3) -> bool:
	var a := Vector2(p.pos.x, p.pos.z)
	if _doors_by_square.is_empty():
		for i in portals.size():
			var at: Vector3 = portals[i].mid
			for x in range(floori((at.x - 0.9) / 2.0), floori((at.x + 0.9) / 2.0) + 1):
				for z in range(floori((at.z - 0.9) / 2.0), floori((at.z + 0.9) / 2.0) + 1):
					_doors_by_square.get_or_add(Vector2i(x, z), []).append(i)
	for i: int in _doors_by_square.get(Vector2i(floori(a.x / 2.0), floori(a.y / 2.0)), []):
		var door: Door = doors[i]
		if door == null:
			continue
		var mid: Vector3 = portals[i].mid
		if absf(mid.y - p.pos.y) > 2.0:
			continue
		var m := Vector2(mid.x, mid.z)
		if a.distance_squared_to(m) > 0.81:
			continue
		if not is_instance_valid(door) or door.is_open:
			continue
		var b := Vector2(to.x, to.z)
		var closest := Geometry2D.get_closest_point_to_segment(m, a, b)
		if closest.distance_to(m) < 0.5:
			door.open_for(p.pos)
			p.door_wait = DOOR_PAUSE
			# Staff going about their day shut doors behind them; people leaving in a hurry
			# mostly do not. A closer does it for everyone.
			if rng.randf() < (0.2 if p.act == Act.LEAVING_ALARM else 0.6) or door.closer:
				p.close_behind.append(i)
			return true
	return false


func _close_doors_behind(p: Dictionary) -> void:
	for k in range(p.close_behind.size() - 1, -1, -1):
		var i: int = p.close_behind[k]
		var mid: Vector3 = portals[i].mid
		if Vector2(p.pos.x, p.pos.z).distance_to(Vector2(mid.x, mid.z)) > 1.4:
			p.close_behind.remove_at(k)
			var door: Door = doors[i]
			if door and is_instance_valid(door) and door.is_open and not _anyone_near(mid, 1.2):
				if door.closer:
					door.let_close()
				else:
					door.toggle()


func _anyone_near(at: Vector3, r: float) -> bool:
	for q in people:
		if q.act in [Act.GOING, Act.STAYING, Act.LEAVING_ALARM] and absf(q.pos.y - at.y) < 2.0 \
				and Vector2(q.pos.x, q.pos.z).distance_to(Vector2(at.x, at.z)) < r:
			return true
	return false


# ---------------------------------------------------------------- the alarm

## Which rooms hear horns clearly (in the room or the next one through any doorway) and which
## have a strobe flashing; and whether anything sounds at all.
var _sounders := []   # the devices people can hear or see


func _read_signals() -> void:
	_signals.clear()
	_any_audible = false
	_heard.clear()
	var loud := {}
	var spread := []
	for d in _sounders:
		if not is_instance_valid(d) or (d.system != null and not d.system.in_alarm):
			continue   # its panel is quiet
		var ri := sim.room_at(d.global_position - d.global_transform.basis.z * 0.2)
		if ri < 0:
			continue
		var sounding := false
		if d.kind() == "residential":
			sounding = d._audio != null and d._audio.playing
		elif d.system:
			sounding = d.system.audible_for(d)
			if Catalogue.has_strobe(d.device_id) and d.system.strobes_active(d) and not test_no_strobes:
				_room(ri).strobe = true
		if sounding:
			_any_audible = true
			loud[ri] = true
			if not _heard.has(ri) and not (d.system and d.system.zone_option(d.zone_label(), "every_alarm")):
				_heard[ri] = true
				spread.append(ri)
	# Doorways join rooms on one storey only; stairwell levels are separate rooms, so the sound
	# does not carry from floor to floor.
	if _next_rooms.is_empty():
		for p in portals:
			if p.a >= 0 and p.b >= 0:
				_next_rooms.get_or_add(p.a, []).append(p.b)
				_next_rooms.get_or_add(p.b, []).append(p.a)
	while not spread.is_empty():
		var ri: int = spread.pop_back()
		for other: int in _next_rooms.get(ri, []):
			if not _heard.has(other):
				_heard[other] = true
				spread.append(other)
	for ri in loud.keys():
		_heard[ri] = true
	for ri in loud.keys():
		_room(ri).clear = true
		for p in portals:
			if p.a == ri and p.b >= 0:
				_room(p.b).clear = true
			elif p.b == ri and p.a >= 0:
				_room(p.a).clear = true


func _room(ri: int) -> Dictionary:
	if not _signals.has(ri):
		_signals[ri] = {"clear": false, "strobe": false}
	return _signals[ri]


func _alarm(p: Dictionary, fd_on_site: bool) -> void:
	if p.act == Act.LEAVING_ALARM:
		return
	var ri := _room_of(p)
	var sig: Dictionary = _signals.get(ri, {"clear": false, "strobe": false})
	# Smoke, flames or firefighters in the building: no more finishing up.
	var urgent: bool = fd_on_site or _smoke_seen(ri, p)
	var social: bool = not p.cued and _others_leaving(p, ri)
	if not p.noticed:
		var delay := -1.0
		if urgent:
			delay = rng.randf_range(5.0, 30.0)
		elif (_heard.has(ri) and not p.ignores_horns) or sig.strobe or social:
			# Those who ignore horns go once a strobe in the room or others leaving tells them.
			delay = rng.randf_range(REACT_MIN, REACT_MAX) * (1.0 if sig.clear else MUFFLED) * (1.0 if sig.strobe else NO_STROBE)
			if social:
				delay *= SOCIAL
				p.cued = true
		if delay >= 0.0:
			p.noticed = true
			p.react_at = sim.time + delay
		return
	if urgent and p.react_at > sim.time + 30.0:
		p.react_at = sim.time + rng.randf_range(5.0, 30.0)
	elif social and not p.cued:
		p.cued = true
		p.react_at = sim.time + (p.react_at - sim.time) * SOCIAL
	if sim.time >= p.react_at:
		_evacuate(p)


# ---------------------------------------------------------------- seeing a fire

## Flames in the room and no alarm yet: staff may tackle a small fire with the nearest
## extinguisher (about half pick the right kind for what is burning); otherwise the person pulls
## the nearest pull station, or calls 911 if there is none within reach. Once someone is on it,
## others just leave.
func _see_fire(p: Dictionary) -> void:
	var ri := _room_of(p)
	if ri < 0 or sim.rooms[ri].q < 5.0:
		return
	var fire := sim.fire_point(ri)
	if fire.is_empty():
		return
	p.fire_at = fire.pos
	if people.any(func(q): return q != p and q.task != ""):
		p.noticed = true
		p.react_at = sim.time + rng.randf_range(5.0, 20.0)
		return
	var fight: bool = p.role == "staff" and sim.rooms[ri].q < 120.0 and rng.randf() < 0.6
	if test_choice != "":
		fight = test_choice.begins_with("fight")
	if fight:
		var mount := _pick_extinguisher(p, fire.cls)
		if mount:
			p.task = "fight"
			p.task_dev = mount
			if _go(p, _front_of(mount), "take_ext"):
				return
			p.task = ""
	var pull := _nearest(p, pulls.filter(func(d): return is_instance_valid(d) and not d.latched), 40.0)
	if pull:
		p.task = "pull"
		p.task_dev = pull
		if _go(p, _front_of(pull), "pull", Act.LEAVING_ALARM):
			return
	p.task = "call"
	p.act = Act.STAYING
	p.timer = rng.randf_range(40.0, 90.0)
	p.sitting = false


func _calling(p: Dictionary) -> void:
	p.timer -= STEP
	if p.timer > 0.0:
		return
	called_911 = true
	news.append("Someone called 911: the fire department is on its way")
	p.task = ""
	_evacuate(p)


func _front_of(d: Device) -> Vector3:
	var face: Vector3 = -d.global_transform.basis.z
	var at := d.global_position + face * 0.6
	at.y -= 1.0
	return NavigationServer3D.map_get_closest_point(nav_map, at)


func _nearest(p: Dictionary, devs: Array, within: float) -> Device:
	var best: Device = null
	var best_len := within
	for d in devs:
		var pts := path(p.pos, _front_of(d))
		if pts.size() < 2:
			continue
		var l := path_length(pts)
		if l < best_len:
			best_len = l
			best = d
	return best


func _pick_extinguisher(p: Dictionary, cls: String) -> Device:
	# A part-used one looks the same on its bracket: only an empty one gets passed over.
	var charged := mounts.filter(func(m): return is_instance_valid(m) and m.ext_present and m.ext_charge > 0.0)
	var trained := rng.randf() < 0.5
	if test_choice != "":
		trained = test_choice == "fight_right"
	if trained:
		# Knows their extinguishers: only one that works on this fire.
		charged = charged.filter(func(m):
			var e: float = FireSim.AGENT_EFFECT[Hands.EXTINGUISHERS[Hands.mount_contents(m)].agent][cls]
			return e >= 0.8)
	return _nearest(p, charged, 30.0)


func _take_extinguisher(p: Dictionary) -> void:
	var m: Device = p.task_dev
	if not is_instance_valid(m) or not m.ext_present:
		p.task = ""
		_evacuate(p)
		return
	m.ext_present = false
	m.show_contents(false)
	p.ext = Hands.mount_contents(m)
	p.ext_charge = m.ext_charge
	p.ext_mount = m
	var spec: Dictionary = Hands.EXTINGUISHERS[p.ext]
	var away: Vector3 = p.pos - p.fire_at
	away.y = 0.0
	var stand: Vector3 = p.fire_at + away.normalized() * minf(spec.range * 0.5, 2.0)
	stand.y = p.pos.y
	if not _go(p, NavigationServer3D.map_get_closest_point(nav_map, stand), "spray"):
		p.spraying = true
		p.act = Act.STAYING


## A step of squeezing at the base of the fire, until it is out, the extinguisher is empty, or
## it goes wrong: water on live equipment overcomes them, water on burning oil makes it flare
## and they run.
func _spray(p: Dictionary) -> void:
	var spec: Dictionary = Hands.EXTINGUISHERS[p.ext]
	var d: Vector3 = p.fire_at - p.pos
	p.yaw = atan2(d.x, d.z)
	p.ext_charge = maxf(0.0, p.ext_charge - STEP / spec.seconds)
	var r: Dictionary = sim.apply_agent(p.fire_at, spec.radius, spec.agent, STEP, spec.lps)
	if r.cells > 0:
		last_staff_spray = sim.time
	var ri := _room_of(p)
	match r.effect:
		"shock":
			p.spraying = false
			p.dose = 1.0
			p.act = Act.OVERCOME
			news.append("A member of staff was hurt putting water on live electrical equipment")
			return
		"flare":
			p.spraying = false
			news.append("The burning oil flared up when a member of staff put water on it")
			_drop_extinguisher(p)
			p.task = ""
			p.noticed = true
			_evacuate(p)
			return
	var fire := sim.fire_point(ri) if ri >= 0 else {}
	if p.ext_charge <= 0.0 or fire.is_empty():
		p.spraying = false
		if fire.is_empty():
			news.append("A member of staff put the fire out with an extinguisher")
		if not _go(p, _front_of(p.ext_mount), "return_ext"):
			_return_extinguisher(p)
		return
	p.fire_at = fire.pos


func _return_extinguisher(p: Dictionary) -> void:
	_drop_extinguisher(p)
	p.task = ""
	if sim.burning() and alarm_time < 0.0:
		# It is still burning: raise the alarm on the way out.
		var pull := _nearest(p, pulls.filter(func(d): return is_instance_valid(d) and not d.latched), 40.0)
		if pull:
			p.task = "pull"
			p.task_dev = pull
			if _go(p, _front_of(pull), "pull", Act.LEAVING_ALARM):
				return
			p.task = ""
		_evacuate(p)
		return
	if p.role == "staff":
		_go(p, p.home, "work")


## Back on its bracket, used: the technician has to have it recharged.
func _drop_extinguisher(p: Dictionary) -> void:
	var m: Device = p.ext_mount
	if p.ext != "" and is_instance_valid(m):
		m.ext_present = true
		m.ext_charge = p.ext_charge
		m.ext_pin_in = false
		m.show_contents(true)
	p.ext = ""
	p.ext_mount = null


func _smoke_seen(ri: int, p: Dictionary) -> bool:
	if ri < 0:
		return false
	var r: Dictionary = sim.rooms[ri]
	return r.q > 1.0 or (sim.depth(r) > 0.3 and sim.density(r) > FireSim.SMOKE_ALARM_DENSITY)


func _others_leaving(p: Dictionary, ri: int) -> bool:
	for q in _leaving.get(ri, []):
		if q != p and q.pos.distance_to(p.pos) < 8.0:
			return true
	return false


var _ways := {}   # room: {"from": a point in it, "exits": [[metres walked, exit], ...] nearest first}


func _ways_out(ri: int, at: Vector3) -> Dictionary:
	if _ways.has(ri) and ri >= 0:
		return _ways[ri]
	var list := []
	for i in exits.size():
		_way_to(i, at, list)
	return _keep_ways(ri, at, list)


func _way_to(i: int, at: Vector3, list: Array) -> void:
	var pts := path(at, exits[i].outside)
	if pts.size() >= 2:
		list.append([path_length(pts), i])


func _keep_ways(ri: int, at: Vector3, list: Array) -> Dictionary:
	list.sort_custom(func(m: Array, n: Array) -> bool: return m[0] < n[0])
	_ways[ri] = {"from": at, "exits": list}
	return _ways[ri]


## Picks the nearest exit the person knows, avoiding smoke-logged rooms where it can.
func _evacuate(p: Dictionary) -> void:
	if p.seat != null:
		p.seat.taken = false
		p.seat = null
	var best := -1
	var best_cost := INF
	# Visitors know the door they came in by, and exits with a sign over them once they can see an
	# exit sign from where they are (in their room or the next).
	var here_ri := _room_of(p)
	var sees_sign := sign_rooms.has(here_ri)
	for pt in portals:
		if (pt.a == here_ri and sign_rooms.has(pt.b)) or (pt.b == here_ri and sign_rooms.has(pt.a)):
			sees_sign = true
	# Nearest first, as walked from the middle of the room: once the next door is further off than
	# the best way found (allowing for where in the room the person stands), the rest are too.
	var ways: Dictionary = _ways_out(here_ri, p.pos)
	var slack: float = p.pos.distance_to(ways.from) * 1.5
	var tried := 0
	var best_clear := false   # no smoke or flames on the best way so far
	for way: Array in ways.exits:
		if way[0] - slack >= best_cost or (tried >= 3 and best_clear):
			break
		var i: int = way[1]
		var e: Dictionary = exits[i]
		if p.role == "visitor" and i != p.entry and not (e.sign and sees_sign):
			continue
		var pts := path(p.pos, e.outside)
		if pts.size() < 2:
			continue
		tried += 1
		var cost := path_length(pts)
		var length := cost
		for k in range(0, pts.size(), 1):
			var ri := sim.room_at(pts[k] + Vector3.UP * 0.5)
			if ri >= 0 and sim.smoke_at(ri, pts[k] + Vector3.UP * 1.6) > DENSE_SMOKE * 0.5:
				cost += 40.0
			if ri >= 0 and ri != here_ri and sim.rooms[ri].q >= FLAMES:
				cost += 60.0
		if cost < best_cost:
			best_cost = cost
			best = i
			best_clear = cost == length
	if best < 0:
		best = p.entry
	var here := _room_of(p)
	if dark.has(here) and rng.randf() < DARK_MISROUTE:
		# In the dark they cannot see the signs: the door they came in by, or any they know.
		var known := range(exits.size()).filter(func(i): return p.role == "staff" or i == p.entry or exits[i].sign)
		best = p.entry if p.role == "visitor" else known[rng.randi() % known.size()]
	if not _go(p, exits[best].outside, "exit", Act.LEAVING_ALARM):
		# No way to that door from here: head for the assembly point however the floor plan allows.
		p.act = Act.LEAVING_ALARM
		p.path = PackedVector3Array()
		p.then = "exit"


# ---------------------------------------------------------------- smoke and heat

## The room somebody is in, looked up again only once they have moved.
func _room_of(p: Dictionary) -> int:
	if p.get("here_for", Vector3.INF) != p.pos:
		p.here_for = p.pos
		p.here = sim.room_at(p.pos + Vector3.UP * 0.5)
	return p.here


func _smoke(p: Dictionary) -> void:
	var ri := _room_of(p)
	if ri < 0:
		p.speed = 1.0
		return
	var r: Dictionary = sim.rooms[ri]
	if r.smoke_v <= 0.0 and r.energy <= 0.0 and r.q <= 0.0:
		p.speed = DARK_SPEED if dark.has(ri) else 1.0
		p.dose = maxf(0.0, p.dose - STEP / 600.0)
		return
	var head: Vector3 = p.pos + Vector3.UP * (1.2 if p.sitting else HEAD * p.look.height)
	var dens := sim.smoke_at(ri, head)
	var temp := sim.temp_at(ri, head)
	p.speed = clampf(1.0 - dens / DENSE_SMOKE * 0.65, 0.35, 1.0)
	if dark.has(ri):
		p.speed *= DARK_SPEED
	var rate := dens / DOSE_DENSITY / 60.0
	if temp > HOT_GAS:
		rate += (temp - HOT_GAS) / 120.0 / 60.0
	p.dose = p.dose + rate * STEP if rate > 0.0 else maxf(0.0, p.dose - STEP / 600.0)
	if p.dose >= 1.0:
		p.act = Act.OVERCOME
		p.sitting = false
		p.moving = false
		p.path = PackedVector3Array()
	elif dens > FireSim.SMOKE_ALARM_DENSITY * 2.0 and not p.noticed:
		# Smoke at head height is a cue on its own, alarm or none.
		p.noticed = true
		p.react_at = sim.time + rng.randf_range(5.0, 20.0)


# ---------------------------------------------------------------- counts

## Seconds everyone took to get out after the alarm: the evacuation under way if it is complete,
## else the last finished one; -1 none yet, -2 not everyone got out unaided.
func evacuation_seconds() -> float:
	if alarm_time >= 0.0 and has_people():
		var c := counts()
		if c.inside == 0 and c.overcome == 0 and c.rescued == 0 and last_out_time >= alarm_time:
			return last_out_time - alarm_time
	return last_evac


func counts() -> Dictionary:
	var c := {"inside": 0, "out": 0, "overcome": 0, "rescued": 0, "total": 0}
	for p in people:
		match p.act:
			Act.OUT:
				c.out += 1
			Act.OVERCOME:
				c.overcome += 1
			Act.RESCUED:
				c.rescued += 1
			Act.GOING, Act.STAYING, Act.LEAVING_ALARM:
				if _room_of(p) >= 0:
					c.inside += 1
				else:
					c.out += 1
	c.total = c.inside + c.out + c.overcome + c.rescued
	return c


func clock_text() -> String:
	var m := int(clock / 60.0)
	return "%02d:%02d" % [m / 60, m % 60]
