class_name SignalSite
extends RefCounted
## One signalized intersection: its design from the map, its controller and cabinet, and which
## lamps in the street are lit. Exists from the start for every signal on the map; ticked fully
## near the player and caught up when they come back.

const FT := 0.3048
## Section layouts, top to bottom: [shape, colour], and the circuit each hangs on.
const ARROW_CH := {1: 13, 3: 14, 5: 15, 7: 16}

var d: Dictionary
var id := 0
var at := Vector3.ZERO
var ctl := Controller.new()
var cab: Cabinet
var approaches: Array = []
## Lamps: one entry per lamp in the street. {head, section, circuit, bad ("", "dead", "dim", "few" or "part"
## of its LEDs out: see LampKind.gone)}.
var lamps: Array[Dictionary] = []
var head_lamps: Array = []          # by head: indices into lamps
var ped_lamps: Array = []           # by pedestrian head: [hand, walk]
var fallen := {}                    # pole index -> {way, stage, torn: the two wires that touch}
var turned := {}                    # head index -> radians it has been knocked round
var stuck_button := {}              # pedestrian head index -> "dead", "stuck" or "wire", where the wire to it has come apart
var unhooked := {}                  # pedestrian head index -> true where somebody has taken the wire off its button
var pressed := {}                   # pedestrian head index -> seconds its contact stays closed yet
var bad_splice := -1                # a pole whose handhole holds a splice gone bad
var evp := {}                       # through phase -> the pole whose arm carries its emergency vehicle detector
var evp_seen := {}                  # through phase -> seconds a detector goes on seeing an emitter
var tsp_seen := {}                  # through phase -> seconds a late bus goes on asking for priority
var aps := {}                       # pedestrian head index -> true where a button that speaks has been put in since
# By phase, when somebody last pressed while its walk was on. As long from the start as it ever gets: this is sent to the others.
var _again: Array[float] = [-99.0, -99.0, -99.0, -99.0, -99.0, -99.0, -99.0, -99.0, -99.0]
var sent_for := {}                  # through phase -> seconds for which the dispatch center goes on asking for its green
var evp_bad := {}                   # through phase -> "stuck" or "out"
var sees := "loop"                  # how it sees traffic: see Sensors
var sensors: Array[Dictionary] = [] # the devices that do it, where it is not wire in the road
var rail := {}                      # the level crossing it is tied to: {call, down, ...}
var by_phase: Array[int] = []       # loops brought in by phase, a card to each: the phases in the order of their cards
var card_lights: Array = []         # the detectors behind each light of the detector rack
var cars_waiting := 0
var visited := false
var awake := false
var catch_up := 0
var leds := {}                      # lamps that were bulbs and have been changed for LEDs
var broken := {}                    # heads that are broken or being taken down, see HeadSwap: {what, part, stage}
var fresh := {}                     # and new ones that have been hung since: {type, body, plate, off, wires}
var renew := {}                     # the set of new heads that was ordered for it, see Renewal: {body, plate, wait}
var beside := {}                    # new heads that hang next to the old ones: {type, body, plate, stage}
var masts := {}                     # new mast arms, see MastWork: {stage, finish, wait, up}
var raising := {}                   # pole index -> how far it is in the visit that is on
var crane := []                     # where the crane truck stands, and which way it faces: [x, y, z, yaw]
var strips := {}                    # plain backplates that get a reflective border, see Strips
var losing := {}                    # a lamp whose LEDs have begun to go, and nobody has been asked about yet -> how many, 1 to 5
var filed := {}                     # pattern number -> the plan a timing study put on file
var dusty := true                   # the filter in the door wants changing
var notes: Array = []               # the log book in the door pouch
var _good := PackedByteArray()      # by circuit: 1 where a lamp of it works
var _good_at := -1.0                # when that was worked out


func _init(design: Dictionary, now: float) -> void:
	d = design
	id = int(d.id)
	_good.resize(51)
	at = Vector3(d.p[0], d.p[1], d.p[2])
	approaches = d.approaches
	cab = Cabinet.new(ctl)
	cab.family = "332" if d.cabinet.kind in ["rack_332", "rack_west"] else "nema"
	# Every rack cabinet takes the rack unit, and so do some large shelf cabinets that have been changed over.
	cab.unit_kind = "rack" if cab.family == "332" or (d.cabinet.kind == "nema_p" and id % 5 == 2) else "shelf"
	if d.cabinet.has("bbs"):
		if d.cabinet.bbs:
			# Batteries that carry it for two hours at the least when they are good.
			var cap := 60.0 * (120 + (id * 17) % 61)
			cab.battery = {"cap": cap, "left": cap}
	elif id % 3 == 1:
		# One in three has a battery cabinet. The batteries are of every age.
		var cap := 60.0 * (14 + (id * 13) % 32)
		cab.battery = {"cap": cap, "left": cap}
	for pi in d.poles.size():
		if "evp" in d.poles[pi].extras:
			for a: Dictionary in d.poles[pi].arms:
				evp[int(a.phase)] = pi
	if d.has("rail"):
		rail = {"call": false, "x": int(d.rail.x)}
		# A signal tied to a railroad has to go on through a power cut.
		var cap := 60.0 * (150 + id % 90)
		cab.battery = {"cap": cap, "left": cap}
	Sensors.fit(self)
	program()
	# Its bicycle faces are heads like the others, on a channel of their own.
	if d.has("bike") and not d.heads.any(func(q: Dictionary) -> bool: return is_bike(q)):
		for b: Dictionary in d.bikes:
			d.heads.append({"type": "bike%d" % int(b.size), "phase": 2, "thru": 2, "leg": b.leg, "h": b.h, "mount": "post", "pole": b.pole, "y": b.y, "ch": ctl.prog.bike_ch})
	_wire()
	ctl.clock = now


