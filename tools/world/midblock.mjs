// Where people cross a street between two junctions, and nothing stops the cars: along a long block near a school, a stop
// or a store, and where a trail comes to a street. Planned against the MUTCD, 11th Edition: the crosswalk (3C), its signs
// (2C.54, 2C.55, 2C.63, 2B.19) and the rapid flashing beacons at it (Chapter 4L).
// There are three levels, by the street. A narrow, slow one has the crosswalk and its signs. A wider or faster one has beacons that
// flash when somebody has pressed the button. The widest and fastest have a hybrid beacon, a small signal of its own (hybrid.mjs).
// Where a trail comes to such a street and there is no room for that, it has rapid flashing beacons.
import { add, mul, sub, dot, right, dist, clamp } from './util.mjs';
import { width, centre, strip } from './network.mjs';
import { chainOf } from './schools.mjs';
import * as hybrid from './hybrid.mjs';

const FT = 0.3048, IN = 0.0254, r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;

/** Meters. The crosswalk, the flat part of its curb ramps to each side of the middle, and the slope beside that. */
export const SIZE = { wide: 10 * FT, ramp: 1.2, trail: 12 * FT, trailRamp: 1.5, flare: 1.1, bar: 24 * IN, gap: 24 * IN, edge: 12 * IN };
/** How far the yield line and its sign are ahead of the crosswalk where there are more lanes (2B.19, 3B.19). */
export const YIELD = { least: 20 * FT, most: 50 * FT, aim: 30 * FT };
/** Nobody parks so near to it: 3B.27, and what a driver has to see on the way there. */
export const NO_PARKING = { before: 30 * FT, after: 20 * FT };
/** The light bar: two lamps, how large each is, the room between them, and its housing. `cycle` and `flashes` in milliseconds: when each
 *  one is lit within a sequence, [left, right, from, to] (4L.03, 07). */
export const BAR = {
	lamp: [7 * IN, 3 * IN], between: 8 * IN, wide: 23 * IN, tall: 4.5 * IN, color: 'yellow', cycle: 800,
	flashes: [[1, 0, 0, 50], [0, 1, 100, 150], [1, 0, 200, 250], [0, 1, 300, 350], [1, 1, 400, 450], [1, 1, 500, 550]],
};
/** A refuge between the two ways, where a lane for turning is: how long it is on each side of the crosswalk. */
export const REFUGE = 7;
const ASIDE = 0.55;
const BUTTON = 3.5 * FT, LOW = 7 * FT + 0.004, SEAM = 0.03;
/** So far from a signal or an all-way stop, and from a street that comes in, so that nobody waits back into either. */
const AWAY = { signal: 300 * FT, stop: 45, side: 20, sideHybrid: 100 * FT, drive: 5, each: 330 };

const turned = (code) => (code.startsWith('W11') ? Math.SQRT2 : 1);
const board = (code, w, h) => ({ code, w: w * IN * turned(code), h: h * IN * turned(code) });

/** From where to where the island is across the street, to the right of a to b: the raised median, or a piece of the lane for turning. */
const between = (e, s) => { const c = centre(e, s), shy = e.sec.median ? 0.25 : 0.42; return [-c + shy, c - shy]; };

/** What a street of this kind gets. */
export function levelOf(e) {
	const { n, mph } = e.sec;
	if (n === 1) return mph <= 25 || (mph <= 30 && e.vol < 9000) ? 'signs' : 'rrfb';
	return e.vol >= 12000 && (mph >= 40 || n >= 3) ? 'hybrid' : 'rrfb';
}

/** For how long the beacons flash after a press: 7 seconds to set out and the way over at 3.5 ft/s (4L.03, 4I.06), and 3 for the driver to see. */
export const lasts = (long, pace = 3.5) => Math.ceil(7 + 3 + long / FT / pace);

/**
 * Chooses the places and says what stands there. `want`: { signs, rrfb, hybrid: how many of each }, `trails`: [{ e, s }], which all get
 * one. `draws`: [{ p, much, far }], what people walk to. `ahead` as in signs.mjs. `taken(p, r)`, `keep(p)`: as there. `stops`: the bus stops. `shut(e, s)`: not there.
 * `blocked(sign, others)`: whether its drivers cannot see it, past the houses and these.
 */
