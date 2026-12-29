class_name CompactTruck
extends SweeperTruck
## The small sweeper, for bike lanes, alleys and plazas: narrow enough to fit between a curb and a row of posts. It is worked
## with the same switches as the big one, reaches as far to one side as to the other, and holds a fifth as much.

const BIN := 1.1                     # cubic metres
const DRUM := 60.0                   # gallons
const SIP := 0.05                    # gallons to a metre swept


static func make() -> RoadTruck:
	return CompactTruck.new()


func _name_it() -> void:
	kind = "compact"
	burns = "compact"
	number = 461
	room = BIN
	cask = DRUM
	tank = DRUM
	sip = SIP
	good = 3.4
	arm = 1.02
	reach = 1.02
	wide = CompactBody.W
	spill = 2.7
	inlet = Vector3(0.68, 0.86, -0.30)
	axles = [CompactBody.AXLE, CompactBody.REAR]
	tyre = CompactBody.TYRE
	wheel_x = 0.52
	track = 0.52
	top_speed = 13.0
	beside = Vector3(-1.15, 0, -1.10)


func hooks() -> Dictionary:
	return {}


func called() -> String:
	return "small sweeper"


func seat() -> Dictionary:
	return CompactBody.SEAT


func readout() -> Transform3D:
	return CompactBody.readout()


func _wheel(back: bool) -> Mesh:
	return CompactBody.wheel(back)


func _cab() -> Array[ArrayMesh]:
	return CompactBody.cab()


func _bed() -> Mesh:
	return CompactBody.fixed()


func _plain() -> ArrayMesh:
	return CompactBody.far()


func _fit_out() -> void:
	_parts.barrel = _mesh(self, CompactBody.barrel(), 0.3)
	_parts.ram = _mesh(self, CompactBody.ram(), 0.1)
	for e: float in [-1.0, 1.0]:
		var a := Node3D.new()
		a.position = Vector3(e * CompactBody.BROOM.x, 0, CompactBody.BROOM.z)
		add_child(a)
		var arm_ := _mesh(a, CompactBody.arm(), 0.6)
		if e < 0.0:
			arm_.scale.x = -1.0
		var b := Node3D.new()
		a.add_child(b)
		_mesh(b, SweepBody.broom(), 0.6).scale = Vector3.ONE * CompactBody.BRUSH
		_parts["arm" + ("l" if e < 0.0 else "r")] = a
		_parts["broom" + ("l" if e < 0.0 else "r")] = b
	var q := Node3D.new()
	q.position = Vector3(0, 0, CompactBody.HEAD_Z)
	add_child(q)
	_mesh(q, CompactBody.head(), 0.6)
	_parts.head = q
	_parts.hoses = _mesh(self, CompactBody.hoses(), 0.6)
	_parts.hoses.position.y = CompactBody.HOSE_TOP
	_brush.stream = TrashSounds.roll()
	_brush.unit_size = 3.0
	_brush.max_distance = 40.0
	add_child(_brush)
	_spray = SweepModels.stream(self, Vector3(0, 0.34, -1.95), "spray", Vector3(0.70, 0.01, 0.02))
	_dust = SweepModels.stream(self, Vector3(0, 0.12, -0.3), "dust", Vector3(0.6, 0.06, 0.4))
	_pour = SweepModels.stream(self, Vector3(0, 0.90, 1.80), "pour", Vector3(0.45, 0.10, 0.06))


