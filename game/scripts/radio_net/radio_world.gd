class_name RadioWorld
extends Node3D
## The city's radio system as it stands in the city: the five sites with their towers, the gravel way up to
## each, the stairs to the one on a roof, and who is on the air. What the dispatcher says goes through the
## system's sites, so a site that is down leaves its part of the city without a voice.

const CONSOLE := 7109001            # the dispatcher's own radio
const MINE := 7100900               # and the technician's
const CHANNEL := {"Police": 1001, "Fire": 2001, "City works": 4001}
const TRACK := 1.9                  # half the width of the way up

var game: Game
var trade_id := "radio"             # whose hands open the doors to the roof
var net := RadioNet.new()
var ready_ := false                 # the map has radio sites
var sites := {}                     # id -> SiteArt
var units := {}                     # what the dispatcher calls a vehicle -> its radio's number
var _reach := {}                    # places asked about a moment ago -> how well a radio does there
var _reach_t := 0
var stairs := {}                    # of the roof site: {street, roof}, where a person stands at either end
var lifts := {}                     # the doors at either end: {street, roof}, what a hand points at
var _tracks := {}
var _awake := false
var _t := 0.0
var _talking: Array = []            # [number, seconds left]
var _sets := {}                     # how each radio and repeater was when all was well
var _plain := {}


func setup(g: Game) -> void:
	game = g
	ready_ = net.setup(game.main.map.dir)
	if not ready_:
		return
	for s in net.sites:
		var a := SiteArt.build(net, s.id)
		add_child(a)
		sites[s.id] = a
		var l := SiteArt.LOT + 1.5
		if s.kind != "roof":
			game.main.world.grass.bare.append(Rect2(s.pos.x - l, s.pos.z - l, l * 2.0, l * 2.0))
			var way := _way(a)
			game.main.world.grass.bare.append(Rect2(Vector2(way[0].x, way[0].z), Vector2.ZERO).expand(Vector2(way[1].x, way[1].z)).grow(TRACK + 0.3))
	net.enroll(CONSOLE, "DISPATCH", "all")
	net.enroll(MINE, Maps.short("radio", "City Radio Shop"), "shop")
	_crews()
	remember()
	game.air.reach = reach
	game.air.desk.sent.connect(_carry)
	wake(false)


## The city's own radios: one in every vehicle the dispatcher speaks to, and a portable for each crew.
func _crews() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PhraseBank.DIR.path_join("phrases.json")))
	var list: Dictionary = d.channels if d is Dictionary else {"Police": {"units": {"Unit 12": "", "Unit 14": ""}}, "Fire": {"units": {"Engine 1": "", "Engine 4": ""}}, "City works": {"units": {"Signal 1": "", "Line 5": ""}}}
	var n := 0
	for c: String in list:
		var use: String = {"Police": "police", "Fire": "fire"}.get(c, "works")
		for u: String in list[c].units:
			n += 1
			units[u] = 7100400 + n
			net.enroll(7100400 + n, u.to_upper(), use, CHANNEL.get(c, 0))
			net.fit_in(7100400 + n)
			net.enroll(7100500 + n, u.to_upper() + " P", use, CHANNEL.get(c, 0))
			var at := Vector3(sin(n * 2.4) * (500.0 + n * 90.0), 0, cos(n * 2.4) * (500.0 + n * 90.0))
			for k: int in [7100400 + n, 7100500 + n]:
				net.move(k, at + Vector3(0, net.height_at(at.x, at.z) + 1.5, 0), "", 0.0 if k < 7100500 else RadioNet.BODY)


## The parts can be worked on only while the radio technician is at work.
func wake(on: bool) -> void:
	_awake = on
	for a: SiteArt in sites.values():
		for u: Usable in a.uses.values():
			u.collision_layer = Usable.LAYER if on else 0


# ---------------------------------------------------------------- with others in the city