## The timing sheet on file, over whatever is in the unit.
func reload_program() -> void:
	ctl.prog = Controller.blank()
	program()
	ctl.clock_error = 0.0
	ctl.flash_input = false


## The database as an engineer would have set it for this place.
func program() -> void:
	var p := ctl.prog
	p.name = d.name
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919
	for k: String in d.phases:
		var q := int(k)
		var ph: Dictionary = d.phases[k]
		p.in_use[q] = true
		p.min_green[q] = float(ph.minGreen)
		p.passage[q] = float(ph.passage)
		p.max1[q] = float(ph.max1)
		p.max2[q] = float(ph.max1) + 10.0
		p.speed[q] = float(ph.get("v85", ph.mph + 7))
		p.width_ft[q] = float(ph.get("width", 0))
		p.yellow[q] = maxf(float(ph.yellow), Controller.ite_yellow(p.speed[q]))
		p.red[q] = maxf(float(ph.red), Controller.ite_red(p.speed[q], p.width_ft[q]) if p.width_ft[q] > 0 else 0.0)
		p.recall[q] = ph.recall == "min"
		p.lock[q] = false
		if ph.get("mode", "") == "fya":
			p.fya[q] = 1
		if ph.has("walk"):
			p.ped_use[q] = true
			p.walk[q] = float(ph.walk)
			p.ped_clear[q] = float(ph.fdw)
		p.adv_walk[q] = float(ph.get("lead", 0.0))
	for c: Dictionary in d.crosswalks:
		var q := int(c.phase)
		p.crossing_ft[q] = maxf(p.crossing_ft[q], c.len / FT)
	for q: int in Controller.PEDS:
		if p.ped_use[q]:
			p.ped_clear[q] = maxf(p.ped_clear[q], ceilf(p.crossing_ft[q] / 3.5))
			if d.district in ["downtown"]:
				p.ped_recall[q] = true
			p.rest_walk[q] = q in [2, 6]
	# Phases on one street change together or not at all when they share a barrier.
	for pair: Array in [[2, 6], [4, 8]]:
		if p.in_use[pair[0]] and p.in_use[pair[1]]:
			for k: String in ["yellow", "red"]:
				var v := maxf(p[k][pair[0]], p[k][pair[1]])
				p[k][pair[0]] = v
				p[k][pair[1]] = v
	for a: Dictionary in approaches:
		if a.get("stem", "") == "arrows":
			p.fya[3] = 1     # the stem's flashing arrows, on the overlap of a left phase that is not used
		if int(a.leftPhase) > 0 and a.left != "protected":
			p.no_backup[int(a.leftPhase)] = true
		if "L" in a.moves and a.left not in ["protected", "none"] and int(a.phase) in [2, 4, 6, 8]:
			# Drivers turning left here on a plain green are trapped if their light goes yellow for the
			# left turn that shares their ring while the other direction stays green.
			p.no_backup[int(a.phase) - 1] = true
	if Hybrid.is_one(d):
		p.hybrid = d.hybrid.duplicate()
		p.crossing_ft[Hybrid.PEOPLE] = maxf(p.crossing_ft[Hybrid.PEOPLE], 1.0)
		p.ped_recall[Hybrid.PEOPLE] = false
	var all_red: bool = rng.randf() < 0.25 or d.style == "post"
	for q in range(1, 9):
		p.flash_color[q] = 2 if q in [2, 6] and not all_red else 1
	for k: String in d.phases:
		p.bike_need[int(k)] = float(d.phases[k].get("bikeMin", 0.0))
	if d.has("bike"):
		p.bike = d.bike.parents.map(func(q: float) -> int: return int(q))
		p.bike_ch = [16, 15, 14, 13].filter(func(c: int) -> bool: return not p.fya[(c - 13) * 2 + 1])[0]
		for q: int in p.bike:
			p.bike_need[q] = maxf(p.bike_need[q], d.bike.min)
	p.bike_min = p.bike_need.map(func(v: float) -> float: return ceilf(v))
	if d.has("rail"):
		p.rail_phase = int(d.rail.phase)
		p.rail_green = float(d.rail.green)
		p.rail_need = p.rail_green
		p.rail_omit = d.rail.omit.duplicate()
	if d.coordinated:
		_plans(rng)
	ctl.detectors.clear()
	for a: Dictionary in approaches:
		for det: Dictionary in a.detectors:
			ctl.detectors.append({"phase": int(det.phase), "delay": float(det.delay), "extend": 0.0, "mode": det.mode, "on": false, "failed": false, "t_on": 0.0, "t_off": 9.0, "holding": false, "lane": int(det.lane), "at": float(det.at), "len": float(det.len), "approach": approaches.find(a)})
			ctl.detectors[-1].sensor = Sensors.of(self, ctl.detectors[-1])
	_sort_cards()


