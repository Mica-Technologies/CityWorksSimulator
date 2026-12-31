class_name TrashTruck
extends Truck
## A garbage truck that is driven, loaded and worked. Drives as Truck does, but heavier the fuller it is; its machine is
## a Packer, its looks a TrashRig. In the cab the same buttons are worked by looking at them, or by keys (KEYS).

signal loaded(kind: String, kg: float, from: Node)      # something went into the hopper
signal carted(cart: TrashCart)                          # a cart was emptied into it
signal crushed(kind: String)
signal dumped(kg: float, at: Vector3)                   # some of the load came out
signal emptied
signal tipped(box: TrashDumpster)                       # a dumpster was emptied into it
signal trouble(what: String)                            # a fault showed, a rule was broken: see TROUBLE
signal hot(heat: float)
signal hit(speed: float)

const TROUBLE := {"near": "You reached in while the plates were moving.", "under": "You stood under the open tailgate.", "gate_drive": "You drove with the tailgate up.", "wires": "The arms went up under wires.", "propane": "A gas cylinder went off in the hopper.", "spill": "It fell in the road.", "over": "The truck is over its weight."}
const SCREEN_HZ := 15.0              # pictures a second from the camera at the back
## Held or pressed at the wheel: [its name in Keys.LIST, packer lever or button, direction, words].
const KEYS := [["trash_pto", "pto", 0, "Pump"], ["trash_pack", "pack", 0, "Pack"], ["trash_reverse", "reverse", 0, "Reverse the packer"], ["trash_stop", "stop", 0, "STOP"], ["trash_throttle", "throttle", 0, "Fast idle"], ["trash_key", "key", 0, "Tailgate key"],
	["trash_gate_up", "gate", 1, "Tailgate up"], ["trash_gate_down", "gate", -1, "Tailgate down"], ["trash_eject_out", "eject", 1, "Blade out"], ["trash_eject_in", "eject", -1, "Blade in"], ["trash_horn", "horn", 0, "Horn"], ["trash_beacon", "beacon", 0, "Beacon"]]
const KEYS_SIDE := [["arm_out", "out", 1, "Arm out"], ["arm_in", "out", -1, "Arm in"], ["arm_up", "up", 1, "Lift"], ["arm_down", "up", -1, "Lower"], ["arm_grip", "grip", 1, "Grip"], ["arm_let_go", "grip", -1, "Let go"]]
const KEYS_FRONT := [["arms_up", "arms", 1, "Arms up"], ["arms_down", "arms", -1, "Arms down"], ["forks_back", "forks", 1, "Forks back"], ["forks_forward", "forks", -1, "Forks forward"]]
const MUST := 0.35
const HEAPS := 1.9                   # cubic metres of things, by the boxes round them, that fill a front loader's hopper to the edge

var packer: Packer
var rig: TrashRig
var p: Dictionary
var fleet := 0
var dirt := 0.35
var wear := 0.0
var beacon_on := false
var backing := false
var route_node: Node3D              # where loose things are put; the truck's parent when not set
var reached_at := 0.0                 # how far out the arm was when it took the cart
var cart: TrashCart                  # on the tipper or in the arm
var dumpster: TrashDumpster          # on the forks
var helper_seen := true
var spin := 0.0
var trail := 0.0                     # litres of juice dripped on the road
var watch: TrashWatch                # ways to look into the hopper
var _box := {}                       # sounds
var _exhaust: GPUParticles3D
var _smoke: GPUParticles3D
var _flame: GPUParticles3D
var _fire_light: OmniLight3D
var _juice: GPUParticles3D
var _catch: Area3D
var _hopper_u: Usable
var _pile: MeshInstance3D
var _pile_kg := 0.0
var _smash := 0
var _held_u: Usable                  # a lever held with the mouse
var _held_what := []
var _screen: SubViewport
var _screen_cam: Camera3D
var _dash: Label3D
var _panel: Label3D
var _needle: Node3D
var _wheelbase := 5.3
var _look_t := 0.0
var _was_night := -1.0
var _warned := {}
var _screen_t := 0.0
var _keyed := {}                     # lever -> the action of the key that holds it
var _blink := 0.0
var _turning := 0
var _leaving := 0.0
var _shake := 0.0
var _squat := 0.0                    # how hard it leans on its springs under the packer
var _creak := 0.0
var _leaks: Array[Decal] = []
var _slab: TrashSlab
var _falling: Array = []             # what still has to slide out of the cart or dumpster over the hopper
var _from: Node3D
var _sweep := 0.0                    # side: seconds until the packer sweeps in what a cart has left
var _drip := 0.0
var _hang := 0.0
var _miss := false
var _cab_light := OmniLight3D.new()
var _solids: Array[CollisionShape3D] = []


static func make(kind_: String, number := 0) -> TrashTruck:
	var t := TrashTruck.new()
	t.kind = kind_
	t.fleet = number
	t.p = TrashModels.SPEC[kind_]
	t.packer = Packer.new(kind_, number + 1)
	t.packer.heaped = t.heaped
	t.dirt = 0.72 if kind_ == "packmule" else 0.34
	return t


func _ready() -> void:
	TrashSounds.warm()
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# After the player, whose view it sets at the wheel.
	process_priority = 10
	var ax: Array = p.axles
	_wheelbase = (float(ax[1]) + float(ax[-1])) / 2.0 - float(ax[0])
	rig = TrashRig.make(kind, packer, dirt)
	add_child(rig)
	packer.said.connect(_said)
	_build_solids()
	_build_sounds()
	_build_lights()
	_build_controls()
	_build_cab()
	watch = TrashWatch.of(self)
	add_child(watch)
	rig.crush.cracked.connect(_cracked)
	_slab = TrashSlab.of(self, p)
	add_child(_slab)
	_slab.landed.connect(func(at: Vector3, big: bool) -> void:
		TrashFx.burst(self, to_local(at), "dust", 8, 0.9, Vector3(0.5, 0.1, 0.4), 2.0)
		if big:
			play("thud", 3.0, 0.7))
	_exhaust = TrashFx.stream(self, _stack(), "exhaust", Vector3(0.03, 0.02, 0.03))
	var mouth := hopper_mid()
	_smoke = TrashFx.stream(self, mouth, "smoke", Vector3(0.7, 0.2, 0.3))
	_flame = TrashFx.stream(self, mouth - Vector3(0, 0.3, 0), "flame", Vector3(0.7, 0.1, 0.35))
	_fire_light = OmniLight3D.new()
	_fire_light.position = mouth
	_fire_light.light_color = Color(1.0, 0.45, 0.12)
	_fire_light.omni_range = 9.0
	_fire_light.visible = false
	add_child(_fire_light)
	if p.type == "rear":
		_juice = TrashFx.stream(self, Vector3(0, float(p.floor) - 0.45, float(rig.q.sill.x) - 0.6), "juice", Vector3(0.8, 0.01, 0.2))


func _exit_tree() -> void:
	TrashSounds.settle()
	TrashBreak.settle()


func _stack() -> Vector3:
	var low: bool = p.cab == "low"
	return Vector3(-float(p.w) + 0.14, float(p.top) + 0.25, -float(p.l) + (2.22 if low else 3.1))


## The middle of the opening things are thrown through.
func hopper_mid() -> Vector3:
	if p.type == "rear":
		return Vector3(0, float(p.floor) + 0.55, float(rig.q.down.x) + 0.35)
	return Vector3(0, 2.75 if p.type == "side" else 3.0, packer.ram_from() + packer.hop_len() * 0.5)


# ---------------------------------------------------------------- building it

