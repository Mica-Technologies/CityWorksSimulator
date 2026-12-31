class_name CurbStreet
extends Node3D
## The curbs that an officer is working on, as they are seen: the map's own parked cars there give way to ones with plates,
## which come and go. It shows the blocks of every officer in the city, and does nothing at all when there is none.
## CarView draws the cars along with the traffic; only those near the player have a body.

signal bodied(key: String, body: StaticBody3D, row: Array)

const FAR := 420.0                   # metres from which the cars are drawn
const NEAR := 60.0                   # and from which they are solid
enum { ID, KIND, PAINT, AT, YAW, FLAGS, PLATE }
enum { TICKET = 1, LOADING = 2 }

var game: Game
var beats := {}                      # whose -> {curbs: [Vector2i(street, side)], cars: [[id, kind, paint, at, yaw, flags, plate]], bags: [posts]}
var bodies := {}                     # [whose, id] -> its body
var towed := ""                      # plate of the one that this player's tow truck has taken over: until its officer hears of it, it would stand there twice
var _bags := {}                      # number of a post -> what is over its signs
var _away := {}                      # map square -> [its node, what was changed there]
var _stalls := {}                    # map square -> where a car of the map would be in the way
var _t := 0.0
var _list := []                      # the parked ones that are drawn
var _going := []                     # those that have just been driven off: [kind, where, paint, how fast, how far, where it stood, how far it backs up first, 1 with the road on its left]


func _ready() -> void:
	set_process(false)


## Shows a block, or how it is now.
func put(whose: String, beat: Dictionary) -> void:
	var was: Dictionary = beats.get(whose, {})
	beats[whose] = beat
	if was.get("curbs") != beat.curbs:
		_again()
	for k: Array in bodies.keys():
		# One that has changed gets a new body.
		if k[0] == whose and not beat.cars.any(func(c: Array) -> bool: return c == bodies[k].get_meta("row")):
			_unbody(k)
	set_process(true)
	_t = 0.0


func drop(whose: String) -> void:
	if not beats.erase(whose):
		return
	for k: Array in bodies.keys():
		if k[0] == whose:
			_unbody(k)
	_again()
	if beats.is_empty():
		_tick()
		set_process(not _going.is_empty())


## A tow truck here has this one now.
func take(plate: String) -> void:
	towed = plate
	for k: Array in bodies.keys():
		if bodies[k].get_meta("row")[PLATE] == plate:
			# Not at the end of the frame: the car that takes its place is there already, and would be thrown.
			(bodies[k] as StaticBody3D).collision_layer = 0
			_unbody(k)


func _unbody(k: Array) -> void:
	bodies[k].queue_free()
	bodies.erase(k)


static func where(row: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, row[YAW]), row[AT])


## Somebody drives off, for the officer who sent them away: to another player the car is gone at once. The block has no such car any more.
func pull_out(row: Array) -> void:
	var stood := where(row)
	var front := 9.0
	var behind := 9.0
	var left := 1.0
	var others: Array = [game.truck.global_position] if is_instance_valid(game.truck) else []
	for b: Dictionary in beats.values():
		for other: Array in b.get("cars", []):
			if other[ID] != row[ID]:
				others.append(other[AT])
			elif not b.get("curbs", []).is_empty():
				# In a one-way street it may stand at the left curb.
				var e: Dictionary = game.main.world.net.edges[b.curbs[0].x]
				var mid: Vector2 = TrashRoute.on(e, TrashRoute.beside(e, Vector2(row[AT].x, row[AT].z))[0])[0]
				left = -1.0 if (stood.affine_inverse() * Vector3(mid.x, row[AT].y, mid.y)).x > 0.0 else 1.0
	for at: Vector3 in others:
		var q := stood.affine_inverse() * at
		if absf(q.x) < 1.5:
			if q.z < 0.0:
				front = minf(front, -q.z - 5.0)
			else:
				behind = minf(behind, q.z - 5.0)
	# With a car close in front it backs up first, as far as there is room.
	_going.append([row[KIND], stood, Vehicles.PAINT[row[PAINT]], 0.0, 0.0, stood, clampf(minf(4.5 - front, behind - 0.3), 0.0, 4.0), left])


