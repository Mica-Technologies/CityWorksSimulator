class_name Guide
extends RefCounted
## The field guide on the tablet: short procedures, by what the technician finds.

## Who and what the game has to thank, for the front page.
const CREDITS := [
	["Made by", "mica-alex, with AngelWingsPanda. This game grew out of two: a signal engineer's and a fire alarm technician's."],
	["The city", "Merrimack is not a real place. Its streets, buildings, plates and brands are made up, and any likeness to a real company or product is chance."],
	["Engine", "Godot Engine, by Juan Linietsky, Ariel Manzur and the Godot contributors. MIT licence. Physics by Jolt, by Jorrit Rouwe. MIT licence. FSR by Advanced Micro Devices. MIT licence."],
	["Lettering", "Barlow Semi Condensed by Jeremy Tribby. Atkinson Hyperlegible Next by the Braille Institute. B612 Mono by the B612 project, for Airbus. All three under the SIL Open Font License 1.1; the licences are in the fonts folder of the source."],
	["Licence", "Free software under the GNU General Public License, version 3. You may use it, study it, share it and change it. It comes without any warranty."],
	["Not for real work", "What you learn here is how the trade thinks, not how to work on live equipment. Real cabinets and panels can kill, and people's lives depend on them. Leave them to those who are trained and allowed."],
]

## The field guide of the life safety trade.
const FIRE := [
	["Stuck?", """Press {coach} on any call and somebody walks you through it: the next thing to do, why, and a ring round the place. Press {coach} again to go on alone. {go_on} moves on from a step that only had to be read.
The guided lessons on the front page take one kind of trouble at a time."""],
	["Every call", """1. Read the panel in the electrical room. It names what is wrong and where.
2. Before anything that could sound the alarm: call the monitoring station and go on test, then tell the front desk. Both are under Phone.
3. Find it and mend it. Parts are on the van's shelves.
4. Prove it. A thing that was mended and not tested is not mended.
5. Reset the panel. Sign the log book in it.
6. Call the station again and put the building back in service. File the report."""],
	["Alarm, supervisory, trouble", """- ALARM, red: something says fire. Horns, strobes, and the fire department.
- SUPERVISORY, orange: the fire protection would not work as it stands. A sprinkler valve is not open.
- TROUBLE, yellow: the system itself has a fault. A wire off, a device gone, no power, a tired battery, a zone turned off.
ACK stops the buzzer and nothing else. SILENCE stops the horns; the strobes go on. RESET works only when nothing is in alarm any more."""],
	["The monitoring station", """- In service, every alarm brings Engine 4 through the city with its lights on. The operator needs about half a minute before the call goes out. In that time you can still say it is a false alarm.
- On test they write it down and call nobody. That also proves that the line to them works.
- A drill from the panel is not reported.
- A false alarm costs marks. One that brings the engine costs far more, and a bill."""],
	["Your tools", """- {hands} bare hands. {use} uses or changes a thing. Hold {work} for longer work: open a detector and blow it clean, or take a horn off its box and look at its wires.
- {keys} the detector tester, a cup on a pole. Smoke for a smoke detector, warm air for a heat detector.
- {meter} the meter. Point it at a device to read its terminals.
- {gauge} the light meter. Point it at the floor to read foot-candles. It counts with the room's lights off.
- A ceiling out of reach, as in a hall or a shop: stand under it and look up. The tester and the changing tool go on a long pole."""],
	["A horn that stays quiet", """Meter it while the alarm runs.
- 24 volts and no sound: the horn is dead. Change it.
- 0 volts: a wire is off, behind this one. The panel says OPEN CIRCUIT and names the circuit.
At rest a good circuit reads about 9 volts backwards. That is how the panel watches the wire."""],
	["Ground faults", """A bare wire touches a metal box somewhere. The panel knows that, and not where.
1. On test first. At the panel, Circuits: lift one after another until the ground fault clears. That is the circuit.
2. Leave it lifted and meter its devices. All read low. The lowest is the nearest to the fault.
3. Take that one off its box, free the wire, and land the circuit again."""],
	["Batteries", """The panel must run a day on its batteries and then sound an alarm for five minutes.
- A worn pair shows 26 volts at rest and looks healthy. Load-test it: a good pair stays above 24, a worn pair falls below 20.
- Change both, never one."""],
	["Emergency lights", """Each has a charger, a battery and lamps of its own, and lights when its 120 volts go away. A green lamp means it is on charge. It says nothing about how long the battery will last.
- TEST takes the 120 volts away for thirty seconds. Dark in seconds: the battery. One head dark: that head.
- No green lamp, 120 volts at the meter: the charger board. No green lamp and 0 volts: a breaker, or the wrong wire.
- 0 volts only when the room's lights are off: it hangs on the light switch. It has to be fed from ahead of it. Breaker 6 off first.
- A red blink on one that tests itself: it has found something.
- A remote head has no battery. It lives on the unit it is wired to."""],
	["Light on the floor", """On the way out there should be 1 foot-candle on average when the power goes, and nowhere less than a tenth. After ninety minutes it may have faded to 0.6 on average.
Turn the lights of the building off, press TEST, and hold the light meter to the floor. A head that somebody has knocked round lights the ceiling: hold {work} on the unit to turn it back."""],
	["Exit signs", """- One over or beside every way out, and one wherever a stranger would not know which way to turn. The arrow points along the way.
- It is lit day and night, on both sides if it has two, and can be read from 100 feet.
- Nothing hangs in front of it, and nothing brighter beside it.
- All dark at once: breaker 6 in the electrical panel. One dark, with its charge lamp green: the strip of lights behind the letters."""],
	["Lights and signs, the rounds", """- Every month: press TEST on each unit, watch it for thirty seconds, and look at every sign.
- Every year: ninety minutes on the batteries. Turn breaker 6 off, wait it out, and walk round to see which are still lit. Measure the floor in three rooms. Then breaker 6 on again.
They need a day to charge afterwards, so do not do it before a busy night. Write down what every unit did.
In a big building three teams share the work. The card counts your part."""],
	["Sprinklers", """- One head opens at a time, over the fire, when the link in it melts. A knock with a ladder does the same.
- A head is changed with the valve shut. Fit it before you open the valve.
- The control valve shows its stem when it is open. The panel watches it.
- The inspector's test valve lets out as much water as one head. The waterflow switch waits about ten seconds, so that a surge in the street main does not set it off."""],
	["Extinguishers", """- Needle in the green, pin in, seal unbroken, tag signed.
- Used for one second is used. Change it.
- Water for wood and paper. Carbon dioxide for live equipment. Class K for cooking oil. Dry chemical for most things, and a great mess. The same kind goes back on the same hook."""],
	["False alarms", """Read the event list. The same detector each time, and no smoke: dust, steam, or an insect. Clean it, then test it with smoke. If it is still nervous, change it."""],
	["Yearly inspection", """Every detector, every pull station, every horn and strobe, the waterflow switch, the valve switch, the batteries and the extinguishers. The emergency lights have rounds of their own.
Do what is quiet first and the noise at the end, all in one go. Then reset, key by key, and go back in service. Write down what you found, even if it is nothing."""],
]

