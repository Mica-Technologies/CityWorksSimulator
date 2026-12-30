// Things that stand in the world many times over: houses, trees, poles, lamps and street furniture.
// Each is modelled about its foot with its front to -Z. A colour of null takes the instance's own.
import { Kit, made, STEEL, WOOD_UP, WOOD_LYING, SHINGLES } from './mesh.mjs';
import { rng } from './util.mjs';
import { LINE, BURIED, HIGH_LINE } from './line_prefabs.mjs';
import { SOLAR } from './solar_lights.mjs';
import { poles, FAR } from './pole_prefabs.mjs';
import { riverProps } from './river_props.mjs';
import { BOXES } from './containers.mjs';

const OWN = null;
const WHITE = [0.84, 0.84, 0.81], ROOF = [0.115, 0.115, 0.125], GLASS = [0.055, 0.07, 0.085], CONC = [0.5, 0.49, 0.47];
const WOOD = made([0.235, 0.185, 0.14], WOOD_UP), SLAT = made([0.3, 0.19, 0.1], WOOD_LYING), GALV = made([0.56, 0.58, 0.59], STEEL), BLACK = [0.022, 0.022, 0.024];

export class P extends Kit {
	/** For a model that is only seen from far off: windows, doors and railings are then flat or left out. */
	simple = false;
	b(x0, y0, z0, x1, y1, z1, c, rough = 0.8, skip = 'u') { this.box([x0, y0, z0], [x1, y1, z1], c || [1, 1, 1], c ? rough : 2 + rough, skip); }
	/** A wall face with lap siding lines comes from the shader; here just its window. */
	window(x, y, z, w, h, side = 'f', shutters = null) {
		const t = 0.05;
		const put = (a, b, c, d, e, f, col, r) => {
			if (side === 'f') this.b(x + a, y + b, z - f, x + d, y + e, z - c, col, r);
			else if (side === 'b') this.b(x - d, y + b, z + c, x - a, y + e, z + f, col, r);
			else if (side === 'l') this.b(z - f, y + b, x + a, z - c, y + e, x + d, col, r);
			else this.b(z + c, y + b, x + a, z + f, y + e, x + d, col, r);
		};
		if (this.simple) {
			const rest = 'fblrtu'.replace(side, ''), flat = (a, b, d, e, f, col, r) => {
				if (side === 'f') this.b(x + a, y + b, z - f, x + d, y + e, z, col, r, rest);
				else if (side === 'b') this.b(x - d, y + b, z, x - a, y + e, z + f, col, r, rest);
				else if (side === 'l') this.b(z - f, y + b, x + a, z, y + e, x + d, col, r, rest);
				else this.b(z, y + b, x + a, z + f, y + e, x + d, col, r, rest);
			};
			flat(-w / 2 - 0.1, -0.1, w / 2 + 0.1, h + 0.12, 0.05, WHITE, 0.6);
			flat(-w / 2, 0, w / 2, h, 0.12, GLASS, 0.06);
			if (shutters) for (const s of [-1, 1]) flat(s * (w / 2 + 0.29) - 0.17, -0.06, s * (w / 2 + 0.29) + 0.17, h + 0.06, 0.05, shutters, 0.7);
			return;
		}
		put(-w / 2 - 0.1, -0.1, 0, w / 2 + 0.1, h + 0.12, t, WHITE, 0.6);
		put(-w / 2, 0, t, w / 2, h, t + 0.012, GLASS, 0.06);
		put(-w / 2, h / 2 - 0.025, t, w / 2, h / 2 + 0.025, t + 0.03, WHITE, 0.6);
		if (shutters) for (const s of [-1, 1]) put(s * (w / 2 + 0.29) - 0.17, -0.06, 0, s * (w / 2 + 0.29) + 0.17, h + 0.06, 0.04, shutters, 0.7);
	}
	gable(x0, x1, y, z0, z1, rise, over = 0.35, roof = ROOF, wall = OWN) {
		// Ridge along x; gable ends at x0 and x1.
		const s = this.get('flat'), zm = (z0 + z1) / 2, k = rise / ((z1 - z0) / 2);
		const uv = (c) => [[c[0], c[1]], [c[0], c[1]], [c[0], c[1]], [c[0], c[1]]];
		const X0 = x0 - over, X1 = x1 + over, e0 = z0 - over, e1 = z1 + over, ye = y - over * k, th = 0.16;
		const top = y + rise + th, l = Math.hypot(1, k);
		s.quad([X1, top, zm], [X0, top, zm], [X0, ye + th, e0], [X1, ye + th, e0], uv(roof), [roof[2], SHINGLES + 0.95], [0, 1 / l, -k / l]);
		s.quad([X0, top, zm], [X1, top, zm], [X1, ye + th, e1], [X0, ye + th, e1], uv(roof), [roof[2], SHINGLES + 0.95], [0, 1 / l, k / l]);
		s.quad([X1, ye + th, e0], [X0, ye + th, e0], [X0, ye, e0], [X1, ye, e0], uv(WHITE), [WHITE[2], 0.6], [0, 0, -1]);
		s.quad([X0, ye + th, e1], [X1, ye + th, e1], [X1, ye, e1], [X0, ye, e1], uv(WHITE), [WHITE[2], 0.6], [0, 0, 1]);
		s.quad([X1, ye, e0], [X0, ye, e0], [X0, y + rise, zm], [X1, y + rise, zm], uv(WHITE), [WHITE[2], 0.7], [0, -1, 0]);
		s.quad([X0, ye, e1], [X1, ye, e1], [X1, y + rise, zm], [X0, y + rise, zm], uv(WHITE), [WHITE[2], 0.7], [0, -1, 0]);
		const w = wall || [1, 1, 1], wr = wall ? 0.85 : 2.85;
		for (const [x, n] of [[x0, -1], [x1, 1]]) {
			const a = s.vert([x, y, z0], [n, 0, 0], [w[0], w[1]], [w[2], wr]), b = s.vert([x, y, z1], [n, 0, 0], [w[0], w[1]], [w[2], wr]), c = s.vert([x, y + rise, zm], [n, 0, 0], [w[0], w[1]], [w[2], wr]);
			if (n < 0) s.tri(a, c, b); else s.tri(b, c, a);
			// Barge boards along the rake.
			const xx = n < 0 ? X0 : X1;
			for (const [za, zb] of [[e0, zm], [zm, e1]]) {
				const ya = za === zm ? y + rise : ye, yb = zb === zm ? y + rise : ye;
				const q = [[xx, ya + th, za], [xx, yb + th, zb], [xx, yb, zb], [xx, ya, za]];
				if (n > 0) q.reverse();
				s.quad(q[0], q[1], q[2], q[3], uv(WHITE), [WHITE[2], 0.6], [n, 0, 0]);
			}
		}
	}
	door(x, y, z, c, w = 0.95) {
		if (this.simple) { this.b(x - w / 2, y, z - 0.12, x + w / 2, y + 2.08, z, c, 0.5, 'blrtu'); return; }
		this.b(x - w / 2 - 0.12, y, z - 0.05, x + w / 2 + 0.12, y + 2.2, z, WHITE, 0.6);
		this.b(x - w / 2, y, z - 0.09, x + w / 2, y + 2.08, z - 0.05, c, 0.5);
	}
}