## The detectors behind each light of the detector rack, two lights to a card. One card that serves the whole
## junction has a light for each phase instead.
func _sort_cards() -> void:
	card_lights = []
	for i in 16:
		card_lights.append([])
	by_phase.clear()
	if sees == "loop" and d.cabinet.kind == "rack_west":
		for q: Dictionary in ctl.detectors:
			if q.phase not in by_phase:
				by_phase.append(q.phase)
		by_phase.sort()
	for i in ctl.detectors.size():
		var q: Dictionary = ctl.detectors[i]
		if not by_phase.is_empty():
			card_lights[light_of(i) - 1].append(i)
		elif sees == "loop":
			if i < 16:
				card_lights[i].append(i)
		elif sees in ["fisheye", "puck"]:
			card_lights[q.phase - 1].append(i)
		else:
			card_lights[(sensors[q.sensor].card - 1) * 2 + (0 if q.phase == sensors[q.sensor].phase else 1)].append(i)


## How many of its detectors come in through the cards. A card has two lights: with sixteen loops they are all used, unless
## the loops of a phase are tied together.
func carded() -> int:
	return ctl.detectors.size() if sees != "loop" or not by_phase.is_empty() else mini(16, ctl.detectors.size())


## Which light of the input file a loop works, from 1. Tied together by phase, those at the stop line have the upper light
## of its card and those up the road the lower.
func light_of(i: int) -> int:
	if by_phase.is_empty():
		return i + 1
	return by_phase.find(int(ctl.detectors[i].phase)) * 2 + (2 if ctl.detectors[i].mode == "pulse" else 1)


## The card a detector comes in through.
func card_of(i: int) -> int:
	var q: Dictionary = ctl.detectors[i]
	if not by_phase.is_empty():
		return by_phase.find(int(q.phase)) + 1
	return mini(8, i / 2 + 1) if q.sensor < 0 else int(sensors[q.sensor].card)


func cards_n() -> int:
	if not by_phase.is_empty():
		return by_phase.size()
	return clampi(ceili(ctl.detectors.size() / 2.0), 0, 8) if sees == "loop" else mini(8, sensors.size())


func card_part() -> String:
	return "detector_card" if sensors.is_empty() else Sensors.TYPES[sensors[0].type][2]


## Morning, midday and evening plans: splits by volume over what each phase must have.
func _plans(_rng: RandomNumberGenerator) -> void:
	var p := ctl.prog
	var along := 0.0
	for a: Dictionary in approaches:
		if int(a.phase) == 2:
			along = at.x * a.heading[0] + at.z * a.heading[1]
	p.patterns = []
	var want := wants()
	for spec: Array in [[100.0, 1.0], [80.0, 0.0], [110.0, -1.0]]:
		var n := needs(p)
		var cycle: float = maxf(spec[0], ceilf((n[1] + n[2]) / 10.0) * 10.0)
		var g0 := _main_of(p, cycle)
		var sp := lay_out(p, cycle, g0, want)
		var mps := 15.6
		p.patterns.append({"cycle": cycle, "splits": sp, "offset": roundf(fposmod(along / mps * (spec[1] if spec[1] != 0.0 else 1.0), cycle))})
	p.day_plan = [[0, 0], [360, 1], [570, 2], [900, 3], [1140, 0]]
	# What a timing study has put on file since.
	for n: int in filed:
		if n <= p.patterns.size():
			p.patterns[n - 1] = filed[n].duplicate(true)


## The seconds of a cycle for the main street, where no timing study has said otherwise.
static func _main_of(p: Dictionary, cycle: float) -> float:
	var n := needs(p)
	return n[1] + (roundf((cycle - n[1] - n[2]) * 0.62) if n[2] > 0.0 else cycle - n[1])


## Left turns with a green of their own only, by phase: how many want one in an hour, where the map says so.
func wants() -> Dictionary:
	var out := {}
	for k: String in d.phases:
		if d.phases[k].has("want"):
			out[int(k)] = float(d.phases[k].want)
	return out


## What each phase must have, and what that comes to for the main street and for the side: [splits, main, side].
static func needs(p: Dictionary) -> Array:
	var sp := []
	sp.resize(9)
	sp.fill(0.0)
	var need := [[0.0, 0.0], [0.0, 0.0]]
	for q in range(1, 9):
		if p.in_use[q]:
			var ped: float = p.walk[q] + p.ped_clear[q] if p.ped_use[q] else 0.0
			sp[q] = ceilf(maxf(maxf(p.min_green[q], p.bike_min[q]) + p.adv_walk[q], ped) + p.yellow[q] + p.red[q] + 1.0)
			need[Controller.RING[q]][Controller.GROUP[q]] += sp[q]
	return [sp, maxf(need[0][0], need[1][0]), maxf(need[0][1], need[1][1])]


## Cars an hour that a lane turns left on a green arrow, once the first is moving: what drivers here do (queue_bench.gd), not what
## the books have. At 1750 the arrows were so short that some waited for a third one.
const LEFTS_PASS := 1100.0


## Splits that fill a cycle, with `main` seconds for the main street. Left turns get what their traffic
## (`want`, vehicles an hour by phase) needs where there is room; the through phases have the rest.
static func lay_out(p: Dictionary, cycle: float, main: float, want := {}) -> Array:
	var sp: Array = needs(p)[0]
	for g in 2:
		var total := main if g == 0 else cycle - main
		for r in 2:
			var used := 0.0
			var thru := 0
			for q: int in Controller.SEQ[r]:
				if Controller.GROUP[q] == g and p.in_use[q]:
					used += sp[q]
					if q % 2 == 0 or thru == 0:
						thru = q
			if thru == 0:
				continue
			for q: int in Controller.SEQ[r]:
				if Controller.GROUP[q] == g and p.in_use[q] and q != thru and want.has(q):
					var more := clampf(ceilf(want[q] / LEFTS_PASS * cycle / 0.9 + p.yellow[q] + p.red[q] + 4.0) - sp[q], 0.0, maxf(0.0, (total - used) * 0.6))
					sp[q] += floorf(more)
					used += floorf(more)
			sp[thru] += total - used
	return sp


