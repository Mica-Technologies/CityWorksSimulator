class_name GuideDetectors
extends RefCounted
## The field guide's pages on what a signal sees its traffic with: one for each kind, how it fails and how to fix it.
## What they say a broken one does is what `Sensors.filter` does, and a test holds the two together.

## The kinds each page is about, as Sensors names them. The first page is about all of them.
const COVERS := {
	"Loops in the road": ["loop"], "Cameras on the arm": ["bullet"], "Thermal and hybrid cameras": ["thermal", "hybrid"], "The overhead camera": ["fisheye"],
	"Radar": ["radar", "advance"], "Wireless road sensors": ["puck"], "Motion units": ["motion"],
}

const PAGES := [
	["Detectors: how they fail", """The controller gives a green to a movement that asks for one. A detector does the asking. When it breaks, it goes one of two ways, and the street tells you which.
- It calls all the time. The side street gets a long green with nobody on it. The device is dead or dirty, a loop is broken, or a card is stuck on. This is on purpose: when the card can't see, it plays safe, so nobody is forgotten.
- It never calls. Cars wait and the light never changes for them. The device is looking at the wrong place, a road sensor has a flat battery, or the card itself is dead. The card doesn't know it is missing anyone.
How to find it:
1. Watch the street, then the lights on the detector cards. Each one should come on with a car and go out after it.
2. Point at the card and press {use} to see what it sees. (Plain motion units and loops give you a list instead of a picture.)
3. No answer at all from a card that has power: change the card. If the card is fine, the trouble is at the other end of the cable.
4. After the repair, watch a car roll up, get its light on the card, and get its green."""],
	["Loops in the road", """What it is: a few turns of wire in a saw cut, sealed over. You can see the cut as a dark square, circle or diamond in the lane. Each detector card looks after two loops.
How it finds a car: the card keeps the wire humming at a steady frequency. Metal over the loop shifts it. Weather and darkness make no difference.
On the card: two lights, one for each loop. The screen lists each loop's frequency and how far it moves (ΔL/L), and says clear or CALL.
When it goes wrong:
- Broken wire: the list says OPEN LOOP and shows no frequency. It calls all the time.
- Card stuck on: also calls all the time, but the loop still has a good frequency.
- Dead card: no lights with cars waiting. Both of its loops never call.
How to test it: watch the light with an empty lane, then with a car. If one light on a card works and the other never goes out, suspect that loop.
How to fix it: change a bad card. A broken loop has to be cut into the road again on another day. Until then, mark that detector FAILED (shelf 6-1, rack 5-1) and give its phase MIN or SOFT recall (shelf 2-3, rack 1-2), so the street still gets a turn."""],
	["Cameras on the arm", """What it is: a Nightjar camera on a short pipe above the mast arm, looking at the cars that come toward it. One for each approach, each with a video card in the cabinet.
How it finds a car: you draw zones on its picture, one where the cars stop in each lane. The card calls when the picture inside a zone changes from road to car.
On the card: a THRU light and a TURN light. The screen shows the live picture. A zone is green when empty and red when the card sees a car in it.
When it goes wrong:
- Dead camera: a blue screen with NO VIDEO. It calls all the time.
- Dirty glass: a gray, smeared picture. The card can't tell car from road and calls all the time.
- Knocked out of aim: a sharp picture of the wrong place. It never calls.
- Zones in the wrong place: a good picture, with the boxes beside the cars. It never calls. Often the lane lines were moved.
- Dead card: CARD NOT ANSWERING. It never calls.
How to fix it: go up in the bucket with cones out. Hold {work} on the camera to clean the glass and set the aim, or carry a new one up to replace it. Zones are moved from the cabinet, with the buttons under the picture: put them over the lanes, up to the stop line, and press Save zones."""],
	["Thermal and hybrid cameras", """What they are: two cousins of the camera on the arm. They use the same video card, zones and screen.
- The Ember thermal camera sees heat, not light. Engines and tires glow white. Darkness, headlights and low sun don't bother it.
- The Tandem has a radar in a flat box under the camera. The radar helps when the picture is poor, and the camera helps when cars stand still.
When they go wrong, it's the same as for a plain camera:
- NO VIDEO, or a smeared picture: it calls all the time.
- Out of aim, or zones off the lanes: it never calls.
- CARD NOT ANSWERING: it never calls.
How to fix them: clean and aim from the bucket, move zones from the cabinet. Check the part before you go up. A thermal camera, a Tandem and a plain camera are three different parts, and none fits in place of another."""],
	["The overhead camera", """What it is: a Skyperch, a white dome on a bent pipe high on one pole. Its lens sees the whole junction at once, so there is only one camera and one card.
How it finds a car: like the camera on the arm, with zones for every approach on one round picture.
On the card: eight lights, one for each phase.
When it goes wrong, it goes wrong for every street at once:
- Dead camera (NO VIDEO) or dirty glass: every phase calls all the time. Every street gets its longest green, even at midnight.
- Out of aim, or zones moved: no phase calls. Only streets on recall get a green.
- Dead card: the same, no calls at all.
How to test it: watch the eight lights. All on with an empty junction is the camera. All dark with cars waiting is the card, the aim or the zones, and the screen tells you which.
How to fix it: one trip up in the bucket for the camera or its glass. It is the most expensive part on the truck, so look at the screen before you order one."""],
	["Radar", """What it is: a flat, nearly square panel with round corners, white or off-white. At most signals it stands on the arm. On an old span wire signal it hangs from the wire on a pipe, next to the heads. Radar doesn't mind that the wire moves. The Quarry watches the stop line. The Longsight looks farther up the road, for fast cars that should not be caught by a yellow. Each has a radar card.
How it finds a car: it sends out radio waves and times the echo, so it knows how far off each car is and how fast it goes. Rain, fog, dirt and darkness hardly matter.
On the card: a THRU light and a TURN light. The screen is a plan of the lanes with a dot for each car, its speed in mph, and boxes for the zones.
When it goes wrong:
- Dead unit: the screen says NO DATA. It calls all the time.
- Knocked out of aim: the dots run beside the lanes and miss the boxes. It never calls.
- Dead card: CARD NOT ANSWERING. It never calls.
How to test it: watch a real car and its dot together. The dot should drive down the lane and into the box.
How to fix it: go up in the bucket. Hold {work} to set the aim, or carry a new radar up to replace a dead one."""],
	["Wireless road sensors", """What it is: a sensor the size of a hockey puck, set in a hole in each lane. The Cairn radio hub, a small white box on a pole, listens to all of them. One hub card serves the whole junction.
How it finds a car: a car's steel bends the earth's magnetism, and the sensor feels it. It tells the hub by radio.
On the card: eight lights, one for each phase. The screen lists every sensor with its battery, its signal and when it was last heard.
When it goes wrong:
- Flat battery: about 2.3 volts, no signal, last heard days ago. That one lane never calls. The lane beside it still works.
- Hub down: NO ANSWER FROM THE HUB, and every sensor is lost at once. Every phase calls all the time.
- Dead hub card: CARD NOT ANSWERING. No phase calls.
How to test it: look down the list. One bad line is a sensor. All bad together is the hub.
How to fix it: the battery is sealed in, so you change the whole sensor. Park the truck between you and the traffic, set out cones, then hold {work} on the old one to core it out and set the new one. The hub is changed from the bucket."""],
	["Motion units", """What it is: a Buzzard, a small radar shaped like a horn. It hangs on the wire of an old span wire signal, next to the heads. Cameras are never up there: the wire moves too much, so they go on the poles. It plugs into an ordinary detector card.
How it finds a car: it listens for its own echo to change pitch off something that moves. A car that stands still is invisible, so the card has to catch it as it rolls up and hold the call.
On the card: the same lights as a loop card. There is no picture, only a list that says clear or CALL.
When it goes wrong:
- Dead unit: the card hears nothing and calls all the time.
- Turned away from the lane: it never calls.
- Dead card: no lights. It never calls.
How to test it: watch the light as a car rolls up. It should come on before the car stops.
How to fix it: change the card in the cabinet. From the bucket, hold {work} to set the aim, or carry up a new unit."""],
]


## The signal trade's guide with these pages after the one on detection.
static func with(pages: Array) -> Array:
	var out := []
	for p: Array in pages:
		out.append(p)
		if p[0] == "Detection":
			out.append_array(PAGES)
	return out
