class_name EngineKept
extends RefCounted
## A run of the engine half done, as plain values. The same dice light the same fire again, so of the building only what
## has changed since then is written down (`Kept`). Hose lies where it lay, and what was in the hands is on the ground or
## back on the engine.

const PUMP := ["tank", "engaged", "throttle", "tank_valve", "refill", "line_gate", "fdc_gate", "intake_open", "main_gpm", "main_psi", "psi", "used"]
const AIR := ["psi", "worn", "mask"]
const CAR := ["q", "hood", "wet", "cool", "out", "_t"]


static func pack(e: EngineCompany) -> Dictionary:
	var i := e.info()
	var job := Unfinished.slim(e.active)
	# The scene makes these itself.
	job.info.erase("planted")
	job.info.erase("people")
	var d := {"job": job, "city": {}, "coat": e.coat, "heard": e.heard, "lights": e.truck.lights, "pump": Unfinished.props(e.truck.pump, PUMP), "air": Unfinished.props(e.pack, AIR),
		"lines": {}, "crew": e.mates.map(func(m: EngineMate) -> Array: return [m.visible, m.global_position, m.order, m.goal if m.goal.is_finite() else null, m.get_meta("job", -1)]), "flows": e._open_hydrant() >= 0}
	for k: String in e.lines:
		if e._out(k):
			var l: EngineLine = e.lines[k]
			# A line for a hydrant or a sprinkler connection that is still in the hands goes back on the engine.
			if k == "attack" or not l.nozzle_held:
				d.lines[k] = l.kept()
	if e.car:
		d.car = Unfinished.props(e.car, CAR)
	var p := e.place()
	if p == null or not p.ready or not i.get("planted", false):
		return d
	d.house = Kept.changed(p, e._fresh)
	d.jammed = is_instance_valid(i.get("jammed")) and i.jammed.has_meta("jammed")
	d.people = i.people.filter(func(w: Dictionary) -> bool: return is_instance_valid(w.node)).map(func(w: Dictionary) -> Array: return [w.node.global_position, w.faint, w.state == "safe"])
	d.empty = p.fire.crowd.alarm_time >= 0.0 and p.fire.crowd.counts().inside == 0
	return d


## What is known without the scene.
static func near_to_hand(e: EngineCompany, d: Dictionary) -> void:
	e.coat = d.coat
	e.heard = d.heard
	Unfinished.set_props(e.truck.pump, d.pump)
	Unfinished.set_props(e.pack, d.air)
	if d.lights:
		e.truck.set_lights(true)


static func unpack(e: EngineCompany, d: Dictionary) -> void:
	var i := e.info()
	near_to_hand(e, d)
	if d.has("house"):
		_house(e, d)
	if not i.has("told"):
		return
	var live: bool = i.get("live", true)
	e._lay_out()
	if e.active.kind == "wires":
		i.live = live
		var tapes: Dictionary = i.get("tapes", {})
		for q: int in tapes:
			e._post(q, tapes[q])
		if tapes.size() == 3:
			e._ribbon()
	if d.has("car"):
		Unfinished.set_props(e.car, d.car)
		if e.car.hood:
			e._open_hood()
	if i.get("fan", "") == "set":
		e._stand_fan()
	if d.flows:
		e.net().hyd_open[int(i.hyd)] = 1.0
	for k: String in d.lines:
		var l: EngineLine = e._line(k)
		l.lay(d.lines[k])
		if k == "supply" and l.joined.is_finite() and i.has("hyd"):
			var w: World = e.game.main.world
			l.join(HydrantGear.outlet(w, int(i.hyd), 0.09), HydrantGear.faces(w, int(i.hyd)))
		if k == "fdc" and i.get("fdc", false):
			for x: Device in FireFaults.of_kind(e.place(), ["fdc"]):
				if x.global_position.distance_to(l.joined) < 0.5:
					i.fdc_dev = x
	for k in mini(e.mates.size(), d.crew.size()):
		var m := e.mates[k]
		var q: Array = d.crew[k]
		m.visible = q[0]
		m.global_position = q[1]
		m.order = q[2]
		m.goal = q[3] if q[3] is Vector3 else Vector3.INF
		m.remove_meta("job")
		if q[4] >= 0:
			m.set_meta("job", q[4])


static func _house(e: EngineCompany, d: Dictionary) -> void:
	var p := e.place()
	var i := e.info()
	var fw := p.fire
	Kept.put(p, Kept.whole(p, d.house))
	# The model of the fire goes by the heads and detectors as they are now, not as they were when it was lit again.
	fw._sprinkler_state.clear()
	fw._sensor_state.clear()
	fw._dirty = true
	fw._bind()
	fw._was_burning = fw.sim.burning()
	if is_instance_valid(i.get("jammed")) and not d.jammed:
		i.jammed.remove_meta("jammed")
	fw.start_crowd()
	if d.empty:
		fw.crowd.clear_out()
	for n: int in d.people.size():
		var q: Array = d.people[n]
		if n >= i.people.size():
			e._somebody(-1, q[0], q[1])
		var w: Dictionary = i.people[n]
		w.node.global_position = q[0]
		(w.use as Usable).global_position = q[0] + Vector3(0, 0.45, 0)
		if q[2]:
			w.state = "safe"
			w.body.rotation.x = 0.0
			w.body.position.y = 0.0