const DOORS = [[0.32, 0.05, 0.05], [0.05, 0.11, 0.2], [0.06, 0.16, 0.1], [0.05, 0.05, 0.05], [0.4, 0.3, 0.12]];

/** A Cape: one and a half storeys under a steep roof, with a chimney. */
function cape(kit, k) {
	const w = 5.4, d = 4.1, y = 0.5, h = 2.75, sh = k ? [0.05, 0.1, 0.16] : [0.06, 0.06, 0.06];
	kit.b(-w, -1.6, -d, w, y, d, CONC, 0.95);
	kit.b(-w, y, -d, w, y + h, d, OWN, 0.85, 'ut');
	kit.gable(-w, w, y + h, -d, d, 3.5);
	for (const x of [-3.6, -1.75, 1.75, 3.6]) kit.window(x, y + 0.85, -d, 0.9, 1.35, 'f', sh);
	kit.door(0, y, -d, DOORS[k * 2]);
	kit.b(-1, -0.6, -d - 1.3, 1, y - 0.12, -d, CONC, 0.95);
	for (const s of ['l', 'r']) { for (const z of [-2, 1.6]) kit.window(z, y + 0.85, s === 'l' ? -w : w, 0.9, 1.35, s); kit.window(0, y + h + 0.7, s === 'l' ? -w : w, 0.85, 1.2, s); }
	for (const x of [-3.2, 0, 3.2]) kit.window(x, y + 0.9, d, 1.0, 1.2, 'b');
	kit.b(-0.5, y + h + 2, 0.2, 0.4, y + h + 4.5, 0.95, [0.33, 0.13, 0.09], 0.95);
	if (k) { kit.b(w, -1.6, -d + 1.2, w + 4.3, y + 2.4, d - 0.6, OWN, 0.85, 'ut'); kit.gable(w, w + 4.3, y + 2.4, -d + 1.2, d - 0.6, 1.9); kit.b(w + 0.7, -0.4, -d + 1.14, w + 3.6, y + 1.8, -d + 1.2, WHITE, 0.5); }
}
/** A colonial: two full storeys, five windows across. */
function colonial(kit, k) {
	const w = 5.8, d = 4.2, y = 0.5, h = 5.3;
	const sh = [[0.06, 0.09, 0.07], [0.05, 0.05, 0.06], null][k];
	kit.b(-w, -1.6, -d, w, y, d, CONC, 0.95);
	kit.b(-w, y, -d, w, y + h, d, OWN, 0.85, 'ut');
	kit.gable(-w, w, y + h, -d, d, 2.5);
	for (const x of [-4.4, -2.3, 2.3, 4.4]) { kit.window(x, y + 0.85, -d, 0.92, 1.45, 'f', sh); kit.window(x, y + 3.6, -d, 0.92, 1.35, 'f', sh); kit.window(x, y + 0.85, d, 0.92, 1.4, 'b'); kit.window(x, y + 3.6, d, 0.92, 1.3, 'b'); }
	kit.window(0, y + 3.6, -d, 0.92, 1.35, 'f', sh);
	kit.door(0, y, -d, DOORS[k + 1], 1.0);
	kit.b(-1.15, -0.6, -d - 1.4, 1.15, y - 0.1, -d, CONC, 0.95);
	kit.b(-1.2, y + 2.4, -d - 1.1, 1.2, y + 2.6, -d, WHITE, 0.6);
	for (const x of [-1.05, 1.05]) kit.b(x - 0.09, y - 0.1, -d - 1.05, x + 0.09, y + 2.4, -d - 0.87, WHITE, 0.6);
	for (const s of ['l', 'r']) for (const z of [-2.2, 1.8]) { kit.window(z, y + 0.85, s === 'l' ? -w : w, 0.9, 1.4, s); kit.window(z, y + 3.6, s === 'l' ? -w : w, 0.9, 1.3, s); }
	kit.b(w - 0.2, -0.5, 0.2, w + 0.55, y + h + 3.3, 1.3, [0.33, 0.13, 0.09], 0.95);
	if (k !== 1) {
		kit.b(-w - 6.2, -1.6, -d + 0.7, -w, y + 2.5, d - 0.4, OWN, 0.85, 'ut');
		kit.gable(-w - 6.2, -w, y + 2.5, -d + 0.7, d - 0.4, 1.7);
		for (const x of [-w - 4.6, -w - 1.6]) kit.b(x - 1.2, -0.3, -d + 0.62, x + 1.2, y + 1.75, -d + 0.7, WHITE, 0.5);
	}
}
/** A ranch: long, low, with a picture window and a garage. */
function ranch(kit, k) {
	const w = 7.6, d = 3.9, y = 0.45, h = 2.55;
	kit.b(-w, -1.6, -d, w, y, d, CONC, 0.95);
	kit.b(-w, y, -d, w, y + h, d, OWN, 0.85, 'ut');
	kit.gable(-w, w, y + h, -d, d, 1.35, 0.55);
	kit.window(-1.4, y + 0.6, -d, 2.3, 1.45);
	for (const x of [-6, -4]) kit.window(x, y + 1.0, -d, 1.1, 1.0, 'f', k ? [0.2, 0.06, 0.05] : null);
	kit.door(1.1, y, -d, DOORS[k + 2]);
	kit.b(3.4, -0.3, -d - 0.05, 6.9, y + 1.75, -d, WHITE, 0.5);
	kit.b(0.2, -0.5, -d - 1.2, 2, y - 0.1, -d, CONC, 0.95);
	kit.b(1.9, y + 1.5, -0.6, 2.9, y + h + 1.9, 0.3, [0.36, 0.17, 0.12], 0.95);
	for (const x of [-5.5, -2.5, 1, 4.5]) kit.window(x, y + 0.9, d, 1.2, 1.1, 'b');
}
/** A triple-decker: three flats, three porches across the front. */
function triple(kit, k) {
	const w = 4.3, d = 7.5, y = 0.75, f = 2.95, h = f * 3;
	kit.b(-w, -1.6, -d, w, y, d, [0.3, 0.29, 0.28], 0.95);
	kit.b(-w, y, -d, w, y + h, d, OWN, 0.85, 'ut');
	kit.b(-w - 0.3, y + h, -d - 0.35, w + 0.3, y + h + 0.45, d + 0.2, WHITE, 0.6, '');
	kit.b(-w, y + h + 0.45, -d, w, y + h + 0.5, d, ROOF, 0.95);
	for (let i = 0; i < 3; i++) {
		const Y = y + i * f;
		kit.b(-w + 0.1, Y - 0.22, -d - 2, w - 0.1, Y, -d, WHITE, 0.7, '');
		for (const x of [-w + 0.25, 0.2, w - 0.25]) kit.b(x - 0.08, Y, -d - 1.92, x + 0.08, Y + f - 0.22, -d - 1.76, WHITE, 0.6);
		kit.b(-w + 0.2, Y + 0.85, -d - 1.9, w - 0.2, Y + 0.95, -d - 1.8, WHITE, 0.6, '');
		if (!kit.simple) for (let x = -w + 0.45; x < w - 0.3; x += 0.32) kit.b(x, Y, -d - 1.87, x + 0.045, Y + 0.86, -d - 1.83, WHITE, 0.6);
		kit.door(-1.9, Y, -d, DOORS[(k + i) % 5]);
		kit.window(1.4, Y + 0.7, -d, 1.6, 1.5);
		for (const s of ['l', 'r']) for (const z of [-5.2, -1.8, 1.6, 5]) kit.window(z, Y + 0.8, s === 'l' ? -w : w, 0.85, 1.45, s);
		for (const x of [-2.4, 2.4]) kit.window(x, Y + 0.8, d, 0.9, 1.4, 'b');
	}
	kit.b(-w + 0.1, y + h - 0.2, -d - 2, w - 0.1, y + h, -d, WHITE, 0.7, '');
	kit.b(-2.6, -0.5, -d - 3, -1.2, y - 0.3, -d - 2, WOOD, 0.9);
}

