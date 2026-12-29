class_name RoadTruck
extends Truck
## The road crew's patch truck: driven like the other lorries of the yard, with its tools on it. Each tool is taken from
## where it hangs and goes back there; hot asphalt comes out of the chute at the back; the arrow board stands over it.

signal wanted(what: String)          # somebody reaches for a tool, or puts one back

const P := RoadModels.P
const MODES := ["off", "caution", "left", "right"]
const HOT_AT := 150.0
const AWAY := 65.0                   # from here on it is one plain shape, and the lamps that burn
## What hangs where: [place, turn, size to point at, name].
const RACK := {
	"striper": [Vector3(-0.16, 1.09, -0.50), -PI / 2.0, Vector3(1.1, 0.9, 0.78), "Line striper"],
	"saw": [Vector3(-0.16, 1.09, 0.32), -PI / 2.0, Vector3(1.1, 0.9, 0.60), "Pavement saw"],
	"plate": [Vector3(-0.16, 1.09, 0.90), -PI / 2.0, Vector3(1.1, 0.9, 0.50), "Plate compactor"],
	"shovel": [Vector3(0.95, 1.78, -0.35), 0.0, Vector3(0.36, 0.14, 1.60), "Asphalt shovel"],
	"blower": [Vector3(0.92, 2.02, 0.90), 0.0, Vector3(0.36, 0.26, 0.70), "Blower"],
	"tack": [Vector3(0.98, 2.16, -0.05), 0.0, Vector3(0.20, 0.14, 0.62), "Tack sprayer"],
	"sealer": [Vector3(0.98, 1.98, -0.02), 0.0, Vector3(0.20, 0.14, 0.62), "Sealant wand"],
	"gun": [Vector3(0.98, 2.06, -0.90), 0.0, Vector3(0.20, 0.26, 0.40), "Paint gun"],
	"wire": [Vector3(0.90, 1.27, 0.62), 0.0, Vector3(0.40, 0.40, 0.36), "Loop wire"],
	"face": [Vector3(0.90, 1.40, 0.15), 0.0, Vector3(0.44, 0.50, 0.30), "Stop sign faces"],
	"driver": [Vector3(0.92, 1.44, 1.58), 0.0, Vector3(0.32, 0.76, 0.32), "Post driver"],
	"template": [Vector3(0.90, 1.18, -0.38), 0.0, Vector3(0.44, 0.20, 0.60), "Templates and stencils"],
	"post": [Vector3(0.95, 2.41, 0.90), 0.0, Vector3(0.36, 0.14, 3.4), "Sign posts"],
	"cone": [Vector3(-0.90, 1.09, 1.55), 0.0, Vector3(0.44, 1.10, 0.44), "Cones"],
	"ahead": [Vector3(0.74, 1.34, 3.17), 0.0, Vector3(0.34, 0.90, 0.20), "ROAD WORK AHEAD signs"],
	"right": [Vector3(-0.74, 1.34, 3.17), 0.0, Vector3(0.34, 0.90, 0.20), "RIGHT LANE CLOSED sign"],
	"onelane": [Vector3(1.03, 1.50, 2.12), PI / 2.0, Vector3(0.24, 0.92, 0.29), "ONE LANE ROAD AHEAD signs"],
	"flagger": [Vector3(1.03, 1.50, 2.45), PI / 2.0, Vector3(0.24, 0.92, 0.29), "Flagger signs"],
	"merge": [Vector3(1.03, 1.50, 2.78), PI / 2.0, Vector3(0.24, 0.92, 0.29), "Lane ends sign"],
}

## Where a tool is taken hold of, on the truck.
static func grip(k: String) -> AABB:
	var mid: Vector3 = RACK[k][0]
	match k:
		"striper", "saw", "plate": mid += Vector3(-0.28, 0.42, 0)
		"cone": mid.y += 0.55
		"blower": mid.z -= 0.2
		"tack": mid.z -= 0.25
		"sealer": mid.z -= 0.30
	var size: Vector3 = RACK[k][2]
	return AABB(mid - size / 2.0, size)


