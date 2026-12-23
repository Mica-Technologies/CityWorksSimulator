class_name FireSim
extends RefCounted
## The fire, smoke, heat and water model: plain data stepped at a fixed rate with its own seeded
## random numbers, so the same seed and inputs always give the same fire. No scene nodes and no
## clock reads; `FireWorld` feeds it door states and device positions and turns its results into
## flames, smoke, alarms and sprays.
##
## Each room has a 1 m grid of fuel cells and a hot smoke layer under its ceiling:
## - A burning cell grows as a t-squared fire up to a peak heat release per square metre, spreads
##   to its neighbours, and dies down as its fuel runs out.
## - The plume fills the layer (NFPA 92 axisymmetric plume entrainment) with smoke and heat; the
##   layer loses heat to the walls and ceiling. 500 C in the layer is flashover: the whole room
##   burns, and fire spreads through open doorways.
## - Near the fire the ceiling gas is hotter than the layer (Alpert's ceiling-jet correlation).
## - Smoke and heat flow through doorways once the layer is deeper than the door's top; closed
##   doors leak a little and burn through after a while.
## - Sprinkler links heat up with a lag (their response time) and fuse at 68 C; a flowing head
##   wets and suppresses the cells under it, cools the layer, and puts 57 L/min on the floor.
## - Water spreads between rooms through doorways and runs out of exterior doors.

const STEP := 0.25
const T_AMB := 20.0
const CELL := 1.0
## Fast t-squared growth (NFPA 72 / 92): 1055 kW after 150 s.
const ALPHA := 0.0469
const Q_PEAK_CELL := 250.0          # kW per square metre of burning furnishings
const FUEL_CELL := 200000.0         # kJ per square metre
## How much there is to burn, by what the room is used for: a share of an office's (1.0). The first
## entry with a word in the room's name counts; a map's room can give its own "fuel" instead. A
## sparsely furnished room burns less fiercely and spreads slower; a packed one burns for longer.
const FUEL_BY_USE := [
	[["stair", "riser"], 0.15],
	[["restroom", "bathroom", "toilet", "shower"], 0.25],
	[["corridor", "hall", "vestibule", "foyer", "entry", "gallery", "gym"], 0.3],
	[["electric", "mechanical", "lobby", "cafeteria"], 0.6],
	[["classroom"], 0.8],
	[["warehouse"], 2.5],
	[["storage", "stock", "closet", "laundry", "mail", "sales"], 1.7],
]
const SPREAD_TIME := 35.0           # mean seconds for a fully burning cell to light a neighbour
const H_LOSS := 0.012               # kW/m2K, layer heat loss to the room's surfaces
const FLASHOVER_T := 500.0
const DOOR_BURN_THROUGH := 900.0    # seconds of a hot layer against a closed door
const DOOR_LEAK := 0.02             # a closed door passes this much of an open one's flow
const SOOT_YIELD := 0.0006          # smoke "density units" per kJ
const SMOKE_ALARM_DENSITY := 0.012
const SPRINKLER_FUSE_T := 68.0      # 155 F, the ordinary temperature rating
const SPRINKLER_TAU := 35.0         # seconds: a quick-response link in a ceiling jet
const SPRINKLER_RADIUS := 2.3       # m: cells a head wets
const SPRINKLER_LPS := 0.95         # 57 L/min, a K5.6 head at about 7 psi
const HEAT_FIXED_T := 57.0          # 135 F fixed-temperature heat detector
const HEAT_ROR := 8.3               # C per minute, rate-of-rise
const HEAT_TAU := 20.0
const WATER_FLOW := 2.0             # L/s per metre of doorway per mm of level difference
const MOP_LPS := 0.3                # a mop and bucket, about 18 L a minute
const FIRE_COST_M2 := 1500.0
const BEAM_MAX := 100.0             # m: the longest beam a projected-beam detector covers

## Extinguishing agents against the fire classes (A ordinary, B oil and fuel, C live electrical, K cooking
## grease). A number is how well the agent knocks the fire down; FLARE is water on burning oil or
## grease (it boils under the oil and throws it out), SHOCK is a water stream on live wiring.
const FLARE := -1.0
const SHOCK := -2.0
const AGENT_EFFECT := {
	"abc": {"A": 1.0, "B": 1.0, "C": 1.0, "K": 0.5},
	"co2": {"A": 0.3, "B": 0.8, "C": 1.0, "K": 0.35},
	"water": {"A": 1.0, "B": FLARE, "C": SHOCK, "K": FLARE},
	"wetchem": {"A": 0.8, "B": 0.5, "C": SHOCK, "K": 1.0},
	"hose": {"A": 1.0, "B": FLARE, "C": SHOCK, "K": FLARE},
}
## Agents that smother or break the flame without cooling the fuel: what they put out on these
## classes can light again a little later unless water cools it.
const AGENT_REFLASH := {"abc": ["K"], "co2": ["A", "B", "K"]}
## Agents that cool (and wet) what they reach.
const AGENT_COOLS := ["water", "wetchem", "hose"]
## About how much fire (kW at full growth) the stream can hold down at once, and how fast it
## knocks down what it can hold.
const AGENT_CAPACITY := {"abc": 250.0, "co2": 120.0, "water": 200.0, "wetchem": 220.0, "hose": 3000.0}
const AGENT_KNOCK := 2.0
const WATER_COST := 0.002           # $ per mm per m2 per second