const LEAF = { maple: [0.13, 0.235, 0.055], oak: [0.115, 0.195, 0.05], birch: [0.2, 0.29, 0.085], bush: [0.075, 0.15, 0.045] };
/** A broadleaf tree: a forked trunk under a cloud of leaf cards whose light falls as on a ball. */
/** `far` is the same one for somebody far off: fewer leaves, each larger, on thinner wood. */
export function tree(kit, kind, seed, far = false) {
	const r = rng(seed), bark = kind === 'birch' ? [0.62, 0.6, 0.56] : [0.16, 0.125, 0.095];
	const H = { maple: 10.5, oak: 13, birch: 9.5 }[kind], R = { maple: 3.6, oak: 5, birch: 2.5 }[kind], t = { maple: 0.2, oak: 0.3, birch: 0.12 }[kind];
	const fork = H * 0.3;
	kit.tube([[0, -0.4, 0], [0.05, fork * 0.5, 0], [0, fork, 0.05]], [t * 1.35, t, t * 0.85], bark, 0.95, far ? 4 : 10, false, 'bark');
	for (let i = 0; i < 5; i++) {
		const a = (i / 5) * Math.PI * 2 + r(), l = R * r.range(0.45, 0.7);
		kit.tube([[0, fork - 0.1, 0.05], [Math.cos(a) * l * 0.45, fork + H * 0.18, Math.sin(a) * l * 0.45], [Math.cos(a) * l, H * r.range(0.62, 0.8), Math.sin(a) * l]], [t * 0.62, t * 0.36, 0.03], bark, 0.95, far ? 3 : 6, false, 'bark');
	}
	leaves(kit, r, [0, H * 0.66, 0], [R, H * 0.37, R], (kind === 'oak' ? 62 : 48) * (far ? 0.5 : 1), R * (far ? 0.72 : 0.52), LEAF[kind]);
}
export function leaves(kit, r, c, e, n, size, col) {
	const s = kit.get('leaf');
	for (let i = 0; i < n; i++) {
		// Even points on a ball, pulled in at random so the crown has depth and gaps.
		const y = 1 - (2 * (i + 0.5)) / n, q = Math.sqrt(1 - y * y), a = i * 2.39996 + r() * 0.5, k = r.range(0.62, 1);
		const o = [Math.cos(a) * q, y, Math.sin(a) * q];
		const p = [0, 1, 2].map((j) => c[j] + o[j] * e[j] * k * (j === 1 && y < 0 ? 0.72 : 1));
		const sz = size * r.range(0.8, 1.25), t = r() * Math.PI, tilt = r.range(-0.5, 0.5);
		const u = [Math.cos(t), tilt * 0.4, Math.sin(t)], v = [-Math.sin(t) * tilt, 1, Math.cos(t) * tilt];
		const shade = 0.72 + 0.28 * k + r.range(-0.07, 0.07);
		const at = (x, z) => [0, 1, 2].map((j) => p[j] + u[j] * x * sz + v[j] * z * sz);
		const nl = (x, z) => { const w = at(x, z), d = [0, 1, 2].map((j) => (w[j] - c[j]) / e[j]), l = Math.hypot(...d) || 1; return d.map((g) => g / l); };
		const ks = [[-1, 1], [1, 1], [1, -1], [-1, -1]].map(([x, z]) => s.vert(at(x, z), nl(x, z), [(x + 1) / 2, (1 - z) / 2], [shade, col[0] * 3]));
		s.tri(ks[0], ks[1], ks[2]);
		s.tri(ks[0], ks[2], ks[3]);
	}
}
function pine(kit, seed, far = false) {
	const r = rng(seed), H = 13.5;
	kit.tube([[0, -0.4, 0], [0, H * 0.96, 0]], [0.24, 0.03], [0.17, 0.12, 0.09], 0.95, far ? 4 : 9, false, 'bark');
	const s = kit.get('leaf');
	for (let y = 2; y < H - 0.3; y += far ? 1.08 : 0.72) {
		const R = 3.1 * Math.pow(1 - (y - 1.4) / H, 0.85) + 0.15, n = far ? 4 : 5;
		for (let i = 0; i < n; i++) {
			const a = (i / n) * Math.PI * 2 + y * 2.1 + r() * 0.5, d = [Math.cos(a), Math.sin(a)], w = R * (far ? 0.80 : 0.62), sh = r.range(0.75, 1.0);
			const q = [[0.08 * d[0] - d[1] * 0.2, y + 0.25, 0.08 * d[1] + d[0] * 0.2], [R * d[0] - d[1] * w, y - R * 0.32, R * d[1] + d[0] * w], [R * d[0] + d[1] * w, y - R * 0.32, R * d[1] - d[0] * w], [0.08 * d[0] + d[1] * 0.2, y + 0.25, 0.08 * d[1] - d[0] * 0.2]];
			const uv = [[0.35, 0.05], [0, 1], [1, 1], [0.65, 0.05]];
			const ks = q.map((p, k) => s.vert(p, [d[0] * 0.55, 0.83, d[1] * 0.55], uv[k], [sh, -0.13]));
			s.tri(ks[0], ks[1], ks[2]);
			s.tri(ks[0], ks[2], ks[3]);
		}
	}
}

