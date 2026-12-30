// What sees the traffic, and what it leaves in the road: saw cuts filled with sealant over loops of
// wire, and the round patches over wireless sensors.
import { sub, dot, lerp, clamp, right, hash2 } from './util.mjs';

/**
 * How one signal sees its traffic. Short and old poles have wire in the road; the rest have what was
 * being bought when they were last done. `scars` is an old set of loops that nothing listens to now.
 */
export function detection(n, style, era, mph, district) {
	const h = hash2(n.id, 71, 5), g = hash2(n.id, 19, 8), w = hash2(n.id, 7, 31);
	const pick = (list) => { let t = 0; for (const [k, p] of list) { t += p; if (h < t) return k; } return list[list.length - 1][0]; };
	let kind;
	if (style === 'post') kind = pick([['loop', 0.78], ['puck', 0.22]]);
	else if (style === 'span') kind = pick([['loop', 0.6], ['puck', 0.14], ['fisheye', 0.12], ['motion', 0.14]]);
	else if (style === 'galvanized' && era < 0.25) kind = pick([['loop', 0.5], ['bullet', 0.26], ['fisheye', 0.12], ['puck', 0.12]]);
	else if (style === 'west') kind = pick([['bullet', 0.32], ['loop', 0.24], ['radar', 0.16], ['hybrid', 0.10], ['thermal', 0.08], ['puck', 0.10]]);
	else kind = pick([['bullet', 0.25], ['fisheye', 0.21], ['loop', 0.17], ['radar', 0.14], ['hybrid', 0.09], ['thermal', 0.06], ['puck', 0.08]]);
	// Where cars are fast some of the old loops have been given up for a radar on the wire. Cameras stay off it, for it moves.
	if (style === 'span' && kind === 'loop' && mph >= 40 && hash2(n.id, 43, 17) > 0.4) kind = 'radar';
	if (kind === 'radar' && mph < 35) kind = 'fisheye';
	const shape = w < 0.34 ? 'square' : w < 0.62 ? 'quad' : w < 0.82 ? 'round' : 'diamond';
	return { kind, shape, make: Math.floor(g * 3), scars: kind !== 'loop' && g < 0.42 && district !== 'office' };
}

const W = 1.83, H = W / 2;

