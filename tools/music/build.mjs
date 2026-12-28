// Makes the music of the menus from nothing but arithmetic: no samples, no other tune, nothing downloaded.
//   node tools/music/build.mjs                    writes game/sounds/music/<name>.ogg for every piece
//   node tools/music/build.mjs still night        only these
//     --to=<folder>    writes there instead
//     --excerpt        with an mp3 of forty seconds beside each, to listen to
//     --check          makes nothing: says how loud each recording is, and whether its end joins its start
// It needs an ffmpeg with the libvorbis encoder (on macOS, Homebrew's `ffmpeg-full`); FFMPEG=<path> names another.
//
// Each piece is a circle. A note that is still ringing at the end goes on at the beginning, and so do the echo and the
// filters, which go round once before anything is kept. So there is no seam to hear.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
const root = path.resolve(import.meta.dirname, '..', '..');
const flags = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => a.slice(2).split('=')));
const names = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const FFMPEG = process.env.FFMPEG ?? ['/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg', '/usr/local/opt/ffmpeg-full/bin/ffmpeg'].find((f) => fs.existsSync(f)) ?? 'ffmpeg';
const RATE = 32000, TAU = Math.PI * 2;
const LOUD = -26;                    // mean level of a recording, in dB of full scale: MenuMusic turns it down from there
const pitch = (n) => 440 * 2 ** ((n - 69) / 12);

// ---------------------------------------------------------------- the pieces
// Notes are MIDI numbers: 60 is middle C. `chords`: [bass, ...the hand], one for every `bars` bars of four beats.
// `tune`: [chord, beat, note, how hard 0 to 1].
const PIECES = {
	// Warm and still: F, wide chords that hardly move, and a few notes over them.
	still: {
		beat: 60 / 56, bars: 2, dark: 2200, echo: 0.42, pad: 0.8, keys: 0.75, roll: 0.09,
		chords: [
			[41, 57, 60, 64, 67], [38, 57, 60, 65, 69], [46, 57, 62, 65, 72], [48, 58, 62, 65, 67],
			[45, 55, 60, 64, 72], [43, 58, 62, 65, 69], [46, 57, 62, 64, 69], [41, 55, 60, 64, 69],
			[38, 53, 60, 64, 69], [43, 53, 58, 62, 69], [36, 55, 58, 62, 65], [45, 55, 60, 64, 67],
			[46, 53, 57, 62, 65], [45, 52, 60, 64, 67], [43, 53, 58, 62, 65], [48, 53, 58, 62, 67],
		],
		tune: [
			[0, 4, 79, 0.5], [0, 5.5, 76, 0.4], [1, 5, 77, 0.45], [2, 3, 74, 0.5], [2, 6, 72, 0.4],
			[4, 4, 76, 0.45], [5, 2, 74, 0.5], [5, 5, 81, 0.4], [6, 4, 76, 0.5], [7, 5, 72, 0.35],
			[9, 4, 77, 0.45], [9, 6.5, 74, 0.35], [10, 5, 79, 0.45], [11, 4, 76, 0.4],
			[12, 3, 81, 0.45], [12, 6, 77, 0.4], [13, 5, 79, 0.4], [14, 4, 74, 0.45],
		],
	},
	// A little hopeful: D, the chords broken into single notes that climb.
	hopeful: {
		beat: 60 / 66, bars: 2, dark: 2600, echo: 0.36, pad: 0.55, keys: 0.7, roll: 0, broken: [[0, 0], [1, 1], [2, 2.5], [3, 4], [2, 5.5], [1, 6.5]],
		chords: [
			[43, 59, 62, 66, 69], [42, 57, 62, 66, 69], [47, 57, 62, 66, 73], [45, 59, 62, 64, 69],
			[43, 59, 62, 66, 74], [45, 57, 61, 64, 71], [38, 57, 62, 64, 66], [38, 57, 61, 66, 69],
			[40, 55, 59, 62, 66], [42, 57, 61, 64, 69], [43, 57, 59, 62, 66], [45, 57, 59, 64, 69],
			[47, 57, 62, 64, 69], [43, 59, 62, 66, 69], [40, 59, 62, 66, 71], [45, 59, 62, 64, 71],
			[43, 57, 59, 62, 69], [38, 57, 62, 64, 66],
		],
		tune: [
			[1, 5, 78, 0.4], [1, 7, 81, 0.4], [2, 3, 76, 0.45], [3, 6, 74, 0.4], [4, 5, 78, 0.45], [5, 4, 76, 0.4], [6, 4, 74, 0.45],
			[8, 5, 78, 0.4], [9, 4, 81, 0.45], [9, 7, 76, 0.35], [10, 4, 74, 0.4], [12, 4, 81, 0.4], [13, 3, 78, 0.45], [13, 6, 74, 0.35], [14, 5, 76, 0.4], [16, 5, 73, 0.35],
		],
	},
	// Night: A minor, low and slow, mostly echo.
	night: {
		beat: 60 / 50, bars: 2, dark: 1500, echo: 0.55, pad: 1.0, keys: 0.6, roll: 0.16,
		chords: [
			[45, 52, 59, 64, 67], [41, 52, 57, 60, 67], [38, 53, 57, 60, 64], [40, 55, 59, 62, 69],
			[45, 55, 60, 64, 71], [43, 57, 59, 62, 69], [41, 55, 57, 60, 64], [40, 57, 59, 62, 64],
			[38, 57, 60, 64, 69], [45, 55, 59, 64, 67], [41, 52, 55, 60, 69], [43, 53, 57, 60, 62],
			[45, 52, 60, 64, 71], [40, 55, 59, 62, 67],
		],
		tune: [
			[0, 5, 76, 0.4], [1, 5, 72, 0.4], [2, 4, 69, 0.4], [4, 5, 74, 0.4], [4, 7, 71, 0.3], [6, 4, 72, 0.4],
			[8, 5, 76, 0.35], [9, 4, 71, 0.4], [10, 5, 67, 0.4], [12, 4, 74, 0.35], [13, 5, 71, 0.35],
		],
	},
};

