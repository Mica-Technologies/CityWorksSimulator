class_name TowTruck
extends Truck
## A tow truck, driven like the city's other lorries. Behind the cab it is one of two things: a flatbed, whose bed slides
## back and tilts until its tail lies on the road, or a wrecker with a boom. Both have a winch and a wheel-lift, worked
## with the levers at either side, and lockers with everything else.

signal wanted(what: String)          # somebody reaches for something in a locker, or puts it back
signal careless(points: int, text: String)
signal moved(lever: String)          # a lever has been taken hold of
signal held_up(text: String)         # a lever does nothing, and why

const P := TowModels.P
const DECK := 512                    # the layer wheels feel the bed on
const PIVOT := Vector3(0, 1.0, 4.35)
const FAR := 3.4                     # how far back the bed slides
const STEEP := 24.0
const REACH_OUT := 2.0               # how far the wheel-lift reaches
const TOOLS := {
	"absorbent": [Vector3(0.88, 0.45, -0.49), 0.0, "Absorbent"], "skates": [Vector3(0.88, 0.45, -0.02), 0.0, "Skates"], "jack": [Vector3(0.88, 0.45, 0.45), 0.0, "Jack and wrench"],
	"jump": [Vector3(0.88, 0.45, 0.92), PI / 2.0, "Jump pack"], "can": [Vector3(0.88, 0.45, 1.39), 0.0, "Gas can"],
	"kit": [Vector3(-0.88, 0.45, 0.36), 0.0, "Lockout kit"], "triangle": [Vector3(-0.88, 0.45, 0.89), PI / 2.0, "Warning triangles"], "dolly": [Vector3(-0.88, 0.45, 1.42), 0.0, "Dollies"],
	"broom": [Vector3(0.98, 1.25, -1.03), 0.0, "Broom"], "cone": [Vector3(-0.92, 1.08, -1.0), 0.0, "Cones"],
}
const HOLDS := {"cone": 6, "triangle": 3}
const LEVERS := {
	"flatbed": [["slide", "Bed slide", "back", "forward", "red"], ["tilt", "Bed tilt", "up", "down", "yellow"], ["winch", "Winch", "in", "out", "black"], ["reach", "Wheel-lift reach", "out", "in", "blue"], ["lift", "Wheel-lift", "up", "down", "green"]],
	"wrecker": [["slide", "Boom length", "out", "in", "red"], ["tilt", "Boom", "up", "down", "yellow"], ["winch", "Winch", "in", "out", "black"], ["reach", "Wheel-lift reach", "out", "in", "blue"], ["lift", "Wheel-lift", "up", "down", "green"]],
}
const BY_HAND := 3.4                 # how near the levers somebody has to stand
## Worked beside the truck, held as long as the lever is: [its name in Keys.LIST, lever, way]. The light bar has none.
const KEYS := [["tow_slide_out", "slide", 1.0], ["tow_slide_in", "slide", -1.0], ["tow_tilt_up", "tilt", 1.0], ["tow_tilt_down", "tilt", -1.0], ["tow_winch_in", "winch", 1.0], ["tow_winch_out", "winch", -1.0], ["tow_reach_out", "reach", 1.0], ["tow_reach_in", "reach", -1.0], ["tow_lift_up", "lift", 1.0], ["tow_lift_down", "lift", -1.0], ["tow_lights", "", 0.0]]

var sort := "flatbed"
var slide := 0.0
var tilt := 0.0                      # degrees: the bed's, or the boom's
var reach_ := 0.0
var up := 0.42                       # the wheel-lift's height
var winch := TowWinch.new()
var bed := AnimatableBody3D.new()
var lights := false                  # the light bar
var work := false                    # the work lights at the back
var stock := {}
var levers := {}                     # lever -> way, while it is held
var cargo: Array[Casualty] = []      # what is on the bed or in the wheel-lift
var snag: Casualty                   # the car on the rope that something solid holds, until there is slack again
var _why := ""                       # what is said about it
var known: Array[Casualty] = []      # cars it may load
var number := 27
var hard := Vector3.ZERO             # how hard it speeds up and turns
var spin := 0.0
var _pivot := Node3D.new()
var _boom_in := Node3D.new()
var _bar := Node3D.new()
var _arms: MeshInstance3D
var _show := {}
var _lamps := {}
var _burns := {}                     # group of lamps -> its meshes
var _lit := {}
var _wheels: Array[Node3D] = []
var _rim := Node3D.new()
var _dash: Label3D
var _cab_light := OmniLight3D.new()
var _air := AudioStreamPlayer3D.new()
var _beep := AudioStreamPlayer3D.new()
var _pump := AudioStreamPlayer3D.new()
var _hit := AudioStreamPlayer3D.new()
var _spots: Array[SpotLight3D] = []
var _amber: Array[OmniLight3D] = []
var _held_u: Usable
var _hold_way := 0.0
var _keyed := ""                     # the key that holds it, when one does
var _blink := 0.0
var _turning := 0
var _braking := true
var _backing := false
var _was_v := Vector3.ZERO
var _was_at := Vector3.INF
var _wheelbase := 5.4
var _said := {}


