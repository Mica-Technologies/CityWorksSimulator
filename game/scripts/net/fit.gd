class_name Fit
## Looks inside what other computers have packed: Wire sees to the message, this to what was in the parcel. Nothing of
## theirs is used before it has been through here. A thing fits when it is made as our own copy of it is: the same
## kinds of value in the same places, lists as long as ours, numbers that are numbers, and places on the map.

const MAP := 20000.0                 # metres from the middle of the city: nothing is farther out
const WORDS := 4000                  # characters in one text
const DEEP := 14                     # tables in tables

## Why the last thing was turned away, and what to teach this file when it was one of our own: for the tests.
static var why := ""
static var _left := 0                # how many more values may still come, while one thing is looked through


static func _no(text: String) -> bool:
	why = text
	return false


## A value for one of those: what came may be of any size.
static func _brief(v: Variant) -> String:
	return "a %s" % type_string(typeof(v)) if v is Array or v is Dictionary or v is String and v.length() > 80 else str(v).left(200)


## For the tests: something the game made itself, as another player gets it. "" when they take it, or why they do not.
static func refuses(check: Callable, what: Array) -> String:
	why = ""
	if check.callv(bytes_to_var(var_to_bytes(what))):
		return ""
	return why if why != "" else "Fit.%s turns it away" % check.get_method()


# ---------------------------------------------------------------- plain values

## Only numbers, words, places, lists and tables, all of them finite, and no more than `most` of them.
static func plain(v: Variant, most := 20000) -> bool:
	_left = most
	return _plain(v, 0)


## The same for what is written in a save, where each table is two of them: one says what the other is.
static func written(v: Variant, most := 200000) -> bool:
	_left = most
	return _plain(v, -DEEP)


static func _plain(v: Variant, deep: int) -> bool:
	_left -= 1
	if _left < 0 or deep > DEEP:
		return false
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT: return true
		TYPE_FLOAT: return is_finite(v)
		TYPE_STRING, TYPE_STRING_NAME: return v.length() <= WORDS
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4, TYPE_TRANSFORM3D, TYPE_BASIS, TYPE_QUATERNION, TYPE_AABB, TYPE_RECT2, TYPE_PLANE, TYPE_TRANSFORM2D: return v.is_finite()
		TYPE_VECTOR2I, TYPE_VECTOR3I, TYPE_VECTOR4I, TYPE_RECT2I: return true
		TYPE_COLOR: return is_finite(v.r + v.g + v.b + v.a)
		TYPE_ARRAY:
			for x: Variant in v:
				if not _plain(x, deep + 1):
					return false
			return true
		TYPE_DICTIONARY:
			for k: Variant in v:
				if not _key(k) or not _plain(v[k], deep + 1):
					return false
			return true
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			_left -= v.size() / 16
			return _left >= 0
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY:
			_left -= v.size() / 4
			return _left >= 0 and finite(v)
		TYPE_PACKED_STRING_ARRAY:
			_left -= v.size()
			return _left >= 0
	return false


static func _key(k: Variant) -> bool:
	return k is int or k is String and k.length() < 200 or k is StringName or k is Vector2i or k is float and is_finite(k)


## Every number of a packed list. The sum of numbers that are numbers is one too, and is quicker than asking each.
static func finite(l: Variant) -> bool:
	if l is PackedFloat32Array or l is PackedFloat64Array:
		var sum := 0.0
		for x: float in l:
			sum += absf(x)
		return is_finite(sum)
	if l is PackedVector3Array:
		var sum := Vector3.ZERO
		for x: Vector3 in l:
			sum += x.abs()
		return sum.is_finite()
	if l is PackedVector2Array:
		var sum := Vector2.ZERO
		for x: Vector2 in l:
			sum += x.abs()
		return sum.is_finite()
	if l is PackedColorArray:
		var sum := 0.0
		for x: Color in l:
			sum += absf(x.r) + absf(x.g) + absf(x.b) + absf(x.a)
		return is_finite(sum)
	return true


static func num(v: Variant, least := -1e9, most := 1e9) -> bool:
	return (v is int or v is float) and v >= least and v <= most


static func whole(v: Variant, least: int, most: int) -> bool:
	return v is int and v >= least and v <= most


static func word(v: Variant, most := 300) -> bool:
	return v is String and v.length() <= most


static func spot(v: Variant) -> bool:
	return v is Vector3 and v.is_finite() and absf(v.x) < MAP and absf(v.y) < MAP and absf(v.z) < MAP


## Where something is, in the street or on what it hangs from. It may be made larger or smaller, but not without end.
static func place(v: Variant) -> bool:
	return v is Transform3D and v.is_finite() and spot(v.origin) and v.basis.x.length_squared() < 1e6 and v.basis.y.length_squared() < 1e6 and v.basis.z.length_squared() < 1e6


static func _all(l: Variant, most: int, each: Callable) -> bool:
	if not l is Array or l.size() > most:
		return false
	for x: Variant in l:
		if not each.call(x):
			return false
	return true


static func _floats(v: Variant, n: int) -> bool:
	return v is PackedFloat32Array and v.size() == n and finite(v)


## The least and the most of a packed list of whole numbers, both within bounds.
static func _within(l: PackedInt32Array, least: int, most: int) -> bool:
	if l.is_empty():
		return true
	var a := Array(l)
	return a.min() >= least and a.max() <= most


# ---------------------------------------------------------------- as ours is

