class_name Guide
extends RefCounted
## The field guide on the tablet: short procedures, by what the technician finds.

## Who and what the game has to thank, for the front page.
const CREDITS := [
	["Made by", "mica-alex, with AngelWingsPanda. This game grew out of two: a signal engineer's and a fire alarm technician's."],
	["The city", "{city} isn't a real place. Its streets, buildings, plates and brands are made up, and any likeness to a real company or product is chance."],
	["Engine", "Godot Engine, by Juan Linietsky, Ariel Manzur and the Godot contributors. MIT license. Physics by Jolt, by Jorrit Rouwe. MIT license. FSR by Advanced Micro Devices. MIT license."],
	["Lettering", "Barlow Semi Condensed by Jeremy Tribby. Atkinson Hyperlegible Next by the Braille Institute. B612 Mono by the B612 project, for Airbus. MicaOpenHighway by Mica Technologies, on the road signs. All four under the SIL Open Font License 1.1; the licenses are in the fonts folder of the source."],
	["Radio voices", "Made by the game while you listen, with Kitten TTS 2 Nano by KittenML and the dictionary of misaki by the hexgrad project, both under the Apache License 2.0, the CMU Pronouncing Dictionary by Carnegie Mellon University, and ONNX Runtime by Microsoft, MIT license."],
	["Road signs", "Made from the drawings in Standard Highway Signs, 2024, by the Federal Highway Administration. Public domain. The agency has no part in this game."],
	["License", "Free software under the GNU General Public License, version 3. You may use it, study it, share it and change it. It comes without any warranty."],
	["Not for real work", "This game shows how these trades think, not how to do the real thing. Real cabinets, lines and panels can kill, and people's lives depend on them. Leave them to people who are trained and authorized. The paramedic's treatments are simplified for play and aren't medical training: in a real emergency, call for help."],
]