static func make(what := "flatbed") -> TowTruck:
	var t := TowTruck.new()
	t.sort = what
	return t


func _ready() -> void:
	GameState.truck = self
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_priority = 10
	process_physics_priority = 5
	kind = "tow"
	whole = true
	stock = HOLDS.duplicate()
	if sort == "wrecker":
		number = 31
		tilt = 12.0
	var c := TowModels.cab()
	_mesh(self, c[0], 0.3)
	_mesh(self, c[1], -1.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var room := _mesh(self, c[2], 0.12)
	room.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.set_instance_shader_parameter("indoors", 1.0)
	_mesh(self, TowModels.frame(sort), 0.45)
	var pl := TrashModels.places(P)
	_rim.position = pl.rim
	_rim.basis = Basis(Vector3.RIGHT, -0.75)
	add_child(_rim)
	_mesh(_rim, TrashModels.steering(), 0.1)
	for i in 2:
		for e: float in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(e * (1.16 - 0.155), TrashModels.TYRE, P.axles[i])
			w.set_meta("front", i == 0)
			add_child(w)
			var mi := _mesh(w, TrashModels.wheel(i == 1), 0.6)
			if e < 0.0:
				mi.rotation.y = PI
			_wheels.append(w)
	_solids()
	_back()
	_lights()
	_racks()
	_controls()
	_words()
	_engine.stream = Sounds.motor()
	_engine.unit_size = 6.0
	_engine.max_distance = 80.0
	_engine.position = Vector3(0, 1.0, -3.0)
	add_child(_engine)
	for q: Array in [[_air, TrashSounds.air(), Vector3.ZERO], [_beep, TrashSounds.reverse(), Vector3(0, 1, 4)], [_pump, TrashSounds.pump(), Vector3(0, 0.9, 1)], [_hit, TrashSounds.clang(), Vector3(0, 1, 4)]]:
		q[0].stream = q[1]
		q[0].unit_size = 5.0
		q[0].max_distance = 70.0
		q[0].position = q[2]
		add_child(q[0])
	RoadTruck._near(self)
	_mesh(self, TowModels.far(sort), 0.4).visibility_range_begin = RoadTruck.AWAY
	_mesh(bed if sort == "flatbed" else _pivot, TowModels.far("bed" if sort == "flatbed" else "boom"), 0.4).visibility_range_begin = RoadTruck.AWAY
	add_child(winch)
	RoadTruck._near(winch)
	winch.drum = drum
	winch.roller = func() -> Array: return [bed.global_transform, TowModels.LONG - 0.02, 0.03] if sort == "flatbed" else []
	_pose()


func _mesh(parent: Node3D, m: Mesh, dirt: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)
	if dirt >= 0.0:
		mi.set_instance_shader_parameter("dirt", dirt)
	return mi


func _solids() -> void:
	var list := [[Vector3(0, 1.55, -3.05), Vector3(2.1, 2.0, 2.1)], [Vector3(0, 1.75, -1.85), Vector3(2.06, 1.9, 1.35)], [Vector3(0, 0.70, 1.72), Vector3(1.24, 0.56, 5.2)]]
	if sort == "wrecker":
		list.append([Vector3(0, 1.4, 1.4), Vector3(2.3, 0.75, 4.6)])
	for q: Array in list:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


## The part behind the cab that moves.
func _back() -> void:
	_pivot.position = PIVOT if sort == "flatbed" else Vector3(0, 1.62, 0.45)
	add_child(_pivot)
	bed.sync_to_physics = false
	bed.collision_layer = 2 | DECK if sort == "flatbed" else 0
	bed.collision_mask = 0
	_pivot.add_child(bed)
	if sort == "flatbed":
		_mesh(bed, TowModels.bed(), 0.5)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(2.34, 0.10, TowModels.LONG)
		cs.shape = b
		cs.position = Vector3(0, -0.05, TowModels.LONG / 2.0)
		bed.add_child(cs)
		bed.set_meta("deck", bed)
		bed.set_meta("long", TowModels.LONG)
		add_collision_exception_with(bed)
	else:
		_mesh(_pivot, TowModels.boom(false), 0.3)
		_pivot.add_child(_boom_in)
		_mesh(_boom_in, TowModels.boom(true), 0.3)
	add_child(_bar)
	_mesh(_bar, TowModels.bar(false), 0.5)
	_arms = _mesh(_bar, TowModels.bar(true), 0.3)
	_arms.visible = false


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


## Sets how bright a group of lamps is. As on the road trucks, only those that burn are drawn far away.
func _glow(group: String, v: float) -> void:
	if _lit.get(group, -1.0) == v:
		return
	_lit[group] = v
	(_lamps[group] as StandardMaterial3D).emission_energy_multiplier = v
	for mi: MeshInstance3D in _burns[group]:
		mi.visibility_range_end = 0.0 if v > 0.0 else RoadTruck.AWAY + 3.0


func _lights() -> void:
	var lit := RoadModels.light_up(self, _lamps)
	for g: String in lit:
		_burns[g] = [lit[g]]
	for e: float in [-1.0, 1.0]:
		var side := "left" if e < 0.0 else "right"
		for q: Array in [["brake", 1.02], [side, 0.88], ["back", 0.74], ["tail", 0.60]]:
			_lamp(q[0], Vector3(e * float(q[1]), 0.67, 4.365), Vector3.BACK, 0.05)
		_lamp("work", Vector3(e * 0.62, 2.50, -1.14), Vector3.BACK, 0.07)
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
		var w := SpotLight3D.new()
		w.position = Vector3(e * 0.62, 2.50, -1.10)
		w.rotation_degrees = Vector3(-20.0, 180.0, 0)
		w.spot_range = 22.0
		w.spot_angle = 52.0
		w.light_energy = 9.0
		w.light_color = Color(0.95, 0.97, 1.0)
		w.visible = false
		add_child(w)
		_spots.append(w)
	# The light bar: a long amber lens in two halves.
	for i in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.24, 0.02)
		m.roughness = 0.1
		m.emission_enabled = true
		m.emission = Color(1.0, 0.45, 0.03)
		m.emission_energy_multiplier = 0.0
		_lamps["bar%d" % i] = m
		var e := -1.0 if i == 0 else 1.0
		var s := Solid.new()
		s.box(Vector3(e * 0.36, 0, 0), Vector3(0.34, 0.055, 0.13), "white", 0.03, 2)
		var mi := MeshInstance3D.new()
		mi.mesh = s.mesh(m)
		mi.position = Vector3(0, 2.80, -1.55)
		add_child(mi)
		_burns["bar%d" % i] = [mi]
		var l := OmniLight3D.new()
		l.position = Vector3(e * 0.6, 3.0, -1.55)
		l.omni_range = 16.0
		l.light_color = Color(1.0, 0.55, 0.08)
		l.visible = false
		add_child(l)
		_amber.append(l)
	var f := Solid.new()
	f.span(Vector3(-0.72, 2.66, -1.68), Vector3(0.72, 2.745, -1.42), "trim", 0.01)
	f.node(self, 0.2)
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


