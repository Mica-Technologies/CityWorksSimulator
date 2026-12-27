class_name StormWork
extends Node3D
## The part of a storm job that is done on foot: drains that leaves have blocked, a street under water that has to be closed,
## and a spill to soak up. Everything it knows is in the job itself, as plain values, and what stands in the street is built
## from that when the player gets near. With no such job on, there is nothing here and nothing runs.

const REACH := 11.0                 # how far from the truck the hand hose goes
const RAKES := 5                    # pulls to clear a grate
const SUCKS := 3                    # and as many times with the hose for what was raked off
const MUCK := 4                     # what a basin that is full of sand takes
const SPREADS := 4                  # sacks shaken out over a spill
const JETS := 3                      # pushes up a pipe that is blocked
const SOAK := 20.0                  # seconds the granules need
const BITE := 0.06                  # cubic metres
const FALLS := 12.0                 # seconds for a puddle to run off
const DRAINS := 30.0                # and for a street
const DEEP := 0.26                  # how high it stands over the middle of the road where that is lowest
const LONGEST := 22.0               # as far as it reaches, up either way
const RACK := {"rake": [Vector3(1.225, 1.36, 1.45), Vector3(0.20, 0.26, 1.7), "Rake"], "hose": [Vector3(1.05, 1.57, -0.26), Vector3(0.30, 0.56, 0.56), "Hand hose"], "sack": [Vector3(0.90, 1.055, -0.25), Vector3(0.44, 0.28, 0.52), "Spill granules"]}

var crew: SweepCrew
var game: Game
var held := ""                      # "rake", "hose", "jet", "sack", or the kind of a thing for a closure
var item := -1                      # and which of those
var _n := {}                        # what stands there, by name
var _up := false
var _in_hand: Node3D
var _line: MeshInstance3D           # the hose from the truck to the hand
var _line_t := 0.0
var _was_sky := -1
var _dry := 0.0                     # seconds since both ends were closed
var _wet_t := 0.0
var _loose := false                 # something stands where the ground had not come yet
static var _lows := {}              # map -> streets with a low point: [edge, where, how much lower than its ends]
static var _bends := {}             # map -> streets with a curve: [edge, where]


func on() -> bool:
	return not crew.active.is_empty() and SweepCrew.ON_FOOT.has(crew.active.get("kind", ""))


func info() -> Dictionary:
	return crew.active.info


# ---------------------------------------------------------------- places

func _index() -> SnowField:
	return crew.work.open().index


## A place beside a curb: `side` 0 is on the right of the way the street is drawn, `x` metres out from the curb.
func by_curb(e: int, side: int, s: float, x: float) -> Vector3:
	var d: Dictionary = _index().net.edges[e]
	var q := TrashRoute.on(d, s)
	var half := DirtField.curb_of(_index(), e, side, s)
	var p: Vector2 = q[0] + Vector2(-q[1].y, q[1].x) * (half - x) * (1.0 if side == 0 else -1.0)
	return Vector3(p.x, road(e, s), p.y)


## The way traffic goes on that side.
func way(e: int, side: int, s: float) -> Vector3:
	var d: Vector2 = TrashRoute.on(_index().net.edges[e], s)[1] * (1.0 if side == 0 else -1.0)
	return Vector3(d.x, 0, d.y)


## How high the road is there, by its lane: that is known before any ground is.
func road(e: int, s: float) -> float:
	var t := _index().street(e)
	var id := _index().lane_of(e, 0, 0)
	var side := 0
	if id < 0:
		id = _index().lane_of(e, 1, 0)
		side = 1
	var l := Streets.lane(_index().net, id)
	var u := clampf((s - t.s0) / maxf(t.s1 - t.s0, 0.01), 0.0, 1.0)
	var x := (u if side == 0 else 1.0 - u) * (l.size() - 1)
	return lerpf(l[int(x)].y, l[mini(int(x) + 1, l.size() - 1)].y, x - floorf(x))


func steep(e: int, s: float) -> float:
	return absf(road(e, s + 6.0) - road(e, s - 6.0)) / 12.0


func _streets(classes: Array, from: float, to: float) -> Array:
	var net := _index().net
	var r := SnowRoute.new(_index())
	return range(net.edges.size()).filter(func(e: int) -> bool:
		var d: Dictionary = net.edges[e]
		return d.cls in classes and int(d.n) == 1 and float(d.len) > from and float(d.len) < to and d.d != "rural" and r._plain(e) and _index().lane_of(e, 0, 0) >= 0 and _index().lane_of(e, 1, 0) >= 0)


## Streets that run down to a low point and up again: where the water goes.
func lows() -> Array:
	var id := str(Maps.here().id)
	if not _lows.has(id):
		var out := []
		for e: int in _streets(["local", "collector", "minor", "side", "core"], 90.0, 340.0):
			var d: Dictionary = _index().net.edges[e]
			if _index().net.nodes[int(d.a)].legs.size() < 3 or _index().net.nodes[int(d.b)].legs.size() < 3:
				continue
			var t := _index().street(e)
			# The lane has a point every few steps, and all of them are looked at once.
			var l := Streets.lane(_index().net, _index().lane_of(e, 0, 0))
			var low := 0
			for i in l.size():
				if l[i].y < l[low].y:
					low = i
			var at := lerpf(t.s0, t.s1, float(low) / (l.size() - 1))
			var rim := minf(l[0].y, l[-1].y) - l[low].y
			if rim > DEEP + 0.03 and at > t.s0 + 30.0 and at < t.s1 - 30.0:
				out.append([e, at, rim])
		_lows[id] = out
	return _lows[id]


## Streets with a curve in them that sand is washed out on: how much they turn over forty metres.
func bends() -> Array:
	var id := str(Maps.here().id)
	if not _bends.has(id):
		var out := []
		for e: int in _streets(["local", "collector", "minor"], 70.0, 600.0):
			# Most streets are nearly straight all the way, and need no closer look.
			if _turns(_index().net.edges[e].pts) < 0.34:
				continue
			var t := _index().street(e)
			var most := 0.34
			var at := -1.0
			var s := t.s0 + 24.0
			while s < t.s1 - 24.0:
				var turn := absf((TrashRoute.on(_index().net.edges[e], s - 20.0)[1] as Vector2).angle_to(TrashRoute.on(_index().net.edges[e], s + 20.0)[1]))
				if turn > most:
					most = turn
					at = s
				s += 5.0
			# Not so tight that the nose of the truck hangs over the curb.
			if at > 0.0 and most < 1.15:
				out.append([e, at])
		_bends[id] = out
	return _bends[id]


