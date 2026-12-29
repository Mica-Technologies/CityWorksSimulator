// Records everything the dispatcher can say, and packs it for the game:
//   node tools/voice/build.mjs <folder with piper and the voices> [map] [--maps=<folder>] [--list] [--retake] [--again] [--only=<words>]
//   node tools/voice/build.mjs --count [map] [--maps=<folder>]      how many clips a map needs; nothing is recorded
//   node tools/voice/build.mjs --check [map] [--maps=<folder>]      names every line that has no clip, and fails if there is one
// The phrases are in game/sounds/dispatch/phrases.json; the street names come from the map. See README.md.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawn } from 'node:child_process';
const root = path.resolve(import.meta.dirname, '..', '..'), out = path.join(root, 'game', 'sounds', 'dispatch'), work = path.join(root, '.tmp', 'voice');
const args = process.argv.slice(2).filter((a) => !a.startsWith('--')), has = (f) => process.argv.includes('--' + f);
const count = has('count'), check = has('check'), dir = path.resolve(count || check ? '.' : args[0] || '.'), map = args[count || check ? 0 : 1] || 'merrimack', RATE = 22050;
const maps = path.resolve(process.argv.find((a) => a.startsWith('--maps='))?.slice(7) || path.join(root, 'game', 'maps'));
const P = JSON.parse(fs.readFileSync(path.join(out, 'phrases.json'), 'utf8'));
const own = (f) => JSON.parse(fs.readFileSync(path.join(maps, map, f), 'utf8'));
const world = own('world.json'), { units, apart, voice: said } = own('map.json');
/** Where a bank is kept. That of a map that is a download of its own stays out of the game: tools/pack_map.mjs puts it with the map. */
const kept = (bank) => path.join(bank !== 'general' && apart ? path.join(out, '..', 'maps') : out, bank);
const SOUNDS = JSON.parse(fs.readFileSync(path.join(import.meta.dirname, 'sounds.json'), 'utf8')).words;

// ---------------------------------------------------------------- what there is to say
const uniq = (l) => [...new Set(l)].filter(Boolean), two = (n) => String(n).padStart(2, '0');
// Times are recorded whole: a number said by itself, to be joined to another, comes out badly.
const five = Array.from({ length: 288 }, (_, i) => `${two(Math.floor(i / 12))}:${two((i % 12) * 5)}`), clock = five.filter((t) => /(00|15|30|45)$/.test(t));
const common = { clock, five, n: Array.from({ length: 29 }, (_, i) => String(i + 2)) };
const stops = fs.existsSync(path.join(maps, map, 'transit.json')) ? own('transit.json').stops : [];
/** "Elm St at Bridge St" as it is said. BusVoice.whole in the game does the same. */
const whole = (stop) => stop.split(' at ').map((s) => s.replace(/(?<= )\S+$/, (w) => P.bus.long[w] || w)).join(' at ');
const local = {
	stop: uniq(stops.map((s) => whole(s.name))),
	place: uniq(world.signals.map((s) => s.name)),
	street: uniq(world.edges.map((e) => e.name)),
	crossing: uniq((world.rail?.crossings || []).map((c) => c.street)),
	premises: uniq((world.premises || []).map((p) => `${p.address}, ${p.name}`)),
};
/** Every line a phrase stands for, and whether it belongs to the map. */
export function fill(text, lists) {
	const m = text.match(/\{(\w+)\}/);
	if (!m) return [text];
	if (!lists[m[1]]) throw new Error(`No list for {${m[1]}} in "${text}"`);
	return lists[m[1]].flatMap((v) => fill(text.replace(m[0], v), lists));
}
const PLACE = /\{(place|street|crossing|premises|stop)\}/;
/** Everything that is said with these units, without the phrases that name a place if `places` is false. */
function lines({ channels, lists }, places) {
	const all = new Map();
	const add = (voice, text, more) => {
		if (PLACE.test(text) && !places) return;
		for (const t of fill(text, { ...lists, ...common, ...local, ...more })) all.set(voice + '|' + t, { voice, text: t });
	};
	for (const [name, c] of Object.entries(channels)) {
		const units = Object.keys(c.units), of = { unit: units, engine: units.filter((u) => u.startsWith('Engine')) };
		for (const l of Object.values({ ...P.every_desk, ...P.desk[name] }).flat()) add(c.desk, l, of);
		for (const l of [P.every_crew, P.crew[name]].flatMap((x) => Object.values(x).flat())) for (const u of units) add(c.units[u], l, { ...of, unit: [u] });
	}
	for (const l of [P.bus.next, P.bus.stop, P.bus.last]) add(P.bus.voice, l);
	add(P.crossing.voice, P.crossing.lights);
	return all;
}
/** The units of a map in the place of the first one's, just as PhraseBank.man in the game does it. */
export function man({ channels, lists }, units) {
	const kind = (u) => u.split(' ')[0], of = (k) => Object.keys(units).filter((u) => kind(u) === k), out = {};
	for (const [name, c] of Object.entries(channels)) {
		const was = Object.values(c.units), mine = {};
		for (const k of uniq(Object.keys(c.units).map(kind))) for (const u of of(k)) mine[u] = c.units[u] ?? was[Object.keys(mine).length % was.length];
		out[name] = { ...c, units: mine };
	}
	const ladders = of('Ladder'), company = lists.company.every((t) => t.split(', ').every((u) => u in units)) ? lists.company : of('Engine').map((e, i) => e + (ladders.length ? ', ' + ladders[i % ladders.length] : ''));
	return { channels: out, lists: { ...lists, company, signal_unit: ['Signal shop', ...of('Signal')], line_unit: of('Line') } };
}
// What every map shares is the first one's units with no place. The rest of what is said on this map is in its own bank.
const want = { general: lines(P, false), [map]: lines(units ? man(P, units) : P, true) };
for (const k of want.general.keys()) want[map].delete(k);