# ---------------------------------------------------------------- lockers and levers

func _racks() -> void:
	for k: String in TOOLS:
		var q: Array = TOOLS[k]
		var n := Node3D.new()
		n.position = q[0]
		n.rotation.y = q[1]
		if k == "broom":
			n.rotation.x = PI / 2.0
		add_child(n)
		_show[k] = n
		_fill(k)
		var tall: bool = k in ["broom", "cone"]
		var mid: Vector3 = q[0] + Vector3(signf(q[0].x) * 0.10, 0.25 if not tall else 0.35, 0)
		Usable.make(self, mid, Vector3(0.46, 0.50, 0.42) if not tall else Vector3(0.44, 1.10, 0.20), _name.bind(k), func() -> void: wanted.emit(k), _hint.bind(k))
	var pl := TrashModels.places(P)
	for e: float in [-1.0, 1.0]:
		Usable.make(self, Vector3(e * 1.10, 1.55, float(pl.front) + 0.56), Vector3(0.14, 1.5, 0.95), "Driver's door" if e < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
	var sw := Usable.make(self, Vector3(-1.05, 1.45, -1.32), Vector3(0.16, 0.36, 0.26), func() -> String: return "Light bar: %s. Work lights: %s" % ["on" if lights else "off", "on" if work else "off"], func() -> void: switch("bar"), "Light bar on or off")
	sw.second = func() -> void: switch("work")
	sw.second_hint = "Work lights"
	Usable.make(self, Vector3(1.05, 1.55, -1.32), Vector3(0.16, 0.60, 0.30), "Hi-vis vest", func() -> void: wanted.emit("vest"), "Put it on, or hang it up")
	_show.vest = _mesh(self, TowModels.tool("vest"), 0.1)
	_show.vest.position = Vector3(1.05, 1.28, -1.32)
	Usable.make(self, _bar.position, Vector3(2.5, 0.40, 0.7), _bar_name, func() -> void: wanted.emit("arms"), _bar_hint).name = "Bar"
	var hk := Usable.make(bed, Vector3(0, 0.22, 0.42), Vector3(0.70, 0.44, 0.44), _hook_name, func() -> void: wanted.emit("hook"), _hook_hint)
	hk.reach = 4.2
	hk.name = "Hook"
	bins.append(Usable.make(self, Vector3(1.0, 0.72, 2.0), Vector3(0.3, 0.3, 0.3), "Supplies", func() -> void: GameState.open_bins.emit(), "See what's left"))


func switch(what: String) -> void:
	if what == "bar":
		lights = not lights
	else:
		work = not work
	_air.play()


func _hook_name() -> String:
	return "Winch hook" if winch.state != "home" else "Winch hook, on the drum"


func _hook_hint() -> String:
	return {"home": "Pull it out", "hand": "Hang it back up", "on": "It's on the car"}[winch.state]


func _bar_name() -> String:
	return "Wheel-lift"


func _bar_hint() -> String:
	return "Take the arms off" if _arms.visible else "Close the arms around the tires"


func _controls() -> void:
	for e: float in [-1.0, 1.0]:
		var list: Array = LEVERS[sort]
		for i in list.size():
			var q: Array = list[i]
			_lever(Vector3(e * 1.12, 0.84, 3.06 + i * 0.15), Vector3(e, 0, 0), q)
		Usable.make(self, Vector3(e * 1.14, 0.70, 3.36), Vector3(0.10, 0.07, 0.40), func() -> String: return "Winch clutch: %s" % ("free" if winch.free else "engaged"), func() -> void:
			winch.free = not winch.free
			_air.play(), "Let the drum spin, or lock it")


func _lever(at: Vector3, out: Vector3, q: Array) -> void:
	var s := Solid.new()
	s.turned(Vector3.ZERO, out, [Vector2(0.028, 0.0), Vector2(0.022, 0.018), Vector2(0.0, 0.02)], "trim", 14)
	s.rod(Vector3.ZERO, out * 0.12, 0.007, "steel", 8)
	s.turned(out * 0.13, out, [Vector2(0.0, -0.022), Vector2(0.018, -0.012), Vector2(0.021, 0.0), Vector2(0.018, 0.012), Vector2(0.0, 0.022)], q[4], 14)
	var n := s.node(self, 0.05)
	n.position = at
	for e: float in [1.0, -1.0]:
		var u := Usable.make(self, at + out * 0.07 + Vector3(0, 0.05 * e, 0), Vector3(0.16, 0.095, 0.10), "%s: %s" % [q[1], q[2] if e > 0.0 else q[3]], Callable(), func() -> String: return "Hold to move it, or hold %s" % Keys.title(key(q[0], e)))
		u.info = {"lever": q[0], "way": e, "stick": n, "side": out.x}
		u.act = _take.bind(u)
		u.name = "%s_%s_%s" % [q[0], "a" if e > 0.0 else "b", "right" if out.x > 0.0 else "left"]


func _take(u: Usable) -> void:
	if driver:
		return
	let_go()
	_held_u = u
	_hold_way = u.info.way
	moved.emit(u.info.lever)
	pull(u.info.lever, u.info.way)


## A lever is held one way or the other, or let go.
func pull(lever: String, way: float) -> void:
	if way == 0.0:
		levers.erase(lever)
	else:
		levers[lever] = way


func let_go() -> void:
	if _held_u:
		pull(_held_u.info.lever, 0.0)
		(_held_u.info.stick as Node3D).rotation.z = 0.0
	_held_u = null
	_keyed = ""


## The name of the key for a lever and a way.
static func key(what: String, way: float) -> String:
	for q: Array in KEYS:
		if q[1] == what and q[2] == way:
			return q[0]
	return ""


## The levers have keys as well, for whoever stands beside them. They work the set on that side of the truck.
func _unhandled_input(e: InputEvent) -> void:
	var pl := GameState.player
	if not e is InputEventKey or not e.pressed or e.echo or GameState.truck != self or pl == null or pl.frozen:
		return
	for q: Array in KEYS:
		if not e.is_action(q[0]):
			continue
		if q[1] == "":
			if driver or pl.global_position.distance_to(global_position) < 7.0:
				switch("bar")
		elif driver == null:
			var u := lever(q[1], q[2], signf(to_local(pl.global_position).x))
			if pl.global_position.distance_to((u.info.stick as Node3D).global_position) < BY_HAND:
				_take(u)
				_keyed = q[0]
		return


## The lever by its name and way, on one side of the truck.
func lever(what: String, way: float, side := 1.0) -> Usable:
	return get_node("%s_%s_%s" % [what, "a" if way > 0.0 else "b", "right" if side > 0.0 else "left"])


func _fill(k: String) -> void:
	var n: Node3D = _show[k]
	for c in n.get_children():
		c.free()
	if k == "cone":
		for i in int(stock.cone):
			var c := WorkZone.cone()
			c.position.y = i * 0.055
			n.add_child(c)
	else:
		for i in int(stock.get(k, 1)):
			_mesh(n, TowModels.tool(k), 0.3).position.z = i * 0.06
	RoadTruck._near(n)


func _name(k: String) -> String:
	if HOLDS.has(k):
		return "%s: %d on the truck" % [TOOLS[k][2], stock[k]]
	return TOOLS[k][2] if _show[k].visible else "%s: put it here" % TOOLS[k][2]


func _hint(k: String) -> String:
	var h := TowHands.of(GameState.player)
	if h.held == k:
		return "Put it back"
	return "Take it" if h.held == "" else "Your hands are full"


func has(k: String) -> bool:
	return int(stock[k]) > 0 if HOLDS.has(k) else _show[k].visible


func take_out(k: String, gone: bool, n := 1) -> void:
	if HOLDS.has(k):
		stock[k] = clampi(int(stock[k]) + (-n if gone else n), 0, HOLDS[k])
		_fill(k)
	else:
		_show[k].visible = not gone


func all_back() -> bool:
	for k: String in TOOLS:
		if HOLDS.has(k) and int(stock[k]) < int(HOLDS[k]) or not _show[k].visible:
			return false
	return true


## Everything in its place, and nothing on it.
func reset() -> void:
	stock = HOLDS.duplicate()
	for k: String in TOOLS:
		_show[k].visible = true
		if HOLDS.has(k):
			_fill(k)
	_show.vest.visible = true
	cargo.clear()
	known.clear()
	let_go()
	levers.clear()
	winch.home()
	slide = 0.0
	tilt = 0.0 if sort == "flatbed" else 12.0
	reach_ = 0.0
	up = 0.42
	_arms.visible = false
	lights = false
	work = false
	_pose()


func _words() -> void:
	var pl := TrashModels.places(P)
	var ink := Color(0.42, 0.05, 0.04)
	var name_ := Maps.agency("tow", "Towing company").to_upper()
	for e: float in [-1.0, 1.0]:
		for q: Array in [[name_.get_slice(" ", 0), 1.46, 0.10], [name_.substr(name_.find(" ") + 1), 1.34, 0.062], ["ON CALL DAY AND NIGHT", 1.24, 0.036], [str(number), 1.08, 0.10]]:
			var l := Label3D.new()
			l.text = q[0]
			l.font = UI.sign_font(0)
			l.font_size = 96
			l.pixel_size = float(q[2]) / 68.0
			l.modulate = ink
			l.outline_size = 0
			l.shaded = true
			l.double_sided = false
			l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
			l.position = Vector3(e * 1.028, q[1], float(pl.front) + 0.56)
			l.rotation.y = PI / 2.0 * e
			l.visibility_range_end = 90.0
			add_child(l)


# ---------------------------------------------------------------- the machinery

func drum() -> Vector3:
	return bed.global_transform * Vector3(0, 0.24, 0.30) if sort == "flatbed" else _boom_in.global_transform * Vector3(0, -0.07, 3.28)


## The middle of the wheel-lift's bar, where an axle goes. Its -Z looks to the front of the truck.
func bar() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(0, up, 4.70 + reach_))


