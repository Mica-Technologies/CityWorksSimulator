// The pavement as it is drawn, and whether something solid stands on it. A street is laid as flat pieces from one station to
// the next, so on a bend its edge is a chord: what is placed by the street's own curve can come to stand inside the kerb line.
import { dist, sub, add, mul } from './util.mjs';

/** Parked cars, the soft posts of a bicycle lane, lids, and what hangs on a pole that is looked at itself. */
const FLAT = /^(car_|bike_post|basin|manhole|valve_box|vault_grate|pull_box|purple_strip|line_)/;
const CELL = 24;

const within = (p, ring) => {
	let on = false;
	for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
		const [a, b] = [ring[i], ring[j]];
		if (a[1] > p[1] !== b[1] > p[1] && p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]) on = !on;
	}
	return on;
};
const away = (p, a, b) => { const d = sub(b, a), l = d[0] * d[0] + d[1] * d[1], t = l ? Math.min(1, Math.max(0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / l)) : 0; return dist(p, add(a, mul(d, t))); };

/** The pavement of every street and junction. Call it once the stations and the outlines of the junctions are there. */
export function pavement(net, islands = []) {
	const dry = new Map();
	const cells = new Map(), key = (i, j) => i * 100003 + j, of = (v) => Math.floor(v / CELL);
	// `sides`: the edges of the piece that are a kerb line; its ends lie against the next piece.
	const file = (ring, sides, name, y, kind) => {
		const x = ring.map((p) => p[0]), z = ring.map((p) => p[1]), piece = { ring, sides, name, y, kind };
		for (let i = of(Math.min(...x) - 3); i <= of(Math.max(...x) + 3); i++) for (let j = of(Math.min(...z) - 3); j <= of(Math.max(...z) + 3); j++) { const k = key(i, j); if (!cells.has(k)) cells.set(k, []); cells.get(k).push(piece); }
	};
	for (const e of net.edges) for (let i = 1; i < e.st.length; i++) {
		const a = e.st[i - 1], b = e.st[i], at = (q, o) => add(q.p, mul(q.r, o)), L = at(a, -a.hl), M = at(b, -b.hl), Q = at(b, b.hr), P = at(a, a.hr);
		file([L, M, Q, P], [[L, M], [Q, P]], e.name, (a.yc + b.yc) / 2, e.cls === 'ramp' ? 'ramp' : 'street');
	}
	for (const n of net.nodes) if (n.ring) file(n.ring, n.kerbs, `the junction at ${n.legs.map((l) => l.e.name).filter((v, i, all) => all.indexOf(v) === i).join(' and ')}`, n.my, n.ctl === 'bulb' ? 'turnaround' : 'junction');
	for (const ring of islands) { const k = key(of(ring[0][0]), of(ring[0][1])); if (!dry.has(k)) dry.set(k, []); dry.get(k).push(ring); }
	const onIsland = (p) => { for (let i = -2; i <= 2; i++) for (let j = -2; j <= 2; j++) if ((dry.get(key(of(p[0]) + i, of(p[1]) + j)) || []).some((r) => within(p, r))) return true; return false; };
	/**
	 * How far inside the kerb line a place is: 0 beside the street, and on an island in the middle of it. With a height `h` only
	 * what lies about as high counts: under a bridge one is not on it.
	 */
	return (p, h = null) => {
		let near = cells.get(key(of(p[0]), of(p[1]))) || [];
		const on = near.filter((q) => (h === null || Math.abs(q.y - h) < 3) && within(p, q.ring));
		if (!on.length || onIsland(p)) return { in: 0 };
		if (h !== null) near = near.filter((q) => Math.abs(q.y - h) < 5);
		return { in: Math.min(9, ...near.flatMap((q) => q.sides.map(([a, b]) => away(p, a, b)))), street: on[0].name, y: on[0].y, kind: on[0].kind };
	};
}

export const solidKind = (name) => !FLAT.test(name);
