class_name RadioNet
extends RefCounted
## The city's trunked radio system, with no scene and no sound: sites that all send the same thing at
## once, one control channel and five for voice, lent by a computer to whichever group wants to talk.
##
## Give it a map with `setup`, put radios on it with `enroll`, tell it where they are with `move`, and call
## `tick` each frame. `strength` says how a place hears and is heard; `key_up` asks for a channel.

signal call_started(call: Dictionary)
signal call_ended(call: Dictionary)
## A channel has come free for somebody who was told to wait: it is held a few seconds for them.
signal call_back(radio: int, group: int)
signal mode_changed(mode: String)
signal alarm(site: String, key: String, on: bool)
signal emergency(radio: int, group: int, on: bool)

const SYSTEM := "3A7"
const NAC := "293"
const FREQ := [851.0125, 851.5125, 852.0125, 852.5125, 853.0125, 853.5125]
const SPLIT := 45.0
const TALK := 34.8                  # a handheld's 3 W in dBm
const NEEDS_OUT := -106.0           # for clear speech at the radio
const NEEDS_BACK := -108.0          # and at the site
const MUTE := -116.0
const BODY := 10.0                  # lost to the person, with the radio on the hip
const HANG := 2.0                   # a channel stays with its group this long after the last word
const TIME_OUT := 60.0
const HOLD := 4.0
const LIGHT := 299.792458           # metres in a millionth of a second
const INDOORS := {"": 0.0, "car": 8.0, "house": 8.0, "office": 12.0, "shop": 12.0, "mill": 12.0, "core": 22.0, "basement": 22.0}

## Groups: number -> [name, priority, who uses it]. A lower priority goes first; an emergency is 1.
const GROUPS := {
	1001: ["DISPATCH", 2, "police"], 1011: ["TAC 1", 3, "police"], 1012: ["TAC 2", 3, "police"], 1013: ["TAC 3", 3, "police"],
	2001: ["FIRE", 2, "fire"], 2011: ["FIREGROUND", 2, "fire"], 3001: ["EMS", 2, "fire"],
	4001: ["PUBLIC WORKS", 6, "works"], 5001: ["TRANSIT", 7, "transit"], 6001: ["EVENTS", 8, "all"], 9001: ["RADIO SHOP", 5, "shop"],
}
## The plain repeaters: one channel each and no computer. `at` is where one stands, if the map has a site of that name.
const REPEATERS := {
	"works": {"name": "City Works", "out": 453.2125, "code": "100.0", "at": "southwest"},
	"parks": {"name": "Parks", "out": 453.4625, "code": "123.0", "at": "northwest"},
	"water": {"name": "Water", "out": 453.7125, "code": "D023", "at": "southeast"},
	"school": {"name": "School Buses", "out": 453.9625, "code": "156.7", "at": "northeast"},
}
const SERVES := {"works": "the works crews", "parks": "the parks", "water": "the water department", "school": "the schools"}
const TONES := ["67.0", "77.0", "88.5", "100.0", "103.5", "110.9", "123.0", "136.5", "146.2", "156.7", "173.8", "192.8", "203.5"]
const CODES := ["D023", "D025", "D026", "D031", "D032", "D043", "D047", "D051", "D054", "D065", "D071", "D072", "D073", "D074", "D114", "D115"]

var sites: Array[RadioSite] = []
var repeaters := {}
var radios := {}                    # number -> its record
var calls: Array[Dictionary] = []   # those on the air
var queue: Array[Dictionary] = []   # those waiting
var control := 1                    # which channel is the control channel
var core := true                    # the main controller at the prime site
var hour := 12.0
var mode := "wide"                  # wide, site or failsoft: the worst any site is in
var clock := 0.0
var log_: Array[Dictionary] = []    # the last calls, newest last
var _next := 1
var _alarms := {}
var _step := 50.0
var _n := 0
var _half := 5000.0
var _high := PackedByteArray()
var _cover := ""
var _slow := 0.0


## What a talkgroup is called on a radio's screen. The radio shop's own has the name of the company.
static func group_name(g: int) -> String:
	return GROUPS[g][0] if g != 9001 else Maps.short("radio", GROUPS[g][0])


