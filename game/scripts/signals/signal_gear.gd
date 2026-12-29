class_name SignalGear
extends RefCounted
## Which signal hardware a map has. A map without `equipment` in its map.json has the first city's: shelf cabinets
## and a few racks. "southwest" is the other set: one tall rack cabinet everywhere, long arms with street lights on
## them, batteries in a box at the side and a meter in a pedestal of its own.
##
## There is one signal trade. The parts have the same keys everywhere (load_switch, monitor, contactor), and this
## says what people call them here, which kinds of call there are besides, and what is told about them differently.
## The makers are invented on both.

const SOUTHWEST := "southwest"

## What a part is called here, by its key; and a part that only this set has: [name, cost, how many the truck has].
const PARTS := {
	"load_switch": "Switch pack", "supply": "24 volt supply", "controller_rack": "Rack controller", "monitor": "Conflict monitor",
	"contactor": "Signal bus relay", "push_button": "Accessible push button",
	"bbs": ["Backup battery set", 1180, 1],
}

## The same thing in a sentence. The longer of two that begin alike comes first.
const WORDS := [
	["load switches", "switch packs"], ["load switch", "switch pack"], ["Load switches", "Switch packs"], ["Load switch", "Switch pack"],
	["malfunction monitor", "conflict monitor"], ["Malfunction monitor", "Conflict monitor"],
	["cabinet power supply", "24 volt supply"], ["Cabinet power supply", "24 volt supply"], ["cabinet supply", "24 volt supply"],
	["detector rack", "input file"],
	["signal bus contactor", "signal bus relay"], ["Signal bus contactor", "Signal bus relay"], ["signal contactor", "signal bus relay"], ["contactor", "bus relay"],
	["in a handhole at the foot of the pole", "in a pull box in the sidewalk, beside the pole"], ["in the handhole at the foot of the pole", "in the pull box beside the pole"],
	["at the splice at the foot of the pole", "at the splice in the pull box beside the pole"],
	["handholes", "pull boxes"], ["handhole", "pull box"], ["Handhole", "Pull box"],
	["on the door is ON", "on the power assembly is ON"], ["The switch on the door", "The switch on the power assembly"], ["The one on the door", "The one on the power assembly"],
	["Switch STOP TIME on the door", "Switch STOP TIME on the power assembly"], ["in flash from the door", "in flash from the power assembly"],
	["Rack cabinets, and some converted shelf cabinets, hold a 2070:", "Every cabinet here holds the same one:"],
	["The box on the cabinet's side shows", "The battery cabinet on its side shows"],
]

## Calls that only this set can have, as in Jobs.KINDS, with the cause and what gave it away.
const KINDS := {
	"bbs": ["Battery backup alarm", ["The signal is running fine. The alarm came in from its battery cabinet overnight.", "The battery backup there failed its own test. The next time the power goes out, that corner goes dark."], 45, 1420, 1],
}
const LESSONS := {"backup": ["The battery backup", "The signal runs fine, but its batteries won't. Metering them, and changing them with the lights still on.", "bbs"]}
const CAUSES := {"bbs": "The backup batteries were worn out"}
const TELLS := {
	"bbs": "The signal ran as if nothing was wrong, because the power was on. The backup said BATTERY FAULT, and the meter read 31 volts on a string that should have 54.",
	"loop": "One light never went out with the lane empty, while the other light on the same card came and went. That's a broken loop. The controller now ignores it and serves the phase every cycle until the road can be cut.",
}

