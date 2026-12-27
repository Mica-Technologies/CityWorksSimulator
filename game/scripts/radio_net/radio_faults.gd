class_name RadioFaults
extends RefCounted
## What goes wrong on the city's radio system. Each fault breaks one physical thing in a site's record, a
## repeater or a radio's settings; what people hear, what the alarm unit says and what each instrument
## reads all follow from that. A new fault is a new entry here.
##
## `on` is where it lives: site, repeater, radio or net. `breaks` lists [path, value]. `gone` lists what has to be
## true again, as [path, is, value], and when it is left out every broken value has to be as it was built.
## `seen` brings the call, `find` is what gives it away, `reads` what each instrument says, `fix` the work,
## `proof` the reading to leave behind. `spare` is the part to bring; `up` is a climb.

const LIST := {
	"wet_jumper": {"title": "Water in the antenna jumper", "on": "site", "level": 2, "up": true, "spare": "jumper",
		"breaks": [["tx.jumper_top.rl", 1.9], ["tx.jumper_top.loss", 1.9], ["tx.jumper_top.state", "wet"]], "gone": [["tx.jumper_top.rl", ">", 18.0]],
		"seen": "The site's antenna alarm comes on in the rain, and radios near it have trouble hearing.",
		"find": "A quarter of the power that goes up comes back. With a load in place of the antenna jumper the cable is good.",
		"reads": {"wattmeter": "About 9 W up and 2 W back", "distance": "A spike at the very top of the line", "load": "Over 24 dB, so the cable is good"},
		"fix": "Climb, take off the wet jumper, put on a new one and wrap it in three layers.", "proof": "Sweep over 18 dB, and under 1 W back."},
	"crushed_coax": {"title": "Main cable crushed at a clamp", "on": "site", "level": 2, "up": true, "spare": "coax",
		"breaks": [["tx.coax.rl", 8.4], ["tx.coax.loss", 2.9], ["tx.coax.at", 29.0], ["tx.coax.state", "crushed"]], "gone": [["tx.coax.rl", ">", 25.0]],
		"seen": "The antenna alarm is on in any weather.",
		"find": "Distance to fault shows a spike partway up, and the cable has a dent there.",
		"reads": {"sweep": "About 9 dB, the same all day", "distance": "A spike at 29 m of a 53 m run", "load": "Still bad with the load on top: it's the cable"},
		"fix": "Run a new main cable, or cut in a splice where it is crushed.", "proof": "The spike is gone, and the line loses under 2.3 dB."},
	"arrestor": {"title": "Lightning arrestor blown", "on": "site", "level": 3, "up": false, "spare": "arrestor",
		"breaks": [["rx.arrestor.loss", 25.0], ["rx.arrestor.rl", 1.4], ["rx.arrestor.state", "scorched"]],
		"seen": "Since the storm this site hears almost nobody, but they hear it fine.",
		"find": "Bypass the arrestor on the receive line for ten seconds: the receivers wake up. It has a scorch mark.",
		"reads": {"sweep": "Receive line 2 dB: open right at the entry", "distance": "A spike at 2 m", "sensitivity": "-93 dBm where -118 is normal"},
		"fix": "Put in a new arrestor and check the ground bar it bolts to.", "proof": "The receivers hear -118 dBm again."},
	"tower_amp": {"title": "Tower-top amplifier dead", "on": "site", "level": 2, "up": true, "spare": "tower amplifier",
		"breaks": [["amp.ma", 0.0]], "gone": [["amp.ma", ">", 100.0]],
		"seen": "Crews near this site hear dispatch, but dispatch can't hear them.",
		"find": "The amplifier draws no current. A signal fed in at the shelter comes through fine, so the fault is up top.",
		"reads": {"amps": "0 mA where 150 is normal", "voter": "This site never gets picked, even right next door", "sensitivity": "-104 dBm through the antenna line"},
		"fix": "Climb and change the gray box under the receive antenna.", "proof": "150 mA, and the voter picks this site for a radio near it."},
	"cavity": {"title": "Combiner can out of tune", "on": "site", "level": 2, "up": false, "spare": "",
		"breaks": [["cans.3.off", 4.6], ["cans.3.nut", false]], "gone": [["cans.3.off", "<", 0.3], ["cans.3.nut", "=", true]],
		"seen": "Now and then a call is weak, on any group. The next one is fine.",
		"find": "Read each channel at the panel meter: number 3 is low and the rest are fine. Its can is hot and its lock nut is loose.",
		"reads": {"wattmeter": "Channel 3: 13 W. The others: 37 W"},
		"fix": "Turn the brass rod while you watch the meter, then tighten the nut.", "proof": "37 W or more on channel 3, steady for ten minutes."},
	"base_station": {"title": "Base station amplifier failing", "on": "site", "level": 2, "up": false, "spare": "base station",
		"breaks": [["stations.4.most", 35.0], ["stations.4.mod_err", 7.5]], "gone": [["stations.4.most", ">", 95.0], ["stations.4.settings", "=", true]],
		"seen": "The alarm unit says a base station is low.",
		"find": "Put channel 4 straight into a dummy load: still 35 W, so it isn't the antenna.",
		"reads": {"monitor": "35 W, modulation error 7.5 %", "wattmeter": "Channel 4: 13 W up, nothing back"},
		"fix": "Lock the channel out, change the drawer, load its settings and set its power.", "proof": "100 W, and under 100 Hz off."},
	"gps": {"title": "Clock antenna full of water", "on": "site", "level": 1, "up": false, "spare": "clock antenna",
		"breaks": [["clock.sats", 0], ["clock.ma", 0.0], ["clock.wet", true]], "gone": [["clock.sats", ">", 3]],
		"seen": "CLOCK HOLDOVER, and nothing else for eight hours. Then voices break up between two sites.",
		"find": "No satellites, and the antenna on the roof draws no current.",
		"reads": {"clock": "0 satellites, 0 mA where 40 is normal"},
		"fix": "Put on a new antenna puck and dry out its connector.", "proof": "Eight satellites and LOCK."},
	"clock_slip": {"title": "Clock slipped but still says LOCK", "on": "site", "level": 3, "up": false, "spare": "",
		"breaks": [["clock.delay", 61.0]], "gone": [["clock.delay", "~", 5.0]],
		"seen": "Crews between two sites hear gibberish, with full bars.",
		"find": "Strong but garbled is never a coverage problem. Turn one site down and it clears. That site's clock runs late.",
		"reads": {"monitor": "-78 dBm with 12 % of the bits wrong", "clock": "LOCK, 61 microseconds late"},
		"fix": "Set the site's launch delay back to zero.", "proof": "Under 1 % bit errors at three places between the sites."},
	"fibre_cut": {"title": "Fiber cut by an excavator", "on": "site", "level": 3, "up": false, "spare": "splice kit", "where": "fibre",
		"breaks": [["link.break_m", 12.0]], "gone": [["link.break_m", "=", 0.0]],
		"seen": "The site drops out of the system and trunks on its own.",
		"find": "No light comes in. The reflectometer sees the end of the glass at 12 m: just outside the fence.",
		"reads": {"light": "-40 dBm where -8 to -20 is good", "reflectometer": "The end at 12 m"},
		"fix": "Go to the case by the gate, splice the glass and close it.", "proof": "The link lamp is green, with under 0.1 dB at the splice."},
	"dish": {"title": "Dish knocked out of aim", "on": "site", "level": 3, "up": true, "spare": "", "where": "microwave",
		"breaks": [["link.aim", 4.05], ["link.bolts", false]], "gone": [["link.aim", "~", 0.5], ["link.bolts", "=", true]],
		"seen": "The link comes and goes with the rain. The site trunks on its own while it's down.",
		"find": "The link's level is far below the -42 dBm it was built for, and its bolts show bright metal.",
		"reads": {"link": "-68 dBm. A false peak at -58; the true one is -42"},
		"fix": "Swing the dish slowly. Go past the first bump: the true peak is much higher. Then tighten the bolts.", "proof": "Within 2 dB of -42 dBm."},
	"air": {"title": "Air conditioner's capacitor gone", "on": "site", "level": 2, "up": false, "spare": "capacitor",
		"breaks": [["air.1.cap", 4.0], ["air.temp", 39.6]], "gone": [["air.1.cap", ">", 36.0]],
		"seen": "HIGH TEMPERATURE. Then the channels go off, the last one first.",
		"find": "The fan runs but the compressor is silent. Its capacitor is swollen.",
		"reads": {"capacitance": "4 microfarads of 40", "temperature": "103 °F"},
		"fix": "Throw the lead switch to the other unit first. Then change the capacitor with the power off.", "proof": "75 °F and falling."},
	"rectifier": {"title": "Rectifiers dead, on battery", "on": "site", "level": 3, "up": false, "spare": "rectifier",
		"breaks": [["power.rectifiers.2.ok", false], ["power.rectifiers.3.ok", false], ["power.charge", 0.86]], "gone": [["power.rectifiers.2.ok", "=", true], ["power.rectifiers.3.ok", "=", true]],
		"seen": "DC VOLTAGE LOW, with the lights still on.",
		"find": "The street power is there, but two of the three modules are dark and the volts are falling.",
		"reads": {"dc": "49.9 V and falling, where 54.0 is normal"},
		"fix": "Pull the dark modules and push in new ones. It can stay on.", "proof": "54.0 V, with the batteries taking charge."},
	"battery": {"title": "Battery block worn out", "on": "site", "level": 2, "up": false, "spare": "battery string",
		"breaks": [["power.strings.2.volts", [13.3, 13.2, 10.4, 13.2]], ["power.strings.2.health", 0.5]], "gone": [["power.strings.2.health", ">", 0.9]],
		"seen": "BATTERY FAULT. In a power outage the site would last minutes, not hours.",
		"find": "One block reads 10.4 V and is bulging. The other three are fine.",
		"reads": {"dc": "13.3, 13.2, 10.4, 13.2 V"},
		"fix": "Change the whole string. A new block mixed in with old ones won't last.", "proof": "Above 48 V after thirty minutes on load."},
	"generator_fuel": {"title": "Generator out of fuel", "on": "site", "level": 2, "up": false, "spare": "",
		"breaks": [["generator.valve", false], ["generator.failed", true]],
		"seen": "GENERATOR FAIL on test day.", "find": "It cranks fine but doesn't fire. The valve at the tank is shut.",
		"reads": {"dc": "Its own battery: 12.7 V, so it's not that"},
		"fix": "Open the valve at the tank, then start it.", "proof": "Fifteen minutes on load, and it hands back on its own."},
	"generator_battery": {"title": "Generator's battery dead", "on": "site", "level": 2, "up": false, "spare": "starting battery",
		"breaks": [["generator.battery", 7.9], ["generator.failed", true]],
		"seen": "GENERATOR FAIL on test day.", "find": "It clicks but doesn't turn over.",
		"reads": {"dc": "Its own battery: 7.9 V of 12"},
		"fix": "Put in a new starting battery.", "proof": "Fifteen minutes on load, and it hands back on its own."},
	"ground_bar": {"title": "Ground bar stolen", "on": "site", "level": 2, "up": false, "spare": "ground bar",
		"breaks": [["ground.bar", false], ["ground.ohms", 40.0]], "gone": [["ground.bar", "=", true], ["ground.ohms", "<", 5.0]],
		"seen": "A hum on the dispatch lines. The next lightning strike would go through the racks.",
		"find": "The copper bar under the entry plate is gone. The wires are hanging with bright cut ends.",
		"reads": {"clamp": "40 ohms where under 5 is good"},
		"fix": "Bolt up a new bar and connect every wire to it.", "proof": "Under 5 ohms."},
	"noise": {"title": "Noise from a sign on the next roof", "on": "site", "level": 2, "up": false, "spare": "ferrite",
		"breaks": [["noise.floor", -95.0], ["noise.evening", true], ["noise.from", "sign"]], "gone": [["noise.floor", "<", -116.0]],
		"seen": "Every evening this site has trouble hearing. During the day it's fine.",
		"find": "The noise floor rises when the shop signs come on. Walk with the beam antenna: it peaks at one of them.",
		"reads": {"spectrum": "Floor at -95 dBm after dusk, -120 by day"},
		"fix": "Talk to the owner. Ferrite on the sign's supply and a proper ground will fix it.", "proof": "The floor stays at -120 dBm after dusk."},
	"stuck_mic": {"title": "Stuck microphone", "on": "radio", "level": 3, "up": false, "spare": "speaker microphone",
		"breaks": [["stuck", true]],
		"seen": "A group has been busy for minutes, and all you hear is a seat creaking.",
		"find": "The console shows the radio's number. Ask that crew to check, and if nobody answers, follow the signal.",
		"reads": {"monitor": "A steady carrier with the radio's number in it"},
		"fix": "Free the key, and change the speaker microphone.", "proof": "The channel clears."},
	"wrong_tone": {"title": "Wrong tone after new settings", "on": "radio", "level": 1, "up": false, "spare": "", "use": "works",
		"breaks": [["plug.plain.0.code", "103.5"]],
		"seen": "One crew hears everybody, but the repeater ignores them.",
		"find": "The service monitor decodes the tone they send. It's not the one the repeater wants.",
		"reads": {"monitor": "103.5 Hz where the repeater wants 100.0"},
		"fix": "Correct the settings, and ask which other radios had the same file.", "proof": "The repeater opens."},
	"duplexer": {"title": "Duplexer out of tune", "on": "repeater", "level": 2, "up": false, "spare": "duplexer",
		"breaks": [["rods", [0.0, 0.9, 0.55, 0.0, 0.0, 0.0]], ["nuts", [true, false, false, true, true, true]]], "gone": [["rods", "~", 0.06], ["nuts", "=", true]],
		"seen": "A repeater hears fine until it sends. Then the far crews drop out.",
		"find": "It hears -118 dBm with its transmitter off, and 20 dB less with it on. Two lock nuts are loose.",
		"reads": {"sensitivity": "-118 dBm quiet, -98 sending"},
		"fix": "Turn the loose rods back into the notch and lock them, or fit another set.", "proof": "Under 1 dB between quiet and sending."},
	"amp": {"title": "Repeater's power amplifier dead", "on": "repeater", "level": 1, "up": false, "spare": "repeater amplifier",
		"breaks": [["amp", 0.0]], "gone": [["amp", ">", 0.9]],
		"seen": "A whole crew went quiet. Their radios get no answer from the repeater.",
		"find": "The repeater has power and it hears the crew, but nothing leaves it: 0 W on the meter.",
		"reads": {"wattmeter": "0 W where 50 is normal", "sensitivity": "-118 dBm, so the receiver is good"},
		"fix": "Change the amplifier drawer.", "proof": "50 W out, and the crew hears itself again."},
	"rust": {"title": "Rust between tower parts", "on": "site", "level": 2, "up": true, "spare": "clamp",
		"breaks": [["noise.floor", -106.0], ["noise.with_load", true], ["noise.from", "joint"]], "gone": [["noise.floor", "<", -116.0]],
		"seen": "This site hears worse when the phone carrier on the same tower is busy.",
		"find": "The noise falls when the carrier turns a sector off. A rusty clamp near the antennas is mixing the signals.",
		"reads": {"spectrum": "Floor at -106 dBm, and it follows the carrier's load"},
		"fix": "Climb, clean the joint, and put on a new clamp with a pad under it.", "proof": "The floor is steady at -120 dBm."},
	"door_wire": {"title": "Door alarm: chewed wire", "on": "site", "level": 2, "up": false, "spare": "alarm wire",
		"breaks": [["door.wire", false]],
		"seen": "INTRUSION at ten past two in the morning.", "find": "The door is locked. The wire to its switch has been chewed by a squirrel.",
		"reads": {"dc": "The alarm pair is open"}, "fix": "Run a new wire, with mesh over the hole.", "proof": "The alarm clears and stays clear."},
	"door_lock": {"title": "Door alarm: a break-in", "on": "site", "level": 3, "up": false, "spare": "lock",
		"breaks": [["door.lock", false], ["door.open", true], ["yard.gate", false]], "gone": [["door.lock", "=", true], ["yard.gate", "=", true]],
		"seen": "INTRUSION at ten past two in the morning.", "find": "The gate is open and the lock is cut. Don't go in alone: tell the police first.",
		"reads": {}, "fix": "Wait for the police report. Then put on a new lock and count the copper.", "proof": "The alarm clears and stays clear."},
	"tower_light": {"title": "Tower light out", "on": "site", "level": 3, "up": true, "spare": "beacon lamp", "where": "light",
		"breaks": [["light.lamp", false]], "gone": [["light.lamp", "=", true], ["light.reported", "=", true]],
		"seen": "Somebody sends in a picture of the mast at night, with no red light on it.",
		"find": "The relay is in and there's power at the lamp. The lamp is dead.",
		"reads": {"dc": "120 V at a dark lamp"},
		"fix": "Report it to the aviation office within thirty minutes. Then climb and change the lamp.", "proof": "It flashes. Report it as working again."},
	"controller": {"title": "Site controller down", "on": "site", "level": 3, "up": false, "spare": "site controller",
		"breaks": [["control.on", false]],
		"seen": "Radios near this site show FAILSOFT, and strangers talk over each other.",
		"find": "The site controller's lamps are dark, but its supply is good.",
		"reads": {"dc": "54.0 V at a dead controller"}, "fix": "Reset it. If that doesn't hold, change it and load its settings.", "proof": "WIDE AREA on a radio beside the site."},
	"core": {"title": "Main controller down", "on": "net", "level": 3, "up": false, "spare": "",
		"breaks": [["core", false]],
		"seen": "Every radio in the city shows SITE TRUNKING. Crews on two sides of town can't hear each other.",
		"find": "Both controllers at the prime site say STANDBY.",
		"reads": {}, "fix": "Make controller B the active one, then find out what stopped A.", "proof": "WIDE AREA on every site."},
	# ------------------------------------------------ mobiles in vehicles
	"car_coax": {"title": "Antenna cable crushed in the trunk", "on": "radio", "level": 1, "up": false, "spare": "mobile cable", "car": true,
		"breaks": [["car.coax", 13.0]], "gone": [["car.coax", "<", 2.0]],
		"seen": "The radio in this vehicle hears only half the city.",
		"find": "Half of the power comes back. It still does with a load on the roof mount in place of the antenna: it's the cable.",
		"reads": {"wattmeter": "35 W up, 12 W back", "load": "Still 12 W back"},
		"fix": "Run a new cable, clear of the spare tire.", "proof": "Under 1 W back, and dispatch hears it loud and clear."},
	"car_whip": {"title": "Roof antenna's mount rusted", "on": "radio", "level": 1, "up": false, "spare": "roof antenna", "car": true,
		"breaks": [["car.whip", 11.0]], "gone": [["car.whip", "<", 2.0]],
		"seen": "The radio in this vehicle fades in and out as it drives.",
		"find": "Power comes back, but not with a load on the roof mount: the cable is good and the antenna is bad.",
		"reads": {"wattmeter": "35 W up, 12 W back", "load": "Nothing back"},
		"fix": "Put on a new mount and antenna, down to clean metal.", "proof": "Under 1 W back, and dispatch hears it loud and clear."},
	"car_fuse": {"title": "Mobile's fuse blown", "on": "radio", "level": 1, "up": false, "spare": "fuse", "car": true,
		"breaks": [["car.fuse", false]],
		"seen": "The radio in this vehicle is dead.",
		"find": "There's 12.7 V before the fuse and nothing after it.",
		"reads": {"dc": "12.7 V before the fuse, 0 V after"},
		"fix": "Find what rubbed the wire bare, wrap it, and put in a new fuse of the same size.", "proof": "It starts, and dispatch hears it loud and clear."},
	# ------------------------------------------------ settings
	"plug_alias": {"title": "Wrong name in a radio", "on": "radio", "level": 1, "breaks": [["plug.alias", "SPARE 9"]],
		"seen": "Dispatch sees SPARE 9 when this crew talks.", "find": "Read the radio: its name isn't the one on its tag.", "fix": "Correct the name and write it back.", "proof": "The console shows the right name."},
	"plug_id": {"title": "Two radios with one number", "on": "radio", "level": 2, "breaks": [["plug.id", 7100001], ["known", false]], "gone": [["plug.id", "own", 0], ["known", "=", true]],
		"seen": "Two crews keep knocking each other off the system.", "find": "Read both radios. They have the same number: one was copied from the other.", "fix": "Give it the number on its own tag and write it back.", "proof": "Both radios stay on together."},
	"plug_controls": {"title": "Old control channels in a radio", "on": "radio", "level": 2, "breaks": [["plug.controls", [856.0125, 856.5125]]],
		"seen": "The radio says NO SYSTEM everywhere.", "find": "Its control channels are from the old system.", "fix": "Put in the four the system uses now.", "proof": "The radio finds a site in five seconds."},
	"plug_nac": {"title": "Wrong access code in a radio", "on": "radio", "level": 2, "breaks": [["plug.nac", "239"]],
		"seen": "This radio hears nothing and nobody hears it, even though it has bars.", "find": "Two digits of its access code are swapped.", "fix": "Set the access code to 293.", "proof": "It opens the channel."},
	"plug_group": {"title": "A group missing from a radio", "on": "radio", "level": 2, "breaks": [["plug.groups.0.id", 1031]],
		"seen": "The radio gives a low tone on its first channel.", "find": "The group on the knob's first position has a number the system doesn't know.", "fix": "Put the right number in.", "proof": "Three short beeps on that group."},
	"plug_order": {"title": "Channels in the wrong places", "on": "radio", "level": 1, "breaks": [["swap", true]], "gone": [["swap", "=", false]],
		"seen": "The crew says FIRE is on 5, not on 1.", "find": "The groups are all there but not in the order everyone else has.", "fix": "Put them in the standard order.", "proof": "Knob at 1 shows the first group."},
	"plug_scan": {"title": "Scan list turned off", "on": "radio", "level": 1, "breaks": [["plug.groups.0.scan", false]],
		"seen": "The crew misses calls on the other groups.", "find": "Nothing is marked for scan.", "fix": "Mark the groups they should be following.", "proof": "It stops on a call from the second group."},
	"plug_key": {"title": "Key missing from a radio", "on": "radio", "level": 2, "use": "police", "breaks": [["plug.keys", {}]],
		"seen": "All it gives on a tactical group is a warble and the word ENCRYPTED.", "find": "Slot 1 is empty where the others hold ALPHA.", "fix": "Load ALPHA into slot 1.", "proof": "It speaks clearly on TAC 1."},
	"plug_emergency": {"title": "Emergency button not armed", "on": "radio", "level": 3, "use": "police", "breaks": [["plug.emergency", false]],
		"seen": "An officer pressed the orange button on test day and nothing came.", "find": "The button isn't set to do anything.", "fix": "Set the top orange button to EMERGENCY.", "proof": "Dispatch gets the alarm. Tell them first."},
	"bricked": {"title": "Radio dead after a broken write", "on": "radio", "level": 2, "breaks": [["dead", true]],
		"seen": "The radio won't start. Somebody pulled the cable during a write.", "find": "It lights up for a second and goes out.", "fix": "Start it in recovery and load the whole file again.", "proof": "It starts and finds a site."},
}


