// Bicycle facilities: which streets have them, what is painted and built for them, their signal
// faces and the lines riders follow. network.mjs asks for widths and signal parts, build.mjs for
// the rest. Lateral offsets are to the right of a->b, as everywhere else.
import { add, sub, mul, dist, dot, mix, lerp, clamp, norm, right, hash2 } from './util.mjs';

export const LANE = 1.6, BUFFER = 0.7, POSTS = 0.9, KERB_LANE = 1.8, PARK = 2.2, MEDIAN = 0.9, PATH = 3.0, SETBACK = 3.9;
const SPEED = 4.47, BIKE = 1.83;          // m/s and m, for the time a rider needs from rest
const rand = (name, k) => hash2(name.length * 31 + name.charCodeAt(0), name.charCodeAt(1) + name.charCodeAt(2) * 3, k);
const painted = (e) => e.bike && ['lane', 'buffered', 'protected'].includes(e.bike.kind);

/** Chooses by class, speed and volume, one choice for a whole street; the map names its showpieces. */
export function facility(e, cfg = {}) {
	if (e.oneway || e.rural || e.cls === 'ramp') return;
	const h = rand(e.name, 21), s = e.sec, town = ['downtown', 'mill', 'urban'].includes(e.district);
	let kind = '';
	if (e.name === cfg.path && s.n === 1) kind = 'path';
	else if ((cfg.protected || []).includes(e.name) && s.strip === 'park') kind = 'protected';
	else if (e.cls === 'minor') kind = h < 0.34 ? 'buffered' : h < 0.86 ? 'lane' : '';
	else if (e.cls === 'collector' && town && e.vol > 5500) kind = h < 0.5 ? 'lane' : '';
	else if (e.cls === 'side' && s.mph <= 25 && e.vol < 3500) kind = h < 0.55 ? 'shared' : '';
	if (!kind) return;
	e.bike = { kind };
	if (kind === 'lane') s.os = LANE;
	if (kind === 'buffered') s.os = LANE + BUFFER;
	if (kind === 'protected') s.os = PARK + POSTS + KERB_LANE;
	if (kind === 'path') { s.os = 0.6; s.strip = 'gutter'; const m = e.path.at(e.len / 2); e.bike.side = (cfg.towards(m[1]) - m[0]) * right(e.path.dir(e.len / 2))[0] > 0 ? 1 : -1; }
}
/** The strip beside the lanes at a signal, where parking stops and turn lanes begin. */
export const endStrip = (e) => !e.bike || e.bike.kind === 'shared' ? null : e.bike.kind === 'protected' ? POSTS + KERB_LANE : e.sec.os;

/** The path ends before a junction where a street leaves on its own side: turning cars would cross it. */
export function pathEnds(nodes) {
	for (const n of nodes) for (const l of n.legs) {
		const b = l.e.bike;
		if (b?.kind !== 'path') continue;
		const w = mul(right(l.e.path.dir(l.end === 0 ? 1 : l.e.len - 1)), b.side);
		b.open ||= [false, false];
		b.open[l.end] = n.legs.some((o) => o !== l && o.e.bike?.kind === 'path') && !n.legs.some((o) => o !== l && o.e.bike?.kind !== 'path' && dot(o.d, w) > 0.35);
	}
}
/** What the path adds beyond the gutter on its side of the street. */
export function extra(e, s, side) {
	const b = e.bike;
	if (b?.kind !== 'path' || side !== b.side) return 0;
	let k = 1;
	for (const end of [0, 1]) if (!b.open?.[end]) k = Math.min(k, clamp(((end === 0 ? s : e.len - s) - (e.ends[end].cut || 0) - 14) / 12, 0, 1));
	return (MEDIAN + PATH) * k;
}

/** A bike box between the crosswalk and the cars: on some approaches with one lane going on. */
export function box(e, end, n, l) {
	if (!painted(e) || e.bike.kind === 'protected' || n.ctl !== 'signal' || !end.xw || l.moves.T === undefined || end.lanes.some((q) => q.rightLane)) return false;
	return ['urban', 'downtown', 'mill', 'suburb'].includes(n.district) && hash2(n.id, l.e.id, 23) < 0.12;
}

const atEnd = (l, d) => (l.end === 0 ? d : l.e.len - d);
/** A point on a leg, d from the node's end and o to the right of someone who rides out along it. */
const onLeg = (l, d, o) => { const s = atEnd(l, d), p = l.e.path.at(s), r = right(l.e.path.dir(s)); return add(p, mul(r, l.end === 0 ? o : -o)); };

