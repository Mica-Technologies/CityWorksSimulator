class_name Share
## The state of a thing as plain values that can be sent, and put back into another copy of the same thing.
## Lists and tables are changed in place, never replaced: the models hold on to the very ones they show.

const SITE_SKIP := ["d", "at", "id", "ctl", "cab", "approaches", "awake", "catch_up", "visited", "rail", "cars_waiting"]
const CTL_SKIP: Array[String] = ["mate"]      # the signal next door is there on both sides already
const CAB_SKIP := ["ctl", "events", "family", "used", "unit_kind"]
## What a street or a cabinet has to be built again for.
const BUILT := ["aps", "fallen", "turned", "leds", "broken", "fresh", "renew", "beside", "masts", "raising", "crane", "strips", "sensors", "generator"]
const DEVICE := ["latched", "battery_low", "battery_failed_test", "valve_open", "test_valve_open", "fused", "flowing", "fdc_connected", "fdc_by_player", "fdc_caps_on", "ext_present", "ext_charge", "ext_pin_in", "emergency_lit", "in_smoke"]
const SYSTEM := ["in_alarm", "acknowledged", "silenced", "drill", "storm", "voice_evac_index", "events", "troubles", "ac_power", "supervisories", "off_normal_acknowledged", "program", "alarm_zones"]


const BY_DEVICE := ["troubles", "supervisories"]


## Whether a value is only numbers, words, lists and tables.
static func plain(v: Variant) -> bool:
	match typeof(v):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return false
		TYPE_ARRAY:
			for x: Variant in v:
				if not plain(x):
					return false
		TYPE_DICTIONARY:
			for k: Variant in v:
				if not plain(k) or not plain(v[k]):
					return false
	return true


static func fields(o: Object, skip: Array) -> Dictionary:
	var out := {}
	for p: Dictionary in o.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name not in skip:
			var v: Variant = o.get(p.name)
			if plain(v):
				out[p.name] = v
	return out


static func site(s: SignalSite) -> Dictionary:
	return {"site": fields(s, SITE_SKIP), "cab": fields(s.cab, CAB_SKIP), "ctl": fields(s.ctl, CTL_SKIP)}


## What of a thing is not as it is in another of the same make: far less than all of it, and sooner found.
static func apart(o: Object, new_: Object, skip: Array) -> Dictionary:
	var out := {}
	for k: String in _names(o, skip):
		var v: Variant = o.get(k)
		if v != new_.get(k) and plain(v):
			out[k] = v
	return out


static var _known := {}


static func _names(o: Object, skip: Array) -> Array:
	var s: Script = o.get_script()
	if not _known.has(s):
		_known[s] = o.get_property_list().filter(func(p: Dictionary) -> bool: return int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name not in skip).map(func(p: Dictionary) -> String: return p.name)
	return _known[s]


## Puts it into this copy, if it fits: see Fit.site. True when what stands in the street has to be built again.
static func into_site(s: SignalSite, st: Dictionary) -> bool:
	var was := _built(s)
	pour(s, st.site)
	pour(s.cab, st.cab)
	pour(s.ctl, st.ctl)
	MastWork.tidy(s)
	Renewal.tidy(s)
	Strips.tidy(s)
	HeadSwap.tidy(s)
	return _built(s) != was


static func _built(s: SignalSite) -> int:
	var l := []
	for k: String in BUILT:
		l.append(s.get(k) if k in s else s.cab.get(k))
	return hash(l)


static func pour(o: Object, st: Dictionary) -> void:
	for k: String in st:
		var now: Variant = o.get(k)
		var v: Variant = st[k]
		if typeof(now) == TYPE_DICTIONARY and typeof(v) == TYPE_DICTIONARY or typeof(now) == TYPE_ARRAY and typeof(v) == TYPE_ARRAY:
			mix(now, v)
		elif typeof(now) == typeof(v) or now == null:
			o.set(k, v)


