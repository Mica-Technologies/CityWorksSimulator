class_name PlowTruck
extends RoadTruck
## The snow and ice truck: the road crew's cab and frame with a blade in front, a wing on the right, a scraper underneath, a
## hopper of salt with a spinner, and tanks of brine. It drives like the other trucks of the yard, but on the snow that is
## there: what its tyres hold is what SnowField says. As it rolls it works on the cells of the street under it.

signal jolted(what: String, how_fast: float)       # the blade has met something: "casting", "mailbox"
signal emptied

const HOPPER := 4000.0               # pounds
const TANK := 300.0                  # gallons of brine
const RATES := [100, 200, 300, 400, 500]     # pounds of salt to a mile of lane
const BRINE := 40.0                  # gallons to a mile of lane, and 2.3 pounds of salt in each
const NOSE := -5.05                  # where the blade is
const TURN := 0.52                   # how far the blade swings, radians
const PLOWS := 15.6                  # 35 mph: faster than this a blade throws snow over everything
## [its name in Keys.LIST, the lever or switch, words]
const KEYS := [["plow_blade", "blade", "Blade down, up"], ["plow_press", "press", "Down pressure"], ["plow_left", "left", "Throw left"], ["plow_right", "right", "Throw right"], ["plow_wing", "wing", "Wing"], ["plow_scraper", "scraper", "Scraper"],
	["plow_spread", "spread", "Spreader"], ["plow_rate", "rate", "Salt rate"], ["plow_wide", "wide", "One lane, two"], ["plow_sand", "sand", "Salt, sand mix"], ["plow_brine", "brine", "Brine"]]

var winter: Winter
var blade := "up"                    # "up", "float" or "press"
var angle := 1                       # the way the snow goes: 1 right, -1 left
var wing := false
var scraper := false
var spreading := false
var rate := 1                        # which of RATES
var two := false                     # both lanes at once
var brining := false
var hopper := 0.0
var load_ := "salt"                  # or "sand": a mix with a little salt in it
var tank := 0.0
var thrown := 0.0                    # pounds of salt since the job began
var sanded := 0.0
var gallons := 0.0
var pushed := 0.0                    # square metres of snow in front of the blade just now
var under := []                      # what SnowField.find says of the road at the blade
var has_shovel := true
var boxes: Array = []                # mailboxes near by: [place, still standing]
var castings: Array = []             # raised iron in the road near by
var _lift := 0.45                    # how high the blade hangs
var _swing := 0.0
var _out := 0.0
var _parts := {}
var _done := [-9, -9]                # the cell last plowed, and the one last spread on
var _last := Vector3.INF
var _scrape := AudioStreamPlayer3D.new()
var _snow: GPUParticles3D
var _salt: GPUParticles3D
var _wet: GPUParticles3D
var _slide := 0.0


static func make() -> RoadTruck:
	return PlowTruck.new()


