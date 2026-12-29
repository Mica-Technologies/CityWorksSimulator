class_name PowerGrid
extends RefCounted
## The power company's grid as the map builder laid it: substations, feeders, the parts of a feeder,
## poles, transformers and street lights, and what is alive now. Anything may take a part out of service
## under a name of its own (`set_out`), and give it back; windows and lamps follow by themselves.

const POLE := 10                    # x, y, z, front x, front z, street, part, role, transformer, next pole
const TX := 11                      # x, y, z, front x, front z, kind, kVA, part, customers, street, pole
const LIGHT := 10                   # x, y, z of the arm's end, front x, front z, mount, head, transformer, street, foot
enum {R_TX = 1, R_LIGHT = 2, R_FUSE = 4, R_RECLOSER = 8, R_TIE = 16, R_RISER = 32, R_CAP = 64, R_HIGH = 128}
enum {OK, DEAD, CYCLING, DAY, DIM, VIOLET, GONE}
const WIDE := 128                   # transformers to a row of the state picture

## Street lights by their head: [maker and model, old amber lamp, watts, light, reach, energy, color].
const HEADS := [
	["Halvard Roadglow 250", true, 250, 0.0, 32.0, 15.0, Color(1.0, 0.67, 0.09)],
	["Wexmoor Facet 150", true, 150, 0.0, 30.0, 13.0, Color(1.0, 0.68, 0.10)],
	["Wexmoor W-LED 70", false, 70, 0.0, 33.0, 9.5, Color(1.0, 0.87, 0.70)],
	["Lumenaut Flatfish 54", false, 54, 0.0, 31.0, 9.0, Color(0.92, 0.96, 1.0)],
	["Old Mill Globe 100", true, 100, 0.0, 22.0, 9.5, Color(1.0, 0.68, 0.12)],
	["Old Mill Globe LED", false, 42, 0.0, 22.0, 7.0, Color(1.0, 0.88, 0.72)],
	["Brundholt Yardkeeper 400", true, 400, 0.0, 38.0, 18.0, Color(1.0, 0.67, 0.10)],
]

var world: World
var subs: Array
var feeders: Array
var secs: Array
var ties: Array
var loops: Array = []               # of buried lines, where a map has them: {name, tx: its cabinets in a row, open: which is left open, gear: a place at either end}
var high := {}                      # the line to the substations, where a map has one: {kv, at: places of 6 numbers, of: their streets, spans: two and two}
var poles := PackedFloat32Array()
var tx := PackedFloat32Array()
var lights := PackedFloat32Array()
var spans := PackedInt32Array()     # poles joined across a corner, two and two
var drops := PackedFloat32Array()   # pole, and x, y, z on the house
var signals := PackedInt32Array()   # the transformer of each signal
var n_poles := 0
var n_tx := 0
var n_lights := 0
var fault := PackedByteArray()      # what is wrong with each street light
var live := PackedByteArray()       # 1 while a transformer has power
var cut := {}                       # pole index: spans that are down, not drawn
var hidden := {}                    # things of the builder's that are gone: [prefab, place] by a key
var extra := {}                     # things put up since: by square, [prefab, Transform3D]
var _out := {}                      # name: {"secs": [], "tx": []}
var _poles_in := {}
var _lights_in := {}
var _spans_in := {}
var _drops_in := {}
var _high_in := {}
var _lock := Mutex.new()            # held for whatever the main thread changes and the loading of a square reads
var _image: Image
var _ids: Image                      # which transformer feeds each spot of the map
var _cut := {}                       # transformers that are off for anything but a storm
static var here: PowerGrid           # the one of the map that is open
var _state: ImageTexture
var chunk := 200.0
var half := 5000.0