func stowed() -> bool:
	return (sort != "flatbed" or slide < 0.05 and tilt < 0.4) and (lifted() != null or reach_ < 0.05 and up > 0.25)


## The bed is flat and home, whatever the wheel-lift does.
func flat() -> bool:
	return sort != "flatbed" or slide < 0.05 and tilt < 0.4


func aboard() -> Casualty:
	for c in cargo:
		if is_instance_valid(c) and c.where == "bed":
			return c
	return null


func lifted() -> Casualty:
	for c in cargo:
		if is_instance_valid(c) and c.where == "lift":
			return c
	return null


## The tail of the bed lies on the road.
func down_() -> bool:
	return _tail_room() < 0.05


func _tail_room() -> float:
	var t := bed.global_transform * Vector3(0, -0.02, TowModels.LONG)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(t + Vector3(0, 1.0, 0), t - Vector3(0, 3.0, 0), 1))
	return t.y - hit.position.y if not hit.is_empty() else 3.0


## Lets the winch and the bed at a car. They pass through it otherwise.
func know(c: Casualty) -> void:
	if c in known:
		return
	known.append(c)
	bed.add_collision_exception_with(c.car)


func forget(c: Casualty) -> void:
	known.erase(c)
	cargo.erase(c)
	if is_instance_valid(c) and is_instance_valid(c.car):
		bed.remove_collision_exception_with(c.car)
		remove_collision_exception_with(c.car)


