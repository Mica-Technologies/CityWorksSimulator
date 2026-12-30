// Whether everything in a built map lies and stands on the ground as it is drawn: no gap to look into under the edge of a
// sidewalk or of a lawn beside one, on the side of the street or the other; no signal pole or cabinet on a foundation
// in the air; the wheels of every parked car on what is under them; and every way of the traffic on the pavement.
// What wheels stand on is not what is drawn, but made with it: beside a walk it may not be lower either, or a truck that
// puts a wheel over the edge does not get out again.
// The ways of riders through a junction are made by the game: world_test.gd looks at those.
//   node tools/world/ground_check.mjs game/maps/merrimack [another map] [--all]
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { readWorld } from './regions.mjs';

const CELL = 4, MATS = ['concrete', 'grass', 'asphalt', 'kerb', 'ground', 'flat', 'stone'];
// What is let go, in meters. A walk is 15 cm over the pavement and has a kerb there: more than that has to be closed.
export const LIMITS = { walk: 0.2, paving: 0.35, lawn: 0.4, foundation: 0.25, foot: 0.7, cabinet: 0.35, wheel: 0.25, 'wheel off a yard': 0.35, car: 0.1, junction: 0.05, lane: 0.12, bicycle: 0.12 };

/** The triangles of one square, found by where they are. */
function square(file) {
	const b = zlib.inflateSync(fs.readFileSync(file).subarray(4)), l = b.readUInt32LE(0), head = JSON.parse(b.subarray(8, 8 + l)), o = 8 + l, tri = [], cells = new Map();
	for (const s of head.surfaces) {
		const mat = MATS.indexOf(s.mat);
		if (mat < 0) continue;
		const f = (at, i) => b.readFloatLE(o + at + i * 4);
		for (let q = 0; q < s.i; q += 3) {
			const v = [0, 1, 2].map((e) => b.readInt32LE(o + s.at[4] + (q + e) * 4)), id = tri.length, t = [mat, 0, 0, 0, 0, 0, 0, 0, 0, 0, f(s.at[3], v[0] * 2)];
			for (let e = 0; e < 3; e++) for (let k = 0; k < 3; k++) t[1 + e * 3 + k] = f(s.at[0], v[e] * 3 + k);
			tri.push(t);
			for (let i = Math.floor(Math.min(t[1], t[4], t[7]) / CELL); i <= Math.floor(Math.max(t[1], t[4], t[7]) / CELL); i++) for (let j = Math.floor(Math.min(t[3], t[6], t[9]) / CELL); j <= Math.floor(Math.max(t[3], t[6], t[9]) / CELL); j++) {
				const k = i * 100000 + j, c = cells.get(k);
				if (c) c.push(id); else cells.set(k, [id]);
			}
		}
	}
	// The faces that are solid, by themselves.
	const hard = [], solid = new Map();
	if (head.faces) for (let q = 0; q < head.faces.n; q += 3) {
		const t = [0, ...Array.from({ length: 9 }, (_, e) => b.readFloatLE(o + head.faces.at + (q * 3 + e) * 4))], id = hard.length;
		hard.push(t);
		for (let i = Math.floor(Math.min(t[1], t[4], t[7]) / CELL); i <= Math.floor(Math.max(t[1], t[4], t[7]) / CELL); i++) for (let j = Math.floor(Math.min(t[3], t[6], t[9]) / CELL); j <= Math.floor(Math.max(t[3], t[6], t[9]) / CELL); j++) {
			const k = i * 100000 + j, c = solid.get(k);
			if (c) c.push(id); else solid.set(k, [id]);
		}
	}
	const cars = [];
	for (const q of head.instances) if (q.name.startsWith('car_')) for (let k = 0; k < q.n; k++) cars.push([q.name, Array.from({ length: 16 }, (_, e) => b.readFloatLE(o + q.at + k * 64 + e * 4))]);
	return { tri, cells, hard, solid, cars };
}

