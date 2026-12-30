// Whether the ways of the city are free. When everything stands, each upright or solid thing is held against where people
// drive, ride and walk: no part of it may be in a street, a junction, a turnaround, a ramp, a freeway with its shoulders, a
// driveway or the room a train needs, and a sidewalk has to stay wide enough beside it. What hangs over a lane has to be
// higher than a truck. Heights count: what stands under a bridge is not on it.
import { add, sub, mul, dot, right } from './util.mjs';

export const ROOM = {
	/** A truck may be 13 ft 6 in to 14 ft high; states post what is lower than 14 ft 6 in. */
	over: 4.42,
	/** Half of what a train takes on a straight track: 8 ft 6 in from the middle. */
	rail: 2.6,
	/** Of a sidewalk that ought to stay free: 48 in. And the least there may be: 36 in, or 32 in past something no longer than 24 in. */
	walk: 1.22, least: 0.915, pinch: 0.813, short: 0.61,
	/** Things that stand in the median of the freeway keep this far from the yellow line beside it. */
	inner: 2.5,
};
/** Lids and what hangs on a pole, parked cars, and the soft posts of a bicycle lane: they belong there. */
const BELONGS = /^(car_|bike_post|basin|manhole|valve_box|vault_grate|pull_box|purple_strip)/;
/** Leaves give way. Where they grow from may still not be in a street. */
const SOFT = /^(bush|agave|scrub_|river_shrub|river_reeds)/;
const CELL = 24, of = (v) => Math.floor(v / CELL), key = (i, j) => i * 100003 + j;

/** What a model takes up in the way of a truck, and of somebody who walks: [x0, z0, x1, z1], or null where nothing is there. */
export function footprint(model, top, soft = false) {
	const b = [1e9, 1e9, -1e9, -1e9];
	for (const [mat, s] of Object.entries(model)) {
		if (mat === 'leaf' && !soft) continue;
		for (let q = 0; q < s.i.length; q += 3) for (let e = 0; e < 3; e++) {
			const a = s.i[q + e] * 10, c = s.i[q + (e + 1) % 3] * 10;
			for (let t = 0; t <= 1; t += 0.125) {
				const y = s.v[a + 1] + (s.v[c + 1] - s.v[a + 1]) * t;
				if (y < 0.05 || y > top) continue;
				const x = s.v[a] + (s.v[c] - s.v[a]) * t, z = s.v[a + 2] + (s.v[c + 2] - s.v[a + 2]) * t;
				b[0] = Math.min(b[0], x); b[1] = Math.min(b[1], z); b[2] = Math.max(b[2], x); b[3] = Math.max(b[3], z);
			}
		}
	}
	return b[2] < b[0] ? null : b;
}
/** Points all over a rectangle, close enough that no lane is missed between two of them. `x` and `z` are its own two ways. */
const spread = (p, x, z, [x0, z0, x1, z1]) => {
	const na = Math.max(1, Math.ceil((x1 - x0) / 1.2)), nb = Math.max(1, Math.ceil((z1 - z0) / 1.2)), out = [];
	for (let i = 0; i <= na; i++) for (let j = 0; j <= nb; j++) out.push(add(p, add(mul(x, x0 + (x1 - x0) * i / na), mul(z, z0 + (z1 - z0) * j / nb))));
	return out;
};

/** A thing that was put up, by its model; `m` its sixteen numbers in the list of a square, from `i` on. Null where no way is `near` it. */
export function instance(name, model, m, i, sizes, near = null) {
	if (BELONGS.test(name) || !model) return null;
	// Of a tree the trunk counts: its branches are cut back over a street.
	if (!sizes.has(name)) sizes.set(name, [footprint(model, name.startsWith('tree_') ? 1 : 2.1, SOFT.test(name)), footprint(model, name.startsWith('tree_') ? 1 : ROOM.over)]);
	const [low, high] = sizes.get(name);
	if (!low && !high) return null;
	const p = [m[i + 3], m[i + 11]], x = [m[i], m[i + 8]], z = [m[i + 2], m[i + 10]];
	if (near && !near(p, Math.max(...(high || low).map(Math.abs)) * 1.5)) return null;
	return { what: name, at: [m, i], p, y: m[i + 7], soft: SOFT.test(name), low: low && spread(p, x, z, low), high: high && spread(p, x, z, high) };
}
/** Something with straight sides from y0 up to y1, `f` along its front. */
export const block = (what, p, f, hw, hd, y0, y1) => { const pts = spread(p, right(f), f, [-hw, -hd, hw, hd]); return { what, p, y: y0, top: y1, box: true, low: pts, high: pts }; };

const within = (p, ring) => {
	let on = false;
	for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
		const [a, b] = [ring[i], ring[j]];
		if (a[1] > p[1] !== b[1] > p[1] && p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]) on = !on;
	}
	return on;
};

/**
 * Asks about places. `paved(p, y)` as in kerbs.mjs; `fwy` the freeway as a line with `y` and `half`; `tracks` the same for each
 * railroad. Gives { road(p, y), beside(p, y), look(things), near(p, reach) }.
 */
