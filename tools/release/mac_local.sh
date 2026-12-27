#!/usr/bin/env bash
# The way out when GitHub has no Mac free: the run publishes its Windows and Linux files without the Mac's, and this makes
# those on a Mac at hand and adds them to the release. Only for a Mac with Apple silicon, Node 24 and `gh` signed in. See
# docs/releasing.md.
#
#   tools/release/mac_local.sh <run id>             makes and checks the Mac files, and says what it would do with them
#   tools/release/mac_local.sh <run id> --publish   adds them, made already or not
#   --install                                       also installs the .pkg into /Applications, twice, as the workflow
#                                                   does. It asks for your password. Without it the .pkg is only unpacked
#                                                   and the game inside it started.
#
# How they are made is not written down again here. The steps are read from the workflow as it was at the run's own
# commit, by name, and run in a fresh checkout of that commit: .tmp/release/<run id>/src. The 12 files of the release, and
# the maps that are a download of their own, are not fetched or sent again: GitHub knows the checksum of each.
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
export GH_REPO GITHUB_REPOSITORY GITHUB_SHA TAG VERSION TARGET=macos-universal RUNNER_OS=macOS GITHUB_STEP_SUMMARY=/dev/null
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
TAG="v$VERSION" name="CityWorksSimulator-$VERSION"
echo "Run $run: $TAG, commit $GITHUB_SHA"

rest="$(for t in linux-arm64.AppImage linux-arm64.deb linux-arm64.rpm linux-arm64.tar.gz linux-x64.AppImage linux-x64.deb linux-x64.rpm \
  linux-x64.tar.gz windows-arm64-setup.exe windows-arm64.zip windows-x64-setup.exe windows-x64.zip; do echo "$name-$t"; done)"
macs="$name-$TARGET.dmg
$name-$TARGET.pkg"

# "<checksum>  <name>" of every file that the release has now, as GitHub reckoned it.
assets() {
  gh api "repos/$GH_REPO/releases/tags/$TAG" --jq '.assets[] | select(.state == "uploaded") | "\(.digest | ltrimstr("sha256:"))  \(.name)"' | LC_ALL=C sort -k2
}

# What can never come right stops this at once. What may come right in a while stops only --publish.
not_yet=""
if said="$(gh release view "$TAG" --json isDraft --jq .isDraft 2>&1)"; then
  [ "$said" = false ] || not_yet="the release is still a draft: the run is not through with it"
  now="$(gh release view "$TAG" --json assets --jq '.assets[].name' | LC_ALL=C sort)"
  ! grep -q -- '-macos-' <<<"$now" || die "nothing to do: $TAG has its Mac files already: $(grep -- '-macos-' <<<"$now" | tr '\n' ' ')"
  at="$(gh api "repos/$GH_REPO/commits/$TAG" --jq .sha)"
  [ "$at" = "$GITHUB_SHA" ] || die "$TAG is for another commit: $at, and the run was for $GITHUB_SHA"
  # Any number of maps may be beside them. The workflow made sure that they are all there, and the checksums name them.
  maps="$(grep -E "^$name-map-[a-z0-9_]+\.citymap$" <<<"$now" || true)"
  rest="$(printf '%s\n' "$rest" ${maps:+"$maps"} | LC_ALL=C sort)"
  [ -n "$not_yet" ] || [ "$now" = "$(LC_ALL=C sort <<<"$rest
SHA256SUMS.txt")" ] || die "$TAG does not have the 12 Windows and Linux files, maps and their checksums, and nothing else: $now"
elif [[ "$said" == *"release not found"* ]]; then
  not_yet="there is no release $TAG. The run makes it, once its tests and its Windows and Linux packages have passed"
else
  die "could not ask for the release: $said"
fi
if [ "$(gh api "$api/runs/$run" --jq .status)" != completed ]; then not_yet="the run is still going, and may make the Mac files itself"; fi
[ -z "$publish" ] || [ -z "$not_yet" ] || die "not published: $not_yet"
if [ "$(job "$mac" 4)" != 0 ] && [ "$(job "$mac" 3)" = failure ]; then
  echo "WARNING: GitHub had a Mac for this run, and the job failed on it. Read its log before you publish what passes here." >&2
fi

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

  mkdir "$work/new"
  mv "$made.dmg" "$made.pkg" "$work/new/"
  (cd "$work/new" && sha256sum "$name-$TARGET".* > "$work/new.sums")
  touch "$work/ready"
fi
(cd "$work/new" && sha256sum --quiet -c "$work/new.sums") || die "a Mac file has changed since it was made"

if [ -n "$not_yet" ]; then
  echo "The Mac files are good:"
  cat "$work/new.sums"
  echo "Not to be published now, though: $not_yet"
  exit 0
fi

# ---- the checksums: the release's own lines, for its 12 files and the maps, which have to be true of the files that are there, and two more
rm -rf "$work/old" "$work/sums"
mkdir "$work/old" "$work/sums"
gh release download "$TAG" -p SHA256SUMS.txt -D "$work/old"
LC_ALL=C sort -k2 "$work/old/SHA256SUMS.txt" > "$work/rest"
[ "$(cut -c67- "$work/rest")" = "$rest" ] || die "the release's SHA256SUMS.txt does not list its files"
there="$(assets)"
diff "$work/rest" <(grep -v '  SHA256SUMS.txt$' <<<"$there") || die "a file of the release is not the one in its SHA256SUMS.txt"
cat "$work/rest" "$work/new.sums" | LC_ALL=C sort -k2 > "$work/sums/SHA256SUMS.txt"

# ---- the notes, without the line that says the Mac files are to come, and the empty one after it
gh release view "$TAG" --json body --jq .body | tr -d '\r' > "$work/old/notes.md"
awk '/<!-- mac-later -->/ { skip = 1; next } skip && !NF { skip = 0; next } { skip = 0; print }' "$work/old/notes.md" > "$work/notes.md"

if [ -z "$publish" ]; then
  echo "Would add these to $TAG:"
  ls -l "$work/new"
  echo "and put this in place of its SHA256SUMS.txt:"
  cat "$work/sums/SHA256SUMS.txt"
  echo "and change its notes like this:"
  diff "$work/old/notes.md" "$work/notes.md" || true
  echo "To do it: $0 $run --publish"
  exit 0
fi

# Until all of it is done, a stop of any kind puts the release back as it was.
undo() {
  echo "mac_local: stopped halfway: putting the release back as it was" >&2
  while read -r f; do gh release delete-asset "$TAG" "$f" --yes 2>/dev/null || true; done <<<"$macs"
  gh release upload "$TAG" "$work/old/SHA256SUMS.txt" --clobber
  gh release edit "$TAG" --notes-file "$work/old/notes.md"
}
trap undo EXIT
trap 'exit 130' INT TERM HUP
upload() { (cd "$src" && bash .github/scripts/upload-release-assets.sh "$TAG" "$@"); }
upload "$work/new"/*
upload "$work/sums/SHA256SUMS.txt"
diff "$work/sums/SHA256SUMS.txt" <(assets | grep -v '  SHA256SUMS.txt$') || die "what is on the release is not what it should be"
gh release edit "$TAG" --notes-file "$work/notes.md"
trap - EXIT
gh release view "$TAG" --json url,isPrerelease,isDraft,assets --jq '"\(.url)  pre-release: \(.isPrerelease), draft: \(.isDraft), \(.assets | length) files"'