/** A STOP sign on its post: R from the middle of the face to a corner, its middle `up` metres from the ground. */
function stopSign(k, R, up) {
	// As far as the lower edge of the street name on top of it, less what its height is rounded by.
	k.b(-0.03, -0.3, 0, 0.03, up + R * 0.924 + 0.01, 0.03, GALV, 0.5);
	const s = k.get('sign'), n = 8;
	const m = s.vert([0, up, -0.012], [0, 0, -1], [0.5, 0.5], [0, 0]);
	const ring = Array.from({ length: n }, (_, i) => { const a = ((i + 0.5) / n) * Math.PI * 2, x = Math.cos(a), y = Math.sin(a); return s.vert([x * R, up + y * R, -0.012], [0, 0, -1], [0.5 - x * 0.5, 0.5 - y * 0.5], [0, 0]); });
	for (let i = 0; i < n; i++) s.tri(m, ring[i], ring[(i + 1) % n]);
	// The back has its corners where the face has its sides, and may not look out past them.
	k.tube([[0, up, -0.008], [0, up, 0.0]], R * 0.92, [0.45, 0.46, 0.46], 0.5, 8);
}
/** Water stands right up to the outlets, and each has a valve of its own on the far side of the barrel. */
function wetHydrant(k) {
	const c = [0.78, 0.58, 0.05], cap = [0.75, 0.74, 0.7], stem = [0.35, 0.33, 0.3];
	// The flange with the bolts that are made to break, the barrel, and a low round top with nothing to turn on it.
	k.tube([[0, 0, 0], [0, 0.05, 0]], 0.17, stem, 0.6, 12);
	for (let i = 0; i < 6; i++) { const a = (i / 6) * Math.PI * 2; k.tube([[Math.cos(a) * 0.145, 0.05, Math.sin(a) * 0.145], [Math.cos(a) * 0.145, 0.085, Math.sin(a) * 0.145]], 0.016, GALV, 0.4, 6); }
	k.tube([[0, 0.05, 0], [0, 0.09, 0], [0, 0.10, 0], [0, 0.72, 0], [0, 0.79, 0], [0, 0.82, 0]], [0.16, 0.16, 0.105, 0.105, 0.085, 0.03], c, 0.5, 14);
	// A 4 inch outlet toward the street and a 2 1/2 inch one above it, each with its stem behind.
	for (const [y, r] of [[0.42, 0.072], [0.62, 0.05]]) {
		k.tube([[0, y, 0], [0, y, -0.17]], r, c, 0.5, 12);
		k.tube([[0, y, -0.17], [0, y, -0.225]], r * 1.12, cap, 0.5, 12);
		k.tube([[0, y, 0], [0, y, 0.15]], r * 0.8, c, 0.5, 10);
		k.b(-0.017, y - 0.017, 0.15, 0.017, y + 0.017, 0.20, stem, 0.5);
	}
}
/** A wide steel tank on the ground, 22 m across, with a ladder in its cage and a vent on top. */
function waterTank(k) {
	const c = [0.62, 0.52, 0.39], rim = [0.5, 0.42, 0.31];
	k.tube([[0, -1.2, 0], [0, 0.15, 0]], 11.5, CONC, 0.9, 40);
	k.tube([[0, 0.15, 0], [0, 9.6, 0]], 11, c, 0.55, 40);
	k.tube([[0, 9.6, 0], [0, 9.8, 0], [0, 11.2, 0]], [11.1, 11.1, 0.4], c, 0.6, 40);
	for (const y of [2.5, 4.9, 7.3]) k.tube([[0, y, 0], [0, y + 0.05, 0]], 11.03, rim, 0.6, 40);
	k.tube([[0, 11.1, 0], [0, 11.7, 0], [0, 11.75, 0]], [0.35, 0.35, 0.6], rim, 0.5, 12);
	for (const x of [-0.22, 0.22]) k.tube([[x, 0.4, -11.2], [x, 10.6, -11.2]], 0.025, GALV, 0.4, 5);
	for (let y = 0.6; y < 10.4; y += 0.6) k.b(-0.22, y, -11.22, 0.22, y + 0.03, -11.18, GALV, 0.4, '');
	// The way in, and the pipe that fills it.
	k.tube([[2.6, 1.1, -10.9], [2.6, 1.1, -11.25]], 0.42, rim, 0.5, 16);
	k.tube([[-2.6, -0.2, -12.3], [-2.6, 0.9, -12.3], [-2.6, 1.1, -12.1], [-2.6, 1.1, -10.9]], 0.2, [0.13, 0.27, 0.45], 0.5, 10);
}
/** The lid of a valve vault: a slab with two steel leaves, and the pipe it breathes through. */
function prvVault(k) {
	k.b(-1.3, -0.3, -1.0, 1.3, 0.06, 1.0, CONC, 0.9);
	for (const s of [-1, 1]) { k.b(Math.min(s * 0.02, s * 0.86), 0.06, -0.58, Math.max(s * 0.02, s * 0.86), 0.075, 0.58, [0.42, 0.43, 0.43], 0.5); k.b(s * 0.3 - 0.06, 0.075, -0.5, s * 0.3 + 0.06, 0.085, -0.47, [0.2, 0.2, 0.2], 0.5); }
	k.tube([[1.12, 0.05, 0.8], [1.12, 0.95, 0.8], [1.12, 1.08, 0.72], [1.12, 1.08, 0.58], [1.12, 0.98, 0.5]], 0.055, [0.13, 0.27, 0.45], 0.5, 10);
}
/** Pumps that lift water to a higher zone: a low steel housing with louvers and its panel, and the pipe going in and out. */
function pumpStation(k) {
	const c = [0.52, 0.47, 0.38], dark = [0.3, 0.27, 0.22], blue = [0.13, 0.27, 0.45];
	k.b(-2.2, -0.3, -1.0, 2.2, 0.08, 1.0, CONC, 0.9);
	k.b(-1.5, 0.08, -0.65, 1.5, 1.62, 0.65, c, 0.55); k.b(-1.58, 1.62, -0.73, 1.58, 1.7, 0.73, dark, 0.6);
	for (const x of [-1.05, 0.15]) for (let y = 0.45; y < 1.4; y += 0.12) k.b(x, y, -0.668, x + 0.85, y + 0.05, -0.65, dark, 0.6);
	k.b(-0.02, 0.12, -0.66, 0.02, 1.58, -0.65, dark, 0.6); k.b(0.06, 0.8, -0.69, 0.1, 1.0, -0.65, GALV, 0.4);
	// The panel at one end, with a lamp that says they run.
	k.b(1.5, 0.45, -0.42, 1.78, 1.5, 0.42, [0.55, 0.56, 0.56], 0.45); k.tube([[1.64, 1.5, 0], [1.64, 1.6, 0]], 0.04, [0.1, 0.45, 0.15], 0.4, 8);
	for (const x of [-1.85, 1.98]) k.tube([[x, -0.2, 0.35], [x, 0.42, 0.35], [x + (x < 0 ? 0.12 : -0.12), 0.55, 0.35], [x < 0 ? -1.5 : 1.5, 0.55, 0.35]], 0.12, blue, 0.5, 10);
}
const PURPLE = [0.11, 0.022, 0.19], BLUE = [0.02, 0.085, 0.33];
function purpleBox(k) {
	k.b(-0.13, -0.05, -0.13, 0.13, 0.014, 0.13, PURPLE, 0.6);
	k.b(-0.05, 0.014, -0.008, 0.05, 0.024, 0.008, [0.12, 0.05, 0.16], 0.6, '');
}
/** Planting with both kinds of water, each in its own color: purple boxes with a sign that says not to drink it, a plain gray lid, and
 *  a blue box and a drinking fountain, with a sign that says it may be drunk; left to right. */