static func open(dir: String, w: World) -> PowerGrid:
	var path := dir.path_join("grid.json")
	if not FileAccess.file_exists(path):
		return null
	var g := PowerGrid.new()
	g.world = w
	g.chunk = w.chunk
	g.half = w.half
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	g.subs = d.subs
	g.feeders = d.feeders
	g.secs = d.secs
	g.ties = d.ties
	g.loops = d.get("loops", [])
	g.high = d.get("high", {})
	for i in g.high.get("spans", []).size() / 2:
		var q := g.high_at(int(g.high.spans[i * 2])).origin
		g._file(g._high_in, q.x, q.z, i)
	g.poles = PackedFloat32Array(d.poles)
	g.tx = PackedFloat32Array(d.tx)
	g.lights = PackedFloat32Array(d.lights)
	g.spans = PackedInt32Array(d.spans)
	g.drops = PackedFloat32Array(d.drops)
	g.signals = PackedInt32Array(d.signals)
	g.n_poles = g.poles.size() / POLE
	g.n_tx = g.tx.size() / TX
	g.n_lights = g.lights.size() / LIGHT
	for i in g.n_poles:
		g._file(g._poles_in, g.poles[i * POLE], g.poles[i * POLE + 2], i)
	for i in g.spans.size() / 2:
		g._file(g._spans_in, g.poles[g.spans[i * 2] * POLE], g.poles[g.spans[i * 2] * POLE + 2], i)
	for i in g.drops.size() / 4:
		g._file(g._drops_in, g.drops[i * 4 + 1], g.drops[i * 4 + 3], i)
	g.fault.resize(g.n_lights)
	for i in g.n_lights:
		g._file(g._lights_in, g.lights[i * LIGHT], g.lights[i * LIGHT + 2], i)
		# A few out of every hundred are always waiting for somebody.
		var h := hash(i * 7919) % 1000
		g.fault[i] = DEAD if h < 12 else (CYCLING if h < 16 else (DAY if h < 21 else (DIM if h < 29 else (VIOLET if h < 37 and not g.amber(i) else OK))))
	g.live.resize(g.n_tx)
	g.live.fill(1)
	g._image = Image.create(WIDE, ceili(float(g.n_tx) / WIDE), false, Image.FORMAT_R8)
	g._image.fill(Color.WHITE)
	g._state = ImageTexture.create_from_image(g._image)
	RenderingServer.global_shader_parameter_set("grid_state", g._state)
	RenderingServer.global_shader_parameter_set("grid_half", g.half)
	var ids := Image.load_from_file(dir.path_join("grid.png"))
	if ids:
		g._ids = ids
		g._feed_signals(w.net.get("signals", []))
		# The flashers over STOP signs have their box on one of their poles.
		g._feed_signals(w.net.get("beacons", []).map(func(b: Dictionary) -> Dictionary: return {"p": b.p, "poles": b.poles, "cabinet": b.poles[int(b.cabinet.pole)]}))
		RenderingServer.global_shader_parameter_set("grid_ids", ImageTexture.create_from_image(ids))
	here = g
	return g


func _file(into: Dictionary, x: float, z: float, i: int) -> void:
	var k := Vector2i(floori((x + half) / chunk), floori((z + half) / chunk))
	if not into.has(k):
		into[k] = PackedInt32Array()
	into[k].append(i)


func key(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + half) / chunk), floori((p.z + half) / chunk))


# ---------------------------------------------------------------- what is where

func pole_at(i: int) -> Vector3:
	return Vector3(poles[i * POLE], poles[i * POLE + 1], poles[i * POLE + 2])


## The feet of the poles close to a place.
func poles_near(p: Vector3) -> Array:
	var out := []
	for i: int in _poles_in.get(key(p), PackedInt32Array()):
		var q := pole_at(i)
		if absf(q.x - p.x) < 2.0 and absf(q.z - p.z) < 2.0:
			out.append(q)
	return out


