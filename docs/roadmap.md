# Where things stand

Last updated 2026-12-23. What is in the game, what is known to be wrong, what nobody has tried yet, and what comes next.

There is no release yet. `next` is where work comes together, and `main` follows it once the tests have passed.

## What is in

- **Eighteen trades**, each with its own career, truck, guide, lessons and walk-through: traffic signals, paving, road crew
  and work zones; power, water, radio and cell; sanitation, snow and ice, and recovery; life safety, firefighting,
  paramedics, police traffic detail and the dispatcher; the city bus and the metro.
- **One city**, Merrimack: 10 km across, 255 signals, 39 buildings to walk into, five bus routes and two metro lines.
- **Shared systems**: working days, saving, food, drink and rest, fuel, a work bicycle for every crew, a phone, a tablet and
  a desk computer, weather and storms, crashes, a spoken dispatcher.
- **Playing together**: up to eight people on a local network.
- **Installers** for Windows, macOS and Linux can be built. None has been published.

## Known to be wrong

- **The first run on GitHub failed.** Four tests of the whole set did not pass, and they block a pre-release:

  | Test | What it said |
  |---|---|
  | `street-paving` | the flaggers' paddles did not turn at one trench job |
  | `street-zone-flag_busy` | on a busy street people waited too long, an ambulance was held up, and the job got 76 marks |
  | `saving-power` | a script error in `Truck.be_van` when a game begins in a trade with a van. Every check of the saving itself passed |
  | `utilities` | squares of the map were made while the street lights changed |

- **The recovery operator's crash call** gets stuck in a window when the cones go out (`--auto=tow`).
- **Inspecting a work zone** fails in a window: there is nothing to press where the walk-through points (`--auto=zone`).
- **Memory.** Video memory stays within its budget on a round of the buildings, and ends a little over it on Low and High after a
  dozen trades in one game. Whether 8 GB of memory is enough on Low has not been tried.
  [performance.md](performance.md) has the numbers.
- **Trash can fall outside the truck.** What drops into the hopper sometimes goes over the left edge.
- **Cars drive through some obstacles** other than the ones they are told of.
- **A call left half done starts over** in most trades. Only signals, power, water, the road crew, radio and cell take it up
  where it was, and none does while playing together.

## Not tried yet

These have tests that nobody has seen pass in a window since the last changes to them:

- the view from the seat of every vehicle: `cabs`
- `tow_b`, `tow_c`, `zone_b`, `paving` to `paving_c`, all the `road` runs, `police`, `police_c`, `bus_b` and `trash_crush`
- `metro`, `saving`, `walkers`, `parking`, `fuel` in trades other than the first, and `perf --only=visit` on every preset

And these have no test that can answer for them:

- two real computers and a real microphone
- a dispatcher handing jobs to a second real player
- any computer with 8 GB of memory, or with integrated graphics on Windows or Linux

## Not there yet

- **Work zones:** no pilot car. People on foot don't take the detour around a closed sidewalk. Other trades could ask for a
  zone as a job (`ZoneCrew.request`), but none does.
- **Dispatcher:** most of the crews the computer sends exist on the console only. Nobody sees them in the street, and what
  they mend was never broken there.
- **Fuel:** drivers at the pumps stay in their cars, other players don't see a hose, and in a shared company cars visit
  only the stations near the host.
- **Playing together:** you see another player's work but can't share every step of it. You can fix their valve or their radio
  site, not roll their asphalt.

## Next

1. **Fix the four failing tests**, then the two that get stuck in a window.
2. **Load the city around every player**, so that people who play together can be far apart. This is being worked on.
3. **A larger map.** It waits for the step above, and for the memory to come down.
4. **The first pre-release.** `node tools/test.mjs` passes, the played runs have been gone through once, and then the release
   workflow on GitHub ([releasing.md](releasing.md)). [CHANGELOG.md](../CHANGELOG.md) has what goes in the notes.

**Recordings.** Every line the dispatcher can say is recorded, street and building names too, and the `radio` test fails when
one is missing. So whoever adds a line, a street or a building lists the new lines, and they are recorded together with
`node tools/voice/build.mjs` ([how](../tools/voice/README.md)) before the work goes to `main`.