# ---------------------------------------------------------------- the map

## Reads what tools/world/radio_map.mjs wrote for a map. False, and flat ground, when it is not there.
func setup(dir: String) -> bool:
	var path := dir.path_join("radio.json")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var ok := d is Dictionary
	if not ok:
		d = {"step": 50.0, "n": 0, "half": 5000.0, "cover": "", "heights": "", "sites": [
			{"id": "central", "name": "Central", "kind": "roof", "p": [700, 94, -100], "ground": 62.0, "height": 8.0}, {"id": "northwest", "name": "Northwest", "kind": "lattice", "p": [-2150, 76, -4000], "ground": 76.0, "height": 45.0},
			{"id": "northeast", "name": "Northeast", "kind": "monopole", "p": [3000, 54, -3000], "ground": 54.0, "height": 45.0}, {"id": "southwest", "name": "Southwest", "kind": "lattice", "p": [-1750, 94, 3400], "ground": 94.0, "height": 45.0},
			{"id": "southeast", "name": "Southeast", "kind": "lattice", "p": [3400, 93, 2450], "ground": 93.0, "height": 45.0}]}
	_step = d.step
	_n = int(d.n)
	_half = d.half
	_cover = d.cover
	_high = Marshalls.base64_to_raw(d.heights) if d.heights != "" else PackedByteArray()
	sites.clear()
	# The prime site and the last one hang on the city's fiber. The others have a dish that looks at the prime one.
	var main: String = d.sites[_prime(d.sites.map(func(s: Dictionary) -> String: return s.kind))].id
	for s: Dictionary in d.sites:
		sites.append(RadioSite.make(s, sites.size() + 1, s.id != main and s.id != d.sites[-1].id))
	var free: Array = d.sites.map(func(s: Dictionary) -> String: return s.id).filter(func(k: String) -> bool: return k != main)
	var at := {}
	for own: bool in [true, false]:
		for k: String in REPEATERS:
			if not at.has(k) and not free.is_empty() and (not own or REPEATERS[k].at in free):
				at[k] = REPEATERS[k].at if own else free[0]
				free.erase(at[k])
	repeaters.clear()
	for k: String in REPEATERS:
		if not at.has(k):
			continue
		var r: Dictionary = REPEATERS[k].duplicate()
		r.at = at[k]
		r.merge({"id": k, "power": 50.0, "on": true, "listens": r.code, "rods": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "nuts": [true, true, true, true, true, true], "amp": 1.0})
		repeaters[k] = r
	return ok


## The site the others hang on: the first on a roof, or the first there is.
static func _prime(kinds: Array) -> int:
	return maxi(0, kinds.find("roof"))


func prime() -> RadioSite:
	return sites[_prime(sites.map(func(s: RadioSite) -> String: return s.kind))]


## A number in words, up to twelve.
static func count(n: int) -> String:
	return ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"][n] if n <= 12 else str(n)


func site(id: String) -> RadioSite:
	for s in sites:
		if s.id == id:
			return s
	return null


func height_at(x: float, z: float) -> float:
	if _n == 0:
		return 60.0
	var u := clampf((x + _half) / _step, 0.0, _n - 1.001)
	var v := clampf((z + _half) / _step, 0.0, _n - 1.001)
	var i := int(u)
	var j := int(v)
	var fu := u - i
	var fv := v - j
	var k := (j * _n + i) * 2
	var a := _high.decode_u16(k)
	var b := _high.decode_u16(k + 2)
	var c := _high.decode_u16(k + _n * 2)
	var e := _high.decode_u16(k + _n * 2 + 2)
	return ((a * (1.0 - fu) + b * fu) * (1.0 - fv) + (c * (1.0 - fu) + e * fu) * fv) * 0.1


## The kind of country at a place: D downtown, U urban, M mill, I industry, O offices, T shops, S suburb, R rural.
func cover_at(x: float, z: float) -> String:
	if _n == 0:
		return "U"
	var i := clampi(roundi((x + _half) / _step), 0, _n - 1)
	var j := clampi(roundi((z + _half) / _step), 0, _n - 1)
	return _cover[j * _n + i]