const PAGES := [
	["Stuck?", """Press {coach} on any call and somebody walks you through it: the next thing to do, why, and a ring round the place. Press {coach} again to go on alone. {go_on} moves on from a step that only had to be read.
The guided lessons on the front page start from the beginning: what is in the cabinet, then one kind of trouble at a time.
All flash is not one fault. It is what every serious fault looks like from the street. The monitor's screen says which one it is."""],
	["Every call", """1. Look before you touch. Note what each approach shows.
2. Park clear of the signal, set out cones if you will be in the road or in the bucket.
3. Read the monitor first. It has stored what tripped it, and RESET wipes the screen.
4. Read the controller: status, alarms, the log.
5. Find the cause, then change the part.
6. Watch it run for at least a full cycle. Return every switch to normal. Lock both doors.
7. File the report from the tablet."""],
	["All flash", """The monitor, the controller or a switch has put the cabinet in flash.
- Police panel or test switch on FLASH: put it back to AUTO.
- Monitor says CONFLICT: two greens or walks that must not be on together had voltage. Look for a load switch stuck on, or two field wires touching.
- Monitor says RED FAIL: a channel had no lamp voltage at all. Suspect its load switch. The channel number is on the screen.
- Monitor says DUAL IND: two colours at once on one channel.
- Monitor says CVM: the controller is dead, off or not ready. Check its switch, its breaker, its screen.
- Monitor says 24V: the cabinet supply has failed. Meter its terminals.
- Monitor says PROGRAM CARD: the card is missing or loose.
- Monitor screen blank: it has no power, or it is dead."""],
	["Dark", """- Is anything else on the street dark? If not, the trouble is yours.
- Meter MAIN, then each breaker. AC in and none out means it is open.
- Police panel SIGNALS switch on OFF makes the heads dark with the controller running.
- A breaker that trips again is feeding a short. Lift the field wires channel by channel until it holds. The last one lifted is the bad one. Then open the handholes on that circuit.
- Quicker: with the breaker open, the meter on a field terminal reads ohms to ground. OL is good. Near 0 is the bad wire."""],
	["Timing a street", """A driver who leaves one green should find the next one green. Three numbers in every signal's plan do that.
- Cycle: how long until everything has had its turn. All signals on the street need the same one, or they drift apart.
- Split: each phase's part of the cycle, with its yellow and red. Share it by traffic. Nobody may get less than the least it takes to cross or to clear.
- Offset: when this signal's cycle starts, by the master clock. It moves the greens sideways in the diagram until a slanted band fits through all of them.
A wide band one way often costs the other. In the morning most go into town, in the evening out.
A longer cycle carries more cars but makes everybody wait longer. Use the shortest that is not full.
Count first, try it on paper, load it, then drive it at the hour it is for."""],
	["Storms and outages", """The utility loses a feeder and every signal on it goes dark together. You cannot mend that. You can keep people alive until it comes back.
- Look at the list before you drive. A dark signal with a thousand cars an hour comes before one with fifty.
- Batteries carry a signal for a while, then hold it in flash, then die. Those can wait, but not for ever. The box on the cabinet's side shows how much is left.
- Stop signs: one at each approach. A signal with some approaches signed and some not is worse than none.
- Generator: bring the truck, plug it in at the box on the cabinet's left, then throw the transfer switch to GEN. Never feed a cabinet any other way: power that runs back up the line kills linemen.
- When the power is back the signal starts in flash, then runs. Then take the signs in. A stop sign beside a green light is a trap.
- Transfer switch back to LINE before you unplug.
- One that stays dark when the street has lights has been hit. Meter the line, then MAIN. A surge protector with a red window has burnt through to a short."""],
	["Shifts and upkeep", """The shift runs from 7:00 to 3:30, Monday to Friday. The Office page has the clock, the money and your 28 signals.
- Every signal wants an inspection every three weeks. One that is overdue grows a small fault, then fails, mostly at night.
- An inspection: look at every light, read the monitor, meter the supply, meter each phase's output where it is lit, check the clock, change the filter, lock up. Then say what you found.
- What to look for: an output at 70 or 80 volts, one light dimmer than the rest, a clock minutes out, a detector light that never winks.
- Put the signal in flash from the door before you pull a load switch out of a running cabinet.
- Parts ordered today come tomorrow at seven. A courier comes in an hour and a half, for $60.
- Overtime comes out of the shop's account. Calls left overnight and overdue signals cost the city's good opinion, and that sets the money you get each Friday.
- On call: some nights the phone rings. Night work pays half as much again."""],
	["Fire engines", """Signals with a small dark tube on top of the mast arm have preemption. The tube sees the flashing emitter on an engine a quarter of a mile away.
- The call goes through the blue card at the end of the detector rack. A light for each phase shows when it calls.
- The controller finishes the time to cross, gives the other street its yellow and red, and holds the engine's street green.
- TEST on the card makes the same call. No power light and nothing on TEST: change the card.
- One phase calling with no engine about: that detector is bad. Change it from the bucket.
- A call that goes on for two minutes is dropped: that is MAX PRESENCE in the log."""],
	["Railroad crossings", """A signal within about 200 feet of a crossing is wired to it. A queue at a red must never reach back over the track.
- TRACK CLEAR: about 40 seconds before the train, the street off the track gets a green to empty it. It may cut a walk short. Nothing else may.
- TRAIN: then only the street beside the track runs, with no turns toward the crossing. When the gates rise the street that waited goes first.
- The circuit is closed when there is no train. 24 volts at its terminals means no train. A broken wire or dead relay acts like a train: the crossing street gets no green at all.
- TRACK GRN on the PREEMPT page is the green to clear the queue. The sheet in the door has the right value. DATABASE CHECK finds one that is too short.
- After any work on it run RAIL TEST and watch it through.
- These cabinets have a battery: the signal must work in a power cut, because the trains do.
- The gates, lights and bells are the railroad's. Report them by the number on the blue sign."""],
	["The shop", """A working day starts and ends at the signal shop.
- The computer on your desk has the day's calls, the inspections that are due and the parts on order.
- The parts room has the shop's stock. Fill up the truck before you leave. Morning deliveries go on the shelf here; a courier finds you at the truck.
- The keys to Truck 1 hang on the board by the door to the office.
- The test bench is a whole cabinet with no street behind it. Hold {work} on a socket to put a part you took out on test, and let it run for thirty seconds. The head on the wall shows what phase 2 is doing.
- The console beside it changes the wiring, for the other controller or other detector cards. It also plays the cars, and tests LED modules.
- Not every part that comes back is bad. A good one goes back on the shelf. A bad one goes back to its maker, for a quarter of its price.
- At the end of the shift, bring the truck back and clock out."""],
	["Load switches", """One load switch drives one channel: red, yellow and green for a phase, or a hand and walk.
- The lights on its face show what the controller asks for.
- Meter the output, then the field terminal. About 120 V when on, under 2 V when off.
- Asked for and no output: failed open. Output with nothing asked for: failed short.
- Quick proof: swap it with a neighbour. If the fault moves with it, the switch is bad."""],
	["Field wires", """- Put the signal in flash or open the SIGNAL breaker before you lift or land a wire.
- Lift the whole channel, then reset. If the fault goes, it is in the field: the head, the splice or the cable.
- Two circuits rubbed together in a wet handhole look just like a bad load switch from the monitor."""],
	["Changing timing", """On the shelf controller (blue panel): MAIN, 2 for timing, then a page. Move with the arrows, type digits, ENTER keeps the value.
- 2-1 phase times: MIN GRN, PASSAGE, MAX, YELLOW, RED CLR.
- 2-2 pedestrian times: WALK, PED CLR. 2-3 recalls and options.
- 3 coordination. 5 the clock and day plan. 6 detectors. 9-3 loads the program from the data key.
- YES and NO change with any digit key.
- Times are typed in tenths where the page shows a decimal: 4.1 is typed 41.
Yellow (seconds) = 1 + 1.467 x speed / 20. Use the 85th percentile speed, posted + 7 if there is no study.
All red = (width + 20 ft) / (1.467 x speed) - 1. Never less than 1.
Pedestrian clearance = crossing in feet / 3.5.
The timing sheet in the door pouch has the approved values."""],
	["The rack controller", """Rack cabinets, and some shelf cabinets that have been changed over, hold a 2070: eight lines of text and two keypads.
- MENU goes to the main menu. ESC clears what is half typed, then goes back a level.
- Pages are longer than the screen. An arrow in the right-hand column means there is more: keep moving down, or press NEXT.
- MENU 1-1 phase times, 1-3 pedestrian times, 1-2 recalls and options. 4-1 the clock. 5-1 detectors. 8-3 loads the program from the data key.
- YES and NO set a mark. Digits and ENT enter a number, in tenths where the page shows a decimal.
- A is live status, B phase times, C coordination, D detectors, E the monitor, F the alarms.
- It will not take a shelf controller's place, nor the other way round. Take the right one from the truck."""],
	["Detection", """- Press or drive over it and watch the detector lights and the call on the controller's status page.
- A card with no lights is dead. Change the card.
- A light that never goes out: a stuck card, or a loop that has gone open. If the light stays on with a good card, the loop is at fault.
- Until a broken loop is cut in again: set that detector to FAILED (shelf 6-1, rack 5-1), and give its phase MIN or SOFT recall (shelf 2-3, rack 1-2) so that it is still served.
- A push button that is stuck brings the walk every cycle. One that is dead never does."""],
	["Bicycles", """- The path by the river has signals of its own: a small face beside the stop line, a larger one across the street, and a sign that says who they are for. Their lights show a bicycle.
- They hang on an output channel of their own, one of 13 to 16. The CHANNELS page says which. They are green with phases 2 and 6, and the monitor watches them like any other face.
- A dead module changes like one in a car signal, but from the walk: no bucket. Take a bicycle module, not a ball.
- A rider needs longer than a car to get going and across. BIKE MN on the phase times page is the least green once a rider has been seen. The database check says when it is too short.
- The small bicycle on the road with lines round it marks where to wait to be seen.
- Green boxes ahead of the cars let riders wait in front. Nobody turns right on red there. A box off to the side is for a left turn in two stages: over with one green, on with the next."""],
	["In the bucket", """- Put the truck within 40 feet of the head and set out cones first.
- Aim at a lens and hold F to take a module out. Fit the new one the same way.
- A head knocked round can be aimed again by hand: hold F on its body.
- Red modules are the first to be reported, and the one that matters most."""],
	["Crashes", """You may see one happen. A signal that is dark or flashing has far more of them, and so does one whose yellow is too short.
- Stay out of the road. The police come in a minute or two and the wrecks are towed after that.
- If a pole came down, the call for it is on the tablet at once.
- The officer may switch the signal to flash at the police panel. Sometimes nobody switches it back."""],
	["Pole down", """1. Open the SIGNAL breaker or lift that pole's field wires. The wires on the ground may be live, and two of them may be touching.
2. Cut it clear with the bolt cutters. Hold F on the pole.
3. Bring the truck within reach of the foundation, set out cones and set the new pole.
4. Land the wires, close the breaker, reset the monitor.
5. Watch every head on it through a full cycle."""],
	["Signal heads", """What the plans follow (MUTCD, 11th edition):
- Two faces at least for the main movement on every approach, 8 feet or more apart.
- One over or near the centre of each through lane where the road is fast or wide.
- Lenses 12 inches, within 20 degrees to each side of the line of sight, 40 to 180 feet from the stop line.
- A turn lane with its own phase has its own face, in line with that lane.
- A flashing yellow arrow is always its own face. It never shares one with a green ball."""],
]
