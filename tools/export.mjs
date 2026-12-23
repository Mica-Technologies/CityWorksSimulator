// Builds the Windows game: node tools/export.mjs [path to the Godot console program]
// The maps are too large for the program file, so they go beside it in maps/.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const root = path.resolve(import.meta.dirname, '..'), out = path.join(root, 'export', 'windows');
const godot = process.argv[2] || path.join(os.homedir(), 'Tools', 'Godot', '4.8', 'Godot_v4.8-stable_win64_console.exe');
fs.mkdirSync(out, { recursive: true });
const r = spawnSync(godot, ['--headless', '--path', path.join(root, 'game'), '--export-release', 'Windows'], { encoding: 'utf8' });
const exe = path.join(out, 'InfrastructureTechnicianSimulator.exe');
if (r.status || !fs.existsSync(exe)) { console.error(r.stdout, r.stderr); process.exit(1); }
fs.cpSync(path.join(root, 'game', 'maps'), path.join(out, 'maps'), { recursive: true });
console.log(`${exe}  ${(fs.statSync(exe).size / 1e6).toFixed(0)} MB, with ${fs.readdirSync(path.join(out, 'maps')).length} map(s)`);