func _solid(parent: Node3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = at
	parent.add_child(cs)
	return cs


func _build_solids() -> void:
	var l: float = p.l
	var w: float = p.w
	var z1: float = p.body[1]
	var y: float = p.floor
	var t: float = p.top
	# The cab, and the frame under everything; high enough off the road to climb a kerb.
	var cab := 2.0 if p.cab == "low" else 2.94
	_solid(self, Vector3(0, 1.60, -l + cab / 2.0), Vector3(w * 2.0, 2.30, cab))
	_solid(self, Vector3(0, 0.80, 0.3), Vector3(w * 2.0, 0.60, l * 2.0 - 2.4))
	if p.type == "rear":
		_solid(self, Vector3(0, (y + t) / 2.0, (float(p.body[0]) + z1) / 2.0), Vector3(w * 2.0, t - y, z1 - float(p.body[0])))
		var q: Dictionary = rig.q
		for e: float in [-1.0, 1.0]:
			_solids.append(_solid(self, Vector3(e * (float(q.x) + 0.10), (y + t) / 2.0 - 0.1, z1 + 0.95 * float(q.k)), Vector3(0.20, t - y, 1.86 * float(q.k))))
		_solids.append(_solid(self, Vector3(0, t - 0.12, z1 + 0.80 * float(q.k)), Vector3(w * 2.0, 0.24, 1.5 * float(q.k))))
		# The trough, in flat pieces.
		var line := TrashModels.trough(p)
		for i in range(1, line.size()):
			var a: Vector2 = line[i - 1]
			var b: Vector2 = line[i]
			var m := (a + b) / 2.0
			var d := b - a
			var cs := _solid(self, Vector3(0, m.y, m.x), Vector3(float(q.x) * 2.0, 0.10, d.length() + 0.02))
			cs.rotation.x = -atan2(d.y, d.x)
			cs.position -= cs.basis.y * 0.05
			_solids.append(cs)
	else:
		var z0 := -2.62 if p.type == "side" else -2.86
		var top := 3.05 if p.type == "side" else 3.30
		var a: float = p.body[0]
		_solid(self, Vector3(0, (y + t) / 2.0, (a + z1) / 2.0), Vector3(w * 2.0, t - y, z1 - a))
		_solid(self, Vector3(0, y - 0.05, (z0 + a) / 2.0), Vector3(w * 2.0, 0.10, a - z0))
		for e: float in [-1.0, 1.0]:
			_solid(self, Vector3(e * (w - 0.05), (y + top) / 2.0, (z0 + a) / 2.0), Vector3(0.12, top - y, a - z0))
		_solid(self, Vector3(0, (y + top) / 2.0, z0), Vector3(w * 2.0, top - y, 0.10))
		_solids.append(_solid(self, Vector3(0, (y + t) / 2.0, z1 + 0.22), Vector3(w * 2.0, t - y, 0.40)))
	# What falls into the hopper and lies still becomes the machine's.
	_catch = Area3D.new()
	_catch.collision_layer = 0
	_catch.collision_mask = Usable.LAYER
	_catch.monitorable = false
	add_child(_catch)
	if p.type == "rear":
		_solid(_catch, Vector3(0, y + 0.55, float(rig.q.down.x) + 0.14), Vector3(float(rig.q.x) * 2.0, 1.75, 1.90 * float(rig.q.k)))
	else:
		_solid(_catch, Vector3(0, y + 0.85, packer.ram_from() + packer.hop_len() / 2.0), Vector3(w * 2.0 - 0.1, 1.7, packer.hop_len() + 0.1))


func _sound(name_: String, stream: AudioStream, at: Vector3, unit := 5.0, far := 70.0) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = stream
	a.position = at
	a.unit_size = unit
	a.max_distance = far
	add_child(a)
	_box[name_] = a


func _build_sounds() -> void:
	Motor.fit(_engine, "truck")
	_engine.unit_size = 6.0
	_engine.max_distance = 80.0
	_engine.position = Vector3(0, 1.0, -float(p.l) + 1.2)
	add_child(_engine)
	var back := hopper_mid()
	_sound("pump", TrashSounds.pump(), Vector3(0, 1.0, 0), 4.0)
	_sound("groan", TrashSounds.groan(), back, 5.0)
	_sound("strain", TrashSounds.strain(), back, 4.0)
	_sound("hiss", TrashSounds.relief(), back)
	_sound("thud", TrashSounds.thud(), back)
	_sound("clang", TrashSounds.clang(), back)
	_sound("air", TrashSounds.air(), Vector3(0, 0.6, 1.0))
	_sound("beep", TrashSounds.reverse(), Vector3(0, 1.0, float(p.body[1]) + 1.0), 7.0, 90.0)
	_sound("buzzer", TrashSounds.buzzer(), Vector3(0, 2.0, -float(p.l) + 1.0), 2.0, 20.0)
	_sound("horn", Sounds.horn(0.62), Vector3(-0.45, 2.9, -float(p.l) + 0.6), 14.0, 250.0)
	_sound("fire", TrashSounds.fire() if packer.heat > 0.0 else null, back)
	_sound("click", Sounds.small("clunk"), back, 2.0, 15.0)
	for i in 4:
		_sound("smash%d" % i, null, back, 6.0, 80.0)


func play(name_: String, db := 0.0, pitch := 1.0) -> void:
	var a: AudioStreamPlayer3D = _box[name_]
	a.volume_db = db
	a.pitch_scale = pitch
	a.play()


func _run(name_: String, on: bool, db := 0.0, pitch := 1.0) -> void:
	var a: AudioStreamPlayer3D = _box[name_]
	if on:
		if not a.playing:
			a.play()
		a.volume_db = lerpf(a.volume_db, db, 0.2)
		a.pitch_scale = pitch
	elif a.playing:
		a.stop()


func _build_lights() -> void:
	var low: bool = p.cab == "low"
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.88, 0.72 if low else 1.02, -float(p.l) - 0.20)
		l.rotation_degrees.x = -4.0
		l.spot_range = 60.0
		l.spot_angle = 32.0
		Headlamps.lit(l)
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_beacon.position = rig.get_meta("beacon")
	_beacon.omni_range = 16.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	# White light over the hopper.
	var w := SpotLight3D.new()
	if p.type == "rear":
		w.position = Vector3(0, float(p.floor) + 1.30, float(p.body[1]) + 1.95)
		w.rotation_degrees = Vector3(-72, 0, 0)
	else:
		w.position = Vector3(0, float(p.top) + 0.1, float(p.body[0]) + 0.2)
		w.rotation_degrees = Vector3(-60, 0, 0)
	w.spot_range = 7.0
	w.spot_angle = 62.0
	w.light_energy = 3.0
	w.visible = false
	w.name = "Work"
	add_child(w)


# ---------------------------------------------------------------- buttons and levers

func _tell(no: String) -> void:
	if no != "":
		GameState.toast.emit(no, "warn")


func _push(b: String) -> void:
	play("click", -6.0, 1.2)
	if b == "horn":
		play("horn")
	elif b == "beacon":
		beacon_on = not beacon_on
	elif b == "stop" and packer.stop:
		packer.press("release")
	else:
		_tell(packer.press(b))
	rig.pose()


## A round button on a panel: pressed by looking at it.
func _button(parent: Node3D, at: Vector3, out: Vector3, col: String, name_: Variant, what: String, r := 0.022, hint: Variant = "Press") -> Usable:
	var s := Solid.new()
	s.turned(Vector3.ZERO, out, [Vector2(r * 1.35, 0.0), Vector2(r * 1.35, 0.007), Vector2(r * 1.05, 0.009)], "steel", 18)
	if what == "stop":
		s.turned(Vector3.ZERO, out, [Vector2(r * 0.6, 0.0), Vector2(r * 0.6, 0.018), Vector2(r * 1.5, 0.020), Vector2(r * 1.5, 0.030), Vector2(r * 1.1, 0.039), Vector2(0.0, 0.041)], col, 20)
	else:
		s.turned(Vector3.ZERO, out, [Vector2(r, 0.0), Vector2(r, 0.014), Vector2(r * 0.8, 0.018), Vector2(0.0, 0.018)], col, 18)
	s.node(parent, 0.05).position = at
	var size := Vector3.ONE * r * 3.0
	return Usable.make(parent, at + out * 0.01, size, name_, _push.bind(what), hint)


## A lever that moves something while it is held: E or a click at either end, let go to stop.
func _lever(parent: Node3D, at: Vector3, out: Vector3, name_: String, what: String, up_: String, down_: String, col := "black") -> void:
	var s := Solid.new()
	s.turned(Vector3.ZERO, out, [Vector2(0.028, 0.0), Vector2(0.022, 0.018), Vector2(0.0, 0.02)], "trim", 14)
	s.rod(Vector3.ZERO, out * 0.12, 0.007, "steel", 8)
	s.turned(out * 0.13, out, [Vector2(0.0, -0.022), Vector2(0.018, -0.012), Vector2(0.021, 0.0), Vector2(0.018, 0.012), Vector2(0.0, 0.022)], col, 14)
	var n := s.node(parent, 0.05)
	n.position = at
	for e: float in [1.0, -1.0]:
		var u := Usable.make(parent, at + out * 0.07 + Vector3(0, 0.045 * e, 0), Vector3(0.07, 0.085, 0.07) + out.abs() * 0.08, name_ + (": " + (up_ if e > 0.0 else down_)), Callable(), "Hold to move it")
		u.info = {"lever": what, "way": e, "stick": n}
		u.act = _take_lever.bind(u)


func _take_lever(u: Usable) -> void:
	_held_u = u
	_held_what = [u.info.lever, u.info.way]
	var no := packer.hold(u.info.lever, u.info.way)
	if no != "":
		_tell(no)
		_held_u = null