export function plan({ net, want = {}, trails = [], draws = [], stops = [], zones = [], ahead, roadY, isBridge, KERB, taken, keep, shut = () => false, blocked = () => false, SIGNS, west = false, inStep = () => false, log = () => {} }) {
	const P3 = (p, up = 0) => [r2(p[0]), r2(roadY(p) + up), r2(p[1])];
	const list = [], chains = new Map();
	const chain = (e) => { if (!chains.has(e.id)) chains.set(e.id, chainOf(net, e, 450)); return chains.get(e.id); };
	const spot = (e, s, side, o) => add(e.path.at(s), mul(right(e.path.dir(s)), side * (width(e, s, side) + o)));

	/** Why nobody could cross here, or null. */
	const wrong = (e, s, level, trail) => {
		const c = chain(e), q = c.list.find((k) => k.e === e), u = q.sgn > 0 ? q.u + s : q.u + e.len - s, half = (trail ? SIZE.trail : SIZE.wide) / 2;
		for (const k of c.stops) {
			const far = Math.abs(k.u - u) - k.cut, legs = k.n.legs.length;
			if (far < 12) return 'at a junction';
			if (trail) continue;
			if (k.held && far < (k.n.ctl === 'signal' ? AWAY.signal : AWAY.stop)) return 'too near a signal';
			if (legs > 2 && far < (level === 'hybrid' ? AWAY.sideHybrid : AWAY.side)) return 'too near a street';
		}
		for (const end of [0, 1]) { const E = e.ends[end]; if ((end ? e.len - s : s) < (E.cut || 0) + (E.L || 0) + (E.T || 0) + 14) return 'beside a turn lane'; }
		if (e.rail && Math.abs(e.rail.s - s) < 60) return 'at the railroad';
		if (trail) return null;
		if ((e.drives || []).some((d) => Math.abs(d.s - s) < d.hw + half + AWAY.drive)) return 'at a driveway';
		if (stops.some((k) => k.e === e.id && s > k.zone[0] - 9 && s < k.zone[1] + 9)) return 'at a bus stop';
		if (shut(e, s)) return 'something there';
		for (const o of [-60, -30, -12, 0, 12, 30, 60]) if (s + o > 0 && s + o < e.len && isBridge(e.path.at(s + o))) return 'on a bridge';
		// People in wheelchairs come here: 5 in 100 at most, and the street is as good as straight for as long as it takes to stop.
		if (Math.abs(roadY(e.path.at(s + 4)) - roadY(e.path.at(s - 4))) / 8 > 0.05) return 'on a hill';
		const see = ahead[e.sec.mph] * FT, here = [e.path.at(s), roadY(e.path.at(s))], d = e.path.dir(s);
		for (const way of [1, -1]) for (let t = 10; t <= see; t += 10) {
			const l = c.loc(clamp(u + way * t, c.lo, c.hi)), p = l.e.path.at(l.s), v = sub(p, here[0]);
			if (Math.abs(dot(v, right(d))) > 1 + t * 0.12) return 'round a bend';
			for (let k = 0.2; k < 0.95; k += 0.1) { const m = c.loc(clamp(u + way * t * k, c.lo, c.hi)), y = roadY(m.e.path.at(m.s)); if (y > here[1] + 0.9 + (roadY(p) + 1.1 - here[1] - 0.9) * k - 0.15) return 'behind a hill'; }
		}
		return null;
	};

	/** The crossing at a place, with its posts: or why not: one of them would not stand free, or nobody sees its signs. */
	const lay = (e, s, level, trail) => {
		const wide = trail ? SIZE.trail : SIZE.wide, ramp = trail ? SIZE.trailRamp : SIZE.ramp, big = e.sec.n > 1, beacon = level === 'rrfb';
		const raised = !!e.sec.median, isle = raised || (e.sec.c > 1.4 && !e.sec.median), [l, r] = isle ? between(e, s) : [0, 0];
		// A post with a sign needs a foot to each side of it, and who waits there six feet.
		if (isle && r - l < (big ? 36 : 30) * IN * Math.SQRT2 + 2 * FT) return 'the median is too narrow';
		const x = { e, s, wide, ramp, level, beacon, trail: !!trail, big, isle: isle ? { l, r, raised, long: raised ? 0 : REFUGE, wide: r - l } : null, posts: [], signs: [], lines: [], hl: width(e, s, -1), hr: width(e, s, 1) };
		const d = e.path.dir(s), out = ramp + SIZE.flare + 0.12, code = trail ? 'W11-15' : 'W11-2 lime', size = big ? 36 : 30, main = board(code, size, size), plaque = board('W16-7P', 21, 15);
		const put = (role, side, at, p, ways, button) => {
			if (taken(p, 0.8) || (e.drives || []).some((k) => k.side === side && Math.abs(k.s - at) < k.hw + 0.5)) return false;
			const y = roadY(p) + KERB, post = { role, side, s: at, p, y, faces: [], bar: beacon ? LOW + plaque.h + SEAM + BAR.tall / 2 : 0, top: 0, button: button && beacon ? { up: BUTTON, f: mul(d, at < s ? 1 : -1) } : null };
			for (const [dir, arrow] of ways) {
				// Whoever drives toward dir 0 goes along the street's own meters.
				const f = mul(e.path.dir(at), dir === 0 ? -1 : 1), base = { e, s: at, side: 0, p, f, y, ...(role === 'isle' ? { median: x.isle.wide } : { hold: o }), text: '', cross: x, way: dir, role, hand: role === 'isle' || (side > 0) !== (dir === 0) ? 'left' : 'right' };
				let up = LOW;
				x.signs.push({ ...base, ...plaque, up: up + plaque.h / 2, arrow, under: false });
				up += plaque.h + SEAM + (beacon ? BAR.tall + SEAM : 0);
				x.signs.push({ ...base, ...main, up: up + main.h / 2 });
				post.faces.push({ dir, f, arrow });
				post.top = up + main.h;
				x.signs.at(-1).post = !beacon && post.faces.length === 1;
			}
			x.posts.push(post);
			return true;
		};
		// To the right of whoever comes, before the crosswalk: down to the left of the sign is the way of those who cross.
		const o = (e.sec.verge > 1 || beacon ? 2 : 1.05) * FT + main.w / 2;
		for (const side of [1, -1]) {
			const at = s - side * out, near = side > 0 ? 0 : 1;
			if (!put('curb', side, at, spot(e, at, side, o), isle ? [[near, 'L']] : [[near, 'L'], [1 - near, 'R']], true)) return 'no room for a post at the curb';
		}
		if (isle) { const at = s - wide / 2 - 0.75, m = (l + r) / 2; if (!put('isle', 0, at, add(e.path.at(at), mul(right(d), m)), [[0, 'R'], [1, 'R']], x.isle.wide > 1.8)) return 'no room for a post on the island'; }
		// Those who come to an island in the lane for turning are told on which side to pass it, and see its end in the dark (2B.39, 2C.71).
		// A little to the side away from them, or it would stand before the sign on the island.
		if (isle && !raised) for (const dir of [0, 1]) {
			const at = s - (dir ? -1 : 1) * (wide / 2 + REFUGE - 0.6), p = add(e.path.at(at), mul(right(e.path.dir(at)), (l + r) / 2 + (dir ? ASIDE : -ASIDE))), f = mul(e.path.dir(at), dir ? 1 : -1);
			for (const code of ['OM3-L', 'R4-7c']) { const z = SIGNS[code]; x.signs.push({ code, w: z.w, h: z.h, up: z.up, e, s: at, side: 0, p, f, y: roadY(p) + KERB, median: x.isle.wide - 2 * ASIDE, text: '', cross: x, way: dir, role: 'nose', post: code === 'OM3-L' }); }
		}
		for (const q of x.signs) if (q.role !== 'nose' && blocked(q, x.signs.filter((k) => k.p !== q.p))) return 'its signs cannot be seen';
		if (level === 'hybrid') {
			const made = (h) => ({ ...h, e, f: mul(e.path.dir(h.s), -h.side), y: roadY(h.p) + KERB, up: LOW + h.h / 2, text: '', cross: x, way: h.dir, role: 'stop', post: true });
			const why = hybrid.equip(x, { taken, spot, seen: (h) => { const q = made(h); return !blocked(q, x.signs) && !x.signs.some((k) => k.way === h.dir && blocked(k, [q])); } });
			if (why) return why;
			x.hybrid = true;
			x.signs.push(...x.here.map(made));
			return x;
		}
		// With more lanes one car that stops hides who is crossing from the next: all stop well before it.
		if (big) for (const dir of [0, 1]) {
			const sgn = dir === 0 ? 1 : -1, sign = board(trail ? 'R1-5d' : 'R1-5', 36, trail ? 42 : 36), back = e.sec.verge + e.sec.walk + 0.45 + sign.w / 2;
			let found = null;
			for (const t of [YIELD.aim, 26 * FT, 36 * FT, 22 * FT, 42 * FT, 48 * FT]) for (const off of [back, e.sec.verge + e.sec.walk - 0.12, 2 * FT + sign.w / 2]) {
				if (found) break;
				const at = s - sgn * (wide / 2 + t), p = spot(e, at, sgn, off);
				// On a bridge only where there is deck under it, against its rail or at the curb.
				if (taken(p, 0.8) || (isBridge(p) && (!trail || off === back)) || (e.drives || []).some((k) => k.side === sgn && Math.abs(k.s - at) < k.hw + 0.6)) continue;
				const q = { ...sign, e, s: at, side: sgn, p, f: mul(e.path.dir(at), -sgn), y: roadY(p) + KERB, up: LOW + sign.h / 2, off, text: '', cross: x, way: dir, role: 'yield', post: true };
				if (blocked(q, x.signs) || x.signs.some((k) => k.way === dir && blocked(k, [q]))) continue;
				found = q;
			}
			if (!found) return 'no room for the sign at the yield line';
			x.signs.push(found);
			x.lines.push({ dir, s: found.s, kind: 'yield' });
		}
		return x;
	};
	/** On a faster street a sign says well ahead that there is one (Table 2C-3). */
	const warn = (x) => {
		if (x.e.sec.mph < 35) return;
		const c = chain(x.e), k = c.list.find((q) => q.e === x.e), u = k.sgn > 0 ? k.u + x.s : k.u + x.e.len - x.s, need = ahead[x.e.sec.mph] * FT;
		for (const way of [1, -1]) {
			const size = x.big ? 36 : 30, main = board(x.trail ? 'W11-15' : 'W11-2 lime', size, size), under = board('W16-9P', 24, 12);
			let done = null;
			// Whoever has just come over another crossing has been told.
			if (list.some((y) => { const q = y !== x && c.list.find((g) => g.e === y.e), v = q && (q.sgn > 0 ? q.u + y.s : q.u + y.e.len - y.s); return q && (u - v) * way > 0 && (u - v) * way < need + 40; })) continue;
			for (let t = need; t < need + 60 && !done; t += 2) {
				const at = u - way * t;
				if (at < c.lo + 6 || at > c.hi - 6) break;
				const { e, s, sgn } = c.loc(at), side = way * sgn, lo = (e.ends[0].cut || 0) + 6, hi = e.len - (e.ends[1].cut || 0) - 6;
				if (s < lo || s > hi || e.rural || e.sec.n !== x.e.sec.n || (e.rail && Math.abs(e.rail.s - s) < 30)) continue;
				const off = (e.sec.verge > 1 ? 2 : 1.05) * FT + main.w / 2, p = spot(e, s, side, off);
				if (taken(p, 0.9) || isBridge(p) || (e.drives || []).some((d) => d.side === side && Math.abs(d.s - s) < d.hw + 0.8)) continue;
				const base = { e, s, side, p, f: mul(e.path.dir(s), -side), y: roadY(p) + KERB, off, text: '', cross: x, way: way * k.sgn > 0 ? 0 : 1, role: 'ahead', far: t };
				const two = [{ ...base, ...under, up: LOW + under.h / 2 }, { ...base, ...main, up: LOW + under.h + 0.02 + main.h / 2, post: true }];
				if (two.some((q) => blocked(q, list.flatMap((y) => y.signs).filter((k) => dist(k.p, p) < 160)))) continue;
				if (list.flatMap((y) => y.signs).some((k) => k.e === e && k.cross !== x && dist(k.p, p) < 90 && blocked(k, two))) continue;
				done = two;
			}
			if (done) { x.signs.push(...done); for (const far of [0, 3, 6]) keep(add(done[0].p, mul(done[0].f, far))); }
		}
	};
	const take = (x) => {
		x.id = list.length;
		x.long = x.hl + x.hr;
		x.lasts = x.beacon ? lasts(x.long) : 0;
		for (const q of new Set(x.signs.map((k) => k.p))) keep(q);
		for (const q of x.signs) if (q.role === 'yield') for (const far of [3, 6]) keep(add(q.p, mul(q.f, far)));
		for (const side of [1, -1]) (x.e.drives ||= []).push({ s: x.s, side, hw: x.wide / 2 + 0.2, ramp: true, cross: x });
		(x.e.crosses ||= []).push(x);
		if (x.hybrid) {
			const c = chain(x.e), k = c.list.find((q) => q.e === x.e), u = k.sgn > 0 ? k.u + x.s : k.u + x.e.len - x.s;
			const next = c.stops.filter((q) => q.n.ctl === 'signal' && inStep(q.n)).map((q) => ({ id: q.n.sig, far: Math.abs(q.u - u) })).sort((p, q) => p.far - q.far)[0];
			x.signal = hybrid.signal(x, hybrid.FIRST + x.id, P3, west, next);
			for (const p of [...x.signal.poles.map((k) => k.p), x.signal.cabinet.p, ...(x.signal.cabinet.service ? [x.signal.cabinet.service] : [])]) keep([p[0], p[2]]);
		}
		list.push(x);
	};

	for (const t of trails) {
		const level = levelOf(t.e);
		let x = wrong(t.e, t.s, level, true) || lay(t.e, t.s, level, true);
		if (level === 'hybrid' && typeof x === 'string') { log(`no hybrid beacon where the trail crosses ${t.e.name}, but rapid flashing ones: ${x}`); x = wrong(t.e, t.s, 'rrfb', true) || lay(t.e, t.s, 'rrfb', true); }
		if (typeof x === 'string') { log(`no signs where the trail crosses ${t.e.name}: ${x}`); continue; }
		take(x);
	}
	const spots = [], tally = {};
	for (const e of net.edges) {
		if (!(want.signs || want.rrfb || want.hybrid)) break;
		if (['ramp', 'alley'].includes(e.cls) || e.rural || e.oneway || e.oneWalk || !(e.sec.walk > 0) || e.sec.strip === 'angle' || ['protected', 'path'].includes(e.bike?.kind) || e.len < 60) continue;
		if (zones.some((z) => z.chain.list.some((q) => q.e === e && q.u < z.hi + 160 && q.u + e.len > z.lo - 160))) continue;
		const level = levelOf(e), m = e.path.at(e.len / 2), a = (e.ends[0].xw ? e.ends[0].xw[1] : e.ends[0].cut || 0) + 3.5, b = e.len - (e.ends[1].xw ? e.ends[1].xw[1] : e.ends[1].cut || 0) - 3.5;
		if (!want[level] || !draws.some((q) => dist(q.p, m) < q.far + e.len / 2)) continue;
		for (let s = 24; s < e.len - 24; s += 3) {
			// In the middle of a block there may be a hydrant.
			if (Math.abs(s - (a + b) / 2) < 5) continue;
			const p = e.path.at(s), much = draws.reduce((t, q) => t + q.much * Math.max(0, 1 - dist(q.p, p) / q.far), 0);
			if (much > 0.25) spots.push({ e, s, level, much });
		}
	}
	spots.sort((p, q) => q.much - p.much || p.e.id - q.e.id || p.s - q.s);
	const left = { signs: 0, rrfb: 0, hybrid: 0, ...want };
	for (const q of spots) {
		if (!left[q.level]) continue;
		const p = q.e.path.at(q.s);
		if (list.some((x) => dist(x.e.path.at(x.s), p) < AWAY.each)) continue;
		const x = wrong(q.e, q.s, q.level, false) || lay(q.e, q.s, q.level, false), what = typeof x === 'string' ? x : 'taken';
		tally[what] = (tally[what] || 0) + 1;
		if (what !== 'taken') continue;
		left[q.level]--;
		take(x);
	}
	if (left.hybrid) log(`${left.hybrid} hybrid beacons fewer than asked for: no room for more`);
	for (const x of list) warn(x);
	if (list.length) log(`crossings in the middle of a block: ${list.length}, ${['signs', 'rrfb', 'hybrid'].map((k) => `${list.filter((x) => x.level === k).length} ${k}`).join(', ')}, ${list.filter((x) => x.trail).length} of them of a trail ${JSON.stringify(tally)}`);
	return list;
}

