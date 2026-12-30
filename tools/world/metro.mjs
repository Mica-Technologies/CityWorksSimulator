// The metro: lines under the streets, from a few points each and a list of stations (see maps/merrimack_metro.mjs).
// `planMetro` lays out the tracks, finds how deep they go, finds a free lot beside the street for every way in, and
// clears the ground where the line runs in the open. `finish` then draws it all into squares of its own and writes
// metro.json, which the game's trains run by. Everything here is in metres; `s` runs along the middle of a line, `o`
// is to the right of it, and heights are of the top of the rail unless said.
import fs from 'node:fs';
import path from 'node:path';
import { add, sub, mul, dot, dist, norm, right, lerp, clamp, smooth, mix } from './util.mjs';
import { Kit, pack, save, faceNormal } from './mesh.mjs';

const STEP = 5, WINDOW = 40, GRADE = 0.04;
export const HALF_GAP = 2.1, ISLAND = 6.0, HALF_STATION = 48, PLATFORM = 1.05, EDGE = 1.52;
const MEZZ = 5.3, ROOF = 4.7, SLOPE = 0.6, BRIDGE = 6.5, FLARE = 100, ZONE = 60;
const mph = (v) => v * 0.44704, r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;

/** A line of straights and arcs through points, each bend as wide as it can be up to `most`. */
class Way {
	constructor(pts, most = 260) {
		this.parts = [];
		let from = pts[0];
		const n = pts.length;
		for (let i = 1; i < n; i++) {
			const a = pts[i - 1], b = pts[i], d = norm(sub(b, a));
			if (i === n - 1) { this._line(from, b); break; }
			const e = norm(sub(pts[i + 1], b)), turn = Math.atan2(d[0] * e[1] - d[1] * e[0], dot(d, e));
			const room = Math.min(dist(a, b), dist(b, pts[i + 1])) * 0.48;
			const R = Math.abs(turn) < 0.35 ? Math.min(3000, room / Math.tan(Math.abs(turn) / 2)) : most, T = R * Math.tan(Math.abs(turn) / 2);
			if (Math.abs(turn) < 1e-4) continue;
			const p = sub(b, mul(d, T));
			this._line(from, p);
			this.parts.push({ arc: true, p, d, R, side: Math.sign(turn), len: R * Math.abs(turn) });
			from = add(b, mul(e, T));
		}
		let s = 0;
		for (const q of this.parts) { q.s = s; s += q.len; }
		this.length = s;
	}
	_line(a, b) { const len = dist(a, b); if (len > 0.01) this.parts.push({ p: a, d: norm(sub(b, a)), len }); }
	at(s) {
		let q = this.parts[0];
		for (const k of this.parts) if (k.s <= s) q = k;
		const u = s - q.s;
		if (!q.arc) return { p: add(q.p, mul(q.d, u)), d: q.d, R: 0 };
		const a = q.side * u / q.R, r = mul(right(q.d), q.side), c = add(q.p, mul(r, q.R)), rot = (v) => [v[0] * Math.cos(a) - v[1] * Math.sin(a), v[0] * Math.sin(a) + v[1] * Math.cos(a)];
		return { p: add(c, rot(mul(r, -q.R))), d: rot(q.d), R: q.R };
	}
	near(p) {
		let best = 0, m = 1e9;
		for (let s = 0; s <= this.length; s += 4) { const k = dist(this.at(s).p, p); if (k < m) { m = k; best = s; } }
		for (let s = best - 4; s <= best + 4; s += 0.25) { const k = dist(this.at(clamp(s, 0, this.length)).p, p); if (k < m) { m = k; best = s; } }
		return clamp(best, 0, this.length);
	}
}

export function planMetro(ctx) {
	const { M, net, roadY, landY, HT, NG, HALF, lot, mark, width, railY, KERB, log } = ctx, G = 5;
	const lines = [], holes = [], ways = [], low = (p) => Math.min(roadY(p), landY(p[0], p[1]));
	for (const L of M.lines) {
		const way = new Way(L.pts), line = { ...L, way, stations: [] };
		for (const S of L.stations) line.stations.push({ ...S, line, s: way.near(S.near) });
		line.stations.forEach((S) => {
			// A platform is straight: the station moves along until it is.
			for (let k = 0; k < 80; k++) {
				const bad = [-55, -25, 0, 25, 55].filter((t) => { const R = way.at(clamp(S.s + t, 0, way.length)).R; return R && R < 40000; });
				if (!bad.length) break;
				S.s += bad.reduce((a, b) => a + b, 0) > 0 ? -4 : 4;
			}
			const q = way.at(S.s), a = way.at(S.s - 48).p, b = way.at(S.s + 48).p;
			S.c = q.p; S.d = norm(sub(b, a)); S.r = right(S.d);
		});
		const st = line.stations, first = st[0], last = st[st.length - 1];
		line.from = first.s - 150; line.to = last.s + 150;
		line.h = (s) => {
			let h = HALF_GAP;
			for (const S of st) {
				if (S.kind !== 'island') continue;
				if ((S.end === 'start' && s < S.s) || (S.end === 'finish' && s > S.s)) return ISLAND;
				h = Math.max(h, lerp(ISLAND, HALF_GAP, (1 - Math.cos(Math.PI * clamp((Math.abs(s - S.s) - 52) / FLARE, 0, 1))) / 2));
			}
			return h;
		};
		// ------------------------------------------------ how deep: as high as the ground, the river and the roads let it
		const n = Math.ceil((line.to - line.from) / STEP) + 1, sAt = (i) => line.from + i * STEP, iAt = (s) => clamp(Math.round((s - line.from) / STEP), 0, n - 1);
		const openFrom = st.some((S) => S.open) ? st.find((S) => S.open).s - 760 : 1e9;
		const U = new Float64Array(n);
		for (let i = 0; i < n; i++) {
			const s = sAt(i), q = way.at(s), r = right(q.d);
			let g = 1e9;
			for (let o = -10; o <= 10; o += 5) g = Math.min(g, low(add(q.p, mul(r, o))));
			const road = net.edges.some((e) => e.cls !== 'ramp' && Math.abs(q.p[0] - e.path.at(e.len / 2)[0]) < e.len && Math.abs(q.p[1] - e.path.at(e.len / 2)[1]) < e.len + 30 && s > openFrom && near(e, q.p) < 24);
			U[i] = s > openFrom && !road ? railY(clamp(q.p[1], -HALF, HALF)) + 0.05 : g - (s > openFrom ? 6.1 : 6.8);
		}
		for (const S of st) {
			let g = 1e9;
			for (let t = -60; t <= 60; t += 6) for (let o = -20; o <= 20; o += 8) g = Math.min(g, low(add(add(S.c, mul(S.d, t)), mul(S.r, o))));
			const top = S.below ? lines.flatMap((l) => l.stations).find((q) => q.id === S.below).y - 6.6 : S.open ? 1e9 : g - 9.9;
			for (let i = iAt(S.s - 60); i <= iAt(S.s + 60); i++) U[i] = Math.min(U[i], top);
		}
		let E = U;
		for (let turn = 0; turn < 8; turn++) {
			E = U.slice();
			for (let i = 1; i < n; i++) E[i] = Math.min(E[i], E[i - 1] + GRADE * STEP);
			for (let i = n - 2; i >= 0; i--) E[i] = Math.min(E[i], E[i + 1] + GRADE * STEP);
			for (const S of st) {
				const a = S.end === 'start' ? 0 : iAt(S.s - 95), b = S.end === 'finish' ? n - 1 : iAt(S.s + 95);
				let m = 1e9;
				for (let i = a; i <= b; i++) m = Math.min(m, E[i]);
				for (let i = a; i <= b; i++) U[i] = m;
			}
		}
		const w = WINDOW / STEP, Y = Array.from({ length: n }, (_, i) => { let t = 0, c = 0; for (let k = -w; k <= w; k++) { t += E[clamp(i + k, 0, n - 1)]; c++; } return t / c; });
		line.y = (s) => { const a = clamp((s - line.from) / STEP, 0, n - 1.001), i = Math.floor(a); return lerp(Y[i], Y[i + 1], a - i); };
		for (const S of st) S.y = line.y(S.s);
		line.kindAt = (s) => {
			if (s < openFrom) return 'box';
			const q = way.at(clamp(s, 0, way.length)), c = (line.land ? line.land(s) : landY(q.p[0], q.p[1])) - line.y(s);
			return c > ROOF + 0.9 ? 'box' : c > 0.7 ? 'trench' : 'open';
		};
		// Kept as it was before the ground is touched.
		const was = Array.from({ length: n }, (_, i) => { const q = way.at(sAt(i)); return landY(q.p[0], q.p[1]); });
		line.land = (s) => { const a = clamp((s - line.from) / STEP, 0, n - 1.001), i = Math.floor(a); return lerp(was[i], was[i + 1], a - i); };
		lines.push(line);
	}
	// ------------------------------------------------ the open stretch: its bed, and nothing else on it
	for (const line of lines) for (let s = line.from; s < line.to; s += STEP) {
		const kind = line.kindAt(s);
		if (kind === 'box') continue;
		const q = line.way.at(s), r = right(q.d), w = line.h(s) + 3;
		for (let o = -w; o <= w; o += 2) mark(add(q.p, mul(r, o)), 3);
		if (kind === 'trench') { const e = line.way.at(s + STEP), re = right(e.d), a = line.h(s) + 2.45, b = line.h(s + STEP) + 2.45; holes.push([add(q.p, mul(r, -a)), add(e.p, mul(re, -b)), add(e.p, mul(re, b)), add(q.p, mul(r, a))]); }
	}
	const grade = (inside, y, fade = 0.5) => { for (let j = 0; j < NG; j++) for (let i = 0; i < NG; i++) { const out = inside([i * G - HALF, j * G - HALF]); if (out < 40) { const k = j * NG + i, room = Math.max(0, out) * fade; HT[k] = clamp(HT[k], y - 0.5 - room, y - 0.5 + room); } } };
	for (const line of lines) {
		// Each point of the ground takes the height of the nearest place on the line.
		const seen = new Map();
		for (let s = line.from; s <= line.to; s += 2.5) {
			if (line.kindAt(s) !== 'open') continue;
			const q = line.way.at(s), w = line.h(s) + 3.6, y = line.y(s);
			for (let j = Math.ceil((q.p[1] - 45 + HALF) / G); j <= (q.p[1] + 45 + HALF) / G; j++) for (let i = Math.ceil((q.p[0] - 45 + HALF) / G); i <= (q.p[0] + 45 + HALF) / G; i++) {
				if (i < 0 || j < 0 || i >= NG || j >= NG) continue;
				const v = [i * G - HALF, j * G - HALF], d = dist(v, q.p), k = j * NG + i, was = seen.get(k);
				if (!was || d < was[0]) seen.set(k, [d, y, Math.max(0, d - w) * 0.5]);
			}
		}
		for (const [k, [, y, room]] of seen) HT[k] = clamp(HT[k], y - 0.5 - room, y - 0.5 + room);
	}
	const local = (S) => (p) => { const v = sub(p, S.c); return [dot(v, S.d), dot(v, S.r)]; };
	for (const line of lines) for (const S of line.stations) if (S.yard) {
		// The yard lies to the river side of the end of the line.
		const to = local(S);
		S.yardBox = [70, 350, -72, 8];
		grade((p) => { const [t, o] = to(p); return Math.max(S.yardBox[0] - t, t - S.yardBox[1], S.yardBox[2] - o, o - S.yardBox[3]); }, S.y);
		for (let t = S.yardBox[0] - 8; t < S.yardBox[1] + 8; t += 3) for (let o = S.yardBox[2] - 8; o < S.yardBox[3] + 4; o += 3) mark(add(add(S.c, mul(S.d, t)), mul(S.r, o)), 2.5);
	}
	// ------------------------------------------------ the ways in: beside the sidewalk, never on it
	const streets = new Map();
	for (const e of net.edges) { if (!streets.has(e.name)) streets.set(e.name, []); streets.get(e.name).push(e); }
	for (const line of lines) for (const S of line.stations) {
		S.ways = [];
		if (S.below) continue;
		const wall = S.kind === 'island' ? 7.5 : 7.2, floor = S.y + MEZZ, spots = [], P = (t, o) => add(add(S.c, mul(S.d, t)), mul(S.r, o));
		for (const e of streets.get(S.street) || []) for (let s = (e.ends[0].xw ? e.ends[0].xw[1] : e.ends[0].cut || 0) + 5; s < e.len - (e.ends[1].xw ? e.ends[1].xw[1] : e.ends[1].cut || 0) - 5; s += 2) {
			const p = e.path.at(s), d = e.path.dir(s), v = sub(p, S.c), t = dot(v, S.d);
			if (Math.abs(t) > 74 || Math.abs(dot(d, S.d)) < 0.99 || dist(p, S.c) > 170) continue;
			for (const side of [1, -1]) for (const q of [1, -1]) for (const off of [2.5, 3.5, 4.5, 6]) {
				const out = mul(right(d), side), back = Math.max(width(e, s, side), width(e, clamp(s + 7, 0, e.len), side), width(e, clamp(s - 7, 0, e.len), side)) + 0.15 + e.sec.verge + e.sec.walk;
				const m = add(p, mul(out, back + off)), E = dot(sub(m, S.c), S.r), yard = roadY(p) + KERB + 0.05;
				// The pad is where the street is met: the steps go on from it, away from the direction q.
				if (e.sec.walk <= 0 || e.oneWalk && side < 0 || Math.abs(E) < wall + 3) continue;
				
				const run = Math.abs(S.open ? S.y + BRIDGE - yard : yard - floor) / SLOPE, top = t, foot = top - q * run, mouth = foot - q * 2.1;
				if (Math.abs(mouth) > 56 || !S.open && S.kind === 'side' && Math.abs(mouth) > 4 && Math.abs(mouth) < 18.5) continue;
				if (S.open && Math.abs(mouth) > 34) continue;
				const len = S.open ? run : 5.4, mid = P(top - q * (len / 2), E), hw = len / 2 + 1.7;
				// Level enough that the pad meets the sidewalk and the steps come out where they should.
				const fall = Math.max(...[-1, 0, 1].map((k) => Math.abs(roadY(P(top + k * 1.4, E - Math.sign(E) * 2.4)) - roadY(p))));
				if (fall > 0.16) continue;
				const ends = [-hw, hw].map((k) => P(top - q * (len / 2) + k, E));
				if (ends.some((v) => net.edges.some((x) => x !== e && x.cls !== 'ramp' && Math.abs(v[0] - x.path.at(x.len / 2)[0]) < x.len / 2 + 40 && Math.abs(v[1] - x.path.at(x.len / 2)[1]) < x.len / 2 + 40 && near(x, v) < width(x, x.len / 2, 1) + x.sec.verge + x.sec.walk + 3))) continue;
				spots.push({ cost: Math.abs(mouth) + off * 2 + Math.abs(E) * 0.3 + (e.cls === 'local' ? 6 : 0), e, s, side, q, E, off, top, foot, mouth, run, yard, mid, hw, street: e.name, wall });
			}
		}
		spots.sort((a, b) => a.cost - b.cost);
		for (const w of spots) {
			if (S.ways.length >= (S.open || S.tight ? 1 : 2)) break;
			if (S.ways.some((x) => Math.sign(x.E) === Math.sign(w.E) || Math.abs(x.mouth - w.mouth) < 6 && Math.sign(x.E) === Math.sign(w.E))) continue;
			const f = S.r;
			if (!S.open && !S.tight && !lot(w.mid, f, w.hw, 1.95)) continue;
			lot(w.mid, f, w.hw + 0.5, 2.2, true);
			// Bring the ground there up or down to the pad.
			for (let j = Math.floor((w.mid[1] - 16 + HALF) / G); j <= (w.mid[1] + 16 + HALF) / G; j++) for (let i = Math.floor((w.mid[0] - 16 + HALF) / G); i <= (w.mid[0] + 16 + HALF) / G; i++) {
				const v = sub([i * G - HALF, j * G - HALF], w.mid), out = Math.max(Math.abs(dot(v, S.d)) - w.hw, Math.abs(dot(v, S.r)) - 2.2), k = j * NG + i;
				if (out < 9) HT[k] = lerp(HT[k], w.yard - 0.14, 1 - smooth(3, 9, out));
			}
			if (!S.open) { const a = w.top - w.q * 5.4, b = w.top; holes.push([P(a, w.E - 1.36), P(b, w.E - 1.36), P(b, w.E + 1.36), P(a, w.E + 1.36)]); }
			w.station = S;
			S.ways.push(w); ways.push(w);
		}
		log(`  ${S.name}: rail ${S.y.toFixed(1)}, s ${S.s.toFixed(0)}, ${spots.length} places, ${S.ways.map((w) => `${w.street} ${w.E.toFixed(1)}/${w.mouth.toFixed(0)}/${(w.yard - S.y).toFixed(1)}`).join(' + ')}`);
		if (!S.ways.length) throw new Error(`metro: no way in for ${S.name} (${line.name}), ${spots.length} looked at`);
	}
	for (const l of lines) {
		let deep = 0, high = 1e9;
		for (let s = l.from; s < l.to; s += 5) if (l.kindAt(s) === 'box') { deep = Math.max(deep, l.land(s) - l.y(s)); high = Math.min(high, l.land(s) - l.y(s)); }
		log(`${l.name}: ${((l.stations[l.stations.length - 1].s - l.stations[0].s) / 1000).toFixed(2)} km between the ends, ${l.stations.length} stations, ${l.stations.map((S) => `${S.name} ${(S.ways.length ? low(S.c) - S.y : 0).toFixed(0)}`).join(', ')}; ${high.toFixed(1)} to ${deep.toFixed(1)} m under the ground`);
	}
	const cut = [];
	return {
		holes, finish: (out, size) => finish({ ...ctx, lines, holes, ways }, out, size), opener: (size) => opener([...holes, ...cut], HALF, size),
		/** The elevators, once everything else stands: gives what of them stands on the street, and the ground they take. */
		lifts: (street) => { const out = placeLifts({ ...ctx, lines }, street); for (const q of out) cut.push(...q.holes); return out; },
	};
}

