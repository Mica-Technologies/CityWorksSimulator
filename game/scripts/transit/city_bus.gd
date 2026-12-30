class_name CityBus
extends Truck
## A transit bus that is driven: how it goes, stops and swings round a corner, what the driver sees and presses, and
## what everybody aboard feels of it. Its machinery is a BusSystems and its looks a BusRig.

signal jolted(what: String, how: float)      # "brake", "corner", "hit": enough to throw somebody who stands
signal inspected(point: String)              # looked at on the walk-around
signal called                                # the handset was picked up
signal hit(speed: float)

## Pressed at the wheel: [action, see Keys, control, words].
const KEYS := [["bus_front", "front", "Front door"], ["bus_rear", "rear", "Rear door"], ["bus_kneel", "kneel", "Kneel"], ["bus_ramp", "ramp", "Ramp"], ["bus_left", "left", "Left signal"], ["bus_right", "right", "Right signal"],
	["bus_hazards", "hazards", "Hazards"], ["bus_park", "park", "Parking brake"], ["bus_horn", "horn", "Horn"], ["bus_call", "call", "Call the garage"]]
const HARSH := 3.1                  # m/s2 that throws somebody off their feet, forward or back
const LEAN := 2.7                   # and sideways

var sys := BusSystems.new()
var rig: BusRig
var fleet := 0
var pedal := 0.0
var hard := false                   # the brake is floored
var load_kg := 0.0
var felt := 0.0                     # how hard it is pulling or braking now, smoothed, m/s2
var swing := 0.0                    # and how hard it goes round, m/s2
var backing := false
var on_curb := false
var wants_out := false              # it stands at a stop, shut and with the left signal on: drivers may let it out
var rain := 0.0                     # how hard it rains: 0, 0.6 or 1
var at_wheel := 0.0                 # seconds since the driver sat down
var _base := 7.0
var _box := {}
var _blink := 0.0
var _stopped := 0.0
var _jolt := 0.0
var _rim := MeshInstance3D.new()
var _dash: Label3D
var mirrors := true                 # whether they show anything: only a measurement turns them off
var _glasses: Array = []             # [viewport, camera, place, turn]
var _odd := 0                        # which mirror is next
var _glass_t := 0.0                  # and when, in seconds
var _spin := 0.0
var _points := {}
var _was_turn := 0.0
var _hiss := false


static func make(size: String, number := 0) -> CityBus:
	var b := CityBus.new()
	b.kind = "city_bus"
	b.burns = "bus"
	b.fleet = number
	b.rig = BusRig.make(size)
	return b


func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# After the player, whose view it sets at the wheel.
	process_priority = 10
	_base = float(rig.q.rear) - float(rig.q.front)
	add_child(rig)
	var l: float = rig.q.l
	# High enough off the road for its overhang to pass over a kerb.
	_solid(Vector3(0, 1.75, 0), Vector3(BusRig.W * 2.0, 2.5, l * 2.0))
	_sounds()
	_lights()
	_controls()
	_cab()
	sys.said.connect(_said)
	rig.pose(sys)


func half() -> float:
	return float(rig.q.l)


func _needs() -> float:
	return half() + 0.5


