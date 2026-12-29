// The big lines out in the open: several of them side by side, each with its own kind of tower, and the small old ones that
// follow a road (`power.towers` in the settings of a map). They bring nobody's power in the game and nobody works on them, so
// they are apart from the high line of the streets (highline.mjs). A map that does not ask for them has none.
// Each kind stands about the middle of its foot with the wires along X and its arms along Z, as the poles of the streets do.
//
// What the game gets is `towers` in grid.json (game/scripts/power/towers.gd):
//   kinds   {name: its model, web: every bar of it, [x y z  x y z  half as thick] each, that is drawn from far off instead,
//            trim: thin things that are always drawn as wires, hooks: where its wires go on, back: where they come in if that
//            is somewhere else, peaks: the same of the wires over all, tone: 6 light steel, 7 dark}
//   lines   {at: [x y z  its front x z  kind] each, w: half a wire, twin: how far two are apart where they go in pairs}
import { add, mul, sub, dist, right, norm, hash2 } from './util.mjs';
import { angle, ZINC, lathe, beam, box, sheds, lead, unit, trunk, crossarm, pin, GALV, YELLOW, RED, CONC, BLACK, PALE, PAINT, CABLE, WOOD } from './pole_prefabs.mjs';

const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
const C4 = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
const mid = (a, b, t = 0.5) => a.map((v, i) => v + (b[i] - v) * t);

// ---------------------------------------------------------------- bars

/** Four legs through `levels`, [height, half along the wires, half across] each, with a cross on every side between two. */
function body(m, levels, w) {
	const p = ([y, x, z], c) => [C4[c % 4][0] * x, y, C4[c % 4][1] * z];
	for (let i = 0; i + 1 < levels.length; i++) for (let c = 0; c < 4; c++) {
		const a = levels[i], b = levels[i + 1];
		m(p(a, c), p(b, c), w);
		m(p(a, c), p(b, c + 1), w * 0.55); m(p(a, c + 1), p(b, c), w * 0.55);
		if (i % 2 || i + 2 === levels.length) m(p(b, c), p(b, c + 1), w * 0.6);
	}
}
/** Arms to both sides at a height, out to `reach`, as deep at the body as `deep`. */
function arms(m, y, half, reach, deep, w) {
	for (const s of [-1, 1]) {
		const tip = [0, y, s * reach];
		for (const x of [-half, half]) {
			const a = [x, y, s * half], b = [x, y + deep, s * half];
			m(a, tip, w); m(b, tip, w * 0.8);
			for (const t of [0.33, 0.66]) m(mid(a, tip, t), mid(b, tip, t - 0.2), w * 0.5);
		}
		m([-half * 0.6, y, s * (half + (reach - half) * 0.4)], [half * 0.6, y, s * (half + (reach - half) * 0.4)], w * 0.5);
	}
}
const LOW = [[0, 3.7, 3.7], [7, 3.1, 3.1], [13, 2.6, 2.6], [18.5, 2.1, 2.1], [23.5, 1.7, 1.7], [28, 1.25, 1.25]];
/** Two circuits, three wires to a side. `top`: a peak, or a flat frame that carries two wires. */
function double(top, w = 0.15) {
	const M = [], m = (a, b, q) => M.push([a, b, q]), flat = top !== 'peak';
	const at = flat ? [[31, 4.8], [36, 6.0], [41, 4.8]] : [[31, 4.6], [36.5, 7.2], [42, 4.6]], last = at[2][0], h = 1.25;
	body(m, [...LOW, [31, h, h], [(31 + at[1][0]) / 2, h, h], [at[1][0], h, h], [(at[1][0] + last) / 2, h, h], [last, h, h]], w);
	for (const [y, r] of at) arms(m, y, h, r, flat ? 1.1 : 0.55, w * 0.75);
	if (!flat) for (const c of C4) m([c[0] * h, last, c[1] * h], [0, 46.5, 0], w * 0.7);
	else {
		for (const x of [-0.5, 0.5]) { m([x, 44, -3.7], [x, 44, 3.7], w * 0.6); for (const s of [-1, 1]) { m([x * 2.5, last, s * h], [x, 44, s * 3.7], w * 0.6); m([x * 2.5, last, s * h], [x, 44, s * 0.9], w * 0.5); m([x, 44, s * 0.9], [x * 2.5, last, -s * h], w * 0.45); m([0, last, s * at[2][1]], [x, 44, s * 3.7], w * 0.4); } }
		for (const s of [-1, 1]) m([-0.5, 44, s * 3.7], [0.5, 44, s * 3.7], w * 0.5);
	}
	return { bars: M, tips: at.flatMap(([y, r]) => [[0, y, -r], [0, y, r]]), peaks: flat ? [[0, 44, -3.7], [0, 44, 3.7]] : [[0, 46.5, 0], [0, 46.5, 0]] };
}
/** One circuit: a body that narrows to a waist, and two horns that carry a long level bridge with all three wires. */
function waist(w = 0.15) {
	const M = [], m = (a, b, q) => M.push([a, b, q]);
	body(m, [[0, 4.4, 4.4], [6, 3.7, 3.7], [11.5, 3.1, 3.1], [16.5, 2.5, 2.5], [20.5, 2.0, 2.0]], w);
	const H = [[20.5, 0.15, 2.0, 2.0], [24, 2.3, 4.2, 1.6], [27.5, 4.5, 6.3, 1.25], [30.4, 5.0, 6.55, 1.1], [33, 5.4, 6.8, 0.95]];
	for (const s of [-1, 1]) {
		const p = ([y, a, b, x], c) => [[-x, x, x, -x][c % 4], y, s * [a, a, b, b][c % 4]];
		for (let i = 0; i + 1 < H.length; i++) for (let c = 0; c < 4; c++) { m(p(H[i], c), p(H[i + 1], c), w * 0.85); m(p(H[i], i % 2 ? c : c + 1), p(H[i + 1], i % 2 ? c + 1 : c), w * 0.5); m(p(H[i + 1], c), p(H[i + 1], c + 1), w * 0.5); }
		for (let c = 0; c < 4; c++) m(p([34.3, 5.6, 7.0, 0.9], c), [0, 39.2, s * 7.8], w * 0.6);
	}
	// The bridge: level below, and its ends run to a point.
	const Z = [-12.2, -9.5, -6.9, -4.6, -2.3, 0, 2.3, 4.6, 6.9, 9.5, 12.2], top = (z) => (Math.abs(z) > 12 ? 33.15 : Math.abs(z) > 9 ? 33.9 : 34.3);
	for (const x of [-0.9, 0.9]) for (let i = 0; i + 1 < Z.length; i++) {
		const a = Z[i], b = Z[i + 1], fa = Math.abs(a) > 12 ? 0.1 : 1, fb = Math.abs(b) > 12 ? 0.1 : 1;
		m([x * fa, 33, a], [x * fb, 33, b], w * 0.7); m([x * fa, top(a), a], [x * fb, top(b), b], w * 0.6);
		if (i % 2) m([x * fa, 33, a], [x * fb, top(b), b], w * 0.45); else m([x * fa, top(a), a], [x * fb, 33, b], w * 0.45);
		if (x > 0 && i) { m([-0.9, 33, a], [0.9, 33, b * 0.5 + a * 0.5], w * 0.4); m([-0.9, 34.3 - (Math.abs(a) > 9 ? 0.4 : 0), a], [0.9, top(a), a], w * 0.4); }
	}
	return { bars: M, tips: [-9.4, 0, 9.4].map((z) => [0, 33, z]), peaks: [-1, 1].map((s) => [0, 39.2, s * 7.8]) };
}
const STEEL = [[30, 2.8], [34, 3.8], [38, 2.8]];
const poleBars = () => {
	const M = [], r = (y) => 0.68 - 0.42 * y / 40.4;
	for (let i = 0; i < 5; i++) M.push([[0, i * 8.08, 0], [0, (i + 1) * 8.08, 0], r(i * 8.08 + 4) * 2]);
	for (const [y, z] of STEEL) for (const s of [-1, 1]) M.push([[0, y, 0], [0, y + 0.65, s * z], 0.2]);
	return M;
};

