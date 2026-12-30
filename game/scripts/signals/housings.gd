class_name Housings
extends RefCounted
## How old the hardware of a signal looks: the paint of its housings, how they are cast and what the weather has done to them.
## It all comes from the signal's number and what the map says of it, so it is the same in every game and nothing is saved.
## `SignalSite.generation` decides the age, as it does for the lamps and the plates. Hardware draws it, and nothing here may
## lean on what draws the game.

## From new to old. Up to "chalky" the paint is whole.
const GRADES := ["new", "faded", "chalky", "chipped", "flaking"]
const FROM := [0, 9, 20, 34, 46]
## The youngest and the oldest of each generation, in years.
const SPAN := [[28, 56], [13, 33], [0, 16]]
## The sun of the Southwest does to paint in three years what takes four elsewhere, and its hardware is of all ages.
const SPAN_WEST := [0, 36]
const OLD_WEST := [26, 40]        # of the few signals there on a wire or on posts
const SUN := 1.33
## Out of a hundred signals. Poles that are painted black mostly carry black heads.
const PAINTS := {
	"west": {"black": 68, "yellow": 19, "gray": 13},
	"dark": {"black": 78, "yellow": 11, "gray": 11},
	"other": {"yellow": 77, "black": 10, "gray": 13}}
## What can be broken of a head: see `Hardware.head`.
const DAMAGE := ["visor", "door", "crack", "tilt"]


static func _of(words: String, n := 100) -> int:
	return hash(words) % n


## How long ago the hardware was put up.
static func years(id: int, d: Dictionary) -> int:
	var of: Array = SPAN_WEST if d.style == "west" else OLD_WEST if PushButtons.desert(d) else SPAN[SignalSite.generation(id, d)]
	var f := 0.75 * _of("%d put up" % id, 1000) / 1000.0 + 0.25 * (1.0 - clampf(float(d.get("era", 0.5)), 0.0, 1.0))
	return roundi(lerpf(of[0], of[1], f))


## The same in years of ordinary weather.
static func weather(id: int, d: Dictionary) -> float:
	return years(id, d) * (SUN if PushButtons.desert(d) else 1.0)


static func grade(w: float) -> String:
	var k := 0
	for i in FROM.size():
		if w >= FROM[i]:
			k = i
	return GRADES[k]


## The paint of a signal's housings, for traffic and for people on foot: "yellow", "black" or "gray".
static func paint(id: int, d: Dictionary) -> String:
	var of: Dictionary = PAINTS["west" if PushButtons.desert(d) else ("dark" if d.style in ["black", "ornamental"] else "other")]
	var h := _of("%d coat" % id)
	for k: String in of:
		h -= of[k]
		if h < 0:
			return k
	return "black"


## How the backs of its heads are cast (`Hardware._case`), and what has another paint than the body: on many younger ones
## the doors are black, and on many old ones the visors. Round and grooved backs are mostly old. All heads of a signal are alike.
static func casing(id: int, d: Dictionary) -> Dictionary:
	var old := clampf((years(id, d) - 6) / 38.0, 0.0, 1.0)
	var west: bool = d.style == "west"          # where most came when backs were flat already
	var round_ := 5.0 + (22.0 if west else 50.0) * old + (8.0 if d.style in ["span", "post", "ornamental"] else 0.0)
	var grooved := 5.0 + (12.0 if west else 22.0) * old
	var h := _of("%d cast" % id)
	var body := paint(id, d)
	var out := {"body": body, "case": "round" if h < round_ else ("grooved" if h < round_ + grooved else "faceted")}
	if body != "black":
		var two := _of("%d two paints" % id)
		if out.case == "faceted" and old < 0.7:
			if two < 58:
				out.door = "dull"
		elif two < 50:
			out.shade = "dull"
	return out


## What one head of a signal has been through. `what`: "head:3" or "ped:1", as in the names of what can be worked on.
## {years, weather, grade, replaced, body}, and as numbers from 0 to 1 `age`, how dull its paint is, and `wear`, how much of
## it has come off. One in thirty or so was changed since, and looks it. On a rare one they had no more of the right color.
static func state(id: int, d: Dictionary, what: String) -> Dictionary:
	var words := "%d %s" % [id, what]
	var all := years(id, d)
	var replaced := all > 12 and _of(words + " changed") < 3
	var own := _of(words + " since", 4) if replaced else maxi(all + _of(words + " luck", 7) - 3, 0)
	var w := own * (SUN if PushButtons.desert(d) else 1.0)
	var body := paint(id, d)
	if replaced and _of(words + " no more left") < 14:
		body = "black" if body != "black" else "yellow"
	return {"years": own, "weather": w, "grade": grade(w), "replaced": replaced, "body": body,
		"age": clampf((w - 4.0) / 40.0, 0.0, 1.0), "wear": 0.0 if w < FROM[3] else lerpf(0.55, 1.0, clampf((w - FROM[3]) / 18.0, 0.0, 1.0))}


## All that `Hardware.head` has to know of one head's housing, to be merged with its plate and visor. `now`: "" as it is,
## "new" as it comes out of its box, or something of DAMAGE, on the section `part`.
static func look(id: int, d: Dictionary, what: String, now := "", part := 0) -> Dictionary:
	var out := casing(id, d)
	var s := state(id, d, what)
	if s.replaced or now == "new":
		# Only one kind is still made.
		out = {"body": out.body if now == "new" else s.body, "case": "faceted"}
		if casing(id, d).has("door") and s.body == paint(id, d):
			out.door = "dull"
	out.age = 0.0 if now == "new" else s.age
	out.wear = 0.0 if now == "new" else s.wear
	if now in DAMAGE:
		out.damage = now
		out.part = part
	return out