## Lists and tables that grow and shrink, by name: what a key of it is like, or null for a list, and what is in it.
const LOOSE := {
	"log": [null, [0.0, ""]], "alarms": [null, [0.0, ""]], "m_log": [null, [0.0, "", null]], "notes": [null, ""], "shorts": [null, [0, 0]], "fault_ch": [null, 0],
	"rail_omit": [null, 0], "bike": [null, 0], "day_plan": [null, [0, 0]], "events": [null, ""],
	"patterns": [null, {"cycle": 0.0, "splits": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "offset": 0.0}],
	"filed": [0, {"cycle": 0.0, "splits": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "offset": 0.0}],
	"bad": ["", null], "fallen": [0, {"way": 0.0, "stage": 1}], "turned": [0, 0.0], "stuck_button": [0, ""], "unhooked": [0, true], "pressed": [0, 0.0], "aps": [0, true], "evp_seen": [0, 0.0], "sent_for": [0, 0.0], "tsp_seen": [0, 0.0], "evp_bad": [0, ""], "losing": [0, 0], "strips": [0, 0], "renew": ["", null], "masts": ["", null], "raising": [0, 0], "crane": [null, 0.0], "beside": [0, {"type": "", "body": "", "plate": "", "stage": 0}], "leds": [0, true],
	"broken": [0, {"what": "", "part": 0, "stage": 0}], "fresh": [0, {"type": "", "body": "", "plate": "", "off": 0.0, "wires": []}], "wires": [null, 0],
	"open_wire": [0, true], "lifted": [0, true], "grounded": [0, true], "permit": ["", true], "_timer": ["", 0.0],
	"controls": [null, 0.0], "groups": [null, {"id": 0, "name": "", "scan": true}], "keys": ["", ""],
	"plain": [null, {"name": "", "receive": 0.0, "send": 0.0, "code": null, "width": 0.0, "power": 0.0, "time_out": 0}],
	"troubles": ["", ""], "supervisories": ["", ""], "alarm_zones": ["", true], "zones": ["", null],
}
## What a table has only now and then, by the name of the table: a loop that has seen a car, one that is broken.
const MAYBE := {"detectors": ["seen", "flat", "open_loop"]}
const MANY := 600                    # in one of those
## What whole numbers may be, by the name of what they are in: they are looked up by, so ours would break on others.
const RANGE := {
	"phase": [0, 8], "next": [0, 8], "prev": [0, 8], "preempt": [0, 8], "evp_in": [0, 8], "tsp": [0, 8], "tsp_in": [0, 8], "stage": [0, 5], "pre": [0, 8], "_pre_was": [0, 8], "rail_phase": [0, 8], "rail_omit": [0, 8], "bike": [0, 8], "coordinated": [0, 8],
	"iv": [0, 4], "ended": [0, 6], "group": [0, 1], "pending": [-1, 1], "coord": [0, 3], "rail_st": [0, 2], "state": [0, 4], "ped": [0, 2], "mode": [0, 2], "m_state": [0, 3], "bike_show": [0, 7],
	"pattern": [0, 255], "manual_pattern": [0, 255], "day_plan": [0, 1440], "bike_ch": [0, 16], "flash_color": [0, 2], "fault_ch": [0, 16], "shorts": [0, 50], "voice_evac_index": [0, 50], "lead": [1, 2],
	"fallen": [0, 200], "turned": [0, 200], "stuck_button": [0, 200], "unhooked": [0, 200], "pressed": [0, 200], "aps": [0, 200], "evp_seen": [0, 8], "sent_for": [0, 8], "tsp_seen": [0, 8], "evp_bad": [0, 8], "leds": [0, 1000], "broken": [-200, 200], "fresh": [-200, 200], "part": [0, 4], "wires": [-1, 4], "losing": [0, 1000], "strips": [0, 200], "beside": [-200, 200], "raising": [0, 200], "filed": [0, 255], "open_wire": [0, 50], "lifted": [0, 16], "grounded": [0, 50],
}
## What the map gives and nobody changes.
const SAME := ["lamps.head", "lamps.section", "lamps.circuit", "head_lamps", "ped_lamps", "card_lights", "sensors.type", "sensors.approach", "sensors.phase", "sensors.pole", "sensors.arm", "sensors.card",
	"detectors.lane", "detectors.approach", "rail.x", "sees"]


## Whether a value of theirs is made as ours is. `name_` is what it is called, or what the list it is in is called.
static func like(v: Variant, ours: Variant, name_ := "", most := 40000) -> bool:
	_left = most
	return _like(v, ours, name_, 0)


static func _like(v: Variant, ours: Variant, name_: String, deep: int) -> bool:
	# A star before the name: it is what stands in that list, and not the list.
	_left -= 1
	if _left < 0 or deep > DEEP:
		return false
	var t := typeof(ours)
	if ours == null:
		return _plain(v, deep)
	if t == TYPE_INT or t == TYPE_FLOAT:
		if not (v is int or v is float and is_finite(v)):
			return false
		var r: Variant = RANGE.get(name_.trim_prefix("*"))
		return r == null or t == TYPE_FLOAT or v is int and v >= r[0] and v <= r[1] or _no("Fit.RANGE: \"%s\" is %s, and only %s is let in" % [name_, _brief(v), r])
	if typeof(v) != t:
		return _no("\"%s\" is a %s here and a %s there" % [name_, type_string(t), type_string(typeof(v))])
	match t:
		TYPE_DICTIONARY:
			if LOOSE.has(name_) and LOOSE[name_][0] != null:
				var sample: Array = LOOSE[name_]
				if v.size() > MANY:
					return false
				for k: Variant in v:
					if typeof(k) != typeof(sample[0]) or not _like(k, sample[0], name_, deep + 1) or not _like(v[k], sample[1], "", deep + 1):
						return _no("Fit.LOOSE: what is in \"%s\" is not as it says there: %s" % [name_, _brief(v[k])])
				return true
			var gone := 0
			for k: Variant in ours:
				if not v.has(k):
					if k in MAYBE.get(name_.trim_prefix("*"), []):
						gone += 1
						continue
					return _no("Fit.LOOSE: \"%s\" has no \"%s\" there. A table that grows and shrinks has to be named" % [name_, k])
				var inner := str(k)
				if not _like(v[k], ours[k], inner, deep + 1) or SAME.has(name_ + "." + inner) and v[k] != ours[k]:
					return false
			if v.size() > ours.size() - gone:
				# Something may have been noted down that is not there from the start, but only by name.
				if ours.is_empty() or v.size() > ours.size() + 40 or ours.keys()[0] is int:
					return _no("Fit.LOOSE: \"%s\" has more in it there. A table that grows and shrinks has to be named" % name_)
				for k: Variant in v:
					if not ours.has(k) and not ((k is String or k is StringName) and k.length() < 200 and _plain(v[k], deep + 1)):
						return false
			return true
		TYPE_ARRAY:
			if LOOSE.has(name_) and LOOSE[name_][0] == null:
				if v.size() > MANY:
					return false
				for x: Variant in v:
					if not _like(x, LOOSE[name_][1], "*" + name_, deep + 1):
						return _no("Fit.LOOSE: what is in \"%s\" is not as it says there: %s" % [name_, _brief(x)])
				return true
			if v.size() != ours.size():
				return _no("Fit.LOOSE: \"%s\" is %d long here and %d there. A list that grows and shrinks has to be named" % [name_, ours.size(), v.size()])
			for i: int in v.size():
				if not _like(v[i], ours[i], name_, deep + 1):
					return false
			return true
		TYPE_PACKED_INT32_ARRAY:
			return v.size() == ours.size() and (not RANGE.has(name_) or _within(v, RANGE[name_][0], RANGE[name_][1]))
		TYPE_PACKED_BYTE_ARRAY:
			return v.size() == ours.size()
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_COLOR_ARRAY:
			return v.size() == ours.size() and finite(v)
	return _plain(v, deep)