## What is not as it was built: "site.part" -> that part of the site's record, and the radios and repeaters.
func shared(name_: String) -> Array:
	return [[name_ + ".sites", _parts, _part, false, like, _part_fits],
		[name_ + ".radios", _odd_sets, _set_to, false, Callable(), func(k: Variant, v: Variant) -> bool: return _sets.has(k) and (v == null or Fit.like(v, _sets[k]))],
		[name_ + ".repeaters", _odd_plain, _plain_to, false, Callable(), func(k: Variant, v: Variant) -> bool: return _plain.has(k) and (v == null or Fit.like(v, _plain[k]))]]


## A part that a site has, made as it is when all is well there.
func _part_fits(key: Variant, v: Variant) -> bool:
	if not key is String:
		return false
	if key == "net.control":
		return v == null or Fit.whole(v, 1, 32)
	if key == "net.core":
		return v == null or v is bool
	var s := net.site(key.get_slice(".", 0)) if ready_ else null
	var k: String = key.get_slice(".", 1)
	if s == null or key.get_slice_count(".") != 2:
		return false
	if k == "locked":
		return v == null or v is Dictionary and v.size() <= 40 and v.keys().all(func(i: Variant) -> bool: return i is int and v[i] is bool)
	return s.good.has(k) and (v == null or Fit.like(v, s.good[k], k))


## A part of a site's record without what creeps by itself: batteries drain and rooms warm up all the time.
static func like(_k: Variant, v: Variant) -> Variant:
	if not v is Dictionary:
		return v
	var out: Dictionary = v
	for q: Array in [["dc", 1.0], ["charge", 0.1], ["temp", 5.0], ["hours", 1.0], ["delay", 3.0], ["fuel", 0.1], ["cranked", 1e6]]:
		if v.has(q[0]):
			if is_same(out, v):
				out = v.duplicate()
			out[q[0]] = snappedf(float(v[q[0]]), q[1])
	return out


func _parts() -> Dictionary:
	var out := {}
	if not ready_:
		return out
	for s in net.sites:
		for k: String in s.rec:
			if hash(like(k, s.rec[k])) != hash(like(k, s.good.get(k))):
				out["%s.%s" % [s.id, k]] = s.rec[k]
		if not s.locked.is_empty():
			out[s.id + ".locked"] = s.locked
	if net.control != 1:
		out["net.control"] = net.control
	if not net.core:
		out["net.core"] = false
	return out


func _part(key: String, v: Variant) -> void:
	var id := key.get_slice(".", 0)
	var k := key.get_slice(".", 1)
	var s := net.site(id)
	if id == "net":
		if k == "control":
			net.control = 1 if v == null else int(v)
		else:
			net.core = v == null
	elif s == null:
		return
	elif k == "locked":
		s.locked.clear()
		if v != null:
			s.locked.merge(v)
	elif v == null:
		s.renew(k)
	else:
		s.rec[k] = v
	net.refresh()
	for a: SiteArt in sites.values():
		if a.site == s or s == null:
			a.stand_as()


## How the radios and repeaters are when all is well. The console and the shop's own radio are each player's own.
func remember() -> void:
	for n: int in net.radios:
		if n not in [CONSOLE, MINE]:
			_sets[n] = _set_of(n)
	for k: String in net.repeaters:
		_plain[k] = net.repeaters[k].duplicate(true)


func _set_of(n: int) -> Dictionary:
	var out := {}
	for k: String in ["plug", "dead", "stuck", "known", "allowed", "freq_err", "car"]:
		if net.radios[n].has(k):
			out[k] = net.radios[n][k]
	return out.duplicate(true)


func _odd_sets() -> Dictionary:
	var out := {}
	for n: int in _sets:
		var now := _set_of(n)
		if hash(now) != hash(_sets[n]):
			out[n] = now
	return out


func _set_to(n: int, v: Variant) -> void:
	if _sets.has(n):
		net.radios[n].merge(_sets[n].duplicate(true) if v == null else v, true)


func _odd_plain() -> Dictionary:
	var out := {}
	for k: String in _plain:
		if hash(net.repeaters[k]) != hash(_plain[k]):
			out[k] = net.repeaters[k]
	return out


