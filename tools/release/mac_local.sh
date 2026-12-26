#!/usr/bin/env bash
# The way out when GitHub has no Mac free: packages the Mac build of a release run on a Mac at hand, and publishes the
# run with it. Only for a Mac with Apple silicon, Node 24 and `gh` signed in. See docs/releasing.md.
#
#   tools/release/mac_local.sh <run id>             does all but publish, and says what it would publish
#   tools/release/mac_local.sh <run id> --publish   publishes, with what the first left ready or from the start
#   --install                                       also installs the .pkg into /Applications, twice, as the workflow
#                                                   does. It asks for your password. Without it the .pkg is only unpacked
#                                                   and the game inside it started.
#
# Nothing of the workflow is written down again here. The steps are read from the workflow as it was at the run's own
# commit, by name, and run in a fresh checkout of that commit: .tmp/release/<run id>/src.
set -euo pipefail
die() { echo "mac_local: $*" >&2; exit 1; }
run="" publish="" install=""
for a in "$@"; do
  case "$a" in
    --publish) publish=1 ;;
    --install) install=1 ;;
    *[!0-9]*|"") die "what is '$a'? Use: mac_local.sh <run id> [--install] [--publish]" ;;
    *) run="$a" ;;
  esac
done
[ -n "$run" ] || die "which run? Use: mac_local.sh <run id> [--install] [--publish]"
[ "$(uname -s) $(uname -m)" = "Darwin arm64" ] || die "this needs a Mac with Apple silicon"

root="$(cd "$(dirname "$0")/../.." && pwd)"
export GH_REPO GITHUB_REPOSITORY GITHUB_SHA TAG VERSION KIND TARGET=macos-universal RUNNER_OS=macOS GITHUB_STEP_SUMMARY=/dev/null
GH_REPO="$(cd "$root" && gh repo view --json nameWithOwner --jq .nameWithOwner)"
GITHUB_REPOSITORY="$GH_REPO"
api="repos/$GH_REPO/actions"
work="$root/.tmp/release/$run" flow=.github/workflows/build-release-pre-release.yml
src="$work/src" mac="Check and package ($TARGET)"

[ "$(gh api "$api/runs/$run" --jq .path)" = "$flow" ] || die "$run is not a run of $flow"
GITHUB_SHA="$(gh api "$api/runs/$run" --jq .head_sha)"
jobs="$(gh api "$api/runs/$run/jobs?per_page=100" --jq '.jobs[] | [.id, .name, .conclusion // .status, (.steps | length)] | @tsv')"
job() { awk -F'\t' -v n="$1" -v c="$2" '$2 == n { print $c }' <<<"$jobs"; }

# The version is what the run chose. It says so in the log of that job, and the game is asked for it again below.
log="$(gh api --allow-escape-sequences "$api/jobs/$(job 'Choose the version' 1)/logs")"
VERSION="$(sed -nE 's/^[^ ]+ Building ([0-9]+\.[0-9]+\.[0-9]+(-pre\.[0-9]+\.g[0-9a-f]+)?)[[:space:]]*$/\1/p' <<<"$log" | sort -u)"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-pre\.[0-9]+\.g[0-9a-f]+)?$ ]] || die "the run does not say which version it is: '$VERSION'"
TAG="v$VERSION" KIND=release
[[ "$VERSION" != *-pre.* ]] || KIND=pre-release
echo "Run $run: $TAG ($KIND), commit $GITHUB_SHA"

# Runs a step of the workflow by its name, as GitHub does.
step() {
  echo "==> $1"
  node - "$src/$flow" "$1" > "$work/step.sh" <<'JS'
const [file, name] = process.argv.slice(2), lines = require('fs').readFileSync(file, 'utf8').split('\n');
const at = lines.flatMap((l, i) => (l === `      - name: ${name}` ? [i] : []));
let i = at[0] + 1, out = [];
if (at.length === 1) while (i < lines.length && !/^ {0,6}\S/.test(lines[i]) && !/^        run:/.test(lines[i])) i++;
const one = at.length === 1 && /^        run: (.+)$/.exec(lines[i] || '');
if (one && one[1] !== '|') out = [one[1]];
else if (one) for (i++; i < lines.length && (/^ {10}/.test(lines[i]) || !lines[i].trim()); i++) out.push(lines[i].slice(10));
if (!out.length || out.join('').includes('${{')) { console.error(`mac_local: no step "${name}" that can be run here`); process.exit(1); }
console.log(out.join('\n'));
JS
  (cd "$src" && bash --noprofile --norc -eo pipefail "$work/step.sh")
}

