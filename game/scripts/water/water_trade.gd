class_name WaterTrade
extends StreetCrew
## The water department: breaks in the mains, hydrants, houses with no water, brown water, leaks nobody can
## see, and sewers that back up. The water runs as WaterNet has it, so a valve closed by mistake takes water
## from somebody, and a main opened too fast makes trouble elsewhere.

const CLASSES := [["Light blue", 1500.0, Color(0.25, 0.55, 0.85), "AA"], ["Green", 1000.0, Color(0.05, 0.42, 0.15), "A"], ["Orange", 500.0, Color(0.9, 0.35, 0.02), "B"], ["Red", 0.0, Color(0.6, 0.02, 0.02), "C"]]
const NEAR := 34.0
const HAMMER := 10.0                 # seconds with the jackhammer until the pavement is in pieces
const DIG := 2.6

var net := WaterNet.new()
var wet := WetHydrants.here()         # hydrants that stand full of water, where it never freezes
var zoned := ZoneValves.here()        # more than one pressure zone, with stations between them
var purple := PurplePipe.here()       # reclaimed water beside the drinking water
var dir := {}                        # what is being turned -> +1 to open it, -1 to close it
var diffuser := {}                   # hydrants with one on
var _handles := {}                   # Usables at the valves and hydrants near the player
var _gushes := {}                    # hydrant -> Gush
var _slow := 0.0
var _fast := 0.0
var _ear := AudioStreamPlayer.new()
var hears := 0.0                     # what the listening stick hears, 0 to 100


func _init() -> void:
	id = "water"
	title = "Water"
	icon = "drop"
	group = "Utilities"
	company = "City Water Works"
	home = Maps.at("water")
	blurb = "Water mains, hydrants, meters and sewers under %d miles of streets."
	pitch = "Everything you take care of is under the street. Shut the right valves with a key as tall as you are, dig, clamp the pipe, bring the water back slowly, and flush it clear. Find leaks by ear, test hydrants, and clear sewers."
	channel = "City works"
	levels = ["Helper", "Operator, grade 1", "Operator, grade 2", "Foreman", "Superintendent"]
	tools = ["Hands", "Valve key", "Gauge"]
	vehicle = "truck"
	works_within = [16.0, 25.0]
	parts = {
		"clamp_6": ["Repair clamp, 6 inch", 140, 2], "clamp_8": ["Repair clamp, 8 inch", 170, 2], "clamp_10": ["Repair clamp, 10 inch", 230, 1], "clamp_12": ["Repair clamp, 12 inch", 290, 1], "clamp_16": ["Repair clamp, 16 inch", 480, 1],
		"chlorine": ["Chlorine and swabs", 18, 6], "patch": ["Cold patch", 24, 6], "flange_kit": ["Hydrant breakaway kit", 210, 2], "hydrant_valve": ["Hydrant main valve", 165, 2], "water_meter": ["Water meter", 135, 3],
	}
	guide = [
		["Stuck?", "Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\n\"Skip the drive\" on the Jobs page takes you there. Parts are in the bins on the truck. {hands} is your hands, {keys} the valve key and {meter} the gauge, which is also what you listen for leaks with.\n811 marks the lines before you dig. Call them from the Jobs page, or from Calls on your phone ({phone}).\nIf you can't get out of a spot, press Esc and choose \"Put me back by the truck\"."],
		["Shutting off a main", "A main has a gate valve near each end of its block. Close those two and nobody else loses water. A valve takes three turns for each inch of pipe, plus two or three more. Turn slowly, especially at the end: water that stops all at once hits the pipe like a hammer, and old mains break somewhere else."],
		["Before you dig", "Call 811 first. They mark the spot you give them, so find it before you call. Gas, power and telephone lines run in the same street. In an emergency they come right away, and you can start once they've marked the lines."],
		["Fixing a break", "Shut it off. Break up the pavement over it with the jackhammer, dig down to the pipe, pump the hole dry, clean the pipe and swab the clamp with chlorine. Tighten the clamp from the middle out. Open one valve a little and let the air out at a hydrant, then open both fully and flush until the water runs clear."],
		["Pressure", "A gauge on a closed hydrant reads the static pressure: 0.433 psi for each foot of water above it. With a hydrant running next door it reads the residual. Don't let it fall below 20 psi, or dirty water can get pulled in through every small leak."],
		["Hydrants", "A dry-barrel hydrant keeps its valve below the frost line, and the barrel drains when it's shut. That's why knocking one over with a car doesn't always bring up water. Open it all the way or not at all: half open, it washes out the ground through the drain. Put a diffuser on before you flush, and close it slowly."],
		["Hydrant colors", "The barrel is the same color all over the city. The top and the caps tell you how much water a hydrant can give while the main still holds 20 psi. Light blue: 1,500 gallons a minute or more. Green: 1,000 or more. Orange: 500 or more. Red: less. Purple would be reclaimed water, and nobody drinks that.\nThe color is only as good as the last flow test. Open the next hydrant, read the drop on this one, and paint what you find."],
		["Finding a leak", "Water escaping under pressure hisses, and the pipe carries the sound. Listen at the hydrants and valves first, then along the pavement between the two loudest. Dig where it's loudest."],
		["No water in one house", "Check the street first: a hydrant with no pressure means the main is off, and it isn't the house at all. Then check the meter pit. Pressure before the meter but none after it means the meter. None before it means the curb valve."],
		["Sewers", "A sewer runs by gravity and is never quite full. When it backs up, open the manholes one by one going downhill. The blockage is between the last full one and the first dry one. Work from the dry one, up the pipe. Test the air before you lean over: sewer gas kills."],
	]
	# Mains of a size that only this map has.
	for d: Variant in Maps.here().get("water", {}).get("mains", {}).values():
		if not parts.has("clamp_%d" % int(d)):
			parts["clamp_%d" % int(d)] = ["Repair clamp, %d inch" % int(d), int(d) * 34, 1]
	idle_reading = "0 psi"
	remembers = "the neighbors remember"
	helper = WaterCoach.new()
	if wet:
		WetHydrants.fit(self)
		StreetBoxes.fit(self)
	if zoned:
		ZoneValves.fit(self)
	if purple:
		PurplePipe.fit(self)


func _wire() -> void:
	net.setup(game.main.world.net)
	blurb = blurb % int(net.pipes.reduce(func(sum: float, p: Dictionary) -> float: return sum + float(net.edges[int(p.e)].len), 0.0) / 1609.0)
	_ear.stream = Sounds.hose()
	_ear.volume_db = -80.0
	add_child(_ear)


func outfit() -> void:
	game.truck.be_van()


func kinds() -> Dictionary:
	var all := {
		"hydrant_hit": ["Hydrant knocked over", ["A car took out the hydrant. There's water shooting higher than the houses.", "Police dispatch: car against a hydrant, water in the street, nobody hurt."], 60, 1350, 0, "A vehicle broke the hydrant at its breakaway flange"],
		"curb_shut": ["No water in a house", ["Nothing comes out of any faucet. The neighbors have water.", "We just moved in and there's no water at all."], 35, 170, 0, "The curb valve was closed"],
		"meter_stuck": ["No water in a house", ["The water stopped overnight. Nothing in the kitchen, nothing upstairs.", "It went to a trickle and then it stopped."], 45, 260, 0, "The meter had seized"],
		"rusty": ["Brown water", ["It came out like tea. My whole load of laundry is ruined.", "The water has been brown since the fire trucks were here."], 45, 240, 0, "Rust stirred up in the main"],
		"flow_test": ["Hydrant flow test", ["The fire department wants to know what this hydrant gives before the new building opens."], 45, 280, 0, "Routine test"],
		"valve_shut": ["No water on the block", ["Nobody on the street has any water. There was a crew here digging yesterday."], 45, 330, 1, "Both valves of the main had been left closed"],
		"valve_part": ["Low pressure", ["The shower's just a dribble when anybody else runs a faucet.", "The restaurant can't fill its pots since the work on the main."], 55, 420, 1, "The main's valves had not been reopened after work"],
		"hydrant_seat": ["Hydrant won't shut", ["The hydrant on our corner runs all the time. Come winter it'll be an ice rink."], 60, 520, 1, "The hydrant's main valve was worn"],
		"break": ["Water main break", ["The street is coming up! There's water pouring out of the road.", "There's a river running down our street and it isn't raining."], 120, 3400, 1, "The main had cracked all the way around"],
		"sewer": ["Sewer backing up", ["It's coming up through the floor drain. Please hurry.", "The manhole in front of us is bubbling."], 60, 880, 1, "Grease and rags blocked the sewer"],
		"leak": ["Missing water", ["The night flow in this district is up by ninety gallons a minute, and nobody has reported water.", "The meter reader hears hissing in this street, and it's dry as a bone."], 90, 2900, 2, "A joint in the main was leaking below the frost"],
	}
	if wet:
		all.merge(WetHydrants.KINDS, true)
		all.merge(StreetBoxes.KINDS)
	if zoned:
		all.merge(ZoneValves.KINDS)
	if purple:
		all.merge(PurplePipe.KINDS)
	return all



