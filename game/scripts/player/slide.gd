class_name Slide
extends RefCounted
## What a vehicle does when its back wheels let go: the tail steps out, it goes on the way it went, and steering the other
## way catches it. It begins with the handbrake, or on a wet or snowy street with the pedal and the wheel both held hard over
## at speed. At any other time it does nothing, and the vehicle follows its front wheels as ever.
##
## Everything happens in the steps of the physics. Without a slide that is a look at one key.

const G := 9.8
const FASTEST := 4.0                  # under this many metres a second the handbrake only stops it
const PROVOKED := 14.0                # and so fast it has to be to let go without the handbrake
const SEGMENTS := 70                  # of the marks one slide leaves
const KEPT := 4                       # slides whose marks stay
const STAY := 45.0                    # seconds they do

var car: Truck
var light := 1.0                      # 1 slides readily, 0 only ploughs on: see Truck.lightness
var on := false
var side := 0.0                       # how fast it goes sideways, metres a second to its right
var turns := 0.0                      # how fast it swings beyond what its front wheels do, radians a second to the left
var angle := 0.0                      # between where it points and where it goes, radians
var far := 0.0                        # the most of that in this slide
var secs := 0.0                       # how long it has lasted
var hand := false
var _hard := 0.0
var _squeal: AudioStreamPlayer3D
var _strips: Array[MeshInstance3D] = []
var _line: Array[Array] = [[], []]
var _due := 0.0


## One step of `delta` seconds. `yaw` is how fast the front wheels turn it, which has been done already.
## Gives how much farther it turns, in radians.
func step(delta: float, gas: float, turn: float, yaw: float) -> float:
	hand = car.driver != null and not car.driver.frozen and InputMap.has_action("handbrake") and Input.is_action_pressed("handbrake")
	if not on:
		if hand:
			if not GameState.sliding or car.speed < FASTEST:
				car.speed = move_toward(car.speed, 0.0, delta * 5.0 * car.tread * car.foot.hold)
				return 0.0
			_begin()
		elif not _lets_go(delta, gas, turn):
			return 0.0
	var grip := car.tread * car.foot.hold * (1.0 - 0.3 * Truck.wet)
	# Where it was going stays the same while it turns under itself.
	var by := (yaw + turns) * delta
	var v := car.speed
	car.speed = v * cos(by) - side * sin(by)
	side = side * cos(by) + v * sin(by)
	angle = atan2(side, maxf(car.speed, 0.1))
	far = maxf(far, absf(angle))
	secs += delta
	var powered := not hand and gas > 0.6 and light > 0.5 and absf(angle) > 0.12
	# The wheels push sideways until it goes where it points again.
	var before := Vector2(car.speed, side).length()
	side = move_toward(side, 0.0, G * grip * (0.55 if hand else (0.70 if powered else 1.05)) * delta)
	if powered:
		car.speed += (before - Vector2(car.speed, side).length()) * 0.6
	var most := 0.05 + 0.90 * light
	side = clampf(side, -absf(car.speed) * tan(most), absf(car.speed) * tan(most))
	if hand:
		car.speed = move_toward(car.speed, 0.0, lerpf(4.5, 3.2, light) * grip * delta)
	# What swings it: the back coming round, and against that the tires, which turn it to where it is going.
	var kick := 1.15 * light
	var want := -angle * (1.0 if hand else (1.6 if powered else 2.6))
	want += turn * kick * (1.0 if hand else (0.6 if powered else 0.35))
	if signf(want) == signf(-angle) or absf(angle) < most * 0.85:
		turns = move_toward(turns, want, (4.0 + 3.0 * light) * delta)
	else:
		turns = move_toward(turns, 0.0, 9.0 * delta)
	# With locked wheels behind, a heavy one hardly follows its front ones.
	var more := turns - (yaw * 0.45 * (1.0 - light) if hand else 0.0)
	_trail(delta)
	if car.speed < 1.0 or not hand and absf(side) < 0.35 and absf(turns) < 0.2:
		stop()
	return more * delta


func _begin() -> void:
	on = true
	light = car.lightness()
	secs = 0.0
	far = 0.0
	_line = [[], []]


## On a slippery street, all of the pedal and all of the wheel for a while at speed.
func _lets_go(delta: float, gas: float, turn: float) -> bool:
	if car.speed < PROVOKED or gas < 0.95 or absf(turn) < 0.95 or car.lightness() < 0.5 or not GameState.sliding or car.tread * car.foot.hold * (1.0 - 0.3 * Truck.wet) > 0.8:
		_hard = 0.0
		return false
	_hard += delta
	if _hard < 0.7:
		return false
	_hard = 0.0
	_begin()
	turns = turn * 0.5
	return true


## It holds the road again, or has run into something.
func stop() -> void:
	if not on:
		return
	on = false
	side = 0.0
	turns = 0.0
	angle = 0.0
	if _squeal:
		_squeal.stop()
	if secs > 0.8 and far > 0.06 + 0.2 * light:
		GameState.deed.emit("slide", null, secs)


# ---------------------------------------------------------------- what is heard and seen of it

func _trail(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = 0.1
	var hard := absf(side) > 1.2 or hand and car.speed > 3.0
	if not hard or car.tread < 0.7 or car.foot.on:
		_line = [[], []]
		return
	if _squeal == null:
		_squeal = AudioStreamPlayer3D.new()
		_squeal.stream = Sounds.small("skid")
		_squeal.unit_size = 5.0
		_squeal.max_distance = 60.0
		_squeal.pitch_scale = 0.8
		car.add_child(_squeal)
	_squeal.volume_db = lerpf(-22.0, -13.0, clampf(absf(side) / 6.0, 0.0, 1.0)) - 6.0 * Truck.wet
	if not _squeal.playing:
		_squeal.play()
	if DisplayServer.get_name() == "headless" and not GameState.args.has("marks"):
		return
	var back := car.global_basis.z * car.half_long() * 0.55
	for i in 2:
		var p := car.global_position + back + car.global_basis.x * (0.75 if i else -0.75)
		p.y = car._g(p, p.y + 1.0) + 0.018
		_line[i].append(p)
	if _line[0].size() < 2:
		return
	if _line[0].size() == 2:
		_strips.append(_strip())
		if _strips.size() > KEPT:
			_strips.pop_front().queue_free()
	elif _line[0].size() > SEGMENTS:
		_line = [[], []]
		return
	_draw(_strips[-1])


func _strip() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	car.get_parent().add_child(mi)
	mi.global_transform = Transform3D(Basis.IDENTITY, _line[0][0])
	mi.mesh = ArrayMesh.new()
	car.get_tree().create_timer(STAY, false).timeout.connect(func() -> void:
		if is_instance_valid(mi):
			_strips.erase(mi)
			mi.queue_free())
	return mi


func _draw(mi: MeshInstance3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line: Array in _line:
		for i in range(1, line.size()):
			var f: Vector3 = (line[i] - line[i - 1]).normalized()
			var s := Vector3(-f.z, 0, f.x) * 0.10
			for v: Vector3 in [line[i - 1] - s, line[i - 1] + s, line[i] + s, line[i - 1] - s, line[i] + s, line[i] - s]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v - mi.global_position)
	st.set_material(_rubber())
	mi.mesh = st.commit()


static var _black: StandardMaterial3D

static func _rubber() -> StandardMaterial3D:
	if _black == null:
		_black = StandardMaterial3D.new()
		_black.albedo_color = Color(0.012, 0.012, 0.013, 0.5)
		_black.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_black.cull_mode = BaseMaterial3D.CULL_DISABLED
		_black.roughness = 0.9
	return _black
