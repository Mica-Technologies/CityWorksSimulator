// The pavement of the junctions as it is drawn, asked for its height. Whatever goes through a junction takes its height from
// here: on a slope a line from the lane it leaves to the lane it comes to hangs in the air, or runs under the road.
import { dist, dot, sub, lerp, clamp } from './util.mjs';

/** The shares of three corners in a place, or null outside of them. */
function within([a, b, c], p) {
	const d = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2]);
	if (Math.abs(d) < 1e-9) return null;
	const u = ((b[2] - c[2]) * (p[0] - c[0]) + (c[0] - b[0]) * (p[1] - c[2])) / d, v = ((c[2] - a[2]) * (p[0] - c[0]) + (a[0] - c[0]) * (p[1] - c[2])) / d;
	return u > -1e-3 && v > -1e-3 && u + v < 1.001 ? a[1] * u + b[1] * v + c[1] * (1 - u - v) : null;
}
/** The height of a junction at a place, by the triangles in its `fan`; null beside it. */
export function onFan(n, p) {
	for (const t of n.fan || []) { const y = within(t, p); if (y !== null) return y; }
	return null;
}
/** The height of a street at a place that lies between two of its stations, looked for from the end that meets `n`; null beside it. */
export function onStreet(e, n, p) {
	const S = e.st, back = n.id === e.b && !(n.id === e.a && dist(S[0].p, p) < dist(S[S.length - 1].p, p));
	for (let k = 0; k < S.length - 1; k++) {
		const i = back ? S.length - 2 - k : k, a = S[i], b = S[i + 1], d = sub(b.p, a.p), t = dot(sub(p, a.p), d) / (dot(d, d) || 1);
		if (dist(a.p, p) > 60 && dist(b.p, p) > 60) return null;
		if (t < -0.02 || t > 1.02) continue;
		const u = clamp(t, 0, 1), q = [lerp(a.p[0], b.p[0], u), lerp(a.p[1], b.p[1], u)], r = [lerp(a.r[0], b.r[0], u), lerp(a.r[1], b.r[1], u)], o = dot(sub(p, q), r);
		const w = o > 0 ? lerp(a.hr, b.hr, u) : lerp(a.hl, b.hl, u);
		if (Math.abs(o) > w + 0.3) continue;
		return lerp(lerp(a.yc, b.yc, u), o > 0 ? lerp(a.yr, b.yr, u) : lerp(a.yl, b.yl, u), clamp(Math.abs(o) / w, 0, 1));
	}
	return null;
}
const NEAR = 0.015;
/**
 * A way through junction `n` with its heights, as [x, y, z] points: between two points it stays within NEAR of the pavement.
 * `streets` are the ones it comes from and goes to, `guess(t)` is for where nothing is drawn.
 */
export function wayOver(n, pts, streets, guess) {
	const at = (p, t) => { const f = onFan(n, p); if (f !== null) return f; for (const e of streets) { const y = onStreet(e, n, p); if (y !== null) return y; } return guess(t); };
	const m = pts.length - 1, out = [], P = pts.map((p, i) => [p[0], at(p, i / m), p[1]]);
	const mid = (a, b, u) => a.map((v, i) => lerp(v, b[i], u));
	const between = (a, b, ta, tb, deep) => {
		const L = Math.hypot(b[0] - a[0], b[2] - a[2]), n2 = Math.ceil(L / 0.5);
		let worst = NEAR, w = null;
		for (let k = 1; k < n2; k++) { const u = k / n2, q = mid(a, b, u), t = lerp(ta, tb, u), y = at([q[0], q[2]], t); if (Math.abs(y - q[1]) > worst) { worst = Math.abs(y - q[1]); w = [[q[0], y, q[2]], t]; } }
		if (w && deep < 8) { between(a, w[0], ta, w[1], deep + 1); between(w[0], b, w[1], tb, deep + 1); } else out.push(b);
	};
	out.push(P[0]);
	for (let i = 0; i < m; i++) between(P[i], P[i + 1], i / m, (i + 1) / m, 0);
	return out;
}
