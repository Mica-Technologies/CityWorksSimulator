// Pedestrian hybrid beacons, at the widest and fastest of the crossings in the middle of a block (midblock.mjs). Planned
// against the MUTCD, 11th Edition, Chapter 4J: a mast at each end of the crosswalk with an arm over the lanes, two faces and a sign for
// each way, a stop line, a walk signal and a button at both ends, and a cabinet. What is made here goes to world.json as one
// more signal, so the game runs it like all the others.
import { add, mul, dot, sub, right, hash2 } from './util.mjs';
import { width, centre } from './network.mjs';

const FT = 0.3048, IN = 0.0254, r2 = (v) => Math.round(v * 100) / 100, r4 = (v) => Math.round(v * 10000) / 10000;

/** Meters. The stop line is so far ahead of the crosswalk that its first driver still sees the faces over it: 40 ft at least (4D.08). */
export const LINE = { least: 4 * FT, aim: 30 * FT, most: 50 * FT };
/** A driver sees the faces from the stop line no nearer and no farther than this (4D.08). */
export const SEEN = { least: 40 * FT, most: 180 * FT };
/** Nobody parks so near to it (4J.02). */
export const NO_PARKING = { before: 100 * FT, after: 20 * FT };
/** The numbers of their signals begin here, far beyond those of the corners. From 7000 on the numbers belong to flashers and school beacons. */
export const FIRST = 6001;
export const ARM = 6.0;
/** The foot of the lowest lens, and the top of the housing (4D.09): two sections of 14 in. */
const TALL = 2 * 14 * IN;
const OVER = [15 * FT, 25.6 * FT];
const POLE = 0.62 + 2 * FT;
const SIGN = { code: 'R10-23', w: 24 * IN, h: 30 * IN }, HERE = { code: 'R10-6a', w: 24 * IN, h: 30 * IN };
export const SPACE = 8 * FT;

const bound = (h) => (Math.abs(h[0]) > Math.abs(h[1]) ? (h[0] > 0 ? 'eastbound' : 'westbound') : h[1] > 0 ? 'southbound' : 'northbound');
const up10 = (v) => Math.ceil(v * 10 - 0.001) / 10, clamp = (v, a, b) => Math.min(b, Math.max(a, v));

/** Seconds: 1 to react and 10 ft/s2 to stop (4F.17); a second at least with both reds; and the time to walk over at 3.5 ft/s (4I.06). */
export const times = (mph, long) => ({ yellow: clamp(up10(1 + 1.467 * (mph + 7) / 20), 3, 6), red: 1, walk: 7, fdw: Math.ceil(long / FT / 3.5) });

/**
 * Puts the parts of one at the crossing `x`, or says why there is no room. `taken(p, r)`: whether something stands there; `drives`:
 * where cars come over the sidewalk. `seen(sign)`: whether its drivers see that one and all the others.
 */
export function equip(x, { taken, spot, seen = () => true }) {
	const { e, s, wide } = x, n = e.sec.n, masts = [];
	const free = (p, r, at, side) => !taken(p, r) && !(e.drives || []).some((k) => k.side === side && k.cross !== x && Math.abs(k.s - at) < k.hw + r);
	const out = x.ramp + 1.1 + 0.35;
	// To the right of those who come, just beyond the crosswalk: what is in front of the post with the sign on the other side of it.
	for (const dir of [0, 1]) {
		const sgn = dir === 0 ? 1 : -1, at = s + sgn * out, p = spot(e, at, sgn, POLE);
		if (!free(p, 0.7, at, sgn)) return 'no room for a mast';
		const lanes = Array.from({ length: n }, (_, i) => centre(e, at) + (i + 0.5) * e.sec.w), pole = width(e, at, sgn) + POLE;
		// Over each lane, or where there is only one, to both sides of its middle.
		const over = n > 1 ? lanes : [lanes[0] - SPACE / 2, lanes[0] + SPACE / 2];
		masts.push({ dir, at, p, over, len: pole - over[0] + 0.6, pole });
	}
	x.lines = [];
	x.signs = x.signs.filter((q) => q.role !== 'yield');
	for (const dir of [0, 1]) {
		const sgn = dir === 0 ? 1 : -1, back = e.sec.verge + e.sec.walk + 0.45 + HERE.w / 2;
		let found = null;
		for (const t of [LINE.aim, 27 * FT, 33 * FT, 36 * FT, 40 * FT, 45 * FT]) for (const off of [back, 2 * FT + HERE.w / 2]) {
			const at = s - sgn * (wide / 2 + t), p = spot(e, at, sgn, off);
			if (!found && free(p, 0.8, at, sgn) && seen({ ...HERE, dir, s: at, p, side: sgn })) found = { at, p, off };
		}
		if (!found) return 'no room for the sign at the stop line';
		x.lines.push({ dir, s: found.at, kind: 'stop' });
		x.here = [...(x.here || []), { ...HERE, dir, s: found.at, p: found.p, off: found.off, side: sgn }];
	}
	// Behind the sidewalk, a few steps from the crosswalk, with its door away from the traffic.
	for (const [side, way] of [[1, 1], [-1, -1], [1, -1], [-1, 1]]) for (const t of [5, 7, 9, 12, 15]) {
		const at = s + way * t, p = spot(e, at, side, Math.max(e.sec.verge + e.sec.walk, 1.5) + 0.75);
		if (!x.cabinet && free(p, 1.3, at, side)) x.cabinet = { p, at, side, way };
	}
	if (!x.cabinet) return 'no room for the cabinet';
	x.masts = masts;
	return null;
}