func _build_controls() -> void:
	for s: float in [-1.0, 1.0]:
		var pl := TrashModels.places(p)
		var side: float = pl.side
		Usable.make(self, Vector3(s * (float(pl.w) + 0.05), 1.55, float(pl.front) + 0.56), Vector3(0.12, 1.5, 0.95), "Driver's door" if s == side else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
	if p.type != "rear":
		_hopper_u = Usable.make(self, Vector3(float(p.w) + 0.02, 1.9, packer.ram_from() + 0.4), Vector3(0.1, 1.1, 0.8), "Hopper", _put_in, "Throw it over the side")
		return
	var q: Dictionary = rig.q
	var k: float = q.k
	_hopper_u = Usable.make(self, Vector3(0, float(p.floor) + 0.55 * k, float(q.sill.x) - 0.12), Vector3(float(q.x) * 2.0, 1.2 * k, 0.10), func() -> String: return "Hopper, %d%% full" % int(minf(1.0, packer.hopper_full()) * 100.0), _put_in, func() -> String: return "Load it" if _hands() and _hands().busy() else ("Clear the jam with the hook" if packer.faults.has("jam") else ""))
	_hopper_u.reach = 2.6
	Usable.make(self, Vector3(0, 0.78, float(q.sill.x) + 0.16), Vector3(0.62, 0.62, 0.20), "Cart tipper", _tip, func() -> String: return "Hook the cart on and tip it" if _hands() and _hands().cart else ("Send it up" if cart else "Bring a cart to it"))
	# The panel on the kerb side of the tailgate, 1.2 m up.
	var at := Vector3(float(p.w) - 0.045, 1.38 if k == 1.0 else 1.30, float(p.body[1]) + 1.42 * k)
	var out := Vector3.RIGHT
	# It rides on the tailgate.
	var board := Node3D.new()
	board.position = -rig.gate.position
	rig.gate.add_child(board)
	var s := FineSolid.new()
	TrashCloseup.panel(s, at, kind == "packmule")
	s.node(board, 0.25)
	_panel = Label3D.new()
	_panel.font = UI.mono_font()
	_panel.font_size = 40
	_panel.pixel_size = 0.00062
	_panel.modulate = Color(0.4, 1.0, 0.55)
	_panel.outline_size = 0
	_panel.position = at + Vector3(0.0475, 0.115, 0.07)
	_panel.rotation.y = PI / 2.0
	_panel.visibility_range_end = 6.0
	board.add_child(_panel)
	_needle = Node3D.new()
	_needle.position = at + Vector3(0.053, 0.115, -0.095)
	board.add_child(_needle)
	var hand := Solid.new()
	hand.box(Vector3(0, 0.018, 0), Vector3(0.001, 0.020, 0.002), "red", 0.0)
	hand.node(_needle, 0.0)
	var on := at + Vector3(0.042, 0, 0)
	if kind == "packmule":
		_lever(board, on + Vector3(0, -0.03, 0.10), out, "Upper plate", "slide", "up", "down", "red")
		_lever(board, on + Vector3(0, -0.03, 0.02), out, "Lower plate", "sweep", "open", "sweep in", "black")
		# The way a hand moves it is the way the plate goes.
		for u in board.find_children("*", "StaticBody3D", false, false):
			if u is Usable and u.info.get("lever", "") == "slide":
				u.info.way = -float(u.info.way)
	else:
		_button(board, on + Vector3(0, -0.005, 0.10), out, "#1f8a3a:0.3", "PACK", "pack", 0.024, func() -> String: return "One whole cycle" if packer.pto else "The pump is off")
		_button(board, on + Vector3(0, -0.005, 0.02), out, "yellow", "REVERSE", "reverse", 0.024, "Open the plates again")
	_button(board, on + Vector3(0, -0.02, -0.095), out, "red", func() -> String: return "STOP" + (" (in)" if packer.stop else ""), "stop", 0.026, func() -> String: return "Pull it out" if packer.stop else "Stop everything")
	_button(board, on + Vector3(0, -0.135, 0.10), out, "#2a5d9a:0.3", "Pump", "pto", 0.018, func() -> String: return "Turn it off" if packer.pto else "Turn it on")
	_button(board, on + Vector3(0, -0.135, 0.02), out, "white", "Buzzer to the driver", "horn", 0.018)


## The hands of whoever is at the back.
func _hands() -> TrashHands:
	return TrashHands.of(GameState.player) if GameState.player else null


func _put_in() -> void:
	var h := _hands()
	if h == null:
		return
	if h.cart:
		_tip()
		return
	var i := h.item
	if i == null:
		if packer.faults.has("jam"):
			_tell(clear_jam())
		return
	if moving_plates():
		trouble.emit("near")
		_tell("The plates are moving. Wait, or press STOP.")
		return
	if packer.no_room(Packer.loose(i.kind, i.size)):
		_tell("The hopper is full. Run the packer first.")
		return
	h.give()
	toss(i)


## Heaves a thing over the sill: the long way across, the flat way down, and it falls where it will.
func toss(i: TrashItem) -> void:
	var z := i.size
	var b := Basis.IDENTITY
	if z.z > z.x and z.z > z.y:
		b = Basis(Vector3.UP, PI / 2.0)
	elif z.y > z.x:
		b = Basis(Vector3.BACK, PI / 2.0)
	var room := maxf(0.0, rig.crush.pile.side - maxf(z.x, maxf(z.y, z.z)) * 0.55)
	var x := clampf(to_local(i.global_position).x, -room, room)
	i.freeze = false
	i.collision_layer = Usable.LAYER
	i.collision_mask = 1 | 2 | Usable.LAYER
	# What lies in the hopper gives: a tire does not spring out again.
	if i.physics_material_override:
		i.physics_material_override.bounce = 0.0
	i.angular_damp = 4.0
	var at := Vector3(x, float(p.floor) + 0.62 + minf(z.y, z.x) * 0.30, float(rig.q.sill.x) - 0.62) if p.type == "rear" else hopper_mid() + Vector3(0, 0.5, 0)
	i.global_transform = global_transform * Transform3D(b * Basis.from_euler(Vector3(Dice.city.randf_range(-0.15, 0.15), Dice.city.randf_range(-0.2, 0.2), 0)), at)
	i.linear_velocity = velocity + global_basis * (Vector3(0, 0.3, -1.3) if p.type == "rear" else Vector3.DOWN)


## Puts a thing straight into the machine's care.
func load_(i: TrashItem, along := NAN) -> void:
	if p.type == "rear":
		var x := clampf(to_local(i.global_position).x, -0.8, 0.8)
		_take_in(i, x, along if not is_nan(along) else Dice.city.randf_range(0.0, 0.55))
	else:
		_take_in(i, NAN, along)


func _take_in(i: TrashItem, x := NAN, along := NAN) -> Dictionary:
	var from := i.get_parent()
	var mesh := i.body
	var place := mesh.global_transform
	i.remove_child(mesh)
	rig.things.add_child(mesh)
	mesh.global_transform = place
	var d := packer.add(i.kind, i.kg, i.size, mesh, x, along)
	d.seed = i.seed_
	# From here on it falls by itself, on what is there already: see TrashPile.
	rig.crush.take(d, global_basis.inverse() * (i.linear_velocity - velocity))
	d.wrong = TrashItem.KINDS[i.kind].has("no")
	loaded.emit(i.kind, i.kg, i)
	if from:
		from.remove_child(i)
	i.queue_free()
	play("thud", lerpf(-14.0, 0.0, clampf(i.kg / 50.0, 0.0, 1.0)), Dice.looks.randf_range(0.9, 1.1))
	return d


func moving_plates() -> bool:
	return packer.pto and not packer.stop and (packer.cycle != "" or packer.held.has("slide") or packer.held.has("sweep"))


## With the plates stopped and locked out, what is stuck is pulled straight with the hook.
func clear_jam() -> String:
	if not packer.faults.has("jam"):
		return ""
	if packer.pto and not packer.stop:
		trouble.emit("near")
		return "Press STOP before you reach in."
	if packer.faults.jam != "free":
		return "It's wedged. Run REVERSE first, then STOP, then use the hook."
	packer.unjam()
	GameState.deed.emit("jam_cleared", null, null)
	return ""


# ---------------------------------------------------------------- carts and dumpsters

func _tip() -> void:
	var h := _hands()
	if h and h.cart and cart == null:
		hook(h.give_cart())
	if cart:
		_tell(packer.press("tip"))


func hook(c: TrashCart) -> void:
	cart = c
	reached_at = packer.out
	c.hang(true)
	packer.on_forks = c.weight()
	packer.coming = _coming()


## What the cart or the dumpster that hangs there would put into the hopper, cubic metres.
func _coming() -> float:
	var out := 0.0
	var list: Array = dumpster.things if dumpster else (cart.things if is_instance_valid(cart) else [])
	for t: Array in list:
		out += Packer.loose(t[0], TrashItem.KINDS[t[0]].size)
	return out


## How high the heap in the hopper reaches, 1 being the edge.
func heaped() -> float:
	var pile: TrashPile = rig.crush.pile
	return (pile.top() - float(p.floor)) / (pile.lip - float(p.floor))


## Where a cart hangs on the tipper or in the arm.
func _hang_cart() -> void:
	if cart == null or not is_instance_valid(cart):
		cart = null
		return
	var d: Dictionary = TrashCart.KINDS[cart.kind]
	if p.type == "rear":
		# Its front against the tipper, the bar in the hooks.
		var t := rig.tipper.global_transform
		var bar := Vector3(0, float(d.h) * 0.72, -float(d.d) * 0.95)
		cart.global_transform = t * Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0.13) - bar)
	else:
		var t := rig.lift.global_transform
		var turn := Basis(Vector3.UP, -PI / 2.0)
		cart.global_transform = t * Transform3D(turn, Vector3(0.08 + float(d.d) + 0.03, -float(d.h) * 0.62, 0))
	var over := cart.global_basis.y.y
	cart.lid_at = clampf(remap(over, 0.4, -0.5, 0.0, 0.62), 0.0, 1.0) if over < 0.4 else cart.lid_want * 0.2
	cart.lid_want = cart.lid_at
	cart._pose_lid()