## How much a line turns in all, to either side.
static func _turns(pts: Array) -> float:
	var sum := 0.0
	var was := Vector2.ZERO
	for i in range(2, pts.size(), 2):
		var d := Vector2(pts[i] - pts[i - 2], pts[i + 1] - pts[i - 1])
		if d.length_squared() < 0.0001:
			continue
		if was != Vector2.ZERO:
			sum += absf(was.angle_to(d))
		was = d
	return sum


func _pick(list: Array, home: Vector2, rng: RandomNumberGenerator) -> Array:
	var net := _index().net
	for far: float in [2600.0, 4500.0, 20000.0]:
		var near := list.filter(func(q: Array) -> bool: return (TrashRoute.on(net.edges[q[0]], q[1])[0] as Vector2).distance_to(home) < far and crew.work.parked(q[0], 0).is_empty() and crew.work.parked(q[0], 1).is_empty())
		if near.size() > 4 or far > 5000.0:
			return near[rng.randi() % near.size()] if not near.is_empty() else []
	return []


## Finds the place of a job. What it needs to know of it goes into the job.
func plan(j: Dictionary, home: Vector2, rng: RandomNumberGenerator) -> void:
	var net := _index().net
	match j.kind:
		"curve":
			var q := []
			for n in 12:
				q = _pick(bends(), home, rng)
				if q.is_empty() or crew.work.clear(q[0], float(q[1]) - 24.0, float(q[1]) + 24.0):
					break
			if q.is_empty():
				return
			j.sheet = [{"e": q[0], "from": float(q[1]) - 24.0, "to": float(q[1]) + 24.0}]
			_name(j, q[0], q[1])
		"flood":
			var q := _pick(lows(), home, rng)
			if q.is_empty():
				return
			j.edge = q[0]
			j.s = q[1]
			j.items = _closure(q[0])
			var side := rng.randi() % 2
			j.drains = [{"e": q[0], "side": side, "s": q[1], "at": by_curb(q[0], side, q[1], 0.36), "muck": 0, "made": true}]
			_name(j, q[0], q[1])
		"drains", "inlets":
			for i in 12:
				var l := SweepRoute.plan(_index(), home, rng, [["local", "collector"], ["side", "local"]], 560.0)
				var got := []
				for e: int in l:
					got.append_array(_basins(e))
				if got.size() < 3 and i < 11:
					continue
				if got.is_empty():
					return
				j.drains = got.slice(0, 3)
				j.drains[mini(1, got.size() - 1)].muck = MUCK
				if j.kind == "inlets":
					# Before a storm some of them are fine, and nobody knows which until they have looked.
					for k in j.drains.size():
						j.drains[k].leaves = k != rng.randi() % j.drains.size()
				_name(j, j.drains[0].e, j.drains[0].s)
				break
		"spill":
			for i in 30:
				var l := SweepRoute.plan(_index(), home, rng, [["collector"], ["minor", "local"]], 120.0)
				if l.is_empty():
					return
				var s: float = float(net.edges[l[0]].len) * rng.randf_range(0.4, 0.6)
				if steep(l[0], s) > 0.03:
					continue
				j.edge = l[0]
				j.side = rng.randi() % 2
				j.s = s
				_name(j, l[0], s)
				j.at = by_curb(l[0], j.side, s, 2.1)
				break


func _name(j: Dictionary, e: int, s: float) -> void:
	var p: Vector2 = TrashRoute.on(_index().net.edges[e], s)[0]
	j.at = Vector3(p.x, road(e, s), p.y)
	j.spot = _index().net.edges[e].name


## The storm drains along a street that water would stand at, from the map.
func _basins(e: int) -> Array:
	var d: Dictionary = _index().net.edges[e]
	var t := _index().street(e)
	var out := []
	for at: Vector3 in crew.work.things_by(d, ["basin"]):
		var q := TrashRoute.beside(d, Vector2(at.x, at.z))
		var side := 0 if q[1] >= 0.0 else 1
		var gap: float = DirtField.curb_of(_index(), e, side, q[0]) - absf(q[1])
		if q[0] > t.s0 + 1.0 and q[0] < t.s1 - 1.0 and gap > 0.1 and gap < 0.8 and steep(e, q[0]) < 0.03:
			out.append({"e": e, "side": side, "s": q[0], "at": at, "muck": 0})
	return out


## What it takes to close a street at both ends: two barricades across it, and a sign on the street that leads to it.
func _closure(e: int) -> Array:
	var net := _index().net
	var d: Dictionary = net.edges[e]
	var t := _index().street(e)
	var half: float = SnowField.half(d.cls)
	var out := []
	for end in 2:
		var s := t.s0 + 3.0 if end == 0 else t.s1 - 3.0
		var into := way(e, end, s)
		var here: int = d.a if end == 0 else d.b
		# Whoever comes straight across the junction is told ahead of it.
		var best := -0.75
		var over := -1
		for l: Dictionary in net.nodes[here].legs:
			var out_ := Vector2(l.d[0], l.d[1])
			if int(l.e) != e and out_.dot(Vector2(into.x, into.z)) < best:
				best = out_.dot(Vector2(into.x, into.z))
				over = int(l.e)
		if over >= 0:
			var o: Dictionary = net.edges[over]
			var to_b := int(o.b) == here
			var far := minf(ZonePlan.apart(int(o.mph), false), float(o.len) * 0.6) + 12.0
			var u := float(o.len) - far if to_b else far
			var side := 0 if to_b else 1
			if _index().lane_of(over, side, 0) >= 0:
				out.append({"k": "ahead", "end": end, "at": by_curb(over, side, u, -0.75), "face": -way(over, side, u)})
		for i in 2:
			out.append({"k": "closed" if i == 0 else "barricade", "end": end, "at": by_curb(e, end, s, half * (0.48 if i == 0 else 1.52)), "face": -into})
		var n := 0
		for q: Dictionary in out:
			if q.end == end:
				q.home = by_curb(e, end, s + (3.2 + n * 0.45) * (1.0 if end == 0 else -1.0), -1.15 if q.k != "ahead" else -0.5)
				q.home_face = into
				n += 1
	return out


# ---------------------------------------------------------------- the job

