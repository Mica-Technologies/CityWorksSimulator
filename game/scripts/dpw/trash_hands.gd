class_name TrashHands
extends Node
## What the player does with rubbish: carries it, drags what is too heavy, throws it, rolls a cart by its handle, looks
## under its lid and ties a tag on it. Lives under the player; `of` finds or makes it.
##   use (E or click)  pick up; again: put it where the crosshair is, or throw it
##   next_key (Q)      put it down
##   mop (R)           open or shut a cart's lid; empty a light cart by hand while holding it
##   work (F, held)    tag it as not taken

signal threw(item: TrashItem)
signal tagged(what: Node)
signal poured(cart: TrashCart, things: Array)

const CARRY := 26.0                  # kilograms one person lifts
const PULL := 95.0

var player: Player
var item: TrashItem
var cart: TrashCart
var dragging := false
var lifted := 0.0                    # kilograms moved by hand today
var strain := 0                      # times something too heavy was heaved alone
var _since := 0.0
var _work := 0.0
var _pour := -1.0
var _was_at := Vector3.ZERO
var _tilt := 0.0


static func of(p: Player) -> TrashHands:
	for c in p.get_children():
		if c is TrashHands:
			return c
	var h := TrashHands.new()
	h.player = p
	p.add_child(h)
	return h


func busy() -> bool:
	return item != null or cart != null


func grab(i: TrashItem) -> void:
	if busy() or i.tagged:
		return
	if i.kg > PULL:
		GameState.toast.emit("That's too heavy for one person.", "warn")
		return
	item = i
	_since = 0.0
	dragging = i.kg >= CARRY
	i.sleeping = false
	i.freeze = false
	if not dragging:
		i.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		i.freeze = true
		i.collision_layer = 0
		i.collision_mask = 0


func take_cart(c: TrashCart) -> void:
	if busy() or c.hung:
		return
	cart = c
	_since = 0.0
	_was_at = c.global_position
	c.hang(true)


## Lets go. `push` is a throw, metres a second.
func let_go(push := Vector3.ZERO) -> TrashItem:
	var i := item
	item = null
	if i == null or not is_instance_valid(i):
		return null
	i.freeze = false
	i.collision_layer = Usable.LAYER
	i.collision_mask = 1 | 2 | 4 | Usable.LAYER
	i.linear_velocity = push
	i.angular_velocity = Vector3(Dice.city.randf_range(-2, 2), Dice.city.randf_range(-2, 2), Dice.city.randf_range(-2, 2)) * minf(1.0, push.length() / 4.0)
	lifted += i.kg
	if push.length() > 1.0:
		threw.emit(i)
	return i


## Hands the thing over without dropping it.
func give() -> TrashItem:
	var i := item
	item = null
	if i:
		lifted += i.kg
		if i.kg > CARRY:
			strain += 1
	return i


func give_cart() -> TrashCart:
	var c := cart
	cart = null
	if c:
		c.rolling(0.0)
	return c


func throw_() -> void:
	if item == null:
		return
	if dragging:
		let_go()
		return
	var d := -player.cam.global_basis.z
	let_go((d + Vector3(0, 0.38, 0)).normalized() * lerpf(7.4, 3.0, clampf(item.kg / CARRY, 0.0, 1.0)) + player.velocity * 0.6)


func park() -> void:
	if cart == null:
		return
	var c := give_cart()
	c.global_transform = Transform3D(Basis(Vector3.UP, c.global_rotation.y), _ground(c.global_position))
	c.hang(false)


func _unhandled_input(e: InputEvent) -> void:
	if player.frozen or player.truck or player.bike or _since < 0.12:
		return
	var go: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventKey and e.pressed and not e.echo and e.is_action("use"))
	if go and busy() and (player.target == null or not player.target.act.is_valid()):
		if item:
			throw_()
		else:
			park()
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.is_action("next_key") and busy():
			if item:
				let_go()
			park()
		elif e.is_action("mop"):
			lid()


func aimed() -> Node:
	var t := player._target()
	return t if t is TrashItem or t is TrashCart else null


func lid() -> void:
	if cart:
		if cart.weight() > 48.0:
			GameState.toast.emit("Too heavy to tip by hand. Use the tipper, or take the bags out.", "warn")
		elif _pour < 0.0 and not cart.things.is_empty():
			_pour = 0.0
			cart.open(true)
		return
	var c := aimed() as TrashCart
	if c:
		c.open(c.lid_want < 0.5)
		var w := c.wrong()
		if c.lid_want > 0.5 and w != "":
			GameState.toast.emit("Tossed in: %s." % TrashItem.KINDS[w].name.to_lower(), "warn")