func alike(kind: String) -> Array:
	if kind in ["curb_shut", "meter_stuck", "valve_shut", "valve_part"]:
		return ["curb_shut", "meter_stuck", "valve_shut", "valve_part"]
	return []


func urgent() -> Array:
	return ["break", "hydrant_hit"].filter(func(k: String) -> bool: return int(kinds()[k][4]) <= level())


func people() -> Array:
	return [["811", "Marks what's buried, before you dig", _call_811], ["Water works", "%d psi at the foot of the tower" % roundi((float(net.tower.get("top", 120)) - 3.0 - float(net.tower.get("p", [0, 80, 0])[1])) * WaterNet.PSI) if not net.tower.is_empty() else "The pumps are running", Callable()]]


func _call_811() -> void:
	if active.is_empty() or active.kind not in ["break", "leak"]:
		GameState.toast.emit("811: nothing to mark today.", "info")
		return
	if active.kind == "leak" and not active.info.has("mark"):
		GameState.toast.emit("811: tell us where you want to dig. Find the leak and mark the pavement, then call back.", "info")
		return
	if did("marked") == 0:
		deed("marked")
		GameState.toast.emit("811: gas and telephone are marked in paint. You can dig.", "good")
		_flags()
	pages.again()


## Paint on the pavement: yellow for gas, orange for telephone. It goes where the digging will be, which for a leak
## is where the player marked it, right or wrong.
func _flags() -> void:
	if not at_job:
		return
	var at: Vector3 = active.info.get("mark", active.info.at)
	var q: Array = net.along(_pipe(), active.info.s)
	var d: Vector3 = q[1]
	for t: Array in [[Color(0.95, 0.75, 0.05), -1.5], [Color(0.95, 0.35, 0.05), 1.7]]:
		for k in 5:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.09, 0.012, 0.8)
			m.mesh = b
			var a := StandardMaterial3D.new()
			a.albedo_color = t[0]
			a.roughness = 0.9
			m.material_override = a
			var name_ := "paint%d%s" % [k, t[1]]
			if things.has(name_):
				things[name_].queue_free()
			_stand(name_, m, _drop(at + Vector3(-d.z, 0, d.x) * float(t[1]) + d * (k - 2) * 1.6) + Vector3(0, 0.022, 0))
			_lie(m)


# ---------------------------------------------------------------- where

func _find_place(j: Dictionary) -> void:
	if net.pipes.is_empty():
		return
	var from := game.player.global_position if game.started else base().at(40, 0, 40)
	var kind: String = j.kind
	if ZoneValves.KINDS.has(kind):
		ZoneValves.find(self, j)
		return
	if kind == "cross_check":
		PurplePipe.find(self, j)
		return
	for t in 400:
		var p := _rng.randi() % net.pipes.size()
		var q: Dictionary = net.pipes[p]
		var e: Dictionary = net.edges[int(q.e)]
		var room := float(q.hi) - float(q.lo)
		if room < (105.0 if kind == "sewer" else 58.0) or int(q.v[0]) < 0 or int(q.v[1]) < 0 or p == int(net.tower.get("pipe", -1)):
			continue
		if kind in ["curb_shut", "meter_stuck", "rusty", "valve_shut", "valve_part", "leak", "valve_frozen", "meter_box"] and e.cls not in ["local", "collector", "side"]:
			continue
		if kind == "leak" and (room > 220.0 or q.m != "cast iron") or kind == "break" and (q.m == "ductile iron" or e.cls in ["main", "ramp"]):
			continue
		var s := lerpf(q.lo, q.hi, _rng.randf_range(0.3, 0.7))
		var hy := net.nearest_hydrants(p, net.along(p, s)[0], 2)
		if hy.is_empty() or kind in ["flow_test", "valve_part"] and (hy.size() < 2 or int(net.hydrants[hy[1]][5]) != p) or int(net.hydrants[hy[0]][5]) != p:
			continue
		if kind == "flow_test":
			# The same pair that its color goes by.
			hy = [hy[0], net.partner(hy[0])]
		if kind == "sewer":
			var c := net.covers_of(p).filter(func(x: Array) -> bool: return float(x[4]) > float(q.lo) + 45.0 and float(x[4]) < float(q.hi) - 45.0)
			if c.is_empty():
				continue
			s = c[0][4]
			j.info.cover = Vector3(c[0][0], c[0][1], c[0][2])
		if kind.begins_with("hydrant") or kind == "flow_test" or kind in ["rusty", "meter_box"]:
			s = net.hydrants[hy[0]][9]
		elif kind == "valve_frozen":
			s = q.lo
		var at := _on(p, s)
		if kind != "sewer" and not net.serves(p, at.y):
			continue
		if t < 250 and (at.distance_to(from) > 3200.0 or at.distance_to(from) < 60.0) or open.any(func(o: Dictionary) -> bool: return o.at.distance_to(at) < 120.0):
			continue
		j.at = at
		j.spot = "%s, %s" % [e.name, "%d inch main of %d" % [int(q.d), int(q.yr)]] if kind in ["break", "leak"] else str(e.name)
		j.info.merge({"pipe": p, "s": s, "hyd": hy, "shut": net.cut_off(p)})
		return


## A place on a main with about its height: the ends of the main are known.
func _on(p: int, s: float, off := INF) -> Vector3:
	var q: Dictionary = net.pipes[p]
	var at: Vector3 = net.along(p, s, off)[0]
	at.y = lerpf(net.valve_at(q.v[0]).y if int(q.v[0]) >= 0 else 100.0, net.valve_at(q.v[1]).y if int(q.v[1]) >= 0 else 100.0, clampf(inverse_lerp(q.lo, q.hi, s), 0.0, 1.0))
	return at


func _pipe() -> int:
	return active.info.pipe


# ---------------------------------------------------------------- the scene

func _set_the_scene() -> void:
	var i: Dictionary = active.info
	var p: int = i.pipe
	at_job = false
	i.step = {}
	match active.kind:
		"break": net.losses[p] = 1500.0
		"leak": net.losses[p] = 90.0
		"valve_shut":
			for v: int in i.shut:
				net.turn(v, 0.0)
		"valve_part":
			for v: int in i.shut:
				net.turn(v, 0.0)
			# Nearly shut is one that water comes in by. With only the other one open, a main at a dead end would be dry.
			for v: int in i.shut:
				net.turn(v, 0.13)
				if net.fed(p):
					break
				net.turn(v, 0.0)
		"rusty": net.dirt[p] = 1.0
		"hydrant_hit": net.broken[i.hyd[0]] = 1200.0
		"hydrant_seat": net.hyd_open[i.hyd[0]] = 0.12
		"prv_high", "prv_low": ZoneValves.scene(self)
		"cross_check": PurplePipe.scene(self)
		"valve_frozen", "meter_box": StreetBoxes.scene(self)