## The prefabs that make up a pole.
func pole_parts(i: int) -> Array:
	var r := role(i)
	var out := ["pole_utility" if three(i) else "pole_single"]
	if r & R_TX:
		out.append(can_prefab(tx_of_pole(i)))
	for q: Array in [[R_LIGHT, "line_arm"], [R_FUSE, "line_fuse"], [R_RECLOSER, "line_recloser"], [R_TIE, "line_tie"], [R_RISER, "line_riser"], [R_CAP, "line_cap"], [R_HIGH, "pole_high"]]:
		if r & int(q[0]):
			out.append(q[1])
	return out


## Where the high line is held up, by its number: 0 a wooden pole, 1 a steel one, 2 the frame of a substation.
func high_at(i: int) -> Transform3D:
	var a: Array = high.at.slice(i * 6, i * 6 + 6)
	return Transform3D(Basis.looking_at(Vector3(a[3], 0, a[4]), Vector3.UP), Vector3(a[0], a[1], a[2]))


## Its three wires there, the lowest first.
func high_hooks(i: int) -> Array:
	var t := high_at(i)
	if int(high.at[i * 6 + 5]) == 2:
		return [t * Vector3(-0.4, 13.3, 0), t * Vector3(0.4, 15.5, 0), t * Vector3(-0.4, 17.7, 0)]
	return [t * Vector3(0, 14.3, -1.5), t * Vector3(0, 16.1, 1.5), t * Vector3(0, 17.9, -1.5)]


## The wire on top of all, which takes the lightning.
func high_peak(i: int) -> Vector3:
	return high_at(i) * [Vector3(0, 19.7, 0), Vector3(0, 20.3, 0), Vector3(0, 20.95, 1.7)][int(high.at[i * 6 + 5])]


func tx_of_pole(i: int) -> int:
	return int(poles[i * POLE + 8])


func can_prefab(t: int) -> String:
	return "line_tx_big" if tx_kva(t) > 60.0 else "line_tx"


## A place on a pole, from its foot: x along the crossarm, y up, z back from the street.
func on_pole(i: int, p: Vector3) -> Vector3:
	return pole_at(i) + Basis.looking_at(pole_front(i), Vector3.UP) * p


## Moves a street light from its pole to another.
func move_light(i: int, pole: int) -> void:
	var was := key(light_at(i))
	var foot := pole_at(pole)
	var f := pole_front(pole)
	var at := foot + f * 2.4 + Vector3(0, 8.82, 0)
	_lock.lock()
	for n: int in 3:
		lights[i * LIGHT + n] = at[n]
	lights[i * LIGHT + 3] = f.x
	lights[i * LIGHT + 4] = f.z
	lights[i * LIGHT + 9] = foot.y
	var list: PackedInt32Array = _lights_in[was]
	list.remove_at(list.find(i))
	_lights_in[was] = list
	_file(_lights_in, at.x, at.z, i)
	_lock.unlock()
	world.relight(was)
	world.relight(key(at))


## Out from the pole, toward the street.
func pole_front(i: int) -> Vector3:
	return Vector3(poles[i * POLE + 3], 0, poles[i * POLE + 4])


func pole_sec(i: int) -> int:
	return int(poles[i * POLE + 6])


func role(i: int) -> int:
	return int(poles[i * POLE + 7])


func three(i: int) -> bool:
	var kind: String = secs[pole_sec(i)].kind
	return kind != "tap"


func pole_name(i: int) -> String:
	return "Pole %d" % (10021 + i * 3)


func tx_at(i: int) -> Vector3:
	return Vector3(tx[i * TX], tx[i * TX + 1], tx[i * TX + 2])


func tx_front(i: int) -> Vector3:
	return Vector3(tx[i * TX + 3], 0, tx[i * TX + 4])


## 0 on a pole, 1 a green cabinet, 2 in a vault.
func tx_kind(i: int) -> int:
	return int(tx[i * TX + 5])


func tx_kva(i: int) -> float:
	return tx[i * TX + 6]