var rng := RandomNumberGenerator.new()
var time := 0.0
var rooms: Array = []
var portals: Array = []
var sprinklers: Array = []
var sensors: Array = []
## All sprinkler valves open: fused heads flow.
var water_on := true
## A pumper on the fire department connection: more pressure at the open heads.
var pumped := false
var water_damage := 0.0
## Seconds of fans and open doors left (the fire department ventilating): smoke clears fast.
var vent_time := 0.0
## Things that happened in the last step, for the scene to act on: {"type", ...}.
var events: Array = []


func _init(seed_value := 1) -> void:
	rng.seed = seed_value


# ---------------------------------------------------------------- building the model

## The fuel load of a room by its name (see FUEL_BY_USE).
static func fuel_by_use(room_name: String) -> float:
	var n := room_name.to_lower()
	for e in FUEL_BY_USE:
		if e[0].any(func(w): return n.contains(w)):
			return e[1]
	return 1.0


## Rooms from `MapBuilder.rooms()`.
func add_rooms(defs: Array) -> void:
	for def in defs:
		var r: Array = def.rect
		var w: float = r[2] - r[0]
		var d: float = r[3] - r[1]
		var nx := maxi(1, int(round(w / CELL)))
		var nz := maxi(1, int(round(d / CELL)))
		var amount: float = maxf(0.05, float(def.get("fuel", fuel_by_use(def.name))))
		var room := {
			"peak": Q_PEAK_CELL * minf(amount, 1.0), "spread": SPREAD_TIME / minf(amount, 1.0),
			"name": def.name, "rect": r, "floor_y": float(def.floor_y), "ceil_y": float(def.ceil_y),
			"area": w * d, "height": float(def.ceil_y) - float(def.floor_y), "perimeter": 2.0 * (w + d),
			"nx": nx, "nz": nz, "cw": w / nx, "cd": d / nz, "cells": [],
			"smoke_v": 0.0, "soot": 0.0, "energy": 0.0, "water_mm": 0.0, "flashover": false,
			"q": 0.0, "centroid": Vector2.ZERO, "base_y": float(def.floor_y) + 0.3,
		}
		for j in nz:
			for i in nx:
				room.cells.append({
					"x": r[0] + (i + 0.5) * room.cw, "z": r[1] + (j + 0.5) * room.cd,
					"area": room.cw * room.cd, "fuel": FUEL_CELL * amount * room.cw * room.cd,
					"fuel0": FUEL_CELL * amount * room.cw * room.cd, "burning": false, "t": 0.0, "q": 0.0,
					"damp": 1.0, "wet": 0.0, "base_y": float(def.floor_y) + 0.3, "alpha": ALPHA,
					"cls": "A", "reflash": 0.0, "flare": 0.0, "sprayed": 0.0,
				})
		_asleep[rooms.size()] = true
		rooms.append(room)
	_index_rooms()


## A 2 m grid over the plan, each cell listing the rooms (on any floor) that cover it, so
## room_at checks a handful of rooms instead of all of them.
const GRID := 2.0
var _grid := {}


func _index_rooms() -> void:
	_grid.clear()
	for i in rooms.size():
		var rect: Array = rooms[i].rect
		for gx in range(int(floor(rect[0] / GRID)), int(floor(rect[2] / GRID)) + 1):
			for gz in range(int(floor(rect[1] / GRID)), int(floor(rect[3] / GRID)) + 1):
				var key := Vector2i(gx, gz)
				if not _grid.has(key):
					_grid[key] = []
				_grid[key].append(i)


## Doorways from `MapBuilder.portals`; their open state is set each step with `set_open`.
## A vertical portal is a stairwell open to the flight below: smoke and fire go up it from `a`
## (the lower room) to `b`, never down, and water stays where it is.
func add_portal(a: int, b: int, mid: Vector3, width: float, top: float, has_door: bool, vertical := false) -> void:
	portals.append({"a": a, "b": b, "mid": mid, "width": width, "top": top, "door": has_door,
		"open": not has_door, "burnt": false, "burn": 0.0, "vertical": vertical})


func add_sprinkler(pos: Vector3, room: int, fused := false) -> int:
	heads_idle = false
	sprinklers.append({"pos": pos, "room": room, "link_t": T_AMB, "fused": fused, "flowing": false})
	return sprinklers.size() - 1


