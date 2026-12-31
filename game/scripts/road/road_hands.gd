class_name RoadHands
extends Node
## What the road crew carries, pushes and works with. Lives under the player; `of` finds or makes it. One thing at a time.
##   use (E or click)  sets down a cone or a sign, lays a template, or takes up what the crosshair is on
##   work (F, held)    works the tool: opens the gun, runs the saw, swings the shovel
##   next_key (Q)      lays the tool down where they stand

signal worked(tool: String, at: Vector3, dir: Vector3, delta: float)
signal stopped(tool: String)
signal clicked(tool: String, at: Vector3)

const PUSHED := {"striper": Vector3(0.38, 0, 0.02), "saw": Vector3(0.27, 0, -0.02), "plate": Vector3(0, 0, -0.03)}
const AHEAD := 1.08                  # how far in front of the player a machine runs
const WORKS := ["striper", "saw", "plate", "shovel", "blower", "tack", "sealer", "gun", "wire", "driver"]
const FULL := {"cone": 6, "ahead": 2, "right": 1, "drum": 3, "walk": 1, "shoulder": 2, "onelane": 2, "flagger": 2, "merge": 2, "shiftl": 2, "shiftr": 2, "cross": 2, "end": 2}
const LONG := {"shovel": [-0.52, 0.92], "blower": [-0.40, 0.18], "tack": [-0.48, 0.26], "sealer": [-0.52, 0.34], "gun": [-0.36, 0.30], "wire": [-0.62, 0.50], "driver": [-0.30, 0.60], "template": [-0.60, 0.55], "post": [-0.35, 0.45], "face": [-0.50, 0.55], "scrap": [-0.60, 0.60], "cone": [-0.78, 0.55], "ahead": [-0.50, 0.50], "right": [-0.50, 0.50]}
## Big things are carried low at the right side, the long way along, as [turned by, place]: right, down from the eye and
## ahead. The middle of the view stays free for the place they go to.
const LOW := {"cone": [0.0, Vector3(0.56, -1.20, 0.42)], "walk": [1.42, Vector3(0.62, -1.38, 0.30)], "drum": [0.0, Vector3(0.66, -1.50, 0.42)], "face": [1.1, Vector3(0.52, -0.95, 0.45)], "scrap": [0.5, Vector3(0.60, -1.0, 0.45)], "scrap_face": [1.1, Vector3(0.52, -0.95, 0.45)], "scrap_tire": [0.3, Vector3(0.52, -0.95, 0.45)], "scrap_ladder": [0.12, Vector3(0.62, -0.85, 0.35)], "scrap_board": [0.12, Vector3(0.58, -0.85, 0.35)], "template": [0.0, Vector3(0.62, -0.98, 0.45)]}
const SHARE := {"striper": [0.62, 0.46], "saw": [0.55, 0.175], "plate": [0.50, 0.22]}
## What goes to the scrap rack and never comes back: {what is held: its name}.
const SCRAP := {"scrap": "Broken sign", "scrap_face": "Old sign", "scrap_tire": "Piece of a truck tire", "scrap_ladder": "Ladder", "scrap_board": "Board with nails"}
const NOISE := {"striper": "spray", "saw": "saw", "plate": "plate", "blower": "blower", "tack": "spray", "gun": "spray", "sealer": "pour"}

var player: Player
var held := ""
var count := 0
var paint := "white"                 # what the striper is filled with
var load_ := 0.0                     # cubic metres on the shovel
var heat := 0.0
var force := false                   # for the tests: the tool is worked
var on := false
var room := {}                       # what a crew with nothing else to carry takes at once
var turned := 0.0                    # the paddle: 0 with STOP to the front, PI with SLOW
var lying: Array[Node3D] = []        # tools left on the ground
var head := Vector3.INF              # where the tool meets the road
var yaw := 0.0
var home: Node3D                     # where things are laid
var _node := Node3D.new()
var _sound := AudioStreamPlayer3D.new()
var _motor := AudioStreamPlayer3D.new()
var _hit := AudioStreamPlayer3D.new()
var _mist: GPUParticles3D
var _since := 0.0
var _swing := 0.0
var _once := false


static func of(p: Player) -> RoadHands:
	for c in p.get_children():
		if c is RoadHands:
			return c
	var h := RoadHands.new()
	h.player = p
	p.add_child(h)
	return h


func _ready() -> void:
	_node.top_level = true
	player.add_child(_node)
	for a: AudioStreamPlayer3D in [_sound, _motor, _hit]:
		a.unit_size = 4.0
		a.max_distance = 60.0
		_node.add_child(a)
	_mist = TrashFx.stream(_node, Vector3.ZERO, "steam", Vector3(0.05, 0.02, 0.05))
	_mist.emitting = false


func most(k: String) -> int:
	return room.get(k, FULL.get(k, 1))


func take(k: String, n := 1) -> void:
	held = k
	count = n
	load_ = 0.0
	_since = 0.0
	_node.visible = true
	yaw = player.global_rotation.y
	_look()
	_motor.stop()
	if PUSHED.has(k):
		_motor.stream = Sounds.motor()
		_motor.pitch_scale = 1.7
		_motor.volume_db = -14.0
		_motor.play()


