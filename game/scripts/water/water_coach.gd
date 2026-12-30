class_name WaterCoach
extends CrewCoach
## The walk-through of the water department's work.

var t: WaterTrade:
	get: return crew as WaterTrade
var n: WaterNet:
	get: return (crew as WaterTrade).net


func _init() -> void:
	lessons = {
		"water_hydrant": ["A hydrant is down", "Shut the water off at the hydrant's own valve, and stand it back up.", "hydrant_hit"],
		"water_house": ["No water in a house", "The three places it can stop, and how two gauge readings tell you which.", "curb_shut"],
		"water_main": ["A main breaks", "Shut two valves, dig, clamp, and bring the water back.", "break"],
		"water_leak": ["A leak nobody can see", "Find it by ear before you dig.", "leak"],
	}
	tells = {
		"curb_shut": "No pressure before the meter, but the street has plenty.",
		"meter_stuck": "Pressure before the meter but none after it.",
		"valve_shut": "Not even the hydrant has pressure.",
		"valve_part": "The hydrant reads well until water runs, and then it drops to nothing.",
	}


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"turn": return "{keys} for the valve key, point at it, hold {work}"
			"gauge": return "{meter} for the gauge, point at it, {use}"
			"hook": return "{keys} for the valve key, point at it, {use}"
			"hands": return "{hands} for your hands, point at it, {use}"
			"hold": return "{hands} for your hands, point at it, hold {work}"
			"mark": return "{meter} for the listening stick, stand there, press {work}"
	return super()


func _cones() -> void:
	_add("cones", game.truck.cones, ["use"], "Put the cones out.", "You're about to work in the street.", "", game.truck._rear)


func _valve(v: int, shut: bool, done: bool, why: String) -> void:
	var x := n.opening(v)
	_add("valve%d%s" % [v, "c" if shut else "o"], done or (x <= 0.0 if shut else x >= 1.0), ["turn"], "%s the gate valve, %d turns." % ["Close" if shut else "Open", n.turns(v)], why, "", n.valve_at(v) + Vector3(0, 0.1, 0))


func _own(h: int, shut: bool, done: bool, why: String) -> void:
	_add("own%d%s" % [h, "c" if shut else "o"], done or (n.hyd_shut.has(h) if shut else not n.hyd_shut.has(h) and not t._part.has(h)), ["turn"], "%s the hydrant's own valve." % ("Close" if shut else "Open"), why, "", n.hyd_valve_at(h) + Vector3(0, 0.1, 0))


## Lets a hydrant run until something is so, and shuts it.
func _flush(h: int, clear: bool, why: String) -> void:
	var at := n.hydrant_at(h) + Vector3(0, 0.45, 0)
	_add("diffuser", clear or t.diffuser.has(h), ["hands"], "Put the diffuser on the hydrant.", "Without it the jet digs up the lawn across the street.", "", at)
	_add("run", clear or float(n.hyd_open.get(h, 0.0)) >= 1.0, ["turn"], "Open the valve of its big outlet all the way, slowly." if t.wet else "Open the hydrant all the way, slowly.", why, "", at)
	_add("clear", clear, ["wait", "Watch the color"], "Let it run until it's clear.", "", "", at)


func _shut_hydrant(h: int, done: bool) -> void:
	_add("shut_hyd", done or not n.hyd_open.has(h), ["turn"], "Close the hydrant slowly.", "The last turns are the ones that cause water hammer.", "", n.hydrant_at(h) + Vector3(0, 0.45, 0))


func _gauge(id: String, h: int, done: bool, do: String, why := "") -> void:
	_add(id, done, ["gauge"], do, why, "", n.hydrant_at(h) + Vector3(0, 0.45, 0))


