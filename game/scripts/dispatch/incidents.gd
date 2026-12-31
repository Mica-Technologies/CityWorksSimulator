class_name Incidents
extends RefCounted
## Every kind of call the dispatch floor gets, who it belongs to, and how a call is marked. The work behind a
## call is a real job of its trade: `jobs` names kinds in that trade's own table, so what a technician is sent
## to is what they would have found on their own list.

## Agencies in the order the console shows them, each with its kinds of unit.
const AGENCIES := {
	"Police": ["Police"], "Fire": ["Engine", "Ladder"], "Signals": ["Signal"], "Power": ["Line"], "Water": ["Water"], "Road crew": ["Road"],
	"Paving": ["Paving"], "Sanitation": ["Sanitation"], "Street sweeping": ["Sweeper"], "Towing": ["Tow"], "Parking": ["Parking"], "City radio": ["Radio"], "Cell carrier": ["Cell"], "Life safety": ["Safety"], "Ambulance": ["Medic"],
}
## kind of unit: [the trade that is, a one, with "a", what it is called on the console]
const UNITS := {
	"Police": ["", "a police unit"], "Engine": ["engine", "an engine"], "Ladder": ["", "a ladder"], "Signal": ["signal", "a signal crew"], "Line": ["power", "a line crew"],
	"Water": ["water", "a water crew"], "Road": ["road", "a road crew"], "Paving": ["paving", "a paving crew"], "Sanitation": ["sanitation", "a sanitation crew"], "Sweeper": ["sweep", "a sweeper crew"], "Tow": ["tow", "a tow truck"], "Parking": ["parking", "a parking officer"],
	"Radio": ["radio", "a radio technician"], "Cell": ["cell", "a cell technician"], "Safety": ["fire", "a life safety technician"], "Medic": ["medic", "an ambulance"],
}
const PRIORITY := {1: "Emergency", 2: "Urgent", 3: "Routine"}
const TARGET := {1: 60.0, 2: 90.0, 3: 150.0}     # seconds from the call to a unit on the road
const ANSWER := 12.0                # seconds a call may ring
const IDLE := 60.0                  # and a crew may stand about for its turn

