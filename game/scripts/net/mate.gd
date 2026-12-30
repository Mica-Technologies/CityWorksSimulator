class_name Mate
extends Node3D
## Another player: the person, their truck, their name, and their voice.

const COAT := ["7a5a14", "8a2f1c", "1f5a7a", "2f6a35", "5a3a78", "7a7a7a"]

var game: Game
var id := 0
var name_ := ""
var trade := ""
var body: Human
var ride := MultiMeshInstance3D.new()
var _strobes: MeshInstance3D
var wheels: MateBike
var voice := AudioStreamPlayer3D.new()
var tag := Label3D.new()
var truck_at := Transform3D.IDENTITY
var driving := false
var low := false
var talking := 0.0
var speed := 0.0
var _to := Vector3.ZERO
var _walk := Glide.make(Transform3D.IDENTITY, 1.2)
var _drive := Glide.make(Transform3D.IDENTITY, 1.2)
var _pitch := 0.0
var _new := true
var _tool: Array = []               # in both hands: see PowerTool.told
var _power: PowerTool
var _aboard: Array = []             # in a train: see Metro.seat_of
var _in := Vector2.ZERO             # where in it they are shown: across, and along from its head
var _kind := ""
var _wheels := Rolling.new()           # of what they drive
var _block := AnimatableBody3D.new()
var _box := CollisionShape3D.new()
var _playback: AudioStreamGeneratorPlayback
var _held := PackedFloat32Array()


func _ready() -> void:
	body = Human.make(hash(name_) % 9000 + id, "worker")
	add_child(body)
	wheels = MateBike.of(hash(name_) % 9000 + id)
	add_child(wheels)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.instance_count = 0
	ride.multimesh = mm
	ride.top_level = true
	add_child(ride)
	var b := BoxShape3D.new()
	b.size = Vector3(2.15, 1.7, 7.2)
	_box.shape = b
	_box.position.y = 1.35
	_block.sync_to_physics = false
	_block.collision_layer = 2
	_block.collision_mask = 0
	_block.add_child(_box)
	ride.add_child(_block)
	tag.text = name_
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font = UI.display_font()
	tag.font_size = 40
	tag.pixel_size = 0.0045
	tag.outline_size = 12
	tag.position.y = 2.05
	tag.visibility_range_end = 60.0
	add_child(tag)
	var g := AudioStreamGenerator.new()
	g.mix_rate = Talk.RATE
	g.buffer_length = 0.5
	voice.stream = g
	voice.unit_size = 6.0
	voice.max_distance = 45.0
	voice.position.y = 1.6
	voice.bus = &"Master"
	add_child(voice)


func place() -> Vector3:
	return truck_at.origin if driving else _to


## The way they look, or drive.
func facing() -> Vector3:
	return -(truck_at if driving else _walk.goal).basis.z


## From the middle of what they drive to either end.
func half() -> float:
	return long(_kind)


## How long what they drive is to whoever runs into it.
func solid() -> float:
	return float(Vehicles.LENGTH.get(_kind.get_slice(":", 0), half() * 2.0))


static func long(kind: String) -> float:
	return 6.1 if kind == "city_bus" else maxf(3.6, float(Vehicles.LENGTH.get(kind.get_slice(":", 0), 0.0)) / 2.0)


## Whether a truck that is put `at`, facing `dir`, would stand in this one or in its way: it is about to pull out.
static func wants_room(truck: Transform3D, kind: String, driven: bool, at: Vector3, dir: Vector3) -> bool:
	var to := truck.affine_inverse() * at
	# Side by side there is room, as in a yard.
	if truck.origin.distance_to(at) < long(kind) + 4.9 and (absf(to.x) < 4.5 or absf(dir.dot(truck.basis.z)) < 0.95):
		return true
	return driven and to.z < 0.0 and to.z > -40.0 and absf(to.x) < 3.2 and absf(to.y) < 4.0 and dir.dot(-truck.basis.z) > 0.7


func pose(p: Array) -> void:
	_to = p[0]
	_walk.aim(Transform3D(Basis(Vector3.UP, p[1]), _to))
	_pitch = p[2]
	low = p[3]
	driving = p[4]
	truck_at = p[5]
	_drive.aim(truck_at)
	wheels.pose(p[9] if p.size() > 9 else [])
	_tool = p[11] if p.size() > 11 else []
	if _power == null and not _tool.is_empty():
		_power = PowerTool.new()
		add_child(_power)
	var was := _aboard
	_aboard = p[10] if p.size() > 10 else []
	if not _aboard.is_empty() and (was.is_empty() or was[0] != _aboard[0]):
		_in = Vector2(_aboard[2], _aboard[1] * MetroTrain.CAR + _aboard[3])
	if _kind != str(p[6]):
		_kind = p[6]
		# As long as what is seen, or others run into nothing before a small car and behind it.
		(_box.shape as BoxShape3D).size.z = solid()
		ride.multimesh.instance_count = 0
		# A truck with moving parts of its own comes with their work: see Works.
		if Fleet.has(_kind):
			_kind = Fleet.tidy(_kind)
		if not Vehicles.LENGTH.has(_kind.get_slice(":", 0)):
			_drive.jump(truck_at)
			ride.global_transform = truck_at
			return
		ride.multimesh.mesh = Vehicles.mesh(_kind)
		ride.multimesh.instance_count = 1
		ride.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		ride.multimesh.set_instance_color(0, _wheels.coat(Fleet.colour(_kind), driving))
		# Its lamps flash while its cones are out or its bucket is up.
		var at_work := Fleet.flashes(_kind)
		if _strobes == null and at_work:
			_strobes = MeshInstance3D.new()
			_strobes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ride.add_child(_strobes)
		if _strobes:
			_strobes.visible = at_work
			Fleet.calm(GameState.reduce_flashing)
			_strobes.mesh = Fleet.lamps(_kind.get_slice(":", 0)) if at_work else null
		_drive.jump(truck_at)
		ride.global_transform = truck_at
	if _new or _to.distance_to(global_position) > 12.0:
		_walk.jump(_walk.goal)
		_drive.jump(truck_at)
		global_transform = _walk.at
		ride.global_transform = truck_at
		_new = false


