class_name Kept
## How a building was left, as plain values, for when it is taken down and put up again: its panel, every device, the
## doors, the wiring, the emergency lights, the power and what a fire has done. The same values come out of the new
## one as went into it. The people are not here: who they are goes by the building's seed, and where they are by
## the time of day.

const UNIT_SKIP := ["id", "pos", "normal", "sign", "heads", "smart", "drawn", "state", "turned", "lit", "faces_of", "spots"]
const SIM := ["water_on", "pumped", "water_damage", "vent_time", "time"]


static func take(p: Premises.Place) -> Dictionary:
	var f := p.fire
	var devs := {}
	for d: Device in Share._devices(p):
		devs[key(d, p)] = [Share.DEVICE.map(func(k: String) -> Variant: return d.get(k)), d.device_id, d.global_position, -d.global_basis.z, d.sound_index, d.zone, d.candela, d.system != null]
	var sys := {}
	for k: String in Share.SYSTEM:
		sys[k] = _copy(p.system.get(k))
	for k: String in ["troubles", "supervisories"]:
		sys[k] = _named(sys[k], p, true)
	var out := {"sys": sys, "devs": devs, "doors": Share._doors(p).map(func(d: Door) -> bool: return d.is_open), "lamps_off": p.lamps_off,
		"power": [f.power_on, f.power_cause, f.sim.time - f._power_off_at if f._power_off_at >= 0.0 else -1.0, f._line_back - f.sim.time if f._line_back >= 0.0 else -1.0],
		"incident": f.incident.duplicate(true) if Share.plain(f.incident) else {}, "sim": {}, "rooms": {}, "ways": {}, "rng": f.sim.rng.state}
	for k: String in SIM:
		out.sim[k] = f.sim.get(k)
	for i: int in f.sim.touched:
		out.rooms[i] = f.sim.rooms[i].duplicate(true)
	for i in f.sim.rooms.size():
		if not out.rooms.has(i) and (f.sim.rooms[i].smoke_v > 0.0 or f.sim.rooms[i].water_mm > 0.0):
			out.rooms[i] = f.sim.rooms[i].duplicate(true)
	out.touched = f.sim.touched.duplicate()
	for i in f.sim.portals.size():
		if f.sim.portals[i].burnt or f.sim.portals[i].burn > 0.0:
			out.ways[i] = [f.sim.portals[i].burnt, f.sim.portals[i].burn]
	if f.egress:
		out.egress = {"breaker": f.egress.breaker, "lights": f.egress.lights, "units": {}}
		for u: Egress.Unit in f.egress.units:
			out.egress.units[_spot(u.id, u.pos, p)] = Share.fields(u, UNIT_SKIP).duplicate(true)
	if p.wiring:
		var w: FireWiring = p.wiring
		var names := func(l: Array) -> Array: return l.filter(func(d: Variant) -> bool: return is_instance_valid(d)).map(func(d: Device) -> String: return key(d, p))
		out.wiring = {"breaker": w.breaker, "worn": w.worn, "load_t": w.load_t, "loaded": w.loaded, "ground": key(w.ground, p) if is_instance_valid(w.ground) else "",
			"open": names.call(w.open.keys()), "dead": names.call(w.dead.keys()), "lifted": {}}
		for c: String in w.lifted:
			out.wiring.lifted[c] = names.call(w.lifted[c])
	return out


## Only what is not as it was in `fresh`, which `take` gave earlier: far less than all of it.
static func changed(p: Premises.Place, fresh: Dictionary) -> Dictionary:
	var now := take(p)
	var gone: Array = fresh.devs.keys().filter(func(k: String) -> bool: return not now.devs.has(k))
	var parts := [[now.devs, fresh.devs]]
	if now.has("egress") and fresh.has("egress"):
		parts.append([now.egress.units, fresh.egress.units])
	for q: Array in parts:
		for k: String in q[0].keys():
			if q[1].get(k) == q[0][k]:
				q[0].erase(k)
	# Water on the floor of a large building is a great many numbers, nearly all of them alike.
	if not now.rooms.is_empty():
		now.rooms = Marshalls.raw_to_base64(var_to_bytes(now.rooms).compress(FileAccess.COMPRESSION_GZIP))
	return {"now": now, "gone": gone}


## All of it again, for `put`, once the building is as it was in `fresh`.
static func whole(p: Premises.Place, d: Dictionary) -> Dictionary:
	var full := take(p)
	full.devs.merge(d.now.devs, true)
	for k: String in d.gone:
		full.devs.erase(k)
	var units: Dictionary = full.egress.units if full.has("egress") else {}
	if d.now.has("egress"):
		units.merge(d.now.egress.units, true)
	for k: String in d.now:
		if k != "devs":
			full[k] = d.now[k]
	if full.rooms is String:
		var rooms: Variant = bytes_to_var(Marshalls.base64_to_raw(full.rooms).decompress_dynamic(1 << 26, FileAccess.COMPRESSION_GZIP))
		full.rooms = rooms if rooms is Dictionary else {}
	if full.has("egress"):
		full.egress.units = units
	return full