/** Faces, flags and times for one signal. Called with its design so far; adds to it. */
export function signal(n, { legs, approaches, crosswalks, phases, poles, P3, crossing, width }) {
	const out = { bikes: [], stages: [] };
	for (const ap of approaches) {
		const l = legs[ap.leg], e = l.e, end = e.ends[l.end];
		if (!e.bike || e.bike.kind === 'shared') continue;
		ap.bike = e.bike.kind;
		if (end.box) { ap.box = true; ap.ntor = true; }
		// A rider who starts from rest as it turns green must clear the last lane before it goes red.
		const W = crossing([ap.stop[0], ap.stop[2]], ap.heading) - (end.box ? SETBACK : 0), p = phases[ap.phase];
		p.bikeMin = Math.max(p.bikeMin || 0, 4, Math.ceil((6 + (W + BIKE) / SPEED - p.yellow - p.red) * 2) / 2);
		p.bikeW = Math.round(W * 10) / 10;
	}
	// Beside a separated lane nobody turns on red: from the side they would cross those who ride through.
	if (legs.some((l) => l.e.bike?.kind === 'protected')) for (const ap of approaches) ap.ntor = true;
	// Two-stage boxes, where the phase the rider waits for comes round by itself.
	for (const ap of approaches) {
		const l = legs[ap.leg], end = l.e.ends[l.end];
		if (!painted(l.e) || !end.xw || ![2, 6].includes(ap.phase)) continue;
		const from = approaches.find((u) => legs[u.leg].moves.R === ap.leg && painted(legs[u.leg].e) && legs[u.leg].moves.T !== undefined);
		const to = legs[ap.leg].moves.T;
		if (!from || to === undefined || !painted(legs[to].e) || hash2(n.id, ap.phase, 29) > 0.4) continue;
		const u = legs[from.leg].e, half = width(u, legs[from.leg].end === 0 ? 1 : u.len - 1, legs[from.leg].end === 0 ? -1 : 1), d1 = end.xw[0] - 0.35, d0 = d1 - 2.1;
		if (d0 < half + 0.3) continue;
		const o = -(ap.lanes[ap.lanes.length - 1].o + 0.4);
		ap.ntor = true;
		out.stages.push({ from: from.leg, leg: ap.leg, to, phase: ap.phase, d: [d0, d1], o: [o - 1.5, o + 1.5], p: P3(onLeg(l, (d0 + d1) / 2, o)), h: ap.heading });
	}
	// The path: a face of its own each way, on the overlap of the street it runs beside.
	const pl = legs.filter((l) => l.e.bike?.kind === 'path' && l.e.bike.open[l.end]);
	if (pl.length === 2) {
		const clearOf = (p, r) => poles.every((q) => dist([q.p[0], q.p[2]], p) > r);
		let need = 0;
		for (const [k, l] of pl.entries()) {
			const o = pl[1 - k], ap = approaches.find((q) => legs[q.leg] === l), h = ap.heading, A = l.e.ends[l.end], B = o.e.ends[o.end];
			const sd = l.end === 0 ? l.e.bike.side : -l.e.bike.side, so = o.end === 0 ? o.e.bike.side : -o.e.bike.side;
			const kerb = (q, d, sg) => width(q.e, atEnd(q, d), q.end === 0 ? sg : -sg);
			const s0 = [ap.stop[0], ap.stop[2]], base = onLeg(l, A.stop, sd * (kerb(l, A.stop, sd) - PATH / 2));
			// Beyond the far crosswalk, or nearer where that would be too far to read.
			const dB = (B.xw ? B.xw[1] : B.cut) + 0.9, far = onLeg(o, dB, so * (kerb(o, dB, so) + 0.55));
			const a = onLeg(l, A.cut, sd * (kerb(l, A.cut, sd) + 0.55)), b = onLeg(o, B.cut, so * (kerb(o, B.cut, so) + 0.55));
			let at = far;
			if (dot(sub(far, s0), h) > 34) {
				const L = dist(a, b), lead = dot(sub(a, s0), h);
				for (let t = 31 - lead; t > 2; t -= 1.2) { at = mix(a, b, clamp(t / L, 0, 1)); if (clearOf(at, 1.6)) break; }
			}
			for (let q = 0; q < 6 && !clearOf(at, 1.1); q++) at = add(at, mul(h, 0.6));
			const D = dot(sub(at, base), h), i = poles.length;
			poles.push({ p: P3(at, 0.15), kind: 'bike', corner: null, arms: [], extras: [], h: 3.5 });
			out.bikes.push({ leg: ap.leg, h, pole: i, y: 2.85, size: 20, sign: 'R10-40a', dist: Math.round(D * 10) / 10 });
			let near = onLeg(l, A.stop + 0.3, sd * (kerb(l, A.stop, sd) + 0.32));
			for (let q = 0; q < 6 && !clearOf(near, 0.7); q++) near = add(near, mul(h, -0.5));
			poles.push({ p: P3(near, 0.15), kind: 'bike', corner: null, arms: [], extras: [], h: 2.0 });
			out.bikes.push({ leg: ap.leg, h, pole: i + 1, y: 1.6, size: 10, sign: '', dist: Math.round(dot(sub(near, base), h) * 10) / 10 });
			need = Math.max(need, dot(sub(onLeg(o, B.xw ? B.xw[1] : B.cut, 0), s0), h));
		}
		const w = mul(right(pl[0].e.path.dir(1)), pl[0].e.bike.side), y = Math.max(phases[2].yellow, phases[6].yellow), r = Math.max(phases[2].red, phases[6].red);
		out.bike = { parents: [2, 6], width: Math.round(need * 10) / 10, water: w.map((v) => Math.round(v * 1e4) / 1e4), min: Math.max(5, Math.ceil((6 + (need + BIKE) / SPEED - y - r) * 2) / 2) };
		// Whoever walks across the path must not have the same phase.
		out.bike.walks = crosswalks.filter((c) => pl.includes(legs[c.leg])).map((c) => c.phase);
	}
	return out;
}