## What was in the cart falls out of its mouth, one after the other.
func _pour_cart() -> void:
	if cart == null or cart.things.is_empty():
		return
	_all_out()
	var over := cart.overfull
	_falling = cart.let_go()
	_from = cart
	_drip = 0.0
	_hang = 0.0
	# Heaped carts drop the last bag on the road.
	_miss = over and p.type == "side"
	if p.type == "side" and packer.auto_pack:
		_sweep = 1.2
	if _miss:
		trouble.emit("spill")
	packer.on_forks = cart.weight()
	carted.emit(cart)
	play("clang", -10.0, 1.5)


## The next thing slides out of the cart or the dumpster that hangs over the hopper.
func _let_fall(delta: float) -> void:
	# A dumpster lets go once it is nearly upside down, or hangs there for good.
	_hang += delta
	if _from is TrashDumpster and _from.global_basis.y.y > -0.80 and _hang < 3.0:
		return
	_drip -= delta
	while not _falling.is_empty() and _drip <= 0.0:
		_drip += 0.09 if _from is TrashCart else 0.055
		_one_out()


func _all_out() -> void:
	while not _falling.is_empty():
		_one_out()


func _one_out() -> void:
	var e: Array = _falling.pop_front()
	var t: Array = e[0]
	var from: Node3D = _from if is_instance_valid(_from) else null
	var small: bool = from is TrashCart
	var i := TrashItem.make(t[0], Dice.city.randi() % 100, t[1])
	if from:
		i.stop = from.get("stop")
	_loose().add_child(i)
	var seen: Node3D = e[1] if is_instance_valid(e[1]) else null
	var size := 1.0
	if seen and seen.visible:
		size = seen.scale.x
		i.seed_ = seen.get_meta("seed", i.seed_)
		i.body.mesh = (seen as MeshInstance3D).mesh
		i.global_transform = seen.global_transform.orthonormalized()
	elif from:
		# One that nobody saw in there: somewhere at the bottom, between the walls.
		var room := Vector2(0.27, 0.31) if small else Vector2(0.88, float(TrashDumpster.YARDS[from.get("yards")][1]) * 0.47)
		var turned := (i.size.z > i.size.x) != (room.y > room.x)
		var ext := Vector2(i.size.z, i.size.x) if turned else Vector2(i.size.x, i.size.z)
		size = minf(1.0, minf(room.x * 2.0 / ext.x, room.y * 2.0 / ext.y))
		var free := room - ext * size * 0.5
		i.global_transform = from.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0 if turned else 0.0), Vector3(Dice.city.randf_range(-free.x, free.x), i.size.y * size * 0.5 + 0.12, Dice.city.randf_range(-free.y, free.y)))
	else:
		i.global_position = to_global(hopper_mid() + Vector3(0, 1.0, 0))
	if seen:
		seen.queue_free()
	if _miss:
		_miss = false
		i.linear_velocity = velocity + global_basis.x * 1.4 + Vector3(0, -0.6, 0)
		return
	i.body.scale = Vector3.ONE * size
	i.linear_velocity = velocity + Vector3.DOWN
	var d := _take_in(i, clampf(to_local(i.global_position).x, -0.8, 0.8), Dice.city.randf_range(0.0, 0.55) if p.type == "rear" else NAN)
	var lie: TrashPile = rig.crush.pile
	if from and from.global_basis.y.y < -0.05:
		lie.slide(d.lies, from, float(TrashCart.KINDS[from.get("kind")].h) if small else 0.14 + float(TrashDumpster.YARDS[from.get("yards")][2]))
	else:
		lie.aim(d.lies)


func _loose() -> Node:
	return route_node if route_node else get_parent()


## Looks for a cart between the open belts.
func _arm(_delta: float) -> void:
	if cart == null and packer.grip > 0.75 and packer.held.get("grip", 0.0) > 0.0 and packer.up < 0.3:
		var at := rig.lift.global_transform * Vector3(0.45, -0.1, 0)
		var best: TrashCart = null
		var far := 0.62
		for c: Node in get_tree().get_nodes_in_group("carts"):
			if c is TrashCart and not c.hung:
				var d := Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length()
				if d < far:
					far = d
					best = c
		if best:
			hook(best)
			play("thud", -4.0)
	elif cart and packer.grip < 0.45:
		# It lets go: on the ground if it is low, over the hopper if it is not.
		var c := cart
		cart = null
		packer.on_forks = 0.0
		if packer.up > 0.6:
			packer.said.emit("cart_in", c)
			c.hang(false)
			c.global_position = to_global(hopper_mid())
		else:
			c.global_transform = Transform3D(Basis(Vector3.UP, c.global_rotation.y), Vector3(c.global_position.x, _g(c.global_position, global_position.y + 3.0) + 0.01, c.global_position.z))
			c.hang(false)
			c.lid_want = 0.0
	if cart and packer.up > 0.94 and not cart.things.is_empty():
		_pour_cart()


func _forks() -> void:
	if dumpster == null and packer.arms < 0.25:
		var t := rig.forks.global_transform
		for d: Node in get_tree().get_nodes_in_group("dumpsters"):
			if d is TrashDumpster and d.fits(t):
				if packer.arms > 0.01 and packer.held.get("arms", 0.0) > 0.0:
					dumpster = d
					d.taken(self)
					packer.on_forks = d.weight()
					play("clang", -3.0)
				break
	elif dumpster:
		dumpster.ride(rig.forks.global_transform)
		if packer.arms < 0.2:
			_warned.wires = false
		elif not _warned.get("wires", false) and Engine.get_physics_frames() % 10 == 0 and is_instance_valid(route_node) and route_node.world and route_node.world.get("grid"):
			var at := dumpster.global_position
			if route_node.world.grid.low_wire(at, 1.1) < maxf(at.y, at.y + dumpster.global_basis.y.y * float(TrashDumpster.YARDS[dumpster.yards][2])):
				_once("wires")
		if packer.arms > 0.9 and packer.forks > 0.72 and not dumpster.things.is_empty() and packer.cycle == "" and _falling.is_empty() and not packer.no_room(packer.coming):
			# As much as comes to lie below the edge. The rest hangs there until the packer has made room.
			_falling = dumpster.let_go(maxf(0.0, 0.95 - heaped()) * HEAPS)
			_from = dumpster
			_drip = 0.0
			_hang = 0.0
			packer.on_forks = dumpster.weight()
			if dumpster.things.is_empty():
				tipped.emit(dumpster)
			else:
				_tell("The hopper is full and there's more to come. Run the packer, and the rest will follow.")
			play("clang", 0.0, 0.8)
		if packer.arms <= 0.02 and packer.held.get("arms", 0.0) <= 0.0:
			dumpster.set_down()
			dumpster = null
			packer.on_forks = 0.0


# ---------------------------------------------------------------- what the machine says

func _spot(i: Dictionary) -> Vector3:
	return rig.things.transform * packer.at(i)


