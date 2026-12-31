# Testing

Build the map first: every test needs it. `godot` below is Godot 4.8; on Windows use its console program, so that you see
what it prints.

```
node tools/test.mjs
```

This loads every script and then runs almost everything that needs no screen, several at a time. It takes the path to
Godot and how many to run at once, in that order. Otherwise it looks for `GODOT` in the environment, then for `godot`
on the path. What each test printed is in `export/test-logs`. Nothing is tried twice.

| | |
|---|---|
| `--list` | names every part, and runs nothing |
| `--only=fuel,metro` | only the parts whose names begin so |
| `--part=tow,world` | these parts and no others that begin so |
| `--shard=2/6` | one share of six |
| `--dice=new` | other dice than usual, see below |
| `--dice=1234` | these dice |
| `--repeat=4` | each part four times, every other time on a slow computer, and says which of them went alike |
| `--map=mesaquieta` | on that map: two jobs of every trade it has, the lessons, free roam, the small map, places for jobs and what a frame costs. Without it, the first map |

The same command runs on GitHub for every pull request, in shares on several computers: see [releasing](releasing.md).
What there is of some kinds is read from the scripts themselves, so a new one is run without a change to the tool: the
trades of `share_city_test`, the kinds of tow and medical call, and the trades of `--auto=resume`.

### Fixed dice

Traffic, places and calls are left to chance. So that the same code always gets the same answer, the tool starts each part
with a number of its own, `--dice=<n>`, worked out from the part's name. With it everything in the game that rolls begins where
that number says, and work that depends on how fast the computer is goes at an even pace. Without it, as in play, each start is
another one. A part that fails says how to have the same again:

```
The same again: node tools/test.mjs --part=tow --dice=48211
```

`node tools/test.mjs --dice=new` rolls new numbers, which is how to look for what the usual ones never come across. A failure
there is as real as any other: mend what is wrong, in the game or in the test, and never look for a number that passes.

- A change to the game can move everything that is rolled after it, so a part may come upon something old after a change that has
  nothing to do with it. That is a find.
- The same number gives the same day on computers of one kind, fast or slow. macOS, Linux and Windows round some numbers
  differently, so a day found on one may not come out on another.
- The parts that talk over the network, measure sound or try many frame rates (`LIVE` in `tools/test.mjs`) run by the real
  clock. They get dice, but do not go alike to the last car.
- `--repeat=4 --part=world` says whether a part goes alike: `SAME`; `WORDS` when it said the same but its dice ended elsewhere,
  which will show one day; `OTHER` when it said something else; `DIFFERS` when it passed once and failed once.
  `--compare=<folder>,<folder>` lays two whole runs side by side, by the `results-*.json` in each. There a part went
  alike when its frames and all its dice ended the same; what it says may differ by the times in it.
- Every night `test-nightly.yml` rolls new dice on `next`. A failure there holds nothing up; its table has the command for the same day.
- To find where two runs part, start both by hand with `--dice=<n> --dice-trace=1`. That prints how each generator stands in
  every frame; the first line that differs names the one to look at.
- For a scene or an `--auto=` run by hand, put `--dice=<n>` after the `--`, and `--fixed-fps 60` before it.

For one test, use its line from the tables below. There are two kinds:

- **Without a window** (`--headless`, a scene from `game/scenes`): quick, and safe to run several at once.
- **Played through** (`godot --path game -- --auto=<run>`): the real game with a real crosshair and real keys. These need a
  screen and a graphics card, so run them one at a time and leave the mouse alone. They save pictures to `.tmp/a/`. A few
  also run with `--headless`, without pictures; the tables say which.

No test touches a saved career. Most played runs take `--only=<kind>` for one kind of job and `--steps=1` to print each step. A kind of call with several forms takes the form after a colon: `--only=pothole:old` (`Forms`, in the design notes).

## The basics