/** From where to where nobody parks on the side of those who drive toward `dir`, along the street. */
export const keepClear = (x, dir) => { const sgn = dir === 0 ? 1 : -1, line = x.lines.find((l) => l.dir === dir), before = Math.max(x.hybrid ? hybrid.NO_PARKING.before : NO_PARKING.before, line ? Math.abs(line.s - x.s) - x.wide / 2 : 0); return [x.s - sgn * (x.wide / 2 + before), x.s + sgn * (x.wide / 2 + NO_PARKING.after)]; };

/** The crosswalk and the yield lines. `band`, `tactile(e, from, to, side)` and `teeth(e, s, dir, a, b)` as in the build. */
export function paint({ list, band, tactile, teeth }) {
	for (const x of list) {
		const { e, s, wide, ramp, hl, hr } = x, a = s - wide / 2, b = s + wide / 2, pitch = SIZE.bar + SIZE.gap;
		// From curb to curb, or to the island and on from it: bars along the wheels' way, and at a trail a line on each side of them.
		for (const [lo, hi] of x.isle ? [[-hl, x.isle.l - 0.1], [x.isle.r + 0.1, hr]] : [[-hl, hr]]) {
			const n = Math.floor((hi - lo - 0.3 + SIZE.gap) / pitch), from = lo + (hi - lo - n * pitch + SIZE.gap) / 2, y0 = x.trail ? a + SIZE.edge : a, y1 = x.trail ? b - SIZE.edge : b;
			for (let k = 0; k < n; k++) band(e, y0, y1, from + k * pitch, from + k * pitch + SIZE.bar, 'paint_white', 0.012, Math.min(e.age, 0.45));
			if (x.trail) for (const [u, v] of [[a, a + SIZE.edge], [b - SIZE.edge, b]]) band(e, u, v, lo + 0.15, hi - 0.15, 'paint_white', 0.012, Math.min(e.age, 0.45));
		}
		if (!x.trail) for (const side of [1, -1]) tactile(e, s - ramp, s + ramp, side);
		for (const l of x.lines) if (l.kind === 'stop') {
			const lo = centre(e, l.s) + 0.08, hi = width(e, l.s, l.dir === 0 ? 1 : -1) - strip(e, l.s) + 0.02;
			band(e, l.s - 0.3, l.s + 0.3, l.dir === 0 ? lo : -hi, l.dir === 0 ? hi : -lo, 'paint_white', 0.012, Math.min(e.age, 0.45));
		}
		for (const l of x.lines) if (l.kind === 'yield') { const sgn = l.dir === 0 ? 1 : -1; teeth(e, l.s, l.dir, centre(e, l.s) + 0.08, width(e, l.s, sgn) - strip(e, l.s) + 0.02); }
	}
}

