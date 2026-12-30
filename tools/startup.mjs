// How long the game takes to start, and how busy it keeps the computer meanwhile and at the title:
//   node tools/startup.mjs [the Godot program, or a built game] [--quality=0..3] [--idle=8] [--headless] [--cold] [--game=folder]
// The game prints START lines with the milliseconds since it was begun. This watches its processor time beside them, in
// cores: 1.00 is one core kept fully busy. The game gets a data folder of its own in .tmp/startup, or in --data=, and makes no
// sound. --cold empties that first, as on a computer that has never run the game. (A Mac keeps some shaders where this does not reach.)
//   node tools/startup.mjs --against=<folder of an older game> [--quality=0]
// starts both the older game and this one, each as for the first time and then again, and prints one table.
// With --most-wait=300 it ends with 1 if this game's window stood still for longer than that, and with --most-title=115 if
// the title came later than 115 per cent of the older game's time.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { findGodot } from './godot.mjs';
const flags = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => { const [k, v] = a.slice(2).split('='); return [k, v ?? '1']; }));
const given = process.argv.slice(2).find((a) => !a.startsWith('--')), program = given && !/godot/i.test(path.basename(given)) ? given : null;
const root = path.resolve(import.meta.dirname, '..'), exe = program ?? findGodot(given), idle = Number(flags.idle ?? 8) * 1000, cores = os.availableParallelism();
if (flags.against) {
	const cases = [], wait = (c) => Number(c.info.map((l) => l.match(/^WAIT .* (\d+) ms/)?.[1]).find(Boolean));
	for (const cold of [true, false]) for (const [who, dir] of [['older', flags.against], ['this one', flags.game ?? path.join(root, 'game')]]) {
		const home = `--data=${path.join(root, '.tmp', 'startup', `${process.pid}-${who.replace(' ', '-')}`)}`;
		const opts = Object.entries(flags).filter(([k]) => !['against', 'game', 'cold', 'data', 'most-wait', 'most-title'].includes(k)).map(([k, v]) => `--${k}=${v}`);
		const r = spawnSync(process.execPath, [process.argv[1], ...(given ? [given] : []), ...opts, home, `--game=${path.resolve(dir)}`, '--json', ...(cold ? ['--cold'] : [])], { encoding: 'utf8' });
		const l = r.stdout.split('\n').find((q) => q.startsWith('{'));
		if (!l) { console.error(r.stdout, r.stderr); process.exit(1); }
		console.error(`${who}, ${cold ? 'first' : 'later'} start: done`);
		cases.push({ who, cold, ...JSON.parse(l) });
	}
	console.log(`${cores} cores, load ${os.loadavg()[0].toFixed(0)}, quality ${flags.quality ?? 'as it comes'}${flags.map ? `, ${flags.map}` : ''}${flags.headless ? ', no window' : ''}`);
	const row = (name, f) => console.log(name.padEnd(34) + cases.map((c) => String(f(c) ?? '-').padStart(18)).join(''));
	row('', (c) => `${c.who}, ${c.cold ? 'first' : 'later'}`);
	row('first picture, s', (c) => c.first);
	row('title, s', (c) => c.title);
	row('cores while loading, average', (c) => c.busy);
	row('cores while loading, most', (c) => c.most);
	row('longest without a picture, ms', (c) => c.info.map((l) => l.match(/^WAIT .* (\d+) ms/)?.[1]).find(Boolean));
	row('pipelines made', (c) => c.info.map((l) => l.match(/^MADE (\d+)/)?.[1]).find(Boolean));
	row('cores at the title', (c) => c.idle);
	row('frames a second at the title', (c) => c.info.map((l) => l.match(/^IDLE (?:fps )?(\d+)/)?.[1]).find(Boolean));
	const names = [...new Set(cases.flatMap((c) => c.stages.map((q) => q[0])))];
	console.log('\nseconds, and cores on average, for each stage');
	for (const n of names) row(n, (c) => { const q = c.stages.find((x) => x[0] === n); return q && `${q[1]} (${q[2]})`; });
	for (const c of cases) for (const l of c.info.filter((q) => /^SLOW/.test(q))) console.log(`${c.who}, ${c.cold ? 'first' : 'later'}: ${l}`);
	for (const c of cases) for (const l of c.info.filter((q) => /^(THREADS|SHADERS)/.test(q))) console.log(`${c.who}, ${c.cold ? 'first' : 'later'}: ${l}`);
	for (const who of ['older', 'this-one']) fs.rmSync(path.join(root, '.tmp', 'startup', `${process.pid}-${who}`), { recursive: true, force: true, maxRetries: 5 });
	let bad = false;
	for (const c of cases.filter((q) => q.who === 'this one')) {
		const start = `${c.cold ? 'first' : 'later'} start`, old = cases.find((q) => q.who === 'older' && q.cold === c.cold);
		if (flags['most-wait']) { const w = wait(c); if (!(w <= Number(flags['most-wait']))) { bad = true; console.log(`TOO LONG  ${start}: ${w} ms without a picture`); } }
		if (flags['most-title'] && c.title > old.title * flags['most-title'] / 100) { bad = true; console.log(`TOO LATE  ${start}: the title after ${c.title} s, and ${old.title} s before`); }
	}
	process.exit(bad ? 1 : 0);
}
const args = [...(program ? [] : ['--path', path.resolve(flags.game ?? path.join(root, 'game'))]), ...(flags.headless ? ['--headless'] : ['--audio-driver', 'Dummy']), '--', '--marks', ...(flags.quality ? [`--quality=${flags.quality}`] : []), ...(flags.map ? [`--map=${flags.map}`] : [])];
// Never the player's own data folder: another copy of the game may have it open.
const data = path.resolve(flags.data ?? path.join(root, '.tmp', 'startup', 'one'));
if (flags.cold) fs.rmSync(data, { recursive: true, force: true, maxRetries: 5 });
const fresh = !fs.existsSync(data);
fs.mkdirSync(data, { recursive: true });
// What the game leaves for its next start when a preset is chosen (Graphics.share): here the preset is given, not chosen before.
const under = { win32: 'Godot/app_userdata', darwin: 'Library/Application Support/Godot/app_userdata' }[process.platform] ?? 'godot/app_userdata', user = path.join(data, under, 'City Works Simulator');
if (flags.quality && !fs.existsSync(path.join(user, 'start.cfg'))) {
	fs.mkdirSync(user, { recursive: true });
	fs.writeFileSync(path.join(user, 'start.cfg'), `[rendering]\n\nanti_aliasing/quality/msaa_3d=${Number(flags.quality) >= 2 ? 2 : 0}\n`);
}
const own = { win32: { APPDATA: data, LOCALAPPDATA: data }, darwin: { HOME: data } }[process.platform] ?? { XDG_DATA_HOME: data, XDG_CACHE_HOME: data, XDG_CONFIG_HOME: data };