/** From a point to the middle of a street. */
function near(e, p) {
	let m = 1e9;
	const q = e.path.pts;
	for (let i = 0; i < q.length - 1; i++) {
		const d = sub(q[i + 1], q[i]), t = clamp(dot(sub(p, q[i]), d) / (dot(d, d) || 1), 0, 1);
		m = Math.min(m, dist(p, add(q[i], mul(d, t))));
	}
	return m;
}

// ================================================================ the tracks as the trains know them
/** Points of a track every four metres, with the distance along it, and from the line's `s` to its own. */
function track(id, line, pts, more = {}) {
	const s = [0];
	for (let i = 1; i < pts.length; i++) s.push(s[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1], pts[i][2] - pts[i - 1][2]));
	return { id, line, pts, s, len: s[s.length - 1], limits: [], ...more };
}

function layTracks(line) {
	const { way, stations: st } = line, out = [], first = st[0], last = st[st.length - 1];
	const main = [0, 1].map((k) => {
		const to = k === 1 && last.yard ? last.s + 75 : line.to, n = Math.round((to - line.from) / 4), pts = [], at = [];
		for (let i = 0; i <= n; i++) {
			const s = line.from + (to - line.from) * i / n, q = way.at(s), p = add(q.p, mul(right(q.d), (k ? -1 : 1) * line.h(s)));
			pts.push([p[0], line.y(s), p[1]]); at.push(s);
		}
		const t = track(`${line.id}${k}`, line.id, pts, { kind: 'main', k });
		t.of = (s) => { const a = clamp((s - line.from) / (to - line.from) * n, 0, n - 1e-6), i = Math.floor(a); return lerp(t.s[i], t.s[i + 1], a - i); };
		// Speeds: the line's, and what each bend allows.
		let run = null;
		for (let i = 0; i <= n; i++) {
			const R = way.at(at[i]).R, v = !R || R > 1500 ? 50 : Math.min(50, Math.floor(Math.sqrt(0.95 * R) / 0.44704 / 5) * 5);
			if (run && run[2] === v) run[1] = t.s[i]; else { if (run) t.limits.push(run); run = [t.s[i], t.s[i], v]; }
		}
		t.limits.push(run);
		t.limits = t.limits.filter((l) => l[2] < 50);
		for (const S of [first, last]) { const a = S.end === 'start' ? 0 : t.of(S.s - 60), b = S.end === 'start' ? t.of(S.s + 60) : t.len; t.limits.push([a, b, 25]); }
		out.push(t);
		return t;
	});
	line.zones = [];
	for (const S of [first, last]) {
		const c0 = S.end === 'start' ? S.s + 165 : S.s - 165 - ZONE, c1 = c0 + ZONE, z = S.end === 'start' ? 'N' : 'S';
		line.zones.push({ id: `${line.id}${z}`, c0, c1, S });
		for (const [name, k0] of [['p', 0], ['q', 1]]) {
			const pts = [];
			for (let i = 0; i <= 20; i++) { const s = lerp(c0, c1, i / 20), q = way.at(s), a = (k0 ? -1 : 1) * line.h(s) * Math.cos(Math.PI * i / 20), p = add(q.p, mul(right(q.d), a)); pts.push([p[0], line.y(s), p[1]]); }
			const t = track(`${line.id}${z}${name}`, line.id, pts, { kind: 'link', zone: `${line.id}${z}`, a: [main[k0].id, main[k0].of(c0)], b: [main[1 - k0].id, main[1 - k0].of(c1)] });
			t.limits.push([0, t.len, 20]);
			out.push(t);
		}
	}
	if (last.yard) {
		const P = (t, o) => { const p = add(add(last.c, mul(last.d, t)), mul(last.r, o)); return [p[0], last.y, p[1]]; };
		for (let k = 0; k < 6; k++) {
			const o1 = -6 - 6 * k, D = 6 * k, L = Math.sqrt(545 * D), z = 77 + (5 - k) * 18, pts = [];
			for (let t = 75; t <= 338; t += 263 / 66) pts.push(P(t, k === 0 ? -6 : lerp(-6, o1, (1 - Math.cos(Math.PI * clamp((t - z) / L, 0, 1))) / 2)));
			const t = track(`yard${k + 1}`, line.id, pts, { kind: 'yard', a: [main[1].id, main[1].len] });
			t.limits.push([0, t.len, 10]);
			out.push(t);
		}
	}
	// ------------------------------------------------ blocks, and a signal where a train goes into each
	line.blocks = []; line.signals = [];
	for (const t of main) {
		const cuts = [[0, 'tail']];
		st.forEach((S, i) => {
			const a = t.of(S.s - HALF_STATION - 5), b = t.of(S.s + HALF_STATION + 5);
			if (S.end !== 'start') cuts.push([a, `p:${S.id}`]); else cuts.push([a, `p:${S.id}`]);
			if (i === st.length - 1) { cuts.push([b, t.k && S.yard ? 'yard' : 'tail']); return; }
			let from = b, to = t.of(st[i + 1].s - HALF_STATION - 5);
			const zN = S.end === 'start' && line.zones[0], zS = st[i + 1].end === 'finish' && line.zones[1];
			if (zN) { cuts.push([from, `x:${zN.id}`]); from = t.of(zN.c1 + 12); }
			const end = zS ? t.of(zS.c0 - 12) : to, n = Math.max(1, Math.round((end - from) / 290));
			for (let k = 0; k < n; k++) cuts.push([lerp(from, end, k / n), 'line']);
			if (zS) cuts.push([end, `x:${zS.id}`]);
		});
		cuts.forEach(([a, what], i) => line.blocks.push({ t: t.id, a: r2(a), b: r2(i + 1 < cuts.length ? cuts[i + 1][0] : t.len), what }));
		// A signal for each block, on the way trains usually go, and one the other way where they turn back.
		const own = line.blocks.filter((b) => b.t === t.id), sign = t.k ? -1 : 1;
		own.forEach((b, i) => {
			const zone = b.what.startsWith('x:'), before = own[i - sign];
			if (b.what === 'tail' || b.what === 'yard' || before && before.what.startsWith('x:') && b.what.startsWith('p:')) return;
			if (before && before.what !== 'tail' && before.what !== 'yard') line.signals.push({ t: t.id, s: r2(sign > 0 ? b.a : b.b), way: sign, home: zone || undefined });
			if (zone) { const plat = own[i + sign], far = plat && plat.what.startsWith('p:') && st.find((S) => `p:${S.id}` === plat.what).end; if (far) line.signals.push({ t: t.id, s: r2(sign > 0 ? b.b : b.a), way: -sign, home: true }); }
		});
		if (t.k && last.yard) line.signals.push({ t: t.id, s: r2(own[own.length - 1].a), way: -1, home: true, yard: true });
	}
	return out;
}

// ================================================================ elevators
// One size of car for all of them: 54 by 80 inches inside, with a door of 36. `W` is half the width of a shaft and `D` its depth.
const LIFT = { W: 0.92, D: 2.42, DOOR: 0.46, HIGH: 2.1, HEAD: 2.95, PAD: 1.9 };
/** Where the elevators of a station go, for the stations the map names in `lifts`: 1 or -1 is the way in that gets the one to the
 * street, to the right or the left of the line. From the platform to the hall it stands in the middle, or on side platforms by the
 * wall, and from the hall to the street at the end of the passage that has no stairs. A pad leads from its door to the sidewalk: level
 * before the door, then nowhere steeper than 1 in 20 along or 1 in 48 across until it meets the sidewalk, flush. Whatever does not fit stops the build. */
