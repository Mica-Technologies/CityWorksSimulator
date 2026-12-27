class_name CellCoach
extends CrewCoach
## The walk-through for the cell technician. Steps are written as if every door were open and the technician
## already up there; `_way_there` puts the gate, the cabinets, the elevator, the harness and the climb in front
## of whichever step needs them.

const LESSONS := {
	"ce_first": ["A cell on a street light", "The network desk, the meter, a breaker. Watch the bars come back.", "small_breaker"],
	"ce_site": ["First visit to a big site", "Gate, cabinets, laptop, log. One sector has no power.", "breaker"],
	"ce_power": ["What keeps a site running", "Rectifiers and batteries.", "rectifier"],
	"ce_fiber": ["One speck of dust", "Look at the glass before you plug it in.", "fibre_dirty"],
	"ce_climb": ["Up the tower", "Lock the sector, harness, RF monitor, two lanyards, and a wet jumper.", "vswr"],
	"ce_pim": ["Rust that makes noise", "Clean it, torque it, test it again.", "pim"],
	"ce_storm": ["After the storm", "Swing an antenna back to where it belongs.", "tilt"],
	"ce_audit": ["The yearly visit", "Every reading, and one thing that's missing.", "audit"],
}
const TELLS := {
	"small_breaker": "No lamps at all, 120 volts in and nothing out of the breaker.",
	"small_modem": "It had power, but never got past red lamps.",
	"breaker": "The radio head didn't answer, and its breaker passed no power.",
	"radio": "The head didn't answer, even with 54 volts on its supply.",
	"filter": "The fans turned, but hardly any air moved.",
	"fan": "No air moved at all: the fans had stopped.",
	"gen_fuel": "The starting battery was good, so it needed fuel.",
	"gen_battery": "7.9 volts will click a starter but never turn it.",
	"audit": "The bare post at the foot of the tower.",
	"rectifier": "Street power on, and under 50 volts on the test points: nothing was charging.",
	"battery": "One block at 10.4 volts among neighbors at 13.5.",
	"gps": "The clock antenna drew no current.",
	"fibre_dirty": "Some light came through, but not enough, and the scope showed dirt.",
	"fibre_cut": "No light at all, and the glass ended 12 m away.",
	"vswr": "Half the voltage came back, from 0.2 m above the radio.",
	"pim": "The noise came only with traffic: strong signals mixing in a rusty joint.",
	"tilt": "Every reading was good, but the bars were in the wrong place.",
}

var trade: CellTrade:
	get: return crew as CellTrade


func _init() -> void:
	lessons = LESSONS
	tells = TELLS


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"use": return "{hands} for bare hands, point at it, {use}"
			"hold": return "{hands} for bare hands, point at it, hold {work}"
			"phone": return "{tablet}, then Phone"
			"lock": return "{keys} for the laptop, {use} at the baseband, then press " + ("Lock" if step.act[2] else "Unlock")
			"climb": return "{hands} for bare hands, {use} at the ladder, then pick the sector"
			"down": return "{down}"
	return super()


# ---------------------------------------------------------------- writing a step

func _part(name_: String) -> Usable:
	return trade.art().uses.get(name_) if trade.art() else trade.small().uses.get(name_)


## Zone, for `_way_there`: "r" and "p" for the two cabinets, "yard", "up", "box", "van", or "" for anywhere.
func _step(zone: String, id: String, done: bool, act: Array, do: String, why := "", know := "", at: Variant = null) -> void:
	_add(id, done, act, do, why, know, at)
	_plan[-1].zone = zone


func _at(zone: String, id: String, done: bool, verb: String, part: String, do: String, why := "", know := "") -> void:
	_step(zone, id, done, [verb, part], do, why, know, _part(part))


func _phone(what: String, done: bool, do: String, why: String, know := "") -> void:
	_step("", what, done, ["phone", what], do, why, know)