// ---------------------------------------------------------------- what is painted and built

/** The lane riders keep to, at s, for one direction: [inner, outer] offsets from the centre line, unsigned. */
export function rideLane(ctx, e, s, dir) {
	const { centre, strip, width } = ctx, side = dir === 0 ? 1 : -1, T = centre(e, s) + e.sec.n * e.sec.w;
	switch (e.bike.kind) {
		case 'lane': return [T, width(e, s, side)];
		case 'buffered': return [T + BUFFER, width(e, s, side)];
		case 'protected': { const K = width(e, s, side); return [K - KERB_LANE, K]; }
		case 'path': { const K = width(e, s, e.bike.side), a = K - PATH; return dir === (e.bike.side > 0 ? 0 : 1) ? [a + PATH / 2, K] : [a, a + PATH / 2]; }
	}
	void strip;
	return [centre(e, s) + 0.45, centre(e, s) + e.sec.w - 0.45];
}
const sideOf = (e, dir) => (e.bike.kind === 'path' ? e.bike.side : dir === 0 ? 1 : -1);

/** Bicycle outline, 1.83 m long as painted and 1.0 wide: strokes and wheels in [forward, right]. */
const ring = (f, r, a, b, w) => Array.from({ length: 18 }, (_, i) => { const p = (i / 18) * Math.PI * 2, q = ((i + 1) / 18) * Math.PI * 2, P = (t, k) => [f + Math.sin(t) * (a + k * 1.7), r + Math.cos(t) * (b + k)]; return [P(p, 0), P(p, -w), P(q, -w), P(q, 0)]; });
const line = (p, q, w) => { const d = norm(sub(q, p)), n = [-d[1] * w / 2 * 1.35, d[0] * w / 2]; return [add(p, n), sub(p, n), sub(q, n), add(q, n)]; };
const SYMBOL = [...ring(0.52, -0.29, 0.52, 0.21, 0.055), ...ring(0.52, 0.29, 0.52, 0.21, 0.055),
	line([0.52, 0.29], [0.52, 0.02], 0.055), line([0.52, 0.02], [1.22, 0.12], 0.055), line([0.52, 0.29], [1.22, 0.12], 0.055), line([1.22, 0.13], [1.22, -0.2], 0.055), line([0.52, 0.02], [1.22, -0.19], 0.055), line([0.52, -0.29], [1.42, -0.17], 0.055),
	line([1.4, 0.2], [1.4, 0.04], 0.075), line([1.22, 0.12], [1.42, 0.14], 0.05), line([1.44, -0.12], [1.44, -0.32], 0.06), line([1.44, -0.32], [1.3, -0.34], 0.06)];
const ARROW = [[[0, -0.07], [1.05, -0.07], [1.05, 0.07], [0, 0.07]], [[0.9, -0.34], [1.83, 0], [1.2, 0], [1.05, -0.05]], [[1.83, 0], [0.9, 0.34], [1.05, 0.05], [1.2, 0]], [[1.05, -0.05], [1.2, 0], [1.05, 0.05]]];
const CHEVRON = [0, 0.55].flatMap((f) => [[[f, -0.5], [f + 0.6, 0], [f + 0.85, 0], [f + 0.22, -0.5]], [[f + 0.6, 0], [f, 0.5], [f + 0.22, 0.5], [f + 0.85, 0]]]);