## Out into the lane and away. It is only seen: nobody walks into it before it is gone.
func _roll(delta: float) -> void:
	for q: Array in _going.duplicate():
		if is_instance_valid(game.truck) and q[4] == 0.0:
			# The officer's own truck may stand beside it: then it can't get out until that is gone.
			var by: Vector3 = q[5].affine_inverse() * game.truck.global_position
			if absf(by.x + 2.3 * q[7]) < 2.0 and by.z > -14.0 and by.z < 4.0:
				continue
		if q[6] > 0.0:
			q[6] = maxf(0.0, q[6] - delta * 1.4)
			q[5].origin += q[5].basis.z * delta * 1.4
			q[1] = q[5]
			continue
		q[3] = minf(9.0, q[3] + delta * 2.2)
		q[4] += q[3] * delta
		var u := clampf(q[4] / 7.5, 0.0, 1.0)
		var side := 2.3 * u * u * (3.0 - 2.0 * u)
		q[1] = Transform3D(q[5].basis * Basis(Vector3.UP, q[7] * atan(2.3 * 6.0 * u * (1.0 - u) / 7.5)), q[5] * Vector3(-side * q[7], 0, -q[4]))
		if q[4] > 55.0:
			_going.erase(q)
	if beats.is_empty():
		# The job is over. Whoever is still waiting to get out does so, unless nobody is near to see it.
		_going = _going.filter(func(q: Array) -> bool: return q[1].origin.distance_to(game.player.global_position) < 150.0)
		set_process(not _going.is_empty())
	CarView.curb = _list + _going.map(func(q: Array) -> Array: return q.slice(0, 3))


func _process(delta: float) -> void:
	if not _going.is_empty():
		_roll(delta)
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_tick()


func _tick() -> void:
	_clear_map()
	var w: World = game.main.world
	var eye := game.where()
	var list := []
	var near := {}
	var bags := {}
	for whose: String in beats:
		for row: Array in beats[whose].cars:
			if row[PLATE] == towed and towed != "":
				continue
			var far: float = eye.distance_to(row[AT])
			if far > FAR or w.near_square(w.key_at(row[AT])) == null:
				continue
			list.append([row[KIND], where(row), Vehicles.PAINT[row[PAINT]]])
			if far < NEAR or bodies.has([whose, row[ID]]) and far < NEAR + 10.0:
				near[[whose, row[ID]]] = row
		var posts := CurbRules.of(w.info.dir).posts
		for i: int in beats[whose].bags:
			if i < posts.size() and Vector3(posts[i].p[0], posts[i].p[1], posts[i].p[2]).distance_to(eye) < NEAR * 2.0:
				bags[i] = posts[i]
	_list = list
	CarView.curb = _list + _going.map(func(q: Array) -> Array: return q.slice(0, 3))
	for k: Array in bodies.keys():
		if not near.has(k):
			_unbody(k)
	for k: Array in near:
		if not bodies.has(k):
			bodies[k] = _body(near[k])
			bodied.emit(k[0], bodies[k], near[k])
	for i: int in _bags.keys():
		if not bags.has(i):
			_bags[i].queue_free()
			_bags.erase(i)
	for i: int in bags:
		if not _bags.has(i):
			_bags[i] = _bag(bags[i])


func _body(row: Array) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.set_meta("row", row)
	var long: float = Vehicles.LENGTH[row[KIND]]
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.86, 1.5, long)
	cs.shape = box
	cs.position.y = 0.78
	b.add_child(cs)
	add_child(b)
	b.global_transform = where(row)
	if int(row[FLAGS]) & (TICKET | LOADING):
		var s := Solid.new()
		if int(row[FLAGS]) & TICKET:
			# An envelope under the wiper, on the driver's side.
			s.box(Transform3D(Basis(Vector3.RIGHT, -1.0 if row[KIND] == "van" else -0.62), Vector3(-0.38, 1.06 if row[KIND] in ["sedan"] else 1.24, -long * 0.17 if row[KIND] != "van" else -long * 0.36)), Vector3(0.12, 0.004, 0.055), "#e8902a:0.7", 0.0)
		if int(row[FLAGS]) & LOADING:
			for q: Array in [[Vector3(0.5, 0.2, 0.5), 0.2], [Vector3(-0.1, 0.16, 0.7), 0.16], [Vector3(0.45, 0.54, 0.48), 0.14]]:
				s.box(q[0] + Vector3(0, 0, long / 2.0), Vector3(q[1] * 1.2, q[1], q[1]), "#9a7448:0.9", 0.004)
		s.node(b, 0.1)
	return b


## A black bag over the signs of a post, as crews do when a sign is not to count. This one nobody has ordered.
func _bag(post: Dictionary) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var lo := INF
	var hi := -INF
	for h: Array in post.hung:
		lo = minf(lo, h[1])
		hi = maxf(hi, h[1])
	var s := Solid.new()
	s.box(Vector3(0, (lo + hi) / 2.0, -0.02), Vector3(0.24, (hi - lo) / 2.0 + 0.30, 0.05), "black", 0.04)
	s.box(Vector3(0, lo - 0.36, -0.01), Vector3(0.07, 0.08, 0.05), "black", 0.02)
	s.node(n, 0.1)
	n.global_transform = Transform3D(Basis.looking_at(Vector3(post.f[0], 0, post.f[1]), Vector3.UP), Vector3(post.p[0], post.p[1], post.p[2]))
	return n