static func put(p: Premises.Place, was: Dictionary) -> void:
	var f := p.fire
	var by := {}
	for d: Device in Share._devices(p):
		var k := key(d, p)
		if was.devs.has(k):
			by[k] = d
		else:
			d.get_parent().remove_child(d)     # it was taken away before
			d.queue_free()
	for k: String in was.devs:
		if not by.has(k):
			var q: Array = was.devs[k]
			by[k] = p.builder.spawn_device(q[1], q[2], q[3], q[4], p.system)
	p.root.remove_meta("devices")
	if p.root.has_meta("named"):
		p.root.remove_meta("named")
	for k: String in by:
		var d: Device = by[k]
		var q: Array = was.devs[k]
		d.zone = q[5]
		d.candela = q[6]
		if not q[7]:
			d.link_to(null)
		for i in Share.DEVICE.size():
			if d.get(Share.DEVICE[i]) != q[0][i]:
				if Share.DEVICE[i] == "emergency_lit":
					d.set_emergency(q[0][i])
				else:
					d.set(Share.DEVICE[i], q[0][i])
	var doors := Share._doors(p)
	for i in mini(doors.size(), was.doors.size()):
		if (doors[i] as Door).is_open != was.doors[i]:
			(doors[i] as Door).toggle()
	# The model of the fire, before the power: that asks what time it is.
	for k: String in was.sim:
		f.sim.set(k, was.sim[k])
	f.sim.rng.state = was.rng
	for i: int in was.rooms:
		Share.mix(f.sim.rooms[i], was.rooms[i])
		f.sim._asleep.erase(i)
	for i: int in was.touched:
		f.sim.touched[i] = was.touched[i]
	for i: int in was.ways:
		f.sim.portals[i].burnt = was.ways[i][0]
		f.sim.portals[i].burn = was.ways[i][1]
	if p.wiring and was.has("wiring"):
		var w: FireWiring = p.wiring
		for k: String in ["breaker", "worn", "load_t", "loaded"]:
			w.set(k, was.wiring[k])
		w.ground = by.get(was.wiring.ground)
		for k: String in ["open", "dead"]:
			for n: String in was.wiring[k]:
				if by.has(n):
					w.get(k)[by[n]] = true
		for c: String in was.wiring.lifted:
			w.lifted[c] = was.wiring.lifted[c].filter(func(n: String) -> bool: return by.has(n)).map(func(n: String) -> Device: return by[n])
	if f.egress and was.has("egress"):
		f.egress.breaker = was.egress.breaker
		for u: Egress.Unit in f.egress.units.duplicate():
			var k := _spot(u.id, u.pos, p)
			if was.egress.units.has(k):
				Share.pour(u, was.egress.units[k])
			elif not u.usable():
				f.egress.units.erase(u)
	if not was.power[0]:
		f.set_power(false, was.power[1])
		f._power_off_at = f.sim.time - was.power[2]
		f._line_back = f.sim.time + was.power[3] if was.power[3] >= 0.0 else -1.0
	if f.egress and was.has("egress") and f.egress.lights != was.egress.lights:
		f.egress.switch_lights(was.egress.lights)
	Share.mix(f.incident, was.incident)
	p.lamps_off = was.lamps_off
	# Last, as all of the above has something to say to the panel.
	var sys: Dictionary = was.sys.duplicate(true)
	for k: String in ["troubles", "supervisories"]:
		sys[k] = _named(sys[k], p, false, by)
	Share.pour(p.system, sys)
	p.system.changed.emit()
	for k: String in by:
		if (by[k] as Device).is_system_device() and by[k].system:
			by[k].apply_system_state()
	f._dirty = true


static func key(d: Device, p: Premises.Place) -> String:
	return _spot(d.device_id, d.global_position, p)


static func _spot(id: String, at: Vector3, p: Premises.Place) -> String:
	var q := ((at - Vector3(p.d.origin[0], p.d.origin[1], p.d.origin[2])) * 50.0).round()
	return "%s@%d,%d,%d" % [id, q.x, q.y, q.z]


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Array or v is Dictionary else v


## The panel's list of troubles goes by the number each device has while the game runs, and the new ones have others:
## it is kept by where the device hangs.
static func _named(l: Dictionary, p: Premises.Place, out: bool, by := {}) -> Dictionary:
	var to := {}
	if out:
		for d: Device in Share._devices(p):
			to[str(d.get_instance_id())] = "=" + key(d, p)
	else:
		for k: String in by:
			to["=" + k] = str(by[k].get_instance_id())
	var r := {}
	for k: Variant in l:
		var s := str(k)
		var i := s.find(":")
		var tail := s.substr(i + 1)
		r[s.left(i + 1) + to[tail] if to.has(tail) else k] = l[k]
	return r
