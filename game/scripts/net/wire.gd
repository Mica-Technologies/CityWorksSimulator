class_name Wire
extends RefCounted
## Looks over what comes in from another computer before anything is done with it: the right shape, the right
## kinds of value, no more of them than there can be, and no number that is not one. A message that is not as
## it should be is dropped. Kinds of message not listed here are let through: whoever reads those looks for himself.
## What is packed into a message is looked through once it is open: see Fit.

const FAR := 100000.0                # metres: nothing in a city is farther out
const WALKERS := 300
const WRECKS := 40
const PACKET := 4000                 # bytes in one part of the traffic
const CAR := 40                      # bytes a car takes in it
const SAVE := 8 << 20                # characters in a career
const PACKED := 8 << 20              # bytes of a packed state


static func sane(kind: String, d: Variant) -> bool:
	match kind:
		"hello": return d is Dictionary and _keys(d, {"version": TYPE_STRING, "map": TYPE_STRING, "name": TYPE_STRING})
		"no", "chat": return d is String and d.length() < 2000
		"loading": return d is bool
		"trade": return d is String and d.length() < 40 or _list(d, 2, 3) and d[0] is String and d[0].length() < 40 and d[1] is bool
		"welcome": return d is Dictionary and _keys(d, {"who": TYPE_DICTIONARY, "saves": TYPE_DICTIONARY, "sites": TYPE_PACKED_BYTE_ARRAY}) and (not d.has("places") or packed(d.places)) and sane("who", d.who) and sane("clock", d.get("clock"))
		"who": return d is Dictionary and d.size() <= 64 and d.keys().all(func(id: Variant) -> bool: return id is int and d[id] is Dictionary and _keys(d[id], {"name": TYPE_STRING, "trade": TYPE_STRING}))
		"pose": return _pose(d)
		"doing": return _list(d, 2, 4) and d[0] is String and d[1] is String and d[0].length() < 300 and d[1].length() < 300
		"clock": return _list(d, 4, 12) and Fit.num(d[0], 0.0, 86400.0) and Fit.num(d[1], -1.0, 1e8) and Fit.whole(d[2], 0, 3) and _outages(d[3]) and (d.size() < 5 or Winter.fits(d[4])) and (d.size() < 6 or d[5] is bool) and (d.size() < 8 or Fit.num(d[6], 0.0, 1.0) and d[7] is bool)
		"cars": return d is PackedByteArray and d.size() >= 6 and d.size() <= PACKET and d[3] > 0 and d[2] < d[3]
		"folk": return _list(d, 0, WALKERS) and d.all(_walker)
		"riders": return _riders(d)
		"wrecks": return _list(d, 0, WRECKS) and d.all(_wreck)
		"train": return _list(d, 5, 8) and num(d[0]) and d[1] in ["freight", "passenger"] and num(d[2]) and absf(d[2]) < 3600.0 and num(d[3]) and absi(int(d[3])) == 1 and Fit.num(d[4], 1, 1e7)
		"cross": return _list(d, 3, 3) and d[0] is int and Fit.num(d[1], 0.0, 120.0) and Fit.whole(d[2], -1, 3)
		"site": return _list(d, 3, 4) and d[0] is int and packed(d[1]) and (d[2] == null or _list(d[2], 2, 4) and d[2][0] is bool and d[2][1] is bool)
		"place": return _list(d, 2, 3) and d[0] is String and packed(d[1])
		"books": return _books(d)
		"add": return _list(d, 3, 3) and d[0] is String and d[1] is int and Earned.count(d[2])
		"took": return d is int
		"save": return _list(d, 2, 2) and d[0] is String and d[1] is String and is_save(d[0]) and d[1].length() < SAVE
		"task": return _list(d, 3, 4) and Fit.word(d[0]) and Fit.word(d[1]) and spot(d[2])
		"facts", "scene", "moves", "shape": return packed(d)
		"want": return _list(d, 0, 4000) and d.all(func(k: Variant) -> bool: return Fit.word(k))
		"way": return _list(d, 0, 400) and d.all(func(q: Variant) -> bool: return q is Array and q.size() in [2, 3] and spot(q[0]) and Fit.num(q[1], 0.0, 40.0) and (q.size() < 3 or q[2] is bool))
		"station": return _list(d, 0, 12) and (d.is_empty() or d.size() >= 6 and d[0] is String and d[1] is int and d[2] in ["muster", "out", "away"] and stand(d[3]) and d[4] is bool and d[5] is bool)
		"engine": return _list(d, 2, 4) and d[0] is String and (d[0] in ["to", "leave"] and spot(d[1]) or d[0] == "pass" and d.size() > 2 and d[1] is int and num(d[2]))
		"tow": return _list(d, 2, 3) and d[0] is String and Fit.whole(d[1], 0, 1 << 30) and (d[0] == "off" or d.size() == 3 and (d[0] == "say" and d[2] is String and d[2] in ["coming", "hooked", "done", "no", "wait"] or d[0] in ["call", "truck"] and Fit.car(d[2])))
		"ems": return _list(d, 2, 3) and d[0] is String and Fit.whole(d[1], 0, 1 << 30) and (d[0] == "off" or d.size() == 3 and (d[0] == "say" and d[2] is String and d[2] in MedicCalls.STATES or d[0] == "call" and Fit.aid(d[2])))
		"crash": return _list(d, 1, 6) and (d[0] is String and d[0] == "done" or d.size() == 6 and d[0] is String and d[0] == "call" and spot(d[1]) and d[2] is Vector3 and d[2].is_finite() and d[2].length() < 1.5 and d[3] is int and Fit.num(d[4], 0.0, 60.0) and d[5] is bool)
		"air": return Air.sane(d)
		"desk": return _list(d, 1, 12) and d[0] is String and _desk(d)
	return true


