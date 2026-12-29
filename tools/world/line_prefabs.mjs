// The power company's hardware: poles and what hangs on them, street lights, cabinets and the substation.
// Each is modelled about its foot with its front to -Z, like the rest in prefabs.mjs. The head of a street
// light is a piece of its own, about the end of its arm, so that the game can change one for another.
import { Kit, made, STEEL, WOOD_UP, WOOD_LYING } from './mesh.mjs';

const WOOD = made([0.235, 0.185, 0.14], WOOD_UP), ARM = made(WOOD, WOOD_LYING), GALV = made([0.56, 0.58, 0.59], STEEL), BLACK = [0.022, 0.022, 0.024], CONC = [0.5, 0.49, 0.47];
const GREY = [0.46, 0.48, 0.49], PALE = [0.58, 0.60, 0.61], PORC = [0.30, 0.19, 0.14], GLAZE = [0.52, 0.55, 0.58], GREEN = [0.085, 0.16, 0.105], COPPER = [0.45, 0.24, 0.12], CABLE = [0.03, 0.03, 0.032];
const YELLOW = [0.75, 0.55, 0.05], RED = [0.55, 0.05, 0.04];

const b = (k, x0, y0, z0, x1, y1, z1, c, rough = 0.6, skip = '') => k.box([x0, y0, z0], [x1, y1, z1], c, rough, skip);
/** A stack of sheds, as insulators and arrestors have. */
function sheds(k, x, y0, y1, z, r, n, c = GLAZE) {
	const p = [], q = [], h = (y1 - y0) / n;
	for (let i = 0; i < n; i++) { p.push([x, y0 + i * h, z], [x, y0 + (i + 0.25) * h, z], [x, y0 + (i + 0.8) * h, z]); q.push(r * 0.55, r, r * 0.5); }
	p.push([x, y1, z]); q.push(r * 0.5);
	k.tube(p, q, c, 0.25, 8);
}
/** A cutout: a porcelain post on a bracket with the fuse tube at an angle in front of it. */
function cutout(k, x, y, z) {
	b(k, x - 0.02, y - 0.02, z, x + 0.02, y + 0.02, z + 0.24, GALV);
	k.tube([[x, y - 0.17, z + 0.05], [x, y + 0.17, z - 0.03]], 0.045, PORC, 0.25, 8);
	for (const t of [-0.1, 0, 0.1]) k.tube([[x, y + t - 0.012, z + 0.01 - t * 0.24], [x, y + t + 0.012, z + 0.01 - t * 0.24]], 0.066, PORC, 0.25, 8);
	k.tube([[x, y - 0.19, z - 0.06], [x, y + 0.17, z - 0.15]], 0.014, [0.6, 0.58, 0.5], 0.5, 6);
	b(k, x - 0.02, y + 0.15, z - 0.17, x + 0.02, y + 0.19, z, COPPER, 0.35);
	b(k, x - 0.02, y - 0.21, z - 0.08, x + 0.02, y - 0.17, z + 0.07, COPPER, 0.35);
}
function pole(k, three) {
	k.tube([[0, -1, 0], [0, three ? 11.6 : 11.75, 0]], [0.165, 0.11], WOOD, 0.95, 8);
	if (three) {
		b(k, -1.2, 10.75, -0.13, 1.2, 10.87, -0.02, ARM, 0.95);
		for (const s of [-1, 1]) k.tube([[s * 0.7, 10.76, -0.12], [0, 10.15, -0.12]], 0.018, GALV, 0.5, 4);
		for (const x of [-1.1, -0.45, 1.1]) { k.tube([[x, 10.87, -0.075], [x, 10.95, -0.075]], 0.012, GALV, 0.4, 5); sheds(k, x, 10.93, 11.04, -0.075, 0.065, 2); }
	} else { k.tube([[0, 11.5, -0.13], [0, 11.86, -0.13]], 0.012, GALV, 0.4, 5); sheds(k, 0, 11.82, 11.96, -0.13, 0.07, 2); }
	// The neutral, the house wires and the telephone, each on its own spool.
	for (const [y, c] of [[9.45, GALV], [8.7, GALV], [7.2, BLACK], [6.8, BLACK]]) b(k, -0.04, y - 0.05, -0.2, 0.04, y + 0.05, -0.12, c, 0.5);
	// The number plate, and the wire to the ground rod.
	b(k, -0.07, 1.72, -0.168, 0.07, 1.98, -0.158, [0.72, 0.73, 0.72], 0.4);
	k.tube([[0.14, 0, 0.05], [0.125, 3, 0.05]], 0.006, COPPER, 0.5, 4, false);
}
function can(k, r, h, x, y) {
	k.tube([[x, y, 0], [x, y + h, 0], [x, y + h + 0.05, 0]], [r, r, r * 0.86], GREY, 0.45, 14);
	k.tube([[x, y + h * 0.2, 0], [x, y + h * 0.2 + 0.03, 0]], r + 0.012, GREY, 0.45, 14);
	b(k, 0.08, y + 0.12, -0.05, x - r + 0.03, y + 0.2, 0.05, GALV); b(k, 0.08, y + h - 0.2, -0.05, x - r + 0.03, y + h - 0.12, 0.05, GALV);
	sheds(k, x, y + h + 0.04, y + h + 0.3, 0, 0.05, 3, GLAZE);
	for (const z of [-0.09, 0, 0.09]) { k.tube([[x + r - 0.02, y + h - 0.16, z], [x + r + 0.09, y + h - 0.16, z]], 0.022, PORC, 0.3, 6); k.tube([[x + r + 0.08, y + h - 0.16, z], [x + r * 0.9, y - 0.12, z * 1.5 - 0.1], [0.12, 8.76, -0.14]], 0.009, CABLE, 0.7, 4, false); }
}
function transformer(k, big) {
	const r = big ? 0.29 : 0.225, h = big ? 1.1 : 0.9, x = 0.16 + r + 0.06, y = big ? 8.95 : 9.1;
	can(k, r, h, x, y);
	cutout(k, -0.34, 10.5, -0.12);
	b(k, -0.4, 10.46, 0.1, 0.1, 10.52, 0.16, GALV);
	sheds(k, x + 0.02, y + h * 0.55, y + h * 0.55 + 0.28, -r - 0.07, 0.045, 4, [0.33, 0.35, 0.37]);
	k.tube([[-0.34, 10.3, -0.12], [-0.1, 10.15, -0.2], [x, y + h + 0.31, 0]], 0.006, COPPER, 0.5, 4, false);
	k.tube([[-0.34, 10.68, -0.12], [-0.4, 10.9, -0.1], [-0.45, 11.0, -0.07]], 0.006, COPPER, 0.5, 4, false);
	k.tube([[x, y + h * 0.55 + 0.28, -r - 0.07], [x, y + h + 0.31, 0]], 0.006, COPPER, 0.5, 4, false);
}
const lens = (k, f) => { const t = new Kit(); f(t); const s = k.get('lamp'), at = s.count; s.v.push(...t.s.flat.v); for (const i of t.s.flat.i) s.i.push(i + at); };
/** The photocell: a small cup on top that switches the light. */
const eye = (k, y, z, c = [0.30, 0.33, 0.36]) => k.tube([[0, y, z], [0, y + 0.075, z], [0, y + 0.085, z]], [0.042, 0.042, 0.03], c, 0.5, 10);