func _clear_the_scene() -> void:
	_tidy()
	net.reset()
	diffuser.clear()
	Party.works.put_back("water")
	dir.clear()
	_part.clear()
	_held_at_end = false
	for h: Usable in _handles.values():
		h.queue_free()
	_handles.clear()


## The ground is there to stand on now, so what the job needs is put on it.
func _build() -> void:
	at_job = true
	var i: Dictionary = active.info
	var p := _pipe()
	match active.kind:
		"break":
			i.at = _drop(_on(p, i.s))
			_gush("gush", i.at)
			_dig_here(i.at)
			if did("marked"):
				_flags()
		"leak":
			i.at = _drop(_on(p, i.s))
		"hydrant_hit":
			var h: int = i.hyd[0]
			i.at = net.hydrant_at(h)
			_hide("hydrant", i.at)
			_gush("gush", i.at)
			var torn := MeshInstance3D.new()
			torn.mesh = HydrantGear.torn()
			_stand("torn", torn, i.at)
			var down: MultiMeshInstance3D = game.main.world.hydrants.one(h, Hydrants.FRONT_OFF)
			_stand("fallen", down, i.at + Vector3(net.hydrants[h][3], 0.12, net.hydrants[h][4]) * -0.9)
			down.rotation = Vector3(0.2, 0.7, PI / 2 - 0.1)
			var u := _use("hydrant", i.at + Vector3(0, 0.25, 0), Vector3(0.5, 0.6, 0.5), "Broken hydrant flange", Callable(), "", _fit_flange, func() -> String: return ("Put in new bolts and stand it up" if wet else "Install the breakaway kit and stand it up") if Kit.has("flange_kit") else ("Needs break-off bolts and a gasket from the truck" if wet else "Needs a hydrant breakaway kit from the truck"), 5.6)
			# Its eight bolts, across the flange each time.
			var bolts := [0, 4, 2, 6, 1, 5, 3, 7].map(func(k: int) -> Vector3: return Vector3(cos(TAU * (k + 0.5) / 8.0) * 0.15, -0.17, sin(TAU * (k + 0.5) / 8.0) * 0.15))
			PowerTool.give(u, "impact", {"nuts": bolts, "way": Vector3.UP, "when": func() -> bool: return Kit.has("flange_kit") and not i.step.has("up")})
		"curb_shut", "meter_stuck": _service()
		"sewer": _sewer()
		"prv_high", "prv_low": ZoneValves.build(self)
		"cross_check": PurplePipe.build(self)
		"valve_frozen", "meter_box": StreetBoxes.build(self)


func _gush(name_: String, at: Vector3) -> Gush:
	var g := Gush.new()
	_stand(name_, g, at + Vector3(0, 0.03, 0))
	return g


# --- digging

func _dig_here(at: Vector3) -> void:
	var u := _use("dig", at + Vector3(0, 0.1, 0), Vector3(1.6, 0.35, 2.2), func() -> String: return _dig_label(), Callable(), "", _dig, func() -> String: return _dig_hint(), DIG)
	var d: Vector3 = net.along(_pipe(), active.info.s)[1]
	u.rotation.y = atan2(-d.x, -d.z)
	var s: Dictionary = active.info.step
	if s.has("filled") or s.has("dug"):
		return
	# The jackhammer first. What it broke stays broken, also after a while away.
	var b := BreakUp.make(Vector2(0.76, 1.06))
	b.broken = _broken()
	_stand("broken", b, at + Vector3(0, 0.012, 0))
	_lie(b)
	if _broken() >= 1.0:
		return
	u.hold = HAMMER
	u.info.done = _broken()
	PowerTool.give(u, "jackhammer", {"body": b, "when": func() -> bool: return not active.is_empty() and _broken() < 1.0, "keep": func(k: float) -> void: s.broke = snappedf(k, 0.01)})


## How much of the pavement over the main is in pieces, 0 to 1.
func _broken() -> float:
	return float(active.info.step.get("broke", 0.0))


func _dig_label() -> String:
	var s: Dictionary = active.info.step
	if s.has("filled"):
		return "New patch"
	if s.has("clamped"):
		return "Repaired main"
	if s.has("dug"):
		return "%d inch %s main, cracked all around" % [int(net.pipes[_pipe()].d), net.pipes[_pipe()].m] if active.kind == "break" else "%d inch %s main, leaking at a joint" % [int(net.pipes[_pipe()].d), net.pipes[_pipe()].m]
	if _broken() >= 1.0:
		return "Broken pavement"
	return "Pavement, lifted by the water" if active.kind == "break" else "Your mark"


func _dig_hint() -> String:
	var s: Dictionary = active.info.step
	var c := "clamp_%d" % int(net.pipes[_pipe()].d)
	if s.has("filled"):
		return ""
	if not s.has("dug"):
		return "Break up the pavement" if _broken() < 1.0 else "Dig down to the main"
	if not s.has("clamped"):
		if not s.has("clean"):
			return "Clean the pipe and swab the clamp" if Kit.has("chlorine") else "Needs chlorine and swabs from the truck"
		return "Tighten the clamp" if Kit.has(c) else "Needs %s from the truck" % Kit.a(c)
	return "Fill the hole and patch the street" if Kit.has("patch") else "Needs cold patch from the truck"


func _dig() -> void:
	var i: Dictionary = active.info
	var s: Dictionary = i.step
	var p := _pipe()
	var y: float = i.at.y
	if s.has("filled"):
		return
	if not s.has("dug") and _broken() < 1.0:
		s.broke = 1.0
		(things.dig as Usable).hold = DIG
		things.broken.broken = 1.0
		_careless()
		game.hud.toast("The pavement is in pieces. Now dig.", "good")
	elif not s.has("dug"):
		_careless()
		if active.kind == "leak" and Vector2(i.mark.x - i.at.x, i.mark.z - i.at.z).length() > 2.2:
			deed("dry_hole")
			GameState.toast.emit("Dry dirt, and the pipe is fine. The leak isn't here.", "warn")
			things.dig.queue_free()
			things.erase("dig")
			_no_pieces()
			s.erase("broke")
			i.erase("mark")
			return
		s.dug = true
		_no_pieces()
		_pit(i.at)
		game.hud.toast("You're down to the main.", "good")
	elif not s.has("clean"):
		if _flooded():
			blame(5, "You worked on a main with water in the hole")
			return
		if Kit.draw("chlorine").is_empty():
			return
		s.clean = true
	elif not s.has("clamped"):
		if _flooded():
			blame(5, "You worked on a main with water in the hole")
			return
		if Kit.draw("clamp_%d" % int(net.pipes[p].d)).is_empty():
			return
		s.clamped = true
		net.losses.erase(p)
		net.dirt[p] = 0.8
		net._stale = true
		(things.pit.material_override as ShaderMaterial).set_shader_parameter("clamp_on", 1.0)
	else:
		if net.psi(p, y) < 20.0 and did("early_fill") == 0:
			deed("early_fill")
			GameState.toast.emit("Check the clamp under pressure before you bury it.", "warn")
			return
		if Kit.draw("patch").is_empty():
			return
		s.filled = true
		things.pit.queue_free()
		things.erase("pit")
		_patch(i.at)
	_noise(i.at, "rattle")


## What you should have done before you broke the street open.
func _careless() -> void:
	if did("marked") == 0:
		blame(12, "You dug without calling 811")
	if not game.truck.cones:
		blame(8, "You dug in the street with no cones out")


func _no_pieces() -> void:
	if things.has("broken"):
		things.broken.queue_free()
		things.erase("broken")


func _patch(at: Vector3) -> void:
	var patch := MeshInstance3D.new()
	patch.mesh = DigCloseup.patch()
	_stand("patch", patch, at + Vector3(0, 0.008, 0))
	_lie(patch)


func _flooded() -> bool:
	return net.losses.get(_pipe(), 0.0) > 0.0 and net.fed(_pipe())