## A detecting device: `type` is a `Catalogue.sensing` value; `dir` is the way a beam
## detector faces (its beam crosses the room that way to the reflector).
func add_sensor(pos: Vector3, room: int, type: String, dir := Vector3.ZERO) -> int:
	sensors.append({"pos": pos, "room": room, "type": type, "hold": 0.0, "active": false,
		"t": T_AMB, "history": [], "history_t": 0.0, "co": 0.0, "dir": dir})
	return sensors.size() - 1


func clear_devices() -> void:
	heads_idle = false
	sprinklers.clear()
	sensors.clear()


## Ranks a room for a point where floors overlap: the highest floor not above the point first.
static func _floor_rank(floor_y: float, y: float) -> float:
	return floor_y if floor_y <= y + 0.1 else floor_y - 1000.0


func room_at(pos: Vector3) -> int:
	# Where floors overlap (just above a floor, or in a stairwell open to the floor above), the
	# highest room whose floor is not above the point wins.
	var best := -1
	for i in _grid.get(Vector2i(int(floor(pos.x / GRID)), int(floor(pos.z / GRID))), []):
		var r: Dictionary = rooms[i]
		if pos.y < r.floor_y - 0.2 or pos.y > r.ceil_y + 0.5:
			continue
		var rect: Array = r.rect
		if pos.x >= rect[0] and pos.x <= rect[2] and pos.z >= rect[1] and pos.z <= rect[3]:
			if best < 0 or _floor_rank(r.floor_y, pos.y) > _floor_rank(rooms[best].floor_y, pos.y):
				best = i
	return best


func cell_at(room: int, pos: Vector3) -> int:
	var r: Dictionary = rooms[room]
	var i := clampi(int((pos.x - r.rect[0]) / r.cw), 0, r.nx - 1)
	var j := clampi(int((pos.z - r.rect[1]) / r.cd), 0, r.nz - 1)
	return j * r.nx + i


# ---------------------------------------------------------------- fire control

## Starts a fire at a point (a microwave on a counter, a waste bin) of class `cls` (A
## ordinary, C live electrical, K cooking grease). Returns false if there is nothing there to burn.
func ignite(pos: Vector3, slow_start := true, cls := "A") -> bool:
	var ri := room_at(pos)
	if ri < 0:
		return false
	var c: Dictionary = rooms[ri].cells[cell_at(ri, pos)]
	if c.burning or c.fuel <= 0.0:
		return false
	_asleep.erase(ri)
	touched[ri] = true
	c.burning = true
	c.t = 0.0
	c.damp = 1.0
	c.wet = 0.0
	c.cls = cls
	c.reflash = 0.0
	c.flare = 0.0
	c.base_y = clampf(pos.y, rooms[ri].floor_y + 0.3, rooms[ri].ceil_y - 0.5)
	# Most fires start small: a medium t-squared growth until the cell is well alight.
	c.alpha = 0.01172 if slow_start else ALPHA
	events.append({"type": "ignited", "room": ri, "pos": pos, "cls": cls})
	return true


func extinguish_all() -> void:
	# Hose streams cool the hot gas as they put the fire out.
	for r in rooms:
		for c in r.cells:
			c.burning = false
			c.q = 0.0
			c.reflash = 0.0
			c.flare = 0.0
		r.q = 0.0
		r.flashover = false
		r.energy *= 0.2


## Back to a building that never burnt: fire, smoke, heat, water and burnt fuel gone, doors
## whole, sprinkler heads new.
func clear() -> void:
	extinguish_all()
	vent_time = 0.0
	for r in rooms:
		r.smoke_v = 0.0
		r.soot = 0.0
		r.energy = 0.0
		r.water_mm = 0.0
		for c in r.cells:
			c.wet = 0.0
			c.damp = 1.0
			c.fuel = c.fuel0
			c.cls = "A"
			c.sprayed = 0.0
	for p in portals:
		p.burnt = false
		p.burn = 0.0
	for s in sprinklers:
		s.link_t = T_AMB
		s.fused = false
		s.flowing = false
	for s in sensors:
		s.hold = 0.0
		s.active = false
		s.t = T_AMB
		s.history.clear()
		s.co = 0.0
	touched.clear()
	heads_idle = false
	water_damage = 0.0
	pumped = false


## The base of the biggest fire in a room, with its class: {"pos", "cls"}, or {} if none burns.
func fire_point(ri: int) -> Dictionary:
	var best := {}
	var top := 0.0
	for c in rooms[ri].cells:
		if c.burning and c.q >= top:
			top = c.q
			best = {"pos": Vector3(c.x, c.base_y, c.z), "cls": c.cls}
	return best


func burning() -> bool:
	for ri in rooms.size():
		if _asleep.has(ri):
			continue
		var r: Dictionary = rooms[ri]
		if r.q > 0.0:
			return true
		for c in r.cells:
			if c.burning:
				return true
	return false