// ---------------------------------------------------------------- the instruments

const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : 0.5 - 0.5 * Math.cos(Math.PI * x));

/** Adds a note to the circle. `side` is -1 to 1; both ears always get some of it, and in step, so that one speaker loses nothing. */
function ring(out, at, long, side, sound) {
	const [l, r] = out, n = l.length, from = Math.round(at * RATE), l_ = Math.cos((side + 1) * Math.PI / 4), r_ = Math.sin((side + 1) * Math.PI / 4);
	for (let i = 0; i < long * RATE; i++) {
		const v = sound(i / RATE), k = (((from + i) % n) + n) % n;
		l[k] += v * l_;
		r[k] += v * r_;
	}
}

/** Something like an electric piano: a soft hammer, a round tone, and a bell in it that is gone at once. */
function key(out, at, note, hard, side) {
	const f = pitch(note), last = 3.4 * (220 / f) ** 0.35, long = Math.min(last * 4, 14);
	ring(out, at, long, side, (t) => {
		const body = Math.sin(TAU * f * t) + 0.2 * Math.exp(-t / (last * 0.45)) * Math.sin(TAU * 2 * f * t) + 0.05 * Math.exp(-t / 0.5) * Math.sin(TAU * 4.003 * f * t);
		return 0.2 * hard * body * ease(t / 0.035) * Math.exp(-t / last) * ease((long - t) / 0.8);
	});
}

/** Triangles a hair apart, which swell and fade: the slow beating between them is the chorus. */
function pad(out, at, long, note, loud, side) {
	const f = pitch(note), swell = Math.min(3, long * 0.4), all = long + 3.5;
	for (const [cents, where, turn] of [[-4, -0.45, 0], [3, 0.45, 1.3], [0.5, 0, 2.1]]) {
		const g = f * 2 ** (cents / 1200);
		ring(out, at - 0.8, all, Math.max(-0.8, Math.min(0.8, side * 0.4 + where)), (t) => {
			let v = 0;
			for (const [k, a] of [[1, 1], [2, 0.12], [3, -0.11], [5, 0.03]]) v += a * Math.sin(TAU * g * k * t + turn * k);
			return 0.028 * loud * v * ease(t / swell) * ease((all - t) / 3.5) * (1 + 0.12 * Math.sin(TAU * 0.11 * t + turn));
		});
	}
}