/** Looks at a built map; says what is wrong as {kind: [[how much, x, y, z, what]]} and how many of each it looked at. */
export function look(dir) {
	const w = readWorld(dir), list = new Set(fs.readdirSync(path.join(dir, 'chunks'))), held = new Map(), bad = {}, seen = {}, worst = {}, holes = [];
	// What stands or runs in each square, so that no more than a few of them are held at once.
	const jobs = new Map(), key = (x, z) => `${Math.floor((x + w.half) / w.chunk)}_${Math.floor((z + w.half) / w.chunk)}`;
	const ask = (x, z, job) => { const k = key(x, z); if (!jobs.has(k)) jobs.set(k, []); jobs.get(k).push(job); };
	const get = (k) => { if (!held.has(k)) held.set(k, list.has(`${k}.bin`) ? square(path.join(dir, 'chunks', `${k}.bin`)) : null); return held.get(k); };
	const said = (kind, gap, x, y, z, what = '') => {
		seen[kind] = (seen[kind] || 0) + 1;
		if (Math.abs(gap) > Math.abs(worst[kind]?.[0] || 0)) worst[kind] = [gap, x, y, z, what];
		if (Math.abs(gap) > LIMITS[kind]) (bad[kind] ||= []).push([gap, x, y, z, what]);
	};
	const by = (x, z, use, hard = false) => {
		const [ci, cj] = key(x, z).split('_').map(Number), k = Math.floor(x / CELL) * 100000 + Math.floor(z / CELL);
		for (let i = ci - 1; i <= ci + 1; i++) for (let j = cj - 1; j <= cj + 1; j++) { const s = get(`${i}_${j}`); if (s) for (const id of (hard ? s.solid : s.cells).get(k) || []) use((hard ? s.hard : s.tri)[id]); }
	};
	const heights = (x, z, mat = -1, hard = false) => {
		const out = [];
		by(x, z, (t) => {
			if (mat >= 0 && t[0] !== mat) return;
			const d = (t[6] - t[9]) * (t[1] - t[7]) + (t[7] - t[4]) * (t[3] - t[9]);
			if (Math.abs(d) < 1e-7) return;
			const a = ((t[6] - t[9]) * (x - t[7]) + (t[7] - t[4]) * (z - t[9])) / d, b = ((t[9] - t[3]) * (x - t[7]) + (t[1] - t[7]) * (z - t[9])) / d;
			if (a > -1e-4 && b > -1e-4 && a + b < 1.0001) out.push(a * t[2] + b * t[5] + (1 - a - b) * t[8]);
		}, hard);
		return out;
	};
	/** What is under a thing: the highest that is not far over it. */
	const under = (x, z, y) => Math.max(-1e9, ...heights(x, z).filter((h) => h < y + 1.2));
	/** Whether a wall goes down from a place. */
	const walled = (x, y, z) => {
		let is = false;
		by(x, z, (t) => {
			if (is || Math.max(t[2], t[5], t[8]) < y - 0.1 || Math.min(t[2], t[5], t[8]) > y - 0.15) return;
			for (const [a, b] of [[1, 4], [4, 7], [7, 1]]) {
				const ux = t[b] - t[a], uz = t[b + 2] - t[a + 2], c = a === 1 ? 7 : a === 4 ? 1 : 4, L = Math.hypot(ux, uz);
				if (L < 0.03 || Math.abs((t[c] - t[a]) * uz - (t[c + 2] - t[a + 2]) * ux) / L > 0.12) continue;
				const k = Math.min(1, Math.max(0, ((x - t[a]) * ux + (z - t[a + 2]) * uz) / L / L));
				if (Math.hypot(t[a] + ux * k - x, t[a + 2] + uz * k - z) < 0.14) is = true;
			}
		});
		return is;
	};
	for (const s of w.signals) {
		for (const p of s.poles) if (p.kind === 'mast') ask(p.p[0], p.p[2], () => {
			// On a bank it is seen from below. It goes down 0.8 m.
			let g = 0, sum = 0;
			for (let k = 0; k < 8; k++) { const h = p.p[1] - under(p.p[0] + Math.cos(k * Math.PI / 4) * 0.5, p.p[2] + Math.sin(k * Math.PI / 4) * 0.5, p.p[1]); g = Math.max(g, h); sum += Math.max(0, h); }
			said('foundation', sum / 8, ...p.p, s.name);
			said('foot', g, ...p.p, s.name);
		});
		const p = s.cabinet.p;
		ask(p[0], p[2], () => said('cabinet', Math.max(0, p[1] - under(p[0], p[2], p[1])), ...p, s.name));
	}
	const along = (kind, p, what) => {
		for (let i = 0; i + 5 < p.length; i += 3) {
			const n = Math.max(1, Math.ceil(Math.hypot(p[i + 3] - p[i], p[i + 5] - p[i + 2])));
			for (let k = 0; k < n; k++) {
				const [x, y, z] = [0, 1, 2].map((e) => p[i + e] + (p[i + 3 + e] - p[i + e]) * k / n);
				ask(x, z, () => { let g = null; for (const h of heights(x, z, 2)) if (g === null || Math.abs(y - h) < Math.abs(g)) g = y - h; if (g !== null) said(kind, g, x, y, z, what); });
			}
		}
	};
	for (const l of w.lanes) { along('lane', l.p, w.edges[l.e].name); for (const x of l.next) along('junction', x.p, `${w.edges[l.e].name}, ${x.mv}`); }
	for (const e of w.edges) if (e.bike) for (const t of e.bike.t) along('bicycle', t, e.name);
	const names = [...list].map((f) => f.replace('.bin', '').split('_').map(Number)).sort((a, b) => a[0] - b[0] || a[1] - b[1]), rim = w.half - 20, gates = w.nodes.filter((n) => n.ctl === 'gate').map((n) => n.p);
	for (const [i, j] of names) {
		for (const k of held.keys()) if (Number(k.split('_')[0]) < i - 1) held.delete(k);
		const s = get(`${i}_${j}`);
		for (const job of jobs.get(`${i}_${j}`) || []) job();
		jobs.delete(`${i}_${j}`);
		for (const [name, m] of s.cars) {
			let g = 0;
			for (const a of [-0.8, 0.8]) for (const b of [-1.35, 1.35]) { const y = m[7] + m[4] * a + m[6] * b, h = y - under(m[3] + m[0] * a + m[2] * b, m[11] + m[8] * a + m[10] * b, y); if (h < 9 && Math.abs(h) > Math.abs(g)) g = h; }
			said('car', g, m[3], m[7], m[11], name);
		}
		for (const t of s.tri) {
			const kind = t[0] === 0 ? (t[10] < 0.09 ? 'walk' : t[10] > 0.15 && t[10] < 0.45 ? 'paving' : '') : t[0] === 1 ? 'lawn' : '';
			if (!kind) continue;
			const [ux, uy, uz, vx, vy, vz] = [t[4] - t[1], t[5] - t[2], t[6] - t[3], t[7] - t[1], t[8] - t[2], t[9] - t[3]], ny = Math.abs(uz * vx - ux * vz), nl = Math.hypot(uy * vz - uz * vy, ny, ux * vy - uy * vx);
			if (nl < 1e-6 || ny / nl < 0.8) continue;
			const cx = (t[1] + t[4] + t[7]) / 3, cz = (t[3] + t[6] + t[9]) / 3;
			for (const [a, b] of [[1, 4], [4, 7], [7, 1]]) {
				const ex = t[b] - t[a], ez = t[b + 2] - t[a + 2], L = Math.hypot(ex, ez), n = Math.max(1, Math.round(L)), out = (cx - t[a]) * ez - (cz - t[a + 2]) * ex > 0 ? -1 : 1;
				if (L < 0.05) continue;
				for (let q = 0; q < n; q++) {
					const u = (q + 0.5) / n, x = t[a] + ex * u, y = t[a + 1] + (t[b + 1] - t[a + 1]) * u, z = t[a + 2] + ez * u;
					if (Math.max(Math.abs(x), Math.abs(z)) > rim) continue;
					let drop = 99;
					for (const h of heights(x + ez / L * out * 0.04, z - ex / L * out * 0.04)) if (h < y + 0.4) drop = Math.min(drop, y - h);
					// Farther down than this it is a bridge. A street that leaves the map is cut off there.
					if (drop > 1.4 || (drop > LIMITS[kind] && (walled(x, y, z) || gates.some((p) => Math.hypot(p[0] - x, p[2] - z) < 24)))) drop = 0;
					said(kind, Math.max(0, drop), x, y, z);
					if (kind === 'lawn') continue;
					// How far down a wheel goes that is just past the edge, and how wide the hole is.
					const deep = (o) => { let d = 99; for (const h of heights(x + ez / L * out * o, z - ex / L * out * o, -1, true)) if (h < y + 0.4) d = Math.min(d, y - h); return d; };
					let d = deep(0.15);
					if (d > 1.4 || (d > 0.1 && walled(x, y, z)) || (d > 0.2 && gates.some((p) => Math.hypot(p[0] - x, p[2] - z) < 24))) d = 0;
					said(kind === 'walk' ? 'wheel' : 'wheel off a yard', Math.max(0, d), x, y, z);
					if (d > 0.1) {
						const own = heights(x + ez / L * out * 0.15, z - ex / L * out * 0.15, 2).some((h) => Math.abs(h - y + d) < 0.05);
						if (!own) { let wide = 0.15; while (wide < 6 && deep(wide + 0.25) > 0.1) wide += 0.25; holes.push([d, x, y, z, wide]); }
					}
				}
			}
		}
	}
	return { bad, seen, worst, holes };
}

