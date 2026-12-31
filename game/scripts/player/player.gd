class_name Player
extends CharacterBody3D
## The technician on foot, in the bucket, or at the wheel. Looks for a Usable under the crosshair (or
## under the pointer when looking at something up close) and works it.

const WALK := 2.4
const RUN := 5.2
const EYE := 1.68

var cam := Camera3D.new()
var smooth := Smooth.make(self, false)
var truck: Truck = null             # when driving
var bike: WorkBike = null           # when riding
var power: PowerTool = null         # a tool held in both hands, once one was needed
var perch := {}                     # when in the bucket: {at, site}
var target: Usable = null
var target_far: Usable = null
var close_up: Usable = null
var held := 0.0
var reading := ""
var pep := 1.0                      # how fast they can run, and how long work takes: see Needs
var toil := 1.0
var frozen := false
var viewing := false                # a phone or a tablet is held up
var _pitch := 0.0
var _yaw := 0.0
var _from := Transform3D.IDENTITY
var _blend := 1.0
var _bob := 0.0
var _zoom := 1.0
var _hold_done := false
var _step_t := 0.0
var _feet := AudioStreamPlayer.new()
var _foot := 0
var ground_at := Callable()          # what the ground is made of at a place: see Game.ground_at
var _torch := SpotLight3D.new()
var pushed := false                 # something has just been used, for those who play along
var low := false                    # crouching
var _stay_low := false              # crouch was tapped twice: stays down until it is tapped again, or you jump
var _low_tap := -1.0                # when crouch was last pressed, seconds
const TWICE := 0.35                 # two presses of crouch within this are a double tap
var _eye := EYE
## The building the player is in or beside, when it has a life of its own, and what they carry there.
var map_builder: MapBuilder
var fire_world: FireWorld
var hands: Hands
var life: Crew                      # the trade in hand, which may have more to do with a thing than look
var _thing: Usable                  # stands for a door or a device while it is under the crosshair
var _thing_of: Node
var _stun := 0.0
var jar := 0.0                      # seconds a crash goes on shaking them: they stay in the seat meanwhile
var _mop_t := 0.0
var _through: Array[RID] = []   # what came to stand where the player already was, until they are clear of it
var _chest := PhysicsPointQueryParameters3D.new()
var _around := PhysicsShapeQueryParameters3D.new()
var _stood := Vector3.INF           # where there was last something under their feet


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.78
	cs.shape = c
	cs.position.y = 0.90
	add_child(cs)
	_chest.collision_mask = 2
	_chest.exclude = [get_rid()]
	_around.shape = c
	_around.margin = 0.04
	_around.collision_mask = 2
	_around.exclude = [get_rid()]
	collision_layer = 4
	collision_mask = 3
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	cam.position.y = EYE
	cam.near = 0.03
	cam.far = 6000.0
	add_child(cam)
	cam.current = true
	add_child(_feet)
	_torch.spot_range = 14.0
	_torch.spot_angle = 32.0
	_torch.light_energy = 3.0
	_torch.visible = false
	cam.add_child(_torch)
	GameState.look_closer.connect(look_closer)
	add_to_group("player")
	hands = Hands.new()
	hands.player = self
	cam.add_child(hands)
	_thing = Usable.new()
	_thing.collision_layer = 0
	_thing.collision_mask = 0
	add_child(_thing)


func face(yaw: float, pitch := 0.0) -> void:
	_yaw = yaw
	_pitch = pitch
	_turn()


func _turn() -> void:
	rotation = Vector3(0, _yaw, 0)
	if truck == null and bike == null:
		cam.rotation = Vector3(_pitch, 0, 0)