func _wire() -> void:
	cab.used.fill(0)
	for ch: int in Hybrid.CHANNELS if Hybrid.is_one(d) else []:
		cab.used[ch] = 1
		cab.flash_prog[ch] = 2 if ch == Hybrid.LEFT else 0
	for q in range(1, 9) if not Hybrid.is_one(d) else []:
		if ctl.prog.in_use[q]:
			cab.used[q] = 1
			cab.flash_prog[q] = ctl.prog.flash_color[q]
		if ctl.prog.fya[q]:
			cab.used[ARROW_CH[q]] = 1
			cab.flash_prog[ARROW_CH[q]] = 1
	for i in 4:
		if ctl.prog.ped_use[Controller.PEDS[i]]:
			cab.used[9 + i] = 1
	cab.bike_ch = ctl.prog.bike_ch
	if cab.bike_ch > 0:
		cab.used[cab.bike_ch] = 1
		cab.flash_prog[cab.bike_ch] = ctl.prog.flash_color[2]
	cab.program_card()
	for hi in d.heads.size():
		var h: Dictionary = d.heads[hi]
		var list := []
		for c: int in circuits(h):
			list.append(lamps.size())
			lamps.append({"head": hi, "section": list.size() - 1, "circuit": c, "bad": ""})
			cab.load_n[c] += 1
		head_lamps.append(list)
	for pi in d.peds.size():
		var ch := 8 + int(d.peds[pi].phase) / 2
		var list := []
		for c: int in [ch * 3, ch * 3 + 2]:
			list.append(lamps.size())
			lamps.append({"head": -1 - pi, "section": list.size() - 1, "circuit": c, "bad": ""})
			cab.load_n[c] += 1
		ped_lamps.append(list)


## How its left turns are signaled, as a save remembers it: "1 fya 5 fya", and "" where none has a phase.
func lefts() -> String:
	var out := []
	for a: Dictionary in approaches:
		if int(a.leftPhase) > 0:
			out.append("%d %s" % [int(a.leftPhase), a.left])
	out.sort()
	if one_wire():
		out.append("wire")
	elif made_over():
		out.append("post")
	if d.style == "span" and sees == "radar":
		out.append("radar")
	return " ".join(out)


## Whether this is one of the few old ones of the Southwest, which had mast arms like the rest in the fifth pre-release.
func made_over() -> bool:
	return d.style != "west" and PushButtons.desert(d)


## Whether something else sees its cars than when a save was made that does not say so.
func resensed() -> bool:
	return made_over() or d.style == "span" and sees == "radar"


## Whether all its heads hang on one wire from corner to corner.
func one_wire() -> bool:
	return d.style == "span" and d.spans.size() == 1


## The number a pole had while there was a box of wire on four poles, as it is now that there is one wire on two of them: the
## four came first. -1 for one of those that are gone.
func pole_now(pi: int) -> int:
	return pi - 2 if pi >= 4 else -1


## Makes the state of this signal from a save fit its poles, where the save is from before one of its mast arms moved to another
## pole: `was` in the map says which number a pole has now that had another. A pole that is down stays down. If it is gone, the
## one is down that carries its arm now.
func rearm(st: Dictionary) -> void:
	var in_: Dictionary = st.get("site", {})
	if in_.has("sensors"):
		var fixed := sensors.duplicate(true)
		for i in mini(in_.sensors.size(), fixed.size()):
			fixed[i].bad = in_.sensors[i].bad
			fixed[i].shift = in_.sensors[i].shift
		in_.sensors = fixed
	if in_.get("fallen", {}).is_empty():
		return
	var to := {}
	for pi: int in in_.fallen:
		to[arm_now(pi)] = in_.fallen[pi]
	in_.fallen = to
	# What hangs on it is dark, and that is not the same faces now.
	for i in mini(in_.lamps.size(), lamps.size()) if in_.has("lamps") else 0:
		var down: bool = to.has(pole_of(i))
		if down or in_.lamps[i].bad == "dead":
			in_.lamps[i].bad = "dead" if down else ""


## The number that a pole has since then.
func arm_now(pi: int) -> int:
	return int(d.get("was", {}).get(str(pi), pi))


