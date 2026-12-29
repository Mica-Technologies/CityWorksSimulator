class_name PowerLoops
extends RefCounted
## The work on buried lines, for maps whose build has laid loops: green cabinets in a row, switchgear with a fuse at
## either end, and one place in between that is left open. The acts are PowerTrade's own; `maybe` marks those that a
## job can do without: nobody has to look into every cabinet, but nobody is kept from it.
##
## Of a loop only the side from the first switchgear to the open point is worked on. `j.ring` holds its cabinets in the
## order the power comes through them, and last the one with the open point. Each has the cable that comes in on the
## left and the one that goes on beside it: seen from the street, so that is toward +X.

const KINDS := {
	"loop": ["Street out, buried lines", ["The whole street went dark at once. There aren't any poles here to look at.", "Everybody on our side is out. I heard a thud, but there's nothing to see."], 80, 980, 1, "A buried cable had failed between two cabinets"],
	"elbow": ["Crackling from a green cabinet", ["The green box in front of my house is crackling. It smells like something's burning.", "That metal box by the sidewalk is buzzing, and my lights keep flickering."], 90, 1080, 2, "An elbow in the cabinet had burned"],
	"pad_tx": ["A few houses out in the heat", ["The power quit right when the AC was working hardest. Four or five of us are out.", "It's an oven in here and we've got no power. The green box is too hot to touch."], 95, 1350, 2, "The transformer had burned out in the heat"],
	"dig_in": ["Digger hit a cable", ["Fire dispatch: a contractor put a digger through a power cable. The operator's still in his seat, and the street's dark."], 110, 1650, 3, "A digger had torn the cable apart"],
	"car_pad": ["Car into a green cabinet", ["Police dispatch: a car ran up the curb and into one of those green power boxes. The driver's awake and still inside.", "A car just hit the power box on our lawn. It's humming, and the whole street went dark."], 120, 2900, 3, "A car had pushed a transformer off its pad"],
}
const PARTS := {
	"elbow": ["200 amp elbow", 165, 2], "gear_fuse": ["Switchgear fuse", 128, 2], "cable_splice": ["Buried cable splice", 240, 2], "pad_can": ["Pad-mount transformer", 3900, 1],
}
const TELLS := {
	"loop": "the last red indicator and the first white one were in cabinets next to each other: the fault was in the cable between them.",
	"elbow": "the elbow was black, with thin burned lines running down to the metal.",
	"pad_tx": "the oil had been at 290 °F, and the winding measured 0.2 ohms.",
	"car_pad": "the car stood where the cabinet belongs.",
	"dig_in": "the bucket of the digger was still hooked under it.",
}
const GUIDE := ["Loops and green cabinets", """In the newer streets the lines are buried. Each green cabinet feeds a handful of houses, and the cable goes on from one to the next. There's switchgear with a fuse at either end, and one spot in the middle where the loop is left open.
- FIND IT: look into a cabinet near the middle. Red means the fault is farther on, white means it's behind you. Halve what's left and look again.
- CUT IT OUT: pull the elbow at both ends of the bad cable, park them, tag them, test and ground.
- BRING THEM BACK: close the open point for the houses beyond it, and put a new fuse in for the ones before it. Both ends hang on the same feeder and the same phase, so you can close it with both sides live.
- GIVE IT BACK: grounds off, everybody clear, call operations. Only then does anything go live again.
An elbow is a plug for thousands of volts. Use the stick, stand to one side, and pull it straight out in one go.
Lock every cabinet you opened. Kids play around them."""]

var jobs: PowerJobs
var t: PowerTrade:
	get: return jobs.t
var g: PowerGrid:
	get: return jobs.g


## The voltage of the lines to ground, the way it is said: "7,200". A meter reads a little `off` from that.
static func volts(off := 0) -> String:
	var v := int(Maps.here().get("power", {}).get("volts", 7970)) + off
	return "%d,%03d" % [v / 1000, v % 1000]


## What the bare bus of a substation carries.
static func bus() -> String:
	return "%d,000" % int(Maps.here().get("power", {}).get("high", {}).get("kv", 115))


static func here() -> bool:
	return not Maps.here().get("power", {}).get("underground", []).is_empty()


# ================================================================ finding a place

func place(j: Dictionary) -> void:
	if g.loops.is_empty():
		return
	var least := 3 if j.kind == "car_pad" else 1
	var i := jobs._pick(g.loops.size(), func(q: int) -> bool: return _side(q).size() >= least and jobs._calm(_street(q)) and not _side(q).any(g.is_out) and _side(q).any(func(c: int) -> bool: return g.customers(c) > 2), func(q: int) -> Vector3: return g.tx_at(int(g.loops[q].tx[0])))
	if i < 0:
		return
	var n := _side(i).size()
	j.loop = i
	match j.kind:
		"loop", "dig_in": j.bad = 1 + t._rng.randi() % (n - 1)
		"elbow": j.bad = 1 + t._rng.randi() % maxi(1, n - 2)
		"pad_tx": j.bad = t._rng.randi() % n
		# One with a cabinet on either side of it, before the open point.
		"car_pad": j.bad = 1 + t._rng.randi() % (n - 2)
	if j.kind in ["elbow", "pad_tx"]:
		# At a cabinet that somebody hangs on, where there is a choice.
		var some := range(1 if j.kind == "elbow" else 0, maxi(2, n - 1) if j.kind == "elbow" else n).filter(func(q: int) -> bool: return g.customers(_side(i)[q]) > 2)
		if not some.is_empty():
			j.bad = some[t._rng.randi() % some.size()]
	var at: int = g.loops[i].tx[int(j.bad)]
	j.at = g.tx_at(at)
	j.spot = g.street(_street(i)) if j.kind in ["loop", "dig_in"] else "%s, %s" % [_name(at).capitalize(), g.street(_street(i))]


func _street(i: int) -> int:
	return int(g.tx[int(g.loops[i].tx[0]) * PowerGrid.TX + 9])


