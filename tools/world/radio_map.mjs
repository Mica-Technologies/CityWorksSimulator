// What the city's radio system needs to know of a finished map: how high the ground is, what is built on
// it, and a real place for each radio site near where it is wanted. Writes radio.json beside world.json.
//   node tools/world/radio_map.mjs [map]
import { readWorld } from './regions.mjs';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const STEP = 50, CELL = 5, LOT = 9.5;
/** Where the sites are wanted, x and z in metres, and what stands there, unless the map has a list of its own (`radio`). */
const WANT = [
	{ id: 'central', name: 'Central', kind: 'roof', at: [700, -100], height: 32 },
	{ id: 'northwest', name: 'Northwest', kind: 'lattice', at: [-2150, -4000], height: 45 },
	{ id: 'northeast', name: 'Northeast', kind: 'monopole', at: [3000, -3000], height: 45 },
	{ id: 'southwest', name: 'Southwest', kind: 'lattice', at: [-1750, 3400], height: 45 },
	{ id: 'southeast', name: 'Southeast', kind: 'lattice', at: [3400, 2450], height: 45 },
];

/** A finished map, looked over for places to put a mast: `place(want)` finds one, `block` keeps others off a place. */
export function survey(dir) {
	const W = readWorld(dir), half = W.half, chunk = W.chunk;
	const n = Math.round(half * 2 / CELL) + 1, high = new Float32Array(n * n).fill(NaN), roofs = [], blocked = new Uint8Array(n * n), walls = new Uint8Array(n * n), trees = [], lamps = [];
	let tower = null;
	const cell = (x, z) => Math.round((z + half) / CELL) * n + Math.round((x + half) / CELL);
	const block = (x, z, r) => { for (let a = -r; a <= r; a += CELL * 0.8) for (let b = -r; b <= r; b += CELL * 0.8) if (a * a + b * b <= r * r + 1 && Math.abs(x + a) < half && Math.abs(z + b) < half) blocked[cell(x + a, z + b)] = 1; };
	for (const f of fs.readdirSync(path.join(dir, 'chunks'))) {
		const packed = fs.readFileSync(path.join(dir, 'chunks', f)), raw = zlib.inflateSync(packed.subarray(4)), len = raw.readUInt32LE(0), head = JSON.parse(raw.subarray(8, 8 + len)), base = 8 + len;
		const take = (at, count) => { const b = Buffer.from(raw.subarray(base + at, base + at + count * 4)); return new Float32Array(b.buffer, b.byteOffset, count); };
		for (const s of head.surfaces) if (s.mat === 'ground') { const v = take(s.at[0], s.n * 3); for (let i = 0; i < s.n; i++) high[cell(v[i * 3], v[i * 3 + 2])] = v[i * 3 + 1]; }
		for (const i of head.instances) if (/^tree/.test(i.name)) { const v = take(i.at, i.n * 16); for (let k = 0; k < i.n; k++) trees.push([v[k * 16 + 3], v[k * 16 + 11]]); }
		for (const i of head.instances) if (/^light_/.test(i.name) || i.name === 'water_tower') {
			const v = take(i.at, i.n * 16);
			for (let k = 0; k < i.n; k++) { const o = k * 16, q = { name: i.name, p: [v[o + 3], v[o + 7], v[o + 11]], f: [-v[o + 2], -v[o + 10]] }; if (i.name === 'water_tower') tower = q; else lamps.push(q); }
		}
		if (head.boxes) {
			const v = take(head.boxes.at, head.boxes.n * 7);
			for (let k = 0; k < head.boxes.n; k++) {
				const [x, y, z, a, b, c, turn] = v.subarray(k * 7, k * 7 + 7);
				if (a < 1 || c < 1) continue;
				roofs.push({ x, z, top: y + b, a, c, turn });
				const co = Math.cos(turn), si = Math.sin(turn);
				for (let u = -a; u <= a; u += 3) for (let w = -c; w <= c; w += 3) { block(x + u * co + w * si, z - u * si + w * co, 3); walls[cell(x + u * co + w * si, z - u * si + w * co)] = 1; }
			}
		}
	}
	const roads = [];
	for (const e of W.edges) for (let i = 0; i < e.pts.length; i += 2) roads.push([e.pts[i], e.pts[i + 1], e.cls]);
	// Between the points of a road too: they are up to 28 m apart.
	for (const e of W.edges) for (let i = 0; i < e.pts.length - 2; i += 2) { const d = Math.hypot(e.pts[i + 2] - e.pts[i], e.pts[i + 3] - e.pts[i + 1]), m = Math.ceil(d / 5); for (let k = 0; k <= m; k++) { const t = k / m; block(e.pts[i] + (e.pts[i + 2] - e.pts[i]) * t, e.pts[i + 1] + (e.pts[i + 3] - e.pts[i + 1]) * t, 11); } }
	for (const r of W.rail ? W.rail.pts.reduce((o, _, i, a) => (i % 3 ? o : [...o, [a[i], a[i + 2]]]), []) : []) { block(r[0], r[1], 9); walls[cell(r[0], r[1])] = 1; }
	for (const p of W.premises) for (let u = 0; u <= p.size[0]; u += 4) for (let w = 0; w <= p.size[1]; w += 4) { block(p.origin[0] + u, p.origin[2] + w, 4); walls[cell(p.origin[0] + u, p.origin[2] + w)] = 1; }
	const ground = (x, z) => { const v = high[cell(Math.max(-half, Math.min(half, x)), Math.max(-half, Math.min(half, z)))]; return Number.isFinite(v) ? v : 60; };
	// Where cars drive, so that a gravel way can stop at the edge of the pavement.
	const lanes = new Map(), box = (x, z) => Math.floor(x / 20) * 10000 + Math.floor(z / 20);
	for (const l of W.lanes) for (let i = 0; i < l.p.length - 3; i += 3) {
		const m = Math.max(1, Math.ceil(Math.hypot(l.p[i + 3] - l.p[i], l.p[i + 5] - l.p[i + 2]) / 2));
		for (let k = 0; k < m; k++) { const t = k / m, x = l.p[i] + (l.p[i + 3] - l.p[i]) * t, z = l.p[i + 2] + (l.p[i + 5] - l.p[i + 2]) * t, b = box(x, z); if (!lanes.has(b)) lanes.set(b, []); lanes.get(b).push([x, z]); }
	}
	const driven = (x, z) => { for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (const p of lanes.get(box(x + a * 20, z + b * 20)) || []) if (Math.hypot(p[0] - x, p[1] - z) < 3.6) return true; return false; };
	const place = (w) => {
		if (w.kind === 'roof') {
			// The tallest roof near by with room for a hut and a mast.
			const r = roofs.filter((q) => Math.hypot(q.x - w.at[0], q.z - w.at[1]) < 700 && q.a > 6 && q.c > 6 && !(w.not || []).some((o) => Math.hypot(q.x - o[0], q.z - o[1]) < 60)).sort((p, q) => q.top - p.top)[0];
			return { id: w.id, name: w.name, kind: w.kind, p: [r.x, r.top, r.z], ground: ground(r.x, r.z), height: Math.max(8, w.height - (r.top - ground(r.x, r.z)), 8), turn: r.turn, half: [r.a, r.c] };
		}
		const may = [];
		const corners = W.nodes.filter((q) => Math.hypot(q.p[0] - w.at[0], q.p[2] - w.at[1]) < 1200);
		const streets = roads.filter((r) => r[2] !== 'freeway' && r[2] !== 'ramp' && Math.hypot(r[0] - w.at[0], r[1] - w.at[1]) < 1150 && !corners.some((q) => Math.hypot(q.p[0] - r[0], q.p[2] - r[1]) < (q.sig >= 0 ? 55 : 25)));
		for (let x = w.at[0] - 700; x <= w.at[0] + 700; x += 10) for (let z = w.at[1] - 700; z <= w.at[1] + 700; z += 10) {
			let ok = true, lo = 1e9, hi = -1e9;
			for (let a = -LOT; a <= LOT && ok; a += 4.75) for (let b = -LOT; b <= LOT; b += 4.75) { if (blocked[cell(x + a, z + b)]) { ok = false; break; } const g = ground(x + a, z + b); lo = Math.min(lo, g); hi = Math.max(hi, g); }
			if (!ok || hi - lo > 1.6 || lo < 45) continue;
			let near = 1e9;
			for (const r of streets) near = Math.min(near, Math.hypot(r[0] - x, r[1] - z));
			if (near <= 75) may.push({ x, z, lo, hi, score: Math.hypot(x - w.at[0], z - w.at[1]) + (hi - lo) * 60 - (lo - 60) * 6 + near });
		}
		// The best few hundred of them are looked at closely: how wooded they are, and whether a van can get there in
		// a straight line from a street without going through a house or a tree.
		let best = null;
		for (const c of may.sort((p, q) => p.score - q.score)) {
			if (best && c.score >= best.score) break;
			const by = trees.filter((t) => Math.hypot(t[0] - c.x, t[1] - c.z) < 85), score = c.score + by.filter((t) => Math.hypot(t[0] - c.x, t[1] - c.z) < 11).length * 140;
			if (best && score >= best.score) continue;
			const way = streets.map((r) => [r[0] - c.x, r[1] - c.z]).filter((v) => Math.hypot(...v) < 80).sort((p, q) => Math.hypot(...p) - Math.hypot(...q)).find((v) => {
				const d = Math.hypot(...v), u = [v[0] / d, v[1] / d];
				for (let k = LOT; k < d - 8; k += 2.5) for (const o of [-3, 0, 3]) if (walls[cell(c.x + u[0] * k - u[1] * o, c.z + u[1] * k + u[0] * o)]) return false;
				return !by.some((t) => { const p = [t[0] - c.x, t[1] - c.z], along = p[0] * u[0] + p[1] * u[1]; return along > 0 && along < d - 4 && Math.abs(p[0] * u[1] - p[1] * u[0]) < 3.4; });
			});
			if (!way) continue;
			const d = Math.hypot(...way), u = [way[0] / d, way[1] / d];
			let edge = LOT;
			while (edge < d && !driven(c.x + u[0] * edge, c.z + u[1] * edge)) edge += 0.5;
			// The van stands between the gate and the sidewalk.
			if (edge >= 34) best = { ...c, score, way: [u[0] * edge, u[1] * edge] };
		}
		if (!best) throw new Error(`no room for the ${w.name} site`);
		// The gate looks toward the street.
		return { id: w.id, name: w.name, kind: w.kind, p: [best.x, best.hi, best.z], ground: best.lo, height: w.height, turn: Math.atan2(-best.way[0], -best.way[1]), road: [best.x + best.way[0], best.z + best.way[1]] };
	};
	return { W, half, ground, place, block, lamps, tower };
}