## Steps of the walk-through that are different here, by the step's name: [what to do, why]. Empty keeps what there is.
const STEPS := {
	"t_ls": ["These are the switch packs, in the output file.", "The muscle. Each one is a channel: it takes the controller's small signal and switches 120 volts to the red, yellow and green of one movement. Walk signals have packs of their own. When one fails, that movement goes wrong."],
	"t_mmu": ["This is the conflict monitor, beside the switch packs.", ""],
	"t_fl": ["These are the flashers. The clear boxes below the output file are the flash transfer relays.", ""],
	"t_sup": ["This is the 24 volt supply, in the power assembly.", ""],
	"t_brk": ["These are the breakers, in the same assembly.", "MAIN feeds everything. SIGNAL feeds the lamps, the controller and the monitor. Power runs from here through the signal bus relay to the switch packs, and from them to the street."],
	"t_det": ["These are the detector cards, in the input file.", ""],
	"t_door": ["And the switches at the right of the power assembly.", "CONTROLLER turns it on and off. STOP TIME freezes it. SIGNALS puts it in flash by hand. The papers in the door are the signal plan, the approved timing and the log book."],
	"line": ["Meter the incoming line, on the block above the breakers.", ""],
}

## The page of the field guide about it, which comes after "Every call".
const PAGES := [
	["This city's cabinets", """Every signal here has the same tall cabinet with a rack in it. From the top down:
- Controller: a keypad and a screen on the front. It decides who goes.
- Input file: a row of slots for the detector cards. The preemption card is at the end, and beside it a card with a light for each walk button.
- Power assembly: 24 volt supply, flashers, breakers, the signal bus relay, the surge protector and the test switches.
- Output file: a switch pack for each channel. The walks sit beside the phases they go with, so read the number under the pack.
- Conflict monitor: beside the output file, with its program card in the front.
- Flash transfer relays, then the field terminals.
Real ones have the relays and the field terminals behind the back door. Here everything is at the front."""],
	["Battery backup", """The cabinet on the side holds an inverter and four 12 volt batteries in a row. A good set runs the signal for two hours or more.
- The screen says READY, ON BATTERY or BATTERY FAULT. The signal looks normal either way until the power goes out.
- Meter the string: about 54 volts on charge is good. In the 30s, at least one battery is dead. Change all four together. One old battery ruins three new ones.
- Turn the switch to BYPASS before you pull them. The signal then runs straight from the street.
- Turn it back to NORMAL when you're done. In BYPASS there's no backup."""],
	["The meter pedestal", """The steel pedestal a few steps from the cabinet has the electric meter and the service breaker. The power company's side is live even when the breaker is off.
- 120 volts at the pedestal and none in the cabinet: the trouble is ours.
- Nothing at the pedestal: call the power company."""],
	["Lights over wide streets", """- Each left-turn lane has its own arrow over it, and one more low on the far left corner. Each through lane has its own light, and there's one more low on the right.
- The yellow border on the backplate reflects headlights, so drivers can still see where the signal is when it's dark.
- The pole also carries a street light and the lit street name. They have their own circuit.
- The wires to the lights are joined in a pull box in the sidewalk beside the pole.
- Walk buttons tick quietly so that people who can't see can find them. The arrow on the button points along the crosswalk."""],
]


static func west() -> bool:
	return str(Maps.here().get("equipment", "")) == SOUTHWEST


## Anything said about the hardware, in the words that are used here.
static func say(text: String) -> String:
	if text == "" or not west():
		return text
	for q: Array in WORDS:
		text = text.replace(q[0], q[1])
	return text


## The parts of the trade by the names they have here. `all` is the first map's, and is not changed.
static func parts(all: Dictionary) -> Dictionary:
	if not west():
		return all
	var out := all.duplicate(true)
	for k: String in PARTS:
		if PARTS[k] is Array:
			out[k] = PARTS[k].duplicate()
		else:
			out[k][0] = PARTS[k]
	return out


static func pages(all: Array) -> Array:
	if not west():
		return all
	var out := []
	for p: Array in all:
		out.append([say(p[0]), say(p[1])])
		if p[0] == "Every call":
			out.append_array(PAGES)
	return out


## What gave a fault away, or nothing where there is nothing to tell. `s`: the SignalSite or Beacon it was at.
static func tell(kind: String, s: Variant = null) -> String:
	if s is SignalSite and Hybrid.is_one(s.d) and HybridJobs.TELLS.has(kind):
		return say(HybridJobs.TELLS[kind])
	if west() and TELLS.has(kind):
		return TELLS[kind]
	return say(Coach.TELLS.get(kind, Roadside.all("TELLS").get(kind, "")))
