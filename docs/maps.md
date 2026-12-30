# Maps

The game opens any folder in `maps/` that has a `map.json`, the files it cannot do without (`Maps.FILES`) and the format it knows.
Any other map is named on the front page with the reason, and cannot be chosen. If the map a player was last on is gone, the first map
opens instead and the front page says so. With more than one, the front page offers a
choice. It looks beside the project, beside the program, and in the player's own data folder.

## Adding one

1. Copy `tools/world/maps/merrimack.mjs` to `tools/world/maps/<id>.mjs`.
2. Change the plan: size, river and freeway (leave either out if there is none), arterials, the grid of
   districts, street names, and the list of settings it exports by default.
3. Build it: `node tools/world/build.mjs <id>`. It writes `game/maps/<id>/`.
4. The build checks every signal, sign and pavement marking against the MUTCD and stops, before it
   writes anything, on any Standard that is broken. Guidance that is not met is listed. See
   [What the MUTCD check rests on](#what-the-mutcd-check-rests-on).
   It stops too when something solid stands inside a kerb line, by the pavement as it is drawn
   (`tools/world/kerbs.mjs`; `--kerbs` ends the build after that check). `node tools/world/kerbs_test.mjs` tries it on a bend.
   And it stops when anything it put up is in the way of those who drive, ride or walk (`tools/world/clearway.mjs`): in a street, a
   junction, a turnaround, a ramp, the freeway with its shoulders, a driveway, a crosswalk or the room of a train, too low over a lane, or
   so far into a sidewalk that less than 36 in is left (32 in past something short). `--clear` ends the build after that check and
   `--all` lists everything it finds. `node tools/world/clearway_test.mjs` tries it on two streets.
   `node tools/world/clear_check.mjs game/maps/merrimack` drives a truck along every lane of the built map and names whatever is drawn in its way.
   `node tools/world/ground_check.mjs game/maps/merrimack` (or any other map; GitHub's tests do it for each city) then looks at the built map: no gap under the edge of a sidewalk or a lawn,
   no drop there that would hold a truck, no foundation in the air, parked cars on their wheels, and every way of the traffic on
   the pavement as it is drawn.
5. Run the `map` part of the engine test. It covers every map it finds.

No game code changes: what differs from map to map is in its settings, below.

## A map that is a download of its own

Merrimack and Mesa Quieta come with the game. A further map takes some 300 MB, so it can also be a file of its own that players add if they want it.

1. Put `apart: true` in the map's settings, and run `node tools/world/settings.mjs --list`. That writes `game/data/maps.json`, the
   names the game knows when a map is not there. The `map-settings` test fails while the two differ.
   A map with `playable: false` stays out of that list, so it is not offered and no release packs it.
2. `tools/export.mjs` leaves the map out of the game. `node tools/pack_map.mjs <id> <version>` packs it into
   `export/packages/CityWorksSimulator-<version>-map-<id>.citymap`: a zip with the map's folder in it.
3. `node tools/smoke.mjs export/<target> <version> --pack=<that file>` starts a finished build, adds the pack and opens the map.

The front page names each such map that is not installed, opens the page of the downloads, and has **Add a map** to choose the file.
Dropping the file on the game's window does the same. A pack that lies in a maps folder or beside the program is offered there
too. `MapPacks` (`core/map_packs.gd`) unpacks it into `maps/` in the player's own data folder, on another thread. After that it
is a map like any other, and the file can be deleted. The game never goes online by itself.

A pack holds a map's `.json`, `.bin` and `.png` files and nothing else: one with anything more is refused, and so is one that
is cut short or made for another `Maps.FORMAT`. **An installed map stays when the game is upgraded.** So whoever changes what the build
writes in a way that an older map cannot be played with has to raise `FORMAT` in `maps.gd` and `format` in `settings.mjs`: then the game asks
for a new download, and does not open half a city.

The `map-shape` test sees to it that somebody decides. `tools/world/shape.json` lists every file and field of a built map, and the
test fails when a new build has others. Build all three maps (`node tools/world/build.mjs merrimack`, and
`testflat` and `testlook`, each with `--out=.tmp/maps/<id>`), name their folders, and then:

- Old maps still play, because the game does without the new field: `node tools/world/shape.mjs --old-maps-play="why they do"`.
- They don't: raise the two numbers, build again, and `node tools/world/shape.mjs --new-format`.

It does not see a number that means something else than before, or bytes that are packed in another way. Raise the format for those
yourself. On your own computer the test looks at the small town only, and on GitHub at Merrimack as well.

A career whose map is not installed opens on another map with its money, grade and parts. What it left on the missing one stays
in the save until that map is back.

The recorded street names of such a map are in its pack, not in the game: `node tools/voice/build.mjs` puts them in
`game/sounds/maps`, and `tools/pack_map.mjs` takes them from there. A map that is not recorded yet says `voice: ''`.

## What the game reads of a map

These settings go into `map.json`, and the game reads them through `Maps` (`core/maps.gd`). After a change to them alone,
`node tools/world/settings.mjs <id>` writes that one file again. All of them may be left out, except the companies in
`agency` whose trades the map has.

| Setting | |
|---|---|
| `city` | the city's name, on trucks, signs and in the credits. Without it, `name` |
| `trades` | the trades the map offers. Without it, all of them. A trade also needs what it works on: `radio`, `cell`, `transit` or `metro` |
| `agency` | who does what: `state`, `city`, `hospital`, and the company of a trade by the trade's id |
| `playable` | `false` for a map that only the tools and tests use: it is not in the list of maps, nor in a release |
| `early` | `true` for a map that is still being worked on: the front page says so beside its name |
| `equipment` | the signal hardware: `southwest`, or left out for the first map's. The build needs it too, so build the map again after a change. See [Signal hardware by region](#signal-hardware-by-region) |
| `older` | the few intersections of a `southwest` map that kept old signals, each `[name, 'wire']` for one wire from corner to corner or `[name, 'post']` for frames on posts, with `'radar'` as a third where radar on the wire has taken the place of the loops. The build stops where the manual doesn't allow it |
| `apart` | `true` for a map that is a download of its own and does not come with the game: see [below](#a-map-that-is-a-download-of-its-own) |
| `voice` | the bank of recorded street names in `game/sounds/dispatch`. Without it, the map's id; `''` for none, and then the dispatcher leaves places out |
| `climate` | the coolest and the warmest of a clear day, in °F |
| `style` | how the region looks: `newengland` (without it) or `southwest`. See [Styles](#styles) |
| `crosswalks` | what stands at the crosswalks, below |
| `middle` | where the signal technician's district is, x and z in meters |
| `schools` | where children cross to a school at STOP signs, as points: the junction gets crosswalks in the suburbs too. The build asks for it when it is missing |
| `signStreets` | four street names for the signs in the sign shop |
| `beacons` | how many crossings with STOP signs have a flasher overhead: `{ count: 13, arms: 3 }`, below. Without it, none |
| `stopLights` | how many STOP signs have lights of their own: `{ count: 16, above: 9 }`, below. Without it, none |
| `trash` | how the city collects, below. Without it, carts and dumpsters at the curb |
| `fuel` | the fuel brands' colors, by the first word of a station's name |
| `signs` of one of the `premises` | the words on its signs, in the order they have in its plan |
| `radio`, `cell` | where the radio sites and the phone carrier's towers are wanted: three of each at least, for their trades |
| `units` | who is on the radio, each with the building it works out of: `{ 'Engine 71': 'firehouse' }`, or `''` for police, who patrol. Without it, the first map's (`Maps.UNITS`). A map that has it lists all of them |
| `yours` | the engine, the medic unit and the signal truck that a player goes out as: `{ Engine: 'Engine 71' }`. Without it, the first of each in `units` |
| `zones` | school zones without a school that can be gone into: `{ id, name, street, near: [x, z], long }`, with the length of its grounds in meters |
| `bases` | a building in the place of one the game knows by its id: `{ dpw: 'street_yard' }` |
| `livery` | colors and words on vehicles and clothes, below |
| `metro.texts` | the metro operator's stations, where the build's own choice does not suit: see [Metro](#metro) |

The first word of a unit's name says what it is: `Unit` is a police car, then `Engine`, `Ladder`, `Signal`, `Line`, `Water`,
`Road`, `Paving`, `Sanitation`, `Sweeper`, `Radio`, `Cell`, `Tow`, `Safety` (life safety) and `Medic`. Every map needs two police cars, two
engines, and one each of `Ladder`, `Signal` and `Line`, because calls name them, and one for each trade it offers. The player's engine and medic unit
work out of a building with the plan `fire_station`; the number on it is the one its name ends with.
A unit that the recordings do not know is heard once the map has a bank of its own: `node tools/voice/build.mjs --count <id>`
says how many clips that is.

`livery` may have any of these. What it leaves out stays as on the first map.

| Livery | |
|---|---|
| `bus` | three colors: body, skirt and stripe. The bus stops take the last two |
| `fleet` | the numbers on the buses: `{ forty: 2114, thirty: 1406 }` |
| `police` | three colors: stripe, thin line and letters |
| `ambulance` | two colors: band and thin line |
| `medical` | the words on the ambulance, before its number |
| `engine` | the color of the fire engines |
| `works` | four colors for the city's own trucks: the stripe, the letters and the rim of the seal, the seal's ground, and what is on it |
| `works_words` | the words over the seal and under it: `['CITY OF {CITY}', 'PUBLIC WORKS']` |
| `works_seal` | what is on the seal: `'mill'` or `'mesa'` |
| `police_clothes`, `fire_clothes`, `medic_clothes` | two colors: top and trousers |

`node tools/world/settings_test.mjs` checks that the build refuses what a map may not say.

A trade that is not offered is on no list: not on the front page, not at the dispatcher's desk, and no call needs it.
Its vehicles may still pass by.

`trash` is `{ alleys: true, carts: ['trash', 'recycling', 'green'], malls: true }`, any part of which may be left out:

| | |
|---|---|
| `alleys` | a house that backs onto an `alley` within 44 m has its carts there; the others keep them at the curb |
| `carts` | with `green` every house has a third cart, for yard waste, with a route of its own. The trash cart is then gray |
| `malls` | the build lays a lane beside a row of shops, with a walled dumpster at its end (`tools/world/backlots.mjs`), and lists the places under `dumpsters` in `world.json`. The dumpster route goes there when there are enough of them within 2.6 km of the yard |

## Saved careers

A career belongs to the company and goes along to any map: money, days, parts, and what is in a truck. What belongs to a
place stays with its map: open calls, the job in hand, where the truck stands, and what was changed in the street.
`Keeper.turn` puts that aside, under `maps` in the save, when a career is opened on another map, and takes it out again
when the player is back. What belongs to a place is in `Keeper.HERE` and `Keeper.HERE_SHOP`: a trade that saves something
new of that kind adds its name there. The `maps` test fails on a name that is neither there nor in its list of what travels.

## The map for the tests

`tools/world/maps/testflat.mjs` is a small town with other names, units, colors and stations, and fewer trades. `tools/test.mjs` builds it into
`.tmp/maps`, never into `game/maps`, so it is in no release. `--maps=<folder>` makes the game look there too.

`tools/world/maps/testdry.mjs` is the same town, half of it 30 m higher, with the power and water of a hot, dry city, built into `.tmp/dry`.

`tools/world/maps/testlook.mjs` is the same town in the desert, with one of every kind of land the style `southwest` can
fill. It is for looking at (`--shot=`, `--map=testlook`) and for `tools/world/styles_test.mjs`.

## Crosswalks

`crosswalks` in a map's settings says what its signals have for those who walk. All of it may be left out, and each part by
itself; then it is what `PushButtons.SHARES` has. The numbers are shares, and need not come to a hundred.

```js
crosswalks: {
	heads: { bare: 60, hood: 40, crate: 0 },   // before the pedestrian heads: nothing, a short hood, a lattice of slats
	mounts: { left: 26, right: 26, front: 22, clamp: 26 },   // where those hang on their poles: see HeadMounts
	tops: 35,                                  // of a hundred signals, those with heads standing on their pedestals
	old: { dome: 1 },                          // buttons by the age of the signal, old, middle and new
	middle: { flat: 55, large: 45 },
	new: { large: 20, drop: 50, slab: 30 },    // `drop` and `slab` speak
	west: { drop: 1 },                         // and those of `equipment: 'southwest'`, which all speak by themselves
	rebuilt: 25,                               // of a hundred corners of the older signals, those with a button that speaks
	yellow: 80,                                // of a hundred signals, those whose buttons are yellow
	touchless: 5,                              // of a hundred signals with a `slab`, those that take a wave
}
```

After a change, `node tools/world/settings.mjs <id>` is enough. Signals look the same for everybody who plays the map, so a
change to it changes them for everybody.

## Styles

A map's `style` says what region it looks like. It has two halves that go by the same name:

| | |
|---|---|
| `tools/world/styles.mjs` and `styles/` | what is built and planted: models, walls, colors, names over shops, how lots are laid out, what grows where nothing was built, and the land past the edge of the map |
| `game/scripts/world/scenery.gd` | what the game draws differently: desert ground, plaster, the sky, haze, and how often it rains |

`PIECES` in `styles.mjs` lists everything the build asks a style for. A style has to say something about each, `null` if
it has no use for it. Nothing falls back on another region: asking for what is not there stops the build, and so do a model
or a wall of another style in a finished map.

A map of the Southwest may say more about its land than the game knows of. `districtAt` keeps to the names the game has (downtown,
mill, urban, suburb, retail, office, industrial, rural). `landAt`, for the build alone, may also say:

| `landAt` | What stands there |
|---|---|
| `downtown` | plastered buildings wall to wall, taller toward the middle of the map |
| `urban` | bungalows and flats under tile, dark shingle and gravel, with lawns and fig trees; strips of shops on the large streets |
| `suburb` | tiled houses behind block walls; on the large streets only the sound wall and its planting |
| `retail` | strips and large stores behind their parking |
| `office` | offices of a few floors on lawns |
| `industrial`, `port` | warehouses of concrete panels; at the port also stacked containers and gantries |
| `resort` | hotel towers over a low hall, with lawns, palms and parking decks |
| `highway` | motels, a main street of low fronts, homes under metal roofs on gravel lots, with cottonwoods |
| `rural` | open desert, a home here and there |

Also for the build alone: `damp`, 0 to 1 at a place, for cottonwoods and green along a ditch or river (mesquite at 0.3 to 0.6, as
in a dry wash); `ridge`, how high the mountains stand in a direction (`Math.atan2(z, x)`, 1 is usual, 0 leaves a gap); `sea`, the
height of open water, drawn to the horizon where `ridge` is 0; `shops` and `big`, names of its own.

Streets that lie more than about 100 m apart leave ground between them that no lot reaches. In `resort`, `port`, `industrial`,
`retail`, `office` and `downtown` the style fills it (`inside` in `tools/world/styles/southwest.mjs`): halls, more towers, pools and
lawns, parking; or fields of containers, tanks and sheds, and the rest paved. Where `port` meets the water, cranes stand along it.

### Shipping containers

`tools/world/containers.mjs` stacks them, for the southwest style and for a yard that any map can ask for: `containers: { near: [x, z] }`
puts one of 67 containers behind the building near that place where the ground is most level, takes the trees out and gives it a way in.
Who owns them and their paints are in `game/data/containers.json`, all made up. A real owner's code ends in U, J or Z, and these end
in Q, so none can be anybody's. `tools/containers_art.mjs` draws the names, numbers and tables (`game/textures/containers.png`).

The map says of each where it stands and, in the four numbers of its color, its paint, owner, check digit, size and number. The game
makes the shape (`game/scripts/world/container_shape.gd`) and its shader does the rest, so a square full of them is one draw.
After a change to the paints or owners, build the maps again: the far view has them too.

For Mesa Quieta that is `style: 'southwest'` and `landAt, damp, ridge, sea: SEA` in the default export of `mesaquieta.mjs`. Without
`sea` the gap in its mountains shows bare plain where the open water should be.

A building that can be gone into is the same inside on every map. Outside, `outside` and `edge` in `game/scripts/world/scenery.gd` say
what takes the place of the brick in its plan. The signals and what is in their cabinets come from `equipment`: see [Signal hardware by region](#signal-hardware-by-region).

A model called `name~far` in a style's list is drawn in place of `name` in the squares that are not close by, sooner with less surface
detail in the settings. Give one to what stands about in hundreds and costs the most triangles. The houses of both styles have them,
and the poles and transformers, made from the same drawing with less in it (`simple`, `Rough` in `prefabs.mjs`).
A model called `name~near` is drawn only within 45 or 65 m of the eye, and never on Low: `LineCloseup` stands it in the place of the
plain one. The poles and what hangs on them have one (`tools/world/pole_prefabs.mjs`). The game makes its own
for parked cars. The trees have them as well. A shape gets `kit.far` when it is made for far off, and leaves out what nobody sees from there.

A plant or any other thing that stands goes nowhere near a street without asking `H.paved(p)`: the build stops when something is left on
the pavement. Yards near by are pieces of ground of their own (`YARDS`, `FRONTS`); `farYard` lays the flat ones that are seen from the air.

A drive never takes the place of a STOP or ONE WAY sign: `H.driveway` lays none there, and a lot asks `H.clearOfSigns` first, so that it
is built where its drive has room.

A railroad is optional: export `rail: { x, name }`, where `x(z)` is the track. The build finds the streets it
crosses, levels them, and marks them; the game adds the gates and ties in the nearest signal.

A railroad or a freeway may also be `path`, a list of points in any direction, in place of `x(z)`. It is best drawn on past
the edges of the map. The build refuses a track that crosses a street more than about 25 degrees off square. The freeway
is always in a cut, and every street goes over it.

`radio` and `cell` list where those sites are wanted, as in `radio_map.mjs` and `cell_map.mjs`. `trees` is the chance of a tree on
each 10 m of open ground, for a dry place. `schools` and `slow` are lists of places: beside a school crosswalks may have to be
yellow, and near the others people are given longer to cross. What they do depends on the rule pack, below.

## Wide streets and alleys

A street of the plan can change its class with `set`, for example
`{ median: true, n: 3, w: 3.3, c: 2.15, mph: 35, vol: 30000, lefts: 2 }`:

| | |
|---|---|
| `n`, `w` | lanes each way, and the width of one |
| `median`, `c` | a raised median, and half its width. The game finds the whole width in the street's `median` in `world.json` |
| `lefts` | how many left-turn lanes it wants at a signal. A second one is laid only where the street turned into has two lanes for it, and widens the median there to 7.6 m |
| `mph`, `vol` | its speed limit, and cars a day |

Keep the class `major` for them: much of the game goes by the class. Left turns across three lanes or more, and from two
lanes at once, get a green arrow of their own. Where the arm for them would be over 65 ft long, their faces hang from a short
one in the median beyond.

Where such a street ends at a T, as many of its lanes turn right as the other street has lanes to take them, and the rest turn left. The
build refuses one with more lanes than that street has room for, both ways together.

Where a smaller street meets a median without a signal, nobody crosses it. A node of the plan says how with `opening`: `closed` (the
median runs on, right turns only) or `left_in` (a lane to turn left in from the big street). Put cross streets at signals.

The build puts up the signs of such a street (`tools/world/divided.mjs`) and stops when one is missing: Keep Right with a striped
marker under it at each end of a median that is 1.07 m wide or more; on two corners of a crossing with a narrower one, ONE WAY; and
where the median has no way out, a sign against turning left and, with a street opposite, one against going straight on.
There is no RIGHT TURN ONLY sign: that one may only hang over the road (2B.28).

`alley` is a class of its own: 6 m wide, no walk, no curb and no lines, with poles and bins along it. No house faces it.

`tools/world/maps/southwest_test.mjs` is a small district with all of this, turned 25 degrees. It is there to test the tools and is
not part of the game: `playable: false` in its settings keeps it out of the list of maps and out of releases. Build it with `node tools/world/build.mjs southwest_test`. `node tools/world/lanes_test.mjs <id>` checks the
lanes of any plan in a few seconds, without a build.

`tools/world/maps/mesaquieta.mjs` is the second region, Mesa Quieta: 12 by 12 km of made-up Southwest with a port and an old city, a
resort corridor with suburbs, and a highway town. It comes with the game, as an early look (`early: true`). A big street there keeps its number of lanes from end to end, as the build cannot end a lane.

## Channels, washes, ditches and harbors

`waters` is a list of `{ kind, name, path, how, ... }`, each along a line of points (`tools/world/channels.mjs`):

| `kind` | |
|---|---|
| `channel` | a flood channel lined with concrete, with a trickle in it and a paved service road on both rims. `mouth` names the harbor it runs into |
| `ditch` | a small earth ditch with water in it, for irrigation |
| `wash` | a dry river of sand, cut into the ground |
| `harbor` | water on the right of `path`. `quay: [from, to]`, in meters along the path, is the part with a wharf; the rest is a bank. `out` is how far the water reaches, `drop` how far it lies under the wharf, `y` the height of the wharf, which otherwise follows the land |

`half` (half the bed), `depth` and `side` (the width of a slope) change the shape. The bed always falls along the path, so draw it
the way the water runs. `how` says by street name, or `'*'` for the others, how a street gets over: `bridge` (when nothing is said),
`culvert`, or `dip`, in a wash only: the street goes down through the bed, with ROAD MAY FLOOD signs. A culvert has to be
about square to the water. The build refuses a street that crosses at a sharp angle and a track that runs into water. `world.json` lists them
under `waters`: the line and height of the bed, the shape, and `crossings` with the street, the place along it and `how`.

## The banks of a river

A map with a river running down it (`riverX`) can say under `riverfront` what is made of its banks (`tools/world/riverfront.mjs`).
Without it the banks are plain grass.

| | |
|---|---|
| `between` | the two bridges the walks run between, by street name |
| `mills` | the two bridges between which the east bank has the paved walk with lamps, railing and benches. Elsewhere it is asphalt, and gravel on the west bank |
| `main` | the main street that some of the ways up from the walk should reach |
| `walls` | from where to where (`z`) the paved walk stands on a granite wall |
| `front` | the street in front of the mills, as a function of `z` |
| `park` | the park with the stair to the water: its `z`, where its `drive` leaves the street, and its parking `lot` |
| `crossings` | where a way comes to a street far from a signal or corner: a curb ramp on both sides, room for a post beside each, and nothing in the way of the drivers' view. No crosswalk is painted. `world.json` lists them under `riverwalk.crossings` with the street, the place along it and its direction |
| `overlooks`, `rapids`, `islands` | places with a bench and a view, stones with white water, and islands |

The walks go down and pass under the bridges, whose streets, signals and utilities stay where they are. Everything draws from a
random sequence of its own, so nothing else on the map moves. Their lamps come after all others in the power grid and belong to
no street, so no job is ever at one. `world.json` has the walks under `riverwalk`. `node tools/world/river_check.mjs game/maps/<id>`
follows every one of them: whole, clear of the water, room overhead, nothing standing on it, no track crossed, streets at the ends.

The river has a shader of its own, `river.gdshader`, that knows how deep the water is and which way it runs. Channels, harbors and pools use
`water.gdshader`.

## Ports and spurs

`spurs` is a list of `{ path, name, cars }`: tracks that no train uses while anybody looks. One that begins on the railroad comes away from it at its height.
`cars` is a list of rows of freight cars left standing, `[meters along, kind, kind, ...]`, with `flat`, `boxcar`, `hopper` and `tank`. Streets cross a
spur as passive crossings: a crossbuck with YIELD on the same post, a yield line, and the warnings ahead (8B.03, 8B.04). `world.json` has them under
`spurs`, apart from `rail`. A street may cross one track between two corners; put a node between two tracks.

A truck road is class `industrial` with `set: { n: 2, w: 3.7, r: 18, ... }`. `r` is the radius of the corners between two streets that both ask for one.
A node with `gate: true, portal: 'terminal'` is where the public street ends at a yard: a canopy, two booths and a fence.

## Resort streets

A long block is a street of class `major` with no nodes in it. A node with two legs and `crossing: 'Some name'` puts a signal for people on foot
there. It has phases 2 and 6 for the street and 4 for the crosswalk, which only the button calls. Keep it 100 m or more from the
next signal; one that is nearer loses its signal at 136 m.

`resorts` is a list of `{ street, near, name, wide, rooms }`: a hotel of `rooms` floors on a podium, with a loop drive, a canopy and a pool in
front. It wants `wide` (130) meters of curb and 120 m of depth. `footbridges` is a list of `{ street, near }`: a bridge 5.5 m clear over the street, with stairs
beside both sidewalks. `near` picks the place and, for a resort, the side. The build stops when there is no room.

## The main street of a highway town

Class `main` with `set: { mph: 25, close: true }`: two lanes each way, a lane to turn left in the middle and parking at the curb. `close` lets cars
park up to 20 ft from the crosswalks where blocks are short. Out of town give the same street `strip: 'shoulder'` and a higher `mph`, in steps, with a
node where the number changes: the build puts the signs there. `strip: 'angle', os: 5.2` is parking at 45 degrees with the nose to the
curb; use it on streets of one lane each way. A side street with little traffic (`vol`) gets a STOP sign and not a signal.

## School zones

Every one of the `premises` whose plan is a school gets a zone on its street (`tools/world/schools.mjs`): warnings ahead, a lower
limit from 200 to 500 ft before the grounds or the junction where children cross, a post with beacons at each end, the word SCHOOL in
each lane, and a sign that ends it. A `ma` map has SCHOOL SPEED LIMIT 20 WHEN FLASHING and white words, a `ca` map a limit of 25 WHEN CHILDREN ARE
PRESENT and yellow words, because California has no WHEN FLASHING. A street of 25 mph there gets only its school signs.
The zone goes straight on through junctions, so the street needs about 250 m of its own to both sides. The build stops when Part 7 of the
MUTCD is broken, and when nothing is painted where the children cross. `schools` in `world.json` has each zone for the game: the streets of each way in the
order they are driven, where its beacon stands, the junction where the children cross (`node`) and, where that has STOP signs instead of a
signal, its crosswalks (`walks`). A map without it has no zones. Hours and holidays are the game's (`SchoolDays`), not the map's.

## Crossings in the middle of a block

`midblock: { signs, rrfb, hybrid, near }` says how many a map gets of each of three levels (`tools/world/midblock.mjs`). `signs` has only its
crosswalk and signs and is for slow, quiet streets. `rrfb` has rapid flashing beacons with a push button (MUTCD Chapter 4L). `hybrid` is a wide, fast or busy street
and has a pedestrian hybrid beacon (Chapter 4J, `tools/world/hybrid.mjs`): two masts, a stop line and a sign for each way, and a cabinet. It is one more entry in `signals`, numbered from 6001 and
with a negative node, since no corner belongs to it. Where a trail has no room for one, it gets rapid flashing beacons, and the build says so. The level comes from the street, not
from the map. The build picks the places itself: near schools, parks, bus stops, a hospital and stores, far from signals, driveways, hills and
bends. `near` is a list of `[x, z]` that go first. Where a trail along the river crosses a street there is one in any case, with two lines
in place of bars and a bicycle on its signs. A place where a sign can't stand or be seen is left out, and the build says which and why.
The build stops on a broken Standard of 2B, 2C, 3B, 3C, 4I or 4L.

`midblock` in `world.json`, only on maps that have any: `e` and `s` (the street and how far along it), `level`, `trail`, `p`, `d`, `w` (how wide the crosswalk is), `hl` and `hr`
(from the middle to each curb), `lines` (yield lines), `isle`, `walk` (where people come from and go to), `lasts` (seconds the lamps flash) and `posts`, each with the ways it
faces, how high its bar (`bar`) and the top of its sign (`top`) are, and its `button`.

## Ramps

A ramp is an edge of class `ramp` with `oneway: true`, `ramp: 'on'` or `'off'` and any `pts`, from or to a node `{ merge, gate: true }` at the
edge of the freeway. So a loop needs no more than its points; the build gives it its slope and its bank. Give the two ramps of a loop side
different nodes on the street. A node where a ramp only leads away gets no signal. `clear`, a list of `{ at, r }`, keeps buildings and trees off a
round of land, such as the middle of a loop. There is no single-point interchange.

`southwest_test` has one of each of these forms.

## Lots with a plan of their own
Buildings the player can go into are optional too: `premises`, a list of `{ id, plan, name, near, districts, size,
door, number }`. The build finds each a level lot beside a street that runs east and west, levels it, keeps other
buildings and trees off it and makes the drives. `plan` is a file in `game/data/life/sites`, which also says how
large the lot is, which side faces the street (`front`) and where the drives meet it (`drives`). An `optional` one
is left out if no lot fits. `trade` names the crew that works out of it.

`substations`, a list of `{ id, name, near }`, says where the power company takes its power. The build finds a lot
for each and lays the grid from there: feeders along the main streets on poles, or under them in the center, a fuse
where each street leaves the line, transformers, and a wire to each house. Every window, signal and street light
knows its transformer. `tools/world/poles.mjs` then dresses each pole for its place: arms, ends, a guy, a transformer or a bank
of three, chosen from its number, so it is the same on every machine. It works out every wire as the game will hang it, and
where one would go through a signal, a trunk, a street light or a house, it moves the wire or takes the tree away. The build
prints what it moved, and between the braces what is left, which should be nothing. With no list there is one substation. Instead of the list, `{ apart: 1300, names: [...] }` spreads
them over the streets, about that many metres from each other, and the build stops if there are too few names. Around
1,000 to 1,500 m suits a city and 2,500 m a suburb. Where no lot is free, one is left out, and the build says so.

`power: { high: { kv: 69 } }` brings the power to the substations on a line of its own (`tools/world/highline.mjs`): from the
edge of the map to the nearest, and from each to the next, along the big streets. Where a street has wooden poles, taller
ones carry it over the wires that are there; elsewhere it stands on steel poles behind the sidewalk, about 80 m apart, with a lattice tower here and there where there is
room, and out of town on frames of two wooden poles. The
build prints the poles and the longest span. A wooden pole that carries it is never the one that burns or gets hit. One more
kind of power job, a string of insulators that was shot at, happens on the steel ones (`game/scripts/power/high_line.gd`), so
a map whose high line has only wooden poles doesn't get it. In a desert the wooden poles come in two builds that share a line.

`power: { towers: { paths, lines } }` puts big lines out in the open, several side by side (`tools/world/towers.mjs`, where every
kind of tower is). They feed nobody and nobody works on them. A line follows a path of its own, or a street (`along`, `from`,
`to`), `off` metres to the side of it, with a tower every `span` metres. `kinds` names what stands between one bend and the next,
`turn` what holds the wires at a bend, `under` the last two of a line that goes on in the ground, and `track` a sandy track beside
it. They take their places before houses and plants do, and nothing is built under them. The build stops if a wire hangs lower than
7 m, less than 4 m over a roof, or less than 2 m over another line. The game draws them as models near by and as thin strips far off (`game/scripts/power/towers.gd`).

`power: { solar: true }` puts a street light with its own panel and battery along the rural roads now and then, across from
the poles (`tools/world/solar_lights.mjs`). Their numbers come behind those of all other lights.

`power: { underground: ['suburb'], volts: 7200 }` buries the lines of the streets in those districts
(`tools/world/ugrid.mjs`). `overhead`, a list of street names, keeps the older ones among them on poles. Each such street gets loops of four to seven green cabinets behind the sidewalk, about 60 m
apart, with a switchgear cabinet at both ends, pull boxes half way and an open point in the middle. The street has steel
light poles and no wires. In `office`, `retail` and `industrial` districts there are no loops of houses: bigger cabinets, for three
phases, stand along the street wherever there is a building to feed, and the job of the failed cable between two of them
(`cable`) finds its places there. `volts` is what one of those cables carries to ground, and is only for the words. A map with
such loops has five more kinds of power job, in `game/scripts/power/power_loops.gd`; one without them has none, and its
files don't change.

`power: { desert: true }` is for places where months go by without rain: a pole top that burns when the first drizzle wets
the dust on its insulator, and a foil balloon in the wires (`game/scripts/power/desert_faults.gd`). An overloaded
transformer is told as the heat's doing there. Squirrels and limbs still happen.

`water: { hydrants: 'wet' }` is for places where it never freezes: the hydrants stand full of water, with a valve at each
outlet, and the work on them differs (`game/scripts/water/wet_hydrants.gd`). The build then also notes where the blue marker
in the road goes, which a map from before does without. Left out, they are the dry kind. Either way the map only says where
hydrants stand: the game makes their shapes, and works out their colors (`game/scripts/world/hydrants.gd`). The meters lie
in shallow boxes behind the curb there, and two more jobs come with it: a valve that sand has seized, and a meter box that a
truck has crushed (`game/scripts/water/street_boxes.gd`).

`water: { mains: { major: 24, main: 20 } }` sets the size of the mains in inches by class of street, where it isn't to be the
usual one. The crew can get a clamp for each of those sizes.

`water: { zones: [{ name: 'Lower', upTo: 70 }, { name: 'Upper' }] }` cuts the water into pressure zones, from the lowest up
(`tools/world/wzones.mjs`). `upTo` is the height in metres of the highest ground a zone serves; the last one needs none. A
main belongs to the zone that the middle of its street lies in. Keep the steps to about 30 m, or the bottom of a zone gets
more than 100 psi. A wide steel tank on high ground in the top zone takes the place of the water tower. Where two zones meet,
their mains are not joined, except at a few vaults with a reducing valve, on the largest mains; high ground that has no
higher zone beside it gets a pump station (`node tools/world/wzones_test.mjs` tries that on a made-up town). The build prints the mains and the pressures of each,
and a warning when some have no way to the tank: streets out in the country get no main, so two towns with open land between
them are not joined. A map with zones has two more water jobs
(`game/scripts/water/zone_valves.gd`); one without them has one tower and one zone, and its files don't change.
`trunk` in the same setting lists streets that have a main out in the country too, where others have none, for a town that lies
apart from the rest: without one, whatever has no way to the tank is dry. Only the stretches that lead from one main to
another get it, and none of them has hydrants. A trunk down a grade may have a zone to itself.
The phone carrier hangs its antennas on the water tower. Beside a tank, `tools/world/cell_map.mjs` puts up a pole of its own
for them, so the map has nothing to add; it needs a free lot of about 20 m within 700 m of the tank.

`water: { reclaimed: ['Harrow Street'] }` lays a purple main under those streets (`tools/world/purple.mjs`): on the other
side from the drinking water and at least 10 ft from it, with purple valve boxes. Purple stands for reclaimed water
and blue for drinking water, on the lids, the signs and in the words of the job. Streets too narrow for that are left out,
and the build says how many. Along each stands a strip of planting with a sign, where the sprinklers have the one kind of
water and a drinking fountain the other. The crew's check that the two don't meet is in `game/scripts/water/purple_pipe.gd`.

The crews' shops and the public safety building are drawn by `node tools/plans/shops.mjs` and
`node tools/plans/public.mjs`: rooms, doors and furniture go in, and walls, windows, alarms, sprinklers, exit signs
and emergency lights come out. `node tools/plans/stores.mjs` draws the corner store and
the fuel station in the same way. A store gets its name over the door, its awning and its brick from the game. The fuel
station is the same store at the back of a deeper lot with two driveways, and the game adds the canopy, the pumps and the
price sign. The first word of a station's name picks its colors from the map's `fuel`, all made up.

## Bicycles

`tools/world/bikes.mjs` gives streets their bicycle lanes. The kind follows from the class of the street, its
speed and its traffic:

| Kind | Where |
|---|---|
| lane | half of the minor arterials, and of the busier collectors in town |
| buffered | a third of the minor arterials: a hatched strip beside the lane |
| protected | streets named in `bikes.protected`: a strip and posts between the lane and the parked cars |
| path | the street named in `bikes.path`: two ways behind a curb, on the side `bikes.towards` points to |
| shared | half of the quiet side streets at 25 mph: marks in the lane, no lane of its own |

A map that leaves `bikes` out has no path and no protected street, and still gets the rest. The build puts in the
dotted lines and green through junctions, boxes, two-stage turn boxes, detector marks and signs, and it widens the
street where it has to. At a signal where no street leaves on its side the path gets bicycle faces. At the others it
ends before the junction, and riders cross with the walk sign, because a green bicycle there would meet turning cars.

Each edge of `world.json` that has a facility carries `bike`: its kind, its side, the line a rider follows each way,
and the crosswalk to use where it stops short. A signal may carry `bikes` (faces), `bike` (their parent phases and
least green) and `stages` (two-stage boxes).

## Metro

`metro` in the map's settings names the agency, the headway in seconds and the lines. Merrimack's are in
`tools/world/maps/merrimack_metro.mjs`. One line is enough, with three stations at least and one yard. A line has an id, a name, a letter, a color, the points its track goes through and its
stations from one end to the other. A station says where it is and whether its platform is an island or at the sides. It can
be `open` (above ground), or `below` another one, where two lines cross. `tight` allows a station with one way in where the
street has little room, and `yard` puts the yard and the crew room behind the last station of a line.

`tools/world/metro.mjs` does the rest. It rounds the curves, finds a depth with grades of 4% at most, and digs. For each
station it looks for ways in that keep clear of the road, driveways, hydrants and crosswalks, and cuts the stairs out of the
ground. It stops the build if a station has no way in. It runs after the streets and signals are finished and changes none of
them. A map that leaves `metro` out has no trains and no operator's trade.

The operator's runs find their stations on the line with the yard, and trains are taken over where two lines meet, or
halfway. The words for them come from the names of the stations and lines (`MetroNet.runs`). `texts` in the metro's settings changes
any of it: a station's id for `out`, `first`, `meet`, `past` or `work`, and `power`, the words for where the power is off.
Without a second line there is no relief on it.

## Buses

A map may have a bus network: `transit` in its settings gives the agency, the street with the bus lane and the routes,
each with the places it goes by. At least one needs `bus: 'thirty'`: it is where a new driver takes the first trip. `tools/world/transit.mjs` finds the way over real lanes, there and back, and puts a stop
every few hundred meters. A stop is on the far side of its junction where it can be, with 27 m of curb kept clear, off
driveways, hydrants, crosswalks and tracks. It gets a flag with its routes, and a bench or a shelter where there is room
and enough people. Timepoints and running times come from the speed limits, the turns and the stops on the way.

The network is written to `transit.json` beside `world.json`: `stops` (street, direction, where the front door goes, where
people wait) and `routes` (the way as streets and directions, and the stops with meters and seconds from the start).
`TransitNet` reads it and knows nothing of buses, so rail could use the same file. The garage is a building in `premises`
named by the agency. A map without `transit` has no bus work.

## Parking

`tools/world/parking.mjs` decides what holds along each curb, once hydrants, lamps and trees stand. It needs nothing from
the map's own file: any street whose section has a parking strip gets stalls and signs.

- **Rules.** Streets are alike from end to end. The main street is metered with pay stations, some downtown streets with a
  meter at each stall, others have one or two hours by sign. Every street with stalls has a street cleaning sign: one
  weekday and two hours for each side, never the same day on both, and always within the crews' shift.
- **Places kept.** Some downtown blocks end in a loading zone or an accessible stall for vans. Its access aisle lies at the
  end of the stall and not beside it, because the sidewalks are too narrow to give up 8 ft.
- **Clear curbs.** No stall within 10 ft of a hydrant, 20 ft of a crosswalk, 30 ft of a stop line or 50 ft of the railroad.
  Those stretches by a corner or a hydrant have a yellow curb, which needs no sign. Bus stops do have signs, at both ends.
- **Streets without room to park** say so downtown, in the mill quarter and in the older parts of town.
- **Signs.** `LEGEND` says what each one reads. The build draws all faces into `parking.png` in the layouts and the alphabets of [the real signs](signs.md), and
  the plates of a square are one mesh. Whoever stands before a sign has the way ahead for traffic on their left, on either
  side of the street: that is why `L` points ahead.

`parking.json` holds `regs` (the rules, days counted from Monday, times in minutes from midnight), `faces`, `posts` with what
hangs on them, `meters`, `stations`, and `blocks`: for each street and direction its `zones` and `stalls`, from `s` to `s`
along the street. A stall also has `x`, how far its middle is from the middle of the street, and `y`, how high the road is. `curb` has the
same two for the curb every `step` meters, and `walks` and `drives` are the crosswalks and driveways, so that the game can put
a car anywhere along it.

## What the folder holds

| File | |
|---|---|
| `map.json` | name, region, size, number of signals, and [what the game reads of a map](#what-the-game-reads-of-a-map) |
| `world.json` | street network, what each lane leads to and the full design of each signal. The line of a street, `pts`, keeps within 5 cm of the street. Read whole when the game opens |
| `regions.bin` | how every lane and turn runs, the lines of bicycle ways, the walks at crosswalks and the pavement of the junctions, by the square kilometer. Read near players only: `tools/world/regions.mjs` writes it, `Streets` reads it. A map without it has all of this in `world.json` and still opens |
| `transit.json` | bus stops, routes and running times. A map without it has no bus work |
| `parking.json`, `parking.png` | the rules along each curb, stalls and signs, and the picture of the sign faces. See [parking](#parking) |
| `radio.json` | where the radio sites stand, how high the ground is, and what is built on it. `node tools/world/radio_map.mjs <map>` writes it alone. A map without it has no radio trade |
| `cell.json` | where the phone carrier's sites and small cells stand. It needs `radio.json`. `node tools/world/cell_map.mjs <map>` writes it alone. A map without it has no cell trade |
| `metro.json` | the metro: tracks, blocks, signals, stations and the yard |
| `metro/` | what is drawn and walked on: `u_` squares are seen from the street, `d_` squares only from below |
| `chunks/` | each 200 m square in full detail |
| `far.bin` | the light version of every square |
| `prefabs.bin` | houses, trees and street furniture |
| `grid.json`, `grid.png` | the power grid: poles, transformers and street lights, and which transformer feeds each spot |
| `map.png` | the drawn map for the tablet |

## Rules by region

`pack` in a map's settings picks what is added to the federal manual, from `tools/world/rules.mjs`. A pack only ever adds:
the federal rules and the house rules run on every map. Without a `pack` it is `ma`, which is Merrimack's.

| Pack `ca` | |
|---|---|
| CA 4F.17, must | yellow for the limit and 7 mph, and 10 at 25 mph and below. Left turns are timed as 25 mph |
| CA 4F.01, must | no U-turn against a green arrow to the right |
| CA 7C.01, must | yellow crosswalks beside a school, and lines at least 12 in wide |
| CA 7B.03, must | no yellow crosswalk without a STOP sign or a signal, as its signs are not drawn |
| CA 8B.04, must | no STOP sign at a crossing with gates |
| CA 8C.03, must | stop lines 24 in wide at a railroad |
| CA 4D.09, should | signal housings 17 ft over the road |
| CA 4I.06, should | 2.8 ft/s where many who cross are slow (`slow`) |
| CA 3C.02, should | no plain crosswalk across a fast, wide and busy street |

`unread` in the same file lists what was found in drafts only, or not read, and is not checked.

## What the MUTCD check rests on

The checks are in `tools/world/mutcd.mjs` (signals), `tools/world/signs.mjs` (signs and markings) and
`tools/world/parking.mjs` (parking signs and stalls), `tools/world/names.mjs` (street names). A `must`
stops the build; a `should` is listed. The federal text could not be reached when they were checked. They were
read in two states' adoptions of the 11th Edition, Indiana's (December 2025) and Minnesota's (June 2026); what
the two have in common is taken for the federal text. Sections 2A.07, 2A.15 to 2A.17, 2A.19, 2D.45, 2G.03 and 2G.07 have since been
read in the federal document itself.

Merrimack is in New England, so the parking sections (2B.52 to 2B.55, 3B.18, 3B.27) were also read in the manual as
Massachusetts has it since March 2026. That was the searchable copy at mutcd.fyi, which has the state's amendments of
January 2026 worked in. It is unofficial; the state's own document was not read. By that copy the state changes nothing in
these sections, and the signs, stalls and curbs here meet them as they stand.

**Signs in sight.** `tools/world/sight.mjs` drives up to every sign in its own lane with the eye 1.1 m up, from the stopping
sight distance down to 15 m. A sign counts as hidden when more than a fifth of its face is covered for longer than a second
at the street's speed, or for half of the way. Street lights, poles, parking signs and trees give way to signs that are already
planned: lamps and poles move along the street, a tree is left out. When everything stands, the build looks at each sign once
more against poles, signals, cabinets, trees, walls, buildings and other signs. A hidden STOP or YIELD stops it, any other is listed;
that is guidance in the manual (2A.16, 2A.19). Parked cars are counted but decide nothing, since they come and go. The one-way
signs across a corner, which look at the cross street, are the ones that stay hidden behind walls and houses here and there.

**Turned signs.** Signs at the side of the street are turned 1.5 to 4.5 degrees to their lane, no two alike. The manual wants
them at right angles to the traffic they serve (2A.17), so more than 10 degrees is listed. It does not advise a turn toward the
lane: against glare it has signs turned slightly away from the road. The turn is for looks.

`tools/sight_views.json` has three STOP signs that used to be hidden, for `--auto=shots`.

| Rules | How far they are verified |
| --- | --- |
| 2A.07, 2A.15 to 2A.17, 2A.19, 2D.45, 2G.03, 2G.07 | In the federal text, chapters 2A, 2D and 2G |
| 2B.03, 2B.04, 2B.18, 2B.21, 2B.53, 2B.54, 2C.04, 2C.34, 3A.04, 3B.02, 3B.18 to 3B.21, 3B.27, 3C.03, 3E.03, 4A.07, 4D.01 (crosswalks between corners), 4D.05, 4D.07 to 4D.09, 4F.04, 4F.16, 4F.17, 4H.02, 4H.03, 4H.07 to 4H.09, 4H.11, 4I.03, 4I.05, 4I.06, 8B.03, 8B.04, 8B.06, 8C.02, 8C.03, 9E.02, 9E.07, 9E.09, 9E.11, 9E.12 | From the state adoptions only |
| The clear distances of a stall from a crosswalk and a stop line | Figure 3B-23, which gives them from the Uniform Vehicle Code |
| 10 ft from a hydrant, 50 ft from a railroad | State law, not the manual. Massachusetts has 10 ft for hydrants (700 CMR 5.502); its railroad distance was not looked up |
| The color of the accessible parking sign | Green, as in Indiana and Massachusetts and by the general rule for permissive signs. Minnesota has it in blue and marks that as its own |
| MA 4D.05, MA 4D.07, MA 4H.01 (what Massachusetts adds) | Unverified: the state's text was not read |
| No through face centered on a right-turn lane; two pedestrian heads at every crosswalk | Unverified: no section was found that says it |
| 4F.17, how long yellow and red must be | The manual leaves it to engineering practice; the kinematic equation is this project's choice |

Guidance in the 11th Edition, held as a must here. The build stops on these too, and says which they are:

| Section | Rule |
| --- | --- |
| 2D.45 | How large the letters of a street name are, and no name of a ramp |
| 2A.16 | A street name covers no signal head and touches no wire |
| 4D.09 | The bottom of a face on a post no more than 19 ft up |
| 4F.17 | Yellow from 3 to 6 s, red clearance no more than 6 s |
| 4H.11 | Bicycle yellow of at least 3 s |
| 2B.53 | Arrows that show where a parking rule begins and ends, and a sign for every rule |
| 2B.54 | Parking signs at 30 to 45 degrees to the traffic, inside the stretch they speak of |
| 3B.18 | No stall within 10 ft of a hydrant |
| 3B.27 | No stall within 20 ft of a crosswalk or 30 ft of a stop line |
| 4I.06 | Time to clear a crosswalk at 3.5 ft/s |
| 4I.06 | A walk of at least 7 s |
| 9E.09 | A shared-lane mark well clear of the curb, and none at 40 mph or more |

## Left turns

By itself a map gives lefts a green arrow only, or gaps as well, by the street and the age of the signal: the rule is in
`network.mjs`. `lefts: { protected: 0.5 }` in the map's settings asks for a share instead. `tools/world/lefts.mjs` weighs
the reasons an engineer would have and fills up to about that share in each district, always the same way, and both ways of
a street get the same kind. `node tools/world/build.mjs <id> --check --lefts` lists every signal with its reasons. The
`map` part of the engine tests holds the first map to 45 to 55 in a hundred. How long the queues get is told by
`res://scenes/queue_bench.tscn`; how to run it is written at the top of its script.

`lefts.arrows` names side streets that get a phase for their lefts, by the name of the signal and the way they are bound:
`{ 'Second Street at Pond Road': ['eastbound'] }`. It is of the same kind as the other lefts there. It takes 11 seconds or more
of a cycle from the traffic across from it, so measure with `queue_bench.tscn` before and after. In the first city it paid at
that one signal, where some waited nine minutes. At Granite Street and Quarry Road, and at Mill City Avenue and East Lincoln
Road, where the lefts go on an arrow only, all drivers together waited longer with it, and those were left as they were.

Where heads on two masts hang in one line of sight, `tools/world/sights.mjs` moves them a little along their arms, so that
no driver has one covered by another. The `looks` test sees to it that none is.

## Walks ahead of the green

`tools/world/leads.mjs` gives some of the newer signals a leading pedestrian interval, and it does so by itself in every map:
those near a school or a hospital first, then most of downtown, then some in the other districts where people walk. Signals
on span wire, with an old cabinet or with a five-light left never have one. It is 3 to 7 seconds by the length of the
crosswalk, the same for both ways of a street, and the map says so with `lead` on the phase. The buttons there speak, on posts
of their own where the ones in place are too close together, and NO TURN ON RED goes up for the cars that would turn right into
the walk. `checkLead` in `mutcd.mjs` stops the build when one of these is missing. It all comes after everything else that
stands on the sidewalk, so nothing gets another number for it.

## Signal hardware by region

`equipment: 'southwest'` in a map's settings gives it the hardware usual in California and Nevada. Without it a map has the first
city's. There is one signal trade: the parts have the same keys on both, and `signals/signal_gear.gd` holds what is different about
the names, the walk-through, the guide and the calls. `EQUIPMENT` in `settings.mjs` says which style `designSignal` draws.
All makers and models are invented.

What was looked up, and where:

| What the game has | What it rests on |
| --- | --- |
| Poles of 10.7 m with a street light, straight arms, lit street-name signs of 6 ft and longer, heads at 17 ft or more, low faces at the side, a push button at 3 ft 4 in | The state's Revised Standard Plan RSP ES-7F, signal and lighting standards with 25 to 45 ft arms, as a city's public works department hands it out |
| Backplates in dull black with a yellow reflective border, at least two arrows for two left lanes, more faces at the far left, far right and near side | California MUTCD, Part 4. The border is an option there, not a rule |
| A 24 by 67 by 30 in cabinet: controller, input file, output file with the monitor beside it, power assembly with the flashers, the 24 volt supply, the signal bus relay and the breakers, a police panel | The state's Transportation Electrical Equipment Specifications (TEES) 2020 with its errata, chapter 7, and a cabinet maker's public data sheet for the size |
| Batteries that run the signal for two hours or more, an inverter, a bypass switch of its own, a cabinet of its own on the side | TEES 2020, chapter 4 |

What is this project's own choice: how many signals have batteries (two in three), the mix of loops, video, radar and wireless sensors, four batteries
in a row, where the meter pedestal stands, and dampers on no arm. Nothing was found that is particular to Nevada.

Made simpler than it is: the relays and the field terminals are at the back of a real one, behind a second door. Here everything is
reached from the front. An arm may be longer than the 45 ft of that sheet; the state has other sheets for those, which were not read.

## Flashers over STOP signs

`beacons` in a map's settings hangs flashing lights over the busier crossings that have STOP signs and no signal
(`tools/world/beacons.mjs`). `count` is how many are wanted and `arms` how many of them are on a mast arm; `first: 'arm'` gives the
arms the first choice of places, and `clear` is the least height over the road in feet, 16 without it. The map may get fewer: a
place is taken only when the poles stand clear of the pavement, of signs and their sight lines and of what is already there, and
the wire or arm clears the power lines.

Where all approaches are narrow and meet squarely, four heads hang from one hanger over the middle. Where a street is wide or the
crossing is offset or skewed, there are pairs along the wire, each near the lane it is for.

`check` in the same file holds each of them to the MUTCD, 11th Edition, 4S.01 and 4S.02, and the build stops on a broken Standard: a face for
every approach; red only where there is a STOP sign, and red to all where all of them stop; yellow never to two streets that cross; 50 to 60
flashes a minute, lit for a half to two thirds of each; both reds of one approach together when they are side by side; 12 inch lenses far from the
stop line; the height over the road of 4D. The state's own version of these sections could not be read for Mesa Quieta.

They have a list of their own in `world.json`, `beacons`, which a map may be without. Traffic does not look at them: the STOP signs decide. In each,
`hangers[].on` is the point a hanger swings about, and `drop` how far below it its heads are.

## Lights on STOP signs

`stopLights` in a map's settings gives some STOP signs lights of their own (`tools/world/stop_lights.mjs`): `count` is how many, and
`above` how many of those have a red head over the sign. The others have small LEDs in the border. Each runs on a solar panel and a battery,
so a power outage does not put it out.

An approach gets one for a reason, and the kinds of reason take turns:

- `fast`: the street that stops has 35 mph or more
- `hidden`: past a bend or a crest the sign is seen later than decision sight distance, 2.4 times what it takes to stop
- `crashes`: a made-up history, from the traffic on both streets and the seed

They are at least 520 m apart, one to a junction, never where a flasher hangs overhead or within 260 m of one, nor near a railroad
crossing. At most one in five is at the end of a dead end. A head goes only over a sign without street names, which would be in
its place; with LEDs a thin pipe carries the panel up past the names. All of this comes last and without the build's dice, so nothing else on
the map changes with it.

`check` in the same file holds them to the MUTCD, 11th Edition, and the build stops on a broken Standard. 4S.01 and 4S.05 for a head: red, 8 or 12
inches, 50 to 60 flashes a minute, lit for a half to two thirds of each, two side by side together and two one over the other in turn, and as
Guidance 12 to 24 inches from the sign. 2A.12 for LEDs: red or white, a quarter of an inch at most, in the border or as far in
again, one at each corner and at least one along each side, evenly spaced, all together, never waiting for a car, and dimmed at night.
So eight at the corners alone are not enough.

`stop_lights` in `world.json` has them for the game: the junction and leg (`node`, `leg`), the reason (`why`), the `kind` (`above` or `edge`), the foot of
the post and the way the sign looks (`p`, `f`), how high its middle is and how wide it is (`up`, `w`), how high the post is (`high`), where the
street names begin if it has any (`neck`), and `heads` or `leds`. A map may be without the list. Traffic does not look at it: the STOP signs decide.

## A larger map

Only what is near a player is loaded, drawn and run, and the build holds one row of squares at a time. So the frame does not
get slower with the size of the map. Today's is 10 by 10 km: 290 MB on disk, a build of 1.4 GB of memory and about a minute.
This is what is left to do first.

For twice the area (14 by 14 km):

- **Disk and time.** About 580 MB and two minutes. A download of that size needs a thought. `chunks/` is most of it.
- **What is read whole.** `world.json` (signals 1.6 MB, lanes 1.3, streets 0.8, water mains 0.8) and `grid.json` (2.1 MB) grow with
  the area, and so does the time to start. Every signal is made at the start, because dispatch, jobs and the map look through all
  of them. Water mains and the grid could go by region next, the way lanes do now.
- **Lists that are gone through whole.** `Signals.refresh` looks at every signal twice a second. It wants the squares that
  `Traffic` uses for streets.

For four times the area (20 by 20 km), all of that and:

- **Precision.** Past 8 km from the middle a position is only good to a millimeter: thin layers flicker and hands shake. The
  origin has to move with the player. Everything that keeps a place as it is (jobs, saves, what goes over the network, shaders
  that read world positions) would have to say which origin it means. This is the largest piece of work.
- **Lane numbers over the network** are 16 bits, up to 32,767. There are 7,935 lanes now, so four times as many is just under it.
- **The far view.** `far.bin` is one file with an index in `world.json`: 120 MB, which is fine, but the index should go into it.
- **The plan.** River, freeway, rail and districts of a map are drawn for its size. A larger one needs a plan of its own, and
  the build looks through all streets for some checks, so its time grows faster than the area.
