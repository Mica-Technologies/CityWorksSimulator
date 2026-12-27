class_name DirtWork
extends Node3D
## The dirty streets of the city as they are seen: it lays the sheets near the player, one at a time, and takes them away
## again. On a posted sweeping day it also sends the parked cars off. With no job on, it does nothing at all.

const FAR := 130.0

var game: Game
var field: DirtField
var _sheets := {}                    # Vector3i(edge, side, piece) -> DirtSheet
var _late := {}                      # when to try one again whose ground was not there
var _t := 0.0
var _dry_t := 0.0
var _away := {}                      # map square -> [its node, what was changed there]


func _ready() -> void:
	set_process(false)


func on() -> bool:
	return field != null and not field.curbs.is_empty()


## The streets of the city, as SnowField knows them. Made the first time it is needed.
func open() -> DirtField:
	if field == null:
		field = DirtField.new(SnowField.new(game.main.world.net))
	return field


## Something has been laid, or somebody else's has been heard of.
func begin() -> void:
	_bring_cars_back()
	set_process(on())
	_t = 0.0


## Takes away what a job had, and leaves what is somebody else's.
func end(mine: bool) -> void:
	if field == null:
		return
	for k: Vector2i in field.curbs.keys():
		if field.curbs[k].mine == mine:
			drop(k)


func drop(k: Vector2i) -> void:
	field.curbs.erase(k)
	field._last = Vector2i(-1, 0)
	for q: Vector3i in _sheets.keys():
		if Vector2i(q.x, q.y) == k:
			_sheets[q].queue_free()
			_sheets.erase(q)
	_late.clear()
	if field.curbs.is_empty():
		_bring_cars_back()
		set_process(false)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	_near(game.where())
	_send_cars_off()
	_dry_t -= 0.25
	var dry := _dry_t <= 0.0
	if dry:
		_dry_t = 3.0
	for c: DirtField.Curb in field.curbs.values():
		if dry:
			field.dry(c, 7)
		if c.tex:
			DirtSheet.paint(c)


## Which pieces of curb need drawing now. One a turn is made, the nearest first.
func _near(here: Vector3) -> bool:
	var p := Vector2(here.x, here.z)
	var keep := {}
	var best := Vector3i.ZERO
	var least := FAR
	var found := false
	var now := Time.get_ticks_msec()
	for c: DirtField.Curb in field.curbs.values():
		var d: Dictionary = field.edge(c.e)
		if p.distance_to(Vector2(d.pts[0], d.pts[1])) > float(d.len) + FAR:
			continue
		var n := _pieces(c)
		for i in n:
			var far := p.distance_to(TrashRoute.on(d, lerpf(c.s0, c.s1, (i + 0.5) / n))[0])
			if far > FAR:
				continue
			var k := Vector3i(c.e, c.side, i)
			keep[k] = true
			if far < least and not _sheets.has(k) and int(_late.get(k, 0)) < now:
				least = far
				best = k
				found = true
	for k: Vector3i in _sheets.keys():
		if not keep.has(k):
			_sheets[k].queue_free()
			_sheets.erase(k)
	if found:
		var c: DirtField.Curb = field.curbs[Vector2i(best.x, best.y)]
		var s := DirtSheet.new()
		add_child(s)
		if s.lay(c, field, game.main.world, best.z, _pieces(c)):
			_sheets[best] = s
		else:
			_late[best] = now + 1500
			s.queue_free()
		_t = 0.03
	return found


func _pieces(c: DirtField.Curb) -> int:
	return maxi(1, roundi((c.s1 - c.s0) / DirtField.PIECE))


## Everything near the player is drawn before anybody looks: after a jump across the city.
func settle() -> void:
	if not on():
		return
	_late.clear()
	for i in 120:
		if not _near(game.where()):
			break
	_send_cars_off()


# ---------------------------------------------------------------- the parked cars

## The cars parked along one side of a street, from the map: how far along it each stands.
func parked(e: int, side: int) -> Array:
	var d: Dictionary = field.net.edges[e]
	var t := field.index.street(e)
	var out := []
	for v: Vector3 in things_by(d, World.PARKED.map(func(q: String) -> String: return "car_" + q)):
		var q := TrashRoute.beside(d, Vector2(v.x, v.z))
		var x := absf(q[1])
		var curb: float = DirtField.curb_of(field.index, e, side, q[0])
		if (0 if q[1] >= 0.0 else 1) == side and q[0] > t.s0 + 16.0 and q[0] < t.s1 - 16.0 and x > curb - 2.6 and x < curb + 0.3:
			out.append(q[0])
	out.sort()
	return out


