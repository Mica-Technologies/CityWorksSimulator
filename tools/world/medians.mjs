// Raised medians: a kerb round a strip of gravel between the two directions of a street, cut back beside its left-turn
// lanes, open at signals, at openings and at a railroad, and running on through a junction that has none.
import { mul, lerp, norm, right, mix } from './util.mjs';
import { centre, pocket } from './network.mjs';
import { REFUGE } from './midblock.mjs';

/** The kerb stands this far from the edge of the lane beside it; a street's own kerb is as near. */
const SHY = 0.25, RAIL = 9, GRAVEL = [0.4, 0.34, 0.265];

/** How far from the node at `end` the nose is: behind the stop line, so that whoever crosses or turns has the junction free. */
export const nose = (e, end) => { const E = e.ends[end]; return E.stop ? E.stop + 0.15 : E.xw ? E.xw[1] + 0.4 : (E.cut || 0) + 0.4; };
/** From where to where a median lies across the street at s, to the right of a to b. */
export const across = (e, s) => { const c = centre(e, s); return [pocket(e, s, 1) - c + SHY, c - pocket(e, s, 0) - SHY]; };

export function drawMedians({ net, onRoad, chunkAt, solid, KERB, UPN }) {
	const out = { count: 0, length: 0, islands: [] };
	/** One piece from a row of cross-sections: {p, q} its left and right foot on the road. */
	const piece = (rows) => {
		if (rows.length < 2) return;
		out.count++;
		const up = (v, h) => [v[0], v[1] + h, v[2]], flat = (v) => [v[0], v[2]];
		const quad = (c, mat, k, n, uv2) => { c.kit.get(mat).quad(k[0], k[1], k[2], k[3], k.map(flat), uv2, n); solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); };
		const col = rows.map(({ p, q }) => {
			const wide = Math.hypot(q[0] - p[0], q[2] - p[2]), r = norm([q[0] - p[0], q[2] - p[2]]), t = Math.min(0.16, wide * 0.3) / wide;
			const y = Math.max(p[1], q[1], (p[1] + q[1]) / 2) + KERB, at = (k, h) => [lerp(p[0], q[0], k), h, lerp(p[2], q[2], k)];
			return { p, q, r, wide, a: at(0.01, y), b: at(t, y), c: at(1 - t, y), d: at(0.99, y) };
		});
		for (let i = 0; i < col.length - 1; i++) {
			const A = col[i], B = col[i + 1], c = chunkAt(mix(flat(A.p), flat(B.q), 0.5)), n = [A.r[0], 0.05, A.r[1]];
			out.islands.push([A.p, B.p, B.q, A.q].map(flat));
			out.length += Math.hypot(B.p[0] - A.p[0], B.p[2] - A.p[2]);
			quad(c, 'kerb', [B.d, A.d, up(A.q, -0.05), up(B.q, -0.05)], n, [0, 0]);
			quad(c, 'kerb', [A.a, B.a, up(B.p, -0.05), up(A.p, -0.05)], [-n[0], 0.05, -n[2]], [0, 0]);
			quad(c, 'kerb', [A.a, B.a, B.b, A.b], UPN, [1, 0]);
			quad(c, 'kerb', [A.c, B.c, B.d, A.d], UPN, [1, 0]);
			const k = [A.b, B.b, B.c, A.c];
			if (Math.min(A.wide, B.wide) < 1.6) quad(c, 'concrete', k, UPN, [0.3, 0]);
			else { c.kit.get('flat').quad(k[0], k[1], k[2], k[3], Array(4).fill([GRAVEL[0], GRAVEL[1]]), [GRAVEL[2], 0.97], UPN); solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); }
		}
		for (const [C, first] of [[col[0], true], [col[col.length - 1], false]]) {
			const f = mul(right(C.r), first ? 1 : -1), c = chunkAt(flat(C.p));
			quad(c, 'kerb', first ? [C.d, C.a, up(C.p, -0.05), up(C.q, -0.05)] : [C.a, C.d, up(C.q, -0.05), up(C.p, -0.05)], [f[0], 0, f[1]], [0, 0]);
		}
	};
	const runs = (n) => (n.opening === 'closed' || n.ctl === 'free') && n.legs.filter((l) => l.e.sec.median).length === 2;
	// Where people cross in the middle of a block, and there is a lane for turning: an island on each side of the crosswalk.
	for (const e of net.edges) for (const x of e.crosses || []) if (x.isle && !x.isle.raised) for (const [a, b] of [[x.s - x.wide / 2 - REFUGE, x.s - x.wide / 2], [x.s + x.wide / 2, x.s + x.wide / 2 + REFUGE]]) {
		const ss = [a, ...e.st.map((q) => q.s).filter((s) => s > a + 0.3 && s < b - 0.3), b];
		piece(ss.map((s) => ({ p: onRoad(e, s, x.isle.l), q: onRoad(e, s, x.isle.r) })));
	}
	for (const e of net.edges) {
		if (!e.sec.median) continue;
		const from = [0, 1].map((end) => { const n = net.nodes[end === 0 ? e.a : e.b]; return n.ctl === 'gate' ? 0.1 : runs(n) ? e.ends[end].cut || 0 : nose(e, end); });
		const lo = from[0], hi = e.len - from[1], cuts = e.rail ? [[lo, e.rail.s - RAIL], [e.rail.s + RAIL, hi]] : [[lo, hi]];
		// The crosswalk goes through it on the level.
		for (const x of e.crosses || []) { const i = cuts.findIndex(([a, b]) => x.s > a && x.s < b); if (i >= 0) cuts.splice(i, 1, [cuts[i][0], x.s - x.wide / 2], [x.s + x.wide / 2, cuts[i][1]]); }
		for (const [a, b] of cuts) {
			if (b - a < 2) continue;
			const ss = [a, ...e.st.map((q) => q.s).filter((s) => s > a + 0.3 && s < b - 0.3), b];
			piece(ss.map((s) => { const [l, r] = across(e, s); return { p: onRoad(e, s, l), q: onRoad(e, s, r) }; }));
		}
	}
	for (const n of net.nodes) if (runs(n)) {
		// Straight on over the junction, on the pavement as it lies there.
		const [l, m] = n.legs.filter((q) => q.e.sec.median);
		const row = (g, flip) => { const s = g.end === 0 ? g.e.ends[0].cut || 0 : g.e.len - (g.e.ends[1].cut || 0), [a, b] = across(g.e, s), k = [onRoad(g.e, s, a), onRoad(g.e, s, b)]; return (g.end === 0) === flip ? { p: k[0], q: k[1] } : { p: k[1], q: k[0] }; };
		const A = row(l, false), B = row(m, true), half = (u, v) => { const t = mix([u[0], u[2]], [v[0], v[2]], 0.5); return [t[0], n.my ?? (u[1] + v[1]) / 2, t[1]]; };
		piece([A, { p: half(A.p, B.p), q: half(A.q, B.q) }, B]);
	}
	return out;
}