func give() -> String:
	var k := held
	_stop()
	held = ""
	count = 0
	load_ = 0.0
	_motor.stop()
	_clear()
	return k


func _clear() -> void:
	for c in _node.get_children():
		if c is MeshInstance3D or c.has_meta("thing"):
			c.free()


func _look() -> void:
	_clear()
	thing(_node, held, count, load_ > 0.0)
	if held == "striper":
		# The bucket shows its colour.
		var s := Solid.new()
		s.turned(Vector3(-0.02, 0.632, 0.24), Vector3.UP, [Vector2(0.138, 0.0), Vector2(0.0, 0.002)], "white" if paint == "white" else "#d9a010:0.3", 24)
		s.node(_node, 0.0)


static func thing(parent: Node3D, k: String, n := 1, full := false) -> void:
	match k:
		"cone":
			for i in n:
				var c := WorkZone.cone()
				c.position.y = i * 0.055
				parent.add_child(c)
		"drum", "walk", "paddle":
			for i in n:
				var d := ZoneModels.paddle() if k == "paddle" else ZoneModels.thing(k)
				d.set_meta("thing", true)
				d.position.y = i * 0.22
				parent.add_child(d)
		"ahead", "right", "shoulder", "onelane", "flagger", "merge", "shiftl", "shiftr", "cross", "end":
			for i in n:
				var s := Solid.new()
				s.tube([Vector3(0.12 * i, 0, 0.5), Vector3(0.12 * i, 0, -0.5)], 0.055, "#ef6a0c:0.5", 12)
				s.rod(Vector3(0.12 * i, 0.04, 0.55), Vector3(0.12 * i, 0.04, -0.55), 0.012, "steel", 6)
				s.node(parent, 0.3)
		"face", "scrap_face":
			var f := RoadSign.face(0.03 if k == "face" else 0.5)
			f.set_meta("thing", true)
			f.rotation.x = -0.7
			parent.add_child(f)
		"scrap":
			var f := RoadSign.wreck()
			f.set_meta("thing", true)
			f.transform = Transform3D(Basis(Vector3.RIGHT, -1.35), Vector3(0.1, 0, 0.6))
			parent.add_child(f)
		"post":
			var mi := MeshInstance3D.new()
			mi.mesh = RoadModels.tool("post")
			mi.rotation.x = PI / 2.0 - 0.12
			parent.add_child(mi)
		"scrap_board":
			for i in n:
				var mi := MeshInstance3D.new()
				mi.mesh = RoadModels.tool(k)
				mi.position = Vector3(0.10 * (i % 2), 0.045 * (i / 2), 0.03 * i)
				mi.set_instance_shader_parameter("dirt", 0.35)
				parent.add_child(mi)
		"":
			pass
		_:
			var mi := MeshInstance3D.new()
			mi.mesh = RoadModels.tool("shovel_full" if k == "shovel" and full else k)
			mi.set_instance_shader_parameter("dirt", 0.35)
			parent.add_child(mi)


func scoop(m3: float, hot: float) -> void:
	load_ = m3
	heat = hot
	_look()
	hit("shovel")


func empty() -> void:
	load_ = 0.0
	_look()
	hit("heap")


func hit(what: String, db := -4.0) -> void:
	_hit.stream = RoadSounds.shot(what)
	_hit.volume_db = db
	_hit.pitch_scale = Dice.looks.randf_range(0.94, 1.06)
	_hit.play()


## Where the crosshair meets the ground, or INF.
func aim(far := 3.0) -> Vector3:
	var c := player.cam
	var q := PhysicsRayQueryParameters3D.create(c.global_position, c.global_position - c.global_basis.z * far, 1)
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else Vector3.INF


## Lays the tool on the ground.
func lay_down() -> void:
	if held == "" or home == null:
		return
	var at := player.global_position - player.global_basis.z * 0.9
	at.y = _ground(at)
	if FULL.has(held):
		for i in count:
			clicked.emit(held, at)
		return
	var n := Node3D.new()
	home.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, player.global_rotation.y), at + Vector3(0, 0.0 if PUSHED.has(held) else 0.06, 0))
	thing(n, held, count)
	n.set_meta("what", held)
	var k := held
	var many := count
	var name_: String = RoadTruck.RACK[k][3] if RoadTruck.RACK.has(k) else SCRAP.get(k, "Broken sign")
	Usable.make(n, Vector3(0, 0.35 if PUSHED.has(k) else 0.08, 0.2), Vector3(0.7, 0.9 if PUSHED.has(k) else 0.35, 1.3), "%s, on the ground" % name_, func() -> void:
		if held == "":
			take(k, many)
			lying.erase(n)
			n.queue_free()
		else:
			GameState.toast.emit("Your hands are full. Put down what you hold first.", "warn"), "Pick it up")
	lying.append(n)
	give()


