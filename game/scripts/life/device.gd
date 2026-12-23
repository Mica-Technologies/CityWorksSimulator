class_name Device
extends StaticBody3D
## One fire alarm device mounted in the world: its model, its strobe, its sounder, and what it
## does when the player uses it.
##
## The node's -Z axis points out of the wall (the way the device faces); its origin is on the
## mounting surface.

const STROBE_WHITE := Color(0.86, 0.92, 1.0)
const LENS_GROW := 0.004
## How big the model is, for the strobe's distances.
var _k := 1.0
## Render layer of exit sign faces, which their own glow light leaves out.
const SIGN_LAYER := 1 << 10

## Goes up whenever a device comes or goes anywhere, so lists of them know when they are out of date.
static var changes := 0

var device_id := ""
var sound_index := 0
var latched := false:            # initiating device in alarm (pulled, smoke detected)
	set(v):
		latched = v
		_show_state()
var system: FireSystem
var data := {}

var _mesh: MeshInstance3D
var _lens: MeshInstance3D
var _lens_mat: StandardMaterial3D
var _light: OmniLight3D
## Emergency lights: lamps on (the building's power is off and the battery still holds).
var emergency_lit := false
var _elight: OmniLight3D
var _glow_light: OmniLight3D
## The building's emergency lights and exit signs as one system, once it runs them: this device does as it says.
var egress: Egress
## Home alarms and emergency lights: the battery is worn out, and a TEST has shown it.
var battery_low := false:
	set(v):
		battery_low = v
		set_process(true)
var battery_failed_test := false
var _chirp_timer := 0.0
var _test_timer := 0.0:
	set(v):
		_test_timer = v
		set_process(true)
const CHIRP_EVERY := 40.0
var _audio: AudioStreamPlayer3D
var _panel_audio: AudioStreamPlayer3D
var _strobe_color := STROBE_WHITE
var _slow := false
var _smoke_timer := 0.0:
	set(v):
		_smoke_timer = v
		set_process(true)
var _residential_timer := 0.0:
	set(v):
		_residential_timer = v
		set_process(true)
var _flash_was := false
## A remodelled device's status LED: green blink every 5 s in standby, red while in alarm.
var _led: MeshInstance3D
var _led_mat: StandardMaterial3D
var _led_phase := 0.0
## A remodelled pull station or sprinkler shows its state (pulled, fused) in its model.
var _states := false
var _look := ""
var _mount_offset := Vector3.ZERO
## The zone (usually the room) the panel reports this device in.
var zone := ""
## Valves: open is normal; closed is a supervisory condition.
var valve_open := true:
	set(v):
		valve_open = v
		_show_state()
## Riser: the inspector's test valve is open and water flows; the waterflow switch trips after
## its retard delay.
var test_valve_open := false
var _flow_timer := 0.0:
	set(v):
		_flow_timer = v
		set_process(true)
const WATERFLOW_RETARD := 10.0
## Strobe candela setting (the light's brightness and reach scale with it).
var candela := 75
const CANDELA_CHOICES := [15, 30, 75, 110, 135, 185]
## Smoke detectors with alarm verification: smoke seen once, confirming before the alarm.
var _verifying := false
const ALARM_VERIFY_SECONDS := 6.0
## A technician's test smoke is in the chamber: it stays there long enough to be confirmed.
var _test_smoke := false
## The name plate under the device, if it has one: {text, at, normal} (where it was mounted).
var plate := {}
## Detectors: the fire's smoke or heat is on the sensor right now (a panel reset cannot clear
## it until it goes). Sprinklers: the link has fused, and water is flowing from the head.
var in_smoke := false
var fused := false:
	set(v):
		if v != fused:
			fused = v
			_show_state()
var flowing := false
## Riser: water is flowing to fused sprinkler heads.
var sprinkler_flow := false
## Fire department connection: a supply line pumping into the system, whose (the fire
## department's or the player's), and whether its caps are on.
var fdc_connected := false
var fdc_by_player := false
var fdc_caps_on := true
## An extinguisher mount (a wall bracket or a cabinet): whether its extinguisher is there, how
## much charge it has and whether the pin and tamper seal are still in.
var ext_present := true
var ext_charge := 1.0
var ext_pin_in := true
## A hose cabinet or standpipe hose valve: its hose line, once taken out.
var hose_line: Node
var _fire_sounding := false


