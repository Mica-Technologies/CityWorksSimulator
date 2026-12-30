class_name Strips
extends RefCounted
## Yellow reflective strips along the edge of a backplate that came plain black: `SignalSite.strips`, by the number of the
## head. They are for good once they are pressed down.

const TODO := 0                 ## its plate is on the list, and nobody has touched it
const CLEAN := 1
const LAID := 2                 ## on, with gaps at the corners, and not pressed down
const LOOSE := 3                ## put on a dirty plate: one of them is coming off again
const ON := 4
const SEEN := 5                 ## and seen to shine back
const PART := "strips"
## A signal has this many plain plates when it is worth a work order: no more than one afternoon of it.
const SOME := [2, 14]


static func at(s: SignalSite, h: int) -> int:
	return int(s.strips.get(h, -1))


static func done(s: SignalSite, h: int) -> bool:
	return at(s, h) >= ON


## The heads whose plates are still plain, one approach after another.
static func bare(s: SignalSite) -> Array:
	var l := range(s.d.heads.size()).filter(func(h: int) -> bool: return HeadSwap.there(s, h) and s.d.heads[h].mount != "post" and HeadSwap.right(s, h).plate == "plain")
	l.sort_custom(func(a: int, b: int) -> bool: return [s.d.heads[a].leg, a] < [s.d.heads[b].leg, b])
	return l


static func suits(s: SignalSite) -> bool:
	return s.d.style != "post" and SiteView.plate(s.id, s.d, {"mount": "arm"}) == "plain" and s.broken.is_empty() and bare(s).size() in range(SOME[0], SOME[1] + 1)


## What the plate of a head looks like by now, as Hardware.head takes it.
static func plate(s: SignalSite, h: int, was: String) -> String:
	if was != "plain":
		return was
	match at(s, h):
		LAID: return "laid"
		LOOSE: return "loose"
		ON, SEEN: return was if s.fresh.has(h) else "border"
	return was


static func label(s: SignalSite, h: int) -> String:
	return {TODO: "plain backplate, dirty", CLEAN: "plain backplate, clean", LAID: "strips not pressed down", LOOSE: "a strip is peeling off", ON: "reflective border"}.get(at(s, h), "")


## The next thing for a hand up there. True if it changed something.
static func work(s: SignalSite, h: int) -> void:
	match at(s, h):
		TODO: s.strips[h] = CLEAN
		LAID:
			s.strips[h] = ON
			if s.fresh.has(h):
				s.fresh[h].plate = "border"
		LOOSE: s.strips[h] = TODO


static func lay(s: SignalSite, h: int) -> void:
	s.strips[h] = LAID if at(s, h) == CLEAN else LOOSE


## A light held next to the eye shows a whole approach at once. Gives how many that was.
static func shine(s: SignalSite, h: int) -> int:
	var n := 0
	for k: int in s.strips:
		if at(s, k) == ON and s.d.heads[k].leg == s.d.heads[h].leg:
			s.strips[k] = SEEN
			n += 1
	return n


## What is only half done comes off again. The rest stays.
static func settle(s: SignalSite) -> void:
	for h: int in s.strips.keys():
		if done(s, h) and HeadSwap.there(s, h):
			s.strips[h] = SEEN
		else:
			s.strips.erase(h)


## The state of a signal has come from somebody else: only what can be.
static func tidy(s: SignalSite) -> void:
	for h: int in s.strips.keys():
		if h < 0 or not HeadSwap.there(s, h) or at(s, h) < TODO or at(s, h) > SEEN:
			s.strips.erase(h)


static func kept(s: SignalSite) -> Array:
	return s.strips.keys().filter(func(h: int) -> bool: return done(s, h))


static func put_up(s: SignalSite, l: Variant) -> void:
	s.strips.clear()
	var can := bare(s) if l is Array and not l.is_empty() else []
	for v: Variant in l if l is Array else []:
		if (v is int or v is float) and int(v) in can:
			s.strips[int(v)] = SEEN