/** The signal of a crossing, as the game reads signals. `id`: the next one that is free. `P3(p, up)` gives a place its height. `near`: {id, far}, the signal next door that
 * runs in step with others: this one waits until the cars that it lets go have come by. */
export function signal(x, id, P3, west = false, near = null) {
	const { e, s } = x, d = e.path.dir(s), long = x.hl + x.hr, mph = e.sec.mph, t = times(mph, long), h = hash2(id, 13, 7), era = r2(0.35 + 0.65 * hash2(id, 5, 41));
	const style = west ? 'west' : ['downtown', 'mill'].includes(e.district) || h < 0.4 ? 'black' : 'galvanized';
	const heads = [], poles = [], approaches = [], peds = [];
	for (const m of x.masts) {
		const sgn = m.dir === 0 ? 1 : -1, go = mul(e.path.dir(m.at), sgn), r = right(go), i = poles.length, stop = x.lines.find((l) => l.dir === m.dir).s;
		poles.push({ p: P3(m.p, 0.15), kind: 'mast', corner: null, arms: [{ dir: mul(r, -1).map(r4), len: r2(m.len), y: ARM, phase: 2, street: e.name, sign: null, boards: [{ code: SIGN.code, u: r2(m.pole - (m.over[0] + m.over[1]) / 2) }] }], extras: [], h: 7.4 });
		for (const o of m.over) heads.push({ o: r2(o), type: 'hybrid', phase: 2, thru: 2, leg: m.dir, h: go.map(r4), mount: 'arm', pole: i, arm: 0, u: r2(m.pole - o) });
		approaches.push({ leg: m.dir, phase: 2, leftPhase: 0, left: 'none', heading: go.map(r4), stop: P3(e.path.at(stop), 0), mph, street: e.name, bound: bound(go), lanes: [], detectors: [], moves: 'T', thru: true, stem: '' });
		peds.push({ phase: 4, pole: i, face: mul(r, -1).map(r4), leg: 0, button: true });
	}
	const c = x.cabinet, face = mul(right(e.path.dir(c.at)), c.side).map(r4), cabinet = { p: P3(c.p, 0.1), face, corner: 0, kind: west ? 'rack_west' : 'nema_m' };
	if (west) {
		// The meter stands in a pedestal of its own a few steps on.
		cabinet.service = P3(add(c.p, mul(e.path.dir(c.at), c.way * 2.6)), 0.1);
		cabinet.bbs = hash2(id, 23, 41) < 0.67;
	}
	const phase = (kind, over) => ({ kind, leg: 0, mph: 0, v85: 0, width: 0, yellow: 3, red: 1, minGreen: 7, passage: 2, max1: 30, recall: 'none', ...over });
	return {
		id, node: -1 - id, bikes: [], stages: [], p: P3(e.path.at(s), 0), name: `Crosswalk on ${e.name}`, district: e.district || 'suburb', style, era, crossing: x.id,
		hybrid: { flash: mph >= 40 ? 6 : 5, dark: 15, buffer: 2, lead: near ? Math.round(near.far / (mph * 0.44704)) : 0, ...(near ? { near: near.id } : {}) },
		phases: { 2: phase('thru', { mph, v85: mph + 7, yellow: t.yellow, red: t.red }), 4: phase('walk', { walk: t.walk, fdw: t.fdw }) },
		approaches, crosswalks: [{ wide: r2(e.sec.walk), leg: 0, phase: 4, a: P3(add(e.path.at(s), mul(right(d), x.hr)), 0.15), b: P3(add(e.path.at(s), mul(right(d), -x.hl)), 0.15), w: r2(x.wide), len: r2(long), walk: t.walk, fdw: t.fdw }],
		poles, heads, spans: [], peds, cabinet, detection: { kind: 'loop', shape: 'round', make: 0, scars: false }, coordinated: false,
	};
}

