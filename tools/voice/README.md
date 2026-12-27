# The dispatcher's voices

The police, fire and city works dispatchers, and the crews that answer, are recorded once with a
text-to-speech program and shipped as recordings. The game needs none of what is listed here.

```
node tools/voice/build.mjs <folder with piper and the voices> [map, merrimack] [--maps=<folder>] [--list] [--retake] [--again] [--only=<words>]
node tools/voice/build.mjs --count [map] [--maps=<folder>]
node tools/voice/build.mjs --check [map] [--maps=<folder>]
```

It needs ffmpeg on the path, and the map built first. It writes to `game/sounds/dispatch/`:

| File | What is in it |
|---|---|
| `phrases.json` | Written by hand: the phrases, the units, and which voice each has. The game reads it too |
| `general.bank`, `general.json` | The phrases every map shares |
| `<map>.bank`, `<map>.json` | One map's own: every signal by name, every street, crossing, building and bus stop, and units the first map has not |

The bank of a map that is a download of its own (`apart`, see `docs/maps.md`) goes to `game/sounds/maps/`, which no build of the
game takes along. `tools/pack_map.mjs` puts it into the map's pack, as `voice.bin` and `voice.json`.

`sounds.json`, beside this file, says how names are pronounced that Piper reads wrongly: it takes "Cholla" for "Kolla". They
are written in Piper's own signs. Tried with `piper-tts` 1.9.2; a Piper that doesn't know `[[ ]]` can't record them.

A bank holds many Ogg files. All begin with the same 4 kB, so that is kept once, at the front; the `.json`
says where each clip is and how long. These are not resources to Godot: an export has to include
`sounds/dispatch/*` by its filter.

`--check` names every line that has no clip, and every phrase that the code asks for by name and `phrases.json` does not
have. It needs only the map. It is the `voices` part of the tests, and fails when there is one.

After a change to `phrases.json`, or to the street names, run it again: only what is new is recorded. On a computer
that has never recorded, the clips already in the banks are kept as they are and only the missing ones are said.
The ffmpeg must have the libvorbis encoder (on macOS, Homebrew's `ffmpeg-full`).

Another map needs a bank of its own, and `--count` says how many clips it takes without recording any: `--maps=` is
the folder its own folder is in, when that is not `game/maps`. If the map has units of its own (`units`, see
`docs/maps.md`), what is said by them or about them goes in its bank too. Once it is recorded, take `voice: ''`
out of the map. Until then its dispatcher leaves the places out, and says nothing of units nobody recorded.

`--list` shows what would be said. The build measures every clip and names those whose length or loudness is
not what their words should give, which is how a clip with lost or invented words shows. `--retake` says those
again: no two takes are alike. `--only=` tries out the few lines that have those words, and packs nothing.

The pauses are held to the lengths in `HUSH` in `build.mjs`: a voice left to itself breathes for as long as it likes at a
comma. Every sentence is recorded alone for it. When the game joins clips, it adds a little after a full stop: `GAP` in
`game/scripts/radio/phrase_bank.gd`. After a change to the pauses, or to a voice, use `--again`.

The whole of a phrase is one clip wherever there are few enough of them. The joins are at commas and full
stops only. A phrase that ends in a comma keeps the voice up, for the place that follows. Clock times are
recorded whole, every five minutes, because a number said by itself comes out badly.

`node tools/voice/measure.mjs` measures the example exchanges that the test makes:

```
godot --headless --audio-driver Dummy --path game res://scenes/radio_test.tscn -- --test --render
```

## Licences

| What | Licence | Where from |
|---|---|---|
| Piper, the program | MIT | https://github.com/rhasspy/piper |
| Voice `ljspeech`, medium | Public domain | https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_US/ljspeech/medium, from https://keithito.com/LJ-Speech-Dataset/ |
| Voice `kristin`, medium | Public domain | https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_US/kristin/medium, from https://librivox.org |
| Voice `john`, medium | Public domain | https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_US/john/medium, from https://librivox.org |
| Voice `norman`, medium | Public domain | https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_US/norman/medium, from https://librivox.org |

Piper comes with eSpeak NG (GPL-3.0), which turns the text into sounds of speech. Neither is shipped.