# ---------------------------------------------------------------- how far it reaches

## What is lost on the way between a site and somebody at `pos`, in dB: distance, buildings about, hills.
func path_loss(s: RadioSite, pos: Vector3) -> float:
	var f := 853.0
	var dx := pos.x - s.pos.x
	var dz := pos.z - s.pos.z
	var far := sqrt(dx * dx + dz * dz)
	var d := maxf(0.02, far / 1000.0)
	var here := height_at(pos.x, pos.z)
	var top := s.pos.y + s.tower
	# Somebody up a building or a hill sees farther.
	var hm := clampf(pos.y - here, 0.0, 60.0) + 1.5
	var hb := clampf(top - here, 15.0, 200.0)
	var lf := log(f) / log(10.0)
	var ld := log(d) / log(10.0)
	var lh := log(hb) / log(10.0)
	var a := (1.1 * lf - 0.7) * minf(hm, 10.0) - (1.56 * lf - 0.8)
	var l := 69.55 + 26.16 * lf - 13.82 * lh - a + (44.9 - 6.55 * lh) * ld
	var c := cover_at(pos.x, pos.z)
	if c in "SOT":
		l -= 2.0 * pow(log(f / 28.0) / log(10.0), 2.0) + 5.4
	elif c == "R":
		l -= (2.0 * pow(log(f / 28.0) / log(10.0), 2.0) + 5.4 + 4.78 * lf * lf - 18.33 * lf + 40.94) / 2.0
	l = maxf(l, 32.45 + 20.0 * lf + 20.0 * ld)
	return l + _hill(s.pos.x, s.pos.z, top, pos.x, pos.z, here + hm, far)


## The worst hill between two points, as an edge the signal has to bend over.
func _hill(x0: float, z0: float, y0: float, x1: float, z1: float, y1: float, far: float) -> float:
	var n := int(far / 100.0)
	var worst := -10.0
	var k2 := 2.0 / (299.792458 / 853.0)
	for i in range(1, n):
		var t := float(i) / n
		var d1 := far * t
		var d2 := far - d1
		var h := height_at(lerpf(x0, x1, t), lerpf(z0, z1, t)) + d1 * d2 / 17.0e6 - lerpf(y0, y1, t)
		var v := h * sqrt(k2 * (1.0 / d1 + 1.0 / d2))
		if v > worst:
			worst = v
	return 0.0 if worst <= -0.78 else 6.9 + 20.0 * log(sqrt((worst - 0.1) * (worst - 0.1) + 1.0) + worst - 0.1) / log(10.0)


## How a place hears the system and is heard by it. `indoors` is a key of INDOORS, or just true for an office.
## `body` is what the person takes away: BODY on the hip, 0 for a radio on a dashboard with an antenna outside.
## Gives {site, out, back, back_site, s, bits, sound, spread, table}: `out` and `back` in dBm, `s` 0..1 for
## the bars and the hiss, `bits` the share of bits that arrive wrong, `sound` one of clean, chirp, broken,
## bursts or none, and `table` the voter's row: what each site makes of them.
func strength(pos: Vector3, indoors: Variant = "", body := BODY, channel := 0, watts := 3.0) -> Dictionary:
	var ch := control if channel == 0 else channel
	var walls: float = (12.0 if indoors else 0.0) if indoors is bool else float(INDOORS.get(indoors, 12.0))
	var power := TALK + 10.0 * log(watts / 3.0) / log(10.0)
	var table := {}
	var best: RadioSite = null
	var out := -200.0
	var second := -200.0
	var other: RadioSite = null
	var back := -200.0
	var back_site := ""
	for s in sites:
		var l := path_loss(s, pos) + walls + body
		var on := on_air(s)
		var o := s.eirp(ch) - l if on else -200.0
		var b := power - l + 9.2 - s.deafness(hour) if on else -200.0
		table[s.id] = b
		if b > back:
			back = b
			back_site = s.id
		if o > out:
			second = out
			other = best
			out = o
			best = s
		elif o > second:
			second = o
			other = s
	var spread := 0.0
	if other and out - second < 6.0 and wide(best) and wide(other):
		var t1 := Vector2(pos.x - best.pos.x, pos.z - best.pos.z).length() / LIGHT + best.delay()
		var t2 := Vector2(pos.x - other.pos.x, pos.z - other.pos.z).length() / LIGHT + other.delay()
		spread = absf(t1 - t2)
	var bits := errors(out)
	if spread > 50.0:
		bits = maxf(bits, 0.12)
	return {"site": best.id if best and out > MUTE else "", "out": out, "back": back, "back_site": back_site, "s": level(out), "bits": bits, "sound": sound(bits), "spread": spread, "table": table}


