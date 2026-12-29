class_name Renewal
extends RefCounted
## All the heads of an old signal changed for new ones, over several visits. The first visit is to write down what hangs
## there and to order the set. Then comes one approach at a time, with its walk signals. `SignalSite.renew` is what was
## ordered, {body, plate, wait}, and `SignalSite.beside` what hangs next to an old head in the meantime. A new head goes up
## beside the old one and shows the same before that comes down, so an approach never has a face less than it should.
## `h` as in HeadSwap.

const TODO := 0
const HUNG := 1                 ## under its cover
const PLUGGED := 2              ## and wired to the old one's terminals
const OPEN := 3                 ## both of them show the same
const MOST := 40                ## heads, of all kinds together

static var writing := -1        ## the signal whose heads are being written down now


static func todo(s: SignalSite, h: int) -> bool:
	return not s.fresh.has(h) or HeadSwap.misfit(s, h) or not HeadSwap.wrong(s, h).is_empty()


## [[leg, its heads and then its walk signals], ...]
static func groups(s: SignalSite) -> Array:
	var by := {}
	for h: int in HeadSwap.all("head", s) + HeadSwap.all("walk_head", s):
		var leg := int(s.d.heads[h].leg) if h >= 0 else int(s.d.peds[-1 - h].get("leg", 0))
		if not by.has(leg):
			by[leg] = []
		by[leg].append(h)
	var legs := by.keys().filter(func(leg: int) -> bool: return by[leg][0] >= 0)
	legs.sort()
	# A crosswalk where no traffic comes from goes with the first approach.
	for leg: int in by:
		if not leg in legs and not legs.is_empty():
			by[legs[0]].append_array(by[leg])
	return legs.map(func(leg: int) -> Array: return [leg, by[leg]])


## The approach whose turn it is, or [] with all of them done.
static func next(s: SignalSite) -> Array:
	for g: Array in groups(s):
		if g[1].any(func(h: int) -> bool: return todo(s, h)):
			return g
	return []


static func suits(s: SignalSite) -> bool:
	if not s.broken.is_empty():
		return false
	if not s.renew.is_empty():
		return not s.renew.get("wait", false) and not next(s).is_empty()
	var n := HeadSwap.all("head", s).size() + HeadSwap.all("walk_head", s).size()
	return s.d.style != "post" and s.masts.is_empty() and Housings.grade(Housings.weather(s.id, s.d)) in ["chipped", "flaking"] and n >= 4 and n <= MOST


## Which visit this is, and of how many.
static func visit(s: SignalSite) -> Array:
	var all := groups(s)
	if s.renew.is_empty():
		return [1, all.size() + 1]
	return [2 + all.filter(func(g: Array) -> bool: return not g[1].any(func(h: int) -> bool: return todo(s, h))).size(), all.size() + 1]


## What the set has to have: type of head -> how many.
static func needs(s: SignalSite) -> Dictionary:
	var out := {}
	for g: Array in groups(s):
		for h: int in g[1]:
			var t: String = HeadSwap.right(s, h).type
			out[t] = int(out.get(t, 0)) + 1
	return out


## What the yard has to say about an order when it holds it against the plan, or "".
static func mistake(s: SignalSite, plate: String, n: Dictionary) -> String:
	var want := needs(s)
	for t: String in want.keys() + n.keys():
		if int(n.get(t, 0)) != int(want.get(t, 0)):
			return "The yard held your order against the signal plan. The number of heads with %s isn't right. Count them again." % HeadSwap.LENSES[t]
	if plate == "none" and range(s.d.heads.size()).any(func(h: int) -> bool: return HeadSwap.there(s, h) and SiteView.plate(s.id, s.d, s.d.heads[h]) != "none"):
		return "The heads here have backplates, and the new ones need them too."
	return ""


static func order(s: SignalSite, body: String, plate: String) -> void:
	s.renew = {"body": body, "plate": plate, "wait": false}
	# One that was changed lately in the old color goes with the rest.
	for h: int in s.fresh.keys():
		if HeadSwap.misfit(s, h):
			s.fresh.erase(h)


## How many faces an approach shows its drivers now.
static func faces(s: SignalSite, leg: int) -> int:
	var n := 0
	for h: int in HeadSwap.all("head", s):
		if int(s.d.heads[h].leg) == leg:
			n += int(not HeadSwap.gone(s, h) and (s.beside.has(h) or not s.lamps[s.head_lamps[h][0]].bad == "dead"))
			n += int(s.beside.has(h) and s.beside[h].stage == OPEN)
	return n


static func at(s: SignalSite, h: int) -> int:
	return int(s.beside[h].stage) if s.beside.has(h) else -1


static func hang(s: SignalSite, h: int, q: Dictionary) -> void:
	s.beside[h] = {"type": q.type, "body": q.body, "plate": q.plate, "stage": HUNG}


## Whether the one beside it isn't what goes here.
static func misfit(s: SignalSite, h: int) -> bool:
	var r := HeadSwap.right(s, h)
	return at(s, h) > TODO and ["type", "body", "plate"].any(func(k: String) -> bool: return s.beside[h][k] != r[k])


static func take_back(s: SignalSite, h: int) -> void:
	s.beside[h] = blank()


static func blank() -> Dictionary:
	return {"type": "", "body": "", "plate": "", "stage": TODO}


## The old one comes down, and the new one moves over to its bracket.
static func swap(s: SignalSite, h: int) -> void:
	var q: Dictionary = s.beside[h]
	s.beside.erase(h)
	s.turned.erase(h)
	HeadSwap.hang(s, h, q)
	s.fresh[h].wires = []
	for i: int in HeadSwap.lamps(s, h):
		s.lamps[i].bad = ""


static func tidy(s: SignalSite) -> void:
	for h: int in s.beside.keys():
		var b: Dictionary = s.beside[h]
		if not HeadSwap.there(s, h) or b.stage < TODO or b.stage > OPEN or b.stage > TODO and (not HeadSwap.PAINTS.has(b.body) or not HeadSwap.PLATES.has(b.plate) or not HeadSwap.LENSES.has(b.type)
				or (b.type == "ped") != (h < 0) or h >= 0 and SignalSite.sections(b.type).size() != SignalSite.sections(s.d.heads[h].type).size()):
			s.beside.erase(h)
	if not s.renew.is_empty():
		s.renew = sane(s.renew)


## What was ordered, from a save or from somebody else, or {} if it can't be so.
static func sane(v: Variant) -> Dictionary:
	if v is Dictionary and v.get("body") is String and v.get("plate") is String and HeadSwap.PAINTS.has(v.body) and HeadSwap.PLATES.has(v.plate):
		return {"body": v.body, "plate": v.plate, "wait": v.get("wait") is bool and v.wait}
	return {}
