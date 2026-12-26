class_name RadioCoach
extends CrewCoach
## The walk-through for the radio trade. The steps of a job at a site are written as if the gate were open and
## the technician already up there; `_way_there` puts the gate, the door, the elevator and the tower in front of
## whichever step needs them.

const LESSONS := {
	"ra_first": ["First radio on the bench", "Read a radio, fix its settings, write it back, try it on the air.", "plug_order"],
	"ra_car": ["A deaf radio in a police car", "Power up, power back, and a load to tell a cable from an antenna.", "car_coax"],
	"ra_site": ["First visit to a site", "Dispatch, the gate, the alarm unit, the log. A repeater that isn't sending.", "amp"],
	"ra_power": ["What keeps a site running", "Rectifiers and batteries.", "rectifier"],
	"ra_can": ["One weak channel", "Read the channels one by one, and tune a can.", "cavity"],
	"ra_climb": ["Up the tower", "Water in a jumper: prove it, turn the site off, climb, prove it again.", "wet_jumper"],
	"ra_dish": ["Aiming a dish", "The first peak is never the right one.", "dish"],
	"ra_clock": ["Strong and garbled", "{Sites} sites, one moment: when a clock slips.", "clock_slip"],
}
const TELLS := {
	"plug_order": "Every group was in the radio, but not where the crews expect them. The laptop marks what's different.",
	"plug_scan": "The first group had no scan mark. The radio could hear, but it was told not to listen.",
	"plug_alias": "Dispatch sees the name stored in the radio, and that name was SPARE 9.",
	"plug_controls": "NO SYSTEM everywhere is never a coverage problem. The radio was looking on channels the system stopped using long ago.",
	"wrong_tone": "The service monitor showed the tone it sends, and the tone the repeater waits for. They didn't match.",
	"plug_group": "A low tone is the system saying no: it didn't recognize the number behind channel 1.",
	"plug_nac": "Bars but no sound: it found the site and then ignored every call, because its access code was wrong.",
	"plug_id": "Two radios with one number. The system can only see one of them at a time.",
	"plug_key": "A warble is a scrambled call heard without the key. Slot 1 was empty.",
	"bricked": "It lit up for a second and went out: a radio cut off in the middle of a write only has half a program.",
	"plug_emergency": "The orange button wasn't set to do anything. Only a test catches that.",
	"car_coax": "12 watts came back, even with a load in place of the antenna. So it was the cable.",
	"car_whip": "12 watts came back, but nothing did with a load in place of the antenna. So it was the antenna.",
	"car_fuse": "12.7 volts before the fuse and none after it.",
	"amp": "The repeater heard fine but sent 0 watts.",
	"rectifier": "Under 50 volts with the street power on: the batteries were carrying the site.",
	"battery": "One block at 10.4 volts among three at 13.",
	"generator_fuel": "Its starting battery was good, but it still didn't fire. The valve at the tank was shut.",
	"generator_battery": "7.9 volts in a 12 volt battery.",
	"gps": "No satellites, and 0 mA to the antenna. A wet antenna draws nothing.",
	"air": "The fan ran and the shelter was hot. 4 microfarads where there should be 40.",
	"ground_bar": "40 ohms, and the bare ends of wires where the copper had been.",
	"door_wire": "The door was locked and shut, and the wire to its switch read open.",
	"arrestor": "Everyone could hear the site, but it couldn't hear anyone. The arrestor in the receive line had a scorch mark.",
	"cavity": "One channel of six was low, and one nut was loose.",
	"base_station": "35 watts right at the drawer, before the antenna even comes into it.",
	"duplexer": "-118 dBm with the repeater quiet, and 20 worse while it was sending. Its own transmitter was deafening it.",
	"wet_jumper": "A quarter of the power came back, and the spike was at the very top of the line.",
	"tower_amp": "The receivers were 14 dB down, but there was no scorch mark below.",
	"rust": "The noise followed the phone carrier's busy hours.",
	"crushed_coax": "The spike was at 29 m, halfway up. Neither end was bad.",
	"dish": "-68 dBm where it was built for -42, and its bolts showed bright metal.",
	"clock_slip": "Strong but garbled is never a coverage problem. The clock was 61 microseconds late and still said LOCK.",
	"fibre_cut": "No light, and the glass ended 12 m away.",
	"door_lock": "The gate stood open and the lock was cut.",
	"tower_light": "120 volts at a dark lamp.",
	"controller": "54 volts at a controller with no lamps lit.",
}