## A table of an object's own values: only those we would send ourselves, each as ours is.
static func fields(o: Object, skip: Array, st: Variant) -> bool:
	if not st is Dictionary or st.size() > 200:
		return false
	for k: Variant in st:
		if not k is String or k in skip:
			return false
		var ours: Variant = o.get(k)
		if ours == null or not _script_has(o, k) or not like(st[k], ours, k) or SAME.has(k) and st[k] != ours:
			return why == "" and _no("Fit.fields: \"%s\" of %s is %s here and %s there" % [k, o.get_script().get_global_name(), _brief(ours), _brief(st[k])])
	return true


static var _own := {}                # script -> {the names of its variables: true}


static func _script_has(o: Object, k: String) -> bool:
	var s: Script = o.get_script()
	if s == null:
		return false
	if not _own.has(s):
		var l := {}
		for p: Dictionary in o.get_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				l[p.name] = true
		_own[s] = l
	return _own[s].has(k)


static func site(s: SignalSite, st: Variant) -> bool:
	return Wire.site_state(st) and fields(s, Share.SITE_SKIP, st.site) and fields(s.cab, Share.CAB_SKIP, st.cab) and fields(s.ctl, Share.CTL_SKIP, st.ctl)


## A building's state. What it is laid over may not stand yet, so its devices are counted when it is.
static func building(p: Premises.Place, st: Variant) -> bool:
	if not Wire.place_state(st) or st.devs.size() > 5000 or st.doors.size() > 2000:
		return false
	for q: Array in st.devs:
		for i in Share.DEVICE.size():
			if not (num(q[i], 0.0, 10.0) if Share.DEVICE[i] == "ext_charge" else q[i] is bool):
				return false
	if not st.doors.all(func(d: Variant) -> bool: return d is bool):
		return false
	for k: Variant in st.sys:
		if not k in Share.SYSTEM or p != null and p.system != null and not like(st.sys[k], p.system.get(k), k):
			return false
	return p != null or plain(st.sys)


# ---------------------------------------------------------------- jobs, and the dispatcher's board

## A job that another player's computer made up, with its places found again, for a trade as it is here.
static func job(j: Variant, trade: String, g: Game) -> bool:
	if not (j is Dictionary and word(j.get("kind")) and word(j.get("title")) and word(j.get("text"), 1000) and num(j.get("limit"), 0, 1e5) and num(j.get("pay"), 0, 1e6)
			and j.get("deeds") is Array and j.get("info") is Dictionary and word(j.get("spot", "")) and spot(j.get("at", Vector3.ZERO))):
		return false
	var c: Crew = g.crews.get(trade)
	if c == null:
		return trade == "signal" and (Jobs.kinds().has(j.kind) and j.get("site") is SignalSite or Roadside.of(j.get("site")) != null and Roadside.of(j.site).suits(j.kind, j.site)) and _in_city(j, trade, g)
	if not (_fire(j) if trade == "fire" else c.kinds().has(j.kind)):
		return false
	if not Forms.fits(j, c.forms()):
		return _no("Fit.job: %s has no form %s" % [_brief(j.kind), _brief(j.form)])
	if not _in_city(j, trade, g):
		return false
	var where: Variant = j.get("where")
	if trade in ["cell", "radio"]:
		if not j.has("where"):
			return trade == "radio" or j.has("no_place")
		return where is String and j.has("spot") and (c.world.sites.has(where) or trade == "cell" and c.world.cells.has(where))
	return where == null or not where is Dictionary or where.values().all(spot)


## A call to a building: a fault that it can have, or a round and what there is to find on it. The fire trade has its
## kinds in tables of its own.
static func _fire(j: Dictionary) -> bool:
	if not (j.get("place") is Premises.Place and j.get("tried") is Dictionary and j.get("proved") is Dictionary):
		return _no("Fit._fire: a call without its building, or without what was tried there")
	if FireTrade.round_(j.kind):
		return j.info.get("flaw") is String and j.info.flaw in FireTrade.flaws(j.place, j.kind) or _no("Fit._fire: %s does not find %s there" % [j.kind, _brief(j.info.get("flaw"))])
	return FireFaults.KINDS.has(j.kind) and FireFaults.can(j.place, j.kind) or _no("Fit._fire: that building cannot have %s" % _brief(j.kind))


