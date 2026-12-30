// What stands on the banks of a river: rocks, reeds, brush, a tree that leans out over the water, and the railing, tables and
// viewing pieces of a walk beside it. Each that is seen from far off has a plainer one by the same name with `~far`.
import { rng } from './util.mjs';

const BLACK = [0.03, 0.032, 0.034], WOOD = [0.3, 0.19, 0.1];

/** A boulder: a ball of few faces, pushed in and out, flat below. Its color is the instance's own. */
function rock(k, seed, far, [w, h, d]) {
	const s = k.get('stone'), rows = far ? 2 : 4, n = far ? 5 : 9, r = rng(seed), at = [];
	const push = Array.from({ length: 64 }, () => r.range(0.78, 1.1));
	for (let i = 0; i <= rows; i++) for (let j = 0; j < n; j++) {
		const a = (i / rows) * 1.45 + 0.12, b = (j / n) * Math.PI * 2 + (i % 2) * 0.3, q = push[(i * n + j) % 64];
		at.push([Math.cos(b) * Math.sin(a) * w * q, Math.cos(a) * h * q - h * 0.18, Math.sin(b) * Math.sin(a) * d * q]);
	}
	const face = (a, b, c) => {
		const u = [0, 1, 2].map((i) => b[i] - a[i]), v = [0, 1, 2].map((i) => c[i] - a[i]), m = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]], l = Math.hypot(...m) || 1;
		const out = m[0] * (a[0] + b[0] + c[0]) + m[1] * (a[1] + b[1] + c[1] + h * 0.5) + m[2] * (a[2] + b[2] + c[2]) < 0 ? -1 : 1, nn = m.map((x) => (x / l) * out);
		// Between a cut stone and a round one: the light falls partly as on a ball.
		const vert = (p) => { const L = Math.hypot(p[0] / w, p[1] / h, p[2] / d) || 1, q = [p[0] / w / L, p[1] / h / L, p[2] / d / L].map((x, i) => x * 0.72 + nn[i] * 0.28), t = Math.hypot(...q); return s.vert(p, q.map((x) => x / t), [1, 1], [1, 2.92]); };
		const [i, j, e] = [a, b, c].map(vert);
		if (out > 0) s.tri(i, e, j); else s.tri(i, j, e);
	};
	const top = [0, h * 0.86, 0];
	for (let j = 0; j < n; j++) face(top, at[j], at[(j + 1) % n]);
	for (let i = 0; i < rows; i++) for (let j = 0; j < n; j++) { const a = at[i * n + j], b = at[i * n + (j + 1) % n], c = at[(i + 1) * n + (j + 1) % n], e = at[(i + 1) * n + j]; face(a, b, c); face(a, c, e); }
}

/** Reeds, cattails among them: thin blades, seen from both sides. */
function reeds(k, seed, far) {
	const s = k.get('flat'), r = rng(seed), n = far ? 8 : 22;
	for (let i = 0; i < n; i++) {
		const a = r() * 6.28, q = Math.sqrt(r()) * 0.85, x = Math.cos(a) * q, z = Math.sin(a) * q, h = r.range(0.9, 1.9), b = r() * 6.28, w = far ? 0.055 : 0.022, lean = r.range(0.05, 0.4);
		const u = [Math.cos(b) * w, 0, Math.sin(b) * w], tip = [x + Math.cos(a) * lean, h, z + Math.sin(a) * lean], mid = [x + Math.cos(a) * lean * 0.3, h * 0.55, z + Math.sin(a) * lean * 0.3], sh = r.range(0.7, 1.15);
		const c = r() < 0.3 ? [0.2 * sh, 0.17 * sh, 0.075 * sh] : [0.085 * sh, 0.135 * sh, 0.04 * sh], put = (p, m, y, on) => s.vert([p[0] + u[0] * m, p[1] + u[1] * m, p[2] + u[2] * m], [Math.sin(b) * 0.45 * on, 0.893, -Math.cos(b) * 0.45 * on], [c[0] * y, c[1] * y], [c[2] * y, 0.95]);
		// Each side has light of its own: mostly from above, and a little from where it looks.
		for (const on of [1, -1]) {
			const v = [put([x, -0.2, z], -1, 0.6, on), put([x, -0.2, z], 1, 0.6, on), put(mid, 0.9, 1, on), put(mid, -0.9, 1, on), put(tip, 0, 1.25, on)];
			for (const [d, e, f] of [[0, 1, 2], [0, 2, 3], [3, 2, 4]]) if (on > 0) s.tri(v[d], v[e], v[f]); else s.tri(v[d], v[f], v[e]);
		}
		if (!far && i % 5 === 0) k.tube([[x, h * 0.86, z], [x, h * 0.86 + 0.2, z]], 0.018, [0.12, 0.06, 0.03], 0.95, 5);
	}
}

