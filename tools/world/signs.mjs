// The signs beside the streets and the lines on them, planned and then held against the MUTCD, 11th
// Edition, Parts 2, 3 and 8: STOP signs, speed limits, grade crossings, bus lanes. `must` is a Standard and
// stops the build before anything is written; `should` is Guidance. Signals are in mutcd.mjs.
import fs from 'node:fs';
import { add, sub, mul, right, dot, clamp, norm, hash2 } from './util.mjs';
import { width, centre } from './network.mjs';
import { packOf, checkStreets } from './rules.mjs';
import { planDivided, checkDivided } from './divided.mjs';
import * as schools from './schools.mjs';
import * as midblock from './midblock.mjs';

const FT = 0.3048, IN = 0.0254;

/** Widths of the lines in metres (3A.04, 3B.19): every painter takes them from here. */
export const LINE = { normal: 0.11, wide: 0.22, dash: [3.05, 12.2], dots: [0.91, 3.66], stop: 0.6, stopSign: 0.4, letters: 2.4, yield: { base: 0.45, gap: 0.22 } };

/** Inches across and high, and how far up the middle hangs when its bottom has to be 7 ft up (2A.15). */
const plate = (w, h, up) => ({ w: w * IN, h: h * IN, up });
export const SIGNS = {
	'R1-1': plate(30, 30, 2.56), 'R1-1 36': plate(36, 36, 2.62), 'R1-3P': plate(18, 6, 0),
	'R2-1': plate(24, 30, 2.53), 'R2-1 36': plate(30, 36, 2.6),
	'R3-11': plate(30, 42, 2.68), 'R3-12g': plate(30, 36, 2.6), 'R3-17': plate(24, 18, 2.4),
	'R10-6a': plate(24, 30, 2.53), 'R3-7bP': plate(24, 12, 1.99), 'R10-11': plate(24, 30, 2.53), 'R10-22': plate(12, 18, 2.38), 'R10-40a': plate(12, 21, 2.85),
	// At a crossing without lights: the crossbuck, and under it YIELD, larger where there are more lanes. A street that dips through a wash.
	'R15-1': plate(48, 9, 3.62), 'R1-2': plate(30, 26, 2.5), 'R1-2 36': plate(36, 31, 2.55), 'W8-18': plate(36 * Math.SQRT2, 36 * Math.SQRT2, 2.82),
	'W10-1': plate(36, 36, 2.72), 'W10-2': plate(36 * Math.SQRT2, 36 * Math.SQRT2, 2.82),
	'R3-2': plate(24, 24, 2.45), 'R3-2 36': plate(36, 36, 2.6), 'R3-27': plate(24, 24, 2.45), 'R3-27 36': plate(36, 36, 2.6),
	'R4-7': plate(24, 30, 2.53), 'R4-7c': plate(18, 30, 2.53), 'R6-1': plate(36, 12, 2.3), 'R6-1 48': plate(48, 18, 2.38),
	// Four feet up, which leaves room for a sign over it.
	'OM3-L': plate(12, 36, 1.68),
	bus: plate(18, 26, 2.48),
	// Schools (Table 7B-1): how high these hang depends on what else is on the post, see schools.mjs.
	...Object.fromEntries(Object.entries(schools.SIZES).flatMap(([c, s]) => s.map(([w, h], i) => [i ? `${c} ${w}` : c, plate(w * (c === 'S4-5' ? Math.SQRT2 : 1), h * (c === 'S4-5' ? Math.SQRT2 : 1), 0)])).filter(([c]) => c !== 'R2-1' && c !== 'R2-1 36')),
};
/** Table 2C-3, for a place where one may have to stop: feet of warning by speed. */
export const AHEAD = { 20: 115, 25: 155, 30: 200, 35: 250, 40: 305, 45: 360, 50: 425, 55: 495 };
/** From the middle of the track to the stop line, the gate, and the nearest rail. */
export const TRACK = { stop: 7.7, gate: 4.8, rail: 0.72, buck: 5.4 };
/** The X and its letters on the pavement: half its length, and half that of the lines round it. */
export const RXR = { x: 3, lines: 7.6 };

