# Performance

The game should run well on an ordinary computer, and every trade added to it costs a little. This page says how
much there is to spend, what is spent now, and how to find out.

## What it has to run on

| | Computer | Picture |
|---|---|---|
| Least | integrated graphics of about 2020 (Iris Xe, Vega 8, M1), four cores, 8 GB of memory | 1080p, Low, 60 frames a second |
| Good | a middling graphics card with 6 GB of its own (RTX 2060, RX 5600 XT, M1 Pro), six cores, 16 GB | 1440p, High, 60 frames a second |

These are targets, not findings. Nobody has run it on either of them yet, and as things stand 8 GB of memory is probably
too little: see [Memory](#memory-as-buildings-are-visited). The budgets below are estimates of what the first computer can
do, reasoned from its share of the work: about a tenth of the graphics power and half the speed on one core of the computer
the numbers were taken on. Correct them when somebody has measured.

For comparison, and from memory, so only about right: Euro Truck Simulator 2 asks for a GTX 1050 class card and 8 GB,
Farming Simulator 22 for a GTX 660 class card and 8 GB, PowerWash Simulator for a GTX 760 class card and 8 GB, and
Police Simulator: Patrol Officers for a GTX 970 class card and 8 GB. The first line above is in their company.

## The budget

A frame at 60 a second is 16.7 ms. On the least computer, at Low:

| | Outdoors | Inside a building | Why |
|---|---:|---:|---|
| Draws | 2,000 | 2,500 | about 1.5 µs of processor each, so 3 to 4 ms |
| of them for shadows | 400 | 800 | they are drawn for nothing but a dark patch |
| Triangles | 1.5 M | 1.5 M | |
| Nodes in the scene | 25,000 | 30,000 | memory, and the time to come and go |
| Scripts, on the test computer | 2 ms | 2 ms | twice that on the least one |
| Memory, the game's own (`static_mb`) | 1.2 GB | 1.2 GB | |
| Video memory | 900 MB | 900 MB | integrated graphics take it from the same 8 GB. More for the other presets: see below |
| Reflection probes | 0 | 48 | the renderer stops for good above the 48 it is set up for |
| Lights with shadows, the sun apart | 0 | 4 | each draws its surroundings again |
| Worst frame while moving | 33 ms | 33 ms | |

At High, half as much again of draws and four times the triangles are fine. A new role, building or system may add
about 100 draws and 0.2 ms of script where it is at work, and nothing at all where it is not.

## What it costs now

Measured on an Apple M5 Pro that was doing other work as well: read the times as a hint, and the counts as the truth. Both
tables were taken before buildings were taken down behind the player, one place after another in a single run, so their
video memory climbs from line to line. The figures under [Memory](#memory-as-buildings-are-visited) are the ones to go by.
Six places have joined the benchmark since and aren't in the tables: `downtown_drive`, `bus_cab`, `metro_station`,
`metro_ride`, `snow_storm` and `room_fire`.

At Low and 1080p:

| Place | Draws | of them shadows | Triangles | Nodes | Memory, MB | Video memory, MB | Scripts, ms | Drawing, ms | Graphics card, ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `downtown_evening` | 1,493 | 206 | 2.2 M | 21,800 | 816 | 678 | 2.4 | 1.5 | 5.5 |
| `arterial_drive` | 879 | 122 | 1.2 M | 13,393 | 765 | 678 | 0.9 | 1.1 | 4.5 |
| `hospital` | 2,252 | 882 | 3.3 M | 22,788 | 935 | 1,197 | 3.9 | 5.3 | 17.5 |
| `mall` | 1,872 | 621 | 3.4 M | 16,002 | 870 | 1,261 | 1.9 | 2.9 | 9.1 |
| `school` | 2,134 | 768 | 4.5 M | 22,753 | 904 | 1,357 | 1.3 | 2.2 | 6.9 |
| `shop` | 1,802 | 399 | 2.4 M | 22,367 | 1,096 | 1,421 | 1.4 | 1.9 | 5.3 |
| `tablet` | 810 | 211 | 1.0 M | 12,943 | 972 | 1,581 | 0.7 | 0.9 | 3.5 |
| `phone` | 779 | 206 | 1.0 M | 12,952 | 972 | 1,581 | 0.8 | 1.0 | 2.6 |
| `storm` | 1,240 | 0 | 1.5 M | 21,298 | 1,037 | 1,581 | 2.1 | 1.9 | 5.8 |
| `bucket_night` | 930 | 82 | 1.5 M | 13,326 | 805 | 1,117 | 1.2 | 1.6 | 9.8 |
| `paving` | 1,064 | 134 | 1.4 M | 12,873 | 853 | 1,133 | 1.6 | 1.9 | 9.2 |
| `radio_site` | 1,818 | 76 | 2.2 M | 28,108 | 1,217 | 1,805 | 2.2 | 2.2 | 3.8 |
| `console` | 1,766 | 301 | 2.3 M | 28,498 | 1,228 | 1,805 | 3.0 | 2.2 | 5.2 |
| `yard` | 1,365 | 345 | 1.9 M | 14,924 | 1,189 | 1,837 | 1.3 | 1.7 | 4.1 |

At Medium and High:

| Place | Draws, Medium | Triangles, Medium | Draws, High | Triangles, High | Video memory, High, MB |
|---|---:|---:|---:|---:|---:|
| `downtown_evening` | 1,834 | 3.2 M | 2,136 | 4.3 M | 1,321 |
| `arterial_drive` | 1,256 | 2.2 M | 1,404 | 2.7 M | 1,353 |
| `hospital` | 2,842 | 3.8 M | 3,391 | 5.2 M | 1,840 |
| `mall` | 2,402 | 4.3 M | 3,015 | 5.7 M | 1,904 |
| `school` | 2,904 | 6.1 M | 3,468 | 7.6 M | 2,000 |
| `shop` | 2,348 | 3.7 M | 2,635 | 5.0 M | 2,064 |
| `tablet` | 988 | 1.6 M | 1,151 | 1.9 M | 2,128 |
| `phone` | 994 | 1.9 M | 1,143 | 2.3 M | 2,128 |
| `storm` | 1,408 | 2.0 M | 1,894 | 7.1 M | 2,096 |
| `bucket_night` | 1,419 | 3.0 M | 1,772 | 5.2 M | 1,695 |
| `paving` | 1,489 | 2.7 M | 1,829 | 4.0 M | 1,776 |
| `radio_site` | 2,335 | 3.5 M | 2,462 | 4.3 M | 2,224 |
| `console` | 2,075 | 3.9 M | 2,332 | 5.4 M | 2,224 |
| `yard` | 1,754 | 2.6 M | 2,064 | 3.5 M | 2,256 |

Over the budget still: triangles inside the hospital, the mall and the school, and in many places outdoors; video memory
on Low and High; shadow draws in the hospital. The first sight of a new kind of material can stop
the picture for a third of a second or more while its shader is made.

## Memory as buildings are visited

`--auto=perf --only=visit` goes to twenty buildings all over the city, waits at each and notes what is held. It fails
when video memory passes the budget. A building is taken down 560 metres from its lot, unless there is a job, a fire,
an alarm or another player at it; how it was left is kept as plain values (`life/kept.gd`) and put back.

| Preset | Budget, MB | In the street at first | After the first building | The most of all | Before: the last building |
|---|---:|---:|---:|---:|---:|
| Low | 900 | 671 | 928 | **960** | 2,029 and rising |
| Medium | 1,200 | 806 | 1,063 | 1,127 | not measured |
| High | 1,500 | 1,449 | 1,706 | **1,770** | 2,704 and rising |

It levels off now, but Low and High are over their budgets still, and the run fails on them.

All that the system says the game holds, graphics memory with it (`held` in the log), on a Mac where nothing
presses it to give any back:

| Preset | In the street | The most of all, before | The most of all, now |
|---|---:|---:|---:|
| Low | 1,953 | 4,474 | 3,287 |
| Medium | 2,319 | not measured | 3,554 |
| High | 3,241 | 5,176 | 4,283 |

So about 3.3 GB on Low and 4.3 GB on High. That is too much still for a computer with 8 GB, and it goes on rising slowly: some
200 MB of the engine's own memory over the twenty visits has not been found yet. Nobody has tried it on 8 GB.

## Measuring

```
godot --path game -- --auto=perf --quality=0
node tools/perf.mjs low
```

It visits twenty places, each with its own hour, weather and seed, waits for everything to be there and watches for
ten seconds. The numbers go to the log and to `.tmp/perf/<label>.json`; `low`, `medium` and `high` are the labels unless
`--label=` says otherwise. A run takes about eight minutes. `--quick=1` does three places in about one.

| Option | |
|---|---|
| `--quality=0` to `3` | the preset, Low to Ultra |
| `--only=mall,storm` | some of the places |
| `--seconds=30` | how long to watch |
| `--who=1` | which scripts take the time |
| `--draws=1` | which parts of the scene the draws and triangles belong to, by hiding them one after another |
| `--only=visit` | twenty buildings in turn, and what is held after each; `--held=1` says whose shapes they are |
| `--only=chunks` | how long the pieces of a map square and of a signal take |
| `--pics=1` | a picture of each place in `.tmp/a/` |

Before and after a change:

```
godot --path game -- --auto=perf --quality=0 --label=before
godot --path game -- --auto=perf --quality=0 --label=after
node tools/perf.mjs before after
```

The last one prints what changed and fails if a count went up by more than a tenth or a time by more than a fifth.
Lines that begin with `LATE` are frames over 33 ms: when, which nodes had just been added, and how many shader
pipelines were being made. Settings, Graphics has a readout of the same numbers for use while playing.

`--headless` works too, for script times and node counts alone.

## Rules

- Nothing that is out of sight or idle does anything each frame. Turn `_process` off until it is needed.
- What runs for the whole city runs a few times a second, in full only near a player, and spread over frames.
- No tree searches (`find_children`, `get_nodes_in_group`), no building of strings, dictionaries or arrays and no
  `load()` in anything that runs each frame.
- One mesh for each material and few nodes. A thing that repeats is a `MultiMesh`.
- Detail has a `visibility_range_end`. Something seen from far away needs a plain version: the renderer makes none for
  meshes built in code.
- Small things cast no shadow. A shadow costs as much as the thing, once for each split of the sun.
- Lamps fade with distance and only the nearest few cast shadows.
- Big things are built on a thread or a piece in each frame. Never ask a mesh for its arrays while playing, least of all
  from a thread: it waits for the renderer. Keep the arrays instead.
- Free what you make. The benchmark counts nodes that belong to nobody.
- Say what a feature costs when you propose it: run the benchmark before and after.
