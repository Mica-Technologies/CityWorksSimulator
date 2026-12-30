class_name LampKind
extends RefCounted
## What is behind the lenses of a signal: old bulbs, or LEDs of one of four builds. All of it comes from the signal's number, its
## age (`Housings.years`) and the map, so it is the same in every game. What has been changed since is in `SignalSite.leds`.
## lens.gdshader draws them, and has these numbers as well.

const BULB := 1            ## a bulb in a mirror behind ribbed glass
const RINGS := 2           ## round LEDs one can count, ring round ring behind a clear cover
const ROWS := 3            ## the same in close straight rows
const FEW := 4             ## a few strong LEDs far back behind a molded lens: brightest in the middle
const EVEN := 5            ## one even face
const NAMES := {BULB: "bulb", RINGS: "rings", ROWS: "rows", FEW: "few", EVEN: "even"}
## What the truck carries now.
const NEW := EVEN

## Out of a hundred signals, from what age on in years, oldest first. A module lasts ten or fifteen years, so on old heads LEDs are
## not from when they were put up. The Southwest has hardware of all ages, and got LEDs earlier.
const SHARES := {
	"old": [[0, {BULB: 62, RINGS: 18, ROWS: 9, FEW: 6, EVEN: 5}]],
	"middle": [[0, {RINGS: 46, ROWS: 29, FEW: 15, EVEN: 10}]],
	"new": [[10, {RINGS: 14, ROWS: 20, FEW: 40, EVEN: 26}], [0, {ROWS: 5, FEW: 47, EVEN: 48}]],
	"west": [[26, {BULB: 66, RINGS: 16, ROWS: 9, FEW: 5, EVEN: 4}], [12, {RINGS: 36, ROWS: 24, FEW: 25, EVEN: 15}], [0, {ROWS: 5, FEW: 47, EVEN: 48}]]}

## How LEDs that show go out: single ones all over, arcs at the rim, the middle, a block from one edge, or whole strings of
## them. The last is a string that comes and goes.
const SCATTERED := 1
const RIM := 2
const MIDDLE := 3
const BLOCK := 4
const STRINGS := 5
const LOOSE := 6


static func _of(words: String, n := 100) -> int:
	return hash(words) % n


static func _pick(shares: Dictionary, h: int) -> int:
	for k: int in shares:
		h -= shares[k]
		if h < 0:
			return k
	return EVEN


## What most lamps of a signal are.
static func most(id: int, d: Dictionary) -> int:
	var years := Housings.years(id, d)
	var rows: Array = SHARES["west" if PushButtons.desert(d) else ["old", "middle", "new"][SignalSite.generation(id, d)]]
	for row: Array in rows:
		if years >= row[0]:
			return _pick(row[1], _of("%d lamps" % id))
	return EVEN


## What one lamp of a signal is, `i` as in `SignalSite.lamps`. Red burned the longest and cost the most to run, so on some
## old signals only the reds were changed. And here and there one failed, and got what was sold then.
static func of(s: SignalSite, i: int) -> int:
	if s.leds.has(i):
		return NEW
	var l := s.lamps[i]
	var d := s.d
	var main := most(s.id, d)
	if l.head < 0:
		if main == BULB and _of("%d walk bulbs" % s.id) < 70:
			return BULB
		return ROWS if SiteView.walk_points(s.id) else EVEN
	if SignalSite.is_bike(d.heads[l.head]):
		return RINGS         # these came with LEDs
	if Housings.state(s.id, d, "head:%d" % l.head).replaced:
		return NEW
	var h := _of("%d lamp %d" % [s.id, i])
	if main == BULB:
		if l.section == 0 and _of("%d reds first" % s.id) < 22:
			return RINGS
		return [RINGS, ROWS, FEW, EVEN][h % 4] if h < 9 else BULB
	if main in [RINGS, ROWS] and h < 7:
		return FEW if h < 3 else EVEN
	return main


static func dotted(kind: int) -> bool:
	return kind in [RINGS, ROWS]


## Lamps that are still bulbs. `head` as in `lamps`: one of traffic's, below zero one for people on foot; none for all.
static func bulbs(s: SignalSite, head := 9999) -> Array[int]:
	var out: Array[int] = []
	for i in s.lamps.size():
		if (head == 9999 or s.lamps[i].head == head) and of(s, i) == BULB:
			out.append(i)
	return out


## Whether there is a lamp for first_to_go, without a look at all of them.
static func can_fade(s: SignalSite) -> bool:
	if most(s.id, s.d) in [FEW, EVEN]:
		return false
	for i in s.lamps.size():
		if s.lamps[i].head >= 0 and dotted(of(s, i)):
			return true
	return false


## The head whose bulbs are changed next where only one is to be, or -1 where traffic has no bulbs left.
static func next_head(s: SignalSite) -> int:
	if most(s.id, s.d) != BULB:
		return -1
	for hi in s.head_lamps.size():
		for i: int in s.head_lamps[hi]:
			if of(s, i) == BULB:
				return hi
	return -1


## The lamp of a signal whose LEDs go first, or -1 where none can be seen to go: those of traffic with LEDs that show. It is the
## same one when some are out and later when many are.
static func first_to_go(s: SignalSite) -> int:
	var best := -1
	var least := 1 << 40
	for i in s.lamps.size():
		if s.lamps[i].head < 0 or not dotted(of(s, i)):
			continue
		var h := hash("%d goes %d" % [s.id, i])
		if h < least:
			least = h
			best = i
	return best


## How the LEDs of a lamp go: [pattern, how much of it from 0 to 15]. `bad` as in `lamps`: "few" is where it starts, in the
## street already before anybody is asked about it (`SignalSite.losing`), and "part" is up to nearly half of it. Beyond that a module cuts itself off and is dark. Without either, one in twenty-five has lost a
## point or two, which is nobody's fault to mend.
static func gone(s: SignalSite, i: int) -> Array:
	return pattern("%d gone %d" % [s.id, i], s.lamps[i].bad, int(s.losing.get(i, -1)))


## The same for any lamp, by words that are only its own. `lost`: how far it has gone on its way out, or -1.
static func pattern(words: String, bad: String, lost := -1) -> Array:
	if bad in ["few", "part"] or bad == "" and lost >= 0:
		var how: int = [SCATTERED, RIM, RIM, MIDDLE, BLOCK, BLOCK, STRINGS, LOOSE][_of(words, 8)]
		if bad == "part":
			return [how, 11 + _of(words + " much", 4)]
		return [how, clampi(1 + (lost if lost >= 0 else 3), 2, 6)]
	return [SCATTERED, 1] if _of(words) < 4 else [0, 0]


## All of that in one number for the shader: what it is, how its LEDs go, how much, and dice of its own. For a bulb: how
## tired it is. With less flashing asked for, a string that comes and goes stays out.
static func code(s: SignalSite, i: int, calm := false) -> float:
	var kind := of(s, i)
	var dice := _of("%d dice %d" % [s.id, i], 256) / 256.0
	if kind == BULB:
		return pack(kind, 0, _of("%d tired %d" % [s.id, i], 13), dice)
	if not dotted(kind):
		return pack(kind, 0, 0, dice)
	var g := gone(s, i)
	return pack(kind, STRINGS if g[0] == LOOSE and calm else g[0], g[1], dice)


static func pack(kind: int, how: int, much: int, dice: float) -> float:
	return kind + 8 * how + 64 * much + dice
