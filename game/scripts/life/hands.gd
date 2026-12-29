class_name Hands
extends Node3D
## What the player carries in Sim mode: a fire extinguisher (P-A-S-S: pull the pin, aim at the
## base, squeeze, sweep) or a hose nozzle (see HoseLine). Drawn in front of the camera; the
## stream it throws is applied to the fire model each fire step by FireWorld.

enum Held { NONE, EXTINGUISHER, NOZZLE }

## Each extinguisher: its agent, seconds of discharge, reach in metres, the radius of fire a
## stream covers where it lands, and litres of water a second it puts on the floor.
const EXTINGUISHERS := {
	"fire_extinguisher_abc": {"agent": "abc", "name": "ABC dry chemical", "seconds": 13.0, "range": 4.5, "radius": 0.9, "lps": 0.0, "bright": 0.4},
	"fire_extinguisher_co2": {"agent": "co2", "name": "CO2", "seconds": 10.0, "range": 2.5, "radius": 0.7, "lps": 0.0, "bright": 1.0},
	"fire_extinguisher_water": {"agent": "water", "name": "Water", "seconds": 55.0, "range": 10.0, "radius": 0.6, "lps": 0.17, "bright": 0.2},
	"fire_extinguisher_k": {"agent": "wetchem", "name": "Class K wet chemical", "seconds": 40.0, "range": 3.0, "radius": 0.8, "lps": 0.15, "bright": 0.3},
}
## Extinguisher cabinets hold an ABC unit.
const CABINET_CONTENTS := {
	"extinguisher_cabinet_glass": "fire_extinguisher_abc",
	"extinguisher_cabinet_steel": "fire_extinguisher_abc",
}
## A 1.5 in hose line with a fog/straight nozzle.
const NOZZLE := {"agent": "hose", "name": "Hose nozzle", "seconds": INF, "range": 15.0, "radius": 1.5, "lps": 6.0, "bright": 0.0}

var player: Player
var held := Held.NONE
## Extinguisher: its device id, the mount it belongs on (a wall bracket or a cabinet), how much
## charge is left (0-1) and whether the pin is still in.
var ext_id := ""
var source: Device
var charge := 1.0
var pin_in := true
## Tests squeeze without the mouse.
var squeeze_override := false
## The hose line the nozzle is on (Phase 5 hose).
var hose: Node
## Last thing the stream did, for the player: "", ok, weak, high, flare, shock.
var last_effect := ""
## Every effect the stream has had since the extinguisher or nozzle was taken.
var effects_seen := {}
var spraying := false
## Fire time of the last stream on the fire (the incident report credits the player).
var last_spray := -1.0

var _model: MeshInstance3D
var _stream: GPUParticles3D
var _stream_proc: ParticleProcessMaterial
var _stream_mat: StandardMaterial3D
var _stream_quad: QuadMesh
var _audio: AudioStreamPlayer3D
var _status := ""
var _msg_cool := 0.0


static func is_extinguisher_mount(d: Device) -> bool:
	return d.kind() == "extinguisher" or CABINET_CONTENTS.has(d.device_id)


## What extinguisher a mount carries.
static func mount_contents(d: Device) -> String:
	return d.device_id if d.kind() == "extinguisher" else CABINET_CONTENTS.get(d.device_id, "")


func _ready() -> void:
	_model = MeshInstance3D.new()
	_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_model)
	_stream_proc = ParticleProcessMaterial.new()
	_stream_proc.direction = Vector3(0, 0, -1)
	_stream_proc.spread = 7.0
	_stream_proc.scale_min = 0.6
	_stream_proc.scale_max = 1.4
	# Each particle grows as the stream spreads out.
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	_stream_proc.scale_curve = grow_tex
	_stream_mat = StandardMaterial3D.new()
	_stream_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stream_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stream_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_stream_mat.vertex_color_use_as_albedo = true
	# A soft round puff.
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var pg := Gradient.new()
	pg.set_color(0, Color(1, 1, 1, 1))
	pg.set_color(1, Color(1, 1, 1, 0))
	puff.gradient = pg
	puff.width = 64
	puff.height = 64
	_stream_mat.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	quad.material = _stream_mat
	_stream_quad = quad
	_stream = GPUParticles3D.new()
	_stream.amount = 420
	_stream.lifetime = 0.7
	_stream.local_coords = false
	_stream.emitting = false
	_stream.process_material = _stream_proc
	_stream.draw_pass_1 = quad
	_stream.visibility_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 32, 32))
	add_child(_stream)
	_audio = AudioStreamPlayer3D.new()
	_audio.volume_db = -10.0
	_audio.unit_size = 4.0
	add_child(_audio)
	_show()


