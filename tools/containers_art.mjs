// The lettering of the shipping containers, as one picture that shaders/container.gdshader reads: owners' names with their
// marks, the letters and digits of the codes, the tables of weights and a data plate. After a change to it or to
// game/data/containers.json:
//   node tools/containers_art.mjs
// Each point holds how far it is from the edge of the nearest letter, half gray on the edge itself, so that the letters stay
// sharp from a step away and need no large picture.
import fs from 'node:fs';
import path from 'node:path';
import { openFont, Sheet } from './world/lettering.mjs';
import { png } from './world/util.mjs';

const root = path.resolve(import.meta.dirname, '..'), W = 1024, H = 864, K = 4, REACH = 6;
const { owners } = JSON.parse(fs.readFileSync(path.join(root, 'game/data/containers.json'), 'utf8'));
const bold = openFont(path.join(root, 'game/fonts/BarlowSemiCondensed-Bold.ttf')), plain = openFont(path.join(root, 'game/fonts/BarlowSemiCondensed-SemiBold.ttf'));
const ink = new Sheet(W * K, H * K, K);

/** A line of text from x, its foot at y, `wide` times as wide as the font has it, leaning by `lean`. */
function line(font, t, x, y, high, { wide = 1, lean = 0, gap = 0 } = {}) {
	const lines = [];
	for (const c of t) { const g = font.glyph(c); for (const l of g.lines) lines.push(l.map(([a, b]) => [x + a * high * wide + b * high * lean, y - b * high])); x += g.wide * high * wide + gap; }
	if (lines.length) ink.fill(lines);
	return x;
}
const wideOf = (font, t, high, wide = 1, gap = 0) => font.width(t) * high * wide + gap * (t.length - 1);
const middle = (font, t, x, y, high, more = {}) => line(font, t, x - wideOf(font, t, high, more.wide, more.gap) / 2, y, high, more);
const ring = (x, y, r, n = 48) => Array.from({ length: n }, (_, i) => [x + Math.cos(i / n * Math.PI * 2) * r, y + Math.sin(i / n * Math.PI * 2) * r]);
const box = (a, b, c, d) => [[a, b], [c, b], [c, d], [a, d]];