## Exit signs are always lit (their faces glow by themselves, see Remodel) and cast a faint
## coloured light on the wall and ceiling around them.
func _build_exit_glow(aabb: AABB) -> void:
	# A photoluminescent sign has no lamp: its plate only glows faintly, lighting nothing.
	if device_id.contains("photoluminescent"):
		return
	var green := device_id.contains("green")
	# The sign's own glow colours the wall and ceiling around it, not its face: lit from 15 cm
	# away, a white face would turn pink.
	_mesh.layers = SIGN_LAYER
	var light := OmniLight3D.new()
	light.light_cull_mask = 0xFFFFF & ~SIGN_LAYER
	light.light_color = Color(0.2, 1.0, 0.35) if green else Color(1.0, 0.10, 0.05)
	light.light_energy = 0.08
	light.omni_range = 1.8
	light.light_volumetric_fog_energy = 0.0
	light.shadow_enabled = false
	light.position = aabb.get_center() + Vector3(0, 0, -0.15)
	add_child(light)
	_glow_light = light


## An emergency light, or an exit sign with emergency heads built in (a combo unit).
func is_emergency_light() -> bool:
	return kind() == "elight" or Remodel.has_lamp_heads(device_id)


## Things that run on their own battery: home alarms and emergency lights.
func has_battery() -> bool:
	return kind() == "residential" or is_emergency_light()


## A battery near the end of its life (or a fresh one). A home alarm chirps until it is replaced;
## an emergency light looks fine until its TEST button is pressed or the power goes.
func set_battery_low(on: bool) -> void:
	if not has_battery():
		return
	battery_low = on
	battery_failed_test = false
	if egress:
		egress.worn(self, on)
	_chirp_timer = 2.0


## The TEST button: the lamps come on for a few seconds, or die at once on a worn-out battery.
func test_emergency() -> void:
	if egress:
		egress.press(self)
		return
	if emergency_lit:
		return
	set_emergency(true)
	_test_timer = 0.5 if battery_low else 3.0


## Emergency lights come on when the building's power goes off, until their battery runs down.
func set_emergency(on: bool) -> void:
	if egress or not is_emergency_light():
		return
	_test_timer = 0.0   # the building's power takes over from a button test
	if emergency_lit == on:
		return
	emergency_lit = on
	var m := Catalogue.mesh(device_id, "powered=false" if on else "")   # the same with its heads lit
	if m:
		_mesh.mesh = m
	if _elight == null:
		_elight = OmniLight3D.new()
		_elight.light_color = Color(0.95, 0.97, 1.0)
		_elight.light_energy = 1.1
		_elight.omni_range = 9.0
		_elight.omni_attenuation = 1.1
		_elight.shadow_enabled = true
		_elight.light_volumetric_fog_energy = 0.5
		_elight.light_cull_mask = 0xFFFFF & ~SIGN_LAYER   # a combo sign's heads light the room, not its own face
		_elight.position = _mount_offset + Vector3(0, -0.25, -0.35)
		add_child(_elight)
	_elight.visible = on


func setup(id: String, fire_system: FireSystem, sound := 0) -> Device:
	device_id = id
	system = fire_system
	sound_index = sound
	data = Catalogue.get_device(id)
	name = id
	return self


func _ready() -> void:
	add_to_group("devices")
	changes += 1
	_build()
	if not is_system_device():
		system = null
	if system:
		system.register(self)


func _enter_tree() -> void:
	changes += 1


func _exit_tree() -> void:
	changes += 1
	if system:
		system.unregister(self)


func kind() -> String:
	return data.get("kind", "")


func zone_label() -> String:
	return zone if zone != "" else "UNZONED"


func is_system_device() -> bool:
	return Catalogue.is_system_kind(kind())


func has_strobe() -> bool:
	return _lens != null


## Moves this device onto another system's circuits (the linker tool), or off every circuit
## (null): an unlinked device does nothing.
func link_to(new_system: FireSystem) -> void:
	if new_system == system or not is_system_device():
		return
	if system:
		system.unregister(self)
	system = new_system
	if system == null:
		_go_quiet()
		return
	system.register(self)
	# Carry the device's own condition onto its new panel.
	if kind() == "valve" and not valve_open:
		system.add_supervisory("valve:%d" % get_instance_id(), "VALVE CLOSED  %s  %s" % [zone_label(), label()])
	if latched:
		system.initiate(self, alarm_text())
	apply_system_state()


## Stops every sound and light: the device has no panel driving it.
func _go_quiet() -> void:
	if _audio and kind() != "residential":
		_audio.stop()
		_audio.set_meta("sound", "")
	if _panel_audio:
		_panel_audio.stop()
		_panel_audio.remove_meta("loop")
		_panel_audio.remove_meta("which")
	if _lens:
		_flash_was = false
		_lens.visible = false
		_light.visible = false


func set_candela(cd: int) -> void:
	candela = cd
	if _light:
		_light.omni_range = 9.0 * sqrt(cd / 75.0)


## What the panel shows when this device goes into alarm.
func alarm_text() -> String:
	var what := "DETECTOR"
	match kind():
		"pull":
			what = "PULL STATION"
		"riser":
			what = "WATERFLOW"
	return "%s  %s  %s" % [what, zone_label(), label()]