## Whether a cabinet is one of a loop of houses.
func in_loop(i: int) -> bool:
	return loops.any(func(l: Dictionary) -> bool: return i >= int(l.tx[0]) and i <= int(l.tx[-1]))


func tx_sec(i: int) -> int:
	return int(tx[i * TX + 7])


func customers(i: int) -> int:
	return int(tx[i * TX + 8])


func tx_pole(i: int) -> int:
	return int(tx[i * TX + 10])


func light_at(i: int) -> Vector3:
	return Vector3(lights[i * LIGHT], lights[i * LIGHT + 1], lights[i * LIGHT + 2])


func light_front(i: int) -> Vector3:
	return Vector3(lights[i * LIGHT + 3], 0, lights[i * LIGHT + 4])


## 0 on a wooden pole, 1 on a steel one, 2 a post-top.
func mount(i: int) -> int:
	return int(lights[i * LIGHT + 5])


func head(i: int) -> int:
	return int(lights[i * LIGHT + 6])


func light_tx(i: int) -> int:
	return int(lights[i * LIGHT + 7])


## The foot of a light's pole.
func light_foot(i: int) -> Vector3:
	var p: Vector3 = light_at(i) - light_front(i) * float([2.4, 2.5, 0.0][mount(i)])
	p.y = lights[i * LIGHT + 9]
	return p


func amber(i: int) -> bool:
	return HEADS[head(i)][1]


func light_name(i: int) -> String:
	return "Light %d" % (2001 + i)


func street(e: int) -> String:
	return world.net.edges[e].name


func feeder_of(sec: int) -> String:
	return feeders[int(secs[sec].f)].id


## Everything that hangs from a part of a feeder, itself with it.
func below(sec: int) -> Array:
	var out := [sec]
	for i in range(sec + 1, secs.size()):
		if int(secs[i].up) in out:
			out.append(i)
	return out


func homes(list: Array) -> int:
	var n := 0
	for s: int in list:
		n += int(secs[s].n)
	return n


# ---------------------------------------------------------------- what is alive

## Takes parts and transformers out of service under a name; nothing under it puts them back.
func set_out(who: String, parts: Array = [], cans: Array = []) -> void:
	if parts.is_empty() and cans.is_empty():
		if not _out.has(who):
			return
		_out.erase(who)
	else:
		_out[who] = {"secs": parts, "tx": cans}
	_work_out()


## The map says what feeds each building, and nothing of the ground between them. Signals stand there: each takes the
## transformer nearest its cabinet, and so do the lamps on its poles.
func _feed_signals(signals: Array) -> void:
	const FAR := 2
	var by := {}
	for i in n_tx:
		by.get_or_add(key(tx_at(i)), PackedInt32Array()).append(i)
	for s: Dictionary in signals:
		var c := Vector3(s.cabinet.p[0], 0.0, s.cabinet.p[2])
		var k := key(c)
		var best := -1
		var least := INF
		for x in range(k.x - FAR, k.x + FAR + 1):
			for z in range(k.y - FAR, k.y + FAR + 1):
				for i: int in by.get(Vector2i(x, z), PackedInt32Array()):
					var d := Vector2(tx[i * TX] - c.x, tx[i * TX + 2] - c.z).length_squared()
					if d < least:
						least = d
						best = i
		if best < 0:
			continue
		var spots := [c, Vector3(s.p[0], 0.0, s.p[-1])]
		for p: Dictionary in s.poles:
			for q: Vector2 in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
				spots.append(Vector3(p.p[0] + q.x, 0.0, p.p[2] + q.y))
		for p: Vector3 in spots:
			var at := _spot(p)
			if at.x >= 0 and _ids.get_pixelv(at).r8 == 0 and _ids.get_pixelv(at).g8 == 0:
				_ids.set_pixelv(at, Color8((best + 1) & 255, (best + 1) >> 8, 0))


