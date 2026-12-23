# Maps

The game opens any folder in `maps/` that has a `map.json`. With more than one, the front page offers a
choice. It looks beside the project, beside the program, and in the player's own data folder.

## Adding one

1. Copy `tools/world/maps/merrimack.mjs` to `tools/world/maps/<id>.mjs`.
2. Change the plan: size, river and freeway (leave either out if there is none), arterials, the grid of
   districts, street names, and the list of settings it exports by default.
3. Build it: `node --max-old-space-size=12000 tools/world/build.mjs <id>`. It writes `game/maps/<id>/`.
4. The build checks every signal against the MUTCD and stops on any Standard that is broken.
5. Run the `map` part of the engine test. It covers every map it finds.

Nothing in the game names a map or a place, so no game code changes. A saved career belongs to the
company, not to the map.

What is New England's and not the map's: the house and building styles, the trees and the signal styles
in the tools. A map in another region would want its own there.

A railroad is optional: export `rail: { x, name }`, where `x(z)` is the track. The build finds the streets it
crosses, levels them, and marks them; the game adds the gates and ties in the nearest signal.

Buildings the player can go into are optional too: `premises`, a list of `{ id, plan, name, near, districts, size,
door, number }`. The build finds each a level lot beside a street that runs east and west, levels it, keeps other
buildings and trees off it and makes the drives. `plan` is a file in `game/data/life/sites`, which also says how
large the lot is, which side faces the street (`front`) and where the drives meet it (`drives`). An `optional` one
is left out if no lot fits. `trade` names the crew that works out of it.

`substations`, a list of `{ id, name, near }`, says where the power company takes its power. The build finds a lot
for each and lays the grid from there: feeders along the main streets on poles, or under them in the center, a fuse
where each street leaves the line, transformers, and a wire to each house. Every window, signal and street light
knows its transformer. With no list there is one substation.

The crews' shops and the public safety building are drawn by `node tools/plans/shops.mjs` and
`node tools/plans/public.mjs`: rooms, doors and furniture go in, and walls, windows, alarms, sprinklers, exit signs
and emergency lights come out.

## What the folder holds

| File | |
|---|---|
| `map.json` | name, region, size, number of signals, local rules and agency names |
| `world.json` | street network, lanes and the full design of each signal |
| `radio.json` | where the radio sites stand, how high the ground is, and what is built on it. `node tools/world/radio_map.mjs <map>` writes it alone. A map without it has no radio trade |
| `chunks/` | each 200 m square in full detail |
| `far.bin` | the light version of every square |
| `prefabs.bin` | houses, trees and street furniture |
| `grid.json`, `grid.png` | the power grid: poles, transformers and street lights, and which transformer feeds each spot |
| `map.png` | the drawn map for the tablet |