// ---------------------------------------------------------------- models

const iron = (k, bars) => { for (const [a, b, w] of bars) angle(k, a, b, w * 1.25, ZINC); };
/** Feet, and the plates low down that say what it is and to keep off. */
function feet(k, r, near) {
	for (const [x, z] of C4) lathe(k, [x * r, -0.7, z * r], [0, 1, 0], [[0.42, 0], [0.42, 1.0], [0.36, 1.06], [0, 1.06]], CONC, 0.9, near ? 14 : 6);
	for (const s of [-1, 1]) { const z = s * (r * 0.92); box(k, -0.35, 3.1, z - 0.012, 0.35, 3.55, z + 0.012, YELLOW, 0.5); box(k, -0.29, 3.4, z - 0.016, 0.29, 3.5, z + 0.016, RED, 0.5); box(k, -0.2, 3.7, z - 0.012, 0.2, 3.95, z + 0.012, [0.75, 0.75, 0.72], 0.5); }
	beam(k, [-r * 0.94, 3.05, r * 0.91], [r * 0.94, 3.05, r * 0.91], 0.08, 0.05, GALV, 0.5); beam(k, [-r * 0.94, 3.05, -r * 0.91], [r * 0.94, 3.05, -r * 0.91], 0.08, 0.05, GALV, 0.5);
}
const BROWN = [0.105, 0.040, 0.024], GLASS = [0.030, 0.17, 0.14], GRAY = [0.40, 0.42, 0.44];
/** A string from a to b, with what holds the wire at its end. */
function string(k, a, b, c, near, r = 0.15) { const d = unit(sub3(b, a)), l = len3(sub3(b, a)); sheds(k, a.map((v, i) => v + d[i] * 0.2), d, l - 0.4, r, near ? 12 : 7, c, near); k.tube([a, a.map((v, i) => v + d[i] * 0.25)], 0.03, GALV, 0.5, 4); k.tube([b.map((v, i) => v - d[i] * 0.25), b], 0.035, GALV, 0.5, 4); }
const sub3 = (a, b) => a.map((v, i) => v - b[i]), len3 = (a) => Math.hypot(...a);
const HANG = 2.4, PULL = 3.0;
const TWO = { peak: double('peak'), flat: double('flat'), stop: double('flat', 0.18) }, ONE = waist(), ONE_STOP = waist(0.18);
const hang = (tips, d) => tips.map(([x, y, z]) => [x, y - d, z]), pull = (tips, s) => tips.map(([x, y, z]) => [x + s * PULL, y - 0.35, z]);
/** The wire that goes on under an arm where the line is held on both sides. */
const loops = (tips, w) => tips.map(([, y, z]) => [w, 0, ...[[-PULL, -0.35], [-2.3, -1.9], [-0.9, -2.9], [0.9, -2.9], [2.3, -1.9], [PULL, -0.35]].flatMap(([x, d]) => [x, y + d, z])]);

