// Cuts the recordings the game plays out of the originals: one stretch of each, brought to the level of its tier, and joined
// end to start if it goes on for as long as something runs.
//   node tools/sounds/build.mjs                      writes game/sounds/real/<key>.wav for every cut
//   node tools/sounds/build.mjs clang rain           only these
//     --from=<folder>  where the originals are: <id>.<anything>, as game/data/recordings.json numbers them (.tmp/originals)
//     --steady=<id> --secs=8 [--a=0 --b=60]          makes nothing: says where that recording is the most even
// The originals are not in this repository. Each has its page in recordings.json, and all of them are in the public domain
// (CC0). It needs ffmpeg; FFMPEG=<path> names one that is not on the path.
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
const root = path.resolve(import.meta.dirname, '..', '..');
const args = process.argv.slice(2);
const flags = Object.fromEntries(args.filter((a) => a.startsWith('--')).map((a) => a.slice(2).split('=')));
const only = args.filter((a) => !a.startsWith('--'));
const RATE = 44100, HEARD = 22050;
const table = JSON.parse(fs.readFileSync(path.join(root, 'game/data/recordings.json'), 'utf8'));
const loud = JSON.parse(fs.readFileSync(path.join(root, 'game/data/loudness.json'), 'utf8'));
const from = path.resolve(root, flags.from ?? '.tmp/originals'), to = path.join(root, 'game/sounds/real');

const kept = {};
function read(id) {
	if (kept[id]) return kept[id];
	const f = fs.readdirSync(from).find((n) => path.parse(n).name === String(id));
	if (!f) throw new Error(`no original ${id} in ${from}: get it from ${table.from[id]?.page}`);
	const b = execFileSync(process.env.FFMPEG ?? 'ffmpeg', ['-v', 'error', '-nostdin', '-i', path.join(from, f), '-ac', '1', '-ar', String(RATE), '-f', 'f32le', '-'], { maxBuffer: 1 << 30 });
	return (kept[id] = new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + (b.length & ~3))));
}

/** The level of the loudest tenth of a second as an ear weighs it: Loudness.loud() of the game, step by step. */
function levels(x, secs) {
	const y = new Float32Array(x.length >> 1), ka = 1 - Math.exp((-2 * Math.PI * 108) / HEARD), kb = 1 - Math.exp((-2 * Math.PI * 738) / HEARD);
	let a = 0, b = 0;
	for (let i = 0; i < y.length; i++) {
		const s = (x[i * 2] + x[i * 2 + 1]) / 2;
		a += (s - a) * ka;
		const v = s - a;
		b += (v - b) * kb;
		y[i] = (v - b) * 1.25;
	}
	const n = Math.floor(secs * HEARD), out = [];
	for (let at = 0; at < Math.max(1, y.length - n + 1); at += n >> 1) {
		let sum = 0;
		for (let i = 0; i < Math.min(n, y.length - at); i++) sum += y[at + i] ** 2;
		out.push(10 * Math.log10(sum / n + 1e-12));
	}
	return out;
}

if (flags.steady) {
	const x = read(flags.steady), secs = Number(flags.secs ?? 8), n = Math.floor(secs * RATE), all = [];
	for (let s = Number(flags.a ?? 0); (s + secs) * RATE < Math.min(x.length, Number(flags.b ?? 1e9) * RATE); s += 0.5) {
		const l = levels(x.subarray(s * RATE, s * RATE + n), 0.25);
		all.push([Math.max(...l) - Math.min(...l), s, Math.max(...l)]);
	}
	for (const q of all.sort((p, q) => p[0] - q[0]).slice(0, 5)) console.log(`from ${q[1]} s: ${q[0].toFixed(1)} dB between its loudest and its quietest, ${q[2].toFixed(0)} dB`);
	process.exit(0);
}

/** Where the blows of a recording begin: footsteps, a shovel. */
function blows(x, a, b, gap) {
	const m = RATE / 100, e = [];
	for (let i = a * RATE; i + m < Math.min(x.length, b * RATE); i += m) e.push(Math.max(...x.subarray(i, i + m).map(Math.abs)));
	const top = Math.max(...e), out = [];
	for (let i = 0; i < e.length; i++) {
		if (e[i] < top * 0.3 || e[i] < Math.max(...e.slice(Math.max(0, i - 25), i + 25))) continue;
		if (out.length && i - out.at(-1).i < gap * 100) continue;
		let s = i;
		while (s > Math.max(0, i - 10) && e[s - 1] > e[i] * 0.12) s--;
		out.push({ i, at: a + s / 100, e: e[i] });
	}
	return out;
}