function placeLifts({ M, lines, net, landY, log }, { stAt, profile, taken }) {
	const out = [];
	for (const line of lines) for (const S of line.stations) {
		S.lifts = [];
		const want = M.lifts?.[S.id];
		if (!want) continue;
		const no = (why) => { throw new Error(`metro: no elevator at ${S.name}: ${why}`); }, P = (t, o) => add(add(S.c, mul(S.d, t)), mul(S.r, o));
		if (S.open || S.below || lines.some((l) => l.stations.some((x) => x.below === S.id))) no('its layout has no room');
		// ---- from the platforms to the hall
		if (S.kind === 'island') S.lifts.push({ t: 1.25, o: 0, f: 1, y0: PLATFORM, y1: MEZZ });
		else {
			const [tm, tt] = ticketWall(S, [[8, 0, 5.3, 7.1], [8, 0, -7.1, -5.3], [-8, 0, 5.3, 7.1], [-8, 0, -7.1, -5.3]].map(([a, , b, c]) => [a, a + Math.sign(a) * 4.75, b, c]), Math.max(17, ...S.ways.map((q) => Math.abs(q.mouth) + 2.6)), 7.2);
			for (const m of [1, -1]) {
				const shut = S.ways.filter((q) => Math.sign(q.E) === m).map((q) => [q.mouth - 2.2, q.mouth + 2.2]);      // the ends of the fare gates
				if (tm === m) shut.push([tt - 1.6, tt + 1.6]);
				const spots = [];
				for (let t = -6.5; t <= 6.5; t += 0.1) for (const f of [1, -1]) {
					const a = Math.min(t, t - f * LIFT.D), b = Math.max(t, t - f * LIFT.D), c = Math.min(t, t + f * 1.55), d = Math.max(t, t + f * 1.55);
					// Room to come off the stairs behind it, and nothing at all where one waits before its door.
					if (a < -6.5 || b > 6.5 || c < -8 || d > 8 || shut.some(([x, y]) => Math.max(b, d) > x && Math.min(a, c) < y)) continue;
					spots.push({ t: r2(t), o: m * 6.3, f, y0: PLATFORM, y1: MEZZ, cost: Math.abs(t - f * LIFT.D / 2) });
				}
				if (!spots.length) no('no room beside the platform');
				S.lifts.push(spots.sort((a, b) => a.cost - b.cost)[0]);
			}
		}
		// ---- from the hall to the street
		const w = S.ways.find((q) => Math.sign(q.E) === want) || no('no way in on that side'), e = w.e, f = w.q, t0 = w.mouth - f * 2.1;
		const along = Math.sign(dot(e.path.dir(w.s), S.d)), at = (t) => { let s = w.s + (t - w.top) * along; for (let k = 0; k < 4; k++) s += (t - dot(sub(e.path.at(s), S.c), S.d)) * along; return s; };
		const ts = [0, 1, 2, 3, 4].map((k) => t0 + f * LIFT.PAD * k / 4), ss = ts.map(at);
		const lo = Math.min(...ss), hi = Math.max(...ss);
		if (lo < (e.ends[0].xw ? e.ends[0].xw[1] : e.ends[0].cut || 0) || hi > e.len - (e.ends[1].xw ? e.ends[1].xw[1] : e.ends[1].cut || 0) ) no(`too near the corner: ${lo.toFixed(1)} to ${hi.toFixed(1)} of ${e.len.toFixed(1)} m, crosswalks to ${(e.ends[0].xw?.[1] ?? e.ends[0].cut ?? 0).toFixed(1)} and ${(e.ends[1].xw?.[1] ?? e.ends[1].cut ?? 0).toFixed(1)}`);
		if ((e.drives || []).some((d) => d.side === w.side && d.s > lo - d.hw - 1.5 && d.s < hi + d.hw + 1.5)) no('a driveway there');
		const edge = ss.map((s) => { const q = profile(e, stAt(e, s), w.side, !e.rural && e.cls !== 'ramp' && e.cls !== 'alley'); return { p: q.x, f: q.f, o: dot(sub([q.x[0], q.x[2]], S.c), S.r) }; });
		const k = Math.sign(edge[2].o - w.E), near_ = w.E + k * 0.95, far = w.E - k * 0.95, gap = Math.min(...edge.map((q) => (q.o - near_) * k)), high = edge.map((q) => q.p[1]);
		if (gap < 0.3) no(`the sidewalk is ${gap.toFixed(2)} m from the door`);
		// The ground as it is: the slope behind the sidewalk, or the land itself where that is higher.
		const land = (t, o) => { const i = clamp(Math.round((t - t0) * f / LIFT.PAD * 4), 0, 4), q = edge[i], p = P(t, o), u = dist(p, [q.p[0], q.p[2]]) / Math.max(0.1, dist([q.f[0], q.f[2]], [q.p[0], q.p[2]])); return Math.max(landY(p[0], p[1]), u < 1 ? lerp(q.p[1], q.f[1], u) : -1e9); };
		const round_ = [];
		for (const o of [far, w.E, near_]) for (const t of [t0 - f * LIFT.D, t0, t0 + f * LIFT.PAD / 2, t0 + f * LIFT.PAD]) round_.push(land(t, o));
		// The height of the landing, and of the line where the walk begins to turn into the slope of the street: up to there it is no
		// steeper across than 1 in 48, and from there on it comes to lie flush with the sidewalk.
		const climb = high[4] - high[0], bank = clamp(climb, -LIFT.PAD / 50, LIFT.PAD / 50), blend = Math.abs(climb) > LIFT.PAD / 48 ? 0.6 : 0, mean = (high[0] + high[4]) / 2;
		if (blend && gap < 1.2) no(`only ${gap.toFixed(1)} m to take up a sidewalk that climbs 1 in ${(LIFT.PAD / Math.abs(climb)).toFixed(0)}`);
		const line_ = (h) => high.map((v, i) => (blend ? mean + (h - mean) * blend / gap + bank * (i / 4 - 0.5) : v));
		const steep = (h) => Math.max(...line_(h).map((v, i) => Math.max(Math.abs(h - v) / (gap - blend), blend ? Math.abs(v - high[i]) / blend : 0)));
		const wish = Math.max(...round_) + 0.04, y = Array.from({ length: 200 }, (_, i) => wish + (i % 2 ? 1 : -1) * Math.ceil(i / 2) * 0.005).find((h) => steep(h) <= 1 / 20);
		if (y === undefined) no('no height for the pad that is flat enough');
		const turn = line_(y).map((v, i) => [edge[i].o - k * blend, v - S.y]);
		// Nothing that stands there may go for it, but trees and bushes.
		const box = (a, b, c, d) => [[a, c], [b, c], [b, d], [a, d]].map(([t, o]) => P(t, o));
		const house = box(t0 - f * (LIFT.D + 0.2), t0, w.E - 1.12, w.E + 1.12), path_ = box(t0, t0 + f * LIFT.PAD, far, edge[2].o);
		const bad = taken(house, path_);
		if (bad) no(`${bad} in the way`);
		const L = { t: t0, o: w.E, f, y0: MEZZ, y1: y - S.y, way: w, pad: { ts, edge: edge.map((q) => [q.o, q.p[1] - S.y]), turn, near: near_, far, k, land: (t, o) => land(t, o) - S.y } };
		S.lifts.push(L);
		const inn = 0.02;
		out.push({
			S, L, y, p: P(t0 - f * LIFT.D / 2, w.E), f: mul(S.d, f), house, path: path_,
			holes: [box(t0 - f * LIFT.D, t0 + f * 0.01, w.E - LIFT.W, w.E + LIFT.W), [P(t0, far), P(t0 + f * LIFT.PAD, far), ...[4, 3, 2, 1, 0].map((i) => P(ts[i], edge[i].o - k * inn))]],
		});
		log(`  elevator at ${S.name}: ${w.street}, ${gap.toFixed(1)} m from the sidewalk, 1 in ${(LIFT.PAD / Math.max(1e-4, Math.abs(blend ? bank : climb))).toFixed(0)} across${blend ? `, the last ${blend} m turning into the 1 in ${(LIFT.PAD / Math.abs(climb)).toFixed(0)} of the street` : ''}, 1 in ${(1 / Math.max(1e-4, steep(y))).toFixed(0)} along, ground ${(Math.min(...round_) - y).toFixed(2)} to ${(Math.max(...round_) - y).toFixed(2)}; platforms ${S.lifts.slice(0, -1).map((q) => `${q.t}/${q.o}`).join(' ')}`);
	}
	return out;
}
/** The stretch of wall in the hall that has the ticket machines: [side, along]. */
function ticketWall(S, shafts, half, w) {
	return [1, -1].flatMap((m) => [0, 4, -4, 5.5, -5.5, 7, -7, 8.5, -8.5, 10, -10].map((t) => [m, t])).find(([m, t]) => Math.abs(t) < half - 1.7 && S.ways.every((q) => Math.sign(q.E) !== m || Math.abs(q.mouth - t) > 4) && shafts.every(([a, b, o0, o1]) => Math.max(a, b) < t - 1.7 || Math.min(a, b) > t + 1.7 || (m > 0 ? o1 < w - 2 : o0 > 2 - w)));
}

// ================================================================ drawing
/** Surfaces and walls to walk on, sorted into squares: `u` is seen from the street, `d` only from below. */
class Ink {
	constructor(half, size) { this.half = half; this.size = size; this.sets = { u: new Map(), d: new Map() }; }
	at(set, p) {
		const k = `${Math.floor((p[0] + this.half) / this.size)}_${Math.floor((p[2] + this.half) / this.size)}`, m = this.sets[set];
		if (!m.has(k)) m.set(k, { kit: new Kit(), faces: [], labels: [], lamps: [] });
		return m.get(k);
	}
	/** A flat face of four corners seen from the side `n` points to. */
	quad(set, a, b, c, d, look, n, hard = false) {
		const mid = [0, 1, 2].map((k) => (a[k] + b[k] + c[k] + d[k]) / 4), sq = this.at(set, mid), S = sq.kit.get('metro');
		const f = faceNormal(a, b, c, d), [r, g, bl, pat = 0, light = 0] = look, lights = Array.isArray(light) ? light : [light, light, light, light];
		const same = f[0] * n[0] + f[1] * n[1] + f[2] * n[2] > 0, order = same ? [0, 1, 2, 3] : [3, 2, 1, 0], p = [a, b, c, d];
		const ids = order.map((i) => S.vert(p[i], same ? f : f.map((v) => -v), [r, g], [bl, pat + clamp(lights[i], 0, 1) * 0.98]));
		S.tri(ids[0], ids[1], ids[2]); S.tri(ids[0], ids[2], ids[3]);
		if (hard) sq.faces.push(...a, ...b, ...c, ...a, ...c, ...d);
	}
	hard(set, a, b, c, d) { this.at(set, a).faces.push(...a, ...b, ...c, ...a, ...c, ...d); }
}
/** What is left of a rectangle with rectangles taken out of it. */
function pieces(rect, holes) {
	let out = [rect];
	for (const [a0, a1, b0, b1] of holes) out = out.flatMap(([x0, x1, y0, y1]) => {
		if (a0 >= x1 || a1 <= x0 || b0 >= y1 || b1 <= y0) return [[x0, x1, y0, y1]];
		const l = Math.max(x0, a0), h = Math.min(x1, a1);
		return [[x0, l, y0, y1], [h, x1, y0, y1], [l, h, y0, Math.max(y0, b0)], [l, h, Math.min(y1, b1), y1]].filter((q) => q[1] - q[0] > 0.01 && q[3] - q[2] > 0.01);
	});
	return out;
}
/** Boxes and slopes in the space of a station: t along, o to the right, y up. */
class Frame {
	constructor(ink, c, d, y) { this.ink = ink; this.c = c; this.d = d; this.r = right(d); this.y = y; }
	P(t, o, y) { return [this.c[0] + this.d[0] * t + this.r[0] * o, this.y + y, this.c[1] + this.d[1] * t + this.r[1] * o]; }
	N(t, o, y) { return [this.d[0] * t + this.r[0] * o, y, this.d[1] * t + this.r[1] * o]; }
	box(set, t0, t1, o0, o1, y0, y1, look, { skip = '', hard = true } = {}) {
		// Long ones are cut, so that each part lands in its own square.
		if (t1 - t0 > 24) { const n = Math.ceil((t1 - t0) / 24); for (let k = 0; k < n; k++) this.box(set, lerp(t0, t1, k / n), lerp(t0, t1, (k + 1) / n), o0, o1, y0, y1, look, { skip: skip + (k ? '-' : '') + (k < n - 1 ? '+' : ''), hard }); return; }
		const P = (t, o, y) => this.P(t, o, y), q = (k, a, b, c, d, n) => { if (!skip.includes(k)) this.ink.quad(set, a, b, c, d, look, this.N(...n), hard); };
		q('t', P(t0, o0, y1), P(t1, o0, y1), P(t1, o1, y1), P(t0, o1, y1), [0, 0, 1]);
		q('u', P(t0, o0, y0), P(t1, o0, y0), P(t1, o1, y0), P(t0, o1, y0), [0, 0, -1]);
		q('l', P(t0, o0, y0), P(t1, o0, y0), P(t1, o0, y1), P(t0, o0, y1), [0, -1, 0]);
		q('r', P(t0, o1, y0), P(t1, o1, y0), P(t1, o1, y1), P(t0, o1, y1), [0, 1, 0]);
		q('-', P(t0, o0, y0), P(t0, o1, y0), P(t0, o1, y1), P(t0, o0, y1), [-1, 0, 0]);
		q('+', P(t1, o0, y0), P(t1, o1, y0), P(t1, o1, y1), P(t1, o0, y1), [1, 0, 0]);
	}
	/** What stops somebody walking, with nothing to see. */
	hardBox(set, t0, t1, o0, o1, y0, y1) {
		const P = (t, o, y) => this.P(t, o, y), h = (...q) => this.ink.hard(set, ...q);
		h(P(t0, o0, y1), P(t1, o0, y1), P(t1, o1, y1), P(t0, o1, y1));
		for (const o of [o0, o1]) h(P(t0, o, y0), P(t1, o, y0), P(t1, o, y1), P(t0, o, y1));
		for (const t of [t0, t1]) h(P(t, o0, y0), P(t, o1, y0), P(t, o1, y1), P(t, o0, y1));
	}
	/** A level face with openings: seen from above, or from below with `under`. */
	plate(set, rect, holes, y, look, under = false, hard = true) {
		for (const [t0, t1, o0, o1] of pieces(rect, holes)) {
			const n = Math.max(1, Math.ceil((t1 - t0) / 24));
			for (let k = 0; k < n; k++) { const a = lerp(t0, t1, k / n), b = lerp(t0, t1, (k + 1) / n); this.ink.quad(set, this.P(a, o0, y), this.P(b, o0, y), this.P(b, o1, y), this.P(a, o1, y), look, [0, under ? -1 : 1, 0], hard); }
		}
	}
	/** An upright face along t at o (or across, along o at t with `cross`), with openings, seen from the side of `n`. */
	wall(set, a0, a1, y0, y1, at, n, look, holes = [], cross = false) {
		for (const [u0, u1, v0, v1] of pieces([a0, a1, y0, y1], holes)) {
			const m = Math.max(1, Math.ceil((u1 - u0) / 24));
			for (let k = 0; k < m; k++) {
				const a = lerp(u0, u1, k / m), b = lerp(u0, u1, (k + 1) / m), P = (u, v) => cross ? this.P(at, u, v) : this.P(u, at, v);
				this.ink.quad(set, P(a, v0), P(b, v0), P(b, v1), P(a, v1), look, cross ? this.N(n, 0, 0) : this.N(0, n, 0), true);
			}
		}
	}
	/** Steps from (t0, y0) to (t1, y1), between o0 and o1. They are walked as a slope. */
	stairs(set, t0, y0, t1, y1, o0, o1, look, dark, rails = true) {
		const n = Math.max(2, Math.ceil(Math.abs(y1 - y0) / 0.17)), P = (t, o, y) => this.P(t, o, y), s = Math.sign(t1 - t0), up = y1 > y0;
		for (let k = 0; k < n; k++) {
			const a = lerp(t0, t1, k / n), b = lerp(t0, t1, (k + 1) / n), y = lerp(y0, y1, (k + (up ? 1 : 0)) / n), below = lerp(y0, y1, (k + (up ? 0 : 1)) / n);
			this.ink.quad(set, P(a, o0, y), P(b, o0, y), P(b, o1, y), P(a, o1, y), look, [0, 1, 0]);
			const f = up ? a : b;
			this.ink.quad(set, P(f, o0, below), P(f, o1, below), P(f, o1, y), P(f, o0, y), dark, this.N(up ? -s : s, 0, 0));
		}
		this.ink.quad(set, P(t0, o0, y0 - 0.3), P(t1, o0, y1 - 0.3), P(t1, o1, y1 - 0.3), P(t0, o1, y0 - 0.3), dark, [0, -1, 0]);
		this.ink.hard(set, P(t0, o0, y0), P(t1, o0, y1), P(t1, o1, y1), P(t0, o1, y0));
		for (const [o, m] of [[o0, -1], [o1, 1]]) {
			this.ink.quad(set, P(t0, o, y0 - 0.3), P(t1, o, y1 - 0.3), P(t1, o, y1 + 0.17), P(t0, o, y0 + 0.17), dark, this.N(0, m, 0));
			if (!rails) continue;
			this.beam(set, [t0, o - m * 0.09, y0 + 0.95], [t1, o - m * 0.09, y1 + 0.95], 0.045, STEEL(look[4]));
			for (let k = 0; k <= 4; k++) { const t = lerp(t0, t1, k / 4), y = lerp(y0, y1, k / 4); this.box(set, Math.min(t, t + 0.04), Math.max(t, t + 0.04), o - m * 0.09 - 0.02, o - m * 0.09 + 0.02, y, y + 0.95, STEEL(look[4]), { hard: false, skip: 'tu' }); }
			this.ink.hard(set, P(t0, o, y0), P(t1, o, y1), P(t1, o, y1 + 1), P(t0, o, y0 + 1));
		}
	}
	/** A square bar between two places. */
	beam(set, a, b, w, look) {
		const h = w / 2, P = (q, o, y) => this.P(q[0], q[1] + o, q[2] + y);
		for (const [o0, y0, o1, y1, n] of [[-h, h, h, h, [0, 1, 0]], [-h, -h, h, -h, [0, -1, 0]], [-h, -h, -h, h, this.N(0, -1, 0)], [h, -h, h, h, this.N(0, 1, 0)]]) this.ink.quad(set, P(a, o0, y0), P(b, o0, y0), P(b, o1, y1), P(a, o1, y1), look, n);
	}
	label(set, k, t, at, n, more = {}) { const p = this.P(...at); this.ink.at(set, p).labels.push({ k, t, p: p.map(r3), f: [r3(n[0]), r3(n[2])], ...more }); }
}