func _make() -> void:
	var j := crew.active
	var i: Dictionary = j.info
	var s: Dictionary = i.step
	if not t.at_job:
		_drive()
		_add("near", false, ["wait", ""], "Go to where the call is.", "", "", j.at)
		return
	match j.kind:
		"break", "leak": _main(i, s, j.kind == "leak")
		"hydrant_hit", "hydrant_seat":
			var h: int = i.hyd[0]
			var hit: bool = j.kind == "hydrant_hit"
			var mended := s.has("up") or s.has("seat")
			_own(h, true, mended, "It's the small lid in the road in front of the hydrant. " + ("Nothing else stops it: this kind has water right up to its outlets." if t.wet else "Only the hydrant loses water, nobody else does."))
			if not hit and t.wet:
				_add("bleed", mended or s.has("bled"), ["hands"], "Take a cap off and let the hydrant drain.", "It's still full, and a full one under pressure throws the valve at you.", "", n.hydrant_at(h) + Vector3(0, 0.45, 0))
			_fetch("flange_kit" if hit else "hydrant_valve", mended)
			_add("mend", mended, ["hold"], ("Put in new bolts and a gasket, and stand the hydrant up." if t.wet else "Install the breakaway kit and stand the hydrant up.") if hit else ("Change the valve of the outlet that drips." if t.wet else "Change the hydrant's main valve."), ("The bolts are hollow and made to snap, so the pipe below stays whole." if t.wet else "The flange is made to break, so the parts below stay whole.") if hit else ("Its rubber seal is worn. The other outlet keeps its own valve." if t.wet else "A pebble or a worn rubber seal is keeping it from closing."), "", n.hydrant_at(h) + Vector3(0, 0.3 if hit else 0.45, 0))
			_own(h, false, false, "A hydrant with its valve shut looks fine, but gives nothing on the day of a fire.")
			if hit:
				_gauge("after", h, t._proved(h), "Put the gauge on it.")
		"curb_shut", "meter_stuck": _house(i, s, j.kind)
		"valve_shut", "valve_part":
			var h: int = i.hyd[0]
			_gauge("static", h, t._gauged(), "Put the gauge on the hydrant.", "It tells you if the main has any pressure at all.")
			for v: int in i.shut:
				_valve(v, false, false, "Its turn count shows it was left closed." if n.opening(v) <= 0.0 else "It's nearly shut. You can't tell until water runs.")
			_gauge("after", h, t._all_open() and t._proved(), "Put the gauge on the hydrant again.")
		"prv_high", "prv_low": ZoneValves.steps(self)
		"cross_check": PurplePipe.steps(self)
		"valve_frozen", "meter_box": StreetBoxes.steps(self)
		"rusty":
			_flush(i.hyd[0], t._clean(), "Fast water carries the rust out.")
			_shut_hydrant(i.hyd[0], false)
		"flow_test":
			var a: int = i.hyd[0]
			var b: int = i.hyd[1]
			var ran: bool = crew.active.deeds.any(func(d: Array) -> bool: return d[0] == "gauge" and d[1][2] > 300.0)
			var rest := t._gauged(a, true)
			_gauge("static", a, t._gauged(a, false), "Gauge the hydrant on the call, with nothing running.")
			_add("diffuser", t.diffuser.has(b), ["hands"], "Put the diffuser on the next hydrant.", "", "", n.hydrant_at(b) + Vector3(0, 0.45, 0))
			_add("run", rest and ran or float(n.hyd_open.get(b, 0.0)) >= 1.0, ["turn"], "Open it all the way.", "", "", n.hydrant_at(b) + Vector3(0, 0.45, 0))
			_gauge("residual", a, rest, "Gauge the first one again while it runs.", "The pressure left while water is flowing is the residual.")
			_gauge("pitot", b, ran, "Gauge the one that runs.", "The pressure of the stream tells you the flow.")
			_shut_hydrant(b, false)
			_add("paint", i.has("class"), ["page", "{tablet}, then the color"], "Paint its top %s." % WaterTrade.CLASSES[t.right_class()][0].to_lower(), "It would give %d gallons a minute with 20 psi left in the main." % (roundi(t.rated() / 10.0) * 10))
		"sewer":
			_cones()
			var b := int(i.block)
			var done := s.has("clear")
			for k in b + 1:
				_add("open%d" % k, done or s.has("seen%d" % k), ["hands"], "Lift the cover of manhole %s." % ["A", "B", "C"][k], "Going downhill, the blockage lies between the last full one and the first dry one.", "", i.covers[k] + Vector3(0, 0.1, 0))
			_add("gas", done or s.has("gas%d" % b), ["gauge"], "Test the air in the dry manhole.", "When there's enough sewer gas to kill you, you can't smell it.", "", i.covers[b] + Vector3(0, 0.1, 0))
			_add("jet", done, ["hold"], "Send the jet up the pipe from the dry one.", "The jet pulls itself uphill to the blockage, and what it breaks up washes down past you.", "", i.covers[b] + Vector3(0, 0.1, 0))
			for k in 3:
				_add("close%d" % k, not s.has("open%d" % k), ["hands"], "Put the cover of manhole %s back." % ["A", "B", "C"][k], "", "", i.covers[k] + Vector3(0, 0.1, 0))
	_report()