func _ready() -> void:
	GameState.truck = self
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_priority = 10
	kind = "plow"
	number = 427
	_wheelbase = float(P.axles[1]) - float(P.axles[0])
	var c := RoadModels.cab()
	_mesh(self, c[0], 0.45)
	_mesh(self, c[1], -1.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var room := _mesh(self, c[2], 0.12)
	room.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.set_instance_shader_parameter("indoors", 1.0)
	_mesh(self, PlowModels.bed(), 0.55)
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
	var hung := Node3D.new()
	hung.position = Vector3(0, 0, NOSE)
	add_child(hung)
	_mesh(hung, PlowModels.push_frame(), 0.6)
	var b := Node3D.new()
	hung.add_child(b)
	_mesh(b, PlowModels.blade(), 0.6)
	var roll := _mesh(b, PlowModels.roll(), 0.0)
	roll.position = Vector3(0, 0.1, -0.42)
	roll.visible = false
	var w := Node3D.new()
	w.position = Vector3(1.20, 0.5, -1.95)
	add_child(w)
	_mesh(w, PlowModels.wing(), 0.6)
	var s := _mesh(self, PlowModels.scraper(), 0.7)
	s.position = Vector3(0, 0.36, -0.55)
	var sp := _mesh(self, PlowModels.spinner(), 0.4)
	sp.position = Vector3(0, 0.50, 3.05)
	var h := _mesh(self, PlowModels.heap(), 0.1)
	h.position = Vector3(0, 1.45, 0)
	_parts = {"hung": hung, "blade": b, "roll": roll, "wing": w, "scraper": s, "spinner": sp, "heap": h}
	_solids()
	_lights()
	_handles()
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
	_scrape.stream = TrashSounds.roll()
	_scrape.unit_size = 6.0
	_scrape.position.z = NOSE
	add_child(_scrape)
	_snow = PlowModels.stream(self, Vector3(0, 0.6, NOSE - 0.3), "snow")
	_salt = PlowModels.stream(self, Vector3(0, 0.53, 3.10), "salt")
	_wet = PlowModels.stream(self, Vector3(0, 0.50, 2.62), "brine")
	_near(self)
	for q: Array in [[self, "far"], [b, "far_blade"], [w, "far_wing"]]:
		_mesh(q[0], PlowModels.far(q[1]), 0.5).visibility_range_begin = AWAY


func _solids() -> void:
	for q: Array in [[Vector3(0, 1.55, -3.05), Vector3(2.1, 2.0, 2.1)], [Vector3(0, 1.75, -1.75), Vector3(2.06, 1.9, 1.5)], [Vector3(0, 1.45, 1.05), Vector3(2.16, 1.5, 4.1)], [Vector3(0, 0.95, NOSE + 0.1), Vector3(2.7, 0.9, 0.7)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


func _lights() -> void:
	# The blade stands before those of the cab: it drives by the pair over it.
	var on := RoadModels.light_up(self, _lamps, "low")
	for g: String in on:
		_burns[g] = [on[g]]
	for e: float in [-1.0, 1.0]:
		var side := "left" if e < 0.0 else "right"
		_lamp("head", Vector3(e * 0.62, 1.70, -4.335), Vector3.FORWARD, 0.085)
		_lamp("brake", Vector3(e * 1.02, 0.72, 3.10), Vector3.BACK, 0.055)
		_lamp(side, Vector3(e * 0.88, 0.72, 3.10), Vector3.BACK, 0.055)
		_lamp("back", Vector3(e * 0.74, 0.72, 3.10), Vector3.BACK, 0.055)
		_lamp("tail", Vector3(e * 0.60, 0.72, 3.10), Vector3.BACK, 0.055)
		_lamp("amber", Vector3(e * 1.165, 1.02, -0.8), Vector3.RIGHT * e, 0.03)
		var l := SpotLight3D.new()
		l.position = Vector3(e * 0.62, 1.70, -4.6)
		l.rotation_degrees.x = -6.0
		l.spot_range = 60.0
		l.spot_angle = 34.0
		l.light_energy = 12.0
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_lamps.beacon = _beacon_mat()
	_burns.beacon = []
	for e: float in [-1.0, 1.0]:
		var s := Solid.new()
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.075, 0.0), Vector2(0.075, 0.02), Vector2(0.066, 0.12), Vector2(0.045, 0.145), Vector2(0.0, 0.15)], "white", 22)
		var mi := MeshInstance3D.new()
		mi.mesh = s.mesh(_lamps.beacon)
		mi.position = Vector3(e * 0.70, 2.68, -1.55)
		add_child(mi)
		_burns.beacon.append(mi)
	_beacon.position = Vector3(0, 3.0, -1.5)
	_beacon.omni_range = 16.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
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
	_dash.pixel_size = 0.00086
	_dash.outline_size = 0
	_dash.modulate = Color(0.55, 0.92, 1.0)
	_dash.transform = TrashModels.readout(P).translated_local(Vector3(0, 0, 0.020))
	_dash.visibility_range_end = 3.0
	add_child(_dash)