## The job is taken: how it stands before anybody has done anything.
func begin() -> void:
	var a := crew.active
	var i := info()
	if a.has("drains"):
		var flood: bool = a.kind == "flood"
		var dry: bool = a.kind == "inlets"
		i.drains = a.drains.map(func(d: Dictionary) -> Dictionary: return {"rake": RAKES if d.get("leaves", true) else 0, "look": 1, "muck": int(d.muck), "pile": SUCKS if d.get("leaves", true) else 0, "low": 0.0, "deep": 0.0} if dry else {"rake": RAKES, "muck": int(d.muck), "pile": SUCKS, "low": 0.0, "deep": (DEEP + 0.24) if flood else 0.16})
		# The last one of a row has its pipe blocked too, if there is a truck that can wash it out.
		if a.kind == "drains" and crew.truck.hooks().has("jet"):
			i.drains[-1].pipe = JETS
	if a.has("items"):
		i.up = a.items.map(func(_q: Dictionary) -> bool: return false)
	if a.kind == "spill":
		i.merge({"spread": 0, "soak": 0.0, "left": SUCKS + 1})
	_dry = 0.0
	if game.winter.from_sky and a.kind not in YardWork.KINDS:
		# Practiced on a snowy day, it gets the weather it needs.
		game.winter.end()
	if a.kind in ["drains", "flood"]:
		_weather(maxi(game.main.sky.weather, SkyDome.RAIN))
	elif a.kind in SweepCrew.DRY and SweepDays.off(game) in ["rain", "storm"]:
		# Somebody who practices it may do that on any day.
		_weather(SkyDome.CLOUDY)


## It has come back out of a save: what the job says is how it stands, and nothing is in the hands.
func again() -> void:
	if not on():
		return
	if info().get("mud", false):
		crew.lay_sheet("mud")
	if _up:
		_undo()
		_up = false
	build()
	_shut()
	if crew.active.kind == "flood" and info().get("closed", false):
		_empty(crew.active.edge)        # the traffic that came with the save knows nothing of the signs yet
		_dry = 30.0
		_weather(SkyDome.CLOUDY)


## The end of the street the player is nearer to.
func near_end() -> int:
	var a := crew.active
	var d: Dictionary = _index().net.edges[int(a.edge)]
	var p := game.player.global_position
	return 0 if Vector2(p.x - d.pts[0], p.z - d.pts[1]).length() < Vector2(p.x - d.pts[-2], p.z - d.pts[-1]).length() else 1


func _weather(w: int) -> void:
	if _was_sky < 0:
		_was_sky = game.main.sky.weather
	game.main.sky.weather = w


func end() -> void:
	_shut(true)
	put_away()
	for n: Variant in _n.values():
		if is_instance_valid(n):
			if n is Usable:
				(n as Usable).retire()
			else:
				n.queue_free()
	_n.clear()
	_up = false
	if _was_sky >= 0:
		game.main.sky.weather = _was_sky
		_was_sky = -1


## What there is to do now: "close", "drains", "open", "spread", "soak", "suck", or nothing when that is done.
func stage() -> String:
	if not on():
		return ""
	var i := info()
	match crew.active.kind:
		"spill":
			return "spread" if int(i.spread) < SPREADS else ("soak" if float(i.soak) < SOAK and int(i.left) > SUCKS else ("suck" if int(i.left) > 0 else ""))
		"drains", "inlets":
			return "drains" if at_drain() >= 0 else ""
		"flood":
			if not i.get("closed", false):
				return "close"
			if at_drain() >= 0:
				return "drains"
			if not i.get("mud", false) or crew.route.jobs.any(func(j: Dictionary) -> bool: return crew.route.left(j)):
				return "sweep"
			return "open" if i.up.any(func(u: bool) -> bool: return u) else ""
	return ""


## The first drain that is not finished, or -1.
func at_drain() -> int:
	var l: Array = info().get("drains", [])
	for i in l.size():
		if not _done(l[i]):
			return i
	return -1


func _done(d: Dictionary) -> bool:
	return int(d.rake) <= 0 and int(d.get("look", 0)) <= 0 and int(d.muck) <= 0 and int(d.pile) <= 0 and int(d.get("pipe", 0)) <= 0 and float(d.low) >= float(d.deep)


## Where the work is.
func focus() -> Vector3:
	var a := crew.active
	match stage():
		"drains": return a.drains[at_drain()].at
		"close", "open":
			var k := next_item()
			return a.items[k].at if k >= 0 else a.at
	return a.at


## Where the truck stands for it: [place, the way it faces]. Behind the work, so that its lights are between that and traffic.
func stand(end := -1) -> Array:
	var a := crew.active
	var e: int = a.edge if a.has("edge") else a.drains[0].e
	var side := 0
	var s := 0.0
	var x := DirtField.BASE
	match stage():
		"drains":
			var d: Dictionary = a.drains[at_drain()]
			e = d.e
			side = d.side
			s = float(d.s) - (7.5 if side == 0 else -7.5)
			if a.kind == "flood":
				# Out of the water if the hose is long enough, and it never is: the lights are what matters there.
				side = int(d.side)
		"spread", "soak", "suck":
			side = a.side
			s = float(a.s) - (8.5 if side == 0 else -8.5)
			x = 2.1
		_:
			# Inside the closure, with room for the barricades behind it.
			side = maxi(end, 0)
			var t := _index().street(e)
			s = t.s0 + 13.0 if side == 0 else t.s1 - 13.0
	var t := _index().street(e)
	s = clampf(s, t.s0 - 6.0, t.s1 + 6.0)
	return [by_curb(e, side, s, x), way(e, side, clampf(s, 0.5, float(_index().net.edges[e].len) - 0.5))]


## The same for one of the barricades and signs. The sign ahead of a closure can be a long way up another street, and then the
## truck stops short of it there.
func stand_for(i: int) -> Array:
	var q: Dictionary = crew.active.items[i]
	var p := stand(q.end)
	if not info().up[i] or (p[0] as Vector3).distance_to(q.at) < 60.0:
		return p
	var on_: Vector3 = -q.face
	var right := on_.cross(Vector3.UP).normalized()
	return [q.at - right * (0.75 + DirtField.BASE) - on_ * 9.0, on_]


# ---------------------------------------------------------------- what stands there

func _use(name_: String, parent: Node3D, at: Vector3, size: Vector3, label: Variant, act: Callable, hint: Variant, second := Callable(), second_hint: Variant = "", hold := 0.0) -> Usable:
	var live := func(what: Variant) -> Variant: return (func() -> String: return "" if not on() else what.call()) if what is Callable else what
	var u := Usable.make(parent, at, size, live.call(label), act, live.call(hint))
	u.second = second
	u.second_hint = live.call(second_hint)
	u.hold = hold
	u.reach = 3.2
	_n[name_] = u
	return u