const stand = (k, L, x, top, near) => { const t = Object.assign(new k.constructor(), { plain: k.plain }); trunk(t, { ...L, steps: false }, near, { top, reach: (y) => 0.19 - 0.07 * (y + 1) / (top + 1), bare: true }); const S = k.get('flat'), n = S.count, v = t.s.flat.v; for (let i = 0; i < v.length; i += 10) S.v.push(v[i] + x[0], v[i + 1], v[i + 2] + x[1], ...v.slice(i + 3, i + 10)); for (const i of t.s.flat.i) S.i.push(i + n); };
/** A big can with tubes that cool it, as those stand on a deck. `rust`: the paint is old. */
function tank(k, x, y, z, r, h, near, rust) {
	const c = rust ? PAINT([0.36, 0.34, 0.33]) : PALE;
	lathe(k, [x, y, z], [0, 1, 0], [[0, 0], [r, 0], [r, h], [r + 0.05, h], [r + 0.05, h + 0.07], [r * 0.7, h + 0.13], [0, h + 0.15]], c, 0.6, near ? 26 : 12);
	for (let i = 0, n = near ? 18 : 10; i < n; i++) { const a = i / n * Math.PI * 2, u = [Math.cos(a) * (r + 0.09), Math.sin(a) * (r + 0.09)]; k.tube([[x + u[0] * 0.86, y + h * 0.90, z + u[1] * 0.86], [x + u[0], y + h * 0.82, z + u[1]], [x + u[0], y + h * 0.16, z + u[1]], [x + u[0] * 0.86, y + h * 0.08, z + u[1] * 0.86]], 0.034, c, 0.65, near ? 8 : 4, false); }
	for (const q of [-0.5, 0.5]) sheds(k, [x + q * r, y + h + 0.1, z - 0.1], [0, 1, 0], 0.62, 0.085, 6, rust ? BROWN : GRAY, near);
	for (const q of [-0.55, 0, 0.55]) sheds(k, [x + q * r, y + h * 0.99, z + r * 0.62], [0, 1, 0], 0.3, 0.055, 3, rust ? BROWN : GRAY, near);
}
const deck = (k, x0, x1, y, near) => {
	const W = [0.50, 0.50, 0.47];
	for (const z of [-1.0, 1.0]) beam(k, [x0, y - 0.16, z], [x1, y - 0.16, z], 0.10, 0.30, W, 0.85);
	box(k, x0, y - 0.02, -1.25, x1, y + 0.05, 1.25, W, 0.9);
	if (near) for (let x = x0 + 0.3; x < x1; x += 0.3) box(k, x - 0.006, y + 0.048, -1.25, x + 0.006, y + 0.053, 1.25, [0.22, 0.21, 0.19], 0.9);
	for (const z of [-1.2, 1.2]) { for (const q of [0.55, 1.05]) k.tube([[x0, y + q, z], [x1, y + q, z]], 0.022, GALV, 0.5, 5); for (let x = x0; x <= x1 + 0.01; x += (x1 - x0) / Math.round((x1 - x0) / 1.6)) k.tube([[x, y, z], [x, y + 1.05, z]], 0.022, GALV, 0.5, 5); }
	for (const x of [x0, x1]) for (const q of [0.55, 1.05]) k.tube([[x, y + q, -1.2], [x, y + q, 1.2]], 0.022, GALV, 0.5, 5);
};
/** Yellow guards on the wires that hold it, at the ground. */
const guard = (k, a, b, near) => k.tube([mid(a, b, 0.02), mid(a, b, 0.22)], 0.032, YELLOW, 0.5, near ? 10 : 5);
/** An arm with three insulators on top, at a place along the deck. */
const switchArm = (k, L, x, y, near) => { beam(k, [x - 0.17, y, -1.25], [x - 0.17, y, 1.25], 0.10, 0.13, WOOD(L.arm), 0.95); for (const s of [-1, 1]) beam(k, [x - 0.18, y - 0.04, s * 0.8], [x - 0.15, y - 0.65, 0], 0.035, 0.012, GALV, 0.5); for (const z of [-1.1, 0.35, 1.1]) pin(k, L, x - 0.17, y + 0.06, z, near); };
const FENCE = (x, z) => { const out = [], n = [[-x, -z], [x, -z], [x, z], [-x, z], [-x, -z]]; for (const y of [0.45, 0.85, 1.25]) out.push([0.004, 1, ...n.flatMap(([a, b]) => [a, y, b])]); return out; };
const fencePosts = (k, x, z, near) => { for (let i = 0; i < 4; i++) { const [a, b] = [[-x, -z], [x, -z], [x, z], [-x, z], [-x, -z]].slice(i, i + 2), n = Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / 4); for (let j = 0; j < n; j++) { const p = [a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n]; k.tube([[p[0], -0.3, p[1]], [p[0], 1.35, p[1]]], j ? 0.028 : 0.06, [0.10, 0.065, 0.045], 0.8, near ? 6 : 4); } } };
const GUYS = { big: [[-5.2, 9.4, -9.6], [-5.2, 9.4, 9.6], [5.2, 9.4, -9.6], [5.2, 9.4, 9.6]].map(([x, y, z]) => [[x + Math.sign(x) * 0.6, 0, Math.sign(z) * 4.6], [x, y, 0]]), small: [[-2.4, 1], [2.4, -1]].map(([x, s]) => [[x + s * 0.4, 0, s * 4.4], [x, 8.6, 0]]) };

