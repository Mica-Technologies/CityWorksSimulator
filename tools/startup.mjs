// How long the game takes to start, and how busy it keeps the computer meanwhile and at the title:
//   node tools/startup.mjs [the Godot program, or a built game] [--quality=0..3] [--idle=8] [--headless] [--cold] [--game=folder]
// The game prints START lines with the milliseconds since it was begun. This watches its processor time beside them, in
// cores: 1.00 is one core kept fully busy. --cold puts the prepared shaders aside first, as on a computer that has
// never run the game, and back afterwards.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { findGodot } from './godot.mjs';
const flags = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => { const [k, v] = a.slice(2).split('='); return [k, v ?? '1']; }));
const given = process.argv.slice(2).find((a) => !a.startsWith('--')), program = given && !/godot/i.test(path.basename(given)) ? given : null;
const root = path.resolve(import.meta.dirname, '..'), exe = program ?? findGodot(given), idle = Number(flags.idle ?? 8) * 1000, cores = os.availableParallelism();
const args = [...(program ? [] : ['--path', path.resolve(flags.game ?? path.join(root, 'game'))]), ...(flags.headless ? ['--headless'] : []), '--', '--marks', ...(flags.quality ? [`--quality=${flags.quality}`] : []), ...(flags.map ? [`--map=${flags.map}`] : [])];
const name = 'City Works Simulator', home = os.homedir();
const data = { win32: path.join(process.env.APPDATA ?? '', 'Godot/app_userdata', name), darwin: path.join(home, 'Library/Application Support/Godot/app_userdata', name) }[process.platform] ?? path.join(process.env.XDG_DATA_HOME ?? path.join(home, '.local/share'), 'godot/app_userdata', name);
const kept = flags.cold ? ['shader_cache', 'vulkan'].map((d) => path.join(data, d)).filter((d) => fs.existsSync(d)) : [];
for (const d of kept) { if (fs.existsSync(d + '.aside')) { console.error(`${d}.aside is there already, from a run that was cut short. Put it back first.`); process.exit(1); } }
for (const d of kept) fs.renameSync(d, d + '.aside');
const back = () => { while (kept.length) { const d = kept.pop(); fs.rmSync(d, { recursive: true, force: true }); fs.renameSync(d + '.aside', d); } };

const began = Date.now(), child = spawn(exe, args, { stdio: ['ignore', 'pipe', 'pipe'] });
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
		if (!m) { if (/^(IDLE|WAIT|MADE) /.test(l)) (stages.info ??= []).push(l); continue; }
		stages.push([m[1], Number(m[2]), Date.now() - began]);
		if (m[1] === 'title') { clearTimeout(limit); setTimeout(stop, idle + 1500); }
	}
};
child.stdout.on('data', read); child.stderr.on('data', read);
child.on('error', (e) => { console.error(String(e)); back(); process.exit(1); });
child.on('close', () => {
	ended = true; clearTimeout(limit); back();
	const last = stages.at(-1);
	if (last?.[0] !== 'title' || cpu.length < 3) { console.error('No title was reached.', stages); process.exit(1); }
	console.log(`${cores} cores, load ${os.loadavg()[0].toFixed(0)}, ${flags.headless ? 'no window' : 'window'}, quality ${flags.quality ?? 'as it comes'}${flags.cold ? ', nothing prepared' : ''}`);
	console.log('stage                        at s   took s   cores   most');
	let from = 0;
	for (const [n, , t] of stages) { console.log(`${n.padEnd(26)} ${(t / 1000).toFixed(2).padStart(6)} ${((t - from) / 1000).toFixed(2).padStart(8)} ${busy(from, t).toFixed(2).padStart(7)} ${peak(from, t).toFixed(1).padStart(6)}`); from = t; }
	console.log(`${'in all'.padEnd(26)} ${''.padStart(6)} ${(from / 1000).toFixed(2).padStart(8)} ${busy(0, from).toFixed(2).padStart(7)} ${peak(0, from).toFixed(1).padStart(6)}`);
	const end = cpu.at(-1)[0];
	console.log(`${'the title by itself'.padEnd(26)} ${''.padStart(6)} ${((end - from - 1500) / 1000).toFixed(2).padStart(8)} ${busy(from + 1500, end).toFixed(2).padStart(7)} ${peak(from + 1500, end).toFixed(1).padStart(6)}`);
	for (const l of stages.info ?? []) console.log(l);
	process.exit(0);
});
for (const s of ['SIGINT', 'SIGTERM']) process.on(s, () => { stop(); back(); process.exit(1); });