// Looks: colour, pattern (0 matt, 1 tile, 2 concrete, 3 lit, 4 metal, 5 stones, 6 domes, 7 floor), light of its own.
const TILE = (l) => [0.74, 0.74, 0.70, 1, l], FLOOR = (l) => [0.36, 0.35, 0.33, 7, l], CONC = (l) => [0.40, 0.39, 0.37, 2, l], SOOT = (l) => [0.19, 0.185, 0.18, 2, l];
const STEEL = (l) => [0.55, 0.56, 0.57, 4, l], DARK = (l) => [0.09, 0.095, 0.10, 4, l], LAMP = [1.0, 0.95, 0.84, 3, 0.95], DOMES = (l) => [0.92, 0.66, 0.06, 6, l], RAIL = (l) => [0.62, 0.62, 0.63, 4, l];
const STONES = [0.33, 0.32, 0.30, 5, 0], TIE = [0.17, 0.13, 0.10, 0, 0];
const rgb = (h) => [1, 3, 5].map((i) => ((parseInt(h.slice(i, i + 2), 16) / 255) ** 2.2));
const S_ = 0.52, T_ = 0.05;

async function finish(ctx, OUT, size) {
	const { M, lines, HALF, log } = ctx, ink = new Ink(HALF, size);
	const tracks = [];
	for (const line of lines) { line.tracks = layTracks(line); tracks.push(...line.tracks); }
	for (const line of lines) { shell(ink, line); for (const S of line.stations) station(ink, S, M, lines); }
	for (const t of tracks) rails(ink, t, lines.find((l) => l.id === t.line));
	const depot = yard(ink, lines.flatMap((l) => l.stations).find((S) => S.yard), M);
	// ------------------------------------------------ write it
	const dir = path.join(OUT, 'metro'), index = { u: [], d: [] };
	fs.mkdirSync(dir, { recursive: true });
	let bytes = 0, tris = 0;
	for (const set of ['u', 'd']) for (const [k, q] of ink.sets[set]) {
		index[set].push(k);
		tris += (q.kit.s.metro?.i.length || 0) / 3;
		bytes += save(path.join(dir, `${set}_${k}.bin`), await pack({ surfaces: q.kit.s, faces: q.faces, extra: { labels: q.labels, lamps: q.lamps } }));
	}
	const data = {
		format: 1, name: M.name, agency: M.agency, headway: M.headway, index,
		half_station: HALF_STATION, edge: EDGE, platform: PLATFORM,
		lines: lines.map((l) => ({ id: l.id, name: l.name, letter: l.letter, color: l.color, stations: l.stations.map((S) => S.id), length: r2(l.stations[l.stations.length - 1].s - l.stations[0].s), zones: l.zones.map((z) => z.id) })),
		tracks: tracks.map((t) => ({ id: t.id, line: t.line, kind: t.kind, k: t.k, zone: t.zone, a: t.a && [t.a[0], r2(t.a[1])], b: t.b && [t.b[0], r2(t.b[1])], len: r2(t.len), limits: t.limits.map((q) => q.map(r2)), pts: t.pts.flatMap((p) => p.map((v) => Math.round(v * 1000) / 1000)), box: boxed(t, lines.find((l) => l.id === t.line)) })),
		blocks: lines.flatMap((l) => l.blocks), signals: lines.flatMap((l) => l.signals),
		stations: lines.flatMap((l) => l.stations.map((S) => ({
			id: S.id, name: S.name, line: l.id, kind: S.kind, open: !!S.open, end: S.end || '', below: S.below || '', street: S.street,
			c: [r2(S.c[0]), r2(S.y), r2(S.c[1])], d: S.d.map(r3),
			at: [0, 1].map((k) => { const t = l.tracks[k]; return [r2(t.of(S.s - HALF_STATION)), r2(t.of(S.s + HALF_STATION)), (S.kind === 'island' ? -1 : 1) * (k ? -1 : 1)]; }),
			ways: S.ways.map((w) => ({ street: w.street, p: S.F.P(w.top + w.q * 1.4, w.E, w.yard - S.y).map(r2), stair: S.F.P(w.top, w.E, w.yard - S.y).map(r2), foot: S.F.P(w.foot, w.E, (S.open ? BRIDGE : MEZZ)).map(r2), hall: S.F.P(w.mouth, Math.sign(w.E) * 4, (S.open ? BRIDGE : MEZZ)).map(r2) })),
			gates: (S.gates || []).map((q) => q[0]), across: [r3(S.F.N(0, 1, 0)[0]), r3(S.F.N(0, 1, 0)[2])],
			steps: S.steps.map((q) => q.map((v) => v.map(r2))),
			...(S.lifts?.length ? { lifts: S.lifts.map((q) => ({ p: S.F.P(q.t, q.o, 0).map(r3), f: S.F.N(q.f, 0, 0).filter((_, i) => i !== 1).map((v) => Math.round(v * 1e5) / 1e5), low: r3(S.y + q.y0), high: r3(S.y + q.y1), street: !!q.way, ...(q.way ? { walk: S.F.P(q.pad.ts[2], q.pad.edge[2][0] + q.pad.k * 0.7, q.pad.edge[2][1]).map(r3) } : {}) })) } : {}),
		}))),
		depot,
	};
	fs.writeFileSync(path.join(OUT, 'metro.json'), JSON.stringify(data));
	log(`metro: ${index.d.length} squares below, ${index.u.length} above, ${(tris / 1e6).toFixed(2)} M triangles, ${(bytes / 1e6).toFixed(1)} MB, ${data.blocks.length} blocks, ${data.signals.length} signals`);
}

/** Where a track is under a roof: [from, to] along it. */
function boxed(t, line) {
	if (t.kind === 'yard') return [];
	const out = [];
	let run = null;
	t.pts.forEach((p, i) => {
		const s = line.way.near([p[0], p[2]]), on = line.kindAt(s) === 'box';
		if (on && run) run[1] = r2(t.s[i]); else if (on) { run = [r2(t.s[i]), r2(t.s[i])]; out.push(run); } else run = null;
	});
	return out;
}

/** The tunnel itself: floor, walls and roof, the open cut where it comes up, and the bed beyond. */
function shell(ink, line) {
	const { way } = line, seen = (s) => { const q = way.at(s); return { q, r: right(q.d), h: line.h(s), y: line.y(s), g: line.land(s) }; };
	const at = (c, o, y) => { const p = add(c.q.p, mul(c.r, o)); return [p[0], y, p[1]]; };
	const inside = (s) => line.stations.find((S) => Math.abs(s - S.s) < HALF_STATION);
	const zone = (s) => line.zones.some((z) => s > z.c0 - 8 && s < z.c1 + 8);
	let was = line.kindAt(line.from + 1), n = Math.round((line.to - line.from) / STEP);
	for (let i = 0; i < n; i++) {
		const g0 = line.from + i * STEP, kind = line.kindAt(g0 + STEP / 2);
		// A piece that reaches into a station is cut in two there: each side has its own walls and roof, with no gap between.
		const cuts = [g0, ...line.stations.flatMap((S) => [S.s - HALF_STATION, S.s + HALF_STATION]).filter((s) => s > g0 + 0.01 && s < g0 + STEP - 0.01).sort((p, q) => p - q), g0 + STEP];
		for (let c = 0; c < cuts.length - 1; c++) {
		const s0 = cuts[c], s1 = cuts[c + 1], m = (s0 + s1) / 2, a = seen(s0), b = seen(s1), S = inside(m), n0 = [a.r[0], 0, a.r[1]], neg = n0.map((v) => -v);
		const pool = (s) => T_ + 0.2 * Math.max(0, Math.cos(Math.PI * (s - line.from) / 10)), la = pool(s0), lb = pool(s1), l4 = [la, lb, lb, la];
		const wa = a.h + 2.25, wb = b.h + 2.25;
		if (kind !== 'open') {
			const set = kind === 'box' ? 'd' : 'u', side = S && S.kind === 'side', L = side ? 7.22 : 0;
			ink.quad(set, at(a, -(L || wa), a.y - 0.5), at(b, -(L || wb), b.y - 0.5), at(b, L || wb, b.y - 0.5), at(a, L || wa, a.y - 0.5), [...SOOT(0).slice(0, 4), kind === 'box' ? l4 : 0], [0, 1, 0], true);
			for (const k of [1, -1]) if (!side) {
				const top0 = kind === 'box' ? a.y + ROOF : Math.max(a.g, line.land(s0)) + 1.1, top1 = kind === 'box' ? b.y + ROOF : b.g + 1.1;
				ink.quad(set, at(a, k * wa, a.y - 0.5), at(b, k * wb, b.y - 0.5), at(b, k * wb, top1), at(a, k * wa, top0), S ? TILE(S_) : [...SOOT(0).slice(0, 4), kind === 'box' ? l4 : 0], k > 0 ? neg : n0, true);
				if (kind === 'trench') {
					ink.quad(set, at(a, k * (wa + 0.25), a.y + 0.5), at(b, k * (wb + 0.25), b.y + 0.5), at(b, k * (wb + 0.25), top1), at(a, k * (wa + 0.25), top0), CONC(0), k > 0 ? n0 : neg, true);
					ink.quad(set, at(a, k * wa, top0), at(b, k * wb, top1), at(b, k * (wb + 0.25), top1), at(a, k * (wa + 0.25), top0), CONC(0), [0, 1, 0]);
				}
			}
			if (kind === 'box' && !S) {
				ink.quad(set, at(a, -wa, a.y + ROOF), at(b, -wb, b.y + ROOF), at(b, wb, b.y + ROOF), at(a, wa, a.y + ROOF), [...SOOT(0).slice(0, 4), l4.map((v) => v * 0.7)], [0, -1, 0], true);
				const F = new Frame(ink, a.q.p, a.q.d, a.y);
				if (i % 4 === 0 && !c) for (const k of [1, -1]) F.box('d', -0.5, 0.5, k * wa - 0.06 - k * 0.06, k * wa + 0.06 - k * 0.06, 3.0, 3.12, LAMP, { hard: false });
				if (!c && !zone(m) && a.h < 2.6 && b.h < 2.6) { F.box('d', -0.16, 0.16, -0.16, 0.16, -0.5, ROOF, [...CONC(0).slice(0, 4), la + 0.03], { skip: 'tu' }); }
				// Cables along the walls.
				for (const k of [1, -1]) for (const y of [2.1, 2.3, 2.5]) ink.quad('d', at(a, k * (wa - 0.07), a.y + y), at(b, k * (wb - 0.07), b.y + y), at(b, k * (wb - 0.07), b.y + y + 0.09), at(a, k * (wa - 0.07), a.y + y + 0.09), [...DARK(0).slice(0, 4), l4.map((v) => v * 0.8)], k > 0 ? neg : n0);
			}
		} else {
			const lo = -0.75, w0 = a.h + 2.3, w1 = b.h + 2.3;
			ink.quad('u', at(a, -w0, a.y - 0.22), at(b, -w1, b.y - 0.22), at(b, w1, b.y - 0.22), at(a, w0, a.y - 0.22), STONES, [0, 1, 0], true);
			for (const k of [1, -1]) ink.quad('u', at(a, k * w0, a.y - 0.22), at(b, k * w1, b.y - 0.22), at(b, k * (w1 + 1.4), b.y + lo), at(a, k * (w0 + 1.4), a.y + lo), STONES, [n0[0] * k * 0.4, 1, n0[2] * k * 0.4], true);
			// A fence, out of the way of the platforms.
			const F = new Frame(ink, a.q.p, a.q.d, a.y);
			const past = line.stations[line.stations.length - 1].yard && m > line.stations[line.stations.length - 1].s + 60;
			for (const k of [1, -1]) if (!(past && k < 0)) {
				const o = k * (w0 + 1.7), o1 = k * (w1 + 1.7), len = dist([at(a, o, 0)[0], at(a, o, 0)[2]], [at(b, o1, 0)[0], at(b, o1, 0)[2]]);
				F.box('u', -0.03, 0.03, o - 0.03, o + 0.03, -0.9, 1.5, STEEL(0), { hard: false, skip: 'u' });
				for (const y of [-0.1, 0.5, 1.1, 1.45]) F.beam('u', [0, o, y], [len, o1, y + b.y - a.y], 0.03, STEEL(0));
				ink.hard('u', at(a, o, a.y - 0.6), at(b, o1, b.y - 0.6), at(b, o1, b.y + 1.5), at(a, o, a.y + 1.5));
			}
		}
		}
		if (kind !== was) {
			// The mouth of the tunnel.
			if (was === 'box' || kind === 'box') { const c = seen(g0), wa = c.h + 2.25, top = c.g + 1.1; for (const m2 of [1, -1]) ink.quad('u', at(c, -wa - 0.3, c.y + ROOF), at(c, wa + 0.3, c.y + ROOF), at(c, wa + 0.3, top), at(c, -wa - 0.3, top), CONC(0), [c.q.d[0] * m2, 0, c.q.d[1] * m2], true); }
			was = kind;
		}
	}
	// The ends of the line.
	for (const [s, m] of [[line.from, 1], [line.from + n * STEP, -1]]) if (line.kindAt(s) === 'box') { const c = seen(s), w = c.h + 2.25; ink.quad('d', at(c, -w, c.y - 0.5), at(c, w, c.y - 0.5), at(c, w, c.y + ROOF), at(c, -w, c.y + ROOF), SOOT(T_), [c.q.d[0] * m, 0, c.q.d[1] * m], true); }
}