## The types on the console, in groups.
const GROUPS := {
	"Crashes": ["crash_rear", "crash_angle", "crash_one", "crash_pole", "crash_train", "pole_power", "light_down"],
	"Fire": ["alarm", "fire", "wires", "car_fire", "lift"],
	"Signals": ["dark", "flash", "button", "timing", "rail", "beacon", "school", "stop_light", "crossing", "dark_feeder"],
	"Power": ["feeder", "voltage", "street_light", "station"],
	"Water": ["water_main", "hydrant", "tap", "sewer", "flooded", "drain"],
	"Streets": ["pothole", "sign_down", "worn", "sunk", "blocked", "pickup", "truck_down", "stranded", "parked", "tow_away", "wreck"],
	"Radio, phones": ["radio_site", "radio_set", "cell_down", "cell_weak"],
	"Buildings": ["false_alarm", "sprinkler", "panel", "exits"],
	"Medical": ["sick", "injury"],
}
## kind: {title, says (what callers say; without it, what the job itself says; or by the kind of job),
## steps (who is needed, one step after another), minutes (on the spot, for each step), urgent (the right priority),
## level, from ("phone", "alarm" or "radio"), jobs (kind of unit: [trade, kinds of its work])}
const CALLS := {
	"crash_rear": {"title": "Crash, rear end", "says": ["Somebody just ran into the back of me at the light.", "There's been a fender bender. They're out of their cars, arguing."], "steps": [{"Police": 1}], "minutes": [9.0], "urgent": 2, "level": 0},
	"crash_angle": {"title": "Crash in an intersection", "says": ["Two cars just hit each other, right in the middle of the intersection!", "One of them ran the red. It's a bad one, there's glass everywhere."], "steps": [{"Police": 1}], "minutes": [12.0], "urgent": 1, "level": 0},
	"crash_one": {"title": "Crash, one vehicle", "says": ["A truck just ran into something, hard. The driver's moving, but he looks dazed.", "Somebody drove straight into the side of the street here. There's steam coming out of the hood."], "steps": [{"Police": 1}], "minutes": [9.0], "urgent": 2, "level": 0},
	"crash_pole": {"title": "Car into a signal pole", "says": ["A car took the light pole down. There are wires all over the road!", "He hit the pole and it came down on the hood."], "steps": [{"Police": 1, "Engine": 1, "Signal": 1, "Line": 1}], "minutes": [22.0], "urgent": 1, "level": 1,
		"jobs": {"Line": ["power", ["wire_down"]], "Signal": ["signal", ["pole"]]}},
	"crash_train": {"title": "Train and car", "says": ["The train just hit a car at the crossing! Oh my God.", "A car was stuck on the tracks. The train couldn't stop."], "steps": [{"Police": 2, "Engine": 1}], "minutes": [30.0], "urgent": 1, "level": 2},
	"pole_power": {"title": "Car into a power pole", "says": ["A car hit the pole with the wires on it. The driver's still in there, and there are wires on the roof!", "He took out the power pole. All the lights went off."], "steps": [{"Police": 1, "Engine": 1, "Line": 1}], "minutes": [26.0], "urgent": 1, "level": 2, "jobs": {"Line": ["power", ["pole_hit"]]}},
	"light_down": {"title": "Street light knocked down", "says": ["There's a street light lying across the sidewalk, and a van with a big dent next to it."], "steps": [{"Police": 1, "Line": 1}], "minutes": [18.0], "urgent": 2, "level": 1, "jobs": {"Line": ["power", ["light_down"]]}},

	"alarm": {"title": "Fire alarm", "says": ["This is the monitoring station. We have a fire alarm signal from the building.", "The horns are going in here and everybody is walking out."], "steps": [{"Engine": 1, "Ladder": 1}], "minutes": [14.0], "urgent": 1, "level": 0, "jobs": {"Engine": ["engine", ["false_alarm", "pipe"]]}},
	"fire": {"title": "Building fire", "says": ["There's smoke pouring out of a window! Hurry!", "It's on fire! I can see the flames from across the street!"], "steps": [{"Engine": 2, "Ladder": 1, "Police": 1}], "minutes": [30.0], "urgent": 1, "level": 2, "jobs": {"Engine": ["engine", ["room_fire"]]}},
	"wires": {"title": "Wires down", "says": ["There's a power line on the road and it's sparking.", "A branch came down and took the wires with it. They're across the sidewalk."], "steps": [{"Engine": 1, "Line": 1}], "minutes": [24.0], "urgent": 1, "level": 1, "jobs": {"Line": ["power", ["wire_down"]]}},
	"car_fire": {"title": "Car fire", "says": ["There's a car on fire! The driver got out, but it's really going!", "Smoke is pouring out of a car's hood. Now I can see flames."], "steps": [{"Engine": 1, "Police": 1}], "minutes": [20.0], "urgent": 1, "level": 1, "jobs": {"Engine": ["engine", ["car_fire"]]}},
	"lift": {"title": "Lift assist", "says": ["My coworker slid off a chair and can't get up. He says he isn't hurt."], "steps": [{"Engine": 1}], "minutes": [12.0], "urgent": 2, "level": 0, "jobs": {"Engine": ["engine", ["medical"]]}},

	"dark": {"title": "Signal dark", "says": ["The traffic light is completely out. People are flying through.", "No lights at all at this corner. Somebody is going to get killed."], "steps": [{"Signal": 1, "Police": 1}], "minutes": [20.0], "urgent": 2, "level": 1, "jobs": {"Signal": ["signal", ["police_off", "surge", "ground", "breaker", "transfer"]]}},
	"flash": {"title": "Signal in flash", "says": {
		"*": ["The lights here are just flashing red. Nobody knows whose turn it is.", "Your traffic light has been blinking all morning."],
		"relay_open": ["Our light went dark for a second, and now it's flashing red on every side.", "It's flashing red. It tries to start up again, and it goes right back to flashing."],
		"supply_weak": ["The traffic light keeps changing its mind. It works, then it flashes red, then it works again.", "It's flashing red again. That's the third time today, and nobody has touched it."]}, "steps": [{"Signal": 1}], "minutes": [18.0], "urgent": 2, "level": 0,
		"jobs": {"Signal": ["signal", ["police_flash", "door_flash", "controller_off", "card", "card_dirty", "card_wrong", "ls_open", "ls_short", "controller_dead", "supply", "supply_weak", "relay_open", "monitor", "contactor", "splice"]]}},
	"button": {"title": "Walk button trouble", "says": {
		"*": ["I've pushed the walk button ten times. It does nothing.", "The button at the crosswalk is dead. I'm in a wheelchair and I can't get across."],
		"ped_recall": ["The walk sign comes on every time, and nobody is crossing. We all sit here and look at it."],
		"button_stuck": ["The walk sign comes on over and over, and there's nobody there. Traffic is backing up behind it.", "Your light stops us for a walk sign every single time. Nobody is ever crossing."]}, "steps": [{"Signal": 1}], "minutes": [14.0], "urgent": 3, "level": 0, "jobs": {"Signal": ["signal", ["button_dead", "button_stuck", "button_wire", "ped_recall"]]}},
	"timing": {"title": "Signal timing or a light out", "steps": [{"Signal": 1}], "minutes": [16.0], "urgent": 3, "level": 0,
		"jobs": {"Signal": ["signal", ["stop_time", "police_manual", "power_dip", "walk_short", "free_run", "max_recall", "omit", "passage", "led", "led_part", "walk_led", "walk_half", "count_dark", "count_wrong", "flasher", "relay_flash", "clock", "yellow", "ped", "turned", "head", "walk_head", "det_card", "loop", "cam_dirty", "cam_dead", "cam_aim", "zones", "fish_dead", "radar_aim", "radar_dead", "puck_flat", "puck_hub", "split", "evp_dead", "evp_stuck", "bike_min", "bbs"]]}},
	"beacon": {"title": "Flashing light over stop signs", "steps": [{"Signal": 1}], "minutes": [14.0], "urgent": 3, "level": 0, "jobs": {"Signal": ["signal", ["fl_solid", "fl_dead", "fl_turned", "fl_lens"]]}},
	"school": {"title": "School zone beacon", "steps": [{"Signal": 1}], "minutes": [18.0], "urgent": 3, "level": 0, "jobs": {"Signal": ["signal", ["sz_battery", "sz_clock", "sz_dirty", "sz_step", "sz_lamp", "sz_always", "sz_plan", "sz_calendar", "sz_aim", "sz_panel", "sz_unit"]]}},
	"stop_light": {"title": "Light on a STOP sign", "steps": [{"Signal": 1}], "minutes": [16.0], "urgent": 3, "level": 0, "jobs": {"Signal": ["signal", ["st_battery", "st_panel", "st_unit", "st_lamp", "st_stuck", "st_twist"]]}},
	"crossing": {"title": "Lights of a crossing", "steps": [{"Signal": 1}], "minutes": [16.0], "urgent": 3, "level": 0, "jobs": {"Signal": ["signal", ["rb_battery", "rb_panel", "rb_button", "rb_stuck", "rb_link", "rb_half", "rb_on"]]}},
	"rail": {"title": "Signal at a railroad crossing", "steps": [{"Signal": 1}], "minutes": [18.0], "urgent": 2, "level": 2, "jobs": {"Signal": ["signal", ["rail_stuck", "rail_short"]]}},
	"dark_feeder": {"title": "Signal and street both dark", "says": ["The traffic light is out, and every shop on the street with it.", "Everything is dark here. The houses, the street lights, the traffic light, all of it."], "steps": [{"Line": 1, "Police": 1}, {"Signal": 1}], "minutes": [22.0, 10.0], "urgent": 2, "level": 1, "jobs": {"Line": ["power", ["recloser", "tree"]], "Signal": ["signal", ["surge"]]}},

	"feeder": {"title": "Power out", "says": ["The power's out on the whole street.", "Everything went dark here a minute ago."], "steps": [{"Line": 1}], "minutes": [26.0], "urgent": 2, "level": 0, "jobs": {"Line": ["power", ["squirrel", "tree", "recloser", "cable"]]}},
	"voltage": {"title": "Low or strange voltage", "steps": [{"Line": 1}], "minutes": [20.0], "urgent": 2, "level": 1, "jobs": {"Line": ["power", ["neutral", "tx_dead", "tx_over"]]}},
	"street_light": {"title": "Street light out", "steps": [{"Line": 1}], "minutes": [14.0], "urgent": 3, "level": 0, "jobs": {"Line": ["power", ["light_lamp", "light_day", "light_fuse", "light_cycle", "light_ballast", "light_driver", "light_violet", "light_block"]]}},
	"station": {"title": "Alarm from power equipment", "from": "alarm", "steps": [{"Line": 1}], "minutes": [18.0], "urgent": 2, "level": 2, "jobs": {"Line": ["power", ["station_fan", "vault"]]}},

	"water_main": {"title": "Water main break", "steps": [{"Water": 1, "Police": 1}, {"Paving": 1}], "minutes": [26.0, 20.0], "urgent": 2, "level": 1, "jobs": {"Water": ["water", ["break"]], "Paving": ["paving", ["trench"]]}},
	"hydrant": {"title": "Hydrant knocked over", "says": ["Somebody hit the hydrant and drove off. There's water going higher than the houses!"], "steps": [{"Water": 1}], "minutes": [20.0], "urgent": 2, "level": 0, "jobs": {"Water": ["water", ["hydrant_hit"]]}},
	"tap": {"title": "No water, brown water or a leak", "steps": [{"Water": 1}], "minutes": [16.0], "urgent": 3, "level": 0, "jobs": {"Water": ["water", ["curb_shut", "meter_stuck", "rusty", "valve_shut", "valve_part", "hydrant_seat", "leak"]]}},
	"sewer": {"title": "Sewer backing up", "steps": [{"Water": 1}], "minutes": [18.0], "urgent": 2, "level": 1, "jobs": {"Water": ["water", ["sewer"]]}},

	"pothole": {"title": "Pothole", "says": ["There's a hole in the road you could lose a dog in.", "I just blew a tire on a pothole. Somebody has to fix that."], "steps": [{"Road": 1}], "minutes": [14.0], "urgent": 3, "level": 0, "jobs": {"Road": ["road", ["pothole", "potholes"]]}},
	"sign_down": {"title": "Stop sign down", "says": ["Somebody drove over the stop sign and kept going.", "The stop sign is lying in the grass. Nobody is stopping."], "steps": [{"Road": 1}], "minutes": [12.0], "urgent": 2, "level": 0, "jobs": {"Road": ["road", ["signdown"]]}},
	"worn": {"title": "Cracks or worn paint", "says": {"cracks": ["The road in front of my house is coming apart. There are cracks all over it."], "*": ["You can't see the lines on this road anymore.", "The paint is gone. My kids cross here."]}, "steps": [{"Road": 1}], "minutes": [16.0], "urgent": 3, "level": 1, "jobs": {"Road": ["road", ["cracks", "crosswalk", "centre", "lanes"]]}},
	"sunk": {"title": "Sunken patch or manhole", "says": {"manhole": ["They paved the street and left the manhole way too low. Every car that hits it goes bang."], "*": ["Where they dug up the street last spring, it's sinking. There's a real drop now."]}, "steps": [{"Paving": 1}], "minutes": [20.0], "urgent": 3, "level": 0, "jobs": {"Paving": ["paving", ["trench", "manhole"]]}},
	"flooded": {"title": "Street flooded", "says": ["The street is under water! A car just went through and it came up over the bumper.", "There's a big pool where the road dips, and people keep driving into it."], "steps": [{"Sweeper": 1}], "minutes": [28.0], "urgent": 2, "level": 1, "jobs": {"Sweeper": ["sweep", ["flood"]]}},
	"drain": {"title": "Storm drain blocked", "says": ["The storm drain on my corner is covered in leaves, and the water is starting to back up.", "None of the drains on our street are working. The gutters are full to the curb."], "steps": [{"Sweeper": 1}], "minutes": [18.0], "urgent": 3, "level": 0, "jobs": {"Sweeper": ["sweep", ["drains"]]}},
	"blocked": {"title": "Trash blocking the street", "says": ["Somebody dumped sofas in the street. I can't get my car past.", "It's moving day and the whole street is full of furniture. A bus is stuck behind it."], "steps": [{"Sanitation": 1}], "minutes": [16.0], "urgent": 2, "level": 0, "jobs": {"Sanitation": ["sanitation", ["bulky"]]}},
	"pickup": {"title": "Missed trash pickup", "says": {"recycling": ["Nobody took the blue carts. They took the trash and left those."], "dumpsters": ["The dumpsters behind the stores are overflowing. They should have been emptied yesterday."], "*": ["You never took our trash. The whole street still has its carts out."]}, "steps": [{"Sanitation": 1}], "minutes": [18.0], "urgent": 3, "level": 0, "jobs": {"Sanitation": ["sanitation", ["trash", "recycling", "dumpsters"]]}},
	"truck_down": {"title": "Garbage truck broken down", "from": "radio", "steps": [{"Sanitation": 1}], "minutes": [14.0], "urgent": 3, "level": 1, "jobs": {"Sanitation": ["sanitation", ["jam", "latch", "slow", "hose", "stow", "air"]]}},

	"stranded": {"title": "Car broken down", "steps": [{"Tow": 1}], "minutes": [14.0], "urgent": 3, "level": 0, "jobs": {"Tow": ["tow", ["battery", "fuel", "starter", "flat", "lockout", "stuck"]]}},
	"parked": {"title": "Car parked in the way", "steps": [{"Parking": 1}], "minutes": [14.0], "urgent": 3, "level": 0, "jobs": {"Parking": ["parking", ["hydrant", "driveway", "bus", "double"]]}},
	"tow_away": {"title": "Car to tow away", "steps": [{"Tow": 1}], "minutes": [16.0], "urgent": 3, "level": 0, "jobs": {"Tow": ["tow", ["illegal", "bike", "blocking"]]}},
	"wreck": {"title": "Wreck to clear", "from": "radio", "steps": [{"Tow": 1}], "minutes": [20.0], "urgent": 2, "level": 1, "jobs": {"Tow": ["tow", ["crash", "crash2", "rollover", "pole"]]}},

	"radio_site": {"title": "Radio site trouble", "from": "alarm", "steps": [{"Radio": 1}], "minutes": [24.0], "urgent": 2, "level": 0,
		"jobs": {"Radio": ["radio", ["amp", "rectifier", "battery", "generator_fuel", "generator_battery", "gps", "air", "ground_bar", "door_wire", "arrestor", "cavity", "base_station", "duplexer", "wet_jumper", "tower_amp", "rust", "crushed_coax", "dish", "clock_slip", "fibre_cut", "door_lock", "tower_light", "controller"]]}},
	"radio_set": {"title": "A crew's radio is broken", "from": "radio", "steps": [{"Radio": 1}], "minutes": [14.0], "urgent": 3, "level": 0,
		"jobs": {"Radio": ["radio", ["plug_order", "plug_scan", "plug_alias", "plug_controls", "wrong_tone", "plug_group", "plug_nac", "plug_id", "plug_key", "bricked", "plug_emergency", "car_coax", "car_whip", "car_fuse"]]}},
	"cell_down": {"title": "Cell site down", "from": "alarm", "steps": [{"Cell": 1}], "minutes": [24.0], "urgent": 2, "level": 0, "jobs": {"Cell": ["cell", ["breaker", "radio", "rectifier", "battery", "fibre_dirty", "fibre_cut"]]}},
	"cell_weak": {"title": "Cell service weak", "from": "alarm", "steps": [{"Cell": 1}], "minutes": [18.0], "urgent": 3, "level": 0, "jobs": {"Cell": ["cell", ["small_breaker", "small_modem", "filter", "fan", "gen_fuel", "gen_battery", "gps", "vswr", "pim", "tilt"]]}},

	"false_alarm": {"title": "Fire alarm won't reset", "steps": [{"Safety": 1}], "minutes": [14.0], "urgent": 2, "level": 0, "jobs": {"Safety": ["fire", ["pull_latched", "detector_dusty"]]}},
	"sprinkler": {"title": "Sprinklers out of service", "steps": [{"Safety": 1}], "minutes": [18.0], "urgent": 2, "level": 1, "jobs": {"Safety": ["fire", ["valve_closed", "head_fused"]]}},
	"panel": {"title": "Fire alarm panel trouble", "steps": [{"Safety": 1}], "minutes": [16.0], "urgent": 3, "level": 0, "jobs": {"Safety": ["fire", ["ac_power", "batteries", "device_missing", "zone_disabled", "nac_dead", "nac_open", "ground", "ext_used"]]}},
	"exits": {"title": "Exit or emergency lights", "steps": [{"Safety": 1}], "minutes": [14.0], "urgent": 3, "level": 0,
		"jobs": {"Safety": ["fire", ["elight_battery", "el_breaker", "ex_blocked", "el_lamp", "ex_dark", "ex_missing", "el_charger", "el_aim", "ex_arrow", "el_90", "el_switched"]]}},

	"sick": {"title": "Somebody sick", "steps": [{"Medic": 1}], "minutes": [20.0], "urgent": 1, "level": 0,
		"jobs": {"Medic": ["medic", ["chest", "asthma", "allergy", "stroke", "overdose", "arrest", "heat"]]}},
	"injury": {"title": "Somebody hurt or unwell", "steps": [{"Medic": 1}], "minutes": [18.0], "urgent": 2, "level": 0, "jobs": {"Medic": ["medic", ["fall", "worker", "sugar", "cold", "lift"]]}},

	"none": {"title": "No emergency", "says": ["Hello? Hello? Oh. I think my phone dialed by itself. Sorry.", "What time do the fireworks start?", "My neighbor's leaves are blowing on my lawn. I want an officer.", "Is this the pizza place?"], "steps": [{}], "minutes": [0.0], "urgent": 3, "level": 0},
	"assist": {"title": "A crew asks for help", "from": "radio", "says": [""], "steps": [{}], "minutes": [12.0], "urgent": 2, "level": 9},
}
## Work that nobody telephones about: planned, or part of something else. {trade: kinds}
const NEVER := {
	"signal": ["sz_round", "relamp", "relamp_all", "borders", "housings", "masts"], "fire": [], "water": ["flow_test", "cross_check", "valve_frozen"], "road": ["stencil", "loopcut"], "paving": ["pothole", "crack", "screed_fuse", "screed_igniter", "overlay", "mill_fill"], "sanitation": ["haul", "hot"],
	"radio": [], "cell": ["audit"], "engine": ["wires"], "power": ["light_led", "light_street", "light_move", "tie", "high_line"],
	"tow": [],
	"parking": ["meters", "limit", "clean", "marks", "access", "round"],
	"snow": ["priority", "hydrant", "brine", "hill", "storm"],
	"sweep": ["route", "leaves", "curve", "spill", "bikes", "plaza", "alley", "inlets", "thaw", "service", "pretrip"],
	"metro": ["first", "relief", "trip", "door", "held", "round", "weft", "alarm", "slow", "brake", "power"],
	"medic": ["rig", "crash", "standby"],
	"bus": ["inspect", "short", "run", "late", "detour", "breakdown", "full"],
	"police": ["dark", "school", "disabled", "radar", "crash", "flagger", "letout", "gates"],
	"zone": ["walk", "shoulder", "flag", "inspect", "onelane", "shift", "lane", "takedown", "flag_busy", "mobile"],
}
## Work that only some maps have, and the calls it comes in as: {type of call: {kind of unit: kinds of its work}}.
const SOME := {
	"feeder": {"Line": ["loop", "pad_tx", "balloon"]}, "voltage": {"Line": ["elbow"]}, "wires": {"Line": ["dig_in", "car_pad", "pole_fire"]},
	"tap": {"Water": ["prv_high", "prv_low", "meter_box"]},
}
## Types that are as good as each other for a call: what it is can only be told on the spot.
const ALIKE := [["dark_feeder", "feeder"], ["dark_feeder", "dark"], ["wires", "pole_power"], ["cell_down", "cell_weak"], ["false_alarm", "panel"], ["sick", "injury"], ["flooded", "drain"]]