## The cabinets between the first switchgear and the open point.
func _side(i: int) -> Array:
	return g.loops[i].tx.slice(0, int(g.loops[i].open)).map(func(q: float) -> int: return int(q))


static func _name(i: int) -> String:
	return "cabinet %d" % (400 + i % 500)


# ================================================================ what every one of them needs

func _gear_at(j: Dictionary) -> Transform3D:
	var q: Array = g.loops[j.loop].gear[0]
	return Transform3D(Basis.looking_at(Vector3(q[3], 0, q[4]), Vector3.UP), Vector3(q[0], q[1], q[2]))


func begin(j: Dictionary) -> void:
	j.ring = _side(j.loop) + [int(g.loops[j.loop].tx[int(g.loops[j.loop].open)])]
	j.lit = []
	var far: int = j.ring.size() - 1
	j.where["gear_door"] = _gear_at(j).origin
	j.where["gear_fuse"] = _gear_at(j).origin
	for n in far + 1:
		for on: String in ["door", "flag", "in", "out", "can", "house"]:
			j.where[on + str(n)] = g.tx_at(j.ring[n])
	call("_begin_" + str(j.kind), j)
	var more: Array[Callable] = []
	if j.kind == "dig_in":
		more = [DigCloseup.pit, DigCloseup.digger.bind(false), DigCloseup.digger.bind(true)]
	GearCloseup.ready([false], true, true, more)


func build(j: Dictionary) -> void:
	var f := _gear_at(j)
	t.thing("gear_door", "Switchgear, %s" % g.loops[j.loop].name, PowerJobs._by(f, Vector3(0, 0.34, -0.85)), Vector3(1.5, 0.36, 0.1))
	t.thing("gear_fuse", "Fuse of the loop", PowerJobs._by(f, Vector3(-0.38, 0.86, -0.90)), Vector3(0.4, 0.5, 0.2))
	for n in j.ring.size():
		var q := jobs._pad_front(j.ring[n])
		var at := jobs._at_tx(j.ring[n])
		t.thing("door%d" % n, _name(j.ring[n]).capitalize(), PowerJobs._by(at, Vector3(0, 0.1 + q.h * 0.14, q.z - 0.03)), Vector3(q.w * 1.7, q.h * 0.22, 0.1))
		t.thing("in%d" % n, "Cable that comes in", PowerJobs._by(at, Vector3(q.w * 0.74, 0.1 + q.h * 0.46, q.z - 0.09)), Vector3(q.w * 0.30, q.h * 0.34, 0.2))
		t.thing("out%d" % n, "Cable that goes on", PowerJobs._by(at, Vector3(q.w * 0.34, 0.1 + q.h * 0.46, q.z - 0.09)), Vector3(q.w * 0.30, q.h * 0.34, 0.2))
		t.thing("flag%d" % n, "Fault indicator", PowerJobs._by(at, Vector3(q.w * 0.74, 0.1 + q.h * 0.84, q.z - 0.05)), Vector3(q.w * 0.30, q.h * 0.24, 0.14))
		t.thing("house%d" % n, "House side", PowerJobs._by(at, Vector3(-q.w * 0.5, 0.1 + q.h * 0.46, q.z - 0.05)), Vector3(q.w * 0.8, q.h * 0.34, 0.14))
		t.thing("can%d" % n, "Transformer", PowerJobs._by(at, Vector3(-q.w * 0.3, 0.1 + q.h * 0.84, q.z - 0.05)), Vector3(q.w * 1.0, q.h * 0.24, 0.14))
	if j.kind == "dig_in":
		_build_pit(j)
	elif j.kind == "car_pad":
		_build_crash(j)


## Whoever sits in the digger, that far back from the hole.
func _driver(j: Dictionary, back: float) -> void:
	t.gone("driver")
	var h := Human.make(4411, "worker")
	t.root.add_child(h)
	h.global_transform = PowerJobs._by(j.dig, Vector3(0, 0.71, 2.82 + back))
	h.sit(10.0)
	t.pieces.driver = h


## Some of the cabinets are back: those that are left stay dark.
func _light(j: Dictionary, back: Array) -> void:
	for i: int in back:
		if i not in j.lit:
			j.lit.append(i)
	var dark: Array = j.dark_pads.filter(func(i: int) -> bool: return i not in j.lit)
	if dark.is_empty():
		jobs._back()
	else:
		jobs._out(j, [], dark)


func _dark(j: Dictionary, pads: Array) -> void:
	j.dark_pads = pads
	jobs._out(j, [], pads)


# ---------------------------------------------------------------- pictures of it

func _elbow(j: Dictionary, n: int, which: String, state: String) -> void:
	var q := jobs._pad_front(j.ring[n])
	var on := state in ["on", "burned"]
	var x: float = q.w * (0.74 if which == "in" else 0.34)
	t.piece("%s%d" % [which, n], (LoopModels.burned if state == "burned" else PowerModels.elbow.bind(on)).bind(q.h * 0.42), PowerJobs._by(jobs._at_tx(j.ring[n]), Vector3(x + (0.0 if on else 0.07), 0.1 + q.h * 0.52, q.z)))
	if state == "tagged":
		t.piece("tag_%s%d" % [which, n], PowerModels.tag, PowerJobs._by(jobs._at_tx(j.ring[n]), Vector3(x, 0.1 + q.h * 0.60, q.z - 0.10)))
	else:
		t.gone("tag_%s%d" % [which, n])


func _open_pad(j: Dictionary, n: int, red := false) -> void:
	var i: int = j.ring[n]
	var q := jobs._pad_front(i)
	t.piece("pad%d" % n, PowerModels.pad_open.bind(jobs._pad_kind(i), true), jobs._at_tx(i))
	jobs.stand_in(i, true)
	_elbow(j, n, "in", "off" if n == j.ring.size() - 1 else ("burned" if j.kind == "elbow" and n == j.bad else "on"))
	_elbow(j, n, "out", "on")
	t.piece("flag%d" % n, PowerModels.flag.bind(red), PowerJobs._by(jobs._at_tx(i), Vector3(q.w * 0.74, 0.1 + q.h * 0.80, q.z - 0.03)))
	t.piece("dial%d" % n, LoopModels.dial.bind(j.kind == "pad_tx" and n == j.bad), PowerJobs._by(jobs._at_tx(i), Vector3(-q.w * 0.3, 0.1 + q.h * 0.84, q.z - 0.04)))