## A car that somebody wants towed: where it stands, which way it points and how it looks.
static func car(d: Variant) -> bool:
	return d is Dictionary and d.size() <= 8 and d.get("at") is Vector3 and spot(d.at) and d.get("way") is Vector3 and d.way.is_finite() and absf(d.way.length() - 1.0) < 0.05 and d.get("kind") is String and Casualty.SORTS.has(d.kind) \
		and d.get("paint") is Color and is_finite(d.paint.r + d.paint.g + d.paint.b) and word(d.get("plate", ""), 12) and word(d.get("why", ""), 60)


## Who asked for a truck or an ambulance, and their number for it. Players have numbers up to 2^31.
static func caller(v: Variant) -> bool:
	return v is Array and v.size() == 2 and num(v[0], 1, 0x7FFFFFFF) and num(v[1], 0, 1 << 30)


## Somebody who needs an ambulance: where, and what for.
static func aid(d: Variant) -> bool:
	return d is Dictionary and d.size() <= 6 and d.get("at") is Vector3 and spot(d.at) and word(d.get("nature")) and word(d.get("place"), 60) and d.get("scene") is bool


## What the whole numbers in a job are, by the trade and their name: how many of those there are here. A job is looked
## at with these before a crew takes it over, for it is looked up by them. `null` is a number that nothing is looked up by.
static func _how_many(what: String, j: Dictionary, g: Game) -> Variant:
	var grid: PowerGrid = g.main.world.grid
	var water: WaterNet = g.water.net
	match what:
		"power.light": return grid.n_lights
		"power.pole": return grid.n_poles
		"power.tx": return grid.n_tx
		"power.drop": return grid.drops.size() / 4
		"power.sub": return grid.subs.size()
		"power.tie": return grid.ties.size()
		"power.loop": return grid.loops.size()
		"power.high": return grid.high.get("at", []).size() / 6
		"power.bad": return int(grid.loops[j.loop].open) if _nth(j.get("loop"), grid.loops.size()) else 0
		"water.pipe": return water.pipes.size()
		"water.hyd": return water.hydrants.size()
		"water.shut": return water.valves.size()
		"sweep.hydrant": return water.hydrants.size()
		"water.prv": return water.stations.size()
		"water.strip": return water.strips.size()
		"paving.lane", "engine.lane": return g.main.traffic.net.lanes.size()
		"metro.yard": return g.main.metro.net.data.depot.board.size()
		"police.x": return g.main.railway.crossings.size()
		"tow.pole":
			var s: SignalSite = Party._site(int(j.site)) if num(j.get("site")) else null
			return s.d.poles.size() if s else 0
		"bus.a", "bus.b":
			var r: Dictionary = g.bus.net.route(j.route if j.get("route") is String else "")
			return r.dirs[j.dir].stops.size() if not r.is_empty() and _nth(j.get("dir"), r.dirs.size()) else 0
		"bus.dir", "zone.end", "sweep.side", "parking.side": return 2
		"signal.card", "signal.det", "signal.sensor", "signal.pole", "signal.phase", "signal.head":
			if not j.site is SignalSite:
				return 0
			var s: SignalSite = j.site
			return {"card": s.cab.cards.size(), "det": s.ctl.detectors.size(), "sensor": s.sensors.size(), "pole": s.d.poles.size(), "phase": 9, "head": s.d.heads.size()}[what.get_slice(".", 1)]
	if what.get_slice(".", 1) == "edge":
		return g.main.world.net.edges.size()
	return null


## One that comes out of a save may have become 12.0.
static func _nth(v: Variant, n: int) -> bool:
	return num(v, 0, n - 1) and is_equal_approx(v, roundf(v))