## 0..1 from dBm.
static func level(dbm: float) -> float:
	return clampf((dbm + 118.0) / 40.0, 0.0, 1.0)


## The share of bits that arrive wrong at a level.
static func errors(dbm: float) -> float:
	const AT := [[-90.0, 0.0], [-100.0, 0.01], [-106.0, 0.026], [-112.0, 0.05], [-116.0, 0.10], [-122.0, 0.30]]
	if dbm >= -90.0:
		return 0.0
	for i in range(1, AT.size()):
		if dbm >= float(AT[i][0]):
			return lerpf(AT[i][1], AT[i - 1][1], (dbm - AT[i][0]) / (AT[i - 1][0] - AT[i][0]))
	return 0.5


static func sound(bits: float) -> String:
	return "clean" if bits <= 0.01 else "chirp" if bits <= 0.026 else "broken" if bits <= 0.05 else "bursts" if bits <= 0.125 else "none"


## The share of the map, 0..1, that can hear and be heard: {out, back}. For the coverage page and the tests.
func coverage(indoors: Variant = "", step := 400.0) -> Dictionary:
	var hear := 0
	var talk := 0
	var n := 0
	var x := -_half + step / 2.0
	while x < _half:
		var z := -_half + step / 2.0
		while z < _half:
			var s := strength(Vector3(x, 0.0, z), indoors)
			n += 1
			hear += 1 if s.out >= NEEDS_OUT else 0
			talk += 1 if s.back >= NEEDS_BACK else 0
			z += step
		x += step
	return {"out": float(hear) / n, "back": float(talk) / n}


# ---------------------------------------------------------------- what state it is in

## Whether a site sends at all. One that has lost its link but not its own computer trunks alone.
func on_air(s: RadioSite) -> bool:
	return s.powered() and s.station_watts(control) + s.station_watts(2) + s.station_watts(3) > 0.0


func wide(s: RadioSite) -> bool:
	return core and s.linked() and s.rec.control.on


func mode_of(s: RadioSite) -> String:
	if not on_air(s):
		return "off"
	if not s.rec.control.on or s.station_watts(control) <= 0.0:
		return "failsoft"
	return "wide" if wide(s) else "site"


## The sites that carry a call made through one of them.
func _reach(s: RadioSite) -> Array[String]:
	var out: Array[String] = [s.id]
	if mode_of(s) == "wide":
		for o in sites:
			if o != s and mode_of(o) == "wide":
				out.append(o.id)
	return out


## The channel each group drops to in failsoft: several share one.
static func failsoft_channel(group: int) -> int:
	return GROUPS.keys().find(group) % 6 + 1


## Moves the control channel, as is done before working on the one it is on.
func move_control(to: int) -> bool:
	if to < 1 or to > RadioSite.CHANNELS or to == control or calls.any(func(c: Dictionary) -> bool: return c.channel == to):
		return false
	for s in sites:
		if s.locked.has(to):
			return false
	control = to
	return true


## Takes a channel out of use at a site to work on it. The control channel cannot be taken.
func lock_out(at: String, channel: int, out := true) -> bool:
	var s := site(at)
	if out and channel == control:
		return false
	if out:
		s.locked[channel] = true
		for c: Dictionary in calls.duplicate():
			if c.channel == channel and at in c.sites:
				_end(c, "locked out")
	else:
		s.locked.erase(channel)
	return true


# ---------------------------------------------------------------- radios