const SUMS := ["money", "done_count", "stars_sum", "standing"]


## The files that hold a career: these go to a player who comes in, and only these are written for them.
static func is_save(file: String) -> bool:
	return file == file.get_file() and not file.contains("\\") and not file.contains(":") and (file.ends_with("career.json") or file == "studies.json")


## Where the power is out, as circles.
static func _outages(d: Variant) -> bool:
	return _list(d, 0, 60) and d.all(func(o: Variant) -> bool: return o is Vector4 and o.is_finite() and absf(o.z) < FAR)


## With an end to it: adding to a number that is huge changes nothing, and what counts up to it never gets there.
static func num(v: Variant) -> bool:
	return Fit.num(v)


static func spot(v: Variant) -> bool:
	return v is Vector3 and v.is_finite() and absf(v.x) < FAR and absf(v.y) < FAR and absf(v.z) < FAR


## Somewhere a thing can stand: finite, and neither flat nor blown up.
static func stand(v: Variant) -> bool:
	return v is Transform3D and v.is_finite() and spot(v.origin) and absf(v.basis.determinant() - 1.0) < 0.5 and v.basis.x.length_squared() < 4.0 and v.basis.y.length_squared() < 4.0 and v.basis.z.length_squared() < 4.0


static func packed(v: Variant) -> bool:
	return v is PackedByteArray and v.size() > 0 and v.size() < PACKED


## The three tables a signal's state is made of: see Share.site.
static func site_state(v: Variant) -> bool:
	return v is Dictionary and _keys(v, {"site": TYPE_DICTIONARY, "cab": TYPE_DICTIONARY, "ctl": TYPE_DICTIONARY})


static func place_state(v: Variant) -> bool:
	return v is Dictionary and _keys(v, {"sys": TYPE_DICTIONARY, "devs": TYPE_ARRAY, "doors": TYPE_ARRAY}) and v.devs.all(func(x: Variant) -> bool: return x is Array and x.size() == Share.DEVICE.size())


static func _list(d: Variant, least: int, most: int) -> bool:
	return d is Array and d.size() >= least and d.size() <= most


static func _keys(d: Dictionary, want: Dictionary) -> bool:
	for k: String in want:
		if typeof(d.get(k)) != want[k]:
			return false
	return true