## Questions that can be asked, and what each may bring out, by the kind of call or the first word of it.
const ASKS := {
	"hurt": ["Is anybody hurt?", {"crash": ["Yes! She's holding her neck. She can't get out.", "No, they're all walking around."], "alarm": ["No. We're all outside."], "fire": ["I think somebody is still up there!", "Everybody's out, I think."], "wires": ["A man went near it. He's on the ground!", "No, nobody has touched it."], "pole_power": ["He's awake. He can't get out with the wires there."],
		"pothole": ["No. Just my wheel."], "hydrant": ["No, just wet."], "sign_down": ["Not yet."], "light_down": ["No, nobody was under it."], "sick": ["Not hurt. Sick."], "injury": ["Just the one person."]}],
	"road": ["Is the road blocked?", {"crash": ["Completely. Nothing is getting through.", "They've pulled over to the side."], "dark": ["People are treating it like a free-for-all."], "wires": ["Yes, it's right across."], "water_main": ["Yes. The pavement is buckling. Cars are turning around."], "hydrant": ["There's a lake, but you can drive through it."], "blocked": ["Yes. Nothing can get by."], "pothole": ["No, people drive around it."], "sunk": ["No, but everybody slows down for it."], "sewer": ["No."], "flooded": ["Yes. It's curb to curb."], "drain": ["No, you can still drive through it."], "light_down": ["Just the sidewalk."]}],
	"wires": ["Are there wires down?", {"crash": ["Yes, there are wires hanging!", "Wires? No, I don't see any."], "alarm": ["No."], "fire": ["No, nothing like that."], "pole_power": ["Yes, on the car!"], "feeder": ["Not that I can see."], "light_down": ["There are some sticking out of the bottom of it."]}],
	"smoke": ["Do you see smoke or flames?", {"alarm": ["I can smell something burning on the second floor.", "No. Just the noise."], "fire": ["Yes! Black smoke, a lot of it!"], "wires": ["Just sparks."], "crash": ["No, just steam."], "false_alarm": ["No. The firefighters already looked."], "panel": ["No, it just beeps."]}],
	"power": ["Are the houses and street lights dark too?", {"dark_feeder": ["Yes. The whole street is dark."], "dark": ["No. Everything else has power."], "flash": ["No, they're fine."], "feeder": ["Yes, everything."], "voltage": ["No, just my house."], "street_light": ["The houses are fine."], "false_alarm": ["No, we have power."], "exits": ["No. The other lights work."]}],
}


