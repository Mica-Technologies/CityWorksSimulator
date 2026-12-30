class_name PushButtons
extends RefCounted
## Which push button stands at a crosswalk, which way it looks and what its sign says. ButtonArt draws them. Nothing here
## may lean on what draws the game: the engine tests run a signal without it.

## Kinds: "cast" a small chrome button under a cast plaque with raised letters, on the oldest signals; "dome" the same button in a plain collar;
## "flat" a wide metal one in a round bezel; "large" a big yellow one; and two that also speak to those who can't see
## the signal: "drop", a small body that narrows to a foot, and "slab", a tall one that carries its sign.
const SPEAKS := ["drop", "slab"]
## Out of a hundred buttons of each age of signal (SignalSite.generation), and out of a hundred corners of the older ones
## the corners that have been rebuilt since. A map says otherwise under `crosswalks` in its map.json: see docs/maps.md.
const SHARES := {
	"heads": {"bare": 44, "hood": 40, "crate": 16},
	"mounts": {"left": 26, "right": 26, "front": 22, "clamp": 26}, "tops": 35,       # what those hang on: HeadMounts
	"old": {"cast": 30, "dome": 70},
	"middle": {"flat": 55, "large": 45},
	"new": {"large": 45, "drop": 32, "slab": 23},
	"west": {"drop": 70, "slab": 30},            # the hardware of the Southwest: every one speaks
	"rebuilt": 9, "yellow": 40, "touchless": 12}
const UP := 1.07                # 42 in: MUTCD 4I.05
const UP_WEST := 1.02           # 3 ft 4 in, the standard of the state that the hardware of the Southwest goes by
const APART := 3.05             # 10 ft: nearer than this two that speak need words, MUTCD 4K.02


# ---------------------------------------------------------------- which button stands where

## Whether a signal has the hardware of the Southwest, or is one of the few old ones there that hang on a wire or stand on posts.
static func desert(d: Dictionary) -> bool:
	return d.style == "west" or d.get("west", false)


static func share(what: String) -> Variant:
	var own: Variant = Maps.here().get("crosswalks", {})
	return own[what] if own is Dictionary and own.has(what) else SHARES[what]


## One of a list of shares, the same for the same words in every game.
static func pick(what: String, words: String) -> String:
	var of: Dictionary = share(what)
	var all := 0.0
	for k: String in of:
		all += float(of[k])
	var h := (hash(words) % 1000) / 1000.0 * all
	for k: String in of:
		h -= float(of[k])
		if h < 0.0:
			return k
	return of.keys()[-1]


## Whether two buttons of a signal are so close together that a tone could belong to either. A real pair like that
## says in words which street it is for, and there are no words for that yet.
static func crowded(d: Dictionary, pj: int) -> bool:
	var a: Array = d.poles[int(d.peds[pj].pole)].p
	for i in d.peds.size():
		var q: Dictionary = d.peds[i]
		if i != pj and q.get("button", false):
			var b: Array = d.poles[int(q.pole)].p
			if Vector2(a[0] - b[0], a[2] - b[2]).length() < APART:
				return true
	return false


## The button at a pedestrian head: {kind, colour, touchless, up}. Every player's game says the same, and so does the next day's.
## `fitted`: one that speaks has been put in since the map was made.
static func at(id: int, d: Dictionary, pj: int, fitted := false) -> Dictionary:
	var age: String = "west" if desert(d) else ["old", "middle", "new"][SignalSite.generation(id, d)]
	var kind := pick(age, "%d buttons" % id)
	var pole := int(d.peds[pj].pole)
	if d.phases.get(str(int(d.peds[pj].phase)), {}).has("lead"):
		fitted = true            # who listens for the traffic would not know that the walk is on before it
	if fitted or (age in ["old", "middle"] and hash("%d %d rebuilt" % [id, pole]) % 100 < int(share("rebuilt"))):
		kind = pick("new", "%d %d speaks" % [id, pole])
		if kind not in SPEAKS:
			kind = "drop"
	if kind in SPEAKS and crowded(d, pj):
		kind = "large"
	var yellow: bool = not desert(d) and hash("%d yellow" % id) % 100 < int(share("yellow"))
	return {"kind": kind, "colour": "yellow" if yellow else "black", "touchless": kind == "slab" and hash("%d wave" % id) % 100 < int(share("touchless")), "up": UP_WEST if desert(d) else UP}


## Which way a button looks: square to the crossing it is for, toward the crosswalk, so that its face is parallel to it.
static func looks(d: Dictionary, pj: int) -> Vector3:
	var q: Dictionary = d.peds[pj]
	var f := Vector3(q.face[0], 0, q.face[1]).normalized()
	var n := f.cross(Vector3.UP)
	var p: Array = d.poles[int(q.pole)].p
	for c: Dictionary in d.crosswalks:
		if int(c.leg) == int(q.leg):
			var a := Vector3(c.a[0], 0, c.a[2])
			var b := Vector3(c.b[0], 0, c.b[2])
			var foot := a if f.dot(b - a) > 0.0 else b
			return n if n.dot(foot - Vector3(p[0], 0, p[2])) >= 0.0 else -n
	return n


## Whether the arrow points to the right of whoever faces the button.
static func rightward(d: Dictionary, pj: int) -> bool:
	return (-looks(d, pj)).cross(Vector3.UP).dot(Vector3(d.peds[pj].face[0], 0, d.peds[pj].face[1])) > 0.0


## The sign of a button, by its number in the manual (2B.58). Older ones say what to push for: R10-3a in words, R10-3 with a symbol.
## Newer ones explain the signal, and for that every head here counts down: R10-3e. The one for a head that does not is R10-3b.
static func sign_of(b: Dictionary) -> String:
	if b.has("sign"):
		return b.sign                # one that is not at a signal says so itself
	match b.kind:
		"cast": return "R10-3a"
		"dome", "flat": return "R10-3"
	return "R10-3e"


## How weathered the button and its sign are, from 0 to 1: by the age of the signal, or less where it was put in since.
static func age(id: int, d: Dictionary, pj: int, b: Dictionary) -> float:
	var of := Housings.weather(id, d) / 35.0 * (0.4 if b.kind in SPEAKS else 1.0)
	return clampf(of + (hash("%d %d worn" % [id, pj]) % 100) / 100.0 * 0.3 - 0.15, 0.0, 1.0)