## The field guide of the life safety trade.
const FIRE := [
	["Stuck?", """Press {coach} on any call and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone. {go_on} moves on from a step you only need to read.
The guided lessons in the main menu cover one kind of problem at a time."""],
	["Every call", """1. Read the panel in the electrical room. It names what is wrong and where.
2. Before anything that could sound the alarm: call the monitoring station to go on test, then tell the front desk. Both are under Phone.
3. Find it and fix it. Parts are on the van's shelves.
4. Prove it. If you haven't tested it, it isn't fixed.
5. Reset the panel. Sign the log book in it.
6. Call the station again and put the building back in service. File the report."""],
	["Alarm, supervisory, trouble", """- ALARM, red: something says fire. Horns, strobes, and the fire department.
- SUPERVISORY, orange: the fire protection wouldn't work the way things are now. A sprinkler valve isn't open.
- TROUBLE, yellow: the system itself has a fault. A loose wire, a missing device, no power, a worn battery, a zone turned off.
ACK only stops the buzzer. SILENCE stops the horns, but the strobes keep going. RESET only works once nothing is in alarm."""],
	["The monitoring station", """- In service, every alarm brings {engine} through the city with its lights on. The operator needs about half a minute before the call goes out. Until then you can still tell them it's a false alarm.
- On test they just log it and call nobody. That also proves the line to them works.
- A drill from the panel isn't reported.
- A false alarm costs you points. One that brings the engine costs a lot more, plus a bill."""],
	["Your tools", """- {hands} bare hands. {use} uses or changes something. Hold {work} for longer work: open a detector and blow it clean, or take a horn off its box and look at its wires.
- {keys} the detector tester, a cup on a pole. Smoke for a smoke detector, warm air for a heat detector.
- {meter} the meter. Point it at a device to read its terminals.
- {gauge} the light meter. Point it at the floor to read foot-candles. Readings count with the room's lights off.
- For a high ceiling, like in a hall or a shop, stand under it and look up. The tester and the changing tool go on a long pole."""],
	["A horn that stays quiet", """Meter it while the alarm is sounding.
- 24 volts and no sound: the horn is dead. Change it.
- 0 volts: a wire is off, behind this one. The panel says OPEN CIRCUIT and names the circuit.
At rest a good circuit reads about 9 volts, reversed. That's how the panel watches the wire."""],
	["Ground faults", """A bare wire is touching a metal box somewhere. The panel knows that much, but not where.
1. On test first. At the panel, Circuits: lift one after another until the ground fault clears. That's the circuit.
2. Leave it lifted and meter its devices. They'll all read low. The lowest one is closest to the fault.
3. Take that one off its box, free the wire, and reconnect the circuit."""],
	["Batteries", """The panel has to run for a day on its batteries and then sound an alarm for five minutes.
- A worn pair shows 26 volts at rest and looks fine. Load-test it: a good pair stays above 24, a worn pair falls below 20.
- Always change both, never just one."""],
	["Emergency lights", """Each one has its own charger, battery and lamps, and comes on when it loses its 120 volts. A green lamp means it's charging. It doesn't tell you how long the battery will last.
- TEST takes the 120 volts away for thirty seconds. Dark in seconds: bad battery. One head dark: that head is bad.
- No green lamp, 120 volts at the meter: the charger board. No green lamp and 0 volts: a breaker, or the wrong wire.
- 0 volts only when the room's lights are off: it's wired through the light switch. It has to be fed from ahead of the switch. Turn breaker 6 off first.
- A red blink on a self-testing unit: it found a problem.
- A remote head has no battery. It runs off the unit it's wired to."""],
	["Light on the floor", """When the power goes out, the exit path needs 1 foot-candle on average, and no spot below a tenth. After ninety minutes it can fade to 0.6 on average.
Turn the lights of the building off, press TEST, and hold the light meter to the floor. A head that got knocked around lights the ceiling instead: hold {work} on the unit to turn it back."""],
	["Exit signs", """- One over or beside every way out, and one anywhere a stranger wouldn't know which way to turn. The arrow points the way.
- It stays lit day and night, on both sides if it has two, and can be read from 100 feet.
- Nothing hanging in front of it, and nothing brighter beside it.
- All dark at once: breaker 6 in the electrical panel. One dark, with its charge lamp green: replace the strip of lights behind the letters."""],
	["Lights and signs: the rounds", """- Every month: press TEST on each unit, watch it for thirty seconds, and look at every sign.
- Every year: ninety minutes on the batteries. Turn breaker 6 off, wait it out, and walk around to see which are still lit. Measure the floor in three rooms. Then turn breaker 6 back on.
They need a day to recharge afterward, so don't do it before a busy night. Write down how every unit did.
In a big building three teams share the work. The card tracks your part."""],
	["Sprinklers", """- One head opens at a time, over the fire, when the link in it melts. Bumping it with a ladder does the same.
- Change a head with the valve shut. Put the new one in before you open the valve.
- You can see the control valve's stem when it's open. The panel watches it.
- The inspector's test valve lets out as much water as one head. The waterflow switch waits about ten seconds, so a surge in the street main doesn't set it off."""],
	["Extinguishers", """- Needle in the green, pin in, seal unbroken, tag signed.
- Used for even one second counts as used. Change it.
- Water for wood and paper. Carbon dioxide for live equipment. Class K for cooking oil. Dry chemical for most things, but it makes a huge mess. Always put the same kind back on the same hook."""],
	["False alarms", """Read the event list. The same detector each time, and no smoke: dust, steam, or an insect. Clean it, then test it with smoke. If it still acts up, change it."""],
	["Yearly inspection", """Every detector, every pull station, every horn and strobe, the waterflow switch, the valve switch, the batteries and the extinguishers. The emergency lights have their own rounds.
Do the quiet work first and save the noise for the end, all in one go. Then reset, key by key, and go back in service. Write down what you found, even if it's nothing."""],
]