// ---------------------------------------------------------------- how it is said
const ONES = 'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen'.split(' '), TENS = ['', '', 'twenty', 'thirty', 'forty', 'fifty'];
const num = (n) => (n < 20 ? ONES[n] : TENS[Math.floor(n / 10)] + (n % 10 ? '-' + ONES[n % 10] : ''));
const hour = (h) => (h === 0 ? 'zero' : h < 10 ? 'oh ' + num(h) : num(h)), minute = (m) => (m === 0 ? 'hundred' : m < 10 ? 'oh ' + num(m) : num(m));
/** House numbers go in pairs: one forty, twenty-two fifteen. */
const house = (s) => { const n = Number(s), lo = n % 100, hi = Math.floor(n / 100); return n < 100 ? num2(n) : num2(hi) + (lo === 0 ? ' hundred' : lo < 10 ? ' oh ' + num2(lo) : ' ' + num2(lo)); };
const num2 = (n) => (n < 20 ? ONES[n] : ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'][Math.floor(n / 10)] + (n % 10 ? '-' + ONES[n % 10] : ''));
export function spoken(t) {
	return t
		.replace(/(\d\d):(\d\d)/, (_, h, m) => `${hour(+h)} ${minute(+m)}`)
		.replace(/^(\d+)(?= [A-Z])/, house)
		.replace(/^(\d+)(?= )/, (n) => num(+n))
		.replace(/^\w/, (c) => c.toUpperCase());
}

// How much chance there is in the sound and in the length of its parts: little, so that clips said at different times fit together.
const NOISE = [0.45, 0.10];
// The longest silence in seconds at a comma, at any other place in a sentence, between two sentences, and after a clip that
// ends in a stop or in a comma. Between clips that are joined the game adds GAP in phrase_bank.gd to a stop's.
const HUSH = { comma: 0.16, other: 0.10, stop: 0.18, end: 0.10, endComma: 0.05 };

// ---------------------------------------------------------------- recording
if (count) {
	const named = [...lines(units ? man(P, units) : P, false).keys()].filter((k) => !want.general.has(k)).length;
	console.log(`${map}: ${want[map].size} clips to record, ${want[map].size - named} with a place and ${named} with a unit of its own; ${want.general.size} more are shared by every map`);
	process.exit(0);
}
if (check) {
	const lacks = [];
	for (const [bank, m] of Object.entries(want)) {
		const f = kept(bank) + '.json', clips = fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')).clips : {};
		for (const { voice, text } of m.values()) if (!clips[voice]?.[text]) lacks.push(`  ${bank}, ${voice}: ${text}`);
	}
	// What the game asks for by name, and phrases.json has no words for. The desk would leave it out and say nothing of it.
	const dir_ = path.join(root, 'game', 'scripts'), ALL = Object.keys(P.channels), asked = /talk\.(desk|crew)\(("[^"]+"|[\w.]+), (?:(?!")[^,()]+, )?"(\w+)"(?! \+)/g;
	let keys = 0;
	for (const f of fs.readdirSync(dir_, { recursive: true }).filter((q) => q.endsWith('.gd') && !q.startsWith('tests'))) {
		for (const [, who, c, key] of fs.readFileSync(path.join(dir_, f), 'utf8').matchAll(asked)) {
			keys++;
			const on = c.startsWith('"') ? [c.slice(1, -1)] : ALL;
			if (!on.some((q) => P[who][q]?.[key] || P['every_' + who][key])) lacks.push(`  no words in phrases.json for "${key}", which ${f} has the ${c.startsWith('"') ? c.slice(1, -1) + ' ' : ''}${who} say`);
		}
	}
	// A map may do without: it says so with voice: '', and then its dispatcher leaves out what is not there.
	if (said === '' && !fs.existsSync(kept(map) + '.json') && lacks.every((l) => l.startsWith(`  ${map}, `))) {
		console.log(`${map} has no recordings of its own yet, and says so: ${lacks.length} lines are left out of what is spoken there. All others have a recording`);
		process.exit(0);
	}
	console.log(lacks.length ? `${lacks.length} spoken lines have no recording:\n${lacks.slice(0, 40).join('\n')}${lacks.length > 40 ? `\n  and ${lacks.length - 40} more` : ''}\nRecord them with node tools/voice/build.mjs <folder with piper and the voices> ${map}: see tools/voice/README.md`
		: `${map}: all ${want.general.size + want[map].size} spoken lines have a recording, and all ${keys} that the game asks for by name have words`);
	process.exit(lacks.length ? 1 : 0);
}
// --only=<words> tries out a few lines: those whose "voice|text" has the words, a pattern. They are not put in a bank.
const only = process.argv.find((a) => a.startsWith('--only='))?.slice(7);
const sentences = (t) => t.match(/[^.?]+[.?]?/g).map((s) => s.trim());
const list = Object.entries(want).flatMap(([bank, m]) => [...m.values()].map((c) => ({ ...c, bank }))).filter((c) => !only || new RegExp(only).test(`${c.voice}|${c.text}`));
for (const c of list) {
	const v = P.voices[c.voice];
	c.say = spoken(c.text);
	// The names that Piper would read wrongly are given to it as sounds.
	c.tell = c.say.replace(/\p{L}+/gu, (w) => (SOUNDS[w] ? `[[ ${SOUNDS[w]} ]]` : w)).replace(/ and /g, ' [[ ən ]] ');
	// Every sentence is recorded by itself, so that the pause between two is always the same.
	c.parts = sentences(c.tell);
	c.model = v.model;
	c.pitch = v.pitch;
	c.length = +(v.pace * v.pitch).toFixed(4); // the change of pitch makes it quicker again by as much
	c.key = crypto.createHash('sha1').update(JSON.stringify([c.model, c.length, c.pitch, c.tell, NOISE, HUSH])).digest('hex').slice(0, 16);
	c.raws = c.parts.map((_, i) => path.join(work, 'raw', `${c.key}.${i}.wav`));
	c.wav = path.join(work, 'wav', c.key + '.wav');
	c.ogg = path.join(work, 'ogg', c.key + '.ogg');
}
console.log(`${want.general.size} general clips, ${want[map].size} for ${map}`);
if (has('list')) { for (const c of list) console.log(c.voice, '|', c.text, '|', c.tell); process.exit(0); }
for (const d of ['raw', 'wav', 'ogg']) fs.mkdirSync(path.join(work, d), { recursive: true });
if (has('again')) for (const c of list) for (const f of [...c.raws, c.wav, c.ogg]) fs.rmSync(f, { force: true });
// Those that came out wrong last time are said again: no two takes are the same.
if (has('retake')) for (const w of JSON.parse(fs.readFileSync(path.join(work, 'wrong.json'), 'utf8') || '[]')) for (const c of list) if (c.wav === w.wav) for (const f of [...c.raws, c.wav, c.ogg]) fs.rmSync(f, { force: true });
const run = (exe, a, input = '') => new Promise((done, bad) => {
	const p = spawn(exe, a, { stdio: ['pipe', 'pipe', 'pipe'] });
	let err = '';
	try { os.setPriority(p.pid, os.constants.priority.PRIORITY_LOW); } catch { /* it has gone already */ }
	p.stdout.resume(); p.stderr.on('data', (d) => { err = (err + d).slice(-2000); });
	p.on('error', bad); p.on('close', (code) => (code === 0 ? done() : bad(new Error(`${path.basename(exe)}: ${code}\n${err}`))));
	p.stdin.end(input);
});
// What the bank already holds is kept as it is, so that a computer without the work folder says only what is new.
if (!has('again') && !has('retake')) {
	const old = [];
	for (const bank of Object.keys(want)) {
		const f = kept(bank) + '.json';
		if (!fs.existsSync(f)) continue;
		const index = JSON.parse(fs.readFileSync(f, 'utf8')), b = fs.readFileSync(kept(bank) + '.bank'), head = b.subarray(0, index.head);
		for (const c of list) {
			const at = c.bank === bank && !fs.existsSync(c.ogg) && index.clips[c.voice]?.[c.text];
			if (!at) continue;
			fs.writeFileSync(c.ogg, Buffer.concat([head, b.subarray(at[0], at[0] + at[1])]));
			for (const f of c.raws) if (!fs.existsSync(f)) fs.writeFileSync(f, '');
			old.push(c);
		}
	}
	if (old.length) console.log(`  ${old.length} kept from the bank`);
	await Promise.all(Array.from({ length: 8 }, async () => {
		while (old.length) { const c = old.shift(); await run('ffmpeg', ['-v', 'error', '-y', '-i', c.ogg, '-ac', '1', '-ar', String(RATE), '-c:a', 'pcm_s16le', c.wav]); }
	}));
}
const find = (d, name) => fs.readdirSync(d, { recursive: true }).map((f) => path.join(d, f)).find((f) => path.basename(f) === name);
const piper = find(dir, process.platform === 'win32' ? 'piper.exe' : 'piper');
const groups = {};
for (const c of list) c.raws.forEach((f, i) => { if (!fs.existsSync(f)) (groups[`${c.model}|${c.length}`] ||= new Map()).set(f, c.parts[i]); });
for (const [g, m] of Object.entries(groups)) {
	const [model, length] = g.split('|');
	console.log(`  ${model} at ${length}: ${m.size} to record`);
	await run(piper, ['-q', '-m', find(dir, model + '.onnx'), '--length_scale', length, '--noise_scale', String(NOISE[0]), '--noise_w', String(NOISE[1]), '--json-input'], [...m].map(([f, text]) => JSON.stringify({ text, output_file: f })).join('\n') + '\n');
}