## Makes the state of this signal from a save fit it, where the save is from before its left turns were changed: from a
## flashing arrow to a green one only, say. What was wrong or taken out stays so, on the light or the load switch that does
## the same work now. `st` is {site, cab, ctl}, with only what differed from the signal as it was built.
func refit(st: Dictionary) -> void:
	var in_: Dictionary = st.get("site", {})
	var box: Dictionary = st.get("cab", {})
	if resensed():
		# Other cards are in its rack. What was wrong with a loop, a camera or the card of either went with it.
		in_.erase("sensors")
		box.erase("cards")
		st.erase("loops")
		st.get("ctl", {}).erase("detectors")
	if made_over():
		# It has other poles and other heads now, and other things see its cars. What was wrong with those went with them.
		for k: String in ["fallen", "turned", "sensors", "broken", "fresh", "beside", "strips", "renew", "masts", "evp_bad", "bad_splice", "lamps", "leds"]:
			in_.erase(k)
	elif one_wire():
		if in_.has("fallen"):
			var to := {}
			for pi: int in in_.fallen:
				if pole_now(pi) >= 0:
					to[pole_now(pi)] = in_.fallen[pi]
			in_.fallen = to
		if in_.has("sensors"):
			for i in mini(in_.sensors.size(), sensors.size()):
				in_.sensors[i].pole = sensors[i].pole
	if in_.has("lamps"):
		var was: Array = in_.lamps
		var new_: Array = lamps.map(func(l: Dictionary) -> Dictionary: return {"head": l.head, "section": l.section, "circuit": l.circuit, "bad": ""})
		var nth := {}
		for l: Dictionary in was:
			var c := int(l.circuit)
			nth[c] = nth.get(c, -1) + 1
			if l.bad == "":
				continue
			var on := range(new_.size()).filter(func(i: int) -> bool: return new_[i].circuit == circuit_now(c) and (new_[i].head < 0) == (int(l.head) < 0))
			var free := on.filter(func(i: int) -> bool: return new_[i].bad == "")
			if not free.is_empty():
				new_[on[nth[c]] if nth[c] < on.size() and new_[on[nth[c]]].bad == "" else free[0]].bad = l.bad
		if not in_.get("fallen", {}).is_empty():
			# What hung on a pole that is down is dark with it, and that is not always the same faces now.
			for i in new_.size():
				var down: bool = in_.fallen.has(pole_of(i))
				if down or new_[i].bad == "dead":
					new_[i].bad = "dead" if down else ""
		in_.lamps = new_
		in_.erase("leds")
	for k: String in ["head_lamps", "ped_lamps", "_good"]:
		in_.erase(k)
	for pi: int in in_.get("fallen", {}):
		if in_.fallen[pi].has("torn"):
			in_.fallen[pi].torn = in_.fallen[pi].torn.map(circuit_now)
	for h: int in in_.get("fresh", {}):
		if HeadSwap.there(self, h):
			# A new head was made for the lights as they are now, and its wires are where they belong.
			in_.fresh[h].type = HeadSwap.right(self, h).type
			in_.fresh[h].wires = []
	for h: int in in_.get("broken", {}):
		if HeadSwap.there(self, h):
			in_.broken[h].part = mini(in_.broken[h].part, HeadSwap.lamps(self, h).size() - 1)
	if in_.has("turned"):
		# A wire carries the same heads in the same order.
		var arms := range(d.heads.size()).filter(func(i: int) -> bool: return d.heads[i].mount == "arm")
		var to := {}
		for i: int in in_.turned:
			if i in arms or d.style == "span":
				to[i] = in_.turned[i]
			elif not arms.is_empty():
				to[arms[-1]] = in_.turned[i]
		in_.turned = to
	for k: String in ["load_n", "flash_prog", "bike_ch"]:
		box.erase(k)
	for k: String in ["grounded", "open_wire"]:
		if box.has(k):
			var to := {}
			for c: int in box[k]:
				to[circuit_now(c)] = box[k][c]
			box[k] = to
	if box.has("shorts"):
		box.shorts = box.shorts.map(func(q: Array) -> Array: return q.map(circuit_now))
	if box.has("lifted"):
		var to := {}
		for ch: int in box.lifted:
			to[channel_now(ch)] = box.lifted[ch]
		box.lifted = to
	if box.has("ls"):
		for ch in range(13, 17):
			var to := channel_now(ch)
			if to != ch and ch < box.ls.size() and (not box.ls[ch].in or not box.ls[ch].bad.is_empty()):
				if box.ls[to].in and box.ls[to].bad.is_empty():
					box.ls[to] = box.ls[ch]
				box.ls[ch] = {"in": true, "bad": {}}
	var p: Dictionary = st.get("ctl", {}).get("prog", {})
	if p.is_empty() or not p.in_use.any(func(v: bool) -> bool: return v):
		return
	# What follows from the lights themselves is as the new timing sheet has it, and so are the plans nobody has changed.
	var sheet := SignalSite.new(d, 0.0).ctl.prog
	var before := sheet.duplicate()
	before.adv_walk = p.adv_walk
	p.fya = sheet.fya
	p.no_backup = sheet.no_backup
	for i in mini(p.patterns.size(), sheet.patterns.size()):
		var plain := lay_out(before, sheet.patterns[i].cycle, _main_of(before, sheet.patterns[i].cycle))
		if p.patterns[i].get("splits", []) == plain:
			p.patterns[i] = sheet.patterns[i]


## The channel that does now what this one did before: an arrow's own is in use only where it flashes.
func channel_now(ch: int) -> int:
	return ch if ch < 13 or cab.used[ch] else Cabinet.phase_of(ch)


func circuit_now(c: int) -> int:
	if cab.load_n[c] > 0:
		return c
	var ch := c / 3
	var k := c % 3
	var lp := Cabinet.phase_of(ch) if ch >= 13 else ch
	if ch in [9, 10, 11, 12] or not ARROW_CH.has(lp):
		return c
	if ch >= 13 and k == 2:
		k = 1            # it was the flashing arrow, which is a yellow one
	for to: int in [lp * 3 + k, ARROW_CH[lp] * 3 + k, {1: 6, 5: 2, 3: 8, 7: 4}[lp] * 3 + k]:
		if cab.load_n[to] > 0:
			return to
	return c