/** What the game has to know. `P3(p, up)` gives a place its height, `walks`: where a trail goes on, as lines of [x, y, z]. */
export function data(list, P3, walks = []) {
	return list.map((x) => {
		const { e, s } = x, d = e.path.dir(s), at = (side, o) => add(e.path.at(s), mul(right(d), side * (width(e, s, side) + o)));
		const mid = (q, side) => add(e.path.at(q), mul(right(e.path.dir(q)), side * (width(e, q, side) + 0.15 + e.sec.verge + e.sec.walk / 2)));
		const on = [1, -1].map((side) => {
			const land = at(side, 0.15 + e.sec.verge + e.sec.walk / 2), paths = [];
			for (const way of [1, -1]) {
				const r = [land], end = way > 0 ? e.len - (e.ends[1].cut || 0) - 1 : (e.ends[0].cut || 0) + 1;
				for (let q = s + way * 5; way > 0 ? q < Math.min(end, s + 46) : q > Math.max(end, s - 46); q += way * 9) r.push(mid(q, side));
				if (r.length > 1 && !(e.oneWalk && side < 0)) paths.push(r.map((p) => P3(p, 0.15)));
			}
			// On along the trail.
			if (x.trail) for (const w of walks) for (const line of [w, [...w].reverse()]) if (Math.hypot(line[0][0] - land[0], line[0][2] - land[1]) < 5) {
				const r = [P3(land, 0.15)];
				let gone = 0;
				for (let k = 1; k < line.length && gone < 46; k++) { gone += Math.hypot(line[k][0] - line[k - 1][0], line[k][2] - line[k - 1][2]); r.push(line[k].map(r2)); }
				if (gone > 12) paths.unshift(r);
			}
			return paths;
		});
		return {
			id: x.id, e: e.id, s: r2(s), street: e.name, level: x.level, ...(x.trail ? { trail: true } : {}), p: P3(e.path.at(s), 0), d: d.map(r3), w: r2(x.wide), hl: r2(x.hl), hr: r2(x.hr), ...(x.beacon ? { lasts: x.lasts } : {}), ...(x.hybrid ? { signal: x.signal.id } : {}),
			lines: x.lines.map((l) => ({ dir: l.dir, s: r2(l.s) })), ...(x.isle ? { isle: [r2(x.isle.l), r2(x.isle.r)] } : {}),
			walk: { on, wide: e.sec.walk, a: P3(at(1, 0), 0.15), b: P3(at(-1, 0), 0.15), w: r2(x.wide) },
			posts: x.beacon ? x.posts.map((q) => ({ p: [r2(q.p[0]), r2(q.y), r2(q.p[1])], faces: q.faces.map((k) => k.f.map(r3)), bar: r3(q.bar), top: r3(q.top), ...(q.button ? { button: { up: r2(q.button.up), f: q.button.f.map(r3) } } : {}) })) : [],
		};
	});
}