func _spot(p: Vector3) -> Vector2i:
	if absf(p.x) >= half or absf(p.z) >= half:
		return Vector2i(-1, -1)
	return Vector2i(int((p.x + half) / (2.0 * half) * _ids.get_width()), int((p.z + half) / (2.0 * half) * _ids.get_height()))


## The transformer that feeds a spot, as the windows there reckon it, or -1.
func feeds(p: Vector3) -> int:
	var at := _spot(p) if _ids else Vector2i(-1, -1)
	if at.x < 0:
		return -1
	var c := _ids.get_pixelv(at)
	var t := c.r8 + 256 * c.g8 - 1
	return t if t < n_tx else -1


## Whether a spot has lost its power to anything but a storm. A storm has a list of the signals it took.
func cut_off(p: Vector3) -> bool:
	return not _cut.is_empty() and _cut.has(feeds(p))


func is_out(t: int) -> bool:
	return t >= 0 and live[t] == 0


## The transformers inside circles on the map, for a storm.
func within(areas: Array) -> Array:
	var out := []
	for a: Vector4 in areas:
		for i in n_tx:
			if Vector2(tx[i * TX] - a.x, tx[i * TX + 2] - a.y).length() < a.z:
				out.append(i)
	return out


func _work_out() -> void:
	var dark := {}
	var gone := {}
	_cut = {}
	for who: String in _out:
		var o: Dictionary = _out[who]
		var under := {}
		for s: int in o.secs:
			for q: int in below(s):
				dark[q] = true
				under[q] = true
		for t: int in o.tx:
			gone[t] = true
			if who != "storm":
				_cut[t] = true
		if who != "storm" and not under.is_empty():
			for i in n_tx:
				if under.has(tx_sec(i)):
					_cut[i] = true
	var redo := {}
	_lock.lock()
	for i in n_tx:
		var on := 0 if gone.has(i) or dark.has(tx_sec(i)) else 1
		if live[i] != on:
			live[i] = on
			_image.set_pixel(i % WIDE, i / WIDE, Color.WHITE if on else Color.BLACK)
			redo[i] = true
	_lock.unlock()
	if redo.is_empty():
		return
	_state.update(_image)
	var squares := {}
	# Those that are still on their way as well: they are put right when they are here.
	for k: Vector2i in world._near:
		for i: int in _lights_in.get(k, PackedInt32Array()):
			if redo.has(light_tx(i)):
				squares[k] = true
				break
	for k: Vector2i in squares:
		world.relight(k)
	if world.is_inside_tree():
		for n: Node in world.get_tree().get_nodes_in_group("street_light"):
			World.black_out(n)


# ---------------------------------------------------------------- street lights

func set_fault(i: int, what: int) -> void:
	if fault[i] != what:
		_lock.lock()
		fault[i] = what
		_lock.unlock()
		world.relight(key(light_at(i)))


func set_head(i: int, h: int) -> void:
	_lock.lock()
	lights[i * LIGHT + 6] = h
	_lock.unlock()
	world.relight(key(light_at(i)))


## Something put up since the map was built.
func put_up(prefab: String, at: Transform3D) -> void:
	_lock.lock()
	extra.get_or_add(key(at.origin), []).append([prefab, at])
	_lock.unlock()


## A span or a house wire that is down, or up again with "".
func set_cut(wire: String, what: String) -> void:
	_lock.lock()
	if what == "":
		cut.erase(wire)
	else:
		cut[wire] = what
	_lock.unlock()


## A thing of the builder's that is gone, or back with an empty list.
func set_hidden(id: String, what: Array) -> void:
	_lock.lock()
	if what.is_empty():
		hidden.erase(id)
	else:
		hidden[id] = what
	_lock.unlock()


func hidden_things() -> Array:
	_lock.lock()
	var out := hidden.values()
	_lock.unlock()
	return out


