# Design

How the game thinks, and where in the code to look. What is still missing is in [roadmap.md](roadmap.md).

## The idea

**The idea.** A signal is a machine with a reason for everything it does. The game lets the player find
the reason, with the tools a technician has.

**Simulation first.** The controller, the cabinet and the monitor are plain data stepped ten times a
second. What is drawn only reads them. That is why every signal near the player runs, why a test can run
every signal on the map, and why a fault behaves properly in ways nobody planned.

**Faults are physical.** A job breaks one thing: an output, a wire, a part, a value, a switch. The job
is done when the signal is right again, whichever way the player got there.

**Marking.** The signal trade's, which most of the others follow. Out of 100: safety 35, right repair 20, true cause 20, time 15, records 10. Reading the
monitor before resetting it, killing a circuit before touching it and putting cones out all count.
Good parts changed without need cost marks. A serious safety mistake caps the stars.

**Walk-through.** `coach.gd` holds, for each fault, the steps of the diagnosis in order. Each step tests the real
state of the signal and what the player has done, and the first one not done is shown. So it can be switched on in
the middle of a call, and it follows a player who goes their own way. It says what a reading means before it says
what to do about it. The lessons are practice calls with it switched on.

**Look.** A work zone: safety orange on asphalt gray. `ui.gd` holds the dark and the light palette, and every color in
them reads at 4.5 to 1 or better on all three surfaces. The accent, orange, marks the way on: the main button, what is
chosen, the walk-through and the ring around the next thing to touch. Amber is a clear yellow and is kept for warnings,
red for danger and green for what is right, so none of the three is ever decoration. Real things keep their real
colors: signs, lamps and vehicles, and blue for the police.

**Never by color alone.** What a color says is said by a letter, a shape or a word too. `Crew.marks()` takes a letter or
"ring" as its fourth value and `ribbons()` "dashes" or "thin" as its third, and the street map draws them.

**First steps.** `first_steps.gd` tells somebody new how to look, walk, find the calls, take one and drive there, on the card
of the walk-through. Each step ends when the player has done it, and any of it can be skipped. It is told once.

**The mark.** `CrewCoach.away` says whether somebody is still on the way to a place. Once there they have to go 35 % farther off
before they count as away again, so a step never flips at a line. `nearest` keeps its choice until another thing is 30 % nearer.
Write arrival and "the nearest one" with these two, never as a bare distance. A step with no place of its own points at the
work (`_work`) until they are close. `Hud.mark_place` puts the mark on the thing, or at the edge of the screen when it is out of
sight, and the mark slides when its place changes. `--auto=marks` walks in on a lesson and fails if the step flips.

**Keys, mouse and controller.** Everything listens for the actions of `Keys`, and what the player reads names them as
`{use}` or `{move}`, which `Keys.fill()` turns into the key that is set, or the button while a controller is in hand. `Pad`
hands a controller on as the keys and mouse moves it stands for, so a page or a machine needs nothing of its own for one.
What has no button is on the list the D-pad opens: a trade with its own group of keys is added to `Pad.OWN`. The extra
buttons of a mouse are keys that no keyboard has (`Keys.MICE`). `Letters` is the keyboard on the screen.

**Room in the view.** `Hud._arrange()` places what lies over the view, five times a second: the corner, the row of keys,
messages, captions and chat, clear of each other and of the middle, where what is looked at is told. A new card joins
the group `hud_corner`, `hud_low` or `hud_marks`, and `--auto=hour --only=hud` checks that nothing overlaps at any size.

## Signals

**Signals.** Mast arms are the rule. Span wire is for older signals and the outskirts, posts for small
downtown corners. Lefts are protected, flashing-arrow or doghouse by the road and its age.
In the first city about half the signals that have a phase for lefts give them a green arrow only: first where cars are
fast, the way across is wide, a bend or a crest hides who comes, people cross beside the turn or a railroad is close, and
then by the place itself, a share in every district (`tools/world/lefts.mjs`). One signal has one kind for all its phased
lefts. A map can name a side street whose lefts find too few gaps (`arrows`), and those get a phase of the same kind as the
others there. The plans give a left without gaps to go in a green for all who come (`want`), and `SignalSite.refit` fits a
save from before a signal changed its kind.

**Cabinets.** Four kinds: a large and a small NEMA cabinet, a 332 rack, and the tall rack of the Southwest. One set of parts
serves all; a table says where each goes. Makers' names are invented.

**School zones.** A post with a solar panel, a battery and one or two amber lights stands at each end of a school's street (`SchoolZones`).
The post itself knows nothing of schools (`SolarKit`), so other lights that run on their own power can use it.
`SchoolDays` works out weekends, holidays, early release and the bells from the number of the day alone, so all players have the same
without a word between them, and both ends flash by the one clock. Traffic slows for what drivers see: a way through a zone is slow while its own
beacon flashes, and at no other time. Drivers ease off well ahead of it. While children come and go, small groups of them walk and
cross near the school. They count toward the most people there may be.

**Hybrid beacons.** A pedestrian hybrid beacon is a `SignalSite` like any other, with its own round in the controller and its own watch in the
monitor (`Hybrid`): dark, flashing yellow, yellow, both reds with the walk, the reds in turn, dark. It is in `Signals.sites` but not in `Signals.corners`, which is
what everything asks that means a place where streets meet. `HybridDrivers` says how drivers and riders read it, with nothing left to chance: dark
means drive, at the steady reds they wait, at the reds in turn they stop first and go on when their way is clear. Beside a signal that runs in step with others it waits
until the cars from there have passed. People on foot press its real button and wait for its real walk; if none comes for a minute or two, they cross in a gap.
Calls to one are those of `Jobs`, with its cabinet and its parts. `HybridJobs` says which of them it can have, in whose words, and what the walk-through says
differently. Dark is how it rests, so a dead one is found only by somebody who presses, and no repair counts before a whole round has been seen. In a
storm those near a lost feeder go dark with the signals, but need no STOP signs and aren't on the list.

**Crossings in the middle of a block.** `Crossings` knows who waits and who is in the road, and for how long the lamps still flash. People and
players press, and drivers ask it. Out of a hundred drivers 62 stop for somebody at the curb where there are only signs, 30 where the lamps are dark and 90 while they flash;
all of them stop for who is in the road, if they still can. Nobody on foot steps out before the cars have stopped or there is a gap. On an island they look again. A queue leaves
the crosswalk free. The flash itself is in the shader of the lamps (`rapid.gdshader`), so a crossing at rest costs nothing, and one that flashes sets a
number twice. With less flashing asked for in Settings the lamps glow instead. In a company who runs the streets runs these too, and a press goes to them.

