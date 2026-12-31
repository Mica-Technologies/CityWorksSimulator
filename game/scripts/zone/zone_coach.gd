class_name ZoneCoach
extends CrewCoach
## The walk-through for the work zone crew. While it is on, signs and cones go to the marks on the ground.

const LESSONS := {
	"zo_walk": ["A closed sidewalk", "Tell walkers at the corner, and block the walk at the work.", "walk"],
	"zo_shoulder": ["Your first taper", "Signs first, then a slanted row of cones.", "shoulder"],
	"zo_flag": ["The paddle", "Where to stand, when to turn it, and who's on the radio.", "flag"],
	"zo_check": ["Looking over a zone", "Find what's wrong with somebody else's setup.", "inspect"],
	"zo_one": ["One lane, two-way", "Three signs each way, tapers, a buffer and flaggers.", "onelane"],
	"zo_lane": ["A lane closed at 40", "Long tapers, and why.", "lane"],
	"zo_mobile": ["The shadow truck", "Board, attenuator and the right distance.", "mobile"],
}


func _init() -> void:
	lessons = LESSONS


func zc() -> ZoneCrew:
	return crew as ZoneCrew


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"put": return "Look at the outline, {use} when it turns green"
			"flip": return "{work}"
			"palm": return "{use}"
			"radio": return "{next_key}"
			"turn": return "Stand where the drivers come from, hold {work}"
	return super()


static func a(k: String) -> String:
	return {"cone": "the cones", "drum": "the drums", "walk": "a barricade", "end": "the END ROAD WORK signs", "paddle": "the paddle", "cross": "the CROSS HERE signs", "flagger": "the flagger signs", "merge": "the lane ends sign", "shiftl": "the left curve sign", "shiftr": "the right curve sign", "right": "the RIGHT LANE CLOSED sign", "shoulder": "the SHOULDER WORK sign", "onelane": "the ONE LANE ROAD signs", "ahead": "the ROAD WORK AHEAD signs"}.get(k, k)


func _place(k: String) -> Vector3:
	return zc().truck.to_global(ZoneTruck.hold_at(k))


func _hold(k: String, why := "") -> bool:
	var h := zc().hands
	if h.held == k:
		return true
	if h.held != "":
		_back()
	else:
		_add("get_" + k, false, ["use"], "Take %s from the truck." % a(k), why, "", _place(k))
	return false


func _back() -> void:
	var k := zc().hands.held
	_add("put_" + k, false, ["use"], "Put %s back on the truck." % a(k), "", "", _place(k))


## The first thing still to be set out, so that they park beside it.
func _work() -> Vector3:
	var z := zc().zone
	if is_instance_valid(z) and not z.marks.is_empty() and not zc().active.kind in ["flag", "flag_busy", "inspect", "takedown"]:
		var m := _next()
		if not m.is_empty():
			return m.at + Vector3(0, 0.3, 0)
	return super()


func _make() -> void:
	var c := zc()
	var t := c.truck
	if c.active.app == "mobile":
		_mobile()
		return
	if not is_instance_valid(c._scene) or t.driver == null and away(60.0) and not by_zone(c.zone):
		_add("drive", false, ["drive"], "Drive to %s." % crew.spot(_job).name, "{map} shows the way. \"Skip the drive\" on the Jobs page takes you there and parks you in a good spot.", "", crew.spot(_job).at)
		return
	if t.driver != null:
		_add("out", away(60.0) and not by_zone(c.zone), ["press", "{use}  get out"], "Stop near the mark, out of the way of traffic, and get out.")
		_add("drive", false, ["drive"], "Drive up to the work.", "", "", crew.spot(_job).at)
		return
	match c.active.kind:
		"flag", "flag_busy": _flag()
		"inspect": _inspect()
		"takedown": _takedown()
		_: _set_out()


# ---------------------------------------------------------------- setting out