function purpleStrip(k) {
	const lid = (x, c) => { k.b(x - 0.21, -0.1, -0.16, x + 0.21, 0.025, 0.16, c, 0.6); k.b(x - 0.05, 0.025, -0.12, x + 0.05, 0.033, -0.09, [0.05, 0.05, 0.05], 0.6); };
	k.b(-2.1, -0.2, -0.32, 2.1, 0.012, 1.0, [0.52, 0.43, 0.32], 1);
	lid(-1.5, PURPLE); lid(-0.75, PURPLE); lid(0.35, [0.2, 0.2, 0.19]); lid(0.95, BLUE);
	// The sign: a glass with a bar across it, white on purple.
	k.b(-0.22, -0.3, 0.35, -0.18, 1.5, 0.39, GALV, 0.5);
	k.b(-0.38, 1.02, 0.325, -0.02, 1.5, 0.35, PURPLE, 0.5);
	const W = [0.8, 0.8, 0.8];
	k.b(-0.28, 1.16, 0.319, -0.12, 1.18, 0.326, W, 0.5); k.b(-0.29, 1.16, 0.319, -0.27, 1.38, 0.326, W, 0.5); k.b(-0.13, 1.16, 0.319, -0.11, 1.38, 0.326, W, 0.5);
	k.tube([[-0.34, 1.12, 0.316], [-0.06, 1.44, 0.316]], 0.012, [0.7, 0.05, 0.04], 0.5, 5);
	k.b(0.93, -0.3, 0.35, 0.97, 1.5, 0.39, GALV, 0.5); k.b(0.77, 1.02, 0.325, 1.13, 1.5, 0.35, BLUE, 0.5);
	k.b(0.87, 1.16, 0.319, 1.03, 1.18, 0.326, W, 0.5); k.b(0.86, 1.16, 0.319, 0.88, 1.38, 0.326, W, 0.5); k.b(1.02, 1.16, 0.319, 1.04, 1.38, 0.326, W, 0.5); k.b(0.88, 1.18, 0.321, 1.02, 1.3, 0.326, [0.25, 0.5, 0.8], 0.5);
	// The fountain.
	k.tube([[1.6, 0, 0], [1.6, 0.78, 0]], 0.13, [0.5, 0.49, 0.47], 0.8, 14);
	k.tube([[1.6, 0.74, 0], [1.6, 0.8, 0], [1.6, 0.9, 0], [1.6, 0.87, 0]], [0.14, 0.2, 0.23, 0.1], [0.6, 0.61, 0.62], 0.3, 16);
	k.tube([[1.6, 0.86, 0.12], [1.6, 0.95, 0.12], [1.6, 0.97, 0.08]], 0.014, GALV, 0.3, 6);
	// Plants that need little.
	for (const [x, z, r] of [[-1.7, 0.7, 0.24], [-1.1, 0.62, 0.17], [-0.55, 0.78, 0.2], [0.3, 0.7, 0.26], [0.9, 0.8, 0.18]]) k.tube([[x, 0, z], [x, r * 0.5, z], [x, r * 1.2, z], [x, r * 1.6, z]], [r * 0.5, r, r * 0.8, r * 0.1], [0.2, 0.25, 0.15], 1, 9);
}
/** What belongs to New England: the houses, the trees and the bush beside the door. */
export const NEWENGLAND = {
	house_cape_a: (k) => cape(k, 0), house_cape_b: (k) => cape(k, 1),
	house_colonial_a: (k) => colonial(k, 0), house_colonial_b: (k) => colonial(k, 1), house_colonial_c: (k) => colonial(k, 2),
	house_ranch_a: (k) => ranch(k, 0), house_ranch_b: (k) => ranch(k, 1),
	house_triple_a: (k) => triple(k, 0), house_triple_b: (k) => triple(k, 2),
	tree_maple_a: (k) => tree(k, 'maple', 3), tree_maple_b: (k) => tree(k, 'maple', 8), tree_oak: (k) => tree(k, 'oak', 5), tree_birch: (k) => tree(k, 'birch', 9), tree_pine: (k) => pine(k, 4),
	'tree_maple_a~far': (k) => tree(k, 'maple', 3, true), 'tree_maple_b~far': (k) => tree(k, 'maple', 8, true), 'tree_oak~far': (k) => tree(k, 'oak', 5, true), 'tree_birch~far': (k) => tree(k, 'birch', 9, true), 'tree_pine~far': (k) => pine(k, 4, true),
	bush: (k) => leaves(k, rng(12), [0, 0.55, 0], [0.75, 0.62, 0.75], 14, 0.55, LEAF.bush),
};
Object.assign(NEWENGLAND, riverProps({ leaves }));
/** The houses once more for squares farther off: `name~far` is drawn there in place of `name` (world.gd). */
Object.assign(NEWENGLAND, Object.fromEntries(Object.entries(NEWENGLAND).filter(([k]) => k.startsWith('house_')).map(([k, make]) => [`${k}~far`, (kit) => { kit.simple = true; make(kit); }])));
/** Draws what it is asked to for somebody far off: four sides to a pole, no bolts, no wires as thin as a finger. */
class Rough extends Kit {
	plain = true;       // for those who draw without `box` and `tube`
	box(lo, hi, ...how) { if (Math.max(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]) > 0.25) super.box(lo, hi, ...how); }
	tube(pts, radii, c, rough, sides, cap, mat) {
		const r = pts.map((_, i) => Array.isArray(radii) ? radii[i] : radii), most = Math.max(...r), end = pts.length - 1;
		if (most < 0.02) return;
		// Rings in one line become a plain post as wide as they are on average; a bend keeps every third.
		const line = pts.every((p) => Math.hypot(p[0] - pts[0][0], p[2] - pts[0][2]) < 0.01), keep = line && end > 2 ? [0, end] : pts.map((_, i) => i).filter((i) => i === end || end < 4 || i % 3 === 0), mean = r.reduce((a, b) => a + b) / r.length;
		super.tube(keep.map((i) => pts[i]), keep.map((i) => line && end > 2 ? mean : r[i]), c, rough, most > 0.2 ? 6 : 4, most > 0.1, mat);
	}
}
const rough = (from, names) => Object.fromEntries(names.map((k) => [`${k}~far`, (kit) => { const t = new Rough(); from[k](t); for (const m in t.s) Object.assign(kit.get(m), t.s[m]); }]));
/** What stands in any region, unless a style has its own by the same name. */
const COMMON = {
	...BOXES,
	...LINE, ...rough(LINE, ['line_arm']),
	// It only stands in: the game draws its own (game/scripts/world/hydrant_shape.gd), and wetHydrant's too.
	hydrant: (k) => {
		const c = [0.62, 0.05, 0.035];
		k.tube([[0, 0, 0], [0, 0.07, 0], [0, 0.09, 0], [0, 0.55, 0], [0, 0.57, 0], [0, 0.61, 0], [0, 0.72, 0], [0, 0.76, 0]], [0.16, 0.16, 0.1, 0.1, 0.145, 0.145, 0.09, 0.03], c, 0.5, 14);
		// The nut that opens it, and the square ones on its caps.
		k.tube([[0, 0.755, 0], [0, 0.80, 0]], [0.026, 0.021], c, 0.5, 5);
		for (const s of [-1, 1]) k.b(s < 0 ? -0.225 : 0.2, 0.425, -0.015, s < 0 ? -0.2 : 0.225, 0.455, 0.015, [0.75, 0.74, 0.7], 0.5);
		k.b(-0.017, 0.383, -0.23, 0.017, 0.417, -0.2, [0.75, 0.74, 0.7], 0.5);
		k.tube([[-0.2, 0.44, 0], [0.2, 0.44, 0]], 0.055, [0.75, 0.74, 0.7], 0.5, 8);
		k.tube([[0, 0.4, 0], [0, 0.4, -0.2]], 0.075, [0.75, 0.74, 0.7], 0.5, 8);
	},
	valve_box: (k) => { k.tube([[0, -0.05, 0], [0, 0.012, 0]], 0.115, [0.2, 0.19, 0.18], 0.7, 14); k.tube([[0, 0, 0], [0, 0.016, 0]], 0.078, [0.07, 0.14, 0.24], 0.5, 12); k.b(-0.05, 0.012, -0.008, 0.05, 0.022, 0.008, [0.2, 0.19, 0.18], 0.6, ''); },
	water_tower: (k) => {
		const c = [0.62, 0.7, 0.72];
		k.tube([[0, -0.5, 0], [0, 0.6, 0]], 3.4, CONC, 0.9, 28);
		k.tube([[0, 0.6, 0], [0, 4, 0], [0, 8, 0], [0, 25, 0], [0, 27, 0], [0, 29, 0], [0, 31, 0], [0, 33, 0], [0, 34.6, 0], [0, 36, 0], [0, 37, 0], [0, 37.4, 0]], [2.5, 1.75, 1.45, 1.35, 4.0, 5.7, 6.45, 6.5, 5.9, 4.4, 2.4, 0.2], c, 0.45, 28);
		k.tube([[0, 30.9, 0], [0, 31.1, 0]], 6.56, [0.1, 0.24, 0.38], 0.4, 28);
		k.b(-0.55, 0.6, -2.62, 0.55, 2.8, -2.2, [0.16, 0.2, 0.24], 0.5);
		k.tube([[0, 37.4, 0], [0, 38.6, 0]], 0.04, GALV, 0.4, 6);
		for (const x of [-0.2, 0.2]) k.tube([[x, 8, 1.55], [x, 25, 1.5]], 0.02, GALV, 0.4, 5);
		for (let y = 8.2; y < 25; y += 0.45) k.b(-0.2, y, 1.52, 0.2, y + 0.03, 1.56, GALV, 0.4, '');
		for (let i = 0; i < 24; i++) { const a = (i / 24) * Math.PI * 2, b = ((i + 1) / 24) * Math.PI * 2; for (const y of [35.4, 35.9]) k.tube([[Math.cos(a) * 5.6, y, Math.sin(a) * 5.6], [Math.cos(b) * 5.6, y, Math.sin(b) * 5.6]], 0.025, GALV, 0.4, 5); k.tube([[Math.cos(a) * 5.6, 34.7, Math.sin(a) * 5.6], [Math.cos(a) * 5.6, 35.9, Math.sin(a) * 5.6]], 0.025, GALV, 0.4, 5); }
	},
	// 30 in across on most streets, 36 in where an approach has more lanes; the bottom 7 ft up.
	sign_stop: (k) => stopSign(k, 0.4125, 2.56),
	sign_stop_wide: (k) => stopSign(k, 0.495, 2.62),
	sign_post: (k) => k.b(-0.03, -0.3, -0.015, 0.03, 3.0, 0.015, GALV, 0.5),
	/** The same, heavier and taller, under a school's signs. */
	sign_post_36: (k) => k.b(-0.035, -0.3, -0.02, 0.035, 3.55, 0.02, GALV, 0.5),
	sign_post_42: (k) => k.b(-0.035, -0.3, -0.02, 0.035, 4.2, 0.02, GALV, 0.5),
	/** Under parking signs, tall enough for two. */
	park_post: (k) => k.b(-0.025, -0.3, -0.02, 0.025, 3.24, 0.02, GALV, 0.5),
	/** A meter for one stall: its pipe, its head with a window, and the slot. The front looks at the street. */
	park_meter: (k) => {
		k.tube([[0, -0.2, 0], [0, 1.05, 0]], 0.032, GALV, 0.45, 8);
		k.tube([[0, 1.05, 0], [0, 1.1, 0], [0, 1.3, 0], [0, 1.4, 0], [0, 1.43, 0]], [0.045, 0.085, 0.095, 0.075, 0.02], [0.13, 0.145, 0.16], 0.45, 12);
		k.b(-0.05, 1.24, -0.1, 0.05, 1.35, -0.07, GLASS, 0.1, ''); k.b(-0.012, 1.15, -0.1, 0.012, 1.19, -0.07, [0.6, 0.6, 0.58], 0.4, '');
		k.b(-0.05, 1.24, 0.07, 0.05, 1.35, 0.1, GLASS, 0.1, '');
	},
	/** A pay station for a row of stalls. */
	park_station: (k) => {
		k.b(-0.2, 0, -0.16, 0.2, 0.06, 0.16, CONC, 0.9); k.b(-0.16, 0.06, -0.12, 0.16, 1.45, 0.12, [0.07, 0.12, 0.17], 0.45); k.b(-0.18, 1.45, -0.15, 0.18, 1.5, 0.14, [0.03, 0.035, 0.04], 0.4, '');
		k.b(-0.11, 1.16, -0.128, 0.11, 1.34, -0.12, GLASS, 0.08, ''); k.b(-0.1, 1.0, -0.126, 0.02, 1.1, -0.12, [0.5, 0.51, 0.52], 0.4, ''); k.b(0.05, 1.03, -0.13, 0.11, 1.08, -0.12, [0.02, 0.25, 0.12], 0.4, ''); k.b(-0.08, 0.78, -0.128, 0.08, 0.88, -0.12, [0.02, 0.022, 0.025], 0.3, '');
	},
	/** A flexible post between bicycles and cars. */
	bike_post: (k) => { k.tube([[0, 0, 0], [0, 0.03, 0]], 0.11, [0.03, 0.03, 0.03], 0.8, 8); k.tube([[0, 0.03, 0], [0, 0.88, 0], [0, 0.91, 0]], [0.042, 0.042, 0.028], [0.78, 0.79, 0.77], 0.45, 8); for (const y of [0.6, 0.74]) k.tube([[0, y, 0], [0, y + 0.08, 0]], 0.045, [0.95, 0.95, 0.96], 0.2, 8, false); },
	basin: (k) => { k.b(-0.55, -0.05, -0.32, 0.55, 0.018, 0.32, [0.1, 0.095, 0.09], 0.7); for (let i = 0; i < 9; i++) k.b(-0.47 + i * 0.105, 0, -0.26, -0.41 + i * 0.105, 0.026, 0.26, [0.17, 0.16, 0.15], 0.5); },
	manhole: (k) => { k.tube([[0, -0.05, 0], [0, 0.014, 0]], 0.47, [0.16, 0.155, 0.15], 0.75, 20); k.tube([[0, 0.0, 0], [0, 0.02, 0]], 0.33, [0.105, 0.1, 0.095], 0.45, 20); },
	/** On a post with a board under it, its bottom 42 in over the street: a round top, a door with its pull to the street, and the flag down. */
	mailbox: (k) => {
		k.b(-0.05, -0.25, -0.02, 0.05, 1.05, 0.08, WOOD, 0.9); k.b(-0.07, 1.03, -0.24, 0.07, 1.07, 0.2, SLAT, 0.9, '');
		arch(k, 0, 0.083, 1.07, 1.19, -0.27, 0.22, [0.035, 0.036, 0.04], 0.38); arch(k, 0, 0.09, 1.065, 1.19, -0.285, -0.265, [0.055, 0.056, 0.06], 0.35);
		k.b(-0.018, 1.225, -0.3, 0.018, 1.24, -0.285, [0.45, 0.46, 0.47], 0.35, 'b'); flag(k, 0.083, 1.16, -0.14);
	},
	bench: (k) => { for (const x of [-0.7, 0.7]) k.b(x - 0.03, 0, -0.25, x + 0.03, 0.42, 0.25, BLACK, 0.5); for (const z of [-0.2, -0.06, 0.08]) k.b(-0.9, 0.42, z - 0.05, 0.9, 0.46, z + 0.05, SLAT, 0.8, ''); for (const y of [0.6, 0.76]) k.b(-0.9, y, 0.2, 0.9, y + 0.11, 0.24, SLAT, 0.8, ''); },
	bin: (k) => k.tube([[0, 0, 0], [0, 0.9, 0], [0, 0.92, 0], [0, 1.02, 0]], [0.25, 0.29, 0.31, 0.16], [0.04, 0.09, 0.07], 0.5, 12),
	/** A bus stop with its shelter, as large as it is. What it looks like in the game is in stop_shape.gd, and so are bench and bin. */
	shelter: (k) => {
		for (const x of [-1.8, 1.8]) for (const z of [-0.6, 0.6]) k.b(x - 0.04, 0, z - 0.04, x + 0.04, 2.45, z + 0.04, BLACK, 0.5);
		k.b(-2, 2.45, -0.85, 2, 2.55, 0.75, [0.08, 0.08, 0.085], 0.4, '');
		k.b(-1.4, 0.44, 0.25, 1.4, 0.5, 0.58, [0.35, 0.36, 0.37], 0.4, '');
		k.b(-1.76, 0.25, 0.59, 1.76, 2.3, 0.61, [0.2, 0.25, 0.27], 0.08, '');
	},
};

