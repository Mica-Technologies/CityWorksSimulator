// What stands many times over in the Southwest: stucco houses, palms and desert trees, scrub, block walls and the street
// furniture that differs. Each is modelled about its foot with its front to -Z, like the rest in prefabs.mjs.
// The roughness of a "flat" surface also says what it is made of where the style draws plaster (flat.gdshader):
// 2 + r the instance's own color, 4 + r roof tiles, 6 + r blocks in the instance's color. `made` in mesh.mjs has the rest.
import { P, leaves, tree } from '../prefabs.mjs';
import { faceNormal, made, STEEL, SHINGLES } from '../mesh.mjs';
import { rng } from '../util.mjs';

const OWN = null, TRIM = [0.80, 0.76, 0.68], GLASS = [0.055, 0.07, 0.085], FRAME = [0.12, 0.105, 0.09], CONC = [0.47, 0.44, 0.39];
const CHAR = made([0.105, 0.10, 0.098], SHINGLES), ZINC = made([0.60, 0.61, 0.60], STEEL), GREEN = [0.17, 0.27, 0.21], GRAVEL = [0.40, 0.385, 0.345];   // roofs of the old city and of the desert town
const TILE = [0.40, 0.165, 0.085], TILE_B = [0.30, 0.17, 0.115], SHINGLE = made([0.27, 0.225, 0.18], SHINGLES), FOAM = [0.62, 0.59, 0.53];
const METAL = made([0.42, 0.42, 0.41], STEEL), DARK = [0.075, 0.07, 0.066], BARK = [0.21, 0.165, 0.125], SKIRT = [0.30, 0.22, 0.125];

/** A flat face, turned so that it looks along `out`. */
function face(kit, pts, col, rough, out) {
	const n = faceNormal(...pts), q = n[0] * out[0] + n[1] * out[1] + n[2] * out[2] < 0 ? [pts[0], pts[3], pts[2], pts[1]] : pts, c = col || [1, 1, 1];
	kit.get('flat').quad(q[0], q[1], q[2], q[3], Array(4).fill([c[0], c[1]]), [c[2], (col ? c.made || 0 : 2) + rough]);
}
/** A low roof with a slope on every side, or gables at the ends of x (`hip` 0). Tiles by its roughness. */
function roof(kit, x0, x1, y, z0, z1, pitch, { over = 0.5, hip = 1, col = TILE, rough = 4.85 } = {}) {
	const X0 = x0 - over, X1 = x1 + over, Z0 = z0 - over, Z1 = z1 + over, half = (Z1 - Z0) / 2, zm = (Z0 + Z1) / 2, top = y + half * pitch, in_ = Math.min(half * hip, (X1 - X0) / 2);
	const A = [X0, y, Z0], B = [X1, y, Z0], C = [X1, y, Z1], D = [X0, y, Z1], R0 = [X0 + in_, top, zm], R1 = [X1 - in_, top, zm];
	face(kit, [A, B, R1, R0], col, rough, [0, 1, -0.3]);
	face(kit, [C, D, R0, R1], col, rough, [0, 1, 0.3]);
	if (hip > 0) { face(kit, [B, C, R1, R1], col, rough, [0.3, 1, 0]); face(kit, [D, A, R0, R0], col, rough, [-0.3, 1, 0]); }
	else for (const [x, s, r] of [[x0, -1, R0], [x1, 1, R1]]) { const k = y + over * pitch; face(kit, [[x, k, z0], [x, k, z1], [x, r[1], zm], [x, r[1], zm]], OWN, 0.9, [s, 0, 0]); void k; }
	// The edge, and the underside of the eaves.
	for (const [p, q, n] of [[A, B, [0, 0, -1]], [B, C, [1, 0, 0]], [C, D, [0, 0, 1]], [D, A, [-1, 0, 0]]]) if (hip > 0 || n[2]) face(kit, [p, q, [q[0], q[1] - 0.16, q[2]], [p[0], p[1] - 0.16, p[2]]], FOAM, 0.8, n);
	const v = y - 0.16;
	face(kit, [[X0, v, Z0], [X1, v, Z0], [X1, v, Z1], [X0, v, Z1]], FOAM, 0.9, [0, -1, 0]);
}
/** Set while a house is made for far off: windows and doors are then one flat face each. */
let simple = false;
const afar = (make) => (k) => { simple = true; make(k); simple = false; };
/** A window set in plaster: a dark frame, glass, and a plain band round it where `band`. */
function pane(kit, x, y, z, w, h, side = 'f', band = false) {
	const put = (a, b0, c, d, e, f, col, r) => {
		if (side === 'f') kit.b(x + a, y + b0, z - f, x + d, y + e, z - c, col, r);
		else if (side === 'b') kit.b(x - d, y + b0, z + c, x - a, y + e, z + f, col, r);
		else if (side === 'l') kit.b(z - f, y + b0, x + a, z - c, y + e, x + d, col, r);
		else kit.b(z + c, y + b0, x + a, z + f, y + e, x + d, col, r);
	};
	if (simple) {
		const [a, b, h1] = [x - w / 2, x + w / 2, y + h], t = side === 'f' || side === 'l' ? z - 0.05 : z + 0.05, across = side === 'l' || side === 'r', at = (u, v) => (across ? [t, v, u] : [u, v, t]);
		face(kit, [at(a, y), at(b, y), at(b, h1), at(a, h1)], GLASS, 0.1, side === 'f' ? [0, 0, -1] : side === 'b' ? [0, 0, 1] : [side === 'l' ? -1 : 1, 0, 0]);
		return;
	}
	if (band) put(-w / 2 - 0.16, -0.16, 0, w / 2 + 0.16, h + 0.16, 0.045, TRIM, 0.9);
	put(-w / 2, 0, 0, w / 2, h, 0.055, FRAME, 0.5);
	put(-w / 2 + 0.05, 0.05, 0.05, w / 2 - 0.05, h - 0.05, 0.066, GLASS, 0.06);
	if (w > 1.3) put(-0.025, 0.05, 0.05, 0.025, h - 0.05, 0.075, FRAME, 0.5);
}
const DOORS = [[0.24, 0.10, 0.05], [0.08, 0.14, 0.16], [0.30, 0.07, 0.05], [0.12, 0.16, 0.09]];
const door = (kit, x, y, z, c) => { if (simple) { face(kit, [[x - 0.46, y, z - 0.05], [x + 0.46, y, z - 0.05], [x + 0.46, y + 2.1, z - 0.05], [x - 0.46, y + 2.1, z - 0.05]], c, 0.5, [0, 0, -1]); return; } kit.b(x - 0.54, y, z - 0.03, x + 0.54, y + 2.2, z, TRIM, 0.8); kit.b(x - 0.46, y, z - 0.07, x + 0.46, y + 2.1, z - 0.03, c, 0.5); };
/** A garage door in panels. */
function garage(kit, x0, x1, y0, h, z, c = [0.66, 0.62, 0.54]) {
	if (simple) { face(kit, [[x0, y0, z - 0.05], [x1, y0, z - 0.05], [x1, y0 + h, z - 0.05], [x0, y0 + h, z - 0.05]], c, 0.6, [0, 0, -1]); return; }
	kit.b(x0 - 0.12, y0, z - 0.03, x1 + 0.12, y0 + h + 0.12, z, TRIM, 0.85);
	for (let i = 0; i < 4; i++) kit.b(x0, y0 + (h / 4) * i + 0.02, z - 0.07, x1, y0 + (h / 4) * (i + 1), z - 0.03, c, 0.6);
}
/** The plaster box of a house on its slab. */
const walls = (kit, x0, x1, z0, z1, h, y = 0.25) => { kit.b(x0 - 0.04, -1.4, z0 - 0.04, x1 + 0.04, y, z1 + 0.04, CONC, 0.95); kit.b(x0, y, z0, x1, y + h, z1, OWN, 0.9, 'ut'); };
/** A flat roof behind a low wall, with a cooler on it. */
function parapet(kit, x0, x1, y, z0, z1, high = 0.5, cap = TRIM) {
	const t = 0.2;
	kit.b(x0, y - 0.05, z0, x1, y, z1, [0.36, 0.34, 0.30], 0.95);
	for (const [a, b, c, d] of [[x0, z0, x1, z0 + t], [x0, z1 - t, x1, z1], [x0, z0, x0 + t, z1], [x1 - t, z0, x1, z1]]) { kit.b(a, y, b, c, y + high, d, OWN, 0.9); kit.b(a - 0.04, y + high, b - 0.04, c + 0.04, y + high + 0.07, d + 0.04, cap, 0.85, ''); }
}
const cooler = (kit, x, y, z) => { if (simple) return; kit.b(x - 0.55, y, z - 0.5, x + 0.55, y + 0.25, z + 0.5, METAL, 0.5); kit.b(x - 0.48, y + 0.25, z - 0.43, x + 0.48, y + 1.05, z + 0.43, [0.55, 0.53, 0.47], 0.7); for (let i = 0; i < 4; i++) kit.b(x - 0.4, y + 0.36 + i * 0.16, z - 0.45, x + 0.4, y + 0.42 + i * 0.16, z - 0.42, DARK, 0.7); };
const solar = (kit, x, y, z, k) => { if (simple) return; for (let i = 0; i < 3; i++) face(kit, [[x + i * 1.08, y, z], [x + i * 1.08 + 1.02, y, z], [x + i * 1.08 + 1.02, y + 1.6 * k, z + 1.6], [x + i * 1.08, y + 1.6 * k, z + 1.6]], [0.02, 0.028, 0.06], 0.16, [0, 1, -0.2]); };

