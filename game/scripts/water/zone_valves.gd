class_name ZoneValves
## Pressure zones, where a map has them (`water: { zones: [...] }`): the stations whose valves let water down from a
## higher zone to a lower one, and the work on such a valve when it sticks. The mains themselves are WaterNet's. What is
## done is kept in the job (`info.step`, and `info.gates` for how far the two valves and the pilot's screw are turned).

const KINDS := {
	"prv_high": ["Water pressure too high", ["The faucets are roaring, and the relief valve on my water heater won't stop dripping.", "Two toilets have started running by themselves, and the washing machine hose just burst."], 75, 1240, 1, "The diaphragm of a pressure reducing valve had torn, and the valve stood wide open"],
	"prv_low": ["Low pressure all over the neighborhood", ["The sprinklers barely come up out of the grass. It's the same for everybody on our street.", "I'm upstairs with shampoo in my hair, and the shower just gave up."], 75, 980, 1, "Grit had blocked the pilot of a pressure reducing valve, and the valve stayed shut"],
}
const PARTS := {"prv_diaphragm": ["Diaphragm for a reducing valve", 310, 1], "prv_pilot": ["Pilot rebuild kit", 145, 2]}
const NEEDS := {"prv_high": "prv_diaphragm", "prv_low": "prv_pilot"}
const GUIDE := ["Pressure zones", "The city lies on a slope, so its water comes in zones, one for each step of the hill. Without them the houses at the bottom would get far too much. Where two zones meet, a reducing valve in a vault lets water down and holds the pressure behind it steady.\nWhen one sticks open, the lower zone gets the pressure of the upper one. When it sticks shut, the other stations have to feed the zone alone, and the pressure sags.\nTest the air in the vault first. Close the valve ahead of it and the one behind it, let the pressure off, and only then open it up. Bring the water back slowly, then set the pilot with a gauge: turning the screw in raises the pressure."]
const FAST := {"in": 24, "out": 24, "screw": 12}
const CLOSE := 4.0                   # psi: as near as the pilot has to be set


static func here() -> bool:
	return Maps.here().get("water", {}).get("zones", []).size() > 1


static func fit(w: WaterTrade) -> void:
	w.parts = w.parts.merged(PARTS)
	w.guide.insert(5, GUIDE)


## A station with another one to feed its zone meanwhile, and a hydrant near it where the pressure can be read.
static func find(w: WaterTrade, j: Dictionary) -> void:
	var net := w.net
	var from := w.game.player.global_position if w.game.started else w.base().at(40, 0, 40)
	var all := []
	for s in net.stations.size():
		var q: Dictionary = net.stations[s]
		var c := int(net.pipes[int(q.b)].c)
		var at := Vector3(q.p[0], q.p[1], q.p[2])
		if q.k != "prv" or net.behind(s) < 35.0 or net.ahead_of(s) < net.behind(s) + 12.0 or net.stations.filter(func(o: Dictionary) -> bool: return int(net.pipes[int(o.b)].c) == c).size() < 2:
			continue
		var hy := net.nearest_hydrants(int(q.b), at, 1)
		if hy.is_empty() or w.open.any(func(o: Dictionary) -> bool: return o.at.distance_to(at) < 120.0 or o.info.get("prv", -1) == s):
			continue
		var d := at.distance_to(from)
		all.append([s, at, hy, d >= 60.0 and d <= 3200.0])
	var near := all.filter(func(q: Array) -> bool: return q[3])
	if not near.is_empty():
		all = near
	if all.is_empty():
		return
	var q: Array = all[w._rng.randi() % all.size()]
	var st: Dictionary = net.stations[q[0]]
	j.at = q[1]
	j.spot = "%s, reducing valve %d" % [net.street(int(st.b)), int(q[0]) + 1]
	j.info.merge({"pipe": int(st.b), "s": float(st.s), "hyd": q[2], "shut": [], "prv": q[0]})


static func scene(w: WaterTrade) -> void:
	w.active.info.gates = {"in": 1.0, "out": 1.0, "screw": 1.0}
	_let(w)