/** Rails, what they lie on, and the third rail, along one track. */
function rails(ink, t, line) {
	const n = t.pts.length;
	const f = t.pts.map((p, i) => { const a = t.pts[Math.max(0, i - 1)], b = t.pts[Math.min(n - 1, i + 1)]; return right(norm([b[0] - a[0], b[2] - a[2]])); });
	const at = (i, o, y) => [t.pts[i][0] + f[i][0] * o, t.pts[i][1] + y, t.pts[i][2] + f[i][1] * o];
	for (let i = 0; i < n - 1; i++) {
		const mid = [(t.pts[i][0] + t.pts[i + 1][0]) / 2, (t.pts[i][2] + t.pts[i + 1][2]) / 2], s = t.kind === 'yard' ? 1e9 : line.way.near(mid), kind = t.kind === 'yard' ? 'open' : line.kindAt(s), set = kind === 'box' ? 'd' : 'u', l = kind === 'box' ? T_ + 0.03 : 0;
		const S = t.kind === 'yard' ? null : line.stations.find((q) => Math.abs(s - q.s) < HALF_STATION), lit = S && kind === 'box' ? 0.25 : l, k = [f[i][0], 0, f[i][1]], neg = k.map((v) => -v);
		for (const m of [-0.753, 0.753]) {
			ink.quad(set, at(i, m - 0.036, 0), at(i + 1, m - 0.036, 0), at(i + 1, m + 0.036, 0), at(i, m + 0.036, 0), RAIL(lit), [0, 1, 0]);
			for (const q of [1, -1]) ink.quad(set, at(i, m + q * 0.036, 0), at(i + 1, m + q * 0.036, 0), at(i + 1, m + q * 0.036, -0.17), at(i, m + q * 0.036, -0.17), [0.30, 0.22, 0.17, 0, lit], q > 0 ? k : neg);
		}
		if (kind !== 'open') {
			ink.quad(set, at(i, -1.25, -0.17), at(i + 1, -1.25, -0.17), at(i + 1, 1.25, -0.17), at(i, 1.25, -0.17), CONC(lit * 0.7), [0, 1, 0], true);
			for (const q of [1, -1]) ink.quad(set, at(i, q * 1.25, -0.17), at(i + 1, q * 1.25, -0.17), at(i + 1, q * 1.25, -0.5), at(i, q * 1.25, -0.5), CONC(lit * 0.5), q > 0 ? k : neg);
		} else {
			const d = [f[i][1], -f[i][0]], len = dist([t.pts[i][0], t.pts[i][2]], [t.pts[i + 1][0], t.pts[i + 1][2]]), F = new Frame(ink, [t.pts[i][0], t.pts[i][2]], d, t.pts[i][1]);
			for (let u = 0; u < len - 0.3; u += len / 5) F.box('u', u, u + 0.23, -1.3, 1.3, -0.24, -0.15, TIE, { hard: false, skip: 'u' });
		}
		// The third rail, on the side away from a platform.
		if (t.kind === 'link' || t.kind === 'yard' && i < 40) continue;
		const inner = t.k ? 1 : -1, sideOf = t.kind === 'yard' ? -1 : (line.h(s) > 3 ? -inner : inner);
		const o = sideOf * 1.38;
		ink.quad(set, at(i, o - 0.09, 0.2), at(i + 1, o - 0.09, 0.2), at(i + 1, o + 0.09, 0.2), at(i, o + 0.09, 0.2), [0.62, 0.47, 0.12, 0, lit], [0, 1, 0]);
		for (const q of [1, -1]) ink.quad(set, at(i, o + q * 0.09, 0.2), at(i + 1, o + q * 0.09, 0.2), at(i + 1, o + q * 0.09, 0.05), at(i, o + q * 0.09, 0.05), [0.62, 0.47, 0.12, 0, lit], q > 0 ? k : neg);
	}
}

function station(ink, S, M, lines) {
	const F = S.F = new Frame(ink, S.c, S.d, S.y), line = S.line, col = rgb(line.color), H = HALF_STATION, island = S.kind === 'island', set = S.open ? 'u' : 'd', l = S.open ? 0 : S_;
	const plats = island ? [[-(ISLAND - EDGE), ISLAND - EDGE]] : [[HALF_GAP + EDGE, 7.22], [-7.22, -(HALF_GAP + EDGE)]];
	const ends = [line.stations[0].name, line.stations[line.stations.length - 1].name];
	S.steps = [];
	const upper = S.id === 'crossing' || lines.some((q) => q.stations.some((x) => x.below === S.id)), deep = !!S.below, wells = [];
	const lifts = (S.lifts || []).filter((q) => !q.way).map((q) => [Math.min(q.t, q.t - q.f * LIFT.D), Math.max(q.t, q.t - q.f * LIFT.D), q.o - LIFT.W, q.o + LIFT.W]);
	// Down to the line below, where two cross: the stairs of both meet in the middle.
	if (upper) for (const m of [1, -1]) wells.push([Math.min(-m * 10.23, m * 0.83), Math.max(-m * 10.23, m * 0.83), m * 1.6 - 1.1, m * 1.6 + 1.1, m]);
	// ------------------------------------------------ platforms
	for (const [o0, o1] of plats) {
		const cuts = wells.map((w) => [Math.min(w[4] * -10.23, w[4] * -1.5), Math.max(w[4] * -10.23, w[4] * -1.5), w[2], w[3]]);
		F.plate(set, [-H, H, o0, o1], [...cuts, ...lifts], PLATFORM, FLOOR(l));
		const edges = island ? [o0, o1] : [o0 > 0 ? o0 : o1];
		for (const e of edges) {
			const inw = e === o0 ? 1 : -1;
			F.box(set, -H, H, Math.min(e, e + inw * 0.62), Math.max(e, e + inw * 0.62), PLATFORM, PLATFORM + 0.008, DOMES(l), { hard: false, skip: 'ulr-+' });
			F.wall(set, -H, H, -0.5, PLATFORM, e, -inw, CONC(l * 0.5));
			F.box(set, -H, H, Math.min(e, e - inw * 0.03), Math.max(e, e - inw * 0.03), PLATFORM - 0.12, PLATFORM + 0.004, [0.85, 0.85, 0.82, 0, l], { hard: false, skip: '-+' });
		}
		for (const m of [1, -1]) F.wall(set, o0, o1, -0.5, PLATFORM, m * H, m, CONC(l * 0.5), [], true);
		// Benches against the wall, or back to back down the middle, bins between them, and a map of the line.
		const wall = Math.sign(o0 + o1), mid = island ? 0 : wall * 6.82, clear = (t, w) => !S.open || !S.ways.some((q) => { const e = q.mouth < 0 ? 1 : -1; return t + w > Math.min(q.mouth - 2, q.mouth + e * 12) && t - w < Math.max(q.mouth + 2, q.mouth + e * 12); });
		for (const t of [-41, -35, -28.5, 28.5, 35, 41]) if (clear(t, 1)) bench(F, set, t, mid, wall, l);
		for (const t of [-31.6, 31.6]) if (clear(t, 0.4)) {
			F.box(set, t - 0.24, t + 0.24, mid - 0.24, mid + 0.24, PLATFORM, PLATFORM + 0.82, DARK(l));
			F.box(set, t - 0.27, t + 0.27, mid - 0.27, mid + 0.27, PLATFORM + 0.82, PLATFORM + 0.9, STEEL(l), { hard: false });
			F.box(set, t - 0.13, t + 0.13, mid - 0.13, mid + 0.13, PLATFORM + 0.9, PLATFORM + 0.904, [0.01, 0.01, 0.01, 0, 0], { hard: false, skip: 'ulr-+' });
		}
		for (const t of [-24.6, 24.6]) if (clear(t, 0.8)) lineMap(F, set, t, island ? 0 : wall * 7.17, wall, line, S, col, l);
	}
	const rise = S.open ? BRIDGE : MEZZ, topT = 8, run = (rise - PLATFORM) / SLOPE, stairs = [];
	if (!deep) {
		if (S.open) {
			const w = S.ways[0], q = Math.abs(w.mouth + run + 2) < H - 6 && w.mouth < 0 ? 1 : -1;
			stairs.push([w.mouth + q * 1.7, w.mouth + q * (1.7 + run), -1.1, 1.1]);
		} else for (const m of [1, -1]) for (const [a, b] of island ? [[-1.2, 1.2]] : [[5.3, 7.1], [-7.1, -5.3]]) { const back = upper ? 15 : topT; stairs.push([m * back, m * (back + run), a, b]); }
		for (const [a, b, o0, o1] of stairs) { F.stairs(set, b, PLATFORM, a, rise, o0, o1, [0.45, 0.44, 0.42, 7, l], CONC(l * 0.7)); S.steps.push([F.P(b + Math.sign(b - a) * 0.6, (o0 + o1) / 2, PLATFORM), F.P(a - Math.sign(b - a) * 0.6, (o0 + o1) / 2, rise)]); }
	}
	if (upper) for (const w of wells) {
		const m = w[4], low = PLATFORM - 6.6;
		F.stairs(set, m * 0.83, low, -m * 10.23, PLATFORM, w[2], w[3], [0.45, 0.44, 0.42, 7, l], CONC(l * 0.7), false);
		for (const [o, n] of [[w[2], 1], [w[3], -1]]) {
			const a = Math.min(-m * 10.23, -m * 1.5), b = Math.max(-m * 10.23, -m * 1.5);
			F.wall(set, a, b, -1.9, PLATFORM, o, n, TILE(l));
			F.box(set, a, b, o - (n > 0 ? 0.1 : 0), o + (n > 0 ? 0 : 0.1), PLATFORM, PLATFORM + 1.05, STEEL(l), {});
		}
		F.box(set, -m * 1.5 - 0.05, -m * 1.5 + 0.05, w[2], w[3], PLATFORM, PLATFORM + 1.05, STEEL(l));
		F.wall(set, w[2], w[3], -1.9, PLATFORM, -m * 1.5, -m, TILE(l), [], true);
		S.steps.push([F.P(-m * 10.9, (w[2] + w[3]) / 2, PLATFORM), F.P(m * 1.5, (w[2] + w[3]) / 2, low)]);
	}
	if (S.open) return openStation(ink, F, S, M, stairs, col, ends);
	// ------------------------------------------------ the walls and the roof over the platforms
	const W = island ? ISLAND + 2.25 : 7.22, shafts = stairs.map(([a, b, o0, o1]) => { const c = a + Math.sign(b - a) * (rise - (ROOF - 2.25)) / SLOPE; return [Math.min(a, c), Math.max(a, c), o0, o1]; });
	const over = deep ? [-1, 1].map((m) => [Math.min(-m * 4.6, m * 2.4), Math.max(-m * 4.6, m * 2.4), m * 1.6 - 1.1, m * 1.6 + 1.1]).map(([a, b, c, d]) => [-d, -c, a, b]) : shafts;
	// (Below, the stairs come down across the platform, so the opening is turned a quarter.)
	F.plate(set, [-H, H, -W, W], [...over, ...lifts], ROOF, [0.66, 0.66, 0.63, 2, l * 0.9], true);
	if (!island) for (const m of [1, -1]) F.wall(set, -H, H, -0.5, ROOF, m * W, -m, TILE(l));
	for (const m of [1, -1]) {
		const y0 = 2.3, y1 = 3.1, o = m * (W - 0.03);
		F.box(set, -H, H, Math.min(o, o - m * 0.02), Math.max(o, o - m * 0.02), y0, y1, [...col, 1, l * 1.2], { hard: false, skip: 'tu-+' });
		// Low enough to read from inside a train.
		for (const t of [-34, 0, 34]) if (!lifts.some((q) => q[0] < t + 2 && q[1] > t - 2 && q[2] < o && q[3] > o - m)) F.label(set, 'wall', S.name, [t, o - m * 0.04, 2.7], F.N(0, -m, 0), { c: '#ffffff', h: 0.48 });
		// Where the tunnel is narrower than the station.
		if (!island) for (const e of [1, -1]) F.wall(set, Math.min(m * 4.35, m * W), Math.max(m * 4.35, m * W), -0.5, ROOF, e * H, -e, TILE(l), [], true);
	}
	for (const [o0, o1] of plats) {
		const rows = island ? [-2.6, 2.6] : [(o0 + o1) / 2 - Math.sign(o0 + o1) * 0.7];
		for (const o of rows) for (let t = -45; t < H; t += 6) {
			if (over.some((q) => t + 1.3 > q[0] && t - 1.3 < q[1] && o + 0.3 > q[2] && o - 0.3 < q[3])) continue;
			F.box(set, t - 1.2, t + 1.2, o - 0.12, o + 0.12, ROOF - 0.12, ROOF - 0.04, LAMP, { hard: false });
			if ((t + 45) % 12 === 0) ink.at(set, F.P(t, o, ROOF - 0.5)).lamps.push(F.P(t, o, ROOF - 0.5).map(r2));
		}
		if (island) for (let t = -42; t <= 42; t += 12) for (const o of [-2.6, 2.6]) {
			if (wells.some((w) => t + 0.6 > w[0] && t - 0.6 < w[1]) || deep && Math.abs(t) < 4) continue;
			F.box(set, t - 0.24, t + 0.24, o - 0.24, o + 0.24, PLATFORM, ROOF, TILE(l), { skip: 'tu' });
			F.box(set, t - 0.25, t + 0.25, o - 0.25, o + 0.25, PLATFORM + 1.7, PLATFORM + 2.0, [...col, 1, l * 1.2], { hard: false, skip: 'tu' });
		}
	}
	if (island) for (const t of [-22, 22]) hang(F, set, t, 0, 3.55, `${ends[0]}`, `${ends[1]}`, l);
	else for (const m of [1, -1]) for (const t of [-22, 22]) { const o = m * 5.2; F.box(set, t - 0.05, t + 0.05, o - 1.5, o + 1.5, 3.55, 3.95, [0.03, 0.035, 0.04, 4, 0.3], { hard: false }); for (const e of [1, -1]) F.label(set, 'hang', `To ${ends[m > 0 ? 1 : 0]}`, [t + e * 0.06, o, 3.75], F.N(e, 0, 0), { c: '#ffffff', h: 0.2 }); }
	for (const t of [-31, 31]) for (const m of [1, -1]) nextTrain(F, set, t, m * (island ? 2.0 : 5.0), 3.5, S, m, ROOF);
	if (deep) return;
	// ------------------------------------------------ the hall above: from the street to the stairs
	const Y = rise, C = rise + 2.9, w = island ? 7.5 : 7.2, half = Math.max(17, ...S.ways.map((q) => Math.abs(q.mouth) + 2.6)), doors = (m) => S.ways.filter((q) => Math.sign(q.E) === m).map((q) => [q.mouth - 2.1, q.mouth + 2.1, Y - 0.01, Y + 2.7]);
	F.plate(set, [-half, half, -w, w], [...shafts, ...lifts], Y, FLOOR(l));
	F.plate(set, [-half, half, -w, w], [], C, [0.66, 0.66, 0.63, 2, l * 0.9], true);
	for (const m of [1, -1]) {
		F.wall(set, -half, half, Y, C, m * w, -m, TILE(l), doors(m));
		F.box(set, -half, half, Math.min(m * (w - 0.02), m * (w - 0.04)), Math.max(m * (w - 0.02), m * (w - 0.04)), C - 0.5, C - 0.25, [...col, 1, l * 1.2], { hard: false, skip: 'tu-+' });
		F.wall(set, -w, w, Y, C, m * half, -m, TILE(l), [], true);
		F.label(set, 'wall', S.name, [m * (half - 0.05), 0, Y + 1.9], F.N(-m, 0, 0), { c: line.color, h: 0.5 });
	}
	// Walls of the shafts between the hall's floor and the platform's roof, and rails round them above.
	for (const [a, b, o0, o1] of shafts) {
		for (const [o, n] of [[o0, 1], [o1, -1]]) { F.wall(set, a, b, ROOF, Y, o, n, TILE(l)); if (Math.abs(o) < w - 0.4) F.box(set, a, b, o - 0.04, o + 0.04, Y, Y + 1.05, STEEL(l)); }
		const e = Math.abs(a) > Math.abs(b) ? a : b;
		F.wall(set, o0, o1, ROOF, Y, e, -Math.sign(e), TILE(l), [], true);
		F.box(set, e - 0.04, e + 0.04, o0, o1, Y, Y + 1.05, STEEL(l));
	}
	for (let t = -half + 2; t < half; t += 6) for (const o of [-4.2, 4.2]) { F.box(set, t - 1, t + 1, o - 0.12, o + 0.12, C - 0.1, C - 0.03, LAMP, { hard: false }); if (Math.round((t + half) / 6) % 2 === 0) ink.at(set, F.P(t, o, C - 0.4)).lamps.push(F.P(t, o, C - 0.4).map(r2)); }
	// Ticket machines, on a stretch of wall clear of the passages and the stairs.
	const side = ticketWall(S, shafts, half, w);
	if (!side) throw new Error(`metro: no wall for the ticket machines at ${S.name}`);
	const [tm, tt] = side;
	F.box(set, tt - 1.5, tt + 1.5, Math.min(tm * (w - 0.7), tm * (w - 0.1)), Math.max(tm * (w - 0.7), tm * (w - 0.1)), Y, Y + 1.9, DARK(l), { skip: 'u' });
	F.label(set, 'wall', 'TICKETS', [tt, tm * (w - 0.75), Y + 1.6], F.N(0, -tm, 0), { c: '#ffffff', h: 0.16 });
	for (const q of S.ways) {
		const m = Math.sign(q.E), top = q.yard - S.y, e0 = Math.min(m * w, q.E + m * 1.2), e1 = Math.max(m * w, q.E + m * 1.2), t0 = q.mouth - 2.1, t1 = q.mouth + 2.1, D = Y + 2.7;
		// The passage under the street.
		F.plate(set, [t0, t1, e0, e1], [], Y, FLOOR(l)); F.plate(set, [t0, t1, e0, e1], [], D, [0.66, 0.66, 0.63, 2, l * 0.8], true);
		for (const [t, n] of [[t0, 1], [t1, -1]]) F.wall(set, e0, e1, Y, D, t, n, TILE(l * 0.9), (n > 0) === (q.q < 0) ? [[q.E - 1.2, q.E + 1.2, Y - 0.01, D + 1]] : (S.lifts || []).some((x) => x.way === q) ? [[q.E - LIFT.DOOR, q.E + LIFT.DOOR, Y - 0.01, Y + LIFT.HIGH]] : [], true);
		F.wall(set, t0, t1, Y, D, m > 0 ? e1 : e0, -m, TILE(l * 0.9));
		for (let o = m * (w + 3); Math.abs(o) < Math.abs(q.E); o += m * 6) { F.box(set, q.mouth - 0.8, q.mouth + 0.8, o - 0.1, o + 0.1, D - 0.09, D - 0.02, LAMP, { hard: false }); ink.at(set, F.P(q.mouth, o, D - 0.4)).lamps.push(F.P(q.mouth, o, D - 0.4).map(r2)); }
		F.label(set, 'wall', `${q.street}`, [q.mouth, m * (Math.abs(q.E) + 1.1), Y + 2.0], F.N(0, -m, 0), { c: '#ffffff', b: '#1b2430', h: 0.24 });
		// Fare gates across its mouth.
		for (const t of [-2.0, -1.0, 0, 1.0, 2.0]) F.box(set, q.mouth + t - 0.12, q.mouth + t + 0.12, m * (w - 0.1) - 0.75, m * (w - 0.1) + 0.75, Y, Y + 1.0, STEEL(l), { skip: 'u' });
		gates(S, F, q, Y, m * (w - 0.1));
		// The steps to the street: under a sloping roof, then open to the sky between walls.
		const T = (u) => q.foot + q.q * u, open = q.run - 5.4, o0 = q.E - 1.2, o1 = q.E + 1.2, wallTo = top + 1.1;
		F.stairs('u', q.foot, Y, q.top, top, o0, o1, [0.42, 0.41, 0.39, 7, 0.18], CONC(0.1));
		const slope = (u0, u1, o, n, y0, y1, look) => ink.quad('u', F.P(T(u0), o, y0(u0)), F.P(T(u1), o, y0(u1)), F.P(T(u1), o, y1(u1)), F.P(T(u0), o, y1(u0)), look, F.N(0, n, 0), true), at = (u) => Y + SLOPE * u;
		for (const [o, n] of [[o0, 1], [o1, -1]]) {
			slope(0, open, o, n, (u) => at(u) - 0.3, (u) => at(u) + 2.5, TILE(0.35));
			slope(open, q.run, o, n, (u) => at(u) - 0.3, () => wallTo, TILE(0.15));
			const out = o - n * 0.16;
			slope(open, q.run, out, -n, () => top - 1.2, () => wallTo, CONC(0));
			ink.quad('u', F.P(T(open), o, wallTo), F.P(T(q.run), o, wallTo), F.P(T(q.run), out, wallTo), F.P(T(open), out, wallTo), CONC(0), [0, 1, 0]);
			F.wall('u', Math.min(o, out), Math.max(o, out), top - 0.2, wallTo, q.top, q.q, CONC(0), [], true);
		}
		ink.quad('u', F.P(T(0), o0, Y + 2.5), F.P(T(open), o0, at(open) + 2.5), F.P(T(open), o1, at(open) + 2.5), F.P(T(0), o1, Y + 2.5), [0.6, 0.6, 0.57, 2, 0.3], [0, -1, 0], true);
		for (let u = 2; u < open; u += 5) F.box('u', T(u) - 0.3, T(u) + 0.3, q.E - 0.1, q.E + 0.1, at(u) + 2.34, at(u) + 2.42, LAMP, { hard: false });
		for (const n of [1, -1]) F.wall('u', o0 - 0.16, o1 + 0.16, n > 0 ? at(open) + 2.5 : top - 1.0, wallTo, T(open) - (n > 0 ? 0 : q.q * 0.16), n * q.q, n > 0 ? TILE(0.15) : CONC(0), [], true);
		F.plate('u', [Math.min(T(open), T(open) - q.q * 0.16), Math.max(T(open), T(open) - q.q * 0.16), o0 - 0.16, o1 + 0.16], [], wallTo, CONC(0));
		pad(F, S, q, top, M, col, line);
	}
	for (const q of S.lifts || []) lift(F, q, col, C);
}