**Equipment.** A map picks its set (`equipment`, see [maps.md](maps.md#signal-hardware-by-region)). `SignalGear` puts the words of
the set in place where they are shown, so jobs, coach and guide are written once. A call that only one set can have is in
`SignalGear.KINDS`; ask `Jobs.kinds()`, not `Jobs.KINDS`, for all there are on this map.

**Wiring.** `wiring.gd` draws every wire in a cabinet as one mesh: square bends, each job's wires side by side,
bundles tied at even steps. The runs follow the layout table, so a new cabinet gets its wiring from its row there.

**Controllers.** `FrontPanel` is the shelf unit; `RackPanel` extends it and shares its fields, so both edit the
same program. A new model needs a menu table, `places()`, its pages, and a face in `cabinet_3d.gd`. Its spare is
a part of its own in `kit.gd`.

**Detection.** `tools/world/loops.mjs` picks what each signal finds cars with, by its age, street and district, and
cuts the loops and sensors into the road. `sensors.gd` draws the devices and decides what a broken one tells the
controller: a dead or dirty camera calls all the time, one that is knocked round or a sensor with a flat battery never
does. Traffic writes what is really there to `seen`, and only `Sensors.filter()` turns that into the call in `on`.
`detector_page.gd` is the screen on a card: the live picture, the radar plan, or the table of loops.

**A head start for the walk.** `ADV WALK` on the pedestrian page is a leading pedestrian interval: the walk comes on and the
cars beside it keep their red for that long (`Controller.lead_t`). None of the green is used up meanwhile, the time a plan has
to leave for the phase grows with it, and an engine or a train ends it at once. MUTCD, 11th edition, section 4I.06, has at
least 3 seconds for one. Where both ways of a street have one they wait for each other (`_paired`), or those who come the other
way would turn left into the walk. Some newer signals come with it set, by the map (docs/maps.md, "Walks ahead of the green").
A save keeps the value it was made with. `EXTEND` on the detector page keeps a green alive for a car that has left the detector and not yet
reached the stop line. It holds a green and never calls for one, as NTCIP 1202 has it.

**How a signal looks.** The tone mapper turns a light paler the brighter it is, so a lamp's colour depends on its energy: at
about 1 after the exposure red is still red, and at 4 every lamp is white. `Hardware.RED`, `YELLOW`, `GREEN` and `HAND` are
chosen for that, `lens.gdshader` sets the energy by the daylight, and the lamps of a rail crossing keep to the same. Raise an
energy only after a look at the color it gives. Housings, poles, visors and plates are rough (0.6 to 1.0) and hardly mirror
the sky; the lens has a visor before it, which its shader takes into account, and draws the inside of that visor too, so
that a lamp colors it at no cost. The border of a plate is `retro.gdshader`: a dull yellow that lights up at night only for
an eye close to the lamp that shines on it. Never give it an emission. Yellow housings and that border take the sun and near
street lamps through `softened` in `soft_sun.gdshaderinc`, or they bloom. A cabinet is bare metal (`brushed.gdshader`, which
mirrors the sky softly in upright streaks on every setting) or painted, as `Cabinet3D.skin_of` says.
`tools/signal_views.json` has the pictures for all of it.

**Lamps.** `LampKind` says what each lamp is: a bulb, or an LED module with its LEDs in rings, in rows, a few strong ones or
an even face. It follows from the signal's number and age and the map alone, so nothing of it is saved; only a lamp that has
become an LED since is, in `SignalSite.leds`. The lamps of a signal are mostly alike, with replaced ones among them. The lens
gets it as one number per lamp (`LampKind.pack`), with how its LEDs have failed. A module with some of its LEDs out has `bad` "few" or
"part" and still counts as lit, as the monitor measures voltage alone; `LampKind.first_to_go` picks which, so a small start found on an
inspection and the call it becomes are the same lamp, and `Career._fade` shows it growing before that. `Jobs.ORDERS` are the orders to change bulbs for LEDs; the shop puts the
modules on the truck and takes the rest back (`_hand_in`). A bulb follows its wire (`Filament`): it heats
fast, cools faster at first and then slowly, and is redder when it isn't hot. `SiteView` works that out per frame only while a
bulb near the camera changes; farther off, and on Low, it goes in tenths of a second. The lens has its own `light()`, which is
the engine's formula plus what the mirror behind a bulb sends back of a low sun. In `shots.gd`, "as", "gone" and "warm" show any
lamp.

**Road signs.** A road sign is a `SignBoard`: one mesh with one shared material, however much is on it. Its face comes out of
`textures/signs.png`, made from the drawings of the Federal Highway Administration; names, routes and numbers are set in
the road's own alphabets, which are in the same picture. No road sign has a `Label3D` or another font: `looks` fails on
one, and `looks-city` on a sign of any map that has no face. How the picture is made, and how to add a sign: [signs.md](signs.md).

**Signal heads.** `Housings` says what the hardware of a signal looks like, from its number and the map alone, so nothing is
saved. `years` is its age, within what goes with its lamps (`SignalSite.generation`); `paint` its color, one for all its
housings; and `casing` how the backs are cast, "round" (a ball behind each section), "grooved" or "faceted", and whether
its doors or visors have another paint than the body. `state` is one head's own wear: "new", "faded", "chalky", "chipped" or
"flaking", with about one head in forty changed since. `look` puts it all together for `Hardware.head`, and can be asked for
the same head as it was "new" or with something broken ("visor", "door", "crack", "tilt"). `Hardware._case` draws the backs, none
deeper than 155 mm: the pipe that holds a head before its arm (`Hardware.hanger`) stands right behind it. Two heads
on the same side of a pole that look opposite ways are held apart by `HeadMounts.beside`, and `looks_test` follows the sight
lines from every lane to every face, so that none is behind another head. A piece of the
shop asks for one in its seventh word: `head:ball3:black:none:cut::grooved`. Dull and flaking
paint is in `paint_wear.gdshaderinc`, by the color of the corners, for the three shaders of housings. What is drawn while
a kit has `Hardware.COAT` is that old. Paint goes from edges, seams and tops first and stays on the faces.

**New mast arms.** `MastWork` keeps what lasts in `SignalSite.masts` and how far a visit is in `raising`, `MastView` draws all
of it from those two, and `CraneTruck` is part of the signal's view, so other players see it. A new pole stands 1.2 m behind
the old one on a foundation of its own, and its arm is longer by as much: every head, sign and sensor stays where the plan has
it, and nothing the map build checked changes. `MastWork.apply` moves the poles in the plan of the signal and can put them back
to the last digit, for another career. `place` is where the new one goes and `was` where the old one stood: whoever looks a pole
up by its place should do it when it is needed, and not once at the start. While an arm is down its approach reads as a flashing
red (`stops`), and STOP signs stand there. A visit that is given up goes back to the old pole. The cones go round the bucket
truck and the crane together: `Truck.mate` is how much longer that makes them.

**Wind.** Heads on a span wire, their hangers, plates and lenses, the wire and the tether swing in the vertex shader
(`wind.gdshaderinc`), and no script moves any of them. `SiteView._spans` stamps each corner with where it hangs, the length
of its pendulum and its place in the swing (`Wind.hung`, `Wind.strung`), and joins it all into one mesh for each wire, so it
costs no draw. `Wind` sends one global value a frame: the way the wind blows, how hard, and the city's clock within ten
minutes, in which every swing fits a whole number of times, so all players see the same. The weather sets the strength
(`FORCE`). `Hardware.mat("yellow~")` is the hanging twin of a material; what does not hang keeps the plain one. Usables,
`head_at` and the bucket keep the place at rest, and a wire comes to rest while a player is within `Wind.NEAR` of one of its heads
(`held`). Another node that hangs from its own origin swings after one call of `Wind.swing`. `Wind.tilt` has the sums of the
shader for tests: change both. Steadier view keeps it at a breeze.

**One wire across.** Most span wire is a box on four poles. A few small junctions have a single wire from corner to corner
instead, on two (`across` in `network.mjs`): only where every approach has two lanes at most and no lefts on an arrow of their
own, and only if the MUTCD check finds no more wrong than with the box. Heads of two streets that come near each other then share a
hanger (`gather`), which the game sees from their place on the wire (`HeadMounts.cluster`). They stand round it without plates,
`HeadMounts.around` its middle, which `headAt` in `mutcd.mjs` allows for, and swing slower. `SignalSite.refit` fits careers from when
such a signal had four poles.

**The tether.** Just over half of the span wire signals have a thin second wire below the heads (`HeadMounts.tied`, `tether`). A flat
strap with holes goes from the foot of every head, sign and detector down to it and is clamped to it (`Hardware.strap`,
`tether_clamp`); a cluster has one, from its lower hub. Everything tied hangs from the same place as the wire over it with the same
drop, so it stays joined however hard it blows. A head that is down has no strap, and one that was hit hangs crooked from its pipe.
Old motion units hang on a long strap from the wire, beside the heads of their approach (`HeadMounts.eye_at`), and only stand on a pole
where there is no room. Where cars are fast a few of these signals have a radar on the wire instead of their loops: a panel on a pipe, with a strap
from its foot. Cameras never hang on a wire, for it moves: at such a signal they are on the poles that carry it. What sees the cars at a
signal is part of `SignalSite.lefts` where it has changed since a release, and `refit` then drops the cards and detectors of an
older save (`resensed`). `Sensors.tidy` puts every device where it is now and keeps what was wrong with it. A sign on a wire is a node of its own and takes the bounce of the wire through `Wind.swing_on_wire`.
`_joints` in `looks_test.gd` follows each of them from the wire to the tether through what is drawn, near by and from afar, and
through a storm.

**Frames and hung signs.** At a few of the signals on posts the heads of a corner are on one frame at the top, and those for
people on another below (`HeadMounts.framed`). They stand round the pole as they do round a hanger. Where turns on red are not
allowed at a signal on wires, the sign also hangs between two heads of that approach (`HeadMounts.sign_at`), at least 17 ft
up. Both follow from the map as it is and need no field of their own, but a map may ask for a frame with `framed`.

**Old signals in the Southwest.** Mesa Quieta has mast arms everywhere, but for a few places that its map names under `older`: one wire
across, or frames on posts. `older` in `network.mjs` puts them there only where the MUTCD check finds no more wrong than
with arms, and else the build stops. They keep their number, name, timing and tall cabinet, and `west: true` gives them the paint, lamps
and buttons of the region. `SignalSite.made_over` drops what a career from before knew about their arms.

**Drawing a signal again.** After a head is aimed or a part is changed, `Signals.rebuild` makes a new `SiteView` that takes over
the meshes of every pole and wire that would come out the same (`SiteView._again` compares what they are made from). So what
the drawing of a pole or a wire depends on has to be among the values bound to its plan.

**Pedestrian heads.** `HeadMounts` says what each hangs on: left or right of its pole between two pipes, before it, in a
clamp along its side, or on top of a pedestal. All the heads of a signal hang alike, by its number; where one would be in
the way of another head or its pipes it takes the nearest place that is free. On the hardware of the Southwest none hangs to
the left, where one-way signs stand. `SiteView.ped_at` is where each one is.
`Hardware.ped_head` builds the box and one plain face; `lens.gdshader` draws all that is on the face,
the lattice before some of them included. The number has the hand's place in `digits` and comes from
`SignalSite.count_shown`: dark unless the hand flashes, down to zero, and dark with its module. The hand and the walking
person come from the outlines in `WalkSymbols`, drawn after figure 4I-1 of the MUTCD, wherever the game shows them: the
hand on a button that takes a wave is cut from them, and the faces read `textures/symbols.png`. After a change to an outline run
`godot --headless --path game -s res://scripts/signals/walk_symbols_bake.gd`; the test `looks` fails while the two differ.

**Small parts.** What a kit has under a key with a `+` (bolts, bands, ears, elbows) is drawn near by only, and what it has
under one with a `-` takes its place farther off. `Hardware.surfaces` puts both into the surface of the plain key, as a
simpler version of it for the renderer, so neither is a draw of its own.

**Push buttons.** `PushButtons.at` says which button stands at a head, by the age of the signal, and
`SignalSite.button` is the one place that asks. `ButtonArt` draws them: each kind is one shared mesh with its sign, one
draw, and a plain one past 13 m. Two kinds speak: they tick once a second to be found and fast during the walk, and the
player reads "buzzing" where the arrow shakes. `ButtonVoices` plays the three nearest within 6 m, and the ticks are in
the loop itself. For a job that fits one, set `site.aps[head] = true` and emit `GameState.remake`: it is saved and
shared like other changes at a signal.

What they go by. MUTCD is the 11th edition, whose chapters 4I and 4K and section 2B.58 were read in a copy that is not the
government's own; PROWAG is the Access Board's text of 2023, and ADA its 2010 standards.

| | Figure | From |
| --- | --- | --- |
| Pressed at | 42 in up, 40 in the Southwest; no more than 48 in | MUTCD 4I.05, PROWAG R406.2, ADA 308.2.1 |
| Stands | within 5 ft of the crosswalk, 1.5 to 6 ft from the curb, 10 at most | MUTCD 4I.05, PROWAG R307.4 |
| Two on a corner | 10 ft apart; nearer, each needs words | MUTCD 4I.05, 4K.02, PROWAG R307.4.1 |
| Face and arrow | parallel to the crosswalk, along the way across, on the button itself | MUTCD 4I.05, 4K.04, PROWAG R307.5, R307.9 |
| Force | 5 lb at most, one hand, no grasping | MUTCD 4I.05, PROWAG R403.4, ADA 309.4 |
| Tick to find it by | 0.15 s at most, every second, heard 6 to 12 ft off | MUTCD 4K.04, PROWAG R307.8 |
| Walk | 8 to 10 ticks a second, mostly 880 Hz, and a shaking arrow, during the walk only | MUTCD 4K.03, PROWAG R308 |
| A walk that rests | heard for 7 s, and again after a press | MUTCD 4K.03 |
| Loudness | up to 5 dBA over the street | MUTCD 4K.03, PROWAG R308.4 |
| Lamp | from the press until the walk | MUTCD 4I.05 |
| Sign | R10-3a, 9 by 15 in, or R10-3, 9 by 12, at older signals; R10-3e, 9 by 15, at the others, which explains a head with a countdown; finger and arrow the way across | MUTCD 2B.58 |

Where the game departs from them:

- **No words yet.** A lamp on a button that speaks should come with a spoken "Wait" (MUTCD 4K.03, PROWAG R308.3.2.4). The
  lamp lights without it until the project's voice tools have recorded one. A corner whose buttons are too close together
  gets no button that speaks, for the same reason.
- **In flash they are silent**, as MUTCD 4K.04 has it. PROWAG R307.8.4 wants the tick to go on and a spoken message instead.
- **Loudness** follows day and night and does not listen to the street.
- **No long press.** There is no extra time to cross and no beacon from the far side (MUTCD 4K.05), so there is no R10-32P sign.
- **A wave** works like a press. Its sign is the usual one, because the federal signs have none for a wave; the hand and the
  waves are on the button itself.
- **Not everywhere.** PROWAG asks for one that speaks wherever a signal is new or rebuilt. Here some new ones still have a
  plain button, so that there is something left to put in.

**What the meter says about a button.** The cabinet puts a small DC voltage on the wire and a press pulls it down.

| | At the button, at rest and pressed | At the terminal in the cabinet |
| --- | --- | --- |
| Good | up, down | up, down |
| Bad contact | up, up | up, up |
| Broken wire | none, none | up, up |
| Stuck in | down, down | down, down |

"Up" is 20 volts in a rack cabinet and 24 in a shelf cabinet, and below 8 is a press. The rack's figures are those of the DC
isolator in Caltrans' equipment specification of 2020 (TEES 5.4: 20 volts, give or take 4, a call below 8 and none above 12). Those
of the shelf cabinet are what is usual in the United States and not read in the NEMA standard itself. In the game the buttons of a
phase share one circuit, and a broken wire is always broken at the button, where the splice kit mends it.

**What fails in a walk signal.** Hand, walking person and numbers are one module. One half can go dark, the numbers can go dark, or
the numbers can reach zero while the hand still flashes. The numbers are meant to tell the seconds left until the hand stops
flashing (MUTCD 4I.04). The same section knows of countdowns that time themselves apart from the controller, and in the game all
of them do. So a countdown that runs out early is either the controller's time to cross, which DATABASE CHECK lists when it is too
short, or the module. The game's bad one runs out two fifths of the time to cross too early, and at least 3 seconds.

**What fails in flash.** Flash goes round the load switches: the flasher feeds red or yellow over the same field wires. So a
green wire on ground holds in flash and trips the breaker when its street has its turn, a red one trips in flash too, and half
a dead flasher shows only in flash. A flash transfer relay carries two channels: burned on its normal side it takes the red of
both at once (RED FAIL on a pair), burned on its flash side the pair is dark only in flash, and pulled out it does both.

**Places that are no signals** (`roadside.gd`). A signal technician is also sent to flashers over STOP signs and to school beacons.
`Jobs`, `Coach`, `Keeper`, `Party`, the map and the dispatcher ask `Roadside`, which passes the question to the jobs of that sort of
place: `FlasherJobs` or `SchoolJobs`. What such a class has to answer is written at the top of `roadside.gd`. For a new sort, as a flashing
crossing, write one more and put it in `sorts()`.

**Trouble with a school beacon** (`school_jobs.gd`). What is wrong with a post is in `SolarPost.state`, between what its owner wants
(`wanted`) and what drivers see (`flashing`), so traffic follows without knowing of faults. Battery, panel, controller, lamps and the
switch belong to the kit. `clock`, `plan` and `year` belong to `SchoolZones`, which works out from them what a post takes the time and
the day for. A call is about one end of a zone, but calls about the schedule end only when both have been looked at. `SolarBox` is what
can be touched, and is there only while somebody is within 45 m.

**Trouble with a light on a STOP sign** (`stop_jobs.gd`). The same kit as a school beacon's: `state` of its post, `SolarBox` to work at,
with the box at half the size up by the panel (`SolarKit.box_frame`). A post is one mesh until somebody is near or something is wrong
with it (`SolarPost._come_apart`). The sign itself is part of the city: while its post is knocked round, it is hidden and a copy turns with the
post. Only a sign with nothing else on its post can be. Traffic looks at none of it.

**Trouble with the lights of a crossing** (`crossing_jobs.gd`, `CrossingEnds`). Each post of a crossing with rapid beacons is a place of its own,
and one call is about all of them. The state of a post is kept while it isn't drawn. The posts talk by radio: `Crossings.press` with the place where it was
pressed sets off all posts on that channel (`_set_off`), a stuck button does so again and again, and a post without power, or on another
channel, stays dark. `Walk.shows` says whether drivers see any of it: if not, only as many stop as for a dark one. Those with a
hybrid beacon aren't among them.

**Trouble with a flasher over STOP signs** (`flasher_jobs.gd`). A technician can be sent to a `Beacon` as to a signal: `site` of a job in
`Jobs` is either. `Beacon.state` holds what is not as it was hung and nothing else: the flasher unit, hangers that have been turned,
lamps that failed (`dead`, `part`, `out`), those changed for LEDs, and the open door. What a lamp is and how its LEDs go is `LampKind`'s, as at a signal.
On a wire each hanger swings by `Wind.swing`; under an arm none does. Only `Beacons.put` and `change` write it, everybody in the city shares it as the table `signal.flashers`, and it is
saved with what else a technician left changed. A circuit can be dead or stuck on. Traffic never looks at any of it: the STOP signs decide.

**A tired supply** (`supply.bad.tired`) sags while the signal runs and recovers in flash. The monitor trips under 20 V and lets
go over 22 V, so it goes in and out of flash with nobody touching it, and only the monitor's stored faults and a patient meter
show why. The meter also reads a load switch's inputs, where near 0 V is a call, and the controller voltage monitor's line.

**A call that is done** is one with the fault mended and nothing harmful left behind. `Jobs.left_wrong()` looks at the
controller once the fault itself is gone: timing under the minimums, a phase on OMIT, or a mode that ignores the day plan.
The report offers causes that look alike from the street and could happen at that signal (`Jobs.ALIKE`, `Jobs.suits`).

**Preemption.** `Controller.pre` is the through phase held now, whoever asked. A fire engine (`fire.gd`) lights the
detector on a mast arm (`SignalSite.evp_seen`); the call passes through the card in the cabinet. A walk may be cut for
it, the time to finish crossing may not, and a call over two minutes is dropped, a test call from the front panel too. A train outranks it: `_rail()` goes
from CLEAR_TRACK (a green off the track for `rail_green` seconds) to TRAIN_DWELL (only what does not cross the track)
and back. If the other direction went first and the left turn off the track was passed by, everything is cleared and
that side starts again, or its queue would be left on the rails.

**Priority.** A late bus is not a fire engine. `SignalSite.tsp_seen` asks and `Controller._priority()` gives: a green that
is over by its own timing may stay up to `TSP_HOLD` seconds more, and what stands in the way ends once it has had its
least green, with nobody left in the road. No phase is left out, no walk, yellow or red is touched, and after it the
signal runs as always for `TSP_REST` seconds. Preemption, a train and manual control all come first.

**The railroad.** `railway.gd` runs the trains and each crossing's lights, bell and gates. The signal is told 38 seconds
ahead, the lights start at 30. `Signals._tie` pairs a crossing with the signal its queue would reach. The circuit is
closed with no train, so a broken one looks like a train. Drivers stop for the lights; about one in seven will
otherwise stop on the track, and with too short a track green that ends as it would.

**Timing studies.** `corridor.gd` finds each street of coordinated signals and does the arithmetic of plans: windows,
bands, fair splits. `corridor_sim.gd` runs a street on a worker thread with the real `Controller` and the real
programs, so a plan that works on paper works in the road. `projects.gd` is the study itself. A plan that is loaded
goes on file in `SignalSite.filed`, so it outlives a repair.

**Storms.** `storms.gd` takes a feeder down and every signal on it with it: `Cabinet.utility` goes false, and what the
cabinet does then follows from its battery, the generator and the transfer switch (`Cabinet.source()`). Street lights
and windows inside the circle go out through two shader globals. The score is the number of drivers who met a dead
signal, against the number who would have with nobody there.

## Traffic and the city

**World.** Generated ahead of time, stored in 200 m squares, read on worker threads around the player. How the lanes run
is stored by the square kilometer (`streets.gd`): ask `Streets.lane` and `Streets.way`, which wait for the file if they must.
At the edge of the map a position is only good to half a millimetre. Lettering and other thin layers
must stand off more than that.

**What things are made of.** Paint is no metal: painted steel has 0 metal and a roughness of 0.5 to 0.6, bare zinc about half
metal, chrome and stainless steel nearly all. Shine belongs to glass, water, glazed china and polished metal. Whatever stands in
the map many times over is one surface in `flat.gdshader`, and the roughness of a corner also says what it is made of: `made` in
`tools/world/mesh.mjs` gives a color its material (zinc, wood, shingles). Signs, road paint and the bands of cones and drums shine back only at whoever sits
behind the lamp (`sheeting.gdshaderinc`), and never more than lets one read them, however many lamps are on them; nothing of them glows by
itself. All headlights come from `Headlamps.lit`. `tools/polish_views.json` has the pictures for it.

**Driving.** A car's nose follows its lane, its front axle follows the nose and its rear axle is drawn along behind. So it
turns only as it rolls. Moving over is an offset from the lane that changes only while it rolls, too.

**Drawing cars.** `car_view.gd` draws every car, driving or parked. Near the eye it is the real mesh, with a copy in one
piece for its shadow; farther off it is `Vehicles.plain`, the same shape with its corners pulled together on a grid. A new
kind of car needs nothing more than its real mesh. Squares of the map far from the player come in blocks of sixteen.

**Crashes.** `crashes.gd` finds two cars, or a car and a pole, that are already placed to meet, and has the
driver not react. At the moment of contact each becomes a `Wreck`, a rigid body, so what follows is physics: a car
pushed into a third takes it along, and a pole falls because it was hit. The chance goes up sixfold where a signal
is not in normal operation and threefold where its clearances are too short.

**An officer's hand.** `Officer` holds one word for each approach of a junction (stop, go, or go with the lefts held)
and stands in `Traffic.officers` while somebody directs. Drivers, cyclists and walkers ask it before the signal, out to
as far as the officer can be made out: 230 feet with a vest by day, 46 in the dark without a light. Nothing keeps two
streets apart but the officer. It counts what drivers lose, near misses and crashes, and with `brain` on it runs the
junction itself, which is how the dispatcher's officer works. `HandPost` is the same for a paddle or a crossing.

## The working day

**The working life.** `career.gd` keeps the calendar in minutes since the first Monday, the 28 signals of the district
with how worn each is, orders, overtime and nights on call. A worn signal grows a small fault (`FLAWS`) that nothing
reports. An inspection (`Jobs.active.kind == "inspect"`) puts it there to be found; missed, it comes back as a call.
It is saved with the rest in `career.json`, and does nothing in practice.

**Free roam.** `RoamCrew` (`roam/roam_crew.gd`) stands where a trade would, with no calls and with `practice` always on, so
every rule for practice and for "another trade is at work" holds: nothing is saved, and there is no fuel, food, storm duty or
end of the day. `game.crews` leaves it out, `game.roaming` asks for it, and `GameState.trade` keeps the career the front page
goes on with. It is for one player.

**The small map.** `Minimap` (`ui/minimap.gd`) shows the way to `game.spot` of the job in hand. `Wayfinder` finds it with
`TransitNet.way`, the search the buses use, on another thread, when a call is taken and when the player leaves the way. At the
wheel of a bus it shows `BusTrade.path` and says `next_turn`, so it can't differ from the run sheet. The streets are one mesh
that is made again every few blocks. `Hud._place_map` finds room for it over the keys at the right.
The line above it says where the player is (`Whereabouts`): a junction, the nearest address or the street and the next one that
crosses it. A house has the number that `TrashRoute.number_` gives it, so the garbage rounds and this line agree.

**The signal shop.** A working day of the signal trade starts and ends there (`shop_day.gd`); practice, lessons and tests
start at a signal (`ShopDay.from_shop` is false). The shop has stock of its own, `shelf`, apart from the truck's
`Kit.stock`: morning deliveries go there and a courier's go to the truck. The test bench (`test_bench.gd`) is a real
`SignalSite` and `Cabinet3D` copied from one in the street, with made-up traffic. A part keeps its fault when it is put
in a socket, so the bench shows what the street did.

**Saving.** `Saves` keeps the files: each is written beside the old one on another thread, read back, and then takes its
place, and the one before stays as `.old`. `Saves.open` finds the newest copy that can be read, brings an older version
up to date (`VERSION`, one step per version in `migrate`) and refuses a newer one, which is then never written over.
`VERSION` counts the format and goes up when an older game could not read a new save, or a new game an old one as it is;
a key that is only added needs neither. `by` beside it is the version of the game that wrote the save, which the front page
names when it refuses one. When calls can't be brought back, because the city was built anew or a call no longer exists,
the player is told once they are back at work (`Keeper.CHANGED`, `Keeper.LOST`).
`Keeper` decides when: after an order, a purchase, a call taken or given up, every two and a half minutes, and when the
player leaves the window or closes the game; `Game.save_now()` does it at once. It also saves what all trades share: the
calls on the list, the parts in the bag and the hands, and where the truck and the bicycle stand. A call in hand
is saved as far as it has got in every trade, and the dispatcher's board with every open call on it
(`DispatchBoard.resume`). Only a crash whose cars are still sliding starts the call over.
In a company, whoever keeps the books of a trade goes on with their call, on any computer: the host has the save. A call that
a helper leaves goes back on the keeper's list and starts over (`Keeper.back_on_list`), and so does the keeper's own when
they leave and a helper takes the books over (`Keeper.take_over`). The
trade writes it down with `pack_job` and, once `built` says the scene stands, does it again with `unpack_job`; whatever
was moving or in the hands comes back at rest. When something that was done is not done afterwards, or the trade has no
`pack_job` of its own, the call goes back on top of the list with its parts back in the truck, and starts over.
Scenes that are built by chance are built from the same dice again (`Crew.same_dice`), so only what has changed in them is
written down. A signal too is saved as what differs from the day it was built (`Share.apart`), and so is every signal
that was left changed with no job there (`Jobs.left`).
A trade adds its own with `_more` and `_bring_back`. What a sanitation truck has in it stays in that truck when another
is taken, until the night shift empties it. A test writes to memory (`Saves.away`) or to a folder of its own
(`Saves.folder`); `Saves` itself refuses to write a player's folder in one.

**Needs.** `needs.gd` holds water, food and energy as plain numbers, stepped by the minute from how hard the technician
works, the heat and the hour. `upkeep.gd` ties it to the player without knowing the trade: it reads the clock and how
they move, and sets two numbers on the player, how fast they run and how long handwork takes. Being low is told first,
shows later and never stops a job or costs marks. A break moves the clock but not the time on the call. The wallet is
the technician's own and is no part of the shop's account. Each player keeps theirs in `needs.json` on their own
computer. Practice and test runs have none of it unless a test sets `Upkeep.forced`.

**Fuel.** `fuel.gd` holds one tank as plain numbers: what a mile, an idle hour and running machinery take, the wrong
fuel, prices and help. `fueling.gd` looks at the truck twice a second and works every frame only while a nozzle is out.
It works out the kind of tank from the truck's class; a new kind of truck names its line of `Fuel.TANKS` in
`Truck.burns`. `Truck.dry` takes the gas pedal away and nothing else, so the truck still rolls, steers and brakes.
Machinery never takes the last 4%, so nobody is left up in a bucket. `fuel_station.gd` draws the forecourt, and the
pump in each yard, as one mesh, with the nozzles apart so that they can be taken. Levels are kept per trade in
`fuel_<trade>_career.json`, with the host's in a shared company. Practice and test runs have none of it unless a test
sets `Fueling.forced`.

The figures are what such vehicles commonly take, for a city that is a few miles across. Relaxed counts each mile and
hour three times, Realistic six times: a full bucket truck goes 107 miles or 53. An electric one is in kilowatt hours.

| Vehicle | Takes | Tank, gal | Miles a gallon | Gal an hour, idling | With its machinery | Filler |
|---|---|---|---|---|---|---|
| Van | gas | 26 | 13 | 0.5 | 0.5 | right |
| Electric van | electric | 105 | 1.9 | 1.5 | 1.5 | right |
| Cruiser | gas | 19 | 15 | 0.5 | 0.5 | left |
| Ambulance | diesel | 40 | 9 | 0.8 | 0.8 | left |
| Bucket truck | diesel | 40 | 8 | 0.8 | 1.8 | left |
| Tow truck | diesel | 50 | 8 | 0.8 | 1.6 | right |
| Patch truck | diesel | 50 | 7 | 0.9 | 1.4 | right |
| Traffic control truck | diesel | 50 | 8 | 0.9 | 1.2 | right |
| Plow | diesel | 70 | 5 | 1 | 1.6 | left |
| Street sweeper | diesel | 50 | 5 | 1 | 2.4 | right |
| Vacuum truck | diesel | 50 | 5 | 1 | 2.6 | right |
| Garbage truck | diesel | 70 | 3.8 | 1 | 2.6 | right |
| Fire engine | diesel | 65 | 4.5 | 1.2 | 7 | left |
| Bus | diesel | 120 | 4.5 | 1.1 | 1.1 | right |

A gallon of gasoline is about $3.29 and of diesel $3.89, up to 18 cents either way by station, and a kilowatt hour is
$0.44. Relaxed pays 60% of that. Fuel brought out costs $95 more than what is in it, a tank drained before the engine was
started $160, and after $320. The metro operator and the dispatcher don't drive for a living: their van needs none.

**Cars at the pumps.** `fuel_guests.gd` stands in each station that is built, so only near a player, and looks round four
times a second. Up to three of the traffic's own cars turn in there. Each stays one of the traffic's cars, on a way across
the lot made like a way across a junction, so braking, drawing and what other players see need nothing new. The hooks in
`traffic.gd` are the way's `hold` (where along it to wait), `enter` (where in the lane it comes back) and `off` (parked, so
its lights are out). While one is turning in or out, `game.gd` gives the street its outline as something in the way.

**Bicycles and cars that turn.** `Cyclists._where` works out once, for a car's way, a rider's way and a length, the stretch of
each on which they could touch, with the axles drawn along as `Traffic._place` does it, so the tail of a bus counts. `in_way`
holds a car while a rider can be there before it is through, and lets it go when their back wheel is past. `_clear` is the same
the other way round. Riders take a bend at 2.6 m/s² to the side at most (a lean of 15 degrees), slower only where it bends, and
start at `PUSH`, which fades toward their pace: about 0.76 m/s² on the way up for a plain bicycle and 0.95 for an electric one,
averages reported from measurements. AASHTO's guide counts on 0.5 to 1.0 when it times a green.
A player's bicycle has no way to look up, so `_guest_in` goes by the line it is on and when each would get to where they meet.
A car that is out in the other lane to go by one rider needs the street for the next one as well (`_given`), or it goes in behind.
`bike_flow_test.tscn` checks it on the smallest and the largest junction of a map, and `--only=bench` measures it.

**The work bicycle.** `work_bike.gd` is power on the pedals against drag, rolling and the slope; the bars turn only as
far as a rider would lean. It feels for the ground under each wheel and just ahead, so a curb is ridden up and stairs
are a wall. `bikes.gd` keeps it and puts whoever rides one, here or in another player's game, among the guests of
`cyclists.gd`, where cars and detectors look. `bike_bag.gd` holds what fits in the bag (`SIZES`) and which calls need
no more than that (`LIGHT`): a new small part or call goes in there.

## The other trades

**Parking enforcement.** `curb_rules.gd` reads `parking.json` and says what a car does wrong at a moment: it is plain data and
is tested without a city. `curb_deal.gd` fills a block for a job. It takes the cars the map has there, gives each a plate and
a story, and puts in the ones to find: a meter that ran out, a car that stayed past the limit, one on a hydrant. It also puts in
some that only look wrong: paid by phone, driven away and back, a hair outside the hydrant's 10 ft. `curb_street.gd` hides the
map's cars on that block and has `CarView` draw the others with the traffic, so they cost what parked cars cost. They have a
body only within 60 m. With no officer at work it does nothing.

A ticket stands when it is true and can be proved: the plate, a picture, the sign for that spot (read, or in the picture), and
what the case needs. For a time limit that is a mark on the tire, seen again when the time is up. The plate alone does not
prove that a car stayed. A ticket on a car that was in the right costs more than one that was missed. Where a sign cannot be
read, its rule does not hold.

Rain, storm or snow calls sweeping off, by the same rule for the sweeper and the officer (`ParkingTrade.off`). Then the cleaning
sign gives no tickets, the head of the Jobs page says so, and a cleaning round can be filed as it is. All other rules hold. This
way nobody pays for being in the way of a sweeper that does not come. The fines are made up.

While no player is an officer, the city has one of its own (`curb_warden.gd`). Now and then they walk a block near the player, by
the same rules, and first where a sweeper is due. Their way is a list of stops, and where they are follows from the clock, so a
company needs to be told only once.

**Work zones.** `zone_plan.gd` is the manual as numbers: for a street's class and speed it gives every sign and cone of a
closure, and `judge` measures what really stands against the same numbers. `ZoneSite` puts it in the street. A lane that both
ways share, or a shift, is a `FlagZone`: one rule for each of the two lanes says where cars stop, where they swing over
and where they are clear, and `Traffic` looks a rule up by lane. With no zone out that is one check for each car. Any
trade can lay a `ZoneSite`, as paving does, and `ZoneCrew.request` asks for one to be set out as a job; now and then the
crew's list has one for a call the water, power or cell trade has open. A closed sidewalk goes into `Traffic.walks`, and
`Pedestrians` choose a way over the crosswalk instead.

Things are set down by eye. With the walk-through on, `WorkZone.show_marks` stands a see-through copy of the thing on each
mark, and what is set down within 1 m of one (1.6 m for the road crew and the tow truck) goes there and turns the right way.
With it off, the work zone crew's things stay where they are put and `ZonePlan.judge` measures them. Either way
`WorkZone.toward` says which way to move one that is too far off. A closed sidewalk is closed over its whole width (MUTCD
Part 6, TA-28): `ZonePlan.gates` is how many barricades that takes, and no more than 16 inches may stay open beside them.
The sign at each corner is measured by its feet. `ZoneWalk.fit` puts it behind the real curb, which `parking.json` has every
10 m (streets swing out for turn lanes, so the class of a street isn't enough), past the ramp, in the middle of the strip beside
the walk. Downtown has no strip: there it stands on the walk right behind the curb, and at least 48 inches stay free beside it
(PROWAG R302.2). It moves along a little for a light or a drive, and a sidewalk with no free place at a corner gets no job.

**Cones round the bucket truck.** `BucketZone` lays them from where the truck stands, for every trade that uses the row. It looks
at each lane and each way across the junction within reach of the truck (and of an open hole), and tries what costs traffic
least: nothing but the shoulder, then lanes led past it, then a closed turn lane or a closed lane with another beside it, then
one lane that both directions share, by turns on a quiet street and with flaggers on others. In a junction, ways
straight across are led round the truck where there is pavement for it, and only turns that it is in the way of are closed. A
lane is never led with less than 10 feet between its edges. When no lane is left, nothing is closed and the player is told to park
closer to the curb. `Traffic.lay_way` bends or shuts a lane or a way across, so cars follow it like any other and nothing is
worked out while they drive. No cone is put down where an open lane runs or where a bus sweeps round a corner. Each waits until
nobody has to drive over its place any more. A crosswalk with the truck in it is closed with a barricade at each end.

Nobody drives under the bucket either. `Truck._goes_over` asks `BucketZone.keeps_clear` when the bucket is sent somewhere, or has
been steered a meter and a half, and lays everything out anew when an open lane runs under it or the boom. It goes by where
the bucket really is and not by how far the boom could reach, so a job at the curb closes no more than the truck does. A way
straight on may then take the place of a second one the other way. Two directions can share a lane in a street, but not across
a junction with its signal running: there a direction has to turn off, and the player is told. Where one would have no way at
all, the cones stay as they are for the truck alone and the player is told to park elsewhere. What was closed for the bucket
stays closed until the cones are picked up. Where the game brings the truck, and where the walk-through sends the player,
`BucketSpot` lays the zone out in thought at one place after another and takes the nearest where no car goes under the bucket.

**One way at a time.** A shared lane belongs to one direction. `FlagZone.Rule.enter` is asked in the step that moves a car over
the line, and says no while anybody from the other side is still in there, so it holds however long a step is. Going around
what stands in a lane works the same way without a zone: whoever has to cross the middle of the street, past a wreck, a
parked truck or a bicycle, first takes that stretch with `Traffic.take`, and those who come the other way stop before it.
After a while it is their turn. With nobody over the line there is nothing to look up. At a junction, one who has started
(`Car.goes`) goes before one who hasn't. `LaneWatch` checks all of it by the boxes of the cars.

**Towing.** The wrecks are the crash's own rigid bodies. `Casualty` gives each four wheels that roll, are locked, are
flat or stand on skates, and `TowWinch` is a stiff rope to a hook point: what it takes to move a car follows from the
wheels, the slope and the mud. On the bed only tires, rope and tight straps hold it. `TowService` sends the city's own
truck to a crash a minute or two after the police, and the lanes open as each car goes; `request_tow(at)` sends it now.

**Parked cars.** They belong to the map. `World.clear_parked` takes them out of a strip until that part of the city is
loaded again, and only the scene of a tow may call it: for the strip between the casualty and the truck. A trade that has
a parked car as its job adds a callable to `World.keeps`, which says of a place whether the car there is its own; that car
is never taken. Whoever hides one does it through `World._move`, or its simple version is still seen from far off.

**Fire, police and medic.** `RightOfWay` is a siren to the other drivers: a car that is not there, in the lane the
engine, ambulance or patrol car is in, so whoever is ahead pulls over. The siren of another player goes over the network
and does the same where their streets are run. What can only be done while wrecked cars are there costs marks when it was
left out, but never keeps a report from being filed after the tow. The crash report works out from each skid the least
speed it takes, `S = sqrt(30 d f)` in mph and feet, as crash investigators do; `f` is the game's own round number for a
dry, wet or snowy road. A medic's marks leave out the time lost to dark signals, and ask for what cannot wait
(`MedicKit.AT_ONCE`) before the questions. A hydrant can be flushed before the line goes on, which shows a dead one.

**Winter.** Only a snow job brings it: `Winter` is idle otherwise, its hooks in traffic, crashes and the shaders unset.
`snow_field.gd` keeps loose snow, packed snow, ice, melt water and salt for each strip and five metres of a street.
Only streets near the player or already worked on have cells. Every other street is read off a few sample streets that
nobody plows, by how many cars it has, and the marking compares with those too. A storm runs ten times as fast as the
clock. `snow_sheet.gd` draws it from a small picture of the cells. Where a turn lane opens, the lanes swing out;
`straight` and `real` convert between the road as it is and the strips.

**Sweeping.** `dirt_field.gd` keeps what lies along a curb: four strips and two metres to a cell, one byte for the dirt and one
for how wet the road is. Only the streets of a job have any, and how they looked before is worked out from their number, so
saves and other players only need the bytes. `dirt_sheet.gd` draws a film and the scraps on it from those same bytes, two draws
to 60 m of curb, near the player only. `sweep_route.gd` gives the line of the truck, which swings out round the cars left
on a posted day; `dirt_work.gd` takes the other parked cars of the map away for the length of the job. The gutter is picked up by
the broom and the rest by the head, and each less the faster the truck goes.

**Storm work.** `storm_work.gd` is the part done on foot by the same crew: blocked drains, a flooded street, a spill. How far
each of them is stands in the job as plain numbers, and what lies in the street is built from those, so a save or another
player needs nothing else. The drains are the ones the map has. A street floods if its lane runs down to a low point between
two junctions. An end counts as closed with both its barricades up; its lanes then go into `Traffic.closed`, and drivers
choose another way. `flood_pond.gd` lays the water on the ground there is, at one level, and it falls by being lowered. The mud
it leaves is dirt like any other, on a part of the street. A flooded street and a blocked drain also ring in at the dispatch desk while it is wet, and go to Sweeper 1 or 2.

Blocked drains are done with the vacuum truck (`vac_truck.gd`, a sweeper by its class and `vac_body.gd` by its looks). It takes
the place of the sweeper when such a job is taken, each keeps what is in its tanks, and the sweeper comes back with the next job.
Its boom follows the tube in the player's hands, always round over the curb, and it does not drive until the boom is back in its
rest. The last drain of a row has its pipe blocked as well, which takes the jetting hose and water.

**The small sweeper** (`compact_truck.gd`, `compact_body.gd`) comes out the same way for bike lanes, alleys and plazas. It is 1.3 m wide
on a wheelbase of its own, and what a `RoadTruck` has otherwise is a handful of its variables: axles, tyre, track, top speed, where
the driver sits. A bike lane is swept where the map's riders keep to, so the curb is right on streets that were widened for it, for the
big sweeper too, which is never sent behind posts. Alleys are edges of the class `alley`. A plaza is laid out in rows: each is a line
with two sides, numbered on from where the streets end, 64 to a place, so routes, saves and other players treat it as a street.
A map names one with `"plaza": [x, z, x, z]` on a place, from its corner. Without that it is a large paved court of the building's
plan, less what stands on it. A kind of job that a city has no place for is not offered there.

**Water for a sweeper.** The tank lasts about a mile of curb, and sweeping dry is possible but raises dust and costs marks.
`hydrant_fill.gd` is the other way to fill up besides the yard: `pick` finds a hydrant a truck can stand beside, and the steps are
"called", "fitting" (the meter and the backflow preventer), "hook", "filling", "closing" and "unhook". Where it is follows from
plain numbers in the job, so a save resumes in the middle of it. Somebody in the water trade is asked first, through the tables
`sweep.asks` and `sweep.helps`: they put the fittings on and turn the hydrant a quarter at a time. Without one a crew comes by itself.
`DirtField.curb_of` says how far the curb is from the middle of a street, with the parking that ends before a turn lane.

**Days without sweeping.** `sweep_days.gd` says whether anybody sweeps in this weather (`off`, `sweeping`, `why`), which curbs are due
(`today`, `due`, `on_sign`) and whether a parked car is in the way of it (`blocks`, `curb_at`). It needs no job, and parking enforcement
asks there too, so nobody is ticketed on a day that is called off. The day of a street follows from its name, so its signs say the same to
everybody. In rain and snow `SweepCrew.suits` leaves the routes off the list and `notice` says why; open drains, flooded streets and the
sweeper itself (`yard_work.gd`: washing it out, new brooms, looking it over) are what is left. A drizzle stops nobody, and nobody
needs water in it. A route that the rain catches can be called off, and what was swept is paid.
Snow is part of the forecast while somebody plows or sweeps (`Winter.may`, `come`): the same winter as a plow job has, until the next
change in the weather. A plow job that begins puts its own in place of it.

**Getting out.** `Truck.foot_at()` finds the nearest free ground beside the door: the driver's side first, then farther back, then
the other side. It takes no place in a wall, in a car or where one will be within two seconds. With no room at all the driver stays in.

**Fire.** The fire is the building's own (`life/fire_sim.gd`), whoever fights it: each room has its burning square metres,
a hot layer of smoke that comes down from the ceiling, and doors that hold it or let it by. `engine_company.gd` only lights
it, a little before the call, and keeps the city's own engines away. The sprinklers are the ones the life safety technician
looks after, so a valve left shut makes a bigger fire. `engine_pump.gd` turns pressure into flow: friction goes by the square
of the flow, a tank lasts five minutes on one line, and a hydrant gives what `water_net.gd` says it gives, which may be
nothing. A stream has a strength from its flow, and fog cools the smoke more than it wets the fuel. Air, pump, car fire and
marks are plain numbers and are tested without the city. Nobody dies in the game: people are brought out, and a player who
runs out of air is pulled out by their partner. Marks are the signal trade's: 35, 20, 20, 15 and 10.

**Patients.** `patient.gd` is a person as plain numbers, stepped once a second. One hidden number says how bad the trouble
is, from 0 to 1: it grows by itself, a right treatment brings it down after a while and a wrong one pushes it up. Heart
rate, pressure, oxygen, sugar and the rest follow it a little behind, so nothing is scripted and measuring twice shows
what a treatment did. `medic_kit.gd` has the conditions, treatments, answers and standing orders as tables. Marks: 35 for
safety, 20 for the right treatment and nothing else, 20 for the diagnosis, 15 for time and 10 for the record. Patients are
invented adults, nothing graphic is shown or told, and nobody dies: a heart that does not start again is handed over with
"resuscitation continues at the hospital". The other ambulances are `ems_runs.gd`, the fire engines' driving with
another vehicle; anything can ask for one with `game.medic.request_ambulance(at, nature)`.

**Buses.** `transit_net.gd` holds routes and stops as streets and directions, and `run_sheet.gd` one trip: its times, what
happened at each stop and the marks. Neither knows of a bus, so a train could run on them. `bus_systems.gd` is the doors,
ramp, air and brakes, `city_bus.gd` drives, `bus_riders.gd` is everybody who rides, and `bus_watch.gd` is the supervisor on
the front seat: lanes, lights, tracks, signals. `bus_trade.gd` ties them to the calls. The trip's clock is `info.t`, in real
seconds from when it is due out. The other buses (`ai_buses.gd`) are cars of the traffic with a route and a list of calls.

**Metro.** `metro_sim.gd` steps the trains, blocks, signals and doors ten times a second as plain data, and knows nothing of
the scene. The timetable is not written down: one train is run alone over each line, and the others are spread over that. So
the whole metro follows from the clock. With nobody near a way in it stands still and costs nothing, and is put where the
timetable has it when somebody comes. A block holds one train. The cab's limit comes from how much is clear ahead, and a train
over it brakes by itself. `metro_cars.gd` draws the few trains nearby. `metro_squares.gd` loads tunnels and stations on worker
threads, around the player and ahead of the train, and below ground the city above is put away. A rider's place is kept in
the car, not in the city, so walking about in a moving train never fights the physics. A new line needs only an entry in the
map's settings; see [maps](maps.md).

**Dispatch.** `incidents.gd` lists every kind of call: who is needed, in which order, how urgent it is and which kinds of
job of each trade are behind it. The job is made by the trade itself, with its own place and its own words. `dispatch_board.gd`
keeps the calls and units and knows nothing of the city, so it can be tested alone. The city's own crews drive and work by the
clock; a player gets the job on their own list and is done when their report is in (`dispatch_link.gd`). Marks start at 100. A crew
sent to a job that is not theirs costs 12, a wrong priority 8 or 18, a wrong type 10, and slow answers, extra units, crews kept
waiting and a second job for a busy player cost too. A trade that gets a new kind of job adds it to `CALLS` or `NEVER`; the test says so.

**What is said on the radio.** `air.gd` watches the game and tells `dispatcher.gd` what has happened, and `radio_talk.gd` picks the
words from [`phrases.json`](../game/sounds/dispatch/phrases.json) and [`talk.json`](../game/sounds/dispatch/talk.json). Every key has
several ways to be said, and each has its turn before one comes again. Police use 10-codes the most; the others say 10-4 and little
else. Write a code as it is spoken and add its meaning to `RadioCodes.MEANS`: the caption then says it. Everybody has a voice and a
manner of their own (`voices`, `manner`). A new kind of job needs a sentence in `done` in `talk.json`, or the `*` of its trade
stands for it. Small talk (`quiet`) may be about anything nobody could look for in the street, and must not sound like a call. With
others in the game only facts are sent, and every game makes its own words.

### The vehicle model standard

The street sweeper (`sweep_body.gd` on the cab in `duty_cab.gd`) is what the other trucks are to be brought up to. What makes
it better than the ones before it:

- **Proportions first.** Wheelbase, tires, the height of the cab and of the body are those of the real type, in metres, before
  any part is drawn. The side view alone has to say what the truck is for.
- **Curved sheet metal.** The hood, the fenders and the windshield are surfaces (`DutyCab.grid`), and every sheet has a rounded
  edge that catches the light. Plain boxes are for boxes.
- **The parts people know.** A grille with a surround, lamps set into the fenders, a bumper with a plate, clearance lights, door
  mirrors on tubes and round ones on the fenders, wipers, a step with holes, a handrail, door seams and hinges, a fuel tank with
  straps, a silencer, mud flaps, marker lamps, reflective tape, chevrons, a beacon in its cage.
- **What works, moves.** Each working part is a mesh of its own with its pivot where the real one is: brooms turn and come down,
  the head drops and its hoses stretch, the hopper tips on rams that point at each other, the door swings, the arrow bar runs.
- **The cab is a workplace.** Gauges, a screen, and a switch with a lamp for each key the driver has.
- **One look for the city.** White, an orange stripe, the city's name from the map, a seal and a unit number of our own. Makers
  and models are invented.

How it is kept cheap:

| | |
|---|---|
| Near | one mesh for each part that moves and one for all that does not, with one material. Lamps that burn together are one mesh. At most 90,000 triangles and 60 meshes |
| Shadow | near by the plain shape throws it, a little smaller than the truck. The real parts do only while the hopper is up or the boom is out |
| Far, from 65 m | one plain mesh of under 1,000 triangles in the same colours |
| Inside | switches and small print stop at 3 to 4 m. The camera behind draws ten small pictures a second, and only while backing up |
| Seen whole at Low | at most 70 draws and 90,000 triangles, shadow and all, and 0.1 ms of script |

`--auto=sweep_look` takes its picture from every side, at work, tipping and at night, and prints the counts, `--auto=sweep_vac_look` does it for the vacuum truck and `--auto=sweep_small_look` for the small one.

## Playing together

**Playing together.** Each trade lists what it changes in the city as tables in `shared()`: shut valves, dark
transformers, broken parts. `ledger.gd` finds what has changed in them and sends only that, by way of the host, whose
order counts; someone who joins gets all of it. What stands in the street because of a job is `scenery()`: `show.gd`
lists its nodes for players nearby and `shown.gd` puts them up there. A new trade needs those two functions and
nothing in `net/`. Only shapes and paint are ever made from what comes over the network.
Nothing another computer sends is used before it has been checked: `rates.gd` drops what comes too fast (and the host
disconnects whoever goes on), `wire.gd` checks each message, and `fit.gd` what was packed in it, against our own copy of
the same thing. A table in `shared()` ends with a function that says which keys and values belong in it, and the test asks for one.
A call that comes from another player is looked through as well: its street, pole or pipe has to be one this city has.
See "Adding a trade" in [testing](testing.md). Only the host's computer writes the company's careers: whoever keeps a
trade's books sends them there (`till.gd`). The others in the trade never say "add ten" but all they have earned so far
(`earned.gd`), so nothing is lost or counted twice when the keeper leaves.
One player's computer runs the cars for everybody nearby. An officer who directs traffic on another one is told of there
by `police_share.gd`: a second officer says the same words to those cars, and the count of who waited and who met comes back.

The host runs the streets for everybody, wherever they are: `foci.gd` lists where the others stand, and the world, the
signals and the traffic keep the city going round each of them. Round another player the host loads only what is solid,
and draws nothing. Streets that two players share are run once, and the others have 240 cars between them. Police,
paramedics and bus drivers stop or direct cars themselves, so far from the host their own computer runs their streets.

## Adding to it

**A new trade** is a `Crew` (`trades/crew.gd`): its title, group and words for the title page, its jobs, its base and its
report. It also needs a `CrewCoach` for the walk-through, `shared()` and `scenery()` for other players, its kinds of job in
`incidents.gd` for the dispatcher, a line in `Fuel.TANKS` for its truck, and a run in `play_test.gd`.

**Which call comes in.** `job_mix.gd` picks the kind of the next one for every trade. What came lately is much less likely, and
so is what is done with the same hands: `JobMix.SAME` has those families by trade, so put a new kind beside its relatives there.
One that is in no list stands for itself. How common a kind is beside the others is `common()` of the trade, and `Jobs.COMMON`
for signals. What came lately is in the save as `lately`. `draw_test.gd` plays sixty calls of each trade at each level.

**Another form of a kind of call.** The same call shouldn't be solved by the same moves every time. A trade that uses `Forms`
(`trades/forms.gd`) has a table `FORMS`: kind, then form, with its own title, caller's words and what it adds to the time and
the pay. `Forms.deal` picks one that didn't come last, `j.form` holds it, and the plain form has no such key, so that old saves
open as before. The road crew, paving, sanitation, snow, work zones, the police, parking and the bus have forms. In a test, `Forms.ask("pothole:old")` asks for one.

**A new fault in a signal.** In `jobs.gd`: a line in `KINDS` and `CAUSES`, its look-alikes in `ALIKE`, a case in `suits`, `inject` and
`mended`, and a line in `LOG_BOOK` where somebody's work began it. In `incidents.gd`: the dispatcher's call it belongs to. In `job_test.gd`: how it shows and how it is mended. In `coach.gd`: a line in `TELLS` and a
function named after it with the steps. The `walk_` tests fail until those steps lead to a finished job. One in a flasher over STOP
signs goes in `flasher_jobs.gd` instead, with its steps, and `walk_flasher` plays it. One at a school beacon goes in `school_jobs.gd`,
and `walk_school` plays it. `stop_jobs.gd` has those on STOP signs, and `walk_stop` plays them. `crossing_jobs.gd` has those of crossings, and `walk_crossing` plays them.

## Sources for buried lines, desert faults, wet hydrants, pressure zones and purple pipe

Facts and sizes only; no text or drawing was taken over.

- Hydrant colors: NFPA 291, a recommended practice. The barrel is chrome yellow unless a city has adopted another color. Tops
  and caps go by the flow with 20 psi left: light blue from 1500 gpm, green from 1000, orange from 500, red below, and violet
  for water nobody may drink. Merrimack kept its red barrels. `WaterNet.rated` works the flow out as a flow test would, with
  the next hydrant on the main open, so the paint and a test of the player's own agree.
- Blue markers in the road beside hydrants, in the city without snow: MUTCD 11th edition, 1A.02, says that what shows firefighters
  where a hydrant is, is no traffic control device.
- Wet-barrel hydrants: AWWA C503. Full of water at all times, a valve of its own at each outlet, for places without frost.
  That they break at a flange and have a gate valve of their own in the street is in
  [San Diego's specification 15118](https://www.sandiego.gov/sites/default/files/legacy/mwwd/business/cwpspecs/pdf/15118.pdf).
- Pad-mounted cabinets: utilities ask for about 10 ft clear in front of the doors and 3 ft at the sides and back, as in
  [PG&E's document 051122](https://www.pge.com/content/dam/pge/docs/account/service-requests/051122-r-22-clearances-and-location-requirements-for-enclosures-pads-and-underground-equipment.pdf).
  Ours have their doors to the street.
- Loops: the [Underground Distribution System Design Guide](https://www.cooperative.com/programs-services/bts/Documents/Reports/03-08UnderDistSystemDesignGuide.pdf)
  of the rural electric cooperatives (2008). The loop is open at one place; the bad stretch is taken off at both ends and
  the open place closed, so that everybody has power before the repair (section 1). Both ends have to hang on the same
  feeder and the same phase. The bad stretch lies between the last indicator that tripped and the first that did not
  (section 3). Its example has 13 transformers for 75 lots, about six customers each, and a cabinet takes eight house
  cables at most. Our cabinets have up to seven customers. It gives no distance in feet: our 60 m follow from three
  lots or so on each side of the street.
- The order for the clearance: OSHA [29 CFR 1910.269](https://www.osha.gov/laws-regs/regulations/standardnumber/1910/1910.269)
  (m)(3) and (n)(5) and (6). Ask, open and tag, test, ground with the ground's own end first. Afterwards the grounds come
  off, line end first, then the crew reports that everybody is clear, and only then does the power go back on.
- Pressure zones: the [Uniform Design and Construction Standards](https://www.lvvwd.com/assets/pdf/udacs-2025.pdf) of the
  water agencies around Las Vegas (2025), 2.01: 45 to 100 psi at rest, and at least 20 psi on the day of a fire. The build
  gives the highest ground of a zone 45 psi.
- Reducing valves: [Singer's troubleshooting charts](https://www.singervalve.com/hubfs/Whitepapers/Singer-Valve-Troubleshooting-Charts.pdf)
  and the [AWWA Pacific Northwest section's slides](https://pnws-awwa.org/wp-content/uploads/2024/06/Hands-On-With-Hydraulic-Control-Valves-Part-3-Troubleshooting.pdf).
  A torn diaphragm or a clogged strainer keeps the valve from closing; a pilot that can't let water out of the cover keeps it
  from opening. Turning the screw in raises the pressure, and the two gauges are read while it is set.
- Reclaimed water: the two halves of the check, with at least an hour each, are in
  [San Luis Obispo County's procedure](https://www.slocounty.ca.gov/departments/health-agency/public-health/environmental-health-services/forms-documents/reference-materials/drinking-water-protection-reference-documents/cross-connection-reference-materials/cross-connection-test-procedures).
  Every four years, and "do not drink" signs: [San Diego County's manual](https://www.sandiegocounty.gov/content/dam/sdc/deh/lwqd/recycled%20water%20manual-all.pdf).
  Purple pipe: California Health and Safety Code 116815. The 10 ft between the mains: [San Jose's notes](https://sanjoseca.gov/home/showpublisheddocument/107573/638373665858100000).
  In the game one person does the check; there it takes a certified specialist. The pressures and the flushing afterwards are ours.
- Pole-top fires: [Western Power](https://www.westernpower.com.au/safety/pole-top-fires/). Dust on the insulators, wet from
  mist or drizzle, carries current that lights the pole; a heavy rain washes it off. That the line is still live while
  it burns is our choice; there the fire can put it out as well.
- Foil balloons: [SDG&E](https://sdgetoday.com/news/mylar-balloons-cause-another-power-outage). The skin conducts, and one
  in the wires can black out a neighborhood. Only the utility takes it down.
- A car in a cabinet: [Duke Energy's sheet for first responders](https://safety.duke-energy.com/firstresponders/wp-content/uploads/2025/01/14974_duke_fr_email).
  People in the car stay in it unless they can drive off, and nobody goes near until the utility gives the all clear.
  The sheet asks for 100 ft; our barrier stands closer, so that it fits on the sidewalk. The order of the switching is ours.
- The high line: [Great River Energy](https://greatriverenergy.com/?p=3106) gives 50 to 70 ft for single poles at 69 kV. Ours
  are 64 and 66 ft. The length of the spans, the strings of seven discs over the wires that were there and the way through the
  streets are ours. Not from a source, but from general knowledge of the trade: insulators that were shot at, and grounding all
  three wires because a live line beside a dead one charges it.
- Not from a source, but from general knowledge of the trade: working a seized valve back and forth, counting its turns, and
  looking for spiders before reaching into a meter box. The three places where the valve stops are ours.
- Not from a source: how far the pressure of a zone falls with one of its stations shut (`WaterNet.LOST_FEED`), the turns of
  the valves in a vault, and backing the pilot off before the water comes back.
- Not from a source, but from general knowledge of the trade: looking into the middle cabinet first, pulling the far
  elbow of a bad cable before the near one, and four to seven cabinets to a loop.
