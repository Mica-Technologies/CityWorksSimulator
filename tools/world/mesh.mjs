// Mesh writing: surfaces that grow a triangle at a time, and the packed files the game loads.
// A vertex is position (3), normal (3), uv (2), uv2 (2), all 32-bit floats. The "flat" material
// reads its colour from them: uv = red, green; uv2 = blue, roughness (2 + roughness: the
// instance's own colour instead).
import zlib from 'node:zlib';
import fs from 'node:fs';

export class Surface {
	/** `before` counts the points that wait elsewhere: see spill.mjs. */
	constructor() { this.v = []; this.i = []; this.before = 0; }
	get count() { return this.before + this.v.length / 10; }
	vert(p, n, uv = [0, 0], uv2 = [0, 0]) {
		this.v.push(p[0], p[1], p[2], n[0], n[1], n[2], uv[0], uv[1], uv2[0], uv2[1]);
		return this.before + this.v.length / 10 - 1;
	}
	/** Clockwise seen from the front, as Godot draws them. */
	tri(a, b, c) { this.i.push(a, b, c); }
	/** A flat four-sided face, corners clockwise from the front; its normal comes from them. */
	quad(a, b, c, d, uvs = null, uv2 = [0, 0], normal = null) {
		const n = normal || faceNormal(a, b, c, d);
		const u = uvs || [[0, 0], [0, 0], [0, 0], [0, 0]];
		const k = [a, b, c, d].map((p, i) => this.vert(p, n, u[i], uv2));
		this.tri(k[0], k[1], k[2]);
		this.tri(k[0], k[2], k[3]);
	}
}

export function faceNormal(a, b, c, d) {
	const e = [c[0] - a[0], c[1] - a[1], c[2] - a[2]], f = [d[0] - b[0], d[1] - b[1], d[2] - b[2]];
	const n = [f[1] * e[2] - f[2] * e[1], f[2] * e[0] - f[0] * e[2], f[0] * e[1] - f[1] * e[0]];
	const l = Math.hypot(...n) || 1;
	return n.map((v) => v / l);
}

/**
 * What a color stands for, where it is more than paint: the game's flat.gdshader reads it off the roughness, which this is
 * added to. 8 bare galvanized steel, 10 weathered wood with its grain upright, 12 the same lying along x, 14 shingles, 16 paint that
 * rust runs down, 18 wood lying along z.
 */
export const made = (color, of) => Object.assign([...color], { made: of });
export const STEEL = 8, WOOD_UP = 10, WOOD_LYING = 12, SHINGLES = 14, OLD_PAINT = 16, WOOD_ACROSS = 18;

/** Surfaces by material name. */
export class Kit {
	constructor() { this.s = {}; }
	get(mat) { return (this.s[mat] ||= new Surface()); }
	/** A box in local space with colour c, turned by yaw about its own middle. */
	box(lo, hi, c, rough = 0.8, skip = '') {
		rough += c.made || 0;
		const s = this.get('flat'), uv = [[c[0], c[1]], [c[0], c[1]], [c[0], c[1]], [c[0], c[1]]], u2 = [c[2], rough];
		const [x0, y0, z0] = lo, [x1, y1, z1] = hi;
		if (!skip.includes('f')) s.quad([x1, y1, z0], [x0, y1, z0], [x0, y0, z0], [x1, y0, z0], uv, u2, [0, 0, -1]);
		if (!skip.includes('b')) s.quad([x0, y1, z1], [x1, y1, z1], [x1, y0, z1], [x0, y0, z1], uv, u2, [0, 0, 1]);
		if (!skip.includes('l')) s.quad([x0, y1, z0], [x0, y1, z1], [x0, y0, z1], [x0, y0, z0], uv, u2, [-1, 0, 0]);
		if (!skip.includes('r')) s.quad([x1, y1, z1], [x1, y1, z0], [x1, y0, z0], [x1, y0, z1], uv, u2, [1, 0, 0]);
		if (!skip.includes('t')) s.quad([x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1], uv, u2, [0, 1, 0]);
		if (!skip.includes('u')) s.quad([x0, y0, z1], [x1, y0, z1], [x1, y0, z0], [x0, y0, z0], uv, u2, [0, -1, 0]);
	}
	/** A tapered tube along a line of points, radius at each. */
	tube(pts, radii, c, rough = 0.5, sides = 8, cap = true, mat = 'flat') {
		if (mat === 'flat') rough += c.made || 0;
		const s = this.get(mat);
		let prev = null;
		for (let k = 0; k < pts.length; k++) {
			const a = pts[Math.max(0, k - 1)], b = pts[Math.min(pts.length - 1, k + 1)];
			let d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
			const l = Math.hypot(...d) || 1;
			d = d.map((v) => v / l);
			const up = Math.abs(d[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0];
			let u = [up[1] * d[2] - up[2] * d[1], up[2] * d[0] - up[0] * d[2], up[0] * d[1] - up[1] * d[0]];
			const ul = Math.hypot(...u);
			u = u.map((v) => v / ul);
			const w = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]];
			const r = Array.isArray(radii) ? radii[k] : radii;
			const ring = [];
			for (let j = 0; j < sides; j++) {
				const t = (j / sides) * Math.PI * 2, n = [0, 1, 2].map((q) => u[q] * Math.cos(t) + w[q] * Math.sin(t));
				ring.push(s.vert([0, 1, 2].map((q) => pts[k][q] + n[q] * r), n, [c[0], c[1]], [c[2], rough]));
			}
			if (prev) for (let j = 0; j < sides; j++) {
				const j2 = (j + 1) % sides;
				s.tri(prev[j], ring[j], ring[j2]);
				s.tri(prev[j], ring[j2], prev[j2]);
			}
			prev = ring;
			if (cap && (k === 0 || k === pts.length - 1)) {
				// Both ends: from below, a tube open at its foot is looked straight through. Their points are their
				// own, for the light falls on an end as on something flat.
				const e = k ? 1 : -1, q = [c[0], c[1]], v = [c[2], rough], n = d.map((x) => x * e), m = s.vert(pts[k], n, q, v);
				const rim = ring.map((o) => s.vert(s.v.slice(o * 10, o * 10 + 3), n, q, v));
				for (let j = 0; j < sides; j++) { const a = rim[j], b = rim[(j + 1) % sides]; s.tri(m, e > 0 ? b : a, e > 0 ? a : b); }
			}
		}
	}
}