# ---------------------------------------------------------------- taking and putting down

## E on a wall extinguisher or an extinguisher cabinet in Sim mode.
func take_from(mount: Device) -> void:
	if held != Held.NONE:
		_say("Your hands are full: %s puts down what you hold" % Keys.title("next_key"))
		return
	if not mount.ext_present:
		_say("This one's empty")
		return
	mount.ext_present = false
	mount.show_contents(false)
	ext_id = mount_contents(mount)
	source = mount
	charge = mount.ext_charge
	pin_in = mount.ext_pin_in
	held = Held.EXTINGUISHER
	effects_seen.clear()
	_show()
	var spec: Dictionary = EXTINGUISHERS[ext_id]
	_say("%s extinguisher. Pull the pin with %s, aim at the base of the fire, squeeze with %s and sweep." % [spec.name, Keys.title("use"), Keys.fill("{left_mouse}")] if pin_in
		else "%s extinguisher, %d%% left" % [spec.name, int(charge * 100.0)])


## E on an extinguisher left on the floor.
func take_pickup(p: ExtinguisherPickup) -> void:
	if held != Held.NONE:
		_say("Your hands are full: %s puts down what you hold" % Keys.title("next_key"))
		return
	ext_id = p.ext_id
	source = p.source if is_instance_valid(p.source) else null
	charge = p.charge
	pin_in = p.pin_in
	held = Held.EXTINGUISHER
	effects_seen.clear()
	p.queue_free()
	_show()


## E while holding something: hang the extinguisher back where it came from, pull its pin, or
## leave the key to whatever the player looks at. True if the hands used it.
func on_interact(t: Node) -> bool:
	if held == Held.EXTINGUISHER:
		if t is Device and t == source and is_instance_valid(source):
			put_back()
			return true
		if pin_in:
			pin_in = false
			_say(Keys.fill("Pin pulled, tamper seal broken. Aim at the base of the fire and squeeze (hold {left_mouse})."))
			_show()
			return true
		if t is ExtinguisherPickup or (t is Device and is_extinguisher_mount(t) and t.ext_present):
			_say("Your hands are full: %s puts down what you hold" % Keys.title("next_key"))
			return true
	elif held == Held.NOZZLE and hose and hose.on_interact(t):
		return true
	return false


## Q: back on its mount if the player is at it, else down on the floor.
func drop() -> void:
	match held:
		Held.EXTINGUISHER:
			var t := player._target()
			if t == source and is_instance_valid(source):
				put_back()
			else:
				set_down()
		Held.NOZZLE:
			if hose:
				hose.drop_nozzle()


func put_back() -> void:
	source.ext_present = true
	source.ext_charge = charge
	source.ext_pin_in = pin_in
	source.show_contents(true)
	_say("Extinguisher back on its mount%s" % ("" if pin_in and charge >= 1.0 else ": it's been used and needs recharging"))
	_empty_hands()


## Sets the held extinguisher down in front of the player.
func set_down() -> void:
	var p := ExtinguisherPickup.new()
	p.ext_id = ext_id
	p.source = source
	p.charge = charge
	p.pin_in = pin_in
	player.get_parent().add_child(p)
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	p.global_position = player.global_position + fwd.normalized() * 0.6
	p.rotation.y = player.rotation.y
	_say("Extinguisher set down")
	_empty_hands()


## The nozzle of a hose line, taken from a hose cabinet or valve.
func hold_nozzle(line: Node) -> void:
	hose = line
	held = Held.NOZZLE
	effects_seen.clear()
	ext_id = ""
	_show()


func release_nozzle() -> void:
	if held == Held.NOZZLE:
		_empty_hands()


func _empty_hands() -> void:
	held = Held.NONE
	ext_id = ""
	source = null
	hose = null
	spraying = false
	_show()


## Edit mode: whatever is held is put down where the player stands.
func put_away() -> void:
	match held:
		Held.EXTINGUISHER:
			set_down()
		Held.NOZZLE:
			if hose:
				hose.drop_nozzle()


