class_name HeadSwap
extends RefCounted
## A signal head that is broken, and the new one that takes its place, for traffic and for people on foot. `h` says which, as
## in `SignalSite.lamps`: from 0 on one of traffic's, below it one at a crosswalk, -1 for the first.
## `SignalSite.broken` holds those that are broken or being taken down, and `SignalSite.fresh` the new ones, for good.

## How far along the old one is.
const HUNG := 0
const LOOSE := 1                ## its wires are off
const GONE := 2                 ## it is on the truck, and only its bracket is left
## A new one hangs so far out of line until somebody aims it.
const ASKEW := 0.38
const KINDS := ["head", "walk_head"]
## What each sort of head is called among the parts.
const PARTS := {"ball3": "head_ball", "arrow3": "head_arrow", "doghouse": "head_five", "fya4": "head_four", "fyaL": "head_flash_left", "fyaR": "head_flash_right", "ped": "head_walk"}
## What one can choose of a new one, and what that is called. The first is how it comes if nobody says.
const PAINTS := {"yellow": "Yellow", "black": "Black", "gray": "Gray"}
const PLATES := {"plain": "Plain black", "border": "Reflective border", "none": "None"}
const MOUNTS := {"arm": "Mast arm", "post": "Side of a pole", "span": "Span wire"}
const LENSES := {"ball3": "three round lenses", "arrow3": "three left arrows", "doghouse": "five lenses, two of them arrows", "fya4": "four left arrows", "fyaL": "three left arrows, one of them flashing",
	"fyaR": "three right arrows, one of them flashing", "ped": "a hand, a walking person and a countdown"}
const HURT := {"visor": "visor torn", "door": "door hanging open", "crack": "lens cracked", "tilt": "knocked loose"}
## What people say of each: what a truck, a storm or the years have done.
const SAID := {
	"visor": ["The hood over one of the lights is all bent and torn. It looks like the storm got it.", "Something ripped the cover off one of the lights. With the sun on it you can't tell what it's showing."],
	"door": ["The front of one of the lights is hanging open. It moves every time a truck goes by.", "One of your signals has come open. It's an old one, and I think the latch rusted through."],
	"crack": ["One of the lights is cracked right across. A truck with a high load went under it.", "There's a cracked signal here, and pieces of it are on the road."],
	"tilt": ["A truck clipped one of the signals. It's hanging crooked.", "One of the signals was hanging crooked after the storm last night. I don't want to drive under it."]}
const SAID_WALK := {
	"crack": ["Somebody smashed the walk signal at the corner. You can hardly see the hand anymore.", "The walk signal is cracked all over."],
	"tilt": ["A delivery truck cut the corner and hit the walk signal. It's hanging crooked.", "The walk signal is loose and leaning over. It's going to come down on somebody."]}

static var pick := 0                ## the wire in the hand, by the section it is meant for


# ---------------------------------------------------------------- which one

static func there(s: SignalSite, h: int) -> bool:
	return h >= 0 and h < s.d.heads.size() and not SignalSite.is_bike(s.d.heads[h]) or h < 0 and -1 - h < s.d.peds.size()


static func name_of(h: int) -> String:
	return "head:%d" % h if h >= 0 else "ped:%d" % (-1 - h)


static func lamps(s: SignalSite, h: int) -> Array:
	return s.head_lamps[h] if h >= 0 else s.ped_lamps[-1 - h]


## The heads that a call of this kind can be about.
static func all(kind: String, s: SignalSite) -> Array:
	return range(s.d.heads.size()).filter(func(h: int) -> bool: return there(s, h)) if kind == "head" else range(s.d.peds.size()).map(func(p: int) -> int: return -1 - p)


## What has happened, as a call has it: {head, what, part, said}. Of three heads the oldest.
static func trouble(kind: String, s: SignalSite, rng: RandomNumberGenerator) -> Dictionary:
	var l := all(kind, s)
	var h: int = l[rng.randi() % l.size()]
	for i in 2:
		var q: int = l[rng.randi() % l.size()]
		if Housings.state(s.id, s.d, name_of(q)).weather > Housings.state(s.id, s.d, name_of(h)).weather:
			h = q
	var said: Dictionary = SAID if h >= 0 else SAID_WALK
	var what: String = said.keys()[rng.randi() % said.size()]
	return {"head": h, "what": what, "part": rng.randi() % lamps(s, h).size(), "said": said[what][rng.randi() % said[what].size()]}