/** A bungalow of the old grid: one storey, a porch with heavy posts, a low roof. */
function bungalow(kit, k, col = k ? TILE : SHINGLE, rough = k ? 4.85 : 0.95) {
	const w = 4.4, d = 5.4, y = 0.35, h = 2.75;
	walls(kit, -w, w, -d, d, h, y);
	if (k) { parapet(kit, -w, w, y + h, -d, d, 0.55); cooler(kit, 1.6, y + h, 1.5); for (let i = 0; i < 5; i++) kit.tube([[-3.4 + i * 1.7, y + h - 0.25, -d - 0.35], [-3.4 + i * 1.7, y + h - 0.25, -d]], 0.075, BARK, 0.9, 6); }
	else roof(kit, -w, w, y + h, -d, d, 0.32, { hip: 0, col, rough });
	// The porch across half of the front.
	kit.b(-w + 0.2, -0.8, -d - 2.2, 0.4, y - 0.04, -d, CONC, 0.9);
	kit.b(-w + 0.1, y + 2.3, -d - 2.3, 0.5, y + 2.62, -d, OWN, 0.9, '');
	kit.b(-w, y + 2.62, -d - 2.4, 0.6, y + 2.74, -d, col, rough);
	for (const x of [-w + 0.4, 0.15]) kit.b(x - 0.24, y - 0.04, -d - 2.15, x + 0.24, y + 2.3, -d - 1.7, OWN, 0.9);
	door(kit, -0.7, y, -d, DOORS[k * 2]);
	pane(kit, -2.7, y + 0.75, -d, 1.7, 1.35, 'f', true);
	pane(kit, 2.5, y + 0.75, -d, 1.7, 1.35, 'f', true);
	for (const s of ['l', 'r']) for (const z of [-3, 0.2, 3.2]) pane(kit, z, y + 1.0, s === 'l' ? -w : w, 0.95, 1.05, s);
	for (const x of [-2.4, 1.8]) pane(kit, x, y + 1, d, 1.2, 1.1, 'b');
}
/** Long and low, with a carport at one end. */
function ranch(kit, k, col = k ? TILE_B : SHINGLE, rough = k ? 4.85 : 0.95) {
	const x0 = -7.6, x1 = 4.0, d = 4.2, y = 0.25, h = 2.6;
	walls(kit, x0, x1, -d, d, h, y);
	if (k === 2) { parapet(kit, x0, x1, y + h, -d, d, 0.38); cooler(kit, -2, y + h, 1); kit.b(x1, y + h - 0.32, -d + 0.2, x1 + 4, y + h, d - 1, TRIM, 0.85, ''); }
	else roof(kit, x0, x1 + 4.0, y + h, -d, d, 0.24, { hip: k, col, rough, over: 0.7 });
	for (const z of [-d + 0.4, d - 1.3]) kit.b(x1 + 3.6, -0.3, z - 0.1, x1 + 3.8, y + h, z + 0.1, TRIM, 0.8);
	kit.b(x1, -0.5, -d - 0.2, x1 + 4.1, 0.1, d, CONC, 0.92);
	kit.b(x1 + 0.6, 0.1, d - 1.1, x1 + 3.4, y + h - 0.1, d - 1, OWN, 0.9, '');
	kit.b(x0 + 2.4, y, -d - 0.05, x0 + 5.6, y + 0.85, -d, [0.36, 0.24, 0.16], 0.95);
	pane(kit, x0 + 4, y + 0.9, -d, 2.5, 1.3);
	pane(kit, x0 + 1.2, y + 1.05, -d, 1.2, 1.1);
	door(kit, 0.1, y, -d, DOORS[k + 1]);
	pane(kit, 2.3, y + 1.05, -d, 1.3, 1.1);
	for (const x of [-6, -3, 0.5]) pane(kit, x, y + 0.95, d, 1.4, 1.15, 'b');
	pane(kit, 0.5, y + 1, x0, 1.1, 1.1, 'l');
}
/** Two storeys under tiles, with the garage to the street, as whole suburbs are built. */
function tiled(kit, k) {
	const w = 5.4, d = 5.8, y = 0.25, h = 5.5, low = 2.85, side = k === 1 ? -1 : 1, X = (a, b0) => side > 0 ? [a, b0] : [-b0, -a], col = k === 2 ? TILE_B : TILE;
	walls(kit, -w, w, -d + 1.6, d, h, y);
	roof(kit, -w, w, y + h, -d + 1.6, d, 0.34, { col });
	const [g0, g1] = X(-w, 0.6), [e0, e1] = X(1.2, w);
	walls(kit, g0, g1, -d - 1.0, -d + 1.7, low, y);
	roof(kit, g0, g1, y + low, -d - 1.0, -d + 1.9, 0.34, { col, over: 0.4 });
	garage(kit, Math.min(...X(-w + 0.5, 0.1)), Math.max(...X(-w + 0.5, 0.1)), y - 0.05, 2.25, -d - 1.0, k ? [0.60, 0.53, 0.43] : undefined);
	// The way in: an arch deep in a taller piece of wall.
	kit.b(e0, y, -d + 0.4, e1, y + 3.4, -d + 1.6, OWN, 0.9, 'u');
	const dm = (e0 + e1) / 2 - side * 0.9, wm = (e0 + e1) / 2 + side * 1.2;
	kit.b(dm - 0.85, y, -d + 0.36, dm + 0.85, y + 2.7, -d + 0.4, DARK, 0.9);
	door(kit, dm, y, -d + 0.38, DOORS[k + 1]);
	pane(kit, wm, y + 0.7, -d + 0.4, 0.9, 1.8, 'f', true);
	for (const x of [-3.5, 0, 3.4]) pane(kit, x, y + 3.65, -d + 1.6, x ? 1.6 : 1.0, 1.25, 'f', true);
	for (const s of ['l', 'r']) for (const z of [-1.6, 2.6]) { pane(kit, z, y + 3.7, s === 'l' ? -w : w, 1.0, 1.1, s); if (z > 0) pane(kit, z, y + 0.9, s === 'l' ? -w : w, 1.1, 1.2, s); }
	pane(kit, -2.6, y + 0.1, d, 2.4, 2.05, 'b'); pane(kit, 2.6, y + 0.9, d, 1.7, 1.2, 'b');
	for (const x of [-3, 2.8]) pane(kit, x, y + 3.7, d, 1.5, 1.2, 'b');
	if (k === 0) solar(kit, -3, y + h + 1.0, -d + 2.6, 0.34);
}
/** Two floors of flats over their own parking. */
function boxflats(kit, k) {
	const w = 6.6, d = 8.4, y = 0.15, h = 2.75, open = 5.4, top = y + h * 3;
	kit.b(-w - 0.1, -1.4, -d - 0.1, w + 0.1, y, d + 0.1, CONC, 0.95);
	kit.b(-w, y, -d + open, w, y + h, d, OWN, 0.9, 'u');
	kit.b(-w, y + h, -d, w, top, d, OWN, 0.9, 't');
	parapet(kit, -w, w, top, -d, d, 0.45, k ? DARK : TRIM);
	for (const x of [-w + 0.3, -2.2, 2.2, w - 0.3]) kit.b(x - 0.09, y, -d + 0.2, x + 0.09, y + h, -d + 0.38, k ? DARK : TRIM, 0.6);
	kit.b(-w + 0.1, y, -d + open - 0.05, w - 0.1, y + h, -d + open, [0.16, 0.145, 0.13], 0.95);
	for (let f = 1; f < 3; f++) {
		const Y = y + f * h;
		for (const x of [-4.4, 0, 4.4]) pane(kit, x, Y + 0.95, -d, x ? 2.2 : 1.2, 1.15, 'f');
		for (const s of ['l', 'r']) for (const z of [-5.6, -1.6, 2.4, 6.2]) pane(kit, z, Y + 1, s === 'l' ? -w : w, 1.3, 1.1, s);
		for (const x of [-3.6, 3.6]) pane(kit, x, Y + 0.95, d, 1.8, 1.15, 'b');
	}
	// A plain pattern on the front, and the stairs up one side.
	const c = k ? [0.10, 0.27, 0.29] : [0.55, 0.26, 0.12];
	kit.b(-2.75, y + h + 0.3, -d - 0.05, -2.45, top - 0.2, -d, c, 0.8); kit.b(2.45, y + h + 0.3, -d - 0.05, 2.75, top - 0.2, -d, c, 0.8);
	for (let i = 0; i < 8; i++) kit.b(w, y + i * 0.69, 5.6 - i * 0.62, w + 1.1, y + i * 0.69 + 0.1, 6.3 - i * 0.62, CONC, 0.9, '');
	kit.b(w + 1.05, y + 0.9, 0.9, w + 1.1, y + 1.0, 6.2, DARK, 0.5, '');
}
/** A home that came on wheels, with its awning. */
function mobile(kit) {
	const w = 7.2, d = 2.1, y = 0.75, h = 2.5;
	kit.b(-w, -0.4, -d + 0.05, w, y, d - 0.05, [0.33, 0.29, 0.24], 0.95);
	kit.b(-w, y, -d, w, y + h, d, OWN, 0.7, 'ut');
	roof(kit, -w, w, y + h, -d, d, 0.16, { hip: 0, over: 0.18, col: [0.56, 0.55, 0.52], rough: 0.6 });
	kit.b(-w, y + 0.55, -d - 0.02, w, y + 0.85, -d, [0.36, 0.22, 0.13], 0.7);
	for (const x of [-5.4, -2.2, 4.6]) pane(kit, x, y + 1.0, -d, 1.5, 1.0);
	for (const x of [-4.5, 0, 4.5]) pane(kit, x, y + 1.0, d, 1.3, 1.0, 'b');
	door(kit, 1.6, y, -d, DOORS[1]);
	kit.b(-0.6, y - 0.15, -d - 1.7, 3.4, y - 0.03, -d, BARK, 0.9, ''); kit.b(0.9, 0, -d - 2.3, 2.3, y - 0.4, -d - 1.7, BARK, 0.9, '');
	kit.b(-0.9, y + 2.32, -d - 2.0, 3.7, y + 2.4, -d, [0.62, 0.61, 0.57], 0.5, '');
	for (const x of [-0.8, 3.6]) kit.b(x - 0.035, -0.2, -d - 1.95, x + 0.035, y + 2.32, -d - 1.88, METAL, 0.5);
}