## The crews that have no voice on the radio: their jobs go to the screen in the truck.
static func crews() -> Array:
	return Maps.units().keys().filter(func(n: String) -> bool: return n.get_slice(" ", 0) not in ["Unit", "Engine", "Ladder", "Signal", "Line"])


static func title(kind: String) -> String:
	return CALLS[kind].title


static func trade_of(unit_kind: String) -> String:
	return UNITS[unit_kind][0] if UNITS.has(unit_kind) else ""


## The kind of unit a trade is, or "".
static func unit_of(trade: String) -> String:
	for k: String in UNITS:
		if UNITS[k][0] == trade and trade != "":
			return k
	return ""


## Whether a map with these trades has this type of call: everybody who is needed is there, and the work can be done.
static func fits(kind: String) -> bool:
	for s: Dictionary in CALLS[kind].steps:
		for u: String in s:
			if not serves(u):
				return false
	return CALLS[kind].get("jobs", {}).values().all(func(j: Array) -> bool: return Maps.offers(j[0]))


## Whether this map has a kind of unit. There are always police and fire engines, also where they are nobody's trade.
static func serves(unit_kind: String) -> bool:
	return unit_kind == "Engine" or trade_of(unit_kind) == "" or Maps.offers(trade_of(unit_kind))


static func agency_of(unit_kind: String) -> String:
	for a: String in AGENCIES:
		if unit_kind in AGENCIES[a]:
			return a
	return ""