| What | Command |
|---|---|
| Every script compiles | `godot --headless --path game --quit-after 3 res://scenes/check.tscn -- --test` |
| Controller, monitor, coordination, trains and engines, every signal on every map | `godot --headless --path game res://scenes/engine_test.tscn -- --test rules` (then `fuzz0`, `fuzz1`, `fuzz2`, `map`) |
| Saving | `godot --headless --path game res://scenes/save_test.tscn -- --test`: every trade's career goes to a file and comes back, a damaged file gives way to the one before, an older save opens, a newer one is left alone, when the game saves by itself, and that a test writes nothing where careers are. It prints what a save takes of a frame (`--only=files` without the city, `--only=water,snow` some trades, `--only=when` the moments it saves, `--steps`). About two minutes in all. `--auto=saving`: a call left half done, a file cut short, and a save from a newer game, as the player sees them. `--headless --fixed-fps 30 -- --auto=resume --trade=water --only=leak`: a job is left halfway, saved, opened again and finished, and has to earn the same marks as one that was never left (`--at=middle`, `all`, a number or a step's name, `--once` skips the unbroken run, `--over` for trades that start the call over, `--steps`). With `--again` two jobs are done in one day instead, the second taken where the first one ended, and `--at=4` leaves the first on the way, and `--night` puts a night between them |
| Discord status | `godot --headless --path game res://scenes/discord_test.tscn -- --test`: every trade has its words and picture, no name gets out, how often it changes, that it is off when it should be, and each message byte for byte against a stand-in for Discord (`tools/discord/fake.mjs`), which also closes, comes back and refuses. With `--real` it shows a line in the Discord that is running, for fifteen seconds |
| Menus | `--auto=menus`: every page in dark and light and at the largest size. Text stands out from what is behind it, nothing runs off the screen, every page works from the keyboard, and a changed key takes effect. It also runs with `--headless`. The front page is also tried in a small window, with nineteen trades and with a gamepad |
| Music in the menus | `godot --headless --path game -- --auto=hour --only=music,music_gone`: each scene behind the front page has its hour, its place and its music, picking another changes over, the music stops when it is turned all the way down, and all of it is gone once a game begins. With `--tally=1 --quality=0` it counts the triangles of the three as well; with a window it takes a picture of each. `node tools/music/build.mjs --check` says how loud each recording is and whether its end joins its start; without `--check` it makes them again (it needs ffmpeg with libvorbis) |
| Set down before a car | `godot --headless --path game res://scenes/set_down_test.tscn -- --test`: a truck that is put down a few metres before a moving car, along a street and across a junction, is never run into; cars that can stop or are in another lane stay; nobody vanishes in view of another player if it can stop; cars another computer drives are let be |
| Scrolling | `godot --headless --path game -- --auto=scroll`: every page and list that has more than it shows turns under two fingers on a trackpad, the wheel of a mouse and the stick of a controller, over its buttons, words, fields and sliders, in the view and on the phone, the tablet and the computer, and nothing on it or behind it changes. A new page has to be named in `scroll_play.gd`, or this fails. `--trade=` for some trades |
| The first hour | `godot --headless --path game -- --auto=hour`: the first steps a new player is told, every page at every window and text size, leaving when a save fails or others would be cut off, the map by keyboard, a controller from the front page to the wheel (and that every key of every trade can be reached with one), writing with the keys on the screen, the tablet and the phone in the hand, the buttons of the mouse, that nothing on the map is told by color alone, that no line names a key that can be changed, and that nothing over the view lies over anything else, on foot and driving, in every trade. `--only=settings,career,pages,leaving,pad,letters,glass,mouse,map,cues,captions,first,words,cost,hud` picks parts, `--trade=` some trades for `hud` |
| Free roam | `godot --headless --path game -- --auto=free-roam`: from the front page into the city and back, on foot, by bicycle and in the pickup, to a street, a signal and a building picked on the map, with the time and the weather changed; and that no call, radio talk, first steps or save came of it |
| The small map | `godot --headless --path game -- --auto=minimap`: forty ways across the city against the streets themselves, the way shown when a call is taken in several trades, the same next turn as the bus is told, that it is gone on arrival, in a close look and behind an open page, its key and its settings, and what it costs (`MINIMAP` lines) |
| Phone, tablet and desk computer | `--auto=devices`: the tablet by the truck, the phone away from it and the computer at the shop, worked with a pointer and the keys. The other tests get the same pages over the whole view unless started with `--devices` |
| Food, drink and rest | `godot --headless --path game res://scenes/needs_test.tscn -- --test`: what work, heat and night take, what it does, food, money and breaks, that it is off when it should be, and that no two keys of the settings get in each other's way. `--auto=needs`: lunch packed at the shop, thirst, a drink at the truck, a corner store, a break and a table at the restaurant (`--trade=` another trade, `--steps`) |
| Skipping the drive | `godot --headless --path game res://scenes/skips_test.tscn -- --test`: what it costs by distance and by how many there were that day, that every page's button charges what it says in every trade, what is free, the morning, saving, an older save, a company of several, and that the price fits on the buttons in the smallest window with the largest words (`--only=signal`, `water` and so on) |
| Fuel | `godot --headless --path game res://scenes/fuel_test.tscn -- --test`: what driving, idling and machinery burn, the wrong fuel, running dry, help, prices, and that it is off when it should be. With `--city` (needs a built map): a skipped drive to a station, a real pump, running dry on the road and the pump in the yard, for `--trade=` any trade. `--auto=fuel`: the gauge, the station by day and night, the nozzle, the receipt, the phone and the map (`--trade=`, `--steps`). Every vehicle's filler is on its body. `--guests` (`--place=fuel_3`, `--minutes=6`) runs the cars that visit the stations, and `--pair` a second player at one. `--arrive --trade=medic` (or `fire,engine,police,tow`) sends each of them to every station, and with `--all` to every other building. |
| The work bicycle | `godot --headless --path game res://scenes/bike_test.tscn -- --test`: speed, turns, curbs, stairs and walls, the bag, the detectors, and that cars keep off; with `--racks`, that every shop has room for a rack. `--auto=ride`: a call done by bicycle, from the rack and back |

## Streets and signals

| What | Command |
|---|---|
| Every kind of fault shows, stays, and is mended by the right repair; two at one signal; what a save keeps | `godot --headless --path game --quit-after 3 res://scenes/job_test.tscn -- --test --part=0 --parts=6` (parts 0 to 5) |
| Played through with a real crosshair and real keys | `godot --path game -- --auto=ls` (also `input_`, `rack`, `led`, `pole`, `reach`, `board`, `drive`, `night`, `title`, and the crashes: `crash_a` at a red light (`crash_a2` and `crash_a3` are the same run, to have several going), `crash_r` from behind, `crash_p` into a pole, `crash_auto` by chance, `pole_a`, `pole_b` and `pole_c` at 27 signals with `--from=0`, `9` and `18`; `flow_a`, `flow_b` and `flow_c` run fifteen minutes of traffic and fail if it seizes up) |
| The walk-through leads to a finished job | `--auto=walk_0` to `walk_5`: does only what it says, for every fault, in all three cabinets, and wants 95 marks or more. `--only=<fault>` runs one and prints its steps, `--pics` takes a picture of each. With `--headless` after `godot` they need no window, and one fault takes a quarter of a minute. `--auto=walk_bike` changes a dark light in a bicycle signal from the sidewalk. `--auto=lesson` starts every lesson, `--auto=heads` points at every arm head knocked out of line. `tools/test.mjs` runs all six without a window, as `walk-signal-0` to `walk-signal-5`, with the bicycle signal (`walk-signal-bike`) and every point the meter can be held to (`signal-points`) |
| The signal shop | `godot --headless --path game res://scenes/shop_test.tscn -- --test`: the test bench finds every kind of bad part, changed LEDs and the shop's stock are kept, the guide says what broken detectors really do, and everything in the shop can be pointed at. `--auto=shop` (also with `--devices`): a day from the desk to a call and back |
| Working life | `--auto=shift`: every inspection by the walk-through, a day with overtime, orders, the phone at night, saving, and six weeks of care against six of neglect |
| Flashers over STOP signs | `godot --headless --path game res://scenes/flasher_test.tscn -- --test`: by a real clock, each lamp goes on and off as often as the map says, also at a faster game speed, near by and far away, with bulbs and with LEDs; dark without power; what can be wrong with one, and that nothing else is let in from another computer; and every flasher of the built maps shows red to those who stop and yellow only to those who do not. To see them flash: `--auto=shots` with `strip`. What they cost to draw: `--auto=perf --only=flashers`. `--auto=walk_flasher` (`walk-signal-flasher`) plays every call to one by its walk-through, and the lesson |
| Lights on STOP signs | `godot --headless --path game res://scenes/stop_lights_test.tscn -- --test`: 50 to 60 flashes a minute by a real clock, also at a faster game speed and in a power outage; LEDs that stay in the border; and those of the built maps stand at STOP signs with no flasher overhead. Every fault of one: what drivers see then, what is let in from another computer, and what can be touched. To see them flash: `--auto=shots` with `stoplight` and `strip`, and what is wrong with one in `state`. `--auto=walk_stop` (`walk-signal-stop`) plays every call to one by its walk-through |
| Storms | `--auto=storm`: a whole storm by hand, with the generator, the signs, a signal struck by lightning and the clearing up; and a storm nobody works |
| Detectors | `--auto=detect`: finds one signal of every kind, looks at its device and card, and opens its screen with traffic running |
| Timing studies | `scenes/timing_test.tscn` with `--part=0` to `3`: every street gets a plan, the plan can run, and it beats neglect; giving a study up puts the street back; clocks stay together. `--auto=study` plays one through on the tablet |
| Trains | `--auto=rail_0` to `rail_3`: sixteen trains at each crossing at the evening peak. With the right timing no car is struck and nobody passes the lights; the count with a short track green is printed beside it |
| Fire engines | `--auto=fire`: engines at four signals with the card good and dead, and a detector that calls for ever |
| The paving trade | `godot --headless --path game res://scenes/paving_mat_test.tscn -- --test`: the mat cools by the clock at every frame rate, presses while hot, and shows what was done to it, its cooling too. `--auto=paving`, `paving_forms`, `paving_b` and `paving_c`: the small jobs, their other forms, then a whole lane swept, tacked, paved and rolled, and one that is milled first, each by its walk-through alone (`--only=`, `--steps`, `--pics` as above) |
| The road crew | `godot --headless --path game res://scenes/road_test.tscn -- --test`: holes, lines, slots and templates. `--auto=road`, `road_sign`, `road_paint`, `road_cut`, `road_more`, `road_forms`, `road_debris` and `road_day`: every kind of job by the walk-through alone, and what goes wrong (`--only=` one kind, `--steps`, `--seed=`) |
| Cars and each other | `godot --headless --path game res://scenes/pass_test.tscn -- --test`: no two cars in one place, over minutes downtown on several seeds, and both ways past a wreck, a parked truck and a tow scene, and nobody goes round a bus at a corner while somebody comes the other way (`--only=downtown`, `blocked` or `corner`); `--say` tells each case |
| The bucket truck's cones | `godot --headless --path game res://scenes/bucket_test.tscn -- --test`: the truck left at every signal of the map, on the near and the far side, in each lane, over a crosswalk and in the middle, and out in the block. No cone stands in an open lane, there is a way past in each direction, a crosswalk it stands in is closed, nobody drives through a cone and nobody waits for ever. The bucket goes up to signal heads over the road, and either nobody drives under it or the player is told that cars still do; it counts how often (`--part=lay`, `reach` or `drive`, `--half=0` or `1` of the traffic, `--at=` a corner, `--case=` a place, `--say`, `--map=mesaquieta`; `--old` scores the fixed row there was before). `--auto=cones` sets five of them up in the city and takes pictures from above and from a driver's seat |
| The work zone crew | `godot --headless --path game res://scenes/zone_test.tscn -- --test`: every closure on every kind of street by the manual's spacing, each thing that can be wrong with one, and the paddles over a street with cars: nobody meets anybody, nobody waits too long, an ambulance gets by. In the city, with no screen: `street_test.tscn -- --test --trade=zone --only=flag` (or any other kinds, with commas). `--auto=zone` (setting out, inspecting, taking down, the moving crew) and `zone_b` (flagging), by the walk-through alone (`--only=` one kind, `--steps`, `--seed=`) |
| The street trades in the city | `godot --headless --path game res://scenes/street_test.tscn -- --test --trade=paving` (then `road`, `sanitation`, `police`, `zone`): the signs and cones of every job, skipping a drive from a rolling truck or the seat of a machine, levers, and what a job leaves behind |

