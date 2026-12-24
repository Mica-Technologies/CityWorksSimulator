class_name Egress
extends Node
## The emergency lights and exit signs of one building, and the branch circuit they hang on. Every unit has
## a charger, a battery and lamps of its own. Take its 120 volts away, by the breaker, a power cut or a
## wrong wire, and it runs on what is in the battery, and its lamps really light the room.

const GOOD := 115.0                 # minutes a sound battery lasts; ninety are wanted
const TEST := 30.0                  # seconds the monthly test takes
const CANDELA := 210.0              # of one lamp, straight ahead
const HALF := 62.0                  # degrees from the middle of a lamp's beam to its edge
## Kinds of fault that are put in here, and what each needs to be put in: a lamp unit or a sign.
const KINDS := {
	"elight_battery": "light", "el_charger": "light", "el_lamp": "light", "el_aim": "light", "el_switched": "light", "el_90": "light",
	"el_breaker": "", "ex_dark": "sign", "ex_arrow": "sign", "ex_missing": "sign", "ex_blocked": "sign",
}
## The looks a building's signs can have; the lights go with them.
const STYLES := [
	{"exit_edge": "exit_edge"}, {"exit_edge": "exit_edge_green"}, {"exit_edge": "exit_box_red"}, {"exit_edge": "exit_box_green", "emergency_light_twin_head_white": "emergency_light_led"},
	{"exit_edge": "exit_box_red", "emergency_light_twin_head_white": "emergency_light_led"},
]

class Unit:
	var d: Device
	var id := ""
	var pos := Vector3.ZERO
	var normal := Vector3.ZERO
	var sign := false
	var heads := 0
	var host: Unit                  # a remote head has no battery: it lives on this one's
	var cap := GOOD
	var left := GOOD
	var board := true               # the charger works
	var lamps := [true, true]
	var astray := -1                # the head that has been knocked round
	var hot := true                 # fed from ahead of the light switch
	var faces := [true, true]       # the strip of lights behind each side of a sign
	var arrow := ""
	var arrow_should := ""
	var smart := false              # tests itself, and says so with its lamp
	var cover: Node3D               # what hangs in front of it
	var test_t := -1.0              # seconds into a test
	var died := false               # went dark in its last test
	var ran := 0.0                  # minutes on the battery, this time
	var lasted := -1.0              # minutes until it went dark
	var lit := false                # its lamps are on
	var drawn := ""
	var state := -1                 # what it was last drawn from, in short
	var turned := ""                # and the way its arrow pointed
	var spots: Array[SpotLight3D] = []
	var lamp: MeshInstance3D

	func usable() -> bool:
		return is_instance_valid(d) and not d.is_queued_for_deletion()

	func two_sided() -> bool:
		return id.begins_with("exit_flag")

var place: Premises.Place
var units: Array[Unit] = []
var breaker := true                 # number 6, EXIT AND EMERGENCY LIGHTS
var lights := true                  # the switch for all the rooms' lights
var _t := 0.0
var _by := {}                       # device: unit
var _red := _lamp_mat(Color(1.0, 0.14, 0.08))
var _green := _lamp_mat(Color(0.2, 1.0, 0.3))
var _off := _lamp_mat(Color(0.05, 0.07, 0.05), 0.0)


