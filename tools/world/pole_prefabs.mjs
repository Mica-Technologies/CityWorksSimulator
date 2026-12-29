// The poles of the power company and what hangs on them, in the way of two regions: weathered gray wood with brown glazed
// porcelain in New England, dark brown wood with pale insulators and more arms in the Southwest. Each is modelled about its
// foot with its front, the street, to -Z, so that the wires run along X and an arm lies along Z.
// There are three of each: the plain one, `name~near` for those a few steps away, with everything somebody at the foot or in
// the bucket sees (the game puts it in the place of the other: line_closeup.gd), and `name~far` (prefabs.mjs).
// Where the wires are held is in RIGS. The map hands it to the game with grid.json, so that both know the same places.
import { Kit, made, STEEL, WOOD_UP, WOOD_ACROSS, OLD_PAINT } from './mesh.mjs';
import { MODELS, HIGH_KIND } from './towers.mjs';

const LOOKS = {
	newengland: { wood: [0.232, 0.202, 0.170], arm: [0.225, 0.192, 0.158], glaze: [0.115, 0.050, 0.030], disc: [0.44, 0.46, 0.48], can: [0.47, 0.49, 0.50], bushing: [0.40, 0.42, 0.45], cut: [0.42, 0.44, 0.46], steps: false, strap: 'v' },
	southwest: { wood: [0.122, 0.082, 0.059], arm: [0.150, 0.104, 0.074], glaze: [0.62, 0.63, 0.61], disc: [0.66, 0.67, 0.66], can: [0.60, 0.62, 0.61], bushing: [0.60, 0.61, 0.60], cut: [0.58, 0.59, 0.58], steps: true, strap: 'flat', bands: true },
};
export const GALV = made([0.56, 0.58, 0.59], STEEL), DULL = [0.30, 0.31, 0.32], CONC = [0.5, 0.49, 0.47], BLACK = [0.022, 0.022, 0.024], CABLE = [0.03, 0.03, 0.032], COPPER = [0.17, 0.115, 0.075], GREEN = [0.12, 0.21, 0.15];
const YELLOW = [0.75, 0.55, 0.05], RED = [0.55, 0.05, 0.04], ALU = [0.66, 0.67, 0.67], TUBE = [0.50, 0.44, 0.33], PALE = [0.58, 0.60, 0.61], CONDUIT = [0.40, 0.41, 0.42];
const PAINT = (c) => made(c, OLD_PAINT), WOOD = (c) => made(c, WOOD_ACROSS);
export { YELLOW, RED, PALE, PAINT, WOOD };

// ---------------------------------------------------------------- where the wires are held

/**
 * By kind of pole, about its foot. `hot`: the high wires,
 * `strand`: the steel wire that carries spacer cable, `more`: open wires on an arm lower down. The neutral, the house wires and the
 * telephone are the same everywhere, but for a pole whose neutral has to go round what hangs there: see `rigOf`.
 */
export const RIGS = {
	arm: { hot: [[-0.17, 11.06, -1.1], [-0.17, 11.06, -0.45], [-0.17, 11.06, 1.1]] },
	side: { hot: [[-0.17, 11.06, -0.55], [-0.17, 11.06, -1.2], [-0.17, 11.06, -1.85]] },
	spacer: { hot: [[0, 11.24, -0.61], [0, 11.24, -0.25], [0, 10.96, -0.43]], strand: [0, 11.56, -0.43] },
	single: { hot: [[0, 11.98, -0.13]] },
	// On a pole that a high line has made taller, and so thicker up there.
	single_out: { hot: [[0, 11.98, -0.36]] },
	// Where a line stops: its wires pull at strings of insulators, to one side or the other.
	end_a: { hot: [[0.72, 10.81, -1.1], [0.72, 10.81, -0.45], [0.72, 10.81, 1.1]] }, end_b: { hot: [[-0.72, 10.81, -1.1], [-0.72, 10.81, -0.45], [-0.72, 10.81, 1.1]] },
	single_end_a: { hot: [[0.68, 11.45, 0]] }, single_end_b: { hot: [[-0.68, 11.45, 0]] },
};
/** How deep a wire hangs: `per` times the square of the span, as a wire that is pulled alike everywhere does, and at most `most` of the span. */
export const SAG = { hot: [0.00030, 0.019], strand: [0.00018, 0.012], low: [0.00036, 0.019], phone: [0.00027, 0.019], drop: [0.0010, 0.034] };
const LOW = { neutral: 9.45, house: 8.7 };

/**
 * What each thing on a pole is joined to the high wires by: the wire it hangs from and the place, in turn. All of these are loose wires
 * that the game draws with the others, so that they always end where those are.
 */
const LEADS = {
	line_tx: [[1, -0.34, 10.69, -0.15]], line_fuse: [[1, 0.55, 10.49, -0.16]],
	line_bank: [[0, -0.34, 10.69, -0.95], [1, -0.34, 10.69, -0.15], [2, -0.34, 10.69, 0.65]],
	line_recloser: [-0.28, 0, 0.28].flatMap((x, i) => [[i, x, 10.41, -0.58], [i, x, 10.41, -0.30]]),
	line_tie: [-1.05, 0.38, 1.05].map((x, i) => [i, x, 10.56, -0.2]), line_riser: [-0.42, -0.2, 0.02].map((x, i) => [i, x, 9.95, -0.16]),
	line_cap: [-0.55, -0.05, 0.45].map((x, i) => [i, x, 9.9, -0.33]),
};
/** A rig as the game reads it, for a pole that has these `parts`; `phone`: its cables, [height, half as thick], `more`: open wires. */
export function rigOf(kind, parts, phone, more) {
	const R = RIGS[kind], has = (n) => parts.some((p) => p.startsWith(n)), leads = [];
	for (const [n, l] of Object.entries(LEADS)) if (has(n)) for (const [i, ...at] of l) leads.push([R.hot.length > 1 ? i : 0, ...at]);
	// A neutral on the face of the pole would go through a transformer, and on the other side of it through a recloser.
	const back = has('line_recloser') || has('line_cap') || has('line_riser');
	return { kind, hot: R.hot, ...(R.strand ? { strand: R.strand } : {}), neutral: [0, LOW.neutral, back ? 0.25 : has('line_tx') || has('line_bank') ? -0.40 : -0.21], house: [0, LOW.house, -0.21], phone: phone.map(([y, w]) => [0, y, -0.25, w]), ...(more ? { more: DENSE } : {}), ...(leads.length ? { leads } : {}) };
}

// ---------------------------------------------------------------- shapes