## Makes one table or list the same as another without making new ones where there were some.
static func mix(into: Variant, from: Variant) -> void:
	if into is Dictionary:
		for k: Variant in into.keys():
			if not from.has(k) and plain(into[k]):
				into.erase(k)
		for k: Variant in from:
			into[k] = _blend(into.get(k), from[k])
	else:
		if into.is_typed() and into.get_typed_builtin() == TYPE_OBJECT:
			return
		var n: int = from.size()
		while into.size() > n:
			into.pop_back()
		for i in n:
			if i < into.size():
				into[i] = _blend(into[i], from[i])
			else:
				into.append(from[i])


static func _blend(now: Variant, v: Variant) -> Variant:
	if now is Dictionary and v is Dictionary or now is Array and v is Array:
		mix(now, v)
		return now
	return v


# ---------------------------------------------------------------- buildings

static func building(p: Premises.Place) -> Dictionary:
	var devs := []
	for d: Device in _devices(p):
		devs.append(DEVICE.map(func(k: String) -> Variant: return d.get(k)))
	var sys := {}
	for k: String in SYSTEM:
		sys[k] = p.system.get(k)
	for k: String in BY_DEVICE:
		sys[k] = _named(sys[k], p, 0)
	return {"sys": sys, "devs": devs, "doors": _doors(p).map(func(d: Door) -> bool: return d.is_open)}


## The same of one that has been taken down, from what was kept of it.
static func taken_down(p: Premises.Place) -> Dictionary:
	var sys := {}
	for k: String in SYSTEM:
		sys[k] = p.kept.sys[k]
	return {"sys": sys, "devs": p.kept.devs.values().map(func(q: Array) -> Array: return q[0]), "doors": p.kept.doors}


## The panel's lists go by the number each device has, and that is another one on every computer. Between them they go
## by where the device hangs. `way` 0 is out, 1 is in.
static func _named(l: Dictionary, p: Premises.Place, way: int) -> Dictionary:
	if not l.keys().any(func(k: Variant) -> bool: return str(k).contains(":")):
		return l
	if not p.root.has_meta("named"):
		var to := {}
		var back := {}
		for d: Device in _devices(p):
			to[str(d.get_instance_id())] = "=" + Kept.key(d, p)
			back["=" + Kept.key(d, p)] = str(d.get_instance_id())
		p.root.set_meta("named", [to, back])
	var by: Dictionary = p.root.get_meta("named")[way]
	var out := {}
	for k: Variant in l:
		var s := str(k)
		var i := s.find(":") + 1
		out[s.left(i) + by[s.substr(i)] if by.has(s.substr(i)) else k] = l[k]
	return out


static func into_building(p: Premises.Place, st: Dictionary) -> void:
	var sys: Dictionary = st.sys.duplicate()
	for k: String in BY_DEVICE:
		if sys.get(k) is Dictionary:
			sys[k] = _named(sys[k], p, 1)
	var l := _devices(p)
	for i in mini(l.size(), st.devs.size()):
		var d: Device = l[i]
		for k in DEVICE.size():
			if d.get(DEVICE[k]) != st.devs[i][k]:
				if DEVICE[k] == "emergency_lit":
					d.set_emergency(st.devs[i][k])
				else:
					d.set(DEVICE[k], st.devs[i][k])
	var doors := _doors(p)
	for i in mini(doors.size(), st.doors.size()):
		if (doors[i] as Door).is_open != st.doors[i]:
			(doors[i] as Door).toggle()
	# After the devices: a valve that is turned tells the panel of it, and the lists that came have it as well.
	pour(p.system, sys)
	p.system.changed.emit()
	for d: Device in l:
		if d.is_system_device():
			d.apply_system_state()


static func _devices(p: Premises.Place) -> Array:
	if not p.root.has_meta("devices"):
		p.root.set_meta("devices", p.root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Device))
	return p.root.get_meta("devices").filter(func(n: Variant) -> bool: return is_instance_valid(n) and not n.is_queued_for_deletion())


static func _doors(p: Premises.Place) -> Array:
	if not p.root.has_meta("doors"):
		p.root.set_meta("doors", p.root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Door))
	return p.root.get_meta("doors")