func _noise(how: String, at: Vector3, db := 0.0) -> void:
	_smash = (_smash + 1) % 4
	var a: AudioStreamPlayer3D = _box["smash%d" % _smash]
	a.stream = TrashSounds.smash(how, Dice.looks.randi() % 3)
	a.position = at
	a.volume_db = db
	a.pitch_scale = Dice.looks.randf_range(0.86, 1.12)
	a.play()


func _said(what: String, info: Variant) -> void:
	match what:
		"break":
			var i: Dictionary = info
			var how: String = TrashItem.KINDS[i.kind].how
			var at := _spot(i)
			_noise(how, at, 2.0)
			rig.crush.burst(i)
			crushed.emit(i.kind)
			_shake = maxf(_shake, 0.5)
			match how:
				"bag":
					TrashFx.burst(self, at, "litter", 30, 1.7, Vector3(0.25, 0.12, 0.2), 1.8)
					TrashFx.burst(self, at, "drop", 16, 1.2, Vector3(0.2, 0.1, 0.2), 0.8)
				"card": TrashFx.burst(self, at, "dust", 7, 0.8, Vector3(0.25, 0.15, 0.2), 1.6)
				"glass": TrashFx.burst(self, at, "glass", 60, 2.2, Vector3(0.25, 0.1, 0.2), 1.1)
				"wood":
					TrashFx.burst(self, at, "splinter", 46, 2.6, Vector3(0.4, 0.2, 0.25), 1.3)
					TrashFx.burst(self, at, "dust", 9, 0.9, Vector3(0.35, 0.2, 0.2), 1.8)
				"soft":
					TrashFx.burst(self, at, "stuffing", 40, 1.5, Vector3(0.5, 0.2, 0.3), 2.0)
					TrashFx.burst(self, at, "dust", 10, 0.7, Vector3(0.5, 0.2, 0.3), 2.2)
				"metal":
					TrashFx.burst(self, at, "spark", 26, 3.0, Vector3(0.3, 0.2, 0.2), 0.5)
					TrashFx.burst(self, at, "dust", 7, 0.8, Vector3(0.3, 0.2, 0.2), 1.6)
				"tin":
					TrashFx.burst(self, at, "drop", 14, 1.4, Vector3(0.2, 0.1, 0.2), 0.8)
				"wet":
					TrashFx.burst(self, at, "pulp", 46, 2.4, Vector3(0.12, 0.08, 0.12), 1.0)
					_leak(at, Color(0.80, 0.40, 0.06), 0.45)
				"paint":
					_leak(at, Color(0.90, 0.88, 0.82), 0.6)
					TrashFx.burst(self, at, "paint", 70, 3.0, Vector3(0.12, 0.08, 0.1), 1.0)
					trouble.emit("paint")
				"acid":
					TrashFx.burst(self, at, "spark", 40, 2.6, Vector3(0.1, 0.1, 0.1), 0.6)
					trouble.emit("battery")
				"gas":
					TrashFx.burst(self, at, "flame", 40, 4.5, Vector3(0.2, 0.2, 0.2), 0.6)
					TrashFx.burst(self, at, "spark", 80, 6.0, Vector3(0.2, 0.2, 0.2), 0.8)
					play("clang", 8.0, 0.5)
					trouble.emit("propane")
					packer.stop = true
					_shake = 2.0
		"crunch":
			var how: String = TrashItem.KINDS[(info as Dictionary).kind].how
			_noise(how, _spot(info), -7.0)
			if _creak <= 0.0 and how in ["wood", "metal", "soft"]:
				_creak = 0.7
				_noise("creak", _spot(info), -5.0)
			_shake = maxf(_shake, 0.25)
		"absorb": rig.crush.absorb(info)
		"bounce":
			rig.crush.bounce(info)
			_noise("twang", _spot(info), -2.0)
		"step":
			# The end of a stroke with something under it lands harder.
			var hard := clampf(packer.hopper_full() * 1.5 + packer.full() * 0.4, 0.0, 1.0)
			play("thud", lerpf(-5.0, 4.0, hard), 0.8 + 0.1 * int(info) - 0.2 * hard)
			_shake = maxf(_shake, 0.9 * hard)
		"done": play("clang", -8.0, 0.8)
		"relief": play("hiss", 0.0)
		"jam":
			play("clang", 2.0, 0.6)
			GameState.toast.emit("The plate stopped and the needle is up. Something is wedged.", "warn")
			trouble.emit("jam")
		"full": GameState.toast.emit("It won't take any more. Time for the transfer station.", "warn")
		"no_room": _tell(Packer.HOPPER_FULL)
		"nearly_full": GameState.toast.emit("The body is full.", "info")
		"locked": play("clang", -2.0, 1.1)
		"unlatched":
			play("clang", -4.0, 1.4)
			_slab.get_ready()
		"tip": _pour_cart()
		"drop":
			if cart:
				var c := cart
				cart = null
				packer.on_forks = 0.0
				c.global_transform = Transform3D(Basis(Vector3.UP, c.global_rotation.y), Vector3(c.global_position.x, _g(c.global_position, global_position.y + 3.0) + 0.01, c.global_position.z) + global_basis.z * 0.15)
				c.hang(false)
				c.lid_want = 0.0
				play("thud", -5.0)
		"dump": _dump(info)
		"empty":
			emptied.emit()
			_pile = null
			_pile_kg = 0.0
			rig.crush.clear()
			_slab.done()
		"smoke":
			trouble.emit("fire")
			hot.emit(packer.heat)
			GameState.toast.emit("Smoke is coming from the hopper.", "danger")


## A board has gone, or a pane.
func _cracked(stuff: String, at: Vector3, big: float) -> void:
	_noise("glass" if stuff == "glass" else "crack", at, lerpf(-6.0, 3.0, clampf(big, 0.0, 1.0)))
	TrashFx.burst(self, at, "glass" if stuff == "glass" else "splinter", 16, 1.8, Vector3(0.15, 0.08, 0.10), 1.0)
	_shake = maxf(_shake, 0.35)


## What was in it runs down the hopper: two such stains at the most, the older one is used again.
func _leak(at: Vector3, col: Color, r: float) -> void:
	if TrashCrush.level() == 0 or not rig.crush.seen():
		return
	var d: Decal
	if _leaks.size() < 2:
		d = Decal.new()
		d.texture_albedo = TrashFx.splat()
		d.upper_fade = 0.1
		d.lower_fade = 0.1
		rig.add_child(d)
		d.set_meta("unseen", true)
	else:
		d = _leaks.pop_front()
	_leaks.append(d)
	d.size = Vector3(r * 2.4, 1.4, r * 2.8)
	d.position = Vector3(at.x, at.y - 0.3, at.z + 0.1)
	d.rotation.y = Dice.looks.randf() * TAU
	d.modulate = Color(col.darkened(0.45), 0.0)
	d.create_tween().tween_property(d, "modulate:a", 0.8, 0.8)


## The load comes out of the back and makes a heap that grows.
func _dump(kg: float) -> void:
	_pile_kg += kg
	if _pile == null or not is_instance_valid(_pile):
		_pile = MeshInstance3D.new()
		_pile.add_to_group("trash_piles")
		_loose().add_child(_pile)
		_pile.set_meta("kg", 0.0)
	var z := float(p.body[1]) + (1.7 if p.type == "rear" else 1.2)
	var m3 := _pile_kg / 230.0
	if not _pile.has_meta("m3") or m3 > float(_pile.get_meta("m3")) * 1.06 + 0.05:
		_pile.set_meta("m3", m3)
		_pile.mesh = TrashFx.heap(maxf(0.05, m3), 3 + fleet)
		TrashFx.dress(_pile, m3, 3 + fleet)
		var at := to_global(Vector3(0, 0, z + pow(m3 / 1.7, 1.0 / 3.0) * 0.5))
		at.y = _g(at, global_position.y + 1.5)
		var was := _pile.global_transform
		_pile.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), at)
		TrashSlab.keep(_pile, was, m3)
		if Dice.looks.randf() < 0.5:
			TrashFx.burst(self, Vector3(0, 1.3, z), "litter", 14, 1.2, Vector3(0.9, 0.7, 0.2), 1.4)
		if Dice.looks.randf() < 0.25:
			TrashFx.burst(self, Vector3(0, 0.9, z), "dust", 6, 0.8, Vector3(0.9, 0.4, 0.3), 2.4)
			_noise(["bag", "card", "wood", "metal"][Dice.looks.randi() % 4], Vector3(0, 1.0, z), -5.0)
	_slab.push(kg, _pile)
	_pile.set_meta("kg", _pile_kg)
	_pile.set_meta("heat", packer.heat)
	_pile.set_instance_shader_parameter("burn", clampf((packer.heat - 0.2) * 1.3, 0.0, 1.0))
	dumped.emit(kg, _pile.global_position)