var trade: RadioTrade:
	get: return crew as RadioTrade


var _words := {"sites": "five", "others": "four"}


## How many sites this map has, in words.
func count(w: Dictionary) -> void:
	_words = w
	lessons = LESSONS.duplicate(true)
	lessons.ra_clock[1] = lessons.ra_clock[1].format(w)


func _init() -> void:
	lessons = LESSONS
	tells = TELLS


func _watch() -> void:
	var u := game.player.target
	if u and u.info.get("of") is SiteArt and u.part == "alarm":
		_seen.alarm = true
	if u and u.info.get("of") is SiteArt and u.part == "log":
		_seen.log = true


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"use", "hold": return "{hands} for bare hands, point at it, " + ("{use}" if step.act[0] == "use" else "hold {work}")
			"look": return "Go up to it and point at it"
			"phone": return "{tablet}, then Phone"
			"bench": return str(step.act[1])
			"climb": return "{hands} for bare hands, {use} at the ladder, then pick the place"
			"down": return "{down}"
	return super()


# ---------------------------------------------------------------- writing a step

func _part(name_: String) -> Usable:
	if _job.has("where"):
		return trade.art().uses.get(name_)
	return trade.shop.uses.get(name_) if is_instance_valid(trade.shop) else null


## Zone, for `_way_there`: "in" the shelter, in the "yard", "up:<stop>", "van", or "" for anywhere.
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


## As many of one part as are still to be fitted, in one walk.
func _two(part: String, left: int) -> void:
	var have := Kit.carried.filter(func(c: Dictionary) -> bool: return c.type == part and c.new).size()
	_need(part, have >= left)
	_plan[-1].done = have >= left
	if left == 2:
		_plan[-1].do = "Take two from the van: %s." % Kit.low(part) if have == 0 else "Now get the second one."


## A reading before the repair.
func _measure(zone: String, part: String, do: String, why: String, know: String) -> void:
	_at(zone, "find_" + part, trade.fixed() or trade.seen.has(_part(part).probe), "meter", part, do, why, know)


## The same with the test set.
func _test(zone: String, part: String, do: String, why: String, know: String) -> void:
	_at(zone, "set_" + part, trade.fixed() or trade.seen.has(RadioKit.PAGE[RadioKit.plain(part)]), "second", part, do, why, know)


# ---------------------------------------------------------------- the jobs

func _make() -> void:
	if not _job.has("fault"):
		return
	if _job.has("where"):
		_site()
		_way_there()
	else:
		_shop()