func _need(part: String, fitted: bool, why := "") -> void:
	_fetch(part, fitted, why)
	_plan[-1].zone = "van"


## A reading before the repair.
func _measure(zone: String, part: String, do: String, why: String, know: String) -> void:
	_at(zone, "find_" + part, trade.fixed() or trade.seen.has(_part(part).probe), "meter", part, do, why, know)


# ---------------------------------------------------------------- the jobs

func _make() -> void:
	if trade.art():
		_site()
	else:
		_small()
	_way_there()


func _small() -> void:
	var ok := trade.fixed()
	var i: Dictionary = _job.info
	_drive(45.0)
	_phone("told", i.get("told", false), "Tell the network desk you're starting.", "Check the bars on your phone while you're at it.", "The desk knows")
	if _job.kind == "small_breaker":
		_measure("box", "sc_breaker", "Meter the breaker.", "No lamps at all, so start where the power comes in.", "120 V in, nothing out")
		_at("box", "fit", ok, "use", "sc_breaker", "Reset the breaker.", "Just once. If it trips again, something behind it is shorted.", "It stays in")
	else:
		_measure("box", "sc_modem", "Meter the radio and modem.", "Red lamps mean it has power. What it's missing is the network.", "48 V, but it never finds the network")
		_need("c_modem", ok)
		_at("box", "fit", ok, "use", "sc_modem", "Put in the new modem.", "", "Steady green")
	_at("box", "after", ok and trade.proved(), "meter", "sc_modem", "Meter it again.", "Your own phone will show it too: full bars.", "On the network")
	_at("", "shut", ok and trade.proved() and trade.shut(), "use", "sc_door", "Shut the box.", "", "Shut")
	_phone("back", i.get("back", false), "Tell the desk you're done.", "", "The desk knows")
	_report("Pick what was really wrong.")