/** Eight lines of echo that feed one another, darker each time round. Twice about the circle: the first fills them. */
function hall([l, r], mix) {
	const longs = [1423, 1637, 1873, 2069, 2377, 2683, 2971, 3301].map((d) => Math.round(d * RATE / 32000 * 1.35)), n = l.length;
	const lines = longs.map((d) => new Float64Array(d)), low = new Float64Array(8), at = new Int32Array(8), outL = new Float64Array(n), outR = new Float64Array(n);
	const keep = longs.map((d) => 10 ** (-3 * d / RATE / 4.2)), had = new Float64Array(8);
	for (let i = 0; i < n * 2; i++) {
		const k = i % n;
		let sum = 0;
		for (let j = 0; j < 8; j++) {
			low[j] += (lines[j][at[j]] - low[j]) * 0.34;
			had[j] = low[j] * keep[j];
			sum += had[j];
		}
		for (let j = 0; j < 8; j++) {
			lines[j][at[j]] = had[j] - sum / 4 + (j % 2 ? r[k] : l[k]) * 0.35;
			at[j] = (at[j] + 1) % longs[j];
		}
		if (i >= n) {
			outL[k] = had[0] + had[2] + had[4] - had[6] + 0.3 * (had[1] + had[3]);
			outR[k] = had[1] + had[3] + had[5] - had[7] + 0.3 * (had[0] + had[2]);
		}
	}
	return [l.map((v, i) => v * (1 - mix * 0.5) + outL[i] * mix), r.map((v, i) => v * (1 - mix * 0.5) + outR[i] * mix)];
}

/** Two poles, twice about the circle. */
function filter(x, f, high = false) {
	const w = TAU * f / RATE, a = Math.sin(w) / Math.SQRT2, c = Math.cos(w), a0 = 1 + a, n = x.length, out = new Float64Array(n);
	const b1 = (high ? -(1 + c) : 1 - c) / a0, b0 = (high ? -b1 : b1) / 2, a1 = -2 * c / a0, a2 = (1 - a) / a0;
	let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
	for (let i = 0; i < n * 2; i++) {
		const v = x[i % n], y = b0 * v + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2;
		x2 = x1; x1 = v; y2 = y1; y1 = y;
		out[i % n] = y;
	}
	return out;
}

function play(p) {
	const long = p.beat * 4 * p.bars, n = Math.round(p.chords.length * long * RATE);
	let out = [new Float64Array(n), new Float64Array(n)];
	// Nobody plays like a clock. The same dice each time, so that the same piece comes out.
	let seed = 20261227;
	const loose = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648 - 0.5);
	p.chords.forEach(([bass, ...hand], c) => {
		const at = c * long;
		pad(out, at, long, bass, 0.8 * p.pad, 0);
		key(out, at + 0.02, bass, 0.5 * p.keys, 0);
		hand.forEach((note, i) => {
			const side = (i / (hand.length - 1) - 0.5) * 0.9;
			pad(out, at, long, note, 0.75 * p.pad, side);
			if (!p.broken) key(out, at + i * p.roll + 0.03 + loose() * 0.03, note, (0.42 + loose() * 0.08) * p.keys, side);
		});
		for (const [i, b] of p.broken ?? []) key(out, at + b * p.beat + loose() * 0.03, hand[i], (0.42 + loose() * 0.1) * p.keys, (i / 3 - 0.5) * 0.9);
	});
	for (const [c, b, note, hard] of p.tune) key(out, c * long + b * p.beat + 0.03 + loose() * 0.04, note, hard * 0.8 * p.keys, 0.25 - (note % 5) * 0.1);
	out = hall(out, p.echo).map((x) => filter(filter(filter(x, p.dark), p.dark * 1.3), 38, true));
	const gain = 10 ** (LOUD / 20) / Math.sqrt((out[0].reduce((s, v) => s + v * v, 0) + out[1].reduce((s, v) => s + v * v, 0)) / 2 / n);
	return out.map((x) => x.map((v) => v * gain));
}