## Utilities

| What | Command |
|---|---|
| Power, water, radio and phone trades | `godot --headless --path game res://scenes/utility_test.tscn -- --test`: every kind of job finds a place without a hitch, water jobs can be finished and need their last reading, a hydrant that is shut stops running, 811 marks the spot the player gives, every power job is done act by act in a safe order, props stay hidden, nobody is moved on a hill, waiting moves the sites on, careers are kept, and for every kind of power job the bucket reaches the work from where the truck is sent. It opens the city, about a minute and a half. After a change to the map, also with `--places=0 --parts=12` up to `--places=11 --parts=12`: every street light and pole that a job may pick has a place for the bucket truck. `--places --sample=40` looks at one part of the city in forty, and is in the suite |
| Where a truck is left for the work | `godot --headless --path game res://scenes/reach_test.tscn -- --test --trade=engine` (or `signal`, `water`, `cell`, `radio`): the hose gets from the engine to every fire of every building, the bucket to the signal heads (one signal in seven; all of them with `--all`), and the trucks of the other trades stand near their work. Half a minute to three minutes each |
| The power company | `--auto=power`, `power_b`, `power_c` and `power_d`: every kind of job by the walk-through alone, to a hundred marks (`--only=` one kind, `--steps=1` to print each step, `--night=1` after dark). `power_e`: the wrong order, an outage, lights changed for good, and every page. `power_look` takes pictures of the work from outside |
| The water trade | `--auto=water`, `water_b`, `water_c` and `water_d`: which mains lose their water when a valve closes, and every kind of call from taking it to the report by the walk-through alone (`--only=` one kind, `--steps` to print each step, `--pics` for pictures) |
| The radio system | `godot --headless --path game res://scenes/radio_net_test.tscn -- --test`: coverage, calls, failsoft, every fault breaks what it says and is mended by the right work |
| The radio trade | `--auto=radio_a` (the shop), `radio_b`, `radio_c` and `radio_d` (the sites): every kind of call by the walk-through alone, for 95 marks or more (`--only=` one kind, `--site=central` one site, `--steps=1`, `--pics=1`). `--auto=radio_e`: careless work, a working day, saving, and every page. `--auto=radio_look`: pictures of the shop, the yard and the five sites |
| The cell trade | `--auto=cell`, `cell_b`, `cell_c` and `cell_d`: every kind of call by the walk-through alone, for 95 marks or more (`--only=` one kind, `--site=water` one site, `--steps=1`, `--pics=1`). `--auto=cell_e`: what phones get over the city, a site and a small cell that take the bars away, careless work, a working day, saving, and every page. `--auto=cell_look`: pictures of the sites |

## Public works