func total_q() -> float:
	var q := 0.0
	for r in rooms:
		q += r.q
	return q


func fire_damage() -> float:
	var d := 0.0
	for ri: int in touched:
		for c in rooms[ri].cells:
			d += (1.0 - c.fuel / c.fuel0) * c.area * FIRE_COST_M2
	return d


# ---------------------------------------------------------------- reading the model

func depth(r: Dictionary) -> float:
	return minf(r.smoke_v / r.area, r.height)


func density(r: Dictionary) -> float:
	return r.soot / r.smoke_v if r.smoke_v > 0.5 else 0.0


func layer_temp(r: Dictionary) -> float:
	if r.smoke_v < 0.5:
		return T_AMB
	return minf(T_AMB + r.energy / (r.smoke_v * 1.2), 1100.0)


## Gas temperature at a point: the layer if the point is in it, plus the ceiling jet from the
## room's fire.
func temp_at(room: int, pos: Vector3) -> float:
	if room < 0:
		return T_AMB
	var r: Dictionary = rooms[room]
	var t := layer_temp(r) if pos.y >= r.ceil_y - depth(r) else T_AMB
	if r.q > 1.0:
		var h := maxf(r.ceil_y - r.base_y, 0.5)
		var rad := Vector2(pos.x, pos.z).distance_to(r.centroid)
		var dt: float
		if rad / h <= 0.18:
			dt = 16.9 * pow(r.q, 2.0 / 3.0) / pow(h, 5.0 / 3.0)
		else:
			dt = 5.38 * pow(r.q / rad, 2.0 / 3.0) / h
		# The jet runs along the ceiling: it fades below the ceiling.
		dt *= clampf(1.0 - (r.ceil_y - pos.y) / maxf(0.12 * h, 0.2), 0.0, 1.0)
		t += dt
	return minf(t, 1200.0)


func smoke_at(room: int, pos: Vector3) -> float:
	if room < 0:
		return 0.0
	var r: Dictionary = rooms[room]
	if pos.y >= r.ceil_y - depth(r) - 0.02:
		return density(r)
	return 0.0


func water_at(pos: Vector3) -> float:
	var ri := room_at(pos)
	return rooms[ri].water_mm if ri >= 0 else 0.0


## Mops at a point for `dt` seconds. Returns the water left in that room (mm).
func mop(pos: Vector3, dt: float) -> float:
	var ri := room_at(pos)
	if ri < 0:
		return 0.0
	var r: Dictionary = rooms[ri]
	r.water_mm = maxf(0.0, r.water_mm - MOP_LPS * dt / r.area)
	return r.water_mm


## A number that changes if anything in the fire changes: for the determinism check.
func state_hash() -> int:
	var parts := PackedStringArray()
	for r in rooms:
		parts.append("%.3f|%.3f|%.3f|%.3f" % [r.q, r.smoke_v, r.energy, r.water_mm])
		for c in r.cells:
			if c.burning or c.fuel < c.fuel0:
				parts.append("%.1f,%.1f,%d%s%.1f" % [c.fuel, c.q, int(c.burning), c.cls, c.reflash])
	for s in sprinklers:
		parts.append("%.2f%d" % [s.link_t, int(s.fused)])
	return "#".join(parts).hash()


# ---------------------------------------------------------------- stepping

func advance(seconds: float) -> void:
	var n := int(round(seconds / STEP))
	for i in n:
		step()


## Rooms joined through open doorways to an open (or burnt-through) outside door.
func aired_rooms() -> Array:
	var aired := []
	aired.resize(rooms.size())
	aired.fill(false)
	var todo := []
	for p in portals:
		if (p.open or p.burnt) and (p.a < 0) != (p.b < 0):
			var ri: int = p.a if p.a >= 0 else p.b
			if not aired[ri]:
				aired[ri] = true
				todo.append(ri)
	while not todo.is_empty():
		var ri: int = todo.pop_back()
		for p in portals:
			if not (p.open or p.burnt) or p.a < 0 or p.b < 0:
				continue
			var other: int = p.b if p.a == ri else (p.a if p.b == ri else -1)
			if other >= 0 and not aired[other]:
				aired[other] = true
				todo.append(other)
	return aired


