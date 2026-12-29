// Whether the walks along the river of a built map can be walked from end to end: firm ground under every step, above the
// water, with room overhead under the bridges, nothing in the way, no step up or down on the way, no railroad to cross, and a
// railing or a bank between them and the river. And that the ways from the streets lead to them.
//   node tools/world/river_check.mjs game/maps/merrimack
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';
import { readWorld } from './regions.mjs';

const lerp = (a, b, t) => a + (b - a) * t;
const STEP = 0.5, WATER = 40, G = 4;
const near = (a, b, c) => { const ux = b[0] - a[0], uz = b[1] - a[1], t = Math.min(1, Math.max(0, ((c[0] - a[0]) * ux + (c[1] - a[1]) * uz) / (ux * ux + uz * uz || 1))); return Math.hypot(c[0] - a[0] - ux * t, c[1] - a[1] - uz * t); };

export function square(file) {
	const b = zlib.inflateSync(fs.readFileSync(file).subarray(4)), l = b.readUInt32LE(0), head = JSON.parse(b.subarray(8, 8 + l)), o = 8 + l, tri = [], cells = new Map(), boxes = [], trees = [];
	for (let q = 0; q < (head.faces?.n || 0); q += 3) {
		const t = Array.from({ length: 9 }, (_, e) => b.readFloatLE(o + head.faces.at + (q * 3 + e) * 4)), id = tri.push(t) - 1;
		for (let i = Math.floor(Math.min(t[0], t[3], t[6]) / G); i <= Math.floor(Math.max(t[0], t[3], t[6]) / G); i++) for (let j = Math.floor(Math.min(t[2], t[5], t[8]) / G); j <= Math.floor(Math.max(t[2], t[5], t[8]) / G); j++) { const k = `${i},${j}`; if (!cells.has(k)) cells.set(k, []); cells.get(k).push(id); }
	}
	for (let k = 0; k < (head.boxes?.n || 0); k++) boxes.push(Array.from({ length: 7 }, (_, e) => b.readFloatLE(o + head.boxes.at + (k * 7 + e) * 4)));
	for (const q of head.instances) if (/^(tree_|car_|light_|pole_|hydrant|pad_|bench|bin|sign_|river_rock)/.test(q.name)) for (let k = 0; k < q.n; k++) trees.push([q.name, b.readFloatLE(o + q.at + k * 64 + 12), b.readFloatLE(o + q.at + k * 64 + 28), b.readFloatLE(o + q.at + k * 64 + 44)]);
	return { tri, cells, boxes, trees };
}