## The circuit of each section of a head, top to bottom.
static func circuits(h: Dictionary) -> Array[int]:
	var p := int(h.phase)
	var t := int(h.thru)
	if h.type == Hybrid.TYPE:
		return [Hybrid.LEFT * 3, Hybrid.RIGHT * 3, Hybrid.LEFT * 3 + 1]
	if is_bike(h):
		return [int(h.ch) * 3, int(h.ch) * 3 + 1, int(h.ch) * 3 + 2]
	match h.type:
		"fya4": return [ARROW_CH[p] * 3, ARROW_CH[p] * 3 + 1, ARROW_CH[p] * 3 + 2, p * 3 + 2]
		"fyaL", "fyaR": return [ARROW_CH[p] * 3, ARROW_CH[p] * 3 + 1, ARROW_CH[p] * 3 + 2]
		"doghouse": return [t * 3, t * 3 + 1, t * 3 + 2, p * 3 + 1, p * 3 + 2]
	return [p * 3, p * 3 + 1, p * 3 + 2]


static func is_bike(h: Dictionary) -> bool:
	return str(h.type).begins_with("bike")


## Section shapes for drawing: [colour, arrow].
static func sections(type: String) -> Array:
	match type:
		"arrow3": return [["R", true], ["Y", true], ["G", true]]
		"fyaL", "fyaR": return [["R", true], ["Y", true], ["Y", true]]
		"fya4": return [["R", true], ["Y", true], ["Y", true], ["G", true]]
		"doghouse": return [["R", false], ["Y", false], ["G", false], ["Y", true], ["G", true]]
		"beacon": return [["Y", false]]
		"hybrid": return [["R", false], ["R", false], ["Y", false]]
		"oneR": return [["R", false]]
		"oneY": return [["Y", false]]
	return [["R", false], ["Y", false], ["G", false]]


func lit(i: int) -> bool:
	var l := lamps[i]
	return cab.lamp[l.circuit if fresh.is_empty() else HeadSwap.circuit(self, i)] == 1 and l.bad != "dead" and l.bad != "out"


## The number beside the hand of a pedestrian head, or -1 while it is dark. The module counts on the hand's own wire: it
## starts with the first flash, and is dark when nothing comes down that wire.
func count_shown(pj: int) -> int:
	var l: Dictionary = lamps[ped_lamps[pj][0]]
	if cab.mode != Cabinet.NORMAL or l.bad in ["dead", "out"] or cab.t - cab.last_lit[HeadSwap.circuit(self, ped_lamps[pj][0])] > 0.75:
		return -1
	if l.bad == "nocount":
		return -1
	var p := int(d.peds[pj].phase)
	var left := ctl.countdown(p)
	# One that counts wrong starts too low, and stands at zero while the hand goes on flashing.
	return maxi(0, left - maxi(3, roundi(float(ctl.prog.ped_clear[p]) * 0.4))) if l.bad == "count" and left >= 0 else left


## How many through lanes its widest approach has.
func phases_main() -> int:
	return approaches.reduce(func(n: int, a: Dictionary) -> int: return maxi(n, a.lanes.size()), 0)


func pole_down(i: int) -> bool:
	return fallen.has(i)


## What a driver bound for one phase sees: "G", "Y", "R", "FY" (flashing arrow), "FR", "FYB"
## (flashing yellow ball) or "" for dark. `left` is for the lane that turns left.
func aspect(ap: Dictionary, left := false) -> String:
	if Hybrid.is_one(d):
		return Hybrid.aspect(self)
	var ph := int(ap.phase)
	var lp := int(ap.leftPhase) if left else 0
	if cab.mode == Cabinet.DARK:
		return ""
	if not raising.is_empty() and MastWork.stops(self, ph):
		return "FR"
	if cab.mode == Cabinet.FLASH or ctl.state == Controller.FLASHING:
		var ch: int = lp if lp > 0 and ap.left != "doghouse" else ph
		var c := cab.flash_prog[ch]
		if cab.mode == Cabinet.FLASH and c > 0 and not cab.flashes(ch):
			return ""
		return "FYB" if c == 2 else "FR"
	if ap.get("stem", "") == "arrows":
		return "FY" if cab.t - cab.last_lit[14 * 3 + 2] < 0.7 and _any_lamp_ok(14 * 3 + 2) else _shown(14, ap, true)
	var seen := _shown(ph, ap, false)
	if lp == 0:
		return seen
	var arrow := _shown(lp, ap, true)
	if arrow == "G":
		return "GA"
	if ap.left == "doghouse":
		return seen
	if ctl.prog.fya[lp]:
		var c: int = ARROW_CH[lp] * 3 + 2
		if cab.t - cab.last_lit[c] < 0.7 and _any_lamp_ok(c):
			return "FY"
		return _shown(ARROW_CH[lp], ap, true)
	return arrow


## What a rider on the path sees: "G", "Y", "R", "FR", "FYB" or "" for dark.
func bike_aspect() -> String:
	var c := cab.bike_ch
	if cab.mode == Cabinet.DARK or c == 0:
		return ""
	if cab.mode == Cabinet.FLASH or ctl.state == Controller.FLASHING:
		return "FYB" if cab.flash_prog[c] == 2 else "FR"
	return _shown(c, {}, false)


func _shown(ph: int, _ap: Dictionary, _arrow: bool) -> String:
	# Red wins if two are lit; nothing lit at all is dark.
	for c in 3:
		if cab.volts[ph * 3 + c] > 60.0 and _any_lamp(ph * 3 + c):
			return "RYG"[c]
	return ""