export const unit = (v) => { const l = Math.hypot(...v) || 1; return v.map((x) => x / l); };
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const sub = (a, b) => a.map((v, i) => v - b[i]);
const axes = (d) => { const u = unit(cross(Math.abs(d[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0], d)); return [u, cross(d, u)]; };
/** Turned round a line from `at` along `way`: [radius, how far along] from one end to the other, lit as it is curved. */
export function lathe(k, at, way, profile, c, rough, sides) {
	if (k.plain) {
		// From far off it is a stick as thick as it is on average, and a pin is nothing.
		const most = Math.max(...profile.map((q) => q[0])), lo = profile[0][1], hi = profile.at(-1)[1];
		if (most < 0.03 || hi - lo < 0.05) return;
		if (profile.length > 4) profile = most > 0.2 ? [[most, lo], [most, hi - 0.05], [0, hi]] : [[most * 0.72, lo], [most * 0.72, hi], [0, hi]];
		sides = most > 0.2 ? 7 : 4;
	}
	const S = k.get('flat'), d = unit(way), [u, w] = axes(d), uv = [c[0], c[1]], v2 = [c[2], rough + (c.made || 0)];
	const dirs = Array.from({ length: sides }, (_, j) => { const t = (j / sides) * Math.PI * 2; return [0, 1, 2].map((q) => u[q] * Math.cos(t) + w[q] * Math.sin(t)); });
	for (let i = 0; i + 1 < profile.length; i++) {
		const [r0, y0] = profile[i], [r1, y1] = profile[i + 1], n = unit([y1 - y0, r0 - r1]);
		if (Math.hypot(r1 - r0, y1 - y0) < 1e-6 || r0 + r1 < 1e-6) continue;
		const ring = (r, y) => dirs.map((e) => S.vert([0, 1, 2].map((q) => at[q] + d[q] * y + e[q] * r), [0, 1, 2].map((q) => e[q] * n[0] + d[q] * n[1]), uv, v2));
		const a = ring(r0, y0), b = ring(r1, y1);
		for (let j = 0; j < sides; j++) { const m = (j + 1) % sides; if (r1 > 1e-6) S.tri(a[j], b[j], b[m]); if (r0 > 1e-6) S.tri(a[j], b[m], a[m]); }
	}
}
/** A bar of flat steel or a timber from a to b, `w` wide level across it and `h` thick. */
export function beam(k, a, b, w, h, c, rough = 0.6) {
	if (k.plain && (Math.max(w, h) < 0.045 || Math.hypot(...sub(a, b)) < 0.2)) return;
	const S = k.get('flat'), d = unit(sub(b, a)), [u, v] = axes(d), uv = Array(4).fill([c[0], c[1]]), u2 = [c[2], rough + (c.made || 0)];
	const p = (e, i, j) => [0, 1, 2].map((q) => e[q] + u[q] * i * w / 2 + v[q] * j * h / 2);
	const face = (q, n) => { const g = cross(sub(q[2], q[0]), sub(q[1], q[0])); if (g[0] * n[0] + g[1] * n[1] + g[2] * n[2] < 0) q.reverse(); S.quad(q[0], q[1], q[2], q[3], uv, u2, n); };
	for (const s of [-1, 1]) {
		face([p(a, s, -1), p(b, s, -1), p(b, s, 1), p(a, s, 1)], u.map((x) => x * s));
		face([p(a, -1, s), p(b, -1, s), p(b, 1, s), p(a, 1, s)], v.map((x) => x * s));
		const e = s < 0 ? a : b;
		if (!k.plain) face([p(e, -1, -1), p(e, 1, -1), p(e, 1, 1), p(e, -1, 1)], d.map((x) => x * s));
	}
}
export const box = (k, x0, y0, z0, x1, y1, z1, c, rough = 0.6, skip = '') => k.box([x0, y0, z0], [x1, y1, z1], c, rough, skip);
/** A bolt through something: washer, nut and a bit of thread at its end. */
const bolt = (k, at, way, r = 0.014) => { lathe(k, at, way, [[r * 1.9, 0], [r * 1.9, 0.005], [r * 1.2, 0.005], [r * 1.2, 0.018], [r * 0.6, 0.018], [r * 0.6, 0.04], [0, 0.04]], GALV, 0.5, 6); };
/** Loose wire through points, bent evenly. */
export function lead(k, pts, r, c, near) {
	if (!near) { k.tube(pts, r, c, 0.6, 3, false); return; }
	const out = [], n = pts.length - 1, at = (i) => pts[Math.max(0, Math.min(n, i))];
	for (let i = 0; i < n; i++) for (let j = 0; j < 4; j++) {
		const t = j / 4, [a, b, e, f] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
		out.push([0, 1, 2].map((q) => 0.5 * (2 * b[q] + (e[q] - a[q]) * t + (2 * a[q] - 5 * b[q] + 4 * e[q] - f[q]) * t * t + (3 * b[q] - a[q] - 3 * e[q] + f[q]) * t ** 3)));
	}
	k.tube([...out, pts[n]], r, c, 0.6, 5, false);
}
/** Sheds along a line: rubber or porcelain, `n` of them of radius `r` on a body half as thick. */
export function sheds(k, at, way, l, r, n, c, near, rough = 0.28) {
	const p = [[0, 0], [r * 0.5, 0]], h = l / n;
	for (let i = 0; i < n; i++) p.push([r * 0.5, h * (i + 0.12)], [r, h * (i + 0.40)], [r * 0.96, h * (i + 0.50)], [r * 0.5, h * (i + 0.82)]);
	lathe(k, at, way, near ? [...p, [r * 0.5, l], [0, l]] : [[0, 0], [r * 0.6, 0], ...Array.from({ length: Math.min(n, 3) }, (_, i) => [[r, l * (i + 0.4) / Math.min(n, 3)], [r * 0.6, l * (i + 0.95) / Math.min(n, 3)]]).flat(), [0, l]], c, rough, near ? 14 : 6);
}

// ---------------------------------------------------------------- the pole

// Slim enough up to where signs hang: build.mjs keeps room for 0.15 m, so that no STOP sign is behind one.
const wide = (y, top = 11.75) => 0.150 - 0.042 * (y + 1) / (top + 1);
/** The trunk of a tree: round, tapered, never quite straight, and cut to a roof on top so that rain runs off. */
export function trunk(k, L, near, { top = 11.75, metal = null, reach = wide, bare = false } = {}) {
	const c = metal || made(L.wood, WOOD_UP), sides = near ? 18 : k.plain ? 5 : 8, S = k.get('flat'), uv = [c[0], c[1]], v2 = [c[2], (metal ? 0.45 : 0.95) + (c.made || 0)];
	const ys = [...(near ? [-1, 0, 0.6, 1.3, 2.2, 3.4, 4.8, 6.2, 7.6, 8.6, 9.6, 10.6, 13, 16] : k.plain ? [-1] : [-1, 2.2, 4.8, 7.6]).filter((y) => y < top - 0.4), top - 0.12];
	const bow = (y) => (metal || y > 8.6 || y < 3.2 ? 0 : 0.028 * Math.sin(((y - 3.2) / 5.4) * Math.PI));
	let was = null;
	// Old poles of the desert are nearly black at the foot, from the tar that keeps the wood from rotting.
	const black = L.bands && !metal && !L.pale && !k.plain && made(L.wood.map((v) => v * 0.36), WOOD_UP);
	const ring = (y, r, cut) => Array.from({ length: sides }, (_, j) => {
		const t = (j / sides) * Math.PI * 2, n = [Math.cos(t), 0, Math.sin(t)], q = metal ? 1 : 1 + 0.018 * Math.sin(t * 2 + y * 0.8) + 0.012 * Math.sin(t * 3 - y * 1.7);
		const t2 = black && y < 2.5;
		return S.vert([n[0] * r * q + bow(y), y - (cut ? Math.abs(n[2]) * r * 0.62 : 0), n[2] * r * q + bow(y) * 0.6], n, t2 ? [black[0], black[1]] : uv, t2 ? [black[2], v2[1]] : v2);
	});
	for (const y of [...ys, top]) {
		const now = ring(y, reach(y, top), y === top);
		if (was) for (let j = 0; j < sides; j++) { const m = (j + 1) % sides; S.tri(was[j], now[m], now[j]); S.tri(was[j], was[m], now[m]); }
		was = now;
	}
	// The two sides of the roof.
	const at = (i) => S.v.slice((i - S.before) * 10, (i - S.before) * 10 + 3);
	for (let j = 0; j < sides; j++) {
		const a = at(was[j]), b = at(was[(j + 1) % sides]), n = unit([0, 0.85, a[2] + b[2]]), t = [n, n, n].map((q, i) => S.vert([[0, top, 0], a, b][i], q, uv, v2));
		S.tri(t[0], t[1], t[2]);
	}
	if (metal) lathe(k, [0, 0, 0], [0, 1, 0], [[reach(0) + 0.004, -0.2], [reach(1.4) + 0.004, 1.4], [reach(1.4), 1.4]], GREEN, 0.5, sides);
	if (L.bands) bands(k, reach, near, bare ? 0 : top);
	if (bare) return;
	// The wire to its ground rod under a strip of molding, and the plate with its number.
	const up = (y) => { const r = reach(y) / Math.SQRT2 + (near ? 0.004 : -0.006); return [r + bow(y), y, r + bow(y) * 0.6]; };
	if (near) {
		for (let y = -0.1; y < 2.3; y += 0.8) beam(k, up(y), up(Math.min(2.4, y + 0.8)), 0.034, 0.018, [0.30, 0.31, 0.31], 0.6);
		k.tube([2.4, 4, 6, 8, 9.4].map(up), 0.004, COPPER, 0.5, 4, false);
		for (let y = 0.3; y < 9; y += 0.85) { const p = up(y); box(k, p[0] - 0.016, y - 0.006, p[2] - 0.004, p[0] + 0.012, y + 0.006, p[2] + 0.012, GALV); }
	} else k.tube([up(0), up(3)], 0.012, [0.28, 0.27, 0.25], 0.6, 3, false);
	const r = reach(1.8);
	box(k, -0.055 + bow(1.8), 1.62, -r - 0.004, 0.055 + bow(1.8), 1.98, -r + 0.006, near ? [0.10, 0.11, 0.11] : ALU, 0.4);
	if (near) for (const y of [1.60, 1.99]) lathe(k, [bow(1.8), y + 0.004, -r + 0.004], [0, 0, -1], [[0.006, 0], [0.006, 0.006], [0, 0.008]], GALV, 0.5, 6);
	if (near && L.steps) for (let i = 0, y = 2.9; y < 10.2; i++, y += 0.42) {
		// Steps to climb it, one to a side.
		const s = i % 2 ? 1 : -1, a = [s * (reach(y) - 0.02) + bow(y), y, bow(y) * 0.6];
		k.tube([a, [a[0] + s * 0.15, y, a[2]]], 0.0085, GALV, 0.5, 5); k.tube([[a[0] + s * 0.15, y - 0.008, a[2]], [a[0] + s * 0.15, y + 0.03, a[2]]], 0.0085, GALV, 0.5, 5);
	}
}
/** What marks a pole of the Southwest: yellow stripes round its foot that shine in the light of a car, and one high up under the wires. */
function bands(k, reach, near, top) {
	const ring = (y, h, c) => lathe(k, [0, y, 0], [0, 1, 0], [[reach(y) * 1.03, 0], [reach(y) * 1.03 + 0.004, 0], [reach(y) * 1.03 + 0.004, h], [reach(y) * 1.03, h]], c, 0.45, near ? 18 : 8);
	for (const y of [1.18, 1.42]) ring(y, 0.09, YELLOW);
	if (top > 10) ring(10.02, 0.13, YELLOW);
}
/** Black and yellow round the foot, where a truck may turn too tight. */
const striped = (k, near) => { for (let i = 0; i < 4; i++) { const y = 0.75 + i * 0.16; lathe(k, [0.008, y, 0.005], [0, 1, 0], [[wide(y), 0], [wide(y) + 0.004, 0], [wide(y) + 0.004, 0.16], [wide(y), 0.16]], i % 2 ? YELLOW : BLACK, 0.5, near ? 18 : 8); } };

/** A pin with its insulator, the wire lying in the groove on top at 25 cm over the timber. */
export function pin(k, L, x, y, z, near) {
	const s = near ? 16 : 6;
	lathe(k, [x, y, z], [0, 1, 0], [[0.011, -0.16], [0.011, 0.06]], GALV, 0.5, near ? 6 : 3);
	if (near) { bolt(k, [x, y - 0.115, z], [0, -1, 0]); lathe(k, [x, y, z], [0, 1, 0], [[0.03, 0], [0.03, 0.007], [0.011, 0.010]], GALV, 0.5, 10); }
	const body = [[0.022, 0.045], [0.070, 0.040], [0.078, 0.062], [0.060, 0.090], [0.046, 0.096], [0.062, 0.108], [0.060, 0.126], [0.042, 0.150], [0.034, 0.166], [0.045, 0.176], [0.045, 0.192], [0.030, 0.202], [0, 0.204]];
	lathe(k, [x, y, z], [0, 1, 0], near ? body : [[0.022, 0.045], [0.076, 0.055], [0.056, 0.11], [0.036, 0.16], [0.043, 0.19], [0, 0.204]], L.glaze, L.steps ? 0.4 : 0.16, s);
	if (near) for (const m of [-1, 1]) k.tube([[x - 0.16, y + 0.192, z + m * 0.008], [x - 0.05, y + 0.186, z + m * 0.034], [x, y + 0.172, z + m * 0.040], [x + 0.05, y + 0.186, z + m * 0.034], [x + 0.16, y + 0.192, z + m * 0.008]], 0.0035, DULL, 0.5, 4, false);
}
/** An arm at height `y` on the side of the pole at `s`, from z0 to z1, bolted through, with its braces. */
function arm(k, L, y, z0, z1, near, { s = -1, brace = true, deep = 0.118, metal = false, r = wide(y) } = {}) {
	const x = s * (r + 0.035), c = metal ? GALV : L.pale ? PLASTIC : made(L.arm, WOOD_ACROSS);
	beam(k, [x, y, z0], [x, y, z1], 0.092, deep, c, metal ? 0.5 : 0.95);
	if (near) {
		bolt(k, [x + s * 0.046, y, 0], [s, 0, 0], 0.016); bolt(k, [-s * r, y, 0], [-s, 0, 0], 0.016);
		if (!metal) for (const z of [z0 + 0.06, z1 - 0.06]) lathe(k, [x, y - deep / 2 - 0.004, z], [0, 1, 0], [[0.006, 0], [0.006, deep + 0.008]], GALV, 0.5, 5);
	}
	if (!brace) return;
	const out = x + s * 0.052, foot = [s * (wide(y - 0.6) + 0.006), y - 0.62, 0];
	for (const z of [z0, z1]) if (Math.abs(z) > 0.6) {
		const e = [out, y - 0.02, z * 0.62];
		if (L.strap === 'v') beam(k, e, foot, 0.034, 0.007, GALV, 0.5); else beam(k, e, foot, 0.030, 0.030, near ? GALV : DULL, 0.5);
		if (near) bolt(k, [out + s * 0.004, y - 0.02, z * 0.62], [s, 0, 0], 0.009);
	}
	if (near) bolt(k, [foot[0] + s * 0.004, foot[1] + 0.01, 0], [s, 0, 0], 0.011);
}
/** An arm on a pole of another thickness, for towers.mjs. */
export const crossarm = (k, L, y, z0, z1, near, r) => arm(k, L, y, z0, z1, near, r ? { r } : {});
/** The arms of today are pulled from glass and resin, pale gray and without a grain. */
const PLASTIC = [0.43, 0.43, 0.41];
/** What holds the lower wires: the spools of the neutral and of the house wires, and the clamps of the phone cables. */
function racks(k, L, near) {
	for (const y of [9.45, 8.7]) {
		const r = wide(y);
		beam(k, [0, y - 0.13, -r - 0.012], [0, y + 0.13, -r - 0.012], 0.045, 0.012, GALV, 0.5);
		for (const s of [-1, 1]) beam(k, [0, y + s * 0.055, -r - 0.012], [0, y + s * 0.055, -0.225], 0.03, 0.008, GALV, 0.5);
		lathe(k, [0, y - 0.045, -0.185], [0, 1, 0], near ? [[0, 0], [0.036, 0], [0.040, 0.012], [0.040, 0.026], [0.026, 0.040], [0.026, 0.050], [0.040, 0.064], [0.040, 0.078], [0.036, 0.09], [0, 0.09]] : [[0, 0], [0.038, 0], [0.038, 0.09], [0, 0.09]], L.steps ? L.glaze : [0.20, 0.085, 0.045], 0.2, near ? 14 : 5);
	}
	for (const y of [7.2, 6.8]) {
		const r = wide(y);
		box(k, -0.035, y - 0.055, -0.235, 0.035, y + 0.055, -r + 0.01, GALV, 0.5);
		// Where the telephone company joins its cables: a black case that hangs under them.
		if (near && L.bands && y < 7) lathe(k, [0.42, y - 0.02, -0.25], [1, 0, 0], [[0, 0], [0.03, 0.01], [0.085, 0.06], [0.085, 0.58], [0.03, 0.63], [0, 0.64]], BLACK, 0.7, 12);
		if (near) { bolt(k, [0, y + 0.045, -0.235], [0, 0, -1]); box(k, -0.075, y - 0.030, -0.262, 0.075, y + 0.030, -0.235, GALV, 0.5); }
	}
}

const base = (k, L, near, more) => { trunk(k, L, near, more); racks(k, L, near); };
const arms = {
	pole_utility: (k, L, near) => { base(k, L, near); arm(k, L, 10.81, -1.22, 1.22, near); for (const p of RIGS.arm.hot) pin(k, L, p[0], 10.869, p[2], near); },
	// Where the line stops or turns: one arm on each side of the pole, bolted together at their ends.
	pole_double: (k, L, near) => {
		base(k, L, near); striped(k, near);
		arm(k, L, 10.81, -1.22, 1.22, near); arm(k, L, 10.81, -1.22, 1.22, near, { s: 1 });
		for (const z of [-1.1, 1.1]) lathe(k, [-0.23, 10.81, z], [1, 0, 0], [[0.009, 0], [0.009, 0.46]], GALV, 0.5, near ? 6 : 3);
		for (const p of RIGS.arm.hot) pin(k, L, p[0], 10.869, p[2], near);
	},
	// All three over the street side, away from what stands behind the pole.
	pole_side: (k, L, near) => {
		base(k, L, near); arm(k, L, 10.81, -1.98, 0.16, near, { brace: false });
		const r = wide(9.75), s = -1;
		beam(k, [s * (wide(10.8) + 0.088), 10.78, -1.25], [s * (r + 0.02), 9.75, -0.03], L.steps ? 0.045 : 0.05, L.steps ? 0.012 : 0.05, L.steps ? GALV : made(L.arm, WOOD_ACROSS), 0.6);
		if (near) { bolt(k, [s * (wide(10.8) + 0.10), 10.79, -1.24], [s, 0, 0], 0.011); bolt(k, [s * (r + 0.03), 9.77, -0.04], [s, 0, 0], 0.011); }
		for (const p of RIGS.side.hot) pin(k, L, p[0], 10.869, p[2], near);
	},
	// Covered wires in a bundle under a steel strand, close to the pole.
	pole_spacer: (k, L, near) => {
		base(k, L, near);
		const y = 11.56, r = wide(11.4);
		beam(k, [0, 11.42, -r + 0.01], [0, y - 0.02, -0.43], 0.045, 0.045, GALV, 0.5); beam(k, [0, 11.12, -r + 0.01], [0, 11.46, -0.27], 0.03, 0.012, GALV, 0.5);
		beam(k, [0, 11.06, -r - 0.004], [0, 11.62, -r - 0.004], 0.075, 0.010, GALV, 0.5);
		box(k, -0.07, y - 0.03, -0.46, 0.07, y + 0.022, -0.40, GALV, 0.5);
		// The arm lower down that keeps the bundle from swinging into the wood.
		beam(k, [0, 10.96, -wide(10.96) + 0.01], [0, 10.96, -0.40], 0.035, 0.035, L.disc, 0.4);
		spacer(k, [0, y, -0.43], [1, 0, 0], L.disc, near);
		if (near) for (const q of [11.12, 11.56]) bolt(k, [0, q, -r - 0.01], [0, 0, -1]);
	},
	// Two and three arms one under the other, as in old streets of the Southwest.
	pole_dense: (k, L, near) => {
		arms.pole_utility(k, L, near); arm(k, L, 7.93, -1.02, 1.02, near, { deep: 0.10 });
		for (const p of DENSE) { const y = 7.98; lathe(k, [p[0], y, p[2]], [0, 1, 0], [[0.008, 0], [0.008, 0.03], [0.036, 0.03], [0.040, 0.05], [0.028, 0.062], [0.032, 0.08], [0.018, 0.095], [0, 0.097]], near ? [0.10, 0.20, 0.19] : L.glaze, 0.15, near ? 12 : 5); }
	},
	pole_end_a: (k, L, near) => stop(k, L, near, 1), pole_end_b: (k, L, near) => stop(k, L, near, -1),
	pole_single_end_a: (k, L, near) => { base(k, L, near); strain(k, L, [0.08, 11.45, 0], 1, near); }, pole_single_end_b: (k, L, near) => { base(k, L, near); strain(k, L, [-0.08, 11.45, 0], -1, near); },
	pole_single_out: (k, L, near) => { base(k, L, near); beam(k, [0, 11.55, -0.08], [0, 11.62, -0.38], 0.05, 0.05, GALV, 0.5); topPin(k, L, near, -0.36); },
	pole_single: (k, L, near) => { base(k, L, near); topPin(k, L, near); },
	pole_single_arm: (k, L, near) => { arms.pole_single(k, L, near); arm(k, L, 7.93, -1.02, 1.02, near, { deep: 0.10 }); for (const p of DENSE) { const y = 7.98; lathe(k, [p[0], y, p[2]], [0, 1, 0], [[0.008, 0], [0.008, 0.03], [0.040, 0.03], [0.040, 0.05], [0.028, 0.062], [0.032, 0.08], [0, 0.097]], near ? [0.10, 0.20, 0.19] : L.glaze, 0.15, near ? 12 : 5); } },
	// Steel with a green foot, here and there where a wooden one has been hit too often.
	pole_metal: (k, L, near) => { base(k, L, near, { metal: [0.50, 0.52, 0.53] }); arm(k, L, 10.81, -1.22, 1.22, near, { metal: true }); for (const p of RIGS.arm.hot) pin(k, L, p[0], 10.869, p[2], near); },
	pole_metal_one: (k, L, near) => { base(k, L, near, { metal: [0.50, 0.52, 0.53] }); topPin(k, L, near); },
};
/** Where the open wires lie on the arm lower down. */
export const DENSE = [[-0.18, 8.07, -0.92], [-0.18, 8.07, -0.42], [-0.18, 8.07, 0.42], [-0.18, 8.07, 0.92]];
/** The one high wire of a side street, on a bracket at the very top. */
function topPin(k, L, near, z = -0.13) {
	const r = wide(11.5);
	beam(k, [0, 11.36, -r - 0.006], [0, 11.72, -r - 0.006], 0.05, 0.010, GALV, 0.5);
	lathe(k, [0, 11.60, z], [0, 1, 0], [[0.013, 0], [0.013, 0.24]], GALV, 0.5, near ? 6 : 3);
	const p = near ? [[0.026, 0.215], [0.074, 0.208], [0.082, 0.228], [0.062, 0.262], [0.048, 0.268], [0.064, 0.282], [0.060, 0.302], [0.040, 0.334], [0.034, 0.352], [0.045, 0.362], [0.045, 0.374], [0.030, 0.386], [0, 0.388]] : [[0.026, 0.215], [0.080, 0.225], [0.058, 0.28], [0.036, 0.34], [0.044, 0.37], [0, 0.388]];
	lathe(k, [0, 11.60, z], [0, 1, 0], p, L.glaze, L.steps ? 0.4 : 0.16, near ? 16 : 6);
	if (near) { for (const y of [11.42, 11.66]) bolt(k, [0, y, -r - 0.012], [0, 0, -1], 0.010); }
}
/** A string of insulators that a wire pulls at, along x to the side of `s`: discs, or one of rubber in the Southwest. */
function strain(k, L, at, s, near) {
	const [x, y, z] = at, l = 0.44;
	beam(k, [x, y, z], [x + s * 0.10, y, z], 0.03, 0.012, GALV, 0.5);
	if (L.steps) sheds(k, [x + s * 0.10, y, z], [s, 0, 0], l, 0.052, 8, L.disc, near);
	else for (let i = 0; i < 3; i++) lathe(k, [x + s * (0.10 + i * l / 3), y, z], [s, 0, 0], near ? [[0, 0], [0.035, 0], [0.045, 0.03], [0.125, 0.055], [0.128, 0.068], [0.060, 0.075], [0.030, 0.085], [0.016, l / 3]] : [[0.03, 0], [0.12, 0.06], [0.03, 0.085], [0.016, l / 3]], L.disc, 0.2, near ? 16 : 6);
	beam(k, [x + s * (0.10 + l), y, z], [x + s * 0.60, y, z], 0.04, 0.03, GALV, 0.45);
}
/** The end of a line: two arms bolted together, and strings that hold the wires against their pull. */
function stop(k, L, near, s) {
	base(k, L, near); arm(k, L, 10.81, -1.22, 1.22, near); arm(k, L, 10.81, -1.22, 1.22, near, { s: 1 });
	for (const z of [-1.1, -0.45, 1.1]) { lathe(k, [-0.23, 10.81, z], [1, 0, 0], [[0.009, 0], [0.009, 0.46]], GALV, 0.5, near ? 6 : 3); strain(k, L, [s * 0.14, 10.81, z], s, near); }
}
/** The gray diamond that keeps covered wires apart, hung on its strand; `along` is the way of the wires. */
export function spacer(k, at, along, c, near) {
	const [u] = axes(unit(along)), p = (z, y) => [0, 1, 2].map((q) => at[q] + u[q] * z + (q === 1 ? y : 0)), t = near ? 0.026 : 0.034;
	beam(k, p(0, 0.02), p(0, -0.30), t, t, c, 0.45); beam(k, p(0, -0.30), p(0, -0.62), t, t, c, 0.45);
	for (const s of [-1, 1]) { beam(k, p(0, -0.12), p(s * 0.18, -0.30), t, t, c, 0.45); beam(k, p(s * 0.18, -0.30), p(0, -0.56), t, t, c, 0.45); }
	if (near) for (const [z, y] of [[-0.18, -0.32], [0.18, -0.32], [0, -0.60]]) lathe(k, p(z, y).map((v, q) => v - along[q] * 0.03), along, [[0.034, 0], [0.040, 0.012], [0.040, 0.048], [0.034, 0.06]], c, 0.45, 10);
}

// ---------------------------------------------------------------- transformers

/** Holds the neutral farther out, at `z`, where something stands in its way at the pole. */
const stand = (k, z, near) => { const s = Math.sign(z); beam(k, [0, 9.45, s * 0.10], [0, 9.45, z - s * 0.02], 0.035, 0.030, GALV, 0.5); lathe(k, [0, 9.41, z], [0, 1, 0], [[0, 0], [0.026, 0], [0.026, 0.03], [0.018, 0.04], [0.026, 0.05], [0.026, 0.08], [0, 0.08]], [0.20, 0.085, 0.045], 0.2, near ? 10 : 4); };
/** The can of a transformer with its lid, about the middle of its bottom, bushings to the top and to +X, the pole to -X. */
function can(k, L, x, y, r, h, near, old) {
	const s = near ? 28 : 12, paint = old ? made(L.can.map((v) => v * 1.04), OLD_PAINT) : L.can, at = [x, y, 0], R = old ? r * 0.94 : r;
	// Open below its bottom: a skirt, and the floor a hand higher.
	lathe(k, at, [0, 1, 0], [[0, 0.045], [R - 0.012, 0.045], [R - 0.012, 0], [R, 0], [R, h - 0.06], [r + 0.014, h - 0.05], [r + 0.014, h - 0.012], [r + 0.004, h], [r * 0.80, h + 0.032], [r * 0.4, h + 0.050], [0, h + 0.054]], paint, old ? 0.7 : 0.42, s);
	const n = old && !k.plain ? (near ? 26 : 12) : 0;
	for (let i = 0; i < n; i++) {
		// Fins that carry the heat off, all round but for where it hangs and where the wires come out.
		const a = (i / n) * Math.PI * 2, d = [Math.cos(a), 0, Math.sin(a)];
		if (Math.abs(d[2]) < 0.28) continue;
		beam(k, [x + d[0] * (R + 0.020), y + h * 0.13, d[2] * (R + 0.020)], [x + d[0] * (R + 0.020), y + h * 0.80, d[2] * (R + 0.020)], Math.abs(d[2]) > 0.7 ? 0.010 : 0.034, Math.abs(d[2]) > 0.7 ? 0.044 : 0.034, paint, 0.7);
	}
	for (const q of [h * 0.18, h * 0.80]) { beam(k, [0.10, y + q, 0], [x - r + 0.012, y + q, 0], 0.09, 0.055, near ? GALV : DULL, 0.5); if (near) for (const z of [-1, 1]) beam(k, [x - r + 0.004, y + q - 0.05, z * 0.045], [x - r + 0.004, y + q + 0.05, z * 0.045], 0.012, 0.03, GALV); }
	// The high side on the lid, its cap on, and the arrester that hangs on the rim beside it.
	sheds(k, [x, y + h + 0.045, 0], [0, 1, 0], 0.225, 0.052, 4, L.bushing, near);
	lathe(k, [x, y + h + 0.27, 0], [0, 1, 0], [[0, 0], [0.018, 0], [0.018, 0.035], [0, 0.036]], COPPER, 0.4, near ? 8 : 4);
	const ay = y + h * 0.52, az = -r - 0.075;
	sheds(k, [x + 0.02, ay, az], [0, 1, 0], 0.30, old ? 0.040 : 0.048, 6, old ? [0.33, 0.35, 0.37] : L.disc, near);
	beam(k, [x + 0.02, ay - 0.01, az], [x + 0.02, ay - 0.01, -R + 0.01], 0.03, 0.012, GALV, 0.5);
	lead(k, [[x + 0.02, ay + 0.30, az], [x + 0.03, ay + 0.42, az + 0.02], [x + 0.02, y + h + 0.36, az * 0.45], [x, y + h + 0.30, 0]], 0.005, COPPER, near);
	// The low side: three on the wall, and their wires in loose loops to those of the houses.
	for (const [i, z] of [-0.09, 0, 0.09].entries()) {
		const by = y + h - 0.17, bx = x + Math.sqrt(R * R - z * z);
		lathe(k, [bx - 0.01, by, z], [1, 0, 0], near ? [[0.034, 0], [0.034, 0.012], [0.024, 0.018], [0.030, 0.034], [0.022, 0.05], [0.027, 0.066], [0.016, 0.08], [0.012, 0.115], [0, 0.116]] : [[0.030, 0], [0.018, 0.10], [0, 0.10]], L.bushing, 0.3, near ? 12 : 4);
		lead(k, [[bx + 0.09, by, z], [bx + 0.15, by - 0.10, z * 1.2 - 0.01 * i], [bx + 0.08, y + h * 0.42, z * 1.5 - 0.05], [x + r * 0.72, y - 0.05 - 0.05 * i, z - 0.18], [0.26, 8.70 - 0.05 * i, -0.21], [0.12, 8.74, -0.19]], 0.009, CABLE, near);
	}
	lead(k, [[x - r * 0.5, y + 0.06, r * 0.86], [x - r * 0.9, y - 0.10, 0.17], [0.12, y - 0.24, 0.10]], 0.005, COPPER, near);
	if (near) {
		for (let i = 0; i < 3; i++) { const a = i * 2.094 + 0.5; box(k, x + Math.cos(a) * r - 0.012, y + h - 0.06, Math.sin(a) * r - 0.012, x + Math.cos(a) * r + 0.012, y + h + 0.012, Math.sin(a) * r + 0.012, paint, 0.5); }
		if (L.bands) beam(k, [x - 0.06, y + 0.10, -R - 0.004], [x - 0.06, y + 0.17, -R - 0.004], 0.07, 0.004, YELLOW, 0.5);
		// The plate that says what it is, under where the size is stencilled.
		beam(k, [x + 0.05, y + 0.12, -R - 0.004], [x + 0.05, y + 0.19, -R - 0.004], 0.075, 0.004, ALU, 0.4);
		lathe(k, [x - 0.10, y + h - 0.13, -Math.sqrt(R * R - 0.01) + 0.004], [0, 0, -1], [[0.013, 0], [0.013, 0.03], [0.006, 0.034], [0.006, 0.05], [0, 0.05]], GALV, 0.5, 8);
	}
}
/** A cutout, shut: a post on a bracket, and before it the tube with the fuse, hinged below, latched on top. */
function cutout(k, L, x, y, z, near) {
	const up = unit([0, 0.34, -0.08]), foot = [x, y - 0.17, z + 0.05];
	beam(k, [x, y, z + 0.02], [x, y, z + 0.24], 0.034, 0.030, GALV, 0.5);
	sheds(k, foot, up, 0.35, 0.052, 5, L.cut, near);
	beam(k, [x, y + 0.175, z - 0.02], [x, y + 0.185, z - 0.165], 0.036, 0.016, GALV, 0.4); beam(k, [x, y - 0.185, z + 0.05], [x, y - 0.20, z - 0.07], 0.036, 0.016, GALV, 0.4);
	lathe(k, [x, y - 0.205, z - 0.06], unit([0, 0.375, -0.085]), [[0, 0], [0.020, 0], [0.020, 0.03], [0.0135, 0.035], [0.0135, 0.345], [0.020, 0.35], [0.020, 0.385], [0, 0.386]], TUBE, 0.45, near ? 12 : 5);
	// Where birds sit down on it, a white cover keeps them off what is live.
	if (L.bands) lathe(k, [x, y + 0.10, z - 0.03], [0, 1, 0], [[0.085, 0], [0.080, 0.10], [0.05, 0.16], [0, 0.17]], [0.70, 0.71, 0.70], 0.55, near ? 14 : 5);
	if (near) { k.tube([[x - 0.012, y + 0.13, z - 0.165], [x - 0.022, y + 0.155, z - 0.20], [x, y + 0.175, z - 0.21], [x + 0.022, y + 0.155, z - 0.20], [x + 0.012, y + 0.13, z - 0.165]], 0.0045, COPPER, 0.4, 5); for (const s of [-1, 1]) beam(k, [x + s * 0.024, y + 0.13, z - 0.10], [x + s * 0.024, y + 0.20, z - 0.17], 0.004, 0.03, GALV, 0.4); }
}
const CUT = [-0.34, 10.5, -0.12];
function transformer(k, L, big, near, old) {
	const r = big ? 0.29 : 0.225, h = big ? 1.1 : 0.9, x = 0.16 + r + 0.06, y = big ? 8.95 : 9.1;
	stand(k, -0.40, near);
	can(k, L, x, y, r, h, near, old);
	cutout(k, L, ...CUT, near);
	beam(k, [CUT[0] - 0.03, CUT[1], CUT[2] + 0.255], [-0.06, CUT[1], CUT[2] + 0.255], 0.05, 0.05, GALV, 0.5); beam(k, [-0.08, CUT[1], CUT[2] + 0.255], [-0.02, CUT[1], 0], 0.04, 0.05, GALV, 0.5);
	lead(k, [[CUT[0], CUT[1] - 0.20, CUT[2] - 0.01], [CUT[0] + 0.03, CUT[1] - 0.36, CUT[2] - 0.13], [-0.06, 10.22, -0.27], [x * 0.55, 10.24, -0.20], [x, y + h + 0.30, 0]], 0.005, COPPER, near);
}
/** Three in a row under an arm of their own, where a street of works or shops takes more than one can give. */
function bank(k, L, near) {
	const r = 0.225, h = 0.95, x = 0.46;
	stand(k, -0.40, near);
	arm(k, L, 10.28, -1.12, 1.12, near, { s: 1, brace: false });
	for (const z of [-0.80, 0, 0.80]) {
		const one = Object.assign(new Kit(), { plain: k.plain }); can(one, L, x, 9.1, r, h, near, false);
		const S = k.get('flat'), f = one.s.flat, n = S.count;
		for (let i = 0; i < f.v.length; i += 10) {
			// Only the wires to the houses reach for the pole, whichever can they come from.
			const low = f.v[i + 1] < 9.05 ? Math.max(0, (f.v[i + 1] - 8.72) / 0.33) : 1;
			S.v.push(...f.v.slice(i, i + 2), f.v[i + 2] + z * low, ...f.v.slice(i + 3, i + 10));
		}
		for (const i of f.i) S.i.push(i + n);
		beam(k, [0.17, 9.9, z], [0.17, 10.28, z], 0.05, 0.03, GALV, 0.5);
		if (z) beam(k, [0.17, 9.28, 0], [0.17, 9.28, z], 0.05, 0.05, GALV, 0.5);
		cutout(k, L, -0.34, 10.5, z - 0.12, near); beam(k, [-0.36, 10.5, z + 0.135], [-0.16, 10.76, z + 0.135], 0.04, 0.03, GALV, 0.5);
		lead(k, [[-0.34, 10.3, z - 0.13], [-0.30, 10.12, z - 0.24], [-0.02, 10.13, z - 0.22], [0.25, 10.42, z - 0.12], [x, 10.36, z]], 0.005, COPPER, near);
	}
}

// ---------------------------------------------------------------- the rest

const REST = {
	// The fuse where a side street leaves the main line.
	line_fuse: (k, L, near) => { beam(k, [0.02, 10.29, 0.135], [0.62, 10.29, 0.135], 0.07, 0.08, GALV, 0.5); cutout(k, L, 0.55, 10.3, -0.12, near); },
	line_recloser: (k, L, near) => {
		stand(k, 0.25, near);
		box(k, -0.42, 9.15, -0.72, 0.42, 10.0, -0.16, PALE, 0.45); box(k, -0.46, 10.0, -0.76, 0.46, 10.06, -0.12, PALE, 0.45);
		for (const y of [9.35, 9.85]) beam(k, [0, y, -0.18], [0, y, -0.09], 0.12, 0.06, GALV, 0.5);
		for (const x of [-0.28, 0, 0.28]) for (const z of [-0.58, -0.3]) { sheds(k, [x, 10.06, z], [0, 1, 0], 0.30, 0.055, 4, L.bushing, near); lathe(k, [x, 10.36, z], [0, 1, 0], [[0.014, 0], [0.014, 0.05], [0, 0.05]], COPPER, 0.4, near ? 8 : 3); }
		box(k, -0.09, 9.05, -0.62, 0.09, 9.16, -0.52, YELLOW, 0.5);
		if (near) { for (const x of [-0.38, 0.38]) for (const y of [9.2, 9.94]) bolt(k, [x, y, -0.72], [0, 0, -1], 0.010); for (let i = 0; i < 9; i++) for (const s of [-1, 1]) box(k, s * 0.42 - 0.012, 9.3, -0.68 + i * 0.06, s * 0.42 + 0.012, 9.85, -0.67 + i * 0.06, PALE, 0.5); }
		box(k, -0.24, 2.7, -0.42, 0.24, 3.5, -0.15, PALE, 0.45); k.tube([[0.12, 3.5, -0.28], [0.12, 9.2, -0.28]], 0.025, GALV, 0.45, near ? 10 : 5);
		if (near) { beam(k, [0.21, 2.95, -0.425], [0.21, 3.2, -0.425], 0.02, 0.02, GALV, 0.4); for (const y of [2.8, 3.4]) beam(k, [-0.245, y, -0.40], [-0.245, y + 0.06, -0.40], 0.012, 0.03, GALV, 0.4); }
	},
	line_tie: (k, L, near) => {
		beam(k, [-1.25, 10.25, -0.45], [1.25, 10.25, -0.45], 0.10, 0.10, GALV, 0.5); beam(k, [0, 10.25, -0.45], [0, 10.25, -0.05], 0.10, 0.12, GALV, 0.5);
		for (const x of [-1.05, 0.38, 1.05]) { for (const z of [-0.75, -0.2]) sheds(k, [x, 10.3, z], [0, 1, 0], 0.26, 0.050, 3, L.bushing, near); lathe(k, [x, 10.6, -0.75], unit([0, 0.4, 0.35]), [[0.016, 0], [0.012, 0.53], [0, 0.53]], COPPER, 0.35, near ? 8 : 4); if (near) beam(k, [x, 10.3, -0.78], [x, 10.3, -0.17], 0.05, 0.012, GALV); }
		// The pipe down to its handle goes outside all the wires.
		k.tube([[0.2, 10.2, -0.45], [0.2, 9.8, -0.36], [0.2, 1.25, -0.36]], 0.02, GALV, 0.45, near ? 10 : 5); for (const y of [8.1, 5, 2.4]) beam(k, [0.2, y, -0.36], [0.03, y, -0.12], 0.03, 0.012, GALV);
		box(k, 0.06, 1.1, -0.40, 0.34, 1.3, -0.14, GALV); k.tube([[0.2, 1.2, -0.40], [0.62, 1.2, -0.40]], 0.018, RED, 0.5, near ? 10 : 5); box(k, 0.1, 1.02, -0.42, 0.16, 1.1, -0.38, YELLOW, 0.4);
		box(k, -0.13, 2.05, -0.172, 0.13, 2.3, -0.16, YELLOW, 0.5);
	},
	// The cable from under the ground: a pipe up the pole, and a head for each wire.
	line_riser: (k, L, near) => {
		stand(k, 0.25, near);
		k.tube([[-0.225, -0.2, 0], [-0.205, 8.9, 0]], 0.055, CONDUIT, 0.6, near ? 16 : 7);
		for (const y of near ? [0.4, 1.9, 3.4, 4.9, 6.2, 7.7, 8.7] : [3.4]) beam(k, [-0.29, y, 0], [-0.06, y, 0], 0.14, 0.025, GALV, 0.5);
		for (const [i, x] of [-0.42, -0.2, 0.02].entries()) { lead(k, [[-0.20 + (i - 1) * 0.02, 8.86, 0], [-0.21 + (i - 1) * 0.07, 9.12, -0.03], [x, 9.32, -0.14], [x, 9.5, -0.16]], 0.018, CABLE, near); sheds(k, [x, 9.5, -0.16], [0, 1, 0], 0.45, 0.055, 6, [0.32, 0.12, 0.085], near, 0.5); }
		beam(k, [-0.48, 9.50, -0.13], [0.08, 9.50, -0.13], 0.04, 0.04, GALV, 0.5);
	},
	// A small weather station of the power company: it knows when the wind is too strong for the lines.
	line_weather: (k, L, near) => {
		const W = [0.74, 0.75, 0.74], r = wide(5.6);
		beam(k, [0, 5.6, r - 0.01], [0, 5.6, 1.25], 0.05, 0.05, GALV, 0.5); k.tube([[0, 5.55, 1.2], [0, 6.35, 1.2]], 0.022, GALV, 0.5, near ? 8 : 4);
		beam(k, [-0.32, 6.32, 1.2], [0.32, 6.32, 1.2], 0.03, 0.03, GALV, 0.5);
		for (let i = 0; i < 3; i++) { const a = i * 2.094; k.tube([[-0.3, 6.45, 1.2], [-0.3 + Math.cos(a) * 0.11, 6.45, 1.2 + Math.sin(a) * 0.11]], 0.006, BLACK, 0.5, 4, false); lathe(k, [-0.3 + Math.cos(a) * 0.12, 6.45, 1.2 + Math.sin(a) * 0.12], [-Math.sin(a), 0, Math.cos(a)], [[0, 0], [0.035, 0.02], [0.04, 0.05]], BLACK, 0.5, near ? 8 : 4); }
		k.tube([[0.3, 6.32, 1.2], [0.3, 6.46, 1.2]], 0.01, BLACK, 0.5, 4); beam(k, [0.12, 6.47, 1.2], [0.48, 6.47, 1.2], 0.012, 0.05, W, 0.5);
		for (let i = 0; i < 4; i++) lathe(k, [0, 5.80 + i * 0.05, 0.75], [0, 1, 0], [[0.05, 0], [0.09, 0.005], [0.09, 0.02], [0.05, 0.035]], W, 0.5, near ? 14 : 6);
		box(k, -0.2, 4.65, r - 0.01, 0.2, 5.2, r + 0.2, W, 0.5); beam(k, [-0.28, 5.30, r + 0.42], [0.28, 5.30, r + 0.42], 0.42, 0.03, [0.02, 0.03, 0.07], 0.25); beam(k, [0, 5.25, r], [0, 5.29, r + 0.4], 0.03, 0.03, GALV, 0.5);
	},
	// A radio that reads the meters round about: a box and a white whip.
	line_radio: (k, L, near) => { const r = wide(5.9); box(k, -0.13, 5.7, r - 0.01, 0.13, 6.05, r + 0.14, [0.60, 0.61, 0.60], 0.5); beam(k, [0, 5.95, r + 0.1], [0, 5.95, r + 0.34], 0.03, 0.03, GALV); k.tube([[0, 5.9, r + 0.32], [0, 6.55, r + 0.32]], 0.014, [0.8, 0.8, 0.78], 0.5, near ? 8 : 4); if (near) lead(k, [[0, 5.9, r + 0.32], [0.05, 5.6, r + 0.25], [0.04, 5.69, r + 0.07]], 0.006, BLACK, near); },
	line_cap: (k, L, near) => {
		stand(k, 0.25, near);
		beam(k, [-0.8, 9.03, -0.32], [0.8, 9.03, -0.32], 0.34, 0.06, GALV, 0.5); for (const s of [-1, 1]) beam(k, [s * 0.5, 9.0, -0.3], [s * 0.05, 8.86, -0.12], 0.03, 0.02, GALV, 0.5);
		for (const x of [-0.55, -0.05, 0.45]) { box(k, x - 0.08, 9.06, -0.46, x + 0.18, 9.7, -0.2, PALE, 0.45); for (const d of [0, 0.11]) sheds(k, [x + d, 9.7, -0.33], [0, 1, 0], 0.20, 0.040, 3, L.bushing, near); if (near) lead(k, [[x, 9.9, -0.33], [x - 0.02, 10.1, -0.30], [x * 0.6, 10.35, -0.24]], 0.005, COPPER, near); }
	},
	// A telephone cable that goes under the ground: a gray pipe on the back of the pole.
	// A steel wire that holds the end of a line back, from its anchor in the ground, with a yellow guard for whoever walks there.
	line_guy: (k, L, near) => {
		const top = [0, 10.4, 4.1], at = (t) => top.map((v) => v * t);
		k.tube([at(-0.02), at(0.07)], 0.013, GALV, 0.5, near ? 6 : 3); k.tube([at(0.06), at(0.62)], 0.006, GALV, 0.5, near ? 5 : 3, false); k.tube([at(0.66), at(1)], 0.006, GALV, 0.5, near ? 5 : 3, false);
		lathe(k, at(0.62), top, near ? [[0, 0], [0.03, 0.01], [0.042, 0.05], [0.030, 0.10], [0.030, 0.30], [0.042, 0.35], [0.03, 0.40], [0, 0.46]] : [[0.03, 0], [0.03, 0.46]], [0.36, 0.17, 0.09], 0.25, near ? 10 : 4);
		k.tube([at(0.03), at(0.25)], 0.026, YELLOW, 0.5, near ? 10 : 5);
	},
	line_conduit: (k, L, near) => { k.tube([[0.05, -0.2, 0.185], [0.05, 6.55, 0.165]], 0.038, CONDUIT, 0.6, near ? 14 : 6); for (const y of near ? [0.5, 2, 3.5, 5, 6.4] : []) beam(k, [-0.02, y, 0.18], [0.12, y, 0.18], 0.09, 0.022, GALV, 0.5); for (const s of [0, 1]) lead(k, [[0.05, 6.5, 0.17], [0.09, 6.75, 0.19], [0.20 + s * 0.07, 6.82 + s * 0.38, 0.02], [0.32 + s * 0.1, 6.80 + s * 0.4, -0.20]], 0.016, CABLE, near); },
	// The old pole beside the new one, sawn off over the telephone and strapped to it.
	pole_stub: (k, L, near) => {
		const at = 0.62, r = (y) => wide(y) * 1.02, t = Object.assign(new Kit(), { plain: k.plain }); trunk(t, { ...L, wood: L.wood.map((v) => v * 0.88), steps: false }, near, { top: 8.05, reach: (y) => r(y) });
		const S = k.get('flat'), n = S.count; for (let i = 0; i < t.s.flat.v.length; i += 10) S.v.push(t.s.flat.v[i] + at, ...t.s.flat.v.slice(i + 1, i + 10)); for (const i of t.s.flat.i) S.i.push(i + n);
		for (const y of [7.62, 3.1]) for (const s of [-1, 1]) { beam(k, [-0.10, y, s * (wide(y) + 0.008)], [at + 0.10, y - 0.05, s * (r(y) + 0.008)], 0.010, 0.075, made([0.33, 0.25, 0.20], STEEL), 0.7); if (near) for (let i = 0; i < 6; i++) lathe(k, [0.02 + i * 0.115, y - 0.008 * i, s * (wide(y) + 0.013)], [0, 0, s], [[0.012, 0], [0.012, 0.002], [0, 0.002]], BLACK, 0.8, 6); }
	},
};
/** Only for maps with a high line, over what line_prefabs.mjs has: its three wires each at the end of a long string of insulators. */
const string = (k, x, y, z, near) => { sheds(k, [x, y + 0.1, z], [0, 1, 0], 1.06, 0.145, 7, [0.085, 0.03, 0.018], near); k.tube([[x - 0.16, y, z], [x, y + 0.05, z], [x + 0.16, y, z]], [0.03, 0.055, 0.03], GALV, 0.4, near ? 8 : 4); };
export const angle = (k, a, b, w = 0.075, c = GALV) => beam(k, a, b, w, w * 0.55, c, 0.5);
/** Zinc that has stood in the weather for decades is a dull dark gray. */
export const ZINC = made([0.215, 0.225, 0.235], STEEL);
const HIGH = {
	// Two poles of wood with a timber across them, and a cross between to keep the wind from folding it.
	pole_frame: (k, L, near, cross_ = true) => {
		const r = (y) => 0.21 - 0.095 * y / 19;
		for (const z of [-1.9, 1.9]) {
			const t = Object.assign(new Kit(), { plain: k.plain }); trunk(t, { ...L, steps: false }, near, { top: 19, reach: r });
			const S = k.get('flat'), n = S.count; for (let i = 0; i < t.s.flat.v.length; i += 10) S.v.push(t.s.flat.v[i], t.s.flat.v[i + 1], t.s.flat.v[i + 2] + z, ...t.s.flat.v.slice(i + 3, i + 10)); for (const i of t.s.flat.i) S.i.push(i + n);
			lathe(k, [0, 18.9, z], [0, 1, 0], [[0.02, 0], [0.02, 0.5]], GALV, 0.5, 4);
		}
		for (const x of [-0.19, 0.19]) beam(k, [x, 17.5, -3.9], [x, 17.5, 3.9], 0.10, 0.24, made(L.arm, WOOD_ACROSS), 0.95);
		for (const s of [-1, 1]) { if (cross_) beam(k, [s * 0.17, 9.2, -1.9 * s], [s * 0.17, 15.9, 1.9 * s], 0.09, 0.14, made(L.arm, WOOD_ACROSS), 0.95); beam(k, [0, 17.4, s * 3.3], [0, 16.4, s * 2.0], 0.06, 0.06, GALV, 0.5); }
		for (const z of [-3.4, 0, 3.4]) { beam(k, [-0.24, 17.5, z], [0.24, 17.5, z], 0.05, 0.05, GALV, 0.5); lathe(k, [0, 17.26, z], [0, 1, 0], [[0.016, 0], [0.016, 0.24]], GALV, 0.5, 4); string(k, 0, 16.1, z, near); }
	},
	// Angle iron on four legs, for where the line turns or stops.
	pole_tower: (k, L, near) => {
		const w = (y) => (y < 13 ? 0.95 - 0.60 * y / 13 : 0.35), ys = [0.25, 2.6, 4.8, 6.8, 8.6, 10.2, 11.7, 13.0, 14.2, 15.4, 16.6, 17.8, 19.0, 20.0], c = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
		const p = (y, i) => [c[i % 4][0] * w(y), y, c[i % 4][1] * w(y)];
		for (let i = 0; i < 4; i++) {
			lathe(k, [c[i][0] * 0.96, -0.4, c[i][1] * 0.96], [0, 1, 0], [[0.24, 0], [0.24, 0.62], [0.20, 0.66], [0, 0.66]], [0.5, 0.49, 0.47], 0.9, near ? 12 : 5);
			angle(k, p(0, i), p(13, i), 0.10); angle(k, p(13, i), p(20, i), 0.08); angle(k, p(20, i), [0, 21.2, 0], 0.06);
			for (let q = 0; q + 1 < ys.length; q++) { if (near || q % 2 === 0) angle(k, p(ys[q + 1], i), p(ys[q + 1], i + 1), 0.05); angle(k, p(ys[q], i), p(ys[q + 1], i + 1), 0.05); if (near) angle(k, p(ys[q], i + 1), p(ys[q + 1], i), 0.05); }
		}
		for (const [y, s] of [[14.3, -1], [16.1, 1], [17.9, -1]]) {
			for (const x of [-0.35, 0.35]) { angle(k, [x, y + 1.3, s * 0.35], [0, y + 1.3, s * 1.62], 0.06); angle(k, [x, y + 2.0 - (y > 17 ? 0.1 : 0), s * 0.35], [0, y + 1.3, s * 1.62], 0.05); }
			string(k, 0, y, s * 1.5, near); beam(k, [0, y + 1.14, s * 1.5], [0, y + 1.32, s * 1.5], 0.05, 0.05, GALV, 0.5);
		}
		for (const s of [-1, 1]) box(k, -0.17, 2.62, s * 0.86 - 0.012, 0.17, 3.05, s * 0.86 + 0.012, YELLOW, 0.5);
	},
	// The same without the cross.
	pole_frame_plain: (k, L, near) => HIGH.pole_frame(k, L, near, false),
	pole_high_bent: (k, L, near) => HIGH_KIND.bent(k, L, near), pole_high_swept: (k, L, near) => HIGH_KIND.swept(k, L, near),
	// It stands round the pole that is there already, so that one looks as if it had always been taller.
	pole_high: (k, L, near) => {
		const r = (y) => 0.235 - 0.12 * (y + 1) / 20.6; trunk(k, { ...L, steps: false }, near, { top: 19.6, reach: r });
		for (const [i, y] of [14.3, 16.1, 17.9].entries()) {
			const s = i % 2 ? 1 : -1; k.tube([[0, y + 0.95, s * r(y) * 0.8], [0, y + 1.22, s * 0.55], [0, y + 1.3, s * 1.5]], [0.1, 0.075, 0.05], GALV, 0.6, near ? 10 : 5);
			beam(k, [0, y + 1.14, s * 1.5], [0, y + 1.3, s * 1.5], 0.06, 0.06, GALV, 0.5); string(k, 0, y, s * 1.5, near);
		}
		lathe(k, [0, 19.4, 0], [0, 1, 0], [[0.03, 0], [0.03, 0.32]], GALV, 0.5, 5);
		for (const s of [-1, 1]) { box(k, -0.17, 2.15, s * 0.225 - 0.012, 0.17, 2.6, s * 0.225 + 0.012, YELLOW, 0.5); box(k, -0.13, 2.47, s * 0.228 - 0.012, 0.13, 2.56, s * 0.228 + 0.012, RED, 0.5); }
	},
};
/** Every pole and piece of a region, plain and near. */
export function poles(region, high, towers) {
	const L = LOOKS[region] || LOOKS.newengland, all = {
		...arms, ...REST,
		line_tx: (k, l, near) => transformer(k, l, false, near, false), line_tx_big: (k, l, near) => transformer(k, l, true, near, false),
		line_tx_old: (k, l, near) => transformer(k, l, false, near, true), line_tx_big_old: (k, l, near) => transformer(k, l, true, near, true),
		line_bank: bank, ...(high ? HIGH : {}), ...(towers ? MODELS : {}),
	};
	// The same with an arm of today, on a pole that is still red-brown.
	if (L.bands) for (const n of PALE_ARMS) all[`${n}_pale`] = (k, l, near) => arms[n](k, { ...l, pale: true, wood: [0.215, 0.118, 0.070] }, near); else for (const n of ['line_weather', 'line_radio']) delete all[n];
	return Object.fromEntries(Object.entries(all).flatMap(([name, f]) => [[name, (k) => f(k, L, false)], [`${name}~near`, (k) => f(k, L, true)]]));
}
/** Those that are seen by the hundred, and have a still plainer one for far off. */
export const PALE_ARMS = ['pole_utility', 'pole_double', 'pole_side', 'pole_dense', 'pole_end_a', 'pole_end_b'];
export const FAR = [...Object.keys(arms), 'pole_high', 'pole_high_bent', 'pole_high_swept', 'pole_frame_plain', 'pole_frame', 'pole_tower', 'line_tx', 'line_tx_big', 'line_tx_old', 'line_tx_big_old', 'line_bank'];

/** What stands away from its own middle, for whoever asks what a sign can be hidden by: [x, z, half its width, from, up to] each, up to 5 m. */
export const COLUMNS = {
	pole_stub: [[0.62, 0, 0.16, 0, 5]],
	line_guy: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map((q) => [0, (q + 0.5) * 0.5 * 4.1 / 10.4, q > 0 && q < 6 ? 0.04 : 0.014, q * 0.5, q * 0.5 + 0.5]),
	line_conduit: [[0.05, 0.18, 0.045, 0, 5]], line_riser: [[-0.22, 0, 0.07, 0, 5]],
	pole_frame: [-1.9, 1.9].map((z) => [0, z, 0.21, 0, 5]), pole_frame_plain: [-1.9, 1.9].map((z) => [0, z, 0.21, 0, 5]),
	pole_tower: [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, z]) => [x * 0.86, z * 0.86, 0.14, 0, 5]),
};
/** The same at a place, `x` and `z` the ways of its own two axes there, as sight.mjs takes them. */
export const columns = (name, p, y, x, z) => COLUMNS[name].map(([a, b, r, low, top]) => ({ what: name, p: [p[0] + x[0] * a + z[0] * b, p[1] + x[1] * a + z[1] * b], y, reach: r, wide: (h) => (h >= low && h < top ? r : 0) }));