## This device as saved in a layout: the map's own device format, so loading a layout goes
## through the same placement as the map itself.
func to_dict() -> Dictionary:
	var p := global_position
	var n := -global_transform.basis.z
	var d := {"id": device_id, "at": [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)],
		"normal": [snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001)], "zone": zone}
	if sound_index != 0:
		d.sound = sound_index
	if system:
		d.system = system.system_id
	elif is_system_device():
		d.unlinked = true
	if candela != 75:
		d.candela = candela
	if battery_low:
		d.battery_low = true
	if not plate.is_empty():
		d.label = plate.text
		d.label_at = plate.at
		d.label_normal = plate.normal
	return d


## Taken down in build mode: the panel it was wired to sees the open circuit.
func remove_from_world() -> void:
	changes += 1
	if system:
		system.report_removed(self)
	if hose_line and is_instance_valid(hose_line):
		hose_line.roll_up(true)
		hose_line.queue_free()
	queue_free()


func label() -> String:
	return data.get("name", device_id)


func _build() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Catalogue.mesh(device_id)
	add_child(_mesh)
	# Turn models that hang from above or stand on the floor so the side that meets the surface
	# is at +Z, then put that side on the surface (z = 0).
	_mesh.transform = Catalogue.mount_transform(device_id)
	MapBuilder.fade_far(_mesh)
	_mount_offset = _mesh.position
	var aabb := AABB(Vector3(-0.1, -0.1, -0.1), Vector3(0.2, 0.2, 0.1))
	if _mesh.mesh:
		aabb = _mesh.transform * _mesh.mesh.get_aabb()
	if kind() == "exitsign":
		_build_exit_glow(aabb)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = aabb.size.max(Vector3(0.06, 0.06, 0.04))
	col.shape = shape
	col.position = aabb.get_center()
	add_child(col)

	if data.has("lens"):
		_build_strobe()
	if Remodel.led(device_id) != null:
		_build_led(Remodel.led(device_id) * Catalogue.boost(device_id))
	_states = Remodel.has(device_id) and kind() in Remodel.STATES
	_show_state()
	if Gear.SCREENS.has(device_id):
		_build_screen()
	if kind() in ["horn", "hornstrobe", "speaker", "speakerstrobe", "residential"]:
		_audio = AudioStreamPlayer3D.new()
		_audio.bus = "Alarms"
		_audio.unit_size = 6.0
		_audio.max_db = 6.0
		_audio.attenuation_filter_cutoff_hz = 9000.0
		_audio.attenuation_filter_db = -12.0
		_audio.position = aabb.get_center()
		add_child(_audio)
	if kind() in ["panel", "keypad", "annunciator"]:
		_panel_audio = AudioStreamPlayer3D.new()
		_panel_audio.bus = "Alarms"
		_panel_audio.unit_size = 2.5
		add_child(_panel_audio)


## A panel's screen: four lines of twenty, lit from behind, off when the panel is dead.
var _screen: Label3D
var _screen_t := 0.0
var _lamps_lit: Array[MeshInstance3D] = []


func _build_screen() -> void:
	var s: Array = Gear.SCREENS[device_id]
	_screen = Label3D.new()
	_screen.font = UI.mono_font()
	_screen.font_size = 48
	_screen.pixel_size = s[1] / 20.0 / (UI.mono_font().get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x)
	_screen.line_spacing = s[2] / _screen.pixel_size - UI.mono_font().get_height(48)
	_screen.modulate = Color(0.55, 1.0, 0.62)
	_screen.outline_size = 0
	_screen.shaded = false
	_screen.double_sided = false
	_screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_screen.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_screen.width = s[1] / _screen.pixel_size
	_screen.visibility_range_end = 9.0
	_screen.rotation.y = PI
	_screen.position = s[0] + Vector3(0, 0, -0.0004) + _mount_offset
	add_child(_screen)
	# The status lamps beside their names: power, alarm, supervisory, trouble, silenced.
	var big := device_id == "panel_vx"
	for i in 5 if big else 4:
		var m := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = 0.0022 if big else 0.0016
		b.height = b.radius * 2.0
		b.radial_segments = 10
		b.rings = 5
		m.mesh = b
		var g := StandardMaterial3D.new()
		var c: Color = [Color(0.2, 1.0, 0.3), Color(1.0, 0.08, 0.05), Color(1.0, 0.65, 0.05), Color(1.0, 0.65, 0.05), Color(1.0, 0.65, 0.05)][i]
		g.albedo_color = c * 0.18
		g.emission = c
		g.emission_energy_multiplier = 5.0
		m.material_override = g
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = (Vector3(0.108, 0.056 - i * 0.0105, -0.1027) if big else Vector3(-0.066, 0.050 - i * 0.011, -0.0361)) + _mount_offset
		add_child(m)
		_lamps_lit.append(m)


