class_name Motor
extends RefCounted
## The engine of a vehicle: two recordings that play at once, one of it idling and one of it at work. How hard it works says
## how much is heard of each, so it isn't one note that slides up and down.

const KINDS := {"car": ["m_car_idle", "m_car"], "truck": ["m_truck_idle", "m_truck"], "bus": ["m_bus_idle", "m_truck"]}
const OFF := -60.0


static func turning(what: String) -> AudioStreamWAV:
	match what:
		"m_car_idle", "m_car", "m_truck_idle", "m_bus_idle": return Recordings._of(what, true)
	return Recordings._of("m_truck", true)


static func fit(a: AudioStreamPlayer3D, kind: String) -> void:
	var s := AudioStreamSynchronized.new()
	s.stream_count = 2
	for i in 2:
		s.set_sync_stream(i, turning(KINDS[kind][i]))
	a.stream = s
	a.set_meta(&"kind", kind)
	run(a, 0.0)


## `hard`: 0 while it idles, 1 on a fast road.
static func run(a: AudioStreamPlayer3D, hard: float) -> void:
	var s := a.stream as AudioStreamSynchronized
	if s == null:
		return
	var w := smoothstep(0.03, 0.35, hard)
	a.pitch_scale = lerpf(1.0 + hard * 0.8, 0.84 + hard * 0.38, w)
	s.set_sync_stream_volume(0, maxf(OFF, linear_to_db(cos(w * PI / 2.0))))
	s.set_sync_stream_volume(1, maxf(OFF, linear_to_db(sin(w * PI / 2.0))))


static func is_one(s: AudioStream) -> bool:
	return s is AudioStreamSynchronized or s == Sounds.motor()


## The door of a cab, as somebody gets in or out. A car's is lighter than a truck's.
static func door(at: Node3D, engine: AudioStreamPlayer3D = null) -> void:
	var what := "car_door" if engine != null and engine.get_meta(&"kind", "") == "car" else "truck_door"
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.small(what)
	a.unit_size = 4.0
	a.max_distance = 40.0
	a.position = Vector3(-1.0, 1.4, -1.6)
	at.add_child(a)
	a.finished.connect(a.queue_free)
	a.play()
