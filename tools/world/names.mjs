// The names of the streets on their signs (MUTCD, 11th Edition, 2D.45): how large the letters are by the street that the sign
// faces, how large the plate is that they need, and where it hangs. Over the road the letters are 12 in tall, on the arm of a
// signal where there is room between the pole and the heads; where there is none the name goes on the pole, as beside the road.
// The game draws what is written here: { t, c, s, w }, the words, the capitals in inches, the series and the width in meters.
import fs from 'node:fs';
import { add, mul, dot, right } from './util.mjs';
import { headAt, SIZE, HOUSE } from './mutcd.mjs';

const FT = 0.3048, IN = 0.0254;
const ABC = JSON.parse(fs.readFileSync(new URL('../../game/data/signs.json', import.meta.url))).letters;
/** Table 2D-3. What is not in it stays as it is: Way, Path, Row. */
const SHORT = { Avenue: 'Ave', Boulevard: 'Blvd', Causeway: 'Cswy', Circle: 'Cir', Court: 'Ct', Crescent: 'Cres', Drive: 'Dr', Expressway: 'Expwy', Freeway: 'Fwy', Highway: 'Hwy', Lane: 'Ln', Parkway: 'Pkwy', Place: 'Pl', Plaza: 'Plz', Road: 'Rd', Square: 'Sq', Street: 'St', Terrace: 'Ter', Trail: 'Tr', Turnpike: 'Tpk' };
const WAY = { North: 'N', South: 'S', East: 'E', West: 'W' };
const SMALL = new Set([...Object.values(SHORT), 'Way', 'Loop', 'Path', 'Row']);
/** How high the plate is for its letters, inches: the drawing of the D3-1. */
export const PLATE = { 4: 8, 6: 12, 8: 18, 12: 24 };
/** What is left clear between a plate and a pole or the backplate of a head. */
const CLEAR = 0.2;

/** "West Webster Street" is W Webster St on its sign. */
export function short(name) {
	const w = name.split(' ');
	if (w.length > 2 && WAY[w[0]]) w[0] = WAY[w[0]];
	if (w.length > 1 && SHORT[w.at(-1)]) w[w.length - 1] = SHORT[w.at(-1)];
	return w.join(' ');
}
/** The words by how tall they are: which end of the street and what kind of street are three quarters. */
function parts(t) {
	const w = t.split(' '), out = [];
	if (w.length > 1 && Object.values(WAY).includes(w[0])) out.push([w.shift(), 0.75]);
	const last = w.length > 1 && SMALL.has(w.at(-1)) ? w.pop() : null;
	out.push([w.join(' '), 1]);
	if (last) out.push([last, 0.75]);
	return out;
}
/** As wide as the words are with 0.75 of a capital at both ends and between them. */
export const wide = (t, c, s) => { const p = parts(t); return (p.reduce((x, [w, k]) => x + k * [...w].reduce((n, ch) => n + (ABC[s][ch]?.[2] ?? 0.6), 0), 0) + 0.75 * (p.length + 1)) * c * IN; };
/** The sign for a name, `c` inches, no wider than `room`; narrower letters before a plate past `usual`. Null where none fits. */
export function sign(name, c, room = Infinity, usual = Infinity) {
	const t = short(name), fits = ['D', 'C', 'B'].map((s) => [s, wide(t, c, s)]).filter(([, w]) => w <= room);
	if (!fits.length) return null;
	const [s, w] = fits.find((q) => q[1] <= usual) || fits.at(-1);
	// Plates come in steps of 6 in, where there is room for it.
	return { t, c, s, w: Math.min(room, Math.max(24 * IN, Math.ceil(w / (6 * IN)) * 6 * IN)) };
}
/** Table 2D-6, for a sign on a post: by the street it faces, not the one it names. */
export const letters = (e) => (e.sec.n > 1 ? (e.sec.mph > 40 ? 8 : 6) : e.sec.mph <= 25 && e.cls !== 'core' && e.cls !== 'collector' ? 4 : 6);
export const tall = (q) => PLATE[q.c] * IN;

/** Both names on top of a STOP sign, one over the other from `up`: each { ...sign, e the street it faces, up, f, o }, `o` how
 *  far its middle is moved off the post, so that no end of it hangs over the pavement. `over(p)` says how far a place is on it. */