func _solid(at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = at
	add_child(cs)


# ---------------------------------------------------------------- building

func _sound(name_: String, stream: AudioStream, at: Vector3, unit := 4.0, far := 60.0) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = stream
	a.position = at
	a.unit_size = unit
	a.max_distance = far
	add_child(a)
	_box[name_] = a


static func chime() -> AudioStreamWAV:
	return TrashSounds._one("stop_bell", 0.9, func(t: float) -> float: return (sin(TAU * 1318.0 * t) * exp(-t * 5.0) + 0.7 * sin(TAU * 1046.0 * maxf(0.0, t - 0.16)) * (exp(-(t - 0.16) * 5.0) if t > 0.16 else 0.0)) * minf(1.0, t * 200.0) * 0.55)


## Before a stop is called out: two soft notes, lower than the bell of those who want to get off.
static func gong() -> AudioStreamWAV:
	return TrashSounds._one("stop_gong", 0.75, func(t: float) -> float: return (sin(TAU * 784.0 * t) * exp(-t * 6.0) + (0.9 * sin(TAU * 622.0 * (t - 0.24)) * exp(-(t - 0.24) * 6.0) if t > 0.24 else 0.0)) * minf(1.0, t * 120.0) * 0.4)


## The farebox takes a card, or coins fall into it.
static func paid(coins: bool) -> AudioStreamWAV:
	if not coins:
		return TrashSounds._one("fare_card", 0.22, func(t: float) -> float: return sin(TAU * (1760.0 if t < 0.09 else 2349.0) * t) * (0.35 if fmod(t, 0.11) < 0.085 else 0.0) * minf(1.0, t * 300.0))
	return TrashSounds._one("fare_coins", 1.1, func(t: float) -> float:
		var out := 0.0
		for k in 5:
			var u := t - 0.17 * k - 0.03 * (k % 2)
			if u > 0.0:
				out += (sin(TAU * (4100.0 + 370.0 * k) * u) + 0.6 * sin(TAU * (6300.0 - 240.0 * k) * u)) * exp(-u * 26.0)
		return out * 0.3)


func _sounds() -> void:
	Motor.fit(_engine, "bus")
	_engine.unit_size = 5.0
	_engine.max_distance = 80.0
	_engine.position = Vector3(0, 1.0, half() - 0.5)
	add_child(_engine)
	_sound("air", TrashSounds.air(), Vector3(0, 0.5, 0))
	_sound("hiss", TrashSounds.relief(), Vector3(0, 0.5, float(rig.q.front)))
	_sound("thud", TrashSounds.thud(), rig.front_door())
	_sound("bell", chime(), Vector3(0, 2.2, half() * -0.6), 3.0, 25.0)
	_sound("buzzer", TrashSounds.buzzer(), rig.eye() + Vector3(0, -0.7, -0.6), 1.5, 15.0)
	_sound("ramp", TrashSounds.reverse(), rig.front_door(), 3.0, 40.0)
	_sound("beep", TrashSounds.reverse(), Vector3(0, 1.0, half()), 6.0, 80.0)
	_sound("horn", Sounds.horn(0.7), Vector3(0, 1.0, -half()), 14.0, 220.0)
	_sound("card", paid(false), rig.farebox() + Vector3(0, 1.1, -0.28), 1.5, 12.0)
	_sound("coins", paid(true), rig.farebox() + Vector3(0, 1.0, -0.28), 1.5, 12.0)
	_sound("click", Sounds.small("clunk"), rig.eye() + Vector3(0, -0.6, -0.5), 1.5, 10.0)


func play(name_: String, db := 0.0, pitch := 1.0) -> void:
	var a: AudioStreamPlayer3D = _box[name_]
	a.volume_db = db
	a.pitch_scale = pitch
	a.play()


func _run(name_: String, on: bool, db := 0.0) -> void:
	var a: AudioStreamPlayer3D = _box[name_]
	if on and not a.playing:
		a.volume_db = db
		a.play()
	elif not on and a.playing:
		a.stop()


func _lights() -> void:
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.98, 0.86, -half() - 0.1)
		l.rotation_degrees.x = -4.0
		l.spot_range = 60.0
		l.spot_angle = 32.0
		Headlamps.lit(l)
		l.light_color = Color(1.0, 0.96, 0.90)
		l.visible = false
		add_child(l)
		_heads.append(l)


## A small thing by the driver's seat, not drawn for whoever is outside.
func _small(s: Solid) -> MeshInstance3D:
	var mi := s.node(rig, 0.05)
	mi.visibility_range_end = 15.0
	return mi


func _button(at: Vector3, col: String, name_: Variant, what: String, hint: Variant = "Press", r := 0.020) -> void:
	var s := Solid.new()
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(r * 1.35, 0.0), Vector2(r * 1.35, 0.006), Vector2(r, 0.008), Vector2(r, 0.018), Vector2(r * 0.8, 0.022), Vector2(0.0, 0.022)], col, 16)
	_small(s).position = at
	var u := Usable.make(rig, at + Vector3(0, 0.015, 0), Vector3.ONE * r * 3.2, name_, push.bind(what), hint)
	u.info = {"cab": true}