if [ -z "$publish" ] || [ -n "$install" ] || [ ! -f "$work/ready" ]; then
  rm -rf "$work"
  mkdir -p "$work"
  git clone -q --no-checkout "$root" "$src"
  git -C "$src" remote set-url origin "$(git -C "$root" remote get-url origin)"
  git -C "$src" fetch -q origin "$GITHUB_SHA"
  git -C "$src" checkout -q --detach "$GITHUB_SHA"

  # ---- as "Check and package (macos-universal)"
  gh run download "$run" -n "build-$TARGET" -D "$src/packed"
  step "Unpack it"
  step "Sign the Mac app"
  step "Start the game on this machine"
  step "Make the installers"
  made="$src/export/packages/CityWorksSimulator-$VERSION-$TARGET"
  if [ -n "$install" ]; then
    step "Install it and start the installed game"
  else
    echo "==> Start the game that is in the .pkg"
    pkgutil --expand-full "$made.pkg" "$work/pkg"
    codesign --verify --deep --strict "$work/pkg/Payload/City Works Simulator.app"
    (cd "$src" && node tools/smoke.mjs "$work/pkg/Payload" "$VERSION")
    rm -rf "$work/pkg"
  fi

  # ---- as "Publish", up to the tag
  for t in windows-x64 windows-arm64 linux-x64 linux-arm64; do
    if [ "$(job "Check and package ($t)" 3)" != success ]; then
      echo "The Mac packages are good. The run has no $t yet, so there is nothing to publish: start this again later."
      ls -l "$src/export/packages"
      exit 0
    fi
  done
  echo "==> Take the other packages: 3.4 GB, so some minutes"
  pids=()
  for t in windows-x64 windows-arm64 linux-x64 linux-arm64; do
    gh run download "$run" -n "package-$t" -D "$work/take/$t" &
    pids+=($!)
  done
  for p in "${pids[@]}"; do wait "$p" || die "a package could not be fetched: start this again"; done
  mkdir "$src/out"
  mv "$work"/take/*/* "$src/export/packages"/* "$src/out/"
  step "Write the checksums and the notes"
  touch "$work/ready"
fi

(cd "$src/out" && sha256sum --quiet -c SHA256SUMS.txt) || die "a file has changed since its checksum was written"
want="$(for t in windows-x64:-setup.exe windows-x64:.zip windows-arm64:-setup.exe windows-arm64:.zip macos-universal:.dmg macos-universal:.pkg \
  linux-x64:.deb linux-x64:.rpm linux-x64:.AppImage linux-x64:.tar.gz linux-arm64:.deb linux-arm64:.rpm linux-arm64:.AppImage linux-arm64:.tar.gz; do
  echo "CityWorksSimulator-$VERSION-${t%%:*}${t#*:}"; done; echo SHA256SUMS.txt)"
[ "$(ls "$src/out" | sort)" = "$(sort <<<"$want")" ] || die "these are not the 14 packages and their checksums: $(ls "$src/out")"

# Whether the run itself is as good as one that would have published: everything passed but the Mac that never came.
no=""
[ "$(gh api "$api/runs/$run" --jq .status)" = completed ] || no="$no
  the run is still going, and may publish by itself"
[ "$(job 'Test / Build & Test' 3)" = success ] || no="$no
  the tests did not pass in it, or it was a dry run"
[ "$(job "$mac" 3) $(job "$mac" 4)" = "cancelled 0" ] || no="$no
  its Mac job is '$(job "$mac" 3)' with $(job "$mac" 4) steps: this is only for one that never got a Mac"
bad="$(awk -F'\t' -v m="$mac" '$2 != m && $2 != "Publish" && $3 != "success" { print "\n  " $2 ": " $3 }' <<<"$jobs")"
no="$no$bad"
if said="$(gh release view "$TAG" --json url --jq .url 2>&1)"; then no="$no
  there is a release already: $said"
elif [[ "$said" != *"release not found"* ]]; then no="$no
  could not find out whether there is a release: $said"; fi
[ -z "$(git -C "$src" ls-remote origin "refs/tags/$TAG")" ] || no="$no
  the tag $TAG is there already"

if [ -z "$publish" ]; then
  echo "Would tag $GITHUB_SHA as $TAG, and publish it as a $KIND with these files and notes:"
  ls -l "$src/out"
  cat "$src/notes.md"
  [ -z "$no" ] && echo "All is ready. To publish: $0 $run --publish" || echo "Not now, though:$no"
  exit 0
fi
[ -z "$no" ] || die "not published:$no"
step "Tag it"
# From here on a stop of any kind takes the draft and the tag away again.
trap 'step "Take back a release that was not finished"' EXIT
trap 'exit 130' INT TERM HUP
step "Create the draft"
step "Upload and verify the files"
step "Publish the release"
trap - EXIT
gh release view "$TAG" --json url,isPrerelease,isDraft,assets --jq '"\(.url)  pre-release: \(.isPrerelease), draft: \(.isDraft), \(.assets | length) files"'
