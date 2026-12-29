class_name Rig
extends Node3D
## A machine of the paving train. Somebody sits on it and drives it along the strip, slowly, and what it carries
## works on the street under it while it is switched on.

const SPEC := {
	# name, top speed working, top speed travelling, length, width of the work, where the tool is, the seat, what F does
	"mill": ["Milling machine", 1.0, 2.2, 7.4, 3.4, 0.3, Vector3(0.7, 1.55, 0.6), ["Lower the drum", "Raise the drum"]],
	"broom": ["Sweeper", 2.4, 3.6, 4.4, 3.5, -2.2, Vector3(0, 0.25, 0.3), ["Start the broom", "Stop the broom"]],
	"tack": ["Tack truck", 2.6, 4.0, 7.0, 3.5, 3.4, Vector3(-0.5, 0.47, -0.93), ["Open the spray bar", "Close the spray bar"]],
	"paver": ["Paver", 1.0, 1.8, 6.4, 3.4, 2.7, Vector3(1.10, 1.45, 0.9), ["Set the screed down and start the augers", "Stop the augers"]],
	"roller": ["Roller", 3.0, 3.0, 4.6, 1.75, -1.7, Vector3(0, 0.95, 0.35), ["Turn the drum water on", "Turn the drum water off"]],
}

var kind := ""
var lay: Lay
var trade: Node
var s := -8.0
var x := 0.0
var v := 0.0
var on := false                      # the drum, the broom, the bar, the augers or the water
var ridden := false
var screed := 60.0                   # degrees: a cold screed drags the mat
var burner := false
var mix := 0.0                       # tons in the hopper
var mix_heat := 0.0
var _tool := 0.0
var _drums: Array[Node3D] = []
var _brush: Node3D = null             # turns while it works, not as it rolls
var _heap: MeshInstance3D = null      # what is in the hopper
var _round := 0.62                   # how large they are
var _screen := Label3D.new()
var _said := ""
var _pace := 0.0
var _noise := AudioStreamPlayer3D.new()
var _dust := GPUParticles3D.new()
var usable: Usable


func setup(k: String, l: Lay, t: Node, at: float, off := 0.0) -> void:
	kind = k
	lay = l
	trade = t
	s = at
	x = off
	var mi := MeshInstance3D.new()
	mi.mesh = RigModels.mesh(k)
	mi.set_instance_shader_parameter("dirt", 0.4)
	add_child(mi)
	for q: Array in RigModels.rolls(k):
		var d := MeshInstance3D.new()
		d.mesh = q[0]
		d.position = q[1]
		d.set_instance_shader_parameter("dirt", 0.4)
		add_child(d)
		if q[2]:
			_brush = d
		else:
			_drums.append(d)
	if k == "broom":
		_round = 0.44
	if k == "paver":
		_heap = MeshInstance3D.new()
		_heap.mesh = RigModels.mesh("heap")
		_heap.position = Vector3(0, 0.70, -2.06)
		_heap.visible = false
		add_child(_heap)
	_station()
	_noise.stream = Motor.turning("m_truck")
	_noise.pitch_scale = {"mill": 0.75, "broom": 1.0, "tack": 0.85, "paver": 0.8, "roller": 0.92}[k]
	_noise.unit_size = 7.0
	_noise.max_distance = 90.0
	_noise.position.y = 1.4
	add_child(_noise)
	_dust.amount = 40
	_dust.lifetime = 1.6
	_dust.emitting = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1.5, 0.05, 0.2)
	m.direction = Vector3.UP
	m.spread = 40.0
	m.initial_velocity_min = 0.3
	m.initial_velocity_max = 0.9
	m.gravity = Vector3(0, 0.25, 0)
	m.scale_min = 0.7
	m.scale_max = 1.6
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	m.color = {"mill": Color(0.62, 0.57, 0.5, 0.28), "broom": Color(0.66, 0.6, 0.52, 0.35), "tack": Color(0.05, 0.04, 0.03, 0.3), "paver": Color(0.8, 0.82, 0.85, 0.14), "roller": Color(0.85, 0.88, 0.92, 0.12)}[k]
	_dust.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var qm := StandardMaterial3D.new()
	qm.albedo_texture = Crashes.soft()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.billboard_keep_scale = true
	qm.vertex_color_use_as_albedo = true
	quad.material = qm
	_dust.draw_pass_1 = quad
	_dust.position = Vector3(0, 0.15, spec(5))
	add_child(_dust)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.1, 1.7, float(spec(3)) - 0.6)
	cs.shape = b
	cs.position.y = 1.0
	body.add_child(cs)
	add_child(body)
	_place()
	_tool = s


## Where its driver sits: a desk and a seat, or the cab of a truck.
func _station() -> void:
	var at := MeshInstance3D.new()
	at.mesh = RigModels.mesh("at_" + kind)
	at.set_instance_shader_parameter("dirt", 0.3)
	add_child(at)
	_screen.font = UI.mono_font()
	_screen.font_size = 40
	_screen.pixel_size = 0.00060
	_screen.outline_size = 0
	_screen.modulate = Color(0.55, 0.92, 1.0)
	_screen.visibility_range_end = 4.0
	_screen.set_meta("unseen", true)     # by other players: it is for whoever drives
	if kind != "tack":
		add_child(_screen)
		_screen.transform = RigStation.screen(kind)
		return
	var on_ := cab(self)
	on_.position = RigStation.TACK
	_round = TrashModels.TYRE
	_drums = wheels(self, [-2.45, 1.90])
	on_.add_child(_screen)
	_screen.pixel_size = 0.00092
	_screen.transform = TrashModels.readout(RoadModels.P).translated_local(Vector3(0, 0, 0.020))


