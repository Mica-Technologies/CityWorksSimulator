class_name CabsPlay
extends RefCounted
## Every vehicle the player can drive, seen from its seat at a stop line: ahead, to both sides and up at the signal, by
## day and after dark. The parts one expects round a driver have to be there, nothing may stand right before the eyes,
## and the signal over the street has to be in clear view.
##   --auto=cabs             all of them
##   --only=van,bike         some
##   --rain=1                it pours, and the wipers go
##   --quick=1               by day only, and only the view ahead
##   --eye=0                 the camera does not adjust to the dark: how bright the street is by its own lamps

const ALL := ["bucket", "crew", "line", "van", "police", "parking", "ambulance", "engine", "road", "zone", "plow", "sweeper", "vacuum", "compact", "flatbed", "wrecker", "rearhog", "sidekick", "overlord", "packmule", "forty", "thirty"]
## Name, turn of the head, and how far up or down. The driver sits on the left, or on the right in a side loader.
const LOOKS := [["ahead", 0.0, -0.06], ["left", 1.15, -0.12], ["right", -1.15, -0.12], ["dash", 0.0, -0.48]]
const CLOSE := 0.14                  # metres round the eyes that stay empty

var t: Node
var game: Game
var p: Player
var _heads: Array[Vector3] = []


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p


static func make(name_: String) -> Truck:
	match name_:
		"police": return PoliceCar.make()
		"parking": return ParkingCar.make()
		"engine": return EngineTruck.make(4)
		"road": return RoadTruck.make()
		"zone": return ZoneTruck.new()
		"plow": return PlowTruck.make()
		"sweeper": return SweeperTruck.make()
		"vacuum": return VacTruck.make()
		"compact": return CompactTruck.make()
		"flatbed", "wrecker": return TowTruck.make(name_)
		"rearhog", "sidekick", "overlord", "packmule": return TrashTruck.make(name_)
		"forty", "thirty": return CityBus.make(name_)
	return Truck.new()


func call_() -> void:
	var a := _approach()
	t.ok(not a.is_empty(), "there is a signal over the street to stop at")
	if a.is_empty():
		return
	var h := Vector3(a.heading[0], 0, a.heading[1]).normalized()
	var line := Vector3(a.stop[0], a.stop[1], a.stop[2]) + Vector3(-h.z, 0, h.x) * float(a.lanes[0].o)
	await game._travel("the signal", line, false, func() -> Array: return [line - h * 16.0, h])
	await t.frames(30)
	game.crashes.by_chance = false
	if str(GameState.args.get("eye", "1")) == "0":
		game.main.sky.lens.auto_exposure_enabled = false
	if GameState.args.has("rain"):
		game.main.sky.weather = SkyDome.RAIN
		game.main.sky.settle()
	var own: Truck = game.truck
	own.global_position += Vector3(0, -40, 0)
	own.set_physics_process(false)
	for hour: float in ([13.0] if GameState.args.has("quick") else [13.0, 22.5]):
		game.signals.clock = hour * 3600.0
		await t.frames(20)
		for name_: String in ALL:
			if _wanted(name_):
				await _one(name_, line, h, hour > 20.0, own)
		if _wanted("bike"):
			await _bike(line, h, hour > 20.0)


static func _wanted(name_: String) -> bool:
	return name_ in str(GameState.args.get("only", name_)).split(",")


## The approach of a signal near by that has heads across the street, and where those are.
func _approach() -> Dictionary:
	var all: Array = game.signals.sites.filter(func(s: SignalSite) -> bool: return s.approaches.size() == 4)
	all.sort_custom(func(x: SignalSite, y: SignalSite) -> bool: return x.at.distance_squared_to(p.global_position) < y.at.distance_squared_to(p.global_position))
	for s: SignalSite in all.slice(0, 12):
		var v: SiteView = game.signals.views.get(s.id)
		if v == null:
			continue
		for a: Dictionary in s.approaches:
			var h := Vector3(a.heading[0], 0, a.heading[1]).normalized()
			var stop := Vector3(a.stop[0], a.stop[1], a.stop[2])
			_heads.clear()
			for i in v.head_at.size():
				var at := v.head_at[i]
				var q: Array = s.d.heads[i].h
				if Vector2(q[0], q[1]).normalized().dot(Vector2(h.x, h.z)) < -0.9 and (at - stop).dot(h) > 12.0 and at.y - stop.y > 4.5:
					_heads.append(at)
			if not _heads.is_empty() and not a.lanes.is_empty():
				return a
	return {}