const began = Date.now(), child = spawn(exe, args, { stdio: ['ignore', 'pipe', 'pipe'], env: { ...process.env, ...own } });
const stages = [], cpu = [];                // [name, ms]; [ms, seconds of processor time so far, threads]
let text = '', ended = false, watcher;
const take = (ms, line) => { const n = line.trim().split(/\s+/); let s = NaN; if (/^[\d.]+$/.test(n[0])) s = Number(n[0]); else if (n[0]) s = n[0].split(':').reduce((a, b) => a * 60 + Number(b), 0); if (Number.isFinite(s)) cpu.push([ms, s]); };
if (process.platform === 'win32') {
	watcher = spawn('powershell', ['-NoProfile', '-Command', `while ($p = Get-Process -Id ${child.pid} -ErrorAction SilentlyContinue) { $p.CPU.ToString([cultureinfo]::InvariantCulture); Start-Sleep -Milliseconds 200 }`]);
	watcher.stdout.on('data', (d) => String(d).split('\n').filter((l) => l.trim()).forEach((l) => take(Date.now() - began, l)));
} else {
	const linux = process.platform === 'linux';
	const look = setInterval(() => {
		if (ended) return clearInterval(look);
		if (linux) { try { const f = fs.readFileSync(`/proc/${child.pid}/stat`, 'utf8').split(') ')[1].split(' '); cpu.push([Date.now() - began, (Number(f[11]) + Number(f[12])) / 100]); } catch { /* it has just ended */ } } else take(Date.now() - began, spawnSync('ps', ['-o', 'time=', '-p', String(child.pid)], { encoding: 'utf8' }).stdout);
	}, 200);
}
const at = (ms) => { let b = cpu[0]; for (const c of cpu) { if (c[0] > ms) return b[1] + (c[1] - b[1]) * Math.max(0, ms - b[0]) / Math.max(1, c[0] - b[0]); b = c; } return b[1]; };
const busy = (a, b) => (at(b) - at(a)) / Math.max(0.001, (b - a) / 1000);
const peak = (a, b) => { let m = 0; for (let t = a; t + 500 <= b; t += 100) m = Math.max(m, busy(t, t + 500)); return m; };
const stop = () => { ended = true; watcher?.kill(); child.kill(); };
const limit = setTimeout(() => { console.error('It did not reach the title in four minutes.'); stop(); }, 240000);
const read = (d) => {
	text += d;
	let i;
	while ((i = text.indexOf('\n')) >= 0) {
		const l = text.slice(0, i).trim(); text = text.slice(i + 1);
		if (/SCRIPT ERROR|Parse Error/.test(l)) console.error(l);
		const m = l.match(/^START (.+) (\d+)$/);
		if (!m) { if (/^(IDLE|WAIT|MADE|SLOW|THREADS|SHADERS) /.test(l)) (stages.info ??= []).push(l); continue; }
		stages.push([m[1], Number(m[2]), Date.now() - began]);
		if (m[1] === 'title') { clearTimeout(limit); setTimeout(stop, idle + 1500); }
	}
};
child.stdout.on('data', read); child.stderr.on('data', read);
child.on('error', (e) => { console.error(String(e)); process.exit(1); });
child.on('close', () => {
	ended = true; clearTimeout(limit);
	const last = stages.at(-1);
	if (last?.[0] !== 'title' || cpu.length < 3) { console.error('No title was reached.', stages); process.exit(1); }
	const end = cpu.at(-1)[0], done = last[2];
	if (flags.json) {
		let was = 0;
		const each = stages.map(([n, , t]) => { const q = [n, ((t - was) / 1000).toFixed(2), busy(was, t).toFixed(1)]; was = t; return q; });
		const first = stages.find((q) => q[0] === 'first picture') ?? stages[0];
		console.log(JSON.stringify({ first: (first[2] / 1000).toFixed(2), title: (done / 1000).toFixed(2), busy: busy(0, done).toFixed(2), most: peak(0, done).toFixed(1), idle: busy(done + 1500, end).toFixed(2), stages: each, info: stages.info ?? [] }));
		process.exit(0);
	}
	console.log(`${cores} cores, load ${os.loadavg()[0].toFixed(0)}, ${flags.headless ? 'no window' : 'window'}, quality ${flags.quality ?? 'as it comes'}${fresh ? ', nothing prepared' : ''}`);
	console.log('stage                        at s   took s   cores   most');
	let from = 0;
	for (const [n, , t] of stages) { console.log(`${n.padEnd(26)} ${(t / 1000).toFixed(2).padStart(6)} ${((t - from) / 1000).toFixed(2).padStart(8)} ${busy(from, t).toFixed(2).padStart(7)} ${peak(from, t).toFixed(1).padStart(6)}`); from = t; }
	console.log(`${'in all'.padEnd(26)} ${''.padStart(6)} ${(from / 1000).toFixed(2).padStart(8)} ${busy(0, from).toFixed(2).padStart(7)} ${peak(0, from).toFixed(1).padStart(6)}`);
	console.log(`${'the title by itself'.padEnd(26)} ${''.padStart(6)} ${((end - from - 1500) / 1000).toFixed(2).padStart(8)} ${busy(from + 1500, end).toFixed(2).padStart(7)} ${peak(from + 1500, end).toFixed(1).padStart(6)}`);
	for (const l of stages.info ?? []) console.log(l);
	const stood = Number((stages.info ?? []).map((l) => l.match(/^WAIT .* (\d+) ms/)?.[1]).find(Boolean));
	if (flags['most-wait'] && !(stood <= Number(flags['most-wait']))) { console.log(`TOO LONG  ${stood} ms without a picture`); process.exit(1); }
	process.exit(0);
});
for (const s of ['SIGINT', 'SIGTERM']) process.on(s, () => { stop(); process.exit(1); });