func _shop() -> void:
	_add("drive", is_instance_valid(trade.shop) and crew.far(_job) < 60.0, ["drive"], "Go to %s, at the back of headquarters." % trade.company, "{map} shows the way. \"Skip the drive\" on the job page takes you straight there.", "", crew.base().at(14.0, 1.0, 6.0))
	if not is_instance_valid(trade.shop):
		_add("wait", false, ["wait"], "Wait a moment for the shop.")
		return
	var ok := trade.fixed()
	var r: Dictionary = trade.world.net.radios[_job.target]
	if r.has("car"):
		_car(ok)
	else:
		_at("", "try", ok or trade.seen.has("talk"), "use", "radio", "Try the radio on the air.", "Hear it for yourself. Half of what people report about a radio turns out to be something else.", "It does just what they said")
		if _job.kind == "wrong_tone":
			_at("", "tone", ok or trade.seen.has("air"), "use", "monitor", "See what it sends on the service monitor.", "A plain repeater listens for one tone. The monitor shows the tone this radio sends.", "It sends the wrong tone")
		if _job.kind == "bricked":
			_step("", "recover", ok, ["bench", "{use} at the laptop, press Recover, then wait for the bar", "Recover"], "Start it in recovery on the laptop.", "It only has half a program. Recovery loads all of it. Don't close the page before the bar is full.", "The radio is working again", _part("laptop"))
		else:
			_step("", "read", ok or trade.seen.has("settings"), ["bench", "{use} at the laptop, then press Read", "Read"], "Read the radio with the laptop.", "It compares what is in the radio with the standard file, and marks any differences in amber.", "Something doesn't match the standard file", _part("laptop"))
			_step("", "write", ok, ["bench", "Set what is marked in amber, press Write, wait for the bar", "Write"], "Fix what's marked, and write it back.", "Look for the page with a number after its name. Leave the cable alone until the bar is full: a broken write kills the radio.", "It matches the standard file", _part("laptop"))
		if _job.kind == "plug_emergency":
			_phone("told", _job.info.get("told", false), "Tell dispatch you're going to press an emergency button.", "Otherwise every car in the city comes racing to you.", "Dispatch expects the alarm")
		_at("", "proof", _job.info.get("tried", false), "use", "radio", "Try it on the air again.", "Written doesn't mean working. Dispatch answers with the crew's name.", "Loud and clear")
	_at("", "tag", _job.info.get("signed", false), "use", "tag", "Write the tag." if not r.has("car") else "Write up the work order.", "Which radio, what was wrong, what you did. It'll save time when this fault comes up again.")
	_report("Pick what was really wrong.")


func _car(ok: bool) -> void:
	if _job.kind == "car_fuse":
		_measure("", "fuse", "Meter the fuse.", "For a dead radio, start where its power comes in.", "Power before the fuse, none after")
		_need("r_fuse", ok, "Use the same size. With a bigger fuse, the wire burns instead.")
		_at("", "fit", ok, "use", "fuse", "Put in the new fuse.", "Look for what blew it first: here a wire had rubbed bare on the new light bar's bracket.", "The radio starts")
	else:
		_measure("", "head", "Meter the power behind the radio.", "Up is what the radio sends. Back is what never made it out of the car.", "A third of the power comes back")
		_measure("", "whip", "Meter at the antenna mount: that puts a load in its place.", "If power still comes back with a good load up there, the cable is bad. If it doesn't, the antenna is.", "It's the cable" if _job.kind == "car_coax" else "It's the antenna")
		var p: String = "r_mobile_cable" if _job.kind == "car_coax" else "r_whip"
		_need(p, ok)
		if _job.kind == "car_coax":
			_at("", "fit", ok, "use", "cable", "Run the new cable.", "Keep it clear of the spare tire this time.", "New cable in")
		else:
			_at("", "fit", ok, "use", "whip", "Put on the new mount and antenna.", "Get down to clean metal: the roof is half of the antenna.", "New antenna on")
	_at("", "after", trade.proved() and ok, "meter", RadioTrade.PROOF[_job.kind][2], "Meter it again.", "Use the same spot as before, so you can compare the two readings.", "The reading is good")
	_at("", "proof", _job.info.get("tried", false), "use", "head", "Call dispatch from the vehicle.", "", "Loud and clear")