export function clearway({ net, paved, fwy = null, tracks = [], KERB = 0.15 }) {
	const cells = new Map();
	for (const e of net.edges) {
		if (e.cls === 'ramp') continue;
		for (let i = 1; i < e.st.length; i++) for (const side of [1, -1]) {
			const a = e.st[i - 1], b = e.st[i], W = KERB + e.sec.verge + e.sec.walk + 0.6, h = (q) => side * (side > 0 ? q.hr : q.hl), at = (q, o) => add(q.p, mul(q.r, h(q) + side * o));
			const ring = [at(a, 0), at(b, 0), at(b, W), at(a, W)], piece = { ring, e, side, a, b, y: side > 0 ? (a.yr + b.yr) / 2 : (a.yl + b.yl) / 2 }, x = ring.map((p) => p[0]), z = ring.map((p) => p[1]);
			for (let u = of(Math.min(...x)); u <= of(Math.max(...x)); u++) for (let v = of(Math.min(...z)); v <= of(Math.max(...z)); v++) { const k = key(u, v); if (!cells.has(k)) cells.set(k, []); cells.get(k).push(piece); }
		}
	}
	// Most of what grows stands far from any way: a coarse map of where they are says so at once.
	const COARSE = 8, busy = new Set(), fast = new Set(), spot = (v) => Math.floor(v / COARSE), touch = (p, r, more = null) => { for (let i = spot(p[0] - r); i <= spot(p[0] + r); i++) for (let j = spot(p[1] - r); j <= spot(p[1] + r); j++) { busy.add(key(i, j)); more?.add(key(i, j)); } };
	for (const e of net.edges) for (const q of e.st) touch(q.p, Math.max(q.hl, q.hr) + e.sec.verge + e.sec.walk + 5);
	for (const n of net.nodes) if (n.ring) touch(n.p, Math.max(...n.ring.map((p) => Math.hypot(p[0] - n.p[0], p[1] - n.p[1]))) + 1);
	if (fwy) for (let s = fwy.a; s <= fwy.b; s += 6) touch(fwy.at(s), fwy.half + 4, fast);
	for (const t of tracks) for (let s = t.a; s <= t.b; s += 6) touch(t.at(s), 6, fast);
	/** Whether something that reaches so far may touch a way at all. */
	const near = (p, reach) => { for (let i = spot(p[0] - reach); i <= spot(p[0] + reach); i++) for (let j = spot(p[1] - reach); j <= spot(p[1] + reach); j++) if (busy.has(key(i, j))) return true; return false; };
	/** Where a place beside a street is: how far along it, and how far behind the kerb. */
	const beside = (p, y) => {
		for (const q of cells.get(key(of(p[0]), of(p[1]))) || []) {
			if (Math.abs(q.y - y) > 3 || !within(p, q.ring)) continue;
			const d = sub(q.b.p, q.a.p), t = Math.min(1, Math.max(0, dot(sub(p, q.a.p), d) / dot(d, d))), c = add(q.a.p, mul(d, t)), r = [q.a.r[0] + (q.b.r[0] - q.a.r[0]) * t, q.a.r[1] + (q.b.r[1] - q.a.r[1]) * t];
			const half = q.side > 0 ? q.a.hr + (q.b.hr - q.a.hr) * t : q.a.hl + (q.b.hl - q.a.hl) * t;
			return { e: q.e, side: q.side, s: q.a.s + (q.b.s - q.a.s) * t, o: q.side * dot(sub(p, c), r) - half };
		}
		return null;
	};
	/** What moves here, and how high its road lies: null where nothing does. */
	const road = (p, y, slack = 0.04) => {
		const q = paved(p, y);
		if (q.in > slack) return { kind: q.kind || 'street', where: q.street, deep: q.in, y: q.y };
		if (!fast.has(key(spot(p[0]), spot(p[1])))) return null;
		if (fwy) {
			const [s, o] = fwy.place(p[0], p[1]), d = Math.abs(o);
			if (d > ROOM.inner + slack && d < fwy.half - slack && s >= fwy.a && s <= fwy.b && Math.abs(fwy.y(s) - y) < 3.5) return { kind: 'freeway', where: fwy.name || 'the freeway', deep: Math.min(fwy.half - d, d - ROOM.inner), y: fwy.y(s) };
		}
		for (const t of tracks) {
			const [s, o] = t.place(p[0], p[1]);
			if (Math.abs(o) < ROOM.rail - slack && s >= t.a && s <= t.b && Math.abs(t.y(s) - y) < 3.5) return { kind: 'rail', where: 'the railroad', deep: ROOM.rail - Math.abs(o), y: t.y(s) };
		}
		return null;
	};
	const drive = (q, slack = 0.04) => (q.e.drives || []).find((d) => !d.cross && !d.ramp && d.side === q.side && Math.abs(d.s - q.s) < d.hw - slack && q.o < KERB + q.e.sec.verge + q.e.sec.walk + 0.5);
	/** What each thing is in the way of: [{ what, p, kind, where, deep }]. */
	const look = (things) => {
		const out = [], rows = new Map();
		for (const t of things) {
			let worst = null;
			for (const p of t.soft ? [t.p] : t.high || t.low) {
				// What hangs may be well above the road that it is too low for.
				const r = road(p, t.y) || (t.box ? road(p, t.y - 3) : null);
				// A box high over the road is a canopy or a bridge.
				if (r && t.box && (t.y > r.y + ROOM.over || t.top < r.y + 0.3)) continue;
				if (r && (!worst || r.deep > worst.deep)) worst = r;
			}
			if (worst) { out.push({ t, what: t.what, p: t.p, ...worst }); continue; }
			if (!t.low || t.soft) continue;
			let row = null, gate = null;
			for (const p of t.low) {
				const q = beside(p, t.y);
				if (!q) continue;
				if (drive(q)) gate = q;
				if (row && (row.e !== q.e || row.side !== q.side)) continue;
				row ||= { e: q.e, side: q.side, s0: q.s, s1: q.s, o0: q.o, o1: q.o, t };
				row.s0 = Math.min(row.s0, q.s); row.s1 = Math.max(row.s1, q.s); row.o0 = Math.min(row.o0, q.o); row.o1 = Math.max(row.o1, q.o);
			}
			if (gate) { out.push({ t, what: t.what, p: t.p, kind: 'driveway', where: gate.e.name, deep: 1 }); continue; }
			if (row) { const k = `${row.e.id},${row.side}`; if (!rows.has(k)) rows.set(k, []); rows.get(k).push(row); }
		}
		for (const list of rows.values()) {
			const { e, side } = list[0], lo = KERB + e.sec.verge, hi = lo + e.sec.walk + (/^(downtown|mill)$/.test(e.district) ? 0.45 : 0);
			if (!(e.sec.walk > 0) || (e.oneWalk && side < 0)) continue;
			list.sort((a, b) => a.s0 - b.s0);
			const on = list.filter((q) => q.o1 > lo + 0.02 && q.o0 < hi - 0.02);
			for (const q of on) {
				// Two of them side by side leave less than each alone.
				const near = on.filter((k) => k.s0 < q.s1 + 0.6 && k.s1 > q.s0 - 0.6), by = near.map((k) => [k.o0, k.o1]).sort((a, b) => a[0] - b[0]);
				let most = 0, at = lo;
				for (const [a, b] of [...by, [hi, hi]]) { most = Math.max(most, Math.min(a, hi) - at); at = Math.max(at, b); }
				const least = Math.max(...near.map((k) => k.s1)) - Math.min(...near.map((k) => k.s0)) > ROOM.short ? ROOM.least : ROOM.pinch;
				if (most < Math.min(ROOM.walk, e.sec.walk) - 0.02) out.push({ t: q.t, what: q.t.what, p: q.t.p, kind: 'sidewalk', where: e.name, deep: ROOM.walk - most, tight: most >= Math.min(least, e.sec.walk) - 0.02, left: most, with: near.filter((k) => k !== q).map((k) => k.t.what) });
			}
			for (const q of list) for (const end of [0, 1]) {
				const x = e.ends[end].xw;
				if (!x || q.o0 > KERB + 1.2) continue;
				const a = end ? e.len - x[1] : x[0], b = end ? e.len - x[0] : x[1];
				if (q.s1 > a + 0.3 && q.s0 < b - 0.3) out.push({ t: q.t, what: q.t.what, p: q.t.p, kind: 'crosswalk', where: e.name, deep: Math.min(q.s1 - a, b - q.s0) });
			}
		}
		return out;
	};
	return { road, beside, drive, look, near };
}