func _pit(at: Vector3) -> void:
	game.truck.hole = at
	if game.truck.cones:
		game.truck.set_cones(true)
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(1.6, 2.2)
	m.mesh = pl
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pit.gdshader")
	mat.set_shader_parameter("pipe_r", float(net.pipes[_pipe()].d) * 0.0254 / 2.0 + 0.012)
	mat.set_shader_parameter("pipe_color", Color(0.17, 0.11, 0.08) if net.pipes[_pipe()].m == "cast iron" else (Color(0.42, 0.42, 0.4) if net.pipes[_pipe()].m == "asbestos cement" else Color(0.05, 0.05, 0.055)))
	mat.set_shader_parameter("crack", 1.0)
	m.material_override = mat
	_stand("pit", m, at + Vector3(0, 0.022, 0))
	_lie(m)
	# What came out of the hole.
	var heap := MeshInstance3D.new()
	heap.mesh = DigCloseup.heap(Vector3(0.78, 0.80, 1.22))
	_stand("heap", heap, _drop(at + m.global_basis.x * 1.95) - Vector3(0, 0.04, 0))
	heap.global_rotation.y = m.global_rotation.y


func _lie(n: Node3D) -> void:
	_lie_on(n, net.along(_pipe(), active.info.s)[1])


# --- a house

func _service() -> void:
	var i: Dictionary = active.info
	var h: int = i.hyd[0]
	var p := _pipe()
	var road: Vector3 = net.along(p, net.hydrants[h][9], 0.0)[0]
	var side := net.hydrant_at(h) - road
	side.y = 0.0
	var w := side.length()
	side = side.normalized()
	var s: float = clampf(float(net.hydrants[h][9]) + 9.0, net.pipes[p].lo, net.pipes[p].hi)
	var q: Array = net.along(p, s, 0.0)
	var r := Vector3(-q[1].z, 0, q[1].x)
	if r.dot(side) < 0.0:
		r = -r
	var y := net.hydrant_at(h).y
	var pit: Vector3 = _drop(Vector3(q[0].x, y, q[0].z) + r * (w + 2.0))
	var curb: Vector3 = _drop(pit - r * 1.3 + q[1] * 0.5)
	i.at = pit
	i.curb = 0.0 if active.kind == "curb_shut" else 1.0
	i.meter = "stuck" if active.kind == "meter_stuck" else "good"
	for t: Array in [["lid", pit, HydrantGear.box_lid() if wet else HydrantGear.pit_lid()], ["curb", curb, HydrantGear.curb_lid()]]:
		var m := MeshInstance3D.new()
		m.mesh = t[2]
		if wet and t[0] == "lid":
			# Where it never freezes it is a shallow box with a lid as long as an arm.
			m.basis = Basis.looking_at(r, Vector3.UP)
		_stand(t[0], m, t[1] + Vector3(0, 0.012, 0))
	_use("meter", pit + Vector3(0, 0.1, 0), Vector3(0.6, 0.35, 0.6), _meter_label, _meter_use, _meter_hint, _meter_swap, func() -> String:
		if not i.step.has("lid"):
			return ""
		return "Change the meter" if Kit.has("water_meter") else "Needs a water meter from the truck", 1.6)
	var u := _use("curb_box", curb + Vector3(0, 0.1, 0), Vector3(0.3, 0.35, 0.3), "Curb valve of the house", func() -> void: dir.curb = -dir.get("curb", 1.0 if i.curb < 0.5 else -1.0), "Turn the other way", func() -> void: pass, func() -> String: return _turn_hint("curb", i.curb, 0), 9999.0)
	u.info.turn = "curb"


func _in() -> float:
	return net.psi(_pipe(), active.info.at.y) if active.info.curb > 0.1 else 0.0


func _meter_label() -> String:
	var i: Dictionary = active.info
	if not i.step.has("lid"):
		return "Meter box" if wet else "Meter pit"
	if Kit.tool == "meter":
		return "Before the meter %d psi, after it %d psi" % [roundi(_in()), roundi(_in() if i.meter == "good" else 0.0)]
	return "Water meter" + (", the dial doesn't move" if i.meter == "stuck" or _in() <= 0.0 else ", the dial turns")


func _meter_hint() -> String:
	var i: Dictionary = active.info
	if not i.step.has("lid"):
		return "Lift the lid"
	return "Take both readings" if Kit.tool == "meter" else ("Put the lid back" if i.step.has("read") else "")


func _meter_use() -> void:
	var i: Dictionary = active.info
	if not i.step.has("lid"):
		i.step.lid = true
		_lift_lid()
	elif Kit.tool == "meter":
		i.step.read = true
		deed("read", [_in(), _in() if i.meter == "good" else 0.0])
		if _in() > 25.0 and i.meter == "good":
			i.step.good = true
	elif i.step.has("read"):
		i.step.erase("lid")
		i.step.shut = true
		things.lid.position -= Vector3(0.45, 0.01, 0.2)
		things.hole.queue_free()
		things.erase("hole")


func _lift_lid() -> void:
	things.lid.position += Vector3(0.45, 0.01, 0.2)
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.5, 0.5)
	m.mesh = pl
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pit.gdshader")
	mat.set_shader_parameter("half_size", Vector2(0.24, 0.16) if wet else Vector2(0.24, 0.24))
	mat.set_shader_parameter("depth", 0.42 if wet else 0.7)
	mat.set_shader_parameter("pipe_r", 0.05)
	mat.set_shader_parameter("pipe_y", 0.2 if wet else 0.42)
	mat.set_shader_parameter("pipe_color", Color(0.45, 0.24, 0.07))
	mat.set_shader_parameter("crack", 0.0)
	mat.set_shader_parameter("meter", true)
	m.material_override = mat
	_stand("hole", m, active.info.at + Vector3(0, 0.018, 0))
	if wet:
		pl.size = Vector2(0.5, 0.34)
		m.global_basis = things.lid.global_basis


func _meter_swap() -> void:
	var i: Dictionary = active.info
	if not i.step.has("lid"):
		return
	if i.curb > 0.05:
		blame(6, "You opened a meter with the curb valve on, and got wet")
		return
	if Kit.draw("water_meter").is_empty():
		return
	if i.meter == "good":
		deed("needless")
	i.meter = "good"
	i.step.erase("read")
	i.step.erase("good")
	Kit.take_out("water_meter", {"seized": true})
	_noise(i.at, "rattle")


# --- hydrants

func _fit_flange() -> void:
	var i: Dictionary = active.info
	var h: int = i.hyd[0]
	if i.step.has("up"):
		return
	if not net.hyd_shut.has(h):
		blame(6, "You leaned over a running hydrant")
		return
	if Kit.draw("flange_kit").is_empty():
		return
	i.step.up = true
	net.broken.erase(h)
	_stand_up()
	_noise(i.at, "clunk")


func _stand_up() -> void:
	_unhide()
	for k: String in ["fallen", "torn", "hydrant"]:
		things[k].queue_free()
		things.erase(k)


func _new_seat(h: int) -> void:
	if active.is_empty() or active.kind != "hydrant_seat" or h != active.info.hyd[0] or active.info.step.has("seat"):
		return
	if not net.hyd_shut.has(h):
		blame(8, "You opened a hydrant with the water on")
		return
	if wet and not active.info.step.has("bled"):
		GameState.toast.emit("It's still full, and under pressure. Take a cap off and let it drain first.", "warn")
		return
	if Kit.draw("hydrant_valve").is_empty():
		return
	active.info.step.seat = true
	net.hyd_open.erase(h)
	_noise(net.hydrant_at(h), "clunk")


# --- sewers