func _one(name_: String, line: Vector3, h: Vector3, dark: bool, own: Truck) -> void:
	var v := make(name_)
	v.traffic = game.main.traffic
	v.world = game.main.world
	t.add_child(v)
	if name_ == "line":
		v.be_line_truck()
	elif name_ == "crew":
		v.be_pickup()
	elif name_ == "van":
		v.be_van()
	elif name_ == "ambulance":
		AmbulanceRig.fit(v)
	game.truck = v
	GameState.truck = v
	var nose: float = {"police": 2.6, "parking": 2.2, "van": 3.1, "crew": 3.4, "engine": 5.6, "forty": 6.6, "plow": 5.8}.get(name_, 4.6)
	v.put(line - h * (nose + 1.0), h)
	await t.frames(4)
	var before := Time.get_ticks_usec()
	v.get_in(p)
	var took := (Time.get_ticks_usec() - before) / 1000.0
	t.ok(p.truck == v, "%s: at the wheel" % name_)
	await t.frames(30)
	var tag := "cab_%s%s" % [name_, "_night" if dark else ""]
	for l: Array in LOOKS if not GameState.args.has("quick") else LOOKS.slice(0, 1):
		p.face(l[1], l[2])
		await t.pic("%s_%s" % [tag, l[0]])
	var best := _heads[0]
	var eye := p.cam.global_position
	var to := v.global_basis.inverse() * (best - eye)
	p.face(atan2(-to.x, -to.z), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.2, 0.5))
	await t.pic("%s_signal" % tag)
	if v is PoliceCar or v is ParkingCar:
		await _own(name_, v, tag)
	if not dark:
		_check(name_, v, took)
	if not dark:
		# Under way in a turn: the wheel and both needles have moved.
		var rim: Node3D = _rim(v)
		var was := rim.basis
		p.face(0.0, -0.35)
		v.fuel = 0.3
		for i in 8:
			v.speed = 13.4
			v.steer = 0.25
			await t.frames(1)
		# Before the picture: while that is taken, nobody holds the wheel or the pedal, and both go back.
		t.ok(not rim.basis.is_equal_approx(was), "%s: the wheel turns" % name_)
		t.ok(v.dials.mph > 20.0 and absf(v.dials.fuel - 0.3) < 0.01, "%s: the gauges show the speed and the fuel" % name_)
		await t.pic("%s_turning" % tag)
		# Back to the line: it has shot out into the junction, where no driver was ready for it.
		v.steer = 0.0
		v.put(line - h * (nose + 1.0), h)
	if v is TrashTruck and (v as TrashTruck).rig.p.type in ["side", "front"]:
		var rig := (v as TrashTruck).rig
		for n: Node3D in [rig.ram, rig.cover]:
			var m := n.get_child(0) as MeshInstance3D
			var z: float = (n.transform * m.transform * m.get_aabb()).position.z
			t.ok(z > TrashModels.hopper_front(rig.p) - 0.05, "%s: the packing plate stays out of the cab (%.2f)" % [name_, z])
	p.face(0.0, -0.48)
	await t.frames(3)
	t.ok(v.dials_seen() and not game.hud._speed.visible, "%s: with the dials in view nothing is written over them" % name_)
	p.face(1.4, 0.0)
	await t.frames(3)
	t.ok(game.hud._speed.visible, "%s: looking away, the speed is on the screen" % name_)
	v.speed = 0.0
	v.get_out()
	t.ok(v.cab == null or not v.cab.is_visible_in_tree(), "%s: from outside its inside is not drawn" % name_)
	p.global_position = v.global_transform * Vector3(-4.0, 0.3, -5.0 if name_ not in ["police", "parking"] else -3.5)
	var see := v.global_transform * Vector3(0, 1.8, -2.0) - p.global_position
	p.face(atan2(-see.x, -see.z), 0.0)
	await t.frames(12)
	alone(name_, v, nose)
	await t.frames(2)
	empty()
	await t.pic("%s_outside" % tag)
	t.ok(p.truck == null, "%s: out again" % name_)
	game.truck = own
	GameState.truck = own
	v.queue_free()
	await t.frames(3)


## No car in the traffic is in the same place as `v`, side by side counted by their real widths. Those that wait in the
## next lane are then taken off the street: in a picture they look as if they touched it.
func alone(name_: String, v: Truck, nose: float) -> void:
	var wide := 2.0 if name_.get_slice(" ", 0) in ["police", "parking", "crew", "van"] else 2.25
	var near := INF
	var said := "nobody near"
	for c: Traffic.Car in v.traffic.cars.duplicate():
		var d := v.global_basis.inverse() * (c.pos - v.global_position)
		if absf(d.z) > nose + c.length / 2.0 + 9.0 or absf(d.x) > 9.0 or absf(d.y) > 3.0:
			continue
		var gap := maxf(absf(d.x) - wide - (0.35 if c.length > 7.0 else 0.0), absf(d.z) - nose - c.length / 2.0)
		if gap < near:
			near = gap
			said = "a %s, %.1f m to the side and %.1f m along" % [c.kind, d.x, d.z]
		v.traffic.pull(c)
	t.ok(near > 0.0, "%s: nobody in the traffic stands in the same place (%s)" % [name_, said])
	print("    beside %s: %s, %.2f m clear" % [name_, said, near])
	empty()


