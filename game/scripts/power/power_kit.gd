class_name PowerKit
extends RefCounted
## What the line truck carries, and what the work of a power company is called.

## type: [name, price, how many the truck holds]
const PARTS := {
	"lamp_hps": ["Sodium lamp", 24, 4], "ballast": ["Ballast and starter", 86, 2], "photocell": ["Photocell", 19, 5],
	"led_driver": ["LED driver", 118, 2], "head_led": ["LED street light", 310, 3], "globe_led": ["LED post-top", 540, 1],
	"light_fuse": ["10 amp light fuse", 6, 6], "splice_kit": ["Waterproof splice kit", 21, 4], "contactor_coil": ["Lighting contactor", 145, 1],
	"link_10": ["10 amp fuse link", 9, 6], "link_40": ["40 amp fuse link", 14, 4], "guard": ["Animal guard", 17, 4],
	"can_25": ["25 kVA transformer", 1480, 1], "can_50": ["50 kVA transformer", 2150, 1], "line_splice": ["Line splice", 32, 4],
	"connector": ["Service connectors", 11, 6], "battery_24": ["24 volt recloser battery", 210, 1], "relay_np": ["Protector relay", 1900, 1],
	"fan": ["Transformer cooling fan", 480, 1],
}
const TOOLS := ["Gloved hands", "Hot stick", "Meter"]

