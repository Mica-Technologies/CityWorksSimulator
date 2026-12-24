// A freeway or a railroad as one long line over the map: either `x(z)`, from the north edge to the south one, or
// `path`, a list of points in any direction. Places on it are `s`, meters along it (z itself for x(z)).
// `o` is meters to the side: positive is to the left of the way it runs, which for x(z) is east. `across` counts to the right.
import { Path, add, sub, mul, dot, norm, right } from './util.mjs';

export function line(def, half) {
	if (!def) return { none: true, a: -half, b: half, at: (z, o = 0) => [1e6 + o, z], place: (x, z) => [z, x - 1e6], off: (p) => p[0] - 1e6, s: (p) => p[1] };
	if (def.x) {
		const f = def.x, way = (z) => norm([f(z + 1) - f(z - 1), 2]);
		return {
			a: -half, b: half, way, left: () => [1, 0],
			at: (z, o = 0) => [f(z) + o, z],
			// The middle of the piece from z on, for the square it belongs to.
			mid: (z, more) => [f(z), z + more],
			across: (z, o) => { const r = right(way(z)); return [f(z) + r[0] * o, z + r[1] * o]; },
			place: (x, z) => [z, x - f(z)],
			off: (p) => p[0] - f(p[1]), s: (p) => p[1],
		};
	}
	// Only as much of the path as is on the map, in whole tens of meters.
	const P = new Path(def.path), on = P.stations(0, P.length, 5).filter((s) => P.at(s).every((v) => Math.abs(v) <= half));
	const a = Math.ceil(on[0] / 10) * 10, b = Math.floor(on[on.length - 1] / 10) * 10, pts = def.path;
	const segs = pts.slice(1).map((q, i) => { const d = norm(sub(q, pts[i])); return { p: pts[i], d, l: P.s[i + 1] - P.s[i], s: P.s[i], n: right(d) }; });
	const place = (x, z) => {
		let best = 1e18, out = null;
		for (const [i, g] of segs.entries()) {
			const v = [x - g.p[0], z - g.p[1]], t = dot(v, g.d), u = Math.max(i ? 0 : -1e9, Math.min(i < segs.length - 1 ? g.l : 1e9, t));
			const d = Math.hypot(t - u, dot(v, g.n));
			if (d < best) { best = d; out = [g.s + u, dot(v, g.n) > 0 ? -d : d]; }
		}
		return out;
	};
	const way = (s) => P.dir(Math.max(0, Math.min(P.length, s)), 6), across = (s, o) => add(P.at(s), mul(right(way(s)), o));
	return { path: P, a, b, way, left: (s) => mul(right(way(s)), -1), at: (s, o = 0) => across(s, -o), mid: (s, more) => P.at(s + more), across, place, off: (p) => place(p[0], p[1])[1], s: (p) => place(p[0], p[1])[0] };
}