func _any_lamp(circuit: int) -> bool:
	return cab.lamp[circuit] == 1 and _any_lamp_ok(circuit)


## Every car at the line asks this every frame, so it is worked out once for each tenth of a second.
func _any_lamp_ok(circuit: int) -> bool:
	if _good_at != cab.t:
		_good_at = cab.t
		_good.fill(0)
		for i in lamps.size():
			var l := lamps[i]
			if l.bad != "dead" and l.bad != "out":
				_good[l.circuit if fresh.is_empty() else HeadSwap.circuit(self, i)] = 1
	return _good[circuit] == 1


func may_walk(phase: int) -> bool:
	return cab.mode == Cabinet.NORMAL and cab.lamp[(8 + phase / 2) * 3 + 2] == 1


func tick() -> void:
	Sensors.filter(self)
	ctl.evp_in = 0
	for q: int in evp:
		evp_seen[q] = maxf(0.0, evp_seen.get(q, 0.0) - 0.1)
		if cab.evp.in and cab.evp.bad.is_empty() and evp_calls(q):
			ctl.evp_in = q
	if not sent_for.is_empty():
		_sent_for()
	ctl.tsp_in = 0
	for q: int in tsp_seen:
		tsp_seen[q] = maxf(0.0, tsp_seen[q] - 0.1)
		if tsp_seen[q] > 0.0 and cab.mode == Cabinet.NORMAL:
			ctl.tsp_in = q
	# The circuit is closed while there is no train, so a wire that breaks reads as a train.
	cab.rail_call = not rail.is_empty() and rail.call
	ctl.rail_in = not rail.is_empty() and (rail.call or not cab.link.in or cab.link.bad.has("open"))
	for pi: int in stuck_button:
		if stuck_button[pi] == "stuck" and not unhooked.has(pi):
			ctl.ped_button[int(d.peds[pi].phase)] = 1
	if not pressed.is_empty():
		for pi: int in pressed.keys():
			pressed[pi] -= 0.1
			if pressed[pi] <= 0.0:
				pressed.erase(pi)
	cab.tick()


## A unit on its way to an emergency has the lights along its route turned for it from the dispatch center, detector or not.
## The first to ask is served first. In flash, or dark, there is nothing to turn.
func _sent_for() -> void:
	for q: int in sent_for.keys():
		sent_for[q] -= 0.1
		if sent_for[q] <= 0.0:
			sent_for.erase(q)
	if not sent_for.is_empty() and cab.mode == Cabinet.NORMAL:
		ctl.evp_in = sent_for.keys()[0]


## Whether the detector for a phase says it sees a fire engine. A broken one says so for minutes on end.
func evp_calls(q: int) -> bool:
	if evp_bad.has(q):
		return evp_bad[q] == "stuck" and fmod(cab.t, 150.0) < 144.0
	return evp_seen.get(q, 0.0) > 0.0


## The street that an approach comes along, of a city's `net`. A beacon in the middle of a block has no junction to look at:
## its street is that of its crossing.
func street(net: Dictionary, a: Dictionary) -> Dictionary:
	if not Hybrid.is_one(d):
		return net.edges[int(net.nodes[int(d.node)].legs[int(a.leg)].e)]
	var i: int = net.midblock.find_custom(func(q: Dictionary) -> bool: return int(q.id) == int(d.crossing))
	return net.edges[int(net.midblock[i].e)]


func press_button(pi: int) -> void:
	if not stuck_button.has(pi) and not unhooked.has(pi):
		var p := int(d.peds[pi].phase)
		pressed[pi] = 1.5
		ctl.ped_button[p] = 1
		if ctl.ped[p] == Controller.WALK:
			_again[p] = cab.t


## Which button stands at a pedestrian head: see PushButtons.at. This is the one place that says so.
func button(pj: int) -> Dictionary:
	return PushButtons.at(id, d, pj, aps.has(pj))


## Whether the contact of a button is closed, with its wire on: that is a call.
func button_closed(pj: int) -> bool:
	return not unhooked.has(pj) and (pressed.has(pj) and not stuck_button.has(pj) or stuck_button.get(pj, "") == "stuck")


## Volts on the terminal in the cabinet where all buttons of a phase come in. The cabinet puts them there, and a button
## that closes pulls them down: below 8 it is a call. A rack's isolator has 20 volts of its own, a shelf cabinet uses its 24.
func call_volts(p: int) -> float:
	if cab.dc_v() < 5.0:
		return 0.0
	for pj in d.peds.size():
		if int(d.peds[pj].phase) == p and button_closed(pj):
			return 0.4
	return rest_volts()


func rest_volts() -> float:
	return 20.0 if str(d.cabinet.kind).begins_with("rack") else 24.0


## And on the wire where it gets to a button.
func button_volts(pj: int) -> float:
	return 0.0 if stuck_button.get(pj, "") == "wire" else call_volts(int(d.peds[pj].phase))


## The meter's face for either of them.
static func dc(volts: float) -> String:
	return "%.1f V DC" % maxf(0.0, volts + Dice.looks.randf_range(-0.2, 0.2) if volts > 0.0 else 0.0)


## The small lamp on a button: from the press until the walk. The oldest buttons have none. It stays dark on a dead one and
## on one whose wire is off or broken.
func button_lit(pj: int) -> bool:
	return ctl.ped_call[int(d.peds[pj].phase)] == 1 and cab.mode == Cabinet.NORMAL and not _cut_off(pj)