## The same from a save or from another player, if it can be so here; else something that can.
static func sane(kind: String, s: SignalSite, v: Variant, rng: RandomNumberGenerator) -> Dictionary:
	if v is Dictionary and (v.get("head") is int or v.get("head") is float) and v.get("what") is String and (v.get("part") is int or v.get("part") is float):
		var h := int(v.head)
		if there(s, h) and (h >= 0) == (kind == "head") and v.what in (SAID if h >= 0 else SAID_WALK):
			return {"head": h, "what": v.what, "part": clampi(int(v.part), 0, lamps(s, h).size() - 1)}
	return trouble(kind, s, rng)


## Takes out what cannot be, when the state of a signal has come from somebody else: heads that it doesn't have,
## damage and paint that nobody knows, wires of lights that aren't there.
static func tidy(s: SignalSite) -> void:
	for h: int in s.broken.keys():
		var b: Dictionary = s.broken[h]
		if not there(s, h) or b.what not in (SAID if h >= 0 else SAID_WALK) or b.part < 0 or b.part >= lamps(s, h).size() or b.stage < HUNG or b.stage > GONE:
			s.broken.erase(h)
	for h: int in s.fresh.keys():
		var f: Dictionary = s.fresh[h]
		if not there(s, h):
			s.fresh.erase(h)
			continue
		var n := lamps(s, h).size()
		var r := right(s, h)
		if f.type != type_at(s, h) or f.body != r.body and not PAINTS.has(f.body) or f.plate != r.plate and not PLATES.has(f.plate) or absf(f.off) > 1.0 \
				or f.wires.size() not in [0, n] or f.wires.any(func(w: int) -> bool: return w < -1 or w >= n):
			s.fresh.erase(h)


static func damage(s: SignalSite, h: int, what: String, part: int) -> void:
	s.broken[h] = {"what": what, "part": part, "stage": HUNG}
	if what == "crack" and h >= 0:
		s.lamps[lamps(s, h)[part]].bad = "dead"


# ---------------------------------------------------------------- the right one, and what it is now

## What a new head has to be to match: {type, body, plate, mount}.
static func right(s: SignalSite, h: int) -> Dictionary:
	var body: String = s.renew.get("body", Housings.casing(s.id, s.d).body)
	if h < 0:
		return {"type": "ped", "body": body, "plate": "none", "mount": "post"}
	var q: Dictionary = s.d.heads[h]
	var plate := SiteView.plate(s.id, s.d, q)
	if plate != "none" or SiteView.room(s.d, q):
		plate = s.renew.get("plate", plate)
	return {"type": q.type, "body": body, "plate": "border" if plate == "plain" and Strips.done(s, h) else plate, "mount": q.mount}


## One as it can be asked for: whatever is not known is as it comes from the factory.
static func clean(v: Variant, type: String) -> Dictionary:
	var q: Dictionary = v if v is Dictionary else {}
	var out := {"type": type, "body": "yellow", "plate": "plain", "mount": "arm"}
	for k: Array in [["body", PAINTS], ["plate", PLATES], ["mount", MOUNTS]]:
		if q.get(k[0]) is String and k[1].has(q[k[0]]):
			out[k[0]] = q[k[0]]
	if type == "ped":
		out.plate = "none"
		out.mount = "post"
	return out


static func type_of(part: String) -> String:
	var t: Variant = PARTS.find_key(part)
	return t if t != null else ""


static func describe(q: Dictionary) -> String:
	if q.type == "ped":
		return "%s, %s housing" % [LENSES.ped, PAINTS[q.body].to_lower()]
	return "%s, %s housing, %s, %s bracket" % [LENSES[q.type], PAINTS[q.body].to_lower(), {"plain": "plain black backplate", "border": "backplate with a reflective border", "none": "no backplate"}[q.plate],
		{"arm": "mast arm", "post": "side-of-pole", "span": "span wire"}[q.mount]]