/** Packs surfaces, instances and collision into one compressed file; a promise, so many squeeze at once. */
export function pack({ surfaces = {}, instances = {}, faces = null, boxes = null, extra = {} }) {
	const parts = [], head = { surfaces: [], instances: [], ...extra };
	let off = 0;
	const put = (typed) => {
		const b = Buffer.from(typed.buffer, typed.byteOffset, typed.byteLength);
		parts.push(b);
		const at = off;
		off += b.length;
		return at;
	};
	for (const [mat, s] of Object.entries(surfaces)) {
		if (!s.i.length) continue;
		const n = s.count, P = new Float32Array(n * 3), N = new Float32Array(n * 3), U = new Float32Array(n * 2), V = new Float32Array(n * 2);
		for (let k = 0; k < n; k++) {
			const o = k * 10;
			P[k * 3] = s.v[o]; P[k * 3 + 1] = s.v[o + 1]; P[k * 3 + 2] = s.v[o + 2];
			// Rounded, so the file packs down well.
			N[k * 3] = Math.round(s.v[o + 3] * 256) / 256; N[k * 3 + 1] = Math.round(s.v[o + 4] * 256) / 256; N[k * 3 + 2] = Math.round(s.v[o + 5] * 256) / 256;
			U[k * 2] = s.v[o + 6]; U[k * 2 + 1] = s.v[o + 7];
			V[k * 2] = s.v[o + 8]; V[k * 2 + 1] = s.v[o + 9];
		}
		head.surfaces.push({ mat, n, i: s.i.length, at: [put(P), put(N), put(U), put(V), put(new Int32Array(s.i))] });
	}
	for (const [name, list] of Object.entries(instances)) if (list.length) head.instances.push({ name, n: list.length / 16, at: put(new Float32Array(list)) });
	if (faces && faces.length) head.faces = { n: faces.length / 3, at: put(new Float32Array(faces)) };
	if (boxes && boxes.length) head.boxes = { n: boxes.length / 7, at: put(new Float32Array(boxes)) };
	let json = Buffer.from(JSON.stringify(head));
	json = Buffer.concat([json, Buffer.alloc((4 - (json.length % 4)) % 4, 32)]);
	const lead = Buffer.alloc(8);
	lead.writeUInt32LE(json.length, 0);
	lead.writeUInt32LE(8 + json.length + off, 4);
	const raw = Buffer.concat([lead, json, ...parts]);
	return new Promise((done, fail) => zlib.deflate(raw, { level: 6 }, (err, z) => {
		if (err) return fail(err);
		const out = Buffer.alloc(4 + z.length);
		out.writeUInt32LE(raw.length, 0);
		z.copy(out, 4);
		done(out);
	}));
}

export function save(file, buf) { fs.writeFileSync(file, buf); return buf.length; }
