// Whether drivers can see the signs that are for them. Nothing may stand in front of a sign's face (MUTCD 2A.16, 2A.19):
// not a street light, a pole, a cabinet, a low branch or another sign. A driver goes along the lane with the eye 1.1 m
// over the pavement, from as far as it takes to stop down to 15 m before the sign. Whatever hides more than a fifth of the
// face for longer than a second, or for half of that way, blocks it. A pole that a driver just passes does not.
// Street lights and poles ask before they are put up (`hides`); at the end `look` goes over everything that stands.
import { sub, mul, add, dot, right, dist } from './util.mjs';

const EYE = 1.1, SEAT = 0.4, NEAR = 15, STEP = 2.5, HIDDEN = 0.2, BAND = 0.25, TOP = 5, CELL = 40;
/** The face is looked at in so many columns and rows. */
const COLS = [-0.9, -0.7, -0.5, -0.3, -0.1, 0.1, 0.3, 0.5, 0.7, 0.9], ROWS = [-0.7, 0, 0.7];
const cellsOf = (box, use) => { for (let i = Math.floor(box[0] / CELL); i <= Math.floor(box[2] / CELL); i++) for (let j = Math.floor(box[1] / CELL); j <= Math.floor(box[3] / CELL); j++) use(`${i},${j}`); };
const into = (map, box, v) => cellsOf(box, (k) => { if (!map.has(k)) map.set(k, []); map.get(k).push(v); });

/** How wide a model is at each quarter of a meter above its foot: half of it, from its surfaces. Leaves do not reach out as far as their squares. */
export function girth(model) {
	const out = new Array(TOP / BAND).fill(0);
	for (const [mat, s] of Object.entries(model)) {
		const v = s.v, at = (i, k) => v[i * 10 + k], part = mat === 'leaf' ? 0.8 : 1;
		for (let q = 0; q < s.i.length; q += 3) {
			const t = [s.i[q], s.i[q + 1], s.i[q + 2]];
			for (let e = 0; e < 3; e++) {
				const a = t[e], b = t[(e + 1) % 3];
				for (let k = 0; k <= 8; k++) {
					const u = k / 8, y = at(a, 1) + (at(b, 1) - at(a, 1)) * u, n = Math.floor(y / BAND);
					if (n >= 0 && n < out.length) out[n] = Math.max(out[n], part * Math.hypot(at(a, 0) + (at(b, 0) - at(a, 0)) * u, at(a, 2) + (at(b, 2) - at(a, 2)) * u));
				}
			}
		}
	}
	// A long side of a pole has no points on the way up.
	let last = 0;
	for (let n = out.length - 1; n >= 0; n--) if (out[n]) last = Math.max(last, n);
	for (let n = 1; n < last; n++) if (!out[n]) out[n] = out[n - 1];
	return out;
}
/** A round thing: `r` its half width at each quarter of a meter, `size` how much larger than its model. */
export const round = (what, p, y, r, size = 1, tall = size) => ({ what, p, y, reach: Math.max(...r) * size, wide: (h) => (h < 0 ? 0 : (r[Math.floor(h / tall / BAND)] || 0) * size) });
/** A post, `r` thick, up to `top`. */
export const post = (what, p, y, r, top = TOP) => ({ what, p, y, reach: r, wide: (h) => (h >= 0 && h < top ? r : 0) });
/** A box or a plate: `f` the way its front looks, `low` and `top` over y. */
export const slab = (what, p, y, f, hw, hd, low, top) => {
	const r = right(f), ks = [[1, 1], [-1, 1], [-1, -1], [1, -1]].map(([i, j]) => add(add(p, mul(r, hw * i)), mul(f, hd * j)));
	return { what, p, y, reach: Math.hypot(hw, hd), corners: ks, wide: (h) => (h >= low && h < top ? 1 : 0) };
};