## An extinguisher or hose stream reaching `point` (where the player's aim meets the fire or
## the floor) for `dt` seconds. It works on the burning cells within `radius` of the point, in
## that room. `litres_per_s` of water land on the floor. Returns what happened, for the player:
## `strength` is how the stream compares with an ordinary one of its kind.
## {"cells": cells reached, "effect": "", "ok", "weak", "high", "flare" or "shock"}.
func apply_agent(point: Vector3, radius: float, agent: String, dt: float, litres_per_s := 0.0, strength := 1.0) -> Dictionary:
	var out := {"cells": 0, "effect": ""}
	var ri := room_at(point)
	if ri < 0:
		return out
	_asleep.erase(ri)
	var r: Dictionary = rooms[ri]
	if litres_per_s > 0.0:
		r.water_mm += litres_per_s * dt / r.area
	var reach := []
	var full := 0.0
	for c in r.cells:
		if Vector2(c.x - point.x, c.z - point.z).length() > radius + 0.5 * maxf(r.cw, r.cd):
			continue
		if agent in AGENT_COOLS and c.cls == "A":
			c.wet = maxf(c.wet, 20.0)
		if not c.burning:
			continue
		reach.append(c)
		full += c.q / maxf(c.damp, 0.01)
	out.cells = reach.size()
	if reach.is_empty():
		return out
	# More fire than the stream can hold: it knocks the fire down only that much.
	var share := minf(1.0, AGENT_CAPACITY[agent] * strength / maxf(full, 1.0)) * minf(1.0, strength)
	var effects := {}
	for c in reach:
		var e: float = AGENT_EFFECT[agent][c.cls]
		if e == FLARE:
			c.flare = 3.0
			effects["flare"] = true
			continue
		if e == SHOCK:
			effects["shock"] = true
			continue
		# Aimed well above the burning fuel, most of the agent misses it.
		var aim := 1.0 if point.y <= c.base_y + 0.9 else 0.3
		if aim < 1.0:
			effects["high"] = true
		elif e < 0.5:
			effects["weak"] = true
		else:
			effects["ok"] = true
		c.damp *= exp(-AGENT_KNOCK * e * share * aim * dt)
		c.sprayed = 0.6
		if agent in AGENT_COOLS:
			c.wet = maxf(c.wet, 20.0)
		if c.cls in AGENT_REFLASH.get(agent, []):
			c.reflash = -1.0   # armed: set when the cell goes out
	for k in ["shock", "flare", "high", "weak", "ok"]:
		if effects.has(k):
			out.effect = k
			break
	return out


## Water thrown into the hot layer of a room turns to steam and takes its heat away: `litres_per_s` is what
## really evaporates, at 2,600 kJ to the litre.
func cool(point: Vector3, litres_per_s: float, dt: float) -> void:
	var ri := room_at(point)
	if ri >= 0:
		rooms[ri].energy = maxf(0.0, rooms[ri].energy - litres_per_s * 2600.0 * dt)


func ventilate(seconds: float) -> void:
	vent_time = maxf(vent_time, seconds)


func step() -> void:
	var dt := STEP
	time += dt
	vent_time = maxf(0.0, vent_time - dt)
	_burn(dt)
	_layers(dt)
	_flows(dt)
	_spread_between_rooms(dt)
	_sprinklers(dt)
	_water(dt)
	_sensors(dt)


## The most heat a room's fire can release with the air its openings let in (the
## ventilation limit, about 1500 kW per m^2.5 of opening area times the root of its height).
## Shut doors and the building's cracks still let a little through.
func vent_limit(ri: int) -> float:
	var cap := 60.0
	for p in portals:
		if p.a == ri or p.b == ri:
			var k := 1.0 if (p.open or p.burnt) else DOOR_LEAK
			cap += 1500.0 * p.width * pow(p.top, 1.5) * k
	return cap


## Rooms where nothing burns, is wet or may light again are skipped until something there changes.
var _asleep := {}
## Rooms where something has burned since the last clear: the only ones with burnt fuel in them.
var touched := {}
## Every sprinkler link is cold and whole, so none of them needs a look until a room warms up. Whoever
## changes a head from outside says so by setting this back.
var heads_idle := false