func _site() -> void:
	var a := trade.art()
	var r := a.site.rec
	var k: String = _job.kind
	var q: String = _job.sector
	var up := q.to_upper()
	var s: Dictionary = r.sectors[q]
	var ok := trade.fixed()
	var i: Dictionary = _job.info
	var aloft := k in CellTrade.ALOFT
	_drive({"roof": 100.0, "water": 90.0}.get(a.site.kind, 45.0))
	_phone("told", i.get("told", false), "Tell the network desk you're starting at %s." % a.site.title, "They see every alarm you set off.", "The desk knows")
	if k != "audit":
		_step("r", "laptop", ok or trade.seen.has("laptop"), ["second", "baseband"], "Plug the laptop into the baseband and read the alarms.", "Always start with the alarms. The site's been watching itself since the last visit.", "Alarms read", _part("baseband"))
	match k:
		"breaker":
			_measure("p", "breaker_" + q, "Meter sector %s's breaker, in the power cabinet." % up, "A radio head that doesn't answer is either dead or has no power. This tells you which.", "54 V in and nothing out: it's tripped")
			_at("p", "fit", ok, "use", "breaker_" + q, "Push the breaker back in.", "Just once. If it pops out again, leave it out.", "Sector %s has power" % up)
		"filter", "fan":
			_measure("r", "fan", "Meter the air at the fans.", "The radios' brain shuts itself off at around 160 °F.", "The fans turn, but hardly any air moves" if k == "filter" else "The fans have stopped")
			_need("c_filter" if k == "filter" else "c_fans", ok)
			_at("r", "fit", ok, "use", k, "Slide in a clean filter." if k == "filter" else "Push in the new fan tray.", "It's behind the grille at the foot of the cabinet." if k == "filter" else "You can swap it live.", "Air moves again")
		"gps":
			_measure("yard", "gps", "Meter the clock antenna, the white mushroom beside the cabinets.", "Every site sends on the same clock. It should be 40 mA.", "It draws nothing: water in it")
			_need("c_gps", ok)
			_at("yard", "fit", ok, "use", "gps", "Put on the new clock antenna.", "", "New antenna on")
		"rectifier":
			_measure("p", "dc", "Meter the 48 V test points.", "54 V with the rectifiers working.", "Under 50 V: it's running on batteries")
			for n: String in ["2", "3"]:
				var bare := int(not r.power.rectifiers["2"].ok) + int(not r.power.rectifiers["3"].ok)
				var have := Kit.carried.filter(func(c: Dictionary) -> bool: return c.type == "c_rectifier" and c.new).size()
				if n == "2":
					_need("c_rectifier", have >= bare)
					_plan[-1].done = have >= bare
					_plan[-1].do = "Take two rectifiers from the van." if have == 0 else "Now get the second one."
				_at("p", "fit" + n, r.power.rectifiers[n].ok, "use", "rect" + n, "Pull the dark rectifier %s and push in a new one." % n, "You can swap them live. The site stays on.", "Rectifier %s works" % n)
		"battery":
			_measure("p", "block23", "Meter the third block of string 2, on the lower shelf.", "It's bulging. Its neighbors are at 13.5 V.", "10.4 V: one dead block")
			_need("c_battery", ok)
			_at("p", "fit", ok, "use", "block23", "Change the whole string.", "A new block mixed in with old ones wears out in a year.", "New string in")
		"gen_fuel", "gen_battery":
			_measure("yard", "gen_battery", "Meter the generator's starting battery.", "A good one reads 12.7 V.", "The battery is good, so it has no fuel" if k == "gen_fuel" else "7.9 V: dead")
			if k == "gen_fuel":
				_at("yard", "valve", r.generator.valve, "use", "valve", "Open the fuel valve.", "Somebody shut it to change the filter and went to lunch.", "The valve is open")
			else:
				_need("c_start_battery", ok)
				_at("yard", "fit", ok, "use", "gen_battery", "Put in the new battery.", "", "New battery in")
			_generator(ok and trade.proved())
		"fibre_dirty", "fibre_cut":
			_measure("r", "panel", "Meter the light at the fiber connector.", "-8 dBm is good. Under -18 the site drops off.", "Too little light, and dirt on the glass" if k == "fibre_dirty" else "No light: the glass ends at 12 m")
			if k == "fibre_dirty":
				_need("c_fiber", ok)
				_at("r", "fit", ok, "use", "panel", "Clean the connector and plug it back in.", "Dry wipe, one way, one stroke. Look at it, then plug it in.", "Light is through")
			else:
				_need("c_splice", ok)
				_at("yard", "fit", ok, "use", "fibre", "Splice the fiber at the lid just inside the gate.", "Clean it, cut it, melt the ends together.", "Light is through")
		"audit": _audit()
	if aloft:
		_aloft(k, q, up, s, ok)
	elif PROOF_IN.has(k):
		_at(PROOF_IN[k], "after", ok and trade.proved(), "meter", trade._with_sector(CellTrade.PROOF[k][2]), "Meter it again.", "Same spot as before. Without a reading, you're only hoping it's fixed.", "The reading is good")
	_at("r", "log", i.get("signed", false), "use", "log", "Write the site log.", "What you found, what you did, what it reads now. It's on the shelf in the radio cabinet.", "Log written")
	for d: Array in [["cab_r", "Shut the radio cabinet."], ["cab_p", "Shut the power cabinet."], ["gate", "Shut the gate behind you."]]:
		if d[0] != "gate" or a._nodes.has("gate_l"):
			_at("", "shut_" + str(d[0]), i.get("signed", false) and not a.open("gate_l" if d[0] == "gate" else d[0]), "use", d[0], d[1], "", "")
	if a.site.kind == "roof":
		_step("", "home", not _on_roof(), ["use", "down"], "Take the elevator down.", "", "", trade.world.lifts.get("roof"))
	_phone("back", i.get("back", false), "Tell the desk you're done.", "", "The desk knows")
	_report("Pick what was really wrong." if k != "audit" else "")