/** The marks beside the names, in a square of 72 about (x, y). */
const MARKS = {
	wave: (x, y) => { ink.fill([ring(x, y, 34)]); for (const s of [-1, 1]) { const up = [], lo = []; for (let i = 0; i <= 24; i++) { const u = x - 36 + i * 3, v = y + s * 9 + Math.sin(i / 24 * Math.PI * 4) * 6; up.push([u, v - 4]); lo.unshift([u, v + 4]); } ink.fill([[...up, ...lo]], 0); } },
	leaf: (x, y) => { for (const s of [-1, 1]) { const q = []; for (let i = 0; i <= 16; i++) { const t = i / 16; q.push([x + s * (3 + Math.sin(t * Math.PI) * 26), y + 32 - t * 64]); } q.push([x + s * 3, y - 32]); ink.fill([q]); } },
	star: (x, y) => ink.fill([Array.from({ length: 12 }, (_, i) => { const a = i / 12 * Math.PI * 2 - Math.PI / 2, r = i % 2 ? 14 : 35; return [x + Math.cos(a) * r, y + Math.sin(a) * r]; })]),
	bars: (x, y) => { for (const i of [0, 1, 2]) ink.fill([[[x - 34 + i * 9, y - 30 + i * 22], [x + 34, y - 30 + i * 22], [x + 28, y - 14 + i * 22], [x - 34 + i * 9 - 6, y - 14 + i * 22]]]); },
	ring: (x, y) => { ink.fill([ring(x, y, 34)]); ink.fill([ring(x, y, 21)], 0); ink.fill([[[x - 36, y - 5], [x + 36, y - 5], [x + 36, y + 5], [x - 36, y + 5]]]); },
	bird: (x, y) => { ink.fill([[[x - 36, y - 20], [x - 10, y - 14], [x + 2, y + 4], [x + 14, y - 14], [x + 36, y - 24], [x + 16, y + 4], [x + 3, y + 26], [x - 12, y + 6]]]); },
	diamond: (x, y) => { ink.fill([[[x, y - 35], [x + 35, y], [x, y + 35], [x - 35, y]]]); ink.fill([[[x, y - 17], [x + 17, y], [x, y + 17], [x - 17, y]]], 0); },
};
const STYLE = [null, { wide: 1.15 }, { wide: 1.0, lean: 0.18 }, { wide: 1.05, gap: 3 }, { wide: 1.2, lean: 0.12 }, { wide: 1.1 }, { wide: 1.05, lean: 0.2 }, { wide: 1.25 }];
owners.forEach((o, i) => {
	if (o.name) {
		const x = ((i - 1) % 2) * 512, y = Math.floor((i - 1) / 2) * 96, high = 56, st = { ...STYLE[i] };
		// The mark, and the name as wide as the rest of its row.
		const room = 512 - 96 - 18, w = wideOf(bold, o.name, high, st.wide, st.gap || 0);
		if (w > room) st.wide *= (room - (st.gap || 0) * o.name.length) / (w - (st.gap || 0) * o.name.length);
		MARKS[o.mark](x + 48, y + 48);
		line(bold, o.name, x + 98, y + 48 + high / 2, high, st);
	}
	[...o.code].forEach((c, k) => middle(plain, c, (i % 8) * 128 + k * 32 + 16, 384 + Math.floor(i / 8) * 40 + 34, 28));
});
for (let d = 0; d < 10; d++) middle(plain, String(d), d * 32 + 16, 464 + 34, 28);
['22G1', '42G1', '45G1'].forEach((t, i) => [...t].forEach((c, k) => middle(plain, c, 320 + i * 128 + k * 32 + 16, 464 + 34, 28)));
/** What each size may weigh, holds and weighs empty: gross, tare, load in kg, and the room inside in cubic meters. */
[[30480, 2230, 33.2], [32500, 3740, 67.7], [32500, 3900, 76.4]].forEach(([gross, tare, room], i) => {
	const x = i * 256, lb = (v) => Math.round(v * 2.20462 / 10) * 10, say = (v) => v.toLocaleString('en-US');
	[['GROSS', say(gross), 'KG'], ['', say(lb(gross)), 'LB'], ['TARE', say(tare), 'KG'], ['', say(lb(tare)), 'LB'], ['NET', say(gross - tare), 'KG'], ['', say(lb(gross - tare)), 'LB'], ['CU. CAP.', room.toFixed(1), 'CU.M'], ['', say(Math.round(room * 35.3147 / 10) * 10), 'CU.FT']].forEach(([a, b, c], k) => {
		const y = 504 + 28 + k * 30;
		if (a) line(plain, a, x + 6, y, 18);
		line(plain, b, x + 186 - wideOf(plain, b, 18), y, 18);
		line(plain, c, x + 196, y, 18);
	});
});
{
	// The plate on the door: raised letters on steel.
	const x = 768, y = 504;
	middle(bold, 'SAFETY APPROVAL', x + 128, y + 34, 18);
	['DATE MANUFACTURED', 'IDENTIFICATION NO.', 'MAX. GROSS MASS', 'ALLOWABLE STACKING', 'RACKING TEST LOAD', 'NEXT EXAMINATION'].forEach((t, k) => { line(plain, t, x + 14, y + 66 + k * 32, 11); ink.fill([box(x + 160, y + 56 + k * 32, x + 242, y + 67 + k * 32)]); });
}
middle(bold, '9\'6"', 62, 760 + 62, 44, { wide: 1.05 });
middle(bold, '2.9 M', 190, 760 + 62, 34);
middle(bold, 'CAUTION', 384, 760 + 40, 30, { wide: 1.1 });
middle(plain, 'HIGH CONTAINER', 384, 760 + 74, 20);

/** For each point the way to the nearest one where `on` holds, squared. */
function near(on) {
	const w = W * K, h = H * K, g = new Float32Array(w * h), out = new Float32Array(w * h), far = 1e6, most = REACH * K + 2;
	for (let x = 0; x < w; x++) { let d = far; for (let y = 0; y < h; y++) { d = on[y * w + x] ? 0 : d + 1; g[y * w + x] = d; } d = far; for (let y = h - 1; y >= 0; y--) { d = on[y * w + x] ? 0 : d + 1; if (d < g[y * w + x]) g[y * w + x] = d; } }
	for (let y = 0; y < h; y += 1) for (let x = 0; x < w; x++) { let best = most * most; for (let k = -most; k <= most; k++) { const u = x + k; if (u < 0 || u >= w) continue; const v = g[y * w + u], q = k * k + v * v; if (q < best) best = q; } out[y * w + x] = Math.sqrt(best); }
	return out;
}
const on = Uint8Array.from(ink.v, (v) => (v > 0.5 ? 1 : 0)), off = on.map((v) => 1 - v), to = near(on), from = near(off), img = new Uint8Array(W * H);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
	let d = 0;
	for (let j = 0; j < K; j++) for (let i = 0; i < K; i++) { const o = (y * K + j) * W * K + x * K + i; d += from[o] - to[o]; }
	img[y * W + x] = Math.max(0, Math.min(255, Math.round(127.5 + d / (K * K) / K / REACH * 127.5)));
}
fs.mkdirSync(path.join(root, 'game/textures'), { recursive: true });
png(path.join(root, 'game/textures/containers.png'), W, H, img, 1);
console.log(`containers.png: ${W} x ${H}, ${Math.round(fs.statSync(path.join(root, 'game/textures/containers.png')).size / 1024)} KB`);