function cut(key, c) {
	const x = read(c.of), rate = c.pitch ?? 1, n = Math.floor(c.secs * RATE), fade = Math.floor((c.fade ?? (c.loop ? 0.4 : 0.05)) * RATE);
	let at = (c.at ?? 0) * RATE;
	if (c.blow !== undefined) {
		// The `blow`th of those that are nearest to the usual one in strength.
		const l = blows(x, c.a ?? 0, c.b ?? 1e6, c.gap ?? 0.35), mid = l.map((q) => q.e).sort((p, q) => p - q)[l.length >> 1];
		at = l.sort((p, q) => Math.abs(p.e - mid) - Math.abs(q.e - mid))[c.blow].at * RATE;
	}
	const y = new Float32Array(n);
	const take = (i) => { const p = at + i * rate, k = Math.floor(p), f = p - k; return (x[k] ?? 0) * (1 - f) + (x[k + 1] ?? 0) * f; };
	for (let i = 0; i < n; i++) {
		y[i] = take(i);
		if (c.loop && i < fade) { const w = i / fade; y[i] = take(n + i) * Math.cos((w * Math.PI) / 2) + y[i] * Math.sin((w * Math.PI) / 2); }
		if (!c.loop) y[i] *= Math.min(1, i / 60) * Math.min(1, ((n - i) / fade) ** 1.5);
	}
	if (c.loop && (at + (n + fade) * rate) > x.length) throw new Error(`${key}: the recording ends before its loop does`);
	// Rumble nobody hears takes room from the rest.
	let low = 0;
	for (let i = 0; i < n * (c.loop ? 2 : 1); i++) { const v = y[i % n]; low += (v - low) * 0.0025; if (!c.loop || i >= n) y[i % n] = v - low; }
	const tier = loud.sounds[key];
	if (!tier) throw new Error(`${key} has no tier in game/data/loudness.json`);
	const due = loud.tiers[tier[0]];
	let top = 0;
	for (let turn = 0; turn < 4; turn++) {
		const g = 10 ** ((due - Math.max(...levels(y, 0.1))) / 20);
		top = 0;
		// A peak that would be cut off is bent down instead.
		for (let i = 0; i < n; i++) { const v = y[i] * g, s = Math.abs(v); y[i] = s < 0.6 ? v : Math.sign(v) * (0.6 + 0.32 * Math.tanh((s - 0.6) / 0.32)); top = Math.max(top, Math.abs(y[i])); }
	}
	const l = levels(y, 0.1), out = Buffer.alloc(44 + n * 2);
	out.write('RIFF', 0); out.writeUInt32LE(36 + n * 2, 4); out.write('WAVEfmt ', 8); out.writeUInt32LE(16, 16); out.writeUInt16LE(1, 20); out.writeUInt16LE(1, 22);
	out.writeUInt32LE(RATE, 24); out.writeUInt32LE(RATE * 2, 28); out.writeUInt16LE(2, 32); out.writeUInt16LE(16, 34); out.write('data', 36); out.writeUInt32LE(n * 2, 40);
	for (let i = 0; i < n; i++) out.writeInt16LE(Math.round(Math.max(-1, Math.min(1, y[i])) * 32000), 44 + i * 2);
	fs.mkdirSync(to, { recursive: true });
	fs.writeFileSync(path.join(to, `${key}.wav`), out);
	console.log(`${key.padEnd(16)} ${c.secs.toFixed(2)} s from ${(at / RATE).toFixed(2)}  ${Math.max(...l).toFixed(1)} dB (${due}), peak ${top.toFixed(2)}${c.loop ? `, ${(Math.max(...l) - Math.min(...l)).toFixed(1)} dB uneven` : ''}`);
	return out.length;
}

let all = 0;
for (const [key, c] of Object.entries(table.cuts)) if (!only.length || only.includes(key)) all += cut(key, c);
console.log(`${(all / 1e6).toFixed(1)} MB`);