## The sandbox reset: every extinguisher charged and on its mount, none on the floor, nothing in
## the hands, every hose rolled up.
func reset_all() -> void:
	_empty_hands()
	for p in get_tree().get_nodes_in_group("extinguisher_pickups"):
		p.queue_free()
	for d in player.map_builder.devices():
		if is_extinguisher_mount(d):
			d.recharge()
	for h in player.map_builder.mine("hose_lines"):
		h.roll_up(true)


# ---------------------------------------------------------------- spraying

func spec() -> Dictionary:
	match held:
		Held.EXTINGUISHER:
			return EXTINGUISHERS[ext_id]
		Held.NOZZLE:
			return hose.nozzle() if hose else NOZZLE
	return {}


func squeezing() -> bool:
	if held == Held.NONE:
		return false
	if squeeze_override:
		return true
	return LifeState.mouse_captured() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


## Whether a stream comes out now, and why not (for the HUD).
func can_spray() -> bool:
	match held:
		Held.EXTINGUISHER:
			return not pin_in and charge > 0.0
		Held.NOZZLE:
			return hose != null and hose.charged() and (hose.own_water or has_water())
	return false


## Hose cabinets and standpipe valves take their water from the sprinkler and standpipe system:
## none with every control valve shut, unless the fire department is pumping into the FDC.
func has_water() -> bool:
	return player.fire_world == null or player.fire_world.sim.water_on


## Where the stream lands: the first thing it hits within reach, or the floor where it falls.
func aim_point() -> Vector3:
	var s := spec()
	var cam := player.cam
	var hit := player._ray(s.range, true)
	if not hit.is_empty():
		return hit.position
	var end: Vector3 = cam.global_position - cam.global_transform.basis.z * s.range
	end.y = player.global_position.y
	return end


## One fire step of the stream (FireWorld calls this every step while the fire runs).
func fire_step(fw: FireWorld, dt: float) -> void:
	spraying = squeezing() and can_spray()
	if not spraying:
		return
	var s := spec()
	if held == Held.EXTINGUISHER:
		charge = maxf(0.0, charge - dt / s.seconds)
		if charge <= 0.0:
			_say("The extinguisher is empty")
	var r: Dictionary = fw.sim.apply_agent(aim_point(), s.radius, s.agent, dt, s.lps, s.get("strength", 1.0))
	if s.has("cools"):
		fw.sim.cool(aim_point(), s.lps * s.cools, dt)
	last_effect = r.effect
	if r.cells > 0:
		last_spray = fw.sim.time
	if r.effect != "":
		effects_seen[r.effect] = true
	match r.effect:
		"shock":
			_shock()
		"flare":
			_say("The burning oil flares up! Never put water on a grease fire: use the K-class extinguisher.")
		"weak":
			_say("This extinguisher barely touches this fire: wrong agent for this class of fire.")
		"high":
			_say("Aim at the base of the fire, not the flames")


func _shock() -> void:
	_msg_cool = 0.0
	_say("ZAP! Water conducts: never spray water on live electrical equipment. Use CO2 or ABC.")
	get_tree().call_group("hud", "flash_screen", Color(1, 1, 1, 0.8))
	player.stun(1.5)
	if held == Held.NOZZLE and hose:
		hose.drop_nozzle()
	elif held == Held.EXTINGUISHER:
		set_down()


func _physics_process(delta: float) -> void:
	_msg_cool -= delta
	# The visible stream follows the trigger in real time; FireWorld applies it to the fire.
	var on := squeezing() and can_spray() and (player.fire_world == null or player.fire_world.running)
	if on != _stream.emitting:
		_stream.emitting = on
		if on:
			_audio.stream = Sounds.spray() if held == Held.NOZZLE else Sounds.discharge(spec().bright)
			_audio.play()
		else:
			_audio.stop()
	if on:
		# Fast enough to reach where the stream lands within the particles' life, and no further:
		# it stops at a wall or the counter instead of flying through it.
		var v := maxf(_stream.global_position.distance_to(aim_point()), 0.5) / _stream.lifetime
		_stream_proc.initial_velocity_min = v * 0.9
		_stream_proc.initial_velocity_max = v * 1.1
	var text := status_text()
	if text != _status:
		_status = text
		get_tree().call_group("hud", "set_hands_text", text)