## What is the same in every trade. Fuel and food are only there while they are turned on.
const FUEL := ["Fuel", """Fill up for free at your own yard. At a fuel station the company card pays: park with your filler toward the pump, turn off the engine, get out, and use the nozzle that fits. The label on the filler says which.
The Fuel page on your phone ({phone}) shows how much is left and where the nearest station is. If you run dry, coast to the curb and have some brought out from there."""]
const FOOD := ["Food, drink and breaks", """You get hungry, thirsty and tired. It slows you down, but it never stops you.
- Pack your lunch and fill your thermos in the break room. A corner store or a fuel station sells more, out of your own pocket.
- {snack} has what helps the most. You can carry two things, and the rest stays in the cooler in your truck.
- Take a break in the truck or in a break room, from the You page on your phone ({phone})."""]
const BICYCLE := ["The bicycle", """There's a work bicycle at your shop, for calls that fit in its bag. The call says whether it does.
Pack the bag at the shop or beside your truck. {forward} pedals, {back} brakes, {left} and {right} steer, {run} pedals hard and {jump} brakes hard. {work} rings the bell and {use} gets off."""]
const SMALL_MAP := ["Finding your way", """The corner of the screen says where you are: the nearest address or the two streets that meet there. So does the map on your tablet.
When you're on a call and not there yet, a small map in the corner shows the way, with your next turn under it. Miss a turn and it finds another way.
{minimap} hides it and brings it back. In Settings you can make it larger, or keep north at the top. {map} opens the big map."""]
const SCHOOL := ["School zones", """The yellow lights over a school's speed limit sign flash on school days, before the first bell and after the last. In both cities that's when children are present, so that's when the lower limit counts.
It ends at the next speed limit or END SCHOOL ZONE sign. On an early release day the children go home about three hours sooner. On weekends and holidays the lights stay dark."""]
const TOGETHER := ["Playing together", """Up to eight people on one home network can share the city. Choose Play together in the main menu, or press Esc during a game. The host's computer keeps the company.
In one trade you share the calls. In different ones each has their own work in the same city, and somebody at the dispatch desk can send a job to your phone and tablet."""]


## The pages every trade has at the end of its guide. A dispatcher has no truck.
static func shared(game: Game) -> Array:
	var out := []
	if game.roaming:
		return out                   # it has all that applies in its own
	if game.trade != "dispatch":
		if game.fueling.on():
			out.append(FUEL)
		if game.trade not in Minimap.NONE:
			out.append(SMALL_MAP)
		out.append(BICYCLE)
		if not game.main.school_zones.ways.is_empty():
			out.append(SCHOOL)
	if game.upkeep.on():
		out.append(FOOD)
	return out + [TOGETHER]