func _physics_process(delta: float) -> void:
	super(delta)
	_machines(delta)
	var v := (global_position - _was_at) / delta if _was_at != Vector3.INF and _was_at.distance_to(global_position) < 4.0 else Vector3.ZERO
	_was_at = global_position
	hard = hard.lerp((v - _was_v) / delta, minf(1.0, delta * 8.0)).limit_length(12.0)
	_was_v = v
	bed.set_meta("speed", v)
	for c in known:
		if not is_instance_valid(c) or not is_instance_valid(c.car):
			continue
		c.push = hard
		var mine := c.where != "road" or winch.on == c
		if mine and not c in cargo and c.where != "road":
			cargo.append(c)
			_bang("thud")
		elif c.where == "road":
			cargo.erase(c)
		if mine != c.has_meta("mine"):
			if mine:
				add_collision_exception_with(c.car)
				c.set_meta("mine", true)
			else:
				remove_collision_exception_with(c.car)
				c.remove_meta("mine")
		if c.where == "road" and not c.scraped and sort == "flatbed" and rad_to_deg(asin(clampf(bed.global_basis.z.normalized().dot(Vector3.DOWN), -1.0, 1.0))) > float(c.sort_()[4]) and c.wheels.any(func(w: Dictionary) -> bool: return w.on == bed):
			c.scraped = true
			_bang("clang")
	var l := lifted()
	if l:
		if l.tow(bar().origin, _ground, v.length() * delta, global_basis.z) and speed < -0.2:
			speed = move_toward(speed, 0.0, delta * 9.0)
			_stop("The car behind you is folding up against the truck. Pull ahead to straighten it out.")