func capture(on: bool) -> void:
	if GameState.automated:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if frozen:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.0022 * GameState.mouse_sensitivity * _zoom
		_yaw -= e.relative.x * k
		_pitch = clampf(_pitch - e.relative.y * k * (-1.0 if GameState.invert_y else 1.0), -1.45, 1.45)
		_turn()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			# With a charged line in the hands the button is the nozzle's.
			if not hands.can_spray():
				use()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(1)
		elif e.button_index == MOUSE_BUTTON_RIGHT and close_up:
			step_back()
	elif e is InputEventKey and e.pressed and not e.echo:
		if close_up and close_up.info.get("keys", false) and _type(e):
			return
		if e.is_action("use"):
			if truck:
				if jar <= 0.0:
					truck.get_out()
			elif bike:
				bike.get_off()
			else:
				use()
		elif e.is_action("work") and bike:
			bike.ring()
		elif e.is_action("hands"):
			Kit.tool = "hands"
		elif e.is_action("keys"):
			Kit.tool = "keys"
		elif e.is_action("meter"):
			Kit.tool = "meter"
		elif e.is_action("gauge") and life:
			Kit.tool = "light"
		elif e.is_action("next_key"):
			if hands.held != Hands.Held.NONE:
				hands.drop()
				return
			if Kit.tool == "keys":
				Kit.key = (Kit.key + 1) % Kit.KEYS.size()
			Kit.tool = "keys"
		elif e.is_action("mop") and _target() is Device:
			(_target() as Device).cycle_sound()
		elif e.is_action("torch"):
			light()
		elif e.is_action("down") and not perch.is_empty():
			if perch.has("lower"):
				perch.lower.call()
			else:
				GameState.truck.lower()


## The keyboard works the controller's own keys while its panel is up close.
func _type(e: InputEventKey) -> bool:
	var k := ""
	match e.physical_keycode:
		KEY_UP: k = "UP"
		KEY_DOWN: k = "DOWN"
		KEY_LEFT: k = "LEFT"
		KEY_RIGHT: k = "RIGHT"
		KEY_ENTER, KEY_KP_ENTER: k = "ENTER"
		KEY_BACKSPACE: k = "CLEAR"
		KEY_PAGEDOWN: k = "PAGE"
		KEY_HOME: k = "MAIN"
		KEY_END: k = "BACK"
	if e.physical_keycode >= KEY_0 and e.physical_keycode <= KEY_9:
		k = str(e.physical_keycode - KEY_0)
	elif e.physical_keycode >= KEY_KP_0 and e.physical_keycode <= KEY_KP_9:
		k = str(e.physical_keycode - KEY_KP_0)
	var c := cabinet_of(close_up)
	if k == "" and c:
		var letter := OS.get_keycode_string(e.physical_keycode)
		if e.physical_keycode in [KEY_EQUAL, KEY_KP_ADD, KEY_Y]:
			letter = "YES"
		elif e.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT, KEY_N]:
			letter = "NO"
		k = letter if c.panel.takes(letter) else ""
	if k == "":
		return false
	if c:
		c.panel.key(k)
		c.play("beep")
	return true


static func cabinet_of(u: Node) -> Cabinet3D:
	while u:
		if u is Cabinet3D:
			return u
		u = u.get_parent()
	return null


func _wheel(d: int) -> void:
	if not Kit.carried.is_empty():
		Kit.chosen = posmod(Kit.chosen + d, Kit.carried.size())


func use() -> void:
	if bike:
		bike.ring()
		return
	if truck or _stun > 0.0:
		return
	if target and target.act.is_valid():
		pushed = true
		target.act.call()


func look_closer(u: Usable) -> void:
	if u.view == Transform3D.IDENTITY:
		return
	_from = cam.global_transform
	close_up = u
	_blend = 0.0
	var c := cabinet_of(u)
	if c:
		GameState.deed.emit("looked", c.site, u.part)
	capture(false)


## The view has come to rest on what is looked at.
func settled() -> bool:
	return close_up != null and _blend >= 1.0 and absf(cam.fov - 48.0) < 0.05


## Turns the flashlight on or off.
func light(on := not _torch.visible) -> void:
	_torch.visible = on