const PAGES := [
	["Stuck?", """Press {coach} on any call and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone. {go_on} moves on from a step you only need to read.
The guided lessons in the main menu start from the beginning: what's in the cabinet, then one kind of problem at a time.
All flash isn't one single fault. It's what every serious fault looks like from the street. The monitor's screen says which one it is."""],
	["Every call", """1. Look before you touch. Note what each approach shows.
2. Park clear of the signal. Set out cones if you'll be in the road or in the bucket. The closer you are to the curb, the more lanes stay open. If your bucket goes out over a lane, the cones close that one too.
3. Read the monitor first. It stored what tripped it, and RESET wipes the screen.
4. Read the controller: status, alarms, the log.
5. Find the cause, then change the part.
6. Watch it run for at least a full cycle. Put every switch back to normal. Lock both doors.
7. File the report from the tablet."""],
	["All flash", """The monitor, the controller or a switch has put the cabinet in flash.
- Police panel or test switch on FLASH: put it back to AUTO.
- Monitor says CONFLICT: two greens or walks that should never be on together had voltage. Look for a load switch stuck on, or two field wires touching.
- Monitor says RED FAIL: a channel had no lamp voltage at all. Suspect its load switch. The channel number is on the screen.
- RED FAIL on two channels at once: look for what they share. Each flash transfer relay carries two, such as 4 and 8.
- To tell a controller from a load switch, meter the switch's input, on the three pins at its foot. Near 0 volts is a call, 24 is none.
- Monitor says DUAL IND: two colors at once on one channel.
- Monitor says CVM: the controller is dead, off or not ready. Check its switch, its breaker, its screen. The meter on the line at the foot of the monitor reads near 0 volts while the controller is healthy.
- Monitor says 24V: the cabinet supply has failed. Meter its terminals.
- It goes in and out of flash by itself: press HELP on the monitor for the last faults. A supply that sags when it's warm reads fine at first, so keep the meter on it for a minute.
- Monitor says PROGRAM CARD: it can't read the card. That can be a loose card or dirty contacts.
- CONFLICT on two greens that belong together, such as 2 and 6: look at the number on the program card. It may be another signal's.
- It flashed and runs again: HELP on the monitor and the controller's event log say what happened. LOW LINE and POWER UP at the same time is only a power dip.
- Monitor screen blank: it has no power, or it's dead."""],
	["Dark", """- Is anything else on the street dark? If not, the problem is yours.
- Meter MAIN, then each breaker. AC in and nothing out means it's open.
- Police panel SIGNALS switch on OFF makes the heads dark with the controller running.
- A breaker that trips again is feeding a short. Lift the field wires channel by channel until it holds. The last one you lifted is the bad one. Then open the handholes on that circuit.
- Nothing on the incoming line, but the UTILITY lamp on the generator box is lit: the transfer switch was left on GEN.
- Quicker: with the breaker open, the meter on a field terminal reads ohms to ground. OL is good. Near 0 is the bad wire."""],
	["Timing a street", """A driver who leaves on one green should hit the next one green. Three numbers in every signal's plan make that happen.
- Cycle: how long until everyone has had a turn. All signals on the street need the same one, or they drift apart.
- Split: each phase's part of the cycle, with its yellow and red. Share it out by traffic, but never give less than it takes to cross or clear.
- Offset: when this signal's cycle starts, by the master clock. It slides the greens sideways in the diagram until a slanted band fits through all of them.
A wide band one way often costs the other. In the morning most people drive into town, in the evening out.
A longer cycle carries more cars but makes everybody wait longer. Use the shortest one that isn't full.
Count first, try it on paper, load it, then drive it at the time of day it's for."""],
	["Storms and outages", """The power company loses a feeder and every signal on it goes dark together. You can't fix that, but you can keep people alive until it comes back.
- Look at the list before you drive. A dark signal with a thousand cars an hour comes before one with fifty.
- Batteries carry a signal for a while, then hold it in flash, then die. Those can wait, but not forever. The box on the cabinet's side shows how much is left.
- Stop signs: one at each approach. Signing only some of the approaches is worse than signing none.
- Generator: bring the truck, plug it in at the box on the cabinet's left, then throw the transfer switch to GEN. Never power a cabinet any other way: power that runs back up the line kills line workers.
- When the power is back the signal starts in flash, then runs. Then pick up the signs. A stop sign beside a green light is a trap.
- Transfer switch back to LINE before you unplug.
- If one stays dark when the street has lights, it took a hit. Meter the line, then MAIN. A surge protector with a red window has burned through to a short."""],
	["Shifts and upkeep", """The shift runs from 7:00 to 3:30, Monday to Friday. The Office page has the clock, the money and your 28 signals.
- Every signal needs an inspection every three weeks. An overdue one develops a small fault, then fails, usually at night.
- An inspection: look at every light, read the monitor, meter the supply, meter each phase's output where it's lit, check the clock, change the filter, lock up. Then say what you found.
- What to look for: an output at 70 or 80 volts, one light dimmer than the rest, a clock that's minutes off, a detector light that never blinks.
- Put the signal in flash from the door before you pull a load switch out of a running cabinet.
- Parts ordered today arrive tomorrow at seven. A courier takes an hour and a half and costs $60.
- Overtime comes out of the shop's account. Calls left overnight and overdue signals hurt the city's opinion of you, and that sets how much money you get each Friday.
- On call: some nights the phone rings. Night work pays time and a half."""],
	["Fire engines", """Signals with a small dark tube on top of the mast arm have preemption. The tube sees a fire engine's flashing emitter from a quarter mile away.
- The call goes through the blue card at the end of the detector rack. A light for each phase shows when it calls.
- The controller finishes the time to cross, gives the other street its yellow and red, and holds the engine's street green.
- TEST on the card makes the same call. No power light and TEST does nothing: change the card.
- One phase calling with no engine around: that detector is bad. Change it from the bucket.
- A call that goes on for two minutes is dropped: that's MAX PRESENCE in the log."""],
	["School zone beacons", """The yellow lights over a school's speed limit sign flash twice a school day, and drivers slow down only while they do. No wire comes to them: the panel on top charges a battery, and a small controller lights the lamps.
- A dark beacon: meter the battery first. A good one has over 12.5 volts. If it's low, find out why before you change it. The panel may be dirty, cracked or turned away from the south, or the battery may just be old.
- A full battery and a dark screen: the controller is dead. A new one comes empty, so it needs the time, the plan and this year's list of days.
- Lights at the wrong time: read the controller. PAGE goes from one page to the next, and SET puts right what the page shows. Check the clock, the day plan, the list of special days and the switch.
- Each end of a zone has its own controller. After you change a schedule, check both, or one side of the street slows down and the other doesn't.
- TEST has the lights flash for 30 seconds at any hour. Watch it at every end you worked on.
- The panel and the lights are low enough for the ladder. No bucket truck, no cones.
- Some STOP signs have a light of the same kind, on top or in the border. Its box is up by the panel, so you need the ladder for that too. It has no schedule and flashes day and night. If the post got knocked round, turn it back from the ground.
- The posts of a crossing with flashing lights are the same again, with a push button and a radio between them. A press at one sets off all of them. If only one post flashes, look at the switch. If all of them flash all the time, a button is stuck. If each side only flashes for its own button, one radio is on the wrong channel. The right channel is on the work order. When you're done, press the button and look at every post.
- A power outage doesn't touch them."""],
	["Flashing lights over stop signs", """Some crossings with STOP signs have red or yellow lights flashing overhead. The signs are what counts. The lights only help people see them sooner, so a broken one never changes who has to stop.
- They blink about once a second. The plug-in flasher in the box on the pole does that. It has two circuits that take turns.
- A light that stays on: the flasher is stuck. The meter shows a steady 120 volts on the wire to the lights.
- A light that stays dark: meter the breaker first, then the wire to the lights. Power in and none out means the flasher is dead.
- One light dark while the others blink: that light is bad. Change it from the bucket.
- Lights that blink but face the wrong way: go up in the bucket and aim them down the road again.
- If the whole block is dark, the light is too. Wait for the power company."""],
	["Crosswalk beacons that rest dark", """A pedestrian hybrid beacon hangs over a crosswalk in the middle of a block: two reds side by side, one yellow under them. It has a cabinet, a controller and a monitor like any signal.
- The round: dark, flashing yellow, steady yellow, both reds while people have their walk, the reds in turn while the hand flashes, dark again.
- What drivers do: dark means go. Both reds mean stop and stay. Reds in turn work like a STOP sign: stop, then go if your half of the crosswalk is free.
- Dark is normal, so nobody reports one that has died. Look at the walk signals: the hand should always be lit.
- It may keep somebody waiting for a while. It rests between two rounds, and it waits for a gap behind the cars from the signal next door.
- The monitor watches both reds during the walk. RED FAIL there means that one of them had no voltage: look at that channel's load switch.
- In flash it only shows yellow, and the walk signals are dark. Nobody gets across safely, so don't leave it like that.
- PED CLR is the time while the hand flashes. When it's over the cars go, so it has to be long enough for the whole width.
- After any repair, press the button and watch a whole round."""],
	["Railroad crossings", """A signal within about 200 feet of a crossing is wired to it. Cars waiting at a red must never back up over the track.
- TRACK CLEAR: about 40 seconds before the train, the street off the track gets a green to empty it. It can cut a walk short. Nothing else can.
- TRAIN: then only the street beside the track runs, with no turns toward the crossing. When the gates go up, the street that waited goes first.
- The circuit is closed when there's no train. 24 volts at its terminals means no train. A broken wire or dead relay acts like a train: the crossing street gets no green at all.
- TRACK GRN on the PREEMPT page is the green to clear the queue. The sheet in the door has the right value. DATABASE CHECK catches one that's too short.
- After any work on it, run RAIL TEST and watch it all the way through.
- These cabinets have a battery: the signal must work in a power outage, because the trains do.
- The gates, lights and bells are the railroad's. Report problems using the number on the blue sign."""],
	["The shop", """A working day starts and ends at the signal shop.
- The computer on your desk has the day's calls, the inspections that are due and the parts on order.
- The parts room has the shop's stock. Fill up the truck before you leave. Morning deliveries go on the shelf here; a courier finds you at the truck.
- The keys to Truck 1 hang on the board by the door to the office. Hold {work} there to change between the bucket truck and the pickup. The pickup has no bucket.
- The test bench is a whole cabinet with no street behind it. Hold {work} on a socket to put a part you took out on test, and let it run for thirty seconds. The head on the wall shows what phase 2 is doing.
- The console beside it changes the wiring, for the other controller or other detector cards. It also plays the cars, and tests LED modules.
- Not every part that comes back is bad. A good one goes back on the shelf. A bad one goes back to its maker, for a quarter of its price.
- At the end of the shift, bring the truck back and clock out."""],
	["Load switches", """One load switch drives one channel: red, yellow and green for a phase, or a hand and walk.
- The lights on its face show what the controller asks for.
- Meter the output, then the field terminal. About 120 V when on, under 2 V when off.
- It's asked for but there's no output: failed open. There's output but nothing asked for it: failed short.
- Quick proof: swap it with its neighbor. If the fault moves with it, the switch is bad."""],
	["Field wires", """- Put the signal in flash or open the SIGNAL breaker before you lift or connect a wire.
- Lift the whole channel, then reset. If the fault goes away, it's in the field: the head, the splice or the cable.
- Two circuits rubbed together in a wet handhole look just like a bad load switch from the monitor."""],
	["Changing timing", """On the shelf controller (blue panel): MAIN, 2 for timing, then a page. Move with the arrows, type digits, ENTER saves the value.
- 2-1 phase times: MIN GRN, PASSAGE, MAX, YELLOW, RED CLR.
- 2-2 pedestrian times: WALK, PED CLR. 2-3 recalls and options. 3-1 MODE, which belongs on TOD. 8-1 the event log.
- 3 coordination. 5 the clock and day plan. 6 detectors. 9-3 loads the program from the data key.
- YES and NO change with any digit key.
- Times are typed in tenths where the page shows a decimal: for 4.1, type 41.
Yellow (seconds) = 1 + 1.467 x speed / 20. Use the 85th percentile speed, posted + 7 if there's no study.
All red = (width + 20 ft) / (1.467 x speed) - 1. Never less than 1.
Pedestrian clearance = crossing in feet / 3.5.
The timing sheet in the door pouch has the approved values."""],
	["The rack controller", """Rack cabinets, and some converted shelf cabinets, hold a 2070: eight lines of text and two keypads.
- MENU goes to the main menu. ESC clears what you've typed, then goes back a level.
- Pages are longer than the screen. An arrow in the right-hand column means there's more: keep moving down, or press NEXT.
- MENU 1-1 phase times, 1-3 pedestrian times, 1-2 recalls and options. 2-1 MODE, which belongs on TOD. 7-3 the event log. 4-1 the clock. 5-1 detectors. 8-3 loads the program from the data key.
- YES and NO set a mark. Digits and ENT enter a number, in tenths where the page shows a decimal.
- A is live status, B phase times, C coordination, D detectors, E the monitor, F the alarms.
- It can't replace a shelf controller, or the other way around. Take the right one from the truck."""],
	["Detection", """- Press or drive over it and watch the detector lights and the call on the controller's status page.
- A card with no lights is dead. Change the card.
- A light that never goes out: a stuck card, or a loop that's gone open. If the light stays on with a good card, the trouble is out on the street: the loop, or at other signals the radar or the camera.
- Until a new loop is cut in: set that detector to FAILED (shelf 6-1, rack 5-1), and give its phase MIN or SOFT recall (shelf 2-3, rack 1-2) so it still gets served.
"""],
	["Push buttons", """The cabinet sends a small DC voltage out to the walk buttons, about 24 volts, or 20 from a rack cabinet. A press pulls it down to almost nothing, and that is the call.
- A stuck button brings the walk every cycle. A dead one, or one with a broken wire, never does.
- In the cabinet, meter the button terminal for the phase. Near 0 with nobody there: a button is stuck in.
- At the button: voltage that stays up when you press means a bad button. None at all, while the cabinet has it, means a broken wire. Mend it with a splice kit.
- The buttons for one phase share a circuit, so they all read the same. To find a stuck one, take the wire off one button at a time, with the meter in your hand, until the voltage comes back.
- Hook every wire back up before you leave."""],
	["Walk signals", """The hand, the walking person and the numbers are all in one module. If one of them fails, you change the module.
- One half never lights and the other does: the module has power, so it's bad.
- The numbers count the seconds until the hand stops flashing. The cabinet doesn't send them. The module times them itself.
- If the numbers run out too soon, look at DATABASE CHECK first. If the time to cross is listed there, set it right. If nothing is listed, the module counts wrong."""],
	["Bicycles", """- A bike path can have its own signals where it crosses a street: a small face beside the stop line, a larger one across the street, and a sign that says who they're for. Their lights show a bicycle.
- They have their own output channel, one of 13 to 16. The CHANNELS page says which. They are green with phases 2 and 6, and the monitor watches them like any other face.
- Change a dead module like one in a car signal, but from the sidewalk: no bucket. Take a bicycle module, not a ball.
- A rider needs longer than a car to get going and across. BIKE MN on the phase times page is the minimum green once a rider is detected. The database check tells you when it's too short.
- The small bicycle on the road with lines around it marks where to wait to be detected.
- Green boxes ahead of the cars let riders wait in front. Nobody turns right on red there. A box off to the side is for a left turn in two stages: over with one green, on with the next."""],
	["In the bucket", """- Put the truck within 40 feet of the head and set out cones first.
- Aim at a lens and hold {work} to take a module out. Put the new one in the same way.
- An LED module can go dark in part: single points, a piece of the rim or whole rows. It still counts as lit for the monitor, which only measures voltage, so nobody finds it but people. Change the module. A point or two missing is harmless.
- If a head gets knocked around, you can aim it again by hand: hold {work} on its body.
- Old signals still have bulbs behind ribbed glass. An LED module takes the place of the bulb, the mirror and the lens, in the same door and on the same two wires. Sometimes there's a work order to change a head or a whole signal. The modules for it are on the truck, and what you've changed stays changed.
- After a change like that, watch every new light come on once and read the monitor.
- A torn visor, a cracked lens or a housing that hangs loose means a new head. Write down what the old one is before you go to the truck: its lights, the color of the housing, the backplate and the bracket.
- A yellow reflective border around a backplate lights up in headlights, so drivers find the signal at night and when it's dark in a power failure. The Manual lets it be one to three inches wide. On a work order for borders, wipe each plate first, or the strips peel off. Afterwards shine your light on them from the ground.
- Every approach needs at least two faces for its main movement, also while you work on it. When a signal gets a whole new set, hang each new head beside the old one, plug it in, take its cover off, and only then take the old one down.
- Old mast arms get replaced over several visits. The new pole stands on a new foundation behind the old one, so the signal stays in service while the concrete hardens. Once the old pole is down, break its foundation out with the jackhammer. Tighten the nuts of the new one with the impact wrench, across the plate each time.
- Before anybody digs, mark the place in white and give the utilities time to mark their lines: red is electric, yellow is gas, orange is telephone.
- While a mast arm is down, its approach has no signal. Put the rest in flash and have STOP signs out before you take the wires apart.
- To change a head, put SIGNALS on FLASH and lift its field wires in the cabinet. Then take its wires off, unbolt it and lower it. Hang the new one, join each wire to its own light, aim it and tighten the bolts.
- The cabinet can't tell when two wires at a head are crossed. The voltage is right and the color is wrong, so go and look from the lane before you leave.
- A broken walk signal is the same work from the sidewalk, with no bucket.
- Red modules get reported first, and they matter most."""],
	["Crashes", """You may see one happen. They happen far more at a signal that's dark or flashing, or one whose yellow is too short.
- Stay out of the road. The police arrive in a minute or two, and the wrecks get towed after that.
- If a pole came down, the call shows up on the tablet right away.
- The officer may switch the signal to flash at the police panel. Sometimes nobody switches it back."""],
	["Pole down", """1. Open the SIGNAL breaker or lift that pole's field wires. The wires on the ground may be live, and two of them may be touching.
2. Cut it clear with the bolt cutters. Hold {work} on the pole.
3. Bring the truck within reach of the foundation, set out cones and set the new pole.
4. Connect the wires, close the breaker, reset the monitor.
5. Watch every head on it through a full cycle."""],
	["Signal heads", """The rules the plans follow (MUTCD, 11th edition):
- At least two faces for the main movement on every approach, 8 feet or more apart.
- One over or near the center of each through lane where the road is fast or wide.
- Lenses 12 inches, within 20 degrees to each side of the line of sight, 40 to 180 feet from the stop line.
- A turn lane with its own phase has its own face, in line with that lane.
- A flashing yellow arrow is always its own face. It never shares one with a green ball.
- Where cars are fast or the way across is wide, a left turn often has three arrows, red, yellow and green, and goes on the green one only.
- At some newer signals the walk comes on 3 to 7 seconds before the green (ADV WALK), so people are on their way before cars turn. Red with the walk on is right there, and NO TURN ON RED goes with it."""],
]