## Signs from the outside in, one way and then the other, and then the cones from the first of the taper on.
func _next() -> Dictionary:
	var z := zc().zone
	var signs := z.missing("sign")
	if not signs.is_empty():
		# What is in the hand goes out before anything else is fetched.
		for m: Dictionary in signs:
			if m.kind == zc().hands.held:
				return m
		return signs[0]
	var row := z.missing()
	return {} if row.is_empty() else row[0]


## A sign that is turned from those it is for.
func _turned(q: Dictionary) -> bool:
	if float(q.off) <= ZonePlan.TURNED or q.node in zc().zone.loose:
		return false
	_add("face", false, ["turn"], "Turn this sign to face %s." % ("the people walking up to it" if q.kind in ["walk", "cross"] else "the drivers"), "A sign nobody can read isn't there.", "", q.node.global_position + Vector3(0, 1.2, 0))
	return true


func _set_out() -> void:
	var c := zc()
	var z := c.zone
	if c.active.app == "lane":
		_add("board", c.truck.mode == "left", ["use"], "Turn the arrow board to the left.", "It tells drivers which way to go long before they can read a sign.", "", c.truck.to_global(Vector3(-1.16, 1.62, -0.99)))
	if not z.loose.is_empty() and c.hands.held == "":
		_add("loose", false, ["use"], "Pick this one up. It isn't where it belongs.", z.advice(z.loose[0]) + ".", "", z.loose[0].global_position + Vector3(0, 0.5, 0))
		return
	for q: Dictionary in z.things():
		if _turned(q):
			return
	var m := _next()
	if m.is_empty():
		if c.hands.held != "":
			_back()
			return
		_report("Everything is out and measures up. The crew can start.")
		return
	_mark(m)


func _mark(m: Dictionary) -> void:
	var z := zc().zone
	var sign_: bool = not m.kind in ["cone", "drum"]
	if not _hold(m.kind, "Signs go out first. Drivers need to know before they get there." if sign_ else "Now close it, starting with the first %s of the taper." % str(m.kind)):
		return
	var do := "Set %s on the mark." % ("a " + str(m.kind))
	var why := ""
	if sign_:
		do = "Stand the %s sign on its mark." % ZoneModels.short(m.kind)
		why = "%s apart at %d mph%s. It faces the cars." % [ZonePlan.feet(ZonePlan.apart(z.g.mph, z.g.rural)), z.g.mph, " out here" if z.g.rural else ""] + far_off(m.at)
		match m.kind:
			"walk":
				do = "Set the barricade across the sidewalk."
				why = "All the way across, so nobody walks around it, and with a rail low enough for a cane."
				if ZonePlan.gates(z.g) > 1:
					do = "Set two barricades across the sidewalk, side by side. %d to go." % z.missing("walk").size()
					why = "This walk is too wide for one: people would go around it. The second stands a step behind and overlaps the first."
			"cross":
				why = "At the corner, where people can still cross. On the strip beside the walk, past the ramp and clear of the curb."
				if ZonePlan.strip(z.g) < ZonePlan.FOOT.x * 2.0:
					why = "At the corner, where people can still cross. There's no strip beside the walk here, so it stands right behind the curb. That leaves %s to walk past it." % ZonePlan.feet(float(z.g.wide) - ZonePlan.FOOT.x * 2.0)
			"flagger": why = "The last sign before the flagger."
			"end": why = "Past everything, for the people who are driving away from it."
	elif float(m.u) < ZonePlan.start(z.g) + float(z.g.slant) + 0.1:
		why = "The taper has to be %s long here. At most %s between them." % [ZonePlan.feet(ZonePlan.slant(z.g)[0]), ZonePlan.feet(ZonePlan.gaps(z.g)[0])]
	elif float(m.u) < 0.0:
		why = "This stretch stays empty. It's room for somebody who missed all of it to stop."
	_add("set_%s" % m.kind, false, ["put"], do, why, "", m.at + Vector3(0, 0.3, 0))


# ---------------------------------------------------------------- somebody else's zone