func _ground(p: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), p - Vector3(0, 3.0, 0), 1))
	return hit.position.y if not hit.is_empty() else p.y


func _stop(text: String) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_said.get(text, -9999)) > 4000:
		_said[text] = now
		held_up.emit(text)


func _machines(delta: float) -> void:
	var on := not levers.is_empty()
	winch.way = -float(levers.get("winch", 0.0))
	if winch.way != 0.0 and winch.free:
		winch.way = 0.0
		_stop("The clutch is out. Lock the drum first.")
	if winch.way < 0.0 and winch.state == "on" and winch.on.where == "road" and sort == "flatbed" and (tilt < 1.0 or not down_()):
		var h := bed.global_transform.affine_inverse() * winch.hook_at()
		if h.z < TowModels.LONG + 1.6 and h.z > 0.0:
			winch.way = 0.0
			_stop("It's right behind the bed. That's as close as it can come while the bed is up.")
	if winch.way > 0.0 or winch.state != "on" or snag != winch.on:
		snag = null
	if winch.way < 0.0 and winch.state == "on":
		# Once stopped it stays so until some rope is let out, or it would creep on in jerks.
		if snag == null and _caught(winch.on):
			snag = winch.on
			_why = "The car is caught on something solid. Let some rope out, then move the truck so it comes out clear of it."
		elif snag == null and beside(winch.on):
			snag = winch.on
			_why = "One wheel is on the bed and the other is beside it. Any farther and it tips over. Let some rope out, then line the truck up with the car."
		if snag != null:
			winch.way = 0.0
			_stop(_why)
	if levers.has("slide"):
		var w: float = levers.slide
		if sort == "flatbed" and tilt > 1.0 and w > 0.0 and down_():
			_stop("The tail is on the road. Raise it before you slide it farther.")
		elif sort == "flatbed" and w > 0.0 and _against() != null:
			_stop("The bed would hit the car. Pull the truck ahead a little.")
		else:
			slide = clampf(slide + w * 0.36 * delta, 0.0, FAR if sort == "flatbed" else 2.0)
			_nudge()
	if levers.has("tilt"):
		var w: float = levers.tilt
		if sort == "wrecker":
			tilt = clampf(tilt + w * 5.0 * delta, 4.0, 46.0)
		elif w > 0.0 and slide < 1.4:
			_stop("Slide the bed back first, or it hits the frame.")
		elif w > 0.0 and down_():
			_stop("The tail is on the road.")
		else:
			tilt = clampf(tilt + w * 2.6 * delta, 0.0, STEEP)
			_nudge()
	if levers.has("reach"):
		reach_ = clampf(reach_ + float(levers.reach) * 0.4 * delta, 0.0, REACH_OUT) if lifted() == null else reach_
		if lifted():
			_stop("There's a car in the wheel-lift.")
	if levers.has("lift"):
		var w: float = levers.lift
		up = clampf(up + w * 0.16 * delta, 0.07, 0.55)
		_lift(w)
	_pose()
	if on and not _pump.playing:
		_pump.play()
	elif not on and _pump.playing:
		_pump.stop()
	if absf(speed) > 1.6 and driver:
		if not flat():
			careless.emit(10, "Drove with the bed out")
		elif sort == "flatbed" and lifted() == null and reach_ > 0.1:
			careless.emit(4, "Drove with the wheel-lift out")


## Whether the rope pulls a car against a parked car, a pole or a wall. More pull would only bend something.
func _caught(c: Casualty) -> bool:
	if c.where != "road" or winch.tension < 14000.0 or c.car.linear_velocity.length() > 0.05:
		return false
	return c.car.get_colliding_bodies().any(func(b: Node) -> bool: return b is StaticBody3D and b.has_meta("boxes"))


## Whether a car comes up with one front wheel on the bed and the other low beside it. A wheel that rides on the edge is fine.
func beside(c: Casualty) -> bool:
	if sort != "flatbed" or c.where != "road" or c.over():
		return false
	var up := -INF
	var low := Vector3.INF
	for w in c.wheels:
		if not w.front:
			continue
		var p := bed.to_local(c.car.to_global(w.at))
		if Casualty.decked(w):
			up = maxf(up, p.y)
		elif absf(p.x) > 1.0:
			low = p
	if not is_finite(up) or not low.is_finite():
		return false
	# Measured: one that gets up over the edge hangs 23 cm at most, and is up before it is a meter and a half in.
	return up - low.y > 0.26 or up - low.y > 0.15 and low.z < TowModels.LONG - 1.7