func _site() -> void:
	var a := trade.art()
	var s := a.site
	var r := s.rec
	var k: String = _job.kind
	var ok := trade.fixed()
	var i: Dictionary = _job.info
	_drive(100.0 if s.kind == "roof" else 45.0)
	_phone("told", i.get("told", false), "Call dispatch: you're going in at %s." % s.title, "The door alarm rings at their desk, and if the site goes quiet they need to know why.", "Dispatch knows")
	if k == "door_lock":
		_phone("police", i.get("police", false), "Ask for the police before you go in.", "The lock is cut, and whoever did it may still be in there.", "Police checked: nobody there")
	if k == "tower_light":
		_phone("light", r.light.reported, "Report the light to the aviation office.", "A dark tower is a danger to aircraft. They warn pilots until it's lit again.", "The aviation office knows")
	# With all of it done the alarm goes on again, and this step is over.
	var over: bool = ok and trade.proved() and trade.clean() and i.get("signed", false)
	_at("in", "keypad", not r.door.armed or over, "use", "keypad", "Turn off the door alarm at the keypad.", "It's on the wall beside the door.", "Door alarm off")
	_at("in", "alarms", ok or _seen.has("alarm"), "look", "alarm", "Read the alarm unit, in the first rack.", "Always start with the alarm unit. It's been watching the site since the last visit.", "Alarm unit read")
	match k:
		"wet_jumper", "crushed_coax":
			_measure("in", "meter", "Meter the power going up and coming back.", "Less than 1 W should come back.", "A lot of the power comes back")
			_test("in", "arrestor_tx", "Put the test set on the transmit line, where it leaves the shelter.", "It shows how far up the problem is. The run is 53 m long.", "The spike is at the very top: the jumper" if k == "wet_jumper" else "The spike is at 29 m: the cable itself")
			if k == "wet_jumper":
				_need("r_jumper", ok, "It's a long way back down for a jumper.")
				_off(ok)
				_at("up:jumper", "fit", ok, "use", "jumper", "Put on a new jumper and wrap it.", "Three layers, with the last one wrapped from the bottom up so water runs off.", "New jumper on")
			else:
				_need("r_cable", ok)
				_off(ok)
				_at("yard", "fit", ok, "use", "coax", "Run the new cable.", "The riggers' winch pulls it up from the bridge between the shelter and the tower.", "New cable up")
		"arrestor":
			_measure("in", "splitter", "Meter the receivers.", "People can hear this site but it can't hear them, so start on the receive side. -118 dBm is good.", "The receivers are 25 dB down")
			_test("in", "arrestor_rx", "Put the test set on the receive arrestor.", "A blown arrestor shows up as a break right at the entry.", "The spike is right here, with a scorch mark")
			_need("r_arrestor", ok)
			_at("in", "fit", ok, "use", "arrestor_rx", "Put in the new arrestor.", "It did its job: the lightning stopped here and not in the racks.", "New arrestor in")
		"tower_amp":
			_measure("in", "splitter", "Meter the receivers.", "-118 dBm is good.", "The receivers are 14 dB down")
			_need("r_tower_amp", ok)
			_off(ok)
			_measure("up:tower_amp", "tower_amp", "Meter the amplifier's current.", "It should be 150 mA.", "It draws nothing")
			_at("up:tower_amp", "fit", ok, "use", "tower_amp", "Put in the new amplifier.", "It makes up for what the long cable loses.", "New amplifier up")
		"rust":
			_measure("in", "splitter", "Meter the receivers.", "-118 dBm is good.", "Something is drowning out the receivers")
			_test("in", "splitter", "Look at the receive band with the test set.", "If the floor rises across the whole band, the noise is coming from close by.", "The noise floor is up")
			_need("r_clamp", ok)
			_off(ok)
			_at("up:joint", "fit", ok, "use", "joint", "Clean off the rusty clamp and put on a new one.", "Rust between two pieces of metal mixes strong signals into new ones, and one of those lands on our channel.", "Clean joint, new clamp")
		"cavity":
			_measure("in", "can3", "Meter channel 3 at its can.", "The channels take turns, so one bad channel is one call in five. The other cans show 37 W.", "Channel 3 is low, and its nut is loose")
			_at("in", "turn", absf(float(r.cans["3"].off)) < 0.3, "use", "can3", "Turn the brass rod, a little at a time, until the power is back.", "It drifted out of tune in the heat.", "37 W again")
			_at("in", "nut", r.cans["3"].nut, "hold", "can3", "Tighten the nut.", "Leave it loose and you'll be back next month.", "Nut tight")
		"base_station":
			var st: Dictionary = r.stations["4"]
			var new_: bool = float(st.most) > 95.0
			_measure("in", "station4", "Meter channel 4 at its drawer.", "This is before the cans and the cable, so whatever's wrong here is in the drawer.", "35 W of 100")
			_at("in", "out", new_ or s.locked.has(4), "use", "station4", "Take channel 4 out of service.", "Calls go to the other channels while you work, so nobody gets cut off.", "Channel 4 is out")
			_need("r_station", new_)
			_at("in", "swap", new_, "hold", "station4", "Change the drawer.", "", "New drawer in")
			_at("in", "load", new_ and st.settings, "use", "station4", "Load its settings.", "A new drawer doesn't know its channel yet.", "Settings loaded")
			_at("in", "in", new_ and not s.locked.has(4), "use", "station4", "Put channel 4 back in service.", "", "Channel 4 is back")
		"gps":
			_measure("in", "clock", "Meter the clock.", "The site keeps time on its own for a few hours after losing the satellites.", "No satellites")
			_measure("yard", "gps", "Meter the clock antenna outside.", "It should be 40 mA.", "It draws nothing: water in it")
			_need("r_clock_antenna", ok)
			_at("yard", "fit", ok, "use", "gps", "Put on the new clock antenna.", "", "New antenna on")
		"clock_slip":
			_measure("in", "clock", "Meter the clock.", "All %s sites send at the same moment. A late one sounds like an echo." % _words.sites, "61 microseconds late, but it says LOCK")
			_at("in", "fit", ok, "use", "clock", "Set the launch delay back to zero.", "", "The clock is right")
		"fibre_cut":
			_measure("in", "link", "Meter the link.", "-8 to -20 dBm of light is good.", "No light: the glass ends at 12 m")
			_need("r_splice", ok)
			_at("yard", "fit", ok, "use", "fibre", "Splice the fiber at the case in the ground.", "Clean it, cut it, melt the ends together. A good splice loses less than a tenth of a decibel.", "Light is through")
		"dish":
			_measure("in", "link", "Meter the link.", "It was built for -42 dBm.", "26 dB too low")
			_at("up:dish", "aim", absf(float(r.link.aim)) <= 0.5, "use", "dish", "Swing the dish a little at a time, and go past the first peak.", "A dish picks up a little to each side of where it's aimed. The true peak is much higher: near -42.", "On the true peak")
			_at("up:dish", "bolts", r.link.bolts, "hold", "dish", "Tighten the bolts.", "", "Bolts tight")
		"air":
			_measure("in", "lead", "Meter the temperature.", "Above 35 degrees the drawers start turning themselves off.", "Near 40 degrees in here")
			_at("in", "lead", ok or int(r.air.lead) == 2, "use", "lead", "Switch the lead to the other air conditioner.", "Cool the place down first, then find out why it got hot.", "Number 2 cools the shelter")
			_measure("yard", "air1", "Meter the capacitor in number 1, outside.", "The fan runs but the compressor doesn't. That's almost always the capacitor.", "4 microfarads of 40")
			_need("r_capacitor", ok)
			_at("yard", "fit", ok, "use", "air1", "Put in the new capacitor.", "", "The compressor starts")
		"rectifier":
			_measure("in", "breaker", "Meter the direct current.", "54 V with the rectifiers working.", "Under 50 V: it's running on batteries")
			_two("r_rectifier", int(not r.power.rectifiers["2"].ok) + int(not r.power.rectifiers["3"].ok))
			for q: String in ["2", "3"]:
				_at("in", "fit" + q, r.power.rectifiers[q].ok, "use", "rect" + q, "Pull the dark rectifier %s and push in a new one." % q, "You can swap them live. The site stays on.", "Rectifier %s works" % q)
		"battery":
			_measure("in", "block23", "Meter the third block of string 2.", "It's bulging. Its neighbors are at 13 V.", "10.4 V: one dead block")
			_need("r_battery", ok)
			_at("in", "fit", ok, "use", "block23", "Change the whole string.", "A new block mixed in with old ones wears out in a year.", "New string in")
		"generator_fuel", "generator_battery":
			_measure("yard", "gen_battery", "Meter the generator's starting battery.", "A good one reads 12.7 V.", "The battery is good, so it has no fuel" if k == "generator_fuel" else "7.9 V: dead")
			if k == "generator_fuel":
				_at("yard", "valve", r.generator.valve, "use", "valve", "Open the fuel valve at the tank.", "Somebody shut it to change the filter and went to lunch.", "The valve is open")
			else:
				_need("r_start_battery", float(r.generator.battery) > 11.0)
				_at("yard", "fit", float(r.generator.battery) > 11.0, "use", "gen_battery", "Put in the new battery.", "", "New battery in")
			_at("yard", "start", trade.proved() and ok or r.generator.running, "use", "generator", "Start the generator.", "It failed its test, so now it has to pass one.", "It runs")
			_at("yard", "after", trade.proved() and ok, "meter", "generator", "Meter its output.", "240 V.", "240 V")
			_at("yard", "stop", ok and trade.proved() and not r.generator.running, "use", "generator", "Stop it. It goes back to standby.", "", "On standby")
		"ground_bar":
			_measure("in", "ground", "Meter the ground.", "It should be under 5 ohms, so lightning goes there and not through the racks.", "40 ohms: the bar was stolen")
			_need("r_ground_bar", ok)
			_at("in", "fit", ok, "use", "ground", "Bolt up the new ground bar.", "", "Every wire connected")
		"door_wire":
			_measure("in", "keypad", "Meter the door switch at the keypad.", "The door is shut and locked, so the switch should read closed.", "Open: the wire is chewed through")
			_need("r_wire", ok)
			_at("in", "fit", ok, "hold", "keypad", "Run a new wire, with mesh over the hole.", "", "New wire")
		"door_lock":
			_two("r_lock", int(not r.yard.gate) + int(not r.door.lock))
			_at("gate", "lock_gate", r.yard.gate, "hold", "gate", "Put a new lock on the gate.", "", "New lock on the gate")
			_at("yard", "lock_door", r.door.lock, "hold", "door", "Put a new lock on the shelter door.", "", "New lock on the door")
		"tower_light":
			_need("r_beacon", r.light.lamp)
			_off(ok)
			_measure("up:beacon", "beacon", "Meter the lamp's supply.", "Power but no light means the lamp. No power means the wire.", "120 V at a dark lamp")
			_at("up:beacon", "fit", ok, "use", "beacon", "Put in the new lamp.", "", "The light flashes")
			_phone("light_ok", i.get("light_ok", false), "Tell the aviation office it's working again.", "Until you do, they keep telling every pilot to stay clear.", "The aviation office knows")
		"controller":
			_measure("in", "breaker", "Meter the direct current.", "A dead controller and a power loss look the same from the road.", "54 V: the power is good")
			_at("in", "fit", ok, "use", "controller", "Reset the site controller.", "", "It restarts")
		"duplexer":
			_measure("in", "notch2", "Meter the repeater, quiet and sending.", "It sends and receives on one antenna. The duplexer keeps the two apart.", "20 dB worse while it sends")
			var q: Dictionary = trade.world.net.repeaters[_job.target]
			for n: int in [1, 2]:
				_at("in", "turn%d" % n, absf(float(q.rods[n])) <= 0.06, "use", "notch%d" % (n + 1), "Turn rod %d until the two numbers meet." % (n + 1), "Its nut is loose, so it drifted.", "Rod %d is back" % (n + 1))
				_at("in", "nut%d" % n, q.nuts[n], "hold", "notch%d" % (n + 1), "Tighten its nut.", "", "Nut %d tight" % (n + 1))
		"amp":
			_measure("in", "repeater", "Meter the repeater.", "Two things to know: what it sends, and how well it hears.", "It hears fine but sends 0 W")
			_need("r_repeater_amp", ok)
			_at("in", "fit", ok, "hold", "repeater", "Change the amplifier.", "", "50 W")
	_at("in", "on", r.power.breaker, "use", "breaker", "Turn the site back on.", "", "On the air")
	if RadioTrade.PROOF.has(k) and not k.begins_with("generator"):
		_at("in", "after", ok and trade.proved(), "meter", RadioTrade.PROOF[k][2], "Meter it again.", "Same spot as before. Without a reading, you're only hoping it's fixed.", "The reading is good")
	if k == "air":
		_step("", "cool", trade.clean(), ["wait", "It takes a few minutes. The site log can wait"], "Wait while the shelter cools and the channels come back.", "They shut themselves off in the heat, and they come back one at a time.", "All six channels are on")
	_at("in", "log", i.get("signed", false), "use", "log", "Write the site log.", "What you found, what you did, what it reads now. It's hanging by the switch.", "Log written")
	_at("in", "arm", ok and r.door.armed, "use", "keypad", "Turn the door alarm on.", "", "Door alarm on")
	_at("gone", "shut_door", ok and not r.door.open, "use", "door", "Shut the shelter door.", "", "Door shut")
	_at("gone", "shut_gate", ok and trade.shut(), "use", "gate", "Shut the gate behind you.", "", "Gate shut")
	if s.kind == "roof":
		_step("", "home", not _on_roof(), ["use", "down"], "Take the elevator down.", "", "", trade.world.lifts.get("roof"))
	_phone("back", i.get("back", false), "Tell dispatch you're done.", "", "Dispatch knows")
	_report("Pick what was really wrong.")