func status_text() -> String:
	match held:
		Held.EXTINGUISHER:
			var s: Dictionary = EXTINGUISHERS[ext_id]
			var bars := int(round(charge * 10.0))
			var gauge := "#".repeat(bars) + "-".repeat(10 - bars)
			var pin := "PIN IN: press %s to pull it" % Keys.title("use") if pin_in else ("EMPTY: %s to put it down" % Keys.title("next_key") if charge <= 0.0 else Keys.fill("Hold {left_mouse} to squeeze, sweep at the base"))
			return "%s  [%s] %d%%\n%s   %s put down" % [s.name, gauge, int(charge * 100.0), pin, Keys.title("next_key")]
		Held.NOZZLE:
			return hose.status_text() if hose else ""
	return ""


func _say(text: String) -> void:
	if _msg_cool > 0.0:
		return
	_msg_cool = 2.5
	get_tree().call_group("hud", "toast", text)


## The model in the right hand, and the stream's look.
func _show() -> void:
	if _model == null:
		return
	_stream.emitting = false
	_audio.stop()
	match held:
		Held.EXTINGUISHER:
			_model.mesh = Catalogue.mesh(ext_id)
			_model.visible = true
			var aabb := _model.mesh.get_aabb() if _model.mesh else AABB(Vector3.ZERO, Vector3(0.2, 0.5, 0.2))
			# Upright in the right hand, turned to show its label, the top just below the view's
			# middle, the hose and horn reaching forward.
			var fit := 0.42 / maxf(aabb.size.y, 0.1)
			_model.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(150.0)).scaled(Vector3.ONE * fit), Vector3.ZERO)
			_model.position = Vector3(0.3, -0.36, -0.62) - _model.basis * aabb.get_center()
			_stream.position = Vector3(0.12, -0.22, -0.95)
			_set_stream_look(EXTINGUISHERS[ext_id].agent)
		Held.NOZZLE:
			_model.mesh = _nozzle_mesh()
			_model.visible = true
			# Held low at the right hip, pointing where the player looks.
			_model.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).rotated(Vector3.UP, 0.12), Vector3(0.2, -0.34, -0.62))
			_stream.position = Vector3(0.17, -0.3, -0.95)
			_set_stream_look("hose")
		_:
			_model.visible = false


func _set_stream_look(agent: String) -> void:
	var grad := Gradient.new()
	# A hose jet is streaks along their flight; extinguishers throw soft puffs.
	var jet := agent == "hose"
	_stream.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY if jet else GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	_stream_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED if jet else BaseMaterial3D.BILLBOARD_PARTICLES
	_stream_quad.size = Vector2(0.05, 0.55) if jet else Vector2(0.22, 0.22)
	_stream_proc.scale_min = 0.8 if jet else 0.6
	match agent:
		"abc":
			grad.set_color(0, Color(1.0, 0.97, 0.8, 0.0))
			grad.add_point(0.15, Color(1.0, 0.97, 0.82, 0.45))
			grad.set_color(grad.get_point_count() - 1, Color(1.0, 0.98, 0.9, 0.0))
			_stream_proc.gravity = Vector3(0, -1.0, 0)
			_stream_proc.scale_max = 4.0
		"co2":
			grad.set_color(0, Color(0.95, 0.97, 1.0, 0.0))
			grad.add_point(0.15, Color(0.95, 0.97, 1.0, 0.4))
			grad.set_color(grad.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.0))
			_stream_proc.gravity = Vector3(0, -0.5, 0)
			_stream_proc.scale_max = 4.5
		"hose":
			# A solid jet that breaks up into spray.
			grad.set_color(0, Color(0.8, 0.88, 0.97, 0.0))
			grad.add_point(0.05, Color(0.85, 0.92, 1.0, 0.8))
			grad.set_color(grad.get_point_count() - 1, Color(0.85, 0.92, 1.0, 0.0))
			_stream_proc.gravity = Vector3(0, -1.2, 0)
			_stream_proc.scale_max = 2.4
		_:
			grad.set_color(0, Color(0.75, 0.85, 0.95, 0.0))
			grad.add_point(0.1, Color(0.78, 0.87, 0.97, 0.5))
			grad.set_color(grad.get_point_count() - 1, Color(0.8, 0.9, 1.0, 0.0))
			_stream_proc.gravity = Vector3(0, -1.2, 0)
			_stream_proc.scale_max = 1.2
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	_stream_proc.color_ramp = tex


func _nozzle_mesh() -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.012
	m.bottom_radius = 0.028
	m.height = 0.3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.6, 0.25)
	mat.metallic = 0.8
	mat.roughness = 0.3
	m.material = mat
	return m