/** A card of needles spread like a fan from its foot, bent once: `at` its foot, `d` the way it goes, `up` how much it rises. */
function fan(kit, at, d, up, l, w, droop, shade) {
	const s = kit.get('leaf'), h = Math.hypot(1, up), o = [d[0] / h, up / h, d[1] / h], r = [-d[1], 0, d[0]], n = [d[0] * 0.35, 0.93, d[1] * 0.35];
	const mid = at.map((v, i) => v + o[i] * l * 0.55), tip = mid.map((v, i) => v + o[i] * l * 0.45 - (i === 1 ? droop * l : 0));
	const row = [[at, 0.06, 0.03], [mid, 0.62, 0.55], [tip, 1, 1]].map(([p, k, v]) => [-1, 1].map((q) => s.vert(p.map((c, i) => c + r[i] * q * w * k), n, [0.5 + q * 0.48 * (0.12 + 0.88 * v), v], [shade, -0.13])));
	for (let i = 0; i < 2; i++) { const [a, b] = row[i], [c, e] = row[i + 1]; s.tri(a, b, e); s.tri(a, e, c); }
}
/** A long feather that arches over: three pieces, wide in the middle. `step` 2 leaves every other one out. */
function feather(kit, at, d, l, rise, w, shade, step = 1) {
	const s = kit.get('leaf'), r = [-d[1], 0, d[0]], rows = [];
	for (let k = 0; k <= 4; k += step) {
		const t = k / 4, x = l * t * (1 - 0.18 * t), y = rise * l * (1.55 * t - 1.75 * t * t), q = w * [0.10, 0.85, 1, 0.8, 0.12][k], c = [at[0] + d[0] * x, at[1] + y, at[2] + d[1] * x];
		rows.push([-1, 0, 1].map((m) => s.vert(c.map((v, i) => v + r[i] * m * q - (i === 1 ? Math.abs(m) * q * 0.45 : 0)), [d[0] * 0.3 + r[0] * m * 0.45, 0.85, d[1] * 0.3 + r[2] * m * 0.45], [0.5 + m * 0.30, 0.5 + 0.45 * t], [shade, -0.13])));
	}
	for (let k = 0; k + 1 < rows.length; k++) for (const m of [0, 1]) { const [a, b, c, e] = [rows[k][m], rows[k][m + 1], rows[k + 1][m + 1], rows[k + 1][m]]; s.tri(a, b, c); s.tri(a, c, e); }
}
// The last argument of the plants below makes the version for far off (see `~far` under PREFABS): fewer leaves, each larger.
/** The tall, thin palm along old streets: a ball of fans over a skirt of dead ones. */
function palmTall(kit, seed, H, far = false) {
	const r = rng(seed), lean = r.range(-0.5, 0.5);
	kit.tube([[0, -0.4, 0], [0, 0.5, 0], [lean * 0.3, H * 0.5, 0.1], [lean, H, 0]], [0.42, 0.27, 0.19, 0.17], [0.30, 0.25, 0.195], 0.95, far ? 4 : 8, false, 'bark');
	kit.tube([[lean, H - 2.3, 0], [lean, H - 1.5, 0], [lean, H - 0.1, 0]], [0.28, 0.72, 0.34], SKIRT, 1, far ? 5 : 9, true);
	const n = far ? 12 : 26;
	for (let i = 0; i < n; i++) { const a = i * 2.39996, up = 1.9 - 2.8 * (i / n); fan(kit, [lean, H - 0.1, 0], [Math.cos(a), Math.sin(a)], up, r.range(1.5, 1.95), r.range(0.62, 0.8) * (far ? 1.7 : 1), 0.12 + 0.2 * (i / n), r.range(1.0, 1.7)); }
}
/** The stout palm with long feathers, set out in rows before hotels. */
function palmDate(kit, seed, H, far = false, l = 4.2) {
	const r = rng(seed);
	kit.tube([[0, -0.4, 0], [0, 0.4, 0], [0.05, H * 0.6, 0], [0, H - 0.4, 0], [0, H + 0.1, 0]], [0.44, 0.30, 0.25, 0.27, 0.38], [0.27, 0.205, 0.14], 0.95, far ? 4 : 9, false, 'bark');
	const n = far ? 13 : 22;
	for (let i = 0; i < n; i++) { const a = i * 2.39996, t = i / n; feather(kit, [0, H + 0.1, 0], [Math.cos(a), Math.sin(a)], l * r.range(0.85, 1.05), 0.95 - 0.95 * t, far ? 0.75 : 0.48, r.range(1.0, 1.7), far ? 2 : 1); }
}
/** A small one with an arching crown, for yards and planting strips. */
function palmSmall(kit, seed, far = false) {
	const r = rng(seed);
	for (const [x, z, H] of [[0, 0, 3.7], [0.55, 0.35, 2.6]]) {
		kit.tube([[x, -0.3, z], [x * 1.3, H * 0.5, z], [x * 1.7, H, z * 1.4]], [0.15, 0.095, 0.085], [0.32, 0.285, 0.22], 0.9, far ? 3 : 6, false, 'bark');
		for (let i = 0; i < 11; i += far ? 2 : 1) { const a = i * 2.39996 + x; feather(kit, [x * 1.7, H, z * 1.4], [Math.cos(a), Math.sin(a)], r.range(1.7, 2.2), 1.0 - 0.8 * (i / 11), far ? 0.5 : 0.30, r.range(1.1, 1.8), far ? 2 : 1); }
	}
}
/** A small desert tree: several stems from the ground under a thin, wide crown. */
function desertTree(kit, seed, { H, R, bark, col, cards, size, t }, far = false) {
	const r = rng(seed);
	for (let i = 0; i < 5; i++) {
		const a = (i / 5) * Math.PI * 2 + r() * 0.8, l = R * r.range(0.45, 0.8), c = Math.cos(a), s = Math.sin(a);
		kit.tube([[c * 0.08, -0.3, s * 0.08], [c * l * 0.3, H * 0.3, s * l * 0.3], [c * l * 0.62, H * 0.56, s * l * 0.62], [c * l, H * r.range(0.72, 0.86), s * l]], [t, t * 0.75, t * 0.5, 0.02], bark, 0.9, far ? 3 : 6, false, 'bark');
	}
	leaves(kit, r, [0, H * 0.72, 0], [R, H * 0.27, R], far ? cards * 0.45 : cards, far ? size * 1.45 : size, col);
}
/** A yucca that has grown into a tree: thick arms that fork, each ending in a ball of spikes. */
function yuccaTree(kit, seed, H, far = false) {
	const r = rng(seed), bark = [0.25, 0.20, 0.15];
	const ball = (p, k) => { const n = far ? 5 : 12; for (let i = 0; i < n; i++) { const a = i * 2.39996; fan(kit, p, [Math.cos(a), Math.sin(a)], 2.2 - 3.0 * (i / n), 0.62 * k, (far ? 0.5 : 0.30) * k, 0, r.range(1.3, 2.2)); } };
	const arm = (p, a, tilt, l, t, left) => {
		const q = [p[0] + Math.cos(a) * l * tilt, p[1] + l * Math.sqrt(1 - tilt * tilt), p[2] + Math.sin(a) * l * tilt];
		kit.tube([p, [(p[0] + q[0]) / 2 + Math.cos(a) * 0.1, (p[1] + q[1]) / 2 - 0.05, (p[2] + q[2]) / 2 + Math.sin(a) * 0.1], q], [t, t * 0.9, t * 0.82], bark, 0.98, far ? 4 : 6, false, 'bark');
		if (!left) return ball(q, r.range(0.9, 1.2));
		const n = left > 1 ? 3 : 2;
		for (let i = 0; i < n; i++) arm(q, a + (i - (n - 1) / 2) * 2.0 + r.range(-0.4, 0.4), r.range(0.45, 0.8), l * r.range(0.55, 0.75), t * 0.8, left - 1);
	};
	arm([0, -0.3, 0], r() * 6, 0.08, H * 0.42, 0.24, 2);
}
/** Several bushes of thin stems and small leaves in one piece, some metres across: the plant the desert is made of. */
function creosote(kit, seed, n, R) {
	const r = rng(seed), s = kit.get('leaf');
	for (let i = 0; i < n; i++) {
		const a = i * 2.39996 + r(), q = R * Math.sqrt((i + 0.4) / n), x = Math.cos(a) * q, z = Math.sin(a) * q, k = r.range(0.65, 1.25), g = r.range(0.75, 1.1);
		for (let c = 0; c < 5; c++) {
			// Each card leans out from the foot, so that the bush opens upward.
			const b = (c / 5) * Math.PI + r() * 0.5, u = [Math.cos(b), Math.sin(b)], lean = r.range(-0.4, 0.4), h = r.range(0.75, 1.15) * k, w = r.range(0.7, 1.0) * k;
			const at = (p, v) => [x + u[0] * p * w * (0.55 + 0.45 * v) - u[1] * lean * v * k, v * h - 0.16, z + u[1] * p * w * (0.55 + 0.45 * v) + u[0] * lean * v * k];
			const ks = [[-1, 1], [1, 1], [1, 0], [-1, 0]].map(([p, v]) => s.vert(at(p, v), [u[0] * p * 0.5, 0.8, u[1] * p * 0.5], [(p + 1) / 2, 1 - v], [g * (0.6 + 0.4 * v), 0.17 * 3]));
			s.tri(ks[0], ks[1], ks[2]); s.tri(ks[0], ks[2], ks[3]);
		}
	}
}
/** Tufts of dry grass and low gray brush in one piece. Its color comes with each instance. */
function drygrass(kit, seed, n, R, blades = 4, wide = 1) {
	const r = rng(seed);
	for (let i = 0; i < n; i++) { const a = i * 2.39996 + r(), q = R * Math.sqrt((i + 0.3) / n), p = [Math.cos(a) * q, -0.03, Math.sin(a) * q], k = r.range(0.7, 1.3); for (let c = 0; c < blades; c++) { const b = c * 6.283 / blades + r(); fan(kit, p, [Math.cos(b), Math.sin(b)], 1.7, 0.42 * k, 0.24 * k * wide, 0.05, r.range(1.0, 1.6)); } }
}
/** A stiff rosette: agave in the yards, yucca in the wild. From far off it has fewer and broader leaves, without their undersides. */
function rosette(kit, seed, n, l, far = false) {
	const r = rng(seed), c = [0.20, 0.26, 0.19];
	for (let i = 0; i < n; i++) {
		const a = i * 2.39996, up = 2.4 - 2.2 * (i / n), h = Math.hypot(1, up), L = l * r.range(0.8, 1.1), d = [Math.cos(a), Math.sin(a)], w = (0.055 + 0.05 * l) * (far ? 1.6 : 1), g = r.range(0.85, 1.15);
		const m = [d[0] * L * 0.45 / h, L * 0.45 * up / h, d[1] * L * 0.45 / h], t = [d[0] * L / h, L * up / h * 0.95, d[1] * L / h], S = [-d[1] * w, 0, d[0] * w], col = c.map((v) => v * g);
		for (const q of [1, -1]) face(kit, [[S[0] * q * 0.7, 0, S[2] * q * 0.7], [m[0] + S[0] * q, m[1], m[2] + S[2] * q], t, [m[0], m[1] - 0.05, m[2]]], col, 0.7, [-d[0] * 0.5, 1, -d[1] * 0.5]);
		if (!far) face(kit, [[-S[0] * 0.7, 0, -S[2] * 0.7], [m[0] - S[0], m[1], m[2] - S[2]], t, [m[0] + S[0], m[1], m[2] + S[2]]], col.map((v) => v * 0.6), 0.8, [d[0], -0.6, d[1]]);
	}
}
/** A cactus of flat pads. */
function pads(kit, seed) {
	const r = rng(seed), g = [0.17, 0.25, 0.115];
	const pad = (p, a, k, left) => {
		const w = 0.17 * k, h = 0.23 * k, d = [Math.cos(a), Math.sin(a)], c = [p[0], p[1] + h, p[2]];
		const ring = Array.from({ length: 8 }, (_, i) => { const t = (i / 8) * Math.PI * 2; return [c[0] + d[0] * Math.sin(t) * w, c[1] - Math.cos(t) * h, c[2] + d[1] * Math.sin(t) * w]; }), n = [-d[1], 0, d[0]];
		for (const s of [1, -1]) { const m = c.map((v, i) => v + n[i] * s * 0.045 * k); for (let i = 0; i < 8; i += 2) face(kit, [m, ring[i], ring[i + 1], ring[(i + 2) % 8]], g.map((v) => v * (s > 0 ? 1 : 0.9)), 0.75, n.map((v) => v * s)); }
		if (left) for (let i = 0; i < 2; i++) { const t = Math.PI + (i ? 0.75 : -0.75) + r.range(-0.3, 0.3); pad([c[0] + d[0] * Math.sin(t) * w, c[1] - Math.cos(t) * h * 0.95, c[2] + d[1] * Math.sin(t) * w], a + r.range(-0.9, 0.9), k * 0.88, left - 1); }
	};
	for (let i = 0; i < 4; i++) pad([r.range(-0.4, 0.4), -0.05, r.range(-0.4, 0.4)], r() * 3, r.range(0.9, 1.2), 2);
}
/** Boulders: rough lumps of eight sides, half in the ground. */
function rocks(kit, seed, list) {
	const r = rng(seed);
	for (const [x, z, k] of list) {
		const ring = (y, q) => Array.from({ length: 7 }, (_, i) => { const a = (i / 7) * Math.PI * 2, w = q * k * r.range(0.8, 1.15); return [x + Math.cos(a) * w, y * k * r.range(0.9, 1.1), z + Math.sin(a) * w * 0.8]; });
		const R = [ring(-0.35, 0.95), ring(0.18, 1.0), ring(0.52, 0.62)], top = [x + 0.08 * k, 0.66 * k, z], c = r.range(0.85, 1.15), col = [0.35 * c, 0.27 * c, 0.20 * c];
		for (let j = 0; j < 2; j++) for (let i = 0; i < 7; i++) { const e = (i + 1) % 7, m = [R[j][i][0] - x, 0.3 * j * k, R[j][i][2] - z]; face(kit, [R[j][i], R[j][e], R[j + 1][e], R[j + 1][i]], col, 0.95, m); }
		for (let i = 0; i < 7; i++) face(kit, [R[2][i], R[2][(i + 1) % 7], top, top], col, 0.95, [0, 1, 0]);
	}
}

