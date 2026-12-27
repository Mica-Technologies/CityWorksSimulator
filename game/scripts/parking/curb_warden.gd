class_name CurbWarden
extends Node3D
## The city's own parking officer. While no player does that work, one walks a block near the player now and then, looks at
## each parked car and leaves a ticket on those that have earned one. On cleaning day it is a block that is being swept.
##
## The block is one of CurbStreet's, under KEY, and `man` in it says how the officer goes: when they set out, and where they stop
## for how long. Where they are follows from the clock alone, so everybody in a company sees the same. The host's computer
## chooses the blocks. With nobody out this is one count of seconds a frame.

const KEY := "city"
const PACE := 1.2                    # metres a second
const LOOK := 2.5                    # seconds at a car that is all right
const WRITE := 11.0                  # and at one that is not
const NEAR := [45.0, 170.0]          # how far off the block may be, and its end where they come from
const GONE := 75.0                   # out of sight they need not stay
const REST := [90.0, 240.0]          # seconds from one block to the next

var game: Game
var street: CurbStreet
var wait := 40.0
var who: Human
var ask: Usable
var _of := 0                         # which officer that is
var _at := {}                        # curb -> its middle, for all that have cars to look at
var _rows := []                      # the cars, with their tickets once they are written
var _bad := {}                       # id of a car -> what is wrong with it
var _done := 0
var _ahead := false                  # whether a sweeper had the block on its sheet when the officer set out
var _look_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(g: Game, s: CurbStreet) -> void:
	game = g
	street = s
	_rng.randomize()


func leads() -> bool:
	return not Party.on or Party.host


func _process(delta: float) -> void:
	var beat: Dictionary = street.beats.get(KEY, {})
	if beat.is_empty():
		if who:
			_nobody()
		wait -= delta
		if wait <= 0.0:
			wait = 5.0
			if leads() and _may() and set_out():
				wait = 0.0
		return
	var t := gone(beat)
	_walk(beat, t, delta)
	if leads():
		_lead(beat, t)


## Seconds since the officer set out.
func gone(beat: Dictionary) -> float:
	return fposmod(game.signals.clock - float(beat.man.from), 86400.0)


## Whether the city's officer is wanted: not where a player does the work.
func _may() -> bool:
	return street.beats.is_empty() and game.started and game.crew != game.enforcement and not (Party.on and Party.first("parking", true) > 0)


# ---------------------------------------------------------------- choosing a block

## Sends somebody out near the player. False when there is no block for it now.
func set_out(only := Vector2i(-1, -1)) -> bool:
	var rules := game.enforcement.rules
	if rules == null or rules.curbs.is_empty():
		return false
	if _at.is_empty():
		for k: Vector2i in rules.curbs:
			if rules.curbs[k].stalls.size() > 4:
				_at[k] = _middle(k)
	var here := game.where()
	var l: Array = [only] if only.x >= 0 else _at.keys().filter(func(k: Vector2i) -> bool: return here.distance_squared_to(_at[k]) < NEAR[1] * NEAR[1])
	# Where somebody sweeps they come first.
	var swept: Array = load(ParkingTrade.SWEEP).on_route(game) if ResourceLoader.exists(ParkingTrade.SWEEP) else []
	for i in range(l.size() - 1, 0, -1):
		var n := _rng.randi() % (i + 1)
		var q: Variant = l[i]
		l[i] = l[n]
		l[n] = q
	l.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return p in swept and q not in swept)
	for k: Vector2i in l.slice(0, 6):
		_ahead = k in swept
		if _begin(k):
			return true
	return false


## The middle of a block, at the curb.
func _middle(k: Vector2i) -> Vector3:
	var e: Dictionary = game.main.world.net.edges[k.x]
	var c := game.enforcement.rules.curb(k, float(e.len) / 2.0)
	return CurbRules.at(e, k, float(e.len) / 2.0, c.x, c.y)


## Whether somebody tows a car on a block, or is about to. The officer's cars would stand where the truck has to be.
func _towed(k: Vector2i) -> bool:
	var far := float(game.main.world.net.edges[k.x].len) / 2.0 + 45.0
	var mid := _middle(k)
	if game.crew == game.tow and not game.tow.active.is_empty() and game.tow.spot(game.tow.active).at.distance_to(mid) < far:
		return true
	return Party.on and Party.mates.keys().any(func(id: int) -> bool: return Party.who.get(id, {}).get("trade", "") == "tow" and Party.mates[id].place().distance_to(mid) < far)


## The officer goes home at once and takes the block along: the map's own cars stand there again.
func leave() -> void:
	street.drop(KEY)
	_nobody()
	wait = _rng.randf_range(REST[0], REST[1])