/**
 * Puts what may move (`move`) a little aside when it is in the way, up to a meter or to its own `most`, and leaves out what may be left out (`drop`)
 * where that does not help. `by` says how far.
 */
export function settle(things, free) {
	const moved = [], dropped = [], shift = (t, d) => ({ ...t, p: add(t.p, d), low: t.low?.map((p) => add(p, d)), high: t.high?.map((p) => add(p, d)) });
	for (const { t } of free.look(things).filter((q) => !q.tight && (q.t.move || q.t.drop)).filter((q, i, all) => all.findIndex((k) => k.t === q.t) === i)) {
		const round = things.filter((k) => k !== t && !k.gone && Math.abs(k.p[0] - t.p[0]) < 25 && Math.abs(k.p[1] - t.p[1]) < 25);
		let best = null;
		for (let r = 0.1; r < (t.most || 1) + 0.05 && !best && t.move; r += 0.1) for (let a = 0; a < 16 && !best; a++) {
			const d = [Math.cos(a * Math.PI / 8) * r, Math.sin(a * Math.PI / 8) * r], q = shift(t, d);
			if (round.some((k) => k.low && k.low.some((p) => q.low.some((v) => Math.hypot(p[0] - v[0], p[1] - v[1]) < 0.3)))) continue;
			if (!free.look([q, ...round]).some((k) => k.t === q && !k.tight)) best = { d, r };
		}
		if (best) { t.move(best.d); Object.assign(t, shift(t, best.d), { by: best.r }); moved.push(t); }
		else if (t.drop) { t.drop(); dropped.push(t); }
	}
	return { moved, dropped };
}