const HOLDS := {"cone": 24, "ahead": 2, "right": 1, "onelane": 2, "flagger": 2, "merge": 1}

var mode := "off"
var hot := false                     # there is asphalt in the box
var stock := {}                      # how many of the things it has several of are on it
var spin := 0.0
var number := 412
var _show := {}
var _lamps := {}
var _bulbs := []                     # of the arrow board: [group of lamps, the signs they burn in, whether at a corner]
var _burns := {}                     # group of lamps -> its meshes
var _lit := {}                       # and how bright it is
var _wheels: Array[Node3D] = []
var _rim := Node3D.new()
var _dash: Label3D
var _steam: GPUParticles3D
var _cab_light := OmniLight3D.new()
var _air := AudioStreamPlayer3D.new()
var _beep := AudioStreamPlayer3D.new()
var _blink := 0.0
var _turning := 0
var _braking := true
var _backing := false
var _wheelbase := 4.5
## What another chassis has otherwise.
var axles: Array = P.axles
var tyre := TrashModels.TYRE
var wheel_x := 1.16 - 0.155
var track := 0.95                    # half of it, where it feels for the ground
var top_speed := 24.0
var beside := Vector3(-1.75, 0, float(TrashModels.places(P).front) + 0.6)      # where the driver steps down


static func make() -> RoadTruck:
	return RoadTruck.new()


## What hangs on it, how many it holds of what there are several of, and the bed it has. Another crew's truck has its own.
func rack() -> Dictionary:
	return RACK


func holds() -> Dictionary:
	return HOLDS


## Where the driver's eyes, the wheel and the dials are, and the screen beside them.
func seat() -> Dictionary:
	return TrashModels.places(P)


func readout() -> Transform3D:
	return TrashModels.readout(P)


func _wheel(back: bool) -> Mesh:
	return TrashModels.wheel(back)


func _bed() -> Mesh:
	return RoadModels.bed()