/** Everything wrong with the walks of a built map, as lines; null where it has none. */
export function check(dir, log = () => {}) {
	const w = readWorld(dir), R = w.riverwalk, bad = [], held = new Map();
	if (!R) return null;
	const get = (i, j) => { const k = `${i}_${j}`; if (!held.has(k)) { const f = path.join(dir, 'chunks', `${k}.bin`); held.set(k, fs.existsSync(f) ? square(f) : null); } return held.get(k); };
	const round = (p, r, use) => { const c = (v) => Math.floor((v + w.half) / w.chunk); for (let i = c(p[0] - r); i <= c(p[0] + r); i++) for (let j = c(p[1] - r); j <= c(p[1] + r); j++) { const s = get(i, j); if (s) use(s); } };
	/** Every solid height at a place. A street is filed whole under the square its middle is in. */
	const heights = (x, z) => {
		const out = [];
		round([x, z], 40, (s) => { for (const id of s.cells.get(`${Math.floor(x / G)},${Math.floor(z / G)}`) || []) { const t = s.tri[id], d = (t[5] - t[8]) * (t[0] - t[6]) + (t[6] - t[3]) * (t[2] - t[8]); if (Math.abs(d) < 1e-7) continue; const a = ((t[5] - t[8]) * (x - t[6]) + (t[6] - t[3]) * (z - t[8])) / d, b = ((t[8] - t[2]) * (x - t[6]) + (t[0] - t[6]) * (z - t[8])) / d; if (a > -1e-4 && b > -1e-4 && a + b < 1.0001) out.push(a * t[1] + b * t[4] + (1 - a - b) * t[7]); } });
		return out;
	};
	const ways = R.walks.map((q) => ({ ...q, p: Array.from({ length: q.pts.length / 3 }, (_, i) => q.pts.slice(i * 3, i * 3 + 3)) })), rail = [w.rail, ...(w.spurs || [])].filter(Boolean).map((r) => Array.from({ length: r.pts.length / 3 }, (_, i) => [r.pts[i * 3], r.pts[i * 3 + 2]]));
	const say = (q, what, p) => bad.push(`${q.kind} at ${p.map((v) => v.toFixed(1)).join(', ')}: ${what}`);
	let metres = 0;
	for (const q of ways) {
		let last = null;
		for (let i = 1; i < q.p.length; i++) {
			const a = q.p[i - 1], b = q.p[i], L = Math.hypot(b[0] - a[0], b[2] - a[2]), n = Math.max(1, Math.round(L / STEP)), r = [-(b[2] - a[2]) / L, (b[0] - a[0]) / L];
			metres += L;
			if (L > 6.5) say(q, `a hole of ${L.toFixed(1)} m`, b);
			for (let k = 0; k <= n; k++) {
				const t = k / n, x = a[0] + (b[0] - a[0]) * t, z = a[2] + (b[2] - a[2]) * t, y = a[1] + (b[1] - a[1]) * t;
				// The middle, and well toward both edges.
				for (const o of [0, -q.w * 0.36, q.w * 0.36]) {
					const h = heights(x + r[0] * o, z + r[1] * o), under = Math.max(-99, ...h.filter((v) => v < y + 0.45)), over = Math.min(99, ...h.filter((v) => v > y + 0.45));
					if (Math.abs(under - y) > 0.3) say(q, `the ground is ${(under - y).toFixed(2)} m off`, [x, y, z]);
					if (under < WATER + 1.2) say(q, 'too near the water', [x, y, z]);
					if (over < y + 2.6) say(q, `only ${(over - y).toFixed(2)} m of room overhead`, [x, y, z]);
					if (!o) { if (last !== null && Math.abs(under - last) > 0.13) say(q, `a step of ${(under - last).toFixed(2)} m`, [x, y, z]); last = under; }
				}
				round([x, z], 60, (s) => {
					for (const c of s.boxes) { const cs = Math.cos(c[6]), sn = Math.sin(c[6]), dx = x - c[0], dz = z - c[2], u = Math.abs(dx * cs - dz * sn) - c[3], v = Math.abs(dx * sn + dz * cs) - c[5]; if (Math.max(u, v) < q.w * 0.42 && c[1] - c[4] < y + 2 && c[1] + c[4] > y + 0.2) say(q, 'something is built on it', [x, y, z]); }
					for (const c of s.trees) if (Math.abs(c[1] - x) < 4 && Math.hypot(c[1] - x, c[3] - z) < q.w * 0.4 && Math.abs(c[2] - y) < 2) say(q, `a ${c[0]} stands on it`, [x, y, z]);
				});
				for (const l of rail) for (let m = 1; m < l.length; m++) if (Math.abs(l[m][1] - z) < 14 && near(l[m - 1], l[m], [x, z]) < 5) say(q, 'it runs over the railroad', [x, y, z]);
			}
		}
	}
	// Out of the sidewalk without a lip, and beside it no bar of an edge that stands up from the paving round it.
	for (const q of ways.slice(3)) {
		const [a, b] = q.p, L = Math.hypot(b[0] - a[0], b[2] - a[2]), d = [(b[0] - a[0]) / L, (b[2] - a[2]) / L];
		if (q.w > 2.9 || !w.edges.some((e) => { for (let k = 2; k < e.pts.length; k += 2) if (near([e.pts[k - 2], e.pts[k - 1]], [e.pts[k], e.pts[k + 1]], [a[0], a[2]]) < 20) return true; return false; })) continue;
		const top = (t, o) => Math.max(-99, ...heights(a[0] + d[0] * t - d[1] * o, a[2] + d[1] * t + d[0] * o).filter((v) => v < a[1] + 0.5));
		const lip = top(0.2, 0) - top(-0.3, 0);
		if (Math.abs(lip) > 0.04) say(q, `it leaves the sidewalk with a step of ${lip.toFixed(2)} m`, a);
		// Nor does the lawn or the paving there lie over it: along the middle, for it leans with the land (riverfront.mjs sees to the rest).
		for (let k = 1, gone = 0; k < q.p.length && gone < 7; k++) {
			const m = q.p[k - 1], n = q.p[k], l = Math.hypot(n[0] - m[0], n[2] - m[2]);
			gone += l;
			for (const t of [0.25, 0.5, 0.75]) { const x = lerp(m[0], n[0], t), z = lerp(m[2], n[2], t), y = lerp(m[1], n[1], t), all = heights(x, z).filter((v) => v < y + 0.45).sort((c, e) => e - c); if (all[0] - y > 0.03) say(q, `something lies ${(all[0] - y).toFixed(2)} m over it`, [x, y, z]); }
		}
		for (const t of [0.5, 1.5, 2.5, 3.5]) for (const s of [-1, 1]) { const up = top(t, s * (q.w / 2 - 0.1)) - top(t, s * (q.w / 2 + 0.12)); if (up > 0.1) say(q, `its edge stands ${up.toFixed(2)} m over what is beside it`, a); }
	}
	// From sidewalk to sidewalk at each crossing without a curb to climb.
	for (const x of R.crossings || []) {
		const r = [-x.d[1], x.d[0]];
		let last = null, lo = 1e9;
		for (let o = -x.half - 1.8; o <= x.half + 1.8; o += 0.1) {
			const p = [x.p[0] + r[0] * o, x.p[1] + r[1] * o], all = heights(...p), y = Math.max(-99, ...all.filter((v) => last === null || v < last + 0.5));
			if (last !== null && Math.abs(y - last) > 0.05) bad.push(`crossing on ${x.street} at ${p.map((v) => v.toFixed(1)).join(', ')}: a step of ${(y - last).toFixed(2)} m`);
			last = y; lo = Math.min(lo, y);
		}
		if (lo < WATER) bad.push(`crossing on ${x.street}: no ground`);
	}
	// One net: whatever comes within reach of another way, at the same height, leads on to it. Streets count too, for the ends.
	const joined = ways.map((_, i) => i), find = (i) => (joined[i] === i ? i : (joined[i] = find(joined[i])));
	ways.forEach((a, i) => ways.forEach((b, j) => { if (i < j) for (const e of [a.p[0], a.p[a.p.length - 1], b.p[0], b.p[b.p.length - 1]]) { const other = e === a.p[0] || e === a.p[a.p.length - 1] ? b : a; for (let k = 1; k < other.p.length; k++) if (near([other.p[k - 1][0], other.p[k - 1][2]], [other.p[k][0], other.p[k][2]], [e[0], e[2]]) < other.w / 2 + 1 && Math.abs(other.p[k][1] - e[1]) < 0.8) { joined[find(i)] = find(j); break; } } }));
	const street = (p) => w.edges.some((e) => { for (let k = 2; k < e.pts.length; k += 2) if (near([e.pts[k - 2], e.pts[k - 1]], [e.pts[k], e.pts[k + 1]], [p[0], p[2]]) < 20) return true; return false; });
	const groups = new Map();
	ways.forEach((q, i) => { const g = find(i); if (!groups.has(g)) groups.set(g, { m: 0, streets: 0 }); const G2 = groups.get(g); G2.m += q.p.slice(1).reduce((s, p, k) => s + Math.hypot(p[0] - q.p[k][0], p[2] - q.p[k][2]), 0); for (const e of [q.p[0], q.p[q.p.length - 1]]) if (street(e)) G2.streets++; });
	for (const [g, v] of groups) if (v.streets < 2) bad.push(`${ways[g].kind}: ${Math.round(v.m)} m of walk that lead from no street to another, from ${ways[g].p[0].join(', ')}`);
	const long = [...groups.values()].filter((v) => v.m > 3500).length;
	if (long < 2) bad.push(`${long} walks run the length of the city; there should be one on either bank`);
	log(`riverwalk: ${ways.length} pieces, ${Math.round(metres)} m, in ${groups.size} nets with ${[...groups.values()].map((v) => v.streets).join(' and ')} ways to a street; ${bad.length} things wrong`);
	return bad;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const bad = check(process.argv[2], console.log);
	for (const l of (bad || []).slice(0, 30)) console.log('  ', l);
	if (!bad) console.log('riverwalk: this map has none');
	process.exit(bad?.length || (!bad && process.argv.includes('--must')) ? 1 : 0);
}
