# Building and releasing

| | |
|---|---|
| `node tools/test.mjs` | imports the project, loads every script and runs the tests that need no screen |
| `node tools/export.mjs <target>` | builds the game into `export/<target>` |
| `node tools/smoke.mjs export/<target> [version]` | starts that build with no window and checks that each map in it opens |
| `node tools/pack_map.mjs <id> <version>` | packs a map that is a download of its own: see [maps](maps.md#a-map-that-is-a-download-of-its-own) |
| `node tools/package.mjs <target> <version>` | makes its installers in `export/packages`, on a machine of that kind |

Targets are `windows-x64`, `windows-arm64`, `linux-x64`, `linux-arm64` and `macos-universal`. The last is for
Apple silicon and Intel in one. **Intel Macs are untested:** that half has only been started without a window, on Apple
silicon through Rosetta, and nobody has seen it draw.

## Cut a pre-release

In the browser: Actions, **Build Release/Pre-Release**, Run workflow, then choose the branch and the kind. Or:

```
gh workflow run test-build-pr.yml --ref main
gh workflow run build-release-pre-release.yml --ref main -f kind=dry-run
gh workflow run build-release-pre-release.yml --ref main -f kind=pre-release
```

| Kind | |
|---|---|
| `dry-run` | builds, starts, packages and installs everything, and publishes nothing. It leaves the tests out, so it works while one is failing. The installers are at the foot of the run's page for a week |
| `pre-release` | the tests, then all of that, then a tag and a GitHub pre-release. From any branch |
| `release` | the same as a full release. From `main` only |

When the first command has passed on the very same files, on any branch, the release goes by that and builds at once.
Otherwise it runs the tests itself. The page of the run says which it was. So test on `next`, then merge it into `main`.

### Before `kind=pre-release`

All of this on the commit that is to go out:

- [ ] **Test Build** is green: every row of the table on `Build & Test`, not most of them.
- [ ] A **dry run** is green: five **Build** jobs, five **Check and package** jobs, and a **Pack the map** job for each map
      in `game/data/maps.json`. Only the Mac's may lack a runner.
- [ ] Somebody has installed one of the dry run's packages and played it in a window. No job looks at a picture.
- [ ] `CHANGELOG.md` says what is new, and the README's "Not done yet" is still true.
- [ ] `config/version` in `game/project.godot` is the version it is on its way to, such as `0.1.0-dev`.

It publishes a tag, and a GitHub release marked **Pre-release** with 14 packages for the five targets, one file for each
[map that is a download of its own](maps.md#a-map-that-is-a-download-of-its-own),
`SHA256SUMS.txt`, and notes that say which file to take. [What goes out](#what-goes-out) lists the kinds. Nothing
is signed with a paid certificate: [what is not signed](#what-is-not-signed) says what a player sees at the first
start on each system.

Afterwards:

- [ ] The release has 15 files, or 13 and a line in the notes that the Mac files are still to come, and one more for each
      map that is a download of its own. For missing Mac files,
      see [When a job fails](#when-a-job-fails).
- [ ] It has the **Pre-release** label.
- [ ] One downloaded in a browser installs and starts. Only a download shows the warnings that players get.
- [ ] The README and the changelog no longer say that nothing is out.

## What the jobs do

**Test Build (Pull Request)** runs on every pull request, and as the first part of a release.

| Job | | About |
|---|---|---|
| Map | builds the map, and keeps it in the cache until something it is made of changes | 1 min, or less from the cache |
| Tests 1 to 12 | each runs a twelfth of the tests | 14 to 18 min |
| Tests on mesaquieta 1 and 2 | two jobs of every trade on the second map, the lessons and the menus | not measured |
| Export and start the Linux game | | 1 min |
| Build & Test | passes when all the others did. Its page has a table of every test, with the lines that say what went wrong. This is the check to require once pull requests are required | under 1 min |

**Build Release/Pre-Release** goes on from there:

| Job | | About |
|---|---|---|
| Choose the version | see below | under 1 min |
| Map | builds each map that comes with the game, unless the tests have just done it | 2 min, or less from the cache |
| Build | exports the game with both maps, once for each target, all on Linux | 3 min |
| Check and package | on a machine of the target's own kind: starts the game, makes the installers, installs twice (the second is an upgrade) and starts the installed game | 3 min |
| Pack the map | only when `game/data/maps.json` names one, once for each: builds and packs it, adds it to the Linux game and opens it | not measured |
| Publish | when the tests, the packed maps and the Windows and Linux packages have passed, with or without the Mac's: writes the checksums and the notes, tags, uploads to a draft, checks every file, and only then publishes. If it fails, it takes the draft and the tag away again | 5 to 10 min |

The tests take 11 minutes in all and a dry run 6. A pre-release is both, one after the other, and the publishing: about
25 minutes. All but the publishing is measured.

A test runs once. There is no second try for one that fails: a test that passes only now and then has a fault, in
the game or in itself, and a second try would hide it. When a runner breaks down, use **Re-run failed jobs**.

### When a job fails

- **The Mac job is cancelled after 15 minutes, with no steps:** GitHub had no Mac free, which is common. Its page says
  "not acquired by Runner of type hosted". Nothing is wrong with the build. A `pre-release` or `release` run waits for
  that, then publishes the 12 Windows and Linux files, the maps and their checksums, and the notes say that the Mac files are
  still to come. The run is shown as failed all the same.

  Add the Mac files from a Mac of your own (Apple silicon, Node 24, `gh` signed in), once the run has ended:

  ```
  tools/release/mac_local.sh <run id>
  tools/release/mac_local.sh <run id> --publish
  ```

  The first takes the Mac build that the run made, and does what the Mac job does, with the steps of the workflow
  as they were at the run's commit. It says what it would add, and changes nothing. The second adds the `.dmg` and the
  `.pkg` to the release, puts a `SHA256SUMS.txt` of all the files in place of the one there, and takes the line about
  the Mac files out of the notes. The other files are neither fetched nor sent. If it is stopped halfway, it puts the
  release back as it was. It refuses when there is no release for the run, when that has Mac files already or is for
  another commit, and when a file there is not the one in its checksums. The builds are kept for 7 days.

  One thing differs from the workflow: the `.pkg` is unpacked and its game started, not installed. `--install`
  installs it into `/Applications` twice, as the workflow does, and asks for your password.

  Do not use **Re-run failed jobs** on a run that has published. Publish would run again too, and stop at the tag that
  is there already. That does no harm, but adds no Mac files.

  This is only for the Mac, because its packages can only be made on one. Windows and Linux runners have not run short,
  and nothing is published without their packages: run the failed job again, and Publish follows. To check such a
  package by hand on a computer of its kind, in a checkout of the run's commit, put the run's `build-<target>` into
  `export/<target>`, then use `node tools/smoke.mjs`, `node tools/package.mjs` and install it.
- **The Mac job fails at one of its steps:** the rest is published in the same way, but this is a real failure. Read
  its log before you add Mac files made elsewhere.
- **A test:** open the run and read the table. The whole log of each part is in the `test-logs-` files below it.
- **Not enough memory for the map:** building it takes about 1.5 GB. The runners of a public repository have 16 GB,
  those of a private one 7 or 8.
- **An old map in the game:** the cache is named after what the map is made of. Each map has one of its own. If `tools/world` has begun to read
  another folder, add it to the key in `.github/actions/build-map/action.yml`.

### Keep the shares even

The tests are dealt out by the times in `tools/test-times.json`. A test that is not there counts as a minute, so
nothing breaks when it is out of date. To bring it up to date, download the logs of a run and read them in:

```
gh run download <run id> -p 'test-logs-*' -D .tmp/times
node tools/test.mjs --learn=.tmp/times
```

If the shares take more than about 12 minutes, add a number to `shard` in `test-build-pr.yml`.

## The same on your own computer

Godot 4.8 and Node 24 are needed, and for `export` the export templates of Godot 4.8: in the editor, Editor, Manage
Export Templates. Any of the three systems can export for all of them. Installers are made on their own system.

```
node tools/world/build.mjs merrimack
node tools/world/build.mjs mesaquieta
node tools/test.mjs
node tools/export.mjs <target>
node tools/smoke.mjs export/<target>
node tools/package.mjs <target> 0.1.0-pre.1
```

`node tools/test.mjs --only=fuel,metro` runs the tests whose names begin so, `--list` names them all, and
`--shard=2/6` runs one share as GitHub does. If `godot` is not on the path, name it in `GODOT`.

| | Target | Also needed for the installers |
|---|---|---|
| Windows | `windows-x64`, or `windows-arm64` on Arm | Inno Setup 6 |
| Mac | `macos-universal` | Apple's command line tools (`xcode-select --install`) |
| Linux | `linux-x64`, or `linux-arm64` on Arm | `dpkg-deb` and `rpmbuild` (on Debian and Ubuntu, the package `rpm`), and a network to fetch the AppImage tools |

A game built like this says it is the version in `game/project.godot`. Only the workflow puts the real one in.

## Version numbers

They are worked out, never typed. A release is `v0.1.N`, one more than the last. A pre-release is on its way to
the next one: `v0.1.N-pre.<date and time>.g<commit>`. Windows and macOS allow only numbers in a program's
properties, so there it is `0.1.N`. The first two numbers come from `config/version` in
`game/project.godot`. For a milestone, change it there (`1.0.0-dev` for 1.0) and the count starts again at 0.

## What goes out

| | |
|---|---|
| Windows | setup program (for one user, or everyone), and a `.zip` |
| Mac | `.dmg` and `.pkg` |
| Linux | `.deb`, `.rpm`, `.AppImage` and `.tar.gz` |
| Any of them | a `.citymap` for each map that does not come with the game |

A newer installer replaces an older version in place, and leaves the player's saves alone. That depends on
`AppId` in `tools/package/windows.iss`, the Mac bundle identifier and the Linux package name: never change them.

Each release also has `SHA256SUMS.txt`.

## What is not signed

There is no paid certificate behind any of it, and the Mac app is not notarised by Apple. The release notes tell
players what to choose. At the first start they see this:

- **Windows:** "Windows protected your PC". More info, then Run anyway.
- **Mac:** a message that Apple could not check the app for malicious software, with no button to open it. Then
  System Settings, Privacy & Security, Open Anyway. The `.pkg` is stopped in the same way. The app is signed ad hoc,
  which Apple silicon requires and which keeps macOS from calling it damaged.
- **Linux:** nothing. An `.AppImage` has to be allowed to run first (`chmod +x`), and `.deb` and `.rpm` carry no
  signature of their own.

To sign them for real: an Apple Developer account (sign with a Developer ID, then `notarytool` and `stapler`, in
`tools/package/sign.mjs` and after the `.dmg` and `.pkg` are made), and a Windows code signing certificate
(`signtool` on the program and on the setup program).