func _shut_pad(n: int) -> void:
	jobs.stand_in(t.active.ring[n], false)
	for q: String in ["pad%d", "flag%d", "in%d", "out%d", "tag_in%d", "tag_out%d", "ground_in%d", "ground_out%d", "ground%d", "dial%d"]:
		t.gone(q % n)


# ---------------------------------------------------------------- acts that come back in every job

## A cabinet is unlocked. `more` may say that it is not needed.
func _unlock(j: Dictionary, n: int, needs: Array, do := "", more := {}) -> Dictionary:
	var nm := _name(j.ring[n])
	return PowerJobs._a("open%d" % n, "door%d" % n, "hands", "Unlock the cabinet", do if do != "" else "Unlock %s and open its doors." % nm, {"needs": needs, "place": nm,
		"why": "A padlock, and a bolt with five sides. The left side is %s volts, the right side goes to the houses." % volts(), "fx": func() -> void: _open_pad(j, n, _red(j, n))}.merged(more, true))


## Whether the fault current went through a cabinet.
func _red(j: Dictionary, n: int) -> bool:
	return j.kind in ["loop", "dig_in", "car_pad"] and n < int(j.bad)


func _lock(j: Dictionary, n: int, needs: Array, more := {}) -> Dictionary:
	var nm := _name(j.ring[n])
	return PowerJobs._a("lock%d" % n, "door%d" % n, "hands", "Close and lock it", "Close and lock %s." % nm, {"needs": needs + ["open%d" % n], "place": nm, "check": "%s locked" % nm.capitalize(),
		"why": "An open one can kill a child.", "fx": func() -> void: _shut_pad(n)}.merged(more, true))


func _gear_open(j: Dictionary, needs: Array) -> Dictionary:
	return PowerJobs._a("gear_open", "gear_door", "hands", "Unlock the switchgear", "Unlock the switchgear at the start of the loop, on %s." % g.loops[j.loop].name, {"needs": needs, "place": "the switchgear",
		"why": "Everything on this side of the loop gets its power through one fuse in here.", "fx": func() -> void:
			t.piece("gear", LoopModels.gear_open, _gear_at(j))
			t.hide_("pad_gear", _gear_at(j).origin)
			t.piece("fuse", LoopModels.fuse.bind(true), PowerJobs._by(_gear_at(j), Vector3(-0.38, 0.86, -0.86)))})


func _gear_lock(needs: Array) -> Dictionary:
	return PowerJobs._a("gear_lock", "gear_door", "hands", "Close and lock it", "Close and lock the switchgear.", {"needs": needs, "place": "the switchgear", "check": "Switchgear locked", "fx": func() -> void:
		t.gone("gear")
		t.game.main.world.set_shown("pad_gear", _gear_at(t.active).origin, true)
		t.gone("fuse")})


## The blown fuse is looked at, taken out and tagged.
func _fuse_out() -> Array:
	return [
		PowerJobs._a("fuse_look", "gear_fuse", "hands", "Look at the fuse", "Look at the fuse of the loop.", {"needs": ["gear_open"], "place": "the switchgear", "say": "It's blown. Something out there took a lot of current.", "know": "The loop's fuse has blown, so the fault is on this side of the open point",
			"why": "A fuse doesn't wear out. If it's gone, something past it failed."}),
		PowerJobs._a("fuse_out", "gear_fuse", "stick", "Take the fuse out and tag it", "Take the blown fuse out with the stick, and hang your tag in its place.", {"needs": ["fuse_look"], "safe": ["ppe"], "harm": [20, "Worked in the switchgear without gloves or suit"], "place": "the switchgear",
			"why": "With your tag there, nobody can put one back in while you're on the cable.", "fx": func() -> void:
				t.gone("fuse")
				t.piece("fuse_tag", PowerModels.tag, PowerJobs._by(t.jobs.loops._gear_at(t.active), Vector3(-0.38, 0.95, -0.92)))})]


func _fuse_in(j: Dictionary, needs: Array, safe: Array, back: Array) -> Dictionary:
	return PowerJobs._a("fuse_in", "gear_fuse", "stick", "Tag off, new fuse in", "Back at the switchgear: take your tag off and put a new fuse in.", {"needs": needs, "safe": safe + ["ppe"], "harm": [30, "Closed in on the bad cable"], "bare": PowerJobs.BARE, "place": "the switchgear", "part": "gear_fuse",
		"check": "New fuse in the switchgear", "say": "It holds. The first houses are back on.", "why": "The bad cable is off at both ends, so there's nothing left to blow it.", "fx": func() -> void:
			t.gone("fuse_tag")
			t.piece("fuse", LoopModels.fuse.bind(false), PowerJobs._by(_gear_at(j), Vector3(-0.38, 0.86, -0.86)))
			_light(j, back)})


func _pull(j: Dictionary, n: int, which: String, needs: Array, do: String, more := {}) -> Dictionary:
	return PowerJobs._a("pull_%s%d" % [which, n], "%s%d" % [which, n], "stick", "Pull the elbow and park it", do, {"needs": needs + ["open%d" % n], "safe": ["ppe"], "harm": [25, "Pulled an elbow without gloves or suit"], "place": _name(j.ring[n]),
		"why": "It's a plug for %s volts. Straight out, in one go, then onto the parking stand beside it." % volts(), "fx": func() -> void: _elbow(j, n, which, "tagged")}.merged(more, true))


func _plug(j: Dictionary, n: int, which: String, needs: Array, safe: Array, do: String, more := {}) -> Dictionary:
	return PowerJobs._a("plug_%s%d" % [which, n], "%s%d" % [which, n], "stick", "Tag off, elbow back on", do, {"needs": needs, "safe": safe + ["ppe"], "harm": [30, "Put the power back on something that wasn't ready"], "bare": PowerJobs.BARE, "place": _name(j.ring[n]),
		"why": "Push it home until it snaps. Half on, it burns.", "fx": func() -> void: _elbow(j, n, which, "on")}.merged(more, true))


