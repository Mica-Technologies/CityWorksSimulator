class_name HoseLine
extends Node3D
## A 1.5 in fire hose from a hose cabinet or a standpipe hose valve. Taking the nozzle lays the
## line out behind the player: where the straight run back to the last bend is blocked (a door
## frame, a corner) a new bend is laid, and walking back takes bends up again. At 30 m the hose
## holds the player. The valve at the cabinet charges the line; the line stays on the floor
## until it is rolled back up there (with the valve closed).

## How much hose the cabinet holds.
var length := 30.0
const RADIUS := 0.035

var source: Device
## The laid line: the anchor at the cabinet, then each bend, on the floor.
var points: Array[Vector3] = []
var out := false
var valve_open := false
var nozzle_held := false
var nozzle_at := Vector3.ZERO
var own_water := false               # fed by a pump of its own, not by the building
var _pickup: StaticBody3D
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _stretched_msg := 0.0
var drawn := PackedVector3Array()    # the line as it is to be seen, its end too


## The hose line of a hose cabinet or valve, made the first time it is needed.
static func of(dev: Device) -> HoseLine:
	if dev.hose_line == null or not is_instance_valid(dev.hose_line):
		var h := HoseLine.new()
		h.source = dev
		dev.get_parent().add_child(h)
		dev.hose_line = h
	return dev.hose_line


static func is_hose_source(d: Device) -> bool:
	return d.kind() == "hosevalve" or d.device_id == "fire_hose_cabinet"


func _ready() -> void:
	add_to_group("hose_lines")
	top_level = true
	_mat = paint(Color(0.78, 0.12, 0.1))
	_mesh = MeshInstance3D.new()
	_mesh.mesh = ImmediateMesh.new()
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func _anchor() -> Vector3:
	var face: Vector3 = -source.global_transform.basis.z
	var a := source.global_position + face * 0.35
	a.y = _floor_y(a)
	return a


func _floor_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 3.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position.y if not hit.is_empty() else 0.0) + RADIUS


func charged() -> bool:
	return out and valve_open


## What comes out of the nozzle, in the terms of Hands.NOZZLE.
func nozzle() -> Dictionary:
	return Hands.NOZZLE


# ---------------------------------------------------------------- the cabinet or valve

func device_text() -> String:
	if not LifeState.in_sim:
		if valve_open:
			return "[E] Close the hose valve"
		if out:
			return "[E] Roll the hose back up"
		return "Fire hose: racked, valve closed"
	if LifeState.sim_level < 2:
		return "Fire hose (at this level hose lines are the fire department's)"
	if not out:
		return "[E] Take the hose nozzle: the line lays out behind you"
	if valve_open:
		return "[E] Close the hose valve"
	if nozzle_held:
		return "[E] Open the hose valve: charge the line"
	return "[E] Roll the hose back up"


func device_interact(player: Node) -> void:
	if valve_open:
		valve_open = false
		_toast("Hose valve closed")
		return
	if not LifeState.in_sim:
		if out:
			roll_up()
		return
	if LifeState.sim_level < 2:
		_toast("At this level hose lines are the fire department's: use an extinguisher")
		return
	if not out:
		if player.hands.held != Hands.Held.NONE:
			_toast("Your hands are full: %s puts down what you hold" % Keys.title("next_key"))
			return
		out = true
		points.clear()
		points.append(_anchor())
		nozzle_held = true
		player.hands.hold_nozzle(self)
		_toast("Nozzle in hand. Open the valve here with %s to charge the line, then take it to the fire." % Keys.title("use"))
	elif nozzle_held:
		valve_open = true
		_toast(Keys.fill("Line charged. Hold {left_mouse} to open the nozzle."))
	else:
		roll_up()


## E with the nozzle in hand: the cabinet's valve, or nothing.
func on_interact(t: Node) -> bool:
	if t == source:
		device_interact(_player())
		return true
	return false


func roll_up(force := false) -> void:
	if not force and valve_open:
		_toast("Close the hose valve first: the line is charged")
		return
	if nozzle_held:
		var p := _player()
		if p:
			p.hands.release_nozzle()
	if _pickup and is_instance_valid(_pickup):
		_pickup.queue_free()
	_pickup = null
	out = false
	nozzle_held = false
	if force:
		valve_open = false
	points.clear()
	drawn.clear()
	(_mesh.mesh as ImmediateMesh).clear_surfaces()
	if not force:
		_toast("Hose rolled back up")


## The nozzle put down where the player stands; the line stays where it lies.
func drop_nozzle() -> void:
	var p := _player()
	if not nozzle_held or p == null:
		return
	nozzle_held = false
	nozzle_at = p.global_position
	nozzle_at.y = _floor_y(nozzle_at)
	p.hands.release_nozzle()
	_pickup = NozzlePickup.new()
	_pickup.line = self
	get_parent().add_child(_pickup)
	_pickup.global_position = nozzle_at
	_redraw(nozzle_at)
	_toast("Nozzle put down%s" % (": the line is still charged" if valve_open else ""))