func _put(name_: String, n: Node3D, at: Vector3) -> Node3D:
	add_child(n)
	n.global_position = at
	_n[name_] = n
	return n


## On the ground there. The far end of a street may not have any yet: that is put right as soon as it has.
func _drop(at: Vector3) -> Vector3:
	var y: float = game.main.world.ground(at, -99.0, at.y + 2.5)
	if y < -90.0:
		_loose = true
	return Vector3(at.x, y if y > -90.0 else at.y, at.z)


func _stand_right() -> void:
	_loose = false
	var l: Array = crew.active.get("items", [])
	for i in l.size():
		(_n["mark%d" % i] as Node3D).global_position = _drop(l[i].at)
		if item != i:
			(_n["item%d" % i] as Node3D).global_position = _drop(l[i].at if info().up[i] else l[i].home)


## Builds it as the job says it is, as soon as there is ground to stand on.
func build() -> bool:
	if not on():
		return false
	var a := crew.active
	var world: World = game.main.world
	# The drains of a job can be blocks apart. Each of them stands once its own street is there.
	var next := 0 if a.kind == "flood" else (at_drain() if a.has("drains") else -1)
	if _up:
		return next < 0 or _n.has("drain%d" % next) or _more_drains(next)
	if next >= 0:
		if not _drain(next):
			return _undo()
	elif not a.has("drains") and world.ground(a.at, -99.0) < -90.0:
		return false
	if a.kind == "spill":
		var f := way(a.edge, a.side, a.s)
		var r := Vector3(-f.z, 0, f.x)
		var grid: Array[PackedVector2Array] = []
		for i in 9:
			var row := PackedVector2Array()
			for k in 6:
				var p: Vector3 = a.at + f * lerpf(-2.6, 2.6, i / 8.0) + r * lerpf(-1.25, 1.25, k / 5.0)
				row.append(Vector2(p.x, p.z))
			grid.append(row)
		var n := FloodPond.spill(world, grid, a.at.y)
		if n == null:
			return _undo()
		add_child(n)
		_n.pool = n
		var at := _drop(a.at)
		_use("spill", self, at + Vector3(0, 0.25, 0), Vector3(2.4, 0.5, 2.4), _spill_name, Callable(), "", _spread, _spill_hint, 0.7).global_position = at + Vector3(0, 0.25, 0)
		_n.spill.reach = 4.0
	if a.has("items"):
		for i in a.items.size():
			var q: Dictionary = a.items[i]
			var m := Node3D.new()
			_put("mark%d" % i, m, _drop(q.at))
			m.set_meta("unseen", true)
			m.add_child(_ring())
			_use("spot%d" % i, m, Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.8), func() -> String: return _word(q.k) if _wants(i) else "", _set_up.bind(i), func() -> String: return "Set it up here" if _wants(i) else "")
			_show_item(i)
	_up = true
	for i in info().get("drains", []).size():
		_show(i)
	_paint()
	return true


## The next one of the drains, on another street.
func _more_drains(i: int) -> bool:
	if not _drain(i):
		return false
	_show(i)
	return true


func _undo() -> bool:
	for n: Variant in _n.values():
		if is_instance_valid(n):
			if n is Usable:
				(n as Usable).retire()
			else:
				n.queue_free()
	_n.clear()
	return false


static func _ring() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.34
	t.outer_radius = 0.40
	t.rings = 28
	t.ring_segments = 6
	mi.mesh = t
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.35, 0.80, 1.0, 0.75)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale.y = 0.3
	mi.position.y = 0.03
	return mi


func _drain(i: int) -> bool:
	var a := crew.active
	var d: Dictionary = a.drains[i]
	var world: World = game.main.world
	var flood: bool = a.kind == "flood"
	var t := _index().street(d.e)
	var level: float
	var from: float = float(d.s) - 9.0
	var to: float = float(d.s) + 9.0
	var across := [-0.16, 3.2]
	var y := world.ground(d.at, -99.0, d.at.y + 1.5)
	if y < -90.0:
		return false
	level = y + 0.10
	if flood:
		level = road(d.e, d.s) + DEEP
		var wide: float = SnowField.half(_index().net.edges[int(d.e)].cls) * 2.0
		across = [-1.6, wide + 1.6]
		from = d.s
		to = d.s
		while from > maxf(t.s0, float(d.s) - LONGEST) and road(d.e, from) < level:
			from -= 1.0
		while to < minf(t.s1, float(d.s) + LONGEST) and road(d.e, to) < level:
			to += 1.0
		from -= 6.0
		to += 6.0
		crew.active.info.reach = Vector2(from, to)
	if a.kind != "inlets":
		if not _pond(i, level, from, to, across, flood):
			return false
	var at := Vector3(d.at.x, y, d.at.z)
	var f := way(d.e, d.side, d.s)
	if d.get("made", false):
		var g := MeshInstance3D.new()
		g.mesh = world._prefabs.get("basin")
		_put("grate%d" % i, g, at)
		g.global_basis = Basis.looking_at(f)
	var heap := MeshInstance3D.new()
	heap.mesh = SweepModels.pile(i % 3, "#5b3f22")
	_put("heap%d" % i, heap, at)
	var out := Vector3(-f.z, 0, f.x)
	var pile := MeshInstance3D.new()
	pile.mesh = SweepModels.pile((i + 1) % 3, "#5b3f22")
	_put("pile%d" % i, pile, _drop(at + out * 0.95 - f * 0.5))
	_use("drain%d" % i, self, Vector3.ZERO, Vector3(1.3, 0.5, 1.3), _drain_name.bind(i), Callable(), "", _at_drain.bind(i), _drain_hint.bind(i), 0.6).global_position = at + Vector3(0, 0.25, 0)
	_use("suck%d" % i, self, Vector3.ZERO, Vector3(1.1, 0.6, 1.1), func() -> String: return "Wet leaves and trash" if _pile_there(i) else "", Callable(), "", _suck.bind(i), func() -> String: return "" if not _pile_there(i) else ("Vacuum it up" if held == "hose" else _need("hose")), 0.7).global_position = pile.global_position + Vector3(0, 0.25, 0)
	return true