export function drawLoops(signals, net, { onRoad, chunkAt }) {
	let cuts = 0;
	const UP = [0, 1, 0];
	for (const s of signals) {
		const { kind, shape, scars } = s.detection;
		if (kind !== 'loop' && kind !== 'puck' && !scars) continue;
		for (const a of s.approaches) for (const q of a.detectors) {
			const L = net.lanes[q.lane], e = net.edges[L.edge], sgn = L.dir === 0 ? 1 : -1, last = L.pts[L.pts.length - 1];
			// Along the lane from the stop line back, and across it to the driver's right.
			const off = L.pts.map((p) => { const c = e.path.at(p[2]); return [p[2], dot(sub([p[0], p[1]], c), right(e.path.dir(p[2])))]; });
			const at = (d, x) => {
				const t = clamp(last[2] - sgn * d, e.st[0].s, e.st[e.st.length - 1].s);
				let i = 1;
				while (i < off.length - 1 && (off[i][0] - t) * sgn < 0) i++;
				const [s0, o0] = off[i - 1], [s1, o1] = off[i];
				return [t, lerp(o0, o1, clamp((t - s0) / ((s1 - s0) || 1), 0, 1)) + sgn * x];
			};
			const S = chunkAt(e.path.at(at(-q.at, 0)[0])).kit.get('sealant');
			const old = scars && kind !== 'loop' ? 1 : 0, age = clamp(e.age * 0.2 + old * 0.4, 0, 1);
			const quad = (p) => {
				const v = p.map(([d, x]) => { const [t, o] = at(d, x); return onRoad(e, t, o, 0.008); });
				const u = [v[1][0] - v[0][0], v[1][2] - v[0][2]], w = [v[2][0] - v[0][0], v[2][2] - v[0][2]];
				const o = u[1] * w[0] - u[0] * w[1] < 0 ? v : [v[0], v[3], v[2], v[1]];
				S.quad(o[0], o[1], o[2], o[3], o.map((k) => [k[0], k[2]]), [age, 0], UP);
			};
			/** One saw cut, a hair past both ends, as the blade leaves it. */
			const cut = (d0, x0, d1, x1, over = 0.05) => {
				const l = Math.hypot(d1 - d0, x1 - x0), ud = (d1 - d0) / l, ux = (x1 - x0) / l, h = 0.012, m = Math.max(1, Math.ceil((l + over * 2) / 3));
				for (let i = 0; i < m; i++) {
					const f = -over + (l + over * 2) * i / m, g = -over + (l + over * 2) * (i + 1) / m;
					quad([[d0 + ud * f - ux * h, x0 + ux * f + ud * h], [d0 + ud * g - ux * h, x0 + ux * g + ud * h], [d0 + ud * g + ux * h, x0 + ux * g - ud * h], [d0 + ud * f + ux * h, x0 + ux * f - ud * h]]);
				}
				cuts++;
			};
			const ring = (d, x, r, n, h) => { for (let i = 0; i < n; i++) { const t = i / n * Math.PI * 2, u = (i + 1) / n * Math.PI * 2, P = (k, a2) => [d + Math.cos(a2) * k, x + Math.sin(a2) * k]; quad([P(r - h, t), P(r - h, u), P(r + h, u), P(r + h, t)]); } };
			const near = -q.at - q.len, far = -q.at;         // the end by the stop line, and the end up the road
			if (kind === 'puck' && !old) {
				for (const d of q.mode === 'pulse' ? [near + 0.9] : [near + 1, near + 3.4, near + 5.8]) {
					for (let i = 0; i < 8; i++) { const t = i / 8 * Math.PI * 2, u = (i + 1) / 8 * Math.PI * 2; quad([[d, 0], [d + Math.cos(t) * 0.055, Math.sin(t) * 0.055], [d + Math.cos((t + u) / 2) * 0.055, Math.sin((t + u) / 2) * 0.055], [d + Math.cos(u) * 0.055, Math.sin(u) * 0.055]]); }
				}
				if (!scars) continue;
			}
			if (kind === 'puck' && !scars) continue;
			const box = (d0, d1) => {
				cut(d0, -H, d1, -H); cut(d0, H, d1, H); cut(d0, -H, d0, H); cut(d1, -H, d1, H);
				// The corners are crossed, so that no wire bends round a sharp edge.
				for (const [d, m] of [[d0, 1], [d1, -1]]) for (const x of [-1, 1]) cut(d + m * 0.22, x * H, d, x * (H - 0.22), 0.04);
			};
			const many = q.len < 3 ? 1 : Math.max(2, Math.round(q.len / 3.6));
			const spots = many === 1 ? [(near + far) / 2] : Array.from({ length: many }, (_, i) => near + H + (far - near - W) * i / (many - 1));
			if (shape === 'quad' && q.len > 3) { box(near, far); cut(near, 0, far, 0); }
			else if (shape === 'round') for (const d of spots) ring(d, 0, H, 20, 0.012);
			else if (shape === 'diamond') for (const d of spots) for (const [i, k] of [[0, 1], [1, 2], [2, 3], [3, 0]]) { const c = [[H, 0], [0, H], [-H, 0], [0, -H]]; cut(d + c[i][0], c[i][1], d + c[k][0], c[k][1]); }
			else for (const d of spots) box(d - H, d + H);
			// One in line joins the next, and one straight cut takes the pair of wires to the kerb.
			if (shape !== 'quad' || q.len < 3) for (let i = 1; i < spots.length; i++) cut(spots[i - 1] + H, 0.1, spots[i] - H, 0.1, 0);
			const d = spots[spots.length - 1], from = shape === 'round' || shape === 'diamond' ? [d, H] : [q.len < 3 ? d + H : far, H];
			const [t, o] = at(from[0], 0), kerb = kerbAt(e, t, sgn) - Math.abs(o) * Math.sign(o * sgn || 1);
			if (kerb > H + 0.4) cut(from[0], from[1], from[0] + 0.25, kerb - 0.12, 0);
		}
	}
	return cuts;
	function kerbAt(e, t, sgn) { let i = 0; while (i < e.st.length - 2 && e.st[i + 1].s < t) i++; const k = e.st[i]; return sgn > 0 ? k.hr : k.hl; }
}