func _handles() -> void:
	var pl := TrashModels.places(P)
	for e: float in [-1.0, 1.0]:
		Usable.make(self, Vector3(e * 1.10, 1.55, float(pl.front) + 0.56), Vector3(0.14, 1.5, 0.95), "Driver's door" if e < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
	var n := Node3D.new()
	n.position = Vector3(1.14, 1.62, 0.9)
	n.rotation = Vector3(0, 0, -PI / 2.0)
	add_child(n)
	_mesh(n, PlowModels.shovel(), 0.3)
	_parts.shovel = n
	# On the curb side, out of the traffic.
	Usable.make(self, Vector3(1.16, 1.62, 0.75), Vector3(0.20, 0.55, 1.9), "Snow shovel", func() -> void: wanted.emit("shovel"), func() -> String: return "Take it" if has_shovel else "Put it back")
	bins.append(Usable.make(self, Vector3(0.95, 0.75, -1.4), Vector3(0.5, 0.6, 0.9), "Tool box", func() -> void: GameState.open_bins.emit(), "Open it"))


func _words() -> void:
	var pl := TrashModels.places(P)
	var ink := Color(0.10, 0.12, 0.14)
	Fleet.wear(self, 1.027, 1.0, float(pl.front) + 0.56, 0.92, -0.20)
	for e: float in [-1.0, 1.0]:
		_word(str(number), Vector3(e * 1.028, 1.32, float(pl.front) + 0.82), PI / 2.0 * e, 0.12, ink, 1)
		_word("SNOW & ICE", Vector3(e * 1.028, 1.20, float(pl.front) + 0.82), PI / 2.0 * e, 0.036, ink, 1)
	_word("KEEP BACK 200 FEET", Vector3(0, 0.735, 3.104), 0.0, 0.055)


# ---------------------------------------------------------------- the levers

func all_back() -> bool:
	return has_shovel


func reset() -> void:
	blade = "up"
	wing = false
	scraper = false
	spreading = false
	brining = false
	angle = 1
	thrown = 0.0
	sanded = 0.0
	gallons = 0.0
	has_shovel = true
	_parts.shovel.visible = true


func stowed() -> bool:
	return blade == "up" and not wing and not scraper and not spreading and not brining


## What it plowed before has nothing to do with where it stands now.
func put(at: Vector3, heading: Vector3) -> void:
	super(at, heading)
	_last = Vector3.INF


## A lever or a switch of the cab, by its name in KEYS.
func push(what: String) -> void:
	match what:
		"blade":
			blade = "float" if blade == "up" else "up"
			if blade == "up":
				wing = false
		"press": blade = "press" if blade != "press" else "float"
		"left": angle = -1
		"right": angle = 1
		"wing":
			if blade == "up" and not wing:
				GameState.toast.emit("Put the blade down first. The wing follows it.", "warn")
				return
			wing = not wing
		"scraper": scraper = not scraper
		"rate": rate = (rate + 1) % RATES.size()
		"wide": two = not two
		"spread":
			if not spreading and hopper <= 0.0:
				GameState.toast.emit("The hopper is empty. Load at the salt shed.", "warn")
				return
			spreading = not spreading
		"sand":
			if hopper > 0.0:
				GameState.toast.emit("There's still %s in the hopper. The loader fills it with one or the other." % ("salt" if load_ == "salt" else "sand mix"), "warn")
				return
			load_ = "sand" if load_ == "salt" else "salt"
			GameState.toast.emit("The loader will fill it with %s." % ("salt" if load_ == "salt" else "sand mix"), "info")
		"brine":
			if not brining and tank <= 0.0:
				GameState.toast.emit("The brine tank is empty. Fill it at the yard.", "warn")
				return
			brining = not brining
	_air.play()


func _unhandled_input(e: InputEvent) -> void:
	if driver == null or driver.frozen or not e is InputEventKey or e.echo or not e.pressed:
		return
	for k: Array in KEYS:
		if e.is_action(k[0]):
			push(k[1])


func get_in(pl: Player) -> void:
	if not has_shovel:
		GameState.toast.emit("Hang the shovel back on the truck first.", "warn")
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


# ---------------------------------------------------------------- driving

func lightness() -> float:
	return 0.15


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	_backing = gas < 0.0 and speed <= 0.05 and driver != null
	if driver == null and absf(speed) < 0.01:
		return
	# Tyres give so much and no more: on ice the brakes hardly bite and the wheels spin.
	var hold := maxf(tread, 0.16)
	var drag := clampf(pushed * 2.2, 0.0, 2.2)
	var first := speed
	if brake:
		speed = move_toward(speed, 0.0, delta * 7.5 * hold)
	elif gas != 0.0 and signf(gas) != signf(speed) and absf(speed) > 0.4:
		speed = move_toward(speed, 0.0, delta * 6.0 * hold)
	elif gas != 0.0:
		var top := (24.0 if blade == "up" else 18.0) if gas > 0.0 else 3.6
		speed = move_toward(speed, gas * top, delta * maxf(0.3, 2.7 * minf(1.0, hold * 1.8) - drag * 0.5) * (1.0 - 0.80 * clampf(absf(speed) / top, 0.0, 1.0)))
	else:
		speed = move_toward(speed, 0.0, delta * (0.9 + drag))
	_ground_says(delta, first)
	steer = move_toward(steer, turn * lerpf(0.66, 0.06, clampf(absf(speed) / 22.0, 0.0, 1.0)), delta * (0.9 if turn != 0.0 else 1.7))
	# The front wheels turn the truck only as far as they hold. Past that it goes straight on.
	var want := speed / _wheelbase * tan(steer)
	var most := 7.0 * hold / maxf(absf(speed), 2.0)
	_slide = maxf(0.0, absf(want) - most)
	var yaw := foot.turned(clampf(want, -most, most), speed)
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


func _physics_process(delta: float) -> void:
	super(delta)
	work()


## What the truck has done to the road since the last time it was asked: from where it was to where it is.
func work() -> void:
	if winter == null or not winter.on:
		pushed = 0.0
		under = []
		return
	var here := global_position
	if _last == Vector3.INF or _last.distance_to(here) > 40.0:
		_last = here
		_done = [-9, -9]
	var went := Vector2(here.x - _last.x, here.z - _last.z)
	if went.length() < 0.4:
		if absf(speed) < 0.3:
			pushed = 0.0
		return
	var f := -global_basis.z
	var ahead := went.dot(Vector2(f.x, f.z)) > 0.0
	_last = here
	var field := winter.field
	var nose := to_global(Vector3(0, 0, NOSE))
	under = field.find(Vector2(nose.x, nose.z))
	if ahead and blade != "up":
		_plow(field)
		_meet(nose, went.length())
	else:
		pushed = 0.0
	if ahead and scraper and blade == "up":
		_plow(field)
	if spreading or brining:
		_throw(field, went.length())


## Which way the truck runs on the street under its nose: 1 along it the way it is drawn, -1 the other way.
func _along(t: SnowField.Street, s: float) -> float:
	if t.e < 0:
		return 1.0
	var d: Vector2 = TrashRoute.on(winter.field.net.edges[t.e], s)[1]
	return 1.0 if d.dot(Vector2(-global_basis.z.x, -global_basis.z.z)) >= 0.0 else -1.0


func _plow(field: SnowField) -> void:
	if under.is_empty():
		pushed = 0.0
		return
	var t: SnowField.Street = under[0]
	var way := _along(t, under[1])
	var i := t.cell(under[1])
	var key := (t.e if t.e >= 0 else -1 - t.node) * 4096 + i
	if key == _done[0]:
		return
	# Every cell between the last one and this: at speed one may have been passed over.
	var from: int = i
	if _done[0] >= -4096 * 4096 and _done[0] != -9 and floori(float(_done[0]) / 4096.0) == floori(float(key) / 4096.0):
		from = posmod(int(_done[0]), 4096) + (1 if i > posmod(int(_done[0]), 4096) else -1)
	_done[0] = key
	var half := SnowField.BLADE / 2.0 * (1.0 if blade != "up" else 0.82)
	# Across the street, as the street counts it: its right is ours only when we run its way.
	var a := -half
	var b := half + (SnowField.WING if wing and angle > 0 else 0.0)
	var x: float = under[2]
	var x0 := x + (a if way > 0.0 else -b)
	var x1 := x + (b if way > 0.0 else -a)
	var force: float = {"up": 0.25, "float": 0.92, "press": 0.97}[blade]
	# Too fast, and it rides up over what it should push.
	force *= 1.0 - 0.35 * clampf((absf(speed) - PLOWS) / 6.0, 0.0, 1.0)
	var hard: float = (0.35 if blade == "float" else (0.55 if blade == "press" else 0.0)) + (0.40 if scraper else 0.0)
	var moved := 0.0
	var k := from
	while true:
		moved = maxf(moved, field.plow(t, k, x0, x1, int(way) * angle, force, hard))
		if k == i:
			break
		k += 1 if i > k else -1
	pushed = lerpf(pushed, moved, 0.6)


func _throw(field: SnowField, went: float) -> void:
	var tail := to_global(Vector3(0, 0, 3.4))
	var f := field.find(Vector2(tail.x, tail.z))
	if f.is_empty():
		return
	var t: SnowField.Street = f[0]
	var i := t.cell(f[1])
	var share := went / (SnowField.LONG if t.node < 0 else t.wide * 2.0)
	var lanes := 2 if two else 1
	if spreading:
		var lb := field.spread(t, i, f[2], lanes, float(RATES[rate]), share, load_)
		hopper = maxf(0.0, hopper - lb)
		if load_ == "salt":
			thrown += lb
			field.used += lb
		else:
			sanded += lb
		if hopper <= 0.0:
			spreading = false
			emptied.emit()
	if brining:
		var lb := field.spread(t, i, f[2], lanes, BRINE * 2.3, share, "brine")
		tank = maxf(0.0, tank - lb / 2.3)
		gallons += lb / 2.3
		if tank <= 0.0:
			brining = false
			emptied.emit()


## Iron in the road and mailboxes at the kerb.
func _meet(nose: Vector3, went: float) -> void:
	var fast := absf(speed)
	for q: Vector3 in castings:
		var to := to_local(q)
		if absf(to.x) < 1.4 and to.z < NOSE + 0.1 + went and to.z >= NOSE - 0.1 and fast > (13.4 if blade == "float" else 9.0):
			speed *= 0.55
			jolted.emit("casting", fast)
	var wide := 1.55 + (SnowField.WING if wing and angle > 0 else 0.0)
	for b: Array in boxes:
		if not b[1] or absf(b[0].x - nose.x) + absf(b[0].z - nose.z) > 9.0:
			continue
		var to := to_local(b[0])
		# The blade itself, or a heavy wave of snow thrown at speed.
		var thrown_ := pushed > 0.22 and fast > 11.5 and absf(to.x) < wide + 1.3 and signf(to.x) == float(angle)
		if absf(to.z - NOSE) < 1.0 and (absf(to.x) < wide or thrown_):
			b[1] = false
			jolted.emit("mailbox", fast)


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	var dark := GameState.night > 0.1 or winter != null and winter.on and winter.fall > 0.3
	for l in _heads:
		l.visible = dark and driver != null
	_blink = fmod(_blink + delta, 1.2)
	var on := fmod(_blink, 0.6) < 0.3
	var live := driver != null
	_glow("head", 5.0 if dark and driver else 0.0)
	_glow("tail", 1.6 if dark and live else 0.0)
	_glow("amber", 1.8 if live else 0.0)
	_glow("brake", 5.0 if driver and _braking else 0.0)
	_glow("back", 4.0 if _backing else 0.0)
	_glow("left", 4.5 if on and _turning == 1 else 0.0)
	_glow("right", 4.5 if on and _turning == 2 else 0.0)
	var busy := live and not stowed()
	var flash := busy and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.18
	_beacon.visible = busy
	_beacon.light_energy = 7.0 if flash else 0.0
	_glow("beacon", 8.0 if flash else 0.0)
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
	var down := blade != "up" and absf(speed) > 0.8
	if down != _scrape.playing:
		if down:
			_scrape.play()
		else:
			_scrape.stop()
	_scrape.pitch_scale = 0.7 + absf(speed) / 24.0
	_scrape.volume_db = -12.0 + (4.0 if blade == "press" or scraper else 0.0)
	_levers(delta)
	_cab_light.light_energy = lerpf(0.55, 0.06, GameState.night)
	if driver:
		_sit()
		_dash.text = "BLADE %s\nSALT %d\n%s" % [{"up": "UP", "float": "FLT", "press": "DWN"}[blade], RATES[rate] if spreading else 0, "%d lb" % int(hopper)]


func _levers(delta: float) -> void:
	_lift = move_toward(_lift, 0.45 if blade == "up" else 0.01, delta * 0.5)
	_swing = move_toward(_swing, -TURN * angle, delta * 0.7)
	_out = move_toward(_out, 1.0 if wing else 0.0, delta * 0.7)
	_parts.hung.position.y = _lift
	_parts.blade.rotation.y = _swing
	# Folded it stands along the side of the truck; out, it trails at an angle with its foot on the road.
	_parts.wing.rotation.y = 0.72 * _out
	_parts.wing.position.y = lerpf(0.55, 0.02, _out)
	_parts.scraper.position.y = move_toward(_parts.scraper.position.y, 0.03 if scraper else 0.36, delta * 0.4)
	var roll: Node3D = _parts.roll
	var big := clampf(sqrt(pushed) * 1.25, 0.0, 1.1) if absf(speed) > 0.5 else 0.0
	var now: float = lerpf(roll.scale.y, maxf(0.05, big), minf(1.0, delta * 5.0))
	roll.scale = Vector3(1.0, now, now)
	roll.visible = now > 0.12
	_snow.emitting = pushed > 0.015 and absf(speed) > 2.0
	_snow.amount_ratio = clampf(pushed * 4.0, 0.15, 1.0)
	(_snow.process_material as ParticleProcessMaterial).direction = (global_basis * Vector3(angle, 0.7, -0.5)).normalized()
	_salt.emitting = spreading and absf(speed) > 0.3
	_salt.amount_ratio = 0.2 + 0.16 * rate
	(_salt.process_material as ParticleProcessMaterial).direction = (global_basis * Vector3(0, 0.08, 1)).normalized()
	_wet.emitting = brining and absf(speed) > 0.3
	if _salt.emitting:
		_parts.spinner.rotation.y += delta * 22.0
	_parts.heap.visible = hopper > 20.0
	_parts.heap.position.y = lerpf(1.22, 1.86, clampf(hopper / HOPPER, 0.0, 1.0))
	var s := lerpf(0.45, 1.0, clampf(hopper / HOPPER, 0.0, 1.0))
	_parts.heap.scale = Vector3(s, 1.0, 1.0)