func _inspect() -> void:
	var c := zc()
	var z := c.zone
	for q: Dictionary in z.things():
		var n: Node3D = q.node
		if q.down:
			_add("stand", false, ["use"], "Stand this one back up.", "A cone on its side closes nothing." if q.kind in ["cone", "drum"] else "Nobody can read a sign that lies on its back.", "", n.global_position + Vector3(0, 0.2, 0))
			return
		if _turned(q):
			return
	if c.hands.held != "":
		var free := z.missing(c.hands.held).filter(func(m: Dictionary) -> bool: return not z.taken(m.at))
		if not free.is_empty():
			_mark(free[0])
			return
		if not z.missing(c.hands.held).is_empty():
			_back()              # another sign still stands where this one goes
			return
	if not z.loose.is_empty():
		if c.hands.held != "" and c.hands.held != z.loose[0].get_meta("kind"):
			_back()
			return
		_add("wrong", false, ["use"], "This sign is in the wrong place. Pick it up.", "In the wrong order, or too close to the next: drivers get no time to read it.", "", z.loose[0].global_position + Vector3(0, 1.2, 0))
		return
	var m := _next()
	if not m.is_empty():
		_mark(m)
		return
	if c.hands.held != "":
		_back()
		return
	_report("It all measures up now.")


func _takedown() -> void:
	var c := zc()
	var z := c.zone
	var h := c.hands
	var all := z._all()
	var kinds := ["cone", "drum"]
	if z.standing() == 0:
		kinds = ZonePlan.FACED + ["walk"]
	var best: Node3D = null
	var signs := []
	# Cones from the far end back to the taper, so that the truck stays covered to the last.
	for n: Node3D in all:
		var k: String = n.get_meta("kind")
		if not k in kinds or h.held != "" and (h.held != k or h.count >= h.most(k)):
			continue
		if not k in ["cone", "drum"]:
			signs.append(n)
		elif best == null or float(z.measure(n.global_position)[0]) > float(z.measure(best.global_position)[0]):
			best = n
	if best == null:
		best = nearest("sign", signs)
	if best == null:
		if h.held != "":
			_back()
		else:
			_report("The street is open and everything is on the truck.")
		return
	var row: bool = best.get_meta("kind") in ["cone", "drum"]
	_add("in_" + str(best.get_meta("kind")), false, ["use"], "Pick up the %ss, from the far end back." % best.get_meta("kind") if row else "Now the signs.", "The opposite of how it went out. The signs warn people until you're off the road." if row else "", "", best.global_position + Vector3(0, 0.45 if row else 1.2, 0))


# ---------------------------------------------------------------- the paddle

