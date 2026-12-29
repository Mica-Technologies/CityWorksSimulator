# Discord status

While Discord is running on the same computer, it shows what the player is doing:

> **City Works Simulator**
> On a call: Light out
> Signal technician in Merrimack
> 12:40 elapsed

The first line is the job in hand, or where the player is between jobs. The second is the trade and the city, or "Practicing
as a..." without a career. Playing together, it also says how many are there, as in 2 of 8. The time is that of the job, or of
the day's work between jobs. In free roam the lines are "Exploring Merrimack" and "Free roam", with no picture of a trade.

**Settings, Game, Discord status** has three choices: *Off*, *Just the game*, and *What I'm doing*, which is how it starts.

## What it never sends

No player's name, no career's name, no address, nothing anybody typed, and no street. A paramedic's calls go without what is
wrong with the patient. Nobody can ask to join, since playing together is for one network. `words` in
`game/scripts/core/discord.gd` puts together everything that is sent, from the few facts in `look`, and `discord_test` looks
for names in it. A new trade needs a line in `ROLES` there, a picture, and a row below; the test says so.

## How it works

The game talks to the Discord program through its local connection: a named pipe on Windows, a socket on macOS and Linux.
Godot opens both by itself (`FileAccess` and `StreamPeerUDS`), so there is no library to build, sign or license. All of it
happens on a thread of its own (`game/scripts/core/discord_line.gd`). It looks for Discord every 30 seconds, and changes the
text at most every 15 seconds. Without Discord, nothing happens.

Under the setting it says whether the game is connected, and each change goes in the log as a line that begins with
`Discord:`. On Windows a read from a pipe cannot be cut short, so when somebody takes the call and never answers, the game
leaves that thread behind after 12 seconds, tries the other pipes, and comes back to that one later.

Tests and runs without a window never show up in Discord. `--discord-at=<where>` makes them talk to a stand-in,
`tools/discord/fake.mjs`. `tools/smoke.mjs` does that with every build on its own system, and prints whether it got through.

## The application in Discord's developer portal

Its id is `APPLICATION` in `game/scripts/core/discord.gd`. It is public. With an empty one the whole feature sleeps.

To put in the pictures, or change them:

1. Open <https://discord.com/developers/applications> and choose the application. Its name is what Discord shows as the game's,
   so it should be *City Works Simulator*.
2. Choose **Rich Presence**, then **Art Assets**.
3. Choose **Add Image(s)** and pick every file in `docs/discord/art`. Each one's key has to be the file's name without `.png`,
   exactly as in the table. A key can't be changed later, only deleted and added again.
4. Choose **Save Changes**. New pictures can take some minutes to show.

Until then the text shows without them.

| Key | File | Shown for |
|---|---|---|
| `logo` | `logo.png` | the game, large |
| `role_signal` | `role_signal.png` | Signal technician |
| `role_fire` | `role_fire.png` | Life safety technician |
| `role_power` | `role_power.png` | Power line worker |
| `role_water` | `role_water.png` | Water system operator |
| `role_paving` | `role_paving.png` | Paving crew member |
| `role_sanitation` | `role_sanitation.png` | Sanitation worker |
| `role_bus` | `role_bus.png` | City bus driver |
| `role_road` | `role_road.png` | Road crew member |
| `role_snow` | `role_snow.png` | Snowplow driver |
| `role_tow` | `role_tow.png` | Recovery operator |
| `role_radio` | `role_radio.png` | Radio technician |
| `role_cell` | `role_cell.png` | Cell technician |
| `role_dispatch` | `role_dispatch.png` | Dispatcher |
| `role_engine` | `role_engine.png` | Firefighter |
| `role_medic` | `role_medic.png` | Paramedic |
| `role_police` | `role_police.png` | Police officer |
| `role_parking` | `role_parking.png` | Parking enforcement officer |
| `role_sweep` | `role_sweep.png` | Street sweeper |
| `role_zone` | `role_zone.png` | Work zone technician |
| `role_metro` | `role_metro.png` | Metro train operator |

The pictures are drawn from the game's own icons. To draw them again:

```
godot --headless --path game -s ../tools/discord/art.gd
```
