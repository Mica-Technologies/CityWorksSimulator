# Testing

All of these need the map to be built first. `godot` is the console build of Godot 4.8.

| What | Command |
|---|---|
| Every script compiles | `godot --headless --path game --quit-after 3 res://scenes/check.tscn -- --test` |
| Controller, monitor, coordination, every signal on every map | `godot --headless --path game -s res://scripts/tests/engine_test.gd -- rules` (then `fuzz0`, `fuzz1`, `fuzz2`, `map`) |
| Every kind of fault shows, stays, and is mended by the right repair | `godot --headless --path game --quit-after 3 res://scenes/job_test.tscn -- --test --part=0 --parts=6` (parts 0 to 5) |
| Played through with a real crosshair and real keys | `godot --path game -- --auto=ls` (also `input_`, `rack`, `led`, `pole`, `reach`, `board`, `drive`, `night`, `title`, and the crashes: `crash_a` at a red light, `crash_r` from behind, `crash_p` into a pole, `crash_auto` by chance, `pole_a`, `pole_b` and `pole_c` at 27 signals with `--from=0`, `9` and `18`; `flow_a`, `flow_b` and `flow_c` run fifteen minutes of traffic and fail if it seizes up) |
| The walk-through leads to a finished job | `--auto=walk_0` to `walk_5`: does only what it says, for every fault, in all three cabinets, and wants 95 marks or more. `--only=<fault>` runs one and prints its steps, `--pics` takes a picture of each. `--auto=lesson` starts every lesson, `--auto=heads` points at every arm head knocked out of line |
| Cars move as cars do | `--auto=cars_a` to `cars_d`: nobody spins, slides, jumps or drives through another, with and without a wreck |
| Working life | `--auto=shift`: every inspection by the walk-through, a day with overtime, orders, the phone at night, saving, and six weeks of care against six of neglect |
| Storms | `--auto=storm`: a whole storm by hand, with the generator, the signs, a signal struck by lightning and the clearing up; and a storm nobody works |
| Menus | `--auto=menus`: every page in dark and light and at the largest size. Text stands out from what is behind it, nothing runs off the screen, every page works from the keyboard, and a changed key takes effect |
| Trains | `--auto=rail_0` to `rail_3`: sixteen trains at each crossing at the evening peak. With the right timing no car is struck and nobody passes the lights; the count with a short track green is printed beside it |
| Detectors | `--auto=detect`: finds one signal of every kind, looks at its device and card, and opens its screen with traffic running |
| The water trade | `--auto=water`, `water_b`, `water_c` and `water_d`: which mains lose their water when a valve closes, and every kind of call from taking it to the report by the walk-through alone (`--only=` one kind, `--steps` to print each step, `--pics` for pictures) |
| The paving trade | `--auto=paving`, `paving_b` and `paving_c`: the small jobs, then a whole lane swept, tacked, paved and rolled, and one that is milled first, each by its walk-through alone (`--only=`, `--steps`, `--pics` as above) |
| The life safety trade | `--auto=alarm`, `alarm_b`, `alarm_c`, `alarm_d` and `alarm_e`: every kind of call from taking it to the report by the walk-through alone (`--only=` one kind, `--steps=1` to print each step, `--only=inspect --all=1` for every flaw an inspection can find), a false alarm with its engine, saving, a working day, and every page. `alarm_d` has the emergency lights and exit signs, and measures the way out in the dark; `alarm_e` takes calls in ten other buildings (`--place=` one of them) |
| The power company | `--auto=power`, `power_b`, `power_c` and `power_d`: every kind of job by the walk-through alone, to a hundred marks (`--only=` one kind, `--steps=1` to print each step, `--night=1` after dark). `power_e`: the wrong order, an outage, lights changed for good, and every page. `power_look` takes pictures of the work from outside |
| The radio system | `godot --headless --path game res://scenes/radio_net_test.tscn -- --test`: coverage, calls, failsoft, every fault breaks what it says and is mended by the right work |
| The radio trade | `--auto=radio_a` (the shop), `radio_b`, `radio_c` and `radio_d` (the sites): every kind of call by the walk-through alone, for 95 marks or more (`--only=` one kind, `--site=central` one site, `--steps=1`, `--pics=1`). `--auto=radio_e`: careless work, a working day, saving, and every page |
| The cell trade | `--auto=cell`, `cell_b`, `cell_c` and `cell_d`: every kind of call by the walk-through alone, for 95 marks or more (`--only=` one kind, `--site=water` one site, `--steps=1`, `--pics=1`). `--auto=cell_e`: what phones get over the city, a site and a small cell that take the bars away, careless work, a working day, saving, and every page. `--auto=cell_look`: pictures of the sites |
| Sanitation | `godot --headless --path game res://scenes/trash_test.tscn -- --test`: the packers cycle in their time, interlocks, crushing, every fault, and rounds from the yard. `--auto=trash`, `trash_arm`, `trash_front`, `trash_bulky`, `trash_fire`, `trash_fix` and `trash_day`: every kind of job by the walk-through alone, the four trucks, a working day and saving (`--steps` prints each step, `--seed=` picks another round) |
| The road crew | `godot --headless --path game res://scenes/road_test.tscn -- --test`: holes, lines, slots and templates. `--auto=road`, `road_sign`, `road_paint`, `road_cut`, `road_more` and `road_day`: every kind of job by the walk-through alone, and what goes wrong (`--only=` one kind, `--steps`, `--seed=`) |
| The dispatcher | `godot --headless --path game res://scenes/dispatch_test.tscn -- --test`: every kind of job of every trade comes in as a call, reaches its crew and closes, wrong choices cost marks, other players take jobs, and a second dispatcher has the same board (`--rules` leaves out the part that opens the city). `--auto=dispatch`: police, fire and signal calls at the console. `--auto=dispatch_b`: a call for each trade by the buttons on the screen, and one by the keys |
| The signal shop | `godot --headless --path game res://scenes/shop_test.tscn -- --test`: the test bench finds every kind of bad part, changed LEDs and the shop's stock are kept, the guide says what broken detectors really do, and everything in the shop can be pointed at. `--auto=shop` (also with `--devices`): a day from the desk to a call and back |
| Fire engines | `--auto=fire`: engines at four signals with the card good and dead, and a detector that calls for ever |
| Playing together | `--auto=net_host` and `--auto=net_join`, started at the same time on one computer: the second finds the first, joins it, shares its calls, money, traffic, signals, doors and voices, and leaves |
| Timing studies | `scenes/timing_test.tscn` with `--part=0` to `3`: every street gets a plan, the plan can run, and it beats neglect. `--auto=study` plays one through on the tablet |
| The street is in order | `--auto=parking` (with `--from=0`, `1` and `2`): the truck stands on its wheels at 72 signals. `--auto=walkers`: nobody walks through a pole, and a crosswalk signal shows hand, countdown and walk. `--auto=reach` also throws every switch and checks its lever against the label |
| Bicycles | `--auto=bikes`: many riders for four minutes at each of six signals. No line they follow passes through a pole, nobody rides through a red, is hit by a car or waits for ever. `--auto=bikes_cost` compares a frame with riders and without |
| The map against the MUTCD, without writing it | `node --max-old-space-size=12000 tools/world/build.mjs merrimack 603 --check` |

The play-throughs save pictures to `.tmp/a/`. They never touch a saved career.

`map` includes a yellow-trap test: no signal may show yellow to drivers waiting to turn left on a plain
green while the oncoming traffic stays green.