## Whether every place and number in a job that came from somewhere else is one this city has.
static func _in_city(j: Dictionary, trade: String, g: Game) -> bool:
	for d: Dictionary in [j, j.info]:
		for key: Variant in d:
			var v: Variant = d[key]
			if v is Object or not (key is String or key is StringName):
				continue
			var k := str(key)
			for i: Variant in v if v is Array and k in ["hyd", "shut"] and trade == "water" else [v]:
				var n: Variant = _how_many("%s.%s" % [trade, k], j, g)
				if n != null and not _nth(i, n):
					return _no("Fit._how_many: there is no %s.%s %s here" % [trade, k.left(40), _brief(i)])
			if k in ["at", "front", "dir", "cover", "heading"] and v is Vector3 and not spot(v) or k in ["s", "side", "across", "along", "lane_x", "pole_x"] and not num(v, -MAP, MAP):
				return _no("\"%s\" of a job is %s" % [k, _brief(v)])
	match trade:
		"power":
			if j.get("kind") == "high_line" and not (j.has("high") and HighLine.steel(g.power.grid(), int(j.high))):
				return _no("Fit._in_city: work on the high line without its steel pole")
			if j.get("kind") == "light_street" and not StreetLed.sound(g.power.grid(), j):
				return _no("Fit._in_city: a street to change without its lights")
			# The cable that comes to a cabinet has one before it, but for the first.
			return not PowerLoops.KINDS.has(j.get("kind")) or j.has("loop") and num(j.get("bad"), 0 if j.kind == "pad_tx" else 1) and (j.kind != "car_pad" or int(j.bad) < int(g.power.grid().loops[int(j.loop)].open) - 1) or _no("Fit._in_city: a job on a buried loop without its cabinet")
		"bus":
			for k: String in ["legs", "round", "shut"]:
				var l: Variant = [j[k]] if k == "shut" and j.has(k) else j.get(k, [])
				if not _all(l, 400, func(q: Variant) -> bool: return q is Array and q.size() == 2 and _nth(q[0], g.main.world.net.edges.size()) and _nth(q[1], 2)):
					return _no("Fit._in_city: the streets of a bus trip, \"%s\"" % k)
			return not j.has("route") or j.route is String and num(j.get("a")) and num(j.get("b")) and j.get("legs") is Array and _all(j.get("skips", []), 100, func(i: Variant) -> bool: return _nth(i, 1000)) and j.b >= j.a and j.get("bus") is String and j.bus == g.bus.net.route(j.route).get("bus") or _no("Fit._in_city: a bus trip that no route has")
		"snow":
			return _all(j.get("sheet", []), 200, func(q: Variant) -> bool: return q is Dictionary and _nth(q.get("e"), g.main.world.net.edges.size()) and plain(q)) or _no("Fit._in_city: the sheet of a street job")
		"sweep":
			if j.info.has("fill") and not (HydrantFill.fits(j.info.fill) and j.info.has("hydrant")):
				return _no("Fit._in_city: water from a hydrant")
			if not _all(j.get("bad", []), 9, func(q: Variant) -> bool: return q is String and YardWork.ROUND.has(q)):
				return _no("Fit._in_city: what is wrong with a sweeper")
			var there := func(q: Variant) -> bool: return q is Dictionary and _nth(q.get("e"), g.main.world.net.edges.size()) and plain(q)
			if not _all(j.get("sheet", []), 200, func(q: Variant) -> bool: return q is Dictionary and _nth(q.get("e"), 1 << 30) and g.sweep.real(int(q.e)) and plain(q)):
				return _no("Fit._in_city: the sheet of a street job")
			if not _all(j.get("drains", []), 20, func(q: Variant) -> bool: return there.call(q) and _nth(q.get("side"), 2) and num(q.get("s"), 0.0, MAP) and q.get("at") is Vector3 and spot(q.at) and num(q.get("muck"), 0, 100)):
				return _no("Fit._in_city: a storm drain")
			return not j.has("items") or j.has("edge") and num(j.get("s")) and _all(j.items, 20, func(q: Variant) -> bool: return q is Dictionary and q.get("k") in ["ahead", "closed", "barricade"] and _nth(q.get("end"), 2) and ["at", "face", "home", "home_face"].all(func(k: String) -> bool: return q.get(k) is Vector3 and spot(q[k]))) or _no("Fit._in_city: what closes a street")
		"metro":
			var m: MetroNet = g.main.metro.net
			return m.lines.has(j.get("line")) and num(j.get("way"), -1, 1) and m.stations.has(j.get("from")) and m.stations.has(j.get("to")) or _no("Fit._in_city: a trip of the metro from %s to %s" % [_brief(j.get("from")), _brief(j.get("to"))])
		"cell": return not j.has("sector") or j.sector in CellSite.SECTORS or _no("Fit._in_city: a sector of a cell site")
		"radio":
			var r: RadioNet = g.radio.world.net
			return not j.has("target") or j.target is int and r.radios.has(j.target) or j.target is String and (r.repeaters.has(j.target) or g.radio.world.sites.has(j.target)) or _no("Fit._in_city: there is no radio %s" % _brief(j.target))
		"tow": return (not j.has("car") or car(j.car)) and (not j.has("caller") or caller(j.caller)) and (not j.has("site") or num(j.site) and Party._site(int(j.site)) != null) or _no("Fit._in_city: a signal that is not here")
		"medic", "road":
			if j.has("caller") and not caller(j.caller):
				return _no("Fit._in_city: who called an ambulance")
			for k: String in ["house", "out"]:
				if j.has(k) and not (j[k] is Array and j[k].size() == 2 and num(j[k][0], -MAP, MAP) and num(j[k][1], -MAP, MAP)):
					return _no("Fit._in_city: \"%s\" of a job" % k)
		"zone": return not j.has("app") or j.app is String and ZoneCrew.APPS.values().any(func(l: Array) -> bool: return j.app in l) or _no("Fit._in_city: there is no closure %s" % _brief(j.app))
		"parking": return not j.has("edge") or _nth(j.get("side"), 2) and num(j.get("start")) and g.enforcement.rules.curbs.has(Vector2i(int(j.edge), int(j.side))) or _no("Fit._in_city: nobody parks along that curb")
		"sanitation": return not j.has("type") or TrashModels.SPEC.values().any(func(q: Dictionary) -> bool: return j.type is String and j.type == q.type) or _no("Fit._in_city: there is no garbage truck %s" % _brief(j.type))
	return true


## The whole numbers of a job that this file says nothing about, so that a new trade is not forgotten: for the tests.
## Those in FREE are only a seed or a count.
const FREE := ["seed", "way", "legs", "uid", "limit", "desk", "site", "target", "pay"]


static func unknown(j: Dictionary, trade: String, g: Game) -> Array:
	var out := []
	for d: Dictionary in [j, j.info]:
		for key: Variant in d:
			var k := str(key)
			if d[key] is int and k not in FREE and _how_many("%s.%s" % [trade, k], j, g) == null:
				out.append("%s.%s" % [trade, k])
	return out


const UNIT := [TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_STRING, TYPE_FLOAT, TYPE_INT, TYPE_BOOL, TYPE_BOOL, TYPE_FLOAT, TYPE_INT]
const CALL := {"n": 0, "kind": "", "title": "", "from": "", "at": Vector3.ZERO, "place": "", "building": false, "text": "", "state": "", "rang": 0.0, "since": 0.0, "answered": 0.0, "sent": false, "sent_at": 0.0,
	"type": "", "prio": 0, "urgent": 0, "more": "", "step": 0, "work": 0.0, "step_at": 0.0, "late": 0.0, "wrong": 0, "extra": 0, "short": 0, "idle": 0, "double": 0, "twin": 0, "asker": 0}


## What a second dispatcher is sent: every call and every unit. See DispatchBoard.pack.
static func board(d: Variant) -> bool:
	if not (d is Dictionary and d.get("number") is int and _all(d.get("units"), 200, _unit) and _all(d.get("calls"), 60, _call)):
		return false
	return plain(d, 40000)


static func _unit(u: Variant) -> bool:
	if not u is Array or u.size() != UNIT.size():
		return false
	for i in UNIT.size():
		if typeof(u[i]) != UNIT[i]:
			return false
	return Incidents.UNITS.has(u[1]) and u[5] in ["free", "told", "going", "there", "back"]