static func group_of(kind: String) -> String:
	for g: String in GROUPS:
		if kind in GROUPS[g]:
			return g
	return ""


## The agencies a type of call goes to first.
static func agencies_for(kind: String) -> Array:
	var out := []
	for s: Dictionary in CALLS[kind].steps:
		for u: String in s:
			var a := agency_of(u)
			if a not in out:
				out.append(a)
	return out


static func same(a: String, b: String) -> bool:
	return a == b or ALIKE.any(func(l: Array) -> bool: return a in l and b in l)


## What a caller says when a question is put to them.
static func reply(c: Dictionary, what: String) -> String:
	var all: Dictionary = ASKS[what][1]
	var l: Array = all.get(c.kind, all.get(c.kind.get_slice("_", 0), []))
	if l.is_empty():
		return "I don't know. I'm just telling you what I see."
	if l.size() == 1:
		return l[0]
	return l[0] if c.facts.get(what, c.kind == "crash_pole" and what == "wires") else l[1]


## What the caller says first.
static func words(kind: String, job: Dictionary, rng: RandomNumberGenerator) -> String:
	var s: Variant = CALLS[kind].get("says", [])
	# Work that only some maps have is told in its own words.
	if SOME.get(kind, {}).values().any(func(l: Array) -> bool: return job.get("kind", "") in l):
		return str(job.text)
	if s is Dictionary:
		s = s.get(job.get("kind", ""), s["*"])
	if s.is_empty():
		return str(job.get("text", title(kind) + "."))
	return s[rng.randi() % s.size()]