export const MODELS = {
	tower_peak: (k, L, near) => { iron(k, TWO.peak.bars); feet(k, 3.7, near); for (const t of TWO.peak.tips) string(k, t, [t[0], t[1] - HANG, t[2]], BROWN, near); },
	tower_flat: (k, L, near) => { iron(k, TWO.flat.bars); feet(k, 3.7, near); for (const t of TWO.flat.tips) string(k, t, [t[0], t[1] - HANG, t[2]], GRAY, near, 0.13); },
	tower_stop: (k, L, near) => { iron(k, TWO.stop.bars); feet(k, 3.7, near); for (const t of TWO.stop.tips) for (const s of [-1, 1]) for (const o of [-0.2, 0.2]) string(k, [t[0], t[1], t[2] + o], [s * PULL, t[1] - 0.35, t[2] + o * 0.4], GLASS, near, 0.17); },
	tower_waist: (k, L, near) => { iron(k, ONE.bars); feet(k, 4.4, near); for (const t of ONE.tips) for (const s of [-1, 1]) string(k, [0, 33, t[2] + s * 2.3], [0, 30.2, t[2] + s * 0.08], GRAY, near, 0.14); },
	tower_waist_stop: (k, L, near) => { iron(k, ONE_STOP.bars); feet(k, 4.4, near); for (const t of ONE_STOP.tips) for (const s of [-1, 1]) string(k, t, [s * PULL, t[1] - 0.35, t[2]], BROWN, near, 0.19); },
	tower_steel: (k, L, near) => steel(k, near, [0.26, 0.275, 0.285]), tower_steel_dark: (k, L, near) => steel(k, near, [0.070, 0.050, 0.040]),
	tower_steel_stop: (k, L, near) => steel(k, near, [0.26, 0.275, 0.285], true),
	// Where it goes under the ground: a slim pole for each wire, with a long insulator on top and a wide box at its foot.
	tower_cables: (k, L, near) => {
		const c = [0.085, 0.070, 0.060];
		for (const z of [-6, 0, 6]) {
			lathe(k, [0, -0.3, z], [0, 1, 0], [[0.6, 0], [0.6, 0.55], [0, 0.55]], CONC, 0.9, near ? 18 : 8); lathe(k, [0, 0.25, z], [0, 1, 0], [[0.32, 0], [0.15, 23.8], [0, 23.8]], c, 0.6, near ? 18 : 8);
			box(k, 0.35, 0.05, z - 1.1, 1.35, 1.5, z + 1.1, [0.44, 0.45, 0.44], 0.55); box(k, 0.30, 1.5, z - 1.16, 1.40, 1.58, z + 1.16, [0.44, 0.45, 0.44], 0.55); box(k, 1.35, 0.7, z - 0.25, 1.362, 1.05, z + 0.25, YELLOW, 0.5);
			k.tube([[0.75, 1.5, z], [0.42, 3.2, z], [0.30, 21, z]], 0.07, CABLE, 0.6, near ? 10 : 5);
			for (const s of [-1, 1]) { beam(k, [0, 21.6, z], [0, 21.6, z + s * 1.3], 0.16, 0.14, c, 0.6); sheds(k, [0, 21.7, z + s * 1.2], [0, 1, 0], 1.9, 0.16, 12, GRAY, near); k.tube([[0.3, 21, z], [0.25, 21.35, z + s * 0.6], [0, 21.7, z + s * 1.2]], 0.05, CABLE, 0.6, 5, false); }
		}
	},
	// The small old line beside a tall one.
	tower_old: (k, L, near) => { trunk(k, { ...L, wood: [0.165, 0.125, 0.098] }, near, { top: 9.5, reach: (y) => 0.135 - 0.045 * (y + 1) / 10.5, bare: true }); crossarm(k, L, 9.0, -1.15, 1.15, near); for (const z of [-1.05, 0.4, 1.05]) pin(k, L, -0.15, 9.06, z, near); },
	tower_bent: (k, L, near) => { HIGH_KIND.bent(k, L, near); lowArm(k, L, near); }, tower_swept: (k, L, near) => { HIGH_KIND.swept(k, L, near); lowArm(k, L, near); },
	// Transformers on a deck over the brush: two finned ones and a regulator, with the switches over them.
	platform_big: (k, L, near) => {
		stand(k, L, [-5.2, 0], 13.2, near); stand(k, L, [5.2, 0], 12.4, near); stand(k, L, [-1.4, 0], 4.75, near);
		deck(k, -5.9, 5.9, 5, near); tank(k, -3.3, 5.06, 0, 0.62, 1.75, near); tank(k, -1.1, 5.06, 0, 0.62, 1.75, near);
		for (const x of [2.1, 3.5]) for (const z of [-0.6, 0.6]) k.tube([[x, 5.05, z], [x, 7.3, z]], 0.04, GALV, 0.5, 5);
		for (const z of [-0.6, 0.6]) { beam(k, [2.1, 5.1, z], [3.5, 7.2, z], 0.05, 0.03, GALV); beam(k, [3.5, 5.1, z], [2.1, 7.2, z], 0.05, 0.03, GALV); }
		box(k, 2.0, 7.3, -0.45, 3.6, 7.62, 0.45, PALE, 0.5); for (const x of [2.25, 2.8, 3.35]) sheds(k, [x, 7.62, 0], [0, 1, 0], 0.5, 0.09, 5, GRAY, near);
		switchArm(k, L, -5.2, 12.8, near); switchArm(k, L, 5.2, 12.0, near); for (const x of [-5.2, 5.2]) switchArm(k, L, x, 8.4, near);
		box(k, -5.0, 9.7, -0.35, -4.6, 11.0, 0.35, PALE, 0.5); for (const y of [9.9, 10.8]) beam(k, [-5.05, y, -0.5], [-4.3, y, -0.5], 0.05, 0.05, GALV); for (const x of [-4.75, -4.35]) sheds(k, [x, 9.95, -0.5], [0, 1, 0], 0.8, 0.07, 7, BROWN, near);
		for (const [a, b] of GUYS.big) guard(k, a, b, near); fencePosts(k, 10, 7, near);
	},
	// The older one beside it: two dark cans whose paint has let the primer through.
	platform_small: (k, L, near) => {
		stand(k, L, [-2.4, 0], 11.2, near); stand(k, L, [2.4, 0], 11.0, near);
		deck(k, -2.9, 2.9, 5, near); for (const x of [-0.95, 0.95]) tank(k, x, 5.06, 0, 0.46, 2.1, near, true);
		for (const x of [-2.4, 2.4]) { switchArm(k, L, x, 10.4, near); switchArm(k, L, x, 8.5, near); } for (const [y, z] of [[9.35, -0.3], [9.0, 0.3]]) beam(k, [-2.9, y, z], [2.9, y, z], 0.10, 0.14, WOOD(L.arm), 0.95);
		for (const [a, b] of GUYS.small) guard(k, a, b, near); fencePosts(k, 6.5, 7, near);
	},
};
function steel(k, near, c, stop = false) {
	lathe(k, [0, -0.4, 0], [0, 1, 0], [[1.15, 0], [1.15, 0.7], [0, 0.7]], CONC, 0.9, near ? 24 : 12);
	lathe(k, [0, 0.3, 0], [0, 1, 0], [[0.92, 0], [0.92, 0.07], [0.68, 0.07], [0.26, 40.1], [0, 40.15]], c, 0.55, near ? 24 : 12);
	for (const [y, z] of STEEL) for (const s of [-1, 1]) {
		k.tube([[0, y - 0.05, s * 0.2], [0, y + 0.35, s * z * 0.55], [0, y + 0.65, s * z]], [0.15, 0.11, 0.065], c, 0.55, near ? 12 : 6);
		if (stop) string(k, [0, y + 0.6, s * z], [-PULL, y + 0.25, s * z], GRAY, near, 0.13); else string(k, [0, y + 0.6, s * z], [0, y - 1.5, s * z], GRAY, near, 0.12);
	}
	for (const s of [-1, 1]) box(k, -0.2, 2.2, s * 0.672 - 0.012, 0.2, 2.7, s * 0.672 + 0.012, YELLOW, 0.5);
}
const lowArm = (k, L, near) => { crossarm(k, L, 11.0, -1.1, 1.1, near, 0.22); for (const z of [-1.0, 1.0]) pin(k, L, -0.24, 11.06, z, near); };