static func _pose(d: Variant) -> bool:
	if not (_list(d, 9, 16) and spot(d[0]) and num(d[1]) and num(d[2]) and d[3] is bool and d[4] is bool and stand(d[5]) and d[6] is String and d[6].length() < 32 and (d.size() < 8 or num(d[7]))):
		return false
	# Aboard a train: which one, the car, where in it, which way they look, and whether they sit.
	if d.size() > 10 and not (d[10] is Array and (d[10].is_empty() or d[10].size() == 6 and d[10][0] is String and d[10][0].length() < 40 and num(d[10][1]) and num(d[10][2]) and num(d[10][3]) and num(d[10][4]) and d[10][5] is bool)):
		return false
	if d.size() > 11 and not PowerTool.fits(d[11]):
		return false
	# A bicycle: where it stands, whether they are on it, and three numbers.
	if d.size() < 10 or not d[9] is Array or d[9].is_empty():
		return d.size() < 10 or d[9] is Array
	var b: Array = d[9]
	return b.size() >= 5 and stand(b[0]) and b[1] is bool and Fit.num(b[2], -40.0, 40.0) and Fit.num(b[3], -7.0, 7.0) and Fit.num(b[4], -7.0, 7.0)


static func _walker(w: Variant) -> bool:
	return _list(w, 5, 8) and w[0] is int and num(w[1]) and spot(w[2]) and num(w[3]) and w[4] is bool


static func _riders(l: Variant) -> bool:
	if not l is PackedFloat32Array or l.size() % Cyclists.PARTS != 0 or l.size() > Cyclists.PARTS * Cyclists.TELL:
		return false
	for i in l.size():
		if not is_finite(l[i]) or absf(l[i]) > (1.0e7 if i % Cyclists.PARTS < 2 else FAR):
			return false
	for i in range(0, l.size(), Cyclists.PARTS):
		if l[i + 2] < 0.0 or l[i + 2] >= Bicycle.KINDS.size() or absf(l[i + 7]) > 40.0:
			return false
	return true


static func _wreck(w: Variant) -> bool:
	return _list(w, 5, 8) and w[0] is int and w[1] is String and Vehicles.LENGTH.has(w[1]) and num(w[2]) and w[2] > 0.5 and w[2] < 40.0 and w[3] is Color and stand(w[4])


static func _books(d: Variant) -> bool:
	if not d is Dictionary or not _list(d.get("open"), 0, 400):
		return false
	for f: String in SUMS:
		if not num(d.get(f)):
			return false
	return Earned.sound(d.get("taken", {})) and d.open.all(func(j: Variant) -> bool: return j is Dictionary and j.get("uid") is int and j.get("title") is String) and Fit.plain(d.open, 200000)


static func _desk(d: Array) -> bool:
	match d[0]:
		"board": return d.size() >= 2 and Fit.summary(d[1]) and (d.size() < 3 or packed(d[2]))
		"job": return d.size() >= 7 and num(d[1]) and d[2] is Dictionary and Fit.plain(d[2]) and Fit.word(d[3]) and Fit.word(d[4]) and spot(d[5]) and num(d[6])
		"off": return d.size() >= 2 and num(d[1])
		"word": return d.size() >= 2 and Fit.word(d[1])
		"do": return d.size() >= 4 and Fit.word(d[1]) and num(d[2]) and d[3] is Array and _action(d[1], d[3])
		"at": return d.size() >= 3 and num(d[1]) and d[2] in ["going", "there", "done", "no"]
		"ask": return d.size() >= 4 and Fit.word(d[1]) and Fit.word(d[2]) and spot(d[3])
	return false


static func _action(verb: String, a: Array) -> bool:
	match verb:
		"answer", "hang_up": return true
		"ask": return a.size() >= 1 and a[0] is String and Incidents.ASKS.has(a[0])
		"recall": return a.size() >= 1 and Fit.word(a[0])
		"join": return a.size() >= 1 and num(a[0])
		"send": return a.size() >= 3 and a[0] is String and (Incidents.CALLS.has(a[0]) or a[0] == "assist") and a[1] is Array and a[1].size() < 40 and a[1].all(func(x: Variant) -> bool: return x is String) and Fit.whole(a[2], 1, 3)
	return false