export function onStop(q, own, other, up, over) {
	const out = [];
	// The driver on the street that has the STOP reads the other's name; its own is for those who come along the other.
	for (const [e, faces, d] of [[q.e, other.e, right(own.d)], [other.e, q.e, right(other.d)]]) {
		// A ramp has no name for those who pass it, or some would turn into it the wrong way (03).
		if (e.cls === 'ramp') continue;
		const s = sign(e.name, letters(faces), Infinity, letters(faces) > 4 ? 1.83 : 1.22), h = tall(s), f = d, along = right(f);
		let best = 0, least = Infinity;
		for (let k = 0; k <= s.w / 2 - 0.08; k += 0.05) for (const o of [k, -k]) {
			const out = Math.max(...[-1, 1].map((i) => over(add(q.p, mul(along, o + i * (s.w / 2 + 0.1))))));
			if (out < least - 1e-6) { least = out; best = o; }
		}
		out.push({ ...s, faces, up: up + h / 2, f, o: best, over: Math.max(0, least) });
		up += h + 0.045;
	}
	return out;
}

/** Whether a plate about `m` is before a head of this signal, or right behind one. */
const covers = (sig, q, m, along) => sig.heads.some((h) => {
	const [x, z, y] = headAt(sig, h), v = [x - m[0], z - m[1]], half = SIZE[h.type];
	return Math.abs(dot(v, right(along))) < 1.2 && Math.abs(dot(v, along)) < q.w / 2 + half[1] / 2 + 0.05 && Math.abs(y - q.y) < tall(q) / 2 + half[0] / 2;
});
/** The street of an arm is a ramp: its name is on no sign. */
const ramp = (a, legs) => legs.some((l) => l.e.cls === 'ramp' && l.e.name === a.street);

/** The names at one signal, whose streets are `legs`: writes `sign` into its arms. */
export function overhead(sig, legs) {
	sig.poles.forEach((p, pi) => p.arms.forEach((a, ai) => {
		if (!a.street) return;
		// None, and said so, for the game gives a name to the arms of older maps.
		if (ramp(a, legs)) { a.sign = null; return; }
		const ap = sig.approaches.find((q) => q.phase === a.phase), heads = sig.heads.filter((h) => h.mount === 'arm' && h.pole === pi && h.arm === ai).map((h) => [h.u, SIZE[h.type][1] / 2]).sort((x, y) => x[0] - y[0]);
		const gaps = [[0.4, heads[0][0] - heads[0][1] - CLEAR], ...heads.slice(1).map(([u, r], i) => [heads[i][0] + heads[i][1] + CLEAR, u - r - CLEAR])];
		for (const [from, to] of gaps) {
			const s = sign(a.street, 12, to - from);
			if (!s) continue;
			// Next to the pole, not in the middle of a long arm. In a box with a lamp it hangs under the arm; else it is before it.
			const u = from + s.w / 2, box = sig.style === 'west', at = box ? a.y - 0.46 : Math.max(sig.style === 'ornamental' ? sweep(u, a.len, a.y) : a.y, 17 * FT + tall(s) / 2 + 0.03);
			const q = { ...s, w: Math.round(s.w * 1000) / 1000, u: Math.round(u * 100) / 100, y: Math.round(at * 100) / 100 };
			// Another pole may have a head right here.
			if (covers(sig, q, add([p.p[0], p.p[2]], mul(a.dir, q.u)), a.dir)) continue;
			a.sign = q;
			return;
		}
		// On the pole, out over the sidewalk: over the low head that some have, and under the arm.
		const s = sign(a.street, letters(legs[ap.leg].e), Infinity, 1.83);
		for (const y of [5.35, 4.75, 4.2, 3.6, 3]) {
			const q = { ...s, w: Math.round(s.w * 1000) / 1000, u: -Math.round((s.w / 2 + 0.2) * 100) / 100, y, post: 1 };
			if (covers(sig, q, add([p.p[0], p.p[2]], mul(a.dir, q.u)), a.dir) || p.arms.some((b) => b.sign?.post && Math.abs(b.sign.y - y) < tall(q))) continue;
			a.sign = q;
			return;
		}
	}));
}
/** An arm that comes up out of its pole in a sweep, as the game draws it (Hardware.swept_y). */
const sweep = (u, len, y) => { const f = Math.min(1, u / Math.min(len, 3.2)); return y - 1.35 * (1 - f) ** 2 - 0.1 * (1 - u / len); };