/** A box with a round top, as mailboxes have: `hw` half its width, straight up to `y1`; from z0 to z1. */
export function arch(k, x, hw, y0, y1, z0, z1, c, rough) {
	const s = k.get('flat'), n = 6, uv = [c[0], c[1]], u2 = [c[2], rough + (c.made || 0)];
	// Up the right side, over the top and down the left one.
	const row = [[hw, y0, 1, 0], ...Array.from({ length: n + 1 }, (_, i) => { const a = Math.PI * i / n; return [Math.cos(a) * hw, y1 + Math.sin(a) * hw, Math.cos(a), Math.sin(a)]; }), [-hw, y0, -1, 0]];
	const at = (z, nz) => row.map(([a, y, nx, ny]) => s.vert([x + a, y, z], nz ? [0, 0, nz] : [nx, ny, 0], uv, u2));
	const F = at(z0), B = at(z1), f = at(z0, -1), b = at(z1, 1);
	for (let i = 0; i < row.length - 1; i++) { s.tri(B[i + 1], F[i + 1], F[i]); s.tri(B[i + 1], F[i], B[i]); }
	for (let i = 1; i < row.length - 1; i++) { s.tri(f[0], f[i], f[i + 1]); s.tri(b[0], b[i + 1], b[i]); }
}
/** Its flag, down: on the right of whoever stands before the door, which is -x of the model. */
export const flag = (k, x, y, z) => { const RED = [0.55, 0.03, 0.025]; k.b(-x - 0.012, y, z, -x, y + 0.018, z + 0.2, RED, 0.5, 'r'); k.b(-x - 0.012, y - 0.02, z + 0.14, -x, y + 0.045, z + 0.2, RED, 0.5, 'r'); };

