// The banks of a river through a mill city: a paved walk above a granite wall on the side of the mills, with a park and a
// stair down to the water, a gravel trail through the woods on the other side, and banks of stone, brush and reeds.
// A map asks for it with `riverfront` (docs/maps.md). Everything here is drawn from its own numbers and comes after the
// streets and the lots, so that no street, signal or house is anywhere else for it.
//   planRiver  shapes the ground before anything is laid on it
//   draw       the walks, the walls, the park and what grows, once everything else stands
//   ground     the ground of one square, finer along the banks; water: the river in it
import { rng, hash2, noise, add, sub, mul, dist, lerp, clamp, smooth, norm, right } from './util.mjs';
import { faceNormal } from './mesh.mjs';
import { P as Shape } from './prefabs.mjs';

const CROSS = 1.5, SIGHT = 45;               // half the width of a curb ramp, and how far along a street its drivers see it
const UP = [0, 1, 0], STRIP = 2.5, LAMP = 25;
const DIP = 4.35, RAMP = 76;                 // how far a walk goes down to pass under a bridge, and over what length
const GRANITE = [0.27, 0.267, 0.26], IRON = [0.03, 0.032, 0.034];
const OPEN = 90;                             // from the middle of the river: past this the land is as it was

export function planRiver({ MAP, net, width, HALF, STEP, NG, HT, sample }) {
	const F = MAP.riverfront;
	if (!F) return null;
	const { x: riverX, water: WATER, bed: BED } = MAP.river, was = HT.slice(), wasY = (x, z) => sample(was, x, z);

	// ------------------------------------------------------------ the bridges
	const bridges = [];
	for (const e of net.edges) for (let s = 4; s < e.len; s += 4) {
		const a = e.path.at(s - 4), b = e.path.at(s), da = a[0] - riverX(a[1]), db = b[0] - riverX(b[1]);
		if (da * db > 0 || da === db) continue;
		const at = s - 4 + 4 * da / (da - db), p = e.path.at(at);
		bridges.push({ e, s: at, z: p[1], half: Math.max(width(e, at, 1), width(e, at, -1)) + e.sec.verge + e.sec.walk + 0.4 });
	}
	bridges.sort((a, b) => a.z - b.z);
	/** The nearest bridge: how far off its edge is. */
	const off = (z) => bridges.reduce((d, b) => Math.min(d, Math.abs(z - b.z) - b.half), 1e6);

	// ------------------------------------------------------------ the walks
	const named = (n) => { const b = bridges.find((q) => q.e.name === n); if (!b) throw new Error(`riverfront: ${n} does not cross the river`); return b; };
	const [first, last] = F.between.map(named), Z0 = first.z + first.half + 9, Z1 = last.z - last.half - 9;
	// Bridges on the way, which the walks go under.
	const under = bridges.filter((b) => b.z > first.z + 1 && b.z < last.z - 1);
	const core = [named(F.mills[0]).z, named(F.mills[1]).z];
	/** 1 under a bridge and 0 where the ramps to it begin. */
	const dip = (z) => under.reduce((m, b) => Math.max(m, 1 - clamp((Math.abs(z - b.z) - b.half - 3) / RAMP, 0, 1)), 0);
	const eased = (t) => { const k = 0.12; return t < k ? t * t / (2 * k) / (1 - k) : t > 1 - k ? 1 - (1 - t) ** 2 / (2 * k) / (1 - k) : (t - k / 2) / (1 - k); };
	/** How much of a wall there is above the water at z, on the side of the mills: 1 is all of it, less is only the way toward it. */
	const wall = (side, z) => {
		const near = clamp(1 + (dip(z) > 0 ? 40 : 40 - Math.min(...under.map((b) => Math.abs(z - b.z) - b.half - 3 - RAMP))) / 40, 0, 1);
		if (side < 0) return near;
		return Math.max(near, ...F.walls.map(([a, b]) => clamp(1 + Math.min(z - a, b - z) / 40, 0, 1)));
	};
	const mills = (z) => z > core[0] && z < core[1];
	const kept = [new Map(), new Map()];
	/** The walk of one side at z: D to its middle, half its width, its height, and whether a wall holds it. Null where there is none. */
	const walkAt = (side, z) => {
		const K = kept[side > 0 ? 1 : 0], key = Math.round(z * 100);
		let w = K.get(key);
		if (w !== undefined) return w;
		w = null;
		if (z >= Z0 - 6 && z <= Z1 + 6) {
			const t = dip(z), wl = wall(side, z), k = smooth(0, 1, Math.min(1, wl)), wide = side > 0 ? (mills(z) ? 2.25 : 1.7) : 1.5;
			const free = side > 0 ? (mills(z) ? 68.2 : 67) : 67.5 + (z > core[0] ? 3.6 * smooth(core[0], core[0] + 80, z) * (0.4 + noise(z / 85, 4, 71)) : 0);
			w = { D: lerp(lerp(free, 61 + wide, k), 55 + wide, smooth(0, 1, t)), half: wide, y: MAP.river.bank + 0.08 - DIP * eased(t), wall: wl >= 1, dip: t };
		}
		K.set(key, w);
		return w;
	};
	const spot = (side, z, d) => [riverX(z) + side * d, z];

	// ------------------------------------------------------------ the park with its stair
	const stair = { z: F.park.z, half: 7, top: 60.5, foot: 49.7, y0: MAP.river.bank + 0.08, y1: WATER + 0.42 };
	const stairY = (d) => lerp(stair.y1, stair.y0, clamp((d - stair.foot) / (stair.top - stair.foot), 0, 1));

	// ------------------------------------------------------------ the shape of the banks
	const islands = F.islands || [];
	const cove = (side, z) => (noise(z / 64, side * 3.7, 51) - 0.5) * 9 + (noise(z / 21, side * 5.3, 52) - 0.5) * 4.5;
	const shape = (x, z) => {
		const o = x - riverX(z), side = o < 0 ? -1 : 1, d = Math.abs(o), h0 = wasY(x, z);
		if (d > OPEN) return h0;
		const calm = smooth(10, 34, off(z)), w = walkAt(side, z), dd = d + cove(side, z) * calm;
		const lump = calm * smooth(50, 53, dd) * (1 - smooth(61, 65, dd));
		let h = dd < 50 ? lerp(BED, WATER - 0.45, smooth(33, 50, dd)) : dd < 55.5 ? lerp(WATER - 0.45, WATER + 0.75, (dd - 50) / 5.5) : lerp(WATER + 0.75, MAP.river.bank, clamp((dd - 55.5) / 9.5, 0, 1) ** 0.85);
		h += lump * ((noise(x / 4.3, z / 4.3, 53) - 0.5) * 0.9 + (noise(x / 1.9, z / 1.9, 54) - 0.5) * 0.35);
		if (dd > 65) h = Math.max(h, h0);
		if (d > 70) h = lerp(h, h0, smooth(70, 76, d));
		h = lerp(h0, h, calm);
		for (const q of islands) {
			const u = (z - q.z) / q.long, v = (o - q.off) / q.wide, r = Math.hypot(u, v) + (noise(x / 9, z / 9, 57) - 0.5) * 0.5;
			if (r < 1.5) h = Math.max(h, WATER - 1.4 + 3.1 * (1 - smooth(0.2, 1.3, r)) + (noise(x / 3, z / 3, 58) - 0.5) * 0.4);
		}
		if (!w) return h;
		const L = w.y - 0.07, edge = w.D - w.half - 0.45;
		if (w.wall && d < edge + 2.4) {
			// Loose stone at the foot of the wall.
			h = Math.min(h, w.y - 1.3, WATER + 1.15 + (noise(x / 5, z / 7, 55) - 0.35) * 1.3);
			if (side > 0 && Math.abs(z - stair.z) < stair.half + 1.3) h = Math.min(h, stairY(d) - 0.6);
			return h;
		}
		const e = Math.max(0, Math.abs(d - w.D) - w.half - 2.7), land = d > w.D;
		// Up a slope behind a ramp, and down one in front where the bank falls away.
		return clamp(h, L - e * 0.8, L + e * (land ? 0.62 : 0.4));
	};
	for (let j = 0; j < NG; j++) {
		const z = j * STEP - HALF, rx = riverX(z);
		for (let i = Math.max(0, Math.floor((rx - OPEN + HALF) / STEP)); i <= Math.min(NG - 1, Math.ceil((rx + OPEN + HALF) / STEP)); i++) HT[j * NG + i] = shape(i * STEP - HALF, z);
	}

	// ------------------------------------------------------------ the ground as it is drawn: finer by the banks and the ways
	const cells = new Map(), node = (i, j) => shape(i * STEP - HALF, j * STEP - HALF);
	const cellOf = (v) => Math.floor((v + HALF) / STEP + 1e-6);
	const level = (i, j) => {
		const k = j * NG + i, set = cells.get(k);
		if (set) return set;
		const z = (j + 0.5) * STEP - HALF, d = Math.abs((i + 0.5) * STEP - HALF - riverX(z));
		return (d > 43 && d < 82) || islands.some((q) => Math.abs(z - q.z) < q.long * 1.4 && d < 40) ? 2 : 1;
	};
	let landY;
	/** How much higher the ground is drawn than its grid of corners says, at a place of cell (i, j). */
	const extra = (x, z, i, j) => {
		const u = (x + HALF) / STEP - i, v = (z + HALF) / STEP - j;
		return shape(x, z) - lerp(lerp(node(i, j), node(i + 1, j), u), lerp(node(i, j + 1), node(i + 1, j + 1), u), v);
	};
	/** The height of a corner of the fine pieces. On the side of a coarser cell it keeps to that one's edge. */
	const corner = (x, z, i, j, n) => {
		const u = Math.round(((x + HALF) / STEP - i) * n), v = Math.round(((z + HALF) / STEP - j) * n), ends = (k) => k === 0 || k === n;
		if (ends(u) && ends(v)) return landY(x, z);
		const at = (a, b) => { const X = (i + a / n) * STEP - HALF, Z = (j + b / n) * STEP - HALF; return landY(X, Z) + extra(X, Z, i, j); };
		const m = ends(u) ? Math.min(n, level(u ? i + 1 : i - 1, j)) : ends(v) ? Math.min(n, level(i, v ? j + 1 : j - 1)) : n, g = n / m;
		if (m === n) return at(u, v);
		const w = ends(u) ? v : u, lo = Math.floor(w / g) * g, t = (w - lo) / g, on = (k) => { const X = ends(u) ? x : (i + k / n) * STEP - HALF, Z = ends(u) ? (j + k / n) * STEP - HALF : z; return k === 0 || k === n ? landY(X, Z) : landY(X, Z) + extra(X, Z, i, j); };
		return t < 1e-6 ? on(lo) : lerp(on(lo), on(lo + g), t);
	};
	/** The ground as it is drawn. */
	const groundY = (x, z) => {
		const i = cellOf(x), j = cellOf(z), n = level(i, j);
		if (n === 1) return landY(x, z);
		const u = ((x + HALF) / STEP - i) * n, v = ((z + HALF) / STEP - j) * n, a = Math.min(n - 1, Math.floor(u)), b = Math.min(n - 1, Math.floor(v)), s = u - a, t = v - b;
		const c = (p, q) => corner((i + (a + p) / n) * STEP - HALF, (j + (b + q) / n) * STEP - HALF, i, j, n);
		return s > t ? c(0, 0) + (c(1, 0) - c(0, 0)) * s + (c(1, 1) - c(1, 0)) * t : c(0, 0) + (c(1, 1) - c(0, 1)) * s + (c(0, 1) - c(0, 0)) * t;
	};

	// ------------------------------------------------------------ what lies on it
	const ways = [];                           // {kind, half, pts: [x, y, z]}
	const filed = new Map(), G = 10, cell = (v) => Math.floor(v / G);
	const file = (w) => w.pts.forEach((p, i) => { if (i) { const q = w.pts[i - 1]; for (let a = cell(Math.min(p[0], q[0]) - 8); a <= cell(Math.max(p[0], q[0]) + 8); a++) for (let b = cell(Math.min(p[2], q[2]) - 8); b <= cell(Math.max(p[2], q[2]) + 8); b++) { const k = `${a},${b}`; if (!filed.has(k)) filed.set(k, []); filed.get(k).push([q, p, w.half]); } } });
	const pads = [];                           // paved places: {at, hx, hz}
	/** From the edge of the nearest way or paved place; 8 and more is all the same. */
	const toWay = (x, z) => {
		let d = 8;
		for (const [a, b, half] of filed.get(`${cell(x)},${cell(z)}`) || []) {
			const ux = b[0] - a[0], uz = b[2] - a[2], t = clamp(((x - a[0]) * ux + (z - a[2]) * uz) / (ux * ux + uz * uz || 1), 0, 1);
			d = Math.min(d, Math.hypot(x - a[0] - ux * t, z - a[2] - uz * t) - half);
		}
		for (const q of pads) d = Math.min(d, Math.hypot(Math.max(0, Math.abs(x - q.at[0]) - q.hx), Math.max(0, Math.abs(z - q.at[1]) - q.hz)));
		return d;
	};
	const fine = (x, z, r = 1.5, n = 4) => { for (let i = cellOf(x - r); i <= cellOf(x + r); i++) for (let j = cellOf(z - r); j <= cellOf(z + r); j++) cells.set(j * NG + i, n); };
	const millLine = (z) => (F.front ? F.front(z) - riverX(z) : 0);
	/** Woods along the river: 1 deep in them, 0 in the open. */
	const woods = (x, z) => {
		const o = x - riverX(z), d = Math.abs(o);
		if (d < 50 || d > 330) return 0;
		if (o > 0 && mills(z)) return 0;
		const far = o < 0 && z > core[0] - 60 && z < core[1] + 60 ? 112 + 120 * noise(z / 170, 2, 61) : 92 + 30 * noise(z / 90, 6 + Math.sign(o), 61);
		const glade = noise(x / 46, z / 60, 62);
		return (1 - smooth(far - 14, far + 10, d)) * (1 - smooth(0.66, 0.74, glade));
	};
	const groves = (x, z) => { const o = x - riverX(z), d = Math.abs(o); return d < 60 ? 0 : smooth(0.6, 0.68, noise(x / 52, z / 52, 63)) * (o < 0 ? (d < 470 ? 1 : 0) : d < millLine(z) - 78 ? 0.8 : 0); };
	let taken = () => false;                   // whether a building, a lot or a street has the place
	/** The two numbers of the ground there, or what they were. */
	const soil = (x, z, old) => {
		const o = x - riverX(z), d = Math.abs(o);
		if (d > 480) return old;
		const h = d < 76 ? shape(x, z) : 99;
		let [wood, yard] = old;
		if (o > 0 && mills(z)) yard *= smooth(millLine(z) - 34, millLine(z) - 20, o);
		if (taken(x, z)) yard = Math.max(yard, 0.6);
		wood = Math.max(wood, woods(x, z) * (0.45 + 0.6 * noise(x / 11, z / 11, 65)), groves(x, z) * 0.5);
		if (d < 72) {
			// Silt and stones by the water, leaves on the bank.
			const w = walkAt(o < 0 ? -1 : 1, z), foot = w?.wall && d < w.D - w.half;
			wood = Math.max(wood, (0.2 + 0.6 * smooth(0.35, 0.65, noise(x / 13, z / 13, 60))) * smooth(WATER + 0.6, WATER + 2, h) * (1 - smooth(45.6, 46.3, h)));
			// Broken stone at the foot of a wall, weeds in it.
			if (foot) yard = Math.max(yard, smooth(0.3, 0.55, noise(x / 6, z / 6, 64)));
			else if (w?.wall && d < w.D + w.half) yard = 1;
			const mud = 1 - smooth(WATER + 0.35, WATER + 1.1, h + (noise(x / 3, z / 3, 59) - 0.5) * 0.6);
			yard = Math.max(yard, mud * 0.85);
			wood *= 1 - mud * 0.6;
		}
		const e = toWay(x, z);
		if (e < 1.5) { const worn = 1 - smooth(0.15, 1.3, e); yard = Math.max(yard, worn); wood *= 1 - worn; }
		return [clamp(wood, 0, 1), clamp(yard, 0, 1)];
	};

	const R = rng(F.seed || 90125), lamps = [], crosses = [];
	const G0 = { crosses, riverX, WATER, HALF, STEP, bridges, under, walkAt, spot, stair, stairY, mills, Z0, Z1, shape, groundY, soil, toWay, ways, pads, file, fine, woods, groves, level, corner, R, lamps, core, millLine, islands, off, F, first, last };
	return {
		...G0,
		/** The curb is let down where the drive of the park's parking comes out: the street there keeps its numbers. */
		drops: (drops) => {
			const at = F.park.drive;
			let best = null;
			for (const e of net.edges) for (let s = 14; s < e.len - 14; s += 1) { const q = dist(e.path.at(s), at); if (!best || q < best.q) best = { q, e, s }; }
			if (!best || best.q > 30) throw new Error('riverfront: no street by the drive of the park');
			const { e, s } = best, p = e.path.at(s), side = dot2(right(e.path.dir(s)), sub([riverX(p[1]), p[1]], p)) > 0 ? 1 : -1;
			G0.drive = { e, s, side, hw: 3 };
			const drop = (e, side, s, hw) => { if (!drops.has(e.id)) drops.set(e.id, []); drops.get(e.id).push([side, s - hw, s + hw]); };
			drop(e, side, s, 3);
			// Where a way comes to a street, both curbs are let down, one across from the other.
			for (const p of F.crossings || []) {
				let b = null;
				for (const e of net.edges) for (let s = 8; s < e.len - 8; s += 0.25) { const q = dist(e.path.at(s), p); if (!b || q < b.q) b = { q, e, s }; }
				if (!b || b.q > 3) throw new Error(`riverfront: no street at the crossing ${p}`);
				for (const side of [1, -1]) drop(b.e, side, b.s, CROSS);
				const c = b.e.path.at(b.s);
				crosses.push({ e: b.e, s: b.s, p: c, d: b.e.path.dir(b.s), half: Math.max(width(b.e, b.s, 1), width(b.e, b.s, -1)) });
			}
		},
		ready: (y, isTaken) => { landY = y; taken = isTaken; },
		draw: (ctx) => draw({ ...G0, ...ctx, landY }),
		/** The fine pieces of a square's ground, cell by cell; false for a cell that is left to the plain grid. */
		cell: (x0, z0, S, hard, dirt) => {
			const i = cellOf(x0 + 0.01), j = cellOf(z0 + 0.01), n = level(i, j);
			if (n === 1) return false;
			const ids = [], ps = [];
			for (let b = 0; b <= n; b++) for (let a = 0; a <= n; a++) {
				const x = (i + a / n) * STEP - HALF, z = (j + b / n) * STEP - HALF, p = [x, corner(x, z, i, j, n), z], h = STEP / n, N = [groundSlope(x - h, z) - groundSlope(x + h, z), 2 * h, groundSlope(x, z - h) - groundSlope(x, z + h)], l = Math.hypot(...N);
				ps.push(p);
				ids.push(S.vert(p, N.map((v) => v / l), [x, z], dirt(x, z)));
			}
			for (let b = 0; b < n; b++) for (let a = 0; a < n; a++) {
				const k = b * (n + 1) + a, q = [k, k + 1, k + n + 2, k + n + 1];
				S.tri(ids[q[0]], ids[q[1]], ids[q[2]]); S.tri(ids[q[0]], ids[q[2]], ids[q[3]]);
				hard(ps[q[0]], ps[q[1]], ps[q[2]]); hard(ps[q[0]], ps[q[2]], ps[q[3]]);
			}
			return true;
		},
		/** The river in one square: uv = metres from its middle, and how deep; uv2 = white water, and how the river leans (river.gdshader). */
		water: (x0, z0, size, kit, far) => {
			const S = kit.get('river'), dz = far ? 25 : 5, os = far ? [-62, -50, -30, 0, 30, 50, 62] : [-64, -60, -57, -54, -51, -48, -44, -38, -28, -14, 0, 14, 28, 38, 44, 48, 51, 54, 57, 60, 64];
			// A square draws the strips whose middle is in it; the river runs down the map, so its rows meet at the edges.
			let prev = null;
			for (let z = z0; z <= z0 + size + 0.01; z += dz) {
				const row = os.map((o) => { const x = riverX(z) + o; return [x, WATER, z, o, clamp(WATER - (Math.abs(o) > 45 || islands.some((q) => Math.abs(z - q.z) < q.long * 1.5) ? shape(x, z) : BED), -1, 5), white(o, z), (riverX(z + 1) - riverX(z - 1)) / 2 + (z > core[0] && z < Z1 ? 10 : 0)]; });
				if (prev) for (let i = 0; i < os.length - 1; i++) {
					const q = [prev[i], prev[i + 1], row[i + 1], row[i]], mid = (q[0][0] + q[1][0] + q[2][0] + q[3][0]) / 4;
					if (mid < x0 || mid >= x0 + size || q.every((v) => v[4] < -0.6)) continue;
					const k = q.map((v) => S.vert([v[0], v[1], v[2]], UP, [v[3], v[4]], [v[5], v[6]]));
					S.tri(k[0], k[1], k[2]); S.tri(k[0], k[2], k[3]);
				}
				prev = row;
			}
		},
		crosses,
		/** Whether a curb ramp to a way is at this place on a street: the verge is paved there. */
		ramped: (e, s) => crosses.some((x) => x.e === e && Math.abs(x.s - s) < CROSS + 0.05),
		/** Whether a walk along the river passes here: no pier of a bridge may stand there. */
		walked: (p) => { const o = p[0] - riverX(p[1]), w = walkAt(o < 0 ? -1 : 1, p[1]); return !!w && Math.abs(Math.abs(o) - w.D) < w.half + 1.6; },
		touches: (x0, z0, size) => { for (let z = z0; z <= z0 + size; z += 20) if (riverX(z) + 66 > x0 && riverX(z) - 66 < x0 + size) return true; return false; },
		/** The lamps of the walk, behind those of the streets, whose numbers stay. No street has them: nobody is sent to them. */
		lights: (grid) => {
			const tx = grid.data.tx;
			for (const l of lamps) {
				let t = 0, best = 1e9;
				for (let i = 0; i < tx.length; i += 11) { const q = Math.hypot(tx[i] - l.p[0], tx[i + 2] - l.p[1]); if (q < best) { best = q; t = i / 11; } }
				grid.data.lights.push(r2(l.p[0]), r2(l.y + 3.5), r2(l.p[1]), r3(l.f[0]), r3(l.f[1]), 2, 5, t, -1, r2(l.y));
			}
		},
		data: () => ({ walks: ways.map((w) => ({ kind: w.kind, w: r2(w.half * 2), pts: w.pts.filter((_, i) => i % 2 === 0 || i === w.pts.length - 1).flatMap((p) => p.map(r2)) })), park: [r2(spot(1, stair.z, 90)[0]), r2(stair.z)], crossings: crosses.map((x) => ({ e: x.e.id, street: x.e.name, s: r2(x.s), p: x.p.map(r2), d: x.d.map(r3), half: r2(x.half) })) }),
		paint: (stroke) => { for (const w of ways) for (const p of w.pts) stroke([p[0], p[2]], 5, w.kind === 'gravel' ? [196, 178, 140] : [226, 214, 196]); },
	};
	function groundSlope(x, z) { return shape(x, z) - bi(x, z) + landY(x, z); }
	function bi(x, z) { const i = cellOf(x), j = cellOf(z), u = (x + HALF) / STEP - i, v = (z + HALF) / STEP - j; return lerp(lerp(node(i, j), node(i + 1, j), u), lerp(node(i, j + 1), node(i + 1, j + 1), u), v); }
	/** Where the river runs over stones. */
	function white(o, z) { return Math.max(0, ...(F.rapids || []).map((q) => (1 - smooth(q.long * 0.6, q.long, Math.abs(z - q.z))) * (0.55 + 0.45 * noise(o / 9, z / 9, 66)))); }
}
const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000, dot2 = (a, b) => a[0] * b[0] + a[1] * b[1];