/** Everything on the road, once the pavement is there. */
export function build(ctx) {
	const { net, chunkAt, onRoad, band, centre, strip, width, put, add: _a, roadY, R2, R3, signals, V3, solid, stAt } = ctx;
	void _a; void strip;
	const UP = [0, 1, 0], KERB = 0.15;
	// Paints a convex shape given in [forward, right] from a place on an edge.
	const shape = (e, s, o, dir, parts, mat = 'paint_white', scale = 1) => {
		const g = dir === 0 ? 1 : -1, S = chunkAt(e.path.at(s)).kit.get(mat), lo = e.st[0].s, hi = e.st[e.st.length - 1].s;
		for (const q of parts) flatPoly(S, q.map(([f, r]) => onRoad(e, clamp(s + g * f * scale, lo, hi), g * (o + r * scale), 0.015)), e.age);
	};
	const flatPoly = (S, P, age) => {
		const area = P.reduce((t, p, i) => { const q = P[(i + 1) % P.length]; return t + p[0] * q[2] - q[0] * p[2]; }, 0);
		const v = (area > 0 ? P : P.slice().reverse()).map((p) => S.vert(p, UP, [p[0], p[2]], [age, 0]));
		for (let i = 1; i < v.length - 1; i++) S.tri(v[0], v[i], v[i + 1]);
	};
	// The pavement of a junction is a fan: its height anywhere, from the triangles it was made of.
	const nodeY = (n, p) => {
		for (const [a, b, c] of n.fan || []) {
			const d = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2]);
			if (Math.abs(d) < 1e-9) continue;
			const u = ((b[2] - c[2]) * (p[0] - c[0]) + (c[0] - b[0]) * (p[1] - c[2])) / d, v = ((c[2] - a[2]) * (p[0] - c[0]) + (a[0] - c[0]) * (p[1] - c[2])) / d;
			if (u > -1e-3 && v > -1e-3 && u + v < 1.001) return a[1] * u + b[1] * v + c[1] * (1 - u - v);
		}
		return roadY(p) + 0.03;
	};
	const onNode = (n, pts, mat, age, up = 0.015) => flatPoly(chunkAt(n.p).kit.get(mat), pts.map((p) => V3(p, nodeY(n, p) + up)), age);
	// A strip across a junction between offsets a and b from the line p-q, from t0 to t1 metres along it.
	const across = (n, p, q, a, b, t0, t1, mat, age, up) => { const d = norm(sub(q, p)), r = right(d), at = (t, o) => add(add(p, mul(d, t)), mul(r, o)); onNode(n, [at(t0, a), at(t0, b), at(t1, b), at(t1, a)], mat, age, up); };
	const label = (p, y, f, t) => chunkAt(p).labels.push({ k: 'bike', t, p: [p[0], y, p[1]].map(R2), f: f.map(R3) });
	const taken = (p, r) => (chunkAt(p).sigs || []).some((s) => dist(s, p) < r);
	const post = (e, s, side, f, list, back = 0.62) => {
		// A sign on its own post behind the kerb, clear of the signal's poles.
		for (const t of [0, 1.4, -1.4, 2.8, -2.8, 4.2]) {
			const q = clamp(s + t, e.st[0].s, e.st[e.st.length - 1].s), p = add(e.path.at(q), mul(right(e.path.dir(q)), side * (width(e, q, side) + back)));
			if (taken(p, 1.1) || (e.drives || []).some((d) => d.side === side && Math.abs(d.s - q) < d.hw + 0.8)) continue;
			// Nor in a crosswalk, where its ramp is.
			if (e.ends.some((E, i) => E.xw && (i ? e.len - q : q) > E.xw[0] - 0.1 && (i ? e.len - q : q) < E.xw[1] + 0.1)) continue;
			const y = roadY(p) + (e.rural ? 0 : KERB);
			put('sign_post', p, y, f);
			(chunkAt(p).sigs ||= []).push(p);
			for (const [t2, h] of list) label(p, y + h, f, t2);
			return p;
		}
		return null;
	};
	const count = {};
	const tally = (k, n = 1) => { count[k] = (count[k] || 0) + n; };

	for (const e of net.edges) {
		const b = e.bike;
		if (!b) continue;
		tally(b.kind + ' km', e.len / 1000);
		const lo = e.st[0].s, hi = e.st[e.st.length - 1].s, E = e.ends;
		const from = (end) => (E[end].xw ? E[end].xw[1] + 0.6 : (E[end].cut || 0) + 0.3), sA = from(0), sB = e.len - from(1);
		for (const dir of [0, 1]) {
			const g = dir === 0 ? 1 : -1, sg = sideOf(e, dir) * g, F = E[dir === 0 ? 0 : 1], Z = E[dir === 0 ? 1 : 0], nZ = net.nodes[dir === 0 ? e.b : e.a];
			// d metres from the end the rider is bound for, and from the one they came from.
			const toEnd = (d) => (dir === 0 ? e.len - d : d), fromStart = (d) => (dir === 0 ? d : e.len - d);
			const mid = (s) => { const [p, q] = rideLane(ctx, e, s, dir); return sg * (p + q) / 2; };
			const span = (d0, d1, a, c, mat, up) => { const x = toEnd(d0), y = toEnd(d1); band(e, Math.min(x, y), Math.max(x, y), a, c, mat, up); };
			const first = from(dir === 0 ? 0 : 1) + 3, last = from(dir === 0 ? 1 : 0);
			if (b.kind === 'shared') {
				for (let d = first + 8; d < e.len - last - 12; d += 58) { const s = fromStart(d); shape(e, s, mid(s), dir, SYMBOL); shape(e, fromStart(d + 1.95), mid(s), dir, CHEVRON); tally('shared marks'); }
				continue;
			}
			const marks = [first + 1];
			for (let d = first + 105; d < e.len - last - 40; d += 105) marks.push(d);
			const ok = (d) => b.kind !== 'path' || extra(e, fromStart(d), b.side) > MEDIAN + PATH - 0.05;
			for (const d of marks) if (d + 6 < e.len - last && ok(d) && ok(d + 6)) { const s = fromStart(d); shape(e, s, mid(s), dir, SYMBOL); shape(e, fromStart(d + 3.66), mid(fromStart(d + 3.66)), dir, ARROW, 'paint_white', 1); tally('symbols'); }
			const stops = Z.stop > 0, sig = nZ.ctl === 'signal';
			if (b.kind !== 'path') {
				// Its lines: solid, then dotted where cars cross to turn right.
				const T = (s) => centre(e, s) + e.sec.n * e.sec.w, edge = (o, w) => [(s) => (g > 0 ? T(s) + o - w / 2 : -T(s) - o - w / 2), (s) => (g > 0 ? T(s) + o + w / 2 : -T(s) - o + w / 2)];
				const turns = Z.leg?.moves?.R !== undefined, end = stops ? Z.stop : last - 0.3, dots = b.kind !== 'protected' && turns ? Math.min(20, e.len * 0.25) : 0;
				const K = (o) => [(s) => { const k = width(e, s, g) - o; return g > 0 ? k - 0.06 : -k - 0.06; }, (s) => { const k = width(e, s, g) - o; return g > 0 ? k + 0.06 : -k + 0.06; }];
				const lines = b.kind === 'lane' ? [edge(0, 0.13)] : b.kind === 'buffered' ? [edge(0, 0.1), edge(BUFFER, 0.13)] : [K(KERB_LANE + POSTS), K(KERB_LANE)];
				const start = e.len - (from(dir === 0 ? 0 : 1) - 0.2);
				for (const [p, q] of lines) {
					span(end + dots, start, p, q);
					for (let d = end + 0.3; d < end + dots - 0.6; d += 2.44) span(d, d + 0.61, p, q);
				}
				if (b.kind !== 'lane') {
					// Hatching, leaning away from the traffic, and posts where nobody turns in.
					const wide = b.kind === 'buffered' ? BUFFER : POSTS, O = (s) => (b.kind === 'buffered' ? T(s) : width(e, s, g) - KERB_LANE - POSTS);
					const drive = (s) => (e.drives || []).some((d) => d.side === g && Math.abs(d.s - s) < d.hw + 1.8);
					for (let d = first; d < e.len - end - dots - 1; d += 6) {
						const s = fromStart(d);
						shape(e, s, O(s), dir, [line([0, 0.08], [wide * 0.9, wide - 0.08], 0.13)]);
						const t = fromStart(d + 3);
						if (b.kind === 'protected' && d + 3 < e.len - end - 1 && !drive(t)) { const q = onRoad(e, t, g * (O(t) + wide / 2)); put('bike_post', [q[0], q[2]], q[1], e.path.dir(t)); tally('posts'); }
					}
				}
				if (Z.box) {
					// The box: green, inside its own lines, clear of the crosswalk.
					const x1 = Z.xw[1], left = (s) => (Z.lanes[0].left ? centre(e, s) : Math.max(centre(e, s), 0.1) + 0.12), rgt = (s) => width(e, s, g) - 0.12, q = (a, c, d0, d1, m, up) => span(d0, d1, g > 0 ? a : (s) => -c(s), g > 0 ? c : (s) => -a(s), m, up);
					q(left, rgt, x1 + 0.6, Z.stop, 'paint_green', 0.009);
					q(left, rgt, x1 + 0.6, x1 + 0.9);
					for (const [a, c] of [[left, (s) => left(s) + 0.12], [(s) => rgt(s) - 0.12, rgt]]) q(a, c, x1 + 0.6, Z.stop);
					const s = toEnd(Z.stop - 0.6), o = g * 0 + (left(s) + rgt(s) - LANE) / 2;
					shape(e, s, o, dir, SYMBOL, 'paint_white', 1.25);
					q((s2) => width(e, s2, g) - LANE + 0.05, (s2) => width(e, s2, g) - 0.12, Z.stop, Z.stop + 9, 'paint_green', 0.009);
					post(e, toEnd(Z.stop), g, mul(e.path.dir(toEnd(Z.stop)), -g), [['R10-6a', 2.53], ['XBIKE', 1.99]]);
					post(e, toEnd(x1 + 1.6), g, mul(e.path.dir(toEnd(x1)), -g), [['NTOR', 2.53]]);
					tally('boxes');
				}
			} else {
				if (stops && b.open[dir === 0 ? 1 : 0] && sig) span(Z.stop, Z.stop + 0.3, (s) => { const [p, q] = rideLane(ctx, e, s, dir); return b.side > 0 ? p + 0.1 : -q + 0.1; }, (s) => { const [p, q] = rideLane(ctx, e, s, dir); return b.side > 0 ? q - 0.1 : -p - 0.1; });
			}
			// Where the signal must see the rider: the symbol to wait on, and what it says.
			const ap = sig ? signals[nZ.sig].approaches.find((q) => net.nodes[signals[nZ.sig].node].legs[q.leg].e === e && net.nodes[signals[nZ.sig].node].legs[q.leg].end === (dir === 0 ? 1 : 0)) : null;
			if (ap && b.kind !== 'path' && ap.phase % 4 === 0) {
				const d = (Z.box ? Z.xw[1] + 0.9 : Z.stop + 0.7) + 1.35, s = toEnd(d), o = mid(s);
				shape(e, s, o, dir, [...SYMBOL.map((q) => q.map(([f, r]) => [f * 0.585 + 0.2, r * 0.75])), line([0, 0], [0.15, 0], 0.06), line([1.32, 0], [1.47, 0], 0.06)]);
				post(e, toEnd(d - 0.5), g, mul(e.path.dir(s), -g), [['R10-22', 2.38]], 0.5);
				ap.detectSymbol = true;
				tally('detector symbols');
			}
			if (ap && ap.ntor && !Z.box) post(e, toEnd(Z.stop + 0.6), g, mul(e.path.dir(toEnd(Z.stop)), -g), [['NTOR', 2.53]]);
			// BIKE LANE at the start, and again along a long street.
			if (e.len > 70 && ok(first + 8)) for (const d of e.len > 330 ? [first + 7, e.len / 2 + 9] : [first + 7]) if (b.kind !== 'path' || dir === (b.side > 0 ? 0 : 1)) post(e, fromStart(d), sideOf(e, dir), mul(e.path.dir(fromStart(d)), -g), [['R3-17', 2.4]]);
			void F; void lo; void hi;
		}
		if (b.kind === 'path') path(e, sA, sB);
	}

	/** The two-way path: a kerbed median beside the cars, a yellow line down the middle. */
	function path(e, sA, sB) {
		const b = e.bike, g = b.side, K = (s) => width(e, s, g), full = (s) => extra(e, s, g) > MEDIAN + PATH - 0.05;
		const both = (a, c) => (g > 0 ? [a, c] : [(s) => -c(s), (s) => -a(s)]);
		for (let s = sA + 1; s < sB - 1.5; s += 3.6) if (full(s)) band(e, s, s + 1.2, ...both((q) => K(q) - PATH / 2 - 0.05, (q) => K(q) - PATH / 2 + 0.05), 'paint_yellow');
		band(e, sA, sB, ...both((s) => K(s) - PATH * Math.min(1, extra(e, s, g) / (MEDIAN + PATH)) - 0.02, (s) => K(s) - PATH * Math.min(1, extra(e, s, g) / (MEDIAN + PATH)) + 0.1));
		const a = b.open[0] ? sA + 1.6 : (e.ends[0].cut || 0) + 27, z = b.open[1] ? sB - 1.6 : e.len - (e.ends[1].cut || 0) - 27;
		if (z - a < 6) return;
		const cuts = [a, ...e.st.map((q) => q.s).filter((s) => s > a + 0.4 && s < z - 0.4), z];
		const row = (s) => { const i = K(s) - PATH - 0.12, o = i - 0.62, G = (x, up) => onRoad(e, s, g * x, up); return [G(o, -0.02), G(o, KERB), G(o + 0.14, KERB), G(i - 0.14, KERB), G(i, KERB), G(i, -0.02)]; };
		for (let k = 0; k < cuts.length - 1; k++) {
			const P = row(cuts[k]), Q = row(cuts[k + 1]), c = chunkAt(e.path.at((cuts[k] + cuts[k + 1]) / 2)), r = mul(right(e.path.dir(cuts[k])), g);
			const quad = (S, p0, p1, q1, q0, n, u) => { const w = g > 0 ? [p0, q0, q1, p1] : [p1, q1, q0, p0]; S.quad(w[0], w[1], w[2], w[3], w.map((v) => [v[0], v[2]]), u, n); solid(c, w[0], w[1], w[2]); solid(c, w[0], w[2], w[3]); };
			quad(c.kit.get('kerb'), P[0], P[1], Q[1], Q[0], [-r[0], 0.05, -r[1]], [0, 0]);
			quad(c.kit.get('kerb'), P[1], P[2], Q[2], Q[1], UP, [1, 0]);
			quad(c.kit.get('concrete'), P[2], P[3], Q[3], Q[2], UP, [0.2, 0]);
			quad(c.kit.get('kerb'), P[3], P[4], Q[4], Q[3], UP, [1, 0]);
			quad(c.kit.get('kerb'), P[4], P[5], Q[5], Q[4], [r[0], 0.05, r[1]], [0, 0]);
		}
		for (const [s, t] of [[a, -1], [z, 1]]) {
			// Its nose, and a post a plow can see.
			const P = row(s), c = chunkAt(e.path.at(s)), d = mul(e.path.dir(s), t), S = c.kit.get('kerb');
			const w = (g > 0) === (t > 0) ? [P[0], P[5], P[4], P[1]] : [P[5], P[0], P[1], P[4]];
			S.quad(w[0], w[1], w[2], w[3], w.map((v) => [v[0], v[1]]), [0, 0], [d[0], 0.05, d[1]]);
			const q = onRoad(e, s - t * 0.5, g * (K(s) - PATH - 0.43), KERB);
			put('bike_post', [q[0], q[2]], q[1], d);
		}
		tally('median km', (z - a) / 1000);
	}

	// ---------------------------------------------------------------- across the junctions
	for (const n of net.nodes) {
		if (['gate', 'bulb'].includes(n.ctl) || !n.fan) continue;
		const age = n.legs.reduce((m, l) => Math.min(m, l.e.age), 1);
		for (const l of n.legs) {
			const e = l.e;
			if (!l.in || !e.bike || e.bike.kind === 'shared') continue;
			const T = l.moves.T ?? (n.legs.length === 2 ? n.legs.findIndex((q) => q !== l) : undefined), o = T === undefined ? null : n.legs[T];
			if (!o || o.e.bike?.kind === 'shared' || !o.e.bike || (e.bike.kind === 'path') !== (o.e.bike.kind === 'path')) continue;
			const at = (q, dir) => { const s = q.end === 0 ? q.e.st[0].s : q.e.st[q.e.st.length - 1].s, [i, u] = rideLane(ctx, q.e, s, dir), g = sideOf(q.e, dir); return [i, u].map((v) => add(q.e.path.at(s), mul(right(q.e.path.dir(s)), g * v))); };
			const A = at(l, l.dirIn), B = at(o, o.dirOut);
			if (e.bike.kind === 'path') {
				if (!e.bike.open[l.end] || !o.e.bike.open[o.end]) continue;
				// Nothing crosses it here but people on foot: solid lines carry on, with posts by the cars.
				const inner = l.dirIn === (e.bike.side > 0 ? 0 : 1) ? 0 : 1, L = dist(A[0], B[0]);
				if (inner === 0) for (let t = 1; t < L - 1.5; t += 3.6) across(n, A[0], B[0], -0.05, 0.05, t, t + 1.2, 'paint_yellow', age);
				else {
					for (let t = 0; t < L; t += 2) across(n, A[1], B[1], -0.06, 0.06, t, Math.min(L, t + 2), 'paint_white', age);
					if (n.legs.length > 2) for (let t = 1.5; t < L - 1; t += 3) { const d = norm(sub(B[1], A[1])), p = add(add(A[1], mul(d, t)), mul(right(d), 0.45)); put('bike_post', p, nodeY(n, p), d); tally('posts'); }
				}
				continue;
			}
			const L = Math.min(dist(A[0], B[0]), dist(A[1], B[1])), cross = l.moves.R !== undefined || n.ctl === 'signal';
			if (L < 2 || n.legs.length === 2) continue;
			const d = norm(sub(mix(B[0], B[1], 0.5), mix(A[0], A[1], 0.5))), lat = (p, q) => dist(p, q);
			void d;
			const w0 = lat(A[0], A[1]), w1 = lat(B[0], B[1]), a0 = mix(A[0], A[1], 0.5), b0 = mix(B[0], B[1], 0.5), M = dist(a0, b0);
			for (let t = 0.4; t < M - 0.6; t += 1.52) {
				const w = lerp(w0, w1, t / M) / 2 - 0.05;
				if (cross) across(n, a0, b0, -w, w, t, t + 0.61, 'paint_green', age, 0.009);
				for (const k of [-1, 1]) if (k < 0 || cross) across(n, a0, b0, k * w - 0.07, k * w + 0.07, t, t + 0.61, 'paint_white', age);
			}
			if (cross) tally('green crossings');
		}
	}
	for (const s of signals) for (const q of s.stages || []) {
		// A two-stage box: turn across, wait here, and go on with the other street.
		const n = net.nodes[s.node], l = n.legs[q.leg], age = l.e.age;
		const P = (d, o) => onLeg(l, d, o), y = (p) => V3(p, nodeY(n, p) + 0.015), [d0, d1] = q.d, [o0, o1] = q.o;
		const S = (m) => chunkAt(n.p).kit.get(m), quad = (a, b2, c, e2, m, up = 0) => flatPoly(S(m), [P(a, c), P(a, e2), P(b2, e2), P(b2, c)].map(y).map((v) => [v[0], v[1] + up, v[2]]), age);
		quad(d0, d1, o0, o1, 'paint_green', -0.006);
		for (const [a, b2, c, e2] of [[d0, d0 + 0.12, o0, o1], [d1 - 0.12, d1, o0, o1], [d0, d1, o0, o0 + 0.12], [d0, d1, o1 - 0.12, o1]]) quad(a, b2, c, e2, 'paint_white');
		const mid = (o0 + o1) / 2;
		for (const part of SYMBOL) flatPoly(S('paint_white'), part.map(([f, r]) => y(P(d1 - 0.2 - f * 0.92, mid + 0.62 - r * 0.95))), age);
		for (const part of ARROW) flatPoly(S('paint_white'), part.map(([f, r]) => y(P(d1 - 0.25 - f * 0.85, mid - 0.75 - r))), age);
		tally('two-stage boxes');
	}
	for (const s of signals) if (s.bike) tally('bicycle signals');
	return count;
}