const PALOVERDE = { H: 5.6, R: 3.0, bark: [0.22, 0.24, 0.10], col: [0.23, 0.26, 0.08], cards: 40, size: 0.95, t: 0.13 };
/** The dense round tree that an old city puts along its sidewalks. */
const FIG = { H: 7.4, R: 2.9, bark: [0.24, 0.22, 0.19], col: [0.10, 0.15, 0.05], cards: 40, size: 1.28, t: 0.2 };
const MESQUITE = { H: 5.0, R: 3.5, bark: [0.13, 0.10, 0.08], col: [0.14, 0.19, 0.06], cards: 44, size: 1.15, t: 0.17 };

export const PREFABS = {
	house_bungalow_a: (k) => bungalow(k, 0), house_bungalow_b: (k) => bungalow(k, 1),
	house_bungalow_c: (k) => bungalow(k, 0, CHAR), house_bungalow_d: (k) => bungalow(k, 0, TILE, 4.85),
	// Under sheets of metal, as they are out in the desert.
	house_desert_d: (k) => ranch(k, 0, ZINC, 0.45), house_desert_e: (k) => ranch(k, 0, GREEN, 0.5),
	house_desert_a: (k) => ranch(k, 0), house_desert_b: (k) => ranch(k, 1), house_desert_c: (k) => ranch(k, 2),
	house_tile_a: (k) => tiled(k, 0), house_tile_b: (k) => tiled(k, 1), house_tile_c: (k) => tiled(k, 2),
	house_flats_a: (k) => boxflats(k, 0), house_flats_b: (k) => boxflats(k, 1), house_mobile: (k) => mobile(k),
	tree_palm_tall_a: (k) => palmTall(k, 3, 17), tree_palm_tall_b: (k) => palmTall(k, 8, 13), tree_palm_date: (k) => palmDate(k, 5, 8.4), tree_palm_small: (k) => palmSmall(k, 6),
	tree_paloverde: (k) => desertTree(k, 4, PALOVERDE),
	tree_mesquite: (k) => desertTree(k, 9, MESQUITE), tree_fig: (k) => desertTree(k, 15, FIG),
	tree_cottonwood: (k) => tree(k, 'oak', 21), tree_yucca_a: (k) => yuccaTree(k, 2, 5.2), tree_yucca_b: (k) => yuccaTree(k, 11, 3.8),
	scrub_creosote_a: (k) => creosote(k, 3, 6, 4.2), scrub_creosote_b: (k) => creosote(k, 7, 4, 3.0), scrub_grass: (k) => drygrass(k, 5, 11, 3.6),
	scrub_yucca: (k) => rosette(k, 4, 22, 0.75), scrub_pads: (k) => pads(k, 6), scrub_rocks: (k) => rocks(k, 9, [[0, 0, 0.75], [1.1, 0.5, 0.45], [-0.7, 0.9, 0.34], [0.5, -0.95, 0.26]]),
	bush: (k) => leaves(k, rng(12), [0, 0.45, 0], [0.7, 0.5, 0.7], 14, 0.5, [0.115, 0.165, 0.07]),
	agave: (k) => rosette(k, 14, 18, 0.62),
	/** One metre of a wall of gray blocks. An instance stretches it along x and up. */
	wall_block: (k) => { k.b(-0.5, -0.45, -0.1, 0.5, 0.965, 0.1, OWN, 4.9); k.b(-0.5, 0.965, -0.13, 0.5, 1, 0.13, [0.42, 0.38, 0.32], 0.9, ''); },
	/** A roll-out cart, as it stands beside the house. */
	cart: (k) => {
		const lo = 0.23, hi = 0.30, c = null;
		for (const [s, n] of [[-1, [0, 0, -1]], [1, [0, 0, 1]]]) face(k, [[-lo, 0.1, s * lo], [lo, 0.1, s * lo], [hi, 1.0, s * hi], [-hi, 1.0, s * hi]], c, 0.55, n);
		for (const s of [-1, 1]) { face(k, [[s * lo, 0.1, -lo], [s * lo, 0.1, lo], [s * hi, 1.0, hi], [s * hi, 1.0, -hi]], c, 0.55, [s, 0, 0]); k.tube([[s * 0.27, 0.12, 0.24], [s * 0.33, 0.12, 0.24]], 0.12, DARK, 0.8, 9); }
		k.b(-0.32, 1.0, -0.33, 0.32, 1.06, 0.36, c, 0.5, ''); k.b(-0.24, 0.98, 0.36, 0.24, 1.02, 0.42, DARK, 0.6, '');
	},
	/** Letter boxes for a row of houses, on a plastered pillar. */
	mailbox: (k) => { k.b(-0.3, -0.3, -0.24, 0.3, 1.32, 0.24, [0.50, 0.42, 0.32], 0.9); k.b(-0.35, 1.32, -0.29, 0.35, 1.4, 0.29, TILE, 0.9, ''); for (const x of [-0.13, 0.13]) for (let i = 0; i < 3; i++) k.b(x - 0.11, 0.62 + i * 0.21, -0.255, x + 0.11, 0.8 + i * 0.21, -0.24, METAL, 0.35); },
	/** A bench of punched steel, which does not hold the sun as wood does. */
	bench: (k) => { for (const x of [-0.75, 0.75]) { k.b(x - 0.03, 0, -0.22, x + 0.03, 0.42, 0.22, DARK, 0.5); k.b(x - 0.03, 0.42, 0.2, x + 0.03, 0.86, 0.25, DARK, 0.5); } k.b(-0.95, 0.42, -0.25, 0.95, 0.455, 0.22, [0.16, 0.29, 0.31], 0.5, ''); k.b(-0.95, 0.56, 0.19, 0.95, 0.86, 0.215, [0.16, 0.29, 0.31], 0.5, ''); },
	/** A round litter bin of washed concrete with a steel top. */
	bin: (k) => { k.tube([[0, -0.02, 0], [0, 0.06, 0], [0, 0.78, 0], [0, 0.84, 0]], [0.27, 0.31, 0.31, 0.28], [0.40, 0.33, 0.255], 0.95, 12); k.tube([[0, 0.84, 0], [0, 0.96, 0], [0, 1.06, 0]], [0.26, 0.24, 0.12], DARK, 0.45, 12); },
	/** A bus shelter that is all shade: a deep roof on two posts and a screen of slats on the sunny side. */
	shelter: (k) => {
		for (const x of [-1.5, 1.5]) k.b(x - 0.06, 0, 0.42, x + 0.06, 2.75, 0.54, [0.36, 0.17, 0.09], 0.6);
		face(k, [[-2.3, 2.62, -1.15], [2.3, 2.62, -1.15], [2.3, 2.86, 1.0], [-2.3, 2.86, 1.0]], [0.60, 0.58, 0.53], 0.5, [0, 1, 0]); face(k, [[-2.3, 2.54, -1.15], [2.3, 2.54, -1.15], [2.3, 2.78, 1.0], [-2.3, 2.78, 1.0]], [0.33, 0.31, 0.28], 0.8, [0, -1, 0]);
		k.b(-2.3, 2.53, -1.17, 2.3, 2.63, -1.13, [0.36, 0.17, 0.09], 0.6, ''); k.b(-2.3, 2.77, 0.98, 2.3, 2.87, 1.02, [0.36, 0.17, 0.09], 0.6, '');
		for (let i = 0; i < 9; i++) k.b(-1.44, 0.5 + i * 0.21, 0.46, 1.44, 0.62 + i * 0.21, 0.5, [0.52, 0.47, 0.39], 0.6, '');
		k.b(-1.3, 0.43, -0.02, 1.3, 0.48, 0.4, [0.16, 0.29, 0.31], 0.5, ''); for (const x of [-1, 1]) k.b(x - 0.03, 0, 0.1, x + 0.03, 0.43, 0.3, DARK, 0.5);
	},
	dumpster: (k) => { k.b(-0.95, 0.12, -0.75, 0.95, 1.2, 0.75, OWN, 0.6); k.b(-0.97, 1.2, -0.78, 0, 1.27, 0.78, DARK, 0.6, ''); k.b(0.01, 1.2, -0.78, 0.97, 1.27, 0.78, DARK, 0.6, ''); for (const s of [-1, 1]) k.b(s * 0.95 - 0.08, 0.72, -0.5, s * 0.95 + 0.08, 0.86, 0.5, DARK, 0.6, ''); },
	/** A shipping box, 40 ft long along x. */
	container: (k) => { k.b(-6.1, 0, -1.22, 6.1, 2.59, 1.22, OWN, 0.6);
		// Its folds: strips that stand a little off the side, each with one edge in the shade.
		for (let i = 0; i < 20; i++) for (const s of [-1, 1]) { const x = -5.9 + i * 0.6, z = s * 1.25; face(k, [[x, 0.18, z], [x + 0.28, 0.18, z], [x + 0.28, 2.42, z], [x, 2.42, z]], OWN, 0.68, [0, 0, s]); face(k, [[x + 0.28, 0.18, z], [x + 0.36, 0.18, s * 1.221], [x + 0.36, 2.42, s * 1.221], [x + 0.28, 2.42, z]], OWN, 0.68, [1, 0, 0]); }
		 for (const x of [-0.3, 0.3]) k.b(6.1, 0.1, x - 0.02, 6.14, 2.5, x + 0.02, METAL, 0.4); },
	/** A gantry over the stacks: rows of boxes pass between its legs. */
	crane_yard: (k) => {
		const c = OWN, W = 12, H = 17;
		for (const x of [-W, W]) for (const z of [-4, 4]) { k.b(x - 0.45, 1.2, z - 0.4, x + 0.45, H, z + 0.4, c, 0.5); for (const q of [-1.1, 1.1]) k.tube([[x - 0.3, 0.8, z + q], [x + 0.3, 0.8, z + q]], 0.8, DARK, 0.85, 12); }
		for (const x of [-W, W]) { k.b(x - 0.4, 1.2, -5.4, x + 0.4, 2.0, 5.4, c, 0.5, ''); k.b(x - 0.4, H, -4.6, x + 0.4, H + 0.8, 4.6, c, 0.5, ''); }
		for (const z of [-3.4, 3.4]) k.b(-W - 1.5, H + 0.8, z - 0.45, W + 1.5, H + 2.2, z + 0.45, c, 0.5, '');
		k.b(2, H + 2.2, -3.6, 6.5, H + 4.2, 3.6, [0.55, 0.55, 0.52], 0.6); k.b(-1.6, H - 2.4, -1.2, 0.4, H, 1.2, [0.62, 0.62, 0.58], 0.5, ''); k.b(-1.62, H - 1.9, -1.22, 0.42, H - 0.8, 1.22, GLASS, 0.1);
		k.b(1.5, 9.6, -1.2, 7.5, 9.9, 1.2, [0.62, 0.44, 0.07], 0.5, ''); for (const [x, z] of [[2.4, -1], [6.6, -1], [2.4, 1], [6.6, 1]]) k.tube([[x, 9.9, z], [x, H + 0.8, z]], 0.025, DARK, 0.5, 4, false);
	},
	/** A crane at a wharf, its boom out over the water ahead (-z): the tallest thing in a port. */
	crane_quay: (k) => {
		const c = [0.40, 0.44, 0.46], t = 0.75, H = 35;
		for (const x of [-8, 8]) for (const z of [-9, 9]) { k.b(x - t, 1.6, z - t, x + t, H, z + t, c, 0.5); k.b(x - 1.1, 0, z - 3.2, x + 1.1, 1.8, z + 3.2, DARK, 0.7); }
		for (const x of [-8, 8]) { for (const y of [12, H - 1.4]) k.b(x - 0.6, y, -9, x + 0.6, y + 1.4, 9, c, 0.5, ''); k.tube([[x, 13, 9], [x, H - 1, -9]], 0.4, c, 0.5, 6, false); }
		for (const z of [-9, 9]) k.b(-8, H - 1.4, z - 0.7, 8, H + 0.4, z + 0.7, c, 0.5, '');
		// The boom: two beams tied together, with the cab and the spreader hanging from it.
		for (const x of [-1.9, 1.9]) k.b(x - 0.45, H + 0.4, -58, x + 0.45, H + 2.6, 26, c, 0.5, '');
		for (let z = -57; z <= 25; z += 7) k.b(-1.9, H + 0.6, z - 0.2, 1.9, H + 1.1, z + 0.2, c, 0.5, '');
		for (const x of [-2.4, 2.4]) { k.tube([[x * 3, H, -8.6], [x * 0.5, 60, -7]], 0.5, c, 0.5, 6, false); k.tube([[x * 0.5, 60, -7], [x * 0.8, H + 2.6, -50]], 0.17, c, 0.5, 5, false); k.tube([[x * 0.5, 60, -7], [x * 0.8, H + 2.6, -26]], 0.17, c, 0.5, 5, false); k.tube([[x * 0.5, 60, -7], [x * 0.8, H + 2.6, 24]], 0.2, c, 0.5, 5, false); }
		k.b(-1.5, 59.4, -7.6, 1.5, 60.4, -6.4, c, 0.5, '');
		k.b(-3.4, H + 2.6, 10, 3.4, H + 7.4, 22, [0.62, 0.62, 0.58], 0.6); k.b(-1.2, H - 3, -20, 1.2, H - 0.2, -17.4, [0.62, 0.62, 0.58], 0.5, ''); k.b(-1.22, H - 2.6, -20.05, 1.22, H - 1.3, -18.4, GLASS, 0.1, '');
		k.b(-1.2, 17.4, -34, 1.2, 17.9, -22, [0.62, 0.44, 0.07], 0.5, ''); for (const [x, z] of [[-1, -32], [1, -32], [-1, -24], [1, -24]]) k.tube([[x, 17.9, z], [x, H + 0.4, z]], 0.03, DARK, 0.5, 4, false);
	},
	/** The post and frame of a tall sign beside the road. Its words come from the map. */
	pylon: (k) => { for (const x of [-1.1, 1.1]) k.b(x - 0.16, -0.5, -0.16, x + 0.16, 6.4, 0.16, METAL, 0.5); k.b(-3.1, 6.0, -0.3, 3.1, 8.6, 0.3, [0.10, 0.23, 0.25], 0.5, ''); k.b(-3.2, 8.6, -0.36, 3.2, 8.76, 0.36, [0.62, 0.30, 0.09], 0.5, ''); k.b(-3.2, 5.84, -0.36, 3.2, 6.0, 0.36, [0.62, 0.30, 0.09], 0.5, ''); },
};
/**
 * `name~far` is drawn in place of `name` in the squares that are not close by (world.gd). Only for what stands about in
 * hundreds and costs the most; the outline has to stay the same.
 */
