# Building and releasing

| | |
|---|---|
| `node tools/test.mjs` | loads every script and runs the tests that need no screen |
| `node tools/export.mjs <target>` | builds the game into `export/<target>` |
| `node tools/smoke.mjs export/<target> [version]` | starts that build with no window and checks that the map opens |
| `node tools/package.mjs <target> <version>` | makes its installers in `export/packages`, on a machine of that kind |

Targets are `windows-x64`, `windows-arm64`, `linux-x64`, `linux-arm64` and `macos-arm64`. Each needs its
Godot export template.

## On GitHub

- **Test Build (Pull Request)** builds the map, runs the tests, and exports and starts the Linux game. It runs
  on every pull request. Its job, `Build & Test`, is the check to require once pull requests are required.
- **Build Release/Pre-Release** is started by hand: Actions, then Run workflow, then choose. It runs the same
  tests, builds all five targets, and on a machine of each kind starts the game, makes the installers, installs
  twice (the second is an upgrade) and starts the installed game. Only then does it tag and publish.

## Version numbers

They are worked out, never typed. A release is `v0.1.N`, one more than the last. A pre-release is on its way to
the next one: `v0.1.N-pre.<date and time>.g<commit>`. The first two numbers come from `config/version` in
`game/project.godot`. For a milestone, change it there (`1.0.0-dev` for 1.0) and the count starts again at 0.

## What goes out

| | |
|---|---|
| Windows | setup program (for one user, or everyone), and a `.zip` |
| Mac | `.dmg` and `.pkg` |
| Linux | `.deb`, `.rpm`, `.AppImage` and `.tar.gz` |

A newer installer replaces an older version in place, and leaves the player's saves alone. That depends on
`AppId` in `tools/package/windows.iss`, the Mac bundle identifier and the Linux package name: never change them.

The builds are not signed with a paid certificate, so Windows and macOS warn at the first start. The release
notes tell players what to choose.
