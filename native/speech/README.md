# The voice of the radio

The dispatcher, the crews, the bus and the posts at crossings speak with voices that the game makes while it runs. Any
text can be said, so a new line in [`phrases.json`](../../game/sounds/dispatch/phrases.json) needs nothing else.

| Part | Where |
| --- | --- |
| Text to sounds: numbers, 10-codes, times, abbreviations, names | [`pronounce.gd`](../../game/scripts/speech/pronounce.gd), with the dictionary `game/speech/words.gz` |
| Sounds to speech, on a thread of its own, and the lines that are kept | [`speech.gd`](../../game/scripts/speech/speech.gd) |
| The model (Kitten TTS 2 Nano, Apache 2.0) and ten voices | `game/speech/speech.ort`, `game/speech/voices.bin` |
| The library that runs the model | this folder, built into `game/speech/bin` |

It takes about a tenth of the time that saying the line takes, on two threads of a fast computer. Nothing goes over the
network. Where the library cannot run, the captions go on without sound.

**A name sounds wrong?** Say how it sounds in `OWN` in `pronounce.gd`, and hear it:

    godot --headless --path game res://scenes/speech_test.tscn -- --test --say="Next stop, Calle Agave." --out=<folder>

The `speech` test fails for a word of the phrases or a name of the map that no dictionary has.

**A person's voice** is a voice, a pace and a pitch under `voices` in `phrases.json`. The voices are eleanor, martha, serena,
iris, grace, edith, otis, vincent, max and danny.

## The library

`speech.c` is a thin layer between Godot and [ONNX Runtime](https://github.com/microsoft/onnxruntime), which is built from
its source with only the operations this one model uses (`operators.config`) and linked into the same file. So it is 2 to 5 MB, and
needs nothing installed.

On macOS and Linux the library also looks after the memory of the model. A long line takes about 150 MB while it is made, and that
goes back to the system right after it. With the systems' own `malloc` some 250 MB stayed taken. What remains is about 80 MB.

The files in `game/speech/bin` are kept in the repository. When anything in this folder changes, the workflow
[Speech library](../../.github/workflows/build-speech.yml) builds them for all systems: download what it made and commit it. The two
for macOS go into one file first:

    lipo -create cityspeech.macos.arm64.dylib cityspeech.macos.x64.dylib -output game/speech/bin/cityspeech.macos.dylib
    codesign --force --sign - game/speech/bin/cityspeech.macos.dylib

To build on one's own computer: `native/speech/build.sh <windows|linux|macos> <x64|arm64> <folder>`. On Windows run it from Git
Bash. A system that has no library yet can be tried without `SPEECH_STATIC`: then ONNX Runtime 1.23.2 from its release page
has to lie beside the library.

## Another model

It has to take the same three inputs (`input_ids`, `style`, `speed`). Convert it with
`python -m onnxruntime.tools.convert_onnx_models_to_ort <folder> --enable_type_reduction --optimization_style Fixed`
from onnxruntime 1.23.2, replace `operators.config` with the one that comes out, and build the library again.