static func _call(c: Variant) -> bool:
	if not c is Dictionary:
		return false
	for k: String in CALL:
		if not c.has(k) or typeof(c[k]) != typeof(CALL[k]) and not (CALL[k] is float and c[k] is int):
			return false
	if not (Incidents.CALLS.has(c.kind) and (c.type in ["", "assist"] or Incidents.CALLS.has(c.type)) and (c.prio == 0 or Incidents.PRIORITY.has(c.prio)) and c.from in ["phone", "alarm", "radio"] and c.state in ["ringing", "open", "sent", "closed"]):
		return false
	if not (_needs(c.get("need")) and _all(c.get("steps"), 20, _needs) and _all(c.get("minutes"), 20, num) and c.steps.size() == c.minutes.size() and c.step >= 0 and c.step < c.steps.size()):
		return false
	var words := func(v: Variant) -> bool: return word(v, 1000)
	if not (_all(c.get("said"), 100, words) and _all(c.get("units"), 60, words) and _all(c.get("crews"), 200, words) and c.get("asked") is Dictionary and c.get("facts") is Dictionary and c.get("jobs") is Dictionary):
		return false
	return c.asked.keys().all(func(k: Variant) -> bool: return Incidents.ASKS.has(k) and words.call(c.asked[k])) and c.jobs.keys().all(func(k: Variant) -> bool: return Incidents.UNITS.has(k) and c.jobs[k] is Dictionary)


static func _needs(d: Variant) -> bool:
	return d is Dictionary and d.keys().all(func(k: Variant) -> bool: return Incidents.UNITS.has(k) and whole(d[k], 0, 20))


## And what everybody may see of it. See DispatchLink.summary.
static func summary(d: Variant) -> bool:
	return d is Dictionary and _all(d.get("calls"), 60, _line) and _all(d.get("log"), 60, _marked)


static func _line(c: Variant) -> bool:
	return c is Array and c.size() == 5 and c[0] is int and word(c[1]) and word(c[2]) and word(c[3]) and _all(c[4], 60, word)


static func _marked(r: Variant) -> bool:
	return r is Dictionary and r.get("n") is int and word(r.get("title")) and word(r.get("place")) and num(r.get("stars"), 0, 5) and word(r.get("why"), 1000)


# ---------------------------------------------------------------- a career

static func career(file: String, text: String) -> bool:
	var j := JSON.new()
	if text.length() >= Wire.SAVE or j.parse(text) != OK:
		return false
	var d: Variant = j.data
	if not d is Dictionary:
		return false
	# What was left on other maps is a career's worth each.
	var maps: Variant = d.get("maps", {})
	if not maps is Dictionary or maps.size() > 20 or not maps.values().all(func(q: Variant) -> bool: return q is Dictionary and q.get("shop", {}) is Dictionary and _amounts(q.get("stock", {})) and written(q)):
		return _no("Fit.career: what was left on other maps")
	d.erase("maps")
	if not written(d):
		return _no("Fit.career: it is too large or too deep, or not all of it is plain")
	if not file.ends_with("career.json"):
		return true
	for k: String in ["money", "done", "stars"]:
		if not num(d.get(k, 0), -1e9, 1e12):
			return false
	var s: Variant = d.get("shop", {})
	if not (s is Dictionary and num(s.get("now", 0)) and num(s.get("standing", 0)) and _amounts(d.get("stock", {})) and s.get("on_call", false) is bool and s.get("today", {}) is Dictionary and s.get("week", {}) is Dictionary and s.get("record", []) is Array):
		return false
	return _all(s.get("orders", []), 500, func(o: Variant) -> bool: return o is Dictionary and word(o.get("type")) and num(o.get("n")) and num(o.get("due")))


static func _amounts(d: Variant) -> bool:
	return d is Dictionary and d.values().all(num)


# ---------------------------------------------------------------- what stands in the street

const HOLE := RoadPatch.N * RoadPatch.N
const MAT := Lay.N * Lay.M


static func _name(v: Variant) -> bool:
	return v is String and v.length() < 300


## One node as Show lists it: [its number, what it hangs on, where, what it is].
static func node(q: Variant) -> bool:
	return q is Array and q.size() == 4 and q[0] is int and q[0] != 0 and q[1] is int and q[1] != q[0] and place(q[2]) and q[3] is Array and state(q[3])


static func state(st: Array) -> bool:
	if st.is_empty():
		return true
	if not st[0] is String:
		return false
	match st[0]:
		"mesh": return st.size() == 8 and _name(st[1]) and _name(st[2]) and _over(st[3]) and _paint(st[4]) and whole(st[5], 0, 3) and num(st[6], 0.0, 1e5) and num(st[7], 0.0, 1e5)
		"many":
			if not (st.size() == 10 and _name(st[1]) and _name(st[2]) and whole(st[3], 0, 1) and st[4] is bool and st[5] is bool and whole(st[6], 0, 5000) and whole(st[7], -1, st[6]) and st[8] is PackedFloat32Array and whole(st[9], 0, 3)):
				return false
			return st[8].size() <= 5000 * 20 and finite(st[8])
		"label": return st.size() == 3 and _values(st[1], Show.LABEL, LABEL) and whole(st[2], -1, 8)
		"omni", "spot": return st.size() == 2 and _values(st[1], Show.LIGHT, LAMP)
		"hose": return st.size() == 4 and st[1] is PackedVector3Array and st[1].size() <= 2000 and finite(st[1]) and st[2] is Color and num(st[3], 0.001, 1.0)
		"fx": return st.size() == 4 and st[1] is Array and st[1].size() == 2 and (st[1][0] in TrashFx.STREAMS or _no("TrashFx.STREAMS has no \"%s\"" % _brief(st[1][0]))) and spot(st[1][1]) and st[2] is bool and num(st[3])
		"own": return st.size() == 4 and st[1] is String and Show.OWN.has(st[1]) and st[2] is Dictionary and st[3] is Dictionary and _made(st[1], st[2], st[3])
	return _no("Fit.state knows no \"%s\", which Show._state sends" % _brief(st[0]))


