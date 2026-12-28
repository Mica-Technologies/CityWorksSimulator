class_name PoliceHands
extends Node
## What a traffic officer carries, and the words given by hand. Lives under the player; `of` finds or makes it.
##   use (E or click)     sets down what is carried
##   next_key (Q)         puts it down as well, wherever it is
## While directing, the four tool keys are the four words: stop, go, hold the left turns, walk. The whistle has its own.

signal set_down(what: String, at: Vector3, face: Vector3)
signal said(word: String)

const WORDS := {"police_stop": Officer.STOP, "police_go": Officer.GO, "police_hold": Officer.HOLD, "police_walk": "walk"}

var player: Player
var held := ""
var directing := false
var relieved := 0.0                  # seconds left in which those keys still pick no tool: the finger was on its way down
var rolled := 0.0                    # metres on the measuring wheel
var rolling := false
var _node := Node3D.new()
var _glove := Node3D.new()
var _gun := Node3D.new()             # the radar, out while its tool is picked
var _speed: Label3D
var _pose := ""
var _pose_t := 0.0
var _was := Vector3.ZERO
var _since := 0.0
var _blow := AudioStreamPlayer3D.new()
static var _meshes := {}


static func of(p: Player) -> PoliceHands:
	for c in p.get_children():
		if c is PoliceHands:
			return c
	var h := PoliceHands.new()
	h.player = p
	p.add_child(h)
	return h


func _ready() -> void:
	player.cam.add_child(_node)
	player.cam.add_child(_glove)
	player.cam.add_child(_gun)
	player.add_child(_blow)
	_blow.unit_size = 10.0
	_blow.max_distance = 160.0
	var s := Solid.new()
	# A sleeve, a white glove with its fingers together, and a thumb.
	s.rod(Vector3(0, -0.15, 0.012), Vector3(0, -0.05, 0), 0.030, "#ecebe4:0.85", 12)
	s.turned(Vector3(0, -0.42, 0.085), Vector3(0, 0.30, -0.075).normalized(), [Vector2(0.066, 0.0), Vector2(0.060, 0.10), Vector2(0.050, 0.22), Vector2(0.044, 0.285), Vector2(0.047, 0.287), Vector2(0.047, 0.315), Vector2(0.034, 0.317)], "#1b2540:0.9", 16)
	s.box(Vector3(0, -0.02, 0), Vector3(0.044, 0.075, 0.016), "#ecebe4:0.85", 0.015)
	for i in 4:
		s.rod(Vector3(-0.032 + i * 0.0215, 0.04, 0), Vector3(-0.034 + i * 0.0225, 0.125 - absf(i - 1.4) * 0.012, 0), 0.011, "#ecebe4:0.85", 8)
	s.rod(Vector3(0.036, -0.02, 0), Vector3(0.078, 0.04, 0.004), 0.012, "#ecebe4:0.85", 8)
	s.node(_glove, 0.05)
	_glove.visible = false
	var g := Solid.new()
	# A grip with a trigger, the body, the horn it looks out of, and a small screen for the one who holds it.
	g.rod(Vector3(0, -0.15, 0.035), Vector3(0, -0.02, 0.0), 0.019, "rubber", 10)
	g.box(Vector3(0, -0.045, -0.032), Vector3(0.006, 0.018, 0.005), "steel", 0.002)
	g.box(Vector3(0, 0.022, -0.02), Vector3(0.038, 0.036, 0.085), "#23262b:0.6", 0.012)
	g.turned(Vector3(0, 0.022, -0.10), Vector3.FORWARD, [Vector2(0.034, 0.0), Vector2(0.050, 0.03), Vector2(0.052, 0.09), Vector2(0.046, 0.092), Vector2(0.0, 0.080)], "#2c3036:0.5", 24)
	g.box(Vector3(0, 0.026, 0.066), Vector3(0.030, 0.021, 0.001), "black", 0.001)
	g.node(_gun, 0.05)
	_speed = Label3D.new()
	_speed.font = UI.meter_font()
	_speed.font_size = 64
	_speed.pixel_size = 0.00052
	_speed.outline_size = 0
	_speed.modulate = Color(1.0, 0.45, 0.12)
	_speed.position = Vector3(0, 0.026, 0.069)
	_gun.add_child(_speed)
	_gun.transform = Transform3D(Basis(Vector3.UP, 0.10), Vector3(0.17, -0.17, -0.46))
	_gun.visible = false
	show_speed("--")


## The trade that is at work, not the one the front page remembers: in free roam the two differ.
func _police() -> bool:
	return player.life != null and player.life.id == "police"


func gun_shown() -> bool:
	return _police() and held == "" and not directing and player.truck == null and player.bike == null


func show_speed(text: String) -> void:
	if _speed.text != text:
		_speed.text = text


