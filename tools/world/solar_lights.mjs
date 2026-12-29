// Street lights that run on the sun, for desert roads: a post of their own with a panel on top, a box with the battery
// halfway up and a small LED head. No wire goes to them, so they stand across the road from the power poles, few and far
// between, and stay lit when the power is out.
import { Kit, made, STEEL } from './mesh.mjs';
import { add, mul, dist, right, hash2 } from './util.mjs';

const GALV = made([0.56, 0.58, 0.59], STEEL), CONC = [0.55, 0.53, 0.49], BOX = [0.66, 0.67, 0.66], CELL = [0.018, 0.026, 0.055], FRAME = [0.62, 0.63, 0.64], DARK = [0.16, 0.165, 0.17];
const TALL = 7.4, ARM = 2.5, OVER = 6.7, EVERY = 240, APART = 150, TILT = 0.8;
/** The number of its head in PowerGrid.HEADS. */
export const HEAD = 7;

const box = (k, x0, y0, z0, x1, y1, z1, c, rough = 0.5) => k.box([x0, y0, z0], [x1, y1, z1], c, rough);

export const SOLAR = {
	// The front, the road, is to -Z.
	light_solar: (k) => {
		k.tube([[0, -0.4, 0], [0, 0.22, 0], [0, 0.26, 0]], [0.2, 0.2, 0.12], CONC, 0.9, 10);
		k.tube([[0, 0.2, 0], [0, TALL, 0]], [0.09, 0.055], GALV, 0.4, 8);
		k.tube([[0, OVER - 0.35, 0], [0, OVER + 0.02, -0.6], [0, OVER + 0.1, -1.5], [0, OVER, -ARM]], 0.03, GALV, 0.4, 6);
		// The battery and its controller, out of reach, with the clamps that hold them.
		box(k, -0.2, 3.3, 0.09, 0.2, 3.9, 0.36, BOX); box(k, -0.22, 3.88, 0.07, 0.22, 3.92, 0.40, BOX); box(k, 0.13, 3.55, 0.36, 0.16, 3.65, 0.38, DARK);
		for (const y of [3.42, 3.78]) box(k, -0.11, y, -0.1, 0.11, y + 0.04, 0.1, GALV);
		k.tube([[0.08, 3.9, 0.15], [0.09, 4.1, 0.07], [0.075, TALL - 0.1, 0.05]], 0.012, DARK, 0.6, 5);
	},
	// The panel by itself: it looks south whichever way the road goes. Its front, to -Z, is where the sun is.
	solar_panel: (k) => {
		const c = Math.cos(TILT), s = Math.sin(TILT), at = (x, u, h) => [x, TALL + 0.16 + u * s + h * c, u * c - h * s], S = k.get('flat');
		const flat = (x0, x1, u0, u1, h, col, up, rough) => { const q = [at(x0, u0, h), at(x1, u0, h), at(x1, u1, h), at(x0, u1, h)], n = [0, up * c, -up * s]; S.quad(...(up > 0 ? [q[3], q[2], q[1], q[0]] : q), Array(4).fill([col[0], col[1]]), [col[2], rough], n); };
		k.tube([[0, TALL - 0.06, 0], [0, TALL + 0.16, 0]], 0.06, GALV, 0.4, 8);
		flat(-0.62, 0.62, -0.42, 0.42, 0.02, FRAME, 1, 0.4); flat(-0.62, 0.62, -0.42, 0.42, -0.02, FRAME, -1, 0.4);
		for (let i = 0; i < 6; i++) for (const u of [-0.39, 0.01]) flat(-0.59 + i * 0.198, -0.41 + i * 0.198, u, u + 0.38, 0.026, CELL, 1, 0.15);
	},
	head_7: (k) => {
		box(k, -0.12, 0, -0.44, 0.12, 0.05, -0.02, DARK, 0.4); box(k, -0.045, -0.01, -0.06, 0.045, 0.06, 0.1, FRAME, 0.4);
		const t = new Kit();
		for (const x of [-0.06, 0.06]) t.box([x - 0.045, -0.008, -0.4], [x + 0.045, 0.002, -0.16], [1, 1, 1], 0.4);
		const l = k.get('lamp'), n = l.count; l.v.push(...t.s.flat.v); for (const i of t.s.flat.i) l.i.push(i + n);
	},
};

/**
 * Along each rural road, on the side without poles. `room(e, s, side, p)` says whether a post may stand there. Their numbers
 * come behind those of all other lights, which stay as they are for the games that were saved.
 */
export function solarLights({ net, G, width, roadY, put, solid, room, log }) {
	const had = [];
	const poles = []; for (let i = 0; i < G.poles.length; i += 10) poles.push([G.poles[i], G.poles[i + 2]]);
	for (const e of net.edges) {
		if (!e.rural || ['ramp', 'alley', 'freeway'].includes(e.cls) || e.len < 120) continue;
		const side = hash2(e.name.charCodeAt(0), e.name.length, 4) < 0.5 ? -1 : 1, n = Math.max(1, Math.round(e.len / EVERY));
		for (let k = 0; k < n; k++) for (const t of [0, 9, -9, 18, -18]) {
			const s = e.len * (k + 0.5) / n + t + (hash2(e.id, k, 31) - 0.5) * 40;
			if (s < 25 || s > e.len - 25) continue;
			const r = right(e.path.dir(s)), p = add(e.path.at(s), mul(r, side * (width(e, s, side) + 1.7))), f = mul(r, -side);
			if (had.some((q) => dist(q, p) < APART) || poles.some((q) => dist(q, p) < 9) || !room(e, s, side, p)) continue;
			const y = roadY(p), r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000, end = add(p, mul(f, ARM));
			had.push(p);
			put('light_solar', p, y, f); put('solar_panel', p, y, [0, 1]); solid(p, y);
			G.lights.push(r2(end[0]), r2(y + OVER), r2(end[1]), r3(f[0]), r3(f[1]), 1, HEAD, -1, e.id, r2(y));
			break;
		}
	}
	log(`solar lights: ${had.length} on desert roads`);
}