func _controls() -> void:
	var n := -half()
	var x := -BusRig.W + 0.14
	var y := 1.072
	_button(Vector3(x, y, n + 0.80), "#1f8a3a:0.3", "Front door", "front", func() -> String: return "Close it" if sys.front_want else "Open it", 0.026)
	_button(Vector3(x, y, n + 0.92), "#2a5d9a:0.3", "Rear door", "rear", func() -> String: return "Close it" if sys.rear_want else "Open it", 0.026)
	_button(Vector3(x, y, n + 1.04), "white", "Kneel", "kneel", func() -> String: return "Raise the front" if sys.kneel_want else "Lower the front step")
	_button(Vector3(x, y, n + 1.15), "#2f6db5:0.3", "Ramp", "ramp", func() -> String: return "Fold it in" if sys.ramp_want else "Fold it out")
	_button(Vector3(x, y, n + 1.30), "yellow", "Parking brake", "park", func() -> String: return "Let it off" if sys.parked else "Set it", 0.028)
	_button(Vector3(-0.42, 1.155, n + 0.42), "red", "Hazards", "hazards", "Turn them on or off")
	_button(Vector3(-0.32, 1.155, n + 0.42), "black", "Horn", "horn")
	# The handset to the garage hangs on the dash.
	var s := Solid.new()
	s.box(Vector3.ZERO, Vector3(0.022, 0.018, 0.075), "black", 0.015)
	_small(s).position = Vector3(-0.22, 1.18, n + 0.40)
	Usable.make(rig, Vector3(-0.22, 1.19, n + 0.40), Vector3(0.10, 0.09, 0.18), "Handset", push.bind("call"), "Call the garage").info = {"cab": true}
	# In and out by the front door, as everybody else.
	Usable.make(self, Vector3(BusRig.W + 0.05, 1.35, n + 0.97), Vector3(0.14, 1.9, 1.1), "Front door", func() -> void: get_in(GameState.player), "Get in and drive")
	# The points of the walk-around. The last two are looked at from the driver's seat.
	var ax: float = rig.q.front
	var bx: float = rig.q.rear
	var at := {"windshield": [Vector3(-0.3, 1.55, n - 0.02), Vector3(1.6, 0.9, 0.12)], "lights": [Vector3(0.0, 0.86, n - 0.08), Vector3(2.3, 0.34, 0.12)], "tire": [Vector3(BusRig.W, 0.55, ax), Vector3(0.14, 1.0, 1.0)],
		"ramp": [Vector3(BusRig.W + 0.15, 0.32, n + 0.97), Vector3(0.30, 0.26, 1.1)], "edge": [Vector3(BusRig.W + 0.03, 1.35, rig.rear_door().z), Vector3(0.14, 1.9, 1.1)], "rear": [Vector3(BusRig.W, 0.55, bx), Vector3(0.14, 1.0, 1.0)],
		"lamp": [Vector3(0.0, 1.5, half() + 0.05), Vector3(2.4, 0.7, 0.12)], "mirror": [Vector3(1.42, 1.90, n - 0.16), Vector3(0.30, 0.62, 0.22)], "extinguisher": [Vector3(-0.55, 0.78, n + 2.12), Vector3(0.22, 0.6, 0.22)], "seat": [Vector3(0.10, 1.25, n + 2.70), Vector3(0.9, 1.0, 0.3)]}
	for p: Array in BusSystems.POINTS:
		var inside: bool = p[0] in ["extinguisher", "seat"]
		var u := Usable.make(rig if inside else self, at[p[0]][0], at[p[0]][1], p[1], func() -> void: inspected.emit(p[0]), "Look it over")
		u.reach = 3.0
		if inside:
			u.info = {"cab": true}
		_points[p[0]] = u


func point(name_: String) -> Usable:
	return _points.get(name_)