## The water that stands over a drain.
func _pond(i: int, level: float, from: float, to: float, across: Array, flood: bool) -> bool:
	var d: Dictionary = crew.active.drains[i]
	var rows := ceili((to - from) / (2.0 if flood else 1.0))
	var cols := 14 if flood else 8
	var grid: Array[PackedVector2Array] = []
	for r in rows + 1:
		var line := PackedVector2Array()
		for k in cols + 1:
			var p := by_curb(d.e, d.side, lerpf(from, to, float(r) / rows), lerpf(across[0], across[1], float(k) / cols))
			line.append(Vector2(p.x, p.z))
		grid.append(line)
	var pond := FloodPond.water(game.main.world, grid, level)
	if pond == null:
		return false
	add_child(pond)
	_n["pond%d" % i] = pond
	return true


# ---------------------------------------------------------------- the drains

func _pile_there(i: int) -> bool:
	var d: Dictionary = info().drains[i]
	return int(d.pile) > 0 and int(d.rake) < RAKES


func _drain_name(i: int) -> String:
	var d: Dictionary = info().drains[i]
	if int(d.rake) <= 0 and int(d.get("look", 0)) > 0:
		return "Storm drain"
	return "Storm drain, blocked with leaves" if int(d.rake) > 0 else ("Storm drain, full of sand" if int(d.muck) > 0 else ("Storm drain, pipe blocked" if int(d.get("pipe", 0)) > 0 else "Storm drain"))


func _need(k: String) -> String:
	return "You need the %s from the %s" % [crew.truck.tool_name(k), crew.truck.called()]


func _drain_hint(i: int) -> String:
	var d: Dictionary = info().drains[i]
	if int(d.rake) > 0:
		return "Rake it clear" if held == "rake" else "You need the rake from the %s" % crew.truck.called()
	if int(d.get("look", 0)) > 0:
		return "Look down into it"
	if int(d.muck) > 0:
		return "Vacuum it out" if held == "hose" else _need("hose")
	if int(d.get("pipe", 0)) > 0:
		return "Feed the hose up the pipe" if held == "jet" else _need("jet")
	return ""


func _at_drain(i: int) -> void:
	if not on():
		return
	var d: Dictionary = info().drains[i]
	if int(d.rake) > 0:
		if held != "rake":
			GameState.toast.emit("The rake hangs on the right side of the %s." % crew.truck.called(), "warn")
			return
		if crew.active.kind == "flood" and not info().get("closed", false):
			crew.blame(10, "Went into the water before the street was closed")
		d.rake = int(d.rake) - 1
		_swing()
		crew._noise(_n["drain%d" % i].global_position, "rattle")
		if int(d.rake) <= 0:
			if int(d.get("look", 0)) > 0:
				GameState.toast.emit("The grate is clear. Now look down into the basin.", "good")
			elif int(d.muck) > 0:
				GameState.toast.emit("The grate is clear, but the water isn't going down. The basin must be full of sand.", "warn")
			elif int(d.get("pipe", 0)) > 0:
				GameState.toast.emit("The grate is clear, but the water isn't going down. The pipe must be blocked.", "warn")
			else:
				GameState.toast.emit("That did it. The water is going down.", "good")
	elif int(d.get("look", 0)) > 0:
		d.look = 0
		GameState.toast.emit("It's half full of sand. Vacuum it out, or the first hard rain will back up." if int(d.muck) > 0 else "Clean all the way down. This one is ready.", "warn" if int(d.muck) > 0 else "good")
	elif int(d.muck) > 0:
		if not _pull(_n["drain%d" % i].global_position, BITE):
			return
		d.muck = int(d.muck) - 1
		if int(d.muck) <= 0:
			GameState.toast.emit("The basin is empty. It's ready for the rain." if crew.active.kind == "inlets" else "The basin is empty, but the water isn't going down. The pipe must be blocked." if int(d.get("pipe", 0)) > 0 else "The basin is open. The water is going down.", "warn" if int(d.get("pipe", 0)) > 0 else "good")
	elif int(d.get("pipe", 0)) > 0:
		var at: Vector3 = _n["drain%d" % i].global_position
		if held != "jet":
			GameState.toast.emit("The jetting hose is on the reel at the front bumper.", "warn")
			return
		if not _reaches(at):
			return
		if not (crew.truck as VacTruck).jet(at):
			GameState.toast.emit("The water tanks are empty. Fill up at the yard.", "warn")
			return
		crew._noise(at, "rattle")
		_swing()
		d.pipe = int(d.pipe) - 1
		if int(d.pipe) <= 0:
			# Whatever sat in the pipe comes back with the water.
			d.muck = 1
			GameState.toast.emit("The pipe is open, and it washed a load of sand back into the basin. Vacuum that out.", "good")
	_show(i)


func _suck(i: int) -> void:
	if not on() or not _pile_there(i) or not _pull(_n["pile%d" % i].global_position, BITE):
		return
	info().drains[i].pile = int(info().drains[i].pile) - 1
	_show(i)


## The hose takes something up, if it can.
func _pull(at: Vector3, m3: float) -> bool:
	var t := crew.truck
	if held != "hose":
		GameState.toast.emit("The hand hose hangs on the right, behind the tall cabinet." if not t is VacTruck else "Take the suction tube at the panel on the right side.", "warn")
		return false
	if not t.fan:
		GameState.toast.emit("The fan is off. Hang the hose up and take it again to start it.", "warn")
		return false
	if t.load_ + m3 > t.room:
		GameState.toast.emit("The %s is full. Tip it out in the yard first." % ("tank" if t is VacTruck else "hopper"), "warn")
		return false
	if not _reaches(at):
		return false
	if t is VacTruck and (t as VacTruck).boom_end().distance_to(game.player.global_position) > 5.0:
		GameState.toast.emit("Give the boom a moment to swing over to you.", "warn")
		return false
	t.load_ += m3
	t.picked += m3
	crew._noise(at, "rattle")
	_swing()
	return true


func _reaches(at: Vector3) -> bool:
	var t := crew.truck
	if Vector2(t.global_position.x - at.x, t.global_position.z - at.z).length() <= REACH + 1.5:
		return true
	GameState.toast.emit("The %s doesn't reach. Move the %s closer." % ["hose" if held == "jet" or not t is VacTruck else "tube", t.called()], "warn")
	return false


