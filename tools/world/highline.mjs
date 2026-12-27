// The lines that bring power to the substations (`power.high: { kv: 69 }`): from the edge of the map to the nearest
// one, and from each to its neighbors, along the big streets. Where a street has wooden poles already, taller ones
// carry the high line over the wires that are there; elsewhere it has steel poles of its own beside the sidewalk.
// The game reads it from `high` in grid.json. A map that does not ask for it has none.
// And `substations: { apart: 1500, names: [...] }`: where they go, when the map does not say it one by one.
import { add, mul, dist, hash2 } from './util.mjs';

const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
/** The role of a pole that carries it, next to the ones in grid.mjs. */
export const HIGH = 128;
const APART = 78;                   // metres between steel poles
/** What a metre of each class of street costs: the line keeps to the big ones, and out of the middle of town. */
const COST = { main: 1, major: 1, industrial: 1.1, minor: 1.3, collector: 2 };

/** Places for substations over a map, about `apart` metres from each other, the ones with the most streets first. */
export function spreadYards(net, { apart, names }) {
	const cells = new Map(), row = apart * 0.866;
	for (const e of net.edges) {
		if (e.cls === 'ramp' || e.rural) continue;
		const p = e.path.at(e.len / 2), j = Math.round(p[1] / row), i = Math.round(p[0] / apart - (j & 1) / 2), k = `${i},${j}`, c = cells.get(k) || { x: 0, z: 0, len: 0 };
		c.x += p[0] * e.len; c.z += p[1] * e.len; c.len += e.len;
		cells.set(k, c);
	}
	const most = Math.max(...[...cells.values()].map((c) => c.len)), out = [];
	for (const c of [...cells.values()].filter((c) => c.len > most * 0.2).sort((a, b) => b.len - a.len)) {
		const p = [c.x / c.len, c.z / c.len];
		if (!out.some((q) => dist(q, p) < apart * 0.6)) out.push(p);
	}
	if (out.length > names.length) throw new Error(`${out.length} substations ${apart} m apart need as many names, and there are ${names.length}`);
	return out.map((p, i) => ({ id: String.fromCharCode(65 + i), name: names[i], near: p.map(Math.round) }));
}

/** The cheapest way along the streets from a corner to any that `there` accepts: the streets, each with the corner it begins at. */
function way(net, legs, from, there) {
	const D = new Map([[from, 0]]), via = new Map(), done = new Set();
	for (;;) {
		let n = -1, d = Infinity;
		for (const [k, v] of D) if (!done.has(k) && v < d) { d = v; n = k; }
		if (n < 0) return null;
		if (there(n)) { const out = []; for (let k = n; via.has(k); k = via.get(k)[1]) out.unshift(via.get(k)); return out; }
		done.add(n);
		for (const [e, m] of legs[n]) { const c = d + e.len * (COST[e.cls] || 3) * (['downtown', 'mill'].includes(e.district) ? 3 : 1); if (c < (D.get(m) ?? Infinity)) { D.set(m, c); via.set(m, [e, n]); } }
	}
}