## The car right behind the tail that the bed would be pushed into, or null.
func _against() -> Casualty:
	var tail := bed.position.z + _pivot.position.z + TowModels.LONG
	for c in known:
		if not is_instance_valid(c) or not is_instance_valid(c.car) or c.where != "road" or winch.on == c or c.wheels.any(Casualty.decked):
			continue
		for e: float in [-1.0, 1.0]:
			for x: float in [-0.9, 0.9]:
				var p := to_local(c.car.to_global(Vector3(x, 0.5, e * c.half())))
				if absf(p.x) < 1.2 and p.z > tail - 2.0 and p.z < tail + 0.12:
					return c
	return null


## A car that stands part way on the bed is moved by it.
func _nudge() -> void:
	for c in known:
		if is_instance_valid(c) and c.where == "road" and c.car.freeze and c.car.global_position.distance_to(bed.global_transform * Vector3(0, 0, 4.0)) < 6.0:
			c.wake()


func _lift(w: float) -> void:
	var l := lifted()
	if l and up < 0.10 and w < 0.0:
		l.let_down()
		cargo.erase(l)
		_bang("thud")
	elif l == null and w > 0.0 and _arms.visible and up > 0.16 and up < 0.30:
		for c in known:
			if is_instance_valid(c) and c.where == "road" and not c.over():
				var q := c.meets(bar())
				if q[0] < 0.60 and q[2] < 28.0:
					c.lift(q[1])
					cargo.append(c)
					_bang("clang")
					return


## Whether the bar stands under an axle, ready for its arms: the car, or null.
func under() -> Casualty:
	if up > 0.22:
		return null
	for c in known:
		if is_instance_valid(c) and c.where == "road" and not c.over():
			var q := c.meets(bar())
			if q[0] < 0.60 and q[2] < 28.0:
				return c
	return null


func arms(on: bool) -> void:
	_arms.visible = on
	_bang("clang", -8.0)


func armed() -> bool:
	return _arms.visible


func _bang(what: String, db := -2.0) -> void:
	_hit.stream = TrashSounds.clang() if what == "clang" else TrashSounds.thud()
	_hit.volume_db = db
	_hit.play()


func _pose() -> void:
	if sort == "flatbed":
		_pivot.rotation.x = deg_to_rad(tilt)
		bed.position = Vector3(0, 0.16, -5.30 + slide)
	else:
		_pivot.rotation.x = deg_to_rad(-tilt)
		_boom_in.position.z = slide
		bed.position = Vector3(0, -0.3, 3.0 + slide)
	_bar.position = Vector3(0, up, 4.70 + reach_)
	if has_node("Bar"):
		(get_node("Bar") as Node3D).position = _bar.position


## A car half way onto it stays where it is. One that is all the way on the bed, or in the wheel-lift, comes along.
func stays() -> String:
	if winch.state == "hand":
		return "The winch rope is still out. Put the hook back first."
	if winch.state == "on" and winch.on.where == "road":
		return "The hook is still on the car. Take it off first."
	return "" if stowed() else ("Bring the bed home first." if sort == "flatbed" and not flat() else "Bring the wheel-lift home first.")


func lightness() -> float:
	return 0.3 if cargo.is_empty() else 0.12


func needs_behind() -> float:
	return _needs() + (5.0 if lifted() else 0.0)


func goes_along() -> Array[RID]:
	var out: Array[RID] = []
	for c in cargo:
		if is_instance_valid(c) and is_instance_valid(c.car):
			out.append(c.car.get_rid())
	return out


## After it was set down somewhere else.
func put(at: Vector3, heading: Vector3) -> void:
	super(at, heading)
	_was_at = Vector3.INF
	_was_v = Vector3.ZERO
	hard = Vector3.ZERO
	force_update_transform()
	var l := lifted()
	if l:
		l.follow(bar(), _ground)


# ---------------------------------------------------------------- driving

func set_cones(_on: bool) -> void:
	pass


func get_in(pl: Player) -> void:
	if TowHands.of(pl).held != "":
		GameState.toast.emit("Your hands are full. Put that back first.", "warn")
		return
	if winch.state == "hand" or winch.state == "on" and winch.on.where == "road":
		GameState.toast.emit("The winch rope is still out." if winch.state == "hand" else "The hook is still on the car.", "warn")
		return
	let_go()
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
	var at := foot_at(Vector3(-1.75, 0, float(TrashModels.places(P).front) + 0.6))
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


func flat_out() -> float:
	return 24.0 if cargo.is_empty() else 20.0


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
		var top := (24.0 if cargo.is_empty() else 20.0) if gas > 0.0 else 3.0
		speed = move_toward(speed, gas * top, delta * (2.7 if cargo.is_empty() else 2.1) * (1.0 - 0.80 * clampf(absf(speed) / top, 0.0, 1.0)))
	else:
		speed = move_toward(speed, 0.0, delta * 0.9)
	_ground_says(delta, first)
	steer = move_toward(steer, turn * lerpf(0.66, 0.06, clampf(absf(speed) / 22.0, 0.0, 1.0)), delta * (0.9 if turn != 0.0 else 1.7))
	var yaw := foot.turned(speed / _wheelbase * tan(steer), speed)
	_basis_y += yaw * delta + skid.step(delta, gas, turn, yaw)
	var slip := yaw * float(P.axles[1])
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
	spin -= speed * delta / TrashModels.TYRE
	var behind := _back_wheels(-speed * delta / TrashModels.TYRE)
	for w in _wheels:
		w.rotation = Vector3(spin, steer, 0) if w.get_meta("front") else Vector3(behind, 0, 0)
	_turning = 1 if turn > 0.1 else (2 if turn < -0.1 else 0)
	_braking = brake or speed == 0.0