func _show(i: int) -> void:
	if not _up or not _n.has("heap%d" % i):
		return
	var d: Dictionary = info().drains[i]
	var left := float(d.rake) / RAKES
	var big := 1.35 if crew.active.kind == "flood" else 1.0
	var heap: Node3D = _n["heap%d" % i]
	heap.visible = left > 0.0
	heap.scale = Vector3(0.24 + 0.24 * left, 0.06 + 0.13 * left, 0.24 + 0.24 * left) * big
	var pile: Node3D = _n["pile%d" % i]
	var much := (1.0 - left) * float(d.pile) / SUCKS
	pile.visible = much > 0.0
	pile.scale = Vector3(0.22 + 0.22 * much, 0.05 + 0.27 * much, 0.22 + 0.22 * much) * big
	if _n.has("pond%d" % i):
		(_n["pond%d" % i] as Node3D).position.y = -float(d.low)
		(_n["pond%d" % i] as Node3D).visible = float(d.low) < float(d.deep)


# ---------------------------------------------------------------- the spill

func _spill_name() -> String:
	var i := info()
	return "Oil on the road" if int(i.spread) < SPREADS else ("Granules, soaking it up" if stage() == "soak" else ("Granules full of oil" if int(i.left) > 0 else ""))


func _spill_hint() -> String:
	match stage():
		"spread": return "Shake out some granules" if held == "sack" else "You need a sack of granules from the sweeper"
		"soak": return "Vacuum it up" if held == "hose" else "Give it a minute"
		"suck": return "Vacuum it up" if held == "hose" else _need("hose")
	return ""


func _spread() -> void:
	if not on():
		return
	var i := info()
	match stage():
		"spread":
			if held != "sack":
				GameState.toast.emit("The sacks lie on the right side of the sweeper, under the hand hose.", "warn")
				return
			i.spread = int(i.spread) + 1
			_swing()
			crew._noise(crew.active.at, "rattle")
			if int(i.spread) >= SPREADS:
				_take("")
				GameState.toast.emit("All of it is covered. Give it a minute to soak in.", "good")
		"soak", "suck":
			if held != "hose" and stage() == "soak":
				return
			if not _pull(crew.active.at, BITE * 0.5):
				return
			if stage() == "soak":
				crew.blame(6, "Picked the granules up before they had soaked in the oil")
			i.left = int(i.left) - 1
			if int(i.left) <= 0:
				GameState.toast.emit("Clean and dry. Nobody will slip on that.", "good")
	_paint()


func _paint() -> void:
	if not _n.has("pool"):
		return
	var i := info()
	var n: MeshInstance3D = _n.pool
	n.set_instance_shader_parameter("dirt", float(i.spread) / SPREADS + clampf(float(i.soak) / SOAK, 0.0, 1.0))
	n.set_instance_shader_parameter("burn", 1.0 - float(i.left) / (SUCKS + 1))


# ---------------------------------------------------------------- closing the street

static func _word(k: String) -> String:
	return {"ahead": "ROAD CLOSED AHEAD sign", "closed": "Barricade with a ROAD CLOSED sign", "barricade": "Barricade"}[k]


func _wants(i: int) -> bool:
	return item >= 0 and not info().up[i] and crew.active.items[i].k == held


## The next thing to set up, or to take down once the street is clean: the end the player is at comes first.
func next_item() -> int:
	var a := crew.active
	if item >= 0:
		return item
	var down := stage() == "open"
	var best := -1
	var least := 1e12
	for i in a.items.size():
		if info().up[i] != down:
			continue
		var d: float = game.player.global_position.distance_to(a.items[i].home) + i * 2.0
		# The sign ahead of a closure is the first up and the last down.
		if down and a.items[i].k == "ahead":
			d += 30.0
		if d < least:
			least = d
			best = i
	return best


func _show_item(i: int) -> void:
	var name_ := "item%d" % i
	if _n.has(name_) and is_instance_valid(_n[name_]):
		_n[name_].queue_free()
	_n.erase(name_)
	(_n["mark%d" % i] as Node3D).visible = _wants(i)
	(_n["spot%d" % i] as Usable).collision_layer = Usable.LAYER if _wants(i) else 0
	if item == i:
		return
	var q: Dictionary = crew.active.items[i]
	var up: bool = info().up[i]
	var n := StormModels.thing(q.k, not up)
	_put(name_, n, _drop(q.at if up else q.home))
	n.global_basis = Basis.looking_at(q.face if up else q.home_face)
	var tall: bool = q.k != "ahead" or up
	_use("grab%d" % i, n, Vector3(0, 0.75 if tall else 0.1, 0), Vector3(3.0 if q.k != "ahead" else 1.3, 1.5 if tall else 0.35, 0.35), _word(q.k), _grab_item.bind(i), func() -> String: return "Take it down" if info().up[i] else ("Take it" if held == "" else "Your hands are full"))


func _grab_item(i: int) -> void:
	if not on():
		return
	if info().up[i]:
		# It goes back to the side of the road.
		var early: bool = info().get("closed", false) and stage() in ["drains", "sweep"]
		if early:
			crew.blame(15, "Opened the street while it was still under water" if at_drain() >= 0 else "Opened the street with mud all over it")
		info().up[i] = false
		crew._noise(crew.active.items[i].at, "rattle")
		_show_item(i)
		_shut()
		return
	if held in ["rake", "hose", "sack"]:
		GameState.toast.emit("Put that back on the sweeper first.", "warn")
		return
	if held != "":
		GameState.toast.emit("One at a time. They're heavy.", "warn")
		return
	item = i
	_take(crew.active.items[i].k)
	_all_items()


func _all_items() -> void:
	if _up and crew.active.has("items"):
		for i in crew.active.items.size():
			_show_item(i)


## Sets down what is in the hands on a mark. Any mark for the same thing will do.
func _set_up(i: int) -> void:
	if not on() or not _wants(i):
		return
	var l: Array = crew.active.items
	if i != item:
		for k: String in ["home", "home_face"]:
			var was: Vector3 = l[i][k]
			l[i][k] = l[item][k]
			l[item][k] = was
	info().up[i] = true
	item = -1
	_take("")
	crew._noise(l[i].at, "rattle")
	_all_items()
	_shut()


## Whether an end has both of its barricades.
func shut(end: int) -> bool:
	var l: Array = crew.active.get("items", [])
	return not l.is_empty() and range(l.size()).all(func(i: int) -> bool: return l[i].end != end or l[i].k == "ahead" or info().up[i])


