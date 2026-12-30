// Whether the lanes of a built map are free, by what is drawn: a truck goes along every lane, through every junction and over
// both sides of the freeway, and nothing that was drawn may reach into the room it takes. build.mjs asks the same of the
// things it puts up (clearway.mjs); this looks at the finished squares and so also finds what nobody told it about.
//   node tools/world/clear_check.mjs game/maps/merrimack [another map]
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';
import { readWorld } from './regions.mjs';
import { line } from './line.mjs';

/** Half the truck's width, from how high over the lane to how high, and the cells its way is noted in. */
const HALF = 1.25, LOW = 0.45, HIGH = 4.27, CELL = 0.5, EDGE = 60;
/** The middle of each lane of the freeway and of its shoulder, from the middle of the median. */
const FREEWAY = [3.8, 6.2, 9.9, 13.6, 16.8];

const read = (file) => { const b = zlib.inflateSync(fs.readFileSync(file).subarray(4)), l = b.readUInt32LE(0); return { b, head: JSON.parse(b.subarray(8, 8 + l)), o: 8 + l }; };

export async function check(dir, log = () => {}) {
	const w = readWorld(dir), id = path.basename(dir), at = path.join(path.dirname(fileURLToPath(import.meta.url)), 'maps', `${id}.mjs`), def = fs.existsSync(at) ? (await import(at)).default : {};
	const N = Math.round(2 * w.half / w.chunk), lanes = Array.from({ length: N * N }, () => []), file = (x, y, z) => {
		for (let i = Math.max(0, Math.floor((x - EDGE + w.half) / w.chunk)); i <= Math.min(N - 1, Math.floor((x + EDGE + w.half) / w.chunk)); i++) for (let j = Math.max(0, Math.floor((z - EDGE + w.half) / w.chunk)); j <= Math.min(N - 1, Math.floor((z + EDGE + w.half) / w.chunk)); j++) lanes[j * N + i].push(x, y, z);
	};
	let metres = 0;
	const drive = (p) => { for (let k = 3; k < p.length; k += 3) { const L = Math.hypot(p[k] - p[k - 3], p[k + 2] - p[k - 1]), n = Math.max(1, Math.ceil(L / 0.8)); metres += L; for (let i = 0; i < n; i++) { const t = i / n; file(p[k - 3] + (p[k] - p[k - 3]) * t, p[k - 2] + (p[k + 1] - p[k - 2]) * t, p[k - 1] + (p[k + 2] - p[k - 1]) * t); } } };
	for (const L of w.lanes) { drive(L.p); for (const x of L.next || []) if (x.p) drive(x.p); }
	// How high the freeway lies is only in what is drawn: the pavement under its middle lanes.
	const held = new Map(), square = (i, j) => { const k = j * N + i; if (!held.has(k)) { if (held.size > 40) held.delete(held.keys().next().value); const f = path.join(dir, 'chunks', `${i}_${j}.bin`); held.set(k, fs.existsSync(f) ? read(f) : null); } return held.get(k); };
	if (def.freeway) {
		const f = line(def.freeway, w.half);
		for (let s = f.a; s < f.b - 1; s += 10) {
			const m = f.mid(s, 5), q = square(Math.min(N - 1, Math.max(0, Math.floor((m[0] + w.half) / w.chunk))), Math.min(N - 1, Math.max(0, Math.floor((m[1] + w.half) / w.chunk)))), y = [];
			for (const e of [s, s + 10]) {
				const p = f.at(e, 2.5);
				let best = null;
				for (const S of q?.head.surfaces || []) if (S.mat === 'asphalt') for (let v = 0; v < S.n; v++) { const x = q.b.readFloatLE(q.o + S.at[0] + v * 12), z = q.b.readFloatLE(q.o + S.at[0] + v * 12 + 8); if (Math.abs(x - p[0]) < 0.3 && Math.abs(z - p[1]) < 0.3) { const h = q.b.readFloatLE(q.o + S.at[0] + v * 12 + 4); best = best === null ? h : Math.min(best, h); } }
				y.push(best);
			}
			if (y[0] === null || y[1] === null) continue;
			for (const o of FREEWAY) for (const m2 of [1, -1]) { const a = f.at(s, m2 * o), b = f.at(s + 10, m2 * o); drive([a[0], y[0], a[1], b[0], y[1], b[1]]); }
		}
	}
	held.clear();
	const bad = [], G = Math.ceil((w.chunk + 2 * EDGE) / CELL), R = Math.ceil(HALF / CELL);
	let looked = 0;
	for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
		const own = lanes[j * N + i], f = path.join(dir, 'chunks', `${i}_${j}.bin`);
		if (!own.length || !fs.existsSync(f)) continue;
		// The height of the lane in each cell that a truck covers; two of them where one street passes over another.
		const x0 = i * w.chunk - w.half - EDGE, z0 = j * w.chunk - w.half - EDGE, A = new Float32Array(G * G).fill(NaN), B = new Float32Array(G * G).fill(NaN);
		for (let k = 0; k < own.length; k += 3) {
			const x = own[k], y = own[k + 1], z = own[k + 2], u = Math.floor((x - x0) / CELL), v = Math.floor((z - z0) / CELL);
			for (let b = Math.max(0, v - R); b <= Math.min(G - 1, v + R); b++) for (let a = Math.max(0, u - R); a <= Math.min(G - 1, u + R); a++) {
				if (Math.hypot((a + 0.5) * CELL + x0 - x, (b + 0.5) * CELL + z0 - z) > HALF) continue;
				const c = b * G + a;
				if (Number.isNaN(A[c]) || Math.abs(A[c] - y) < 2) A[c] = Number.isNaN(A[c]) ? y : Math.max(A[c], y); else B[c] = Number.isNaN(B[c]) ? y : Math.max(B[c], y);
			}
		}
		const { b, head, o } = read(f);
		/** How high over a lane a place is, where that is in the way; else null. */
		const over = (x, y, z) => {
			const u = Math.floor((x - x0) / CELL), v = Math.floor((z - z0) / CELL);
			if (u < 0 || v < 0 || u >= G || v >= G) return null;
			for (const F of [A, B]) { const h = y - F[v * G + u]; if (h > LOW && h < HIGH) return h; }
			return null;
		};
		for (const s of head.surfaces) {
			const P = new Float32Array(b.buffer.slice(b.byteOffset + o + s.at[0], b.byteOffset + o + s.at[0] + s.n * 12)), I = new Int32Array(b.buffer.slice(b.byteOffset + o + s.at[4], b.byteOffset + o + s.at[4] + s.i * 4));
			let last = null;
			for (let t = 0; t < s.i; t += 3) {
				const [p, q, r] = [I[t] * 3, I[t + 1] * 3, I[t + 2] * 3];
				looked++;
				// Points all over the triangle, so close that none of it slips between two cells.
				const long = Math.max(Math.hypot(P[p] - P[q], P[p + 1] - P[q + 1], P[p + 2] - P[q + 2]), Math.hypot(P[r] - P[q], P[r + 1] - P[q + 1], P[r + 2] - P[q + 2]), Math.hypot(P[p] - P[r], P[p + 1] - P[r + 1], P[p + 2] - P[r + 2])), n = Math.min(120, Math.ceil(long / 0.4));
				const cx = Math.max(0, Math.floor((Math.min(P[p], P[q], P[r]) - x0) / CELL)), dx = Math.min(G - 1, Math.floor((Math.max(P[p], P[q], P[r]) - x0) / CELL)), cz = Math.max(0, Math.floor((Math.min(P[p + 2], P[q + 2], P[r + 2]) - z0) / CELL)), dz = Math.min(G - 1, Math.floor((Math.max(P[p + 2], P[q + 2], P[r + 2]) - z0) / CELL)), lo = Math.min(P[p + 1], P[q + 1], P[r + 1]), hi = Math.max(P[p + 1], P[q + 1], P[r + 1]);
				let near = false;
				for (let v = cz; v <= dz && !near; v++) for (let u = cx; u <= dx && !near; u++) for (const F of [A, B]) { const h = F[v * G + u]; if (hi > h + LOW && lo < h + HIGH) near = true; }
				if (!near) continue;
				search: for (let c = 0; c <= n; c++) for (let d = 0; d <= n - c; d++) {
					const e = c / n, g = d / n, k = 1 - e - g, x = P[p] * k + P[q] * e + P[r] * g, y = P[p + 1] * k + P[q + 1] * e + P[r + 1] * g, z = P[p + 2] * k + P[q + 2] * e + P[r + 2] * g;
					if (over(x, y, z) === null) continue;
					// Said once for all the pieces of one thing.
					if (!last || Math.hypot(last[0] - x, last[2] - z) > 4) { bad.push({ mat: s.mat, p: [x, y, z], up: over(x, y, z) }); last = [x, y, z]; }
					break search;
				}
			}
		}
	}
	log(`clear lanes of ${id}: a truck over ${Math.round(metres / 1000)} km of lanes past ${(looked / 1e6).toFixed(1)} M triangles; ${bad.length} things in its way`);
	return bad;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	let wrong = 0;
	for (const dir of process.argv.slice(2).filter((a) => !a.startsWith('--'))) {
		const bad = await check(dir, console.log);
		wrong += bad.length;
		for (const q of bad.slice(0, process.argv.includes('--all') ? 1e9 : 30)) console.log(`   ${q.mat} ${q.up.toFixed(2)} m over the lane at ${q.p.map((v) => v.toFixed(1)).join(', ')}`);
	}
	process.exit(wrong ? 1 : 0);
}
