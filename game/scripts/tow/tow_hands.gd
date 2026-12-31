class_name TowHands
extends Node
## What a recovery operator has in their hands: one thing out of the lockers, or the hook on its rope. Lives under the
## player; `of` finds or makes it.
##   use (E or click)   sets down a cone or a triangle
##   work (F, held)     sweeps with the broom, pours absorbent
##   next_key (Q)       lays the thing down

signal worked(tool: String, at: Vector3, delta: float)
signal clicked(tool: String, at: Vector3)
signal dropped(tool: String)

const WORKS := ["broom", "absorbent"]
const FULL := {"cone": 6, "triangle": 3}

const BULKY := ["cone", "triangle", "skates", "dolly", "spare", "jack"]

var player: Player
var held := ""
var count := 0
var force := false                   # for the tests: the tool is worked
var on := false
var vest := false
var lying: Array[Node3D] = []
var home: Node3D
var head := Vector3.INF
var _node := Node3D.new()
var _sound := AudioStreamPlayer3D.new()
var _hit := AudioStreamPlayer3D.new()
var _since := 0.0
var _swing := 0.0


static func of(p: Player) -> TowHands:
	for c in p.get_children():
		if c is TowHands:
			return c
	var h := TowHands.new()
	h.player = p
	p.add_child(h)
	return h


func _ready() -> void:
	_node.top_level = true
	player.add_child(_node)
	for a: AudioStreamPlayer3D in [_sound, _hit]:
		a.unit_size = 3.0
		a.max_distance = 40.0
		_node.add_child(a)


func take(k: String, n := 1) -> void:
	held = k
	count = n
	_since = 0.0
	_look()


func give() -> String:
	var k := held
	_stop()
	held = ""
	count = 0
	_clear()
	return k


func _clear() -> void:
	for c in _node.get_children():
		if not c is AudioStreamPlayer3D:
			c.free()


func _look() -> void:
	_clear()
	thing(_node, held, count)


static func thing(parent: Node3D, k: String, n := 1) -> void:
	if k == "":
		return
	if k == "cone":
		for i in n:
			var c := WorkZone.cone()
			c.position.y = i * 0.055
			parent.add_child(c)
		return
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = TowModels.hook() if k == "hook" else TowModels.tool(k)
		mi.position.z = i * 0.05
		mi.set_instance_shader_parameter("dirt", 0.3)
		parent.add_child(mi)


func hit(what: String, db := -6.0) -> void:
	_hit.stream = RoadSounds.shot(what)
	_hit.volume_db = db
	_hit.pitch_scale = Dice.looks.randf_range(0.94, 1.06)
	_hit.play()


## Where the crosshair meets the ground, or INF.
func aim(far := 3.2) -> Vector3:
	var c := player.cam
	var q := PhysicsRayQueryParameters3D.create(c.global_position, c.global_position - c.global_basis.z * far, 1)
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else Vector3.INF


func lay_down() -> void:
	if held == "" or home == null:
		return
	if held == "hook":
		give()
		dropped.emit("hook")
		return
	var at := player.global_position - player.global_basis.z * 0.9
	at.y = _ground(at)
	if FULL.has(held):
		for i in count:
			clicked.emit(held, at)
		return
	var n := Node3D.new()
	home.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, player.global_rotation.y), at + Vector3(0, 0.02 if held != "broom" else 0.08, 0))
	thing(n, held)
	n.set_meta("what", held)
	var k := held
	Usable.make(n, Vector3(0, 0.2, 0), Vector3(0.7, 0.45, 0.9), "%s, on the ground" % TowTruck.TOOLS[k][2], func() -> void:
		if held == "":
			take(k)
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
	vest = false


func _ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.3, 0), p - Vector3(0, 2.5, 0), 1)
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if not h.is_empty() else player.global_position.y


func _unhandled_input(e: InputEvent) -> void:
	if held == "" or player.frozen or player.truck or _since < 0.12:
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


func _physics_process(delta: float) -> void:
	_since += delta
	if held == "":
		return
	head = aim()
	var c := player.cam.global_basis
	var hand := player.cam.global_position + c.x * 0.26 - Vector3(0, 0.55, 0) - Vector3(c.z.x, 0, c.z.z).normalized() * 0.45
	if held in BULKY:
		# Carried low and to the side, or there is nothing else to see.
		hand += c.x * 0.20 - Vector3(0, 0.40, 0) - Vector3(c.z.x, 0, c.z.z).normalized() * 0.15
	var want := (Input.is_action_pressed("work") and not GameState.automated or force) and not player.frozen and player.truck == null and held in WORKS and _since > 0.1
	_swing += delta * 5.0 if want else 0.0
	if held == "broom":
		var to := head if head != Vector3.INF else hand - c.z * 1.2 - Vector3(0, 0.6, 0)
		var d := (to - hand).normalized()
		_node.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT), hand + d * (0.35 + 0.18 * sin(_swing)))
	else:
		_node.global_transform = Transform3D(Basis(Vector3.UP, player.global_rotation.y), hand)
		if held == "absorbent" and want:
			_node.rotate_object_local(Vector3.RIGHT, -1.7)
	if want and head != Vector3.INF:
		if not on:
			on = true
			_sound.stream = RoadSounds.loop("pour" if held == "absorbent" else "spray")
			_sound.volume_db = -14.0
			_sound.play()
		worked.emit(held, head, delta)
	elif on:
		_stop()


func _stop() -> void:
	on = false
	_sound.stop()