// ================================================================ what is built and planted there
function draw(c) {
	const { crosses, riverX, WATER, HALF, walkAt, spot, stair, stairY, mills, Z0, Z1, groundY, toWay, ways, pads, file, fine, woods, groves, R, lamps, core, millLine, islands, off, F, first, last, under, shape } = c;
	const { net, width, chunkAt, solid, landY, roadY, occ, oi, NO, stamp, log, rail, cars, paint, chunks, isBridge, holes, stAt, profile, KERB } = c;
	const V = (p, y) => [p[0], y, p[1]];
	/** The strip beside a street from which its drivers have to see who waits at a crossing: nothing grows or stands in it. */
	const seen = (p) => crosses.some((x) => { const v = sub(p, x.p); return Math.abs(dot2(v, x.d)) < SIGHT && Math.abs(dot2(v, right(x.d))) < x.half + 5.5; });
	/** Stones under a bridge lie below its pavement, not on it: the check against the curbs, which looks from above, is not asked. */
	const put = (name, p, y, f, s = 1, col = [1, 1, 1], ...more) => {
		if (/^(tree_|river_shrub|river_table|bench|bin)/.test(name) && seen(p)) return;
		if (off(p[1]) > 1 || Math.abs(p[0] - riverX(p[1])) > 64 || !name.startsWith('river_rock')) return c.put(name, p, y, f, s, col, ...more);
		const [a, b, d] = Array.isArray(s) ? s : [s, s, s];
		(chunkAt(p).inst[name] ||= []).push(-f[1] * a, 0, -f[0] * d, p[0], 0, b, 0, y, f[0] * a, 0, -f[1] * d, p[1], ...col, 1);
	};
	/** A flat piece that looks along `n`, whichever way round its corners come. */
	const face = (mat, k, n, u2, uv = k.map((v) => [v[0], v[2]]), hard = true) => {
		const m = faceNormal(...k), flip = m[0] * n[0] + m[1] * n[1] + m[2] * n[2] < 0, q = flip ? [k[3], k[2], k[1], k[0]] : k, w = flip ? [uv[3], uv[2], uv[1], uv[0]] : uv;
		const C = chunkAt([(k[0][0] + k[2][0]) / 2, (k[0][2] + k[2][2]) / 2]);
		C.kit.get(mat).quad(q[0], q[1], q[2], q[3], w, u2, n);
		if (hard) { solid(C, q[0], q[1], q[2]); solid(C, q[0], q[2], q[3]); }
	};
	const slab = (k, n, hard = true) => flat(k, n, GRANITE.map((v) => v * 1.12), 0.85, hard);
	const flat = (k, n, col, rough = 0.9, hard = false) => face('stone', k, n, [col[2], rough], Array(4).fill([col[0], col[1]]), hard);
	const LOOKS = { paved: ['concrete', [0.05, 0]], path: ['concrete', [0.28, 0]], asphalt: ['asphalt', [0.72, 0]], gravel: ['ground', [0, 1]], granite: ['stone', [0.3, 0.85]] };

	// ------------------------------------------------------------ the two walks along the water
	const TAG = (side, z) => side < 0 ? 'gravel' : mills(z) ? 'paved' : 'asphalt';
	for (const side of [1, -1]) {
		let run = null;
		for (let z = Math.ceil(Z0 / STRIP) * STRIP; z <= Z1; z += STRIP) {
			const w = walkAt(side, z), kind = TAG(side, z), p = V(spot(side, z, w.D), w.y);
			if (!run || run.kind !== kind) { if (run) run.pts.push(p); ways.push(run = { kind, half: w.half, side, pts: [] }); }
			run.pts.push(p);
		}
	}
	ways.forEach(file);
	for (const w of ways) for (const p of w.pts) fine(p[0], p[2], w.half + 1.3);
	/** Edging stones along one side of a way, where the land beside it lies lower than what it is laid on. */
	const edging = (p, q, n) => {
		const low = Math.min(...[0, 0.5, 1].flatMap((t) => [0.05, 0.3].map((o) => groundY(lerp(p[0], q[0], t) + n[0] * o, lerp(p[2], q[2], t) + n[1] * o))));
		if (Math.min(p[1], q[1]) - low < 0.15 && Math.max(p[1], q[1]) - low < 0.2) return;
		flat([p, q, [q[0], low - 0.3, q[2]], [p[0], low - 0.3, p[2]]], [n[0], 0, n[1]], GRANITE.map((v) => v * 0.85), 0.95, true);
	};
	const row = (side, z, w, a, b, y) => [V(spot(side, z, a), y), V(spot(side, z, b), y)];
	const wallTop = (w) => w.D - w.half - 0.45;
	const inStair = (side, z) => side > 0 && Math.abs(z - stair.z) < stair.half + 0.1;
	for (const side of [1, -1]) for (let z = Math.ceil(Z0 / STRIP) * STRIP; z < Z1 - STRIP + 0.01; z += STRIP) {
		const a = walkAt(side, z), b = walkAt(side, z + STRIP), z1 = z + STRIP, kind = TAG(side, z), [mat, u2] = LOOKS[a.wall && side < 0 ? 'path' : kind];
		const A = row(side, z, a, a.D - a.half, a.D + a.half, a.y), B = row(side, z1, b, b.D - b.half, b.D + b.half, b.y);
		face(mat, [A[0], A[1], B[1], B[0]], UP, u2);
		edging(A[1], B[1], [side, 0]);
		if (!(a.wall && b.wall)) edging(A[0], B[0], [-side, 0]);
		const walled = a.wall && b.wall, before = walkAt(side, z - STRIP)?.wall, after = walkAt(side, z1 + STRIP)?.wall;
		if (!walled) continue;
		// The wall: a coping on top, and courses of cut granite down to the stones at its foot.
		const Ta = wallTop(a), Tb = wallTop(b), out = 0.07;
		const ca = row(side, z, a, Ta - out, a.D - a.half + 0.06, a.y + 0.012), cb = row(side, z1, b, Tb - out, b.D - b.half + 0.06, b.y + 0.012), n = [-side, 0, 0];
		slab([ca[0], ca[1], cb[1], cb[0]], UP);
		if (inStair(side, z + STRIP / 2)) continue;
		flat([ca[0], cb[0], [cb[0][0], cb[0][1] - 0.22, cb[0][2]], [ca[0][0], ca[0][1] - 0.22, ca[0][2]]], n, GRANITE.map((v) => v * 1.08));
		const foot = (zz, T) => Math.min(shape(...spot(side, zz, T - 0.5)), shape(...spot(side, zz, T)), shape(...spot(side, zz, T - 2))) - 0.5, bottom = Math.min(foot(z, Ta), foot(z1, Tb), foot(z + STRIP / 2, (Ta + Tb) / 2));
		const pa = spot(side, z, Ta), pb = spot(side, z1, Tb), H = 0.55, top = Math.min(a.y, b.y) - 0.19;
		// Its courses are level; the one under the coping takes up the slope of a ramp.
		const rows = Math.ceil((top - bottom) / H), y0 = Math.floor(top / H) * H;
		if (Math.max(a.y, b.y) - 0.19 > y0) flat([V(pa, a.y - 0.19), V(pb, b.y - 0.19), V(pb, y0), V(pa, y0)], n, GRANITE.map((v) => v * 0.86));
		for (let r = 0; r <= rows; r++) {
			const y = y0 - r * H, id = Math.round(y / H), shift = (id % 2) * STRIP * 0.5, cut = shift ? 0.5 : 1;
			if (y < bottom) break;
			for (const [t0, t1, q] of cut < 1 ? [[0, 0.5, 0], [0.5, 1, 1]] : [[0, 1, 0]]) {
				const h = 0.74 + 0.42 * hash2(Math.round(z / STRIP) + q, id, side + 5), warm = hash2(Math.round(z / STRIP) + q, id, side + 9), damp = lerp(0.55, 1, smooth(WATER + 0.1, WATER + 1.4, y)), col = [GRANITE[0] * h * (1 + warm * 0.07) * damp, GRANITE[1] * h * damp, GRANITE[2] * h * (1.03 - warm * 0.1) * damp];
				const at = (t) => [lerp(pa[0], pb[0], t) - side * -0.0 - side * (h - 0.95) * 0.05, lerp(z, z1, t)], g = 0.012;
				flat([V(at(t0 + g), y - 0.012), V(at(t1 - g), y - 0.012), V(at(t1 - g), y - H + 0.012), V(at(t0 + g), y - H + 0.012)], n, col, 0.95);
			}
		}
		// Joints: dark behind the blocks. This is also what stops whoever is down there.
		const back = (p) => [p[0] + side * 0.05, p[1]];
		flat([V(back(pa), a.y - 0.05), V(back(pb), b.y - 0.05), V(back(pb), bottom), V(back(pa), bottom)], n, GRANITE.map((v) => v * 0.33), 0.95, true);
		// Where a wall begins or ends it turns into the bank.
		for (const [is, zz, w, dir] of [[!before, z, a, -1], [!after, z1, b, 1]]) if (is) {
			const p = spot(side, zz, wallTop(w)), q = spot(side, zz, w.D + w.half), y1 = Math.min(bottom, shape(q[0], q[1]) - 0.6);
			flat([V(p, w.y - 0.01), V(q, w.y - 0.01), V(q, y1), V(p, y1)], [0, 0, dir], GRANITE.map((v) => v * 0.8), 0.95, true);
		}
		railing(side, z, a, b);
	}
	/** A length of railing on the coping, leaning with a ramp. */
	function railing(side, z, a, b) {
		const p = spot(side, z, wallTop(a) + 0.2), q = spot(side, z + STRIP, wallTop(b) + 0.2);
		fence(p, q, a.y + 0.03, b.y + 0.03);
	}
	function fence(p, q, y0, y1) {
		const C = chunkAt(p), L = dist(p, q), d = norm(sub(q, p)), k = L / STRIP;
		// Columns: along the rail, up, across it. A shear takes it up a slope.
		(C.inst.river_rail ||= []).push(d[0] * k, 0, -d[1], p[0], (y1 - y0) / STRIP, 1, 0, y0, d[1] * k, 0, d[0], p[1], 1, 1, 1, 1);
		const m = mul(add(p, q), 0.5);
		C.boxes.push(m[0], (y0 + y1) / 2 + 0.55, m[1], L / 2, 0.55 + Math.abs(y1 - y0) / 2, 0.06, Math.atan2(-d[1], d[0]));
	}

	// ------------------------------------------------------------ the stair down to the water
	{
		const { z, half, top, foot, y0, y1 } = stair, n = 36, rise = (y0 - y1) / n, tread = (top - foot) / n, at = (u, d) => spot(1, z + u, d);
		// Set square to the walk, which hardly bends over its width.
		const X = (d) => riverX(z) + d, P = (u, d, y) => [X(d), y, z + u];
		const steps = (u0, u1, every) => {
			for (let i = 0; i < n; i += every) {
				const y = y0 - i * rise, d1 = top + 0.5 * (i ? 0 : 1) - i * tread, d0 = top - (i + every) * tread, yy = y - every * rise, shade = 0.9 + 0.14 * hash2(i, Math.round(u0 * 3), 8);
				slab([P(u0, d0, yy), P(u1, d0, yy), P(u1, d1 - (i ? 0 : 0.5), yy), P(u0, d1 - (i ? 0 : 0.5), yy)], UP, false);
				flat([P(u0, top - i * tread, y), P(u1, top - i * tread, y), P(u1, top - i * tread, yy), P(u0, top - i * tread, yy)], [-1, 0, 0], GRANITE.map((v) => v * 0.72 * shade));
			}
		};
		steps(-2.6, 2.6, 1); steps(-half, -3, 3); steps(3, half, 3);
		// Underfoot it is a slope.
		const C = chunkAt(at(0, 55)), k = [P(-half, foot, y1 + 0.02), P(half, foot, y1 + 0.02), P(half, top, y0 + 0.02), P(-half, top, y0 + 0.02)];
		solid(C, k[0], k[3], k[2]); solid(C, k[0], k[2], k[1]);
		const kit = new Shape(), G = GRANITE;
		// Low walls between and beside, following the steps, with a rail on those in the middle.
		for (const [u, w, h, iron] of [[-half - 0.3, 0.3, 0.5, true], [half + 0.3, 0.3, 0.5, true], [-2.8, 0.2, 0.12, true], [2.8, 0.2, 0.12, true]]) {
			const a = P(u, top + 0.02, y0 + h), b = P(u, foot, y1 + h);
			for (const sd of [-1, 1]) flat([[a[0], a[1], a[2] + sd * w], [b[0], b[1], b[2] + sd * w], [b[0], WATER - 1, b[2] + sd * w], [a[0], Math.min(a[1] - 1, 44), a[2] + sd * w]], [0, 0, sd], G.map((v) => v * 0.78), 0.95, h > 0.2);
			slab([[a[0], a[1], a[2] - w], [a[0], a[1], a[2] + w], [b[0], b[1], b[2] + w], [b[0], b[1], b[2] - w]], norm3([-(y0 - y1), top - foot, 0]), h > 0.2);
			flat([[b[0], b[1], b[2] - w], [b[0], b[1], b[2] + w], [b[0], y1 - 0.4, b[2] + w], [b[0], y1 - 0.4, b[2] - w]], [-1, 0, 0], G.map((v) => v * 0.8), 0.95);
			if (iron) { kit.tube([[a[0] - X(foot), a[1] + 0.95, a[2] - z], [b[0] - X(foot), b[1] + 0.95, b[2] - z]], 0.03, IRON, 0.4, 6); for (let i = 0; i <= 5; i++) { const t = i / 5; kit.tube([[lerp(a[0], b[0], t) - X(foot), lerp(a[1], b[1], t), a[2] - z], [lerp(a[0], b[0], t) - X(foot), lerp(a[1], b[1], t) + 0.95, a[2] - z]], 0.022, IRON, 0.4, 5); } }
		}
		// The landing by the water, a step above it.
		const d0 = foot - 5, w = half + 3.5;
		for (let u = -w; u < w - 0.1; u += w / 4) slab([P(u, d0, y1), P(u + w / 4, d0, y1), P(u + w / 4, foot + 0.05, y1), P(u, foot + 0.05, y1)], UP);
		for (let u = -w; u < w - 0.1; u += w / 4) flat([P(u + 0.01, d0, y1), P(u + w / 4 - 0.01, d0, y1), P(u + w / 4 - 0.01, d0, WATER - 2), P(u + 0.01, d0, WATER - 2)], [-1, 0, 0], G.map((v) => v * (0.62 + 0.15 * hash2(Math.round(u * 4), 2, 3))), 0.9, true);
		for (const sd of [-1, 1]) flat([P(sd * w, d0, y1), P(sd * w, foot + 3, y1), P(sd * w, foot + 3, WATER - 2), P(sd * w, d0, WATER - 2)], [0, 0, sd], G.map((v) => v * 0.66), 0.9, true);
		for (const sd of [-1, 1]) slab([P(sd * (half + 0.55), foot, y1), P(sd * w, foot, y1), P(sd * w, foot + 3, y1), P(sd * (half + 0.55), foot + 3, y1)], UP);
		for (let u = -w + 1; u <= w - 1 + 0.01; u += (w - 1) / 3) { kit.tube([[-4.6, y1 - 0.05, u], [-4.6, y1 + 0.55, u], [-4.6, y1 + 0.62, u]], [0.13, 0.11, 0.15], IRON, 0.5, 9); }
		stamp(chunkAt(at(0, foot)).kit, kit, [X(foot), z], 0, [0, -1]);
		pads.push({ at: [X(55), z], hx: 8, hz: half + 1 });
	}

	// ------------------------------------------------------------ ways between the walk and the streets
	const free = (p, r = 1.9) => { for (let j = oi(p[1] - r); j <= oi(p[1] + r); j++) for (let i = oi(p[0] - r); i <= oi(p[0] + r); i++) if (i < 0 || j < 0 || i >= NO || j >= NO || occ[j * NO + i]) return false; return true; };
	/** The same for houses and lots alone: the bank itself is taken for the river. */
	const shafts = holes.map((h) => [Math.min(...h.map((q) => q[0])), Math.min(...h.map((q) => q[1])), Math.max(...h.map((q) => q[0])), Math.max(...h.map((q) => q[1]))]);
	const unbuilt = (p, r) => { if (shafts.some((q) => p[0] > q[0] - 4 && p[0] < q[2] + 4 && p[1] > q[1] - 4 && p[1] < q[3] + 4)) return false; for (let j = oi(p[1] - r); j <= oi(p[1] + r); j++) for (let i = oi(p[0] - r); i <= oi(p[0] + r); i++) if (occ[j * NO + i] === 2) return false; return true; };
	const things = (p, r) => { for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) { const C = chunkAt([p[0] + i * r, p[1] + j * r]); for (const [k, l] of Object.entries(C.inst)) if (!k.startsWith('tree_') && !k.startsWith('river_')) for (let q = 0; q < l.length; q += 16) if (Math.hypot(l[q + 3] - p[0], l[q + 11] - p[1]) < r) return k; for (const s of C.sigs || []) if (dist(s, p) < r) return 'a post'; } return false; };
	/** What a way is laid on. Beside the walks along the river that is their own edge: behind a wall the land under them is lower. */
	const bedAt = (x, z) => { const o = x - riverX(z), w = walkAt(o < 0 ? -1 : 1, z), g = groundY(x, z); return w && Math.abs(Math.abs(o) - w.D) < w.half + 1.6 ? Math.max(g, w.y - 0.07) : g; };
	/** The strip a street has behind its sidewalk, down to the land, as it is drawn: how high it is at p, and how far across it p is. */
	const apron = ([e, s0, side], p) => {
		let s = s0, d = [1, 0];
		for (let k = 0; k < 2; k++) { d = e.path.dir(s); const a = e.path.at(s); s = clamp(s + (p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1], e.st[0].s, e.st[e.st.length - 1].s); }
		const i = Math.max(1, e.st.findIndex((q) => q.s >= s - 1e-6)), a = e.st[i - 1], b = e.st[i], t = clamp((s - a.s) / (b.s - a.s || 1), 0, 1), A = profile(e, a, side, true), B = profile(e, b, side, true);
		const m = (k) => A[k].map((v, n) => lerp(v, B[k][n], t)), x = m('x'), f = m('f'), u = ((p[0] - x[0]) * (f[0] - x[0]) + (p[1] - x[2]) * (f[2] - x[2])) / ((f[0] - x[0]) ** 2 + (f[2] - x[2]) ** 2);
		// It is drawn as two triangles, and by a bridge it is twisted: which of them p is in counts.
		const c = clamp(u, 0, 1), [ax, af, bx, bf] = [A.x[1], A.f[1], B.x[1], B.f[1]];
		if (side > 0) return [c > t ? ax + c * (af - ax) + t * (bf - af) : ax + t * (bx - ax) + c * (bf - bx), u];
		return [c + t < 1 ? ax + t * (bx - ax) + c * (af - ax) : bf + (1 - t) * (af - bf) + (1 - c) * (bx - bf), u];
	};
	const lay = (kind, half, line, from = null) => {
		// Every 2.5 m, over the ground. From a street (its number, how far along it, the side) it goes out level with the sidewalk.
		const pts = [], ls = [0];
		for (let i = 1; i < line.length; i++) ls.push(ls[i - 1] + dist(line[i], line[i - 1]));
		const L = ls[ls.length - 1], near = from ? Math.min(9, L / 2) : 0, n0 = Math.round(near / 0.9), n = n0 + Math.max(1, Math.round((L - near) / 2.5)), far = (i) => (i <= n0 ? near * i / (n0 || 1) : near + (L - near) * (i - n0) / (n - n0)), at = (s) => { let i = 1; while (i < ls.length - 1 && ls[i] < s) i++; const t = clamp((s - ls[i - 1]) / (ls[i] - ls[i - 1] || 1), 0, 1); return [lerp(line[i - 1][0], line[i][0], t), lerp(line[i - 1][1], line[i][1], t)]; };
		const w = { kind, half, pts: [] };
		for (let i = 0; i <= n; i++) { const p = at(far(i)); pts.push(p); fine(p[0], p[1], half + 1.6); w.pts.push([p[0], 0, p[1]]); }
		file(w);
		const [mat, u2] = LOOKS[kind], town = from && ['downtown', 'mill'].includes(from[0].district), over = [], cols = from ? [-1, -0.5, 0, 0.5, 1] : [-1, 0, 1], last = cols.length - 1, rows = pts.map((p, i) => {
			const d = norm(sub(pts[Math.min(n, i + 1)], pts[Math.max(0, i - 1)])), r = right(d);
			over.push([]);
			return cols.map((k, c) => {
				const q = add(p, mul(r, k * half)), g = bedAt(q[0], q[1]) + 0.05;
				if (!from || i > n0) return V(q, g);
				// On paving it is one with it; on grass it comes up a little on the way.
				const [y, u] = apron(from, q), up = y + lerp(0.012, 0.04, town ? smooth(0.75, 1, u) : smooth(0.05, 0.6, u));
				if (u < 1 && up >= g) over[i][c] = y;
				return V(q, u < 1 ? Math.max(up, g) : g);
			});
		});
		// The strip bends along lines of its own: where one would come through between the corners, they go up.
		if (from) for (let again = 0; again < 5; again++) for (let i = 1; i <= n0; i++) for (let k = 0; k < last; k++) {
			const [a, b, c, d] = [rows[i - 1][k], rows[i - 1][k + 1], rows[i][k + 1], rows[i][k]];
			let short = 0;
			for (const t of [0.1, 0.35, 0.65, 0.9]) for (const o of [0.02, 0.35, 0.65, 0.98]) {
				const m = [0, 1, 2].map((v) => lerp(lerp(a[v], b[v], o), lerp(d[v], c[v], o), t)), [y, u] = apron(from, [m[0], m[2]]);
				if (u < 1) short = Math.max(short, y + 0.008 - m[1]);
			}
			if (again === 4 && short > 0.006) throw new Error(`riverfront: the strip beside ${from[0].name} comes ${short.toFixed(3)} m through the way at ${a.map((v) => v.toFixed(1))}`);
			if (short > 0) for (const v of [a, b, c, d]) v[1] += short;
		}
		rows.forEach((q, i) => {
			w.pts[i][1] = q[last / 2][1];
			if (!i) return;
			for (let k = 0; k < last; k++) face(mat, [rows[i - 1][k], rows[i - 1][k + 1], q[k + 1], q[k]], UP, u2);
			const d = norm(sub(pts[i], pts[i - 1])), e = right(d);
			for (const [k, m] of [[0, mul(e, -1)], [last, e]]) {
				const a = rows[i - 1][k], b = q[k], ya = over[i - 1][k], yb = over[i][k];
				if (ya === undefined && yb === undefined) edging(a, b, m);
				// Beside the sidewalk it lies on what the street has there: its own thickness is all there is to see.
				else if (Math.max(a[1] - (ya ?? a[1]), b[1] - (yb ?? b[1])) > 0.016) face(mat, [a, b, [b[0], (yb ?? b[1] - 0.25) - 0.04, b[2]], [a[0], (ya ?? a[1] - 0.25) - 0.04, a[2]]], [m[0], 0, m[1]], u2, undefined, false);
			}
		});
		ways.push(w);
		return w;
	};
	const kerbAt = (e, s, side, more = 0) => { const p = e.path.at(s), o = width(e, s, side) + 0.15 + e.sec.verge + e.sec.walk - 0.1 + more; return add(p, mul(right(e.path.dir(s)), side * o)); };
	const joins = [];
	// Up to the bridges: from the top of each ramp, and at both ends.
	for (const b of [first, ...under, last]) for (const side of [1, -1]) for (const way of [-1, 1]) {
		if (b === first && way < 0 || b === last && way > 0) continue;
		const e = b.e, ends = b === first || b === last, turned = right(e.path.dir(b.s))[1] * way > 0 ? 1 : -1;
		// Where the sidewalk of the bridge is on firm land again, as near to it as the houses let a way through.
		const z0 = ends ? (way > 0 ? Z0 : Z1) : b.z + way * (b.half + 3 + RAMP + 12), w = walkAt(side, clamp(z0, Z0, Z1)), step = e.path.dir(b.s)[0] * side > 0 ? 1 : -1;
		let line = null, q = null, at = 0;
		for (let d = 72; d < 130 && !line; d += 0.5) {
			let s = b.s;
			while (s > 6 && s < e.len - 6 && Math.abs(e.path.at(s)[0] - riverX(e.path.at(s)[1])) < d) s += step * 0.25;
			q = kerbAt(e, s, turned);
			// Past the parapet.
			if (e.st.some((t, k) => k && t.s > s - 1.5 && e.st[k - 1].s < s + 1.5 && (isBridge(t.p) || isBridge(e.st[k - 1].p)))) continue;
			const D = Math.abs(q[0] - riverX(q[1])), l = [q, add(q, [0, way * 5.5])];
			if (ends) l.push(spot(side, z0 + way * 2, D - 1), spot(side, z0, w.D));
			else l.push(spot(side, lerp(q[1] + way * 5.5, z0, 0.45), D), spot(side, z0 - way * 9, D), spot(side, z0, w.D + w.half - 0.2));
			const r = round(l);
			if (!r.some((p, i) => i && (() => { const a = r[i - 1], n = Math.ceil(dist(a, p)); for (let k = 0; k <= n; k++) if (!unbuilt([lerp(a[0], p[0], k / n), lerp(a[1], p[1], k / n)], 1.25)) return true; return false; })()) && !things(q, 1.4) && !things(l[1], 1.4)) { line = r; at = s; }
		}
		if (!line) { log(`riverfront: no room for a way to ${e.name}`); continue; }
		lay(side < 0 && !ends ? 'gravel' : 'path', 1.1, line, [e, at, turned]);
		joins.push([e, q]);
	}
	/** A line with its corners taken off. */
	function round(l) { for (let k = 0; k < 2; k++) l = [l[0], ...l.slice(1).flatMap((p, i) => { const a = l[i]; return [add(mul(a, 0.75), mul(p, 0.25)), add(mul(a, 0.25), mul(p, 0.75))]; }).slice(0), l[l.length - 1]]; return l; }

	// Between the mills, wherever a gap leads from the street in front of them to the walk: the shortest ways through what is free.
	const P0 = F.park, drive = c.drive;
	parking();
	{
		const x0 = Math.min(...[-1, 0, 1].map((k) => riverX(core[0] + (k + 1) * (core[1] - core[0]) / 2))) - 40, S = 2.5, W = Math.ceil((40 - x0) / S), z0 = core[0], N = Math.ceil((core[1] - core[0]) / S);
		const from = new Int32Array(W * N).fill(-2), far = new Float32Array(W * N).fill(1e9), ok = new Int8Array(W * N).fill(-1);
		const at = (k) => [x0 + (k % W + 0.5) * S, z0 + (Math.floor(k / W) + 0.5) * S];
		const open = (k) => { if (ok[k] < 0) { const p = at(k), d = p[0] - riverX(p[1]); ok[k] = d > 75.5 && free(p) && !pads.some((q) => Math.abs(p[0] - q.at[0]) < q.hx + 2 && Math.abs(p[1] - q.at[1]) < q.hz + 2) ? 1 : 0; } return ok[k]; };
		// Rings of equal distance, half a metre apart.
		const rings = [], push = (k, d, f) => { if (d < far[k]) { far[k] = d; from[k] = f; (rings[Math.floor(d * 2)] ||= []).push(k); } };
		for (let j = 0; j < N; j++) { const z = z0 + (j + 0.5) * S; if (off(z) < RAMP + 20) continue; for (let i = 0; i < W; i++) { const k = j * W + i, d = at(k)[0] - riverX(z); if (d > 75.5 && d < 79 && open(k)) push(k, 0, -1); } }
		for (let r = 0; r < rings.length; r++) for (const k of rings[r] || []) {
			if (Math.floor(far[k] * 2) !== r) continue;
			for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]) { const i = k % W + a, j = Math.floor(k / W) + b; if (i < 0 || j < 0 || i >= W || j >= N) continue; const m = j * W + i; if (open(m)) push(m, far[k] + S * Math.hypot(a, b), k); }
		}
		const seen = [];
		for (const e of net.edges) {
			if (e.len < 40 || ['ramp', 'alley'].includes(e.cls)) continue;
			for (const side of [1, -1]) for (let s = 14; s < e.len - 14; s += 2) {
				const q = kerbAt(e, s, side), o = kerbAt(e, s, side, 7);
				if (q[0] > 5 || q[1] < core[0] + 60 || q[1] > core[1] - 60 || q[0] < riverX(q[1]) + 100) continue;
				const k = Math.floor((o[1] - z0) / S) * W + Math.floor((o[0] - x0) / S);
				if (!(far[k] < 700)) continue;
				seen.push({ e, s, side, q, o, k, d: far[k], elm: e.name === F.main });
			}
		}
		seen.sort((a, b) => a.d - b.d);
		const got = [], sight = (a, b) => { const n = Math.ceil(dist(a, b) / 1.2); for (let i = 0; i <= n; i++) if (!free([lerp(a[0], b[0], i / n), lerp(a[1], b[1], i / n)], 1.7)) return false; return true; };
		for (const t of seen) {
			if (got.some((g) => g.elm === t.elm && Math.abs(g.q[1] - t.q[1]) < (t.elm ? 700 : 260))) continue;
			if (drive && dist(t.q, drive.e.path.at(drive.s)) < 90) continue;
			let clear = !things(t.q, 1.9) && !things(mul(add(t.q, t.o), 0.5), 1.9);
			const line = [];
			for (let k = t.k; k >= 0; k = from[k]) line.push(at(k));
			for (const p of line.slice(0, 12)) clear &&= !things(p, 1.7);
			if (!clear) continue;
			// Pulled tight, then on to the walk itself.
			const tight = [t.o];
			for (let i = 0; i < line.length - 1;) { let j = line.length - 1; while (j > i + 1 && !sight(line[i], line[j])) j--; tight.push(line[j]); i = j; }
			const end = tight[tight.length - 1], z = end[1], w = walkAt(1, z);
			tight.push(spot(1, z - (end[0] - spot(1, z, w.D)[0]) * 0.25, w.D + w.half - 0.2));
			lay('path', 1.25, round([t.q, ...tight]), [t.e, t.s, t.side]);
			got.push(t);
		}
		c.links = got.length;
		log(`riverfront: ${got.length} ways between the streets and the walk, ${got.filter((g) => g.elm).length} of them to ${F.main}`);
	}

	// ------------------------------------------------------------ the park: its parking, its lawn, a pavilion
	function parking() {
		const p = drive.e.path.at(drive.s), r = mul(right(drive.e.path.dir(drive.s)), drive.side), a = kerbAt(drive.e, drive.s, drive.side), z = P0.lot[1], hx = 17, hz = 24, m = [riverX(z) + P0.lot[0], z];
		void p;
		const deck = (k, u2 = [0.55, 0]) => face('asphalt', k, UP, u2);
		// Across the sidewalk, as every drive in the city; then over the slope behind it.
		const T = [right(r)[0], right(r)[1]], pt = (o, w, y) => V(add(add(a, mul(r, o)), mul(T, w)), y), deep = drive.e.sec.verge + drive.e.sec.walk + 0.15, yr = roadY(add(a, mul(r, -deep)));
		const prof = [[-deep - 0.02, yr + 0.012], [-deep + 0.16, yr + 0.016], [0.5, yr + 0.2]];
		const run = sub(m, a), L = dot2(run, r) - hx;
		for (let o = 3; o < L; o += 2.5) prof.push([o, null]);
		prof.push([L + 0.3, null]);
		const hw = drive.hw, side = (w) => prof.map(([o, y]) => { const q = add(add(a, mul(r, o)), mul(T, w)); if (o > -1) fine(q[0], q[1], 1.6); return [o, w, y ?? null, q]; });
		for (let o = 1; o < L; o += 2) for (const w of [-hw, 0, hw]) { const q = add(add(a, mul(r, o)), mul(T, w)); if (occ[oi(q[1]) * NO + oi(q[0])] && o > 3) throw new Error(`riverfront: something stands in the drive of the park at ${q.map(Math.round)}`); }
		const l = side(-hw), rr = side(hw), y = (q) => q[2] ?? Math.max(groundY(...q[3]) + 0.05, q[0] < 6 ? lerp(yr + 0.2, groundY(...q[3]) + 0.05, clamp((q[0] - 0.5) / 5.5, 0, 1)) : -99);
		for (let i = 1; i < l.length; i++) deck([pt(l[i - 1][0], -hw, y(l[i - 1])), pt(rr[i - 1][0], hw, y(rr[i - 1])), pt(rr[i][0], hw, y(rr[i])), pt(l[i][0], -hw, y(l[i]))]);
		pads.push({ at: m, hx, hz });
		for (let u = -hx - 1; u <= hx + 1; u += 3) for (let v = -hz - 1; v <= hz + 1; v += 3) { const q = add(m, [u, v]); if (occ[oi(q[1]) * NO + oi(q[0])]) throw new Error(`riverfront: something stands on the parking of the park at ${q.map(Math.round)}`); fine(q[0], q[1], 2); }
		const g = (x, zz) => groundY(x, zz) + 0.05;
		for (let u = -hx; u < hx - 0.1; u += hx / 6) for (let v = -hz; v < hz - 0.1; v += 3) { const k = [[u, v], [u + hx / 6, v], [u + hx / 6, v + 3], [u, v + 3]].map(([i, j]) => [m[0] + i, g(m[0] + i, m[1] + j), m[1] + j]); deck(k, [0.42, 0]); }
		// Stalls along both long sides, their cars with the nose to the edge.
		const line = (x, za, zb, wide = 0.05) => face('paint_white', [[x[0], g(x[0], za - wide) + 0.012, za - wide], [x[1], g(x[1], za - wide) + 0.012, za - wide], [x[1], g(x[1], zb + wide) + 0.012, zb + wide], [x[0], g(x[0], zb + wide) + 0.012, zb + wide]], UP, [0.4, 0], undefined, false);
		for (const sd of [-1, 1]) for (let i = 0; i <= 16; i++) {
			const zz = m[1] - 21.6 + i * 2.7, x = [m[0] + sd * hx - (sd > 0 ? 5.4 : 0), m[0] + sd * hx + (sd > 0 ? 0 : 5.4)];
			if (sd > 0 && Math.abs(zz - a[1] - (dot2(run, r) > 0 ? 0 : 0)) < 0) continue;
			const mouth = sd > 0 && Math.abs(zz + 1.35 - a[1]) < hw + 2.7;
			if (!(sd > 0 && Math.abs(zz - a[1]) < hw + 1.2)) line(x, zz, zz);
			if (i < 16 && !mouth && R() < 0.4) put('car_' + R.pick(cars), [m[0] + sd * (hx - 2.8), zz + 1.35], g(m[0] + sd * (hx - 2.8), zz + 1.35) + 0.0, [sd * (R() < 0.8 ? 1 : -1), 0], 1, R.pick(paint), 1, (q) => g(q[0], q[1]));
		}
		// From the parking to the walk, past the lawn: two ways, and one along the lawn.
		const z0 = stair.z, w = walkAt(1, z0), E = riverX(z0) + w.D + w.half - 0.2, X = m[0] - hx;
		lay('path', 1.6, round([[X + 0.3, m[1]], [X - 8, m[1]], [X - 22, z0], [E, z0]]));
		lay('path', 1.1, round([[X + 0.3, m[1] - hz + 4], [X - 12, m[1] - hz - 4], [spot(1, z0 - 62, 84)[0], z0 - 52], [spot(1, z0 - 62, w.D + w.half - 0.2)[0], z0 - 62]]));
		lay('path', 1.1, round([[X + 0.3, m[1] + hz - 4], [X - 12, m[1] + hz + 4], [spot(1, z0 + 62, 84)[0], z0 + 52], [spot(1, z0 + 62, w.D + w.half - 0.2)[0], z0 + 62]]));
		const pv = spot(1, z0 + 25, 83), y0 = groundY(...pv) + 0.02, kit = new Shape();
		// Eight posts under a roof of two slopes, on a round floor.
		kit.tube([[0, -0.6, 0], [0, 0.34, 0]], 4.6, [0.42, 0.41, 0.39], 0.9, 8);
		for (let i = 0; i < 8; i++) { const t = (i + 0.5) / 8 * Math.PI * 2, q = [Math.cos(t) * 4.0, Math.sin(t) * 4.0]; kit.tube([[q[0], 0.3, q[1]], [q[0], 3.3, q[1]]], 0.09, [0.72, 0.71, 0.67], 0.6, 8); }
		const S = kit.get('flat'), ring = (rad, yy) => Array.from({ length: 8 }, (_, i) => { const t = i / 8 * Math.PI * 2; return [Math.cos(t) * rad, yy, Math.sin(t) * rad]; }), rings = [ring(5.1, 3.05), ring(2.2, 4.5), ring(2.0, 5.0), ring(0.05, 5.9)];
		for (let q = 0; q < 3; q++) for (let i = 0; i < 8; i++) { const k = [rings[q][i], rings[q + 1][i], rings[q + 1][(i + 1) % 8], rings[q][(i + 1) % 8]], nn = faceNormal(...k), out = nn[1] < 0 || (q === 1 && nn[0] * k[0][0] + nn[2] * k[0][2] < 0) ? -1 : 1, o = out > 0 ? k : k.slice().reverse(), col = q === 1 ? [0.72, 0.71, 0.67] : [0.035, 0.066, 0.052]; S.quad(o[0], o[1], o[2], o[3], Array(4).fill([col[0], col[1]]), [col[2], 0.95]); S.quad(o[3], o[2], o[1], o[0], Array(4).fill([0.3, 0.22]), [0.14, 0.9]); }
		stamp(chunkAt(pv).kit, kit, pv, y0, [0, -1]);
		// Its floor is stepped onto; the posts stop nobody but are felt.
		const C = chunkAt(pv), rim = ring(4.6, y0 + 0.34).map((v) => [v[0] + pv[0], v[1], v[2] + pv[1]]), skirt = ring(5.6, y0 - 0.02).map((v) => [v[0] + pv[0], v[1], v[2] + pv[1]]);
		for (let i = 0; i < 8; i++) { const j = (i + 1) % 8; solid(C, [pv[0], y0 + 0.34, pv[1]], rim[i], rim[j]); solid(C, rim[i], skirt[i], skirt[j]); solid(C, rim[i], skirt[j], rim[j]); const t = (i + 0.5) / 8 * Math.PI * 2; C.boxes.push(pv[0] + Math.cos(t) * 4, y0 + 1.8, pv[1] + Math.sin(t) * 4, 0.1, 1.5, 0.1, 0); }
		pads.push({ at: pv, hx: 4.0, hz: 4.0 });
		fine(pv[0], pv[1], 6.5);
		lay('path', 1.1, [[pv[0] - 5.7, pv[1]], [spot(1, pv[1], w.D + w.half - 0.2)[0], pv[1]]]);
		for (const [u, v] of [[86, -22], [96, -30], [88, -40], [108, -24], [106, 48], [100, 58]]) { const q = spot(1, z0 + v, u); if (free(q, 1.5) && toWay(...q) > 1.5) { put('river_table', q, groundY(...q), norm([R.range(-1, 1), R.range(-1, 1)])); C.boxes.push(q[0], groundY(...q) + 0.4, q[1], 0.8, 0.4, 0.8, 0); } }
	}

	// ------------------------------------------------------------ places to stop and look
	for (const [side, z] of F.overlooks || []) {
		const w = walkAt(side, z);
		if (w.wall) continue;
		const d0 = w.D - w.half - 5, L = 5, y = w.y, C = chunkAt(spot(side, z, d0));
		for (let u = -L; u < L - 0.1; u += 2.5) {
			const k = [spot(side, z + u, d0), spot(side, z + u + 2.5, d0), spot(side, z + u + 2.5, walkAt(side, z + u + 2.5).D - w.half), spot(side, z + u, walkAt(side, z + u).D - w.half)].map((p) => V(p, y));
			face('concrete', k, UP, [0.3, 0]);
			fence([k[0][0] + side * 0.12, k[0][2]], [k[1][0] + side * 0.12, k[1][2]], y, y);
			flat([k[0], k[1], [k[1][0], y - 4, k[1][2]], [k[0][0], y - 4, k[0][2]]], [-side, 0, 0], GRANITE.map((v) => v * (0.7 + 0.2 * hash2(u * 2, z, 4))), 0.95, true);
		}
		for (const e of [-1, 1]) { const a = spot(side, z + e * L, d0), b = spot(side, z + e * L, w.D - w.half - 0.1); flat([V(a, y), V(b, y), V(b, y - 4), V(a, y - 4)], [0, 0, e], GRANITE.map((v) => v * 0.72), 0.95, true); fence(a, [lerp(a[0], b[0], 0.55), a[1]], y, y); }
		for (const u of [-2.6, 1.6]) put('bench', spot(side, z + u, d0 + 2.6), y, [-side, 0]);
		void C;
		pads.push({ at: spot(side, z, d0 + 2.5), hx: 2.9, hz: L });
	}

	// ------------------------------------------------------------ curb ramps where a way comes to a street
	for (const x of crosses) {
		if (!ways.some((w) => !w.side && [w.pts[0], w.pts[w.pts.length - 1]].some((q) => dist([q[0], q[2]], x.p) < x.half + 9))) throw new Error(`riverfront: no way ends at the crossing on ${x.e.name}`);
		for (const sd of [1, -1]) {
			const e = x.e;
			const row = (s, o0, h0) => { const q = stAt(e, s), o = sd > 0 ? q.hr : q.hl; return V(add(q.p, mul(q.r, sd * (o + o0))), (sd > 0 ? q.yr : q.yl) + h0); };
			const piece = (mat, o0, o1, h0, h1, hw, hard) => { const k = [row(x.s - hw, o0, h0), row(x.s + hw, o0, h0), row(x.s + hw, o1, h1), row(x.s - hw, o1, h1)]; face(mat, k, UP, [0, 0], undefined, hard); };
			// As high as the verge there, or the sidewalk where there is none (profile, in build.mjs).
			const back = KERB + 0.03, up = (o) => (e.sec.verge > 0 ? lerp(0.006, 0.04 + back * 0.6, (o - 0.15) / e.sec.verge) : lerp(0.006, back, (o - 0.15) / e.sec.walk)) + 0.012;
			piece('tactile', 0.2, 0.81, up(0.2), up(0.81), CROSS - 0.2, false);
			// Room for a post on either side of it.
			for (const a of [1, -1]) for (const [u, v] of [[2.5, 1], [4.5, 1], [2.5, 2.4], [4.5, 2.4]]) { const q = row(x.s + a * u, v, 0), p = [q[0], q[2]]; const what = things(p, 0.9); if (what) log(`riverfront: ${what} stands beside the ramp, side ${sd}, ${a * u} m along, on ${e.name} at ${p.map((n) => n.toFixed(1))}`); }
		}
	}

	// ------------------------------------------------------------ lamps, benches and trees along the walk by the mills
	const busy = (p, r = 1.4) => toWay(p[0], p[1]) < r || seen(p);
	const planted = new Map(), pk = (v) => Math.floor(v / 6), near = (p, r) => { for (let i = -2; i <= 2; i++) for (let j = -2; j <= 2; j++) for (const q of planted.get(`${pk(p[0]) + i},${pk(p[1]) + j}`) || []) if (dist(p, q) < Math.min(r, 12)) return true; return false; };
	const set = (p) => { const k = `${pk(p[0])},${pk(p[1])}`; if (!planted.has(k)) planted.set(k, []); planted.get(k).push(p); };
	// What the woods have put in the way makes room; the rest is remembered, so that nothing grows into it.
	let felled = 0;
	for (const C of chunks.values()) for (const k of Object.keys(C.inst)) if (k.startsWith('tree_')) {
		const l = C.inst[k], keep = [];
		for (let i = 0; i < l.length; i += 16) {
			const p = [l[i + 3], l[i + 11]], d = Math.abs(p[0] - riverX(p[1]));
			if (d < 520 && (busy(p, 1.3) || d < 78)) { felled++; if (C.far.trees) C.far.trees = C.far.trees.filter((t) => Math.hypot(t[0] - p[0], t[1] - p[1]) > 0.05); continue; }
			if (d < 520) set(p);
			for (let q = 0; q < 16; q++) keep.push(l[i + q]);
		}
		if (keep.length !== l.length) { if (keep.length) C.inst[k] = keep; else delete C.inst[k]; }
	}
	const grow = (kind, p, s0, s1, front = null, sink = 0.08) => {
		if (seen(p)) return;
		const s = R.range(s0, s1), g = R.range(0.82, 1.14), a = R() * 6.28, y = groundY(p[0], p[1]) - sink;
		put(kind, p, y, front || [Math.cos(a), Math.sin(a)], [s, s * R.range(0.9, 1.12), s], [g * R.range(0.92, 1.12), g, g * R.range(0.85, 1)]);
		if (kind.startsWith('tree_')) { (chunkAt(p).far.trees ||= []).push([...p, y, s, kind]); set(p); }
	};
	const SHADE = ['tree_maple_a', 'tree_maple_b', 'tree_oak', 'tree_maple_b', 'tree_birch'], WOOD = ['tree_maple_a', 'tree_oak', 'tree_pine', 'tree_birch', 'tree_maple_b', 'tree_pine', 'tree_oak'];
	const crossed = (side, z, w, d) => { const p = spot(side, z, d); return ways.some((q) => !q.side && q.pts.some((v) => Math.hypot(v[0] - p[0], v[2] - p[1]) < q.half + 1.1)) || pads.some((q) => Math.abs(p[0] - q.at[0]) < q.hx + 0.6 && Math.abs(p[1] - q.at[1]) < q.hz + 0.6); };
	for (let k = Math.ceil((core[0] + 14) / LAMP); k * LAMP < Math.min(core[1], Z1) - 30; k++) {
		const z = k * LAMP, w = walkAt(1, z), d = w.D + w.half + 0.8;
		if (off(z) > 2 && !crossed(1, z, w, d)) { const p = spot(1, z, d); put('light_acorn', p, w.y - 0.05, [-1, 0]); lamps.push({ p, y: w.y - 0.05, f: [-1, 0] }); set(p); }
		if (w.dip > 0.02) continue;
		// Between two lamps: a bench that looks at the river, and shade.
		const zb = z + LAMP * 0.5;
		if (k % 2 === 0 && !crossed(1, zb, w, d + 0.3)) { const q = walkAt(1, zb), p = spot(1, zb, q.D + q.half + 1.1); put('bench', p, q.y - 0.05, [-1, 0]); set(p); if (k % 4 === 0 && !crossed(1, zb + 2, q, q.D + q.half + 0.9)) put('bin', spot(1, zb + 2, q.D + q.half + 0.9), q.y - 0.05, [-1, 0]); }
		for (const dz of [6.5, 18.5]) { const zz = z + dz, q = walkAt(1, zz), p = spot(1, zz, q.D + q.half + 3.3 + R.range(-0.3, 0.3)); if (!crossed(1, zz, q, q.D + q.half + 3.3) && !near(p, 5) && R() < 0.92) grow(R.pick(SHADE.slice(0, 4)), p, 0.72, 0.98); }
	}
	// A row of shade trees behind the lots of the mills.
	for (let z = core[0] + 40; z < core[1] - 40; z += 9.5) {
		if (Math.abs(z - stair.z) < 34) continue;
		for (let d = millLine(z) - 62, k = 0; k < 24; k++, d -= 2) { const p = spot(1, z + R.range(-0.6, 0.6), d); if (free(p, 2.4)) { if (!busy(p, 2) && !near(p, 6) && R() < 0.85) grow(R.pick(SHADE.slice(0, 4)), p, 0.75, 1.05); break; } }
	}
	for (let z = Math.ceil(Z0 / 90) * 90; z < Z1; z += 90) for (const side of [-1, 1]) {
		if (side > 0 && mills(z)) continue;
		const w = walkAt(side, z), p = spot(side, z, w.D + w.half + 0.9);
		if (w.dip < 0.02 && !crossed(side, z, w, w.D + w.half + 0.9)) { put('bench', p, groundY(...p), [-side, 0]); set(p); }
	}

	// ------------------------------------------------------------ what grows, from the water inland
	const can = (p, r) => free(p, r) && !busy(p, 1.6);
	const railNear = (p, r) => rail && Math.abs(rail.off(p)) < r;
	for (const side of [-1, 1]) for (let z = -HALF + 4; z < HALF - 4; z += 2.2) {
		const w = walkAt(side, z), o = off(z), T = w ? wallTop(w) : 99, walled = !!w?.wall, bare = o < 4, park = side > 0 && Math.abs(z - stair.z) < stair.half + 5;
		if (park) continue;
		// Along the water's edge: where the ground comes out of it.
		let edge = 50;
		while (edge < 62 && shape(...spot(side, z, edge)) < WATER) edge += 0.4;
		const stony = walled ? 1 : smooth(0.4, 0.58, noise(z / 26, side * 2.3, 81)), marsh = walled || bare ? 0 : smooth(0.54, 0.64, noise(z / 34, side * 7.1, 82)), top = Math.min(T - 0.6, 66);
		const stone = (d, s0, s1) => { const p = spot(side, z + R.range(-1, 1), d), s = R.range(s0, s1), g = R.range(0.17, 0.34), a = R() * 6.28, y = Math.max(groundY(...p), WATER - 0.5); if (d < top && !(busy(p, 0.9 * s + 0.2))) put(`river_rock_${R.pick(['a', 'b', 'c'])}`, p, y + 0.02 * s, [Math.cos(a), Math.sin(a)], [s, s * R.range(0.75, 1.1), s], [g * R.range(0.98, 1.08), g, g * R.range(0.88, 0.98)]); };
		if (R() < 0.12 + 0.75 * stony) stone(edge + R.range(-1.6, 0.8), 0.5, 1.5);
		if (R() < 0.5 * stony) stone(edge + R.range(0.3, 3.2), 0.4, 1.2);
		if (walled && R() < 0.65) stone(R.range(edge + 0.5, Math.max(edge + 0.6, T - 0.9)), 0.6, 1.6);
		if (R() < marsh * 0.95) for (let i = 0; i < 2; i++) { const p = spot(side, z + R.range(-1, 1), edge + R.range(-1.5, 0.9)); put('river_reeds', p, Math.max(groundY(...p), WATER - 0.35), [Math.cos(z), Math.sin(z)], R.range(0.75, 1.25), Array(3).fill(R.range(0.8, 1.15))); }
		if (bare) continue;
		// Brush on the bank, thicker where nobody mows, and trees that reach over the water.
		const lush = walled ? 0.16 : side > 0 && mills(z) ? 0.6 : 1.7;
		for (let left = lush; left > 0; left--) if (R() < left) { const p = spot(side, z + R.range(-1, 1), R.range(edge + 2, top)); if (!busy(p, 1.5) && groundY(...p) > WATER + 0.4) grow(R.pick(['river_shrub_a', 'river_shrub_b']), p, 0.55, 1.45); }
		if (o > 9 && R() < (walled ? 0.028 : side > 0 && mills(z) ? 0.085 : 0.2)) { const p = spot(side, z + R.range(-1, 1), clamp(edge + R.range(1.2, 6.5), 0, top - (walled ? 4.6 : 2.6))); if (!near(p, 5.5) && !busy(p, 2) && groundY(...p) > WATER + 0.35) { if (R() < 0.55) grow('tree_river', p, 0.8, 1.15, norm([-side, R.range(-0.5, 0.5)]), 0.2); else grow(R.pick(['tree_birch', 'tree_maple_a', 'tree_oak']), p, 0.7, 1.05, null, 0.2); } }
	}
	// Stones in the rapids, larger ones where they break the current, and the islands.
	for (const q of F.rapids || []) for (let i = 0; i < q.stones; i++) {
		const z = q.z + (R() + R() - 1) * q.long * 0.9, o = R.range(-50, 50), s = R.range(0.7, 2.1), a = R() * 6.28, g = R.range(0.13, 0.27);
		put(`river_rock_${R.pick(['a', 'b', 'c'])}`, [riverX(z) + o, z], WATER - 0.12 * s - R.range(0, 0.25), [Math.cos(a), Math.sin(a)], [s, s * 0.8, s], [g * 1.03, g, g * 0.95]);
	}
	for (const q of islands) for (let i = 0; i < q.long * q.wide / 7; i++) {
		const u = R.range(-1.2, 1.2), v = R.range(-1.2, 1.2), z = q.z + u * q.long, p = [riverX(z) + q.off + v * q.wide, z], h = groundY(...p);
		if (h > WATER + 0.7 && R() < 0.4 && !near(p, 5)) grow(R.pick(['tree_birch', 'tree_maple_a', 'tree_river', 'tree_oak']), p, 0.65, 1.0);
		else if (h > WATER + 0.3) grow(R.pick(['river_shrub_a', 'river_shrub_b']), p, 0.5, 1.15);
		else if (h > WATER - 0.5) { const s = R.range(0.5, 1.5), g = R.range(0.2, 0.38), a = R() * 6.28; put(`river_rock_${R.pick(['a', 'b', 'c'])}`, p, Math.max(h, WATER - 0.4), [Math.cos(a), Math.sin(a)], s, [g, g, g * 0.94]); }
	}
	// Woods on the far bank and up and down the river; single trees and groves on what stays open.
	for (let z = -HALF + 5; z < HALF - 5; z += 7.6) for (const side of [-1, 1]) for (let d = 66; d < 480; d += 7.6) {
		const p = [riverX(z) + side * (d + R.range(-3, 3)), z + R.range(-3, 3)], D = Math.abs(p[0] - riverX(p[1])), wd = woods(...p), gv = groves(...p), yard = side > 0 && mills(z);
		if (side > 0 && (yard ? D > millLine(z) - 60 : D > 210)) continue;
		const chance = wd > 0.05 ? wd * 0.78 : gv > 0.05 ? gv * (yard ? 0.5 : 0.62) : yard ? 0.075 : side < 0 && z > core[0] && z < core[1] ? 0.012 : 0;
		if (chance <= 0 || R() > chance || near(p, 5) || !can(p, 1.7) || railNear(p, 34) || lawn(p)) continue;
		grow(R.pick(yard ? SHADE : WOOD), p, 0.72, 1.16);
	}
	/** The lawn of the park stays open. */
	function lawn(p) { const d = p[0] - riverX(p[1]); return d > 70 && d < 112 && Math.abs(p[1] - stair.z) < 50; }
	// Brush under the trees, only where somebody comes near enough to see it.
	for (const w of ways) if (w.kind === 'gravel' || w.kind === 'asphalt') for (const v of w.pts) for (const sd of [-1, 1]) {
		if (R() > 0.42) continue;
		const p = [v[0] + sd * (w.half + R.range(1.5, 9)), v[2] + R.range(-1.2, 1.2)];
		if (Math.abs(p[0] - riverX(p[1])) > 66 && woods(...p) > 0.3 && can(p, 1.2)) grow(R.pick(['river_shrub_a', 'river_shrub_b']), p, 0.5, 1.05);
	}
	void landY;
	const long = (k) => Math.round(ways.filter((w) => w.kind === k).reduce((s, w) => s + w.pts.slice(1).reduce((q, p, i) => q + Math.hypot(p[0] - w.pts[i][0], p[2] - w.pts[i][2]), 0), 0));
	log(`riverfront: ${long('paved')} m of paved walk, ${long('asphalt')} m of path, ${long('gravel')} m of trail, ${long('path')} m between them and the streets; ${lamps.length} lamps, ${felled} trees moved out of the way`);
}
const norm3 = (v) => { const l = Math.hypot(...v) || 1; return v.map((x) => x / l); };