/** A tall pole of wood in two ways that share one line: a steel arm bent over to one side with a level bar under it, or slim insulators that sweep up. */
export const HIGH_KIND = {
	bent: (k, L, near) => {
		tall(k, L, near); const D = [0.13, 0.115, 0.10];
		k.tube([[0, 18.75, 0.62], [0, 19.25, 0.05], [0, 19.5, -0.55], [0, 19.52, -0.8], [0, 19.52, -1.85]], 0.052, D, 0.6, near ? 10 : 5, false);
		k.tube([[0, 18.8, 0.55], [0, 16.75, 1.78]], 0.045, D, 0.6, near ? 10 : 5); beam(k, [-0.16, 16.7, -1.9], [-0.16, 16.7, 1.9], 0.09, 0.11, D, 0.6);
		for (const [y, z] of HIGH_BENT) string(k, [0, y + 1.35, z], [0, y, z], near ? [0.52, 0.55, 0.56] : GRAY, near, 0.125);
		for (const z of [-1.8, 1.8]) beam(k, [-0.16, 16.68, z], [0.02, 16.62, z], 0.06, 0.05, GALV);
	},
	swept: (k, L, near) => {
		tall(k, L, near);
		for (const [y, z] of HIGH_SWEPT) { const s = Math.sign(z), a = [0, y - 0.38, s * 0.14]; beam(k, [0, y - 0.62, s * 0.15], [0, y - 0.14, s * 0.15], 0.14, 0.03, GALV); sheds(k, a, unit([0, 0.34, z - a[2]]), Math.hypot(0.34, z - a[2]) - 0.05, 0.085, near ? 16 : 6, [0.30, 0.27, 0.25], near); k.tube([[-0.14, y, z], [0.14, y, z]], 0.035, GALV, 0.5, 5); }
	},
};
/** [height, out] of the three wires, the low ones first. */
const HIGH_BENT = [[15.2, -1.8], [15.2, 1.8], [18.05, -1.8]], HIGH_SWEPT = [[15.9, -1.75], [16.3, 1.75], [18.45, -1.75]];
export const HIGH_HOOKS = { pole_high_bent: HIGH_BENT, pole_high_swept: HIGH_SWEPT };
function tall(k, L, near) {
	trunk(k, { ...L, steps: false }, near, { top: 19.8, reach: (y) => 0.235 - 0.12 * (y + 1) / 20.8 });
	for (const s of [-1, 1]) { box(k, -0.17, 2.15, s * 0.225 - 0.012, 0.17, 2.6, s * 0.225 + 0.012, YELLOW, 0.5); box(k, -0.13, 2.47, s * 0.228 - 0.012, 0.13, 2.56, s * 0.228 + 0.012, RED, 0.5); }
}

// ---------------------------------------------------------------- what the game is told