func _cab() -> void:
	var n := -half()
	_rim.mesh = TrashModels.steering()
	_rim.position = Vector3(-0.74, 1.13, n + 0.84)
	_rim.visibility_range_end = BusRig.AWAY
	rig.add_child(_rim)
	DashDials.put(self, rig, Vector3(-0.74, 1.17, n + 0.47) + Basis(Vector3.RIGHT, -0.55) * Vector3(0, 0, 0.053), 0.55)
	BusDash.put(self, n)
	_dash = Label3D.new()
	_dash.font = UI.mono_font()
	_dash.font_size = 40
	_dash.pixel_size = 0.00062
	_dash.outline_size = 0
	_dash.modulate = Color(0.62, 0.95, 1.0)
	_dash.position = Vector3(-0.28, 1.40, n + 0.334)
	_dash.rotation = Vector3(-0.18, -0.35, 0)
	_dash.visibility_range_end = 4.0
	_dash.line_spacing = -3.0
	rig.add_child(_dash)
	var s := Solid.new()
	s.box(Transform3D(Basis.from_euler(Vector3(-0.18, -0.35, 0)), Vector3(-0.28, 1.40, n + 0.32)), Vector3(0.155, 0.11, 0.010), "screen", 0.006)
	s.box(Transform3D(Basis.from_euler(Vector3(-0.18, -0.35, 0)), Vector3(-0.283, 1.40, n + 0.312)), Vector3(0.17, 0.125, 0.012), "trim", 0.01)
	s.rod(Vector3(-0.28, 1.14, n + 0.30), Vector3(-0.28, 1.30, n + 0.30), 0.012, "trim", 8)
	_small(s)
	# The two big mirrors are cameras looking back, drawn the wrong way round as a mirror does.
	for m: Array in [[Vector3(1.42, 1.98, n - 0.122), 0.16, 0.05], [Vector3(-1.50, 1.78, n + 0.378), -0.10, -0.05]]:
		var v := SubViewport.new()
		v.size = Vector2i(200, 340)
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(v)
		var c := Camera3D.new()
		c.fov = 42.0
		c.far = 100.0
		v.positional_shadow_atlas_size = 0      # no lamp shadows in there
		v.mesh_lod_threshold = 4.0
		v.add_child(c)
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.205, 0.365)
		mi.mesh = qm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = v.get_texture()
		mat.uv1_scale = Vector3(-1, 1, 1)
		mat.uv1_offset = Vector3(1, 0, 0)
		mi.material_override = mat
		mi.position = m[0]
		mi.visible = false
		rig.add_child(mi)
		# The little round one under it, for what is close by.
		var wide := mat.duplicate() as StandardMaterial3D
		wide.uv1_scale = Vector3(-1, 0.42, 1)
		wide.uv1_offset = Vector3(1, 0.50, 0)
		var under := MeshInstance3D.new()
		var qu := QuadMesh.new()
		qu.size = Vector2(0.18, 0.12)
		under.mesh = qu
		under.material_override = wide
		under.position = Vector3(0, -0.29, 0.001)
		mi.add_child(under)
		_glasses.append([v, c, m[0], float(m[2]), mi])


# ---------------------------------------------------------------- what is pressed, and what it says

func _tell(no: String) -> void:
	if no != "":
		GameState.toast.emit(no, "warn")


func push(what: String) -> void:
	play("click", -8.0, 1.2)
	match what:
		"horn": play("horn")
		"call": called.emit()
		_: _tell(sys.press(what))


func _said(what: String) -> void:
	match what:
		"door":
			play("air", -6.0, 1.1)
			sys.use_air(2.0)
		"kneel":
			play("hiss", -5.0)
			sys.use_air(4.0)
		"brake": play("hiss", -3.0, 1.2)
		"bell": play("bell", 0.0)
		"fault": play("buzzer", -4.0)


## What the display by the wheel shows.
func show_text(text: String, bad := false) -> void:
	_dash.text = text
	var most := 1
	for l in text.split("\n"):
		most = maxi(most, l.length())
	_dash.pixel_size = minf(0.00062, 0.29 / (most * 24.0))
	_dash.modulate = Color(1.0, 0.55, 0.25) if bad else Color(0.62, 0.95, 1.0)


# ---------------------------------------------------------------- driving

func get_in(pl: Player) -> void:
	if pl == null or driver:
		return
	GameState.truck = self
	driver = pl
	at_wheel = 0.0
	pl.truck = self
	pl.face(0.0, -0.10)
	pl.collision_layer = 0
	pl.collision_mask = 0
	_engine.play()