func _process(delta: float) -> void:
	if not _aboard.is_empty() and _ride_along(delta):
		return
	var k := 1.0 - exp(-delta * 14.0)
	var was := global_position
	global_transform = _walk.step(delta)
	ride.global_transform = _drive.step(delta)
	if ride.multimesh.instance_count > 0:
		_wheels.go(_kind, ride.global_transform, delta)
		ride.multimesh.set_instance_color(0, _wheels.coat(Fleet.colour(_kind), driving))
		ride.multimesh.set_instance_custom_data(0, _wheels.lamps(Color(0, 0, 0, 0)))
	speed = lerpf(speed, Vector2(global_position.x - was.x, global_position.z - was.z).length() / maxf(delta, 0.001), 1.0 - exp(-delta * 17.0))
	# Not from inside their head, when two come to one spot.
	body.visible = not driving and not wheels.riding and game.player.cam.global_position.distance_to(global_position + Vector3(0, 1.6, 0)) > 0.55
	tag.global_position = (ride.global_position + Vector3(0, 3.6, 0)) if driving else global_position + Vector3(0, 2.05, 0)
	talking = maxf(0.0, talking - delta)
	voice.volume_db = GameState.voice_db
	tag.modulate = UI.DARK.GREEN if talking > 0.0 else Color.WHITE
	_feed()
	if driving or wheels.riding:
		if _power:
			_power.follow([], body, delta)
		return
	body.walk(speed if speed > 0.2 else 0.0, delta)
	body._to(Human.HEAD, _pitch * 0.7, 0.0, 0.0, 0.4)
	body.scale.y = lerpf(body.scale.y, 0.72 if low else 1.0, k)
	if _power:
		_power.follow(_tool, body, delta)


## In a train they stand where they are in it, however far that train is from where it is for them.
func _ride_along(delta: float) -> bool:
	var to := Vector2(_aboard[2], _aboard[1] * MetroTrain.CAR + _aboard[3])
	var was := _in
	_in = to if _in.distance_to(to) > MetroTrain.CAR else _in.lerp(to, 1.0 - exp(-delta * 10.0))
	var i := clampi(roundi(_in.y / MetroTrain.CAR), 0, MetroTrain.CARS - 1)
	var car: Node3D = game.main.metro.car_of(_aboard[0], i)
	if car == null:
		return false
	var at := car.global_transform * Transform3D(Basis(Vector3.UP, _aboard[4]), Vector3(_in.x, MetroCars.FLOOR, _in.y - i * MetroTrain.CAR))
	global_transform = at
	_walk.jump(at)
	speed = lerpf(speed, was.distance_to(_in) / maxf(delta, 0.001), 1.0 - exp(-delta * 17.0))
	body.visible = game.player.cam.global_position.distance_to(at.origin + Vector3(0, 1.6, 0)) > 0.55
	tag.global_position = at.origin + Vector3(0, 2.05, 0)
	talking = maxf(0.0, talking - delta)
	voice.volume_db = GameState.voice_db
	tag.modulate = UI.DARK.GREEN if talking > 0.0 else Color.WHITE
	_feed()
	body.scale.y = 1.0
	if _aboard[5]:
		body.sit(delta, 0.45)
	else:
		body.walk(speed if speed > 0.2 else 0.0, delta)
		body._to(Human.HEAD, _pitch * 0.7, 0.0, 0.0, 0.4)
	return true


## Speech that has come over the network, near them, played where they stand.
func hear(samples: PackedFloat32Array) -> void:
	talking = 0.35
	_held.append_array(samples)
	if _held.size() > Talk.RATE:
		_held = _held.slice(_held.size() - Talk.RATE / 4)
	if not voice.playing:
		voice.play()
		_playback = voice.get_stream_playback()


func _feed() -> void:
	if _playback == null or not voice.playing:
		return
	var n := mini(_playback.get_frames_available(), _held.size())
	for i in n:
		_playback.push_frame(Vector2(_held[i], _held[i]))
	_held = _held.slice(n)
	if _held.is_empty() and talking <= 0.0:
		voice.stop()
		_playback = null
