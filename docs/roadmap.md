# Where things stand

Last updated 2026-12-30. What is in the game, what is known to be wrong, what nobody has tried yet, and what comes next.

Pre-releases are on the [releases page](https://github.com/Mica-Technologies/CityWorksSimulator/releases), and the
[changelog](../CHANGELOG.md) says what changed in each. `next` is where work comes together, and `main` follows it once the
tests have passed.

## What is in

- **Nineteen trades**, each with its own career, truck, guide, lessons and walk-through: traffic signals, paving, road crew
  and work zones; power, water, radio and cell; sanitation, street sweeping, snow and ice, and recovery; life safety, firefighting,
  paramedics, police traffic detail and the dispatcher; the city bus and the metro.
- **Two cities**: Merrimack, 10 km across, with 255 signals, 39 buildings to walk into, five bus routes and two metro lines, and
  Mesa Quieta in the desert Southwest, an early look, with every trade but the metro and snow plowing.
- **Shared systems**: working days, saving, food, drink and rest, fuel, a work bicycle for every crew, a phone, a tablet and
  a desk computer, weather and storms, crashes, a spoken dispatcher,
  first steps for a new player, and play by keyboard, mouse or controller.
- **Playing together**: up to eight people on a local network.
- **Installers** for Windows, macOS and Linux.

## Known to be wrong

- **Memory.** Video memory stays within its budget on a round of the buildings, and ends a little over it on Low and High after a
  dozen trades in one game. Whether 8 GB of memory is enough on Low has not been tried.
  [performance.md](performance.md) has the numbers.
- **The game can crash while the city loads.** It is rare, and rarer since the first pre-release, but not ruled out: the engine
  can trip over itself when two threads run the same untyped line for the first time.
  [testing.md](testing.md#good-to-know) says how to keep new work clear of it.
- **Cars drive through some obstacles** other than the ones they are told of. At a busy junction two of them can still brush
  past each other now and then, most often a bus or a truck that turns.
- **A call left half done starts over** for somebody who helps out in a trade that another player keeps the books of. One
  moment starts over for anybody: a crash whose cars are still sliding when the police officer leaves.

## Not tried yet

These have tests that nobody has seen pass in a window since the last changes to them:

- the view from the seat of every vehicle: `cabs`
- `tow_b`, `tow_c`, `paving_b`, `paving_c`, the `road` runs after the first, `police`, `police_c`, `bus_b` and `trash_crush`
- `metro`, `saving`, `walkers`, `parking`, `fuel` in trades other than the first, and `perf --only=visit` on every preset

And these have no test that can answer for them:

- two real computers and a real microphone
- a real controller of any make: the tests send what one would
- a dispatcher handing jobs to a second real player
- any computer with 8 GB of memory, or with integrated graphics on Windows or Linux

## Not there yet

- **Work zones:** no pilot car.
- **Dispatcher:** police officers, fire crews and ambulances that are sent to a place near a player really come. Most other
  crews the computer sends exist on the console only, and what they mend was never broken in the street.
- **Metro elevators:** Lowell Street, Granite Crossing, Mast Road, Merchants Way, Union Square, Brickyard, Coopers Landing and
  South Bank have only stairs. There is no room for a shaft where they are now, so parts of them have to be laid out again.
- **Fuel:** drivers at the pumps stay in their cars, other players don't see a hose, and in a shared company cars visit
  only the stations near the host.
- **Playing together:** you see another player's work but can't share every step of it. You can fix their valve or their radio
  site and load their garbage truck, not roll their asphalt.

## Next

1. **See the runs above pass in a window**, and try playing together on two real computers.
2. **A livelier radio.** Dispatch and the talk in the background use 10-codes, repeat themselves less, and have voices that
   sound more natural and say every name right.
3. **A larger map.** It waits for the memory to come down.

**Recordings.** Every line the dispatcher and the bus can say is recorded, with street, building and stop names, and the `voices` test
fails when one is missing. So whoever adds a line, a street or a building lists the new lines, and they are recorded together with
`node tools/voice/build.mjs` ([how](../tools/voice/README.md)) before the work goes to `main`.