func _burn(dt: float) -> void:
	for ri in rooms.size():
		if _asleep.has(ri):
			continue
		var r: Dictionary = rooms[ri]
		var q := 0.0
		var cx := 0.0
		var cz := 0.0
		var base := 0.0
		var wanted := 0.0
		for c in r.cells:
			if c.wet > 0.0:
				c.wet -= dt
			if c.sprayed > 0.0:
				c.sprayed -= dt
			if not c.burning:
				# Smothered, not cooled: it can light again from the hot fuel.
				if c.reflash > 0.0:
					c.reflash -= dt
					if c.wet > 0.0:
						c.reflash = 0.0
					elif c.reflash <= 0.0:
						c.reflash = 0.0
						if c.fuel > c.fuel0 * 0.05:
							var keep: String = c.cls
							_light(ri, c, ALPHA, 25.0)
							c.cls = keep
							events.append({"type": "reflash", "room": ri})
				continue
			c.t += dt
			var peak: float = r.peak * c.area
			var grow: float = minf(c.alpha * c.t * c.t, peak)
			if grow >= peak * 0.5:
				c.alpha = ALPHA
			# Dying down as the fuel runs out.
			var left: float = c.fuel / c.fuel0
			if left < 0.3:
				grow *= left / 0.3
			# Water on a burning cell knocks it down (sprinkler water works on every class: the
			# heads cool what they reach). Knocked down by an extinguisher and then left, a
			# fire that is still alight builds back up.
			if c.wet > 0.0:
				c.damp *= 1.0 - dt / (14.0 if pumped else 22.0)
			elif c.sprayed <= 0.0 and c.damp < 1.0:
				c.damp = minf(1.0, c.damp + dt / 10.0)
			# Water on burning grease: it flares up and throws burning oil around.
			if c.flare > 0.0:
				c.flare -= dt
				grow *= 3.0
			c.q = grow * c.damp
			wanted += c.q
		# Once the smoke has filled the room down towards the floor, the fire is short of air and
		# every burning cell burns slower (and lasts longer); until then it burns on the room's own air.
		var scale := 1.0
		if wanted > 0.0 and depth(r) >= r.height * 0.75:
			scale = minf(1.0, vent_limit(ri) / wanted)
		for c in r.cells:
			if not c.burning:
				continue
			c.q *= scale
			c.fuel = maxf(0.0, c.fuel - c.q * dt)
			# Out when the fuel is all but gone, or when water has knocked it down.
			if c.fuel <= c.fuel0 * 0.02 or (c.damp < 0.98 and c.q < 3.0):
				c.burning = false
				c.q = 0.0
				if c.reflash < 0.0:
					c.reflash = rng.randf_range(8.0, 25.0)
				continue
			q += c.q
			cx += c.x * c.q
			cz += c.z * c.q
			base += c.base_y * c.q
		r.q = q
		if q > 0.0:
			r.centroid = Vector2(cx / q, cz / q)
			r.base_y = base / q
		elif r.flashover:
			r.flashover = false
		if q <= 0.0 and r.cells.all(func(c): return not c.burning and c.wet <= 0.0 and c.sprayed <= 0.0 and c.reflash == 0.0):
			_asleep[ri] = true
			continue
		# Spread to the neighbouring cells.
		for idx in r.cells.size():
			var c: Dictionary = r.cells[idx]
			var flaring: bool = c.burning and c.flare > 0.0
			if not flaring and (not c.burning or c.q < r.peak * c.area * 0.4):
				continue
			var i: int = idx % r.nx
			var j: int = idx / r.nx
			for nb in [[i - 1, j], [i + 1, j], [i, j - 1], [i, j + 1]]:
				if nb[0] < 0 or nb[1] < 0 or nb[0] >= r.nx or nb[1] >= r.nz:
					continue
				var n: Dictionary = r.cells[nb[1] * r.nx + nb[0]]
				if n.burning or n.fuel <= n.fuel0 * 0.05 or n.wet > 0.0:
					continue
				if rng.randf() < dt / (1.5 if flaring else r.spread):
					_light(ri, n, ALPHA)


## Fire spreading to a cell (from a neighbour, flashover or a reflash) burns what is there:
## ordinary combustibles.
func _light(ri: int, c: Dictionary, alpha: float, t0 := 0.0) -> void:
	_asleep.erase(ri)
	touched[ri] = true
	c.burning = true
	c.t = t0
	c.damp = 1.0
	c.alpha = alpha
	c.cls = "A"
	c.reflash = 0.0
	c.flare = 0.0


func _layers(dt: float) -> void:
	var aired := []      # worked out only when some room has smoke to clear
	for ri in rooms.size():
		var r: Dictionary = rooms[ri]
		if r.q <= 0.0 and r.smoke_v <= 0.0:
			continue
		var vol: float = r.area * r.height
		if r.q > 0.0:
			var qc: float = 0.7 * r.q
			var clear: float = maxf((r.ceil_y - depth(r)) - r.base_y, 0.3)
			# Plume mass flow (kg/s), about a cubic metre of smoky gas per kilogram.
			var m: float = 0.071 * pow(qc, 1.0 / 3.0) * pow(clear, 5.0 / 3.0) + 0.0018 * qc
			r.smoke_v = minf(r.smoke_v + m * dt, vol)
			r.soot += r.q * SOOT_YIELD * dt
			r.energy += qc * dt
		if r.smoke_v > 0.0:
			var t := layer_temp(r)
			var surface: float = r.area + r.perimeter * depth(r)
			r.energy = maxf(0.0, r.energy - H_LOSS * surface * (t - T_AMB) * dt)
			if r.q <= 0.0:
				# With the fire out the layer cools, mixes and clears: faster with an open way
				# outside, fastest with the fire department's fans.
				if aired.is_empty():
					aired = aired_rooms()
				var vent := 6.0 if vent_time > 0.0 else (3.0 if aired[ri] else 1.0)
				# Smoke leaving takes its heat with it.
				r.smoke_v *= 1.0 - 0.003 * vent * dt
				r.energy *= 1.0 - 0.003 * vent * dt
				r.soot *= 1.0 - 0.006 * vent * dt
				if r.smoke_v < 0.02 or r.soot < 0.002 * r.smoke_v:
					r.smoke_v = 0.0
					r.soot = 0.0
					r.energy = 0.0
		# Flashover needs a fire feeding the hot layer, not just the heat left behind.
		if not r.flashover and r.q > 0.0 and layer_temp(r) >= FLASHOVER_T:
			r.flashover = true
			events.append({"type": "flashover", "room": ri})
			for c in r.cells:
				if not c.burning and c.fuel > c.fuel0 * 0.05:
					_light(ri, c, ALPHA, 60.0)


