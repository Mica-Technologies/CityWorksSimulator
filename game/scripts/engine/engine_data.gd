class_name EngineData
## What an engine company is called to, what was behind it, and what it says in the books.

## kind: [title, what the caller says, minutes allowed, pay, level]
const KINDS := {
	"room_fire": ["Building fire", ["The alarm is ringing and there's smoke in the hallway!", "I can see smoke behind a door. People are coming out."], 40, 620, 0],
	"false_alarm": ["Fire alarm", ["The monitoring company has an automatic alarm. Nobody on site has called."], 25, 210, 0],
	"pipe": ["Water flow alarm", ["The alarm is on and it's raining in here! I don't smell any smoke."], 28, 260, 0],
	"medical": ["Lift assist", ["My coworker slid off a chair and can't get up. He says he isn't hurt."], 20, 160, 0],
	"car_fire": ["Car fire", ["There's a car on fire! The driver got out. It's really going!"], 30, 340, 1],
	"wires": ["Wires down", ["A wire came down on the street. It's sparking!"], 30, 240, 1],
}

## kind: {key: [what the report says, what gives it away]}
const CAUSES := {
	"room_fire": {
		"heater": ["A space heater stood too close to paper", "The deepest char is behind a space heater. Its switch is still on HIGH."],
		"battery": ["A battery pack failed on its charger", "The deepest char is around a charger. The battery on it has burst open, cell by cell."],
		"smoking": ["Smoking materials in a waste bin", "The char goes down into a waste bin. There are cigarette ends at the bottom."],
		"cord": ["An overloaded extension cord", "The char starts under a rug, along an extension cord. Its copper has melted into beads."],
	},
	"false_alarm": {
		"pull": ["A pull station was pulled with no fire", "The handle is down. Nobody saw who did it, and there's no smoke or heat anywhere near it."],
		"dust": ["Dust in a smoke detector", "The detector is gray with dust, and somebody sanded a wall right under it today."],
		"toast": ["Burnt toast", "It smells of toast in here. There's a toaster with two black slices in it."],
		"steam": ["Steam from a shower or a kettle", "The ceiling is wet around the detector. It was steam."],
	},
	"pipe": {
		"ladder": ["A ladder broke a sprinkler", "The sprinkler's frame is bent sideways, and there's a ladder on the floor under it."],
		"frozen": ["A frozen pipe split a sprinkler", "The head has burst at the seat, and the pipe above it is ice cold. The window was left open."],
		"rust": ["An old sprinkler gave way", "The head is green with corrosion. Nothing touched it. It just let go."],
	},
	"car_fire": {
		"fuel": ["A fuel leak onto a hot engine", "The burn is deepest around the fuel line, right above the exhaust."],
		"electric": ["A short in the wiring under the hood", "The main cable has rubbed through on a bracket. The copper is beaded there."],
		"brake": ["A brake that never let go", "One wheel burned long before the rest. Its brake is stuck on."],
	},
	"wires": {
		"branch": ["A branch brought the wire down", "There's a fresh branch on the sidewalk, right under the break."],
		"clamp": ["A connector on the pole failed", "The end of the wire is clean, with half of a burnt clamp still on it."],
	},
	"medical": {},
}

const GUIDE := [
	["Stuck?", "Press {coach} on any call and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\nTurnout gear is on the rack at the station, and air packs, hose and tools are on the engine. {down} puts your mask on and takes it off, {keys} is the irons, and {gauge} is the thermal camera.\nYour partner and the pump operator are under Calls on your phone ({phone}) once you're at the scene. One stays with you or waits, the other can take the hydrant.\nIf you can't get out of a spot, press Esc and choose \"Put me back by the engine\"."],
	["The first two minutes", "Read the run sheet: where it is, and what was reported. Turnout gear and an air pack go on before you leave the floor. Then lights and siren. The emitter on the roof asks the signals ahead for a green, but look before you go through."],
	["Most alarms aren't fires", "Go in as if this one is. Read the panel: it names the zone and the device. Walk there with the camera, look at the device, and find out what set it off. Then tell the building what you found."],
	["Your air", "A 45 minute bottle gives about 20 minutes of hard work. Mask on before the smoke, never after. When the bell rings you have a third left, and that third is for the way out."],
	["Stay with your partner", "Nobody works alone in smoke. If your partner isn't beside you, wait or go back."],
	["Doors", "A closed door holds a fire back for a long time. Keep it shut until you have water. Every open door gives the fire air and the smoke a way out."],
	["Smoke and heat", "Smoke fills a room from the ceiling down. Under it you can see and breathe easier, so crouch. Fog from the nozzle takes the heat out of the smoke; a straight stream reaches what's burning."],
	["The pump", "Shift to PUMP. Open TANK TO PUMP. Open the crosslay. Bring the throttle up to about 120 psi. The hose keeps about 70 of that for itself, and 50 are left at the nozzle: 150 gallons a minute. Your tank is empty in five minutes, so get a hydrant."],
	["Hydrants", "The top and the caps show what a hydrant can give. Light blue is the best, 1,500 gallons a minute or more. Green gives 1,000 or more, orange 500 or more, and red less than that. One line needs about 150, so any of them beats an empty tank. For a big fire, drive past a red one if a better one is close.\nTake the supply line to the hydrant. Hold {work} to flush it for a moment first. If nothing comes out, it's dead, so go to the next one. Then screw the line on and open the hydrant all the way. Then open the main intake at the panel."],
	["Sprinklers", "A sprinkler system that works will hold most fires. Feed it through the fire department connection at 125 psi or more. If its valve is shut, it won't do anything: opening the valve, or feeding the connection, puts water on the fire."],
	["After the fire", "Set the fan at the door and clear the smoke, but not until the fire is knocked down. Open up where it started, check the walls with the camera, and find the cause. Never reset an alarm system that has worked: write it down and hand it over to the life safety company."],
	["Wires down", "Every wire is live until the power company says it's dead. Stay thirty feet away and keep everybody else there too. Cones, tape, one phone call, and wait."],
	["Car fires", "Come from the side, in full gear and on air. Fire under a shut hood hides from your stream: force it. Soak it, then check it with the camera before you leave."],
]


## No pipe freezes in a city that has no winter: one without a snow crew.
static func causes(kind: String) -> Array:
	return CAUSES.get(kind, {}).keys().filter(func(k: String) -> bool: return k != "frozen" or Maps.offers("snow"))


static func says(key: String) -> String:
	for k: String in CAUSES:
		if CAUSES[k].has(key):
			return CAUSES[k][key][0]
	return ""


static func clue(key: String) -> String:
	for k: String in CAUSES:
		if CAUSES[k].has(key):
			return CAUSES[k][key][1]
	return ""


## What burns, holds water and has people in it: the places on the ground floor where a fire can start.
static func spots(plan: String) -> Array:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/sites/%s.json" % plan))
	return m.get("hotspots", []).filter(func(h: Dictionary) -> bool: return h.get("class", "A") == "A" and float(h.pos[1]) < 3.4)
