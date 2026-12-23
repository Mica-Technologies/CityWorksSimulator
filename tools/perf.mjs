// Reads what --auto=perf wrote (docs/performance.md):
//   node tools/perf.mjs a.json              the numbers as a table
//   node tools/perf.mjs before.json after.json [counts 10] [times 20]
// The second prints what changed and leaves with 1 when a scene got worse by more than that many percent.
// A file may be given by its label alone: `low` is .tmp/perf/low.json.
import fs from 'node:fs';
import path from 'node:path';
const dir = path.resolve(import.meta.dirname, '..', '.tmp', 'perf');
const open = (a) => JSON.parse(fs.readFileSync(fs.existsSync(a) ? a : path.join(dir, a + '.json'), 'utf8'));
// What is compared, whether it is a time, and the least change that means anything.
const KEYS = {
	draws: [false, 30], shadow_draws: [false, 30], tris: [false, 50000], objects: [false, 50], nodes: [false, 200], orphans: [false, 20], static_mb: [false, 15], video_mb: [false, 20], held_mb: [false, 60],
	frame_ms: [true, 0.5], low1_ms: [true, 4], worst_ms: [true, 25], script_ms: [true, 0.3], draw_cpu_ms: [true, 0.4], gpu_ms: [true, 0.7], load_ms: [true, 1000], make_ms: [true, 10], put_ms: [true, 1],
};
const show = (k, v) => k === 'tris' ? (v / 1e6).toFixed(2) + ' M' : /_ms$/.test(k) && v < 100 ? v.toFixed(v < 10 ? 2 : 1) : String(Math.round(v));
const row = (l) => '| ' + l.join(' | ') + ' |';
const [first, second, counts = '10', times = '20'] = process.argv.slice(2);
if (!first) { console.error('node tools/perf.mjs <file or label> [<file or label> [counts %] [times %]]'); process.exit(2); }
const a = open(first);
if (!second) {
	const keys = ['draws', 'shadow_draws', 'tris', 'nodes', 'static_mb', 'video_mb', 'held_mb', 'script_ms', 'draw_cpu_ms', 'gpu_ms', 'frame_ms', 'low1_ms', 'worst_ms', 'load_ms'];
	console.log(row(['scene', ...keys]) + '\n' + row(['---', ...keys.map(() => '---:')]));
	for (const [s, r] of Object.entries(a.scenes)) if (r.draws !== undefined) console.log(row([s, ...keys.map((k) => show(k, r[k]))]));
	process.exit(0);
}
const b = open(second);
if (a.preset !== b.preset) console.log(`Not the same preset: ${a.label} and ${b.label}.`);
if (a.card !== b.card) console.log('Not the same graphics card: compare the counts only.');
let bad = 0;
for (const [s, r] of Object.entries(b.scenes)) {
	const was = a.scenes[s];
	if (!was) { console.log(`${s}: new`); continue; }
	for (const [k, [time, least]] of Object.entries(KEYS)) {
		if (r[k] === undefined || was[k] === undefined || Math.abs(r[k] - was[k]) < least) continue;
		const by = was[k] ? (r[k] / was[k] - 1) * 100 : 100;
		const worse = by > Number(time ? times : counts);
		if (worse) bad++;
		if (worse || by < -5 || by > 5) console.log(`${worse ? 'WORSE ' : by < 0 ? 'better' : '      '} ${s.padEnd(18)} ${k.padEnd(13)} ${show(k, was[k]).padStart(9)} -> ${show(k, r[k]).padStart(9)}  ${by > 0 ? '+' : ''}${by.toFixed(0)}%`);
	}
}
for (const s of Object.keys(a.scenes)) if (!b.scenes[s]) console.log(`${s}: not measured the second time`);
console.log(bad ? `${bad} worse` : 'nothing worse');
process.exit(bad ? 1 : 0);