/** The faces the game has, and what each is called there. */
const FACES = JSON.parse(fs.readFileSync(new URL('../../game/data/signs.json', import.meta.url))).faces;
export const faceOf = ({ code, text, e, dir = 1, zone, role, arrow }) => {
	const [c, wide] = code.split(' ');
	if (c === 'R2-1') return `R2-1:${text ?? e?.sec.mph}${wide ? ` ${zone && role === 'limit' ? 48 : wide}` : ''}`;
	if (c === 'S5-1' || c === 'S4-5') return `${c}:${text}`;
	if (['S5-3', 'S4-3P', 'W16-9P'].includes(c)) return wide ? code : c;
	if (c === 'W11-2') return 'W11-2 lime';
	if (c === 'W16-7P') return `W16-7P:${arrow}`;
	if (c === 'R6-1') return `R6-1:${dir < 0 ? 'L' : 'R'}${wide || ''}`;
	return { 'R3-11': 'R3-11g', 'R10-11': 'R10-11a', 'R15-1': 'R15-1:RAILROAD', 'W10-2': 'W10-2:R' }[c] || c;
};
/** Table 2G-1, for a conventional road. */
const LANE_SIGNS = { 'R3-11': [30, 42], 'R3-12c': [30, 42], 'R3-12g': [30, 36] };

const legOf = (net, e, end) => net.nodes[end === 0 ? e.a : e.b].legs.find((l) => l.e === e && l.end === end);
const lanesIn = (l) => Math.max(l.e.sec.n, (l.e.ends[l.end].lanes || []).length);
/** Finds the way the traffic goes that has a sign beside it: that of the nearest lane along the sign's line of sight, or null. */
function traffic(lanes) {
	const SIZE = 40, cells = new Map(), each = (a, b, use) => {
		for (let i = Math.floor((Math.min(a[0], b[0]) - 25) / SIZE); i <= Math.floor((Math.max(a[0], b[0]) + 25) / SIZE); i++) for (let j = Math.floor((Math.min(a[1], b[1]) - 25) / SIZE); j <= Math.floor((Math.max(a[1], b[1]) + 25) / SIZE); j++) use(`${i},${j}`);
	};
	for (const L of lanes) for (let i = 1; i < L.pts.length; i++) {
		const a = L.pts[i - 1], b = L.pts[i], v = sub(b, a), len = Math.hypot(...v);
		if (len > 0.01) each(a, b, (k) => { if (!cells.has(k)) cells.set(k, []); cells.get(k).push([a, mul(v, 1 / len), len]); });
	}
	return (p, f) => {
		let way = null, far = 12;
		// A sign at the stop line stands a little past the end of its lane.
		for (const [a, d, len] of cells.get(`${Math.floor(p[0] / SIZE)},${Math.floor(p[1] / SIZE)}`) || []) {
			const v = sub(p, a), s = dot(v, d), o = Math.abs(dot(v, right(d)));
			if (s > -12 && s < len + 12 && o < far && Math.abs(dot(d, f)) > 0.7) { far = o; way = d; }
		}
		return way;
	};
}
/** The street that goes straight on into this end of `e`, or null: a driver on it sees no change but the number. */
const before = (net, e, end) => {
	const n = net.nodes[end === 0 ? e.a : e.b], l = legOf(net, e, end);
	const o = n.legs.filter((q) => q !== l && q.in && dot(q.d, l.d) < -0.81).sort((a, b) => dot(a.d, l.d) - dot(b.d, l.d))[0];
	return o ? o.e : null;
};
/** Local streets, and half of the small ones downtown, have no line down the middle. */
export const marked = (e, chance) => !(e.cls === 'local' || e.cls === 'alley' || (e.cls === 'side' && chance < 0.5));