## Puts a radio on the system. `use` is police, fire, works, transit, shop or all.
func enroll(number: int, alias: String, use: String, group := 0) -> Dictionary:
	var plug := template(use, number, alias)
	var r := {
		"id": number, "alias": alias, "use": use, "plug": plug, "pos": Vector3.ZERO, "indoors": "", "body": BODY, "watts": 3.0, "group": group if group else int(plug.groups[0].id),
		"serial": "TB%05d" % (number % 100000), "stuck": false, "dead": false, "allowed": true, "freq_err": 60.0, "heard": 0.0, "known": true,
	}
	radios[number] = r
	return r


## A radio built into a vehicle: 35 W, its antenna on the roof, a cable and a fuse in the trunk.
func fit_in(number: int) -> void:
	var r: Dictionary = radios[number]
	r.car = {"coax": 0.8, "whip": 0.0, "fuse": true}
	r.watts = 35.0
	r.body = 0.0


func move(number: int, pos: Vector3, indoors: Variant = "", body := BODY) -> void:
	var r: Dictionary = radios[number]
	r.pos = pos
	r.indoors = indoors
	r.body = body


## The settings a radio of this kind ought to have.
static func template(use: String, number: int, alias: String) -> Dictionary:
	var list: Array = []
	for g: int in GROUPS:
		var who: String = GROUPS[g][2]
		if use == "shop" or who == use or who == "all" or (use == "fire" and g == 1001) or (use == "police" and g == 2001):
			list.append({"id": g, "name": group_name(g), "scan": int(GROUPS[g][1]) <= 3 or who == use})
	var plain: Array = []
	for k: String in REPEATERS:
		if use == "shop" or k == use or use == "works":
			plain.append({"name": REPEATERS[k].name, "receive": REPEATERS[k].out, "send": float(REPEATERS[k].out) + 5.0, "code": REPEATERS[k].code, "width": 12.5, "power": 4.0, "time_out": 60})
	return {
		"alias": alias, "id": number, "system": SYSTEM, "nac": NAC, "controls": [FREQ[0], FREQ[1], FREQ[2], FREQ[3]], "groups": list, "plain": plain,
		"keys": {"1": "ALPHA"} if use in ["police", "shop"] else {}, "emergency": use in ["police", "fire", "shop"], "light": "side 1", "scan": "side 2", "time_out": 60,
	}


## Where a radio's settings differ from what they ought to be: [{page, field, has, wants}].
func differences(number: int) -> Array[Dictionary]:
	var r: Dictionary = radios[number]
	return compare(r.plug, template(r.use, number, r.alias))


static func compare(has: Dictionary, wants: Dictionary) -> Array[Dictionary]:
	const PAGE := {"alias": "Radio", "id": "Radio", "time_out": "Radio", "system": "System", "nac": "System", "controls": "System", "groups": "Talkgroups", "plain": "Conventional", "keys": "Keys", "emergency": "Buttons", "light": "Buttons", "scan": "Buttons"}
	var out: Array[Dictionary] = []
	for k: String in wants:
		if wants[k] is Array and not (wants[k] as Array).is_empty() and wants[k][0] is Dictionary:
			for i in maxi(has[k].size(), wants[k].size()):
				var a: Dictionary = has[k][i] if i < has[k].size() else {}
				var b: Dictionary = wants[k][i] if i < wants[k].size() else {}
				for f: String in (b if not b.is_empty() else a):
					if a.get(f) != b.get(f):
						out.append({"page": PAGE[k], "field": "%s.%d.%s" % [k, i, f], "has": a.get(f), "wants": b.get(f)})
		elif has[k] != wants[k]:
			out.append({"page": PAGE[k], "field": k, "has": has[k], "wants": wants[k]})
	return out


## What is lost between a radio and the open air: to the person, or in a vehicle to its cable and antenna.
static func _worn(r: Dictionary) -> float:
	return float(r.body) + (float(r.car.coax) + float(r.car.whip) if r.has("car") else 0.0)


