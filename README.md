# City Works Simulator

Pick a trade and keep a New England city working. Merrimack is about six miles across, with 255 traffic signals, two metro
lines and 39 buildings you can walk into, and somebody has to look after all of it. There are nineteen trades to choose from.
Each has its own truck, tools and career, and they all share one city: when the power company has a line down, the signals are
dark.

Nothing is a quick-time event. A signal cabinet is a circuit you can put a meter on, a fire spreads through real rooms, and a
patient gets better or worse by what you do. New to a trade, or stuck? Press H on any job and you'll be walked through it:
what to do next, why, and a ring around the spot. Or leave it off and work it out yourself.

The game isn't finished, but there are pre-releases to try: [get it here](#get-it), or
[run it from source](#run-it-from-source).
[Where things stand](docs/roadmap.md) says what works, what doesn't and what comes next.

Everybody and everything in it is invented: the city, the companies, the makes and models. It's a game, not training. Never
open a real cabinet, panel or line on the strength of it. The paramedic's part is made simple for play and isn't medical
advice: in a real emergency, call for help.

## The trades

### Streets and signals

**Traffic signals.** You're the technician and the engineer for all 255 of them. Start at the shop, load the truck and try
suspect parts on the test bench. On a call, open the cabinet with the right key, read the monitor, meter the circuits, change
the bad part or the bad timing, watch it run, lock up and file the report.

**Paving.** Fill potholes, patch trenches and seal cracks for Stonewick Paving, or do a whole lane: mill it, sweep it, tack it,
pave it and roll it while the mat is still hot.

**Road crew.** Close a lane, fill a pothole and press it flat, seal cracks, push the line striper, spray crosswalks through a
template, saw a loop into the road, or put a stop sign back up. The lane opens again when the paint is dry.

**Parking enforcement.** Walk your blocks, read the signs and look up the plates. Mark tires and come back when the time is up. Get
cars away from hydrants, bus stops and driveways, and stay ahead of the street sweeper. A ticket on the wrong car costs you more
than one you missed.

**Work zone crew.** Set out the signs, the taper and the cones, and measure them against the speed limit. Find what the night
crew left wrong, take a zone down in the right order, or shield a moving crew. Or take the STOP/SLOW paddle and send two
directions through one lane. Cars do what your paddle says.

### Utilities

**Power company.** Work out how much is dark and why: a fuse, a transformer, a wire on the road, a cable under it. Open the
line, tag it, test it and ground it before you touch it. All ten thousand street lights are yours too.

**Water.** Everything is under the street. Find the leak by ear, shut the right valves, dig, clamp the pipe, bring the water
back slowly and flush it clear. Test hydrants, and clear sewers.

**Radio technician.** At Kilocycle Radio Works you keep the radios of the police, the fire department and the works crews on
the air. Program portables on the bench, fit the vehicles in the yard, and climb the towers of five sites.

**Cell technician.** Keep the bars on every phone in the city, from eight cell sites and two dozen small cells on street
lights. Lock the sector, put on the harness, climb, and fix what the storm turned. While a site is down, your own phone shows it.

### Public works

**Sanitation.** Four garbage trucks: a rear loader, a small old one for tight streets, one with an arm and one with forks.
Drive a round of real houses, throw bags and sofas into the hopper and work the levers while it crushes them. Then weigh in,
tip the load at the transfer station, and mend the truck when it breaks down.

**Sweeping and storm work.** Sweep a posted street with the brooms, the head, the fan and the water on, go round the cars that never moved,
and tip the hopper out in the yard. In the fall, do it with leaves up to
the curb. When the water runs out, have a water crew open a hydrant for you, or go back to the yard. In a storm, rake out the
drains, close a street that is under water, and clean up the mud it leaves. Nobody sweeps in the rain, so that's also the day to
wash out the hopper and put new brooms on.

**Snow and ice.** Load salt at the yard, then plow a street from the middle out. Lay brine before a storm, take the ice off a
hill, dig out a hydrant, or work a whole storm from a route sheet. Cars slide until you've been there.

**Recovery operator.** Warn traffic, write down the damage, then winch the wreck up the bed and strap it down. Jump batteries,
change tires, open locked cars, pull one out of the mud, and decide at the impound window who gets a car back.

### Emergency services

**Life safety.** Look after the fire alarms, sprinklers, emergency lights and exit signs of 39 buildings, from a corner store
to a hospital. Read the panel, find the pulled handle, the dead horn or the loose wire, fix it, and prove it with a real alarm.

**Firefighter.** Drive and run Engine 4. Read the run sheet, gear up, find a hydrant that works, set the pump, pull a line and
put the fire out before your air runs low. Most calls aren't fires, and you have to get to the bottom of those too.

**Paramedic.** Look before you walk in, find out what happened, measure it, treat it by the standing orders, and decide who
goes to the hospital and who can stay home.

**Police traffic detail.** When a signal goes dark, stand in the middle and run it with your hands and a whistle. Cover crash
scenes, measure the skids, clock cars for the traffic engineer, share one lane past road work, and see the kids across. No
chases, no arrests, no force.

**Dispatcher.** Sit at the console and take the city's calls. Find out what happened and how bad it is, then send the right
crew. You choose, and the desk does the talking.

### Transit

**City bus driver.** Check your bus over and take it out on one of five routes. Roll in close to the curb, put the ramp down for
a wheelchair, and leave each timepoint on time and never early. Some days a street is closed and you follow the detour.

**Metro train operator.** Two lines run under the city, about six miles each, with 23 stations. Watch the signals, stop at
the mark, open the right doors and leave on time. In any other trade you can walk down the stairs and ride.

## Also in the city

- **Food, drink and rest.** Pack a lunch, fill your thermos, or stop at a corner store or a fuel station. Running low slows you
  down and never stops you.
- **Fuel.** Filling up is free at your own yard. At one of seven stations the company card pays. Run dry and you coast to the
  curb and have some brought out.
- **A work bicycle** at every crew's shop, for the calls that fit in its bag.
- **Storms, crashes and dark signals**, which happen while you work. You can make crashes rarer or turn them off.

Food and fuel can each be off, relaxed or realistic, under Settings, Game.

Some trades have flashing lights and loud horns. Settings, Comfort, Less flashing holds the lights still.

## What it needs

Nobody has run it on a modest computer yet, so this is part measurement and part estimate.

| | |
|---|---|
| Measured, on an Apple M5 Pro | the game holds up to 3.6 GB of memory on Low, 3.7 GB on Medium and 4.4 GB on High after a long tour of the city. That includes graphics memory: up to 0.9, 1.2 and 1.7 GB |
| Estimate for 1080p on Low | a graphics chip of about 2020 (Iris Xe, Vega 8, M1) and four cores |
| Estimate for 1440p on High | an RTX 2060, RX 5600 XT or M1 Pro, and six cores |
| Memory in the computer | 16 GB to be safe. On Low, 8 GB may be enough with nothing else large open, but nobody has tried it |

[docs/performance.md](docs/performance.md) has all the numbers and how to take your own.

## Get it

Go to the [releases page](https://github.com/Mica-Technologies/CityWorksSimulator/releases), open the newest one
and take the file for your computer from its Assets. For now they're all pre-releases, on the way to version 0.1.0:

| Your computer | File |
|---|---|
| Windows | `-windows-x64-setup.exe`, or `-windows-arm64-setup.exe` on an Arm processor |
| Mac, macOS 11 or later | `-macos-universal.dmg` |
| Debian, Ubuntu, Linux Mint | `-linux-x64.deb` |
| Fedora, openSUSE | `-linux-x64.rpm` |
| Steam Deck, or any other Linux | `-linux-x64.AppImage` |

The builds aren't signed with a paid certificate, so Windows and macOS stop you at the first start. On Windows choose **More
info**, then **Run anyway**. On a Mac try to open it once, then go to **System Settings, Privacy & Security** and choose
**Open Anyway**. An `.AppImage` has to be allowed to run first (`chmod +x`).
[Releasing](docs/releasing.md#what-is-not-signed) has more about it.

To upgrade, run the newer installer over the old version. Your career and settings are kept.

Intel Macs are untested: the Mac file is made for them too, but nobody has played it on one.

## Run it from source

You need [Godot 4.8](https://godotengine.org/download) and [Node](https://nodejs.org) 24 or later. The steps are the same on
Windows, macOS and Linux.

1. Get the code:

   ```
   git clone https://github.com/Mica-Technologies/CityWorksSimulator.git
   cd CityWorksSimulator
   ```

2. Build the map. It's generated, not stored in git, so you do this once, and again when the map's code changes. It may use
   about 1.5 GB of memory:

   ```
   node tools/world/build.mjs
   ```

3. Open the `game` folder in Godot and press Play. Or start it without the editor:

   ```
   godot --path game
   ```

If `godot` isn't on your path, use the program's full path. On Windows that's the `.exe` you unpacked (the `_console` one shows
messages), on macOS `/Applications/Godot.app/Contents/MacOS/Godot`, and on Linux the file you downloaded. The tools below find
it by the path too, or by an environment variable called `GODOT`.

To run the tests that need no screen:

```
node tools/test.mjs
```

[docs/testing.md](docs/testing.md) lists every test, and the ones that play the game in a window. To make a program you can
start without Godot, see [docs/releasing.md](docs/releasing.md).

## Keys

You begin with these. Settings, Controls has all of them, with those of each truck, and changes any of them.

| | |
|---|---|
| W A S D, Shift, Ctrl, Space | walk, run, crouch, jump |
| E or click | use what's under the crosshair, get in and out |
| Hold F | the longer job: pull or fit a part, lift a wire, clear a pole |
| 1, 2, 3, 4 | hands and tools: keys, meter and light meter for most trades |
| Q | next key, or put down what you hold |
| Wheel | choose among the parts you carry |
| Right mouse | look closely, or step back from a panel |
| Tab, P, M | tablet, phone, map |
| 0 | show or hide the small map |
| H, G | walk me through it, next step |
| L | flashlight |
| C | come down in the bucket, climb out |
| X | eat or drink what helps the most |
| Enter, V, B | with others: write, talk to people near you, talk on the radio |
| Esc | step back, or pause |

On the bicycle the walking keys pedal, brake and steer, Shift pedals hard, Space brakes hard, F rings the bell and E gets off.

A game controller works too, in the menus as well. The left stick walks and steers, the right one looks. A uses things, X does
the longer job, B puts down or goes back, Y jumps or brakes hard, and the shoulder buttons change tools. The triggers are the
mouse buttons on foot and the pedals at the wheel. View opens the tablet and Menu pauses. D-pad down opens a list of everything
else you can do in your trade. Settings, Controls changes what the buttons do and what they're called. In a field for
words, A brings up keys on the screen.

The middle mouse button and the two side ones can be set to any of the keys, on the same page.

Up close to a signal controller, the keyboard works its keys: digits, arrows, Enter, Backspace for CLEAR, Home for MAIN, End
for BACK and Page Down for PAGE. On the rack unit A to F, Y and N work too.

## Free roam

No job today? Choose **Free roam** in the main menu and wander around the city on foot, by bike or in a pickup. The map takes you
anywhere, and you pick the time of day and the weather. There are no calls, nothing is saved, and your careers stay as they are.

## Play together

Up to eight people on one home network can share a city, in one trade or each in their own: choose **Play together** in the
main menu. The host's computer keeps the company, and nothing ever leaves the local network.

If others can't find the host, let the game through the host's firewall on private networks (UDP ports 24850 and 24851).

## How real it is

- The controller is an eight-phase dual-ring unit with barriers, gap-out, max-out, pedestrian timing, coordination, time of
  day plans, preemption, flashing yellow arrows and detector logic. There are two models, each with its own menus.
- The cabinet is a circuit. Every part passes voltage or doesn't, and the monitor trips on what it measures. A fault is
  something broken in that circuit, never a scripted answer.
- Signals, signs and pavement markings are laid out by the MUTCD, 11th Edition. Every build of the map checks each approach,
  street and grade crossing, and fails on any Standard that isn't met.
- Yellow and red times come from the kinematic formula, and pedestrian times from the crossing length.
- Signals find cars with loops, magnetic sensors, cameras, radar and older microwave units, and each fails in its own way.
- Traffic obeys what the signals show, and treats a dark or red-flashing signal as an all-way stop.

[docs/design.md](docs/design.md) has the thinking behind each part.

## Not done yet

- There are only pre-releases to download, and they have rough edges.
- Nobody has tried it on an Intel Mac.
- Some of the newest work has only been tested without a window, and playing together hasn't been tried on two real computers.
- A call you leave half done starts over when you help out in a trade that somebody else in your game was in first. Otherwise
  you pick up where you left off, and your career is always kept.
- Cars still drive through some things, and a bus or a truck that turns can brush past another car.
- Once in a while the game crashes while the city is loading. If it does, start it again.
- Nobody has tried it on a computer with 8 GB of memory or integrated graphics.

[docs/roadmap.md](docs/roadmap.md) has the whole list.

## Where things are

| | |
|---|---|
| `tools/world` | builds maps: streets, lanes, signals, ground, buildings. See [docs/maps.md](docs/maps.md) |
| `game/scripts/signals`, `cabinet`, `jobs` | the signal trade: controller, cabinet, monitor and detectors; the cabinet you open; the faults, calls and marking |
| `game/scripts/trades` | what all the other trades share |
| `game/scripts/paving`, `road`, `zone` | paving, the road crew and the work zone crew |
| `game/scripts/parking` | parking enforcement: the rules at the curb, the parked cars, the job |
| `game/scripts/power`, `water`, `radio_net`, `cell` | the utilities |
| `game/scripts/dpw`, `winter`, `sweep`, `tow` | sanitation, snow and ice, street sweeping, and recovery |
| `game/scripts/fire`, `life` | life safety, and the buildings with their fire alarm systems |
| `game/scripts/engine`, `medic`, `police`, `dispatch` | the firefighter, paramedic, police detail and dispatcher |
| `game/scripts/transit`, `metro` | the bus and the metro |
| `game/scripts/bases`, `needs`, `fuel`, `devices` | the shops and stations, food and rest, fuel, and the phone, tablet and computer |
| `game/scripts/radio` | the spoken dispatcher |
| `game/scripts/net` | playing together |
| `game/scripts/player`, `vehicles`, `world` | walking, tools and the bucket truck; traffic; the map as it loads around you |
| `docs` | [design](docs/design.md), [maps](docs/maps.md), [testing](docs/testing.md), [sound](docs/sound.md), [performance](docs/performance.md), [releasing](docs/releasing.md), [Discord status](docs/discord.md), [where things stand](docs/roadmap.md) |

[CHANGELOG.md](CHANGELOG.md) says what's new.

## Credits

Made by [mica-alex](https://github.com/mica-alex), with device models by
[AngelWingsPanda](https://github.com/AngelWingsPanda) in the life safety trade. The typefaces are Barlow
Semi Condensed, Atkinson Hyperlegible Next, B612 Mono and, on the road signs, MicaOpenHighway, each under the SIL
Open Font License: the texts are in `game/fonts`. The road signs are made from the drawings in Standard Highway Signs,
2024, by the Federal Highway Administration, which are in the public domain.

The voices on the radio are made by [Kitten TTS 2 Nano](https://github.com/KittenML/KittenTTS) with the dictionaries of
[misaki](https://github.com/hexgrad/misaki) (both Apache License 2.0) and the CMU Pronouncing Dictionary, on
[ONNX Runtime](https://github.com/microsoft/onnxruntime) (MIT): the texts are in `game/speech/licenses`.

Some sounds are recordings in the public domain (CC0). [game/data/recordings.json](game/data/recordings.json) and the
Credits page in the game name everybody who made them.

## Licence

Copyright (C) 2026 Mica Technologies. Free software under the GNU General Public License, version 3: see
[LICENSE](LICENSE). Godot Engine is under the MIT licence.