func _sewer() -> void:
	var i: Dictionary = active.info
	var p := _pipe()
	var mid: Vector3 = _drop(i.cover)
	var line: Vector3 = net.along(p, i.s, 0.0)[0]
	var d: Vector3 = net.along(p, i.s)[1]
	var off := (mid - line).dot(Vector3(-d.z, 0, d.x))
	i.covers = []
	var up := net.valve_at(net.pipes[p].v[0]).y > net.valve_at(net.pipes[p].v[1]).y
	for k in 3:
		var at := _drop(_on(p, float(i.s) + (k - 1) * 40.0 * (1.0 if up else -1.0), off)) if k != 1 else mid
		i.covers.append(at)
		i.at = mid
		if k != 1:
			var m := MeshInstance3D.new()
			m.mesh = game.main.world._prefabs.manhole
			_stand("cover%d" % k, m, at)
		var n := k
		_use("hole%d" % k, at + Vector3(0, 0.08, 0), Vector3(0.95, 0.35, 0.95), func() -> String: return _cover_label(n), func() -> void: _cover(n), func() -> String: return _cover_hint(n), func() -> void: _jet(n), func() -> String: return "Send the jet up the pipe" if i.step.has("open%d" % n) and not i.step.has("clear") else "", 3.5)
	# The first two are full, and the blockage lies below them, or below the first alone.
	i.block = 1 + _rng.randi() % 2


func _full(k: int) -> bool:
	return not active.info.step.has("clear") and k < int(active.info.block)


func _cover_label(k: int) -> String:
	var i: Dictionary = active.info
	var name_ := "Manhole %s" % ["A", "B", "C"][k]
	if not i.step.has("open%d" % k):
		return name_ + (", water at the lid" if _full(k) else "")
	if Kit.tool == "meter" and i.step.has("gas%d" % k):
		return name_ + ". Oxygen 20.8%, gas 0%, hydrogen sulfide 2 ppm"
	return name_ + (": full, and not moving" if _full(k) else (": running well" if i.step.has("clear") else ": almost dry"))


func _cover_hint(k: int) -> String:
	var i: Dictionary = active.info
	if not i.step.has("open%d" % k):
		return "Lift the cover"
	return "Test the air" if Kit.tool == "meter" else "Put the cover back"


func _cover(k: int) -> void:
	var i: Dictionary = active.info
	var name_ := "open%d" % k
	if i.step.has(name_):
		if Kit.tool == "meter":
			i.step["gas%d" % k] = true
			GameState.toast.emit("The air is good.", "good")
			return
		i.step.erase(name_)
		things["pit%d" % k].queue_free()
		things.erase("pit%d" % k)
		_noise(i.covers[k], "clunk")
		return
	if not game.truck.cones:
		blame(8, "You opened a manhole with no cones out")
	i.step[name_] = true
	i.step["seen%d" % k] = true
	_lift_cover(k)
	_noise(i.covers[k], "clunk")


func _lift_cover(k: int) -> void:
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.68, 0.68)
	m.mesh = pl
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pit.gdshader")
	mat.set_shader_parameter("round_", true)
	mat.set_shader_parameter("sewer", true)
	mat.set_shader_parameter("half_size", Vector2(0.33, 0.33))
	mat.set_shader_parameter("depth", 2.7)
	mat.set_shader_parameter("murk", 1.0)
	m.material_override = mat
	_stand("pit%d" % k, m, active.info.covers[k] + Vector3(0, 0.026, 0))


func _jet(k: int) -> void:
	var i: Dictionary = active.info
	if not i.step.has("open%d" % k) or i.step.has("clear"):
		return
	if not i.step.has("gas%d" % k):
		blame(10, "You leaned over a manhole without testing the air")
	if _full(k):
		deed("wrong_hole")
		GameState.toast.emit("The nozzle sinks into the pool and won't climb. Work from the dry side.", "warn")
		return
	if k != int(i.block):
		deed("wrong_hole")
		GameState.toast.emit("The hose runs out before it hits anything. The blockage is closer to the full one.", "warn")
		return
	i.step.clear = true
	GameState.toast.emit("Grease and rags. The line clears with a roar.", "good")
	var g := _gush("roar", i.covers[k] - Vector3(0, 1.0, 0))
	g.power = 0.12
	g.brown = 0.8
	g.create_tween().tween_property(g, "power", 0.0, 2.0).set_delay(3.0)


# ---------------------------------------------------------------- valves and hydrants, everywhere

func _turn_hint(key: Variant, now: float, turns: int) -> String:
	if Kit.tool != "keys":
		return "Needs the valve key"
	var way: float = dir.get(key, -1.0 if now > 0.5 else 1.0)
	return ("Open it" if way > 0.0 else "Close it") + (", %d of %d turns open" % [roundi(now * turns), turns] if turns else "")


func _hold_handles() -> void:
	var at := game.player.global_position
	var want := {}
	for v: int in net.valves_near(at, NEAR):
		if things.has("frozen") and v == StreetBoxes.valve(self):
			continue
		if absf(net.valves[v][0] - at.x) < NEAR and absf(net.valves[v][2] - at.z) < NEAR:
			want["v%d" % v] = [net.valve_at(v), 0, v]
	for h: int in net.hydrants_near(at, NEAR):
		if absf(net.hydrants[h][0] - at.x) < NEAR and absf(net.hydrants[h][2] - at.z) < NEAR:
			if not things.has("hydrant") or h != active.info.hyd[0]:
				want["h%d" % h] = [net.hydrant_at(h), 1, h]
			want["g%d" % h] = [net.hyd_valve_at(h), 2, h]
	for k: String in _handles.keys():
		if not want.has(k):
			_handles[k].queue_free()
			_handles.erase(k)
	for k: String in want:
		if _handles.has(k):
			continue
		var n: int = want[k][2]
		var u: Usable
		match int(want[k][1]):
			0:
				u = Usable.make(_ground, want[k][0] + Vector3(0, 0.1, 0), Vector3(0.4, 0.35, 0.4), "Gate valve, %d inch main, %s" % [int(net.pipes[int(net.valves[n][3])].d), net.street(int(net.valves[n][3]))])
				u.act = func() -> void: dir["v%d" % n] = -float(dir.get("v%d" % n, -1.0 if net.opening(n) > 0.5 else 1.0))
				u.hint = func() -> String: return "Turn the other way" if Kit.tool == "keys" else ""
				u.second_hint = func() -> String: return _turn_hint("v%d" % n, net.opening(n), net.turns(n))
			1:
				u = Usable.make(_ground, want[k][0] + Vector3(0, 0.4, 0), Vector3(0.5, 0.85, 0.5), func() -> String: return _hyd_label(n))
				u.act = func() -> void: _hyd_use(n)
				u.hint = func() -> String: return _hyd_hint(n)
				u.second_hint = func() -> String: return _hyd_second(n)
			2:
				u = Usable.make(_ground, want[k][0] + Vector3(0, 0.1, 0), Vector3(0.4, 0.35, 0.4), "Valve of the hydrant")
				u.act = func() -> void: dir["g%d" % n] = -float(dir.get("g%d" % n, 1.0 if net.hyd_shut.has(n) else -1.0))
				u.hint = func() -> String: return "Turn the other way" if Kit.tool == "keys" else ""
				u.second_hint = func() -> String: return _turn_hint("g%d" % n, _g(n), 21)
		u.second = func() -> void: pass
		u.hold = 9999.0
		u.reach = 3.0
		u.info.turn = k
		_handles[k] = u


var _part := {}                      # hydrant valves on their way: hydrant -> how far open

func _g(h: int) -> float:
	return _part.get(h, 0.0 if net.hyd_shut.has(h) else 1.0)


func _hyd_label(h: int) -> String:
	var p := int(net.hydrants[h][5])
	if Kit.tool == "meter":
		var f := net.flow(h)
		if net.hyd_shut.has(h):
			return "Hydrant: 0 psi, its own valve is closed"
		if f > 50.0:
			return "Hydrant, running: %d gallons a minute" % (roundi(f / 10.0) * 10)
		return "Hydrant: %d psi" % roundi(net.psi(p, net.hydrants[h][1]))
	var text := "Hydrant, %d inch main" % int(net.pipes[p].d)
	if net.flow(h) > 50.0:
		var b: float = net.dirt.get(p, 0.0)
		text += ", running " + ("brown" if b > 0.55 else ("the color of straw" if b > 0.15 else "clear"))
	return text