## Where the reading that proves each repair is taken.
const PROOF_IN := {"breaker": "p", "filter": "r", "fan": "r", "gps": "yard", "rectifier": "p", "battery": "p", "fibre_dirty": "r", "fibre_cut": "r"}


func _generator(over: bool) -> void:
	var g: Dictionary = trade.art().site.rec.generator
	_at("yard", "start", over or g.running, "use", "generator", "Start the generator.", "It has to pass a test with someone watching.", "It runs")
	_at("yard", "after", over, "meter", "generator", "Meter its output.", "240 V.", "240 V")
	_at("yard", "stop", over and not g.running, "use", "generator", "Stop it. It goes back to standby.", "", "On standby")


func _audit() -> void:
	var left := trade.rounds_left()
	for x: Array in [["light", "r", "panel", "Meter the light in the fiber."], ["fan", "r", "fan", "Meter the air at the fans."], ["dc", "p", "dc", "Meter the 48 V test points."], ["block11", "p", "block12", "Meter a block of battery string 1."],
		["block21", "p", "block22", "Meter a block of string 2."], ["gps", "yard", "gps", "Meter the clock antenna."], ["gen_battery", "yard", "gen_battery", "Meter the generator's starting battery."]]:
		_at(x[1], "take_" + str(x[0]), x[0] not in left, "meter", x[2], x[3], "Take the same readings every year. Slow changes only show up on paper.", "")
	_generator(str(trade.seen.get("generator", "")) == "240 V")
	var there: bool = trade.art().site.rec.yard.sign
	_need("c_sign", there, "The post at the foot of the tower is bare. Somebody took the warning sign.")
	_at("yard", "fit", there, "use", "rf_sign", "Put up the new RF warning.", "The next person to walk up here may not know what those white boxes do.", "The sign is up")


func _aloft(k: String, q: String, up: String, s: Dictionary, ok: bool) -> void:
	if k == "radio":
		_measure("p", "breaker_" + q, "Meter sector %s's breaker, in the power cabinet." % up, "Is it dead, or just missing power? Find out before you climb.", "54 V in and out: the head itself is dead")
		_need("c_radio", ok, "It weighs 40 pounds. It goes up on the rope, not on your back.")
	elif k == "vswr":
		_need("c_jumper", ok, "It's a long way back down for a jumper.")
	elif k == "pim":
		_need("c_clean", s.clean)
	_step("r", "lock", ok or s.locked, ["lock", "lock_" + q, true], "Lock sector %s on the laptop." % up, "A live antenna cooks you, and you don't feel it. When it's locked, it sends nothing.", "Sector %s is locked" % up, _part("baseband"))
	match k:
		"radio":
			_at("up", "fit", ok, "use", "radio_" + q, "Hang the new radio head.", "Tie it off before you let go of it.", "New head up")
		"vswr":
			_measure("up", "jumper_" + q, "Put the cable analyzer on the jumper.", "It tells you how much comes back, and from how far up.", "VSWR 3.0, 0.2 m from the radio: water")
			_at("up", "fit", ok, "use", "jumper_" + q, "Put on a new jumper and wrap it.", "Three layers, with the last one wrapped from the bottom up so water runs off.", "New jumper on")
		"pim":
			_measure("up", "conn_" + q, "Put the PIM tester on the connector.", "It sends two strong tones and listens for a third that shouldn't be there.", "-83 dBm: rust, and a loose nut")
			_at("up", "loose", s.clean or not s.tight, "hold", "conn_" + q, "Back the nut off.", "", "The nut is off")
			_at("up", "clean", s.clean, "use", "conn_" + q, "Clean both faces.", "Brush, alcohol, dry cloth. No steel wool: it leaves crumbs, and crumbs make PIM.", "Bright metal")
			_at("up", "torque", ok, "hold", "conn_" + q, "Torque the nut to 8 newton meters.", "The wrench clicks when it's right. Going by feel is always wrong.", "8 newton meters")
		"tilt":
			var plan: bool = not trade.art().cell.off_plan(q)
			_measure("up", "mount_" + q, "Put the level and compass on the antenna mount.", "The plan is on the plate: which way it points, and how far down.", "28 degrees around and 5 down from where it belongs")
			_at("up", "loose", plan or not s.bolts, "hold", "mount_" + q, "Loosen the bolts.", "", "It moves by hand")
			_at("up", "aim", plan, "use", "mount_" + q, "Swing it a little at a time until it matches the plan.", "Watch the numbers as it moves.", "On plan")
			_at("up", "bolts", ok, "hold", "mount_" + q, "Tighten the bolts.", "", "Tight")
	if k != "radio":
		_at("up", "after", ok and trade.proved(), "meter", trade._with_sector(CellTrade.PROOF[k][2]), "Measure it again before you come down.", "You don't want to climb twice.", "The reading is good")
	_step("r", "unlock", ok and not s.locked, ["lock", "lock_" + q, false], "Unlock sector %s on the laptop." % up, "A sector somebody forgot to unlock looks just like a broken one.", "Sector %s is sending again" % up, _part("baseband"))
	if k == "radio":
		_step("r", "seen", ok and trade.proved(), ["second", "baseband"], "Read the laptop again.", "", "The new head is sending", _part("baseband"))