## The clearance goes back once the grounds are off and everybody is clear, and not before. Only then may it be made live.
func _clear(needs: Array, what: String, answer: String) -> Dictionary:
	return jobs._call("clear_off", "Call operations: grounds off, everybody clear", "Tell operations %s, the grounds are off and everybody's clear." % what, answer, {"needs": needs, "check": "Operations knew you were clear",
		"why": "Until you say so, they have to think your hands are on it. That goes for you too: nothing goes live before this call."})


func _close_loop(j: Dictionary, needs: Array, safe: Array, back: Array, more := {}) -> Array:
	var n: int = j.ring.size() - 1
	return [_unlock(j, n, needs, "Go to %s, where the loop is left open, and unlock it." % _name(j.ring[n]), {"why": "Every loop has one. The cable from this side is parked there all year, for a day like this."}),
		PowerJobs._a("switch", "in%d" % n, "stick", "Close the open point", "Take the parked elbow and push it home: that closes the loop.", {"needs": ["open%d" % n] + needs, "safe": safe + ["ppe"], "harm": [30, "Closed in on the bad cable"], "bare": PowerJobs.BARE, "place": _name(j.ring[n]),
			"check": "Loop fed from the other end", "why": "Now the power comes around from the other end.", "fx": func() -> void:
				_elbow(j, n, "in", "on")
				if not back.is_empty():
					_light(j, back)}.merged(more, true))]


func _open_loop(j: Dictionary, needs: Array) -> Array:
	var n: int = j.ring.size() - 1
	return [PowerJobs._a("reopen", "in%d" % n, "stick", "Open the loop again", "Back at %s: pull the elbow and park it, the way it was." % _name(j.ring[n]), {"needs": needs, "safe": ["ppe"], "harm": [25, "Pulled an elbow without gloves or suit"], "place": _name(j.ring[n]),
		"check": "Loop open again where it belongs", "why": "Closed all the way around, one fault would put both sides out.", "fx": func() -> void: _elbow(j, n, "in", "off")}),
		_lock(j, n, ["reopen"])]


func _ground(j: Dictionary, n: int, which: String, needs: Array, more := {}) -> Dictionary:
	return PowerJobs._a("ground_%s%d" % [which, n], "%s%d" % [which, n], "stick", "Ground it", "Ground the cable here: the clamp to the cabinet's ground first, then the elbow.", {"needs": needs, "safe": ["ppe"], "harm": PowerJobs.BARE, "place": _name(j.ring[n]),
		"why": "If anybody makes it live by mistake, it goes to ground and not through a person.", "fx": func() -> void: _ground_piece(j, n, which)}).merged(more, true)


func _ground_piece(j: Dictionary, n: int, which: String) -> void:
	var q := jobs._pad_front(j.ring[n])
	t.piece("ground_%s%d" % [which, n], LoopModels.ground.bind(q.h * 0.40), PowerJobs._by(jobs._at_tx(j.ring[n]), Vector3(q.w * (0.74 if which == "in" else 0.34) + 0.07, 0.1 + q.h * 0.52, q.z - 0.17)))


func _dead(j: Dictionary, n: int, on: String, needs: Array, what: String, more := {}) -> Dictionary:
	return PowerJobs._a("test", on, "meter", "Test that it's dead", "Test %s. Is it dead?" % what, {"needs": needs, "safe": ["ppe"], "harm": PowerJobs.BARE, "place": _name(j.ring[n]), "read": "The tester finds its own test source, and nothing here. It's dead", "check": "It was tested dead",
		"why": "Try the tester on its test source, then here, then on the source again. Now you know it's the cable that's dead, and not the tester."}).merged(more, true)


# ================================================================ a cable that failed

## The cabinets to look into, halving what is left each time: from the switchgear, which the fault current went through,
## to the open point, which it did not.
static func path(cabinets: int, bad: int) -> Array:
	var red := -1
	var white := cabinets
	var out := []
	while white - red > 1:
		var mid := (red + white) / 2
		out.append(mid)
		if mid < bad:
			red = mid
		else:
			white = mid
	return out


func _begin_loop(j: Dictionary) -> void:
	var far: int = j.ring.size() - 1
	var b: int = j.bad
	_dark(j, j.ring.slice(0, far))
	var way := path(far, b)
	var found := func() -> bool: return t.did_act("flag%d" % (b - 1)) and t.did_act("flag%d" % b)
	j.acts = [PowerJobs.GEAR, _gear_open(j, [])] + _fuse_out()
	for n: int in way + range(far).filter(func(q: int) -> bool: return q not in way):
		var more := {}
		# Whoever knows already where it is need not look any further.
		if n not in [b - 1, b]:
			more.maybe = found if n in way else true
		var red := _red(j, n)
		j.acts += [_unlock(j, n, ["fuse_look"], ("Now look into a cabinet about half way along: %s." if n == way[0] else "Next, halve what's left: %s.") % _name(j.ring[n]), more),
			PowerJobs._a("flag%d" % n, "flag%d" % n, "hands", "Look at the fault indicator", "Look at the little window on the cable that comes in.", {"needs": ["open%d" % n], "place": _name(j.ring[n]),
				"say": "RED. The fault current went through here." if red else "White. Nothing went through here.", "know": "%s is %s" % [_name(j.ring[n]).capitalize(), "red: the fault is farther on" if red else "white: the fault is back toward the fuse"],
				"why": "It flips to red when a fault's worth of current goes through. Red means farther on, white means behind you."}.merged(more, true))]
	j.acts += _cut_out(j, ["flag%d" % (b - 1), "flag%d" % b])
	j.acts.append(_gear_lock(["fuse_in"]))
	for n in far:
		j.acts.append(_lock(j, n, ["ground_out%d" % n] if n == b - 1 else (["ground_in%d" % n] if n == b else []), {} if n in [b - 1, b] else {"maybe": func() -> bool: return not t.did_act("open%d" % n)}))
	j.acts.append(_lock(j, far, ["switch"]))
	j.acts.append(jobs._call("tell", "Call operations: send the dig crew", "Tell operations which cable is bad, and where the loop is open now.", "Operations: got it on the map. The dig crew comes tomorrow, and everybody has power until then.",
		{"needs": ["fuse_in", "switch", "lock%d" % (b - 1), "lock%d" % b], "check": "Dig crew ordered"}))