/** Says what it found, and returns how many things are wrong. */
export function report(dir, log = console.log, all = false) {
	const { bad, seen, worst, holes } = look(dir);
	let n = 0;
	for (const [k, many] of Object.entries(seen)) {
		const l = (bad[k] || []).sort((a, b) => Math.abs(b[0]) - Math.abs(a[0])), q = worst[k] || [0];
		n += l.length;
		log(`ground, ${k}: ${many} looked at, ${l.length} off by more than ${LIMITS[k]} m, the worst ${q[0].toFixed(2)}`);
		const told = [];
		for (const v of l) { if (told.length >= (all ? 40 : 5)) break; if (told.some((o) => Math.hypot(o[1] - v[1], o[3] - v[3]) < 40)) continue; told.push(v); log(`     ${v[0].toFixed(2)} m at ${v.slice(1, 4).map((c) => c.toFixed(1)).join(', ')} ${v[4]}`); }
	}
	const much = holes.filter((h) => h[0] > 0.2), mean = (l, k) => l.reduce((a, h) => a + h[k], 0) / (l.length || 1);
	log(`ground, beside a walk where no road is: ${holes.length} places more than 0.1 m down, ${much.length} more than 0.2 m, these ${mean(much, 0).toFixed(2)} m deep and ${mean(much, 4).toFixed(1)} m wide`);
	if (process.env.HOLES) fs.writeFileSync(process.env.HOLES, JSON.stringify(holes));
	return n;
}

if (process.argv[1] && path.resolve(process.argv[1]) === import.meta.filename) {
	let n = 0;
	for (const dir of process.argv.slice(2).filter((a) => !a.startsWith('--'))) { console.log(dir.split(/[\\/]/).pop()); n += report(dir, console.log, process.argv.includes('--all')); }
	console.log(n ? `${n} things do not lie on the ground` : 'everything lies on the ground');
	process.exit(n ? 1 : 0);
}