func _read_out() -> void:
	var on := system != null
	_screen.visible = on
	var beat := fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.5 or LifeState.reduce_flashing
	var lit := [on and system.ac_power, on and system.in_alarm and (beat or system.acknowledged), on and not system.supervisories.is_empty(), on and not system.troubles.is_empty(), on and system.in_alarm and system.silenced]
	for i in _lamps_lit.size():
		(_lamps_lit[i].material_override as StandardMaterial3D).emission_enabled = lit[i]
	if on:
		_screen.text = "\n".join(system.screen_lines())


## How the player hears this sounder: 0 clear, 1 from the next room through an open doorway,
## 2 through closed doors or walls (quieter, and the highs drop away).
func set_heard_through(level: int) -> void:
	if _audio == null:
		return
	_audio.volume_db = [0.0, -3.0, -9.0][level]
	_audio.attenuation_filter_cutoff_hz = [9000.0, 4000.0, 900.0][level]
	_audio.attenuation_filter_db = [-12.0, -18.0, -24.0][level]


func _build_strobe() -> void:
	var own: Array = Remodel.lens(device_id)
	var boost := Catalogue.boost(device_id)
	var a: Vector3 = own[0] * boost
	var b: Vector3 = own[1] * boost
	_k = Remodel.K * boost
	var lo := a.min(b) - Vector3.ONE * LENS_GROW * _k
	var hi := a.max(b) + Vector3.ONE * LENS_GROW * _k
	if data.has("strobeColor"):
		var c: Array = data.strobeColor
		_strobe_color = Color(c[0], c[1], c[2])
	elif data.get("redSlowToggle", false):
		_strobe_color = Color(1.0, 0.1, 0.05)
		_slow = true
	# The flash lights the lens itself: the model's own faces inside the lens box,
	# drawn again glowing (its facets and texture show), with a soft flare at the lens face.
	_lens = MeshInstance3D.new()
	_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := _lens_geometry(lo, hi)
	if glow:
		_lens.mesh = glow
		_lens.transform = _mesh.transform
	else:
		# No model faces there: a glowing block (or ball) the shape of the lens.
		_lens_mat = StandardMaterial3D.new()
		_lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lens_mat.albedo_color = _strobe_color
		_lens_mat.emission_enabled = true
		_lens_mat.emission = _strobe_color
		_lens_mat.emission_energy_multiplier = 16.0
		var shape: String = data.get("lensShape", "rectangular")
		if shape in ["circular", "round"] or kind() == "beacon":
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			_lens.mesh = sphere
			_lens.scale = hi - lo
		else:
			var box := BoxMesh.new()
			box.size = hi - lo
			_lens.mesh = box
		_lens.material_override = _lens_mat
		_lens.position = (lo + hi) / 2.0 + _mount_offset
	_lens.visible = false
	add_child(_lens)
	# The flare: a soft disc of light facing the viewer, just in front of the lens.
	var flare := MeshInstance3D.new()
	flare.name = "Flare"
	var quad := QuadMesh.new()
	# A long, narrow lens (the C-49's) flares by its area, not its length.
	var lens_size := sqrt((hi.x - lo.x) * (hi.y - lo.y))
	quad.size = Vector2.ONE * clampf(lens_size * 2.4, 0.1 * _k, 0.4 * _k)
	flare.mesh = quad
	flare.material_override = _flare_material(_strobe_color)
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.top_level = false
	var front := Vector3((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, lo.z - 0.045 * _k)
	if glow:
		flare.position = front
	else:
		flare.position = (front - (lo + hi) / 2.0) / _lens.scale
		flare.scale = Vector3.ONE / _lens.scale
	_lens.add_child(flare)
	_light = OmniLight3D.new()
	_light.light_color = _strobe_color
	_light.omni_range = 9.0
	_light.omni_attenuation = 1.4
	_light.light_energy = 0.0
	_light.light_volumetric_fog_energy = 2.0
	_light.shadow_enabled = false
	# At the front of the lens, so the light on the wall and ceiling spreads from it.
	_light.position = Vector3((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, lo.z - 0.06 * _k) + _mount_offset
	_light.visible = false
	add_child(_light)


## The model's faces inside the lens box (grown a little), each pushed out along its normal,
## with a glowing copy of the model's material: the lens lights up in its own shape. Null if the
## model has no faces there.
static var _lens_meshes := {}


func _lens_geometry(lo: Vector3, hi: Vector3) -> ArrayMesh:
	# The same for every device of this kind: built once.
	if _lens_meshes.has(device_id):
		return _lens_meshes[device_id]
	var built := _build_lens_geometry(lo, hi)
	_lens_meshes[device_id] = built
	return built


func _build_lens_geometry(lo: Vector3, hi: Vector3) -> ArrayMesh:
	var src: ArrayMesh = _mesh.mesh
	if src == null:
		return null
	# lo and hi are in the model's own space, as its vertices are.
	# Faces that stand out in front of the housing (closer than the back of the lens box), over
	# the lens box give or take a little.
	var box := AABB(lo - Vector3(0.05, 0.05, 0.01) * _k, hi - lo + Vector3(0.1, 0.1, 0.01) * _k)
	var face_z := hi.z - 0.001 * _k
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arrays := src.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tri_count := (idx.size() if not idx.is_empty() else verts.size()) / 3
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for tri in tri_count:
			var k := [tri * 3, tri * 3 + 1, tri * 3 + 2]
			if not idx.is_empty():
				k = [idx[tri * 3], idx[tri * 3 + 1], idx[tri * 3 + 2]]
			var c: Vector3 = (verts[k[0]] + verts[k[1]] + verts[k[2]]) / 3.0
			if c.z > face_z or not (box.has_point(verts[k[0]]) and box.has_point(verts[k[1]]) and box.has_point(verts[k[2]])):
				continue
			any = true
			for i in k:
				st.set_normal(norms[i])
				if not uvs.is_empty():
					st.set_uv(uvs[i])
				st.add_vertex(verts[i] + norms[i] * 0.0015 * _k)
		if not any:
			continue
		var base := src.surface_get_material(si) as BaseMaterial3D
		var m := StandardMaterial3D.new()
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color.BLACK
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		m.emission_enabled = true
		m.emission = _strobe_color
		m.emission_energy_multiplier = 5.0
		if base and base.albedo_texture:
			m.emission_texture = base.albedo_texture
			m.uv1_scale = base.uv1_scale
		st.set_material(m)
		st.commit(out)
	return out if out.get_surface_count() > 0 else null


static var _flare_mats := {}


## A soft round flare, brightest in the middle, added over whatever is behind it.
static func _flare_material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _flare_mats.has(key):
		return _flare_mats[key]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.18, Color(1, 1, 1, 0.85))
	g.add_point(0.45, Color(1, 1, 1, 0.22))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var m := StandardMaterial3D.new()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = false
	m.albedo_texture = tex
	m.albedo_color = Color(0, 0, 0, 1)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 3.0
	m.emission_texture = tex
	_flare_mats[key] = m
	return m


func _build_led(at: Vector3) -> void:
	_led = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.0018
	sphere.height = 0.0036
	sphere.radial_segments = 8
	sphere.rings = 4
	_led.mesh = sphere
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.emission_enabled = true
	_led_mat.emission_energy_multiplier = 4.0
	_led.material_override = _led_mat
	_led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_led.transform = _mesh.transform * Transform3D(Basis.IDENTITY, at)
	_led.visible = false
	_led_phase = randf() * 5.0
	add_child(_led)


func _process_led() -> void:
	var alarm := latched
	var on := alarm or fmod(Time.get_ticks_msec() / 1000.0 + _led_phase, 5.0) < 0.1
	if on and system == null and not alarm:
		on = false   # not wired to a panel: no power, no blink
	var c := Color(1.0, 0.08, 0.05) if alarm else Color(0.2, 1.0, 0.3)
	if _led_mat.albedo_color != c:
		_led_mat.albedo_color = c
		_led_mat.emission = c
	_led.visible = on


func _process(delta: float) -> void:
	if _screen:
		_screen_t -= delta
		if _screen_t <= 0.0:
			_screen_t = 0.25
			_read_out()
	if _led:
		_process_led()
	if _lens:
		var on := system != null and system.strobe_on(self, _slow)
		# The steady glow is a soft one: no flare, the lens at a third of a flash.
		var soft := 0.65 if LifeState.reduce_flashing else 0.0
		if _lens.transparency != soft:
			_lens.transparency = soft
			var fl := _lens.get_node_or_null("Flare") as Node3D
			if fl:
				fl.visible = soft == 0.0
		if LifeState.reduce_flashing:
			# A steady glow while the strobes run; no flash and no light thrown on the room.
			on = system != null and system.strobes_active(self)
		if on != _flash_was:
			_flash_was = on
			_lens.visible = on
			var room := on and not LifeState.reduce_flashing
			_light.visible = room
			_light.light_energy = 7.0 * sqrt(candela / 75.0) if room else 0.0
		elif LifeState.reduce_flashing and _light.visible:
			_light.visible = false   # switched on mid-flash
	if battery_low and _audio:
		_chirp_timer -= delta
		if _chirp_timer <= 0.0:
			_chirp_timer = CHIRP_EVERY
			if not _audio.playing:
				_audio.stream = Sounds.chirp()
				_audio.play()
	if _test_timer > 0.0:
		_test_timer -= delta
		if _test_timer <= 0.0:
			set_emergency(false)
			battery_failed_test = battery_low
			get_tree().call_group("hud", "toast", "The lamps died at once: the battery is worn out" if battery_low
				else "Emergency light tested: the lamps hold")
	if _smoke_timer > 0.0:
		_smoke_timer -= delta
		if _smoke_timer <= 0.0:
			_detect()
	if _flow_timer > 0.0:
		_flow_timer -= delta
		if _flow_timer <= 0.0 and water_flowing() and system:
			latched = true
			system.initiate(self, alarm_text())
	if _residential_timer > 0.0:
		_residential_timer -= delta
		if _residential_timer <= 0.0 and _audio:
			_audio.stop()
	if _idle():
		set_process(false)


## Nothing here changes from frame to frame. A hospital has eleven hundred devices, and most of them only
## hang there until something happens to them.
func _idle() -> bool:
	return _screen == null and _led == null and not battery_low and not _flash_was \
			and _test_timer <= 0.0 and _smoke_timer <= 0.0 and _flow_timer <= 0.0 and _residential_timer <= 0.0 \
			and not (_lens != null and system != null and system.in_alarm)


## The model of a pulled station, a shut valve or a fused head.
func _show_state() -> void:
	if not _states:
		return
	var look := ("pulled" if latched else "") if kind() == "pull" else (("" if valve_open else "closed") if kind() == "valve" else ("fused" if fused else ""))
	if look != _look:
		_look = look
		_mesh.mesh = Catalogue.mesh(device_id, look)


## The sound this appliance plays in alarm ("" for none).
func current_sound() -> String:
	if kind() in ["speaker", "speakerstrobe"]:
		return system.voice_evac_sound() if system else ""
	var sounds: Array = data.get("sounds", [])
	if sounds.is_empty():
		return ""
	return sounds[clampi(sound_index, 0, sounds.size() - 1)]


func apply_system_state() -> void:
	if system == null:
		return
	if _lens:
		set_process(true)
	if _audio and kind() != "residential":
		var want := ""
		if device_id == "water_motor_gong":
			# Driven by the water itself: rings while water flows, and no panel can silence it.
			want = current_sound() if system.waterflow_active() else ""
		elif system.storm:
			want = current_sound() if kind() in ["speaker", "speakerstrobe"] else ""
		elif system.audible_for(self):
			want = current_sound()
		_play(_audio, want)
	if _panel_audio:
		if system.in_alarm and not system.acknowledged:
			play_panel_sound("alarm")
		elif not system.in_alarm and system.has_off_normal() and not system.off_normal_acknowledged:
			play_panel_sound("trouble")
		elif _panel_audio.has_meta("loop"):
			_panel_audio.stop()
			_panel_audio.remove_meta("loop")
			_panel_audio.remove_meta("which")


func _play(player: AudioStreamPlayer3D, sound: String) -> void:
	var current: String = player.get_meta("sound", "")
	if sound == "":
		if player.playing:
			player.stop()
		player.set_meta("sound", "")
		return
	if sound == current and player.playing:
		return
	player.stream = Catalogue.stream(sound, true)
	player.set_meta("sound", sound)
	# Start every appliance with the same tone at the same point so they play in step.
	var offset := 0.0
	if system and player.stream:
		var length := player.stream.get_length()
		if length > 0.0:
			offset = fmod(float(Time.get_ticks_msec() - system.alarm_started_ms) / 1000.0, length)
	player.play(offset)


func play_panel_sound(which: String) -> void:
	if _panel_audio == null:
		return
	var loop := which != "reset"
	if loop and _panel_audio.playing and _panel_audio.get_meta("which", "") == which:
		return
	var sounds: Dictionary = Catalogue.panel_info.panelSounds
	_panel_audio.stream = Catalogue.stream(sounds.get(which, ""), loop)
	_panel_audio.set_meta("which", which)
	if loop:
		_panel_audio.set_meta("loop", true)
	else:
		_panel_audio.remove_meta("loop")
	_panel_audio.play()


# ---------------------------------------------------------------- interaction

func interaction_text() -> String:
	if egress and (kind() == "exitsign" or device_id == "emergency_remote_head"):
		return label()
	if is_emergency_light():
		if _test_timer > 0.0:
			return "Testing..."
		if battery_failed_test:
			return "[E] Replace the battery (it failed its test)"
		return "Lamps on, running on the battery" if emergency_lit else "[E] Press TEST"
	if battery_low and kind() == "residential":
		return "[E] Replace the battery (it chirps: battery low)"
	match kind():
		"pull":
			return "[E] Reset pull station (key)" if latched else "[E] Pull the fire alarm"
		"detector", "detectorstrobe":
			if latched:
				return "[E] Clear smoke / reset detector"
			if _verifying:
				return "Alarm verification: confirming smoke..."
			return "Testing... smoke entering chamber" if _smoke_timer > 0.0 else "[E] Spray test smoke"
		"residential":
			return "[E] Press TEST / hush"
		"panel", "keypad", "annunciator":
			return "[E] Open the control panel"
		"valve":
			return "[E] Close the valve (supervisory)" if valve_open else "[E] Open the valve - currently CLOSED"
		"riser":
			if sprinkler_flow:
				return "Water flowing to open sprinkler heads%s" % ("" if latched else ", waterflow switch timing...")
			if not test_valve_open:
				return "[E] Open the inspector's test valve"
			if latched:
				return "Water flowing - [E] Close the inspector's test valve"
			return "Water flowing, waterflow switch timing... [E] Close test valve"
		"sprinkler":
			if flowing:
				return "Sprinkler open and flowing: close the sprinkler control valve to stop the water"
			if fused:
				return "[E] Replace the fused sprinkler head"
		"extinguisher", "cabinet":
			if Hands.is_extinguisher_mount(self):
				return _ext_text()
			if HoseLine.is_hose_source(self):
				return HoseLine.of(self).device_text()
		"hosevalve":
			return HoseLine.of(self).device_text()
		"fdc":
			if fdc_connected:
				return "[E] Disconnect your supply line" if fdc_by_player else "The fire department is pumping into the sprinkler system"
			if not fdc_caps_on:
				return "[E] Put the caps back on the fire department connection"
			if LifeState.in_sim and LifeState.sim_level == 2:
				return "[E] Connect a supply line: pump into the sprinklers and standpipes"
			return "Fire department connection, caps on"
	var names := Catalogue.sound_names(device_id)
	if names.size() > 1:
		return "[R] Change tone: %s" % names[sound_index]
	if Catalogue.is_notifier(device_id):
		return label()
	return ""


func interact(_player: Node) -> void:
	# Off every circuit, a device does nothing; a residential alarm works on its own.
	if system == null and kind() != "residential" and kind() in Catalogue.INITIATORS + Catalogue.SUPERVISORY + Catalogue.PANEL_KINDS:
		return
	if battery_failed_test or (battery_low and kind() == "residential"):
		set_battery_low(false)
		if _audio:
			_audio.stop()
			_audio.set_meta("sound", "")
			if in_smoke:
				_fire_sounding = false   # still smoky: it sounds again at once
		get_tree().call_group("hud", "toast", "New battery in the %s" % label())
		get_tree().call_group("fire_world", "batteries_changed")
		return
	if is_emergency_light():
		test_emergency()
		return
	match kind():
		"valve":
			valve_open = not valve_open
			var key := "valve:%d" % get_instance_id()
			if valve_open:
				system.clear_supervisory(key)
			else:
				system.add_supervisory(key, "VALVE CLOSED  %s  %s" % [zone_label(), label()])
		"riser":
			test_valve_open = not test_valve_open
			if test_valve_open:
				system.log_event("TEST  Inspector's test valve opened at %s" % label())
			_flow_changed()
		"pull":
			if latched:
				latched = false
				system.log_event("RESTORE  %s reset" % label())
				system.changed.emit()
			else:
				latched = true
				_one_shot(Catalogue.panel_info.pullSound)
				system.initiate(self, alarm_text())
		"detector", "detectorstrobe":
			if latched:
				latched = false
				system.log_event("RESTORE  %s cleared" % label())
				system.changed.emit()
			elif _smoke_timer <= 0.0:
				_smoke_timer = 2.5
				_test_smoke = true
		"residential":
			if _audio.playing:
				_audio.stop()
				_residential_timer = 0.0
			else:
				var sounds: Array = data.get("sounds", [])
				var snd := "home_t4" if data.get("residentialKind", "") == "CARBON_MONOXIDE" else "home_t3"
				if not sounds.is_empty():
					snd = sounds[0]
				_play(_audio, snd)
				_residential_timer = 12.0
		"panel", "keypad", "annunciator":
			get_tree().call_group("hud", "open_panel", system, self)
		"sprinkler":
			if fused and not flowing:
				fused = false
				get_tree().call_group("hud", "toast", "Sprinkler head replaced. Open the control valve to put the system back in service.")
		"extinguisher", "cabinet":
			if Hands.is_extinguisher_mount(self):
				_ext_interact(_player)
			elif HoseLine.is_hose_source(self):
				HoseLine.of(self).device_interact(_player)
		"hosevalve":
			HoseLine.of(self).device_interact(_player)
		"fdc":
			var msg := ""
			if fdc_connected:
				if fdc_by_player:
					fdc_connected = false
					fdc_by_player = false
					msg = "Supply line off. Put the caps back on."
				else:
					msg = "That's the fire department's line: they take it off when they leave."
			elif not fdc_caps_on:
				fdc_caps_on = true
				msg = "Caps back on the fire department connection"
			elif LifeState.in_sim and LifeState.sim_level == 2:
				fdc_connected = true
				fdc_by_player = true
				fdc_caps_on = false
				msg = "Supply line connected: pumping into the sprinklers and standpipes"
			elif LifeState.in_sim:
				msg = "At this level the fire department connects the FDC when they arrive"
			if msg != "":
				get_tree().call_group("hud", "toast", msg)


func ext_used() -> bool:
	return ext_present and (ext_charge < 1.0 or not ext_pin_in)


## The extinguisher shown on its bracket or not (a cabinet looks the same either way).
func show_contents(on: bool) -> void:
	if kind() == "extinguisher" and _mesh:
		_mesh.visible = on


## A charged extinguisher with its pin and seal back on the mount.
func recharge() -> void:
	ext_present = true
	ext_charge = 1.0
	ext_pin_in = true
	show_contents(true)


func _ext_text() -> String:
	if not ext_present:
		return "Empty: the extinguisher has been taken"
	if not LifeState.in_sim:
		if ext_used():
			return "[E] Swap for a charged extinguisher (this one has been used: %d%%)" % int(ext_charge * 100.0)
		return "Fire extinguisher: charged, pin and tamper seal in place"
	if LifeState.sim_level == 0:
		return "Fire extinguisher (at Technician only the fire department fights the fire)"
	return "[E] Take the extinguisher%s" % ("" if not ext_used() else " (used: %d%% left)" % int(ext_charge * 100.0))


func _ext_interact(p: Node) -> void:
	if not LifeState.in_sim:
		if ext_used():
			recharge()
			get_tree().call_group("hud", "toast", "Swapped for a charged extinguisher")
		return
	if LifeState.sim_level == 0:
		get_tree().call_group("hud", "toast", "At Technician only, leave the firefighting to the fire department")
		return
	if p and p.get("hands"):
		p.hands.take_from(self)


## Riser: water started or stopped (the inspector's test valve, or open sprinkler heads). The
## waterflow switch trips after its retard time; it restores as soon as the water stops.
func water_flowing() -> bool:
	return test_valve_open or sprinkler_flow


func set_sprinkler_flow(on: bool) -> void:
	if on == sprinkler_flow:
		return
	sprinkler_flow = on
	_flow_changed()


func _flow_changed() -> void:
	if water_flowing():
		if not latched and _flow_timer <= 0.0:
			_flow_timer = WATERFLOW_RETARD
		return
	_flow_timer = 0.0
	if system == null:
		latched = false
		return
	if latched:
		latched = false
		system.log_event("RESTORE  Waterflow stopped at %s" % label())
	system._apply()


## The fire simulation's reading at this detector: smoke or heat at the sensor (`on`). A system
## detector goes into alarm through the panel (with alarm verification if programmed); a
## residential alarm sounds on its own while the smoke lasts.
func fire_sense(on: bool) -> void:
	in_smoke = on
	match kind():
		"detector", "detectorstrobe":
			if on and system and not latched and not _verifying and _smoke_timer <= 0.0:
				_detect()
		"residential":
			if on and not _fire_sounding and _audio:
				_fire_sounding = true
				var sounds: Array = data.get("sounds", [])
				var snd := "home_t4" if data.get("residentialKind", "") == "CARBON_MONOXIDE" else "home_t3"
				if not sounds.is_empty():
					snd = sounds[0]
				_residential_timer = 0.0
				_play(_audio, snd)
			elif not on and _fire_sounding:
				_fire_sounding = false
				# It keeps sounding a few seconds after the smoke clears.
				_residential_timer = 5.0


func _detect() -> void:
	if system == null:
		return
	if system.program.alarm_verification and not _verifying and Catalogue.sensing(device_id) == "smoke":
		# Alarm verification: the panel resets the detector and waits to see the smoke again.
		_verifying = true
		_smoke_timer = ALARM_VERIFY_SECONDS
		system.log_event("VERIFY  %s  %s  smoke seen, confirming" % [zone_label(), label()])
		return
	var gone := _verifying and not in_smoke and not _test_smoke
	_verifying = false
	_test_smoke = false
	if gone:
		return      # a passing puff: this is what verification is for
	latched = true
	system.initiate(self, alarm_text())


func cycle_sound() -> bool:
	var sounds: Array = data.get("sounds", [])
	if sounds.size() < 2:
		return false
	sound_index = (sound_index + 1) % sounds.size()
	apply_system_state()
	return true


func _one_shot(sound: String) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = Catalogue.stream(sound, false)
	p.bus = "Alarms"
	p.unit_size = 3.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