## Nobody turns into the street once an end is closed. Whoever is in it drives out.
func _shut(open := false) -> void:
	var a := crew.active
	if a.is_empty() or not a.has("items") or a.get("info", {}).get("up") == null:
		return
	var t: Traffic = game.main.traffic
	var both := true
	for end in 2:
		var yes := not open and shut(end)
		both = both and yes
		for id in lanes(a.edge, end):
			if yes:
				t.closed[id] = 1.0
			elif t.closed.has(id):
				t.closed.erase(id)
	if both and not info().get("closed", false) and info().up.all(func(u: bool) -> bool: return u):
		info().closed = true
		_empty(a.edge)
		GameState.toast.emit("Nobody can drive into it now. Time to let the water out.", "good")


## Every lane of one way of a street, its turn lanes too.
func lanes(e: int, side: int) -> Array:
	var l: Array = game.main.traffic.net.lanes
	return range(l.size()).filter(func(i: int) -> bool: return int(l[i].e) == e and int(l[i].dir) == side)


func _empty(e: int) -> void:
	var t: Traffic = game.main.traffic
	var here := lanes(e, 0) + lanes(e, 1)
	for i in range(t.cars.size() - 1, -1, -1):
		# Also who is on the crossing already and about to come in.
		if not t.cars[i].beacon and (t.cars[i].lane in here or int(t.cars[i].link.get("to", -1)) in here):
			t._remove(i)


## Is this in the water, and how deep is it there?
func depth(at: Vector3) -> float:
	if not _up or crew.active.kind != "flood":
		return 0.0
	var d: Dictionary = crew.active.drains[0]
	var r: Vector2 = info().get("reach", Vector2.ZERO)
	var q := TrashRoute.beside(_index().net.edges[int(d.e)], Vector2(at.x, at.z))
	if q[0] < r.x or q[0] > r.y or absf(q[1]) > 7.0:
		return 0.0
	return maxf(0.0, road(d.e, d.s) + DEEP - float(info().drains[0].low) - road(d.e, q[0]))


# ---------------------------------------------------------------- what is in the hands

## The hooks on the truck.
func fit(truck: SweeperTruck) -> void:
	var hooks := truck.hooks()
	for k: String in hooks:
		var n := MeshInstance3D.new()
		n.mesh = {"rake": StormModels.rake, "hose": StormModels.remote if truck is VacTruck else StormModels.coil, "sack": StormModels.sack, "jet": StormModels.jet}[k].call()
		n.set_instance_shader_parameter("dirt", 0.3)
		truck.add_child(n)
		n.position = hooks[k][0] + (Vector3(0, 0.40, -0.30) if k == "jet" else Vector3.ZERO)
		truck._parts[k] = n
		if k == "sack":
			for i in 2:
				var m := n.duplicate() as MeshInstance3D
				n.add_child(m)
				m.position = Vector3(0, -0.13 * (i + 1) + 0.13, 0) if i else Vector3(0.0, 0.135, 0.02)
		var name_: String = hooks[k][2]
		Usable.make(truck, hooks[k][0], hooks[k][1], name_, func() -> void: grab(k), func() -> String: return "Put it back" if held == k else "Take it").reach = 3.0


func grab(k: String) -> void:
	if held == k:
		_take("")
	elif item >= 0:
		GameState.toast.emit("Your hands are full.", "warn")
	else:
		_take(k)


func _take(k: String) -> void:
	var t := crew.truck
	if held in ["rake", "hose", "jet"] and is_instance_valid(t):
		t._parts[held].visible = true
	if held == "hose" and is_instance_valid(t):
		t.fan = false
	if t is VacTruck:
		(t as VacTruck).aim(Vector3.INF)
	held = k
	if is_instance_valid(_in_hand):
		_in_hand.queue_free()
	_in_hand = null
	if is_instance_valid(_line):
		_line.queue_free()
	_line = null
	if k == "":
		return
	if k in ["rake", "hose", "jet"]:
		t._parts[k].visible = false
	if k == "hose":
		# Its switch is on the hook.
		t.fan = true
	if k in ["hose", "jet"]:
		_line = MeshInstance3D.new()
		_line.mesh = ImmediateMesh.new()
		_line.material_override = HoseLine.paint(_hue())
		_line.top_level = true
		add_child(_line)
		_line_t = 0.0
	var n := MeshInstance3D.new()
	match k:
		"rake": n.mesh = StormModels.rake()
		"hose": n.mesh = StormModels.tube() if t is VacTruck else StormModels.nozzle()
		"jet": n.mesh = StormModels.jet()
		"sack": n.mesh = StormModels.sack()
		_:
			n.free()
			_in_hand = StormModels.thing(k, k == "ahead")
			_in_hand.position = Vector3(0, -1.25, -1.35) if k != "ahead" else Vector3(0.1, -0.55, -0.7)
			_in_hand.rotation.y = PI
	if _in_hand == null:
		_in_hand = n
		n.position = {"rake": Vector3(0.26, -0.40, -0.75), "hose": Vector3(0.0, -0.62, -0.86) if t is VacTruck else Vector3(0.26, -0.36, -0.50), "jet": Vector3(0.24, -0.34, -0.55), "sack": Vector3(0.12, -0.42, -0.62)}[k]
		n.rotation = {"rake": Vector3(-0.55, 0.16, 0.0), "hose": Vector3.ZERO if t is VacTruck else Vector3(-0.12, 0.10, 0.0), "jet": Vector3(-0.5, 0.12, 0.0), "sack": Vector3(-0.5, 0.2, 0.0)}[k]
	_in_hand.set_meta("rest", _in_hand.transform)
	game.player.cam.add_child(_in_hand)


## Everything out of the hands: tools to the truck, a barricade to the side of the road.
func put_away() -> void:
	item = -1
	_take("")
	if on():
		_all_items()


func tools_back() -> bool:
	return held == ""


## One pull with what is in the hands.
func _swing() -> void:
	if not is_instance_valid(_in_hand):
		return
	var rest: Transform3D = _in_hand.get_meta("rest")
	_in_hand.transform = rest
	var tw := _in_hand.create_tween()
	tw.tween_property(_in_hand, "position", rest.origin + Vector3(0, -0.10, -0.28), 0.12)
	tw.tween_property(_in_hand, "position", rest.origin, 0.28)


# ---------------------------------------------------------------- while it goes on

