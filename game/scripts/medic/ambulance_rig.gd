class_name AmbulanceRig
extends Node3D
## What the player's ambulance wears: the hollow box with its cupboards and bench, the rear doors that swing, the light
## bar, the siren, and the emitter that asks signals for the green. Its shapes are in `Ambulance`.

const MODES := ["Lights off", "Lights on", "Lights and siren"]

var truck: Truck
var mode := 0
var doors := false                   # the rear doors are to be open
var lit := false:                    # somebody is in the back
	set(v):
		lit = v
		_siren.max_db = Sounds.SIREN_CAB if v or truck and truck.driver else Sounds.SIREN_NEAR
var _doors: Array[Node3D] = []
var _open := 0.0
var _lights: Array = []
var _siren := AudioStreamPlayer3D.new()
var _lamp := OmniLight3D.new()
var _next: SignalSite
var shine := Callable()              # what the signals' detectors see of its lights: (where, which way) -> [[signal, seen]]
var held := 0                        # signals that did not see it coming
var _way := RightOfWay.new("ambulance", 7.2)


## Puts it on the truck the player drives.
static func fit(t: Truck) -> AmbulanceRig:
	var a := AmbulanceRig.new()
	a.truck = t
	t.kind = "ambulance"
	t.eyes = CabKit.eye(t.kind)
	var kit := {}
	Ambulance.build(kit, false)
	Ambulance.inside(kit)
	t._view.mesh = Fleet._commit(kit)
	t._view.set_instance_color(0, Color(0.86, 0.87, 0.86))
	# The solid part takes in the box, so that a look from inside starts inside it.
	t._shape.size = Vector3(2.15, 2.3, 7.2)
	for c in t.get_children():
		if c is CollisionShape3D:
			c.position.y = 1.72
	for u in t.bins:
		u.collision_layer = 0
	t.bins.clear()
	t.add_child(a)
	return a


func _ready() -> void:
	for s: float in [-1.0, 1.0]:
		var n := Node3D.new()
		n.position = Vector3(s * Ambulance.W, 0, Ambulance.L - 0.05)
		var kit := {}
		Ambulance.door(kit, s, Vector3.ZERO)
		var mi := MeshInstance3D.new()
		mi.mesh = Vehicles.commit(kit)
		n.add_child(mi)
		add_child(n)
		_doors.append(n)
		for q: Array in [[Maps.yours("Medic").to_upper(), 1.02, 0.10]]:
			var l := Label3D.new()
			l.text = q[0]
			l.font = UI.display_font()
			l.font_size = 64
			l.pixel_size = q[2] / 64.0
			l.modulate = Color.html(Maps.livery("ambulance", Ambulance.COLORS)[0])
			l.outline_size = 0
			l.position = Vector3(s * (Ambulance.W + 0.012), q[1], 0.95)
			l.rotation.y = s * PI / 2.0
			l.double_sided = false
			l.shaded = true
			l.visibility_range_end = 90.0
			add_child(l)
	for q: Array in Ambulance.lamps():
		_lights.append(Ambulance.lamp(self, q))
	_siren.stream = Sounds.siren()
	Sounds.out_loud(_siren)
	add_child(_siren)
	truck.siren_on = _siren
	_lamp.position = Vector3(0, Ambulance.TOP - 0.25, 1.2)
	_lamp.omni_range = 3.4
	_lamp.light_energy = 1.4
	_lamp.light_color = Color(0.95, 0.98, 1.0)
	_lamp.visible = false
	add_child(_lamp)


## Off, lights, lights and siren.
func set_mode(m: int) -> void:
	mode = clampi(m, 0, 2)
	if mode < 2:
		_siren.stop()
	elif not GameState.automated:
		_siren.play()


func next_mode() -> void:
	set_mode((mode + 1) % 3)
	GameState.toast.emit(MODES[mode] + ".", "info")


func _exit_tree() -> void:
	if is_instance_valid(truck):
		_way.off(truck.traffic)


func _process(delta: float) -> void:
	_open = move_toward(_open, 1.0 if doors else 0.0, delta * 1.6)
	for i in 2:
		_doors[i].rotation.y = (1.0 if i == 1 else -1.0) * smoothstep(0.0, 1.0, _open) * 1.75
	_lamp.visible = lit or _open > 0.1
	var t := Time.get_ticks_msec() / 1000.0
	for q: Array in _lights:
		var on: bool = mode > 0 and fmod(t * 1.9 + q[1] * 0.5, 1.0) < 0.5 and (GameState.reduce_flashing or fmod(t * 8.0, 1.0) < 0.6)
		q[0].emission_energy_multiplier = 8.0 if on else 0.05
		if q[2] != null:
			q[2].visible = mode > 0
			q[2].light_energy = (6.0 if on else 0.0) * (1.0 if GameState.night > 0.2 else 0.3)
	_way.step(delta, mode == 2 and truck.driver != null, truck.traffic, truck.global_transform, truck.speed)
	if mode == 0 or truck.traffic == null:
		return
	if shine.is_valid() and truck.driver:
		for q: Array in shine.call(truck.global_position, -truck.global_basis.z):
			if q[0] != _next:
				_next = q[0]
				if not q[1] and not (q[0] as SignalSite).evp.is_empty():
					held += 1