## What a radio shows: {mode, site, s, bits, text}. `text` is for the line under the group's name.
func shows(number: int) -> Dictionary:
	var r: Dictionary = radios[number]
	if r.dead or r.has("car") and not r.car.fuse:
		return {"mode": "dead", "site": "", "s": 0.0, "bits": 1.0, "text": ""}
	var s := strength(r.pos, r.indoors, _worn(r), 0, r.watts)
	if r.plug.system != SYSTEM or not (r.plug.controls as Array).has(FREQ[control - 1]):
		return {"mode": "none", "site": "", "s": 0.0, "bits": 1.0, "text": "NO SYSTEM"}
	if s.site == "":
		return {"mode": "none", "site": "", "s": 0.0, "bits": 1.0, "text": "OUT OF RANGE"}
	var m := mode_of(site(s.site))
	return {"mode": m, "site": s.site, "s": s.s, "bits": s.bits, "text": {"wide": "", "site": "SITE TRUNKING", "failsoft": "FAILSOFT"}.get(m, "")}


# ---------------------------------------------------------------- calls

## Somebody presses the talk key. Gives {result, call, channel, reason, wait}: `result` is granted, busy,
## denied or out_of_range. When it is busy they are in the queue, and `call_back` tells them their turn.
func key_up(number: int, group: int = 0, pos: Variant = null, urgent := false) -> Dictionary:
	if not radios.has(number):
		return _no("denied", "unknown radio")
	var r: Dictionary = radios[number]
	if pos is Vector3:
		r.pos = pos
	if group == 0:
		group = r.group
	if r.dead or r.has("car") and not r.car.fuse:
		return _no("denied", "dead radio")
	if not r.allowed or not r.known:
		return _no("denied", "radio not allowed")
	var plug: Dictionary = r.plug
	if plug.system != SYSTEM or plug.nac != NAC or not (plug.controls as Array).has(FREQ[control - 1]):
		return _no("out_of_range", "no system")
	if not GROUPS.has(group) or not (plug.groups as Array).any(func(g: Dictionary) -> bool: return int(g.id) == group):
		return _no("denied", "group not allowed")
	if urgent and not plug.emergency:
		urgent = false
	var st := strength(r.pos, r.indoors, _worn(r), 0, r.watts)
	if st.site == "" or st.back <= MUTE:
		return _no("out_of_range", "too weak")
	var by := site(st.site)
	for c in calls:
		if c.radio == number and c.talking:
			return _no("denied", "already talking", c)
	var m := mode_of(by)
	if m == "failsoft":
		return _grant(r, group, failsoft_channel(group), [by.id], urgent, "failsoft")
	var span := _reach(by)
	# A group that holds a channel keeps it from one word to the next.
	for c in calls:
		if c.group == group and _meets(c.sites, span):
			if c.talking and not urgent:
				return _no("busy", "somebody is talking", c)
			if c.held == 0 or c.held == number or urgent:
				_free_place(number)
				return _take(c, r, urgent)
			return _no("busy", "held")
	var ch := _open_channel(span)
	if ch == 0 and urgent:
		ch = _clear_one(span)
	if ch == 0:
		if not queue.any(func(q: Dictionary) -> bool: return q.radio == number and q.group == group):
			queue.append({"radio": number, "group": group, "priority": 1 if urgent else int(GROUPS[group][1]), "at": clock})
			queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at if a.priority == b.priority else a.priority < b.priority)
		var no := _no("busy", "every channel is in use")
		no.wait = queue.find(queue.filter(func(q: Dictionary) -> bool: return q.radio == number)[0]) + 1
		return no
	return _grant(r, group, ch, span, urgent, m)


func key_down(number: int) -> void:
	for c: Dictionary in calls.duplicate():
		if c.radio == number and c.talking and not (radios[number].stuck and c.get("jammed", false)):
			c.talking = false
			c.hang = 0.0 if c.mode == "failsoft" else HANG
			call_ended.emit(c)
			if c.mode == "failsoft":
				calls.erase(c)