## Its color, and how it burns: 0 dark, 1 at night, 2 always, 3 going off and coming back.
func glow(i: int) -> Color:
	var c: Color = HEADS[head(i)][6]
	if is_out(light_tx(i)) or fault[i] in [DEAD, GONE]:
		return Color(c, 0.0)
	match fault[i]:
		CYCLING: return Color(c, 3.0)
		DAY: return Color(c, 2.0)
		DIM: return Color(c.r * 0.22, c.g * 0.17, c.b * 0.12, 1.0)
		VIOLET: return Color(0.42, 0.26, 1.0, 1.0)
	return Color(c, 1.0)


## The heads in a square and the light they give. Runs on any thread.
func heads(k: Vector2i, prefabs: Dictionary) -> Node3D:
	var root := Node3D.new()
	var lamps := Node3D.new()
	lamps.set_meta("grid", true)
	lamps.add_to_group("street_light")
	lamps.visible = GameState.night > 0.05
	root.add_child(lamps)
	var by := {}
	var at := {}
	var lit := {}
	# What it needs is copied first: the main thread may change a light while the rest is made.
	_lock.lock()
	for i: int in _lights_in.get(k, PackedInt32Array()):
		if fault[i] != GONE:
			by.get_or_add("head_%d" % head(i), []).append(i)
			at[i] = Transform3D(Basis.looking_at(light_front(i), Vector3.UP), light_at(i))
			lit[i] = [glow(i), head(i), mount(i), fault[i]]
	var put: Array = extra.get(k, []).duplicate()
	_lock.unlock()
	for name: String in by:
		var mm := _many(prefabs.get(name), by[name].size())
		for n: int in by[name].size():
			var i: int = by[name][n]
			var g: Color = lit[i][0]
			mm.set_instance_transform(n, at[i])
			mm.set_instance_color(n, g)
			if g.a > 0.0:
				lamps.add_child(_lamp(i, at[i], lit[i]))
		var plain := _shown(mm, true)
		plain.name = name
		plain.set_meta("lights", by[name])
		root.add_child(plain)
	var more := {}
	for e: Array in put:
		more.get_or_add(e[0], []).append(e[1])
	for name: String in more:
		var mm := _many(prefabs.get(name), more[name].size())
		for n: int in more[name].size():
			mm.set_instance_transform(n, more[name][n])
			mm.set_instance_color(n, Color.WHITE)
		root.add_child(_shown(mm, false))
	return root


## The lights within `far` metres of a place, wherever it is.
func lights_near(p: Vector3, far: float) -> Array[int]:
	var out: Array[int] = []
	var lo := key(p - Vector3(far, 0, far))
	var hi := key(p + Vector3(far, 0, far))
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			for i: int in _lights_in.get(Vector2i(x, z), PackedInt32Array()):
				if light_at(i).distance_to(p) < far:
					out.append(i)
	return out


## What draws the plain head of a light now, or null: its square is far away, or it has no head.
func head_node(i: int) -> MultiMeshInstance3D:
	var root := world.near_square(key(light_at(i)))
	var n: MultiMeshInstance3D = root.get_node_or_null("Lights/head_%d" % head(i)) if root else null
	return n if n and i in n.get_meta("lights") else null


## Takes one head out of those that are drawn together, or puts it back.
func show_head(plain: MultiMeshInstance3D, i: int, on: bool) -> void:
	var n: int = plain.get_meta("lights").find(i)
	if n >= 0:
		plain.multimesh.set_instance_transform(n, Transform3D(Basis.looking_at(light_front(i), Vector3.UP), light_at(i)) if on else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), light_at(i)))


