# Performance

The game should run well on an ordinary computer, and every trade added to it costs a little. This page says how
much there is to spend, what is spent now, and how to find out.

## What it has to run on

| | Computer | Picture |
|---|---|---|
| Least | integrated graphics of about 2020 (Iris Xe, Vega 8, M1), four cores, 8 GB of memory | 1080p, Low, 60 frames a second |
| Good | a middling graphics card with 6 GB of its own (RTX 2060, RX 5600 XT, M1 Pro), six cores, 16 GB | 1440p, High, 60 frames a second |

Nobody has run it on the first of these yet. The budgets below are estimates of what such a computer can do, reasoned
from its share of the work: about a tenth of the graphics power and half the speed on one core of the computer the
numbers were taken on. Correct them when somebody has measured.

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
| Memory | 1.2 GB | 1.2 GB | |
| Video memory | 1.5 GB | 1.5 GB | integrated graphics take it from the same 8 GB |
| Reflection probes | 0 | 48 | the renderer stops for good above 64 |
| Lights with shadows, the sun apart | 0 | 4 | each draws its surroundings again |
| Worst frame while moving | 33 ms | 33 ms | |

At High, half as much again of draws and four times the triangles are fine. A new role, building or system may add
about 100 draws and 0.2 ms of script where it is at work, and nothing at all where it is not.

## What it costs now

At Low and 1080p:

| Place | Draws | of them shadows | Triangles | Nodes | Memory, MB | Video memory, MB | Scripts, ms | Drawing, ms | Graphics card, ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `downtown_evening` | 1,396 | 186 | 1.9 M | 20,878 | 787 | 678 | 2.0 | 17.0 | 2.8 |
| `arterial_drive` | 881 | 131 | 1.2 M | 13,364 | 742 | 678 | 1.0 | 1.1 | 3.1 |
| `hospital` | 2,249 | 879 | 3.3 M | 22,981 | 917 | 1,197 | 3.3 | 2.9 | 10.6 |
| `mall` | 1,869 | 619 | 3.4 M | 16,215 | 852 | 1,261 | 3.0 | 2.8 | 9.3 |
| `school` | 2,134 | 768 | 4.5 M | 23,180 | 889 | 1,357 | 4.4 | 3.7 | 7.8 |
| `shop` | 1,828 | 413 | 2.4 M | 22,368 | 1,079 | 1,421 | 1.8 | 2.0 | 6.1 |
| `tablet` | 810 | 212 | 1.0 M | 12,914 | 951 | 1,581 | 0.6 | 0.9 | 2.1 |
| `phone` | 759 | 203 | 1.0 M | 12,923 | 952 | 1,581 | 0.6 | 0.8 | 2.3 |
| `storm` | 1,220 | 0 | 1.4 M | 20,969 | 1,015 | 1,581 | 1.8 | 1.8 | 3.0 |
| `bucket_night` | 1,108 | 100 | 1.6 M | 14,606 | 1,071 | 1,613 | 0.8 | 1.5 | 3.3 |
| `paving` | 980 | 128 | 1.7 M | 12,798 | 1,026 | 1,613 | 1.2 | 1.3 | 2.9 |
| `radio_site` | 1,729 | 79 | 2.2 M | 27,866 | 1,178 | 1,677 | 2.2 | 1.9 | 3.6 |
| `console` | 1,668 | 306 | 2.3 M | 28,320 | 1,191 | 1,709 | 3.2 | 2.0 | 4.7 |
| `yard` | 1,365 | 345 | 1.9 M | 14,916 | 1,155 | 1,709 | 1.5 | 1.7 | 6.6 |

At Medium and High:

| Place | Draws, Medium | Triangles, Medium | Draws, High | Triangles, High | Video memory, High, MB |
|---|---:|---:|---:|---:|---:|
| `downtown_evening` | 1,839 | 3.3 M | 2,122 | 4.2 M | 1,321 |
| `arterial_drive` | 1,270 | 2.2 M | 1,374 | 2.7 M | 1,353 |
| `hospital` | 2,846 | 3.8 M | 3,392 | 5.2 M | 1,840 |
| `mall` | 2,407 | 4.3 M | 3,008 | 5.7 M | 1,904 |
| `school` | 2,905 | 6.1 M | 3,471 | 7.6 M | 2,000 |
| `shop` | 2,379 | 3.8 M | 2,633 | 5.0 M | 2,064 |
| `tablet` | 992 | 1.6 M | 1,150 | 2.0 M | 2,096 |
| `phone` | 1,000 | 1.9 M | 1,144 | 2.3 M | 2,096 |
| `storm` | 1,409 | 2.0 M | 1,895 | 7.1 M | 2,096 |
| `bucket_night` | 1,598 | 2.0 M | 2,262 | 6.4 M | 2,128 |
| `paving` | 1,860 | 2.9 M | 891 | 2.5 M | 2,128 |
| `radio_site` | 2,342 | 3.5 M | 2,463 | 4.3 M | 2,192 |
| `console` | 2,069 | 3.9 M | 2,318 | 5.3 M | 2,224 |
| `yard` | 1,755 | 2.6 M | 2,077 | 3.5 M | 2,224 |

Over the budget still: triangles inside the hospital, the mall and the school, and some outdoors; video memory where
several buildings have been visited; shadow draws in the hospital. The first sight of a new kind of material can stop
the picture for a third of a second or more while its shader is made.

Times are from an Apple M5 Pro that was doing other work as well: read them as a hint, and the counts as the truth.

## Measuring

```
godot --path game -- --auto=perf --quality=0
node tools/perf.mjs low
```

It visits fourteen places, each with its own hour, weather and seed, waits for everything to be there and watches for
ten seconds. The numbers go to the log and to `.tmp/perf/<label>.json`; `low`, `medium` and `high` are the labels unless
`--label=` says otherwise. A run takes five minutes. `--quick=1` does three places in about one.

| Option | |
|---|---|
| `--quality=0` to `3` | the preset, Low to Ultra |
| `--only=mall,storm` | some of the places |
| `--seconds=30` | how long to watch |
| `--who=1` | which scripts take the time |
| `--draws=1` | which parts of the scene the draws and triangles belong to, by hiding them one after another |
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