// ---------------------------------------------------------------- trimmed, even, and packed
const LEVEL = -20, PEAK = -1.5;
const db = (x) => 20 * Math.log10(Math.max(x, 1e-9));
function read(file) {
	const b = fs.readFileSync(file);
	let i = 12;
	while (b.toString('latin1', i, i + 4) !== 'data') i += 8 + b.readUInt32LE(i + 4);
	const n = Math.min(b.readUInt32LE(i + 4), b.length - i - 8) >> 1;
	return Float32Array.from({ length: n }, (_, k) => b.readInt16LE(i + 8 + k * 2) / 32768);
}
function write(file, x) {
	const b = Buffer.alloc(44 + x.length * 2);
	b.write('RIFF', 0); b.writeUInt32LE(36 + x.length * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
	b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(x.length * 2, 40);
	for (let i = 0; i < x.length; i++) b.writeInt16LE(Math.max(-32768, Math.min(32767, Math.round(x[i] * 32767))), 44 + i * 2);
	fs.writeFileSync(file, b);
}
const STEP = Math.round(RATE * 0.01);
/** Loudness in steps of 10 ms, and which of them are speech. */
function speech(x) {
	const r = [];
	for (let i = 0; i + STEP <= x.length; i += STEP) { let s = 0; for (let k = 0; k < STEP; k++) s += x[i + k] ** 2; r.push(Math.sqrt(s / STEP)); }
	const top = [...r].sort((a, b) => b - a)[Math.floor(r.length * 0.1)] || 0;
	return { r, on: r.map((v) => v > top * 0.02) };
}
function resample(x, k) {
	if (k === 1) return x;
	const y = new Float32Array(Math.floor(x.length / k)), W = 12, cut = Math.min(1, 1 / k);
	for (let i = 0; i < y.length; i++) {
		const at = i * k, m = Math.floor(at); let s = 0;
		for (let j = Math.max(0, m - W + 1); j <= Math.min(x.length - 1, m + W); j++) { const d = at - j, u = Math.PI * d * cut; s += x[j] * (d === 0 ? cut : (Math.sin(u) / (Math.PI * d)) * (0.5 + 0.5 * Math.cos((Math.PI * d) / (W + 1)))); }
		y[i] = s;
	}
	return y;
}
const ease = Math.round(RATE * 0.006);
/** One sentence: its ends trimmed and eased, and no pause in it longer than it should be. */
function sentence(x, commas) {
	const { r, on } = speech(x), a = on.indexOf(true), z = on.lastIndexOf(true);
	if (a < 0) return null;
	// The quiet stretches, a breath and all. The longest are the commas.
	const top = [...r].sort((p, q) => q - p)[Math.floor(r.length * 0.1)], low = r.map((v) => v < top * 0.1), runs = [];
	for (let k = a; k < z;) { let e = k; while (e < z && low[e] === low[k]) e++; if (low[k] && k > a && e < z) runs.push([k, e]); k = e; }
	const big = new Set([...runs].sort((p, q) => q[1] - q[0] - p[1] + p[0]).slice(0, commas)), keep = [];
	const push = (p, q) => { for (let m = p * STEP; m < Math.min(q * STEP, x.length); m++) keep.push(x[m]); };
	let k = Math.max(0, a - 1);
	for (const q of runs) {
		const most = Math.round((big.has(q) ? HUSH.comma : HUSH.other) * 100);
		if (q[1] - q[0] <= most) continue;
		// The first half of a pause is the end of a word and the second the start of the next: it is cut in the middle.
		const h = Math.ceil(most / 2);
		push(k, q[0] + h);
		const at = keep.length;
		k = q[1] - (most - h);
		push(k, q[1]);
		k = q[1];
		const f = Math.min(60, at, keep.length - at);
		for (let m = 0; m < f; m++) { keep[at - 1 - m] *= m / f; keep[at + m] *= m / f; }
	}
	push(k, Math.min(on.length, z + 4));
	return keep.map((v, i) => v * Math.min(1, i / ease, (keep.length - 1 - i) / (ease * 3)));
}
function finish(c) {
	const keep = [], said = sentences(c.say);
	c.raws.forEach((f, i) => {
		const x = sentence(resample(read(f), c.pitch), said[i].replace(/,$/, '').split(',').length - 1);
		if (!x) throw new Error('Nothing recorded for ' + c.say);
		if (i) for (let m = 0; m < HUSH.stop * RATE; m++) keep.push(0);
		for (const v of x) keep.push(v);
	});
	const y = Float32Array.from(keep), s = speech(y);
	let sum = 0, n = 0, peak = 0;
	s.r.forEach((v, i) => { if (s.on[i]) { sum += v * v; n++; } });
	for (const v of y) peak = Math.max(peak, Math.abs(v));
	// The odd high peak is rounded off so that a clip need not be quieter than its neighbours.
	const gain = Math.min(10 ** (LEVEL / 20) / Math.sqrt(sum / n), (10 ** (PEAK / 20) * 1.6) / peak), top = 10 ** (PEAK / 20), knee = top * 0.7;
	const tail = Math.round(RATE * (c.text.endsWith(',') ? HUSH.endComma : HUSH.end));
	const w = new Float32Array(y.length + tail);
	for (let i = 0; i < y.length; i++) {
		let v = y[i] * gain;
		if (Math.abs(v) > knee) v = Math.sign(v) * (knee + (top - knee) * Math.tanh((Math.abs(v) - knee) / (top - knee)));
		w[i] = v;
	}
	write(c.wav, w);
}
let done = 0;
const queue = [...new Map(list.map((c) => [c.key, c])).values()];
await Promise.all(Array.from({ length: 4 }, async () => {
	while (queue.length) {
		const c = queue.shift();
		if (!fs.existsSync(c.wav) || !fs.existsSync(c.ogg)) {
			finish(c);
			// The radio lets nothing through above 3400 Hz, so nothing much above it is kept.
			await run('ffmpeg', ['-v', 'error', '-y', '-i', c.wav, '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', '-af', 'lowpass=f=4800,lowpass=f=4800', '-c:a', 'libvorbis', '-b:a', '20k', '-ac', '1', '-ar', String(RATE), '-serial_offset', '0', c.ogg]);
		}
		if (++done % 500 === 0) console.log(`  ${done} packed`);
	}
}));

if (only) { for (const c of list) console.log(`${c.ogg}  ${c.voice}: ${c.text}`); process.exit(0); }

/** Where the sound itself begins in an Ogg file: after the pages that hold the three headers. */
function body(b) {
	let i = 0, packets = 0;
	while (packets < 3) { const n = b[i + 26]; let len = 0; for (let k = 0; k < n; k++) { const l = b[i + 27 + k]; len += l; if (l < 255) packets++; } i += 27 + n + len; }
	return i;
}
// Every clip is an Ogg file, and all of them begin with the same 4 kB. That is kept once, at the front of the bank.
const report = [];
for (const bank of Object.keys(want)) {
	const mine = list.filter((c) => c.bank === bank), index = { head: 0, clips: {} }, parts = [], seen = new Map();
	let head = null, at = 0, secs = 0;
	for (const c of mine) {
		const b = fs.readFileSync(c.ogg), h = body(b);
		if (!head) { head = b.subarray(0, h); parts.push(head); index.head = at = h; }
		if (!b.subarray(0, h).equals(head)) throw new Error('A clip has headers of its own: ' + c.text);
		const x = read(c.wav), s = speech(x);
		let sum = 0, n = 0, peak = 0;
		s.r.forEach((v, i) => { if (s.on[i]) { sum += v * v; n++; } });
		for (const v of x) peak = Math.max(peak, Math.abs(v));
		const long = +(x.length / RATE).toFixed(3);
		report.push({ voice: c.voice, text: c.text, say: c.say, wav: c.wav, secs: long, level: +db(Math.sqrt(sum / n)).toFixed(2), peak: +db(peak).toFixed(2), rate: +(c.say.replace(/\W/g, '').length / long).toFixed(1) });
		if (!seen.has(c.key)) { seen.set(c.key, [at, b.length - h, long]); parts.push(b.subarray(h)); at += b.length - h; }
		(index.clips[c.voice] ||= {})[c.text] = seen.get(c.key);
		secs += long;
	}
	fs.mkdirSync(path.dirname(kept(bank)), { recursive: true });
	fs.writeFileSync(kept(bank) + '.bank', Buffer.concat(parts));
	fs.writeFileSync(kept(bank) + '.json', JSON.stringify(index) + '\n');
	console.log(`${bank}: ${mine.length} clips, ${(secs / 60).toFixed(1)} minutes, ${(at / 1e6).toFixed(2)} MB`);
}
fs.writeFileSync(path.join(work, 'report.json'), JSON.stringify(report));
// How long each should take, from its letters, by voice: one far off has lost words or gained some.
const odd = [], again = [];
for (const voice of Object.keys(P.voices)) {
	const l = report.filter((r) => r.voice === voice), len = (r) => r.say.replace(/\W/g, '').length, stops = (r) => (r.say.match(/[,.]/g) || []).length;
	// Least squares: seconds = a + b letters + c stops.
	const M = [0, 1, 2].map(() => [0, 0, 0, 0]);
	for (const r of l) { const v = [1, len(r), stops(r), r.secs]; for (let i = 0; i < 3; i++) for (let j = 0; j < 4; j++) M[i][j] += v[i] * v[j]; }
	for (let i = 0; i < 3; i++) for (let k = 0; k < 3; k++) if (k !== i) { const q = M[k][i] / M[i][i]; for (let j = 0; j < 4; j++) M[k][j] -= q * M[i][j]; }
	const [a, b, c] = M.map((m, i) => m[3] / m[i]);
	for (const r of l) { const due = a + b * len(r) + c * stops(r); if (r.secs < due * 0.66 - 0.05 || r.secs > due * 1.5 + 0.15) { odd.push(`${voice}: "${r.text}" ${r.secs} s, not ${due.toFixed(2)}`); again.push({ wav: r.wav }); } }
}
for (const r of report) if (r.level < -22 || r.level > -19 || r.peak > -1.4) odd.push(`${r.voice}: "${r.text}" level ${r.level}, peak ${r.peak}`);
fs.writeFileSync(path.join(work, 'wrong.json'), JSON.stringify(again));
console.log(odd.length ? 'Wrong in length or level; --retake says them again:\n  ' + odd.join('\n  ') : 'every length and level is as it should be');
const span = (k) => { const l = report.map((r) => r[k]).sort((a, b) => a - b); return `${l[0]} to ${l.at(-1)}, middle ${l[l.length >> 1]}`; };
console.log(`level ${span('level')} dBFS; peak ${span('peak')} dBFS; length ${span('secs')} s; letters a second ${span('rate')}`);