func _flag() -> void:
	var c := zc()
	var i: Dictionary = c.active.info
	var end: int = c.active.end
	if c.watch == null:
		return
	if float(i.t) >= float(ZoneCrew.DUTY[c.active.kind]):
		if c.hands.held != "":
			_back()
			return
		_report("Your relief has it from here.")
		return
	if not _hold("paddle"):
		return
	var p := ZonePlan.station(c.zone.g, end)
	var at := c.zone.at_(p.x, p.y) + Vector3(0, 0.1, 0)
	if not i.on:
		_add("post", false, ["wait", "Walk to the ring"], "Take over from the flagger.", "On the shoulder, facing the cars, with somewhere to jump if one doesn't stop.", "", at)
		return
	var r: FlagZone.Rule = c.watch.rules[end]
	var o: FlagZone.Rule = c.watch.rules[1 - end]
	var ahead := c.zone.at_(p.x - (12.0 if end == 0 else -12.0), p.y * 0.4) + Vector3(0, 1.0, 0)
	if r.stop:
		if i.palms == 0 and r.near + r.queue > 0:
			_add("palm", false, ["palm"], "Hold up your palm to the first car.", "Arm out with STOP, the other hand up. Look the driver in the eye.", "", ahead)
			return
		if c.watch.empty(end) and not c.watch.granted:
			# Whoever stopped last has had their turn.
			var ours := o.t < r.t or o.queue == 0 or r.siren
			if ours and (r.queue + r.near > 0 or o.queue == 0):
				_add("slow", false, ["flip"], "The lane is empty. Turn to SLOW and send yours.", "Only when the far end shows STOP and their last car is past you.", "", ahead)
			else:
				_add("give", false, ["radio"], "Nobody on your side. Give the far end the road." if ours else "Their turn. Give the far end the road.", "", "", ahead)
			return
		if not o.stop and not c.watch.asked and r.siren:
			_add("ask", false, ["radio"], "There's an ambulance on your side. Ask for the road now.", "It goes first, as soon as the lane is empty.", "", ahead)
			return
		if not o.stop and not c.watch.asked and r.wait > 35.0:
			_add("ask", false, ["radio"], "Yours have waited a while. Ask the far end to stop theirs.", "", "", ahead)
			return
		_add("hold", false, ["wait", "Keep STOP up"], "Wait for the last car from the far end.", "%d still in the lane." % (r.inside + o.inside), "", ahead)
		return
	if o.queue > 0 and (r.full or not r.siren) and (r.queue + r.near == 0 or r.full and r.t > 8.0 or r.t > 35.0):
		_add("stop", false, ["flip"], "Turn to STOP. The far end has %d waiting." % o.queue, "There's no more room at the corner past the work, so don't send any more." if r.full else "Pick a gap, so nobody has to brake hard.", "", ahead)
		return
	if not r.waved and r.queue > 0:
		_add("wave", false, ["palm"], "Wave them on.", "", "", ahead)
		return
	_add("flow", false, ["wait", "Keep SLOW up"], "Let them roll.", "Watch for a gap to stop them in.", "", ahead)


# ---------------------------------------------------------------- the shadow truck

func _mobile() -> void:
	var c := zc()
	var t := c.truck
	var i: Dictionary = c.active.info
	if not is_instance_valid(c._scene) or t.driver == null and away(160.0, "crew"):
		_add("drive", false, ["drive"], "Drive to %s." % crew.spot(_job).name, "", "", crew.spot(_job).at)
		return
	var n: int = i.spot
	var sw := t.to_global(Vector3(-1.16, 1.62, -0.99))
	var pad := t.to_global(Vector3(-1.2, 0.80, 2.95))
	if n >= ZoneCrew.SPOTS.size():
		if t.driver:
			_add("out", false, ["press", "{use}  get out"], "Get out.")
			return
		_add("up", not t.tma, ["use"], "Fold the attenuator up.", "", "", pad)
		_add("off", t.mode == "off", ["use"], "Turn the board off.", "", "", sw)
		_report()
		return
	var b := c.behind()
	var there: bool = b[1] and b[0] > ZoneCrew.BACK[0] and b[0] < ZoneCrew.BACK[1]
	if not there:
		if t.driver == null:
			_add("fold", not t.tma, ["use"], "Fold the attenuator before you move.", "", "", pad)
			_add("in", false, ["drive"], "Get in and move up behind the crew.")
			return
		_add("park", false, ["wait", "Stop at the mark"], "Stop in their lane, about 100 feet behind them.", "Close enough that nobody cuts in. Far enough that you don't roll into them if you're hit.", "", c.at_(float(ZoneCrew.SPOTS[n]) - 30.0, 7.1))
		return
	if t.mode == "left" and t.tma:
		_add("stay", false, ["wait", "Stay put"], "You're their shield. Wait until they move up.")
		return
	if t.driver:
		_add("step", false, ["press", "{use}  get out"], "Get out on the curb side of traffic.")
		return
	_add("board", t.mode == "left", ["use"], "Turn the arrow board to the left.", "", "", sw)
	_add("down", t.tma, ["use"], "Let the attenuator down.", "It crumples so that the driver who hits it doesn't.", "", pad)