/**
 * Where each sign goes. `taken(p, r)` says whether a post stands there already, `keep(p)` takes the place.
 * `open(sign)` says whether its drivers can see it from there. Each is { code, e, s, side, p, f, y, up, w, h, off, text }, `f` the way its face looks, `up` its middle.
 */
export function plan({ net, crossings, waters = [], zones = [], walks = [], roadY, isBridge, taken, keep, KERB, open = () => true, log = () => {} }) {
	const signs = [];
	/** Two feet clear of the kerb, one where the sidewalk begins at it; 12 ft from the lane where there is none. */
	const offset = (e, s, side, w) => {
		if (e.rural) return Math.max(0.6, centre(e, s) + e.sec.n * e.sec.w + 12.05 * FT - width(e, s, side)) + w / 2;
		return (e.sec.verge > 1 ? 2 : 1.05) * FT + w / 2;
	};
	const put = (code, e, s, side, facing, { or, ...more } = {}) => {
		let first = null, shown = false;
		const z = more.wide ? { ...SIGNS[code], w: more.wide } : SIGNS[code], lo = e.st ? e.st[0].s : 0.5, hi = e.st ? e.st[e.st.length - 1].s : e.len - 0.5;
		for (const t of more.exact ? [0] : more.close ? [0, 0.6, 1.2, 1.8, 2.4, 3, 3.6, 4.5, 5.5, -0.6, -1.2, -1.8] : more.fixed ? [0, 0.6, 1.2, -0.3, 1.8, 2.4, 3, 3.6] : [0, 2, -2, 4, -4, 7, -7, 11, -11, 15, 20]) {
			const q = clamp(s + t * facing, lo, hi), off = more.off ?? offset(e, q, side, z.w), p = add(e.path.at(q), mul(right(e.path.dir(q)), side * (width(e, q, side) + off)));
			if (taken(p, 0.9) || (e.drives || []).some((d) => d.side === side && Math.abs(d.s - q) < d.hw + 0.6)) continue;
			if (isBridge(p) || (!more.rail && e.rail && Math.abs(q - e.rail.s) < 9)) continue;
			// Not in front of the signs of a crossing.
			if (!more.close && signs.some((k) => k.cross && k.e === e && Math.abs(k.s - q) < 14)) continue;
			const sign = { code, e, s: q, side, p, f: mul(e.path.dir(q), facing), y: roadY(p) + (e.rural ? 0 : KERB), up: z.up, w: z.w, h: z.h, off, text: '', ...more };
			first ||= sign;
			// One at a corner is moved along until nothing hides it.
			shown = !more.close || open(sign, signs);
			if (shown) { first = sign; break; }
		}
		if (!shown) {
			// Nowhere there: then where else it may stand, if they see it there.
			const other = or?.();
			if (other || more.sure) return other || null;
		}
		if (first) { keep(first.p); signs.push(first); }
		return first;
	};

	// STOP on the right, in advance of the crosswalk; ALL WAY under it where every street stops.
	for (const n of net.nodes) if (n.ctl === 'stop' && n.legs.length > 2) for (const l of n.legs) {
		// Out of an alley one stops before the sidewalk as out of a driveway, without a sign.
		if (!l.stops || !l.in || l.e.cls === 'alley') continue;
		const E = l.e.ends[l.end], out = l.end === 0 ? 1 : -1, s = l.end === 0 ? E.stop + 0.2 : l.e.len - E.stop - 0.2;
		const q = put(lanesIn(l) > 1 ? 'R1-1 36' : 'R1-1', l.e, s, -out, out, { fixed: true, node: n, leg: l, rail: true });
		if (!q || !n.legs.every((k) => k.stops || !k.in)) continue;
		// Where the sign hangs over a sidewalk the pair goes up, so that the lower one clears it too.
		if (!(l.e.sec.verge > 1) && l.e.sec.walk > 0) q.up += 0.18;
		signs.push({ ...q, code: 'R1-3P', up: q.up - q.h / 2 - 0.02 - SIGNS['R1-3P'].h / 2, w: SIGNS['R1-3P'].w, h: SIGNS['R1-3P'].h, under: true });
	}

	planDivided({ net, SIGNS, signs, roadY, taken, keep, beside: put, KERB });

	// Schools: a post for each sign and what hangs with it, before the ordinary speed limits, which leave them their places.
	schools.plan({
		zones, signs, SIGNS, ahead: AHEAD, log,
		// A beacon keeps two feet from the curb as the head of a signal does (4D.10), also where a sign may stand nearer.
		put: (e, s, side, facing, wide, reach) => { const q = put('R2-1', e, s, side, facing, { exact: true, wide, off: Math.max(offset(e, s, side, wide), reach ? 2 * FT + reach + 0.004 : 0) }); if (q) { signs.splice(signs.indexOf(q), 1); delete q.exact; delete q.wide; } return q; },
	});

	// Those of crossings in the middle of a block stand already.
	for (const x of walks) signs.push(...x.signs);

	// Speed limits: where the number changes, at the edge of the city, and after each big intersection.
	for (const e of net.edges) {
		if (e.cls === 'ramp' || e.cls === 'alley') continue;
		for (const end of e.oneway ? [0] : [0, 1]) {
			const n = net.nodes[end === 0 ? e.a : e.b], from = before(net, e, end), change = from && from.cls !== 'ramp' && from.sec.mph !== e.sec.mph;
			if (!change && n.ctl !== 'gate' && !(n.ctl === 'signal' && e.arterial && e.len > 90)) continue;
			const E = e.ends[end], d = (E.xw ? E.xw[1] : E.cut || 0) + 3.5 + Math.min(22, e.len * 0.15), dir = end === 0 ? 1 : -1;
			// Inside a school zone nobody is told the ordinary limit again: its end says it. Where the number changes it is said all the same.
			if (!change && schools.within(zones, e, end === 0 ? d : e.len - d, dir)) continue;
			put(e.sec.n > 1 && e.sec.mph > 35 ? 'R2-1 36' : 'R2-1', e, end === 0 ? d : e.len - d, dir, -dir, { text: String(e.sec.mph), end, change });
		}
	}

	// Grade crossings: the round warning ahead of the track, from both ways; and where the next street is
	// nearer than 100 ft to the rail, one on that street that says the track is round the corner.
	for (const x of crossings) {
		const e = x.e;
		x.signs = []; x.marks = [];
		for (const dir of [1, -1]) {
			const end = dir > 0 ? 0 : 1, E = e.ends[end], room = dir > 0 ? x.s : e.len - x.s, l = legOf(net, e, end), n = net.nodes[end === 0 ? e.a : e.b];
			const at = (d) => x.s - dir * d;        // d metres before the track
			const others = n.legs.filter((q) => q.e !== e && Math.abs(dot(q.d, l.d)) < 0.7);
			const side = others.length ? Math.max(...others.map((q) => width(q.e, q.end === 0 ? q.cut : q.e.len - q.cut, 1))) : 0;
			const gap = room - TRACK.rail - side, near = others.length > 0 && gap < 100 * FT;
			// As far ahead as the table asks, or as the block allows.
			// The X stands beside the sign, its lines between the crosswalk and the stop line.
			const want = TRACK.stop + AHEAD[e.sec.mph] * FT, lo = TRACK.stop + LINE.stop + 0.8, hi = room - (E.xw ? E.xw[1] : E.cut || 0) - 0.3;
			const half = Math.min(RXR.lines, (hi - lo) / 2), mark = clamp(want, lo + half, hi - half), d = Math.min(want, mark + RXR.x - 0.5);
			if (half > RXR.x + 0.8) {
				const q = put('W10-1', e, at(d), dir, -dir, { rail: x, want: d, short: d < want - 1 });
				if (q) x.signs.push(q);
				// Where a drive or a pole has pushed the sign along, the X goes with it.
				const off = q && Math.abs(q.s - at(mark)) > RXR.x + 0.5;
				x.marks.push({ dir, s: at(off ? clamp(dir * (x.s - q.s), lo + half, hi - half) : mark), half });
			}
			x.near = (x.near || []).concat([{ dir, gap, near }]);
			if (near) for (const o of others) {
				if (!o.in) continue;
				const w = n.legs.length && o.end === 0 ? 1 : -1, k = AHEAD[o.e.sec.mph] * FT + o.cut, s = o.end === 0 ? Math.min(k, o.e.len - 20) : Math.max(o.e.len - k, 20);
				const q = put('W10-2', o.e, s, -w, w, { rail: x, to: dot(right(mul(o.d, -1)), l.d) > 0 ? 1 : -1 });
				if (q) x.signs.push(q);
			}
		}
	}
	// Without lights or gates a crossbuck stands on the right on both sides of the track, with YIELD on the same post (8B.04).
	for (const x of crossings) if (x.passive) for (const dir of [1, -1]) {
		const code = x.e.sec.n > 1 ? 'R1-2 36' : 'R1-2', q = put('R15-1', x.e, x.s - dir * TRACK.buck, dir, -dir, { fixed: true, rail: x, buck: dir });
		if (q) signs.push({ ...q, code, up: SIGNS[code].up, w: SIGNS[code].w, h: SIGNS[code].h, post: false });
	}
	// A street that goes down through a wash is under water when it rains in the hills (2C.34).
	for (const x of waters) if (x.how === 'dip') for (const dir of [1, -1]) {
		const from = x.w.top + AHEAD[x.e.sec.mph] * FT, room = (dir > 0 ? x.s : x.e.len - x.s) - 12;
		put('W8-18', x.e, x.s - dir * Math.min(from, Math.max(room, x.w.half + 4)), dir, -dir, { flood: x });
	}
	// Whoever puts one up turns it a little to the lane it is for: by eye, and no two alike. So little that it is still at
	// right angles to the street for all who come along it (2A.17), and for nobody else.
	for (const q of signs) if (q.side && !q.toward && !q.nose) {
		const by = Math.tan((1.5 + 3 * hash2(Math.round(q.p[0] * 10), Math.round(q.p[1] * 10), 17)) * Math.PI / 180);
		q.f = norm(add(q.f, mul(right(q.e.path.dir(q.s)), -q.side * by)));
	}
	const count = {};
	for (const q of signs) count[q.code] = (count[q.code] || 0) + 1;
	log(`signs: ${Object.entries(count).map(([k, v]) => `${v} ${k}`).join(', ')}`);
	return signs;
}