/** The arm of a street light: out from its pole at a height, in one sweep. */
function arm(k, y, z0, r) {
	const p = [], q = [];
	for (let i = 0; i <= 9; i++) { const t = i / 9, u = 1 - (1 - t) ** 2.4; p.push([0, y + 0.62 * u, z0 + (-r - z0) * t]); q.push(0.036 - 0.006 * t); }
	k.tube(p, q, GALV, 0.45, 8);
}

const W1 = [1, 1, 1];
const HEAD = {
	// An old cobra head: a rounded back, a big prismatic bowl under it.
	head_0: (k) => {
		k.tube([[0, 0.02, 0.1], [0, 0.03, -0.1], [0, 0.05, -0.36], [0, 0.03, -0.6], [0, 0, -0.68]], [0.06, 0.11, 0.155, 0.12, 0.03], PALE, 0.45, 12);
		lens(k, (t) => t.tube([[0, -0.05, -0.38], [0, -0.13, -0.38], [0, -0.17, -0.38]], [0.145, 0.11, 0.03], W1, 0.4, 12)); eye(k, 0.17, -0.2);
	},
	// The next model: a flatter one with a shallow glass.
	head_1: (k) => {
		b(k, -0.14, -0.03, -0.66, 0.14, 0.1, -0.14, GREY, 0.45); b(k, -0.07, 0, -0.16, 0.07, 0.08, 0.1, GREY, 0.45);
		lens(k, (t) => { t.tube([[0, -0.03, -0.42], [0, -0.075, -0.42]], [0.13, 0.08], W1, 0.4, 14); }); eye(k, 0.1, -0.3);
	},
	head_2: (k) => {
		b(k, -0.15, 0.0, -0.62, 0.15, 0.055, -0.1, GREY, 0.4); b(k, -0.05, -0.01, -0.12, 0.05, 0.06, 0.1, GREY, 0.4);
		for (let i = 0; i < 7; i++) b(k, -0.14, 0.055, -0.58 + i * 0.05, 0.14, 0.085, -0.565 + i * 0.05, GREY, 0.4);
		lens(k, (t) => { for (const x of [-0.07, 0.07]) t.box([x - 0.05, -0.008, -0.58], [x + 0.05, 0.002, -0.24], W1, 0.4); }); eye(k, 0.055, -0.17);
	},
	head_3: (k) => {
		k.tube([[0, 0.02, 0.1], [0, 0.02, -0.12]], 0.045, BLACK, 0.5, 8); b(k, -0.19, 0.0, -0.5, 0.19, 0.045, -0.1, [0.16, 0.165, 0.17], 0.4);
		for (const x of [-0.13, 0, 0.13]) b(k, x - 0.012, 0.045, -0.48, x + 0.012, 0.09, -0.12, [0.16, 0.165, 0.17], 0.4);
		lens(k, (t) => { for (const z of [-0.42, -0.3, -0.18]) t.box([-0.15, -0.008, z - 0.045], [0.15, 0.002, z + 0.045], W1, 0.4); }); eye(k, 0.045, -0.44);
	},
	head_4: (k) => post(k, false), head_5: (k) => post(k, true),
	// A flood, tipped down at a yard.
	head_6: (k) => {
		k.tube([[0, 0, 0.1], [0, 0.02, -0.05], [0, 0.02, -0.12]], 0.03, GALV, 0.5, 6);
		const a = 0.7, turn = (s) => { for (let i = 0; i < s.count; i++) { const o = i * 10; for (const q of [0, 3]) { const y = s.v[o + q + 1], z = s.v[o + q + 2]; s.v[o + q + 1] = y * Math.cos(a) + z * Math.sin(a); s.v[o + q + 2] = -y * Math.sin(a) + z * Math.cos(a); } s.v[o + 2] -= 0.22; s.v[o + 1] -= 0.02; } return s; };
		const put = (to, s) => { const at = to.count; to.v.push(...s.v); for (const i of s.i) to.i.push(i + at); };
		const t = new Kit(); t.box([-0.22, -0.17, -0.12], [0.22, 0.17, 0.1], GREY, 0.5); t.box([-0.25, -0.2, -0.14], [0.25, 0.2, -0.115], GREY, 0.5);
		put(k.get('flat'), turn(t.s.flat));
		const g = new Kit(); g.box([-0.22, -0.17, -0.15], [0.22, 0.17, -0.14], W1, 0.4); put(k.get('lamp'), turn(g.s.flat)); eye(k, 0.05, -0.05);
	},
};
function post(k, led) {
	if (!led) lens(k, (t) => t.tube([[0, 0, 0], [0, 0.18, 0], [0, 0.45, 0], [0, 0.64, 0]], [0.12, 0.21, 0.19, 0.07], W1, 0.4, 12));
	else { for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2 + 0.78; k.tube([[Math.cos(a) * 0.12, 0, Math.sin(a) * 0.12], [Math.cos(a) * 0.2, 0.3, Math.sin(a) * 0.2], [Math.cos(a) * 0.1, 0.62, Math.sin(a) * 0.1]], 0.012, BLACK, 0.45, 5, false); } k.tube([[0, 0.5, 0], [0, 0.6, 0], [0, 0.63, 0]], [0.2, 0.2, 0.1], BLACK, 0.45, 12); lens(k, (t) => t.tube([[0, 0.5, 0], [0, 0.485, 0]], [0.17, 0.165], W1, 0.4, 12)); }
	k.tube([[0, 0.64, 0], [0, 0.7, 0], [0, 0.84, 0]], [0.09, 0.05, 0.012], BLACK, 0.45, 8); eye(k, 0.80, 0);
}