/** 2.5 m of iron railing along x, from the foot of its post at 0: posts, a rail on top, a lower one, and bars between. */
function rail(k, far) {
	k.b(-0.035, 0, -0.035, 0.035, 1.12, 0.035, BLACK, 0.5, 'u');
	k.b(-0.02, 1.05, -0.03, 2.52, 1.1, 0.03, BLACK, 0.45, 'lr');
	if (far) return;
	k.b(-0.02, 0.12, -0.016, 2.52, 0.155, 0.016, BLACK, 0.5, 'lr');
	k.b(-0.02, 0.9, -0.012, 2.52, 0.93, 0.012, BLACK, 0.5, 'lr');
	const s = k.get('flat');
	for (let x = 0.156; x < 2.4; x += 0.156) for (const f of [1, -1]) s.quad([x - f * 0.009, 0.92, 0], [x + f * 0.009, 0.92, 0], [x + f * 0.009, 0.13, 0], [x - f * 0.009, 0.13, 0], Array(4).fill([BLACK[0], BLACK[1]]), [BLACK[2], 0.5], [0, 0, f]);
}

export const riverProps = ({ leaves }) => {
	const shrub = (k, seed, far) => {
		const r = rng(seed);
		leaves(k, r, [0, 0.8, 0], [1.25, 0.95, 1.15], far ? 7 : 20, far ? 1.05 : 0.68, [0.085, 0.165, 0.05]);
		if (!far) for (let i = 0; i < 4; i++) { const a = r() * 6.28; k.tube([[0, -0.2, 0], [Math.cos(a) * 0.6, 1, Math.sin(a) * 0.6]], [0.03, 0.012], [0.14, 0.1, 0.075], 0.95, 4, false, 'bark'); }
	};
	/** A silver maple that has grown toward the light over the water, which is at its front (-z). */
	const lean = (k, far) => {
		const r = rng(41), bark = [0.2, 0.17, 0.14], n = far ? 4 : 9;
		k.tube([[0, -0.6, 0.1], [0, 1.6, -0.3], [0.1, 3.4, -1.2], [0, 5.4, -2.6]], [0.42, 0.33, 0.27, 0.2], bark, 0.95, n, false, 'bark');
		k.tube([[0, 1.2, -0.2], [0.6, 3.6, 0.2], [1.1, 6.6, 0.5]], [0.24, 0.18, 0.1], bark, 0.95, far ? 3 : 7, false, 'bark');
		if (!far) for (const [x, y, z] of [[-1.8, 7.2, -4.4], [1.9, 7.4, -4.2], [0.2, 8.8, -3.2], [0, 5.6, -5.4]]) k.tube([[0, 5.2, -2.5], [x * 0.5, (5.2 + y) / 2 + 0.3, (z - 2.5) / 2], [x, y, z]], [0.15, 0.09, 0.03], bark, 0.95, 5, false, 'bark');
		leaves(k, r, [0, 7.4, -3.7], [3.9, 2.9, 3.5], far ? 22 : 46, far ? 2.5 : 1.8, [0.14, 0.225, 0.075]);
		leaves(k, r, [1.1, 7.8, 0.6], [2.4, 2.2, 2.3], far ? 9 : 20, far ? 2.0 : 1.45, [0.13, 0.215, 0.065]);
	};
	const table = (k, far) => {
		for (let i = 0; i < (far ? 1 : 5); i++) k.b(-0.9, 0.72, far ? -0.38 : -0.38 + i * 0.155, 0.9, 0.765, far ? 0.38 : -0.24 + i * 0.155, WOOD, 0.85);
		for (const z of [-0.72, 0.72]) k.b(-0.9, 0.42, z - 0.13, 0.9, 0.465, z + 0.13, WOOD, 0.85);
		for (const x of [-0.62, 0.62]) { k.b(x - 0.04, 0.33, -0.76, x + 0.04, 0.42, 0.76, WOOD, 0.9); k.tube([[x, -0.05, -0.55], [x, 0.72, -0.2]], 0.045, WOOD, 0.9, 4); k.tube([[x, -0.05, 0.55], [x, 0.72, 0.2]], 0.045, WOOD, 0.9, 4); }
	};
	const out = {
		river_rock_a: (k, far) => rock(k, 3, far, [0.62, 0.5, 0.52]), river_rock_b: (k, far) => rock(k, 11, far, [0.95, 0.42, 0.6]), river_rock_c: (k, far) => rock(k, 27, far, [0.5, 0.62, 0.7]),
		river_reeds: (k, far) => reeds(k, 5, far), river_shrub_a: (k, far) => shrub(k, 14, far), river_shrub_b: (k, far) => shrub(k, 31, far),
		tree_river: lean, river_rail: rail, river_table: table,
	};

	return Object.fromEntries(Object.entries(out).flatMap(([name, make]) => [[name, (k) => make(k, false)], [`${name}~far`, (k) => make(k, true)]]));
};
