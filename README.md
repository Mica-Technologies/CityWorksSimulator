# Infrastructure Technician Simulator

You are the technician and the engineer for a company that looks after a New England metro's traffic
signals: 255 of them, on a map 10 km across. Calls come in. You drive out, open the cabinet with the
right key, read the monitor, meter the circuits, change the bad part or the bad timing, watch it run,
lock up and file the report.

Built with Godot 4.8. A sibling of Life Safety Simulator.

Makers, models and places in the game are invented. It is a game, not training: never open a real cabinet
or change a real signal on the strength of it.

## Run it

You need Godot 4.8 and Node 24 or later. The map is generated, not stored in git, so build it once:

```
node --max-old-space-size=12000 tools/world/build.mjs
```

Then open `game/` in Godot and press Play. To make a Windows program in `export/windows`:

```
node tools/export.mjs
```

## Keys

| | |
|---|---|
| W A S D, Shift, Ctrl, Space | walk, run, crouch, jump |
| E or click | use what is under the crosshair |
| Hold F | the longer job: pull or fit a part, lift a wire, clear a pole |
| 1, 2, 3 | hands, keys, meter |
| Q | next key |
| Wheel | choose among the parts you carry |
| Right mouse | look closely, or step back from a panel |
| Tab, M | tablet, map |
| L | light |
| C | come down in the bucket |
| Esc | step back, or pause |

Up close to a controller the keyboard works its keys: digits, arrows, Enter, Backspace for CLEAR,
Home for MAIN, End for BACK, Page Down for PAGE.
On the rack unit A to F, Y and N work too.

## How real it is

- The controller is an eight-phase dual-ring unit with barriers, gap-out, max-out, pedestrian timing,
  coordination, time of day plans, preemption, flashing yellow arrows and detector logic.
- The cabinet is a circuit. Every part passes voltage or does not, and the monitor trips on what it
  measures. A fault is something broken in that circuit, never a scripted answer.
- The heads are laid out by the MUTCD, 11th Edition. Every build of the map checks each approach and
  fails on any Standard that is not met.
- Yellow and red times come from the kinematic formula, and pedestrian times from the crossing length.
- There are two controllers, each with its own menus and keys: a shelf unit with a 16-line screen, and a
  2070-style rack unit with 8 lines and a hex keypad.
- Cars can crash in front of you, more often where a signal is dark, flashing or badly timed. A pole that
  is hit really comes down, and the call for it is yours. Settings can make crashes rarer or turn them off.
- Traffic obeys what the signals show, and treats a dark or red-flashing signal as an all-way stop.

Help can be turned down to nothing in the settings.

New to it, or stuck? The front page has ten guided lessons, and on any call H walks you through it:
the next thing to do, why, and a ring round the place. Nobody has to use either.

## Installing and upgrading

The [releases page](https://github.com/Mica-Technologies/InfrastructureTechnicianSimulator/releases) has
installers for Windows (x64 and Arm), Macs with Apple silicon, and Linux (x64 and Arm). To upgrade, run the
newer installer: it replaces the old version and keeps your career and settings.

## Where things are

| | |
|---|---|
| `tools/world` | builds maps: streets, lanes, signals, ground, buildings. See [docs/maps.md](docs/maps.md) |
| `game/scripts/signals` | controller, cabinet, monitor, heads and poles |
| `game/scripts/cabinet` | the cabinet you open, and the controller's front panel |
| `game/scripts/jobs` | the faults, the calls and the marking |
| `game/scripts/player` | walking, tools, parts, the bucket truck |
| `game/scripts/vehicles`, `game/scripts/world` | traffic, and the map as it loads around you |
| `docs` | [design](docs/design.md), [maps](docs/maps.md), [testing](docs/testing.md), [releasing](docs/releasing.md) |

## Licence

Copyright (C) 2026 Mica Technologies. Free software under the GNU General Public License, version 3: see
[LICENSE](LICENSE). Godot Engine is under the MIT licence.
