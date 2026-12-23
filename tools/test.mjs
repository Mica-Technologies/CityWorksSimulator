// Imports the project, loads every script and runs the tests that need no screen:
//   node tools/test.mjs [path to the Godot console program] [how many at a time]
// The walk-throughs need a graphics card: see docs/testing.md.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { findGodot } from './godot.mjs';
const root = path.resolve(import.meta.dirname, '..'), logs = path.join(root, 'export', 'test-logs');
const godot = findGodot(process.argv[2]);
const wide = Number(process.argv[3]) || Math.max(1, Math.floor(os.availableParallelism() / 2));
fs.mkdirSync(logs, { recursive: true });
// Godot goes on after a script error and still leaves with 0, so what it says counts too.
const WRONG = /SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|^FAIL/m;
const run = (name, args, minutes = 12) => new Promise((done) => {
	const t = Date.now(), p = spawn(godot, ['--headless', '--path', path.join(root, 'game'), ...args]);
	let text = '';
	const stop = setTimeout(() => { text += '\nStopped: it took too long.\n'; p.kill('SIGKILL'); }, minutes * 60000);
	p.stdout.on('data', (d) => { text += d; });
	p.stderr.on('data', (d) => { text += d; });
	p.on('error', (e) => { text += e; });
	p.on('close', (code) => {
		clearTimeout(stop);
		fs.writeFileSync(path.join(logs, name + '.log'), text);
		const ok = code === 0 && !WRONG.test(text);
		console.log(`${ok ? 'ok  ' : 'FAIL'}  ${name}  (${((Date.now() - t) / 1000).toFixed(0)} s)`);
		if (!ok) console.log(text.split('\n').filter((l) => l && !/leaked|at exit/.test(l)).slice(-40).map((l) => '      ' + l).join('\n'));
		done(ok);
	});
});
// The parts that are plain Node, with nothing of the game's: quick, so they go first.
const plain = (name, file) => new Promise((done) => {
	const p = spawn(process.execPath, [path.join(root, file)], { stdio: ['ignore', 'pipe', 'pipe'] });
	let text = '';
	for (const s of [p.stdout, p.stderr]) s.on('data', (d) => { text += d; });
	p.on('error', (e) => { text += e; });
	p.on('close', (code) => { console.log(`${code === 0 ? 'ok  ' : 'FAIL'}  ${name}`); if (code !== 0) console.log(text); done(code === 0); });
});
let bad = 0;
if (!(await plain('mutcd', 'tools/world/mutcd_test.mjs'))) bad++;
// The first import writes the list of classes, and complains until it has: the second is the one that counts.
if (!fs.existsSync(path.join(root, 'game', '.godot'))) await new Promise((d) => spawn(godot, ['--headless', '--path', path.join(root, 'game'), '--import'], { stdio: 'ignore' }).on('close', d).on('error', d));
if (!(await run('import', ['--import'])) || !(await run('scripts', ['res://scenes/check.tscn', '--', '--test']))) process.exit(1);
const jobs = [];
for (const p of ['rules', 'fuzz0', 'fuzz1', 'fuzz2', 'map']) jobs.push(['engine-' + p, ['-s', 'res://scripts/tests/engine_test.gd', '--', p]]);
jobs.push(['trash', ['res://scenes/trash_test.tscn', '--', '--test']]);
jobs.push(['bus', ['res://scenes/bus_test.tscn', '--', '--test']]);
jobs.push(['needs', ['res://scenes/needs_test.tscn', '--', '--test']]);
jobs.push(['fuel', ['res://scenes/fuel_test.tscn', '--', '--test']]);
jobs.push(['fuel-city', ['res://scenes/fuel_test.tscn', '--', '--test', '--city']]);
jobs.push(['dispatch', ['res://scenes/dispatch_test.tscn', '--', '--test']]);
jobs.push(['shop', ['res://scenes/shop_test.tscn', '--', '--test']]);
jobs.push(['net-wire', ['res://scenes/net_wire_test.tscn', '--', '--test']]);
jobs.push(['paving-mat', ['res://scenes/paving_mat_test.tscn', '--', '--test']]);
for (const t of ['paving', 'road', 'sanitation', 'police']) jobs.push(['street-' + t, ['res://scenes/street_test.tscn', '--', '--test', '--trade=' + t]]);
for (const p of ['when,signal,fire,water,paving,radio,cell', 'power,dispatch,medic,road,snow,sanitation,engine,police,bus,zone,metro,tow']) jobs.push(['saving-' + p.split(',')[0], ['res://scenes/save_test.tscn', '--', '--test', `--only=${p}`]]);
jobs.push(['medic', ['res://scenes/medic_test.tscn', '--', '--test']]);
jobs.push(['utilities', ['res://scenes/utility_test.tscn', '--', '--test']]);
// That a truck can stand where its work is within reach, wherever the map puts it: a part of the city each time.
jobs.push(['reach-power', ['res://scenes/utility_test.tscn', '--', '--test', '--places', '--sample=40']]);
for (const t of ['signal', 'engine', 'water', 'cell', 'radio']) jobs.push(['reach-' + t, ['res://scenes/reach_test.tscn', '--', '--test', '--trade=' + t]]);
jobs.push(['road', ['res://scenes/road_test.tscn', '--', '--test']]);
jobs.push(['tow', ['res://scenes/tow_test.tscn', '--', '--test']]);
jobs.push(['tow-city', ['res://scenes/tow_test.tscn', '--', '--test', '--city=all']]);
for (const k of ['crash', 'battery', 'illegal', 'stuck']) jobs.push(['tow-' + k, ['res://scenes/tow_test.tscn', '--', '--test', `--city=${k}`, '--work']]);
jobs.push(['metro', ['res://scenes/metro_test.tscn', '--', '--test']]);
for (const p of ['first', 'relief', 'door', 'held', 'alarm', 'slow', 'brake', 'power', 'weft', 'turn', 'red', 'ride', 'ways']) jobs.push(['metro-' + p, ['--fixed-fps', '10', 'res://scenes/metro_city_test.tscn', '--', '--test', `--part=metro_${p}`]]);
jobs.push(['zone', ['res://scenes/zone_test.tscn', '--', '--test']]);
for (const p of ['walk,shoulder,onelane,shift,lane', 'inspect,inspect,takedown,mobile', 'flag', 'flag_busy']) jobs.push(['street-zone-' + p.split(',')[0], ['res://scenes/street_test.tscn', '--', '--test', '--trade=zone', `--only=${p}`]]);
jobs.push(['world', ['res://scenes/world_test.tscn', '--', '--test']]);
jobs.push(['firefighting', ['res://scenes/engine_company_test.tscn', '--', '--test']]);
jobs.push(['plow', ['res://scenes/plow_test.tscn', '--', '--test']]);
jobs.push(['smooth', ['res://scenes/smooth_test.tscn', '--', '--test']]);
jobs.push(['bike', ['res://scenes/bike_test.tscn', '--', '--test']]);
jobs.push(['bike-racks', ['res://scenes/bike_test.tscn', '--', '--test', '--racks']]);
jobs.push(['police', ['res://scenes/police_test.tscn', '--', '--test']]);
for (let p = 0; p < 4; p++) jobs.push(['timing-' + p, ['res://scenes/timing_test.tscn', '--', '--test', `--part=${p}`]]);
for (let p = 0; p < 6; p++) jobs.push(['jobs-' + p, ['res://scenes/job_test.tscn', '--', '--test', `--part=${p}`, '--parts=6']]);
jobs.push(['premises', ['res://scenes/premises_test.tscn', '--', '--test']]);
jobs.push(['kept', ['res://scenes/kept_test.tscn', '--', '--test']]);
jobs.push(['looks', ['res://scenes/looks_test.tscn', '--', '--test']]);
jobs.push(['looks-city', ['res://scenes/looks_test.tscn', '--', '--test', '--city']]);
jobs.push(['radio', ['res://scenes/radio_test.tscn', '--', '--test']]);
jobs.push(['radio-system', ['res://scenes/radio_net_test.tscn', '--', '--test']]);
jobs.push(['share', ['res://scenes/share_test.tscn', '--', '--test']]);
for (const p of ['radio,cell,paving,water', 'power,sanitation,road', 'snow,engine', 'zone']) jobs.push(['share-city-' + p.split(',')[0], ['res://scenes/share_city_test.tscn', '--', '--test', `--only=${p}`]]);
await Promise.all(Array.from({ length: wide }, async () => { while (jobs.length) if (!(await run(...jobs.shift()))) bad++; }));
console.log(bad ? `${bad} failed` : 'all passed');
process.exit(bad ? 1 : 0);