## The sort of head that hangs there now.
static func type_at(s: SignalSite, h: int) -> String:
	var own: String = s.d.heads[h].type if h >= 0 else "ped"
	var t: Variant = s.fresh[h].get("type") if s.fresh.has(h) else own
	return t if h >= 0 and t is String and LENSES.has(t) and t != "ped" and SignalSite.sections(t).size() == SignalSite.sections(own).size() else own


static func gone(s: SignalSite, h: int) -> bool:
	return s.broken.has(h) and int(s.broken[h].stage) == GONE


static func off(s: SignalSite, h: int) -> float:
	return clampf(float(s.fresh[h].get("off", 0.0)), -1.0, 1.0) if s.fresh.has(h) else 0.0


## Puts into the look of a head what has happened to it.
static func dress(s: SignalSite, h: int, look: Dictionary) -> void:
	if s.broken.has(h) and not s.fresh.has(h):
		look.merge(Housings.look(s.id, s.d, name_of(h), str(s.broken[h].what), int(s.broken[h].part)), true)
	elif s.fresh.has(h):
		look.merge(Housings.look(s.id, s.d, name_of(h), "new"), true)
		var f: Dictionary = s.fresh[h]
		if PAINTS.has(f.get("body")) and f.body != look.body:
			look.body = f.body
			look.erase("door")
		if PLATES.has(f.get("plate")):
			look.plate = f.plate
	if h >= 0 and s.strips.has(h):
		look.plate = Strips.plate(s, h, look.plate)


## What stands between a new head and one that is done, in words for the list of what is left.
static func wrong(s: SignalSite, h: int) -> Array[String]:
	var out: Array[String] = []
	if not s.fresh.has(h):
		return out
	var f: Dictionary = s.fresh[h]
	var r := right(s, h)
	if f.type != r.type:
		out.append("New head has the same lenses as the old one")
	if f.body != r.body:
		out.append("New head is the same color as the others")
	if f.plate != r.plate:
		out.append("New head has the right backplate")
	if not f.wires.is_empty():
		out.append("Every wire on its own light" if not -1 in f.wires else "All its wires joined")
	if absf(f.off) > 0.01:
		out.append("New head aimed and tight")
	return out


## Whether it has to come down again: nothing that is done up there makes it the right one.
static func misfit(s: SignalSite, h: int) -> bool:
	if not s.fresh.has(h):
		return false
	var r := right(s, h)
	return ["type", "body", "plate"].any(func(k: String) -> bool: return s.fresh[h][k] != r[k])


# ---------------------------------------------------------------- the wires

## The circuit that feeds a lamp now: another one than on the plan where the wires of a new head are crossed.
static func circuit(s: SignalSite, i: int) -> int:
	var l := s.lamps[i]
	var w: Array = s.fresh[l.head].get("wires", []) if s.fresh.has(l.head) else []
	var on := lamps(s, l.head) if not w.is_empty() else []
	if l.section >= w.size() or w[l.section] < 0 or w[l.section] >= on.size():
		return l.circuit
	return s.lamps[on[w[l.section]]].circuit


## What the wire is called that was on this section, from the top.
static func wire(s: SignalSite, h: int, k: int) -> String:
	if h < 0:
		return ["hand", "walk"][k]
	return {"ball3": ["red", "yellow", "green"], "arrow3": ["red arrow", "yellow arrow", "green arrow"], "doghouse": ["red", "yellow", "green", "yellow arrow", "green arrow"],
		"fya4": ["red arrow", "yellow arrow", "flashing arrow", "green arrow"]}.get(s.d.heads[h].type, ["red arrow", "yellow arrow", "flashing arrow"])[k]


static func spare_wires(s: SignalSite, h: int) -> Array:
	var w: Array = s.fresh[h].wires if s.fresh.has(h) else []
	return range(w.size()).filter(func(k: int) -> bool: return not k in w)


## The wire in the hand, or -1 where all are joined.
static func held(s: SignalSite, h: int) -> int:
	var l := spare_wires(s, h)
	return -1 if l.is_empty() else (pick if pick in l else l[0])


static func next_wire(s: SignalSite, h: int) -> void:
	var l := spare_wires(s, h)
	if not l.is_empty():
		pick = l[(l.find(held(s, h)) + 1) % l.size()]