// ================================================================ the manual

/** The crossings against the manual. */
export function check({ list = [], net, bar = BAR, signs = [] }) {
	const out = [], base = (q) => q.code.split(' ')[0];
	for (const x of list) {
		const { e } = x, where = `${x.trail ? 'the trail' : 'a crossing'} at ${e.name}`, say = (level, rule, text) => out.push({ level, rule, text: `${where}: ${text}` }), ft = (v) => (v / FT).toFixed(1);
		const mine = x.signs, stop = e.sec.mph >= 40 ? 8 : 6;
		if (x.wide < stop * FT - 1e-6) say('must', '3C.03', `a crosswalk ${ft(x.wide)} ft wide, ${stop} needed`);
		if (x.ramp > x.wide / 2 + 1e-6) say('must', '3C.03', 'a curb ramp wider than its crosswalk');
		if (SIZE.bar < 12 * IN - 1e-6 || SIZE.bar > 24 * IN + 1e-6) say('must', '3C.06', 'bars not 12 to 24 in wide');
		if (SIZE.gap < 12 * IN - 1e-6 || SIZE.gap > Math.min(60 * IN, 2.5 * SIZE.bar) + 1e-6) say('must', '3C.06', 'bars not 12 to 60 in apart, or more than 2.5 times their width');
		if (x.trail && (SIZE.edge < 6 * IN || SIZE.edge > 24 * IN)) say('must', '3C.07', 'lines of the ladder not 6 to 24 in wide');
		// 3C.02, 06: on a wide or fast street more than the paint and the signs.
		if (!x.beacon && !x.hybrid && (e.sec.mph >= 40 || (e.sec.n > 1 && e.vol >= (x.isle ? 15000 : 12000)))) say('should', '3C.02', `nothing but signs on a street of ${e.sec.mph} mph with ${e.sec.n * 2} lanes`);
		for (const n of [e.a, e.b].map((i) => net.nodes[i])) for (const l of n.legs) if (l.e === e && l.in && (n.ctl === 'signal' || l.stops)) {
			const E = e.ends[l.end], far = (l.end === 0 ? x.s : e.len - x.s) - (E.stop || l.cut);
			if (far < x.wide) say('must', x.beacon ? '4L.01' : '2C.55', `on the way up to ${n.ctl === 'signal' ? 'a signal' : 'a STOP sign'}`);
		}
		for (const dir of [0, 1]) {
			const to = dir === 0 ? 'one way' : 'the other way', here = mine.filter((q) => q.way === dir), at = here.filter((q) => /^W11/.test(q.code) && q.role !== 'ahead');
			const near = at.find((q) => q.hand === 'right'), left = at.find((q) => q.hand === 'left');
			if (!near) say('must', x.beacon ? '4L.02' : '2C.55', `no sign on the right, ${to}`);
			if (x.beacon && !left) say('must', '4L.02', `no sign with a beacon on the left, ${to}`);
			if (x.isle && x.beacon && left && left.role !== 'isle') say('should', '4L.02', `the one on the left is not on the island, ${to}`);
			if (x.isle && !x.isle.raised && !here.some((q) => q.role === 'nose' && q.code.startsWith('R4-7'))) say('must', '2B.39', `no Keep Right sign at the island, ${to}`);
			for (const q of at) {
				// As far from the curb as the housing of a signal where a beacon is on it, one foot otherwise (4D.10, 2A.16).
				if (q.hold !== undefined && q.hold - q.w / 2 < (x.beacon ? 2 : 1) * FT - 0.01) say('should', x.beacon ? '4D.10' : '2A.16', `a sign ${ft(q.hold - q.w / 2)} ft from the curb`);
				if (dot(q.f, mul(e.path.dir(q.s), dir === 0 ? -1 : 1)) < 0.7) say('must', '2A.17', `${base(q)} does not face the traffic it is for`);
				const z = base(q), least = 30 * IN * Math.SQRT2;
				if (x.trail && z !== 'W11-15') say('should', '9C.04', `${z} where a trail crosses`);
				if (!['W11-2', 'W11-15'].includes(z)) say('must', '4L.01', `${z} at a crossing`);
				if (q.w < (x.big ? 36 * IN * Math.SQRT2 : least) - 1e-6) say('must', '2C.04', `${z} is too small for a street of ${e.sec.n * 2} lanes`);
				if (Math.abs(q.s - x.s) > x.wide / 2 + 3) say('must', '4L.01', `a sign ${ft(Math.abs(q.s - x.s) - x.wide / 2)} ft from the crosswalk`);
				const arrow = here.find((k) => k.p === q.p && base(k) === 'W16-7P');
				if (!arrow) { say('must', '2C.55', `${z} without the arrow under it, ${to}`); continue; }
				if (arrow.up > q.up) say('must', '2C.55', 'the arrow hangs over its sign');
				if (arrow.arrow !== (q.hand === 'right' ? 'L' : 'R')) say('must', '2C.63', `the arrow points away from the street, ${to}`);
				if (arrow.w < 21 * IN - 1e-6 || arrow.h < 15 * IN - 1e-6) say('must', '2C.04', 'the arrow is smaller than 21 by 15 in');
			}
			// 2B.19 and 3B.19: a yield line and its sign belong together, 20 to 50 ft ahead of it, where there are more lanes.
			const line = x.lines.find((l) => l.dir === dir), give = here.find((q) => /^R1-5/.test(q.code)), gap = (s) => Math.abs(s - x.s) - x.wide / 2;
			if (x.hybrid && line && !here.some((q) => q.role === 'stop' && Math.abs(q.s - line.s) < 1)) say('should', '2B.59', `a stop line without STOP HERE ON RED, ${to}`);
			if (line && !give && !x.hybrid) say('must', '3B.19', `a yield line without its sign, ${to}`);
			if (give && e.sec.n < 2) say('must', '2B.19', `YIELD HERE where there is one lane each way, ${to}`);
			if (x.big && !line && !x.hybrid) say('should', '3B.19', `no yield line before a crosswalk over more lanes, ${to}`);
			if (give && base(give) !== (x.trail ? 'R1-5d' : 'R1-5')) say('must', '2B.19', `${give.code} is not the sign for ${x.trail ? 'a trail' : 'people on foot'}`);
			if (give && at.some((q) => q.p === give.p)) say('must', '2B.19', 'YIELD HERE on the post of the crossing sign');
			for (const s of x.hybrid ? [] : [line?.s, give?.s]) if (s !== undefined && (gap(s) < YIELD.least - 0.01 || gap(s) > YIELD.most + 0.01)) say('should', '2B.19', `yield ${ft(gap(s))} ft ahead of the crosswalk, not 20 to 50`);
			for (const q of here.filter((k) => k.role === 'ahead' && /^W11/.test(k.code))) {
				if (!here.some((k) => k.p === q.p && k.code === 'W16-9P')) say('should', '2C.55', `a sign ahead that does not say so, ${to}`);
			}
		}
		if (signs.length && mine.some((q) => q.role !== 'gone' && !signs.includes(q))) say('must', '2C.55', 'one of its signs was never put up');
		if (x.hybrid) out.push(...hybrid.check(x, x.signal));
		if (!x.beacon) continue;
		// ---------------------------------------------- the beacons, 4L.02 and 4L.03
		for (const q of x.posts) {
			const one = mine.find((k) => k.p === q.p && /^W11/.test(k.code)), arrow = mine.find((k) => k.p === q.p && base(k) === 'W16-7P');
			if (!one || !arrow) { say('must', '4L.02', 'a beacon on a post without the crossing sign'); continue; }
			const lo = q.bar - bar.tall / 2, hi = q.bar + bar.tall / 2;
			const between = lo > arrow.up + arrow.h / 2 - 1e-6 && hi < one.up - one.h / 2 + 1e-6, over = lo > one.up + one.h / 2 - 1e-6 && lo < one.up + one.h / 2 + 12 * IN;
			if (!between && !over) say('should', '4L.02', 'the beacon is neither between the sign and its arrow nor just over the sign');
			if (bar.wide > one.w + 1e-6) say('must', '4L.02', 'the beacon stands out beyond its sign');
			if (lo < 7 * FT) say('must', '4L.02', `a beacon ${ft(lo)} ft up`);
			// 4I.05: where the button is.
			if (q.button) {
				if (q.button.up > 4 * FT + 1e-6) say('should', '4I.05', `a button ${ft(q.button.up)} ft up`);
				if (Math.abs(q.s - x.s) - x.wide / 2 > 5 * FT + 1e-6) say('should', '4I.05', `a button ${ft(Math.abs(q.s - x.s) - x.wide / 2)} ft from the crosswalk`);
				const o = q.side ? Math.abs(dot(sub(q.p, e.path.at(q.s)), right(e.path.dir(q.s)))) - width(e, q.s, q.side) : 1;
				if (o < 1.5 * FT - 1e-6 || o > 6 * FT + 1e-6) say('should', '4I.05', `a button ${ft(o)} ft from the curb`);
			}
		}
		if (x.posts.filter((q) => q.button && q.role === 'curb').length < 2) say('must', '4L.03', 'no button on one of the sides');
		if (x.lasts < 7 + x.long / FT / 3.5 - 1e-6) say('should', '4L.03', `beacons that flash for ${x.lasts} s where people need ${(7 + x.long / FT / 3.5).toFixed(0)}`);
	}
	if (list.some((x) => x.beacon)) {
		const say = (level, rule, text) => out.push({ level, rule, text: `rapid flashing beacons: ${text}` }), [w, h] = bar.lamp;
		if (bar.color !== 'yellow') say('must', '4L.02', `lamps in ${bar.color}`);
		if (w < 5 * IN - 1e-6 || h < 2 * IN - 1e-6 || w <= h) say('must', '4L.02', `lamps of ${(w / IN).toFixed(0)} by ${(h / IN).toFixed(0)} in`);
		if (bar.between < 7 * IN - 1e-6) say('must', '4L.02', `lamps ${(bar.between / IN).toFixed(0)} in apart`);
		if (bar.cycle !== 800) say('must', '4L.03', `${(60000 / bar.cycle).toFixed(0)} sequences a minute, not 75`);
		for (const k of [0, 1]) if (bar.flashes.filter((q) => q[k]).length / (bar.cycle / 1000) > 5 + 1e-6) say('must', '4L.03', 'a lamp that flashes more than five times a second');
		const book = '10 01 10 01 11 11';
		if (bar.flashes.map((q) => `${q[0]}${q[1]}`).join(' ') !== book || bar.flashes.some(([, , a, b], i) => Math.abs(b - a - 50) > 10 || Math.abs(a - i * 100) > 10)) say('must', '4L.03', 'the lamps do not flash in the order of the book');
	}
	return out;
}