## Nobody is left behind with one foot on the step.
func stays() -> String:
	if not sys.shut() or sys.front_want or sys.rear_want or sys.ramp > 0.02:
		return "Shut the doors first, so nobody is left standing at them."
	return "Somebody's at the bike rack in front of you. Wait until they're clear." if sys.at_rack else ""


func lightness() -> float:
	return 0.05


func held_still() -> bool:
	return super() or sys.held() != ""


func get_out() -> void:
	var pl := driver
	# Taken somewhere without the drive, the bus is parked on the way.
	if pl.frozen:
		speed = 0.0
		sys.parked = true
	if absf(speed) > 0.3:
		_tell("Stop first.")
		return
	if not sys.parked:
		_tell("Set the parking brake before you leave the seat.")
		return
	var at := foot_at(Vector3(BusRig.W + 0.75, 0, -half() + 0.97))
	if at == Vector3.INF:
		return
	driver = null
	speed = 0.0
	pl.truck = null
	pl.collision_layer = 4
	pl.collision_mask = 3
	pl.global_position = at
	var look := global_basis.x
	pl.face(atan2(-look.x, -look.z))
	_engine.stop()


func flat_out() -> float:
	return sys.top()


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	sys.speed = absf(speed)
	if driver == null and absf(speed) < 0.01:
		felt = 0.0
		swing = 0.0
		return
	var before := speed
	hard = brake
	var heavy := 1.0 + load_kg / float(rig.q.kg)
	var no := sys.held()
	_stopped = _stopped + delta if absf(speed) < 0.05 else 0.0
	backing = gas < 0.0 and speed <= 0.05 and no == "" and (_stopped > 0.7 or speed < -0.05)
	if brake:
		speed = move_toward(speed, 0.0, delta * 6.2 / heavy)
	elif no != "":
		speed = move_toward(speed, 0.0, delta * 2.6)
		if gas > 0.0 and at_wheel > 1.0 and _stopped > 0.2 and not _hiss:
			_hiss = true
			_tell(no)
	elif gas < 0.0 and speed > 0.05:
		# The longer the pedal is held, the harder it bites: a gentle foot stops it gently.
		pedal = move_toward(pedal, 1.0, delta * 0.55)
		speed = move_toward(speed, 0.0, delta * lerpf(0.9, 2.9, pedal) * absf(gas) / heavy)
	elif gas > 0.0 and speed < -0.05:
		speed = move_toward(speed, 0.0, delta * 2.0)
	elif gas > 0.0:
		var top := sys.top()
		speed = move_toward(speed, gas * top, delta * (1.55 / heavy * (1.0 - 0.82 * clampf(absf(speed) / top, 0.0, 1.0)) if speed < top else 2.0))
	elif backing:
		speed = move_toward(speed, -2.4, delta * 0.8)
	else:
		speed = move_toward(speed, 0.0, delta * 0.45)
	if gas <= 0.0:
		_hiss = false
	if gas >= 0.0:
		pedal = move_toward(pedal, 0.0, delta * 2.0)
	if (brake or pedal > 0.0) and speed == 0.0 and before != 0.0:
		play("hiss", -10.0, 1.3)
		sys.use_air(3.0)
	_ground_says(delta, before)
	steer = move_toward(steer, turn * lerpf(0.78, 0.06, clampf(absf(speed) / 18.0, 0.0, 1.0)), delta * (0.80 if turn != 0.0 else 1.4))
	var yaw := foot.turned(speed / _base * tan(steer), speed)
	_basis_y += yaw * delta + skid.step(delta, gas, turn, yaw)
	# It turns about its back axle: the nose swings wide and the tail the other way.
	var slip := yaw * float(rig.q.rear)
	_settle(minf(1.0, delta * 9.0))
	velocity = -global_basis.z * speed - global_basis.x * (slip - skid.side)
	velocity.y = 0.0
	var was := global_position
	if speed != 0.0:
		move_and_slide()             # while it stands, a car that touches it would push it along
	global_position.y = _y
	var went := Vector2(global_position.x - was.x, global_position.z - was.z).length() / maxf(delta, 0.001)
	if went < velocity.length() * 0.6 and absf(speed) > 1.2:
		if absf(speed) > 2.0:
			lost = blow()
			say_bump()
			hit.emit(absf(speed))
			play("thud", 2.0, 0.8)
			jolted.emit("hit", 8.0)
		speed *= 0.2
		skid.stop()
		before = speed
	if foot.told:
		foot.told = false
		jolted.emit("rough", 0.5)
	_feel(delta, (speed - before) / maxf(delta, 0.001), speed * (yaw + skid.turns))
	_spin -= speed * delta / TrashModels.TYRE
	var behind := _back_wheels(-speed * delta / TrashModels.TYRE)
	for w in rig.wheels:
		w.rotation.y = steer if w.get_meta("front") else 0.0
		(w.get_node("Spin") as Node3D).rotation.x = _spin if w.get_meta("front") else behind
	# A signal cancels itself when the wheel comes back from a turn, but not on a bus that stands and waits for a gap.
	if absf(steer) > 0.25 and signf(steer) == -signf(float(sys.turn)):
		_was_turn = 1.0
	elif _was_turn > 0.0 and absf(steer) < 0.08:
		_was_turn = 0.0
		if absf(speed) > 1.0:
			sys.turn = 0