## The sites, repeaters or radios a fault can happen to.
static func places(net: RadioNet, id: String) -> Array:
	var f: Dictionary = LIST[id]
	match f.on:
		"net": return ["prime"]
		"repeater": return net.repeaters.keys()
		"radio":
			if f.has("car"):
				return net.radios.keys().filter(func(n: int) -> bool: return net.radios[n].has("car"))
			return net.radios.keys().filter(func(n: int) -> bool: return not net.radios[n].has("car") and (net.radios[n].use == f.use if f.has("use") else net.radios[n].use != "works" or not id.begins_with("plug_")))
	return net.sites.filter(func(s: RadioSite) -> bool:
		match f.get("where", ""):
			"fibre", "microwave": return s.rec.link.kind == f.where
			"light": return s.rec.light.fitted
		return true).map(func(s: RadioSite) -> String: return s.id)


## Breaks it. `at` is a site's or repeater's id, or a radio's number. The result is what `mended` and `heal` want.
static func inject(net: RadioNet, id: String, at: Variant) -> Dictionary:
	var f: Dictionary = LIST[id]
	for b: Array in f.breaks:
		var v: Variant = b[1].duplicate(true) if b[1] is Array or b[1] is Dictionary else b[1]
		if b[0] == "swap":
			(net.radios[at].plug.groups as Array).reverse()
		else:
			_put(net, f.on, at, b[0], v)
	net.refresh()
	return {"fault": id, "at": at, "since": net.clock}


