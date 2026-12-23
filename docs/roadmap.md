# Where things stand

Last updated 2026-12-23. What is merged, what waits on a branch, and what is still to be built.

## First, on `main`

Bicycles, the fitted-out stations and shops, and paving were each tested alone. They have not been tested
together since they were merged. Build the map, then play:
`bases`, `bikes`, `paving`, `paving_b`, `paving_c`, `water`, `water_b`, `water_c`, `water_d`, `radio_a`,
`alarm_c`, `menus`, `devices`, `ls`, `lesson`, `shift`, and `net_host` with `net_join`.

## Waiting on a branch

Merge one at a time, in this order. Rebuild the map after each, because most of them change it. They meet in
`game.gd` (the list of trades), `play_test.gd`, `ui.gd`, `windows.gd`, `tools/world/build.mjs`, the README and
`docs/testing.md`.

| Branch | What it is | What is left |
|---|---|---|
| `fire-work` | Emergency lights and exit signs, calls in all 22 buildings, firefighters who walk in | Rerun `alarm` to `alarm_d`, `menus`, `title`, `ls`, `input_`, `lesson`, `shift`, `fire`. Merge first: `main` can crash while walking through a very large building (more than 64 reflection probes), and this branch fixes it |
| `power-work` | The power company and street lighting, 23 kinds of job | `power_c`: the tree job parked the truck out of reach; the fix is in but has never run. Also never run: storm outages for a second player, and hydrants kept off the new poles. It fixes the reflection probes in its own way: keep one of the two fixes |
| `cell-work` | The cell carrier, 17 kinds of job | `cell_e`: coverage was too weak in one check; the fix has not run. Rerun `radio_a` to `radio_e`, whose files it shares. A roof box cuts into the cable bridge at the roof site |
| `trash-work` | Sanitation and the road crew | `trash_arm` failed on `--seed=3` and `--seed=7`: the side loader got stuck. The fix loads but has not been played. Rerun every `trash` and `road` part; `road_day` has never run. Look at new pictures of cracks, saw cuts and sealant |

## Still to build

- **Dispatcher:** hand jobs to every trade and to other players, such as a downed pole to the power company.
- **Recordings:** 21 "Fire desk" lines are missing for newer buildings, so the `radio` test fails. Run
  `tools/voice/build.mjs` once, after every trade is merged. It needs Piper and its four voices.
- **Playing together:** radio repairs, water, paving, power outages and turnouts are not shared yet. Nobody has
  tried two real computers or a real microphone.
- **Signal technician:** start the day at the signal shop. Guide pages for the detector types.
- **Bicycles to ride:** a technician can take a bicycle to a job close by. It carries a small bag of supplies,
  not what the truck does.
- **A new name:** the game becomes City Works Simulator, since it is no longer only about technicians. Change
  the project name, the packages, the README and the docs in one commit, after the four branches are merged and
  before the first release: the installers' ids cannot change after that. Saves come along from the old folder.
- **More roles, later:** bus driver first (routes, stops, passengers, a timetable, priority at signals), then
  snow plow and salt, tow truck, fire engine crew, train engineer, street sweeper, tree crew and police traffic
  detail. Each uses something the city already has.
- **Wording:** go over everything the player reads, in every trade, and say it the way a person would. "The
  fault is put right" is the kind of line to replace: "Fault fixed" or "You fixed the fault" is friendlier.
- **Speed:** big buildings draw about 1,500 separate wall meshes; joining them is the main saving.
- **Looks:** older vehicle shapes, bare upper walls in some shops, the title camera close to the van, blocky
  close-ups of the street light head and fallen limbs, and speckled shadows on bark.
- **Small things:** the hint row says "tablet" when Tab brings out the phone. A repaired LED is not saved.
- **Release:** bring the README up to date, run `node tools/test.mjs` and every play-through, build the
  packages, and run the GitHub workflows for the first time.

More maps come later. See [maps](maps.md) for how one is made.