/** The shaft of an elevator: its walls, the sills and a floor under it. The game has the glass, the doors and the car (metro_lift.gd). */
function lift(F, q, col, ceiling) {
	const { W, D, DOOR, HIGH, HEAD } = LIFT, set = q.way ? 'u' : 'd', l = q.way ? 0.3 : S_, tile = TILE(l * 0.8), steel = [0.235, 0.24, 0.245, 4, l], T = (u) => q.t - q.f * u, top = q.way ? q.y1 + HEAD : ceiling;
	const box = (u0, u1, v0, v1, y0, y1, look, more) => F.box(set, Math.min(T(u0), T(u1)), Math.max(T(u0), T(u1)), q.o + v0, q.o + v1, y0, y1, look, more);
	// Upright faces that look into the shaft, and with `out` the other way.
	const sides = (y0, y1, look, u0 = 0.04, out = 1) => { if (y1 - y0 < 0.01) return; for (const m of [1, -1]) F.wall(set, Math.min(T(u0), T(D)), Math.max(T(u0), T(D)), y0, y1, q.o + m * W, -m * out, look); F.wall(set, q.o - W, q.o + W, y0, y1, T(D), q.f * out, look, [], true); };
	const glass = (y0, y1) => {
		const hard = (a, b, c, d) => F.ink.hard(set, F.P(a, b, y0), F.P(c, d, y0), F.P(c, d, y1), F.P(a, b, y1));
		for (const m of [1, -1]) hard(T(0), q.o + m * W, T(D), q.o + m * W);
		hard(T(D), q.o - W, T(D), q.o + W);
		for (const m of [1, -1]) { box(D - 0.07, D, m > 0 ? W - 0.07 : -W, m > 0 ? W : 0.07 - W, y0, y1, steel, { skip: 'u' }); for (const y of [y0, y0 + 1.02, y1 - 0.08]) box(0.04, D - 0.07, m > 0 ? W - 0.05 : -W, m > 0 ? W : 0.05 - W, y, y + (y === y0 ? 0.16 : 0.06), steel, { hard: false }); }
		for (const y of [y0, y0 + 1.02, y1 - 0.08]) box(D - 0.05, D, 0.07 - W, W - 0.07, y, y + (y === y0 ? 0.16 : 0.06), steel, { hard: false });
	};
	/** The front of a landing: a frame of steel round the door, and the sill. */
	const front = (y, y1) => {
		for (const m of [1, -1]) box(0, 0.04, m > 0 ? DOOR : -W, m > 0 ? W : -DOOR, y, y1, steel, { skip: 'u' });
		box(0, 0.04, -DOOR, DOOR, y + HIGH, y1, steel);
		box(0, 0.10, -W, W, y - 0.25, y, steel);
	};
	const pit = q.y0 - 0.35;
	F.plate(set, [Math.min(T(0), T(D)), Math.max(T(0), T(D)), q.o - W, q.o + W], [], pit, CONC(l * 0.4));
	sides(pit, q.y0, CONC(l * 0.5));
	F.wall(set, q.o - W, q.o + W, pit, q.y0 - 0.25, T(0.04), -q.f, CONC(l * 0.5), [], true);
	if (!q.way) {
		front(q.y0, ROOF); glass(q.y0, ROOF);
		sides(ROOF, q.y1, tile); F.wall(set, q.o - W, q.o + W, ROOF, q.y1 - 0.25, T(0.04), -q.f, tile, [], true);
		front(q.y1, top); glass(q.y1, top);
		return;
	}
	front(q.y0, q.y0 + HIGH + 0.35);
	sides(q.y0, q.y1, tile);
	F.wall(set, q.o - W, q.o + W, q.y0 + HIGH + 0.35, q.y1 - 0.25, T(0.04), -q.f, tile, [], true);
	// On the street a house of glass and steel, with a roof that comes out over the door.
	front(q.y1, top); glass(q.y1, top);
	sides(q.y1 - 0.9, q.y1 + 0.02, CONC(0), 0, -1);
	const dark = DARK(0);
	F.plate(set, [Math.min(T(0), T(D)), Math.max(T(0), T(D)), q.o - W, q.o + W], [], top, [0.6, 0.6, 0.57, 0, 0.4], true);
	box(-1.0, D + 0.12, -W - 0.12, W + 0.12, top, top + 0.15, dark);
	box(-1.02, D + 0.14, -W - 0.14, W + 0.14, top + 0.03, top + 0.12, [...col, 4, 0], { hard: false, skip: 'tu' });
	box(-0.62, -0.44, -0.45, 0.45, top - 0.05, top, LAMP, { hard: false, skip: 't' });
	// The way to the sidewalk: level before the door, then evenly up or down to the edge of the walk, whose line and height it takes.
	const { ts, edge, turn, near, far, k, land } = q.pad, sl = [0.34, 0.335, 0.32, 7, 0], y = q.y1, ink = F.ink, n = ts.length - 1;
	for (let i = 0; i < n; i++) {
		const a = ts[i], b = ts[i + 1], [oa, ya] = edge[i], [ob, yb] = edge[i + 1], [ma, ha] = turn[i], [mb, hb] = turn[i + 1];
		ink.quad(set, F.P(a, far, y), F.P(b, far, y), F.P(b, near, y), F.P(a, near, y), sl, [0, 1, 0], true);
		ink.quad(set, F.P(a, near, y), F.P(b, near, y), F.P(b, mb, hb), F.P(a, ma, ha), sl, [0, 1, 0], true);
		if (ma !== oa) ink.quad(set, F.P(a, ma, ha), F.P(b, mb, hb), F.P(b, ob, yb), F.P(a, oa, ya), sl, [0, 1, 0], true);
	}
	// Its edges go down into the ground, or where that is higher there is a low kerb.
	const rim = (t0, o0, y0, t1, o1, y1, dt, d_o) => {
		const over = Math.max(land(t0, o0) - y0, land(t1, o1) - y1, land((t0 + t1) / 2, (o0 + o1) / 2) - (y0 + y1) / 2);
		ink.quad(set, F.P(t0, o0, y0), F.P(t1, o1, y1), F.P(t1 + dt * 1.1, o1 + d_o * 1.1, y1 - 0.45), F.P(t0 + dt * 1.1, o0 + d_o * 1.1, y0 - 0.45), sl, [0, 1, 0], true);
		if (over <= 0) return;
		const h = over + 0.05, v = 0.1, up = (t, o, y, s) => F.P(t + dt * s, o + d_o * s, y);
		ink.quad(set, up(t0, o0, y0, 0), up(t1, o1, y1, 0), up(t1, o1, y1 + h, 0), up(t0, o0, y0 + h, 0), CONC(0), F.N(-dt, -d_o, 0), true);
		ink.quad(set, up(t0, o0, y0 + h, 0), up(t1, o1, y1 + h, 0), up(t1, o1, y1 + h, v), up(t0, o0, y0 + h, v), CONC(0), [0, 1, 0], true);
		ink.quad(set, up(t0, o0, y0 - 0.1, v), up(t1, o1, y1 - 0.1, v), up(t1, o1, y1 + h, v), up(t0, o0, y0 + h, v), CONC(0), F.N(dt, d_o, 0), true);
	};
	rim(ts[0], far, y, ts[n], far, y, 0, -k);
	rim(ts[n], far, y, ts[n], near, y, q.f, 0); 
	for (const [i, dir] of [[n, q.f], [0, -q.f]]) { rim(ts[i], near, y, ts[i], ...turn[i], dir, 0); if (turn[i][0] !== edge[i][0]) rim(ts[i], ...turn[i], ts[i], ...edge[i], dir, 0); }
}

/** Where the paddles of the fare gates are, for the game to open. */
function gates(S, F, q, y, o) { for (const t of [-1.5, -0.5, 0.5, 1.5]) (S.gates ||= []).push([F.P(q.mouth + t, o, y).map(r2)]); }

/** A bench with a back: along a wall (`m` is the side it is on), or with a seat each way. */
function bench(F, set, t, o, m, l) {
	const wood = [0.33, 0.20, 0.10, 0, l];
	for (const k of m ? [-m] : [1, -1]) {
		const a = o + k * 0.06, b = o + k * (m ? 0.52 : 0.46);
		for (let i = 0; i < 3; i++) { const q0 = a + (b - a) * (i + 0.1) / 3, q1 = a + (b - a) * (i + 0.9) / 3; F.box(set, t - 0.95, t + 0.95, Math.min(q0, q1), Math.max(q0, q1), PLATFORM + 0.43, PLATFORM + 0.47, wood, { hard: false }); }
		for (const y of [0.62, 0.78]) F.box(set, t - 0.95, t + 0.95, Math.min(a, a + k * 0.03), Math.max(a, a + k * 0.03), PLATFORM + y, PLATFORM + y + 0.12, wood, { hard: false });
	}
	const lo = m ? Math.min(o, o - m * 0.5) : o - 0.44, hi = m ? Math.max(o, o - m * 0.5) : o + 0.44;
	for (const q of [-0.8, 0.8]) { F.box(set, t + q - 0.03, t + q + 0.03, lo, hi, PLATFORM, PLATFORM + 0.43, DARK(l), { hard: false, skip: 'tu' }); F.box(set, t + q - 0.03, t + q + 0.03, o - 0.03, o + 0.03, PLATFORM + 0.43, PLATFORM + 0.92, DARK(l), { hard: false, skip: 'u' }); }
	F.hardBox(set, t - 0.95, t + 0.95, lo, hi, PLATFORM, PLATFORM + 0.9);
}

