// Starts a built game with no window, and checks that it opens the map and runs:
//   node tools/smoke.mjs <folder of the build> [the version it should be]
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const [dir, version] = process.argv.slice(2), all = fs.readdirSync(dir);
const app = all.find((f) => f === 'Infrastructure Technician Simulator.app');
const at = app ? path.join(dir, app, 'Contents', 'MacOS') : dir;
const exe = path.resolve(at, app ? fs.readdirSync(at)[0] : all.find((f) => /^InfrastructureTechnicianSimulator(\.exe)?$/.test(f)));
// A Windows program with a window has no console to print to, so it is told to write a log.
const log = path.join(os.tmpdir(), `smoke-${process.pid}.log`);
fs.rmSync(log, { force: true });
const r = spawnSync(exe, ['--headless', '--log-file', log, '--', '--smoke'], { encoding: 'utf8', timeout: 240000 });
const text = (fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '') + r.stdout + r.stderr;
const said = text.match(/^SMOKE (\S+) (\S+) (\d+) signals$/m), wrong = text.match(/^.*(SCRIPT ERROR|Parse Error).*$/m);
fs.rmSync(log, { force: true });
if (r.status !== 0 || !said || wrong || Number(said[3]) < 1) { console.error(text.slice(-6000)); console.error(`Failed: exit ${r.status ?? r.signal ?? r.error}`); process.exit(1); }
if (version && said[1] !== version) { console.error(`The game says it is ${said[1]}, not ${version}.`); process.exit(1); }
console.log(`${path.basename(dir)}: version ${said[1]}, ${said[2]} with ${said[3]} signals, runs.`);