func _feel(delta: float, along: float, across: float) -> void:
	felt = lerpf(felt, along, minf(1.0, delta * 5.0))
	swing = lerpf(swing, across, minf(1.0, delta * 5.0))
	_jolt = maxf(0.0, _jolt - delta)
	if _jolt > 0.0:
		return
	if felt < -HARSH:
		_jolt = 3.0
		jolted.emit("brake", -felt)
	elif absf(swing) > LEAN:
		_jolt = 3.0
		jolted.emit("corner", absf(swing))


## Sits on the road by its wheels.
func _settle(k: float) -> void:
	var yaw := Basis(Vector3.UP, _basis_y)
	var o := global_position
	var f0: float = rig.q.front
	var f1: float = rig.q.rear
	var y0 := o.y + 1.4
	var a := _g(o + yaw * Vector3(1.1, 0, f0), y0)
	var b := _g(o + yaw * Vector3(-1.1, 0, f0), y0)
	var c := _g(o + yaw * Vector3(1.1, 0, f1), y0)
	var d := _g(o + yaw * Vector3(-1.1, 0, f1), y0)
	# One wheel up and the others not: a road that leans does it to both axles.
	on_curb = absf((a - b) - (c - d)) > 0.12
	var front := (a + b) / 2.0
	var back := (c + d) / 2.0
	_y = lerpf(o.y, lerpf(front, back, -f0 / (f1 - f0)), k)
	var ahead := yaw * Vector3(0, 0, f0 - f1) + Vector3(0, front - back, 0)
	var side := yaw * Vector3(2.2, 0, 0) + Vector3(0, (a - b + c - d) / 2.0, 0)
	_tilt = foot.shake(Basis.looking_at(ahead.normalized(), side.cross(ahead).normalized()))
	_y += foot.up * k
	global_basis = global_basis.orthonormalized().slerp(_tilt, k) if k < 1.0 else _tilt
	global_position.y = _y


func _g(at: Vector3, top: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, top, at.z), Vector3(at.x, top - 8.0, at.z), 1)
	var hit_ := get_world_3d().direct_space_state.intersect_ray(q)
	return hit_.position.y if not hit_.is_empty() else (global_position.y if is_inside_tree() else 0.0)


## Where the bus stands at a stop: x how far its doors are from the kerb, y how far its front door is past the sign.
func beside(stop: Dictionary) -> Vector2:
	var h: Vector3 = stop.h
	var r := h.cross(Vector3.UP)
	var p: Vector3 = stop.p
	var f := global_transform * rig.front_door() - p
	var b := global_transform * rig.rear_door() - p
	return Vector2(maxf(-f.dot(r), -b.dot(r) - 0.25), f.dot(h))


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	super(delta)
	sys.tick(delta, driver != null)
	rig.pose(sys)