func _many(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _shown(mm: MultiMesh, small: bool) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.layers = World.LAMP_LAYER
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mmi


## `q` is its color, head, mount and fault.
func _lamp(i: int, at: Transform3D, q: Array) -> OmniLight3D:
	var g: Color = q[0]
	var h: Array = HEADS[q[1]]
	var l := OmniLight3D.new()
	l.position = at.origin + (at.basis.z * -0.4 + Vector3(0, -0.45, 0) if int(q[2]) < 2 else Vector3(0, 0.4, 0))
	l.omni_range = h[4]
	l.omni_attenuation = 1.1
	# The low lamps of a walk through a park light their own piece of it, with the dark between them.
	var park := int(lights[i * LIGHT + 8]) < 0
	if park:
		l.omni_range = 14.0
		l.omni_attenuation = 1.6
	var full: Color = h[6]
	var power: float = h[5] * (2.2 if park else 1.0)
	var wrong: int = q[3]
	l.light_energy = power * (0.22 if wrong == DIM else 1.0)
	l.light_color = Color(0.45, 0.30, 1.0) if wrong == VIOLET else Color(full.r, full.g * 1.07, full.b * 1.25).clamp()
	l.light_specular = 0.6
	# A lamp does not stand in its own light.
	l.shadow_caster_mask = 0xFFFFF & ~World.LAMP_LAYER
	l.shadow_bias = 0.2
	l.shadow_normal_bias = 4.0
	l.shadow_opacity = 0.92
	l.distance_fade_enabled = true
	l.distance_fade_begin = 170.0
	l.distance_fade_length = 60.0
	if g.a > 2.5:
		l.add_to_group("cycling_light")
	l.set_meta("light", i)
	return l


## How bright a light that cannot stay lit is now: the same sum as in lamp.gdshader.
static func cycle(at: Vector3, t: float) -> float:
	var u := fposmod(t / 21.0 + fposmod(absf(at.x * 0.37 + at.z * 0.61), 1.0), 1.0)
	return smoothstep(0.30, 0.62, u) * (1.0 - smoothstep(0.93, 0.95, u))


# ---------------------------------------------------------------- wires

## All the wire over a square, one mesh. Runs on any thread.
func wires(k: Vector2i) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	_lock.lock()
	var down := cut.duplicate()
	_lock.unlock()
	for i: int in _poles_in.get(k, PackedInt32Array()):
		var n := int(poles[i * POLE + 9])
		if n >= 0:
			_span(v, uv, i, n, three(i) and three(n), down)
	for s: int in _spans_in.get(k, PackedInt32Array()):
		var a := spans[s * 2]
		var b := spans[s * 2 + 1]
		_span(v, uv, a, b, three(a) and three(b), down)
	for s: int in _high_in.get(k, PackedInt32Array()):
		var p := high_hooks(int(high.spans[s * 2]))
		var q := high_hooks(int(high.spans[s * 2 + 1]))
		for n in 3:
			_wire(v, uv, p[n], q[n], 0.018, 0.028, 8)
		_wire(v, uv, high_peak(int(high.spans[s * 2])), high_peak(int(high.spans[s * 2 + 1])), 0.012, 0.009, 6)
	for d: int in _drops_in.get(k, PackedInt32Array()):
		var i := int(drops[d * 4])
		if not down.has("drop%d" % d):
			_wire(v, uv, pole_at(i) + Vector3(0, 8.7, 0) + pole_front(i) * 0.16, Vector3(drops[d * 4 + 1], drops[d * 4 + 2], drops[d * 4 + 3]), 0.035, 0.022, 5)
	if v.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var up := PackedVector3Array()
	up.resize(v.size())
	up.fill(Vector3.UP)
	a[Mesh.ARRAY_NORMAL] = up
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, Mats.of("wire"))
	return m


## Where the wires are on a pole: the high ones, then the neutral, the house wires, cable and telephone.
func hooks(i: int, all_three: bool) -> Array:
	var b := Basis.looking_at(pole_front(i), Vector3.UP)
	var at := pole_at(i)
	var out := []
	if all_three:
		for x: float in [-1.1, -0.45, 1.1]:
			out.append(at + b * Vector3(x, 11.06, -0.075))
	else:
		out.append(at + b * (Vector3(0, 11.98, -0.13) if not three(i) else Vector3(-0.45, 11.06, -0.075)))
	return out


