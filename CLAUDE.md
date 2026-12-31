# City Works Simulator

A game about the people who keep a city running, made with Godot 4.8 and GDScript. The tools that build its maps are
Node scripts with no packages to install. This repository is public: see "Never commit" below.

## Where to read first

- `README.md`: the trades, how to run from source, and where things are
- `docs/design.md`: how the game works, and how to add a trade, a kind of call or a fault
- `docs/testing.md`: every test and how to run just that one
- `docs/maps.md`, `docs/signs.md`, `docs/sound.md`, `docs/performance.md`, `docs/releasing.md`, `docs/roadmap.md`

When a change makes one of these wrong, correct it in the same commit. What players will notice also goes in `CHANGELOG.md`.

## Build and test

- Build the maps before anything else, `game/maps/` is not in git: `node tools/world/build.mjs <id>` (`merrimack`, `mesaquieta`).
- After adding or merging scripts, run `godot --headless --path game --import`. Until then new classes are "not declared".
- `node tools/test.mjs [godot] [how many at once] --only=<prefixes>` runs parts of the tests, `--list` names them all. A name
  that fits no part runs nothing at all, so check that the output lists what you meant to run.
- The full suite takes hours of processor time. Run the parts your change touches here, and leave the rest to GitHub.
- Don't edit files or merge in a checkout while its tests run: each part loads the scripts afresh.
- Tests roll fixed dice. Repeat a failure with the `--dice=` it prints, then mend the game or the test. Never look for a number
  that passes, and never loosen a check to get something through.
- A test never touches a saved career, and makes no sound on somebody's speakers.

## Writing code

- For anything left to chance use `Dice` (`Dice.of("name")`, `Dice.shake`), and `Dice.task` for work on another thread. Never
  `randi()`, `randf()` or `shuffle()`: they make tests differ from run to run.
- Follow the budget in `docs/performance.md`. The game has to stay smooth on modest computers. Something new costs nothing
  where it isn't in use.
- Anything that happens in the city has to work for players who share it, and in a saved game. Older saves must still open.
- What arrives over the network is checked before it is used.
- Windows, macOS and Linux are all supported. Keep paths and tools portable.
- A change to what a built map holds needs a decision about maps players already have: see `tools/world/shape.mjs`.

## What players read and hear

- Write the way people talk: short, natural sentences in American English.
- A new radio line is only text in `game/sounds/dispatch/`. If a name sounds wrong, say how it sounds in `OWN` in
  `game/scripts/speech/pronounce.gd`.
- Nobody ever has to speak into a microphone to play. Everything heard also has a caption.

## Rules of the world

- Signs, signals and markings follow the MUTCD. The map build and the tests check it. Never weaken those checks.
- The cities, companies, brands and models are invented. Use no real brand names, logos, seals or liveries.
- Sounds are CC0 or made in code. List every recording in `game/data/recordings.json`.
- Take only facts from manuals, books and websites, never their text or pictures.

## Never commit

- Names, emails, addresses, account names or anything else about a real person, in code, tests, examples, logs or screenshots
- Keys, tokens or passwords
- Paths from somebody's own computer, links to private chats or sessions, or notes that are only for you
- Anything from the folders in `.gitignore`

Look through the staged changes and the message for these before each commit, and stage files by name.

## Git

- Work goes to `next`, or to a branch from it. `main` holds what is released.
- Say in the commit message what changed for the game and why. It has to make sense by itself.

## Things that are easy to forget

- Upload release files with `<file>#<basename>` so each label is the original file name.
- When renaming the "Build & Test" job, update the branch protection rule in the same change.
- To add a test runner, add a number to `shard` in `test-build-pr.yml`.
- After changing `tools/containers_art.mjs` or `game/data/containers.json`, run `node tools/containers_art.mjs`.
- Run `node tools/dpw/lots.mjs [map]` again after the map is rebuilt.
- Sign a built Mac app with `node tools/package/sign.mjs <folder>` after the maps are added, on a Mac.
- After changing anything in `native/speech`, commit the libraries that the "Speech library" workflow builds.