/** Everything the plan, the paint and the lettering put beside the streets, against the manual. */
export function check({ net, crossings, waters = [], zones = [], walks = [], signs, line = LINE, words = [], busLanes = [], unmarked = [], hung = [], pack = packOf() }) {
	const out = [], at = (e) => `${e.name || 'a street'}${e.district ? ` (${e.district})` : ''}`;
	const say = (level, rule, where, text) => out.push({ level, rule, text: `${where}: ${text}` });
	const ft = (v) => (v / FT).toFixed(1);
	const place = (n) => [...new Set(n.legs.map((l) => l.e.name))].slice(0, 2).join(' at ');

	// ------------------------------------------------ every sign: how high it hangs, how far from the lane
	for (const q of [...signs, ...hung]) {
		const low = q.up - q.h / 2, rural = q.e?.rural, mark = q.code.startsWith('OM'), need = mark ? 4 : q.under ? 6 : 7;
		if (low < (rural && !mark ? need - 2 : need) * FT - 0.004) say(mark ? 'should' : 'must', mark ? '2C.70' : '2A.15', q.where || at(q.e), `${q.code} hangs ${ft(low)} ft up`);
		// In a median: a foot from the curb on both sides, whether it stands along it or across it.
		if (q.median !== undefined) {
			const room = (q.median - q.w * Math.abs(dot(q.f, q.e.path.dir(q.s)))) / 2;
			if (room < FT - 0.01) say('should', '2A.16', at(q.e), `${q.code} is ${ft(room)} ft from the curb of the median`);
		}
		if (!q.e || q.off === undefined) continue;
		const clear = q.off - q.w / 2, lane = clear + width(q.e, q.s, q.side) - centre(q.e, q.s) - q.e.sec.n * q.e.sec.w;
		if (rural ? lane < 12 * FT - 0.01 : clear < FT - 0.01) say('should', '2A.16', at(q.e), `${q.code} is ${ft(rural ? lane : clear)} ft from the ${rural ? 'traveled way' : 'curb'}`);
	}

	// ------------------------------------------------ every sign: the face that the book has for its size, not one drawn out
	for (const q of [...signs, ...hung]) {
		if (q.code === 'bus') continue;
		const face = FACES[faceOf(q)], where = q.where || at(q.e);
		if (!face) { say('must', '2A.07', where, `there is no face for ${faceOf(q)}`); continue; }
		const k = q.w / q.h / (face.inches[0] / face.inches[1]);
		if (Math.abs(k - 1) > 0.03) say('must', '2A.07', where, `${q.code} is drawn ${(Math.abs(k - 1) * 100).toFixed(0)}% out of shape`);
		const least = LANE_SIGNS[q.code];
		if (least && (q.w < least[0] * IN - 1e-6 || q.h < least[1] * IN - 1e-6)) say('must', '2G.03', where, `${q.code} is smaller than ${least.join(' by ')} in`);
	}

	// ------------------------------------------------ every sign: its face to those it is for
	for (const q of signs) {
		// Those at a median are for whoever comes out of another street, or round its end: see divided.mjs.
		if (!q.side || q.toward || q.nose) continue;
		if (dot(q.f, mul(q.e.path.dir(q.s), q.side)) > -0.7) say('must', '2A.17', at(q.e), `${q.code} does not face the traffic it is for`);
		else if (dot(q.f, mul(q.e.path.dir(q.s), q.side)) > -Math.cos(10 * Math.PI / 180)) say('should', '2A.17', at(q.e), `${q.code} is turned more than 10 degrees from the traffic it is for`);
	}
	const facing = net.lanes ? traffic(net.lanes) : null;
	for (const q of facing ? hung : []) {
		const d = q.p && facing(q.p, q.f);
		if (d && dot(q.f, d) > -0.7) say('must', '2A.17', q.where, `${q.code} does not face the traffic it is for`);
	}

	// ------------------------------------------------ STOP signs
	for (const n of net.nodes) if (n.ctl === 'stop' && n.legs.length > 2) {
		const all = n.legs.every((l) => l.stops || !l.in);
		for (const l of n.legs) {
			if (!l.stops || !l.in || l.e.cls === 'alley') continue;
			const q = signs.find((k) => k.leg === l && k.code.startsWith('R1-1')), E = l.e.ends[l.end];
			if (!q) { say('must', '2B.18', place(n), `no STOP sign on ${l.e.name}`); continue; }
			const d = l.end === 0 ? q.s : l.e.len - q.s, side = l.end === 0 ? -1 : 1;
			if (q.side !== side) say('must', '2B.18', place(n), 'STOP sign not on the right');
			if (q.w < (lanesIn(l) > 1 ? 36 : 30) * IN - 1e-6) say('must', '2B.03', place(n), 'STOP sign too small for its approach');
			if ((d - l.cut) / FT > 50) say('should', '2B.18', place(n), `STOP sign ${ft(d - l.cut)} ft from the street`);
			if (E.xw && d < E.xw[1]) say('should', '2B.18', place(n), 'STOP sign past the crosswalk');
			if (all && !signs.some((k) => k.leg === l && k.code === 'R1-3P')) say('must', '2B.04', place(n), `no ALL WAY plaque on ${l.e.name}`);
			const to = (E.stop - (E.xw ? E.xw[1] : l.cut)) / FT;
			if (to < 3.999 || (!E.xw && to > 30)) say('should', '3B.19', place(n), `stop line ${to.toFixed(1)} ft before the ${E.xw ? 'crosswalk' : 'street'}`);
			if (E.xw && (E.xw[1] - E.xw[0]) / FT < 6) say('must', '3C.03', place(n), 'crosswalk under 6 ft wide');
		}
	}

	// ------------------------------------------------ speed limits
	for (const e of net.edges) {
		if (e.cls === 'ramp' || e.cls === 'alley') continue;
		if (e.sec.mph % 5) say('must', '2B.21', at(e), `a speed limit of ${e.sec.mph}`);
		for (const end of e.oneway ? [0] : [0, 1]) {
			const n = net.nodes[end === 0 ? e.a : e.b], from = before(net, e, end), q = signs.find((k) => k.e === e && k.end === end && k.code.startsWith('R2-1'));
			if (q && Number(q.text) !== e.sec.mph) say('must', '2B.21', at(e), `sign says ${q.text}, the limit is ${e.sec.mph}`);
			if (q && e.sec.n > 1 && e.sec.mph > 35 && q.w < 30 * IN - 1e-6) say('must', '2B.03', at(e), 'speed limit sign too small for a street with more lanes');
			if (!q && from && from.cls !== 'ramp' && from.sec.mph !== e.sec.mph) say('must', '2B.21', at(e), `no sign where ${from.sec.mph} becomes ${e.sec.mph} at ${place(n)}`);
			else if (!q && n.ctl === 'signal' && e.arterial && e.len > 90 && !schools.within(zones, e, end === 0 ? 30 : e.len - 30, end === 0 ? 1 : -1)) say('should', '2B.21', at(e), `no speed limit after ${place(n)}`);
		}
	}

	// ------------------------------------------------ grade crossings
	for (const x of crossings) {
		const w = `${at(x.e)} at the railroad`;
		for (const dir of [1, -1]) {
			const g = (x.near || []).find((q) => q.dir === dir), q = (x.signs || []).find((k) => k.code === 'W10-1' && k.side === dir), m = (x.marks || []).find((k) => k.dir === dir);
			if (g?.near) {
				if ((x.signs || []).filter((k) => k.code === 'W10-2').length < 1) say('must', '8B.06', w, 'no warning on the street beside the track');
			} else if (!q) say('must', '8B.06', w, 'no advance warning sign');
			if (q) {
				const have = Math.abs(q.s - x.s) - TRACK.stop, want = AHEAD[x.e.sec.mph] * FT;
				if (have < want - 12 && !q.short) say('must', '8B.06', w, `advance warning only ${ft(have)} ft before the stop line`);
				if (m && Math.abs(m.s - q.s) > RXR.x + 0.5) say('should', '8C.02', w, 'the X is not beside its sign');
			}
			if (!m) say('must', '8C.02', w, 'no X and RR on the pavement');
			else if (m.half < RXR.lines - 0.01) say('should', '8C.02', w, `the lines round the X are ${ft(m.half * 2)} ft apart in a short block`);
		}
		if (x.passive) for (const dir of [1, -1]) {
			const mine = signs.filter((k) => k.rail === x && k.buck === dir), buck = mine.find((k) => k.code === 'R15-1'), give = mine.find((k) => k.code.startsWith('R1-2'));
			if (!buck) { say('must', '8B.03', w, 'no crossbuck on an approach'); continue; }
			if (buck.side !== dir) say('must', '8B.04', w, 'crossbuck not on the right');
			if (!give || give.p !== buck.p) say('must', '8B.04', w, 'no YIELD sign on the post of the crossbuck');
			else if (give.w < (x.e.sec.n > 1 ? 36 : 30) * IN - 1e-6) say('must', '2B.03', w, 'YIELD sign too small for its approach');
			if (Math.abs(buck.s - x.s) < TRACK.rail + 1.5) say('should', '8B.03', w, 'crossbuck too near the track');
		}
		if (TRACK.stop - TRACK.rail < 15 * FT) say('should', '8C.03', w, 'stop line under 15 ft from the rail');
		if (!x.passive && Math.abs(TRACK.stop - TRACK.gate - 8 * FT) > 0.65) say('should', '8C.03', w, 'stop line not about 8 ft before the gate');
	}

	// ------------------------------------------------ signals for people in the middle of a block
	for (const n of net.nodes) if (n.crossing && n.legs.length === 2) for (const o of net.nodes) {
		if (o === n || (o.ctl !== 'signal' && !(o.ctl === 'stop' && o.legs.some((l) => l.stops)))) continue;
		const far = Math.hypot(o.p[0] - n.p[0], o.p[1] - n.p[1]) / FT;
		if (o.ctl === 'signal' ? far < 300 : far < 100) say('should', '4D.01', n.crossing, `a signal for people on foot ${far.toFixed(0)} ft from ${place(o)}`);
	}

	// ------------------------------------------------ washes
	for (const x of waters) if (x.how === 'dip') for (const dir of [1, -1]) if (!signs.some((q) => q.flood === x && q.side === dir)) say('should', '2C.34', at(x.e), `nothing warns of water in ${x.w.name}`);

	// ------------------------------------------------ lines and words
	if (line.yield) {
		const { base, gap } = line.yield;
		if (base < 12 * IN - 1e-6 || base > 24 * IN + 1e-6 || gap < 3 * IN - 1e-6 || gap > 12 * IN + 1e-6) say('should', '3B.19', 'every street', 'the triangles of a yield line are not 12 to 24 in wide and 3 to 12 in apart');
	}
	if (line.normal < 4 * IN || line.normal > 6 * IN) say('must', '3A.04', 'every street', `normal lines ${(line.normal / IN).toFixed(1)} in wide`);
	if (line.wide < line.normal * 2 - 1e-6) say('must', '3A.04', 'every street', 'wide lines under twice the normal ones');
	if (line.dash[0] / line.dash[1] < 0.22 || line.dash[0] / line.dash[1] > 0.28) say('should', '3A.04', 'every street', 'broken lines are not one part line to three of gap');
	for (const k of ['stop', 'stopSign']) if (line[k] < 12 * IN || line[k] > 24.01 * IN) say('should', '3B.19', 'every street', `stop lines ${(line[k] / IN).toFixed(0)} in wide`);
	if (line.letters < 6 * FT) say('should', '3B.21', 'every street', 'letters under 6 ft');
	for (const e of unmarked) if (!e.rural && e.vol >= 6000 && 2 * e.sec.n * e.sec.w >= 20 * FT) say('must', '3B.02', at(e), `${Math.round(e.vol)} cars a day and no center line`);
	// Words of one message: the first the nearest, and from four to ten letters' height apart.
	for (const q of words) for (let i = 1; i < q.at.length; i++) {
		const gap = q.at[i] - q.at[i - 1] - line.letters;
		if (gap < 0) say('should', '3B.21', q.where, `${q.text.join(' ')} reads backward`);
		else if (gap < 4 * line.letters - 0.01 || gap > 10 * line.letters) say('should', '3B.20', q.where, `${q.text.join(' ')} ${ft(gap)} ft apart`);
	}

	// ------------------------------------------------ bus lanes
	for (const q of busLanes) {
		if (!q.sign) say('must', '2G.03', at(q.e), 'bus lane without its sign');
		if (!q.word) say('must', '3E.03', at(q.e), 'bus lane without its words');
		if (q.last && !q.ends) say('must', '2G.07', at(q.e), 'no sign where the bus lane ends');
		// R3-12a to 12d have the diamond and the words of a lane for shared cars.
		else if (q.last && q.ends !== 'R3-12g') say('must', '2G.07', at(q.e), `${q.ends} where a bus lane ends, not BUS LANE ENDS`);
	}
	return [...out, ...checkDivided({ net, signs }), ...schools.check({ zones, signs, ahead: AHEAD, pack }), ...midblock.check({ list: walks, net, signs }), ...checkStreets({ net, crossings, signs }, pack)];
}