func _begin(k: Vector2i) -> bool:
	if _towed(k):
		return false
	var world: World = game.main.world
	var e: Dictionary = world.net.edges[k.x]
	var t: float = game.desk.day() * 1440.0 + game.signals.clock / 60.0
	var d := CurbDeal.make(world, _rng)
	d.key = k
	d.now = t
	_park(d, k)
	# Most have moved for the sweeper. The one or two left are who the officer comes for.
	if d.cars.size() < (1 if _ahead else 3):
		return false
	var swept := ParkingTrade.off(game) == ""
	var held := false
	for i in d.cars.size():
		var c: Dictionary = d.cars[i]
		c.id = "w%d" % i
		var limit := d.rules.limit_at(c, t)
		held = held or limit > 0.0 or c.has("paid") or "clean" in d.rules.wrongs(c, t, [], swept)
		if _rng.randf() < 0.25:
			if limit > 0.0:
				c.from = t - limit - 20.0
			elif c.has("paid"):
				c.paid = t - 15.0
	if not held:
		return false
	# From the end that is farther off.
	d.cars.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.s < q.s)
	var ends := [maxf(6.0, float(d.cars[0].s) - 14.0), minf(float(e.len) - 6.0, float(d.cars[-1].s) + 14.0)]
	var here := game.where()
	var a := _spot(k, ends[0], 1.6)
	var b := _spot(k, ends[1], 1.6)
	if a.distance_to(here) < b.distance_to(here):
		ends.reverse()
		d.cars.reverse()
		a = b
	if a.distance_to(here) < NEAR[0] or world.near_square(world.key_at(a)) == null:
		return false
	# The stretch of sidewalk has to be free, nearer to the curb or farther from it.
	var out := 0.0
	for o: float in [1.5, 1.8, 2.1, 1.2]:
		if open_way(k, ends, o):
			out = o
			break
	if out == 0.0:
		return false
	_rows = []
	_bad = {}
	_done = 0
	var plan := [[ends[0], out, 0.0, ""]]
	for c: Dictionary in d.cars:
		var at := CurbRules.stands(e, c)
		_rows.append([c.id, c.kind, int(c.paint), at.origin, at.basis.get_euler().y, 0, c.plate])
		var w := d.rules.wrongs(c, t, [], swept)
		if not w.is_empty():
			_bad[c.id] = w[0]
		plan.append([float(c.s), out, WRITE if w else LOOK, c.id])
	plan.append([ends[1], out, 0.0, ""])
	street.put(KEY, {"curbs": [k], "cars": _rows.duplicate(true), "bags": [], "man": {"from": game.signals.clock, "who": _rng.randi() % 100000, "plan": plan}})
	return true


## The cars that stand there now: those of the map that nobody has sent away.
func _park(d: CurbDeal, k: Vector2i) -> void:
	var world: World = game.main.world
	var b: Dictionary = d.rules.curbs[k]
	for i in b.stalls.size():
		var q: Dictionary = b.stalls[i]
		if not q.has("car"):
			continue
		var p := CurbRules.at(world.net.edges[k.x], k, d._mid(b, i), q.x, q.y)
		var root: Node3D = world.near_square(world.key_at(p))
		if root == null:
			continue
		for kind: String in World.PARKED:
			var mmi: MultiMeshInstance3D = root.get_node_or_null("car_" + kind)
			if mmi == null:
				continue
			var v: PackedFloat32Array = mmi.get_meta("data")
			for o in range(0, v.size(), 16):
				if absf(v[o + 3] - p.x) < 0.8 and absf(v[o + 11] - p.z) < 0.8 and v[o + 7] > -400.0:
					d._park(i, [kind, CurbDeal.paint_of(Color(v[o + 12], v[o + 13], v[o + 14]))])


func _spot(k: Vector2i, s: float, out: float) -> Vector3:
	var c := game.enforcement.rules.curb(k, s)
	return CurbRules.at(game.main.world.net.edges[k.x], k, s, c.x + out, c.y)


## Whether somebody can walk from one place to the other without meeting a pole, a tree or a wall.
func open_way(k: Vector2i, ends: Array, out: float) -> bool:
	var space := get_world_3d().direct_space_state
	var n := maxi(1, int(absf(ends[1] - ends[0]) / 6.0))
	for i in n:
		var p := _spot(k, lerpf(ends[0], ends[1], float(i) / n), out) + Vector3(0, 1.0, 0)
		var q := _spot(k, lerpf(ends[0], ends[1], float(i + 1) / n), out) + Vector3(0, 1.0, 0)
		var side := (q - p).cross(Vector3.UP).normalized() * 0.22
		for g: float in [-1.0, 1.0]:
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + side * g, q + side * g, 1)).is_empty():
				return false
	return true


# ---------------------------------------------------------------- on the way

## Where the officer is after so many seconds: [how far along the street, how far from the curb, the car they stand at or
## "", seconds spent there, seconds they stay, 1 or -1: which way they go].
static func place(plan: Array, t: float) -> Array:
	var way := 1.0 if plan[-1][0] >= plan[0][0] else -1.0
	var left := t
	for i in plan.size():
		var q: Array = plan[i]
		if left < q[2]:
			return [q[0], q[1], q[3], left, q[2], way]
		left -= q[2]
		if i + 1 < plan.size():
			var far := absf(plan[i + 1][0] - q[0])
			if left < far / PACE:
				return [q[0] + way * left * PACE, q[1], "", 0.0, 0.0, way]
			left -= far / PACE
	return [plan[-1][0], plan[-1][1], "", 0.0, 0.0, 0.0]