function wav([l, r]) {
	const n = l.length, b = Buffer.alloc(44 + n * 4);
	b.write('RIFF', 0); b.writeUInt32LE(36 + n * 4, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22);
	b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 4, 28); b.writeUInt16LE(4, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * 4, 40);
	for (let i = 0; i < n; i++) for (const [k, x] of [[0, l], [2, r]]) b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, x[i])) * 32767), 44 + i * 4 + k);
	return b;
}

/** What a recording measures, as it comes out of the file again. */
function measure(file) {
	const b = execFileSync(FFMPEG, ['-v', 'error', '-i', file, '-f', 'f32le', '-ac', '2', '-ar', String(RATE), '-'], { maxBuffer: 1 << 30 }), n = b.length / 8;
	const l = new Float64Array(n), r = new Float64Array(n);
	for (let i = 0; i < n; i++) { l[i] = b.readFloatLE(i * 8); r[i] = b.readFloatLE(i * 8 + 4); }
	const rms = (x) => 10 * Math.log10(x.reduce((s, v) => s + v * v, 0) / x.length + 1e-20), both = l.map((v, i) => (v + r[i]) / 2);
	const mean = 10 * Math.log10((10 ** (rms(l) / 10) + 10 ** (rms(r) / 10)) / 2);
	let peak = 0, step = 0;
	for (let i = 0; i < n; i++) { peak = Math.max(peak, Math.abs(l[i]), Math.abs(r[i])); if (i) step = Math.max(step, Math.abs(l[i] - l[i - 1]), Math.abs(r[i] - r[i - 1])); }
	return { seconds: n / RATE, mean, peak: 20 * Math.log10(peak), mono: rms(both) - mean, high: rms(filter(filter(both, 3000, true), 3000, true)) - mean,
		seam: Math.max(Math.abs(l[0] - l[n - 1]), Math.abs(r[0] - r[n - 1])) / step, bytes: fs.statSync(file).size };
}

const to = path.resolve(flags.to ?? path.join(root, 'game', 'sounds', 'music'));
for (const n of names) if (!PIECES[n]) { console.error(`No such piece: ${n}`); process.exit(1); }
let bad = false;
for (const name of names.length ? names : Object.keys(PIECES)) {
	const ogg = path.join(to, name + '.ogg');
	if ('check' in flags && !fs.existsSync(ogg)) continue;
	if (!('check' in flags)) {
		fs.mkdirSync(to, { recursive: true });
		const raw = path.join(os.tmpdir(), `music-${process.pid}.wav`);
		fs.writeFileSync(raw, wav(play(PIECES[name])));
		execFileSync(FFMPEG, ['-v', 'error', '-y', '-i', raw, '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', '-c:a', 'libvorbis', '-q:a', '4', '-serial_offset', '0', ogg]);
		if ('excerpt' in flags) execFileSync(FFMPEG, ['-v', 'error', '-y', '-i', raw, '-t', '40', '-af', 'afade=in:d=2,afade=out:st=37:d=3', '-c:a', 'libmp3lame', '-b:a', '160k', path.join(to, name + '-excerpt.mp3')]);
		fs.rmSync(raw);
	}
	const m = measure(ogg);
	// One speaker may lose three decibels of two that differ, and no more. The step from the end to the start is an ordinary one.
	const wrong = [m.seconds < 120 || m.seconds > 180 ? 'its length' : '', m.peak > -3 ? 'its peaks' : '', m.mono < -3 ? 'one speaker' : '', m.high > -40 ? 'too much above 3 kHz' : '', m.seam > 1 ? 'the seam' : '', m.bytes > 2.5e6 ? 'its size' : ''].filter(Boolean);
	bad ||= wrong.length > 0;
	console.log(`${wrong.length ? 'FAIL' : 'ok  '}  ${name}: ${m.seconds.toFixed(1)} s, mean ${m.mean.toFixed(1)} dB, peak ${m.peak.toFixed(1)}, one speaker ${m.mono.toFixed(1)}, above 3 kHz ${m.high.toFixed(0)}, seam ${m.seam.toFixed(2)} of the largest step, ${(m.bytes / 1e6).toFixed(2)} MB${wrong.length ? ': ' + wrong.join(', ') : ''}`);
}
process.exit(bad ? 1 : 0);