## The heap behind it is no longer its own: the next load makes a new one.
func leave_pile() -> void:
	_pile = null
	_pile_kg = 0.0


func pile() -> MeshInstance3D:
	return _pile if is_instance_valid(_pile) else null


## The heap that came out of it, for the save: kilograms, where it lies and how hot it is.
func pile_kept() -> Array:
	return [_pile_kg, _pile.global_transform, float(_pile.get_meta("heat", 0.0))] if pile() else []


func put_pile(d: Array) -> void:
	if pile():
		_pile.queue_free()
	leave_pile()
	if d.is_empty():
		return
	_pile_kg = d[0]
	var m3 := _pile_kg / 230.0
	_pile = MeshInstance3D.new()
	_pile.add_to_group("trash_piles")
	_loose().add_child(_pile)
	_pile.mesh = TrashFx.heap(maxf(0.05, m3), 3 + fleet)
	TrashFx.dress(_pile, m3, 3 + fleet)
	_pile.global_transform = d[1]
	_pile.set_meta("m3", m3)
	_pile.set_meta("kg", _pile_kg)
	_pile.set_meta("heat", d[2])
	_pile.set_instance_shader_parameter("burn", clampf((float(d[2]) - 0.2) * 1.3, 0.0, 1.0))


# ---------------------------------------------------------------- driving

func seat() -> Vector3:
	return TrashModels.places(p).eye


## With a cart on it, or something up in the air, it stays where it is.
func stays() -> String:
	if packer.tip > 0.05 or packer.tipping or packer.out > 0.05 or packer.on_forks > 0.0:
		return "Set the cart down first, and bring everything back in."
	return "The tailgate is open. Close it first." if packer.gate > 0.05 else ""


func lightness() -> float:
	return 0.06


func held_still() -> bool:
	return super() or packer.air < 60.0


func get_in(pl: Player) -> void:
	if packer.type == "rear" and packer.tip > 0.05:
		_tell("The tipper is still up. " + ("Pull the red button out first, so it can come down." if packer.stop else ("Switch the pump on first, so it can come down." if not packer.pto else "Wait for it to come down.")))
		return
	GameState.truck = self
	Motor.door(self)
	driver = pl
	pl.truck = self
	pl.face(0.0, -0.08)
	pl.collision_layer = 0
	pl.collision_mask = 0
	_engine.play()
	play("air", -8.0, 1.2)
	_cab_light.visible = true


func get_out() -> void:
	if absf(speed) > 1.0:
		_tell("Stop first.")
		return
	var s := TrashModels.places(p)
	var side: float = s.side
	var at := foot_at(Vector3(side * (float(p.w) + 0.55), 0, float(s.front) + 0.6))
	if at == Vector3.INF:
		return
	_let_go()
	watch.leave()
	_cab_light.visible = false
	var pl := driver
	driver = null
	speed = 0.0
	pl.truck = null
	Motor.door(self)
	pl.collision_layer = 4
	pl.collision_mask = 3
	pl.global_position = at
	var look := -global_basis.z
	pl.face(atan2(-look.x, -look.z))
	play("air", -4.0)
	if not packer.pto:
		_engine.stop()


func top_speed() -> float:
	var most := 24.0
	for w: Array in packer.warnings():
		most = minf(most, w[1])
	return most


func flat_out() -> float:
	return top_speed()


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	backing = gas < 0.0 and speed <= 0.05 and driver != null
	if driver == null and absf(speed) < 0.01:
		packer.speed = 0.0
		return
	# The heavier it is, the longer it takes to go and to stop.
	var heavy := packer.gross() / float(p.kg)
	var most := top_speed()
	if packer.air < 60.0:
		brake = true
	var first := speed
	if brake:
		if speed > 3.0 and not _warned.get("brake", false):
			play("air", -6.0, 0.9)
			_warned.brake = true
		speed = move_toward(speed, 0.0, delta * 7.2 / heavy)
	else:
		_warned.brake = false
		if gas != 0.0 and signf(gas) != signf(speed) and absf(speed) > 0.4:
			speed = move_toward(speed, 0.0, delta * 5.6 / heavy)
		elif gas != 0.0:
			var top := most if gas > 0.0 else minf(3.4, most)
			if absf(speed) > top:
				speed = move_toward(speed, gas * top, delta * 3.0)
			else:
				speed = move_toward(speed, gas * top, delta * 2.3 / heavy * (1.0 - 0.80 * clampf(absf(speed) / maxf(top, 6.0), 0.0, 1.0)))
		else:
			speed = move_toward(speed, 0.0, delta * 0.9)
	_ground_says(delta, first)
	steer = move_toward(steer, turn * lerpf(0.66, 0.06, clampf(absf(speed) / 22.0, 0.0, 1.0)), delta * (0.85 if turn != 0.0 else 1.6))
	var yaw := foot.turned(speed / _wheelbase * tan(steer), speed)
	_basis_y += yaw * delta + skid.step(delta, gas, turn, yaw)
	# It turns about its back axles, not its middle.
	var rear := (float(p.axles[1]) + float(p.axles[-1])) / 2.0
	var slip := yaw * rear
	_settle(minf(1.0, delta * 9.0))
	velocity = -global_basis.z * speed - global_basis.x * (slip - skid.side)
	velocity.y = 0.0
	var was := global_position
	if speed != 0.0:
		move_and_slide()             # while it stands, a car that touches it would push it along
	global_position.y = _y
	var went := Vector2(global_position.x - was.x, global_position.z - was.z).length() / maxf(delta, 0.001)
	if went < velocity.length() * 0.6 and absf(speed) > 1.5:
		if absf(speed) > 3.0:
			lost = blow()
			say_bump()
			hit.emit(absf(speed))
			play("clang", 0.0, 0.7)
			_shake = 1.5
			wear += absf(speed) * 0.01
		speed *= 0.2
		skid.stop()
	packer.speed = absf(speed)
	spin -= speed * delta / TrashModels.TYRE
	var behind := _back_wheels(-speed * delta / TrashModels.TYRE)
	for w in rig.wheels:
		w.rotation = Vector3(spin, steer, 0) if w.get_meta("front") else Vector3(behind, 0, 0)
	if packer.gate > 0.15 and absf(speed) > 1.2 and packer.kg < 50.0:
		_once("gate_drive")
	if packer.overweight() and absf(speed) > 5.0:
		_once("over")
	_turning = 1 if turn > 0.1 else (2 if turn < -0.1 else 0)
	_leaving = 0.0 if brake or speed == 0.0 else 1.0


## A new job: what was said once is said again.
func start_over() -> void:
	_warned.clear()


func _once(what: String) -> void:
	if not _warned.get(what, false):
		_warned[what] = true
		trouble.emit(what)


## Sits on the road by the wheels it has.
func _settle(k: float) -> void:
	var yaw := Basis(Vector3.UP, _basis_y)
	var o := global_position
	var f0: float = p.axles[0]
	var f1: float = (float(p.axles[1]) + float(p.axles[-1])) / 2.0
	var y0 := o.y + 1.4
	var a := _wheel_on(o + yaw * Vector3(0.95, 0, f0), y0)
	var b := _wheel_on(o + yaw * Vector3(-0.95, 0, f0), y0)
	var c := _wheel_on(o + yaw * Vector3(0.95, 0, f1), y0)
	var d := _wheel_on(o + yaw * Vector3(-0.95, 0, f1), y0)
	var front := (a + b) / 2.0
	var back := (c + d) / 2.0
	_y = lerpf(o.y, lerpf(front, back, -f0 / (f1 - f0)), k)
	var ahead := yaw * Vector3(0, 0, f0 - f1) + Vector3(0, front - back, 0)
	var side := yaw * Vector3(1.9, 0, 0) + Vector3(0, (a - b + c - d) / 2.0, 0)
	_tilt = foot.shake(Basis.looking_at(ahead.normalized(), side.cross(ahead).normalized()))
	_y += foot.up * k
	global_basis = global_basis.orthonormalized().slerp(_tilt, k) if k < 1.0 else _tilt
	global_position.y = _y


func _wheel_on(at: Vector3, top: float) -> float:
	return _g(at, top)