func _flows(dt: float) -> void:
	if not rooms.any(func(r: Dictionary) -> bool: return r.smoke_v > 0.0):
		return
	# Work out every doorway's flow from the state at the start of the step, then apply it.
	var moves := []
	for p in portals:
		var factor := 1.0 if (p.open or p.burnt) else DOOR_LEAK
		for side in [[p.a, p.b], [p.b, p.a]]:
			var from: int = side[0]
			if from < 0 or (p.vertical and from == p.b):
				continue
			var r: Dictionary = rooms[from]
			if r.smoke_v <= 0.0:
				continue
			var bottom: float = r.ceil_y - depth(r)
			var top: float = r.floor_y + p.top
			if bottom >= top:
				continue
			var dh := minf(top - bottom, p.top)
			var flow: float = 0.8 * p.width * pow(dh, 1.5) * factor
			var dv := minf(flow * dt, r.smoke_v * 0.5)
			moves.append([from, side[1], dv / r.smoke_v])
	for mv in moves:
		var a: Dictionary = rooms[mv[0]]
		var f: float = mv[2]
		var dv: float = a.smoke_v * f
		var ds: float = a.soot * f
		var de: float = a.energy * f
		a.smoke_v -= dv
		a.soot -= ds
		a.energy -= de
		if mv[1] >= 0:
			var b: Dictionary = rooms[mv[1]]
			var room_vol: float = b.area * b.height
			var take := minf(dv, room_vol - b.smoke_v)
			var k := take / dv if dv > 0.0 else 0.0
			b.smoke_v += take
			# A full room still gets denser and hotter.
			b.soot += ds
			b.energy += de * maxf(k, 0.5)


func _spread_between_rooms(dt: float) -> void:
	if not rooms.any(func(r: Dictionary) -> bool: return r.energy > 0.0):
		return
	for p in portals:
		if p.a < 0 or p.b < 0:
			continue
		var ra: Dictionary = rooms[p.a]
		var rb: Dictionary = rooms[p.b]
		var hot := maxf(layer_temp(ra), layer_temp(rb))
		if not p.open and not p.burnt:
			if hot > 600.0:
				p.burn += dt
				if p.burn >= DOOR_BURN_THROUGH:
					p.burnt = true
					events.append({"type": "door_burnt", "mid": p.mid})
			continue
		# Flames and hot gas through an open doorway light the far side.
		for pair in [[ra, p.b], [rb, p.a]]:
			var src: Dictionary = pair[0]
			if src.flashover or layer_temp(src) > 400.0:
				if rng.randf() < dt / 30.0:
					var c: Dictionary = rooms[pair[1]].cells[cell_at(pair[1], p.mid)]
					if not c.burning and c.wet <= 0.0 and c.fuel > c.fuel0 * 0.05:
						_light(pair[1], c, ALPHA)


func _sprinklers(dt: float) -> void:
	if heads_idle and not rooms.any(func(r: Dictionary) -> bool: return r.q > 0.0 or r.energy > 0.0):
		return
	heads_idle = true
	for si in sprinklers.size():
		var s: Dictionary = sprinklers[si]
		if not s.fused and s.room >= 0 and s.link_t < T_AMB + 0.05 and rooms[s.room].q <= 0.0 and rooms[s.room].energy <= 0.0:
			continue   # a cold room
		heads_idle = false
		if not s.fused:
			var t := temp_at(s.room, s.pos)
			s.link_t += (t - s.link_t) * dt / SPRINKLER_TAU
			if s.link_t >= SPRINKLER_FUSE_T:
				s.fused = true
				events.append({"type": "fused", "index": si})
		s.flowing = s.fused and water_on
		if not s.flowing or s.room < 0:
			continue
		var r: Dictionary = rooms[s.room]
		_asleep.erase(s.room)
		var head := Vector2(s.pos.x, s.pos.z)
		for c in r.cells:
			# A head covers a square of floor (its listed coverage area), not a circle.
			if absf(c.x - head.x) <= SPRINKLER_RADIUS and absf(c.z - head.y) <= SPRINKLER_RADIUS:
				c.wet = maxf(c.wet, 240.0)
		# The spray cools the hot layer.
		r.energy *= 1.0 - 0.03 * dt
		r.water_mm += SPRINKLER_LPS * dt / r.area