func _settle(k: float) -> void:
	var yaw := Basis(Vector3.UP, _basis_y)
	var o := global_position
	var f0: float = P.axles[0]
	var f1: float = P.axles[1]
	var y0 := o.y + 1.4
	var a := _g(o + yaw * Vector3(0.95, 0, f0), y0)
	var b := _g(o + yaw * Vector3(-0.95, 0, f0), y0)
	var c := _g(o + yaw * Vector3(0.95, 0, f1), y0)
	var d := _g(o + yaw * Vector3(-0.95, 0, f1), y0)
	var front := (a + b) / 2.0
	var back := (c + d) / 2.0
	_y = lerpf(o.y, lerpf(front, back, -f0 / (f1 - f0)), k)
	var ahead := yaw * Vector3(0, 0, f0 - f1) + Vector3(0, front - back, 0)
	var side := yaw * Vector3(1.9, 0, 0) + Vector3(0, (a - b + c - d) / 2.0, 0)
	_tilt = foot.shake(Basis.looking_at(ahead.normalized(), side.cross(ahead).normalized()))
	_y += foot.up * k
	global_basis = global_basis.orthonormalized().slerp(_tilt, k) if k < 1.0 else _tilt
	global_position.y = _y


func _process(delta: float) -> void:
	if _held_u:
		var stick: Node3D = _held_u.info.stick
		var down := (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("use")) and not GameState.player.frozen
		if GameState.automated:
			down = _held_u.info.get("keep", false)
		if _keyed != "":
			down = Input.is_action_pressed(_keyed) and not GameState.player.frozen
		if not down or GameState.player.global_position.distance_to(stick.global_position) > BY_HAND:
			let_go()
		else:
			stick.rotation.z = lerpf(stick.rotation.z, 0.35 * _hold_way * signf(_held_u.info.side), 0.3)
	var dark := GameState.night > 0.1
	for l in _heads:
		l.visible = dark and driver != null
	_blink = fmod(_blink + delta, 1.2)
	var half := fmod(_blink, 0.6) < 0.3
	var live := driver != null or lights or not levers.is_empty()
	_glow("head", 5.0 if dark and driver else 0.0)
	_glow("tail", 1.6 if dark and live else 0.0)
	_glow("amber", 1.8 if dark and live else 0.0)
	_glow("brake", 5.0 if driver and _braking else 0.0)
	_glow("back", 4.0 if _backing else 0.0)
	_glow("left", 4.5 if half and (_turning == 1 or lights) else 0.0)
	_glow("right", 4.5 if half and (_turning == 2 or lights) else 0.0)
	_glow("work", 6.0 if work else 0.0)
	for l in _spots:
		l.visible = work
	var t := Time.get_ticks_msec() / 1000.0
	for i in 2:
		var on := lights and (fmod(t + i * 0.4, 0.8) < 0.34 if GameState.reduce_flashing else fmod(t + i * 0.4, 0.8) < 0.30 and fmod(t * 8.0, 1.0) < 0.6)
		_glow("bar%d" % i, 8.0 if on else 0.0)
		_amber[i].visible = lights
		_amber[i].light_energy = (6.0 if GameState.night > 0.2 else 2.0) if on else 0.0
	if live and not _engine.playing:
		_engine.play()
	elif not live and _engine.playing:
		_engine.stop()
	_engine.pitch_scale = 0.66 + absf(speed) / 21.0 + (0.18 if not levers.is_empty() else 0.0)
	_engine.volume_db = -9.0 + minf(5.0, absf(speed) * 0.3)
	if _backing != _beep.playing:
		if _backing:
			_beep.play()
		else:
			_beep.stop()
	_cab_light.light_energy = lerpf(0.55, 0.06, GameState.night)
	if driver:
		_sit()
		_dash.text = "%s\nLIGHTS %s" % ["BED OUT" if not flat() else ("LOADED" if not cargo.is_empty() else "EMPTY"), "ON" if lights else "OFF"]


func _sit() -> void:
	var pl := driver
	# The eyes last: they go along when the player is moved.
	pl.global_position = global_position
	var b := global_basis * Basis(Vector3.UP, pl._yaw) * Basis(Vector3.RIGHT, pl._pitch)
	pl.cam.global_transform = Transform3D(b.orthonormalized(), to_global(TrashModels.places(P).eye) + global_basis.y * 0.003 * sin(Time.get_ticks_msec() * 0.05))
	pl.target = null
	_rim.rotation = Vector3(-0.75, 0, 0)
	_rim.rotate_object_local(Vector3.BACK, smooth.steer * 6.5)