Object.assign(PREFABS, {
	'tree_palm_tall_a~far': (k) => palmTall(k, 3, 17, true), 'tree_palm_tall_b~far': (k) => palmTall(k, 8, 13, true), 'tree_palm_date~far': (k) => palmDate(k, 5, 8.4, true), 'tree_palm_small~far': (k) => palmSmall(k, 6, true),
	'tree_paloverde~far': (k) => desertTree(k, 4, PALOVERDE, true), 'tree_mesquite~far': (k) => desertTree(k, 9, MESQUITE, true), 'tree_fig~far': (k) => desertTree(k, 15, FIG, true), 'tree_cottonwood~far': (k) => desertTree(k, 21, { H: 12, R: 4.3, bark: [0.24, 0.21, 0.17], col: [0.16, 0.22, 0.07], cards: 60, size: 1.5, t: 0.3 }, true),
	'tree_yucca_a~far': (k) => yuccaTree(k, 2, 5.2, true), 'tree_yucca_b~far': (k) => yuccaTree(k, 11, 3.8, true),
	'agave~far': (k) => rosette(k, 14, 9, 0.62, true), 'scrub_yucca~far': (k) => rosette(k, 4, 11, 0.75, true), 'scrub_rocks~far': (k) => rocks(k, 9, [[0, 0, 0.75], [1.1, 0.5, 0.45]]),
	'scrub_grass~far': (k) => drygrass(k, 5, 11, 3.6, 2, 1.5),
	...Object.fromEntries(Object.entries(PREFABS).filter(([k]) => k.startsWith('house_')).map(([k, make]) => [k + '~far', afar(make)])),
	'container~far': (k) => k.b(-6.1, 0, -1.24, 6.1, 2.59, 1.24, OWN, 0.66),
});