const web = (bars) => bars.flatMap(([a, b, w]) => [...a, ...b, w * 0.52].map(r3));
const stick = (top, w, more = []) => [[[0, 0, 0], [0, top / 2, 0], w * 1.8], [[0, top / 2, 0], [0, top, 0], w * 1.4], ...more];
const cross3 = (y, r) => [[0, y, -r], [0, y, r], 0.12];
const OLD = [-1.05, 0.4, 1.05].map((z) => [-0.15, 9.26, z]), CIRCUIT = [[-0.24, 11.26, -1.0], [-0.24, 11.26, 1.0]];
const KINDS = {
	peak: { name: 'tower_peak', tone: 6, web: web(TWO.peak.bars), hooks: hang(TWO.peak.tips, HANG), peaks: TWO.peak.peaks, foot: 3.7 },
	flat: { name: 'tower_flat', tone: 6, web: web(TWO.flat.bars), hooks: hang(TWO.flat.tips, HANG), peaks: TWO.flat.peaks, foot: 3.7 },
	stop: { name: 'tower_stop', tone: 6, web: web(TWO.stop.bars), hooks: pull(TWO.stop.tips, 1), back: pull(TWO.stop.tips, -1), trim: loops(TWO.stop.tips, 0.016), peaks: TWO.stop.peaks, foot: 3.7 },
	waist: { name: 'tower_waist', tone: 6, web: web(ONE.bars), hooks: ONE.tips.map(([, , z]) => [0, 30.1, z]), peaks: ONE.peaks, foot: 4.4 },
	waist_stop: { name: 'tower_waist_stop', tone: 6, web: web(ONE_STOP.bars), hooks: pull(ONE_STOP.tips, 1), back: pull(ONE_STOP.tips, -1), trim: loops(ONE_STOP.tips, 0.02), peaks: ONE_STOP.peaks, foot: 4.4 },
	...Object.fromEntries([['steel', 6], ['steel_dark', 7]].map(([n, tone]) => [n, { name: `tower_${n}`, tone, web: web(poleBars()), hooks: STEEL.flatMap(([y, z]) => [[0, y - 1.5, -z], [0, y - 1.5, z]]), peaks: [[0, 40.4, 0]], foot: 0 }])),
	steel_stop: { name: 'tower_steel_stop', tone: 6, web: web(poleBars()), hooks: STEEL.flatMap(([y, z]) => [[-PULL, y + 0.25, -z], [-PULL, y + 0.25, z]]), peaks: [[0, 40.4, 0]], foot: 0 },
	cables: { name: 'tower_cables', tone: 7, web: web([-6, 0, 6].flatMap((z) => [[[0, 0, z], [0, 24, z], 0.45], [[0, 21.6, z - 1.3], [0, 21.6, z + 1.3], 0.16]])), hooks: [-6, 0, 6].flatMap((z) => [[0, 23.65, z - 1.2], [0, 23.65, z + 1.2]]), peaks: [[0, 23.9, 0]], foot: 6 },
	old: { name: 'tower_old', tone: 7, web: web(stick(9.5, 0.12, [cross3(9, 1.15)])), hooks: OLD, peaks: [], foot: 0 },
	bent: { name: 'tower_bent', tone: 7, web: web(stick(19.8, 0.2, [cross3(16.7, 1.9), cross3(11, 1.1), [[0, 19.5, -1.85], [0, 19.4, 0], 0.1], [[0, 18.8, 0.55], [0, 16.75, 1.8], 0.09]])), hooks: [...HIGH_BENT.map(([y, z]) => [0, y, z]), ...CIRCUIT], peaks: [], foot: 0 },
	swept: { name: 'tower_swept', tone: 7, web: web(stick(19.8, 0.2, [cross3(11, 1.1), ...HIGH_SWEPT.map(([y, z]) => [[0, y - 0.38, 0], [0, y, z], 0.12])])), hooks: [...HIGH_SWEPT.map(([y, z]) => [0, y, z]), ...CIRCUIT], peaks: [], foot: 0 },
	platform_big: {
		name: 'platform_big', tone: 7, web: web([[[-5.2, 0, 0], [-5.2, 13.2, 0], 0.3], [[5.2, 0, 0], [5.2, 12.4, 0], 0.3], [[-1.4, 0, 0], [-1.4, 5, 0], 0.3], [[-5.9, 5, 0], [5.9, 5, 0], 0.4], [[-3.3, 5, 0], [-3.3, 6.9, 0], 1.3], [[-1.1, 5, 0], [-1.1, 6.9, 0], 1.3], [[2.8, 5, 0], [2.8, 7.6, 0], 0.7]]),
		hooks: [-1.1, 0.35, 1.1].map((z) => [5.03, 12.26, z]), back: [-1.1, 0.35, 1.1].map((z) => [-5.37, 13.06, z]), peaks: [], foot: 6,
		trim: [...FENCE(10, 7), ...GUYS.big.map(([a, b]) => [0.006, 0, ...a, ...b]), ...[-1.1, 0.35, 1.1].flatMap((z, i) => [[0.006, 1, -5.37, 13.06, z, 0, 12.35, z, 5.03, 12.26, z], [0.006, 1, -5.37, 13.06, z, -4.6, 11.9, z * 0.6, -4.75, 10.75, -0.5], [0.006, 1, -5.37, 8.66, z, 0, 8.3, z, 5.03, 8.66, z], [0.006, 1, -3.61 + (i > 1 ? 2.2 : i * 0.62), 7.5, -0.1, -3.3 + i * 0.7, 8.15, z * 0.7, -2.6 + i * 0.6, 8.42, z], [0.006, 1, 2.25 + i * 0.55, 8.12, 0, 2.6 + i * 0.5, 8.45, z * 0.5, 3.2, 8.45, z]])],
	},
	platform_small: {
		name: 'platform_small', tone: 7, web: web([[[-2.4, 0, 0], [-2.4, 11.2, 0], 0.3], [[2.4, 0, 0], [2.4, 11, 0], 0.3], [[-2.9, 5, 0], [2.9, 5, 0], 0.4], [[-0.95, 5, 0], [-0.95, 7.2, 0], 1.0], [[0.95, 5, 0], [0.95, 7.2, 0], 1.0]]),
		hooks: [-1.1, 0.35, 1.1].map((z) => [2.23, 10.66, z]), back: [-1.1, 0.35, 1.1].map((z) => [-2.57, 10.66, z]), peaks: [], foot: 6,
		trim: [...FENCE(6.5, 7), ...GUYS.small.map(([a, b]) => [0.006, 0, ...a, ...b]), ...[-1.1, 0.35, 1.1].flatMap((z, i) => [[0.006, 1, -2.57, 10.66, z, 0, 10.35, z, 2.23, 10.66, z], [0.007, 1, -0.4 + i * 0.4, 10.38, z, -0.7 + i * 0.5, 9.4, z * 0.4, -1.18 + i * 0.95, 7.9, -0.1], [0.006, 1, -1.0 + i, 7.45, 0.28, -1.6 + i * 1.6, 8.1, 0.3, i < 1 ? -2.57 : 2.23, 8.76, z]])],
	},
};