## The one or two of them that did not move for the sweeper. The same ones every time, for everybody.
## Where a player is out writing tickets, those are the cars that they found there.
func stayed(e: int, side: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var beats: Dictionary = game.enforcement.street.beats
	for whose: String in beats:
		if whose != CurbWarden.KEY and Vector2i(e, side) in beats[whose].curbs:
			for row: Array in beats[whose].cars:
				var q := TrashRoute.beside(field.net.edges[e], Vector2(row[CurbStreet.AT].x, row[CurbStreet.AT].z))
				if (0 if q[1] >= 0.0 else 1) == side:
					out.append(q[0])
			out.sort()
			return out
	var last := -1e9
	for s: float in parked(e, side):
		if hash(Vector3i(e, side, int(s))) % 9 == 0 and s - last > 45.0:
			out.append(s)
			last = s
	return out


const STANDS := ["tree_maple_a", "tree_maple_b", "tree_oak", "tree_birch", "tree_pine", "hydrant", "light_cobra", "light_acorn"]

var _where := {}                     # map square -> where the map put its parked cars and its storm drains

func _there(k: Vector2i) -> Dictionary:
	if not _where.has(k):
		var out := {}
		var path: String = str(game.main.world.info.dir).path_join("chunks/%d_%d.bin" % [k.x, k.y])
		if FileAccess.file_exists(path):
			var inst := PackFile.open(FileAccess.get_file_as_bytes(path)).instances()
			for kind: String in World.PARKED.map(func(q: String) -> String: return "car_" + q) + ["basin"] + STANDS:
				var data: PackedFloat32Array = inst.get(kind, PackedFloat32Array())
				var l := []
				for i in data.size() / 16:
					l.append(Vector3(data[i * 16 + 3], data[i * 16 + 7], data[i * 16 + 11]))
				out[kind] = l
		_where[k] = out
	return _where[k]


## Whatever of that the map has near a street.
func things_by(d: Dictionary, kinds: Array) -> Array:
	var out := []
	for k: Vector2i in _squares(d):
		for kind: String in kinds:
			out.append_array(_there(k).get(kind, []))
	return out


## Whether nothing that stands beside a street reaches over the curb there. On the inside of a tight bend a tree may.
func clear(e: int, from: float, to: float) -> bool:
	var d: Dictionary = field.net.edges[e]
	for v: Vector3 in things_by(d, STANDS):
		var q := TrashRoute.beside(d, Vector2(v.x, v.z))
		if q[0] > from - 3.0 and q[0] < to + 3.0 and absf(q[1]) < DirtField.curb_of(field.index, e, 0 if q[1] >= 0.0 else 1, q[0]) + 0.15:
			return false
	return true


func _squares(d: Dictionary) -> Array:
	var w: World = game.main.world
	var out := {}
	for i in d.pts.size() / 2:
		for o: Vector2 in [Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 8), Vector2(8, 8)]:
			out[w.key_at(Vector3(d.pts[i * 2] + o.x, 0, d.pts[i * 2 + 1] + o.y))] = true
		if i > 0:
			out[w.key_at(Vector3((d.pts[i * 2] + d.pts[i * 2 - 2]) / 2.0, 0, (d.pts[i * 2 + 1] + d.pts[i * 2 - 1]) / 2.0))] = true
	return out.keys()


## Whether a car that is parked here should have moved.
func _should_go(at: Vector3) -> bool:
	for c: DirtField.Curb in field.curbs.values():
		if not DirtField.KINDS[c.kind].posted:
			continue
		var q := TrashRoute.beside(field.edge(c.e), Vector2(at.x, at.z))
		if (0 if q[1] >= 0.0 else 1) != c.side or q[0] < c.s0 - 1.0 or q[0] > c.s1 + 1.0 or absf(q[1]) > c.at[c.cell(q[0])] + 0.4 or absf(q[1]) < c.at[c.cell(q[0])] - 2.7:
			continue
		return not Array(c.stays).any(func(s: float) -> bool: return absf(s - q[0]) < 1.0)
	return false


## Those that should have moved are gone from the squares near the player: out of the picture and out of the way.
func _send_cars_off() -> void:
	var w: World = game.main.world
	for k: Vector2i in w.near_squares():
		var root := w.near_square(k)
		if _away.has(k) and _away[k][0] == root:
			continue
		var changed := []
		_away[k] = [root, changed]
		if not field.curbs.values().any(func(c: DirtField.Curb) -> bool: return DirtField.KINDS[c.kind].posted and k in _squares(field.edge(c.e))):
			continue
		for kind: String in World.PARKED:
			var mmi: MultiMeshInstance3D = root.get_node_or_null("car_" + kind)
			if mmi == null:
				continue
			var was: PackedFloat32Array = mmi.get_meta("data")
			var data := was.duplicate()
			for i in was.size() / 16:
				var o := i * 16
				var at := Vector3(was[o + 3], was[o + 7], was[o + 11])
				# One that an officer's block has already taken away is theirs to bring back.
				if at.y < -400.0 or not _should_go(at):
					continue
				data[o + 7] = -500.0
				var close: Dictionary = w._close_up
				if close.has([k, kind, i]):
					close.erase([k, kind, i])
					CarView.parked = close.values()
				changed.append([mmi, i, World._placed(was, o), _box(root, at + Vector3(0, 0.78, 0))])
				World._move(mmi, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(at.x, -500.0, at.z)))
			mmi.set_meta("data", data)


## The solid part of a car: [its body, which shape of it].
func _box(root: Node3D, at: Vector3) -> Array:
	for b in root.find_children("*", "StaticBody3D", true, false):
		if not b.has_meta("boxes"):
			continue
		for o: int in (b as StaticBody3D).get_shape_owners():
			if (b as StaticBody3D).shape_owner_get_transform(o).origin.distance_squared_to(at) < 0.05:
				(b as StaticBody3D).shape_owner_set_disabled(o, true)
				return [b, o]
	return []


func _bring_cars_back() -> void:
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