func tag_it(n: Node) -> void:
	if n == null or n.tagged:
		return
	n.tag()
	tagged.emit(n)


func _process(delta: float) -> void:
	var down := Input.is_action_pressed("work") and not GameState.automated and not player.frozen
	if down and not busy() and aimed():
		_work += delta
		if _work > 0.7:
			_work = -9.0
			tag_it(aimed())
	elif not down:
		_work = 0.0


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p - Vector3(0, 2.5, 0), 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p


func _slow(to: float) -> void:
	# The player's own walk pulls their speed back up each step; this holds it to a share of that.
	var k := 11.0 / 60.0
	var m := clampf((1.0 - k / to) / (1.0 - k), 0.0, 1.0)
	player.velocity.x *= m
	player.velocity.z *= m


func _physics_process(delta: float) -> void:
	_since += delta
	if item and not is_instance_valid(item):
		item = null
	if cart and not is_instance_valid(cart):
		cart = null
	if item:
		if dragging:
			_slow(lerpf(0.62, 0.30, clampf((item.kg - CARRY) / 60.0, 0.0, 1.0)))
			var f := -player.global_basis.z
			var want := player.global_position + f * (0.75 + item.half()) + Vector3(0, item.half() * 0.9, 0)
			var d := want - item.global_position
			if d.length() > 2.6:
				let_go()
				return
			d.y = clampf(d.y, -0.1, 0.35)
			item.linear_velocity = item.linear_velocity.lerp(d * 6.0, minf(1.0, delta * 9.0))
			item.angular_velocity *= 0.86
		else:
			_slow(lerpf(1.0, 0.66, item.kg / CARRY))
			var b := player.global_basis
			var low := item.half() * 0.55 + 0.42
			var to := Transform3D(b * Basis(Vector3.UP, 0.12), player.cam.global_position - b.z * (0.52 + item.half()) - Vector3(0, low, 0))
			item.global_transform = item.global_transform.orthonormalized().interpolate_with(to, minf(1.0, delta * 14.0))
	if cart:
		var w := cart.weight()
		_slow(lerpf(0.95, 0.60, clampf((w - 20.0) / 80.0, 0.0, 1.0)))
		var f := -player.global_basis.z
		var from := player.global_position + Vector3(0, 0.5, 0)
		var reach := 0.88
		var q := PhysicsRayQueryParameters3D.create(from, from + f * 1.5, 3, [player.get_rid()])
		var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			reach = clampf(from.distance_to(hit.position) - 0.42, 0.45, 0.88)
		var g := _ground(player.global_position + f * reach)
		var moving := Vector2(player.velocity.x, player.velocity.z).length()
		_tilt = lerpf(_tilt, 0.50 if moving > 0.2 or _pour >= 0.0 else 0.12, minf(1.0, delta * 6.0))
		var pour := 0.0
		if _pour >= 0.0:
			_pour += delta
			pour = smoothstep(0.4, 1.3, _pour) * (1.0 - smoothstep(2.2, 2.9, _pour))
			if _pour > 1.25 and not cart.things.is_empty():
				_empty_here()
			if _pour > 3.0:
				_pour = -1.0
				cart.open(false)
		# It leans back on its wheels, which stay on the ground; emptied by hand it goes over forward.
		var axle := Vector3(0, 0.125, float(TrashCart.KINDS[cart.kind].d) * 0.80)
		var yaw := Basis(Vector3.UP, player.global_rotation.y)
		var b := yaw * Basis(Vector3.RIGHT, _tilt * (1.0 - pour) - 2.15 * pour)
		var at := g + Vector3(0, 0.125 + 0.85 * pour, 0) - f * float(axle.z)
		cart.global_transform = Transform3D(b, at - b * axle)
		cart.rolling(cart.global_position.distance_to(_was_at) / maxf(delta, 0.001) if pour == 0.0 else 0.0)
		_was_at = cart.global_position


func _empty_here() -> void:
	var things := cart.pour()
	for i in things.size():
		var t := TrashItem.make(things[i][0], cart.number + i, things[i][1])
		t.stop = cart.stop
		cart.get_parent().add_child(t)
		t.global_position = cart.mouth() - player.global_basis.z * (0.25 + 0.15 * i) + Vector3(Dice.city.randf_range(-0.1, 0.1), 0.05 * i, 0)
		t.linear_velocity = -player.global_basis.z * 1.2
	poured.emit(cart, things)