const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it. While it's on, a see-through outline shows where each sign and cone goes. It turns green when what you hold will settle there. With it off they stay where you put them, and the sheet says how that measured."""],
	["The five parts", """Every work zone has the same parts, in the order drivers meet them:
1. Advance signs: what's coming.
2. The taper: a slanted row that moves people over.
3. The buffer: empty road, for somebody who missed all that.
4. The work.
5. The end: a short taper that gives the lane back."""],
	["In what order", """1. Signs first, starting with the one drivers meet first.
2. Then cones, from the start of the taper toward the work.
3. Take it in the other way around: cones first, from the far end back. Signs last."""],
	["Looking one over", """Drive or walk through it the way drivers do, from the first sign to the last.
- After a windy night: what fell over, and what spun around.
- After a crash: the hole in the taper. Stand up what's lying there and put out what's gone.
- When somebody has moved the signs: the order, and the distance between them. Read them out loud. They should tell a story."""],
	["Sign spacing", """Between signs, and from the last sign to the taper or the flagger:
- City street, 40 mph and under: 100 feet.
- City street, 45 mph and over: 350 feet.
- Country road: 500 feet.
Signs stand off the road and face the drivers. A sign needs to be up whenever people could be surprised, and gone when the work is."""],
	["Tapers", """W is how far over people have to move, in feet. S is the speed limit.
- 40 mph and under: L = W x S x S / 60
- 45 mph and over: L = W x S
A 12-foot lane: 125 feet at 25 mph, 180 at 30, 245 at 35, 320 at 40, 540 at 45.
- Closing a lane: at least L.
- Shifting a lane over: at least half of L.
- Closing a shoulder: at least a third of L.
- One lane for both directions: 50 to 100 feet. A long taper there would invite people to keep going.
- Past the work: 50 to 100 feet."""],
	["Cones and drums", """- In a taper: no farther apart, in feet, than the speed limit. 35 mph, 35 feet.
- Beside the work: twice that.
- In a one-lane, two-way taper: about 20 feet.
- Drums instead of cones where it's 45 and over."""],
	["Buffer and stopping", """How far a car needs to stop. Use it for the buffer, and for how far away drivers have to see the flagger:
- 25 mph: 155 feet
- 30 mph: 200 feet
- 35 mph: 250 feet
- 40 mph: 305 feet
- 45 mph: 360 feet
- 55 mph: 495 feet"""],
	["Flagging", """- Stand on the shoulder beside the cars you're stopping. Never in the lane while they're moving.
- Face them, always. Know which way you'd jump.
- Stop: STOP toward them, arm straight out, the other palm up.
- Go: turn to SLOW and wave them on with the free hand.
- {work} turns the paddle, {use} is your free hand, {next_key} is the radio.
- Two directions, one lane: yours go only when the far end shows STOP and their last car is past you. Tell each other which car is the last.
- Try not to keep anybody longer than a minute and a half.
- An ambulance goes first. If the far end has the road, ask for it back right away, and turn to SLOW as soon as the lane is empty."""],
	["Taking turns", """One lane, one way at a time. A car that finds others coming through waits at the line, even if somebody shows it SLOW by mistake.
- Watch the corner past the work. If cars are lined up there, stop yours early. A car with no room to leave would sit in the shared lane and hold up both ends.
- Send a line, not a trickle. Every change of direction costs the time it takes the last car to drive out.
- On a quiet street at 25 mph, with a short job and a clear view through it, drivers can take turns without a flagger."""],
	["Checking a zone", """Walk it the way drivers meet it.
- Stand up what fell over.
- Turn every sign to face the drivers.
- Move a sign that's out of order or too close to the next one.
- Fill the gaps, then measure the taper against the speed limit."""],
	["Sidewalks", """- People turn around only if they have to. Tell them at the corner, where they can still cross.
- With both barricades up, people cross at the corner and take the other side.
- At the work, a barricade across the whole sidewalk, with a low rail for people who use a cane.
- Signs go beside the walk, not on it."""],
	["Shadow truck", """- In the crew's lane, behind them. Arrow board to the left, attenuator down.
- This crew wants 50 to 150 feet between you.
- When they move, you move. Fold the attenuator first."""],
]