# ---------------------------------------------------------------- the map's own cars

func _again() -> void:
	_bring_back()
	# Those that had moved for a sweeper stay gone.
	if game.sweep.work.on():
		game.sweep.work.begin()
	_stalls.clear()
	var w: World = game.main.world
	var rules := CurbRules.of(w.info.dir)
	for beat: Dictionary in beats.values():
		for k: Vector2i in beat.curbs:
			for q: Dictionary in rules.curbs[k].stalls if rules.curbs.has(k) else []:
				if q.has("car"):
					var p := CurbRules.at(w.net.edges[k.x], k, (q.s[0] + q.s[1]) / 2.0, q.x, q.y)
					_stalls.get_or_add(w.key_at(p), []).append(Vector2(p.x, p.z))


## Takes the map's cars in those stalls out of the picture and out of the way, in every square as it comes in. Whoever else
## hides cars does it the same way, far below the ground: one that is already there is left alone.
func _clear_map() -> void:
	var w: World = game.main.world
	for sq: Vector2i in _stalls:
		var root := w.near_square(sq)
		if root == null:
			continue
		if not _away.has(sq) or _away[sq][0] != root:
			_away[sq] = [root, []]
		for kind: String in World.PARKED:
			var mmi: MultiMeshInstance3D = root.get_node_or_null("car_" + kind)
			if mmi == null:
				continue
			var data: PackedFloat32Array = mmi.get_meta("data")
			var changed := false
			for i in data.size() / 16:
				var o := i * 16
				if data[o + 7] < -400.0:
					continue
				var at := Vector3(data[o + 3], data[o + 7], data[o + 11])
				if not _stalls[sq].any(func(p: Vector2) -> bool: return absf(p.x - at.x) < 0.8 and absf(p.y - at.z) < 0.8):
					continue
				if w._close_up.erase([sq, kind, i]):
					CarView.parked = w._close_up.values()
				_away[sq][1].append([mmi, i, World._placed(data, o), _box(root, at + Vector3(0, 0.78, 0))])
				World._move(mmi, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(at.x, -500.0, at.z)))
				data[o + 7] = -500.0
				changed = true
			if changed:
				mmi.set_meta("data", data)


## The solid part of a car: [its body, which shape of it].
func _box(root: Node3D, at: Vector3) -> Array:
	for b in root.get_children():
		if b is StaticBody3D and b.has_meta("boxes"):
			for o: int in b.get_shape_owners():
				if b.shape_owner_get_transform(o).origin.distance_squared_to(at) < 0.05:
					b.shape_owner_set_disabled(o, true)
					return [b, o]
	return []


func _bring_back() -> void:
	for q: Array in _away.values():
		if not is_instance_valid(q[0]):
			continue
		for c: Array in q[1]:
			if not is_instance_valid(c[0]):
				continue          # its square is being taken away, one piece after the other
			var mmi: MultiMeshInstance3D = c[0]
			var data: PackedFloat32Array = mmi.get_meta("data")
			data[int(c[1]) * 16 + 7] = (c[2] as Transform3D).origin.y
			mmi.set_meta("data", data)
			World._move(mmi, c[1], c[2])
			if not c[3].is_empty() and is_instance_valid(c[3][0]):
				(c[3][0] as StaticBody3D).shape_owner_set_disabled(c[3][1], false)
	_away.clear()
	# They are looked for again even if the player has not moved.
	game.main.world._park_eye = Vector3.INF


# ---------------------------------------------------------------- what others hear of it

## Whether what another computer says is a block that can be shown.
static func fits(v: Variant, w: World) -> bool:
	if not (v is Dictionary and v.get("curbs") is Array and v.get("cars") is Array and v.get("bags") is Array and v.curbs.size() <= 8 and v.cars.size() <= 80 and v.bags.size() <= 8):
		return false
	if v.has("man") and (v.curbs.size() != 1 or not CurbWarden.fits(v.man)):
		return false
	return v.curbs.all(func(k: Variant) -> bool: return k is Vector2i and k.x >= 0 and k.x < w.net.edges.size() and k.y in [0, 1]) \
		and v.bags.all(func(i: Variant) -> bool: return Fit.whole(i, 0, 1 << 20)) \
		and v.cars.all(func(c: Variant) -> bool: return c is Array and c.size() == 7 and Fit.word(c[ID], 8) and c[KIND] is String and c[KIND] in World.PARKED and Fit.whole(c[PAINT], 0, Vehicles.PAINT.size() - 1) and Fit.spot(c[AT]) and Fit.num(c[YAW], -10, 10) and Fit.whole(c[FLAGS], 0, 3) and Fit.word(c[PLATE], 10))