## Whether a radio hears a call, and how: {} if it does not, else {s, bits, sound, mixed}.
func hears(number: int, c: Dictionary) -> Dictionary:
	var r: Dictionary = radios[number]
	if r.dead or number == c.radio or r.plug.system != SYSTEM:
		return {}
	var mine: Array = r.plug.groups
	var listening := int(r.group) == int(c.group) or mine.any(func(g: Dictionary) -> bool: return int(g.id) == int(c.group) and g.scan)
	if c.mode == "failsoft":
		listening = failsoft_channel(r.group) == c.channel
	if not listening:
		return {}
	var st := strength(r.pos, r.indoors, _worn(r), c.channel, r.watts)
	if st.site == "" or not st.site in c.sites:
		return {}
	# Bad going in is bad coming out.
	var bits: float = maxf(st.bits, c.bits)
	var mixed: bool = c.mode == "failsoft" and calls.any(func(o: Dictionary) -> bool: return o != c and o.talking and o.channel == c.channel and _meets(o.sites, c.sites))
	return {"s": st.s, "bits": 0.2 if mixed else bits, "sound": sound(0.2 if mixed else bits), "mixed": mixed}


## The voter's row for a talker: what each linked site makes of them, and which it picks.
func voter(number: int) -> Dictionary:
	var r: Dictionary = radios[number]
	var t: Dictionary = strength(r.pos, r.indoors, _worn(r), 0, r.watts).table
	var best := ""
	for k: String in t.keys():
		if not wide(site(k)):
			t.erase(k)
		elif best == "" or t[k] > t[best]:
			best = k
	return {"table": t, "picked": best}


func _no(result: String, reason: String, c := {}) -> Dictionary:
	return {"result": result, "reason": reason, "call": c, "channel": 0, "wait": 0}


static func _meets(a: Array, b: Array) -> bool:
	return a.any(func(k: String) -> bool: return k in b)


func _open_channel(span: Array) -> int:
	for c in range(1, RadioSite.CHANNELS + 1):
		if c == control or calls.any(func(o: Dictionary) -> bool: return o.channel == c and _meets(o.sites, span)):
			continue
		# One site without the channel is a hole in the cover; all without it is no channel.
		if span.any(func(k: String) -> bool: return site(k).station_watts(c) > 0.0):
			return c
	return 0


## An emergency takes the least important channel from whoever has it.
func _clear_one(span: Array) -> int:
	var worst := {}
	for c in calls:
		if _meets(c.sites, span) and c.priority > 1 and (worst.is_empty() or c.priority > worst.priority):
			worst = c
	if worst.is_empty():
		return 0
	_end(worst, "taken for an emergency")
	return worst.channel


func _grant(r: Dictionary, group: int, ch: int, span: Array, urgent: bool, m: String) -> Dictionary:
	var c := {"id": _next, "group": group, "name": group_name(group), "channel": ch, "sites": span, "mode": m, "started": clock, "hang": 0.0, "held": 0, "talking": false}
	_next += 1
	calls.append(c)
	_free_place(r.id)
	return _take(c, r, urgent)


func _take(c: Dictionary, r: Dictionary, urgent: bool) -> Dictionary:
	c.radio = r.id
	c.alias = r.alias
	c.pos = r.pos
	c.talking = true
	c.held = 0
	c.for_ = 0.0
	c.urgent = urgent
	c.priority = 1 if urgent else int(GROUPS[c.group][1])
	c.jammed = r.stuck
	# In wide area the voter takes the best site; the talker's own path decides how it sounds.
	var st := strength(r.pos, r.indoors, _worn(r), c.channel, r.watts)
	c.back = st.back
	c.bits = errors(float(st.back) + 2.0)
	c.voted = st.back_site
	log_.append({"at": clock, "radio": r.id, "alias": r.alias, "group": c.group, "channel": c.channel, "site": c.voted, "back": c.back})
	if log_.size() > 200:
		log_.pop_front()
	call_started.emit(c)
	if urgent:
		emergency.emit(r.id, c.group, true)
	return {"result": "granted", "reason": "", "call": c, "channel": c.channel, "wait": 0}


func _free_place(number: int) -> void:
	queue = queue.filter(func(q: Dictionary) -> bool: return q.radio != number)