static func thing(k: String) -> Node3D:
	if k == "cone":
		return WorkZone.cone()
	if k == "paddle":
		return PoliceFigure.sign_()
	if not _meshes.has(k):
		var s := Solid.new()
		match k:
			"flare":
				s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.055, 0.0), Vector2(0.060, 0.012), Vector2(0.052, 0.030), Vector2(0.0, 0.034)], "#d2481a:0.4", 20)
			"stop":
				# A stop sign on a weighted foot, five feet to its lower edge folded out.
				s.box(Vector3(0, 0.03, 0), Vector3(0.26, 0.03, 0.26), "rubber", 0.02)
				s.rod(Vector3(0, 0.05, 0), Vector3(0, 1.95, 0), 0.022, "steel", 10)
			"vest":
				# Folded.
				s.box(Vector3(0, 0.03, 0), Vector3(0.15, 0.028, 0.13), "#c8e020:0.8", 0.02)
				for x: float in [-0.08, 0.08]:
					s.box(Vector3(x, 0.059, 0), Vector3(0.022, 0.001, 0.125), "#dfe3e4:0.25", 0.001)
			"wheel":
				s.turned(Vector3(-0.012, 0.16, 0), Vector3.RIGHT, [Vector2(0.16, 0.0), Vector2(0.16, 0.024), Vector2(0.135, 0.024), Vector2(0.135, 0.0)], "rubber", 28)
				s.rod(Vector3(0, 0.16, 0), Vector3(0, 1.0, 0.42), 0.012, "yellow", 8)
				s.rod(Vector3(-0.06, 1.0, 0.42), Vector3(0.06, 1.0, 0.42), 0.014, "rubber", 8)
				s.box(Vector3(0, 0.36, 0.09), Vector3(0.035, 0.03, 0.03), "black", 0.008)
				for i in 4:
					s.rod(Vector3(0, 0.16, 0), Vector3(0, 0.16 + 0.14 * cos(i * PI / 2.0), 0.14 * sin(i * PI / 2.0)), 0.005, "yellow", 6)
		_meshes[k] = s.mesh()
	var n := MeshInstance3D.new()
	n.mesh = _meshes[k]
	n.set_instance_shader_parameter("dirt", 0.2)
	if k == "stop":
		var f := RoadSign.face()
		f.position = Vector3(0, 2.0, 0.03)
		n.add_child(f)
	elif k == "flare":
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.6, 0.05, 0.02)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.12, 0.04)
		m.emission_energy_multiplier = 5.0
		var d := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.030
		c.bottom_radius = 0.034
		c.height = 0.014
		c.material = m
		d.mesh = c
		d.position.y = 0.036
		n.add_child(d)
	return n


func take(k: String) -> void:
	held = k
	_since = 0.0
	rolling = false
	rolled = 0.0
	for c in _node.get_children():
		c.free()
	if k == "":
		return
	var n := thing(k)
	_node.add_child(n)
	match k:
		"cone": n.position = Vector3(0.34, -0.75, -0.75)
		"flare": n.transform = Transform3D(Basis(Vector3.RIGHT, 1.0).scaled(Vector3.ONE * 0.8), Vector3(0.24, -0.28, -0.60))
		"stop": n.transform = Transform3D(Basis(Vector3.FORWARD, -0.35).scaled(Vector3.ONE * 0.7), Vector3(0.45, -1.1, -1.1))
		"wheel": n.position = Vector3(0.20, -1.50, -0.95)
		"paddle": turn_paddle(true)


func turn_paddle(stop: bool) -> void:
	if held == "paddle" and _node.get_child_count() > 0:
		# Its face is for them: the officer sees what the other way is shown.
		(_node.get_child(0) as Node3D).transform = Transform3D(Basis(Vector3.UP, PI if stop else 0.0).scaled(Vector3.ONE * 0.8), Vector3(0.62, -1.62, -1.15))


func reset() -> void:
	take("")
	_glove.visible = false


## Says a word by hand and by whistle: the arm goes up, or beckons.
func say(word: String) -> void:
	_pose = word
	_pose_t = 1.6
	if GameState.whistle:
		_blow.stream = PoliceSounds.whistle("stop" if word == Officer.STOP else ("go" if word == Officer.GO else "short"))
		_whistle()
	turn_paddle(word == Officer.STOP)
	said.emit(word)


func _whistle() -> void:
	if not GameState.automated:
		_blow.play()


## Where the crosshair meets the ground close by, or INF.
func aim(far := 4.0) -> Vector3:
	var c := player.cam
	var q := PhysicsRayQueryParameters3D.create(c.global_position, c.global_position - c.global_basis.z * far, 1)
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else Vector3.INF


func _unhandled_input(e: InputEvent) -> void:
	if not _police() or player.frozen or player.truck or player.close_up:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.is_action("police_whistle"):
			_blow.stream = PoliceSounds.whistle("short")
			_whistle()
			get_viewport().set_input_as_handled()
			return
		if directing or relieved > 0.0:
			for a: String in WORDS:
				if e.is_action(a):
					if directing:
						say(WORDS[a])
					# The same keys pick a tool: not now.
					get_viewport().set_input_as_handled()
					return
	if held in ["", "wheel", "paddle"] or _since < 0.12:
		return
	var put: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventKey and e.pressed and not e.echo and (e.is_action("use") or e.is_action("next_key")))
	if put and (player.target == null or not player.target.act.is_valid()):
		_put_down()


func _put_down() -> void:
	var at := aim()
	if at != Vector3.INF:
		var f := player.global_basis.z
		f.y = 0.0
		set_down.emit(held, at, f.normalized())


func _physics_process(delta: float) -> void:
	_since += delta
	relieved = maxf(0.0, relieved - delta)
	var here := player.global_position
	if held == "wheel" and rolling:
		rolled += Vector2(here.x - _was.x, here.z - _was.z).length()
	_was = here
	_gun.visible = Kit.tool == "meter" and gun_shown()
	_pose_t = maxf(0.0, _pose_t - delta)
	_glove.visible = _pose_t > 0.0 and player.truck == null and held != "paddle"
	if _glove.visible:
		var up := smoothstep(0.0, 0.25, _pose_t) * smoothstep(1.6, 1.4, _pose_t)
		var way := 0.0
		if _pose != Officer.STOP:
			way = sin(_pose_t * 9.0)
		_glove.transform = Transform3D(Basis(Vector3.RIGHT, -0.7 * absf(way)) * Basis(Vector3.FORWARD, 0.15), Vector3(0.24, lerpf(-0.62, -0.10, up), -0.62))
