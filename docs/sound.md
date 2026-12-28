# Sound

Nearly every sound is made in code when it is first needed. The radio's voices are recordings (`tools/voice`). All of them
are leveled in one place, so none has to be turned up or down where it is played.

## How loud things are

[`game/data/loudness.json`](../game/data/loudness.json) gives every sound a tier, and the gain in dB that puts it there.
`Loudness` applies the gain when the sound is made. The level is what somebody hears right beside it, weighed the way ears
weigh pitch, over the loudest tenth of a second. Think of a player with headphones.

| Tier | dB | What belongs there |
| --- | --- | --- |
| `alarm` | -10 | horns and voices of building alarms. The Alarms slider starts at -6, so it is -16 as the game comes, and it goes no higher than 0 |
| `gong` | -13 | alarm bells and home smoke alarms, -19 with the slider |
| `horn` | -16 | air horns and the horns of vehicles and trains. Nothing in the city is louder |
| `warning` | -18 | what has to be noticed: sirens, back-up beepers, the police whistle, crossing bells, a crash |
| `speech` | -20 | the radio and what rings. All else is measured by it |
| `work` | -22 | machines, saws, water, trash in the hopper |
| `tool` | -26 | hand tools, keypads, doors, fare box, the locator tone of a walk button |
| `detail` | -30 | clicks, cloth, a sip |
| `engine` | -32 | what never stops while you drive: motors, tires |
| `music` | -32 | under it all |
| `step` | -36 | your footsteps at a run on pavement; less when you walk |
| `faint` | -40 | rain, the hum of a cabinet |

Engines are lower than the machines on them because they go on for minutes, and most of what they are is too deep to count
here.

## A new sound

1. Make it with `Sounds._shot`, `Sounds._finish_loop`, `TrashSounds._one` or `Tones._make`, which take its name.
2. Give the name a tier in `loudness.json`, with 0 for the gain.
3. Run `godot --headless --path game res://scenes/sounds_test.tscn -- --test --set`. It writes the gains down.
4. Run it again without `--set`. It finds sounds in the code by itself, so one without a tier fails. So does one that is
   3 dB off, is cut off at the top, clicks where it starts again, or has a clear note above 2.6 kHz.

`volume_db` is for making a sound quieter than its tier: far from its work, or idling. The test fails if the code sets one
above 0. A sound placed in the world grows no louder than its tier, however close the ear is.

## The net under it

Hard limiters catch what is left, such as many sounds at once: -8 dB on the City bus, -4 on Engines, -3 on Alarms and
-2 on everything. Engines have a bus of their own, so their deep hum doesn't push the rest down, and the City slider moves
both. A storm, a siren and a truck backing up, all right at the ear, stay under the limit. The limiters take about a
thousandth of one processor core.