func _hyd_hint(h: int) -> String:
	match Kit.tool:
		"meter": return "Write it down"
		"keys": return "Turn the other way"
	if _to_bleed(h):
		return "Take a cap off and let it drain"
	return "Take the diffuser off" if diffuser.has(h) else "Put the diffuser on"


## A wet hydrant that is about to lose a valve, with its water off: what is in it has to go first.
func _to_bleed(h: int) -> bool:
	return wet and Kit.tool == "hands" and not active.is_empty() and active.kind == "hydrant_seat" and h == active.info.hyd[0] and net.hyd_shut.has(h) and not active.info.step.has("bled")


func _hyd_second(h: int) -> String:
	if Kit.tool == "keys":
		return _turn_hint("h%d" % h, net.hyd_open.get(h, 0.0), 14)
	if not active.is_empty() and active.kind == "hydrant_seat" and h == active.info.hyd[0] and not active.info.step.has("seat") and Kit.tool == "hands":
		return ("Hold: change the outlet valve" if wet else "Hold: change the main valve") if Kit.has("hydrant_valve") else ("Needs a hydrant outlet valve from the truck" if wet else "Needs a hydrant main valve from the truck")
	return "Needs the valve key"


func _hyd_use(h: int) -> void:
	var p := int(net.hydrants[h][5])
	match Kit.tool:
		"meter":
			var q := net.psi(p, net.hydrants[h][1]) if not net.hyd_shut.has(h) else 0.0
			var f := net.flow(h)
			var others := false
			for o: int in net.hyd_open:
				others = others or o != h and net.flow(o) > 300.0
			deed("gauge", [h, q, f, others])
			game.hud.toast("%d psi%s" % [roundi(q), ", %d gallons a minute" % (roundi(f / 10.0) * 10) if f > 50.0 else (" with the next one running" if others else ", nothing running")], "info")
		"keys": dir["h%d" % h] = -float(dir.get("h%d" % h, -1.0 if net.hyd_open.get(h, 0.0) > 0.5 else 1.0))
		_:
			if _to_bleed(h):
				active.info.step.bled = true
				GameState.toast.emit("It gurgles, spits, and runs dry.", "good")
			elif diffuser.has(h):
				diffuser.erase(h)
			else:
				diffuser[h] = true
			_noise(net.hydrant_at(h), "clunk")


func _work(delta: float) -> void:
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.4
		_hold_handles()
	_run_water(delta)
	if not active.is_empty() and not at_job and far(active) < 70.0 and game.main.world.settled(1):
		_build()
	_listen(delta)
	_gauge_face()
	if not Input.is_action_pressed("work"):
		_fast = 0.0
		_seat_t = 0.0
		_held_at_end = false
		return
	if _held_at_end:
		return
	var u := game.player.target
	if u == null or not is_instance_valid(u) or not u.info.has("turn"):
		return
	var key: String = u.info.turn
	if key.begins_with("h") and Kit.tool == "hands":
		_seat_t += delta
		if _seat_t > 2.5:
			_seat_t = 0.0
			_new_seat(int(key.substr(1)))
		return
	_seat_t = 0.0
	if Kit.tool != "keys":
		return
	var quick := Input.is_action_pressed("run")
	if key[0] in ["v", "g", "c", "x"] and game.main.world.hydrants:
		game.main.world.hydrants.gear.turn_key(u.global_position - Vector3(0, 0.06, 0), delta * (7.5 if quick else 3.4) * float(dir.get(key, 1.0)))
	if key[0] == "x":
		StreetBoxes.turning(self, key, delta, quick)
		return
	var n := int(key.substr(1)) if key != "curb" else 0
	var now := 0.0
	var turns := 8
	match key[0]:
		"v":
			now = net.opening(n)
			turns = net.turns(n)
		"h":
			now = net.hyd_open.get(n, 0.0)
			turns = 14
		"g":
			now = _g(n)
			turns = 21
		"c": now = active.info.curb
		"p":
			now = active.info.gates[key.substr(1)]
			turns = ZoneValves.FAST[key.substr(1)]
		"q": now = active.info.gates[key.substr(1)]
	var way: float = dir.get(key, 1.0 if key == "pscrew" else (-1.0 if now > 0.5 else 1.0))
	dir[key] = way
	var least := ZoneValves.least(key)
	var most := ZoneValves.most(key)
	var to := clampf(now + way * delta * (7.5 if quick else 3.4) / turns, least, most)
	if to <= least or to >= most:
		# It is home: letting go and holding again turns it back.
		_held_at_end = true
		dir.erase(key)
	if to == now:
		return
	if quick and (key[0] in ["v", "h"] or key in ["pin", "pout"]) and (to < 0.35 or way > 0.0 and to < 0.5):
		_fast += delta
		if _fast > 0.7:
			blame(6, "You turned it too fast, and the pressure wave shook the mains")
	match key[0]:
		"v":
			net.turn(n, to)
			if not active.is_empty() and way < 0.0 and active.has("info") and n not in active.info.get("shut", []) and to <= 0.0:
				blame(5, "You shut off a block that didn't need it")
			if to >= 1.0:
				deed("opened")
			if to <= 0.0 or to >= 1.0:
				game.hud.toast("%s, %d turns." % ["Closed" if to <= 0.0 else "Open", turns], "info")
		"h":
			if to <= 0.0:
				net.hyd_open.erase(n)
			else:
				net.hyd_open[n] = to
			if way > 0.0 and to > 0.2 and not diffuser.has(n) and not net.hyd_shut.has(n):
				blame(4, "You let a hydrant run with no diffuser on it")
		"g":
			_part[n] = to
			if to <= 0.0:
				net.hyd_shut[n] = true
				_part.erase(n)
			elif to >= 1.0:
				_part.erase(n)
				net.hyd_shut.erase(n)
				deed("opened")
			elif way > 0.0:
				net.hyd_shut.erase(n)
			if to <= 0.0 or to >= 1.0:
				game.hud.toast("%s, 21 turns." % ("Closed" if to <= 0.0 else "Open"), "info")
		"c": active.info.curb = to
		"p": ZoneValves.turned(self, key, to)
		"q": PurplePipe.turned(self, key, to)


var _seat_t := 0.0
var _held_at_end := false


