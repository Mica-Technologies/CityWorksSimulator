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

- **Work zones:** `zone` and `zone_b` have not been played with a window yet, nor `paving` to `paving_c` since they got signs
  and flaggers. There is no pilot car, and people on foot do not take the detour round a closed sidewalk. Other trades can
  ask for a zone (`ZoneCrew.request`), but none does yet.
- **Dispatcher:** crews sent by the computer drive and work on the console only: nobody sees them in the street,
  and what they mend was never broken there. Handing jobs to a real second player has not been tried.
- **Recordings:** 21 "Fire desk" lines are missing for newer buildings, so the `radio` test fails. Run
  `tools/voice/build.mjs` once, after every trade is merged. It needs Piper and its four voices.
- **Playing together:** nobody has tried two real computers or a real microphone. Another player's work is shown but
  not shared step by step: you can mend their valve or their radio site, not roll their asphalt.
- **Speed:** a big building's walls and fixtures are joined now. What is left is its lights: the hospital has 837,
  and all of them count while the player is near it. Room signs and smoke detectors have far more triangles than show.
- **Release:** bring the README up to date, run `node tools/test.mjs` and every play-through, build the
  packages, and run the GitHub workflows for the first time.

More maps come later. See [maps](maps.md) for how one is made.
