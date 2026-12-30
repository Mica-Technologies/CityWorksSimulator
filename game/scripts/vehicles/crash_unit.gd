class_name CrashUnit
extends FireRuns
## A patrol car, an engine or an ambulance on its way to a crash that a player is in. It drives as the city's other engines
## do. The dispatch center turns every light on its route for it from the moment it is sent, so it is there soon.

## Metres it starts out from, where the streets allow: so they come one after another.
const FROM := {"police": 200.0, "ambulance": 240.0, "engine": 280.0, "ladder": 330.0}
const UNSEEN := 70.0                 # this far from every player nobody misses a car that stood in its way
const EVERY := 250                   # milliseconds between two looks at the lights ahead

var place := Vector3.INF             # where it is wanted
var there := false                   # it stands at the scene
var cleared := true                  # every light on its way is turned for it. Without that it has only its emitter
var near := 50.0                     # this close it is there, when it stands
var patience := 1.0                  # how much longer than usual it waits before the rest of the way is walked
var bar := false                     # the lights are on, but it drives nowhere: it stands where somebody has put it
var others := false                  # it drives in somebody else's streets: only its lights and siren are from here
var asked := 0                       # signals it has had turned for it, for the test
var _again := 0.0
var _tries := 0
var _looked := 0
var _crawled := 0.0                  # seconds it has not got on, near the scene


static func of(what: String, t: Traffic, s: Signals) -> CrashUnit:
	var u := CrashUnit.new()
	u.kind = what
	u._due = INF
	u.ready.connect(u.setup.bind(t, s))
	return u


func _dress() -> void:
	match kind:
		"engine", "ladder": super()
		"ambulance":
			for q: Array in Ambulance.lamps():
				_lights.append(Ambulance.lamp(_node, q))
		_:
			for i in 2:
				var col := Color(1.0, 0.03, 0.02) if i == 0 else Color(0.03, 0.12, 1.0)
				var mi := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.55, 0.060, 0.266)
				var m := StandardMaterial3D.new()
				m.albedo_color = col * 0.3
				m.emission_enabled = true
				m.emission = col
				b.material = m
				mi.mesh = b
				mi.position = Cruiser.BAR + Vector3(-0.287 if i == 0 else 0.287, 0.068, 0)
				_node.add_child(mi)
				var l := OmniLight3D.new()
				l.position = Vector3(-0.35 if i == 0 else 0.35, 2.1, 0.10)
				l.omni_range = 15.0
				l.light_color = col
				_node.add_child(l)
				_lights.append([m, i, l])


func setup(t: Traffic, s: Signals) -> void:
	super(t, s)
	_siren.pitch_scale = {"police": 1.0, "ambulance": 0.9}.get(kind, 0.82)


func at_door() -> bool:
	return there or others and engine != null and engine.trouble > 0.0


## The nearest to the right distance: every light on the way is with it, whichever way it comes.
func _worth(_seen: int, metres: float) -> float:
	return -absf(metres - FROM.get(kind, 200.0))


func _process(delta: float) -> void:
	super(delta)
	if others or bar:
		return
	if engine == null:
		if there or place == Vector3.INF or _tries > 60:
			return
		_again -= delta
		if _again <= 0.0:
			_again = 0.5
			_tries += 1
			to_address(place)
	elif not there and engine.v < 2.5:
		var far := engine.pos.distance_to(place)
		_crawled += delta / patience if far < 100.0 else 0.0
		# The rest of the way on foot, when the street is full.
		# Not in the middle of a junction, if it can get out of it.
		var free := engine.link.is_empty()
		there = free and far < near and engine.stopped > 1.0 or _crawled > (5.0 if free else 12.0) and engine.v < 1.0 or far < 160.0 and engine.stopped > 12.0 * patience
		if there:
			engine.trouble = 1.0


## A line of cars that has nowhere to go would hold it up for a minute. Where no player sees it, the line is not there.
func _through() -> void:
	var cam := get_viewport().get_camera_3d()
	var side := engine.dir.cross(Vector3.UP)
	for c: Traffic.Car in traffic.cars.duplicate():
		if c == engine or c.v > 3.0 or c.beacon or c.trouble > 0.0 or not c.calls.is_empty():
			continue
		var to := c.pos - engine.pos
		if to.dot(engine.dir) < 0.0 or to.length() > 34.0 or absf(to.dot(side)) > 2.8 or traffic.foci.gap(c.pos, traffic.focus) < UNSEEN:
			continue
		if cam == null or c.pos.distance_to(cam.global_position) > 260.0 or not cam.is_position_in_frustum(c.pos):
			traffic.pull(c)


func _flash() -> void:
	if others or there or Time.get_ticks_msec() - _looked < EVERY:
		return
	_looked = Time.get_ticks_msec()
	if engine.v < 6.0:
		_through()
	if not cleared:
		if kind != "police":
			shine(engine.pos, engine.dir)
		return
	var id: int = engine.lane if engine.link.is_empty() else int(engine.link.to)
	for n in 16:
		if id < 0:
			return
		var on_way: bool = engine.route.has(id)
		if not on_way and (n > 0 or engine.pos.distance_to(place) < 120.0):
			return                      # the street it is wanted in
		var l := traffic.lane(id)
		if l.site != null and int(l.ap.get("phase", 0)) > 0:
			if not l.site.sent_for.has(int(l.ap.phase)):
				asked += 1
			l.site.sent_for[int(l.ap.phase)] = 1.2
		if not on_way:
			return
		id = int(l.next[int(engine.route[id])].to)


## Done here: it drives off as any other vehicle, and this goes.
func leave() -> void:
	if engine != null and engine in traffic.cars and not others:
		engine.trouble = 0.0
		engine.parks = 0.0
		engine.beacon = false
		traffic.beacons.erase(engine)
	place = Vector3.INF
	clear()
	queue_free()