func _g(at: Vector3, top: float) -> float:
	# Its own things are on other layers; only the world counts, and only near where it is.
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, top, at.z), Vector3(at.x, top - 8.0, at.z), 1)
	var hit_ := get_world_3d().direct_space_state.intersect_ray(q)
	return hit_.position.y if not hit_.is_empty() else (global_position.y if is_inside_tree() else 0.0)


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	super(delta)
	packer.coming = _coming() if cart or dumpster else 0.0
	packer.tick(delta)
	rig.pose()
	rig.crush.step(delta)
	_hang_cart()
	match p.type:
		"side": _arm(delta)
		"front": _forks()
	if _sweep > 0.0 and _falling.is_empty():
		_sweep -= delta
		if _sweep <= 0.0 and packer.cycle == "":
			packer.press("pack")
	if not _falling.is_empty():
		if not is_instance_valid(_from) or _from.global_basis.y.y > -0.05:
			_all_out()
		else:
			_let_fall(delta)
	_gather()
	_danger()
	for s in _solids:
		s.disabled = packer.gate > 0.08


## Loose things that have come into the hopper.
func _gather() -> void:
	for b in _catch.get_overlapping_bodies():
		if not b is TrashItem or b.freeze:
			continue
		# Once it is well over the edge; or when it hangs there.
		var been: float = b.get_meta("been", 0.0) + get_physics_process_delta_time()
		b.set_meta("been", been)
		var here := to_local(b.global_position)
		if been > 0.7 or (here.z < float(rig.q.sill.x) - 0.12 if p.type == "rear" else here.y < 2.6):
			var at := to_local(b.global_position)
			if p.type == "rear":
				var d: Vector2 = rig.q.down
				_take_in(b, at.x, clampf(atan2(at.z - d.x, d.y - at.y), -0.5, 0.8))
			else:
				_take_in(b, at.x, (at.z - packer.ram_from()) / packer.hop_len())


func _danger() -> void:
	var pl: Player = GameState.player
	if pl == null or driver != null or not is_instance_valid(pl):
		return
	var at := to_local(pl.global_position)
	if p.type == "rear" and absf(at.x) < 1.1 and at.z > float(p.body[1]) - 0.3 and at.z < float(rig.q.sill.x) + 0.05:
		if packer.gate > 0.2:
			_once("under")
	elif absf(at.x) > 1.6 or at.z > float(p.l) + 1.5:
		_warned.under = false


func _process(delta: float) -> void:
	var dark := GameState.night > 0.1
	var ready_ := driver != null or packer.pto
	for l in _heads:
		l.visible = dark and driver != null
	_blink = fmod(_blink + delta, 0.72)
	var on := _blink < 0.36
	var hazard := beacon_on
	rig.light("head", 5.0 if dark and ready_ else 0.0)
	rig.light("tail", 1.6 if dark and ready_ else 0.0)
	rig.light("amber", 1.8 if dark and ready_ else 0.0)
	_cab_light.light_energy = lerpf(0.55, 0.06, GameState.night)
	rig.light("brake", 5.0 if ready_ and _leaving == 0.0 else (1.2 if dark and ready_ else 0.0))
	rig.light("left", 4.5 if on and (_turning == 1 or hazard) else 0.0)
	rig.light("right", 4.5 if on and (_turning == 2 or hazard) else 0.0)
	rig.light("back", 4.0 if backing else 0.0)
	rig.light("work", 5.0 if dark and packer.pto else 0.0)
	(get_node("Work") as Node3D).visible = dark and packer.pto
	var flash := beacon_on and fmod(Dice.msec() / 1000.0, 0.8) < 0.18
	_beacon.visible = beacon_on
	_beacon.light_energy = 7.0 if flash else 0.0
	rig.light("beacon", 8.0 if flash else 0.0)
	# Sounds follow the machine.
	var running := driver != null or packer.pto
	if running and not _engine.playing:
		_engine.play()
	elif not running and _engine.playing:
		_engine.stop()
	Motor.run(_engine, absf(speed) / 28.0 + (packer.rpm - Packer.IDLE) / 1900.0)
	_engine.volume_db = -7.0 + minf(5.0, absf(speed) * 0.3) + (packer.rpm - Packer.IDLE) / 180.0
	var works := packer.pto and not packer.stop and (packer.cycle != "" or not packer.held.is_empty() or packer.tip > 0.0)
	_run("pump", packer.pto, -20.0 if not works else -9.0, 0.7 + packer.rpm / 2000.0 - 0.12 * clampf(packer.res, 0.0, 1.0))
	_run("groan", works and packer.res > 0.12, lerpf(-22.0, 0.0, clampf(packer.res, 0.0, 1.0)), 0.9 + 0.3 * packer.res)
	_creak = maxf(0.0, _creak - delta)
	_run("strain", works and packer.res > 0.25, lerpf(-26.0, -7.0, clampf(packer.res, 0.0, 1.0)), 0.75 + 0.55 * clampf(packer.res, 0.0, 1.1))
	_run("beep", backing or (packer.gate > 0.02 and packer.held.has("gate")), -2.0)
	var warn := packer.warnings()
	_run("buzzer", driver != null and warn.any(func(w: Array) -> bool: return float(w[1]) < 20.0) and absf(speed) > 0.3, -8.0)
	_exhaust.emitting = running
	_exhaust.amount_ratio = clampf(0.25 + (packer.rpm - 650.0) / 700.0 + absf(speed) * 0.02, 0.1, 1.0)
	if _juice:
		_juice.emitting = packer.pto and packer.hopper_kg + packer.kg > 60.0 and ((packer.cycle == "pack" and packer.step >= 2) or kind == "packmule" or not packer.locked)
		if _juice.emitting:
			trail += delta * 0.02
	_burn(delta)
	_read_out(delta)
	_shake = maxf(0.0, _shake - delta * 2.5)
	# A hard pack leans on the back springs, and shivers.
	_squat = lerpf(_squat, clampf(packer.res, 0.0, 1.2) if works and packer.cycle != "" else 0.0, minf(1.0, delta * 3.0))
	if running or _shake > 0.0 or _squat > 0.001:
		var shiver := _shake + (0.35 * maxf(0.0, _squat - 0.4))
		rig.position = Vector3(Dice.looks.randf_range(-1, 1), Dice.looks.randf_range(-1, 1), 0) * 0.004 * shiver + Vector3(0, (0.0012 * sin(Dice.msec() * 0.045) if running else 0.0) - 0.014 * _squat, 0)
		rig.rotation.x = 0.0045 * _squat * (-1.0 if p.type == "rear" else 1.0)
	rig.crush.follow()
	if driver:
		_sit(delta)
	_levers_held()
	if not _keyed.is_empty():
		_keys_held()


func _burn(delta: float) -> void:
	var h := packer.heat
	_smoke.emitting = h > 0.10
	_smoke.amount_ratio = clampf(h * 1.4, 0.12, 1.0)
	_flame.emitting = h > 0.55
	_flame.amount_ratio = clampf((h - 0.5) * 2.0, 0.1, 1.0)
	_fire_light.visible = h > 0.5
	_fire_light.light_energy = (h - 0.4) * 7.0 * Dice.looks.randf_range(0.75, 1.1)
	if h > 0.3 and _box.fire.stream == null:
		_box.fire.stream = TrashSounds.fire()
	_run("fire", h > 0.3, lerpf(-16.0, 2.0, h))
	if h >= 1.0:
		wear = minf(1.0, wear + 0.036 * delta)
		_once("burnt")