function fence(k, x0, z0, x1, z1) {
	const L = Math.hypot(x1 - x0, z1 - z0), dx = (x1 - x0) / L, dz = (z1 - z0) / L, at = (s, y) => [x0 + dx * s, y, z0 + dz * s], S = k.get('flat'), n = Math.round(L / 3);
	for (let i = 0; i <= n; i++) { k.tube([at(L * i / n, -0.3), at(L * i / n, 2.42)], 0.03, GALV, 0.45, 6); k.tube([at(L * i / n, 2.4), [at(L * i / n, 0)[0] - dz * 0.25, 2.72, at(L * i / n, 0)[2] + dx * 0.25]], 0.014, GALV, 0.45, 4); }
	for (const y of [0.06, 2.4]) k.tube([at(0, y), at(L, y)], 0.02, GALV, 0.45, 5);
	for (const j of [0.3, 0.65, 1]) k.tube([[x0 - dz * 0.25 * j, 2.4 + 0.32 * j, z0 + dx * 0.25 * j], [x1 - dz * 0.25 * j, 2.4 + 0.32 * j, z1 + dx * 0.25 * j]], 0.005, GALV, 0.5, 3);
	const w = 0.009, uv = Array(4).fill([0.40, 0.42]);
	const rib = (a, c) => { const q = [[a[0], a[1] + w, a[2]], [c[0], c[1] + w, c[2]], [c[0], c[1] - w, c[2]], [a[0], a[1] - w, a[2]]]; S.quad(q[0], q[1], q[2], q[3], uv, [0.43, 0.5], [dz, 0, -dx]); S.quad(q[1], q[0], q[3], q[2], uv, [0.43, 0.5], [-dz, 0, dx]); };
	for (let s = -2.3; s < L; s += 0.3) { const cut = (s0, s1, up) => { const a = Math.max(0, s0), c = Math.min(L, s1); if (c - a < 0.05) return; const y = (t) => 0.08 + (up ? t - s0 : s1 - t); rib(at(a, y(a)), at(c, y(c))); }; cut(s, s + 2.3, true); cut(s, s + 2.3, false); }
}
/** A lattice post or beam of angle iron. */
function lattice(k, a, c, w) {
	const d = [0, 1, 2].map((i) => c[i] - a[i]), L = Math.hypot(...d), t = d.map((v) => v / L), u = Math.abs(t[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0], v = [t[1] * u[2] - t[2] * u[1], t[2] * u[0] - t[0] * u[2], t[0] * u[1] - t[1] * u[0]];
	const p = (s, i, j) => [0, 1, 2].map((q) => a[q] + t[q] * s + u[q] * i * w + v[q] * j * w), n = Math.max(2, Math.round(L / (w * 2.6)));
	for (const [i, j] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) k.tube([p(0, i, j), p(L, i, j)], 0.03, GALV, 0.5, 4);
	for (let q = 0; q < n; q++) for (const [i, j, m, o] of [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]) k.tube([p(L * q / n, i, j), p(L * (q + 1) / n, m, o)], 0.014, GALV, 0.5, 3, false);
}
function bigTransformer(k, x, z) {
	const BODY = [0.40, 0.44, 0.43];
	b(k, x - 3.1, -0.1, z - 2.4, x + 3.1, 0.22, z + 2.4, CONC, 0.95);
	b(k, x - 1.7, 0.35, z - 1.1, x + 1.7, 3.1, z + 1.1, BODY, 0.45); b(k, x - 1.8, 3.1, z - 1.2, x + 1.8, 3.22, z + 1.2, BODY, 0.45);
	for (const m of [-1, 1]) for (let i = 0; i < 12; i++) b(k, x - 1.5 + i * 0.26, 0.7, z + m * 1.18 - (m < 0 ? 0.62 : 0), x - 1.46 + i * 0.26, 2.85, z + m * 1.18 + (m > 0 ? 0.62 : 0), BODY, 0.5);
	// Fans under the fins.
	for (const m of [-1, 1]) for (const i of [-1, 0, 1]) { k.tube([[x + i, 1.5, z + m * 1.82], [x + i, 1.5, z + m * 1.95]], 0.36, [0.3, 0.32, 0.33], 0.5, 14); k.tube([[x + i, 1.5, z + m * 1.95], [x + i, 1.5, z + m * 1.965]], 0.12, BLACK, 0.5, 8); }
	k.tube([[x - 1.6, 3.95, z + 0.5], [x + 1.6, 3.95, z + 0.5]], 0.36, BODY, 0.45, 14); for (const i of [-1.1, 1.1]) b(k, x + i - 0.05, 3.2, z + 0.35, x + i + 0.05, 3.7, z + 0.65, BODY);
	for (const i of [-1, 0, 1]) { sheds(k, x + i, 3.2, 4.75, z - 0.55, 0.15, 9, PORC); k.tube([[x + i, 4.75, z - 0.55], [x + i, 4.95, z - 0.55]], 0.03, GALV, 0.4, 6); sheds(k, x + i * 0.45, 3.2, 3.6, z - 0.95, 0.07, 4, PORC); }
	b(k, x + 1.72, 0.8, z - 0.5, x + 2.1, 2.1, z + 0.5, PALE, 0.5); for (const y of [1.2, 1.6]) k.tube([[x + 2.1, y, z - 0.2], [x + 2.13, y, z - 0.2]], 0.1, [0.85, 0.85, 0.82], 0.4, 14);
}

export const LINE = {
	pole_utility: (k) => pole(k, true), pole_single: (k) => pole(k, false),
	line_tx: (k) => transformer(k, false), line_tx_big: (k) => transformer(k, true),
	line_arm: (k) => { const y = 8.2, r = 2.4; arm(k, y, -0.1, r); k.tube([[0, y + 0.42, -0.12], [0, y + 0.42, -r * 0.4]], 0.01, GALV, 0.45, 4); b(k, -0.05, y - 0.12, -0.16, 0.05, y + 0.12, -0.1, GALV); },
	line_fuse: (k) => { b(k, -0.05, 10.25, 0.1, 0.62, 10.33, 0.17, GALV); cutout(k, 0.55, 10.3, -0.12); k.tube([[0.55, 10.5, -0.12], [0.3, 10.8, -0.1], [0, 11.1, -0.12]], 0.006, COPPER, 0.5, 4, false); },
	line_recloser: (k) => {
		b(k, -0.42, 9.15, -0.72, 0.42, 10.0, -0.16, PALE, 0.45); b(k, -0.46, 10.0, -0.76, 0.46, 10.06, -0.12, PALE, 0.45);
		for (const x of [-0.28, 0, 0.28]) for (const z of [-0.58, -0.3]) sheds(k, x, 10.06, 10.36, z, 0.05, 3, GLAZE);
		b(k, -0.09, 9.05, -0.62, 0.09, 9.16, -0.52, YELLOW, 0.5);
		b(k, -0.24, 2.7, -0.42, 0.24, 3.5, -0.15, PALE, 0.45); k.tube([[0.12, 3.5, -0.2], [0.12, 9.2, -0.2]], 0.025, GALV, 0.45, 6);
	},
	line_tie: (k) => {
		b(k, -1.25, 10.2, -0.5, 1.25, 10.3, -0.4, GALV); b(k, -0.05, 10.18, -0.45, 0.05, 10.32, -0.05, GALV);
		for (const x of [-1.05, 0.38, 1.05]) { for (const z of [-0.75, -0.2]) sheds(k, x, 10.3, 10.56, z, 0.045, 3, GLAZE); k.tube([[x, 10.6, -0.75], [x, 11.0, -0.4]], 0.014, COPPER, 0.35, 5); }
		k.tube([[0.2, 10.2, -0.3], [0.2, 1.25, -0.2]], 0.02, GALV, 0.45, 6); b(k, 0.06, 1.1, -0.32, 0.34, 1.3, -0.16, GALV); k.tube([[0.2, 1.2, -0.3], [0.62, 1.2, -0.3]], 0.018, RED, 0.5, 6); b(k, 0.1, 1.02, -0.34, 0.16, 1.1, -0.3, YELLOW, 0.4);
		b(k, -0.13, 2.05, -0.172, 0.13, 2.3, -0.16, YELLOW, 0.5);
	},
	line_riser: (k) => { k.tube([[-0.21, -0.2, 0], [-0.19, 8.9, 0]], 0.055, [0.36, 0.37, 0.38], 0.6, 8); for (const x of [-0.42, -0.2, 0.02]) { k.tube([[-0.19, 8.9, 0], [x, 9.5, -0.16]], 0.018, CABLE, 0.6, 5); sheds(k, x, 9.5, 9.95, -0.16, 0.05, 4, [0.36, 0.15, 0.11]); } },
	line_cap: (k) => { b(k, -0.8, 9.0, -0.5, 0.8, 9.06, -0.14, GALV); for (const x of [-0.55, -0.05, 0.45]) { b(k, x - 0.08, 9.06, -0.46, x + 0.18, 9.7, -0.2, PALE, 0.45); for (const d of [0, 0.11]) sheds(k, x + d, 9.7, 9.9, -0.33, 0.035, 3, GLAZE); } },
	pad_one: (k) => { b(k, -0.6, -0.15, -0.55, 0.6, 0.08, 0.55, CONC, 0.95, 'u'); b(k, -0.45, 0.08, -0.4, 0.45, 0.88, 0.4, GREEN, 0.5, 'u'); b(k, -0.47, 0.84, -0.42, 0.47, 0.9, 0.42, GREEN, 0.5); b(k, -0.02, 0.4, -0.43, 0.02, 0.5, -0.4, GALV); b(k, 0.16, 0.5, -0.405, 0.36, 0.7, -0.4, YELLOW, 0.5); },
	pad_three: (k) => { b(k, -1.1, -0.15, -1.0, 1.1, 0.1, 1.0, CONC, 0.95, 'u'); b(k, -0.9, 0.1, -0.8, 0.9, 1.35, 0.1, GREEN, 0.5, 'u'); b(k, -0.93, 1.31, -0.83, 0.93, 1.38, 0.13, GREEN, 0.5); b(k, -0.8, 0.12, 0.1, 0.8, 1.2, 0.7, GREEN, 0.5); for (let i = 0; i < 11; i++) b(k, -0.75 + i * 0.145, 0.2, 0.7, -0.72 + i * 0.145, 1.1, 0.88, GREEN, 0.5); b(k, -0.012, 0.12, -0.812, 0.012, 1.3, -0.8, BLACK); b(k, -0.09, 0.62, -0.83, -0.03, 0.8, -0.8, GALV); b(k, 0.3, 0.75, -0.806, 0.6, 1.05, -0.8, YELLOW, 0.5); b(k, -0.6, 0.95, -0.806, -0.35, 1.08, -0.8, [0.7, 0.7, 0.68], 0.5); },
	vault_grate: (k) => { for (const s of [-1, 1]) { const x = s * 0.72; b(k, x - 0.66, -0.05, -0.5, x + 0.66, 0.012, 0.5, [0.1, 0.1, 0.1], 0.7, 'u'); for (let i = 0; i < 20; i++) b(k, x - 0.63 + i * 0.065, 0, -0.47, x - 0.605 + i * 0.065, 0.02, 0.47, [0.25, 0.25, 0.25], 0.5, 'u'); b(k, x - 0.66, 0, -0.5, x + 0.66, 0.022, -0.46, GALV); b(k, x - 0.66, 0, 0.46, x + 0.66, 0.022, 0.5, GALV); } },
	light_cobra: (k) => { k.tube([[0, -0.4, 0], [0, 0.46, 0], [0, 0.5, 0]], [0.17, 0.17, 0.09], CONC, 0.9, 10); k.tube([[0, 0.3, 0], [0, 9.1, 0]], [0.1, 0.055], GALV, 0.4, 8); b(k, -0.05, 0.75, -0.105, 0.05, 1.0, -0.08, PALE, 0.4); const y = 8.7, r = 2.5; arm(k, y, -0.03, r); },
	light_acorn: (k) => k.tube([[0, 0, 0], [0, 0.32, 0], [0, 0.45, 0], [0, 0.8, 0], [0, 0.95, 0], [0, 3.3, 0], [0, 3.42, 0], [0, 3.5, 0]], [0.23, 0.22, 0.15, 0.13, 0.085, 0.055, 0.12, 0.12], BLACK, 0.45, 10),
	...HEAD,
	substation: (k) => {
		const A = 23, B = 31, WIRE = [0.5, 0.5, 0.5];
		fence(k, -A, -B, -3.4, -B); fence(k, 3.4, -B, A, -B); fence(k, A, -B, A, B); fence(k, A, B, -A, B); fence(k, -A, B, -A, -B);
		for (const s of [-1, 1]) { k.tube([[s * 3.4, -0.3, -B], [s * 3.4, 2.6, -B]], 0.06, GALV, 0.45, 8); b(k, s * 7 - 0.3, 1.3, -B - 0.03, s * 7 + 0.3, 1.75, -B - 0.02, YELLOW, 0.5); }
		// The gate stands open, folded back inside.
		fence(k, -3.4, -B + 0.1, -3.4, -B + 3.4); fence(k, 3.4, -B + 3.4, 3.4, -B + 0.1);
		// Where the transmission line comes in: a steel pole, then a frame.
		k.tube([[-14, -0.3, 27.5], [-14, 21, 27.5]], [0.42, 0.2], [0.45, 0.40, 0.36], 0.6, 12);
		for (const [y, s] of [[19, -1], [16.8, 1], [14.6, -1]]) { k.tube([[-14, y, 27.5], [-14 + s * 0.4, y + 0.1, 25.8]], [0.09, 0.05], [0.45, 0.40, 0.36], 0.6, 6); sheds(k, -14 + s * 0.4, y - 1.3, y, 25.8, 0.13, 8, GLAZE); }
		for (const x of [-16, 0, 16]) { lattice(k, [x, 0, 17], [x, 9.6, 17], 0.24); lattice(k, [x, 0, -4], [x, 7.4, -4], 0.2); }
		lattice(k, [-16, 9.4, 17], [16, 9.4, 17], 0.24); lattice(k, [-16, 7.2, -4], [16, 7.2, -4], 0.2);
		for (const [i, y] of [[0, 17.7], [1, 15.5], [2, 13.3]]) { const x = -10 + i * 2.2; k.tube([[-14 + (i === 1 ? 0.4 : -0.4), y, 25.8], [(-14 + x) / 2, (y + 8.6) / 2 - 0.4, 21.5], [x, 8.6, 17.4]], 0.016, WIRE, 0.4, 4, false); }
		// The high bus, down to each transformer through a breaker.
		for (const [i, z] of [[0, 14.6], [1, 13.2], [2, 11.8]]) { k.tube([[-13, 6.6, z], [13, 6.6, z]], 0.055, [0.62, 0.62, 0.62], 0.3, 8); for (const x of [-12, -4, 4, 12]) { k.tube([[x, -0.2, z], [x, 5.4, z]], 0.07, GALV, 0.5, 6); sheds(k, x, 5.4, 6.55, z, 0.13, 8, PORC); } k.tube([[-10 + i * 2.2, 8.6, 17], [-10 + i * 2.2, 6.65, z]], 0.014, WIRE, 0.4, 4, false); }
		for (const s of [-9, 9]) {
			bigTransformer(k, s, 6);
			for (const i of [-1, 0, 1]) { k.tube([[s + i, 6.6, 13.2 + i * -1.4], [s + i * 0.8, 3.65, 10.9]], 0.014, WIRE, 0.4, 4, false); k.tube([[s + i * 0.8, 3.65, 9.1], [s + i, 5.0, 5.45]], 0.014, WIRE, 0.4, 4, false); k.tube([[s + i * 0.45, 3.6, 5.05], [s + i * 0.45, 6.2, -4 + i * 0.8]], 0.02, WIRE, 0.4, 4, false); }
			b(k, s - 1.2, 0, 9.6, s + 1.2, 1.4, 10.4, PALE, 0.5); for (const i of [-0.8, 0, 0.8]) for (const m of [-1, 1]) { k.tube([[s + i, 1.4, 10 + m * 0.1], [s + i, 3.4, 10 + m * 0.85]], [0.11, 0.07], PORC, 0.3, 8); k.tube([[s + i, 3.4, 10 + m * 0.85], [s + i, 3.65, 10 + m * 0.9]], 0.03, GALV, 0.4, 5); }
		}
		for (const z of [-4.8, -4, -3.2]) { k.tube([[-15.5, 6.2, z], [15.5, 6.2, z]], 0.04, COPPER, 0.4, 8); for (const x of [-15, -8, -1, 6, 13]) sheds(k, x, 6.24, 6.8, z, 0.09, 5, PORC); }
		// Four feeder breakers in a row.
		for (let i = 0; i < 4; i++) {
			const x = -15 + i * 5.4;
			b(k, x - 0.9, -0.1, -10.9, x + 0.9, 0.15, -9.1, CONC, 0.95); b(k, x - 0.65, 0.15, -10.6, x + 0.65, 2.35, -9.4, PALE, 0.45); b(k, x - 0.7, 2.35, -10.65, x + 0.7, 2.42, -9.35, PALE, 0.45);
			b(k, x - 0.01, 0.2, -10.62, x + 0.01, 2.3, -10.6, BLACK); b(k, x + 0.12, 1.2, -10.63, x + 0.18, 1.45, -10.6, BLACK);
			for (const q of [-0.4, 0, 0.4]) { sheds(k, x + q, 2.42, 2.95, -10, 0.07, 5, PORC); k.tube([[x + q, 2.95, -10], [x + q, 6.2, -4 - q * 2]], 0.012, COPPER, 0.4, 4, false); }
			k.tube([[x + 0.95, -0.2, -10], [x + 0.95, 1.4, -10], [x + 0.6, 1.4, -10]], 0.07, [0.36, 0.37, 0.38], 0.6, 8);
		}
		// The control house.
		b(k, 5.5, -0.2, -19.6, 20.5, 0.12, -14.4, CONC, 0.95); b(k, 5.6, 0.12, -19.5, 20.4, 3.3, -14.5, [0.50, 0.47, 0.40], 0.85); b(k, 5.3, 3.3, -19.8, 20.7, 3.5, -14.2, [0.33, 0.35, 0.36], 0.6);
		b(k, 7.0, 0.12, -19.55, 8.0, 2.25, -19.48, [0.24, 0.29, 0.31], 0.5); b(k, 7.82, 1.05, -19.6, 7.9, 1.2, -19.54, GALV); b(k, 11.5, 0.9, -19.95, 13.1, 2.1, -19.5, PALE, 0.5); for (let i = 0; i < 9; i++) b(k, 11.6, 1.0 + i * 0.11, -19.97, 13.0, 1.03 + i * 0.11, -19.94, GREY, 0.5);
		b(k, 8.6, 1.5, -19.53, 10.4, 2.1, -19.49, [0.72, 0.73, 0.7], 0.5);
		for (const [x, z] of [[-20, -26], [20, -8], [-20, 22], [20, 24]]) k.tube([[x, -0.2, z], [x, 9, z]], [0.09, 0.05], GALV, 0.45, 8);
	},
};
/**
 * Only for maps with a high line: its three wires, each at the end of a string of insulators as long as an arm, hung from
 * brackets on both sides of a taller pole, over whatever that carries below. What tells it from the other lines is the
 * length of the strings, so they are as long as 69 kV wants them. The heights and the reach are those of PowerGrid.high_hooks.
 */
export const HIGH_AT = [14.3, 16.1, 17.9], HIGH_OUT = 1.5;
const RUST = [0.105, 0.05, 0.028], BROWN = [0.085, 0.03, 0.018];
function strings(k, r, c, from = 0) {
	for (const [i, y] of HIGH_AT.entries()) {
		const z = (i % 2 ? 1 : -1) * HIGH_OUT;
		k.tube([[0, y + 0.95, z * r / HIGH_OUT * 0.8], [0, y + 1.22, z * 0.55], [0, y + 1.3, z]], [0.1, 0.075, 0.05], c, 0.6, 8);
		b(k, -0.03, y + 1.12, z - 0.04, 0.03, y + 1.3, z + 0.04, GALV, 0.5);
		if (i >= from) { sheds(k, 0, y + 0.1, y + 1.16, z, 0.145, 7, BROWN); k.tube([[-0.16, y, z], [0, y + 0.05, z], [0.16, y, z]], [0.03, 0.055, 0.03], GALV, 0.4, 6); }
	}
}
/** On top: the wire that takes the lightning. And a yellow sign at eye level, on both sides. */
const peak = (k, y) => { k.tube([[0, y - 0.1, 0], [0, y + 0.12, 0]], 0.04, GALV, 0.5, 6); };
const danger = (k, r) => { for (const s of [-1, 1]) { b(k, -0.17, 1.95, s * r - 0.012, 0.17, 2.4, s * r + 0.012, YELLOW, 0.5); b(k, -0.13, 2.27, s * (r + 0.004) - 0.012, 0.13, 2.36, s * (r + 0.004) + 0.012, RED, 0.5); } };
const steel = (from) => (k) => {
	k.tube([[0, -0.4, 0], [0, 0.25, 0]], 0.62, CONC, 0.9, 14);
	k.tube([[0, 0.25, 0], [0, 0.31, 0]], 0.52, RUST, 0.6, 12); k.tube([[0, 0.25, 0], [0, 20.2, 0]], [0.38, 0.17], RUST, 0.7, 12);
	strings(k, 0.2, RUST, from); peak(k, 20.2); danger(k, 0.39);
};
export const HIGH_LINE = {
	// It stands round the pole that is there already.
	pole_high: (k) => { k.tube([[0, -1, 0], [0, 19.6, 0]], [0.26, 0.16], WOOD, 0.95, 10); strings(k, 0.17, GALV); peak(k, 19.6); danger(k, 0.265); },
	pole_steel: steel(0),
	// Without its lowest string, for the job that changes it.
	pole_steel_open: steel(1),
};
/** Only for maps with buried lines: the switchgear at the end of a loop, and the lid of a pull box, flush with the ground. */
export const BURIED = {
	pad_gear: (k) => {
		b(k, -1.2, -0.15, -1.0, 1.2, 0.1, 1.0, CONC, 0.95, 'u');
		b(k, -0.96, 0.1, -0.8, 0.96, 1.42, 0.8, GREEN, 0.5, 'u');
		b(k, -1.0, 1.38, -0.84, 1.0, 1.46, 0.84, GREEN, 0.5);
		for (const s of [-1, 1]) {
			// Two doors on the street side, two at the back, with a pull and a warning on each side.
			b(k, -0.012, 0.14, s * 0.806 - 0.006, 0.012, 1.36, s * 0.806 + 0.006, BLACK);
			b(k, -0.10, 0.66, s * 0.82 - 0.012, -0.04, 0.84, s * 0.82 + 0.012, GALV);
			b(k, 0.28, 0.80, s * 0.804 - 0.004, 0.62, 1.14, s * 0.804 + 0.004, YELLOW, 0.5);
			b(k, -0.72, 1.12, s * 0.804 - 0.004, -0.46, 1.26, s * 0.804 + 0.004, [0.7, 0.7, 0.68], 0.5);
			for (const x of [-0.9, 0.9]) for (const y of [0.35, 1.1]) b(k, x - 0.03, y, s * 0.81 - 0.01, x + 0.03, y + 0.12, s * 0.81 + 0.01, GREEN, 0.5);
		}
	},
	pull_box: (k) => {
		b(k, -0.62, -0.06, -0.40, 0.62, 0.012, 0.40, [0.40, 0.39, 0.37], 0.95, 'u');
		b(k, -0.56, 0.0, -0.34, 0.56, 0.02, 0.34, [0.47, 0.46, 0.43], 0.9, 'u');
		b(k, -0.005, 0.016, -0.34, 0.005, 0.022, 0.34, BLACK, 0.9, 'u');
		b(k, -0.20, 0.016, 0.10, 0.20, 0.023, 0.18, [0.33, 0.32, 0.30], 0.9, 'u');
		for (const x of [-0.45, 0.45]) b(k, x - 0.03, 0.016, -0.02, x + 0.03, 0.023, 0.02, BLACK, 0.7, 'u');
	},
};