/** Lays them out before anything else stands in the open. `lot(m, f, hw, hd, take)` as in build.mjs; `solid(p, y, w, h, d, f)` puts a box to run into. */
export function layTowers({ cfg, half, net, lot, roadY, solid, log }) {
	if (!cfg) return null;
	const kinds = [], lines = [], tracks = [], strips = [], number = (k) => { if (!KINDS[k]) throw new Error(`no tower ${k}`); let i = kinds.indexOf(k); return i < 0 ? kinds.push(k) - 1 : i; };
	const inside = (p) => Math.max(Math.abs(p[0]), Math.abs(p[1])) < half - 6, count = {};
	const stands = (p, dir, kind) => {
		// A box somebody can stand between the legs of: only the legs are solid, but nothing else is to grow or be built there.
		const K = KINDS[kind], f = [dir[1], -dir[0]], [hx, hz] = kind.startsWith('platform') ? [kind.endsWith('big') ? 11 : 7.5, 8] : [Math.max(1.2, K.foot + 1), Math.max(1.2, K.foot + 1)];
		if (!inside(p) || !lot(p, f, hx, hz)) return null;
		lot(p, f, hx, hz, true);
		return f;
	};
	for (const c of cfg.lines) {
		const e = c.along && net.edges.filter((q) => q.name === c.along);
		// Beside a road, or along a path of its own with `off` to the right of it.
		let pts;
		if (e) { pts = e.flatMap((q) => { const o = []; for (let s = 0; s <= q.len; s += 20) { const p = q.path.at(s); let r = right(q.path.dir(s)); if (r[1] < 0) r = mul(r, -1); if (p[0] >= c.from && p[0] <= c.to) o.push(add(p, mul(r, c.off))); } return o; }).sort((a, b) => a[0] - b[0]); }
		else pts = cfg.paths[c.path].slice(c.first || 0, c.last ? c.last + 1 : undefined).map((p, i, l) => { const a = l[Math.max(0, i - 1)], b = l[Math.min(l.length - 1, i + 1)]; return add(p, mul(right(norm(sub(b, a))), c.off)); });
		const len = [0]; for (let i = 1; i < pts.length; i++) len.push(len[i - 1] + dist(pts[i - 1], pts[i]));
		const at = (s) => { let i = 1; while (i < pts.length - 1 && len[i] < s) i++; const t = (s - len[i - 1]) / (len[i] - len[i - 1]); return [add(pts[i - 1], mul(sub(pts[i], pts[i - 1]), t)), norm(sub(pts[i], pts[i - 1]))]; };
		const out = [], total = len.at(-1), place = (s, kind, dir) => {
			for (const d of [0, 6, -6, 12, -12, 20, -20, 30, -30, 42, -42]) {
				if (s + d < 0 || s + d > total) continue;
				const [p, w] = at(s + d), f = stands(p, dir || w, kind);
				if (!f) continue;
				const K = KINDS[kind], y = Math.min(...[[0, 0], ...(K.foot ? C4 : [])].map(([a, b]) => roadY(add(p, [a * K.foot, b * K.foot]))));
				out.push({ s: s + d, v: [r2(p[0]), r2(y), r2(p[1]), r3(f[0]), r3(f[1]), number(kind)] }); count[kind] = (count[kind] || 0) + 1;
				const x = right(f), legs = kind === 'cables' ? [[0, -6], [0, 0], [0, 6]] : kind === 'platform_big' ? [[-5.2, 0], [5.2, 0], [-1.4, 0]] : kind === 'platform_small' ? [[-2.4, 0], [2.4, 0]] : K.foot ? C4.map(([a, b]) => [a * K.foot * 0.96, b * K.foot * 0.96]) : [[0, 0]], w2 = K.foot > 3 && K.foot < 5 ? 0.22 : kind.startsWith('steel') ? 0.6 : 0.2;
				for (const [a, b] of legs) solid(add(add(p, mul(x, a)), mul(f, -b)), y + 3, w2, 3.2, w2, f);
				return true;
			}
			log(`towers: no room for a ${kind} at ${at(s)[0].map(Math.round)}`);
			return false;
		};
		const turn = c.turn, bends = e ? [0, total] : len;
		for (let i = 0; i < bends.length; i++) {
			if (turn && !(c.under && i === bends.length - 1)) { const a = at(Math.max(0, bends[i] - 1))[1], b = at(Math.min(total, bends[i] + 1))[1]; place(bends[i], turn, norm(add(a, b))); }
			if (i + 1 === bends.length) break;
			const L = bends[i + 1] - bends[i], n = Math.max(1, Math.round(L / c.span)), run = c.kinds[Math.min(i, c.kinds.length - 1)];
			for (let k = turn || i ? 1 : 0; k < (turn ? n : n + 1); k++) {
				if (c.under && bends[i] + (L * k) / n > total - 120) break;
				const s = bends[i] + (L * k) / n, one = (c.stops || []).find((q) => q.k === k)?.kind;
				place(s, one || (Array.isArray(run) ? run[Math.floor(hash2(k, lines.length, 71) * run.length)] : run));
			}
		}
		// The last one of a line that goes on in the ground, and the poles where it does.
		if (c.under) { place(total - 45, c.under[0]); place(total, c.under[1]); }
		out.sort((a, b) => a.s - b.s);
		const wide = Math.max(4, ...c.kinds.flat().flatMap((k) => KINDS[k].hooks.map(([, , z]) => Math.abs(z) + 5)));
		for (let i = 1; i < out.length; i++) strips.push([[out[i - 1].v[0], out[i - 1].v[2]], [out[i].v[0], out[i].v[2]], wide]);
		lines.push({ at: out.flatMap((q) => q.v), w: c.w, ...(c.twin ? { twin: c.twin } : {}) });
		if (c.track) tracks.push(pts.map((p, i) => add(p, mul(right(norm(sub(pts[Math.min(pts.length - 1, i + 1)], pts[Math.max(0, i - 1)]))), c.track))));
	}
	log(`towers: ${Object.entries(count).map(([k, n]) => `${n} ${k}`).join(', ')} in ${lines.length} lines`);
	const near = (p) => { let d = Infinity; for (const t of tracks) for (let i = 1; i < t.length; i++) { const a = t[i - 1], b = sub(t[i], a), q = Math.max(0, Math.min(1, ((p[0] - a[0]) * b[0] + (p[1] - a[1]) * b[1]) / (b[0] ** 2 + b[1] ** 2))), w = [a[0] + b[0] * q, a[1] + b[1] * q]; d = Math.min(d, Math.hypot(p[0] - w[0], p[1] - w[1])); } return d; };
	const round = (v) => (Array.isArray(v) ? v.map(round) : typeof v === 'number' ? r3(v) : v);
	return { data: { kinds: kinds.map((k) => { const { foot, ...K } = KINDS[k]; return round(K); }), lines }, track: near, strips };
}
export const TOWER_SAG = [0.000062, 0.019];
/** Every wire of theirs, [from, to, how deep it hangs]. */
export function* towerWires(T) {
	const on = (v, [x, y, z]) => [v[0] - v[4] * x - v[3] * z, v[1] + y, v[2] + v[3] * x - v[4] * z];
	for (const l of T.lines) for (let i = 0; i + 6 < l.at.length; i += 6) {
		const a = l.at.slice(i, i + 6), b = l.at.slice(i + 6, i + 12), A = T.kinds[a[5]], B = T.kinds[b[5]], to = B.back || B.hooks;
		for (let n = 0; n < Math.min(A.hooks.length, to.length); n++) { const p = on(a, A.hooks[n]), q = on(b, to[n]), d = Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]); yield [p, q, Math.min(TOWER_SAG[0] * d * d, TOWER_SAG[1] * d)]; }
	}
}
/** They keep off the ground, off roofs, and off the lines that they pass over: `tops` are the places where those are highest, `roofs` every solid box. */
export function checkTowers(T, { roadY, tops, roofs, log }) {
	let roof = Infinity, under = 0, ground = Infinity, over = Infinity, where = null;
	const cells = new Map(), key = (x, z) => Math.floor(x / 60) * 100003 + Math.floor(z / 60);
	for (const [a, b] of tops) { const n = Math.ceil(Math.hypot(a[0] - b[0], a[2] - b[2]) / 4) || 1; for (let i = 0; i <= n; i++) { const p = mid(a, b, i / n), k = key(p[0], p[2]); (cells.get(k) || cells.set(k, []).get(k)).push(p); } }
	const high = new Map();
	for (const [x, y, z, hw, hh, hd, yaw] of roofs()) if (Math.min(hw, hd) > 1.5) { const r = Math.hypot(hw, hd); for (let i = Math.floor((x - r) / 60); i <= Math.floor((x + r) / 60); i++) for (let j = Math.floor((z - r) / 60); j <= Math.floor((z + r) / 60); j++) { const k = i * 100003 + j; (high.get(k) || high.set(k, []).get(k)).push([x, y + hh, z, hw, hd, Math.cos(yaw), Math.sin(yaw)]); } }
	for (const [a, b, deep] of towerWires(T)) { const n = Math.ceil(Math.hypot(a[0] - b[0], a[2] - b[2]) / 6); for (let i = 0; i <= n; i++) {
		const t = i / n, p = mid(a, b, t); p[1] -= 4 * deep * t * (1 - t);
		const g = p[1] - roadY([p[0], p[2]]); if (g < ground) { ground = g; where = p; }
		for (const q of cells.get(key(p[0], p[2])) || []) if (Math.hypot(q[0] - p[0], q[2] - p[2]) < 4) over = Math.min(over, p[1] - q[1]);
		for (const [x, y, z, hw, hd, c, s] of high.get(key(p[0], p[2])) || []) { const u = p[0] - x, v = p[2] - z; if (Math.abs(u * c - v * s) < hw + 1 && Math.abs(u * s + v * c) < hd + 1) { roof = Math.min(roof, p[1] - y); under++; } }
	} }
	log(`towers: their wires stay ${ground.toFixed(1)} m over the ground (${where.map(Math.round)}) and ${over.toFixed(1)} m over the lines below${under ? ` and ${roof.toFixed(1)} m over a roof` : ', with no roof under them'}`);
	if (ground < 7) throw new Error('a wire of the big lines hangs too low');
	if (roof < 4) throw new Error('a wire of the big lines hangs too near a roof');
	if (over < 2) throw new Error('a wire of the big lines hangs too near another line');
}