func step_back() -> void:
	_from = cam.global_transform
	close_up = null
	_blend = 0.0
	capture(true)


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	if truck or bike:
		_stay_low = false
	if truck or bike or not perch.is_empty() or close_up or frozen or _stun > 0.0:
		if not perch.is_empty():
			global_position = perch.at
		velocity = Vector3.ZERO
		return
	var rose := false
	var w := Vector2.ZERO
	if not GameState.automated or GameState.args.has("auto"):
		w = Vector2(Input.get_axis("left", "right"), Input.get_axis("forward", "back"))
	if not GameState.automated:
		if Input.is_action_just_pressed("crouch"):
			var now := Dice.msec() / 1000.0
			_stay_low = not _stay_low and now - _low_tap < TWICE
			_low_tap = now
		if Input.is_action_just_pressed("jump") and _stay_low:
			_stay_low = false
			rose = true   # this press only stands you up
		low = _stay_low or Input.is_action_pressed("crouch")
	var fast := Input.is_action_pressed("run") and not low
	var want := (basis * Vector3(w.x, 0, w.y)).normalized() * (RUN * pep if fast else (WALK * 0.5 if low else WALK)) * minf(1.0, w.length())
	var k := minf(1.0, delta * (11.0 if is_on_floor() else 1.5))
	velocity.x = lerpf(velocity.x, want.x, k)
	velocity.z = lerpf(velocity.z, want.z, k)
	if is_on_floor():
		if Input.is_action_just_pressed("jump") and not rose:
			velocity.y = 3.6
	else:
		velocity.y -= 9.8 * delta
	_let_through()
	_climb(want, delta)
	move_and_slide()
	if is_on_floor():
		_stood = global_position
	elif velocity.y < -6.0:
		_catch()
	var pace := Vector2(velocity.x, velocity.z).length()
	_step_t += pace * delta
	if _step_t > (1.5 if not fast else 2.1) and is_on_floor():
		_step_t = 0.0
		_step(pace)


## One footstep: never the same twice in a row, softer the slower you go and when you crouch.
func _step(pace: float) -> void:
	_foot = (_foot + Dice.looks.randi_range(1, 2)) % 3
	_feet.stream = Sounds.step(underfoot(), _foot)
	_feet.pitch_scale = Dice.looks.randf_range(0.94, 1.06)
	_feet.volume_db = lerpf(-5.0, 0.0, clampf(pace / RUN, 0.0, 1.0)) - Dice.looks.randf_range(0.0, 2.0) - (4.0 if low else 0.0)
	_feet.play()


## What they walk on, as far as the city knows: the back of a truck, a floor, snow, grass, or gravel. All else is pavement.
func underfoot() -> String:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.7 and (c.get_collider() is AnimatableBody3D or c.get_collider() is CharacterBody3D):
			return "metal"
	return ground_at.call(global_position) if ground_at.is_valid() else "pavement"


## Another player's truck, a car or a wreck may come to stand right where the player is. The shortest way out of it
## can be down through the street, so it does not push them at all until they are clear of it. One question a tick.
func _let_through() -> void:
	var space := get_world_3d().direct_space_state
	_chest.position = global_position + Vector3(0, 0.9, 0)
	for hit in space.intersect_point(_chest, 4):
		var b := hit.collider as PhysicsBody3D
		if (b is AnimatableBody3D or b is CharacterBody3D) and not b.get_rid() in _through:
			_through.append(b.get_rid())
			add_collision_exception_with(b)
	if _through.is_empty():
		return
	_around.transform = global_transform.translated(Vector3(0, 0.9, 0))
	var still := space.intersect_shape(_around, 16).map(func(h: Dictionary) -> RID: return h.rid)
	for i in range(_through.size() - 1, -1, -1):
		if not _through[i] in still:
			# By its number: it may be gone altogether by now.
			PhysicsServer3D.body_remove_collision_exception(get_rid(), _through[i])
			_through.remove_at(i)


## Falling with nothing at all below: they are under the ground, or it is not there yet. Back onto it. The same when the
## floor they stood on a moment ago is over their head now, whatever is below: a tunnel, or a basement.
func _catch() -> void:
	var space := get_world_3d().direct_space_state
	var p := global_position
	if _stood != Vector3.INF and _stood.y - p.y > 1.5 and Vector2(p.x - _stood.x, p.z - _stood.z).length() < 3.0:
		var over := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, _stood.y + 0.6, p.z), p + Vector3(0, 1.0, 0), 1))
		if not over.is_empty() and over.normal.y > 0.7:
			velocity = Vector3.ZERO
			global_position = over.position + Vector3(0, 0.05, 0)
			return
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -200, 0), 3, [get_rid()])).is_empty():
		return
	velocity = Vector3.ZERO
	var near := _stood != Vector3.INF and Vector2(p.x - _stood.x, p.z - _stood.z).length() < 30.0
	var top := _stood.y + 3.0 if near else 300.0
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), p, 1))
	if not hit.is_empty():
		global_position = hit.position + Vector3(0, 0.05, 0)
	elif near:
		global_position = _stood + Vector3(0, 0.05, 0)