func flowing_heads() -> int:
	var n := 0
	for s in sprinklers:
		if s.flowing:
			n += 1
	return n


func _water(dt: float) -> void:
	if not rooms.any(func(r: Dictionary) -> bool: return r.water_mm > 0.0):
		return
	for p in portals:
		if (p.a < 0 and p.b < 0) or p.vertical:
			continue
		var la: float = rooms[p.a].water_mm if p.a >= 0 else 0.0
		var lb: float = rooms[p.b].water_mm if p.b >= 0 else 0.0
		var diff := la - lb
		if absf(diff) < 0.01:
			continue
		# Litres this step, never more than evens the two levels out. Water runs under inside
		# doors; out of the building it goes through an open door, and barely under a shut one.
		var litres: float = WATER_FLOW * p.width * diff * dt
		if (p.a < 0 or p.b < 0) and not (p.open or p.burnt):
			litres *= 0.03
		if p.a >= 0 and p.b >= 0:
			var aa: float = rooms[p.a].area
			var ab: float = rooms[p.b].area
			var even := diff * aa * ab / (aa + ab)
			litres = clampf(litres, -absf(even), absf(even))
			rooms[p.a].water_mm -= litres / aa
			rooms[p.b].water_mm += litres / ab
		elif p.a >= 0:
			rooms[p.a].water_mm = maxf(0.0, la - absf(litres) / rooms[p.a].area)
		else:
			rooms[p.b].water_mm = maxf(0.0, lb - absf(litres) / rooms[p.b].area)
	for r in rooms:
		water_damage += r.water_mm * r.area * WATER_COST * dt


## Smoke along a beam detector's path: it crosses its room (and rooms open to it with no wall
## between) the way the head faces, to the reflector on the far wall. Without a facing it
## crosses the room's long way.
func beam_obscuration(s: Dictionary) -> float:
	var r: Dictionary = rooms[s.room]
	var dir: Vector3 = s.get("dir", Vector3.ZERO)
	dir.y = 0.0
	if dir.length() < 0.1:
		var path := maxf(r.rect[2] - r.rect[0], r.rect[3] - r.rect[1])
		return smoke_at(s.room, s.pos) * path
	dir = dir.normalized()
	var step := 0.5
	var total := 0.0
	var here: int = s.room
	var p: Vector3 = s.pos + dir * 0.1
	var travelled := 0.0
	while travelled < BEAM_MAX:
		var ri := room_at(p)
		if ri < 0 or (ri != here and not _open_between(here, ri)):
			break
		here = ri
		total += smoke_at(ri, p) * step
		p += dir * step
		travelled += step
	return total


## Two rooms that meet with no wall between them (a door-less opening).
func _open_between(a: int, b: int) -> bool:
	for q in portals:
		if not q.door and ((q.a == a and q.b == b) or (q.a == b and q.b == a)):
			return true
	return false


func _sensors(dt: float) -> void:
	var smoky := rooms.any(func(r: Dictionary) -> bool: return r.smoke_v > 0.0)
	for si in sensors.size():
		var s: Dictionary = sensors[si]
		var was: bool = s.active
		var seen := false
		var hold_needed := 3.0
		if s.room >= 0:
			var r: Dictionary = rooms[s.room]
			if r.smoke_v <= 0.0 and s.hold <= 0.0 and not was and s.type in ["smoke", "duct"]:
				continue   # clear air
			match s.type:
				"smoke":
					seen = smoke_at(s.room, s.pos) >= SMOKE_ALARM_DENSITY
				"beam":
					# Obscuration summed along the beam to its reflector.
					seen = smoky and beam_obscuration(s) >= SMOKE_ALARM_DENSITY * 8.0
				"duct":
					seen = depth(r) >= r.height * 0.8 and density(r) >= SMOKE_ALARM_DENSITY
				"co":
					s.co = s.co + dt if density(r) >= 0.05 else maxf(0.0, s.co - dt)
					seen = s.co >= 60.0
					hold_needed = 0.0
				"heat":
					var t := temp_at(s.room, s.pos)
					s.t += (t - s.t) * dt / HEAT_TAU
					s.history_t += dt
					if s.history_t >= 1.0:
						s.history_t = 0.0
						s.history.append(s.t)
						if s.history.size() > 60:
							s.history.pop_front()
					var rise: float = (s.t - s.history[0]) * 60.0 / s.history.size() if s.history.size() >= 20 else 0.0
					seen = s.t >= HEAT_FIXED_T or rise >= HEAT_ROR
					hold_needed = 0.0
		if seen:
			s.hold += dt
		else:
			s.hold = 0.0
		s.active = seen and s.hold >= hold_needed
		if s.active and not was:
			events.append({"type": "sensed", "index": si})