## kind: [title, what the caller says, minutes, pay, level, the cause as the report puts it]
const KINDS := {
	"light_lamp": ["Street light out", ["The light outside my house has been dark for a week.", "There's a street light out by the bus stop. My daughter walks home that way."], 30, 210, 0, "The lamp had burned out"],
	"light_day": ["Street light on all day", ["This light is on day and night. Who's paying for that?", "The light across the road never goes off. Not even at noon."], 25, 180, 0, "The photocell was stuck on"],
	"light_fuse": ["Street light out", ["One of the tall lights on the avenue is out.", "The light by the crosswalk is dead. It never even flickers."], 30, 230, 0, "A chewed wire had blown the fuse in the pole"],
	"squirrel": ["A few houses out", ["There was a bang on the pole and the lights went out. Our side of the street only.", "Something flashed up on the pole. Six or seven of us have no power."], 40, 380, 0, "A squirrel had blown the transformer's fuse"],
	"light_led": ["Change a light to LED", ["Work order: take down the old sodium light and hang an LED one in its place."], 35, 260, 0, "Planned work"],
	"light_cycle": ["Street light goes on and off", ["The light on our corner goes off, and five minutes later it comes back on. All night long."], 30, 220, 1, "The lamp was at the end of its life"],
	"light_ballast": ["Street light out", ["The street light is dead again. You were here in the spring for the same one."], 35, 260, 1, "The ballast had failed"],
	"light_driver": ["Street light out", ["One of the new white lights is out already.", "That new light is dark. The old ones lasted twenty years."], 30, 260, 1, "The LED driver had failed"],
	"light_violet": ["Street light the wrong color", ["Why is our street light purple?", "One of the new lights has gone violet. It looks like a nightclub out here."], 35, 280, 1, "The LEDs had lost their coating"],
	"light_block": ["A whole row of lights out", ["Every street light on this block is dark. The houses are fine."], 40, 330, 1, "The contactor for the row had failed"],
	"light_move": ["Move a street light", ["Work order: the light is behind a tree. Move it one pole along."], 60, 420, 1, "Planned work"],
	"tree": ["A street without power", ["A branch came down on the wires and the whole street went out.", "Our street is dark. There's a tree limb hanging in the lines."], 60, 560, 1, "A limb on the line had blown the tap's fuse"],
	"neutral": ["Lights too bright and too dim", ["Half of my lights are blinding and the other half are brown. The TV just popped."], 40, 420, 1, "The neutral to the house had come loose"],
	"tx_dead": ["A few houses out", ["The power went off with a groan. There's oil running down the pole.", "Seven of us out since breakfast. The thing on the pole looks swollen."], 70, 780, 2, "The transformer had failed inside"],
	"tx_over": ["Low voltage in the evening", ["The lights go dim when everyone gets home. The air conditioner won't start."], 70, 760, 2, "The transformer was too small for its load"],
	"light_down": ["Light pole knocked down", ["Police: a van has hit a light pole. It's lying on the sidewalk and there are wires sticking out."], 70, 720, 2, "A vehicle had hit the pole"],
	"recloser": ["Half a feeder out", ["Operations: the recloser opened on lightning and won't close. Customers are out past it."], 50, 690, 2, "The recloser's battery was dead"],
	"station_fan": ["Substation transformer hot", ["Operations: a high temperature alarm from the station. Go check it before it trips."], 45, 640, 2, "A cooling fan had failed"],
	"wire_down": ["Wire down in the street", ["There's a wire lying across the road and it's buzzing! I've told people to stay back."], 80, 940, 3, "A splice in the line had let go"],
	"pole_hit": ["Car into a power pole", ["Fire dispatch: a car against a utility pole, wires down on it, the driver is still inside. The whole area is dark."], 110, 1500, 3, "A vehicle had broken the pole"],
	"cable": ["Buildings out, buried lines", ["We have no power in the whole complex. There are no poles here, so I don't know what to tell you."], 90, 1200, 3, "A buried cable had failed"],
	"vault": ["Network protector open", ["Operations: a network protector in a vault downtown hasn't closed since Sunday. The others are carrying its load."], 70, 1100, 3, "The protector's relay had failed"],
	"tie": ["Move load to another feeder", ["Work order: operations wants a section moved to the neighboring feeder before tomorrow's work at the station."], 60, 820, 3, "Planned work"],
}
const ALIKE := [
	["light_lamp", "light_day", "light_fuse", "light_cycle", "light_ballast", "light_driver", "light_violet", "light_block"],
	["squirrel", "tree", "neutral", "tx_dead", "tx_over", "recloser"],
	["cable", "vault", "station_fan"],
]
const LESSONS := {
	"pw_lamp": ["A street light that's out", "The bucket, the light's door, the lamp", "light_lamp"],
	"pw_fuse": ["Lights that quit for no reason", "The fuse in the pole, and a splice", "light_fuse"],
	"pw_squirrel": ["Six houses dark", "Reading an outage, the cutout, and proving it dead", "squirrel"],
	"pw_transformer": ["A new transformer", "Dead, tested and grounded before you touch it", "tx_dead"],
	"pw_wire": ["Wire down", "Making the street safe, then the line", "wire_down"],
	"pw_cable": ["Lines you can't see", "Fault indicators, switching, and finding the spot", "cable"],
	"pw_vault": ["Under the sidewalk", "Testing the air, and a network protector", "vault"],
}
const TELLS := {
	"light_lamp": "good voltage at the light and starter pulses from the ballast, and still no arc.",
	"light_day": "it was on at noon, with the cell in full daylight.",
	"light_fuse": "voltage on one side of the fuse in the pole but none on the other.",
	"squirrel": "only the houses of one transformer were out, and the fuse tube was hanging open above a dead squirrel.",
	"light_cycle": "it lit, ran for a few minutes and went out, over and over: a worn lamp needs more voltage than the ballast can give.",
	"light_ballast": "good voltage going in, but no pulses coming out.",
	"light_driver": "121 volts into the driver and nothing out of it.",
	"light_violet": "the light worked but was violet: white LEDs are blue ones under a yellow coating, and it had come off.",
	"light_block": "one light out is the light. A whole row is whatever feeds the row.",
	"tree": "one street out points to the fuse where that street branches off the main line.",
	"neutral": "88 volts on one leg and 152 on the other: they still add up to 240, so only the neutral can be missing.",
	"tx_dead": "the fuse was blown, the can was swollen, and the winding measured 0.3 ohms.",
	"tx_over": "145 amps on a can rated for 104, and 105 volts at the houses.",
	"light_down": "it was lying right there on the sidewalk.",
	"recloser": "the panel read 9.1 volts on a 24 volt battery: there was nothing left to close it with.",
	"station_fan": "one fan had stopped while the winding was at 108 degrees.",
	"wire_down": "a burned end on both halves, where the splice had been.",
	"pole_hit": "the car was still there.",
	"cable": "the fault indicator at the first cabinet had tripped and the one at the second hadn't: the fault was between them.",
	"vault": "the voltage across the open protector said close, but the relay didn't respond.",
}
const GUIDE := [
	["Stuck?", """Press {coach} on any call and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone. {go_on} moves on from a step you only need to read.
The guided lessons on the front page cover one kind of problem at a time."""],
	["Every call", """1. Cones out behind the truck. Gloves, sleeves, hard hat and suit from the gear locker.
2. Figure out how much is dark before you look for why.
3. If you have to touch a line: open it, tag it, test it, ground it. In that order.
4. Fix it. Parts are in the truck's bins.
5. Grounds off, tag off, close, and measure at the customer's end.
6. Tell operations. File the report."""],
	["The bucket", """Point at anything up on a pole and press {use}: the bucket takes you there. {forward} {left} {back} {right} move it by hand, {jump} goes up and {crouch} goes down. {down} brings it down.
It reaches 13 meters from the truck. If it stops short, bring the truck closer.
The last arm is fiberglass and doesn't carry current to the ground. Your own body does, if you touch a line and the pole at the same time."""],
	["How much is dark?", """- One house: the service to it.
- Six to ten houses: their transformer or its fuse.
- A street: the fuse where the street branches off the main line.
- Half a feeder: the recloser halfway along it.
- A whole feeder: the breaker at the substation.
Look at the map before you look at the pole."""],
	["Dead, tested, grounded", """A line that's off isn't necessarily dead. Somebody else can close it, a generator in a basement can feed it backwards, and a line beside it can charge it.
- OPEN every way in, and hang a tag with your name on each. Only the person on the tag can close a tagged switch.
- TEST with a tester you just saw work on something live, and keep the gloves and sleeves on: until this says so, it's live.
- GROUND: the clamp to the neutral or the ground rod goes on first, then the one on the line, with the stick.
- Take the grounds off in the opposite order: the line first, the ground end last."""],
	["Wire on the ground", """It's live. It stays live until you've opened it, tested it and grounded it yourself. A recloser can switch a downed line back on two or three times.
Keep everybody 10 meters back. The ground around it is live too, less with every step. That's why you shuffle away from one and don't run.
Someone in a car under a wire stays in the car."""],
	["Reclosers", """Most faults on a line are gone in a second: a branch, a bird, lightning. A recloser opens, waits, and tries again: twice fast, twice slow. If the fault is still there it stays open. That's LOCKOUT, and it means go and look.
Its panel shows how often it opened and how many amps it saw. It needs its own battery to close."""],
	["Fuses and cutouts", """The fuse is a thin link in a tube. When it blows, the tube drops open and hangs: you can see it from the street.
A transformer's link is about 10 amps, and a street's is 40. Put in what the pole tag says. A bigger one doesn't protect anything.
Open and close it with the hot stick, in one go, and don't look at it as it closes."""],
	["Two hundred and forty", """A house gets two legs of 120 volts and a neutral between them. Between the legs is 240.
- Both legs low: the transformer is overloaded or the line is long.
- One high and one low, still 240 together: the neutral is loose. That burns down kitchens, so pull the meter until it's fixed.
- One leg missing: half the house is out."""],
	["Street lights", """Old ones are amber: a sodium lamp, a ballast to hold it steady and a starter to light it. New ones are white: LEDs and a driver.
- Out: is there voltage? Then the lamp or the ballast. The ballast sends pulses to a lamp it's trying to light.
- Goes off and on: the lamp is worn out.
- On in the daytime: the photocell. It's designed to fail that way, so a street never goes dark because of one.
- Violet: the LEDs lost their coating. The maker replaces them.
- A whole row: the contactor or its photocell, in the cabinet at the end.
In the daytime the photocell holds the light off. Put your glove over it before you measure the ballast or the driver, or to see the light work."""],
	["Buried lines", """Green cabinets are transformers fed from both ends of a loop. One point in the loop is always left open.
Each cable has a fault indicator. A fault passes current through every indicator on the way to it and none beyond it, so the problem is between the last tripped one and the first untripped one.
Open both ends of the bad piece, then close the open point: everybody is back on, and you can take your time digging.
The thumper sends a jolt down the cable. It's loudest over the hole."""],
	["Vaults", """People have died in vaults that looked safe. Test the air before you take the lid off and again before you go down: oxygen first, then gas. Keep the blower running. Somebody stays up top.
Downtown is a network: many transformers feed one web, and nobody notices when one drops out. The protector in each vault keeps the web from feeding back into a dead feeder."""],
	["Amps on a feeder", """A feeder is good for 400 amps. Before you move load from one to another, add them up.
Close the tie first, then open the old way. For a moment both feed it, and nobody's clock blinks."""],
]