## Kerbs and pads: if something low is in the way and there is room above it, step up.
func _climb(want: Vector3, delta: float) -> void:
	if want.length() < 0.2 or not is_on_floor():
		return
	var ahead := want.normalized() * 0.12
	if not test_move(global_transform, ahead):
		return
	var up := global_transform.translated(Vector3(0, 0.36, 0))
	if not test_move(global_transform, Vector3(0, 0.36, 0)) and not test_move(up, ahead):
		global_position.y += minf(0.36, delta * 3.2)
		velocity.y = maxf(velocity.y, 0.0)


func _process(delta: float) -> void:
	_stun = maxf(0.0, _stun - delta)
	_mop_t = maxf(0.0, _mop_t - delta)
	jar = maxf(0.0, jar - delta)
	_blend = minf(1.0, _blend + delta * 3.2)
	var k := smoothstep(0.0, 1.0, _blend)
	_zoom = lerpf(_zoom, 0.42 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and close_up == null and not frozen else 1.0, minf(1.0, delta * 9.0))
	if truck:
		_ride()
	elif bike:
		bike.carry()
		cam.global_transform = bike.eyes(_yaw, _pitch)
	elif close_up and is_instance_valid(close_up):
		var to := close_up.get_parent_node_3d().global_transform * close_up.view
		cam.global_transform = _from.interpolate_with(to, k)
	else:
		if close_up:
			step_back()
		if not perch.is_empty():
			global_position = perch.at    # the bucket moves in every picture
		if not GameState.steady_view:
			_bob += Vector2(velocity.x, velocity.z).length() * delta * 1.75
		_eye = lerpf(_eye, 0.95 if low else EYE, minf(1.0, delta * 9.0))
		var rest := global_transform * Transform3D(Basis(Vector3.RIGHT, _pitch), Vector3(sin(_bob) * 0.018, _eye + absf(cos(_bob)) * 0.022 - 0.02, 0))
		cam.global_transform = _from.interpolate_with(rest, k) if _blend < 1.0 else rest
	cam.fov = lerpf(cam.fov, (48.0 if close_up or viewing else GameState.fov) * _zoom, minf(1.0, delta * 9.0))
	if (close_up or viewing) and absf(cam.fov - 48.0) < 0.1:
		cam.fov = 48.0
	if not frozen:
		_find()
		_hold(delta)


func _ride() -> void:
	# The eyes last: they go along when the player is moved.
	global_position = truck.global_position
	var b := truck.global_basis * Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	if jar > 0.0 and not GameState.steady_view:
		# Thrown forward, and then the head swims until it is over.
		var t := Dice.msec() / 1000.0
		var k := minf(1.0, jar / 2.5)
		b = b * Basis.from_euler(Vector3(sin(t * 3.1) * 0.05 * k - 0.30 * maxf(0.0, k - 0.88) / 0.12, sin(t * 2.3) * 0.03 * k, sin(t * 2.7) * 0.06 * k))
	cam.global_transform = Transform3D(b.orthonormalized(), truck.global_transform * truck.eyes)


func _find() -> void:
	var was := target
	target = null
	target_far = null
	reading = ""
	if truck or bike:
		return
	var a := cam.global_position
	var d := -cam.global_basis.z
	if close_up and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		d = cam.project_ray_normal(get_viewport().get_mouse_position())
	aim(a, d)
	if target == null and life and Kit.tool == "keys" and d.y > 0.25:
		_aim_near(a, d)
	if life and Kit.tool == "light":
		reading = life.lux(a, d)
	if target != was:
		held = 0.0
		_hold_done = false