func reset() -> void:
	give()
	for n in lying:
		if is_instance_valid(n):
			n.queue_free()
	lying.clear()
	force = false


func _ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.3, 0), p - Vector3(0, 2.5, 0), 1)
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if not h.is_empty() else player.global_position.y


func _unhandled_input(e: InputEvent) -> void:
	if held == "" and home == null or held == "paddle" or player.frozen or player.truck or player.bike or _since < 0.12:
		return
	var go: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventKey and e.pressed and not e.echo and e.is_action("use"))
	if go and (player.target == null or not player.target.act.is_valid()):
		var at := aim()
		if at != Vector3.INF:
			clicked.emit(held, at)
		elif FULL.has(held):
			GameState.toast.emit("Too far. Step closer, or look at the ground in front of you.", "warn")
	elif e is InputEventKey and e.pressed and not e.echo and e.is_action("next_key"):
		lay_down()


func _slow(to: float) -> void:
	var k := 11.0 / 60.0
	var m := clampf((1.0 - k / to) / (1.0 - k), 0.0, 1.0)
	player.velocity.x *= m
	player.velocity.z *= m


func _physics_process(delta: float) -> void:
	_since += delta
	if held == "":
		return
	var want := (Input.is_action_pressed("work") and not GameState.automated or force) and not player.frozen and player.truck == null and held in WORKS and _since > 0.1
	if PUSHED.has(held):
		_slow(SHARE[held][1 if on else 0])
		yaw = lerp_angle(yaw, player.global_rotation.y, 1.0 if force else minf(1.0, delta * 9.0))
		var b := Basis(Vector3.UP, yaw)
		var at := player.global_position - b.z * AHEAD
		at.y = _ground(at)
		var nose := at - b.z * 0.4
		nose.y = _ground(nose)
		var tail := at + b.z * 0.4
		tail.y = _ground(tail)
		var f := (nose - tail).normalized() if absf(nose.y - tail.y) < 0.12 else -b.z
		_node.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), at)
		head = _node.global_transform * (PUSHED[held] as Vector3)
		if on:
			_node.position += Vector3(Dice.looks.randf_range(-1, 1), Dice.looks.randf_range(0, 1), Dice.looks.randf_range(-1, 1)) * (0.008 if held == "plate" else 0.0015)
	else:
		head = aim()
		if head != Vector3.INF and Vector2(head.x - player.global_position.x, head.z - player.global_position.z).length() > 2.7:
			head = Vector3.INF
		var c := player.cam.global_basis
		var q: Array = LONG.get(held, [-0.5, 0.4])
		var hand := player.cam.global_position + c.x * 0.24 - Vector3(0, 0.22, 0) + c.y * (float(q[0]) + 0.22) - c.z * 0.12
		var dir := (head - hand).normalized() if head != Vector3.INF else (-c.z - Vector3(0, 0.35, 0)).normalized()
		if held in ["cone", "face", "template", "scrap", "ahead", "right", "driver", "wire", "post"] or FULL.has(held):
			dir = -player.global_basis.z
		_swing = maxf(0.0, _swing - delta * 2.2)
		var at := hand + dir * float(q[1])
		if held == "shovel":
			at += Vector3(0, -0.10 * sin(_swing * PI), 0) + dir * 0.25 * sin(_swing * PI)
		elif held == "driver":
			at.y += 0.30 * absf(sin(_swing * PI))
		_node.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), at)
		if LOW.has(held):
			var level := Basis(Vector3.UP, player.global_rotation.y)
			var p: Vector3 = LOW[held][1]
			_node.global_transform = Transform3D(level * Basis(Vector3.UP, LOW[held][0]), player.cam.global_position + level * Vector3(p.x, p.y, -p.z))
		if held == "paddle":
			# Out at arm's length, where whoever comes sees one face of it.
			_node.global_transform = Transform3D(player.global_basis.orthonormalized() * Basis(Vector3.UP, turned), player.cam.global_position - player.global_basis.z * 0.55 + player.global_basis.x * 0.46 + Vector3(0, 0.02, 0))
	if held == "shovel" or held == "driver":
		# One stroke at a time.
		if want and _swing <= 0.0 and not (_once and held == "shovel"):
			_swing = 1.0
			_once = true
			worked.emit(held, head, -player.global_basis.z, delta)
		if not want:
			_once = false
		return
	if want and (head != Vector3.INF):
		if not on:
			on = true
			if NOISE.has(held):
				_sound.stream = RoadSounds.loop(NOISE[held])
				_sound.volume_db = -3.0
				_sound.play()
		worked.emit(held, head, -Basis(Vector3.UP, yaw).z if PUSHED.has(held) else -player.global_basis.z, delta)
		_mist.emitting = held in ["blower", "saw", "gun", "tack", "striper"]
		_mist.amount_ratio = {"blower": 0.9, "saw": 0.7}.get(held, 0.25)
		_mist.global_position = head + Vector3(0, 0.05, 0)
	elif on:
		_stop()


func _stop() -> void:
	if on:
		on = false
		stopped.emit(held)
	_sound.stop()
	_mist.emitting = false