/** Footprints of the houses, as HOUSES in prefabs.mjs: half width and half depth in meters, and the shift of the middle; then what is seen of them from far off: height of the walls, rise of the roof, and its color. */
export const HOMES = {
	house_bungalow_a: [5.0, 7.0, 0, 3.1, 1.7, SHINGLE], house_bungalow_b: [5.0, 7.0, 0, 3.6, 0, GRAVEL], house_bungalow_c: [5.0, 7.0, 0, 3.1, 1.7, CHAR], house_bungalow_d: [5.0, 7.0, 0, 3.1, 1.7, TILE],
	house_desert_d: [8.3, 5.0, 0.2, 2.9, 1.2, ZINC], house_desert_e: [8.3, 5.0, 0.2, 2.9, 1.2, GREEN],
	house_desert_a: [8.3, 5.0, 0.2, 2.9, 1.2, SHINGLE], house_desert_b: [8.3, 5.0, 0.2, 2.9, 1.2, TILE_B], house_desert_c: [8.0, 4.6, 0.2, 3.3, 0, [0.55, 0.53, 0.48]],
	house_tile_a: [5.8, 7.2, 0, 5.8, 1.8, TILE], house_tile_b: [5.8, 7.2, 0, 5.8, 1.8, TILE], house_tile_c: [5.8, 7.2, 0, 5.8, 1.8, TILE_B],
	house_flats_a: [7.4, 8.8, 0.5, 8.8, 0, GRAVEL], house_flats_b: [7.4, 8.8, 0.5, 8.8, 0, GRAVEL], house_mobile: [7.5, 4.0, 0, 3.2, 0.35, [0.52, 0.51, 0.48]],
};