func _ready() -> void:
	GameState.truck = self
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_priority = 10
	if kind == "bucket":
		kind = "road"
	_wheelbase = float(axles[1]) - float(axles[0])
	stock = holds().duplicate()
	var c := _cab()
	_mesh(self, c[0], 0.35)
	_mesh(self, c[1], -1.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var room := _mesh(self, c[2], 0.12)
	room.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.set_instance_shader_parameter("indoors", 1.0)
	_mesh(self, _bed(), 0.5)
	var pl := seat()
	_rim.position = pl.rim
	_rim.basis = Basis(Vector3.RIGHT, -0.75)
	add_child(_rim)
	_mesh(_rim, TrashModels.steering(), 0.1)
	for i in 2:
		for e: float in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(e * wheel_x, tyre, axles[i])
			w.set_meta("front", i == 0)
			add_child(w)
			var mi := _mesh(w, _wheel(i == 1), 0.6)
			if e < 0.0:
				mi.rotation.y = PI
			_wheels.append(w)
	_solids()
	_lights()
	_racks()
	_words()
	_engine.stream = Sounds.motor()
	_engine.unit_size = 6.0
	_engine.max_distance = 80.0
	_engine.position = Vector3(0, 1.0, -3.0)
	add_child(_engine)
	_air.stream = TrashSounds.air()
	_air.unit_size = 5.0
	add_child(_air)
	_beep.stream = TrashSounds.reverse()
	_beep.unit_size = 7.0
	_beep.position.z = 3.0
	add_child(_beep)
	_steam = TrashFx.stream(self, Vector3(0, 1.35, 3.30), "steam", Vector3(0.3, 0.05, 0.1))
	_steam.amount_ratio = 0.25
	_steam.emitting = false
	_far()


## The paint, the glass and the room of its cab.
func _cab() -> Array[ArrayMesh]:
	return RoadModels.cab()


func _mesh(parent: Node3D, m: Mesh, dirt: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)
	if dirt >= 0.0:
		mi.set_instance_shader_parameter("dirt", dirt)
	return mi


func _solids() -> void:
	# The deck is open, so that what stands on it can be pointed at.
	for q: Array in [[Vector3(0, 1.55, -3.05), Vector3(2.1, 2.0, 2.1)], [Vector3(0, 1.75, -1.75), Vector3(2.06, 1.9, 1.5)], [Vector3(0, 0.78, 1.05), Vector3(2.24, 0.56, 4.1)], [Vector3(0, 1.62, 2.50), Vector3(1.84, 1.0, 1.18)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


func _lamp(group: String, at: Vector3, out: Vector3, r: float) -> void:
	if not _lamps.has(group):
		_lamps[group] = RoadModels.lamp_mat(group)
	var s := Solid.new()
	s.turned(Vector3.ZERO, out, [Vector2(r, 0.0), Vector2(r * 0.96, 0.012), Vector2(r * 0.6, 0.022), Vector2(0.0, 0.026)], "white", 20)
	var mi := MeshInstance3D.new()
	mi.mesh = s.mesh(_lamps[group])
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_burns.get_or_add(group, []).append(mi)


static func _beacon_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.24, 0.02)
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.03)
	m.emission_energy_multiplier = 0.0
	return m


func _burning(group: String, m: Mesh, mat: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_burns.get_or_add(group, []).append(mi)


## Sets how bright a group of lamps is. Those that burn are seen from far away too, the others are not drawn there.
func _glow(group: String, v: float) -> void:
	if _lit.get(group, -1.0) == v:
		return
	_lit[group] = v
	(_lamps[group] as StandardMaterial3D).emission_energy_multiplier = v
	for mi: MeshInstance3D in _burns[group]:
		mi.visibility_range_end = 0.0 if v > 0.0 else AWAY + 3.0


## All that hangs on `on` is for near by. The parts have their middles in different places, so they stay a little
## longer than the plain shape needs.
static func _near(on: Node) -> void:
	for c in on.get_children():
		if c is GeometryInstance3D and not c is GPUParticles3D and (c.visibility_range_end <= 0.0 or c.visibility_range_end > AWAY + 3.0):
			c.visibility_range_end = AWAY + 3.0
		_near(c)


## The truck in one piece, for whoever is far from it.
func _far() -> void:
	_near(self)
	var mi := _mesh(self, RoadModels.far(kind), 0.4)
	mi.visibility_range_begin = AWAY


## Several of the same thing, drawn at once.
func _many(parent: Node3D, m: Mesh, at: Array[Transform3D], dirt: float) -> void:
	if at.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.set_instance_shader_parameter("dirt", dirt)
	mi.visibility_range_end = AWAY + 3.0
	parent.add_child(mi)


func _lights() -> void:
	var on := RoadModels.light_up(self, _lamps)
	for g: String in on:
		_burns[g] = [on[g]]
	for g: String in RoadModels.body_lamps():
		if not _lamps.has(g):
			_lamps[g] = _beacon_mat() if g == "beacon" else RoadModels.lamp_mat(g)
		_burning(g, RoadModels.body_lamps()[g], _lamps[g], Vector3.ZERO)
	for e: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(e * 0.86, 0.92, -4.36)
		l.rotation_degrees.x = -4.0
		l.spot_range = 60.0
		l.spot_angle = 32.0
		l.light_energy = 12.0
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_beacon.position = Vector3(0, 2.75, -0.99)
	_beacon.omni_range = 16.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	# The arrow board.
	var b := _mesh(self, RoadModels.board(), 0.3)
	b.position = Vector3(0, 2.32, 3.0)
	for q: Array in RoadModels.bulbs():
		var g := "bulb%d" % _bulbs.size()
		var bulb := StandardMaterial3D.new()
		bulb.albedo_color = Color(0.20, 0.12, 0.03)
		bulb.roughness = 0.25
		bulb.emission_enabled = true
		bulb.emission = Color(1.0, 0.60, 0.10)
		bulb.emission_energy_multiplier = 0.0
		_lamps[g] = bulb
		_burning(g, q[0], bulb, Vector3(0, 2.32, 3.0))
		_bulbs.append([g, q[1], q[2]])
	var pl := TrashModels.places(P)
	_cab_light.position = Vector3(0, 2.55, float(pl.front) + 0.9)
	_cab_light.omni_range = 2.4
	_cab_light.light_specular = 0.0
	_cab_light.light_color = Color(0.93, 0.96, 1.0)
	_cab_light.visible = false
	add_child(_cab_light)
	eyes = pl.eye
	DashDials.put(self, self, pl.dash + Vector3(0, 0.003, 0.007), 0.5)
	_dash = Label3D.new()
	_dash.font = UI.mono_font()
	_dash.font_size = 40
	_dash.pixel_size = 0.00092
	_dash.outline_size = 0
	_dash.modulate = Color(0.55, 0.92, 1.0)
	_dash.transform = TrashModels.readout(P).translated_local(Vector3(0, 0, 0.020))
	_dash.visibility_range_end = 3.0
	add_child(_dash)


func _racks() -> void:
	for k: String in RACK:
		var q: Array = RACK[k]
		var n := Node3D.new()
		n.position = q[0]
		n.rotation.y = q[1]
		add_child(n)
		_show[k] = n
		_fill(k)
		var room := grip(k)
		var size := room.size
		var mid := room.get_center()
		var u := Usable.make(self, mid, size, _name.bind(k), func() -> void: wanted.emit(k), _hint.bind(k))
		if k == "striper":
			# Its bucket is filled with one colour or the other.
			u.hold = 0.6
			u.second_hint = func() -> String: return "Fill it with %s" % ("yellow" if RoadHands.of(GameState.player).paint == "white" else "white")
			u.second = func() -> void:
				var h := RoadHands.of(GameState.player)
				h.paint = "yellow" if h.paint == "white" else "white"
				GameState.toast.emit("The striper holds %s now." % h.paint, "good")
	var pl := TrashModels.places(P)
	for e: float in [-1.0, 1.0]:
		Usable.make(self, Vector3(e * 1.10, 1.55, float(pl.front) + 0.56), Vector3(0.14, 1.5, 0.95), "Driver's door" if e < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
	Usable.make(self, Vector3(0, 1.22, 3.30), Vector3(0.86, 0.40, 0.34), func() -> String: return "Hot asphalt, %d F" % int(HOT_AT * 1.8 + 32.0) if hot else "The hot box is empty", func() -> void: wanted.emit("mix"), "Fill the shovel")
	Usable.make(self, Vector3(-1.02, 1.32, 2.40), Vector3(0.36, 0.44, 0.66), func() -> String: return "Arrow board: %s" % mode, turn_board, "Turn the switch")
	Usable.make(self, Vector3(-1.06, 1.62, -0.99), Vector3(0.30, 0.94, 0.16), "Scrap rack", func() -> void: wanted.emit("scrap"), "Hang it here")
	bins.append(Usable.make(self, Vector3(0.90, 1.40, 1.09), Vector3(0.50, 0.56, 0.40), "Supplies", func() -> void: GameState.open_bins.emit(), "See what's left"))


## Shows what is on its hook.
func _fill(k: String) -> void:
	var n: Node3D = _show[k]
	for c in n.get_children():
		c.free()
	match k:
		"cone":
			var at: Array[Transform3D] = []
			for i in mini(9, ceili(int(stock.cone) / 2.0)):
				at.append(Transform3D(Basis.IDENTITY, Vector3(0, i * 0.055, 0)))
			_many(n, WorkZone.cone_mesh(), at, 0.4)
		"ahead", "right", "onelane", "flagger", "merge":
			_rolls(n, "roll", int(stock[k]))
		"post":
			var at: Array[Transform3D] = []
			for i in 5:
				at.append(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.14 + i * 0.07, 0.02, 0)))
			_many(n, RoadModels.tool("post"), at, 0.3)
		"face":
			for i in 2:
				var f := RoadSign.face()
				f.transform = Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.FORWARD, 0.0), Vector3(-0.05 + i * 0.05, 0.0, 0)).scaled_local(Vector3(0.62, 0.62, 1))
				n.add_child(f)
		"wire":
			_mesh(n, RoadModels.tool("wire"), 0.3)
		"template":
			var at: Array[Transform3D] = []
			for i in 3:
				at.append(Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3(0.95, 1, 0.8)), Vector3(0, -0.04 + i * 0.03, 0)))
			_many(n, RoadModels.tool("template"), at, 0.3)
		_:
			_mesh(n, RoadModels.tool(k), 0.35)
	_near(n)