| What | Command |
|---|---|
| Sanitation | `godot --headless --path game res://scenes/trash_test.tscn -- --test`: the packers cycle in their time, interlocks, crushing, how each thing comes apart (never more pieces than the graphics preset allows, and the packer's numbers stay the same), that nothing lies inside another in a hopper a quarter, half or nearly full, that whatever slides out of a cart or a dumpster stays inside it, over the hopper and in the hopper on every step until it is packed (`--only=tips` does just that, two dozen loads a truck, others with `--seed=`), that a full hopper takes no more until the packer has run and says so, that a dumpster of furniture goes in by parts and the side loader sweeps by itself (`--only=full`), what a pack step costs, every fault, rounds from the yard with nothing in the way of a cart, the arm, the forks or a drive (`--only=rounds`, `--many=` of every kind), and trash that lies still at a stop nobody is near. `--auto=trash`, `trash_arm`, `trash_front`, `trash_bulky`, `trash_fire`, `trash_fix` and `trash_day`: every kind of job by the walk-through alone, the four trucks, a working day and saving (`--steps` prints each step, `--seed=` picks another round). `--auto=trash_crush`: a household load, a sofa, a dresser and other big things packed at the yard and a load on the side loader, with pictures from each watching spot and the cab (`--only=couch` does one load, `--only=pile` fills the hoppers, sweeps them in, tips a cart and a dumpster, and prints the draw calls from each spot), and a load tipped at the station (`--only=tip`) |
| Sanitation rounds that go wrong | `godot --headless --path game res://scenes/round_test.tscn -- --test`: another truck in the middle of a round, a stop that was left out and worked after all, a body that is full too soon, a load tipped in the wrong place or without weighing in, the bill for a fire, and a fire while a cart hangs on the tipper with the red button in. Each time the job can still be finished. |
| Sweeping and storm work | `godot --headless --path game res://scenes/sweep_test.tscn -- --test`: how the dirt lies, what the brooms, the head, the fan, the water and the speed each do, the line round a parked car, route sheets, and whole streets swept side by side. `--auto=sweep` (a posted street), `sweep_b` (leaves, with a trip to the yard between) and `sweep_day` (what goes wrong, saving, cost, and that the dirt lies at the curbs of the built map), `sweep_storm` (blocked drains, a flooded street) and `sweep_small` (sand on a curve, an oil spill; `--only=` one of them) and `sweep_tight` (the small sweeper: a bike lane, a plaza, and an alley where the map has them) play it by the walk-through alone, driven with the player's keys (`--steps`, `--seed=`, `--street=` for storm work on a street of that name, `--trace` for the driving). `sweep_yard` (the sweeper itself, the drains before a storm, sand after the thaw), `sweep_water` (the tank runs out and a hydrant is opened, and what goes wrong with that), `sweep_rain` (what is on the list in rain, snow and drizzle, a route that is called off, and what parking enforcement asks) and `sweep_curbs` (the curb is where the game thinks it is, up to the signals). `sweep_places` (`--many=`) sets up each storm job in several places and checks what stands there against the ground. These also run with `--headless`, without the pictures |
| Hydrants | `godot --headless --path game -- --auto=hydrants`: the color of each is the class a flow test finds, none is drawn twice, and what is on them while the water department works. In a window, `--pics=1` takes pictures of that work. |
| Shipping containers | `godot --headless --path game res://scenes/containers_test.tscn -- --test` (`--map=mesaquieta`): their numbers have the right check digit and nobody's code, the map and the game read them alike, every shape faces outward, and those beside you are drawn in full and given back. |
| Snow and ice | `godot --headless --path game res://scenes/plow_test.tscn -- --test`: snow gathers and is packed, blades, salt by the cold, ice, what drivers feel, route sheets, and the truck over a street. `--auto=plow`, `plow_b` (`--only=brine`, `hill` or `hydrant`), `plow_forms`, `plow_digs`, `plow_storm` and `plow_day`: every kind of job by the walk-through alone, driven with the player's keys, and what goes wrong (`--steps`, `--seed=`, `--trace` for the driving). These also run with `--headless`, without the pictures |
| The recovery operator | `godot --headless --path game res://scenes/tow_test.tscn -- --test`: the winch, locked wheels and skates, straps, the wheel-lift, a car on its side, one in the mud, and who may have a car back. `--city=all` sets up every kind of call in the city and sends the truck that comes by itself; `--city=<kind> --work` does one job to the report by the steps of the walk-through (`--steps` prints them). `--city=<kind or all> --layout --seeds=` checks many scenes: there is room to stand and point at everything a job asks for, and the cones close the right lanes; `--soak=<seconds>` also lets traffic by, and `--wide=yes`, `inner` or `ramp` puts the scenes on streets with a median, in the lane beside it, or on ramps. `--city=called` is a car that another trade sends for (`TowService.request_car`). `--city=hand` is a car that has tipped over, stalled the winch or is caught on something, `--city=parked` a parked car that is taken away, and `--city=ticketed` one with a ticket on it that stands between the cars of a parking officer's block. With `--work`, `--stop=behind`, `close`, `askew` or `far` leaves the truck in the wrong place first, `--stop=edge` brings the car in no farther than the gate, and `--sort=wrecker` does the job with the other truck. `--auto=tow`, `tow_b`, `tow_c` and `tow_ai` play them in a window, pointing at everything (`--only=`, `--steps`, `--seed=`) |

## Emergency services

| What | Command |
|---|---|
| The life safety trade | `--auto=alarm`, `alarm_b`, `alarm_c`, `alarm_d` and `alarm_e`: every kind of call from taking it to the report by the walk-through alone (`--only=` one kind, `--steps=1` to print each step, `--only=inspect --all=1` for every flaw an inspection can find), a false alarm with its engine, saving, a working day, and every page. `alarm_d` has the emergency lights and exit signs, and measures the way out in the dark; `alarm_e` takes calls in ten other buildings (`--place=` one of them, or several with commas between). `alarm_prof` prints what an alarm costs in the biggest building, part by part |
| The buildings | `godot --headless --path game res://scenes/premises_test.tscn -- --test`: every plan holds together, the panel answers its devices, the same fire burns the same way, and a school goes up and fills with people (`--only=plans`, `panel`, `sim` or `town`, `--plan=` another building, `--cost` prints what each piece takes) |
| A building taken down and put up again | `godot --headless --path game res://scenes/kept_test.tscn -- --test`: its panel, devices, wiring, doors, lights and rooms are as they were left, and nothing of the old one stays in memory |
| More than one map | `node tools/world/build.mjs testflat --out=.tmp/maps/testflat`, then `godot --headless --path game res://scenes/maps_test.tscn -- --test --maps=<full path>/.tmp/maps`: names, trades and calls come from the map, an older save opens unchanged, and a career goes to another map and back with its job in hand, its calls, its truck and its changed signals. So do street lights that were changed or moved, the cars on the impound lot and the rounds of buildings. Everything a trade saves has to be on the list of what stays with a map or of what travels. Also out to the title page and back in on the same map, with a save of today and one of version 2: the truck stands where it was, faces the same way, and has its load and its fuel. A map that is a download of its own is added from the pack that `tools/pack_map.mjs` made (`node tools/pack_map.mjs testflat 0.0.1 --from=.tmp/maps/testflat --to=.tmp/packs/testflat.citymap`), and damaged or strange ones are refused. `--only=files` opens no city |
| Buried lines, desert faults, wet hydrants, pressure zones and reclaimed water | `node tools/world/build.mjs testdry --out=.tmp/dry/testdry`, then `godot --headless --path game res://scenes/dry_test.tscn -- --test --map=testdry --maps=<full path>/.tmp/dry`: the loops are fed right, each kind of job is found, done safely and kept half done. `node tools/world/wzones_test.mjs` checks where reducing valves and pumps go. With a window and the same `--map` and `--maps`: `--auto=dry` and `dry_water` by the walk-through, `dry_look` for pictures |
| The firefighter | `godot --headless --path game res://scenes/engine_company_test.tscn -- --test`: how a room fire grows, what a shut door, a sprinkler and a hose do to it, the pump, a dead hydrant, the air pack and the marks. `--auto=engine`: a signal that turns green for the engine, then a room fire from the run sheet to the report. `--auto=engine_b`: an alarm with no fire, a car fire and a broken sprinkler. `--auto=engine_c`: wires down and a lift assist. Each by the walk-through alone (`--only=`, `--steps`) |
| The paramedic | `godot --headless --path game res://scenes/medic_test.tscn -- --test`: every condition left alone, treated and treated wrongly, a heart that has stopped, the marks, and that a patient can be pointed at in every pose. `res://scenes/medic_city_test.tscn -- --test --only=chest,crash`: whole calls in the real city, each step of the walk-through done by the call behind it (any kinds, `rig`, or `others` for the city's own ambulances; `--steps`, `--seed=`). `--auto=medic`, `medic_b` and `medic_c`: every kind of call by the walk-through alone, for 95 marks or more (`--only=` one kind, `--steps`) |
| Who comes when the radio sends somebody | `godot --headless --fixed-fps 30 --path game res://scenes/seen_test.tscn -- --test`: a patrol car to a signal that is dark or flashes, the officer at a crash, an engine to wires and to somebody who called, a ladder truck to an alarm. Each comes from out of sight, does its part and leaves the streets free. With `taken` a player takes six calls and drives to each: the officer is there first, stays, and leaves when the signal runs. `close` measures the drive when it happens before the player's eyes, `feeder` has more dark signals than officers, `cones` a bucket truck in the junction, and `return` a jump across the map and a career that is loaded (`--only=signal,crash` for some of them). `share_city_test.tscn` with `--only=seen`: a second player sees and hears the same, also one who joins later |
| The police traffic detail | `godot --headless --path game res://scenes/police_test.tscn -- --test`: drivers and people on foot go by an officer's hand, two streets waved on together meet, waits against nobody at all, a paddle, the cause of a crash, the cars of a speed count, the keys, and an officer on one computer with the streets on another (about two minutes). `--auto=police` (the car, and a dark signal run by hand), `police_b` (a crash scene, a road detail, a crossing without gates), `police_c` (school, a broken-down car, a crowd, a speed count) and `police_d` (the other stories of a broken-down car), all by the walk-through. `--only=<kind>`, `--seed=<n>` and `--steps`; with `--headless` they run without pictures |
| How the emergency trades look | `--auto=look_siren` (cars pull over for each of the three trades), `look_flush` (water from a hydrant) and `look_people` (people in a building step around the player), with pictures. With `--headless` they only check |
| Where a skid is measured from | `godot --headless --path game res://scenes/skid_test.tscn -- --test`: crashes of every cause come to rest in the city. Cars that slid have left marks, and the ring where each began to skid is down the lane it came by and can be got at. `--many=` and `--seed=` try more |
| Which jobs come in | `godot --headless --path game res://scenes/draw_test.tscn -- --test` (`draw`): sixty calls of every trade at every level. No two of a kind on one list, the same one not again soon, all of them come, and what came lately is in the save. It prints how often each came, and how many calls apart (`--trade=` for one trade) |
| The dispatcher | `godot --headless --path game res://scenes/dispatch_test.tscn -- --test`: every kind of job of every trade comes in as a call, reaches its crew and closes, wrong choices cost marks, other players take jobs, a second dispatcher has the same board, what is said on the air stays on the page, and messages never cover an open page (`--rules` leaves out the part that opens the city). `--auto=dispatch`: police, fire and signal calls at the console. `--auto=dispatch_b`: a call for each trade by the buttons on the screen, and one by the keys |
| The spoken dispatcher | `godot --headless --path game res://scenes/radio_test.tscn -- --test`: there are words for everything the game asks for and for every kind of finished job, every line can be filled in, captions say what a code means, the talkgroups keep in order, and a day on each map does not repeat itself. `--say` prints that day the way somebody who reads the captions sees it. `--render` records six exchanges to `.tmp/radio` in real time |
| The city on the air | `--auto=air`: a crash, a storm and an alarm are read out over the radio, with what the dispatcher was told |

## Transit

| What | Command |
|---|---|
| City bus | `godot --headless --path game res://scenes/bus_test.tscn -- --test`: every stop is at the right curb and clear of the junctions, every route can be driven lane by lane, trips and detours can be found, the doors, ramp and brakes hold each other, the marks, a trip with riders, and a bus driven down every route to every curb inside the timetable. `res://scenes/bus_city_test.tscn -- --test --part=bus` (or `bus_b`) plays the job in the whole city without a window or pictures. `--auto=bus`: the walk-around, the way out and a short trip with a wheelchair. `--auto=bus_b`: a late trip with signal priority, a detour and a breakdown (`--steps` prints each step and what went wrong, `--only=detour` one of them, `--stops=5` makes trips shorter, `--seed=` picks another) |
| The metro | `godot --headless --path game res://scenes/metro_test.tscn -- --test`: the lines and grades, signals, the timetable over two hours, braking, and stops by hand. In the city with no window: `godot --headless --fixed-fps 10 --path game res://scenes/metro_city_test.tscn -- --test --part=metro_first`, or `metro_` and `relief`, `door`, `held`, `alarm`, `slow`, `brake`, `power`, `weft`, `turn` (changing ends, without the long run), `red` (a red signal passed), `ways` (in by every entrance of every station) and `ride` (a technician goes two stops). `--auto=metro` (the first run and a full round trip), `metro_b` (everything that goes wrong) and `metro_ride` do the same in a window, with pictures (`--steps` prints each step) |

## The city itself

| What | Command |
|---|---|
| The streets load and live | `godot --headless --path game res://scenes/world_test.tscn -- --test`: what changes in a square while it loads, grass planted once, trains over the whole line, drivers who come up to a yellow from every distance and at every speed, and two minutes of traffic at 24, 60 and 144 frames a second. Then two and four players, far apart, half over each other and together: each has ground, cars and a signal, no street is run twice, and squares left behind go. The suite runs it a second time on the small dry town (`world-testlook`), which asks for less where the city's numbers cannot be reached |
| Wide streets | `node tools/world/lanes_test.mjs southwest_test`: lanes leave each other room, lead on and keep off the medians, and those with a green arrow or light together stay apart. Then `node tools/world/build.mjs southwest_test` and `godot --headless --path game res://scenes/lanes_test.tscn -- --test`: six minutes at each of its 20 signals (no more than 40 on a larger map), where cars turn from their lanes, wait for the arrow and never meet, and at a crosswalk between two corners people get to walk. Each run is the same as the last; `--seed=` gives another, `--at=` only the signals with that in their name. With some seeds a car may still change into the lane to turn left so late and so fast that it cannot stop for its red arrow: that is in `Traffic`, not in the lanes or the signals |
| Signal hardware of the Southwest | `node tools/world/build.mjs southwest_test`, then `godot --headless --path game res://scenes/swsignal_test.tscn -- --test`: every fault that map can have shows and is mended, the monitor names the channel, the battery backup, two players at its batteries, the test bench and the lessons there, a card and a light for every detector, everything in the cabinet can be pointed at, and no part goes by its name on the other map. With `--cost`, only what a signal costs to draw (`--map=merrimack` for the first map). `--auto=west_0` to `west_2` with `--map=southwest_test`: every kind of call by the walk-through alone, also with `--headless`. `--auto=west_look`: pictures |
| Cars move as cars do | `--auto=cars_a` to `cars_d`: nobody spins, slides, jumps or drives through another, with and without a wreck |
| Bicycles | `--auto=bikes`: many riders for four minutes at each of six signals. No line they follow passes through a pole, nobody rides through a red, is hit by a car or waits for ever. `--auto=bikes_cost` compares a frame with riders and without |
| The street is in order | `--auto=parking` (with `--from=0`, `1` and `2`): the truck stands on its wheels at 72 signals. `--auto=walkers`: nobody walks through a pole, and a crosswalk signal shows hand, countdown and walk. `--auto=walk_heads` (`walk-heads` in the suite): each style of pedestrian head in its three states, its number down to zero, dark when its module or its wires are; in a window it takes the pictures `p_heads_*`, near, from across the street and from a driver's seat, by day and at night. `--auto=walk_buttons` (`walk-buttons`): every push button of the map stands square to its crossing with its arrow the right way, each kind takes a press and holds its lamp until the walk, and one that speaks says the right thing; its pictures are `p_buttons_*`. `--auto=reach` also throws every switch and checks its lever against the label |
| The stations and shops | `--auto=bases`: the engine leaves its house and is backed in again, and pictures of each place (`--only=<place>` for one, `--only=clear` checks only that nothing blocks the way in the crews' buildings) |
| Driving is smooth | `godot --headless --path game res://scenes/smooth_test.tscn -- --test`: the truck, the view from its seat and other players' trucks move by the same amount in every picture at 45 to 144 a second, whatever is put somewhere is there at once, and signals take turns without losing time. `--auto=drive`: a minute at 47 mph, half downtown and half in a suburb, with the player's keys; prints the frame times (`DRIVE` lines) and fails when many frames stand out or the view moves unevenly. `--who=1` says whose time the longest frames were, `--rough=1` leaves the movement between steps out, `--vsync=0` does not wait for the screen, `--seconds=` for each half. Needs a screen of its own to mean much: run it alone, and compare two versions in turn |
| The view from the seat | `--auto=cabs`: sits in every vehicle in turn at a stop line, and on the work bicycle, by day and after dark, and takes pictures ahead, left, right, at the dash and up at the signal (`p_cab_*`). Fails when there is no roof over the driver, when something stands right before the eyes, when no signal over the street can be seen, when the wheel or a gauge does not move, when the speed is written over the dials, or when a packing plate reaches into the cab. Prints what each cab costs. `--only=van,bike` for some, `--quick=1` for the view ahead by day only |
| Yards | `godot --headless --path game res://scenes/yard_test.tscn -- --test`: every trade starts at its base in the built map, and the vehicles, containers, machines and pump that stand there have a place of their own, with 60 cm round the player's truck and 2.5 m behind a garbage truck to stand and watch. `--only=sanitation,snow` does some trades, `--list` prints what stands where |
| The city's own trucks | `--auto=fleet`: the bucket truck and the pickup with its cap at a signal, from all sides, with the doors of their lockers open, with their cones out, with the bucket up at a signal head by day and after dark, the parking car, the patrol car, the ambulance and the fire engine all round, and lit in the dark, and the city's paint on the other public works trucks (`p_fleet_*`). Fails when a door, the cones, the lamps or the boom are not as they should be. `--only=bucket,crew,others` for some, or one by its name: `--only=parking,police` |
| Sounds | `godot --headless --path game res://scenes/sounds_test.tscn -- --test`: every sound made in code is at its tier, has no piercing note and no clicks, and the limits hold. See [sound](sound.md) |
| Shapes and looks | `godot --headless --path game res://scenes/looks_test.tscn -- --test`: vehicles, street lights and the fallen limb have sound faces that look outward and keep their size, what hangs high in the shops is in nothing's way, and everything on a span wire is joined to the wire and its tether, also in a storm. With `--city`: the front page has a clear view and the lights near the eye change over (needs a built map). How it looks: `--auto=title`, `--auto=bases`, `--auto=parking`, and `--gear=` with `car:bus`, `car:truck` and `car:bucket` in its list |

## Playing together

| What | Command |
|---|---|
| Playing together | `--auto=net_host` and `--auto=net_join`, started at the same time on one computer: the second finds the first, joins it, shares its calls, money, traffic, signals, doors and voices, mends what the first breaks in the other trades, watches an engine leave its house, and leaves |
| A whole call with somebody else in the city | `godot --headless --path game -- --auto=together --trade=water --only=leak`: starts a second game that joins the first over the network and does the call by its walk-through, while the two cities are compared every few steps: every shared table, what stands in the street, and messages that were turned away. `--host=tow` gives the first a trade of its own choice, `--same` puts both in one trade, `--leave=8` has the second leave at that step and come back, `--trade=sweep --only=route --host=parking` has the first go ahead of the sweeper as the parking officer, `--late=5` has the first do the work and the second come at that step, `--stall=8` has the second stand still for so many seconds as a slow computer does, `--every=` sets how often they are compared, `--steps` prints the steps, and `--keep=<file>` keeps what the second game printed |
| Two games at a battery cabinet | `node tools/test.mjs godot 2 --only=district-together`: the second game changes the batteries of a signal in the Southwest, leaves with the shelves empty and comes back. At each step the door, the batteries, the switch and the screen have to be the same in both games, as they are and as they are drawn, and the first has to have seen each of them change |
| What comes in from other players | `godot --headless --path game res://scenes/net_wire_test.tscn -- --test`: every real message passes, broken and spiteful ones do nothing, how much each player may send, two voices at once, a goodbye that is lost on the way, who keeps the books and leads the streets, and that the host has everybody's pay when the keeper leaves |
| What players share, with no window | `godot --headless --path game res://scenes/share_test.tscn -- --test`: every trade's tables between three copies of the city, a late joiner, two who change one thing at once, the scene of a job put up on the other side, and thousands of spoiled tables, signals, scenes and shapes that must do no harm. `share_city_test.tscn`: the real city as the host and a second player on the same computer, a job in most trades (`--only=power,road` some of them, `--only=fire` only the joining and the fire engine, `--only=far` the other on the far side of the city, whose traffic, signal and people the host runs). At the end it is sent spoiled messages of every kind, as the host and as a player (`--seed=5 --many=20000` for others and more), and somebody who sends without end is put out |

## What it costs

| What | Command |
|---|---|
| What it costs to run | `--auto=perf --quality=0`: draws, triangles, nodes, memory and times in twenty places, and `node tools/perf.mjs before after` to compare two runs. See [performance.md](performance.md) |
| What a building costs to draw | `godot --headless --path game res://scenes/building_count.tscn -- --test`: builds every plan and counts its nodes, meshes, surfaces, different things to draw from the middle of a room, bodies and lights (`--only=hospital,mall` some, `--sorts=1` what they belong to, `--print=1` sums over every triangle, to show that two versions draw the same) |

## The map

| What | Command |
|---|---|
| The map against the MUTCD, without writing it | `node tools/world/build.mjs merrimack 603 --check` (about half a minute; `--all` lists every place) |
| Styles of maps | `node tools/world/build.mjs testlook --out=.tmp/maps/testlook`, then `node tools/world/styles_test.mjs .tmp/maps/testlook`: every style has every piece the build asks for, none leans on another's models, walls or names, models face outward, and the small dry town uses all of its own style and nothing else |
| Careers of released versions, nothing lost | `godot --headless --path game res://scenes/old_saves_test.tscn -- --test` (`old-saves`): every trade's career from each release opens, goes on and is saved again, and each thing in the old file is in the new one. They are in `game/scripts/tests/saves`, in a folder for each release; how to add those of the next is at the top of `old_saves_test.gd` |
| Calls at a signal whose left turns were changed since | `godot --headless --path game res://scenes/lefts_saves_test.tscn -- --test` (`old-saves-lefts`): saves from the older map open with the fault still there, on a light and a load switch that exist, and can be finished |
| How long queues get at signals | `godot --headless --path game res://scenes/queue_bench.tscn -- --test --hour=17.25 --signals=14,45`: prints figures, to lay two builds of a map side by side with `--maps=<folder>` |
| Careers of released versions, in the middle of a job | `godot --headless --path game --fixed-fps 30 -- --auto=resume --old` (`old-saves-first`): careers that the first pre-release wrote with a job half done, in `game/scripts/tests/saves/first_pre_release`. Once the scene stands, the job is as far as it was, and the player is told of nothing that was lost, or, where the city was built anew, that the calls are new (`--only=water+tow`) |
| The voice of the radio | `godot --headless --path game res://scenes/speech_test.tscn -- --test`: every word of the phrases and every name of the map is in a dictionary, numbers and codes are read as people read them, and every voice says a line as long and as loud as it should. `--say="..." --out=<folder>` says something in all ten voices |
| What a map may say | `node tools/world/settings_test.mjs`: too few sites or stations, units with no building, a livery nobody wears: the build refuses each and says why |
| The MUTCD checks themselves | `node tools/world/mutcd_test.mjs`: a good intersection and good streets pass, and each rule broken on purpose is found at its own level; so is a STOP sign behind a pole, a cabinet or a tree |
| Parking signs and stalls | `godot --headless --path game res://scenes/parking_test.tscn -- --test`: what `parking.json` says of each curb hangs together, and every sign it lists hangs in its square, on a post, 7 ft up, facing the street and reading the right way round. A few seconds. `--auto=parking_look` saves pictures of one place of each kind and of a block with cars along both curbs, and says what that block costs to draw. |
| School zones | `godot --headless --path game res://scenes/school_test.tscn -- --test`: school days and bells, beacons that flash at the rate of the manual with both ends in step, and traffic past each school with the lights dark and flashing: it slows down in good time, nobody queues or brakes hard for it, and it picks up speed after the end. Children cross and no car goes through them. Every fault of a post: when it flashes then, that the other end goes on, that it is told to others and comes out of a file as it went in, and what can be touched with the door shut and open (`--faults` stops after these). `--auto=walk_school` (`walk-signal-school`) plays every call to one by its walk-through, and both lessons. To see a post from close by: `--auto=shots` with `solar` |
| Crossings in the middle of a block | `godot --headless --path game res://scenes/crossing_test.tscn -- --test`: button and lamps, who stops for whom, and a few minutes of people and traffic at one crossing of each kind (`--all`: at every one). Nobody is hit or waits for long, no car stands on the crosswalk, and queues stay short. Every fault of a post: which lights answer which button then, what is let in from another computer, and what can be touched. `--auto=walk_crossing` (`walk-signal-crossing`) plays every call by its walk-through |
| Hybrid beacons | `godot --headless --path game res://scenes/hybrid_test.tscn -- --test`: the round lamp by lamp, what the monitor catches, power out and back, every beacon in the maps, and five minutes of afternoon traffic at two of them (`--all`: at every one). Nobody drives over the line at steady reds, or at the reds in turn without a stop, and nobody is hit |
| Parked cars and tickets | `godot --headless --path game res://scenes/curb_test.tscn -- --test`: each rule by itself, right and wrong by a little, and many blocks of the map as each kind of job fills them. `--auto=tickets` and `tickets_b` play every job by its walk-through, `tickets_forms` plays the other forms of the first calls, `tickets_wrong` tickets everybody, nobody, without a picture and in the rain. `--auto=warden` follows the officer that the city sends when no player is one |

## Adding a trade

What a trade shares is checked on every other computer before it is used, so anything new has to be made known, or
the others don't see it. `share_city_test.tscn` finds what is missing and names it:

1. Add the trade to `TRADES` at the top of `share_city_test.gd`. The test fails for a trade that is not there. One with a
   truck of its own goes near the end.
2. End each table in the trade's `shared()` with a function `(key, value or null) -> bool` that says what belongs in it.
   The test fails for a table without one.
3. Run `godot --headless --path game res://scenes/share_city_test.tscn -- --test --only=<trade> --every`. It takes every
   kind of job, and "another player's game takes all of it" fails with what was turned away and why, such as
   `Fit.LOOSE: "notes" is 0 long here and 2 there`. These are the usual ones:

| It says | Add |
| --- | --- |
| `Fit.LOOSE` | the name of a list or table that grows and shrinks, with a sample of what is in it |
| `Fit.RANGE` | how far a whole number may go that something is looked up by |
| `Fit._how_many` | how many streets, poles or pipes there are, for a number in a job. A number that nothing is looked up by goes in `Fit.FREE` |
| `Show.OWN`, `Fit._made` | a script that draws itself: what it needs, and what that has to be like. `Shown._own` makes it |
| `TrashFx.STREAMS` | a new kind of smoke, steam or spray |

4. Spoil its messages: `--only=<trade> --seed=5 --many=8000`. Nothing may stop, and every refusal has to be quick.

What only one player should see, such as the inside of the cab they sit in, gets `set_meta("unseen", true)`. What is
drawn anew all the time, such as a hanging hose, gets a `hose` meta with its points, so that it isn't sent as a new shape
each time.

## Every run and every scene

**`--auto=`**, all of them:

| | |
|---|---|
| Menus and the game itself | `menus`, `title`, `devices`, `needs`, `fuel`, `saving`, `resume`, `ride`, `perf` |
| Signals | `ls`, `input_`, `rack`, `led`, `pole`, `reach`, `board`, `drive`, `night`, `walk_0` to `walk_5`, `walk_bike`, `lesson`, `heads`, `detect`, `shop`, `shift`, `storm`, `study`, `fire`, `rail_0` to `rail_3`, and with `--map=southwest_test` `west_0` to `west_2` and `west_look` |
| Traffic and people | `flow_a` to `flow_c`, `cars_a` to `cars_d`, `crash_a`, `crash_a2`, `crash_a3`, `crash_r`, `crash_p`, `crash_auto`, `pole_a` to `pole_c`, `parking`, `walkers`, `bikes`, `bikes_cost`, `cabs`, `fleet`, `bases` |
| Parking enforcement | `tickets`, `tickets_b`, `tickets_forms`, `tickets_wrong`, `parking_look`, `warden` |
| Paving, roads and work zones | `paving` to `paving_c`, `road`, `road_sign`, `road_paint`, `road_cut`, `road_more`, `road_day`, `zone`, `zone_b` |
| Utilities | `power` to `power_e`, `power_look`, `water` to `water_d`, `radio_a` to `radio_e`, `radio_look`, `cell` to `cell_e`, `cell_look` |
| Public works | `trash`, `trash_arm`, `trash_front`, `trash_bulky`, `trash_fire`, `trash_fix`, `trash_forms`, `trash_day`, `trash_crush`, `sweep`, `sweep_b`, `sweep_day`, `sweep_storm`, `sweep_small`, `sweep_places`, `sweep_yard`, `sweep_water`, `sweep_rain`, `sweep_officer`, `sweep_curbs`, `sweep_tight`, `sweep_look`, `sweep_vac_look`, `sweep_small_look` (pictures of the trucks), `plow`, `plow_b`, `plow_storm`, `plow_day`, `tow` to `tow_c`, `tow_ai` |
| Emergency services | `alarm` to `alarm_e`, `alarm_prof`, `engine` to `engine_c`, `medic` to `medic_c`, `police` to `police_c`, `dispatch`, `dispatch_b`, `air` |
| Transit | `bus`, `bus_b`, `metro`, `metro_b`, `metro_ride`, and `metro_` with the name of one trip, as in the table above |
| Playing together | `net_host` with `net_join`; `net_tow_host` with `net_tow_join`: one player sends for a tow truck and the other drives it |

Two more take pictures and test nothing: `--gear=<file>` for vehicles, people and devices in a plain studio, and
`--shot=<file>` for places in the city. Each file is a list, described at the top of `gear_shots.gd` and `shots.gd` in
`game/scripts/tests`. With `--tally=1` and `--headless`, `--shot=<file>` takes no pictures and says what the triangles of each view belong to,
within some percent of what the renderer counts; `--most=<thousands>` fails a view that has more. The scenes `radio_net_shots` and `trash_shots` do the same for the radio gear and the garbage trucks. `tools/polish_views.json` and
`tools/polish_views_mesa.json` (with `--map=mesaquieta`) show materials: wood, steel, shingles, and signs with and without headlights.
`--gear=<full path>/tools/world/liveries.json --map=<id>` shows everything a map can paint, with its lettering on.

The parts whose names begin with `district-` run on `southwest_test`, which the tool builds for them in `.tmp/district`:
`node tools/test.mjs godot 2 --only=district` does all of them and needs no other map.

**Not in `tools/test.mjs`**, so nothing runs them unless you do:

| | |
|---|---|
| `utility_test` with `--places` | the whole sweep, needed after a change to the map: the suite looks at one square in forty |
| `bus_city_test` with `--part=bus_b` | how it goes depends on the cars in the way, so it fails now and then. The tool runs only its trip round a closed street, as `bus-city-detour` |
| `share_city_test` with `--every` | every kind of job of a trade. The tool runs the ones named in the test |
| `lanes_test` | seven minutes of one processor's work, and with less time at each signal some lanes see no cars. After a run of the district parts: `--map=southwest_test --maps=<this folder>/.tmp/district` |
| `tow_test --city=<kind> --work` with another `--seed=` | the tool does each kind once |
| everything else started with `--auto=` | needs a screen, apart from the few that say otherwise |

## Good to know

**Chance.** Never `randi()`, `randf()`, `shuffle()`, `pick_random()` or `randomize()`: the engine rolls the same dice for itself, when it
likes. `Dice.of("a name of its own")` gives a generator, `Dice.shake(rng, "name")` starts one that is there already, and `Dice.city` is
for a roll now and then. What only changes how something looks or sounds asks `Dice.looks`, so that a new spark does not send the
traffic another way. What goes on for as long as a sound is heard asks `Dice.heard`, and must decide nothing. Work that stops when
its time is up asks `Dice.spent`, and what waits for some seconds asks `Dice.msec()` instead of `Time.get_ticks_msec()`.
In play these are what they replace.

**What a body has touched.** The physics looks at contacts on several threads, and tells of as many as `max_contacts_reported` says,
in the order they were found. With too little room for all of them, which ones are left out is another matter each time. So give
room for all there can be, and let nothing depend on their order.

**Work for other threads.** Hand it to the pool as `Dice.task(First.of("kind", work))` when several tasks
of a kind can start together. The first time a line runs that works with values of no written type, the engine notes how
to work it out, and in 4.8 it does so in an order that another thread at the same line can trip over: the game stops
with signal 11. `First` lets one task of each kind through before the others begin. People (`human.gd`) are made by one
thread only. Lines where every type is written down are not affected.

Vehicles and people move in the steps of the physics, 60 a second, and `Smooth` shows them in between. It moves the
body itself, before anything else runs in a frame, and puts it back before the next step, so there is nothing to
reset when something is put elsewhere. Two things to keep to: a camera that rides on something is set after what it
rides on has been moved, and what is drawn on one of the cars asks `Traffic.shown_at` where it is, not `Car.pos`.

With V-Sync on, a frame that misses the screen's beat waits for the next one: on a 120 Hz screen frame times are
multiples of 8.3 ms (16.7, 25, 33.3). That is not a limit of the game's. The game's own are the frame limit
in the settings and 30 frames a second behind another window, and neither is used in automated runs.

The `map` part of the engine test includes a yellow-trap test: no signal may show yellow to drivers waiting to turn left on a plain
green while the oncoming traffic stays green.