func _process(delta: float) -> void:
	at_wheel += delta
	var dark := GameState.night > 0.1
	var on := driver != null
	for l in _heads:
		l.visible = dark and on
	_blink = fmod(_blink + delta, 0.72)
	var lit := _blink < 0.36
	var braking := on and (pedal > 0.0 or sys.held() != "" or absf(speed) < 0.02 or felt < -0.9)
	rig.light("head", 5.0 if dark and on else (1.2 if on else 0.0))
	rig.light("tail", 1.6 if dark and on else 0.0)
	rig.light("marker", 1.8 if dark and on else 0.0)
	rig.light("left", 4.5 if lit and (sys.turn < 0 or sys.hazards) else 0.0)
	rig.light("right", 4.5 if lit and (sys.turn > 0 or sys.hazards) else 0.0)
	rig.light("brake_right", 5.0 if braking else (1.2 if dark and on else 0.0))
	rig.light("brake_left", 0.0 if sys.defects.has("lamp") else (5.0 if braking else (1.2 if dark and on else 0.0)))
	rig.light("back", 4.0 if backing else 0.0)
	rig.entry.visible = dark and sys.front > 0.2
	rig.night(dark, on, sys.front)
	rig.wipe(delta, rain if on else 0.0, on)
	_run("beep", backing, -3.0)
	_run("ramp", sys.ramp > 0.01 and sys.ramp < 0.99, -10.0)
	_run("buzzer", on and sys.air < BusSystems.LOW_AIR, -8.0)
	Motor.run(_engine, absf(speed) / 30.0 + maxf(0.0, felt) * 0.10)
	_engine.volume_db = -9.0 + minf(5.0, absf(speed) * 0.3) + maxf(0.0, felt) * 2.0
	if driver:
		eyes = rig.transform * rig.eye()
		_sit()


func _sit() -> void:
	var pl := driver
	# The eyes last: they go along when the player is moved.
	pl.global_position = global_position
	var b := rig.global_basis * Basis(Vector3.UP, pl._yaw) * Basis(Vector3.RIGHT, pl._pitch)
	pl.cam.global_transform = Transform3D(b.orthonormalized(), rig.to_global(rig.eye()) + global_basis.y * 0.002 * sin(Time.get_ticks_msec() * 0.05))
	_rim.rotation = Vector3(-0.95, 0, 0)
	_rim.rotate_object_local(Vector3.BACK, smooth.steer * 7.0)
	# One mirror at a time, turn about, 30 pictures a second between them and never two frames running.
	_glass_t -= get_process_delta_time()
	var next := -1
	if _glass_t <= 0.0:
		_glass_t = maxf(_glass_t + 1.0 / 30.0, get_process_delta_time() * 1.5)
		_odd = 1 - _odd
		next = _odd
	for i in _glasses.size():
		var g: Array = _glasses[i]
		var see: bool = pl._yaw < (0.6 if i == 0 else 1.7) and pl._yaw > (-1.7 if i == 0 else -0.6)
		(g[4] as Node3D).visible = see
		(g[0] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE if see and mirrors and next == i and GameState.quality > 0 else SubViewport.UPDATE_DISABLED
		if see and next == i:
			(g[1] as Camera3D).global_transform = rig.global_transform * Transform3D(Basis(Vector3.UP, PI + float(g[3])) * Basis(Vector3.RIGHT, -0.12), g[2] + Vector3(signf(g[2].x) * 0.02, 0.0, 0.03))
	if pl.frozen:
		return
	var from := pl.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - pl.cam.global_basis.z * 1.8, Usable.LAYER)
	var hit_ := get_world_3d().direct_space_state.intersect_ray(q)
	pl.target = hit_.collider if not hit_.is_empty() and hit_.collider is Usable and rig.is_ancestor_of(hit_.collider) else null


func _unhandled_input(e: InputEvent) -> void:
	if driver == null or driver.frozen:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		if driver.target and driver.target.act.is_valid():
			driver.target.act.call()
	elif e is InputEventKey and e.pressed and not e.echo:
		for k: Array in KEYS:
			if e.is_action(k[0]):
				push(k[1])


## The street of a bus has nobody to go up a pole, and no cones to set.
func set_cones(on: bool) -> void:
	if not on:
		cones = false


func be_van() -> void:
	pass


## What it has been through, for the books.
func pack() -> Dictionary:
	return {"kind": rig.kind, "fleet": fleet, "defects": sys.defects.keys()}