## The cab of the city's trucks, put on something.
static func cab(on_: Node3D) -> Node3D:
	var c := Node3D.new()
	on_.add_child(c)
	var pl := TrashModels.places(RoadModels.P)
	var rim := Node3D.new()
	rim.position = pl.rim
	rim.rotation.x = -0.75
	c.add_child(rim)
	var parts: Array = [[c, RoadModels.cab()[0], 0.4], [c, RoadModels.cab()[1], -1.0], [c, RoadModels.cab()[2], 0.12], [rim, TrashModels.steering(), 0.1]]
	for i in parts.size():
		var mi := MeshInstance3D.new()
		mi.mesh = parts[i][1]
		if parts[i][2] >= 0.0:
			mi.set_instance_shader_parameter("dirt", parts[i][2])
		if i > 0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 2:
			mi.set_instance_shader_parameter("indoors", 1.0)
		(parts[i][0] as Node3D).add_child(mi)
	RoadModels.light_up(c, {})
	return c


## And their wheels: the first axle steers, the rest have two each side.
static func wheels(under: Node3D, zs: Array) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for z: float in zs:
		for e: float in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(e * 1.005, TrashModels.TYRE, z)
			under.add_child(w)
			var mi := MeshInstance3D.new()
			mi.mesh = TrashModels.wheel(z > 0.0)
			mi.rotation.y = PI if e < 0.0 else 0.0
			mi.set_instance_shader_parameter("dirt", 0.6)
			w.add_child(mi)
			out.append(w)
	return out


func spec(i: int) -> Variant:
	return SPEC[kind][i]


## Where the tool is along the strip: behind the middle of the machine for most.
func tool_at() -> float:
	return s - float(spec(5))


func _place() -> void:
	var p := lay.spot(s, x)
	var h := lay.heading(s)
	var a := lay.spot(s - 1.6, x)
	var b := lay.spot(s + 1.6, x)
	h = (b - a).normalized()
	var up := Vector3.UP
	global_transform = Transform3D(Basis.looking_at(h, up), p + Vector3(0, 0.02, 0))


func seat() -> Vector3:
	return to_global(spec(6))


func switch() -> void:
	on = not on
	_tool = tool_at()


## Driven by what is held: `go` is -1 to 1, `turn` the same.
func drive(delta: float, go: float, turn: float, quick: bool) -> void:
	var top: float = spec(1) if on and kind != "roller" else spec(2)
	if kind == "paver" and on and quick:
		top *= 1.7
	if kind == "paver" and on:
		go = maxf(go, 0.0)
		if mix <= 0.0:
			go = 0.0
	v = move_toward(v, go * top, delta * (1.6 if kind == "roller" else 1.1))
	x = clampf(x + turn * delta * 0.5 * clampf(absf(v), 0.0, 1.0), -0.9, 0.9)
	s = clampf(s + v * delta, -11.0, Lay.LONG + 9.0)


func _process(delta: float) -> void:
	if not ridden:
		v = move_toward(v, 0.0, delta * 2.0)
	if burner:
		screed = move_toward(screed, 290.0, delta * 22.0)
	_place()
	for d in _drums:
		d.rotate_x(-v * delta / _round)
	if _brush and on:
		_brush.rotate_x(delta * 9.0)
	if _heap:
		var full := 0.15 + 0.85 * clampf(mix / 15.0, 0.0, 1.0)
		if _heap.visible != (mix > 0.0):
			_heap.visible = mix > 0.0
		if absf(_heap.scale.y - full) > 0.01:
			_heap.scale.y = move_toward(_heap.scale.y, full, delta * 0.2)
	if ridden:
		# Read four times a second, like a real one.
		_pace -= delta
		if _pace <= 0.0:
			_pace = 0.25
			var says := RigStation.words(self)
			if says != _said:
				_said = says
				_screen.text = says
	if ridden != _noise.playing:
		if ridden:
			_noise.play()
		else:
			_noise.stop()
	_noise.volume_db = -6.0 + 5.0 * absf(v) / float(spec(2)) + (4.0 if on and kind == "mill" else 0.0)
	var now := tool_at()
	_dust.emitting = on and absf(v) > 0.05 and now > -1.0 and now < Lay.LONG + 1.0 or kind == "paver" and mix > 0.0 and on
	if not on and kind != "roller":
		_tool = now
		return
	var w: float = spec(4)
	match kind:
		"mill": lay.over(_tool, now, x, w, lay.mill)
		"broom": lay.over(_tool, now, x, w, lay.sweep)
		"tack": lay.over(_tool, now, x, w, lay.spray)
		"paver":
			if now > _tool and mix > 0.0:
				mix = maxf(0.0, mix - (clampf(now, 0.0, Lay.LONG) - clampf(_tool, 0.0, Lay.LONG)) * 0.36)
				var rough := clampf((v - 1.15) * 1.6, 0.0, 1.0) + clampf((240.0 - screed) / 120.0, 0.0, 1.0)
				lay.over(_tool, now, x, w, func(c: int) -> void:
					if lay.laid[c] < 0.5:
						lay.pave(c, mix_heat - 8.0, minf(rough, 1.0)))
			else:
				now = maxf(now, _tool)
		"roller": lay.over(_tool, now, x, w, func(c: int) -> void: lay.press(c, on))
	_tool = now