## What the valve lets through, as it is now.
static func _let(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	w.net.set_station(i.prv, gives(w))


static func gives(w: WaterTrade) -> float:
	var i: Dictionary = w.active.info
	if i.gates["in"] <= 0.0 or i.gates.out <= 0.0:
		return 0.0
	if i.step.has("fixed"):
		return i.gates.screw
	return 9.0 if w.active.kind == "prv_high" else 0.0


## The two gauges in the vault, ahead of the valve and behind it.
static func gauges(w: WaterTrade) -> Array:
	var i: Dictionary = w.active.info
	var s: int = i.prv
	var in_: float = w.net.ahead_of(s) if i.gates["in"] > 0.0 or not i.step.has("bled") else 0.0
	if i.gates.out > 0.0:
		# The other stations hold the zone, whatever this one does.
		return [in_, w.net.static_psi(i.pipe, w.net.stations[s].p[1])]
	return [in_, 0.0 if i.step.has("bled") else w.net.behind(s)]


static func wants(w: WaterTrade) -> int:
	return roundi(w.net.behind(w.active.info.prv))


## The gauge behind it reads what it should, with water going through.
static func is_set(w: WaterTrade) -> bool:
	var i: Dictionary = w.active.info
	return i.step.has("fixed") and i.gates["in"] >= 1.0 and i.gates.out >= 1.0 and absf(gauges(w)[1] - wants(w)) <= CLOSE


static func build(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var q: Dictionary = w.net.stations[i.prv]
	var at := Vector3(q.p[0], q.p[1], q.p[2])
	var f := Vector3(q.f[0], 0, q.f[1])
	var r := Vector3(-f.z, 0, f.x)
	i.at = at
	var hatch := w._use("hatch", at + f * 0.8 + Vector3(0, 0.12, 0), Vector3(1.6, 0.3, 0.4), "Vault of the reducing valve", func() -> void: _hatch(w), func() -> String: return "Close the hatch" if i.step.has("open") else "Open the hatch")
	hatch.rotation.y = atan2(-f.x, -f.z)
	w._use("prv", at + r * 0.38 + Vector3(0, 0.12, 0), Vector3(0.6, 0.3, 0.6), func() -> String: return _label(w), func() -> void: _look(w), func() -> String: return _hint(w), func() -> void: _fix(w), func() -> String: return _fix_hint(w), 2.5)
	for t: Array in [["screw", at - r * 0.45 + Vector3(0, 0.12, 0), "Pilot"], ["in", at + r * 2.0 + Vector3(0, 0.1, 0), "Valve ahead of the vault"], ["out", at - r * 2.0 + Vector3(0, 0.1, 0), "Valve behind the vault"]]:
		var k: String = t[0]
		var u := w._use("gate_" + k, t[1], Vector3(0.45, 0.3, 0.45), t[2] if k != "screw" else func() -> String: return "Pilot: %d psi behind the valve, set for %d" % [roundi(gauges(w)[1]), wants(w)] if i.step.has("open") else "Vault of the reducing valve",
			func() -> void: w.dir["p" + k] = -float(w.dir.get("p" + k, _way(k, i.gates[k]))), func() -> String: return "Turn the other way" if Kit.tool == "keys" and (k != "screw" or i.step.has("open")) else "",
			func() -> void: pass, func() -> String: return _turn_hint(w, k), 9999.0)
		u.info.turn = "p" + k
	if i.step.has("open"):
		_lift(w)


static func _way(k: String, now: float) -> float:
	return 1.0 if k == "screw" else (-1.0 if now > 0.5 else 1.0)


static func _turn_hint(w: WaterTrade, k: String) -> String:
	var i: Dictionary = w.active.info
	if k != "screw":
		return w._turn_hint("p" + k, i.gates[k], FAST[k])
	if not i.step.has("open"):
		return ""
	if Kit.tool != "keys":
		return "Needs the valve key"
	return "Turn the screw in, for more pressure" if float(w.dir.get("pscrew", 1.0)) > 0.0 else "Turn the screw out, for less pressure"


static func _hatch(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	if i.step.has("open"):
		i.step.erase("open")
		i.step.erase("gas")
		for k: String in ["vault", "leaf0", "leaf1"]:
			if w.things.has(k):
				w.things[k].queue_free()
				w.things.erase(k)
	else:
		if not w.game.truck.cones:
			w.blame(5, "You left a hatch open beside the sidewalk with no cones out")
		i.step.open = true
		_lift(w)
	w._noise(i.at, "clunk")


static func _lift(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var q: Dictionary = w.net.stations[i.prv]
	var f := Vector3(q.f[0], 0, q.f[1])
	var face := Basis(Vector3(-f.z, 0, f.x), Vector3.UP, -f)
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(1.72, 1.16)
	m.mesh = pl
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pit.gdshader")
	for v: Array in [["half_size", Vector2(0.86, 0.58)], ["depth", 1.9], ["pipe_r", 0.2], ["pipe_y", 1.0], ["pipe_color", Color(0.07, 0.17, 0.36)], ["crack", 0.0]]:
		mat.set_shader_parameter(v[0], v[1])
	m.material_override = mat
	w._stand("vault", m, i.at + Vector3(0, 0.092, 0))
	m.global_basis = face
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.42, 0.43, 0.43)
	steel.roughness = 0.5
	steel.metallic = 0.5
	for k in 2:
		var l := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.02, 0.84, 1.16)
		l.mesh = b
		l.material_override = steel
		w._stand("leaf%d" % k, l, i.at + face.x * (0.89 if k else -0.89) + Vector3(0, 0.5, 0))
		l.global_basis = face


static func _label(w: WaterTrade) -> String:
	var i: Dictionary = w.active.info
	if not i.step.has("open"):
		return "Vault of the reducing valve"
	if Kit.tool == "meter" and i.step.has("gas"):
		var q := gauges(w)
		return "Ahead of the valve %d psi, behind it %d psi, set for %d" % [roundi(q[0]), roundi(q[1]), wants(w)]
	return "Reducing valve" + (", empty" if i.step.has("bled") and not _wet(w) else (", rushing" if gives(w) > 1.5 else (", silent" if gives(w) <= 0.0 else ", humming")))


static func _wet(w: WaterTrade) -> bool:
	return w.active.info.gates["in"] > 0.0 or w.active.info.gates.out > 0.0


static func _hint(w: WaterTrade) -> String:
	var i: Dictionary = w.active.info
	if not i.step.has("open"):
		return ""
	if Kit.tool == "meter":
		return "Read both gauges" if i.step.has("gas") else "Test the air"
	return "Let the pressure off" if Kit.tool == "hands" and not i.step.has("bled") and not i.step.has("fixed") else ""


static func _look(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	if not i.step.has("open"):
		return
	if Kit.tool == "meter":
		if not i.step.has("gas"):
			i.step.gas = true
			i.step.aired = true
			GameState.toast.emit("Oxygen 20.9%, no gas. The air is good.", "good")
		else:
			var q := gauges(w)
			w.deed("prv", [q[0], q[1]])
			w.game.hud.toast("%d psi ahead of it, %d psi behind it" % [roundi(q[0]), roundi(q[1])], "info")
	elif Kit.tool == "hands" and not i.step.has("bled") and not i.step.has("fixed"):
		if not _aired(w):
			return
		if _wet(w):
			w.blame(6, "You loosened a fitting with a valve still open, and got soaked")
			return
		i.step.bled = true
		GameState.toast.emit("It hisses, drips and goes quiet. Both gauges fall to zero.", "good")
		w._noise(i.at, "rattle")


static func _aired(w: WaterTrade) -> bool:
	if w.active.info.step.has("gas"):
		return true
	w.blame(10, "You reached into a vault without testing the air")
	return false


static func _fix_hint(w: WaterTrade) -> String:
	var i: Dictionary = w.active.info
	if not i.step.has("open") or i.step.has("fixed") or Kit.tool != "hands":
		return ""
	var part: String = NEEDS[w.active.kind]
	if not Kit.has(part):
		return "Needs %s from the truck" % Kit.a(part)
	return "Put in a new diaphragm" if w.active.kind == "prv_high" else "Clean out the pilot and rebuild it"


static func _fix(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	if not i.step.has("open") or i.step.has("fixed") or Kit.tool != "hands" or not _aired(w):
		return
	if _wet(w) or not i.step.has("bled"):
		w.blame(10, "You opened up a valve that was still under pressure")
		return
	if Kit.draw(NEEDS[w.active.kind]).is_empty():
		return
	i.step.fixed = true
	# Backed off, so that the zone never gets too much while the pilot is being set.
	i.gates.screw = 0.7
	w._noise(i.at, "rattle")
	GameState.toast.emit("It's back together, with the pilot's screw backed off. Let the water in slowly, then set it.", "good")


static func turned(w: WaterTrade, key: String, to: float) -> void:
	var i: Dictionary = w.active.info
	var k := key.substr(1)
	if k == "screw" and not i.step.has("open"):
		return
	i.gates[k] = to
	if _wet(w):
		i.step.erase("bled")
	if k != "screw" and to >= 1.0:
		w.deed("opened")
	if k != "screw" and (to <= 0.0 or to >= 1.0):
		w.game.hud.toast("%s, %d turns." % ["Closed" if to <= 0.0 else "Open", FAST[k]], "info")
	_let(w)


static func most(key: String) -> float:
	return 1.5 if key == "pscrew" else 1.0


static func least(key: String) -> float:
	return 0.5 if key == "pscrew" else 0.0


## Read once more after all is open and set.
static func proved(w: WaterTrade) -> bool:
	if not is_set(w):
		return false
	for n in range(w.active.deeds.size() - 1, -1, -1):
		var d: Array = w.active.deeds[n]
		if d[0] == "opened":
			return false
		if d[0] == "prv":
			return absf(d[1][1] - wants(w)) <= CLOSE
	return false


static func checks(w: WaterTrade) -> Array:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	return [["Air in the vault tested", s.has("aired")], ["Valve repaired", s.has("fixed")], ["Both valves of the vault open again", s.has("fixed") and i.gates["in"] >= 1.0 and i.gates.out >= 1.0], ["Set for %d psi, and read again" % wants(w), proved(w)], ["Hatch closed", s.has("fixed") and not s.has("open")]]


static func steps(c: WaterCoach) -> void:
	var w := c.t
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	var fixed := s.has("fixed")
	var high: bool = w.active.kind == "prv_high"
	var at := func(k: String) -> Vector3: return (w.things[k] as Node3D).global_position
	c._cones()
	c._gauge("street", i.hyd[0], w._gauged() or fixed, "Put the gauge on the hydrant.", "It tells you what the houses here are getting.")
	var over := fixed and proved(w)
	c._add("hatch", s.has("open") or over, ["hands"], "Open the hatch of the vault.", "", "", at.call("hatch"))
	c._add("gas", s.has("gas") or over, ["gauge"], "Test the air in the vault.", "A closed vault can run out of oxygen, and you can't smell that.", "", at.call("prv"))
	c._add("look", w.did("prv") > 0, ["gauge"], "Read the two gauges.", "Behind the valve it reads nearly the same as ahead of it: the valve is stuck open." if high else "Plenty ahead of the valve and too little behind it: the valve is stuck shut.", "", at.call("prv"))
	c._add("in_c", fixed or i.gates["in"] <= 0.0, ["turn"], "Close the valve ahead of the vault, %d turns." % FAST["in"], "The other stations feed the zone meanwhile.", "", at.call("gate_in"))
	c._add("out_c", fixed or i.gates.out <= 0.0, ["turn"], "Close the valve behind the vault.", "Or the water comes back from that side.", "", at.call("gate_out"))
	c._add("bleed", fixed or s.has("bled"), ["hands"], "Let the pressure off.", "What is shut in there would throw the cover at you.", "", at.call("prv"))
	c._fetch(NEEDS[w.active.kind], fixed)
	c._add("mend", fixed, ["hold"], "Put in a new diaphragm." if high else "Clean out the pilot and rebuild it.", "A torn one can't push the valve shut." if high else "Its passages are as thin as a pencil lead, and grit blocks them.", "", at.call("prv"))
	c._add("in_o", i.gates["in"] >= 1.0, ["turn"], "Open the valve ahead of the vault, slowly.", "", "", at.call("gate_in"))
	c._add("out_o", i.gates.out >= 1.0, ["turn"], "Open the valve behind the vault.", "", "", at.call("gate_out"))
	c._add("set", is_set(w), ["turn"], "Turn the pilot's screw until it reads %d psi." % wants(w), "In for more, out for less.", "", at.call("gate_screw"))
	c._add("after", over, ["gauge"], "Read the two gauges again.", "", "", at.call("prv"))
	c._add("shut", not s.has("open"), ["hands"], "Close the hatch.", "Somebody could step into it in the dark.", "", at.call("hatch"))
