// Builds the game: node tools/export.mjs [target] [path to the Godot console program]
// Targets: windows-x64 (the default), windows-arm64, linux-x64, linux-arm64, macos-universal.
// The maps are too large for the program file, so they go beside it in maps/, or inside the Mac app.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { findGodot } from './godot.mjs';
const NAME = 'CityWorksSimulator';
const TARGETS = {
	'windows-x64': ['Windows x64', NAME + '.exe'], 'windows-arm64': ['Windows arm64', NAME + '.exe'],
	'linux-x64': ['Linux x64', NAME], 'linux-arm64': ['Linux arm64', NAME], 'macos-universal': ['macOS', NAME + '.zip'],
};
const target = process.argv[2] || 'windows-x64', godot = findGodot(process.argv[3]);
if (!TARGETS[target]) { console.error(`No such target: ${target}. There are ${Object.keys(TARGETS).join(', ')}.`); process.exit(1); }
const [preset, file] = TARGETS[target], root = path.resolve(import.meta.dirname, '..'), out = path.join(root, 'export', target), made = path.join(out, file);
const maps = path.join(root, 'game', 'maps');
const comes = (id) => { try { const m = JSON.parse(fs.readFileSync(path.join(maps, id, 'map.json'), 'utf8')); return m.playable !== false && !m.apart; } catch { return false; } };
// Maps that are only there to test the tools with stay here, and those that are a download of their own: see tools/pack_map.mjs.
const ship = fs.existsSync(maps) ? fs.readdirSync(maps).filter(comes) : [];
if (!ship.length) { console.error('No maps. Build one with: node tools/world/build.mjs'); process.exit(1); }
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
// A fresh checkout has no list of classes yet, and an export without it leaves scripts out.
if (!fs.existsSync(path.join(root, 'game', '.godot'))) for (let i = 0; i < 2; i++) spawnSync(godot, ['--headless', '--path', path.join(root, 'game'), '--import'], { stdio: 'ignore' });
const r = spawnSync(godot, ['--headless', '--path', path.join(root, 'game'), '--export-release', preset, made], { encoding: 'utf8', maxBuffer: 1 << 28 });
if (r.status || !fs.existsSync(made)) { console.error(r.stdout, r.stderr); process.exit(1); }
const size = fs.statSync(made).size;
// The dispatcher's phrases and the voice are no resources of Godot's: without the filter in the preset they are left out, and
// nobody hears of it until the radio stays silent.
const missing = (file) => { const has = fs.readFileSync(file); return ['sounds/dispatch/phrases.json', 'speech/speech.ort', 'speech/voices.bin', 'speech/words.gz'].filter((f) => !has.includes(f)); };
let dir = out;
if (target.startsWith('macos')) {
	const u = spawnSync('unzip', ['-q', made, '-d', out], { encoding: 'utf8' });
	if (u.status !== 0) { console.error(u.stderr || u.error); process.exit(1); }
	fs.rmSync(made);
	dir = path.join(out, fs.readdirSync(out).find((f) => f.endsWith('.app')), 'Contents', 'Resources');
}
const without = missing(target.startsWith('macos') ? path.join(dir, fs.readdirSync(dir).find((f) => f.endsWith('.pck'))) : made);
if (without.length) { console.error(`Left out of the build: ${without.join(', ')}. See include_filter in game/export_presets.cfg.`); process.exit(1); }
const system = target.replace('macos-universal', 'macos').replace('-', '.'), speaks = fs.readdirSync(target.startsWith('macos') ? path.join(dir, '..', 'Frameworks') : out).some((f) => f.startsWith(`cityspeech.${system}`));
if (!speaks) { console.error(`The speech library is not in the build: cityspeech.${system}. See game/speech/cityspeech.gdextension.`); process.exit(1); }
for (const f of ['README.md', 'LICENSE']) fs.copyFileSync(path.join(root, f), path.join(out, f));
spawnSync(godot, ['--headless', '--path', path.join(root, 'game'), '-s', path.join(root, 'tools', 'package', 'notices.gd'), '--', path.join(out, 'THIRD-PARTY.txt')]);
if (!fs.existsSync(path.join(out, 'THIRD-PARTY.txt'))) { console.error('The licences were not written.'); process.exit(1); }
// Only the app itself goes into the Mac installers, so it has to carry the licences inside.
if (dir !== out) for (const f of ['LICENSE', 'THIRD-PARTY.txt']) fs.copyFileSync(path.join(out, f), path.join(dir, f));
// The maps folder may be a link to one that is shared with another checkout.
for (const id of ship) fs.cpSync(fs.realpathSync(path.join(maps, id)), path.join(dir, 'maps', id), { recursive: true });
if (target.startsWith('macos') && process.platform === 'darwin') {
	const s = spawnSync(process.execPath, [path.join(root, 'tools/package/sign.mjs'), out], { stdio: 'inherit' });
	if (s.status !== 0) process.exit(1);
}
console.log(`${target}: ${(size / 1e6).toFixed(0)} MB, with ${ship.length} map(s), in ${path.relative(root, out)}`);