## The kinds of work of a unit on a type of call: those every map has, and those of some, which `kinds` of the trade then has.
static func work(kind: String, u: String) -> Array:
	return CALLS[kind].jobs[u][1] + SOME.get(kind, {}).get(u, [])


## The kind of call a job of a trade would come in as, or "" when nobody telephones about it.
static func call_for(trade: String, job: String) -> String:
	for k: String in CALLS:
		var j: Dictionary = CALLS[k].get("jobs", {})
		for u: String in j:
			if j[u][0] == trade and (job in j[u][1] or job in SOME.get(k, {}).get(u, [])):
				return k
	return ""


## Marks for a call that is over, out of a hundred, and why: [total, stars, [[points, text], worst first]].
## The right crews and the right priority count most, then the time, then whether anybody was kept waiting.
static func marks(c: Dictionary) -> Array:
	var notes: Array = []
	var off := func(n: int, text: String) -> void: notes.append([-n, text])
	if c.answered > ANSWER:
		off.call(mini(20, int((c.answered - ANSWER) * 0.8) + 4), "Rang for %d seconds" % int(c.answered))
	var wait: float = c.sent_at - c.answered
	var target: float = TARGET[int(c.urgent)]
	if wait > target:
		off.call(mini(30, int((wait - target) * 0.4) + 5), "%d seconds from the call to a unit on the road" % int(wait))
	if c.wrong > 0:
		off.call(mini(36, c.wrong * 12), "Sent %s to a job that wasn't theirs" % ("a crew" if c.wrong == 1 else "%d crews" % c.wrong))
	if not same(c.type, c.kind):
		off.call(10, "It went out as \"%s\", but it was \"%s\"" % [title(c.type).to_lower(), title(c.kind).to_lower()])
	if c.prio != c.urgent:
		var far: int = absi(c.prio - c.urgent)
		off.call(8 if far == 1 else 18, "Sent as %s, but it was %s" % [PRIORITY[c.prio].to_lower(), PRIORITY[int(c.urgent)].to_lower()])
	if c.short > 0:
		off.call(mini(15, c.short * 5), "The first crews had to ask for more help")
	if c.extra > 0:
		off.call(mini(24, c.extra * 8), "%d more unit%s than it needed" % [c.extra, "" if c.extra == 1 else "s"])
	if c.late > 0.0:
		off.call(mini(15, int(c.late * 0.2) + 4), "The next crew was sent %d seconds late" % int(c.late))
	if c.idle > 0:
		off.call(mini(16, c.idle * 8), "A crew stood around waiting for its turn")
	if c.double > 0:
		off.call(mini(16, c.double * 8), "Gave a job to somebody who was already busy")
	var total := 100
	for n: Array in notes:
		total += int(n[0])
	total = maxi(0, total)
	notes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return [total, stars(total), notes]


static func stars(total: int) -> int:
	return 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1)))