func work_on(delta: float) -> void:
	if held != "" and game.player.truck:
		put_away()
	if not on():
		return
	var i := info()
	var t := crew.truck
	# The storm lasts as long as the job needs it to.
	if _was_sky >= 0:
		game._weather_t = maxf(game._weather_t, 300.0)
	if held in ["hose", "jet"]:
		_line_t -= delta
		if _line_t <= 0.0:
			_line_t = 0.08
			_reel()
	if not _up:
		return
	for k in i.get("drains", []).size():
		var d: Dictionary = i.drains[k]
		if int(d.rake) <= 0 and int(d.muck) <= 0 and int(d.get("pipe", 0)) <= 0 and float(d.low) < float(d.deep):
			d.low = minf(float(d.deep), float(d.low) + delta * float(d.deep) / (DRAINS if crew.active.kind == "flood" else FALLS))
			_show(k)
	if crew.active.kind == "spill" and int(i.spread) >= SPREADS and float(i.soak) < SOAK:
		i.soak = float(i.soak) + delta
		_paint()
	if crew.active.kind != "flood":
		return
	if i.get("closed", false) and game.main.sky.weather >= SkyDome.RAIN:
		_dry += delta
		if _dry > 25.0:
			_weather(SkyDome.CLOUDY)
	if at_drain() < 0 and not i.get("mud", false):
		i.mud = true
		var r: Vector2 = i.get("reach", Vector2.ZERO)
		crew.active.sheet = [{"e": int(crew.active.edge), "from": r.x + 5.0, "to": r.y - 5.0}]
		crew.lay_sheet("mud")
		GameState.toast.emit("The water is gone, and it left its mud behind. Sweep it up.", "info")
	_wet_t -= delta
	if _wet_t <= 0.0:
		_wet_t = 0.3
		if _loose:
			_stand_right()
		if t.driver and not i.get("closed", false) and depth(t.global_position) > 0.12:
			crew.blame(8, "Drove into the water before the street was closed")


## The hose lies on the road between the truck and the hand, and holds whoever walks too far with it.
func _reel() -> void:
	var from := crew.truck.to_global(Vector3(1.05, 1.30, -0.26))
	var t := crew.truck as VacTruck
	if t:
		var eye := game.player.cam.global_transform
		if held == "hose":
			# From the boom to the top of the tube in the hands.
			t.aim(eye * Vector3(0, -0.1, -0.9))
			var top: Vector3 = _in_hand.global_transform * Vector3(0, 0.62, 0) if is_instance_valid(_in_hand) else eye.origin
			var line := PackedVector3Array()
			var end := t.boom_end()
			for i in 11:
				var u := i / 10.0
				line.append(end.bezier_interpolate(end + Vector3.DOWN * 0.7, top + Vector3.UP * 0.7, top, u))
			_draw_hose(line, 0.10)
			return
		from = t.to_global(VacBody.REEL + Vector3(0, 0.40, -0.32))
	var to: Vector3 = game.player.cam.global_transform * Vector3(0.26, -0.40, 0.10)
	var pts := PackedVector3Array()
	var low := minf(game.player.global_position.y, crew.truck.global_position.y) + 0.07
	for i in 15:
		var u := i / 14.0
		var p := from.lerp(to, u)
		p.y = maxf(low, lerpf(from.y, to.y, u) - 1.6 * sin(PI * clampf(u, 0.0, 1.0)))
		pts.append(p)
	_draw_hose(pts, 0.07 if held == "hose" else 0.020)


func _draw_hose(pts: PackedVector3Array, thick: float) -> void:
	HoseLine.draw(_line.mesh as ImmediateMesh, pts, thick)
	_line.set_meta("hose", [pts, _hue(), thick])


func _hue() -> Color:
	return Color(0.05, 0.05, 0.055) if held == "hose" else Color(0.62, 0.24, 0.04)


## What cars keep clear of: whoever works in the lane, and what is on it.
func obstacles() -> Array:
	if not on() or not _up:
		return []
	match crew.active.kind:
		"spill": return [[crew.active.at, 1.4, true]] if stage() != "" else []
		"drains", "inlets":
			var i := at_drain()
			return [[crew.active.drains[i].at, 1.0, true]] if i >= 0 and game.player.global_position.distance_to(crew.active.drains[i].at) < 6.0 else []
	return []


# ---------------------------------------------------------------- how it stands

func checks() -> Array:
	var i := info()
	match crew.active.kind:
		"drains", "inlets":
			var done: int = i.drains.filter(_done).size()
			return [[("Storm drains running: %d of %d" if crew.active.kind == "drains" else "Storm drains ready for the rain: %d of %d") % [done, i.drains.size()], done == i.drains.size()], ["Tools back on the %s" % crew.truck.called(), tools_back()], ["Boom in its rest, blower off" if crew.truck is VacTruck else "Fan off", crew.truck.stowed()]]
		"spill":
			return [["Oil covered with granules", int(i.spread) >= SPREADS], ["Granules picked up", int(i.left) <= 0], ["Tools back on the %s" % crew.truck.called(), tools_back()], ["Boom in its rest, blower off" if crew.truck is VacTruck else "Fan off", crew.truck.stowed()]]
	var clean: bool = i.get("mud", false) and not crew.route.jobs.any(func(j: Dictionary) -> bool: return crew.route.left(j))
	return [["Both ends of the street closed", i.get("closed", false)], ["Water gone", at_drain() < 0], ["Mud cleaned up: %d%%" % (int(crew.route.progress() * 100.0) if i.get("mud", false) else 0), clean],
		["Street open again", clean and i.up.all(func(u: bool) -> bool: return not u)]]


func card() -> String:
	var i := info()
	match stage():
		"close":
			var b := _left("closed") + _left("barricade")
			var n := _left("ahead")
			return "To set up: %d barricade%s, %d sign%s" % [b, "" if b == 1 else "s", n, "" if n == 1 else "s"]
		"drains":
			if crew.active.kind == "flood":
				return "Water: %d inches deep" % roundi(maxf(0.0, DEEP - float(i.drains[0].low)) / 0.0254)
			return "Drain %d of %d" % [at_drain() + 1, i.drains.size()]
		"soak": return "Soaking in"
		"open": return "To take down: %d" % i.up.count(true)
	return ""


func _left(k: String) -> int:
	return range(crew.active.items.size()).filter(func(i: int) -> bool: return crew.active.items[i].k == k and not info().up[i]).size()


## Up to 40 points for the work itself; what went wrong has been noted as it happened.
func craft() -> float:
	var i := info()
	match crew.active.kind:
		"drains", "inlets": return 40.0 * i.drains.filter(_done).size() / i.drains.size()
		"spill": return 40.0 if int(i.left) <= 0 else 0.0
	return 10.0 + 30.0 * clampf(crew.route.progress() / 0.94, 0.0, 1.0)