func _main(i: Dictionary, s: Dictionary, leak: bool) -> void:
	var fixed := s.has("clamped")
	var d := int(n.pipes[i.pipe].d)
	_cones()
	if leak:
		_add("mark", i.has("mark") or s.has("dug"), ["mark"], "Walk along the main and listen. Mark the pavement where it's loudest.", "Stand still: your own footsteps drown it out.", "", i.at)
	_add("811", crew.did("marked") > 0, ["page", "{tablet}, then Call 811"], "Call 811.", "Gas and telephone lines run in the same street.")
	for v: int in i.shut:
		_valve(v, true, fixed, "These two cut off this block and nobody else.")
	_fetch("clamp_%d" % d, fixed)
	_fetch("chlorine", s.has("clean"))
	var at: Vector3 = i.at + Vector3(0, 0.12, 0)
	_add("break", s.has("dug") or t._broken() >= 1.0, ["hold"], "Break up the pavement with the jackhammer.", "It works from the spot nearest you to the far end. If you let go, it goes on where you stopped.", "", at)
	_add("dig", s.has("dug"), ["hold"], "Dig down to the main.", "", "", at)
	_add("clean", s.has("clean"), ["hold"], "Clean the pipe, and swab the clamp with chlorine.", "People drink this water.", "", at)
	_add("clamp", fixed, ["hold"], "Tighten the clamp around the pipe.", "", "", at)
	_valve(i.shut[0], false, false, "Open one first, so the air has somewhere to go.")
	_valve(i.shut[1], false, false, "Now the other. A valve left shut is your next call.")
	_flush(i.hyd[0], fixed and t._clean(), "It carries out the air, dirt and chlorine.")
	_shut_hydrant(i.hyd[0], false)
	_fetch("patch", s.has("filled"))
	_add("fill", s.has("filled"), ["hold"], "Fill the hole and patch the street.", "The clamp is holding under pressure, nice and dry.", "", at)


func _house(i: Dictionary, s: Dictionary, kind: String) -> void:
	var h: int = i.hyd[0]
	var pit: Vector3 = i.at + Vector3(0, 0.1, 0)
	var curb: Vector3 = (t.things.curb_box as Node3D).global_position
	var end: bool = s.has("good")
	_gauge("street", h, t._gauged(), "Put the gauge on the hydrant.", "If the street has no pressure, it's not the house.")
	_add("lid", s.has("lid") or end, ["hands"], "Lift the lid of the meter %s." % ("box" if t.wet else "pit"), "", "", pit)
	_add("read", crew.did("read") > 0, ["gauge"], "Check the pressure on both sides of the meter.", tells[kind], "", pit)
	if kind == "curb_shut":
		_add("curb", i.curb >= 1.0, ["turn"], "Open the curb valve.", "Somebody shut it when the house was empty.", "", curb)
	else:
		_add("curb_c", i.meter == "good" or i.curb <= 0.0, ["turn"], "Close the curb valve.", "Or you'll be standing under a fountain.", "", curb)
		_fetch("water_meter", i.meter == "good")
		_add("swap", i.meter == "good", ["hold"], "Change the meter.", "", "", pit)
		_add("curb_o", i.curb >= 1.0, ["turn"], "Open the curb valve again.", "", "", curb)
	_add("good", end, ["gauge"], "Take both readings again.", "", "", pit)
	_add("shut", s.has("shut") and not s.has("lid"), ["hands"], "Put the lid back.", "People walk here in the dark.", "", pit)