func _span(v: PackedVector3Array, uv: PackedVector2Array, a: int, b: int, all_three: bool, cuts: Dictionary) -> void:
	# Which wire is down: "" is none, "all" is every one.
	var down := str(cuts.get("%d-%d" % [a, b], ""))
	if down != "all":
		var p := hooks(a, all_three)
		var q := hooks(b, all_three)
		# On opposite sides of the street the arms face each other: then the wires cross over in order.
		if all_three and pole_front(a).dot(pole_front(b)) < -0.3:
			q.reverse()
		for n in p.size():
			if down == "" or n != int(down):
				_wire(v, uv, p[n], q[n], 0.02, 0.011, 6)
		var f := pole_at(a) + pole_front(a) * 0.2
		var g := pole_at(b) + pole_front(b) * 0.2
		for w: Array in [[9.45, 0.02, 0.009], [8.7, 0.02, 0.022], [7.2, 0.022, 0.03], [6.8, 0.021, 0.018]]:
			_wire(v, uv, f + Vector3(0, w[0], 0), g + Vector3(0, w[0], 0), w[1], w[2], 6)


## How high the lowest wire hangs within `reach` of a place, above the sea; INF where there is none. Wires that are down
## for a while count as well.
func low_wire(at: Vector3, reach: float) -> float:
	var low := INF
	var k := key(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			var c := k + Vector2i(x, z)
			for i: int in _poles_in.get(c, PackedInt32Array()):
				if int(poles[i * POLE + 9]) >= 0:
					low = minf(low, _over(at, reach, pole_at(i) + Vector3(0, 6.8, 0), pole_at(int(poles[i * POLE + 9])) + Vector3(0, 6.8, 0), 0.021))
			for s: int in _spans_in.get(c, PackedInt32Array()):
				low = minf(low, _over(at, reach, pole_at(spans[s * 2]) + Vector3(0, 6.8, 0), pole_at(spans[s * 2 + 1]) + Vector3(0, 6.8, 0), 0.021))
			for d: int in _drops_in.get(c, PackedInt32Array()):
				low = minf(low, _over(at, reach, pole_at(int(drops[d * 4])) + Vector3(0, 8.7, 0), Vector3(drops[d * 4 + 1], drops[d * 4 + 2], drops[d * 4 + 3]), 0.035))
	return low


## The same for one wire from a to b.
static func _over(at: Vector3, reach: float, a: Vector3, b: Vector3, sag: float) -> float:
	var way := Vector2(b.x - a.x, b.z - a.z)
	var long := way.length()
	if long < 0.1:
		return INF
	var from := Vector2(at.x - a.x, at.z - a.z)
	var along := from.dot(way) / long
	var off := absf(from.cross(way)) / long
	if off > reach or along < -reach or along > long + reach:
		return INF
	var half_ := sqrt(reach * reach - off * off)
	var low := INF
	for s: float in [along - half_, along, along + half_]:
		var t := clampf(s / long, 0.0, 1.0)
		low = minf(low, lerpf(a.y, b.y, t) - 4.0 * sag * a.distance_to(b) * t * (1.0 - t))
	return low


static func _wire(v: PackedVector3Array, uv: PackedVector2Array, a: Vector3, b: Vector3, sag: float, w: float, n: int) -> void:
	var up := Vector3(0, w, 0)
	var deep := sag * a.distance_to(b)
	var was := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t)
		p.y -= 4.0 * deep * t * (1.0 - t)
		v.append_array([was + up, p + up, p - up, was + up, p - up, was - up])
		uv.append_array([Vector2(1, w), Vector2(1, w), Vector2(-1, w), Vector2(1, w), Vector2(-1, w), Vector2(-1, w)])
		was = p