static func mended(net: RadioNet, job: Dictionary) -> bool:
	var f: Dictionary = LIST[job.fault]
	if not f.has("gone"):
		return f.breaks.all(func(b: Array) -> bool: return _same(_read(net, f.on, job.at, b[0]), _good(net, f.on, job.at, b[0])))
	for g: Array in f.gone:
		if g[0] == "swap":
			if net.differences(job.at).any(func(d: Dictionary) -> bool: return d.page == "Talkgroups"):
				return false
			continue
		var v: Variant = _read(net, f.on, job.at, g[0])
		var ok := false
		for one: Variant in (v if v is Array else [v]):
			match g[1]:
				">": ok = float(one) > float(g[2])
				"<": ok = float(one) < float(g[2])
				"~": ok = absf(float(one)) <= float(g[2])
				"own": ok = int(one) == int(job.at)
				_: ok = _same(one, g[2])
			if not ok:
				return false
	return true


## Puts everything the fault broke back as it was built, whatever has been done since.
static func heal(net: RadioNet, job: Dictionary) -> void:
	var f: Dictionary = LIST[job.fault]
	for b: Array in f.breaks:
		if b[0] == "swap":
			net.radios[job.at].plug.groups = RadioNet.template(net.radios[job.at].use, job.at, net.radios[job.at].alias).groups
			continue
		var v: Variant = _good(net, f.on, job.at, b[0])
		if v == null and f.on == "site":
			# Something a sound part does not have at all, as the place of a dent.
			var keys: PackedStringArray = (b[0] as String).split(".")
			var parent: Dictionary = net.site(job.at).value(".".join(keys.slice(0, -1)))
			parent.erase(keys[-1])
			continue
		_put(net, f.on, job.at, b[0], v.duplicate(true) if v is Array or v is Dictionary else v)
	if job.fault == "stuck_mic":
		for c: Dictionary in net.calls:
			if c.radio == job.at:
				c.jammed = false
	if job.fault == "tower_light":
		net.site(job.at).rec.light.reported = false
	net.refresh()