/** The stations of the line from one end to the other, on the wall or on a board that stands free. */
function lineMap(F, set, t, o, m, line, S, col, l) {
	const y = PLATFORM + 0.75, all = line.stations, pitch = 1.22 / (all.length - 1), top = y + 1.32;
	F.box(set, t - 0.62, t + 0.62, o - 0.035, o + 0.035, y, y + 1.6, DARK(l), { hard: !m });
	if (!m) for (const q of [-0.55, 0.55]) F.box(set, t + q - 0.03, t + q + 0.03, o - 0.03, o + 0.03, PLATFORM, y, DARK(l), { skip: 'tu' });
	for (const k of m ? [-m] : [1, -1]) {
		// To the left as one looks at it is this way along the platform.
		const L = -k, at = (x0, x1, y0, y1, out, look) => { const p = o + k * 0.035, q = p + k * out; F.box(set, Math.min(t + L * x0, t + L * x1), Math.max(t + L * x0, t + L * x1), Math.min(p, q), Math.max(p, q), y0, y1, look, { hard: false, skip: k > 0 ? 'tul-+' : 'tur-+' }); };
		at(-0.58, 0.58, y + 0.04, y + 1.56, 0.003, [0.80, 0.80, 0.77, 0, l * 1.1]);
		at(-0.58, 0.58, y + 1.40, y + 1.56, 0.006, [...col, 0, l * 1.2]);
		at(0.42, 0.46, top - 1.22, top, 0.006, [...col, 0, l * 1.2]);
		all.forEach((q, i) => { const here = q === S, r = here ? 0.042 : 0.026, h = top - i * pitch; at(0.44 - r, 0.44 + r, h - r, h + r, here ? 0.012 : 0.009, here ? [0.95, 0.35, 0.02, 0, l * 1.2] : [0.02, 0.02, 0.02, 0, l]); });
		F.label(set, 'map', all.map((q) => q.name).join('\n'), [t + L * 0.36, o + k * 0.045, top - 0.61], F.N(0, k, 0), { c: '#1b1e22', h: 0.05, v: r3(pitch) });
		F.label(set, 'map', `${line.name.toUpperCase()}`, [t + L * 0.54, o + k * 0.045, y + 1.48], F.N(0, k, 0), { c: '#ffffff', h: 0.075, v: 0.1 });
	}
}

/** When the next trains come: the game writes it (`next` labels), for the side whose trains go `way`. */
function nextTrain(F, set, t, o, y, S, way, under) {
	F.box(set, t - 0.07, t + 0.07, o - 1.4, o + 1.4, y, y + 0.56, [0.015, 0.016, 0.018, 4, 0.2], { hard: false });
	for (const q of [-1.1, 1.1]) F.box(set, t - 0.02, t + 0.02, o + q - 0.02, o + q + 0.02, y + 0.56, under, STEEL(0.3), { hard: false, skip: 'tu' });
	for (const e of [1, -1]) F.label(set, 'next', '', [t + e * 0.085, o, y + 0.28], F.N(e, 0, 0), { c: '#ffb040', h: 0.17, s: S.id, way });
}

/** A board over the platform with a way each side: seen looking one way or the other, each name stays over its own track. */
function hang(F, set, t, o, y, left, rightName, l) {
	F.box(set, t - 0.05, t + 0.05, o - 3.4, o + 3.4, y, y + 0.42, [0.03, 0.035, 0.04, 4, l * 0.6], { hard: false });
	for (const q of [-2.6, 2.6]) F.box(set, t - 0.02, t + 0.02, o + q - 0.02, o + q + 0.02, y + 0.42, ROOF, STEEL(l), { hard: false, skip: 'tu' });
	for (const e of [1, -1]) { F.label(set, 'hang', `To ${rightName}`, [t + e * 0.06, o + 1.8, y + 0.21], F.N(e, 0, 0), { c: '#ffffff', h: 0.19 }); F.label(set, 'hang', `To ${left}`, [t + e * 0.06, o - 1.8, y + 0.21], F.N(e, 0, 0), { c: '#ffffff', h: 0.19 }); }
}

/** The pad beside the sidewalk, the canopy over the steps and the sign that says what is down there. */
function pad(F, S, q, top, M, col, line) {
	const m = Math.sign(q.E), a = Math.min(q.top, q.top + q.q * 2.8), b = Math.max(q.top, q.top + q.q * 2.8), near_ = q.E - m * (q.off + 0.1) * towards(S, q), lo = Math.min(near_, q.E + m * 1.4 * towards(S, q)), hi = Math.max(near_, q.E + m * 1.4 * towards(S, q));
	F.box('u', a, b, lo, hi, top - 0.9, top, [0.34, 0.335, 0.32, 7, 0], { skip: 'u' });
	// Its edges run down to the ground.
	const e = q.top + q.q * 2.8, e2 = e + q.q * 1.1, D = top - 0.45, sl = [0.34, 0.335, 0.32, 7, 0];
	F.ink.quad('u', F.P(e, lo, top), F.P(e, hi, top), F.P(e2, hi, D), F.P(e2, lo, D), sl, [0, 1, 0], true);
	for (const [o, n] of [[lo, -1], [hi, 1]]) F.ink.quad('u', F.P(a, o, top), F.P(b, o, top), F.P(b, o + n * 1.1, D), F.P(a, o + n * 1.1, D), sl, [0, 1, 0], true);
	const mid = q.top - q.q * 2.5, roof = top + 3.0;
	if (!S.open) {
		F.box('u', mid - 3.3, mid + 3.3, q.E - 1.6, q.E + 1.6, roof, roof + 0.14, [0.06, 0.065, 0.07, 4, 0], { hard: false });
		F.box('u', mid - 3.32, mid + 3.32, q.E - 1.62, q.E + 1.62, roof + 0.02, roof + 0.12, [...col, 4, 0], { hard: false, skip: 'tu' });
		for (const t of [-2.6, 2.4]) for (const o of [-1.28, 1.28]) F.box('u', mid + t - 0.05, mid + t + 0.05, q.E + o - 0.05, q.E + o + 0.05, top + 1.1, roof, DARK(0), { hard: false, skip: 'tu' });
		F.box('u', mid - 1.2, mid + 1.2, q.E - 0.1, q.E + 0.1, roof - 0.06, roof - 0.01, LAMP, { hard: false });
	}
	// The sign: a post with a board that turns a face each way along the street.
	const t = q.top + q.q * 2.5, o = q.E + m * towards(S, q) * 1.1;
	F.box('u', t - 0.06, t + 0.06, o - 0.06, o + 0.06, top, top + 3.5, DARK(0), { skip: 'u' });
	F.box('u', t - 0.06, t + 0.06, o - 0.55, o + 0.55, top + 2.5, top + 3.6, [...col, 4, 0.35], { hard: false });
	for (const e of [1, -1]) {
		F.label('u', 'logo', M.name, [t + e * 0.07, o, top + 3.2], F.N(e, 0, 0), { c: '#ffffff', h: 0.5 });
		F.label('u', 'hang', S.name, [t + e * 0.07, o, top + 2.66], F.N(e, 0, 0), { c: '#ffffff', h: 0.13, w: 1.0 });
	}
	void line;
}
/** 1 when the street lies between the line and the way in, -1 when the way in lies between. */
function towards(S, q) { const p = q.e.path.at(q.s), o = dot(sub(p, S.c), S.r); return Math.abs(o) < Math.abs(q.E) ? 1 : -1; }

function openStation(ink, F, S, M, stairs, col, ends) {
	const w = S.ways[0], Y = BRIDGE, H = HALF_STATION, [a, b] = stairs[0], tc = w.mouth, q = Math.sign(b - a);
	// A canopy down the middle of the platform.
	F.box('u', -34, 34, -2.6, 2.6, PLATFORM + 3.2, PLATFORM + 3.32, [0.10, 0.105, 0.11, 4, 0], { hard: false });
	F.box('u', -34.03, 34.03, -2.63, 2.63, PLATFORM + 3.2, PLATFORM + 3.3, [...col, 4, 0], { hard: false, skip: 'tu' });
	for (let t = -30; t <= 30; t += 10) {
		if (t > Math.min(a, b) - 1 && t < Math.max(a, b) + 1 || Math.abs(t - tc) < 2) continue;
		F.box('u', t - 0.1, t + 0.1, -0.1, 0.1, PLATFORM, PLATFORM + 3.2, DARK(0), { skip: 'tu' });
		F.box('u', t - 1, t + 1, -0.5, -0.3, PLATFORM + 3.12, PLATFORM + 3.18, LAMP, { hard: false });
		ink.at('u', F.P(t, 0, PLATFORM + 2.9)).lamps.push(F.P(t, 0, PLATFORM + 2.9).map(r2));
		F.box('u', t - 0.03, t + 0.03, -1.6, 1.6, PLATFORM + 2.35, PLATFORM + 2.65, [...col, 4, 0.2], { hard: false });
		for (const e of [1, -1]) F.label('u', 'hang', S.name, [t + e * 0.04, 0, PLATFORM + 2.5], F.N(e, 0, 0), { c: '#ffffff', h: 0.2 });
	}
	for (const t of [-40, 40]) { F.box('u', t - 0.05, t + 0.05, -1.7, 1.7, PLATFORM + 2.2, PLATFORM + 2.6, [...col, 4, 0.2], { hard: false }); F.box('u', t - 0.05, t + 0.05, -0.06, 0.06, PLATFORM, PLATFORM + 2.2, DARK(0), { skip: 'tu' }); for (const e of [1, -1]) F.label('u', 'hang', S.name, [t + e * 0.06, 0, PLATFORM + 2.4], F.N(e, 0, 0), { c: '#ffffff', h: 0.24 }); }
	hangOpen(F, a, ends);
	{ const t = a > 0 ? -26 : 26; for (const m of [1, -1]) nextTrain(F, 'u', t, m * 1.45, PLATFORM + 2.45, S, m, PLATFORM + 3.2); }
	// Over the tracks and the railroad to the street.
	const o0 = -1.5, o1 = w.E + 1.4, G = 1.7, end = tc + q * G, far = tc - q * G, lo = tc - G, hi = tc + G;
	F.plate('u', [lo, hi, o0, o1], [], Y, FLOOR(0.1));
	F.plate('u', [lo, hi, o0, o1], [], Y - 0.45, CONC(0), true);
	F.plate('u', [lo - 0.2, hi + 0.2, o0 - 0.2, o1 + 0.2], [], Y + 2.8, [0.10, 0.105, 0.11, 4, 0]);
	F.plate('u', [lo - 0.2, hi + 0.2, o0 - 0.2, o1 + 0.2], [], Y + 2.72, [0.5, 0.5, 0.48, 4, 0.1], true);
	const gapA = [-1.1, 1.1], gapB = [w.E - 1.2, w.E + 1.2], down = w.q;
	for (const [t, n, isEnd, isDown] of [[lo, -1, q < 0, down < 0], [hi, 1, q > 0, down > 0]]) {
		const cuts = [...(isEnd ? [[gapA[0], gapA[1], Y - 0.01, Y + 1.2]] : []), ...(isDown ? [[gapB[0], gapB[1], Y - 0.01, Y + 1.2]] : [])];
		for (const e of [1, -1]) F.wall('u', o0, o1, Y - 0.45, Y + 1.15, t + n * (e > 0 ? 0.06 : 0), n * e, [...col.map((v) => lerp(v, 0.5, 0.35)), 4, 0], cuts, true);
	}
	for (const [o, n] of [[o0, -1], [o1, 1]]) for (const e of [1, -1]) F.wall('u', lo, hi, Y - 0.45, Y + 1.15, o + n * (e > 0 ? 0.06 : 0), n * e, [...col.map((v) => lerp(v, 0.5, 0.35)), 4, 0]);
	for (let o = o0; o <= o1; o += (o1 - o0) / 8) for (const t of [lo, hi]) F.box('u', t - 0.04, t + 0.04, o - 0.04, o + 0.04, Y + 1.15, Y + 2.72, DARK(0), { hard: false, skip: 'tu' });
	for (let o = 4; o < o1; o += 7) { F.box('u', tc - 0.8, tc + 0.8, o - 0.08, o + 0.08, Y + 2.62, Y + 2.7, LAMP, { hard: false }); ink.at('u', F.P(tc, o, Y + 2.4)).lamps.push(F.P(tc, o, Y + 2.4).map(r2)); }
	// Legs: on the platform, clear of both railroads.
	for (const o of [0, 10.4, w.E + 0.1]) for (const t of [lo + 0.3, hi - 0.3]) if (!(o === 0 && (isIn(t, a, b)))) F.box('u', t - 0.18, t + 0.18, o - 0.18, o + 0.18, o === 0 ? PLATFORM : Math.min(-1, w.yard - S.y - 1), Y - 0.45, CONC(0), { skip: 'tu' });
	for (const t of [-1.6, -0.55, 0.55, 1.6]) F.box('u', tc + t - 0.1, tc + t + 0.1, w.E - 4.7, w.E - 3.3, Y, Y + 1.0, STEEL(0), { skip: 'u' });
	for (const t of [-1.07, 0, 1.07]) (S.gates ||= []).push([F.P(tc + t, w.E - 4, Y).map(r2)]);
	const top = w.yard - S.y;
	F.stairs('u', w.foot, Y, w.top, top, w.E - 1.2, w.E + 1.2, [0.42, 0.41, 0.39, 7, 0], CONC(0));
	pad(F, S, w, top, M, col, S.line);
	void end; void far; void H;
}
const isIn = (t, a, b) => t > Math.min(a, b) - 0.5 && t < Math.max(a, b) + 0.5;
function hangOpen(F, a, ends) {
	const t = a > 0 ? -18 : 18;
	F.box('u', t - 0.05, t + 0.05, -2.5, 2.5, PLATFORM + 2.75, PLATFORM + 3.1, [0.03, 0.035, 0.04, 4, 0.2], { hard: false });
	for (const e of [1, -1]) { F.label('u', 'hang', `To ${ends[1]}`, [t + e * 0.06, 1.3, PLATFORM + 2.92], F.N(e, 0, 0), { c: '#ffffff', h: 0.17 }); F.label('u', 'hang', `To ${ends[0]}`, [t + e * 0.06, -1.3, PLATFORM + 2.92], F.N(e, 0, 0), { c: '#ffffff', h: 0.17 }); }
}