/** `poles` is the flat list of grid.json. `spot(e, s, side, o, hw)` takes a free place beside the sidewalk or gives null. */
export function layHigh({ MAP, net, yards, poles, spot, put, solid, log }) {
	const kv = MAP.power?.high?.kv;
	if (!kv || !yards.length) return null;
	const legs = net.nodes.map(() => []), at = [], of = [], spans = [], taken = new Map(), byEdge = new Map();
	for (const e of net.edges) if (e.cls !== 'ramp') { legs[e.a].push([e, e.b]); legs[e.b].push([e, e.a]); }
	for (let i = 0; i < poles.length; i += 10) (byEdge.get(poles[i + 5]) || byEdge.set(poles[i + 5], []).get(poles[i + 5])).push(i);
	let wood = 0, steel = 0, longest = 0;
	const point = (p, y, f, kind, e = -1) => of.push(e) && at.push([r2(p[0]), r2(y), r2(p[1]), r3(f[0]), r3(f[1]), kind]) - 1;
	const join = (a, b) => { if (a !== b && !spans.some(([c, d]) => (c === a && d === b) || (c === b && d === a))) { spans.push([a, b]); longest = Math.max(longest, dist([at[a][0], at[a][2]], [at[b][0], at[b][2]])); } };
	/** The poles of a street, from its first corner to its second. */
	const along = (e) => {
		if (taken.has(e.id)) return taken.get(e.id);
		const out = [];
		for (const i of byEdge.get(e.id) || []) {
			const p = [poles[i], poles[i + 2]], f = [poles[i + 3], poles[i + 4]];
			poles[i + 7] |= HIGH;
			put('pole_high', p, poles[i + 1], f);
			out.push(point(p, poles[i + 1], f, 0, e.id)); wood++;
		}
		if (!out.length) {
			const side = hash2(e.name.length, e.name.charCodeAt(0), 21) < 0.5 ? 1 : -1, lo = (e.ends[0].cut || 0) + 8, hi = e.len - (e.ends[1].cut || 0) - 8, n = Math.max(1, Math.round((hi - lo) / APART));
			for (let k = 0; k <= n; k++) {
				let q = null;
				const s = lo + ((hi - lo) * k) / n;
				for (const d of [0, 5, -5, 10, -10, 16, -16]) q ||= s + d > lo - 1 && s + d < hi + 1 ? spot(e, s + d, side, 0.75, 0.45) : null;
				if (!q) continue;
				put('pole_steel', q.p, q.y, q.f);
				solid(q.p, q.y + 3, 0.3, 3, 0.3, q.f);
				out.push(point(q.p, q.y, q.f, 1, e.id)); steel++;
			}
		}
		for (let k = 1; k < out.length; k++) join(out[k - 1], out[k]);
		taken.set(e.id, out);
		return out;
	};
	/** A run of streets, one after the other. Returns its first pole and its last. */
	const run = (list) => {
		let first = -1, last = -1;
		for (const [e, from] of list) {
			const l = along(e), l_ = e.a === from ? l : l.slice().reverse();
			if (!l_.length) continue;
			if (last >= 0) join(last, l_[0]);
			if (first < 0) first = l_[0];
			last = l_.at(-1);
		}
		return [first, last];
	};
	// Where the line stands in the yard: the steel pole behind the big transformers (`substation` in line_prefabs.mjs).
	const own = yards.map((y) => { const x = [-y.f[1], y.f[0]]; return point(add(add(y.m, mul(x, -14)), mul(y.f, -25.8)), y.y, y.f, 2); });
	const near = (i, j) => { if (j >= 0) join(own[i], j); };
	const gates = new Set(net.nodes.map((n, i) => (n.gate || legs[i].length === 1 ? i : -1)).filter((i) => i >= 0));
	// The nearest to the edge of the map gets the line from outside. The others are joined on, each to the nearest that has one.
	const out = yards.map((y) => way(net, legs, y.root, (n) => gates.has(n))), len = (l) => (l ? l.reduce((a, [e]) => a + e.len, 0) : Infinity);
	const first = out.reduce((b, l, i) => (len(l) < len(out[b]) ? i : b), 0), has = new Set([first]);
	if (out[first]?.length) near(first, run(out[first])[0]);
	while (has.size < yards.length) {
		let best = null;
		for (let i = 0; i < yards.length; i++) if (!has.has(i)) for (const j of has) { const d = dist(yards[i].m, yards[j].m); if (!best || d < best[0]) best = [d, i, j]; }
		const [, i, j] = best, l = way(net, legs, yards[i].root, (n) => n === yards[j].root);
		has.add(i);
		if (!l) { log(`no way for the high line to ${yards[i].name}`); continue; }
		const [a, b] = run(l);
		if (a < 0) join(own[i], own[j]); else { near(i, a); near(j, b); }
	}
	log(`high line: ${kv} kV, ${wood} wooden poles made taller, ${steel} of steel, ${spans.length} spans, the longest ${Math.round(longest)} m`);
	// `of`: the street each stands in, -1 for the frames in the yards.
	return { kv, at: at.flat(), of, spans: spans.flat() };
}