func _on_roof() -> bool:
	var s := trade.art().site
	var p := game.player.global_position
	return absf(p.y - s.pos.y) < 10.0 and Vector2(p.x - s.pos.x, p.z - s.pos.z).length() < 30.0


## Puts what has to be opened, put on, climbed or ridden in front of the step that is next.
func _way_there() -> void:
	var n := 0
	while n < _plan.size() and _plan[n].done:
		n += 1
	if n == _plan.size() or not _plan[n].has("zone"):
		return
	var zone: String = _plan[n].zone
	if zone == "" and game.player.perch.is_empty() or _plan[n].id == "drive":
		return
	var rest := _plan.slice(n)
	_plan = _plan.slice(0, n)
	var a := trade.art()
	if a == null:
		if zone == "box" and not trade.small().open:
			_at("", "box", false, "use", "sc_door", "Unlock the box on the pole.")
		_plan.append_array(rest)
		return
	var stop: String = "sector_" + str(_job.sector)
	if not game.player.perch.is_empty() and zone != "up":
		_step("", "come_down", false, ["down"], "Climb down.", "Always keep one lanyard clipped on, going down as well as up.")
	if a.site.kind == "roof":
		if zone == "van" and _on_roof():
			_step("", "lift_down", false, ["use", "down"], "Take the elevator down to the van.", "", "", trade.world.lifts.get("roof"))
		elif zone not in ["van", ""] and not _on_roof():
			_step("", "lift_up", false, ["use", "up"], "Go in at the door marked ROOF AND RADIO ROOM.", "The site is on the roof. A freight elevator goes up.", "", trade.world.lifts.get("street"))
	if zone in ["r", "p", "yard", "up"] and a._nodes.has("gate_l") and not a.open("gate_l"):
		_at("", "gate", false, "use", "gate", "Open the gate.")
	if zone in ["r", "p"] and not a.open("cab_" + zone):
		_at("", "cab", false, "use", "cab_" + zone, "Open the %s cabinet." % ("radio" if zone == "r" else "power"))
	if zone == "up" and game.player.perch.is_empty():
		if not _job.info.get("harness", false):
			_at("", "harness", false, "hold", "ladder", "Put on your harness at the foot of the ladder.", "Two lanyards. Always keep one clipped on.")
		if not _job.info.get("monitor", false):
			_at("", "monitor", false, "hold", "ladder", "Clip on your RF monitor.", "It goes off long before an antenna can hurt you.")
		_step("", "climb", false, ["climb", stop], "Clip on and climb to sector %s." % str(_job.sector).to_upper(), "It's locked, so it's quiet up there.", "", _part("ladder"))
	_plan.append_array(rest)