func _cut_off(pj: int) -> bool:
	return unhooked.has(pj) or stuck_button.get(pj, "") in ["dead", "wire"]


## What a button that speaks lets one hear: "walk" while the walk is on, "here" to find it by, or "" when it says nothing,
## because it is dead or cut off, or the signal flashes or is dark. Where a walk goes on because nobody wants the green, it is only
## heard for its first seven seconds, and for seven more when somebody presses. MUTCD 4K.03 and 4K.04.
func button_says(pj: int) -> String:
	if cab.mode != Cabinet.NORMAL or ctl.state != Controller.RUN or catch_up > 0 or _cut_off(pj) or fallen.has(int(d.peds[pj].pole)):
		return ""
	var p := int(d.peds[pj].phase)
	if may_walk(p) and (ctl.ped_t[p] < maxf(7.0, ctl.prog.walk[p]) or cab.t - _again[p] < 7.0):
		return "walk"
	return "here"


## True while there is something wrong a caller would notice or a technician should find.
func faulty() -> bool:
	return not cab.healthy() or not dead_lamps().is_empty() or not fallen.is_empty() or not stuck_button.is_empty() or not unhooked.is_empty() or not evp_bad.is_empty() or blind()


## Whether something that watches the traffic is broken, dirty or looking the wrong way.
func blind() -> bool:
	return sensors.any(func(q: Dictionary) -> bool: return q.bad != "") or ctl.detectors.any(func(q: Dictionary) -> bool: return q.get("flat", false))


## A pole goes down: its lamps go out, and two of its torn wires touch.
func knock_down(pi: int, way: float) -> void:
	fallen[pi] = {"way": way, "stage": 1}
	var hot: Array[int] = []
	for i in lamps.size():
		if pole_of(i) == pi:
			lamps[i].bad = "dead"
			if lamps[i].circuit not in hot:
				hot.append(lamps[i].circuit)
	hot.sort()
	if hot.size() > 2:
		fallen[pi].torn = [hot[0], hot[2]]
		cab.shorts.append(fallen[pi].torn.duplicate())


## The torn wires of a pole that is down are cut off clean. Any other fault at the signal stays.
func cut_loose(pi: int) -> void:
	if fallen.has(pi) and fallen[pi].has("torn"):
		cab.shorts.erase(fallen[pi].torn)
		fallen[pi].erase("torn")


## A bad splice made good: its wires are apart again and off the ground. Those of a pole that is down are not.
func splice() -> void:
	bad_splice = -1
	cab.grounded.clear()
	cab.shorts.clear()
	for pi: int in fallen:
		if fallen[pi].has("torn"):
			cab.shorts.append(fallen[pi].torn.duplicate())


func pole_of(i: int) -> int:
	var h: int = lamps[i].head
	if h < 0:
		return int(d.peds[-1 - h].pole)
	return int(d.heads[h].pole) if d.heads[h].mount != "span" else -1


func stand_up(pi: int) -> void:
	cut_loose(pi)
	fallen.erase(pi)
	for i in lamps.size():
		if pole_of(i) == pi:
			lamps[i].bad = ""


## Any wire of a pole still live, as it lies there.
func pole_live(pi: int) -> bool:
	if cab.filtered_v() < 80.0 or not cab.sw.police_signals:
		return false
	for i in lamps.size():
		var c: int = lamps[i].circuit
		if pole_of(i) == pi and not cab.lifted.has(c / 3):
			return true
	return false


## The part a lamp takes.
func part_of(i: int) -> String:
	var l := lamps[i]
	if l.head < 0:
		return "ped_module"
	var s: Array = sections(d.heads[l.head].type)[l.section]
	if is_bike(d.heads[l.head]):
		return "led_%s_bike" % ["red", "yellow", "green"][l.section]
	return "led_%s_%s" % [{"R": "red", "Y": "yellow", "G": "green"}[s[0]], "arrow" if s[1] else "ball"]


## The modules that have to be changed: dark, dim, with LEDs out, taken out, or with numbers that are dark or wrong.
func dead_lamps() -> Array[int]:
	var out: Array[int] = []
	for i in lamps.size():
		if lamps[i].bad in ["dead", "out", "dim", "few", "part", "nocount", "count"]:
			out.append(i)
	return out


## How old the heads are: 0 bulbs behind ribbed glass, with a plain black backplate or none; 1 the first LEDs, their
## points showing, plain black plates; 2 even LEDs and plates with the yellow reflective border. A signal with a
## damper was built or rebuilt lately, so it is always the last.
static func generation(id: int, d: Dictionary) -> int:
	for p: Dictionary in d.poles:
		for a: Dictionary in p.get("arms", []):
			if damped(id, d, a):
				return 2
	var h := hash("%d heads" % id) % 100
	match d.style:
		"west": return 2
		"span": return 0 if h < 70 else 1
		"post": return 0 if h < 60 else 1
		"galvanized":
			if d.era < 0.25:
				return 0 if h < 55 else 1
		"ornamental": return 1 if h < 60 else 2
	return 1 if h < 45 else 2


## Whether an arm was given a damper: about one in fourteen, always long ones, which are those that gallop.
static func damped(id: int, d: Dictionary, a: Dictionary) -> bool:
	if d.style in ["ornamental", "span", "post", "west"] or float(a.len) < 9.5:
		return false
	return hash("%d %.2f %.2f %.1f" % [id, a.dir[0], a.dir[1], a.len]) % 100 < 15