/** The yard at the end of the line: its ground, the steps up to the trains, the shed and the crew room. */
function yard(ink, S, M) {
	if (!S) return null;
	const F = S.F, H = HALF_STATION, col = rgb(S.line.color), set = 'u', WALL = [0.42, 0.22, 0.16, 2, 0], IN = [0.62, 0.62, 0.58, 0, 0.5];
	F.plate(set, [78, 346, -68, -2.6], [], -0.22, STONES);
	for (const [t, o, n, cross, a, b] of [[346, 0, 1, true, -68, -2.6], [78, 0, -1, true, -68, -8.4], [0, -68, -1, false, 78, 346]]) F.wall(set, a, b, -1.6, -0.22, cross ? t : o, n, STONES, [], cross);
	const fence = (t0, t1, o0, o1) => { const n = Math.ceil(Math.hypot(t1 - t0, o1 - o0) / 6); for (let k = 0; k < n; k++) { const a = [lerp(t0, t1, k / n), lerp(o0, o1, k / n)], b = [lerp(t0, t1, (k + 1) / n), lerp(o0, o1, (k + 1) / n)]; F.box(set, a[0] - 0.03, a[0] + 0.03, a[1] - 0.03, a[1] + 0.03, -0.9, 1.7, STEEL(0), { hard: false, skip: 'u' }); for (const y of [-0.1, 0.4, 0.9, 1.4, 1.68]) F.beam(set, [a[0], a[1], y], [b[0], b[1], y], 0.03, STEEL(0)); ink.hard(set, F.P(...a, -0.6), F.P(...b, -0.6), F.P(...b, 1.7), F.P(...a, 1.7)); } };
	fence(78, 346, -68.5, -68.5); fence(346.5, 346.5, -68.5, 8); fence(78, 78, -68.5, -9);
	// From the end of the platform down to the ground, then over the tracks to the crew room.
	F.stairs(set, H + 2.4, -0.2, H, PLATFORM, -1.1, 1.1, [0.42, 0.41, 0.39, 7, 0], CONC(0));
	const WALK = [0.45, 0.44, 0.42, 7, 0];
	F.box(set, H + 2.4, 219, -1.0, 1.0, -0.35, -0.16, WALK, { skip: 'u' });
	F.box(set, 215.5, 218.5, -50, 1.0, -0.35, 0.012, WALK, { skip: 'u' });
	F.box(set, 215.5, 244, -50, -44, -0.35, 0.012, WALK, { skip: 'u' });
	const board = [];
	for (let k = 0; k < 6; k++) {
		// A low platform by the first door of the train on each track.
		const o = -6 - 6 * k, a = o + EDGE + 0.02, b = a + 1.25;
		F.box(set, 230, 242, a, b, -0.3, PLATFORM, CONC(0), { skip: 'u' });
		F.box(set, 230, 242, a, a + 0.3, PLATFORM, PLATFORM + 0.01, DOMES(0), { hard: false, skip: 'u' });
		F.stairs(set, 230 - 2.1, -0.2, 230, PLATFORM, a, b, [0.42, 0.41, 0.39, 7, 0], CONC(0));
		F.box(set, 218.5, 228.4, a, b, -0.3, -0.15, WALK, { skip: 'u' });
		F.box(set, 337.6, 338.6, o - 1.0, o + 1.0, -0.2, 1.1, [0.7, 0.1, 0.06, 0, 0], { skip: 'u' });
		F.label(set, 'hang', `TRACK ${k + 1}`, [229.6, b - 0.62, 2.55], F.N(-1, 0, 0), { c: '#ffffff', b: '#1b2430', h: 0.26 });
		F.box(set, 229.62, 229.68, b - 1.2, b - 0.04, 2.35, 2.75, DARK(0), { hard: false });
		F.box(set, 229.62, 229.7, b - 0.08, b, PLATFORM, 2.4, DARK(0), { hard: false });
		board.push({ track: `yard${k + 1}`, p: F.P(236, b - 0.5, PLATFORM).map(r2), foot: F.P(224, (a + b) / 2, 0).map(r2) });
	}
	// The shed: two tracks under a roof.
	for (let t = 262; t <= 334; t += 12) for (const o of [-27, -40]) F.box(set, t - 0.2, t + 0.2, o - 0.2, o + 0.2, -0.3, 6.4, STEEL(0), { skip: 'tu' });
	F.box(set, 260, 336, -40.6, -26.4, 6.4, 6.75, [0.30, 0.32, 0.34, 4, 0], {});
	for (const e of [1, -1]) F.wall(set, 260, 336, -0.3, 6.4, -40.4 + e * 0.1, e, [0.36, 0.39, 0.41, 4, 0.05]);
	F.box(set, 259.9, 260.1, -40.6, -26.4, 5.4, 6.4, [...col, 4, 0.1], { hard: false });
	F.label(set, 'hang', `${M.agency.toUpperCase()}  SOUTH BANK SHOP`, [259.85, -33.5, 5.9], F.N(-1, 0, 0), { c: '#ffffff', h: 0.55 });
	for (let t = 266; t < 336; t += 12) { F.box(set, t - 1.2, t + 1.2, -33.7, -33.3, 6.2, 6.3, LAMP, { hard: false }); ink.at(set, F.P(t, -33.5, 5.9)).lamps.push(F.P(t, -33.5, 5.9).map(r2)); }
	// The crew room: 16 by 11, its door on the side of the tracks.
	const t0 = 222, t1 = 238, o0 = -61, o1 = -50, h = 3.2, door = [229.2, 230.6, -0.01, 2.2], win = [[223.5, 227.5, 1.0, 2.2], [232.5, 236.5, 1.0, 2.2]];
	F.plate(set, [t0, t1, o0, o1], [], 0.04, [0.30, 0.33, 0.35, 7, 0.5]); F.plate(set, [t0, t1, o0, o1], [], h, [0.7, 0.7, 0.67, 0, 0.5], true);
	F.box(set, t0 - 0.4, t1 + 0.4, o0 - 0.4, o1 + 0.4, h + 0.05, h + 0.45, [0.10, 0.105, 0.11, 0, 0], {});
	F.box(set, t0 - 0.42, t1 + 0.42, o1 + 0.38, o1 + 0.43, h + 0.08, h + 0.42, [...col, 4, 0.1], { hard: false });
	F.wall(set, t0, t1, 0, h, o1, -1, IN, [door, ...win]); F.wall(set, t0, t1, -0.4, h + 0.1, o1 + 0.22, 1, WALL, [door, ...win]);
	F.wall(set, t0, t1, 0, h, o0, 1, IN); F.wall(set, t0 - 0.2, t1 + 0.2, -0.4, h + 0.1, o0 - 0.22, -1, WALL);
	for (const [t, n] of [[t0, 1], [t1, -1]]) { F.wall(set, o0, o1, 0, h, t, n, IN, [], true); F.wall(set, o0 - 0.2, o1 + 0.2, -0.4, h + 0.1, t - n * 0.22, -n, WALL, [], true); }
	for (const t of [door[0], door[1]]) F.wall(set, o1, o1 + 0.22, 0, 2.2, t, t === door[0] ? 1 : -1, IN, [], true);
	for (const v of win) for (const [t, n] of [[v[0], 1], [v[1], -1]]) F.wall(set, o1, o1 + 0.22, v[2], v[3], t, n, IN, [], true);
	for (const v of win) { ink.hard(set, F.P(v[0], o1 + 0.1, v[2]), F.P(v[1], o1 + 0.1, v[2]), F.P(v[1], o1 + 0.1, v[3]), F.P(v[0], o1 + 0.1, v[3])); F.box(set, v[0], v[1], o1 - 0.05, o1 + 0.27, v[2] - 0.05, v[2], CONC(0.2), { hard: false }); F.box(set, (v[0] + v[1]) / 2 - 0.03, (v[0] + v[1]) / 2 + 0.03, o1 + 0.05, o1 + 0.11, v[2], v[3], DARK(0.2), { hard: false }); }
	F.label(set, 'hang', 'CREW ROOM', [229.9, o1 + 0.26, 2.6], F.N(0, 1, 0), { c: '#ffffff', b: '#1b2430', h: 0.26 });
	for (const t of [226, 234]) for (const o of [-58, -53.5]) { F.box(set, t - 0.6, t + 0.6, o - 0.15, o + 0.15, h - 0.08, h - 0.01, LAMP, { hard: false }); ink.at(set, F.P(t, o, h - 0.4)).lamps.push(F.P(t, o, h - 0.4).map(r2)); }
	// Furniture: the sign-on desk against the back wall, lockers, a table and a board.
	const WOOD = [0.34, 0.22, 0.12, 0, 0.5];
	F.box(set, 224.1, 225.9, o0 + 0.05, o0 + 0.8, 0.70, 0.74, WOOD); for (const t of [224.14, 225.82]) F.box(set, t, t + 0.05, o0 + 0.08, o0 + 0.78, 0.04, 0.70, DARK(0.4), { hard: false });
	for (let k = 0; k < 9; k++) F.box(set, 230.2 + k * 0.42, 230.6 + k * 0.42, o0 + 0.03, o0 + 0.5, 0.04, 1.9, [0.20, 0.30, 0.36, 4, 0.5], { skip: 'u' });
	F.box(set, 231, 234, -56.4, -55.5, 0.72, 0.76, WOOD); for (const t of [231.1, 233.8]) F.box(set, t, t + 0.08, -56.3, -55.6, 0.04, 0.72, DARK(0.4), { hard: false });
	for (const o of [-57.1, -54.8]) F.box(set, 231.1, 233.9, o - 0.18, o + 0.18, 0.42, 0.47, WOOD);
	F.box(set, t0 + 0.02, t0 + 0.05, -58, -54.6, 1.0, 2.3, [0.75, 0.76, 0.74, 0, 0.5], { hard: false });
	F.label(set, 'wall', 'TODAY: WATCH YOUR STOP MARKS', [t0 + 0.06, -56.3, 2.05], F.N(1, 0, 0), { c: '#1b2430', h: 0.14 });
	for (const m of [1, -1]) void m;
	return {
		station: S.id, y: r2(S.y), c: F.P(230, -55, 0.04).map(r2), d: S.d.map(r3),
		desk: F.P(225, o0 + 0.42, 0.74).map(r2), desk_face: F.N(0, 1, 0).map(r3),
		spawn: F.P(226.4, -57.6, 0.06).map(r2), spawn_face: F.N(-0.5, -1, 0).map(r3), door: F.P(229.9, o1 + 1.2, 0.05).map(r2), walk: F.P(217, -47, 0.05).map(r2),
		board, front: 232,
	};
}

// ================================================================ openings in the ground
/** Takes convex pieces out of the ground and the paving, as they are drawn and as they are walked on: a function that does
 * it to one square, once that square is finished. */
function opener(holes, HALF, size) {
	const by = new Map();
	for (const h of holes) {
		const c = h.reduce((a, p) => add(a, mul(p, 1 / h.length)), [0, 0]);
		let area = 0;
		for (let i = 0; i < h.length; i++) { const p = h[i], q = h[(i + 1) % h.length]; area += p[0] * q[1] - q[0] * p[1]; }
		const ring = area > 0 ? h : h.slice().reverse(), box = [Math.min(...h.map((p) => p[0])), Math.min(...h.map((p) => p[1])), Math.max(...h.map((p) => p[0])), Math.max(...h.map((p) => p[1]))];
		const i = Math.floor((c[0] + HALF) / size), j = Math.floor((c[1] + HALF) / size);
		for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) { const k = `${i + a}_${j + b}`; if (!by.has(k)) by.set(k, []); by.get(k).push({ ring, box }); }
	}
	/** The parts of a triangle outside: corners are lists of numbers whose x and z are at `ix` and `iz`. */
	const outside = (tri, ring, ix, iz) => {
		const out = [];
		let rest = tri;
		for (let e = 0; e < ring.length && rest.length > 2; e++) {
			const p = ring[e], q = ring[(e + 1) % ring.length], side = (v) => (q[0] - p[0]) * (v[iz] - p[1]) - (q[1] - p[1]) * (v[ix] - p[0]);
			const inn = [], off = [];
			for (let k = 0; k < rest.length; k++) {
				const a = rest[k], b = rest[(k + 1) % rest.length], sa = side(a), sb = side(b);
				(sa >= 0 ? inn : off).push(a);
				if (sa >= 0 !== sb >= 0) { const t = sa / (sa - sb), m = a.map((v, n) => v + (b[n] - v) * t); inn.push(m); off.push(m); }
			}
			if (off.length > 2) out.push(off);
			rest = inn;
		}
		return { out, hit: rest.length > 2 };
	};
	const apart = (tri, box, ix, iz) => { const x = tri.map((v) => v[ix]), z = tri.map((v) => v[iz]); return Math.max(...x) <= box[0] || Math.min(...x) >= box[2] || Math.max(...z) <= box[1] || Math.min(...z) >= box[3]; };
	const all = (tri, list, ix, iz) => {
		let parts = [tri], hit = false;
		for (const { ring, box } of list) parts = parts.flatMap((t) => { if (apart(t, box, ix, iz)) return [t]; const r = outside(t, ring, ix, iz); if (!r.hit) return [t]; hit = true; return r.out; });
		return hit ? parts : null;
	};
	return (k, c) => {
		const list = by.get(k);
		if (!list) return;
		for (const mat of ['ground', 'concrete', 'grass', 'asphalt']) {
			const S = c.kit.s[mat];
			if (!S) continue;
			const keep = [];
			for (let i = 0; i < S.i.length; i += 3) {
				const id = [S.i[i], S.i[i + 1], S.i[i + 2]], tri = id.map((n) => S.v.slice(n * 10, n * 10 + 10)), parts = all(tri, list, 0, 2);
				if (!parts) { keep.push(...id); continue; }
				for (const p of parts) { const n = p.map((v) => { S.v.push(...v); return S.v.length / 10 - 1; }); for (let q = 1; q < n.length - 1; q++) keep.push(n[0], n[q], n[q + 1]); }
			}
			S.i = keep;
		}
		const F = c.faces, out = [];
		for (let i = 0; i < F.length; i += 9) {
			const tri = [F.slice(i, i + 3), F.slice(i + 3, i + 6), F.slice(i + 6, i + 9)], parts = all(tri, list, 0, 2);
			if (!parts) { for (let q = 0; q < 9; q++) out.push(F[i + q]); continue; }
			for (const p of parts) for (let q = 1; q < p.length - 1; q++) out.push(...p[0], ...p[q], ...p[q + 1]);
		}
		c.faces = out;
	};
}
void mix; void mph;