/** The kerb ramps where the path climbs to the sidewalk before a junction it does not cross. */
export function ramps(net, drops) {
	for (const e of net.edges) if (e.bike?.kind === 'path') for (const end of [0, 1]) if (!e.bike.open[end] && !e.rural) {
		const d = (e.ends[end].cut || 0) + 19;
		if (d > e.len / 2) continue;
		const s = end === 0 ? d : e.len - d, hw = 4.2;
		(e.drives ||= []).push({ s, side: e.bike.side, hw, mat: 'concrete', ramp: true });
		if (!drops.has(e.id)) drops.set(e.id, []);
		drops.get(e.id).push([e.bike.side, s - hw, s + hw]);
	}
}

/** The lines riders follow, for the game: one each way, ending where they would wait. */
export function tracks(ctx, e) {
	if (!e.bike) return undefined;
	const { net, onRoad, width, signals, R2 } = ctx, b = e.bike, t = [], cross = [];
	for (const dir of [0, 1]) {
		const F = e.ends[dir === 0 ? 0 : 1], Z = e.ends[dir === 0 ? 1 : 0], nZ = net.nodes[dir === 0 ? e.b : e.a], g = sideOf(e, dir);
		const open = (end) => b.kind !== 'path' || b.open[end], oF = open(dir === 0 ? 0 : 1), oZ = open(dir === 0 ? 1 : 0);
		const land = (E) => (E.xw ? (E.xw[0] + E.xw[1]) / 2 : E.cut || 0);
		const a = oF ? F.cut || 0 : land(F), z = !oZ ? land(Z) : Math.max((Z.box ? Z.xw[1] + 1.3 : Z.stop || 0) + 0.3, Z.cut || 0), pts = [];
		const n = Math.max(2, Math.ceil((e.len - a - z) / 5));
		for (let i = 0; i <= n; i++) {
			const d = a + (e.len - a - z) * i / n, s = clamp(dir === 0 ? d : e.len - d, e.st[0].s, e.st[e.st.length - 1].s);
			let [p, q] = rideLane(ctx, e, s, dir), o = (p + q) / 2, up = 0;
			if (b.kind === 'lane') o += 0.1;
			if (b.kind === 'path') {
				// Up the ramp and along the sidewalk by the junctions it does not cross.
				const w = width(e, s, b.side) + 0.15 + e.sec.verge + e.sec.walk / 2, k = clamp((MEDIAN + PATH - extra(e, s, b.side)) / (MEDIAN + PATH) * 1.3, 0, 1);
				const keep = o - width(e, s, b.side) + (dir === (b.side > 0 ? 0 : 1) ? 0.35 : -0.35);
				o = lerp(o, w + clamp(keep, -0.4, 0.4), k); up = clamp((o - width(e, s, b.side)) / 1.2, 0, 1) * 0.18;
			}
			const v = onRoad(e, s, g * o, up);
			pts.push(R2(v[0]), R2(v[1]), R2(v[2]));
		}
		t.push(pts);
		// Where the path stops short, riders use the crosswalk of the street that leaves on its side.
		let c = -1;
		if (!oZ && nZ.ctl === 'signal') {
			const w = mul(right(e.path.dir(dir === 0 ? e.len - 1 : 1)), b.side), S = signals[nZ.sig];
			c = S.crosswalks.findIndex((q) => dot(nZ.legs[q.leg].d, w) > 0.35);
		}
		cross.push(c);
	}
	return { k: b.kind, side: b.side || 0, t, cross };
}