// ================================================================ the manual

/** A beacon `q`, as `signal` makes it, and its crossing `x`, against the manual. */
export function check(x, q) {
	const out = [], ft = (v) => (v / FT).toFixed(1), say = (level, rule, text) => out.push({ level, rule, text: `${q.name}: ${text}` });
	const { e } = x, d = e.path.dir(x.s), here = e.path.at(x.s), along = (p) => dot(sub(p, here), d), t = q.phases;
	for (const a of q.approaches) {
		const sgn = a.leg === 0 ? 1 : -1, mine = q.heads.filter((k) => k.leg === a.leg), line = x.lines.find((l) => l.dir === a.leg);
		if (mine.some((k) => k.type !== 'hybrid')) say('must', '4J.02', 'a face that is not two reds over a yellow');
		if (mine.length < 2) say('must', '4J.02', `${mine.length} faces for those who drive ${a.bound}`);
		if (!line) { say('must', '4J.02', `no stop line ${a.bound}`); continue; }
		const off = (x.s - line.s) * sgn - x.wide / 2;
		if (off < LINE.least - 0.01 || off > LINE.most + 0.01) say('should', '3B.19', `a stop line ${ft(off)} ft from the crosswalk`);
		const at = mine.map((k) => { const p = q.poles[k.pole], r = p.arms[k.arm]; return { u: k.u, p: add([p.p[0], p.p[2]], mul(r.dir, k.u)), y: r.y, over: k.mount === 'arm' }; });
		for (const k of at) {
			const far = (along(k.p) - along(e.path.at(line.s))) * sgn;
			if (far < SEEN.least - 0.05 || far > SEEN.most) say('must', '4D.08', `a face ${ft(far)} ft beyond the stop line`);
			if (k.y - TALL / 2 < OVER[0] || k.y + TALL / 2 > OVER[1]) say('must', '4D.09', `a face ${ft(k.y - TALL / 2)} ft over the road`);
		}
		for (let i = 1; i < at.length; i++) if (Math.abs(at[i].u - at[i - 1].u) < SPACE - 0.02) say('must', '4D.10', `faces ${ft(Math.abs(at[i].u - at[i - 1].u))} ft apart`);
		if (e.sec.mph > 35 && at.filter((k) => k.over).length < 2) say('should', '4J.02', 'both faces belong over a street this fast');
		if (e.sec.n > 1 && !at.some((k) => k.over)) say('should', '4J.02', 'no face over a street with more lanes');
		const need = times(a.mph, 0).yellow;
		if (t[2].yellow < 3 || t[2].yellow > 6 || t[2].yellow < need - 0.05) say('should', '4F.17', `${t[2].yellow} s of yellow at ${a.mph} mph`);
	}
	if (q.peds.length < 2 || new Set(q.peds.map((p) => Math.sign(dot(sub([q.poles[p.pole].p[0], q.poles[p.pole].p[2]], here), right(d))))).size < 2) say('must', '4J.02', 'no walk signal at one end');
	if (!q.peds.every((p) => p.button)) say('must', '4J.02', 'nothing to press');
	if (t[4].walk < 7) say('should', '4I.06', `${t[4].walk} s of walk`);
	const long = q.crosswalks[0].len;
	if (t[4].fdw + q.hybrid.buffer < long / FT / 3.5 - 0.05) say('must', '4I.06', `${t[4].fdw} s to walk ${ft(long)} ft`);
	// Not in 11 numbers but in words: at a side street or a drive they stop for a sign, so it stands clear of both.
	for (const p of q.poles) { const o = Math.abs(dot(sub([p.p[0], p.p[2]], e.path.at(x.s)), right(d))) - Math.max(x.hl, x.hr); if (o < 2 * FT - 0.05 && x.hl === x.hr) say('must', '4D.10', `a pole ${ft(o)} ft from the curb`); }
	if (x.signs.some((k) => k.role === 'yield')) say('must', '2B.19', 'a sign that says yield where one has to stop');
	return out;
}