static func _over(d: Variant) -> bool:
	return d is Dictionary and d.size() <= 64 and d.keys().all(func(i: Variant) -> bool: return whole(i, 0, 255) and _name(d[i]))


static func _paint(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	for p: Variant in d:
		if not (p in Show.PAINT or p in Show.LAIN) or not (spot(d[p]) if p == "crush_dir" else (d[p] is Vector4 and d[p].is_finite() if p is String and p.begins_with("flat_") else num(d[p]))):
			return _no("Fit._paint: \"%s\" is %s" % [_brief(p), _brief(d[p])])
	return true


## What each of these is like, and the most it may be where it is a number.
const LABEL := {"text": "", "font_size": [1, 400], "pixel_size": [0.0001, 1.0], "modulate": Color.WHITE, "outline_size": [0, 127], "outline_modulate": Color.WHITE, "billboard": [0, 2], "shaded": true, "double_sided": true, "alpha_cut": [0, 3], "no_depth_test": true,
	"horizontal_alignment": [0, 3], "vertical_alignment": [0, 3], "width": [0.0, 1e5], "autowrap_mode": [0, 3], "line_spacing": [-500.0, 500.0], "visibility_range_end": [0.0, 1e5]}
const LAMP := {"light_color": Color.WHITE, "light_energy": [0.0, 200.0], "omni_range": [0.0, 300.0], "omni_attenuation": [-10.0, 20.0], "spot_range": [0.0, 300.0], "spot_angle": [0.0, 180.0], "spot_attenuation": [-10.0, 20.0]}


static func _values(d: Variant, names: Array, rule: Dictionary) -> bool:
	if not d is Dictionary:
		return false
	for k: Variant in d:
		if not k in names:
			return false
		var r: Variant = rule[k]
		if not (num(d[k], r[0], r[1]) and (d[k] is int or r[0] is float) if r is Array else typeof(d[k]) == typeof(r) and plain(d[k])):
			return false
	return true


## A thing that draws itself: what it is made of, and how it stands, with every list as long as the thing is large.
static func _made(what: String, live: Dictionary, made: Dictionary) -> bool:
	for k: String in Show.OWN[what][0]:
		if not made.has(k):
			return _no("Show.OWN: a %s was sent without \"%s\"" % [what, k])
	for k: String in Show.OWN[what][1] + Show.OWN[what][2]:
		if not live.has(k):
			return _no("Show.OWN: a %s was sent without \"%s\"" % [what, k])
	why = "Fit._made: a %s is not as it says there" % what
	match what:
		"Human": return made.seed_ is int and word(made.role, 40) and live.umbrella is bool
		"Gush": return made.up is bool and num(live.power, 0.0, 10.0) and num(live.brown, 0.0, 10.0)
		"BreakUp": return made.half is Vector2 and made.half.is_finite() and made.half.x > 0.1 and made.half.y > 0.1 and made.half.length() < 6.0 and made.round_ is bool and made.stuff is String and BreakUp.SHADES.has(made.stuff) and live.from is Vector2 and live.from.is_finite() and num(live.broken, 0.0, 1.0)
		"RoadPatch": return _floats(made.deep, HOLE) and _floats(made.mask, HOLE) and _floats(live.dirt, HOLE) and _floats(live.tack, HOLE) and _floats(live.fill, HOLE) and _floats(live.tight, HOLE) and num(live.heat, -100.0, 2000.0)
		"RoadPanel":
			if not (made.size is Vector2 and made.size.is_finite() and made.size.length() < 60.0 and word(made.letter, 4) and whole(made.w, 1, 600) and whole(made.h, 1, 600) and live.laid is bool and num(live.wet)):
				return false
			var n: int = made.w * made.h
			return _floats(made.mask, n) and _floats(live.coat, n) and _floats(live.miss, n)
		"RoadSlot":
			if not (made.stages in [RoadSlot.LOOP, RoadSlot.CRACK] and num(made.wide, 0.0, 10.0) and _all(made.paths, 200, func(p: Variant) -> bool: return p is PackedVector3Array and p.size() < 5000 and finite(p))
					and _all(made.cells, 8000, func(c: Variant) -> bool: return c is Array and c.size() == 4 and spot(c[0]) and spot(c[1]) and c[2] is int and num(c[3], 0.0, 1000.0))):
				return false
			var n: int = made.cells.size()
			return live.stage is PackedInt32Array and live.stage.size() == n and _within(live.stage, 0, made.stages.size()) and _floats(live.part, n) and _floats(live.bead, n)
		"RoadStrip":
			return (made.pts is PackedVector3Array and made.pts.size() >= 2 and made.pts.size() <= 5000 and finite(made.pts) and _floats(made.cum, made.pts.size()) and num(made.length, 0.0, 5000.0) and _all(made.lines, 12, num) and num(made.wide, 0.0, 10.0)
				and made.colour is Color and num(made.dash) and num(made.gap) and num(made.phase) and word(made.wants, 40) and live.thick is PackedFloat32Array and live.thick.size() <= 40000 and finite(live.thick) and num(live.wet) and _strokes(live._strokes))
		"Lay":
			if not (made._pts is PackedVector3Array and made._pts.size() >= 2 and made._pts.size() <= 5000 and finite(made._pts) and _floats(made._cum, made._pts.size()) and num(made._s0) and num(live.cured) and num(live.air, -100.0, 300.0)):
				return false
			for k: String in ["milled", "dust", "tack", "laid", "dens", "torn", "heat"]:
				if not _floats(live[k], MAT):
					return false
			return true
	return _no("Fit._made has no rule for %s, which is in Show.OWN" % what)


static func _strokes(l: Variant) -> bool:
	if not l is Array or l.size() > 3000:
		return false
	var n := 0
	for st: Variant in l:
		if not st is Array:
			return false
		n += st.size()
		if n > 40000:
			return false
		for q: Variant in st:
			if not (q is Array and q.size() == 3 and q[0] is Vector3 and q[1] is Vector3 and q[0].is_finite() and q[1].is_finite() and num(q[2])):
				return false
	return true


# ---------------------------------------------------------------- shapes and paint

const POINTS := 400000               # in one surface
## Bytes a dot of a picture takes, for the kinds of picture that are made here.
const DOT := {Image.FORMAT_L8: 1, Image.FORMAT_LA8: 2, Image.FORMAT_R8: 1, Image.FORMAT_RG8: 2, Image.FORMAT_RGB8: 3, Image.FORMAT_RGBA8: 4, Image.FORMAT_RF: 4, Image.FORMAT_RGF: 8, Image.FORMAT_RGBF: 12, Image.FORMAT_RGBAF: 16, Image.FORMAT_RH: 2, Image.FORMAT_RGH: 4, Image.FORMAT_RGBH: 6, Image.FORMAT_RGBAH: 8}
## The most of a whole number, where a large one would take an age to work out.
const MOST := {"width": 1024, "height": 1024, "fractal_octaves": 10, "domain_warp_fractal_octaves": 10, "bake_resolution": 1000, "font_size": 200}


## What Show.pack gives of a shape or a material, or nothing.
static func shape(d: Variant) -> bool:
	if not d is Dictionary:
		return d == null
	if d.has("shader"):
		return d.size() == 2 and _name(d.shader) and _props(d.get("params"), 64)
	if d.has("surfaces"):
		return d.size() == 1 and _all(d.surfaces, 64, _surface)
	if d.has("image"):
		return d.size() == 1 and _image(d.image)
	return d.size() == 2 and _name(d.get("class")) and _props(d.get("props"), 400)


static func _props(d: Variant, most: int) -> bool:
	if not d is Dictionary or d.size() > most or not plain(d, 200000):
		return false
	for k: Variant in d:
		var v: Variant = d[k]
		if not k is String or v is Array and v.size() == 2 and v[0] is String and v[0] == "@k" and not _name(v[1]):
			return false
	return true


## Whether a value may be set on a thing of that class.
static func prop(c: String, k: String, v: Variant) -> bool:
	if v is int:
		if MOST.has(k):
			return v >= 0 and v <= MOST[k]
		return not ClassDB.is_parent_class(c, "PrimitiveMesh") or v >= -1 and v <= 256
	return true


static func _surface(s: Variant) -> bool:
	if not (s is Array and s.size() == 3 and whole(s[0], 0, 4) and s[1] is Array and s[1].size() == Mesh.ARRAY_MAX and _name(s[2])):
		return false
	var a: Array = s[1]
	if not a[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		return false
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	if n == 0 or n > POINTS or not finite(a[Mesh.ARRAY_VERTEX]):
		return false
	for q: Array in [[Mesh.ARRAY_NORMAL, TYPE_PACKED_VECTOR3_ARRAY, 1], [Mesh.ARRAY_TANGENT, TYPE_PACKED_FLOAT32_ARRAY, 4], [Mesh.ARRAY_COLOR, TYPE_PACKED_COLOR_ARRAY, 1], [Mesh.ARRAY_TEX_UV, TYPE_PACKED_VECTOR2_ARRAY, 1], [Mesh.ARRAY_TEX_UV2, TYPE_PACKED_VECTOR2_ARRAY, 1]]:
		var v: Variant = a[q[0]]
		if v != null and (typeof(v) != q[1] or v.size() != n * q[2]):
			return false
	# The face of a sign has one color more at each point, in four bytes (see SignBoard). Nothing else has values of its own, or bones.
	var ink: Variant = a[Mesh.ARRAY_CUSTOM0]
	if ink != null and not (ink is PackedByteArray and ink.size() == n * 4):
		return _no("Fit._surface: values at the points that are not four bytes for each")
	for i in range(Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_INDEX):
		if a[i] != null:
			return _no("Fit._surface: a shape with list %d of Mesh.ArrayType, which nothing else has" % i)
	var idx: Variant = a[Mesh.ARRAY_INDEX]
	return idx == null or idx is PackedInt32Array and not idx.is_empty() and idx.size() <= POINTS * 6 and (s[0] != Mesh.PRIMITIVE_TRIANGLES or idx.size() % 3 == 0) and _within(idx, 0, n - 1)


static func _image(q: Variant) -> bool:
	if not (q is Array and q.size() == 5 and whole(q[0], 1, Show.BIGGEST) and whole(q[1], 1, Show.BIGGEST) and q[2] is bool and q[3] is int and DOT.has(q[3]) and q[4] is PackedByteArray):
		return _no("Fit._image: a picture too large, or of a kind that Fit.DOT does not have")
	var w: int = q[0]
	var h: int = q[1]
	var sum := w * h
	while q[2] and (w > 1 or h > 1):
		w = maxi(1, w >> 1)
		h = maxi(1, h >> 1)
		sum += w * h
	return q[4].size() == sum * int(DOT[q[3]])


# ---------------------------------------------------------------- the tables of what has changed

## For Ledger: whether a key and a value belong in a table whose keys are places in a list of so many.
static func at_most(n: Callable, value: Callable) -> Callable:
	return func(k: Variant, v: Variant) -> bool: return k is int and k >= 0 and k < n.call() and (v == null or value.call(v))


static func share_of(v: Variant) -> bool:
	return num(v, 0.0, 1.0)


static func yes(v: Variant) -> bool:
	return v is bool


## What a table takes that says nothing of its own: a short key, and a value of a modest size.
static func fact(k: Variant, v: Variant) -> bool:
	return _key(k) and plain(v, 5000)
