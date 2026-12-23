class_name FireKept
extends RefCounted
## A life safety job half done, as plain values: how the building stands, and what has been tried and proved in it. `Kept`
## knows how a building was left. The same dice put the same fault into it again, so of all its devices only those that
## have changed since then are written down.

const LISTS := ["tried", "proved", "tested", "late"]       # of a job, by device or unit


static func _word(k: Variant, p: Premises.Place) -> String:
	if k is Egress.Unit:
		return "u %d" % p.fire.egress.units.find(k)
	if k is Device:
		return "d " + Kept.key(k, p)
	for w: String in ["seen", "lux"]:
		if str(k).begins_with(w):
			for i in p.fire.egress.units.size():
				if str(k) == "%s%s" % [w, p.fire.egress.units[i].get_instance_id()]:
					return "%s %d" % [w, i]
	return "s " + str(k)


static func _thing(s: String, p: Premises.Place, by: Dictionary) -> Variant:
	var rest := s.substr(s.find(" ") + 1)
	match s.get_slice(" ", 0):
		"u": return p.fire.egress.units[int(rest)]
		"d": return by.get(rest)
		"seen", "lux": return "%s%s" % [s.get_slice(" ", 0), p.fire.egress.units[int(rest)].get_instance_id()]
	return rest


static func pack(t: FireTrade, fresh: Dictionary) -> Dictionary:
	var p: Premises.Place = t.active.place
	var now := Kept.take(p)
	var gone: Array = fresh.devs.keys().filter(func(k: String) -> bool: return not now.devs.has(k))
	for q: Array in [[now, fresh, "devs"], [now.egress, fresh.egress, "units"]]:
		for k: String in q[0][q[2]].keys():
			if q[1][q[2]].get(k) == q[0][q[2]][k]:
				q[0][q[2]].erase(k)
	var d := {"now": now, "gone": gone, "lists": {}, "told": p.fire.people_told}
	for k: String in LISTS:
		if t.active.has(k):
			var q := {}
			for x: Variant in t.active[k]:
				if not x is Object or is_instance_valid(x):
					q[_word(x, p)] = t.active[k][x]
			d.lists[k] = q
	for x: Device in p.builder.devices():
		if x.has_meta("dusty"):
			d.dusty = float(x.get_meta("dusty"))
	var watch := t.game.watch
	var st := watch.state(p.id)
	# An engine that was on its way is sent again. One that was at the door has been, and is not called back.
	d.watch = [maxf(0.0, watch._until.get(p.id, 0.0) - watch.minutes), {"coming": "calling", "there": "known"}.get(st, st)]
	return d


static func unpack(t: FireTrade, d: Dictionary) -> void:
	var p: Premises.Place = t.active.place
	var w := t.wiring()
	var full := Kept.take(p)
	full.devs.merge(d.now.devs, true)
	for k: String in d.gone:
		full.devs.erase(k)
	var units: Dictionary = full.egress.units
	units.merge(d.now.egress.units, true)
	for k: String in d.now:
		if k != "devs":
			full[k] = d.now[k]
	full.egress.units = units
	if d.fitted:
		match t.active.kind:
			"ex_missing": p.fire.egress.hang(t.active.fault.unit)
			"ex_blocked":
				t.active.fault.unit.cover.queue_free()
				t.active.fault.unit.cover = null
		t.clear_base()
	for k: String in ["open", "dead"]:
		for x: Variant in (w.get(k) as Dictionary).keys():
			if not Kept.key(x, p) in full.wiring[k]:
				w.mend(x)
	Kept.put(p, full)
	p.fire._pull_device_state()
	p.fire.people_told = d.told
	var by := {}
	for x: Device in p.builder.devices():
		by[Kept.key(x, p)] = x
		if x.has_meta("dusty"):
			if d.has("dusty"):
				x.set_meta("dusty", d.dusty)
			else:
				x.remove_meta("dusty")
	var watch := t.game.watch
	if d.watch[0] > 0.0:
		watch._until[p.id] = watch.minutes + float(d.watch[0])
	if d.watch[1] == "":
		watch._calls.erase(p.id)
	else:
		watch._calls[p.id] = {"st": d.watch[1], "t": 0.0}
	for k: String in d.lists:
		var q := {}
		for s: String in d.lists[k]:
			var x: Variant = _thing(s, p, by)
			if x != null:
				q[x] = d.lists[k][s]
		t.active[k] = q
	p.fire.egress._run(0.0, 0.0)