## The bad cable comes off at both ends, dead and grounded, and everybody else gets their power back.
func _cut_out(j: Dictionary, needs: Array) -> Array:
	var b: int = j.bad
	var far: int = j.ring.size() - 1
	var a := _name(j.ring[b - 1])
	var c := _name(j.ring[b])
	var off := ["pull_out%d" % (b - 1), "pull_in%d" % b]
	return [
		jobs._call("ask", "Call operations: the cable between the two", "Tell operations which cable is bad, and ask for the clearance.", "Operations: agreed, the cable from %s to %s. The clearance is yours." % [a, c], {"needs": needs + ["fuse_out"], "check": "Operations gave you the clearance"}),
		_pull(j, b, "in", ["ask"], "At %s, pull the elbow of the cable that comes in. Park it and tag it." % c),
		_pull(j, b - 1, "out", ["ask"], "At %s, pull the elbow of the cable that goes on. Park it and tag it." % a, {"check": "The bad cable is off at both ends and tagged"}),
		_dead(j, b - 1, "out%d" % (b - 1), off, "the cable you just took off", {"read": "The tester finds its own test source, and nothing on the cable. It's dead"}),
		_ground(j, b - 1, "out", ["test"]),
		_ground(j, b, "in", ["test"], {"do": "Do the same at the other end, %s." % c, "check": "Grounded at both ends"}),
	] + _close_loop(j, ["ask"], off, j.ring.slice(b, far), {"say": "The street lights come on beyond the bad cable."}) + [
		_fuse_in(j, ["fuse_out", "ask"], off, j.ring.slice(0, b))]


# ================================================================ an elbow that burned