/** The poles of the map's region, with a plainer one of those there are many of. */
const line = (MAP) => { const all = poles(MAP?.style, MAP?.power?.high, MAP?.power?.towers); return { ...all, ...rough(all, FAR.filter((k) => k in all)) }; };
/** What only some maps have, by their settings. A wet-barrel hydrant goes by the name of the other kind: a map has one or the other. */
const only = (MAP) => ({
	...line(MAP),
	...(MAP?.water?.hydrants === 'wet' ? { hydrant: wetHydrant } : {}),
	...(MAP?.power?.underground ? BURIED : {}),
	...(MAP?.power?.solar ? SOLAR : {}),
	...(MAP?.power?.high ? { ...HIGH_LINE, ...rough(HIGH_LINE, ['pole_steel']) } : {}),
	...(MAP?.water?.zones?.length > 1 ? { water_tank: waterTank, prv_vault: prvVault, pump_station: pumpStation } : {}),
	...(MAP?.water?.reclaimed?.length ? { valve_box_purple: purpleBox, purple_strip: purpleStrip } : {}),
});

/** All that a map of a style may put up. `own` is the style's (styles.mjs); its settings may ask for more. */
export function prefabs(own, MAP) {
	const out = {};
	for (const [name, f] of Object.entries({ ...own, ...COMMON, ...own, ...only(MAP) })) { const k = new P(); f(k); out[name] = k.s; }
	return out;
}
/** Footprints of the houses, for placing them: half width and half depth in metres, and centre shift. */
export const HOUSES = {
	house_cape_a: [6.2, 5.6, 0], house_cape_b: [8.2, 5.6, 2], house_colonial_a: [9.6, 5.8, -3.1], house_colonial_b: [6.6, 5.8, 0], house_colonial_c: [9.6, 5.8, -3.1],
	house_ranch_a: [8.4, 5.2, 0], house_ranch_b: [8.4, 5.2, 0], house_triple_a: [4.8, 9.6, 0], house_triple_b: [4.8, 9.6, 0],
};