## The site off the air, for work near the antennas.
func _off(ok: bool) -> void:
	_at("in", "off", ok or not trade.art().site.rec.power.breaker, "use", "breaker", "Turn the whole site off at its breaker.", "The antennas up there send 500 watts. Dispatch knows, and the other %s sites are covering for this one." % _words.others, "The site is off the air")


func _on_roof() -> bool:
	var s := trade.art().site
	var p := game.player.global_position
	return absf(p.y - s.pos.y) < 10.0 and Vector2(p.x - s.pos.x, p.z - s.pos.z).length() < 30.0


## Puts what has to be opened, climbed or ridden in front of the step that is next.
func _way_there() -> void:
	var n := 0
	while n < _plan.size() and _plan[n].done:
		n += 1
	if n == _plan.size() or not _plan[n].has("zone") or _plan[n].zone == "":
		return
	var zone: String = _plan[n].zone
	var a := trade.art()
	var rest := _plan.slice(n)
	_plan = _plan.slice(0, n)
	var up: String = game.player.perch.get("stop", "")
	var want := zone.trim_prefix("up:") if zone.begins_with("up:") else ""
	if up != "" and up != want:
		_add("come_down", false, ["down"], "Climb down.", "Always keep one lanyard clipped on, going down as well as up.")
	if a.site.kind == "roof":
		if zone == "van" and _on_roof():
			_add("lift_down", false, ["use", "down"], "Take the elevator down to the van.", "", "", trade.world.lifts.get("roof"))
		elif zone != "van" and not _on_roof():
			_add("lift_up", false, ["use", "up"], "Go in at the door marked ROOF AND RADIO ROOM.", "The site is on the roof. A freight elevator goes up.", "", trade.world.lifts.get("street"))
	if zone in ["in", "yard"] or want != "":
		if a._nodes.has("gate_l") and a._nodes.gate_l.rotation.y == 0.0:
			_at("", "gate", false, "use", "gate", "Open the gate.")
	if zone == "in" and a._nodes.door.rotation.y == 0.0:
		_at("", "door", false, "use", "door", "Open the shelter door.", "Its alarm stays on until you turn it off inside.")
	if want != "" and up != want:
		_step("", "climb", false, ["climb", want], "Clip on and climb to %s." % str(RadioTrade.CLIMBS[want]).to_lower(), "The site is off, so the antennas are quiet." if _job.kind != "dish" else "The dish sends less than a watt. Stay below the big antennas.", "", _part("ladder"))
	_plan.append_array(rest)