func _plain_to(k: String, v: Variant) -> void:
	if _plain.has(k):
		net.repeaters[k] = _plain[k].duplicate(true) if v == null else v


# ---------------------------------------------------------------- on the air

## How well a portable does at a place, 0 to 1, whatever the player's trade. The channel is one of the
## dispatcher's: a site that has lost its link sends none of them, since the dispatcher is not at that site.
## Voices ask many times a second, so an answer holds for half a second within a few metres.
func reach(at: Vector3, channel: String) -> float:
	var now := Time.get_ticks_msec()
	if now - _reach_t > 500:
		_reach.clear()
		_reach_t = now
	var key := [channel, Vector3i((at / 4.0).round())]
	if not _reach.has(key):
		var p := game.player
		var inside: bool = p.fire_world != null and p.fire_world.here and at.distance_to(p.global_position) < 4.0
		var st := net.strength(at, "shop" if inside else "")
		_reach[key] = 0.0 if st.site == "" or not net.wide(net.site(st.site)) else clampf(1.0 - float(st.bits) * 7.0, 0.0, 1.0)
	return _reach[key]


## Something the dispatcher or a crew says asks the system for a channel, so the stations at the sites key up.
func _carry(tx: Dictionary) -> void:
	var who: int = units.get(tx.who, CONSOLE)
	var r := net.key_up(who, CHANNEL.get(tx.talkgroup, 1001))
	if r.result != "granted":
		return
	_talking.append([who, float(tx.seconds)])


## A radio tried on the air: {ok, say}. The dispatcher answers a crew's call sign aloud.
func check(number: int, at: Vector3, indoors := "") -> Dictionary:
	net.move(number, at, indoors, net.radios[number].body)
	var r: Dictionary = net.radios[number]
	if r.dead or r.has("car") and not r.car.fuse:
		return {"ok": false, "say": "Nothing. The radio is dead."}
	var plain: bool = not r.plug.plain.is_empty() and r.use == "works"
	if plain:
		var o := net.open_repeater("works", r.plug.plain[0], at, indoors)
		if o.result != "open":
			return {"ok": false, "say": "You talk, but the repeater ignores you."}
	var k := net.key_up(number)
	play({"granted": "permit", "busy": "busy", "denied": "denied"}.get(k.result, "out_of_range"))
	if k.result != "granted":
		return {"ok": false, "say": {"denied": "A low tone: the system says no.", "busy": "Busy. Try again in a moment."}.get(k.result, "OUT OF RANGE, or NO SYSTEM. Nothing answers.")}
	net.key_down(number)
	var st := net.strength(at, indoors, net._worn(r), 0, r.watts)
	var unit: Variant = units.find_key(number if units.values().has(number) else number - 100)
	if unit != null and game.started:
		game.air.desk.radio_check(unit)
	return {"ok": true, "level": st.back, "say": "Three short beeps. Dispatch: \"%s, loud and clear.\"" % r.plug.alias.capitalize()}


