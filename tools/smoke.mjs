// Starts a built game with no window, and checks that it opens the map and runs:
//   node tools/smoke.mjs <folder of the build> [the version it should be] [--pack=<file>]
// It also stands in for Discord beside it, and tells whether the game got through.
// With a pack of tools/pack_map.mjs the game adds that map first, as it does for a player but into a folder of its own, and opens it.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
const [dir, version] = process.argv.slice(2).filter((a) => !a.startsWith('--')), given = process.argv.find((a) => a.startsWith('--pack='))?.slice(7), all = fs.readdirSync(dir);
const app = all.find((f) => f === 'City Works Simulator.app');
const at = app ? path.join(dir, app, 'Contents', 'MacOS') : dir;
const exe = path.resolve(at, app ? fs.readdirSync(at)[0] : all.find((f) => /^CityWorksSimulator(\.exe)?$/.test(f)));
// A Windows program with a window has no console to print to, so it is told to write a log.
const log = path.join(os.tmpdir(), `smoke-${process.pid}.log`);
fs.rmSync(log, { force: true });
const own = fs.mkdtempSync(path.join(os.tmpdir(), 'smoke-maps-'));
const word = process.platform === 'win32' ? `${path.basename(own)}-` : own, heard = path.join(own, 'discord.log');
const discord = spawn(process.execPath, [path.join(import.meta.dirname, 'discord', 'fake.mjs'), word, heard], { stdio: 'ignore' });
const r = spawnSync(exe, ['--headless', '--log-file', log, '--', '--smoke', `--discord-at=${word}`, ...(given ? [`--pack=${path.resolve(given)}`, `--own=${own}`] : [])], { encoding: 'utf8', timeout: 240000 });
const text = (fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '') + r.stdout + r.stderr;
const said = text.match(/^SMOKE (\S+) (\S+) (\d+) signals$/m), wrong = text.match(/^.*(SCRIPT ERROR|Parse Error).*$/m);
discord.kill();
const told = fs.existsSync(heard) ? fs.readFileSync(heard, 'utf8').trim().split('\n').filter(Boolean).map((l) => JSON.parse(l)) : [];
fs.rmSync(log, { force: true });
fs.rmSync(own, { recursive: true, force: true });
if (r.status !== 0 || !said || wrong || Number(said[3]) < 1) { console.error(text.slice(-6000)); console.error(`Failed: exit ${r.status ?? r.signal ?? r.error}`); process.exit(1); }
if (version && said[1] !== version) { console.error(`The game says it is ${said[1]}, not ${version}.`); process.exit(1); }
if (given && !path.basename(given).endsWith(`-${said[2]}.citymap`) && path.basename(given) !== `${said[2]}.citymap`) { console.error(`It opened ${said[2]}, and not the map in ${given}.`); process.exit(1); }
console.log(`${path.basename(dir)}: version ${said[1]}, ${said[2]} with ${said[3]} signals, runs.`);
// Only a word about it: a build is not held back over what Discord shows.
const through = told.some((m) => m.op === 0) && told.some((m) => m.op === 1 && m.body.args.activity) && told.some((m) => m.op === 1 && !m.body.args.activity);
if (through) console.log('Discord: the game said hello, what it is, and goodbye.');
else console.log(`${process.env.GITHUB_ACTIONS ? '::warning title=Discord status::' : ''}Discord: the game did not get through. It got: ${JSON.stringify(told.map((m) => m.op))}`);