## Signs that are rolled up, side by side.
func _rolls(n: Node3D, what: String, count: int) -> void:
	var at: Array[Transform3D] = []
	for i in count:
		at.append(Transform3D(Basis.IDENTITY, Vector3(-0.09 + i * 0.17, 0, 0)))
	_many(n, ZoneModels.mesh(what), at, 0.3)


func _name(k: String) -> String:
	if holds().has(k):
		return "%s: %d on the truck" % [rack()[k][3], stock[k]]
	if k == "striper" and _show[k].visible:
		return "Line striper, %s" % RoadHands.of(GameState.player).paint
	return rack()[k][3] if _show[k].visible else "%s goes here" % rack()[k][3]


func _hint(k: String) -> String:
	var h := RoadHands.of(GameState.player)
	if h.held == k or (k == "shovel" and h.held == "shovel"):
		return "Put it back" if not holds().has(k) else ("Put them back" if h.count >= h.most(k) or stock[k] == 0 else "Take more")
	if h.held != "":
		return "Your hands are full"
	return "Take it down" if k in ["striper", "saw", "plate"] else "Take it"


func has(k: String) -> bool:
	return int(stock[k]) > 0 if holds().has(k) else _show[k].visible


## A tool leaves its hook, or comes back.
func out(k: String, gone: bool, n := 1) -> void:
	if holds().has(k):
		stock[k] = clampi(int(stock[k]) + (-n if gone else n), 0, holds()[k])
		_fill(k)
	elif not k in ["post", "face", "wire"]:
		_show[k].visible = not gone


