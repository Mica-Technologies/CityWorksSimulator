class_name TrashBaler
extends Node3D
## The baler by the wall of the transfer station: a chute, a box with a window in it, and a ram that presses loose
## cardboard into a bale, pushes it out on the table and starts again. Its foot is at the origin, the bales come out
## toward -Z and the window looks toward -X. It runs by itself, and stands still while nobody is near.

const NEAR := 38.0
const TURN := 16.0                   # seconds for one bale
const HALF := Vector3(0.52, 0.46, 0.62)

var t := 0.0
var _ram := Node3D.new()
var _loose := MeshInstance3D.new()
var _bales: Array[MeshInstance3D] = []
var _hum := AudioStreamPlayer3D.new()
var _thud := AudioStreamPlayer3D.new()
var _look := 0.0
var _near := false
var _said := false


func _ready() -> void:
	var s := Solid.new()
	const G := "#2f5d46:0.45:0:0.6"
	# The bed, the box round the chamber with its window, the chute over it and the oil tank behind.
	s.span(Vector3(-0.70, 0.0, -4.6), Vector3(0.70, 0.55, 3.2), "frame", 0.02)
	s.span(Vector3(0.58, 0.55, -1.5), Vector3(0.70, 1.75, 3.2), G, 0.02)
	s.span(Vector3(-0.70, 0.55, 1.5), Vector3(-0.58, 1.75, 3.2), G, 0.02)
	s.span(Vector3(-0.70, 0.55, -1.5), Vector3(-0.58, 0.72, 1.5), G, 0.01)
	s.span(Vector3(-0.70, 1.55, -1.5), Vector3(-0.58, 1.75, 1.5), G, 0.01)
	for z: float in [-1.45, 0.0, 1.45]:
		s.span(Vector3(-0.72, 0.60, z - 0.06), Vector3(-0.57, 1.72, z + 0.06), "yellow", 0.01)
	s.span(Vector3(-0.70, 1.70, -1.5), Vector3(0.70, 1.80, 0.1), G, 0.02)
	s.span(Vector3(-0.70, 1.70, 1.5), Vector3(0.70, 1.80, 3.2), G, 0.02)
	for q: Array in [[Vector3(-0.72, 1.75, 0.1), Vector3(-0.66, 3.3, 1.5)], [Vector3(0.66, 1.75, 0.1), Vector3(0.72, 3.3, 1.5)], [Vector3(-0.72, 1.75, 0.06), Vector3(0.72, 3.3, 0.12)], [Vector3(-0.72, 1.75, 1.48), Vector3(0.72, 3.3, 1.54)]]:
		s.span(q[0], q[1], G, 0.01)
	s.span(Vector3(-0.60, 0.55, 3.2), Vector3(0.60, 1.60, 4.0), "trim", 0.04)
	s.box(Vector3(-0.76, 1.30, 2.3), Vector3(0.05, 0.22, 0.16), "yellow", 0.02)
	s.turned(Vector3(-0.81, 1.38, 2.3), Vector3.LEFT, [Vector2(0.05, 0.0), Vector2(0.05, 0.03), Vector2(0.0, 0.035)], "red", 16)
	for z in 8:
		s.rod(Vector3(-0.62, 0.56, -1.9 - 0.34 * z), Vector3(0.62, 0.56, -1.9 - 0.34 * z), 0.05, "steel", 10)
	s.node(self, 0.5)
	var g := Solid.new()
	g.span(Vector3(-0.645, 0.72, -1.4), Vector3(-0.635, 1.55, 1.4), "white", 0.0)
	g.node(self, 0.2, Solid.glass()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := Solid.new()
	r.span(Vector3(-0.55, 0.60, 0.0), Vector3(0.55, 1.66, 0.12), "worn", 0.01)
	r.span(Vector3(-0.40, 0.70, 0.12), Vector3(0.40, 1.50, 0.22), "yellow", 0.02)
	r.rod(Vector3(0, 1.1, 0.2), Vector3(0, 1.1, 2.3), 0.09, "rod", 16)
	r.node(_ram, 0.3)
	add_child(_ram)
	TrashBreak.pressed("bale", HALF, 0, 60, 51, true)
	TrashBreak.pressed("loose", Vector3(0.52, 0.48, 0.70), 0, 80, 52, true)
	add_child(_loose)
	_hum.stream = TrashSounds.strain()
	_hum.unit_size = 3.0
	_hum.max_distance = 40.0
	_hum.volume_db = -14.0
	_thud.stream = TrashSounds.thud()
	_thud.unit_size = 4.0
	_thud.max_distance = 50.0
	add_child(_hum)
	add_child(_thud)
	set_meta("unseen", true)


func _exit_tree() -> void:
	TrashBreak.settle()


func _fill() -> void:
	_loose.mesh = TrashBreak.pressed("loose", Vector3(0.52, 0.48, 0.70), 0, 80, 52)
	var wire := Solid.new()
	for z: float in [-0.4, -0.13, 0.13, 0.4]:
		var h := HALF * 1.03
		wire.tube([Vector3(-h.x, 0.0, z), Vector3(-h.x, h.y * 2.0, z), Vector3(h.x, h.y * 2.0, z), Vector3(h.x, 0.0, z), Vector3(-h.x, 0.0, z)], 0.006, "steel", 5, false)
	var wm := wire.mesh()
	for i in 3:
		var b := MeshInstance3D.new()
		b.mesh = TrashBreak.pressed("bale", HALF, 0, 60, 51)
		if i % 2:
			b.rotation.y = PI
		var w := MeshInstance3D.new()
		w.mesh = wm
		b.add_child(w)
		b.visibility_range_end = 70.0
		add_child(b)
		_bales.append(b)
	_show()


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		var cam := get_viewport().get_camera_3d()
		_near = cam != null and cam.global_position.distance_squared_to(global_position) < NEAR * NEAR
		if _near and _bales.is_empty():
			if not TrashBreak.pressed_yet("bale") or not TrashBreak.pressed_yet("loose"):
				return
			_fill()
	if not _near or _bales.is_empty():
		if _hum.playing:
			_hum.stop()
		return
	t += delta
	if t >= TURN:
		t -= TURN
		_said = false
		# The one that has gone off the end comes round as the next.
		_bales.push_front(_bales.pop_back())
	_show()


## One turn: it falls in, the ram presses it, and the bale goes out with the others before it.
func _show() -> void:
	var press := smoothstep(3.0, 8.5, t)
	var away := smoothstep(9.0, 12.0, t)
	var back := smoothstep(12.3, 15.0, t)
	var fall := smoothstep(0.0, 1.2, t)
	var face := lerpf(lerpf(1.55, 0.02, press), -1.25, away)
	_ram.position.z = lerpf(face, 1.55, back)
	_loose.visible = t < 8.5
	var deep := clampf((face + 1.35) / 1.40, 0.60, 1.0)
	_loose.position = Vector3(0, 0.60 + 2.0 * (1.0 - fall * fall), face - 0.70 * deep if t > 5.0 else maxf(-0.6, face - 0.95))
	_loose.scale = Vector3(1.0, lerpf(1.12, 0.96, press), deep)
	for i in 3:
		var b := _bales[i]
		var z := -1.35 - 1.28 * i
		var gone := t < 8.5 and i == 0
		b.visible = not gone and not (i == 2 and t > 11.0)
		var from := -0.62 if i == 0 else -1.35 - 1.28 * (i - 1)
		b.position = Vector3(0, 0.60, lerpf(from, z - 0.52, away))
	var works := t > 2.8 and t < 12.0
	if works and not _hum.playing:
		_hum.play()
	elif not works and _hum.playing:
		_hum.stop()
	_hum.pitch_scale = 0.6 + 0.4 * press
	if t > 8.4 and not _said:
		_said = true
		_thud.play()