## The pressure, the scale and the warnings, on the panel and on the dash.
func _read_out(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0:
		return
	_look_t = 0.12
	var w := packer.warnings()
	if _panel:
		_panel.text = "%4d psi\n%3d%% body\n%s" % [int(packer.psi / 10.0) * 10, int(minf(1.0, packer.full()) * 100.0), "STOP" if packer.stop else ("PUMP OFF" if not packer.pto else (packer.cycle.to_upper() if packer.cycle != "" else "READY"))]
		_needle.rotation.x = -deg_to_rad(lerpf(-130.0, 130.0, clampf(packer.psi / 3000.0, 0.0, 1.0)))
	if _dash:
		var say := ["%4d rpm" % int(packer.rpm + absf(speed) * 45.0), "%.1f tons gross" % (packer.gross() / 907.0), "%.1f tons load" % (packer.load_kg() / 907.0)]
		say.append_array(w.map(func(q: Array) -> String: return q[0]) if not w.is_empty() else ["PUMP %d psi" % int(packer.psi) if packer.pto else "PUMP OFF"])
		_dash.text = "\n".join(say.slice(maxi(0, say.size() - 4)))
		_dash.modulate = Color(1.0, 0.42, 0.25) if not w.is_empty() else Color(0.55, 0.92, 1.0)


# ---------------------------------------------------------------- in the cab

func _build_cab() -> void:
	var pl := TrashModels.places(p)
	# The day in the cab, which the sky's light does not reach.
	_cab_light.position = Vector3(0, 2.55, float(pl.front) + 0.9)
	_cab_light.omni_range = 2.4
	_cab_light.light_energy = 0.55
	_cab_light.light_specular = 0.0
	_cab_light.light_color = Color(0.93, 0.96, 1.0)
	_cab_light.visible = false
	add_child(_cab_light)
	eyes = pl.eye
	DashDials.put(self, self, pl.dash + Vector3(0, 0.003, 0.007), 0.5)
	_dash = Label3D.new()
	_dash.font = UI.mono_font()
	_dash.font_size = 40
	_dash.pixel_size = 0.00056
	_dash.outline_size = 0
	_dash.transform = TrashModels.readout(p).translated_local(Vector3(0, 0, 0.015))
	_dash.line_spacing = -4.0
	_dash.visibility_range_end = 3.0
	add_child(_dash)
	# The camera at the back, or over the arm, on the small screen.
	_screen = SubViewport.new()
	_screen.size = TrashWatch.SMALL
	_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_screen)
	_screen_cam = Camera3D.new()
	_screen_cam.fov = 95.0
	_screen_cam.far = 60.0
	_screen.add_child(_screen_cam)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.285, 0.187)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _screen.get_texture()
	mi.material_override = m
	var side: float = pl.side
	mi.transform = Transform3D(Basis(Vector3.UP, side * 0.25) * Basis(Vector3.RIGHT, -0.10), pl.screen) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0195))
	mi.visible = false
	mi.name = "Screen"
	add_child(mi)
	# The box beside the seat: the same machine from here.
	var b := Transform3D(Basis(Vector3.RIGHT, 0.25), pl.box)
	var box := Node3D.new()
	box.transform = b
	add_child(box)
	var written := MeshInstance3D.new()
	written.mesh = TrashCloseup.mesh("box:%s" % p.type)
	written.visibility_range_end = 5.0
	written.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	written.set_instance_shader_parameter("dirt", 0.05)
	written.set_instance_shader_parameter("indoors", 1.0)
	box.add_child(written)
	var up_ := Vector3.UP
	var row := [["pto", "#2a5d9a:0.3", "Pump", -0.095, -0.13], ["throttle", "white", "Fast idle", -0.045, -0.13], ["pack", "#1f8a3a:0.3", "Pack", 0.005, -0.13], ["reverse", "yellow", "Reverse the packer", 0.055, -0.13], ["key", "#8d7a2a:0.3:0.6", "Tailgate key", -0.095, -0.07], ["beacon", "orange", "Beacon", -0.045, -0.07]]
	for r: Array in row:
		_button(box, Vector3(r[3], 0.0, r[4]), up_, r[1], r[2], r[0], 0.013)
	_button(box, Vector3(0.095, 0.0, -0.10), up_, "red", "STOP", "stop", 0.022)
	var sticks := [["gate", "Tailgate", "up", "down", -0.085, "red"], ["eject", "Blade", "out", "in", -0.03, "black"]]
	if p.type == "side":
		sticks.append_array([["out", "Arm", "out", "in", 0.03, "yellow"], ["up", "Lift", "up", "down", 0.075, "yellow"], ["grip", "Belts", "close", "open", 0.115, "orange"]])
	elif p.type == "front":
		sticks.append_array([["arms", "Arms", "up", "down", 0.035, "yellow"], ["forks", "Forks", "back", "forward", 0.09, "orange"]])
	for r: Array in sticks:
		_stick(box, Vector3(r[4], 0.0, 0.05), r[1], r[0], r[2], r[3], r[5])


func _stick(parent: Node3D, at: Vector3, name_: String, what: String, ahead: String, back: String, col: String) -> void:
	var s := Solid.new()
	s.rod(Vector3.ZERO, Vector3(0, 0.075, 0), 0.005, "steel", 8)
	s.turned(Vector3(0, 0.085, 0), Vector3.UP, [Vector2(0.0, -0.018), Vector2(0.014, -0.010), Vector2(0.016, 0.002), Vector2(0.012, 0.014), Vector2(0.0, 0.018)], col, 14)
	var n := s.node(parent, 0.0)
	n.position = at
	for e: float in [1.0, -1.0]:
		var u := Usable.make(parent, at + Vector3(0, 0.06, -0.032 * e), Vector3(0.042, 0.13, 0.060), "%s: %s" % [name_, ahead if e > 0.0 else back], Callable(), "Hold")
		u.info = {"lever": what, "way": e, "stick": n}
		u.act = _take_lever.bind(u)


## The view from the seat, and what is under the crosshair there.
func _sit(delta: float) -> void:
	var pl := driver
	# The eyes last: they go along when the player is moved.
	pl.global_position = global_position
	var b := global_basis * Basis(Vector3.UP, pl._yaw) * Basis(Vector3.RIGHT, pl._pitch)
	pl.cam.global_transform = Transform3D(b.orthonormalized(), to_global(seat()) + global_basis.y * 0.003 * sin(Dice.msec() * 0.05))
	rig.rim.rotation = Vector3(-0.75, 0, 0)
	rig.rim.rotate_object_local(Vector3.BACK, smooth.steer * 6.5)
	var on := absf(pl._yaw) < 1.6
	(get_node("Screen") as Node3D).visible = not packer.faults.has("camera")
	# It draws the street a second time: as often as such a camera does, and only while it can be seen.
	_screen_t -= delta
	if on and _screen_t <= 0.0 and not packer.faults.has("camera"):
		_screen_t = 1.0 / watch.rate()
		_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	if watch.screen(_screen_cam, delta):
		pass
	elif p.type == "side" and not backing:
		_screen_cam.global_transform = global_transform * Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -0.75), Vector3(1.32, 2.9, -1.65))
	else:
		_screen_cam.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.55), Vector3(0, float(p.top) - 0.15, float(p.l) + 0.05))
	if pl.frozen:
		return
	var from := pl.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - pl.cam.global_basis.z * 1.6, Usable.LAYER)
	var hit_ := get_world_3d().direct_space_state.intersect_ray(q)
	pl.target = hit_.collider if not hit_.is_empty() and hit_.collider is Usable and is_ancestor_of(hit_.collider) else null


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.is_action("trash_watch") and GameState.truck == self and not GameState.player.frozen and (driver or GameState.player.truck == null) and (driver or watch.why_not() == ""):
		_tell(watch.begin())
		return
	if driver == null or driver.frozen:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		if driver.target and driver.target.act.is_valid():
			driver.target.act.call()
	elif e is InputEventKey and not e.echo:
		var list := KEYS + (KEYS_SIDE if p.type == "side" else (KEYS_FRONT if p.type == "front" else []))
		for k: Array in list:
			if e.is_action(k[0]):
				if int(k[2]) == 0:
					if e.pressed:
						_push(k[1])
				elif e.pressed:
					_tell(packer.hold(k[1], float(k[2])))
					_keyed[k[1]] = k[0]
				elif _keyed.get(k[1]) == k[0]:
					_drop_lever(k[1])


## A lever worked by a key goes back by itself when the key comes up, and also when nobody is there to see it come
## up: the tablet is open, the driver has got out, or the player has gone to another window.
func _keys_held() -> void:
	for l: String in _keyed.keys():
		if driver == null or driver.frozen or not Input.is_action_pressed(_keyed[l]):
			_drop_lever(l)


func _drop_lever(l: String) -> void:
	_keyed.erase(l)
	packer.hold(l, 0.0)


## A lever let go stops.
func _levers_held() -> void:
	if _held_u == null:
		return
	var stick: Node3D = _held_u.info.stick
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("use")
	if GameState.automated:
		down = _held_u.info.get("keep", false)
	if not down:
		_let_go()
	else:
		stick.rotation.x = lerpf(stick.rotation.x, -0.35 * float(_held_u.info.way), 0.3)


func _let_go() -> void:
	if _held_u:
		packer.hold(_held_what[0], 0.0)
		(_held_u.info.stick as Node3D).rotation.x = 0.0
	_held_u = null


## Everything about it worth saving, and back again.
func pack() -> Dictionary:
	return {"kind": kind, "fleet": fleet, "kg": packer.kg, "m3": packer.m3, "fuel": fuel, "wear": wear, "dirt": dirt, "faults": packer.faults.keys(), "trail": trail}


func unpack(d: Dictionary) -> void:
	packer.kg = d.get("kg", 0.0)
	packer.m3 = d.get("m3", 0.0)
	fuel = d.get("fuel", 1.0)
	wear = d.get("wear", 0.0)
	dirt = d.get("dirt", dirt)
	trail = d.get("trail", 0.0)
	for f: String in d.get("faults", []):
		packer.faults[f] = true