func all_back() -> bool:
	for k: String in rack():
		if holds().has(k) and int(stock[k]) < int(holds()[k]) or not _show[k].visible:
			return false
	return true


func reset() -> void:
	stock = holds().duplicate()
	for k: String in rack():
		_show[k].visible = true
		if holds().has(k):
			_fill(k)


func turn_board() -> void:
	mode = MODES[(MODES.find(mode) + 1) % MODES.size()]
	_air.stream = TrashSounds.air()
	GameState.toast.emit({"off": "The board is off.", "caution": "Four corners flash: caution. For a street with one lane each way.", "left": "Arrow to the left: pass on the left.", "right": "Arrow to the right: pass on the right."}[mode], "info")


func _word(text: String, at: Vector3, turn: float, high: float, col := Color(0.95, 0.94, 0.90), font := 0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UI.sign_font(font)
	l.font_size = 96
	l.pixel_size = high / 68.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.rotation.y = turn
	l.visibility_range_end = 90.0
	add_child(l)


func _words() -> void:
	var pl := TrashModels.places(P)
	var ink := Color(0.10, 0.12, 0.14)
	Fleet.wear(self, 1.027, 1.0, float(pl.front) + 0.56, 0.92, -0.20)
	for e: float in [-1.0, 1.0]:
		_word(str(number), Vector3(e * 1.028, 1.32, float(pl.front) + 0.82), PI / 2.0 * e, 0.12, ink, 1)
		_word("STREETS", Vector3(e * 1.028, 1.20, float(pl.front) + 0.82), PI / 2.0 * e, 0.036, ink, 1)
	_word("DRUMHOLLIN  RoadHand", Vector3(0.94, 1.62, 2.45), PI / 2.0, 0.075, Color(0.96, 0.95, 0.92), 2)
	_word("KEEP BACK 200 FEET", Vector3(0, 0.735, 3.104), 0.0, 0.055)


# ---------------------------------------------------------------- driving

func set_cones(_on: bool) -> void:
	pass


func get_in(pl: Player) -> void:
	if RoadHands.of(pl).held != "":
		GameState.toast.emit("Your hands are full. Put it back on the truck.", "warn")
		return
	GameState.truck = self
	driver = pl
	pl.truck = self
	pl.face(0.0, -0.08)
	pl.collision_layer = 0
	pl.collision_mask = 0
	_engine.play()
	_air.play()
	_cab_light.visible = true


func get_out() -> void:
	if absf(speed) > 1.0:
		GameState.toast.emit("Stop first.", "warn")
		return
	var at := foot_at(beside)
	if at == Vector3.INF:
		return
	var pl := driver
	driver = null
	speed = 0.0
	_cab_light.visible = false
	pl.truck = null
	pl.collision_layer = 4
	pl.collision_mask = 3
	pl.global_position = at
	var look := -global_basis.z
	pl.face(atan2(-look.x, -look.z))
	_air.play()
	if mode == "off":
		_engine.stop()


func flat_out() -> float:
	return top_speed


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	_backing = gas < 0.0 and speed <= 0.05 and driver != null
	if driver == null and absf(speed) < 0.01:
		return
	var first := speed
	if brake:
		speed = move_toward(speed, 0.0, delta * 7.5)
	elif gas != 0.0 and signf(gas) != signf(speed) and absf(speed) > 0.4:
		speed = move_toward(speed, 0.0, delta * 6.0)
	elif gas != 0.0:
		var top := top_speed if gas > 0.0 else 3.6
		speed = move_toward(speed, gas * top, delta * 2.7 * (1.0 - 0.80 * clampf(absf(speed) / top, 0.0, 1.0)))
	else:
		speed = move_toward(speed, 0.0, delta * 0.9)
	_ground_says(delta, first)
	steer = move_toward(steer, turn * lerpf(0.66, 0.06, clampf(absf(speed) / 22.0, 0.0, 1.0)), delta * (0.9 if turn != 0.0 else 1.7))
	var yaw := foot.turned(speed / _wheelbase * tan(steer), speed)
	_basis_y += yaw * delta + skid.step(delta, gas, turn, yaw)
	var slip := yaw * float(axles[1])
	_settle(minf(1.0, delta * 9.0))
	velocity = -global_basis.z * speed - global_basis.x * (slip - skid.side)
	velocity.y = 0.0
	var was := global_position
	if speed != 0.0:
		move_and_slide()             # while it stands, a car that touches it would push it along
	global_position.y = _y
	var went := Vector2(global_position.x - was.x, global_position.z - was.z).length() / maxf(delta, 0.001)
	if went < velocity.length() * 0.6 and absf(speed) > 1.5:
		if absf(speed) > 3.0:
			lost = blow()
			GameState.toast.emit("You hit something.", "warn")
			GameState.deed.emit("bump", null, speed)
		speed *= 0.2
		skid.stop()
	spin -= speed * delta / tyre
	var behind := _back_wheels(-speed * delta / tyre)
	for w in _wheels:
		w.rotation = Vector3(spin, steer, 0) if w.get_meta("front") else Vector3(behind, 0, 0)
	_turning = 1 if turn > 0.1 else (2 if turn < -0.1 else 0)
	_braking = brake or speed == 0.0


func _settle(k: float) -> void:
	var yaw := Basis(Vector3.UP, _basis_y)
	var o := global_position
	var f0: float = axles[0]
	var f1: float = axles[1]
	var y0 := o.y + 1.4
	var a := _g(o + yaw * Vector3(track, 0, f0), y0)
	var b := _g(o + yaw * Vector3(-track, 0, f0), y0)
	var c := _g(o + yaw * Vector3(track, 0, f1), y0)
	var d := _g(o + yaw * Vector3(-track, 0, f1), y0)
	var front := (a + b) / 2.0
	var back := (c + d) / 2.0
	_y = lerpf(o.y, lerpf(front, back, -f0 / (f1 - f0)), k)
	var ahead := yaw * Vector3(0, 0, f0 - f1) + Vector3(0, front - back, 0)
	var side := yaw * Vector3(track * 2.0, 0, 0) + Vector3(0, (a - b + c - d) / 2.0, 0)
	_tilt = foot.shake(Basis.looking_at(ahead.normalized(), side.cross(ahead).normalized()))
	_y += foot.up * k
	global_basis = global_basis.orthonormalized().slerp(_tilt, k) if k < 1.0 else _tilt
	global_position.y = _y


func _process(delta: float) -> void:
	var dark := GameState.night > 0.1
	for l in _heads:
		l.visible = dark and driver != null
	_blink = fmod(_blink + delta, 1.2)
	var on := fmod(_blink, 0.6) < 0.3
	var live := driver != null or mode != "off"
	_glow("head", 5.0 if dark and driver else 0.0)
	_glow("tail", 1.6 if dark and live else 0.0)
	_glow("amber", 1.8 if dark and live else 0.0)
	_glow("brake", 5.0 if driver and _braking else 0.0)
	_glow("back", 4.0 if _backing else 0.0)
	_glow("left", 4.5 if on and (_turning == 1 or mode != "off") else 0.0)
	_glow("right", 4.5 if on and (_turning == 2 or mode != "off") else 0.0)
	var flash := mode != "off" and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.18
	_beacon.visible = mode != "off"
	_beacon.light_energy = 7.0 if flash else 0.0
	_glow("beacon", 8.0 if flash else 0.0)
	# Caution is the bar's two ends and the four corners; an arrow is a bar with a head.
	for i in _bulbs.size():
		var u: Array = _bulbs[i][1]
		var lit := false
		match mode:
			"left": lit = "left" in u
			"right": lit = "right" in u
			"caution": lit = _bulbs[i][2]
		_glow(_bulbs[i][0], (7.0 if dark else 11.0) if lit and _blink < 0.6 else 0.0)
	if live and not _engine.playing:
		_engine.play()
	elif not live and _engine.playing:
		_engine.stop()
	_engine.pitch_scale = 0.66 + absf(speed) / 21.0
	_engine.volume_db = -9.0 + minf(5.0, absf(speed) * 0.3)
	if _backing != _beep.playing:
		if _backing:
			_beep.play()
		else:
			_beep.stop()
	_steam.emitting = hot
	_cab_light.light_energy = lerpf(0.55, 0.06, GameState.night)
	if driver:
		_sit()
		_dash.text = "BOARD %s\nBOX %s" % [mode.to_upper(), "%d F" % int(HOT_AT * 1.8 + 32.0) if hot else "EMPTY"]


func _sit() -> void:
	var pl := driver
	# The eyes last: they go along when the player is moved.
	pl.global_position = global_position
	var b := global_basis * Basis(Vector3.UP, pl._yaw) * Basis(Vector3.RIGHT, pl._pitch)
	pl.cam.global_transform = Transform3D(b.orthonormalized(), to_global(seat().eye) + global_basis.y * 0.003 * sin(Time.get_ticks_msec() * 0.05))
	pl.target = null
	_rim.rotation = Vector3(-0.75, 0, 0)
	_rim.rotate_object_local(Vector3.BACK, smooth.steer * 6.5)