func _begin_elbow(j: Dictionary) -> void:
	var b: int = j.bad
	var far: int = j.ring.size() - 1
	var nm := _name(j.ring[b])
	j.dark_pads = []
	j.acts = [PowerJobs.GEAR, _unlock(j, b, [], "Unlock %s and open its doors." % nm, {"safe": ["ppe"], "harm": [20, "Opened a cabinet that was arcing without gloves or suit"]}),
		PowerJobs._a("see", "flag%d" % b, "hands", "Look at the elbows", "Keep your distance and look at the two elbows.", {"needs": ["open%d" % b], "place": nm, "say": "The one on the left is black and hissing.", "know": "The elbow of the cable that comes in has burned", "why": "Water or dirt got in. A little current creeps along the rubber until it burns a path."}),
		jobs._call("ask", "Call operations: this cabinet has to come out", "Tell operations what you found, and ask to take the cabinet out of the loop.", "Operations: go ahead. Close the loop first, then take it out at the cabinets on either side.", {"needs": ["see"], "check": "Operations gave you the clearance"})]
	j.acts += _close_loop(j, ["ask"], [], [], {"why": "With both ends feeding it, you can cut out one cabinet and nobody else goes dark."})
	j.acts += [_unlock(j, b - 1, ["ask"]), _unlock(j, b + 1, ["ask"]) if b + 1 < far else {},
		_pull(j, b - 1, "out", ["switch"], "At %s, pull the elbow of the cable to the bad one. Park it and tag it." % _name(j.ring[b - 1])),
		_pull(j, b + 1, "in", ["switch"], "At %s, pull the elbow of the cable that comes from it. Park it and tag it." % _name(j.ring[b + 1]), {"check": "Dead from both sides, and tagged", "say": "The houses at %s are dark. Only them." % nm, "fx": func() -> void:
			_elbow(j, b + 1, "in", "tagged")
			_dark(j, [j.ring[b]])}),
		_dead(j, b, "in%d" % b, ["pull_out%d" % (b - 1), "pull_in%d" % (b + 1)], "the burned elbow, back at %s" % nm),
		_ground(j, b, "in", ["test"], {"check": "It was grounded"}),
		PowerJobs._a("mend", "in%d" % b, "hold", "Change the elbow", "Cut the burned elbow off, strip the cable back to clean copper and fit the new one.", {"needs": ["ask"], "safe": ["test", "ground_in%d" % b, "ppe"], "harm": PowerJobs.LIVE, "bare": PowerJobs.BARE, "place": nm, "part": "elbow", "check": "New elbow on",
			"why": "Clean hands and a little grease. One hair of dirt under the rubber, and you'll be back next summer.", "fx": func() -> void: _elbow(j, b, "in", "on")}),
		PowerJobs._a("unground", "in%d" % b, "stick", "Take the ground off", "Take the ground off: the elbow first, the cabinet's end last.", {"needs": ["mend"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": nm, "check": "Ground off", "fx": func() -> void: t.gone("ground_in%d" % b)}),
		_clear(["unground"], "the elbow's new", "Operations: all clear at %s. Go ahead and bring it back." % nm),
		_plug(j, b + 1, "in", ["pull_in%d" % (b + 1)], ["mend", "unground", "clear_off"], "Put the elbow at %s back on." % _name(j.ring[b + 1]), {"say": "The houses are back on.", "check": "The houses have power", "fx": func() -> void:
			_elbow(j, b + 1, "in", "on")
			_light(j, [j.ring[b]])}),
		_plug(j, b - 1, "out", ["pull_out%d" % (b - 1)], ["mend", "unground", "clear_off"], "And the one at %s." % _name(j.ring[b - 1])),
	] + _open_loop(j, ["plug_in%d" % (b + 1), "plug_out%d" % (b - 1)])
	j.acts += [_lock(j, b + 1, ["plug_in%d" % (b + 1)]), _lock(j, b, ["plug_in%d" % (b + 1)]), _lock(j, b - 1, ["plug_out%d" % (b - 1)]),
		jobs._call("tell", "Call operations: the loop is back to normal", "Tell operations it's mended, and that the loop is open where it was.", "Operations: thanks. The loop is back to normal.", {"needs": ["reopen"], "skip": [4, "Never told operations"]})]
	j.acts = j.acts.filter(func(a: Dictionary) -> bool: return not a.is_empty())


# ================================================================ a transformer that got too hot

func _begin_pad_tx(j: Dictionary) -> void:
	var b: int = j.bad
	var nm := _name(j.ring[b])
	var off := ["pull_in%d" % b, "pull_out%d" % b]
	_dark(j, [j.ring[b]])
	j.acts = [PowerJobs.GEAR, _unlock(j, b, []),
		PowerJobs._a("hot", "can%d" % b, "hands", "Read the gauge", "Read the temperature gauge, and its red pointer.", {"needs": ["open%d" % b], "place": nm, "say": "205 °F now, and the red pointer stopped at 290.", "know": "The oil had been at 290 °F", "why": "The red pointer stays at the hottest it ever got. Every air conditioner on the street hangs on this one."}),
		jobs._call("ask", "Call operations: the transformer has to come out", "Tell operations what you found, and ask to take it out of the loop.", "Operations: go ahead. Close the loop first, so the ones past you stay on. A bigger one is on your truck.", {"needs": ["hot"], "check": "Operations gave you the clearance"})]
	j.acts += _close_loop(j, ["ask"], [], [], {"why": "You're about to cut the loop at this cabinet. Now the houses past it get their power from the other end."})
	j.acts += [
		_pull(j, b, "in", ["switch"], "Back at %s, pull the elbow of the cable that comes in. Park it and tag it." % nm),
		_pull(j, b, "out", ["switch"], "Now the one of the cable that goes on.", {"check": "Off at both sides and tagged"}),
		PowerJobs._a("apart", "house%d" % b, "hold", "Take the house cables off", "Take the house cables off and cap them.", {"needs": off, "safe": ["ppe"], "harm": [25, "Handled house wires without gloves"], "place": nm, "why": "Somebody here has a generator running. Through this transformer, its 240 volts come out the other side as %s." % volts()}),
		_dead(j, b, "can%d" % b, off, "the transformer", {"read": "The tester finds its own test source, and nothing on the transformer. It's dead"}),
		PowerJobs._a("ohms", "can%d" % b, "meter", "Test the windings", "It's dead and cut loose. Now test the windings.", {"needs": ["apart", "test"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": nm, "read": "0.2 ohms, where there should be 30. The winding is burned through", "know": "The winding is shorted: 0.2 ohms", "skip": [6, "Changed the transformer without testing it"]}),
		PowerJobs._a("ground%d" % b, "can%d" % b, "stick", "Ground it", "Ground the transformer: the clamp to the cabinet's ground first.", {"needs": ["test"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": nm, "check": "It was grounded", "fx": func() -> void:
			var q := jobs._pad_front(j.ring[b])
			t.piece("ground%d" % b, LoopModels.ground.bind(q.h * 0.6), PowerJobs._by(jobs._at_tx(j.ring[b]), Vector3(-0.02, 0.1 + q.h * 0.75, q.z - 0.05)))}),
		PowerJobs._a("swap", "can%d" % b, "hold", "Change the transformer", "Unbolt it, swing it off its pad with the truck's winch, and set the bigger one down in its place.", {"needs": ["ask"], "safe": off + ["apart", "test", "ground%d" % b, "ppe"], "harm": PowerJobs.LIVE, "bare": PowerJobs.BARE, "place": nm, "part": "pad_can", "check": "New transformer on the pad",
			"why": "It weighs half a ton with its oil. Keep your feet out from under it.", "fx": func() -> void: t.gone("ground%d" % b)}),
		PowerJobs._a("join", "house%d" % b, "hold", "Connect the house cables", "Connect the house cables again: the neutral first.", {"needs": ["swap"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": nm, "check": "House cables connected"}),
		_clear(["join"], "the new one's on its pad", "Operations: all clear at %s. Go ahead and bring it back." % nm),
		_plug(j, b, "in", ["pull_in%d" % b], ["swap", "join", "clear_off"], "Put the elbow of the cable that comes in back on.", {"check": "The houses have power", "say": "A hum, and the air conditioners start up again.", "fx": func() -> void:
			_elbow(j, b, "in", "on")
			_light(j, [j.ring[b]])}),
		_plug(j, b, "out", ["pull_out%d" % b], ["swap", "join", "clear_off"], "And the other one."),
		PowerJobs._a("volts", "house%d" % b, "meter", "Measure the house side", "Measure what the houses are getting.", {"needs": ["plug_in%d" % b], "safe": ["ppe"], "harm": [12, "Measured live wires without gloves"], "place": nm, "read": "121 V and 121 V, 242 V across. Good", "check": "House voltage measured"}),
	] + _open_loop(j, ["plug_in%d" % b, "plug_out%d" % b])
	j.acts += [_lock(j, b, ["volts", "plug_out%d" % b]),
		jobs._call("tell", "Call operations: power is back", "Tell operations they're back on, and which size stands there now.", "Operations: customers restored. The new size is on the map.", {"needs": ["reopen"], "skip": [4, "Never told operations"]})]


# ================================================================ a digger in the cable

func _begin_dig_in(j: Dictionary) -> void:
	var b: int = j.bad
	var far: int = j.ring.size() - 1
	var a := _name(j.ring[b - 1])
	var c := _name(j.ring[b])
	_dark(j, j.ring.slice(0, far))
	j.pit = g.tx_at(j.ring[b - 1]).lerp(g.tx_at(j.ring[b]), 0.5)
	j.where.digger = j.pit
	j.where.cable = j.pit
	j.acts = [PowerJobs.GEAR,
		PowerJobs._a("back", "digger", "look", "Talk to the operator", "Tell the operator to stay in his seat, and everybody else to stay back.", {"place": "the digger", "say": "\"Okay, okay. I'm not touching anything.\"", "check": "Everybody kept clear", "why": "The digger may be live, and so may the ground around it. In his seat he's safe, as long as he doesn't step down.", "fx": func() -> void: t.piece("barrier", PowerModels.barrier, j.dig)}),
		_gear_open(j, ["back"])] + _fuse_out() + [
		_unlock(j, b - 1, ["fuse_out"], "Now the cabinets on either side of the hole. First %s." % a), _unlock(j, b, ["fuse_out"], "Then %s." % c)] + _cut_out(j, ["back", "open%d" % (b - 1), "open%d" % b]) + [
		PowerJobs._a("clear", "digger", "look", "Wave the digger out", "It's dead and grounded. Have the operator lift his bucket and back out.", {"needs": ["ground_out%d" % (b - 1), "ground_in%d" % b], "place": "the digger", "say": "\"Thanks. My legs are shaking.\"", "fx": func() -> void:
			t.piece("digger", LoopModels.digger.bind(true), j.dig * Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.3)))
			_driver(j, 1.3)}),
		PowerJobs._a("splice", "cable", "hold", "Splice the cable", "Cut out the torn piece and splice a new one in.", {"needs": ["clear"], "safe": ["test", "ppe"], "harm": PowerJobs.LIVE, "bare": PowerJobs.BARE, "place": "the hole", "part": "cable_splice", "check": "Cable spliced", "why": "Two splices and a length of new cable, with the ground wires joined on the outside.", "fx": func() -> void: t.piece("cable", LoopModels.cable.bind(true), j.dig)}),
		PowerJobs._a("off_a", "out%d" % (b - 1), "stick", "Take the ground off", "Take the ground off at %s: the elbow first, the cabinet's end last." % a, {"needs": ["splice"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": a, "fx": func() -> void: t.gone("ground_out%d" % (b - 1))}),
		PowerJobs._a("off_b", "in%d" % b, "stick", "Take the ground off", "And at %s." % c, {"needs": ["splice"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": c, "check": "Grounds off", "fx": func() -> void: t.gone("ground_in%d" % b)}),
		_clear(["off_a", "off_b"], "the cable's spliced", "Operations: all clear on that cable. Go ahead and put it back in."),
		_plug(j, b, "in", ["splice"], ["off_a", "off_b", "clear_off"], "Put the elbow at %s back on." % c),
		_plug(j, b - 1, "out", ["splice"], ["off_a", "off_b", "clear_off"], "Then the one at %s." % a, {"check": "The cable is back in the loop"}),
	] + _open_loop(j, ["plug_in%d" % b, "plug_out%d" % (b - 1), "fuse_in"])
	j.acts += [_lock(j, b, ["plug_in%d" % b]), _lock(j, b - 1, ["plug_out%d" % (b - 1)]), _gear_lock(["fuse_in"]),
		jobs._call("tell", "Call operations: the loop is back to normal", "Tell operations the loop is whole, and open where it was.", "Operations: thanks. I'll have a word with that contractor about calling 811.", {"needs": ["reopen"], "skip": [4, "Never told operations"]})]


func _build_pit(j: Dictionary) -> void:
	var a: Vector3 = g.tx_at(j.ring[int(j.bad) - 1])
	var way: Vector3 = (g.tx_at(j.ring[int(j.bad)]) - a).normalized()
	# Behind the cabinets' line, off the sidewalk and out of the way of whoever walks there.
	var at := jobs._open_ground(j.pit - g.tx_front(j.ring[int(j.bad)]) * 0.6, way)
	j.dig = Transform3D(Basis.looking_at(g.tx_front(j.ring[int(j.bad)]), Vector3.UP), at)
	t.piece("pit", LoopModels.pit, j.dig)
	t.piece("cable", LoopModels.cable.bind(false), j.dig)
	t.piece("digger", LoopModels.digger.bind(false), j.dig)
	_driver(j, 0.0)
	t.thing("digger", "Digger", PowerJobs._by(j.dig, Vector3(0, 1.4, 2.6)), Vector3(1.6, 1.6, 1.8), false, {"far": true, "arm": 6.0})
	t.thing("cable", "Torn cable", PowerJobs._by(j.dig, Vector3(0, 0.15, 0)), Vector3(1.5, 0.5, 0.9), false, {"arm": 3.0})


# ================================================================ a car in a cabinet

## The cabinet in the middle is taken out of the loop from the ones on either side: nobody touches it before it is dead.
func _begin_car_pad(j: Dictionary) -> void:
	var b: int = j.bad
	var far: int = j.ring.size() - 1
	var a := _name(j.ring[b - 1])
	var c := _name(j.ring[b + 1])
	var nm := _name(j.ring[b])
	var off := ["pull_out%d" % (b - 1), "pull_in%d" % (b + 1)]
	var hurt := ["ground_out%d" % (b - 1), "ground_in%d" % (b + 1)]
	_dark(j, j.ring.slice(0, far))
	j.where.car = g.tx_at(j.ring[b])
	j.where.people = g.tx_at(j.ring[b])
	j.acts = [PowerJobs.GEAR,
		PowerJobs._a("see", "car", "look", "Look, and keep away", "Look at the car from here. Don't go near it.", {"place": nm, "say": "The driver nods. Hands in the lap, feet on the mat.", "know": "The driver is OK, and has to stay in the car", "why": "The car may be live, and so may the ground around it. Inside, nothing happens to anybody."}),
		PowerJobs._a("back", "people", "hands", "Set up the barrier", "Set up the barrier, and keep everybody behind it.", {"needs": ["see"], "place": nm, "check": "People kept back", "fx": func() -> void: t.piece("barrier", PowerModels.barrier, j.barrier)}),
		_gear_open(j, ["see"])] + _fuse_out() + [
		jobs._call("ask", "Call operations: a car in a cabinet", "Tell operations which cabinet was hit, and ask for the clearance on both cables to it.", "Operations: agreed, everything between %s and %s. The clearance is yours." % [a, c], {"needs": ["fuse_out"], "check": "Operations gave you the clearance"}),
		_unlock(j, b - 1, ["ask"], "Leave the broken one alone, and work from the cabinets on either side. First %s." % a),
		_pull(j, b - 1, "out", ["ask"], "Pull the elbow of the cable that goes on to the broken one. Park it and tag it."),
		_dead(j, b - 1, "out%d" % (b - 1), [off[0]], "the cable to the broken cabinet"),
		_ground(j, b - 1, "out", ["test"]),
		_unlock(j, b + 1, ["ask"], "Now the other side, %s." % c),
		_pull(j, b + 1, "in", ["ask"], "Pull the elbow of the cable that comes in. Park it and tag it.", {"check": "Off at both sides and tagged"}),
		_dead(j, b + 1, "in%d" % (b + 1), [off[1]], "this one too", {"id": "test2"}),
		_ground(j, b + 1, "in", ["test2"], {"check": "Grounded on both sides"}),
		jobs._call("free", "Tell the firefighters: it's dead", "Tell the firefighters they can get the driver out.", Maps.yours("Engine") + ": thank you. He's out, and walking.", {"needs": ["see"], "safe": hurt + ["test", "test2"], "harm": [PowerTrade.SHOCK, "Sent firefighters to a cabinet that wasn't proven dead"], "who": Maps.yours("Engine") + ", on the scene", "check": "The driver is out", "why": "A blown fuse isn't proof. A cable can still be fed from the other end.", "fx": func() -> void: t.gone("car")}),
	] + _close_loop(j, ["free"], off, j.ring.slice(b + 1, far), {"say": "The houses past the broken cabinet come back on."}) + [
		_fuse_in(j, ["fuse_out", "free"], off, j.ring.slice(0, b)),
		PowerJobs._a("swap", "wreck", "hold", "Change the transformer", "Lift the wreck off with the truck's winch, soak up the oil, and set a new transformer on the pad.", {"needs": ["free"], "safe": hurt + ["ppe"], "harm": PowerJobs.LIVE, "bare": PowerJobs.BARE, "place": nm, "part": "pad_can", "check": "New transformer on the pad", "why": "Its cables are long enough to reach. Look them over before they go back on.", "fx": func() -> void:
			t.gone("wreck")
			t.game.main.world.set_shown("pad_one", g.tx_at(j.ring[b]), true)}),
		PowerJobs._a("join", "wreck", "hold", "Connect it", "Put its own two elbows and the house cables on, the neutral first, and lock it.", {"needs": ["swap"], "safe": hurt + ["ppe"], "harm": PowerJobs.LIVE, "bare": PowerJobs.BARE, "place": nm, "check": "New one connected and locked"}),
		PowerJobs._a("off_a", "out%d" % (b - 1), "stick", "Take the ground off", "Take the ground off at %s: the elbow first, the cabinet's end last." % a, {"needs": ["join"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": a, "fx": func() -> void: t.gone("ground_out%d" % (b - 1))}),
		PowerJobs._a("off_b", "in%d" % (b + 1), "stick", "Take the ground off", "And at %s." % c, {"needs": ["join"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": c, "check": "Grounds off", "fx": func() -> void: t.gone("ground_in%d" % (b + 1))}),
		_clear(["off_a", "off_b"], "the new one's on its pad", "Operations: all clear at %s. Go ahead and bring it back." % nm),
		_plug(j, b + 1, "in", [off[1]], ["join", "off_a", "off_b", "clear_off"], "Put the elbow at %s back on." % c, {"check": "Everybody has power", "say": "A hum from the new one, and the last houses come on.", "fx": func() -> void:
			_elbow(j, b + 1, "in", "on")
			_light(j, [j.ring[b]])}),
		_plug(j, b - 1, "out", [off[0]], ["join", "off_a", "off_b", "clear_off"], "Then the one at %s." % a, {"check": "The cabinet is back in the loop"}),
	] + _open_loop(j, ["plug_in%d" % (b + 1), "plug_out%d" % (b - 1), "fuse_in"])
	j.acts += [_lock(j, b + 1, ["plug_in%d" % (b + 1)]), _lock(j, b - 1, ["plug_out%d" % (b - 1)]), _gear_lock(["fuse_in"]),
		jobs._call("tell", "Call operations: the loop is back to normal", "Tell operations the loop is whole, and that there's a new cabinet in it.", "Operations: thanks. I'll ask for a steel post in front of that one.", {"needs": ["reopen"], "skip": [4, "Never told operations"]})]


func _build_crash(j: Dictionary) -> void:
	var b: int = j.bad
	var f := jobs._at_tx(j.ring[b])
	t.hide_("pad_one", f.origin)
	# Shoved back and tipped, with its doors sprung.
	t.piece("wreck", PowerModels.pad_open.bind(false, false, true), f * Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -0.22), Vector3(0.1, 0.02, 0.55)))
	var car := MeshInstance3D.new()
	car.mesh = Vehicles.mesh("sedan")
	t.root.add_child(car)
	car.global_transform = Transform3D(f.basis * Basis(Vector3.UP, PI + 0.5), t.ground(f * Vector3(-0.9, 0.5, -2.6)))
	t.pieces.car = car
	j.barrier = Transform3D(Basis.looking_at(f.basis.x, Vector3.UP), t.ground(f * Vector3(6.0, 0.5, -0.4)))
	t.thing("car", "Car in the cabinet", PowerJobs._by(car.global_transform, Vector3(0, 0.8, 0)), Vector3(1.9, 1.5, 4.4), false, {"far": true})
	t.thing("people", "Sidewalk", PowerJobs._by(j.barrier, Vector3(0, 0.7, 0)), Vector3(1.0, 1.2, 0.8), false, {"arm": 3.2})
	t.thing("wreck", "%s, off its pad" % _name(j.ring[b]).capitalize(), PowerJobs._by(f, Vector3(0, 0.45, 0.2)), Vector3(1.0, 0.8, 0.9), false, {"arm": 3.4})