func _end(c: Dictionary, why: String) -> void:
	var was: bool = c.talking
	c.talking = false
	c.why = why
	calls.erase(c)
	if was:
		call_ended.emit(c)


# ---------------------------------------------------------------- time

func tick(delta: float, time_of_day := -1.0) -> void:
	clock += delta
	if time_of_day >= 0.0:
		hour = time_of_day
	for c: Dictionary in calls.duplicate():
		if c.talking:
			c.for_ = float(c.for_) + delta
			if float(c.for_) > TIME_OUT and not c.jammed:
				_end(c, "time out")
			elif c.sites.all(func(k: String) -> bool: return not on_air(site(k))):
				_end(c, "off the air")
		else:
			c.hang = float(c.hang) - delta
			if c.hang <= 0.0:
				_end(c, "over")
	for q: Dictionary in queue.duplicate():
		var r: Dictionary = radios[q.radio]
		var st := strength(r.pos, r.indoors, _worn(r), 0, r.watts)
		if st.site == "":
			continue
		var span := _reach(site(st.site))
		var ch := _open_channel(span)
		if ch:
			queue.erase(q)
			calls.append({"id": _next, "group": q.group, "name": group_name(q.group), "channel": ch, "sites": span, "mode": mode_of(site(st.site)), "started": clock, "hang": HOLD, "held": q.radio, "talking": false, "radio": 0, "priority": q.priority, "bits": 0.0, "jammed": false})
			_next += 1
			call_back.emit(q.radio, q.group)
	_slow += delta
	if _slow >= 1.0:
		_health(_slow)
		_slow = 0.0


## Power, heat and clocks run on, and the alarm list is brought up to date. Also called straight after a repair.
func _health(dt: float) -> void:
	for s in sites:
		s.tick(dt)
	refresh()


func refresh() -> void:
	var worst := "wide"
	for s in sites:
		var now := s.alarms()
		var was: Array = _alarms.get(s.id, [])
		for k in now:
			if not k in was:
				alarm.emit(s.id, k, true)
		for k: String in was:
			if not k in now:
				alarm.emit(s.id, k, false)
		_alarms[s.id] = now
		var m := mode_of(s)
		if m == "failsoft" or (m == "site" and worst == "wide"):
			worst = m
	if worst != mode:
		mode = worst
		mode_changed.emit(mode)


## Every alarm standing now: [{site, key, text, level}], the worst first.
func alarms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in sites:
		for k in s.alarms():
			out.append({"site": s.id, "title": s.title, "key": k, "text": RadioSite.POINTS[k][0], "level": RadioSite.POINTS[k][1]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.level > b.level)
	return out


# ---------------------------------------------------------------- the plain repeaters

## How far from 80 dB the duplexer's notches have slid, and how deaf that makes the repeater while it sends.
func desense(id: String) -> float:
	var off := 0.0
	for v: float in repeaters[id].rods:
		off += absf(v)
	return maxf(0.0, off * 14.0 - 0.4)


## Whether somebody with these settings opens a repeater, and how it hears them:
## {result: open, silent or out_of_range, back, reason}.
func open_repeater(id: String, channel: Dictionary, pos: Vector3, indoors: Variant = "") -> Dictionary:
	var q: Dictionary = repeaters[id]
	var s := site(q.at)
	if not q.on or not s.powered() or float(q.amp) < 0.5:
		return {"result": "out_of_range", "back": -200.0, "reason": "repeater off"}
	var walls: float = (12.0 if indoors else 0.0) if indoors is bool else float(INDOORS.get(indoors, 12.0))
	# The lower band carries a little farther.
	var back := TALK + 1.2 - path_loss(s, pos) + 6.0 - walls - BODY + 9.2 - desense(id)
	if not is_equal_approx(float(channel.send), float(q.out) + 5.0):
		return {"result": "silent", "back": back, "reason": "wrong frequency"}
	if back < MUTE:
		return {"result": "out_of_range", "back": back, "reason": "too weak"}
	if channel.code != q.listens:
		return {"result": "silent", "back": back, "reason": "wrong tone"}
	return {"result": "open", "back": back, "reason": ""}