func _run_water(delta: float) -> void:
	for h: int in net.hyd_open:
		if not _gushes.has(h) and net.hydrant_at(h).distance_to(game.player.global_position) < 200.0:
			var g := Gush.new()
			g.up = false
			add_child(g)
			var f := Vector3(net.hydrants[h][3], 0, net.hydrants[h][4])
			g.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), net.hydrant_at(h) + Vector3(0, 0.42, 0) + f * 0.24)
			_gushes[h] = g
	for h: int in _gushes.keys():
		var g: Gush = _gushes[h]
		var p := int(net.hydrants[h][5])
		g.power = clampf(net.flow(h) / 1300.0, 0.0, 1.0) * (0.5 if diffuser.has(h) else 1.0)
		g.brown = net.dirt.get(p, 0.0)
		if net.flow(h) > 350.0 and mine():
			net.dirt[p] = maxf(0.0, float(net.dirt.get(p, 0.0)) - delta * net.flow(h) / 1100.0 * 0.05)
		if g.power <= 0.0 and g._spread <= 0.02 and not net.hyd_open.has(h):
			g.queue_free()
			_gushes.erase(h)
	_show_gear()
	if active.is_empty() or not at_job:
		return
	var i: Dictionary = active.info
	if things.has("gush"):
		var on: bool = net.fed(_pipe()) and net.drawn(_pipe()) > 0.0
		if active.kind == "hydrant_hit":
			on = on and not net.hyd_shut.has(i.hyd[0]) and net.broken.has(i.hyd[0])
			things.gush.power = 1.0 * _g(i.hyd[0]) if on else 0.0
		else:
			on = on and net.losses.get(_pipe(), 0.0) > 0.0
			things.gush.power = clampf(net.psi(_pipe(), i.at.y) / 90.0, 0.08, 0.6) if on else 0.0
			things.gush.brown = 0.7
	if things.has("pit"):
		var level: float = things.pit.get_meta("level", 0.15 if _flooded() else 1.6)
		level = move_toward(level, 0.1 if _flooded() else 1.6, delta * 0.35)
		things.pit.set_meta("level", level)
		(things.pit.material_override as ShaderMaterial).set_shader_parameter("water", level if level < 1.45 else 0.0)
	for k in 3:
		if things.has("pit%d" % k):
			var n: Node3D = things["pit%d" % k]
			var level: float = move_toward(n.get_meta("level", 0.3 if _full(k) else 2.6), 0.3 if _full(k) else 2.6, delta * 0.5)
			n.set_meta("level", level)
			((n as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("water", level)


## What stands on the hydrants: the diffuser, the wrench on the nut of one that is open or being turned, the gauge the player
## holds to one, and the ring on one that is shut off for work. The one to be tested is bare until the player paints it.
func _show_gear() -> void:
	var looks: Hydrants = game.main.world.hydrants
	if looks == null or Engine.get_process_frames() % 4:
		return
	var all := {}
	var add := func(h: int, what: String, how: Variant) -> void: (all.get_or_add(h, {}) as Dictionary)[what] = how
	for h: int in net.hyd_open:
		add.call(h, "wrench", net.hyd_open[h])
		add.call(h, "off", true)
	for h: int in diffuser:
		add.call(h, "diffuser", true)
	if mine():
		for h: int in net.hyd_shut:
			add.call(h, "out", true)
		var u := game.player.target
		var key: String = u.info.get("turn", "") if u != null and is_instance_valid(u) else ""
		if key.begins_with("h"):
			var h := int(key.substr(1))
			if Kit.tool == "meter":
				add.call(h, "gauge", 0.0 if net.hyd_shut.has(h) else snappedf(net.psi(int(net.hydrants[h][5]), net.hydrants[h][1]), 0.5))
			elif Kit.tool == "keys":
				add.call(h, "wrench", net.hyd_open.get(h, 0.0))
		if not active.is_empty() and at_job:
			var i: Dictionary = active.info
			if active.kind == "flow_test":
				add.call(int(i.hyd[0]), "class", i.get("class", Hydrants.UNTESTED))
			elif active.kind == "hydrant_seat" and i.step.has("bled") and not i.step.has("seat"):
				add.call(int(i.hyd[0]), "off", true)
			elif active.kind == "hydrant_hit" and not i.step.has("up"):
				all.erase(int(i.hyd[0]))
	looks.gear.put(id, all)


# --- by ear

func _listen(_delta: float) -> void:
	hears = 0.0
	if not active.is_empty() and active.kind == "leak" and at_job and Kit.tool == "meter" and not active.info.step.has("clamped") and net.fed(_pipe()):
		var at := game.player.global_position
		var gap := Vector2(at.x - active.info.at.x, at.z - active.info.at.z).length()
		hears = 96.0 / (1.0 + pow(gap / 5.5, 1.35))
		if game.player.velocity.length() > 0.4:
			hears *= 0.35
	var on := hears > 3.0
	if on != _ear.playing:
		if on:
			_ear.play()
		else:
			_ear.stop()
	_ear.volume_db = linear_to_db(clampf(hears / 100.0, 0.02, 1.0)) - 4.0
	_ear.pitch_scale = 1.7 + hears / 160.0
	if hears > 0.0 and Input.is_action_just_pressed("work") and game.player.target == null and not active.info.has("mark"):
		var i: Dictionary = active.info
		i.mark = _drop(game.player.global_position)
		_show_mark()
		GameState.toast.emit("You mark the pavement in blue.", "info")


## A blue ring where the leak was heard, and there the digging will be.
func _show_mark() -> void:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.24
	t.outer_radius = 0.3
	m.mesh = t
	var a := StandardMaterial3D.new()
	a.albedo_color = Color(0.1, 0.35, 0.95)
	a.roughness = 0.9
	m.material_override = a
	if things.has("mark"):
		things.mark.queue_free()
	_stand("mark", m, active.info.mark + Vector3(0, 0.0, 0))
	m.scale.y = 0.1
	_dig_here(active.info.mark)
	if did("marked"):
		_flags()


## What the gauge itself shows.
func _gauge_face() -> void:
	idle_reading = "%d" % roundi(hears) if hears > 0.0 else "0 psi"
	var u := game.player.target
	if Kit.tool != "meter" or u == null or not is_instance_valid(u):
		return
	var key: String = u.info.get("turn", "")
	if key.begins_with("h"):
		var h := int(key.substr(1))
		idle_reading = "%d psi" % (0 if net.hyd_shut.has(h) else roundi(net.psi(int(net.hydrants[h][5]), net.hydrants[h][1])))
	elif things.get("meter") == u and active.info.step.has("lid"):
		idle_reading = "%d / %d psi" % [roundi(_in()), roundi(_in() if active.info.meter == "good" else 0.0)]


func card_line(j: Dictionary) -> String:
	if j.kind == "leak" and hears > 0.0:
		return "Listening: %d of 100. Stand still to hear." % roundi(hears)
	return ""


# ---------------------------------------------------------------- a job half done

func pack_job() -> Dictionary:
	return _as_it_stands().merged({"part": _part})


## The mains are right at once. What was dug, lifted or marked is built again on the ground where it was.
func unpack_job(d: Dictionary) -> bool:
	unpack_far(d)
	var i: Dictionary = active.info
	var s: Dictionary = i.step
	if active.kind == "leak" and i.has("mark"):
		_show_mark()
	if s.has("filled"):
		_patch(i.at)
	elif s.has("dug"):
		_pit(i.at)
		(things.pit.material_override as ShaderMaterial).set_shader_parameter("clamp_on", 1.0 if s.has("clamped") else 0.0)
	if s.has("lid"):
		_lift_lid()
	if s.has("up"):
		_stand_up()
	for k in 3:
		if s.has("open%d" % k):
			_lift_cover(k)
	if i.has("class"):
		_paint(i["class"])
	if i.has("prv") and s.has("open"):
		ZoneValves._lift(self)
	if StreetBoxes.KINDS.has(active.kind):
		StreetBoxes.again(self)
	return true


func unpack_far(d: Dictionary) -> bool:
	super(d)
	_part = d.part.duplicate()
	net._stale = true
	return true


# ---------------------------------------------------------------- with others in the city

func shared() -> Array:
	var valves := func() -> int: return net.valves.size()
	var hydrants := func() -> int: return net.hydrants.size()
	var pipes := func() -> int: return net.pipes.size()
	return [
		["water.valves", func() -> Dictionary: return net.open, func(v: int, to: Variant) -> void: net.turn(v, 1.0 if to == null else float(to)), false, Ledger.steps(0.02), Fit.at_most(valves, Fit.share_of)],
		["water.hydrants", func() -> Dictionary: return net.hyd_open, Ledger.into(net.hyd_open), false, Ledger.steps(0.05), Fit.at_most(hydrants, Fit.share_of)],
		["water.shut", func() -> Dictionary: return net.hyd_shut, Ledger.into(net.hyd_shut), false, Callable(), Fit.at_most(hydrants, Fit.yes)],
		["water.breaks", func() -> Dictionary: return net.losses, Ledger.into(net.losses), false, Callable(), Fit.at_most(pipes, func(v: Variant) -> bool: return Fit.num(v, 0.0, 20000.0))],
		["water.torn", func() -> Dictionary: return net.broken, Ledger.into(net.broken), false, Callable(), Fit.at_most(hydrants, func(v: Variant) -> bool: return Fit.num(v, 0.0, 20000.0))],
		["water.brown", func() -> Dictionary: return net.dirt, Ledger.into(net.dirt), false, Ledger.steps(0.1), Fit.at_most(pipes, Fit.share_of)],
		["water.diffusers", func() -> Dictionary: return diffuser, Ledger.into(diffuser), false, Callable(), Fit.at_most(hydrants, Fit.yes)],
	] + ([] if not zoned else [["water.stations", func() -> Dictionary: return net.valve_set, func(s: int, to: Variant) -> void: net.set_station(s, 1.0 if to == null else float(to)), false, Ledger.steps(0.02), Fit.at_most(func() -> int: return net.stations.size(), func(v: Variant) -> bool: return Fit.num(v, 0.0, 9.0))]])


## A hydrant runs on every computer by itself.
func scenery() -> Array:
	return super().filter(func(n: Node) -> bool: return n not in _gushes.values())


## Hydrants that others have opened run for this player as well.
func look_on(delta: float) -> void:
	_run_water(delta)


# ---------------------------------------------------------------- what the job needs

func _all_open() -> bool:
	return net.open.is_empty() and net.hyd_shut.is_empty() and _part.is_empty()


func _all_shut() -> bool:
	return net.hyd_open.is_empty() or active.kind == "hydrant_seat" and not active.info.step.has("seat")


func _clean() -> bool:
	return float(net.dirt.get(_pipe(), 0.0)) < 0.12


func _gauged(h := -1, running: Variant = null) -> bool:
	return active.deeds.any(func(d: Array) -> bool: return d[0] == "gauge" and (h < 0 or d[1][0] == h) and (running == null or d[1][3] == running))


## A gauge on the main of the job shows real pressure, and it was read after the last valve was opened: before
## that, a main with its valves nearly shut reads just as well.
func _proved(h := -1) -> bool:
	for k in range(active.deeds.size() - 1, -1, -1):
		var d: Array = active.deeds[k]
		if d[0] == "opened":
			return false
		if d[0] == "gauge":
			return d[1][1] > 20.0 and (d[1][0] == h if h >= 0 else int(net.hydrants[d[1][0]][5]) == _pipe())
	return false


func checks() -> Array:
	var i: Dictionary = active.info
	var s: Dictionary = i.get("step", {})
	match active.kind:
		"break", "leak":
			var l := [["811 has marked the lines", did("marked") > 0], ["Main dug up", s.has("dug")], ["Clamped and disinfected", s.has("clamped")], ["Every valve fully open again", s.has("clamped") and net.open.is_empty()], ["Flushed until it ran clear", s.has("clamped") and _clean()], ["Hydrants shut", _all_shut()], ["Street patched", s.has("filled")]]
			if active.kind == "leak":
				l.push_front(["Leak marked", i.has("mark") or s.has("dug")])
			return l
		"hydrant_hit": return [["Water off", s.has("up") or net.hyd_shut.has(i.hyd[0])], ["Hydrant standing again", s.has("up")], ["Its valve open", s.has("up") and _all_open()], ["Pressure checked", s.has("up") and _proved(i.hyd[0])]]
		"hydrant_seat": return [["New outlet valve in" if wet else "New main valve in", s.has("seat")], ["Hydrant's own valve open", s.has("seat") and _all_open()], ["Dry when shut", s.has("seat") and net.hyd_open.is_empty()]]
		"curb_shut", "meter_stuck": return [["Water after the meter", s.has("good") and i.meter == "good" and i.curb > 0.98], ["Lid back on", s.has("shut") and not s.has("lid")]]
		"valve_shut", "valve_part": return [["Every valve fully open", _all_open()], ["Pressure checked after", _all_open() and _proved()], ["Hydrants shut", _all_shut()]]
		"prv_high", "prv_low": return ZoneValves.checks(self)
		"cross_check": return PurplePipe.checks(self)
		"valve_frozen", "meter_box": return StreetBoxes.checks(self)
		"rusty": return [["Water running clear", _clean()], ["Hydrants shut", _all_shut()]]
		"flow_test": return [["Static pressure", _gauged(i.hyd[0], false)], ["Residual, with the next one running", _gauged(i.hyd[0], true)], ["The flow of the next one", active.deeds.any(func(d: Array) -> bool: return d[0] == "gauge" and d[1][2] > 300.0)], ["Hydrants shut", _all_shut()], ["Top painted the right color", i.has("class")]]
		"sewer": return [["Line running", s.has("clear")], ["Every cover back on", s.has("clear") and not s.has("open0") and not s.has("open1") and not s.has("open2")]]
	return []


## What the gauge has said of the hydrant to be tested: [at rest, with the next one running, what that one gave].
func _readings() -> Array:
	var st := -1.0
	var re := -1.0
	var q := 0.0
	for d: Array in active.deeds:
		if d[0] == "gauge":
			if d[1][0] == active.info.hyd[0]:
				if d[1][3]:
					re = d[1][1]
				else:
					st = d[1][1]
			if d[1][2] > 300.0:
				q = d[1][2]
	return [st, re, q]


func _tested() -> bool:
	return _readings().all(func(x: float) -> bool: return x >= 0.0) and _readings()[2] > 0.0


## Gallons a minute this hydrant would give with 20 psi left in the main: none where there is no more than that.
func rated() -> float:
	if not _tested():
		return 0.0
	var r := _readings()
	return WaterNet.at_twenty(r[0], r[1], r[2])


func actions(j: Dictionary) -> Array:
	var out := []
	if (j.kind == "break" or j.kind == "leak" and j.info.has("mark")) and did("marked") == 0:
		out.append(["Call 811", _call_811, true])
	if j.kind == "flow_test" and _tested():
		for k in CLASSES.size():
			var c: Array = CLASSES[k]
			out.append(["Paint it %s (class %s)" % [c[0].to_lower(), c[3]], _paint.bind(k), false])
	return out


func _paint(k: int) -> void:
	active.info["class"] = k
	pages.again()


func right_class() -> int:
	return WaterNet.class_of(rated())


func marks() -> Array:
	var out := []
	var at := game.player.global_position
	for v: int in net.valves_near(at, 260.0):
		var q := net.valve_at(v)
		if Vector2(q.x - at.x, q.z - at.z).length() < 260.0:
			out.append([q, "valve", Color(0.85, 0.15, 0.1) if net.opening(v) <= 0.0 else (Color(0.95, 0.65, 0.1) if net.opening(v) < 1.0 else Color(0.2, 0.55, 0.9)), "X" if net.opening(v) <= 0.0 else ("/" if net.opening(v) < 1.0 else "")])
	for h: int in net.hydrants_near(at, 260.0):
		var q := net.hydrant_at(h)
		if Vector2(q.x - at.x, q.z - at.z).length() < 260.0:
			out.append([q, "hydrant", Color(0.9, 0.2, 0.15), "H"])
	return out


func hints() -> Array:
	if Kit.tool == "keys":
		return [[Keys.title("work"), "turn"], [Keys.title("use"), "other way"], [Keys.title("run"), "faster"]]
	if Kit.tool == "meter" and not active.is_empty() and active.kind == "leak":
		return [[Keys.title("work"), "mark the pavement"]]
	return []


func _craft(notes: Array) -> int:
	var mark := 40
	var i: Dictionary = active.info
	for q: Array in [["dry_hole", 12, "You dug where there was no leak"], ["wrong_hole", 8, "You sent the jet in at the wrong manhole"], ["needless", 10, "You replaced a good meter"], ["early_fill", 3, "You tried to bury the clamp before testing it under pressure"]]:
		if did(q[0]):
			mark -= q[1] * mini(2, did(q[0]))
			notes.append([-q[1], q[2]])
	if active.kind == "flow_test" and i.get("class", -1) != right_class():
		mark -= 20
		notes.append([-20, "At 20 psi it gives about %d gallons a minute: that is %s" % [roundi(rated() / 10.0) * 10, CLASSES[right_class()][0].to_lower()]])
	if active.kind == "sewer" and not (i.step.has("seen%d" % (int(i.block) - 1))):
		mark -= 5
		notes.append([-5, "You didn't check the full manhole above the blockage"])
	return mark