## Whether there is still voltage on the wires that go to a head.
static func live(s: SignalSite, h: int) -> bool:
	if s.cab.filtered_v() < 80.0 or not s.cab.sw.police_signals:
		return false
	return channels(s, h).any(func(ch: int) -> bool: return not s.cab.lifted.has(ch))


static func channels(s: SignalSite, h: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in lamps(s, h):
		var ch: int = s.lamps[i].circuit / 3
		if not ch in out:
			out.append(ch)
	return out


# ---------------------------------------------------------------- the work, step by step

static func unwire(s: SignalSite, h: int) -> void:
	if not s.broken.has(h):
		s.broken[h] = {"what": "", "part": 0, "stage": HUNG}
	s.broken[h].stage = LOOSE
	for i: int in lamps(s, h):
		s.lamps[i].bad = "dead"


static func lower(s: SignalSite, h: int) -> void:
	s.broken[h].stage = GONE
	s.fresh.erase(h)
	s.turned.erase(h)


## Why this one can't go up there, or "" where it can.
static func refuses(s: SignalSite, h: int, q: Dictionary) -> String:
	var r := right(s, h)
	if (q.type == "ped") != (h < 0):
		return "That one is for people on foot. This is where a signal for traffic goes." if h >= 0 else "That one is for traffic. This is where a walk signal goes."
	if h >= 0 and SignalSite.sections(q.type).size() != SignalSite.sections(r.type).size():
		return "There are %d wires up here, and this head has %d lights. It's the wrong one." % [SignalSite.sections(r.type).size(), SignalSite.sections(q.type).size()]
	if q.mount != r.mount:
		return "Its bracket is for a %s. It won't go on this one." % {"arm": "mast arm", "post": "pole", "span": "span wire"}[q.mount]
	return ""


static func hang(s: SignalSite, h: int, q: Dictionary) -> void:
	var w := []
	w.resize(lamps(s, h).size())
	w.fill(-1)
	s.broken.erase(h)
	s.fresh[h] = {"type": q.type, "body": q.body, "plate": q.plate, "off": ASKEW if h % 2 else -ASKEW, "wires": w}
	pick = 0
	for i: int in lamps(s, h):
		s.lamps[i].bad = "dead"
		s.leds[i] = true
		s.losing.erase(i)


## Joins the wire in the hand to a section. With all of them where they belong there is no more to be said about them.
static func join(s: SignalSite, h: int, k: int) -> void:
	var w: Array = s.fresh[h].wires
	var on := held(s, h)
	if on < 0 or k >= w.size() or w[k] >= 0:
		return
	w[k] = on
	s.lamps[lamps(s, h)[k]].bad = ""
	if range(w.size()).all(func(i: int) -> bool: return w[i] == i):
		w.clear()


static func take_off(s: SignalSite, h: int, k: int) -> void:
	var w: Array = s.fresh[h].wires
	if k < w.size() and w[k] >= 0:
		pick = w[k]
		w[k] = -1
		s.lamps[lamps(s, h)[k]].bad = "dead"


static func aim(s: SignalSite, h: int) -> void:
	s.fresh[h].off = 0.0


## Everything as it should be, when somebody else sees to it.
static func settle(s: SignalSite) -> void:
	s.broken.clear()
	for h: int in s.fresh.keys():
		if not there(s, h):
			s.fresh.erase(h)
			continue
		var r := right(s, h)
		s.fresh[h] = {"type": r.type, "body": r.body, "plate": r.plate, "off": 0.0, "wires": []}


# ---------------------------------------------------------------- between sessions

## The new heads of a signal that are done.
static func done(s: SignalSite) -> Array:
	return s.fresh.keys().filter(func(h: int) -> bool: return there(s, h) and not s.broken.has(h) and wrong(s, h).is_empty())


static func put_up(s: SignalSite, l: Variant) -> void:
	for h: int in done(s):
		s.fresh.erase(h)
	for v: Variant in l if l is Array else []:
		if (v is int or v is float) and there(s, int(v)) and not s.fresh.has(int(v)):
			var r := right(s, int(v))
			s.fresh[int(v)] = {"type": r.type, "body": r.body, "plate": r.plate, "off": 0.0, "wires": []}