func pick_up_nozzle(p: Node) -> void:
	if p.hands.held != Hands.Held.NONE:
		_toast("Your hands are full: %s puts down what you hold" % Keys.title("next_key"))
		return
	if _pickup and is_instance_valid(_pickup):
		_pickup.queue_free()
	_pickup = null
	nozzle_held = true
	p.hands.hold_nozzle(self)


func status_text() -> String:
	var state := "Not charged: open the valve at the cabinet with %s" % Keys.title("use")
	if valve_open:
		var p := _player()
		state = Keys.fill("CHARGED: hold {left_mouse} to open the nozzle") if p == null or p.hands.has_water() else "NO WATER: a sprinkler/standpipe control valve is shut"
	return "Hose nozzle  %d of %d ft laid\n%s   %s put down" % [roundi(laid_length() * 3.281), roundi(length * 3.281), state, Keys.title("next_key")]


func laid_length() -> float:
	var n := 0.0
	for i in range(1, points.size()):
		n += points[i - 1].distance_to(points[i])
	if nozzle_held and _player():
		n += points[-1].distance_to(_foot(_player()))
	return n


# ---------------------------------------------------------------- laying the line

func _player() -> Player:
	var players := get_tree().get_nodes_in_group("player")
	return players[0] if not players.is_empty() else null


func _foot(p: Node3D) -> Vector3:
	var f := p.global_position
	f.y = points[0].y if not points.is_empty() else f.y + RADIUS
	return f


func _clear_between(a: Vector3, b: Vector3) -> bool:
	var lift := Vector3.UP * 0.25
	var q := PhysicsRayQueryParameters3D.create(a + lift, b + lift)
	var ex: Array[RID] = []
	for p in get_tree().get_nodes_in_group("player"):
		ex.append(p.get_rid())
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


var _last_foot := Vector3.INF


## Called every physics frame while the nozzle is in hand (and by tests after moving the player).
func follow(p: Player) -> void:
	if not out or not nozzle_held:
		return
	var foot := _foot(p)
	# Walking back: the bend before the last one is in sight again, so the last bend comes up.
	while points.size() > 1 and _clear_between(points[-2], foot) and points[-1].distance_to(foot) < points[-2].distance_to(foot) + 0.5:
		points.pop_back()
	# Round a corner: the line catches where the player last stood in sight of the last bend.
	if not _clear_between(points[-1], foot) and _last_foot != Vector3.INF and _clear_between(points[-1], _last_foot):
		points.append(_last_foot)
	# The end of the hose holds the player.
	var used := 0.0
	for i in range(1, points.size()):
		used += points[i - 1].distance_to(points[i])
	var left := length - used
	var run := foot - points[-1]
	if run.length() > left:
		var held_at := points[-1] + run.normalized() * maxf(left, 0.0)
		p.global_position.x = held_at.x
		p.global_position.z = held_at.z
		p.velocity.x = 0.0
		p.velocity.z = 0.0
		foot = _foot(p)
		_stretched_msg -= get_physics_process_delta_time()
		if _stretched_msg <= 0.0:
			_stretched_msg = 3.0
			_toast("That's all the hose there is: %d ft." % roundi(length * 3.281))
	_last_foot = foot
	_redraw(foot)


func _physics_process(_delta: float) -> void:
	if out and nozzle_held:
		var p := _player()
		if p:
			follow(p)


## A round red tube along the line to `end`.
func _redraw(end: Vector3) -> void:
	drawn = PackedVector3Array(points)
	drawn.append(end)
	draw(_mesh.mesh as ImmediateMesh, drawn)


static func paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


static func draw(im: ImmediateMesh, path: PackedVector3Array, r := RADIUS) -> void:
	im.clear_surfaces()
	if path.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var d := b - a
		if d.length() < 0.01:
			continue
		var ahead := d.normalized()
		var side := ahead.cross(Vector3.UP if absf(ahead.y) < 0.98 else Vector3.RIGHT).normalized()
		var over := side.cross(ahead)
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var o0 := (side * cos(a0) + over * sin(a0)) * r
			var o1 := (side * cos(a1) + over * sin(a1)) * r
			var n0 := o0.normalized()
			var n1 := o1.normalized()
			for v in [[a + o0, n0], [b + o0, n0], [b + o1, n1], [a + o0, n0], [b + o1, n1], [a + o1, n1]]:
				im.surface_set_normal(v[1])
				im.surface_add_vertex(v[0])
	im.surface_end()


func _toast(text: String) -> void:
	get_tree().call_group("hud", "toast", text)