static func takes(plan: Array) -> float:
	var out := absf(plan[-1][0] - plan[0][0]) / PACE
	for q: Array in plan:
		out += q[2]
	return out


func _walk(beat: Dictionary, t: float, delta: float) -> void:
	var k: Vector2i = beat.curbs[0]
	var n := place(beat.man.plan, t)
	if who == null or _of != int(beat.man.who):
		_nobody()
		_of = int(beat.man.who)
		who = Human.make(_of, "traffic")
		add_child(who)
		who.global_position = _spot(k, n[0], n[1])
		ask = Usable.make(who, Vector3(0, 1.1, 0), Vector3(0.6, 1.6, 0.6), "Parking officer", _says, "Ask how it's going")
	var at := _spot(k, n[0], n[1])
	var was := who.global_position
	at.y = game.main.world.ground(at, at.y, at.y + 1.6) if at.distance_squared_to(game.where()) < 3600.0 else at.y
	who.global_position = at if was.distance_to(at) > 3.0 else was.lerp(at, minf(1.0, delta * 10.0))
	var ahead := _spot(k, n[0] + (n[5] if n[5] != 0.0 else 1.0), n[1]) - at
	if n[2] != "" or n[5] == 0.0:
		# Turned to the car, or to the street.
		ahead = _spot(k, n[0], 0.0) - at
	ahead.y = 0.0
	if ahead.length() > 0.01:
		who.basis = who.basis.slerp(Basis.looking_at(ahead.normalized(), Vector3.UP), minf(1.0, delta * 7.0)).orthonormalized()
	if n[2] != "" or n[5] == 0.0:
		# The reader is held like a telephone.
		who.phone = true
		who.stand(delta)
	else:
		who.phone = false
		who.walk(PACE, delta)


## Writes the tickets when their time has come, and calls it a day.
func _lead(beat: Dictionary, t: float) -> void:
	var plan: Array = beat.man.plan
	var k: Vector2i = beat.curbs[0]
	var here := game.where()
	_look_t -= get_process_delta_time()
	if _look_t <= 0.0:
		_look_t = 1.0
		if not _ahead and ResourceLoader.exists(ParkingTrade.SWEEP) and k in load(ParkingTrade.SWEEP).on_route(game):
			# A sweeper has taken up this street, and most of these cars move. The officer looks again at who is left.
			street.drop(KEY)
			wait = 3.0
			return
	var end := _spot(k, place(plan, t)[0], 1.5)
	if t > takes(plan) + 600.0 or here.distance_to(_middle(k)) > CurbStreet.FAR or t > takes(plan) and end.distance_to(here) > GONE or not _sole():
		leave()
		return
	if _every_second() and _towed(k):
		leave()
		return
	var n := 0
	var spent := 0.0
	for i in plan.size() - 1:
		spent += plan[i][2] + (absf(plan[i][0] - plan[i - 1][0]) / PACE if i > 0 else 0.0)
		n += int(plan[i][3] != "" and t > spent - 1.5)
	if n > _done:
		var new := false
		for i in range(_done, n):
			if _bad.has(_rows[i][CurbStreet.ID]):
				_rows[i][CurbStreet.FLAGS] = CurbStreet.TICKET
				new = true
		_done = n
		if new:
			var b := beat.duplicate()
			b.cars = _rows.duplicate(true)
			street.put(KEY, b)


var _looked := 0

func _every_second() -> bool:
	if Time.get_ticks_msec() - _looked < 1000:
		return false
	_looked = Time.get_ticks_msec()
	return true


## A player who takes up the work has the street to themselves.
func _sole() -> bool:
	return street.beats.size() == 1 and game.crew != game.enforcement and not (Party.on and Party.first("parking", true) > 0)


func _nobody() -> void:
	if who:
		who.queue_free()
	who = null
	ask = null


func _says() -> void:
	var beat: Dictionary = street.beats.get(KEY, {})
	if beat.is_empty():
		return
	var n: int = beat.cars.filter(func(c: Array) -> bool: return int(c[CurbStreet.FLAGS]) & CurbStreet.TICKET != 0).size()
	var name_: String = game.main.world.net.edges[beat.curbs[0].x].name
	GameState.toast.emit("Parking officer: \"%s\"" % (["Nobody on %s has a ticket from me yet. Let's hope it stays that way." % name_, "One ticket on %s so far. The rest are fine." % name_][n] if n < 2 else "That's %d tickets on %s so far." % [n, name_]), "info")


## Whether what another computer says of an officer can be shown.
static func fits(v: Variant) -> bool:
	return v is Dictionary and Fit.num(v.get("from"), 0, 86400) and Fit.whole(v.get("who"), 0, 1 << 30) and v.get("plan") is Array and v.plan.size() >= 2 and v.plan.size() <= 90 \
		and v.plan.all(func(q: Variant) -> bool: return q is Array and q.size() == 4 and Fit.num(q[0], 0, 5000) and Fit.num(q[1], -10, 10) and Fit.num(q[2], 0, 60) and Fit.word(q[3], 8))