func play(tone: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := AudioStreamPlayer.new()
	p.stream = RadioVoice.stream(RadioVoice.tone(tone))
	p.volume_db = -12.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _process(delta: float) -> void:
	if not ready_ or not game.started:
		return
	for t: Array in _talking.duplicate():
		t[1] -= delta
		if t[1] <= 0.0:
			net.key_down(t[0])
			_talking.erase(t)
	# Twice a second, by all the time that has gone by: a slow computer must not slow the network down.
	_t += delta
	if _t < 0.5:
		return
	var dt := _t
	_t = 0.0
	if _awake:
		net.tick(dt, game.signals.clock / 3600.0)
		var p := game.player.global_position
		net.move(MINE, p, "shop" if game.player.fire_world and game.player.fire_world.here else "")
	for id: String in sites:
		ground_work(id)


## Minutes that go by without the player watching: in steps of half a minute, or longer ones for a long wait.
func go_on(minutes: float) -> void:
	if not ready_:
		return
	var n := clampi(ceili(minutes * 2.0), 1, 60)
	for i in n:
		net.tick(minutes * 60.0 / n, game.signals.clock / 3600.0)


# ---------------------------------------------------------------- how to get there

## From the gate to the road.
func _way(a: SiteArt) -> Array[Vector3]:
	var from := a.to_global(Vector3(0, 0, -SiteArt.LOT - 0.4))
	return [from, a.to_global(Vector3(0, 0, -clampf(_road(a), 24.0, 90.0)))]


func _road(a: SiteArt) -> float:
	return float(a.site.rec.yard.get("road", 62.0))


## Lays the gravel way, or finds the door to the roof, once the ground there is up.
func ground_work(id: String) -> bool:
	if _tracks.has(id):
		return true
	var a: SiteArt = sites[id]
	var f: Vector3 = game.main.world.focus
	if Vector2(f.x - a.site.pos.x, f.z - a.site.pos.z).length() > 260.0 or not game.main.world.settled(1):
		return false
	_tracks[id] = _stairs(a) if a.site.kind == "roof" else _track(a)
	return true


func _track(a: SiteArt) -> Node3D:
	var way := _way(a)
	var on: Vector3 = (way[1] - way[0])
	var long := Vector2(on.x, on.z).length()
	on.y = 0.0
	on = on.normalized()
	var side := on.cross(Vector3.UP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	var d := 0.0
	var pad: float = a.site.pos.y
	while d <= long:
		var c := way[0] + on * d
		var row: Array = []
		for w: float in [-TRACK - 0.5, -TRACK, 0.0, TRACK, TRACK + 0.5]:
			var p := c + side * w
			var y: float = game.main.world.ground(p + on * (0.6 if d < 0.6 else 0.0), pad, pad + 6.0)
			y += 0.05 if absf(w) <= TRACK else -0.12
			# The pad stands proud of the ground: the way climbs to it over the last few metres.
			if absf(w) <= TRACK:
				y = lerpf(pad, y, smoothstep(0.0, 8.0, d))
			else:
				y = minf(y, y)
			row.append(Vector3(p.x, y, p.z))
		rows.append(row)
		d += 1.5
	for i in rows.size() - 1:
		for k in 4:
			var q := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(q[v].x, q[v].z))
				st.add_vertex(q[v])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RadioArt.mat("gravel").duplicate()
	(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(mi)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	(cs.shape as ConcavePolygonShape3D).backface_collision = true
	b.add_child(cs)
	add_child(b)
	return mi


## The roof site: a steel door in the wall at the street, and the head of the stairs up there.
func _stairs(a: SiteArt) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var mid: Vector3 = a.site.pos
	var space := get_world_3d().direct_space_state
	var best := {}
	var least := 1e9
	for i in 48:
		var way := Vector3(cos(i * TAU / 48.0), 0, sin(i * TAU / 48.0))
		var out := mid + way * 60.0
		var g: float = game.main.world.ground(out, a.site.ground, a.site.ground + 4.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(out.x, g + 1.2, out.z), Vector3(mid.x, g + 1.2, mid.z), 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.normal.y) > 0.1:
			continue
		var far: float = Vector2(hit.position.x - mid.x, hit.position.z - mid.z).length()
		var up := PhysicsRayQueryParameters3D.create(hit.position - hit.normal * 0.6 + Vector3(0, 80, 0), hit.position - hit.normal * 0.6, 1)
		var top := space.intersect_ray(up)
		# It has to be this building: its roof is about as high as the site's.
		if top.is_empty() or absf(top.position.y - mid.y) > 6.0 or far > least:
			continue
		var foot: Vector3 = hit.position + hit.normal * 1.2
		foot.y = game.main.world.ground(foot, g, g + 2.0)
		if absf(foot.y - g) > 1.5:
			continue
		least = far
		best = {"at": hit.position, "normal": hit.normal, "foot": foot}
	# The back of the stairs stands against the parapet, clear of the mast and the shelter.
	var half: float = a.site.half.y
	var up_at := a.to_global(Vector3(-3.4, 0.05, 5.2 - half))
	if best.is_empty():
		stairs = {"street": mid + Vector3(0, 0, 0), "roof": up_at, "face": Vector3.FORWARD}
		return n
	stairs = {"street": best.foot + Vector3(0, 0.05, 0), "roof": up_at, "face": best.normal}
	var door := Node3D.new()
	n.add_child(door)
	door.global_position = Vector3(best.at.x, best.foot.y, best.at.z)
	door.look_at(door.global_position + best.normal)
	_steel_door(door, "ROOF AND RADIO ROOM")
	lifts.street = _use(door, "Door to the roof", "Take the freight elevator up", func() -> void: _go(stairs.roof, a.to_global(Vector3(3, 0, 0))))
	# The head of the stairs on the roof.
	var head := Node3D.new()
	head.position = Vector3(-3.4, 0, 3.4 - half)
	head.rotation.y = PI
	a.add_child(head)
	var kit := {}
	Hardware.box(kit, "panel", RadioArt.at(0, 1.3, 1.22), Vector3(1.2, 1.3, 1.2))
	Hardware.box(kit, "rack", RadioArt.at(0, 2.64, 1.2), Vector3(1.3, 0.04, 1.32))
	RadioArt.put(head, kit)
	a._solid(head, Vector3(0, 1.3, 1.22), Vector3(2.4, 2.6, 2.4))
	_steel_door(head, "STAIRS")
	lifts.roof = _use(head, "Elevator down to the street", "Go down", func() -> void: _go(stairs.street, stairs.street + stairs.face * 4.0))
	return n


func _go(to: Vector3, look: Vector3) -> void:
	game.pass_time(2.0)
	var p := game.player
	p.global_position = to
	p.velocity = Vector3.ZERO
	p.face(atan2(-(look.x - to.x), -(look.z - to.z)))
	GameState.toast.emit("Two minutes in the elevator.", "info")


func _steel_door(n: Node3D, says: String) -> void:
	var kit := {}
	Hardware.box(kit, "rack", RadioArt.at(0, 1.08, -0.02), Vector3(0.56, 1.10, 0.035))
	Hardware.box(kit, "putty", RadioArt.at(0, 1.04, -0.045), Vector3(0.48, 1.03, 0.022))
	Hardware.box(kit, "silver", RadioArt.at(-0.36, 1.0, -0.085), Vector3(0.055, 0.012, 0.012))
	Hardware.box(kit, "silver", RadioArt.at(-0.40, 1.0, -0.072), Vector3(0.014, 0.07, 0.006))
	RadioArt.put(n, kit)
	SignArt.text(n, says, 0.05, Color(0.05, 0.05, 0.06), Vector3(0, 1.62, -0.069), 0.8, true)


func _use(n: Node3D, name_: String, hint: String, act: Callable) -> Usable:
	var u := Usable.make(n, Vector3(0, 1.1, -0.06), Vector3(1.0, 2.1, 0.14), name_, func() -> void:
		if game.trade == trade_id:
			act.call(), hint)
	u.reach = 3.0
	return u


## Where the van stands at a site, and which way it looks.
func parking(id: String) -> Array:
	var a: SiteArt = sites[id]
	var t := Time.get_ticks_msec()
	while not ground_work(id) and Time.get_ticks_msec() - t < 15000:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	if a.site.kind == "roof":
		return game.kerbside(stairs.street)
	var way := _way(a)
	var on := (way[1] - way[0])
	on.y = 0.0
	return [way[0] + on.normalized() * 13.0, on.normalized()]


## The place on the ground to go to for a site: its gate, or the door in the street.
func entrance(id: String) -> Vector3:
	var a: SiteArt = sites[id]
	if a.site.kind != "roof":
		return a.to_global(Vector3(0, 0.2, -SiteArt.LOT - 1.5))
	if not stairs.is_empty():
		return stairs.street
	return Vector3(a.site.pos.x, a.site.ground, a.site.pos.z)