## Nobody on foot or on a bicycle comes through a picture.
func empty() -> void:
	game.peds.clear()
	game.main.traffic.riders.clear()


## What a patrol car and the parking car have on the dash for their own work goes with the truck.
func _own(name_: String, v: Truck, tag: String) -> void:
	var c := v.cab
	var knob := c._knob.position if c._knob else Vector3.ZERO
	var dark_: Color = c._lamps[-1].albedo_color
	if v is PoliceCar:
		(v as PoliceCar).set_lights("run")
	else:
		(v as ParkingCar).set_lights(true)
	await t.frames(3)
	t.ok(c._lamps[-1].albedo_color.v > dark_.v + 0.4 and (c._knob == null or c._knob.position.distance_to(knob) > 0.05), "%s: the panel shows that its lamps are on" % name_)
	p.face(-0.45, -0.42)
	await t.pic("%s_panel" % tag)
	if v is PoliceCar:
		(v as PoliceCar).set_lights("off")
	else:
		(v as ParkingCar).set_lights(false)
	await t.frames(3)
	t.ok(c._lamps[-1].albedo_color.is_equal_approx(dark_) and c._say.text != "", "%s: and that they are off, and it says %s" % [name_, c._say.text.strip_edges()])


static func _rim(v: Truck) -> Node3D:
	return v.cab._rim if v.cab else ((v as TrashTruck).rig.rim if v is TrashTruck else v.get("_rim"))


## What the rider of the work bicycle has before them: the bars, their own hands on them, the bag and the wheel.
func _bike(line: Vector3, h: Vector3, dark: bool) -> void:
	var b := game.bikes.bike
	b.put(line - h * 2.0, h)
	b.get_on(p)
	t.ok(p.bike == b and b.view.who != null, "bike: in the saddle")
	for i in 90:
		if b.view.who.ready_:
			break
		await t.frames(1)
	await t.frames(40)
	for l: Array in [["ahead", 0.0, -0.20], ["down", 0.0, -0.95], ["left", 1.0, -0.4], ["back", 2.6, -0.5]] if not GameState.args.has("quick") else [["ahead", 0.0, -0.20], ["down", 0.0, -0.95]]:
		p.face(l[1], l[2])
		await t.pic("cab_bike%s_%s" % ["_night" if dark else "", l[0]])
	var off := b.view.who.hand().distance_to(b.view._front.to_global(Vector3(0.30, 1.085 - Bicycle.R, 0.22)))
	t.ok(off < 0.12, "bike: a hand is on the bars (%.2f m off)" % off)
	b.get_off(true)
	t.ok(p.bike == null and not b.view.who.visible, "bike: off again, and nobody sits on it")
	b.stow()


## What is drawn near the eyes, a triangle at a time.
func _check(name_: String, v: Truck, took: float) -> void:
	var eye := p.cam.global_position
	var near := INF
	var what := ""
	var blocked := {}
	var tris := 0
	var draws := 0
	var up := v.global_basis.y
	var roof := false
	for n: Node in v.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else null)
		if m == null or not g.is_visible_in_tree():
			continue
		var into := g.global_transform.affine_inverse()
		var e := into * eye
		var inside := v.cab != null and v.cab.is_ancestor_of(n)
		for i in m.get_surface_count():
			var arr := m.surface_get_arrays(i)
			var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var at: Variant = arr[Mesh.ARRAY_INDEX]
			var count: int = at.size() if at else pts.size()
			var mat := m.surface_get_material(i)
			var clear := mat == Solid.glass() or mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			if inside:
				tris += count / 3
				draws += 1
			for k in range(0, count - 2, 3):
				var a: Vector3 = pts[at[k]] if at else pts[k]
				var b: Vector3 = pts[at[k + 1]] if at else pts[k + 1]
				var c: Vector3 = pts[at[k + 2]] if at else pts[k + 2]
				# Only the side that is drawn.
				if (b - a).cross(c - a).dot(e - a) > 0.0:
					continue
				var d := minf(e.distance_to((a + b + c) / 3.0), minf(e.distance_to(a), minf(e.distance_to(b), e.distance_to(c))))
				if d < near:
					near = d
					what = str(n.name)
				if not roof and Geometry3D.segment_intersects_triangle(e, e + into.basis * up * 1.5, a, b, c) != null:
					roof = true
				if clear:
					continue
				for q in _heads:
					if not blocked.has(q) and Geometry3D.segment_intersects_triangle(e, into * q, a, b, c) != null:
						blocked[q] = str(n.name)
	print("  %s: cab %d triangles, %d draws, %.1f ms to get in, nearest thing %.2f m (%s), %d of %d heads in view" % [name_, tris, draws, took, near, what, _heads.size() - blocked.size(), _heads.size()])
	t.ok(near > CLOSE, "%s: nothing stands right before the eyes" % name_)
	t.ok(roof, "%s: there is a roof over the driver" % name_)
	t.ok(blocked.size() < _heads.size(), "%s: a signal over the street can be seen from the stop line" % name_)