## A detector on a ceiling is a small thing to hit from the floor, and the tester's cup is wider than the detector. So with
## the tester up and nothing under the crosshair, whatever device is within a few degrees of it counts. Eight more rays,
## only while looking up with the tester in the hand.
func _aim_near(a: Vector3, d: Vector3) -> void:
	var side := d.cross(Vector3.UP).normalized()
	var up := side.cross(d).normalized()
	for off: float in [0.045, 0.09]:
		for k in 4:
			var to := (d + (side * cos(k * PI / 2.0 + off * 9.0) + up * sin(k * PI / 2.0 + off * 9.0)) * off).normalized()
			var q := PhysicsRayQueryParameters3D.create(a, a + to * 12.0, 3 | Usable.LAYER, [get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or not hit.collider is Device:
				continue
			_point_at(hit.collider, a.distance_to(hit.position))
			if target != null:
				return


## Finds what a line of sight meets. Split out so that tests can aim too.
func aim(a: Vector3, d: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(a, a + d * 30.0, 3 | Usable.LAYER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var far: float = a.distance_to(hit.position)
	if not hit.collider is Usable:
		if (hit.collider as Object).has_method("interaction_text"):
			_point_at(hit.collider, far)
		return
	var u: Usable = hit.collider
	if far > u.reach and u.fallback and far <= u.fallback.reach:
		u = u.fallback
	u.info.hit = u.to_local(hit.position)
	if far > u.reach:
		target_far = u
		return
	target = life.through(u) if life else u
	if Kit.tool == "meter" and u.info.has("probe"):
		var c := cabinet_of(u)
		if c:
			reading = c.site.cab.reading(u.info.probe.call())
	elif Kit.tool == "meter" and u.info.has("reading"):
		reading = u.info.reading.call()


## A door, a device or an extinguisher says what it is and does in its own way: this puts it in the
## words everything else uses.
func _point_at(c: Node, far: float) -> void:
	if far > 2.6 and not c.is_in_group("doors") and not (life and _overhead(c)):
		return
	var says: String = c.interaction_text()
	if says == "":
		return
	if _thing_of != c:
		_thing_of = c
		held = 0.0
	var can := says.begins_with("[E] ")
	var name_: String = c.data.get("name", "") if c is Device else ""
	_thing.label = name_ if name_ != "" else ("" if can else says)
	_thing.hint = says.trim_prefix("[E] ") if can else (says if name_ != "" else "")
	_thing.act = _touch.bind(c)
	_thing.info = {"of": c}
	_thing.second = Callable()
	_thing.second_hint = ""
	_thing.hold = 0.0
	if says.begins_with("[R] "):
		_thing.hint = ""
		_thing.label = "%s\n%s" % [name_, Keys.title("mop") + "   " + says.trim_prefix("[R] ")]
	target = _thing
	if life:
		life.offer(c, _thing)
		if Kit.tool == "meter":
			reading = life.reading(c)


## High on a ceiling or a wall, and nearly straight up: the life safety trade has a long pole for that.
func _overhead(c: Node) -> bool:
	if not c is Device:
		return false
	var to: Vector3 = c.global_position - cam.global_position
	# From 0.4 m above the eyes: an office ceiling is only about a metre above them, and the pole reaches that from across a desk.
	return to.y > 0.4 and to.y < 8.6 and Vector2(to.x, to.z).length() < 3.4


func _touch(c: Node) -> void:
	if not is_instance_valid(c):
		return
	GameState.touched.emit(c)
	if hands.on_interact(c):
		return
	c.interact(self)


## What is in front of the player, past any device when asked to look through them.
func _ray(far: float, past_devices := false) -> Dictionary:
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * far)
	var skip: Array[RID] = [get_rid()]
	if past_devices and map_builder:
		for d in map_builder.devices():
			skip.append(d.get_rid())
	q.exclude = skip
	q.collision_mask = 3
	return get_world_3d().direct_space_state.intersect_ray(q)


func _target() -> Node:
	return _thing_of if target == _thing and is_instance_valid(_thing_of) else null


func stun(seconds: float) -> void:
	_stun = seconds
	velocity = Vector3.ZERO


## Water being mopped up, with how deep what is left stands.
func mop_feedback(left_mm: float) -> void:
	if _mop_t <= 0.0:
		_mop_t = 1.5
		get_tree().call_group("hud", "toast", "Mopping: %.2f in of water left here" % (left_mm / 25.4) if left_mm > 0.5 else "That's dry")


var _goes_on := false
var _on_what: Node


func _hold(delta: float) -> void:
	var down := Input.is_action_pressed("work") and not GameState.automated
	if GameState.press_once:
		# One press starts it, another stops it, and so does looking away.
		if Input.is_action_just_pressed("work"):
			_goes_on = not _goes_on
		if target != _on_what or _hold_done:
			_goes_on = _goes_on and Input.is_action_just_pressed("work")
		_on_what = target
		down = _goes_on and not GameState.automated
	if target and target.info.has("power"):
		PowerTool.take(self)
	if target and target.second.is_valid() and down and not _hold_done:
		if held <= 0.0 and target.info.has("done"):
			held = float(target.info.done) * target.hold      # broken pavement stays broken
		held += delta / toil
		if held >= target.hold:
			_hold_done = true
			held = 0.0
			pushed = true
			target.info.erase("done")
			target.second.call()
	elif not down:
		held = 0.0
		_hold_done = false