func _shell() -> void:
	var h := Node3D.new()
	h.position = CompactBody.HINGE
	add_child(h)
	_mesh(h, CompactBody.hopper(), 0.24)
	var d := Node3D.new()
	d.position = CompactBody.LID - CompactBody.HINGE
	h.add_child(d)
	_mesh(d, CompactBody.door(), 0.30)
	_parts = {"hopper": h, "door": d}
	var front := CompactBody.lamps()
	for k: String in front:
		_lens(self, front[k], k, "sc" + k)
	var back := CompactBody.back_lamps()
	for k: String in back:
		_lens(self, back[k], k, "sb" + k)
	_lens(h, SweepBody.beacon(), "beacon", "beacon")
	h.get_child(-1).position = CompactBody.beacon_at() - CompactBody.HINGE
	for e: float in [-1.0, 1.0]:
		_heads.append(Headlamps.lit(_spot(self, Vector3(e * 0.41, 0.56, -1.90), Vector3(-4, 0, 0), 45.0, 34.0, 9.0)))
	# Work lamps: one looks down at both brooms, one at the ground behind.
	_work.append(_spot(self, Vector3(0, 1.88, -1.60), Vector3(-66, 0, 0), 5.0, 50.0, 3.0))
	_work.append(_spot(h, Vector3(0, 1.72, 1.70) - CompactBody.HINGE, Vector3(-38, 180, 0), 8.0, 52.0, 3.0))
	_hue("work", Color(1.0, 0.98, 0.92), Color(0.75, 0.78, 0.80))
	_beacon.position = Vector3(0, 2.05, 1.18)
	_beacon.omni_range = 12.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	var bar := MeshInstance3D.new()
	bar.mesh = SweepBody.bar()
	_bar.shader = load("res://shaders/lightbar.gdshader")
	bar.material_override = _bar
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.scale = Vector3(0.78, 0.78, 1.0)
	# The bar of the big one stands at (2.225, 3.166), counted from its own hinge.
	bar.position = Vector3(0, 1.865 - CompactBody.HINGE.y - (2.225 - SweepBody.HINGE.y) * 0.78, 1.380 - CompactBody.HINGE.z - (3.166 - SweepBody.HINGE.z))
	h.add_child(bar)


func _solids() -> void:
	for q: Array in [[Vector3(0, 1.20, -1.14), Vector3(1.24, 1.55, 1.26)], [Vector3(0, 1.10, 0.62), Vector3(1.24, 1.44, 2.0)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


func _racks() -> void:
	for e: float in [-1.0, 1.0]:
		Usable.make(self, door(e), Vector3(0.12, 1.15, 0.95), "Door", func() -> void: get_in(GameState.player), "Get in and drive")


func door(e: float) -> Vector3:
	return Vector3(e * 0.68, 1.35, -1.10)


func _words() -> void:
	var ink := Color(0.10, 0.12, 0.14)
	var blue := DutyCab.letters()
	var says := DutyCab.words()
	for e: float in [-1.0, 1.0]:
		var turn := PI / 2.0 * e
		var x := e * (CompactBody.W - 0.006)
		_word_on(_parts.hopper, says[0], Vector3(x, 1.185, 0.24) - CompactBody.HINGE, turn, 0.044, blue)
		_word_on(_parts.hopper, says[1], Vector3(x, 1.115, 0.24) - CompactBody.HINGE, turn, 0.036, ink)
		_word_on(_parts.hopper, str(number), Vector3(x, 1.40, 1.45) - CompactBody.HINGE, turn, 0.12, ink)
		_word_on(_parts.hopper, "DRUMMOCK  LaneWren", Vector3(x, 1.725, 0.72) - CompactBody.HINGE, turn, 0.042, blue)
	_word_on(_parts.door, "SW %d" % number, Vector3(0, 1.44, 1.654) - CompactBody.LID, 0.0, 0.070, ink)


func _behind() -> Transform3D:
	return (_parts.hopper as Node3D).global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.60), Vector3(0, 1.735, 1.66) - CompactBody.HINGE)


func _pose() -> void:
	var u := smoothstep(0.0, 1.0, _drop_)
	for e: float in [-1.0, 1.0]:
		var side := "l" if e < 0.0 else "r"
		_parts["arm" + side].position = Vector3(e * lerpf(0.42, CompactBody.BROOM.x, u), lerpf(0.14, 0.0, u), CompactBody.BROOM.z)
		_parts["arm" + side].rotation = Vector3(-0.05 * u, 0, -e * 0.07 * u)
	var low := lerpf(0.12, 0.0, smoothstep(0.0, 1.0, _low))
	_parts.head.position.y = low
	_parts.hoses.scale.y = CompactBody.HOSE_TOP - 0.34 - low
	_parts.hopper.rotation.x = smoothstep(0.0, 1.0, _lean) * 0.90
	_parts.door.rotation.x = -clampf(_lean * 2.2, 0.0, 1.0) * 1.60
	_shadows()
	# The cylinders stand on the frame, and their rods reach for the floor of the hopper.
	var a := CompactBody.RAM_A
	var b: Vector3 = (_parts.hopper as Node3D).transform * (CompactBody.RAM_B - CompactBody.HINGE)
	var d := Vector3(0, b.y - a.y, b.z - a.z)
	var on := Basis(Vector3.RIGHT, -atan2(d.y, d.z))
	_parts.barrel.transform = Transform3D(on, Vector3(0, a.y, a.z))
	_parts.ram.transform = Transform3D(on * Basis.from_scale(Vector3(1, 1, maxf(d.length(), 0.05))), Vector3(0, b.y, b.z))