/** `stop` how far it takes to stop, in feet, by speed. */
export function sight({ net, roadY, stop }) {
	const lanes = new Map(), watched = new Map(), all = [];
	for (const L of net.lanes || []) for (let i = 1; i < L.pts.length; i++) { const a = L.pts[i - 1], b = L.pts[i]; into(lanes, [Math.min(a[0], b[0]) - 15, Math.min(a[1], b[1]) - 15, Math.max(a[0], b[0]) + 15, Math.max(a[1], b[1]) + 15], [L, i]); }
	const long = new Map();
	const lengths = (L) => { if (!long.has(L)) { const s = [0]; for (let i = 1; i < L.pts.length; i++) s.push(s[i - 1] + dist(L.pts[i - 1], L.pts[i])); long.set(L, s); } return long.get(L); };

	/** Where the eyes of the driver are who comes up to a sign: [[x, height, z], ...], the farthest first. */
	const eyes = (q) => {
		let best = null, way = null, from = 0, off = 15;
		const list = q.toward ? q.toward.e.lanes[q.toward.dirIn].flatMap((L) => L.pts.slice(1).map((_, i) => [L, i + 1])) : lanes.get(`${Math.floor(q.p[0] / CELL)},${Math.floor(q.p[1] / CELL)}`) || [];
		if (q.toward) off = 80;
		for (const [L, i] of list) {
			const a = L.pts[i - 1], v = sub(L.pts[i], a), len = Math.hypot(v[0], v[1]);
			if (len < 0.01) continue;
			const d = mul(v, 1 / len), w = sub(q.p, a), s = dot(w, d), o = Math.abs(dot(w, right(d))), end = i === L.pts.length - 1, start = i === 1;
			// A sign at the stop line stands a little past the end of its lane, one across the street farther.
			if (dot(d, q.f) > -0.7 || s < (start ? -12 : -0.5) || s > len + (end ? (q.toward ? 60 : 12) : 0.5) || o >= off) continue;
			best = L; way = d; off = o; from = lengths(L)[i - 1] + s;
		}
		if (!best) return null;
		const s = lengths(best), out = [], far = (stop[net.edges[best.edge]?.sec.mph] ?? 200) * 0.3048;
		// One across a corner is for whoever has come up to it, on the last 30 m to the stop line.
		const ways = q.toward ? Array.from({ length: 13 }, (_, i) => s[s.length - 1] - 30 + i * STEP) : Array.from({ length: Math.ceil((far - NEAR) / STEP) + 1 }, (_, i, n = Math.ceil((far - NEAR) / STEP)) => from - NEAR - (n - i) * STEP);
		for (const at of ways) {
			// Round the end of a median they come straight on, out of the junction.
			if (at < 0 && !q.nose) continue;
			let i = 1;
			while (i < s.length - 1 && s[i] < at) i++;
			const a = best.pts[i - 1], v = mul(sub(best.pts[i], a), 1 / (s[i] - s[i - 1] || 1)), p = add(add(a, mul(v, at - s[i - 1])), mul(right(v), -SEAT));
			out.push([p[0], roadY(p) + EYE, p[1]]);
		}
		return { list: out, mph: net.edges[best.edge]?.sec.mph ?? 30 };
	};

	/** How much of the face these things hide from one eye. */
	const hidden = (q, eye, things) => {
		const e = [eye[0], eye[2]], D = sub(q.p, e), len = Math.hypot(D[0], D[1]), u = mul(D, 1 / len), n = right(u), face = Math.abs(dot(u, q.f)) * q.w / 2, mid = q.y + q.up, on = [];
		for (const k of things) {
			const w = sub(k.p, e), t = dot(w, u) / len;
			// Beside the driver, or at the sign and behind it.
			if (t < 0.03 || t * len > len - 0.35) continue;
			const o = dot(w, n);
			if (Math.abs(o) > k.reach + face * t) continue;
			let lo = 0, hi = 0;
			if (k.corners) { const c = k.corners.map((p) => dot(sub(p, e), n)); lo = Math.min(...c); hi = Math.max(...c); }
			on.push([k, t, o, lo, hi]);
		}
		if (!on.length) return [0];
		let gone = 0;
		const by = new Map();
		for (const r of ROWS) for (const c of COLS) {
			const x = c * face, y = mid + r * q.h / 2;
			const what = on.find(([k, t, o, lo, hi]) => { const wide = k.wide(eye[1] + (y - eye[1]) * t - k.y); return wide > 0 && (k.corners ? x * t > lo && x * t < hi : Math.abs(x * t - o) < wide); });
			if (what) { gone++; by.set(what[0], (by.get(what[0]) || 0) + 1); }
		}
		return [gone / (ROWS.length * COLS.length), by];
	};
	/** For how many seconds on end the sign is hidden, at the speed of the street, on what part of the whole way, and by what. */
	const gone = (q, things) => {
		let run = 0, most = 0, all = 0;
		const by = new Map();
		for (const eye of q.eyes) {
			const [part, who] = hidden(q, eye, things);
			run = part > HIDDEN ? run + STEP : 0;
			most = Math.max(most, run);
			if (part > HIDDEN) all++;
			if (part > HIDDEN) for (const [k, v] of who) by.set(k, (by.get(k) || 0) + v);
		}
		return { time: most / (q.mph * 0.44704), part: all / q.eyes.length, by: [...by].sort((a, b) => b[1] - a[1]).map(([k]) => k) };
	};
	/** Too long for a driver: so many seconds, or half of the way. */
	const lost = (g, seconds) => g.time > seconds || g.part > 0.5;
	const boxOf = (q, more = 1) => { const xs = [q.p[0], ...q.eyes.map((e) => e[0])], zs = [q.p[1], ...q.eyes.map((e) => e[2])]; return [Math.min(...xs) - more, Math.min(...zs) - more, Math.max(...xs) + more, Math.max(...zs) + more]; };
	const inside = (b, p) => p[0] >= b[0] && p[0] <= b[2] && p[1] >= b[1] && p[1] <= b[3];

	/** The sign as it is looked at, or null where nobody drives up to it. */
	const seen = (q) => { const e = eyes(q); return e?.list.length ? { ...q, eyes: e.list, mph: e.mph } : null; };
	const me = {
		/** From here on nothing is to be put up before this sign. */
		watch(q) { const s = seen(q); if (!s) return; s.box = boxOf(s); all.push(s); into(watched, s.box, s); },
		/** Whether something would block a sign that is watched, or nearly, alone or together with what it stands `beside`. */
		hides(thing, beside = []) { return (watched.get(`${Math.floor(thing.p[0] / CELL)},${Math.floor(thing.p[1] / CELL)}`) || []).some((q) => inside(q.box, thing.p) && lost(gone(q, [thing, ...beside]), 0.5)); },
		/** Whether one of these things blocks a sign that is to stand here. */
		blocked(q, things) { const s = seen(q); return !!s && lost(gone(s, things.filter((k) => inside(boxOf(s, 5), k.p))), 0.5); },
		/** All watched signs that something blocks for so many seconds: [{ q, time, by }], and how many there are. */
		look(things, seconds = 1) {
			const cells = new Map(), out = [];
			for (const k of things) into(cells, [k.p[0], k.p[1], k.p[0], k.p[1]], k);
			for (const q of all) {
				const b = boxOf(q, 6), near = [];
				cellsOf(b, (c) => { for (const k of cells.get(c) || []) if (inside(b, k.p)) near.push(k); });
				const g = gone(q, near);
				if (lost(g, seconds)) out.push({ q, ...g });
			}
			return { signs: all.length, blocked: out };
		},
	};
	return me;
}
/** What is wrong with what `look` found: a hidden STOP or YIELD stops the build, others are listed. Guidance in the 11th Edition. */
export const check = (blocked) => blocked.map((b) => ({
	level: /^R1-[12]/.test(b.q.code) ? 'must' : 'should', rule: '2A.19',
	text: `${b.q.e?.name || 'a street'}: ${b.q.code} at ${b.q.p.map((v) => v.toFixed(1)).join(', ')} is hidden for ${b.time.toFixed(1)} s by ${b.by.slice(0, 3).map((k) => `${k.what} at ${k.p.map((v) => v.toFixed(1)).join(', ')}`).join('; ')}`,
}));