static func _same(a: Variant, b: Variant) -> bool:
	return is_equal_approx(float(a), float(b)) if (a is float or a is int) and (b is float or b is int) else a == b


static func _root(net: RadioNet, on: String, at: Variant) -> Dictionary:
	match on:
		"net": return {"core": net.core}
		"repeater": return net.repeaters[at]
		"radio": return net.radios[int(at)]
	return net.site(at).rec


static func _read(net: RadioNet, on: String, at: Variant, path: String) -> Variant:
	return _walk(_root(net, on, at), path)


static func _walk(from: Variant, path: String) -> Variant:
	for k in path.split("."):
		if from is Array:
			from = from[int(k)] if int(k) < from.size() else null
		elif from is Dictionary:
			from = from.get(k)
		if from == null:
			return null
	return from


static func _put(net: RadioNet, on: String, at: Variant, path: String, v: Variant) -> void:
	if on == "net":
		net.core = v
		return
	var from: Variant = _root(net, on, at)
	var keys := path.split(".")
	for i in keys.size() - 1:
		from = from[int(keys[i])] if from is Array else from[keys[i]]
	if from is Array:
		from[int(keys[-1])] = v
	else:
		from[keys[-1]] = v


static func _good(net: RadioNet, on: String, at: Variant, path: String) -> Variant:
	match on:
		"net": return true
		"repeater": return {"rods": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "nuts": [true, true, true, true, true, true], "amp": 1.0}.get(path)
		"radio":
			if not path.begins_with("plug."):
				return {"stuck": false, "dead": false, "known": true, "car.coax": 0.8, "car.whip": 0.0, "car.fuse": true}.get(path)
			var r: Dictionary = net.radios[int(at)]
			return _walk({"plug": RadioNet.template(r.use, r.id, r.alias)}, path)
	return _walk(net.site(at).good, path)