export function writeRadio(dir, districtAt, map = survey(dir), want = WANT) {
	const { half, ground, place } = map, sites = want.map(place);
	const m = Math.round(half * 2 / STEP) + 1, h = Buffer.alloc(m * m * 2);
	let cover = '';
	const letter = { downtown: 'D', urban: 'U', mill: 'M', industrial: 'I', office: 'O', retail: 'T', suburb: 'S', rural: 'R' };
	for (let j = 0; j < m; j++) for (let i = 0; i < m; i++) {
		const x = i * STEP - half, z = j * STEP - half;
		h.writeUInt16LE(Math.round(ground(x, z) * 10), (j * m + i) * 2);
		cover += letter[districtAt([x, z])] || 'U';
	}
	const out = { format: 1, step: STEP, n: m, half, sites, cover, heights: h.toString('base64') };
	fs.writeFileSync(path.join(dir, 'radio.json'), JSON.stringify(out));
	return sites;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const id = process.argv[2] || 'merrimack', map = (await import(`./maps/${id}.mjs`)).default;
	for (const s of writeRadio(path.resolve(import.meta.dirname, '../../game/maps', id), map.districtAt, undefined, map.radio)) console.log(s.id.padEnd(10), s.kind.padEnd(9), s.p.map((v) => v.toFixed(1)).join(', '), ' ground', s.ground.toFixed(1), ' height', s.height.toFixed(1), s.half || '');
}