static func _lamp_mat(c: Color, e := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = e > 0.0
	m.emission = c
	m.emission_energy_multiplier = e
	return m


## A building's signs are all of one make. The plan names plain ones, and this picks the look.
static func dress(map: Dictionary, id: String) -> void:
	if map.get("signs", "") == "own":
		return
	var style: Dictionary = STYLES[absi(hash(id)) % STYLES.size()]
	for d: Dictionary in map.get("devices", []):
		d.id = style.get(d.id, d.id)


func setup(p: Premises.Place) -> Egress:
	place = p
	name = "Egress"
	p.fire.egress = self
	var arrows := {}
	for q: Dictionary in p.map.get("devices", []):
		if q.has("arrow"):
			arrows[Vector3(q.at[0], q.at[1], q.at[2])] = q.arrow
	for d: Device in p.builder.devices():
		if d.kind() == "elight" or d.kind() == "exitsign" and not d.device_id.contains("photoluminescent"):
			var u := _take(d)
			for at: Vector3 in arrows:
				if u.sign and at.distance_to(d.global_position) < 0.45:
					u.arrow = arrows[at]
					u.arrow_should = u.arrow
	for u in units:
		if u.id == "emergency_remote_head":
			for h in units:
				if h.heads == 2 and (u.host == null or h.pos.distance_to(u.pos) < u.host.pos.distance_to(u.pos)):
					u.host = h
	return self


func _take(d: Device, u: Unit = null) -> Unit:
	if u == null:
		u = Unit.new()
		units.append(u)
	u.d = d
	u.id = d.device_id
	u.pos = d.global_position
	u.normal = -d.global_basis.z
	u.sign = d.kind() == "exitsign"
	u.heads = 1 if u.id == "emergency_remote_head" else (2 if d.is_emergency_light() else 0)
	u.smart = absi(hash(u.id + str(place.id))) % 2 == 0 and u.heads != 1
	u.drawn = ""
	u.state = -1
	u.spots = []
	d.egress = self
	_by[d] = u
	if u.heads != 1:
		u.lamp = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.0042
		s.height = 0.0084
		s.radial_segments = 10
		s.rings = 5
		u.lamp.mesh = s
		u.lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := d._mesh.mesh.get_aabb() if d._mesh and d._mesh.mesh else AABB()
		u.lamp.position = d._mesh.position + (Vector3(0.028, -0.060, box.position.z - 0.001) if not u.sign else Vector3(-0.135, box.position.y + 0.012, box.position.z - 0.001))
		if u.id.begins_with("exit_edge"):
			u.lamp.position = d._mesh.position + Vector3(0.15, 0.140, -0.071)
		elif u.two_sided():
			u.lamp.position = d._mesh.position + Vector3(0.0, -0.110, -0.20)
		elif u.id == "emergency_light_led":
			u.lamp.position = d._mesh.position + Vector3(0.028, -0.038, -0.046)
		d.add_child(u.lamp)
	return u


func of(d: Variant) -> Unit:
	return _by.get(d)


func at(pos: Vector3) -> Unit:
	for u in units:
		if u.pos.distance_to(pos) < 0.5:
			return u
	return null


func signs() -> Array:
	return units.filter(func(u: Unit) -> bool: return u.sign)


## The units that have a TEST button.
func own() -> Array:
	return units.filter(func(u: Unit) -> bool: return u.host == null and u.heads != 1)


func mains(u: Unit) -> bool:
	return place.fire != null and place.fire.power_on and breaker and (u.hot or lights)


# ---------------------------------------------------------------- time

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.1:
		return
	_run(_t / 60.0, _t)
	_t = 0.0


## Time passed at once: waiting ninety minutes for the yearly test.
func pass_(minutes: float) -> void:
	_run(minutes, 0.0)


func _run(minutes: float, seconds: float) -> void:
	for u in units:
		if u.host != null:
			continue
		var ac := mains(u)
		if ac and u.test_t < 0.0:
			u.lit = false
			u.ran = 0.0
			if u.board:
				u.left = minf(u.cap, u.left + minutes * u.cap / 1440.0)
		else:
			if not ac and u.ran == 0.0:
				u.lasted = -1.0
			var was := u.left
			u.left = maxf(0.0, u.left - minutes)
			u.lit = u.left > 0.0
			if not ac:
				u.ran += minutes if u.lit else was
			if was > 0.0 and not u.lit:
				u.lasted = u.ran
		if u.test_t >= 0.0:
			u.test_t += seconds
			if not u.lit or u.lamps == [false, false]:
				_ended(u, false)
			elif u.test_t >= TEST:
				_ended(u, u.lamps == [true, true] or u.heads == 0)
	for u in units:
		if u.host != null:
			u.lit = u.host.lit
		if u.usable():
			_draw(u)


func _ended(u: Unit, good: bool) -> void:
	var s := u.test_t
	u.test_t = -1.0
	u.died = not u.lit
	if u.usable():
		u.d.battery_failed_test = u.died
	if u.died and mains(u):
		u.left = 0.0
	get_tree().call_group("hud", "toast", "%s: %s" % [FireKit.spot(u.d).left(1).to_upper() + FireKit.spot(u.d).substr(1) if u.usable() else "Unit", "thirty seconds, and still bright." if good else ("it went dark after %d seconds." % maxi(1, int(s)) if u.died else "one lamp stayed dark.")], "good" if good else "warn")
	tested.emit(u, good)


signal tested(u: Unit, good: bool)


func press(d: Device) -> void:
	var u := of(d)
	if u == null or u.test_t >= 0.0 or u.host != null or not mains(u):
		return
	u.test_t = 0.0
	u.died = false
	_run(0.0, 0.0)


func works(u: Unit) -> bool:
	return u.board and u.cap >= 90.0 and u.lamps == [true, true] and u.faces == [true, true]


# ---------------------------------------------------------------- what is seen

func _draw(u: Unit) -> void:
	var fed := mains(u)
	var glow := fed or u.lit
	if u.lamp:
		# Steady green on charge, dark without 120 volts or with a dead charger. One that tests itself
		# blinks red for what it has found.
		var bad := u.smart and fed and not works(u)
		var beat := GameState.reduce_flashing or fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.5
		var m := (_red if beat else _off) if bad else (_green if fed and u.board and u.test_t < 0.0 else _off)
		if u.lamp.material_override != m:
			u.lamp.material_override = m
	var lamps: Array = u.host.lamps if u.host else u.lamps
	var state := int(glow) | int(u.lit) << 1 | int(u.faces[0]) << 2 | int(u.faces[1]) << 3 | int(lamps[0]) << 4 | int(lamps[1]) << 5 | (u.astray + 1) << 6
	if state == u.state and u.arrow == u.turned:
		return
	u.state = state
	u.turned = u.arrow
	var faces := "%d%d" % [int(glow and u.faces[0]), int(glow and u.faces[1])]
	var heads := ""
	for i in 2:
		var on: bool = u.lit and (u.host.lamps[0] if u.host else u.lamps[i])
		heads += ("L" if on else "D") if u.astray != i else ("l" if on else "d")
	var now := "%s|%s|%s" % [heads if u.heads else "", faces if u.sign else "", u.arrow if u.sign else ""]
	if now != u.drawn:
		u.drawn = now
		u.d._mesh.mesh = Catalogue.mesh(u.id, "unit=" + now)
		if u.d._glow_light:
			u.d._glow_light.visible = glow and u.faces[0]
		if u.heads:
			_beams(u, heads)
			u.d.emergency_lit = u.lit


## The two lamps' beams, from where the heads are and the way they point.
func _beams(u: Unit, heads: String) -> void:
	if u.spots.is_empty():
		if not u.lit:
			return
		for i in u.heads:
			var l := SpotLight3D.new()
			l.light_color = Color(0.95, 0.97, 1.0)
			l.light_energy = 0.7
			l.spot_range = 13.0
			l.spot_angle = HALF
			l.spot_attenuation = 1.0
			l.spot_angle_attenuation = 1.2
			l.shadow_enabled = true
			l.distance_fade_enabled = true
			l.distance_fade_begin = 45.0
			l.distance_fade_length = 12.0
			l.distance_fade_shadow = 22.0
			l.light_volumetric_fog_energy = 0.4
			l.light_cull_mask = 0xFFFFF & ~Device.SIGN_LAYER
			u.d.add_child(l)
			u.spots.append(l)
	for i in u.spots.size():
		var h := Remodel.head_at(u.id, i, heads[i] in ["l", "d"])
		u.spots[i].transform = Transform3D(h.basis, u.d._mesh.position + h.origin * u.d._k - Vector3(0, 0, 0.05))
		u.spots[i].visible = heads[i] in ["L", "l"]


## Foot-candles on a surface: the lamps that shine on it, and the rooms' lights and the daylight.
func level(at_: Vector3, normal: Vector3, alone := false) -> float:
	var lux := 0.0
	var space := place.root.get_world_3d().direct_space_state
	for u in units:
		if not u.lit or not u.usable() or u.pos.distance_to(at_) > 22.0:
			continue
		for l in u.spots:
			if not l.visible:
				continue
			var to := at_ - l.global_position
			var far := maxf(0.3, to.length())
			var off := (-l.global_basis.z).dot(to / far)
			if off < cos(deg_to_rad(HALF)) or normal.dot(-to) <= 0.0:
				continue
			var q := PhysicsRayQueryParameters3D.create(l.global_position + to / far * 0.12, at_ + normal * 0.03, 1)
			if space.intersect_ray(q).is_empty():
				lux += CANDELA * pow(off, 1.6) * normal.dot(-to / far) / (far * far)
	if alone:
		return lux / 10.764
	for q: ReflectionProbe in place.builder.mine("room_probes"):
		var r := AABB(q.global_position - q.size / 2.0, q.size).grow(0.05)
		if r.has_point(at_ + normal * 0.1):
			lux += 260.0 * (1.0 - GameState.night) * float(q.get_meta("windows", 0.0))
			if place.builder.power and lights:
				lux += 330.0
	return lux / 10.764


## What a meter on a unit's terminals says: what comes in, and what the battery has.
func reading(u: Unit) -> String:
	if u.host != null:
		return "%.1f V DC" % (6.1 if u.lit else 0.0)
	var dc := 6.2 if u.left > 1.0 else 3.9
	if mains(u) and u.board:
		dc = 6.8
	return "%s V AC\n%.1f V DC" % ["119.8" if mains(u) else "0.0", dc]


## Turns all the rooms' lights off or on, as somebody does last thing at night.
func switch_lights(on: bool) -> void:
	lights = on
	for l in place.builder.mine("room_lights"):
		l.visible = on and place.builder.power
	if place.fire.here:
		Props.set_power(on and place.builder.power)
	place.lamps_off = not on
	get_tree().call_group("sky", "refresh")
	_run(0.0, 0.0)


# ---------------------------------------------------------------- what is wrong

func worn(d: Device, yes: bool) -> void:
	var u := of(d)
	u.cap = 0.07 if yes else GOOD
	u.left = u.cap
	u.died = false


## What can be put in here at all.
static func can(kinds: Dictionary, kind: String) -> bool:
	match KINDS.get(kind, "-"):
		"light": return kinds.has("lights")
		"sign": return kinds.has("signs")
	return true


func plant(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var f := {"type": kind}
	var want: String = KINDS[kind]
	if want == "":
		breaker = false
		for u in units:
			u.left = 0.0
			u.lasted = GOOD
		_run(0.0, 0.0)
		return f
	var list := units.filter(func(u: Unit) -> bool: return u.heads == 2 and not u.sign if want == "light" else u.sign)
	if kind == "ex_missing":
		list = list.filter(func(u: Unit) -> bool: return u.arrow_should == "")
	var u: Unit = list[rng.randi() % list.size()]
	f.unit = u
	f.dev = u.d
	match kind:
		"elight_battery": u.d.set_battery_low(true)
		"el_90":
			u.cap = 48.0
			u.left = u.cap
		"el_charger":
			u.board = false
			u.left = 0.0
		"el_lamp": u.lamps[rng.randi() % 2] = false
		"el_aim": u.astray = rng.randi() % 2
		"el_switched":
			u.hot = false
			u.left = 0.0
		"ex_dark": u.faces = [true, false] if u.two_sided() and rng.randf() < 0.5 else ([false, true] if u.two_sided() else [false, false])
		"ex_arrow": u.arrow = {"left": "right", "right": "left", "": "left", "both": "left"}[u.arrow_should]
		"ex_missing":
			f.dev = null
			f.pos = u.pos
			_by.erase(u.d)
			u.d.remove_from_world()
		"ex_blocked": u.cover = _banner(u)
	_run(0.0, 0.0)
	return f


func fixed(f: Dictionary) -> bool:
	var u: Unit = f.get("unit")
	match f.type:
		"elight_battery", "el_90": return u.cap >= 90.0
		"el_charger": return u.board
		"el_lamp": return u.lamps == [true, true]
		"el_aim": return u.astray < 0
		"el_switched": return u.hot
		"el_breaker": return breaker
		"ex_dark": return u.faces == [true, true]
		"ex_arrow": return u.arrow == u.arrow_should
		"ex_missing": return u.usable()
		"ex_blocked": return not is_instance_valid(u.cover)
	return true


## A new sign on the bracket of the one that is gone.
func hang(u: Unit) -> void:
	_take(place.builder.spawn_device(u.id, u.pos, u.normal, 0, place.system), u)
	u.board = true
	u.cap = GOOD
	u.left = GOOD * 0.8
	_run(0.0, 0.0)


func heal() -> void:
	breaker = true
	if not lights:
		switch_lights(true)
	for u in units:
		if not u.usable():
			hang(u)
		u.cap = GOOD
		u.left = GOOD
		u.board = true
		u.lamps = [true, true]
		u.astray = -1
		u.hot = true
		u.faces = [true, true]
		u.arrow = u.arrow_should
		u.test_t = -1.0
		u.died = false
		u.lasted = -1.0
		u.d.battery_low = false
		u.d.battery_failed_test = false
		if is_instance_valid(u.cover):
			u.cover.queue_free()
		u.cover = null
	_run(0.0, 0.0)


## Party things on strings, right across the sign.
func _banner(u: Unit) -> Node3D:
	var n := Node3D.new()
	place.root.add_child(n)
	n.global_transform = u.d.global_transform
	n.position += u.normal * (0.16 if not u.two_sided() else 0.42)
	var cloth := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.25, 0.34, 0.004)
	cloth.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.30, 0.55)
	m.roughness = 0.9
	cloth.material_override = m
	n.add_child(cloth)
	var l := Label3D.new()
	l.text = "HAPPY RETIREMENT"
	l.font = UI.display_font()
	l.font_size = 96
	l.pixel_size = 0.0014
	l.outline_size = 0
	l.modulate = Color(0.95, 0.93, 0.85)
	l.shaded = true
	l.position.z = -0.004
	l.rotation.y = PI
	n.add_child(l)
	for x: float in [-0.6, 0.6]:
		var string := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.002
		c.bottom_radius = 0.002
		c.height = 0.34
		string.mesh = c
		string.position = Vector3(x, 0.33, 0)
		string.material_override = m
		n.add_child(string)
	return n