/** Every name against 2D.45, and against what it hangs beside. `posts` are those of `onStop`, each with `p` and `where`. */
export function check(signals, posts, { legs = (sig) => sig.legs, over = () => 0, wires = [] } = {}) {
	const out = [], say = (level, rule, where, text) => out.push({ level, rule, text: `${where}: ${text}` });
	const both = (q, where, least) => {
		if (q.c < least) say('must', '2D.45', where, `${q.t} in letters of ${q.c} in, where ${least} in are asked for${HOUSE}`);
		if (q.w < wide(q.t, q.c, q.s) - 0.002) say('must', '2D.45', where, `${q.t} does not fit its plate of ${q.w.toFixed(2)} m`);
		if (q.t !== short(q.t)) say('should', '2D.45', where, `${q.t} is not abbreviated as Table 2D-3 has it`);
	};
	const near = (p, a, b) => { const d = [b[0] - a[0], b[1] - a[1]], k = Math.max(0, Math.min(1, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] ** 2 + d[1] ** 2 || 1))); return [Math.hypot(p[0] - a[0] - d[0] * k, p[1] - a[1] - d[1] * k), k]; };
	const wired = (q, m, y, along, where) => { for (const [a, ya, b, yb] of wires) if (Math.abs(a[0] - m[0]) < 90 && Math.abs(a[1] - m[1]) < 90) for (const i of [-1, 0, 1]) { const [d, k] = near(add(m, mul(along, i * q.w / 2)), a, b); if (d < 0.6 && ya + (yb - ya) * k - 4 * 0.021 * Math.hypot(b[0] - a[0], b[1] - a[1]) * k * (1 - k) < y + tall(q) / 2 + 0.3) say('must', '2A.16', where, `${q.t} hangs in a wire${HOUSE}`); } };
	for (const q of posts) {
		const along = right(q.f), m = add(q.p, mul(along, q.o)), low = q.up - tall(q) / 2;
		both(q, q.where, letters(q.faces));
		if (low < 7 * FT - 0.001) say('must', '2A.15', q.where, `${q.t} is ${(low / FT).toFixed(1)} ft up`);
		if (Math.max(...[-1, 1].map((i) => over(add(m, mul(along, i * q.w / 2))))) > 0.02) say('must', '2A.15', q.where, `${q.t} hangs over the pavement ${(low / FT).toFixed(1)} ft up`);
		if (Math.abs(q.o) > q.w / 2) say('must', '2D.45', q.where, `${q.t} is off its post`);
		wired(q, m, q.y + q.up, along, q.where);
	}
	for (const sig of signals) sig.poles.forEach((p, pi) => p.arms.forEach((a) => {
		if (!a.street) return;
		const q = a.sign, at = [p.p[0], p.p[2]], ap = sig.approaches.find((k) => k.phase === a.phase);
		if (ramp(a, legs(sig))) return q && say('must', '2D.45', sig.name, `${q.t} is the name of a ramp${HOUSE}`);
		if (!q) return say('must', '2D.45', sig.name, `${a.street} has no sign on its arm`);
		both(q, sig.name, q.post ? letters(legs(sig)[ap.leg].e) : 12);
		const m = add(at, mul(a.dir, q.u)), low = q.y - tall(q) / 2;
		if (!q.post && low < 17 * FT - 0.005) say('must', '2A.15', sig.name, `${q.t} is ${(low / FT).toFixed(1)} ft over the road`);
		if (q.post && Math.max(...[-1, 1].map((i) => over(add(m, mul(a.dir, i * q.w / 2))))) > 0.02) say('must', '2A.15', sig.name, `${q.t} hangs over the pavement ${(low / FT).toFixed(1)} ft up`);
		if (covers(sig, q, m, a.dir)) say('must', '2A.16', sig.name, `${q.t} is before or behind a signal head${HOUSE}`);
		wired(q, m, q.y, a.dir, sig.name);
	}));
	return out;
}
