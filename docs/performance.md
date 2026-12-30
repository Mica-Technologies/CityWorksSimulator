# Performance

The game should run well on an ordinary computer, and every trade added to it costs a little. This page says how
much there is to spend, what is spent now, and how to find out.

## What it has to run on

| | Computer | Picture |
|---|---|---|
| Least | integrated graphics of about 2020 (Iris Xe, Vega 8, M1), four cores, 8 GB of memory | 1080p, Low, 60 frames a second |
| Good | a middling graphics card with 6 GB of its own (RTX 2060, RX 5600 XT, M1 Pro), six cores, 16 GB | 1440p, High, 60 frames a second |

These are targets, not findings. Nobody has run it on either of them yet, and whether 8 GB of memory is enough is still an
estimate: see [Memory](#memory-as-buildings-are-visited). The budgets below are estimates of what the first computer can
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

Measured on an Apple M5 Pro that was doing a lot of other work as well: read the times as a hint, and the counts as the truth.
All of a table comes from one run through all the places, so the memory is that of a game that has been all over the city. Low and Medium were
taken a few merges before High, on the map as it was before its last rebuild.

At Low and 1080p:

| Place | Draws | of them shadows | Triangles | Nodes | Memory, MB | Video memory, MB | Scripts, ms | Drawing, ms | Graphics card, ms | Worst frame, ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `arterial_drive` | 833 | 96 | 1.2 M | 10,210 | 868 | 630 | 0.7 | 1.0 | 2.3 | 34 |
| `bucket_night` | 822 | 104 | 1.6 M | 13,690 | 1,129 | 807 | 0.9 | 1.3 | 2.4 | 7 |
| `bus_cab` | 1,745 | 225 | 2.2 M | 14,251 | 1,213 | 807 | 2.1 | 2.5 | 4.4 | 12 |
| `console` | 1,642 | 337 | 2.2 M | 26,778 | 1,290 | 807 | 3.1 | 1.9 | 4.8 | 14 |
| `crush` | 1,478 | 246 | 1.9 M | 15,348 | 1,314 | 919 | 1.4 | 1.9 | 3.3 | 17 |
| `downtown_drive` | 1,468 | 192 | 2.1 M | 14,646 | 1,211 | 807 | 1.8 | 2.0 | 3.4 | 16 |
| `downtown_evening` | 1,725 | 185 | 2.0 M | 20,072 | 928 | 598 | 1.8 | 1.6 | 3.1 | 10 |
| `hospital` | 2,254 | 878 | 3.3 M | 22,673 | 1,034 | 775 | 1.5 | 2.4 | 9.0 | 14 |
| `mall` | 1,886 | 625 | 3.4 M | 15,634 | 965 | 775 | 1.3 | 1.9 | 7.1 | 11 |
| `metro_desk` | 904 | 223 | 1.3 M | 11,949 | 1,240 | 887 | 1.6 | 1.3 | 3.4 | 9 |
| `metro_ride` | 953 | 300 | 1.1 M | 11,418 | 1,201 | 807 | 1.4 | 1.5 | 3.1 | 9 |
| `metro_station` | 320 | 0 | 0.3 M | 11,298 | 1,191 | 807 | 1.3 | 0.8 | 1.9 | 8 |
| `paving` | 663 | 113 | 0.9 M | 11,022 | 1,111 | 807 | 0.8 | 0.9 | 2.2 | 34 |
| `phone` | 762 | 219 | 1.0 M | 9,836 | 1,038 | 807 | 0.6 | 0.8 | 2.5 | 6 |
| `radio_site` | 1,401 | 95 | 2.0 M | 25,870 | 1,273 | 807 | 2.1 | 1.5 | 3.3 | 10 |
| `room_fire` | 1,443 | 347 | 2.2 M | 30,057 | 1,425 | 919 | 3.0 | 2.1 | 6.1 | 17 |
| `school` | 2,106 | 768 | 4.5 M | 19,404 | 980 | 775 | 1.4 | 2.2 | 7.6 | 19 |
| `shop` | 1,851 | 415 | 2.3 M | 21,807 | 1,177 | 775 | 1.4 | 1.8 | 4.8 | 58 |
| `snow_storm` | 1,605 | 323 | 2.0 M | 14,331 | 1,277 | 807 | 1.9 | 1.9 | 4.1 | 37 |
| `storm` | 1,498 | 0 | 1.5 M | 20,148 | 1,113 | 807 | 2.1 | 2.3 | 3.8 | 36 |
| `tablet` | 799 | 216 | 1.0 M | 9,836 | 1,038 | 807 | 0.6 | 0.8 | 1.9 | 10 |
| `work_zone` | 1,425 | 175 | 2.3 M | 13,027 | 1,245 | 887 | 1.0 | 1.8 | 3.8 | 8 |
| `yard` | 1,375 | 346 | 1.9 M | 15,221 | 1,274 | 807 | 1.3 | 1.7 | 3.4 | 9 |

At Medium and High:

| Place | Draws, Medium | Triangles, Medium | Video memory, Medium, MB | Draws, High | Triangles, High | Video memory, High, MB |
|---|---:|---:|---:|---:|---:|---:|
| `arterial_drive` | 1,158 | 2.1 M | 694 | 1,236 | 2.7 M | 1,289 |
| `bucket_night` | 1,385 | 3.1 M | 935 | 1,614 | 4.2 M | 1,578 |
| `bus_cab` | 2,324 | 4.0 M | 1,063 | 2,576 | 5.1 M | 1,594 |
| `console` | 2,085 | 3.8 M | 935 | 2,419 | 5.1 M | 1,578 |
| `crush` | 1,887 | 2.8 M | 1,192 | 2,125 | 4.1 M | 1,706 |
| `downtown_drive` | 1,792 | 3.3 M | 1,063 | 1,987 | 4.1 M | 1,594 |
| `downtown_evening` | 2,121 | 3.2 M | 686 | 2,450 | 4.4 M | 1,265 |
| `hospital` | 2,845 | 3.8 M | 903 | 3,386 | 5.3 M | 1,546 |
| `mall` | 2,425 | 4.3 M | 903 | 3,004 | 5.7 M | 1,546 |
| `metro_desk` | 1,336 | 2.1 M | 1,192 | 1,626 | 2.3 M | 1,706 |
| `metro_ride` | 1,326 | 1.7 M | 1,063 | 1,400 | 1.9 M | 1,594 |
| `metro_station` | 324 | 0.3 M | 1,063 | 325 | 0.3 M | 1,594 |
| `paving` | 934 | 1.6 M | 935 | 999 | 2.5 M | 1,578 |
| `phone` | 975 | 1.8 M | 935 | 1,092 | 2.3 M | 1,578 |
| `radio_site` | 1,806 | 3.2 M | 935 | 2,137 | 4.2 M | 1,578 |
| `room_fire` | 1,891 | 3.4 M | 1,192 | 2,135 | 4.3 M | 1,706 |
| `school` | 2,855 | 6.0 M | 903 | 3,417 | 7.5 M | 1,546 |
| `shop` | 2,417 | 3.7 M | 903 | 2,717 | 4.9 M | 1,546 |
| `snow_storm` | 2,183 | 3.2 M | 1,079 | 2,446 | 4.3 M | 1,594 |
| `storm` | 1,712 | 2.0 M | 935 | 2,237 | 8.3 M | 1,578 |
| `tablet` | 967 | 1.5 M | 935 | 1,136 | 2.1 M | 1,578 |
| `work_zone` | 1,941 | 3.6 M | 1,192 | 2,091 | 4.3 M | 1,706 |
| `yard` | 1,755 | 2.6 M | 1,063 | 2,093 | 3.6 M | 1,594 |

### What is drawn simpler farther off

These came after the tables above, which were not taken again. On Low, thousands of triangles in thirteen views of the city, shadows
with them, counted without a screen (`tools/low_views.json`):

| View | Before | Now |
|---|---:|---:|
| `downtown` | 1,125 | 777 |
| `over_downtown` | 1,339 | 937 |
| `roofs` | 1,202 | 788 |
| `triple_deckers` | 1,523 | 784 |
| `suburb` | 496 | 482 |
| `edge_of_town` | 1,222 | 1,031 |
| `front_headquarters` | 2,044 | 1,052 |
| `front_station_2` | 1,731 | 961 |
| `front_station_4` | 2,470 | 1,410 |
| `front_hospital` | 2,173 | 1,113 |
| `front_mall` | 2,161 | 1,071 |
| `front_restaurant` | 2,148 | 954 |
| `front_fuel_1` | 1,641 | 901 |

- **The road crew's and the traffic control truck** are one plain shape from 65 m on (`RoadModels.far`), with the lamps that
  burn: an arrow board is seen from down the street. `_glow` lets go of the lamps that are off. Near by they take under 70 draws
- **The snow plow and the two tow trucks** do the same with two or three shapes, because the blade, the wing, the bed and the boom
  move (`PlowModels.far`, `TowModels.far`): 43, 67 and 68 draws near by, 3, 2 and 2 far away.
- **Houses, poles, transformers and street light arms** have a second model in `prefabs.mjs`, called `name~far`, for the squares farther
  off: 170, 230 or 300 metres from the middle of the square, by the setting for detail. Give one to what stands about in hundreds.
  Below High the simple one also throws the shadow of the other.
- **Kinds of pole that look alike from there** share one such model and one batch in each square (`World.ALIKE`): a bare top with or
  without a second arm, single and double crossarms, old and new transformers. A new kind of pole costs a draw per square near by, and
  another in every shadow, so add it there if it can.
- **Poles close to the eye** have a third model, `name~near`, with the bolts, sheds and fins. `LineCloseup` swaps in the few within
  45 or 65 metres, so the other thousands stay plain. On Low there are none.
- **Parked cars** get theirs from `Vehicles.plain`.
- **People** carry simpler versions of themselves, and the engine picks one by how large they are on the screen.
- **The vehicles that stand in the bays and the yard of a base** carry simpler versions the same way (`Plain.lighter`), worked out on
  another thread. The furniture gets its own a little after it has been put down (`Plain.lighten`), so that no building waits for them.
- **On Low**, small things on the walls of a building are drawn to 21 or 35 metres instead of 30 or 50. With sun shadows on Low, nothing under a
  roof throws one.

The part `low-budget` of `tools/test.mjs` counts these views again, and fails where one is more than a tenth over the 1.5 million. Mesa Quieta
has views of its own, for whoever has built that map:
`godot --headless --path game -- --auto=shots --shot=<repo>/tools/low_views_mesa.json --map=mesaquieta --quality=0 --tally=1 --most=1650`.
The heaviest are the front of its headquarters (1,565) and of its hospital (1,537).

Inside the largest buildings one can go into (`tools/inside_views.json`, the part `inside-budget`), counted the same way. What stands
behind a wall is counted too: the count knows no walls.

| View | Before | Now |
|---|---:|---:|
| `in_hospital` | 1,486 | 1,454 |
| `in_mall` | 931 | 1,011 |
| `in_school` | 2,051 | 1,730 |
| `in_signals` | 1,208 | 1,212 |

The column before was counted while the people were still on their way: a school has 150 of them, and it takes a few seconds until
the last one is made. The count waits for all of them now, and there are the same people each time. With them the school was at
1,928 until people indoors stopped throwing shadows farther than 25 metres off. No view may have more than 1,800.

- **School zones** cost nothing that can be measured. `school_zone` stands beside a beacon while children come, `school_zone_dark` in the
  same place without any of it: 3.6 ms a frame on Low both ways, and on High less apart than two runs of the same.
- **Trees** have a `name~far` as well, with half the leaf cards, each larger. A school at the edge of the woods has four thousand of them.
  All of a kind in a square change at once, so the way is measured from the outermost of them: none that is nearer than 100, 230 or 300 metres
  (by the setting for detail) loses its leaves.
- **Chairs** at desks and tables are one MultiMesh to a room, no longer one to a building, and are drawn to 36 metres and half the room.

Over the budget still, at Low, by the tables above: triangles in many places outdoors, shadow
draws in the hospital, the game's own memory from `bus_cab` on in a run that has been everywhere, and video
memory at the end of that run. The first sight of a new kind of
material can stop the picture for a third of a second or more while its shader is made.

Pictures inside the picture cost their surroundings again each time they are drawn, shadows too:

| | How often | Draws each time, at High |
|---|---|---:|
| The platform cameras on the metro driver's desk | 5 a second, while the train stands in a station | 790 |
| The camera at the back of a garbage truck | 15 to 24 a second, from the driver's seat | about 500 |

The two places of the street sweeping trade were measured on their own, at Low, after the tables above were taken: `sweeper`
1,045 draws, 2.2 M triangles and 1.7 ms of script, `flood` 938 draws and 1.5 M triangles. The truck in them is 23 draws from its
seat and 68 from outside.

What was looked at and costs little: the inside of a cab is three draws, only for the vehicle the player sits in. The signs
and cones of a work zone share their shapes. A hopper being packed, with up to 50 torn pieces in it, adds about 100 draws for
the shadows of the pieces, at High and above only.

## Memory as buildings are visited

`--auto=perf --only=visit` goes to twenty-two buildings all over the city and back to the street, waits at each and notes
what is held. It fails when video memory passes the budget. A building is taken down 560 metres from its lot, or earlier
when video memory runs over: then the one nobody has been at for longest goes first. It stays if there is a job, a fire, an
alarm or another player at it. How it was left is kept as plain values (`life/kept.gd`) and put back.

| Preset | Budget, MB | In the street at first | After the first building | The most of all | Before any of this: the last building |
|---|---:|---:|---:|---:|---:|
| Low | 900 | 502 | 775 | 807 | 2,029 and rising |
| Medium | 1,200 | 758 | 1,031 | 1,063 | not measured |
| High | 1,600 | 1,273 | 1,546 | 1,578 | 2,704 and rising |

On this round all three are within their budgets and level. **The full benchmark goes further**: twenty-three places and a dozen
trades in one game, each with its own vehicles, tools and people. There video memory reached 919 MB at Low, 1,192 at Medium and
1,706 at High, so Low and High end a little over. A player with one trade doesn't get there. The budget for High was 1,500 until it was clear what the picture itself takes.
At High that is about 825 MB: 238 for smooth edges (MSAA 4x), 122 for the sun's shadows, 33 for those of lamps, and
the rest for the layers of a frame at 1080p and the pictures of rooms that shiny things show. On a card with 6 GB there is
room for it. MSAA 2x or smaller shadows are the first things to give up if there is not. At Low the pictures of rooms
are half as wide, which saves 128 MB.

All that the system says the game holds, graphics memory with it (`held` in the log), on a Mac where nothing
presses it to give any back:

| Preset | In the street | The most of all, at first | The most of all, now |
|---|---:|---:|---:|
| Low | 2,317 | 4,474 | 3,248 |
| Medium | 2,442 | not measured | 3,624 |
| High | 2,972 | 5,176 | 4,241 |

In the full benchmark it reached 3,596 MB at Low, 3,669 at Medium and 4,388 at High.

The engine's own memory doesn't leak: it takes some 40 MB for each new kind of place, once, and is flat on a second visit.
What the system holds is well above the engine's own and the video memory together, and climbs slowly before it levels: the
rest is what the system and the graphics driver keep for later.

These are numbers from the editor's build of the engine. Some 390 MB of it is there before the map is, most of it scripts, and
the map's `world.json` is 180 MB once it is read. An exported game may well hold less, but nobody has measured one. **Nobody has
tried it on 8 GB either.** An integrated graphics chip takes its video memory from the same 8 GB, and the system wants about 3 for
itself, so that 3.2 to 3.6 GB on Low fits, with nothing else large open, is an estimate and not a finding.

Coming back to a building that was taken down is no worse than going there the first time (`--only=back`): for the hotel at Low
three frames over 33 ms the first time and one the second, the longest 49 and 52 ms.

## Starting and arriving

`node tools/startup.mjs` starts the game, prints how long each stage took and how many cores it kept busy, watches the title for a
while and ends it. `--headless` leaves out the window and with it everything about shaders, `--quality=0` to `3` picks a
preset, and `--cold` begins without prepared shaders, as on a computer that has
never run the game. Each run has a data folder of its own under `.tmp/startup`, never the player's.
Give it a built game as the first argument to measure that. `--against=` a folder with an older `game` runs both,
each as for the first time and again, and prints one table.

Without a window, at a load of 15 to 19 on 18 cores, the title is there after 7 to 8 seconds:

| Stage | Seconds | Cores |
|---|---|---|
| until the opening picture | 0.1 | |
| reading every script | 3.5 | 1 |
| the map, its signals, traffic and trains | 1.2 | 1 |
| the game with all its trades | 1.1 | 1 |
| the city around the title scene | 0.6 to 1.3 | 3 to 6 |
| traffic, the view and opening it up | 0.5 | 1 to 2 |

**The opening picture.** The engine reads every script of the game before it draws anything. So the first autoload,
`start/boot.gd`, puts the picture up and has another thread do the reading. It and `start/opening_picture.gd` must not name another of the
game's classes, or that one is read first with all it names in turn; the `start` test looks for that. While the city is put together,
long loops call `Boot.breathe()`: at most every 40 ms it lets the window answer and draws the picture again. It costs nothing
once the title is there. `WAIT` in the output of `startup.mjs` says how long the window went without a
picture: 130 to 170 ms at a load of 5 to 12. `SLOW` names each wait over 200 ms.
The signals run ahead three at a time while the game opens (`Boot.hands`), and all at once in play. A new loop that takes longer than 100 ms at the start needs a call of its own.

**Cores left to others.** The engine takes a thread for every core and cannot be told otherwise once it runs. `Boot._leave_cores` gives some of
them a task that only waits at a gate, so that half of the cores work up to six, and three fewer than there are above that, twelve at
most. That holds from the very first start on, and until the game ends. What the engine does before the first line of ours still uses all of them.

**At the title** the game draws 60 pictures a second at most, and 15 while another window is in front.

**Prepared shaders.** The engine keeps what it has compiled in `shader_cache` in the game's data folder, and what the graphics driver has made
of it beside that in `vulkan` (on a Mac the system keeps that part itself). Both are on by default, in a finished build too. The folder is
`%APPDATA%\Godot\app_userdata\City Works Simulator` on Windows, `~/.local/share/godot/app_userdata/City Works Simulator` on Linux
and `~/Library/Application Support/Godot/app_userdata/City Works Simulator` on a Mac. A shader's code goes to the threads as
soon as a material with it exists. The main thread waits for a shader that isn't finished when the first thing that wears it is taken into the renderer's lists
(`_geometry_instance_add_surface_with_material_chain`), in the first picture after it was added, whether it can be seen or not. The first picture of
a whole city waits for all of them. So:

1. `shaders/ready` has one bare material for each shader that the front pages of both maps need. `Boot` has them made while the scripts are read, and
   goes on when the last is finished. Each material is parted from its shader at once: the next picture would wait for it. The sky's and the
   particles' come first, because the engine waits for those as soon as it gets their code.
2. The engine has a second set of kinds for every shader, for when the shine of things is drawn apart. Skin that light goes into
   (`SSS_STRENGTH`) needs it, and the first such thing in the city had 40 shaders made while everything stood still, on every preset. So only the presets that
   show it have `person_skin.gdshader`, and there an empty place with an effect that asks for the second set has it made with the first. **A shader that
   writes `SSS_STRENGTH` costs all of that again on the other presets.** Temporal smoothing and FSR 2 need the second set too.
3. The engine writes a shader into its cache when something wears it. The ones that a start has made and not shown are therefore worn for a moment, or
   the next start would make them again. After the first start on High that goes on for half a minute at the title, one at a time.
4. When there is a sky, it is drawn with nothing under it, one effect after another.
5. A camera that sees nothing has the pipelines made while the city is put together, and the view then opens from 10 m to its full depth,
   as something may still turn up that nobody could ask for before.
6. The engine prepares pipelines for one number of samples only: `msaa_3d` of the project as it starts, whatever the window is set to later. With another number
   all that work is for nothing, and each pipeline is made in the middle of a picture, in play as well. The project has none, as Low and Medium do.
   `Graphics.share` writes the number of the chosen preset into `user://start.cfg`, which the engine reads at the next start.
7. The first turn of the city and that of the crews are in different pictures, a few squares at a time come in, and physics does not
   catch up while the game opens.

The `ready` test goes to the front pages without a window and fails if a material there is not in the folder; it says how to add it. A new
shader file belongs there or in `shaders/ready/later`, which only the export looks at. With a window, `--most-wait=300` makes `startup.mjs` fail if the picture stood still for longer.

Godot can compile shaders during an export (`shader_baker/enabled`), but
not with `--headless`, which is how our builds are made: it then bakes nothing and doesn't say so.

At a load of about 100 the squares and signals around the player used to take 4 to 4.7 seconds, and take 2. The signals now run forward side by
side and are drawn side by side, and all the squares go in at once while somebody stands waiting for them. A jump
across the map gains from it in the same way.

The squares themselves are read in a few hundredths of a second, so there is nothing to gain by asking for them earlier.
A large building goes up in pieces of 3.5 milliseconds, and each piece has to be small for that to help. The longest frame
while the hospital goes up was 127 to 178 milliseconds and is now 54 to 94, without a window at a load of about 100. What
hides in a long piece is mostly a search through all the walls or lamps of the building for each thing in it: look only
at what is near. What is left is furniture and devices that are drawn for the first time, up to 90 milliseconds each at
that load.

The shapes of furniture, doors, shop goods and trucks are worked out in script, corner by corner (`Props.Parts`, `StockKit`,
`Solid`). Give each corner to the packed arrays by itself, with its type written down: a list made for every triangle costs
a quarter to two fifths of the time again.

Automated runs build a whole building in one frame; add `--patient` to measure what a player gets.

## Measuring

```
godot --path game -- --auto=perf --quality=0
node tools/perf.mjs low
```

It visits twenty-five places, each with its own hour, weather and seed, waits for everything to be there and watches for
ten seconds. The numbers go to the log and to `.tmp/perf/<label>.json`; `low`, `medium` and `high` are the labels unless
`--label=` says otherwise. A run takes about eight minutes, longer on High. `--quick=1` does three places in about one.

Those places are on the first map. For Mesa Quieta there is a list of cameras:
`godot --path game -- --auto=perf --map=mesaquieta --views=<repo>/tools/perf_views_mesa.json --quality=0 --label=mesa_low`.

| Option | |
|---|---|
| `--quality=0` to `3` | the preset, Low to Ultra. The names work too: `--quality=high` |
| `--only=mall,storm` | some of the places |
| `--seconds=30` | how long to watch |
| `--who=1` | which scripts take the time |
| `--draws=1` | which parts of the scene the draws and triangles belong to, by hiding them one after another |
| `--only=visit` | twenty-two buildings in turn, and what is held after each; `--held=1` says whose shapes they are, `--places=hotel,street` picks some |
| `--only=back` | the frames while a building goes up the first time and again; `--places=` says which |
| `--only=pictures` | how much video memory each graphics setting takes, by turning it off |
| `--only=trades` | goes to a job of each trade and watches there; `--places=tow,snow` picks trades, `--kinds=3` how many kinds of job each |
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

The cars, their drivers and the signals by themselves, without a window:

```
godot --headless --path game res://scenes/flow_bench.tscn -- --test --minutes=1
```

It plays the same five minutes of traffic every time and prints microseconds for a step of each part, with a number at
the end of each line made of where every car went. Work that is only meant to be faster leaves that number as it was, so
compare it before anything else. Compare with the commit that yours is really based on: one more kind of car on the
road makes every number another one.

Times mean little on a busy computer. Look at the load first, run before and after in turn more than once, and believe a
difference only when it is larger than the one between two runs of the same code.

## Shipping containers

Mesa Quieta has 80,000, up to 970 in a square. Each square draws its own at once, all sizes and paints, with the frame, the folds, the
lettering and the rust in the shader: 100 triangles each near by and 10 farther off. Only those within 13 m of you (8 m on Medium,
none on Low), 30 at most, have real folds and hinges (1,700 triangles), and they share one more draw (`game/scripts/world/containers.gd`).
In five views of its container yards that is 12 to 20% fewer triangles than the plain boxes of before on Low, but 3% more in the one
from far off, and 24 to 45% fewer on High.

## Hydrants

A hydrant is 326 triangles in Merrimack and 323 in Mesa Quieta, about 70 from afar, and one draw to a square like before. All makes,
colors and caps come out of one mesh by what each one is told (`hydrant_shape.gd`), so none of that costs a draw. On
Medium and High those within 14 and 22 metres of the eye are drawn once more in full, 5,200 and 3,900 triangles each, in one draw
for all of them, and their square leaves them out. Low never does. A color is worked out once, when its square comes in.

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
- A thing that sleeps while nobody is near must still show what another player does to it. Put a new line of a signal
  cabinet with the lamps, which are looked at four times a second; `smooth` checks this from across the street.
- Free what you make. The benchmark counts nodes that belong to nobody.
- Say what a feature costs when you propose it: run the benchmark before and after.
