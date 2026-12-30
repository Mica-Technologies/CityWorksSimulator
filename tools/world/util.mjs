// Shared maths for the world generator: seeded random numbers, noise, 2D vectors and polylines.
// Points are [x, z] in metres: x east, z south, the origin in the middle of downtown.
import zlib from 'node:zlib';
import fs from 'node:fs';

export function rng(seed) {
	let a = seed >>> 0;
	const f = () => {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
	f.range = (lo, hi) => lo + (hi - lo) * f();
	f.int = (lo, hi) => Math.floor(f.range(lo, hi + 1));
	f.pick = (list) => list[Math.min(list.length - 1, Math.floor(f() * list.length))];
	f.chance = (p) => f() < p;
	return f;
}

export function hash2(ix, iz, seed = 0) {
	let h = Math.imul(ix | 0, 374761393) + Math.imul(iz | 0, 668265263) + Math.imul(seed | 0, 1274126177);
	h = Math.imul(h ^ (h >>> 13), 1274126177);
	return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}

export function noise(x, z, seed = 0) {
	const ix = Math.floor(x), iz = Math.floor(z);
	let fx = x - ix, fz = z - iz;
	fx = fx * fx * fx * (fx * (fx * 6 - 15) + 10);
	fz = fz * fz * fz * (fz * (fz * 6 - 15) + 10);
	const a = hash2(ix, iz, seed), b = hash2(ix + 1, iz, seed);
	const c = hash2(ix, iz + 1, seed), d = hash2(ix + 1, iz + 1, seed);
	return (a + (b - a) * fx) * (1 - fz) + (c + (d - c) * fx) * fz;
}

export const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
export const add = (a, b) => [a[0] + b[0], a[1] + b[1]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1]];
export const mul = (a, k) => [a[0] * k, a[1] * k];
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1];
export const cross = (a, b) => a[0] * b[1] - a[1] * b[0];
export const len = (a) => Math.hypot(a[0], a[1]);
export const dist = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);
export const norm = (a) => { const l = len(a) || 1; return [a[0] / l, a[1] / l]; };
export const mix = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t)];
/** The direction to the right of `d` when looking along it (x east, z south). */
export const right = (d) => [-d[1], d[0]];

/** A polyline measured by distance along it. */
export class Path {
	constructor(pts) {
		this.pts = pts;
		this.s = [0];
		for (let i = 1; i < pts.length; i++) this.s.push(this.s[i - 1] + dist(pts[i - 1], pts[i]));
		this.length = this.s[this.s.length - 1];
	}
	_seg(s) {
		let lo = 0, hi = this.s.length - 2;
		while (lo < hi) {
			const m = (lo + hi + 1) >> 1;
			if (this.s[m] <= s) lo = m; else hi = m - 1;
		}
		return lo;
	}
	at(s) {
		const i = this._seg(clamp(s, 0, this.length));
		const l = this.s[i + 1] - this.s[i] || 1;
		return mix(this.pts[i], this.pts[i + 1], (s - this.s[i]) / l);
	}
	/** Unit direction at s, eased across the corners so offsets of a curve stay smooth. */
	dir(s, ease = 3) {
		const a = Math.max(0, s - ease), b = Math.min(this.length, s + ease);
		return norm(sub(this.at(b), this.at(a)));
	}
	offset(s, o) {
		return add(this.at(s), mul(right(this.dir(s)), o));
	}
	/** Stations from a to b no further apart than `step`. */
	stations(a, b, step) {
		const n = Math.max(1, Math.ceil((b - a) / step - 1e-6));
		return Array.from({ length: n + 1 }, (_, i) => a + (b - a) * i / n);
	}
	/**
	 * The line from a point every `step` metres, and more of them where it bends, so that it is nowhere further than `off`
	 * from the path itself.
	 */
	trace(step, off) {
		const s = this.stations(0, this.length, step), out = [this.at(0)];
		const fill = (a, b) => {
			const p = this.at(a), q = this.at(b), l = dist(p, q) || 1;
			let worst = off, at = null;
			for (let i = 0; i < this.pts.length; i++) if (this.s[i] > a + 0.01 && this.s[i] < b - 0.01) { const d = Math.abs(cross(sub(this.pts[i], p), sub(q, p))) / l; if (d > worst) { worst = d; at = this.s[i]; } }
			if (at !== null) { fill(a, at); fill(at, b); } else out.push(q);
		};
		for (let i = 1; i < s.length; i++) fill(s[i - 1], s[i]);
		return out;
	}
	slice(a, b) {
		const out = [this.at(a)];
		for (let i = 0; i < this.pts.length; i++) if (this.s[i] > a + 0.01 && this.s[i] < b - 0.01) out.push(this.pts[i]);
		out.push(this.at(b));
		return out;
	}
}

/** Where line p + t d meets line q + u e: t, or null when they are parallel. */
export function meet(p, d, q, e) {
	const den = cross(d, e);
	if (Math.abs(den) < 1e-6) return null;
	return cross(sub(q, p), e) / den;
}

/** A smooth curve through control points (centripetal enough for street spacing). */
export function spline(ctrl, step = 12) {
	if (ctrl.length < 3) return ctrl.slice();
	const out = [];
	const p = [sub(mul(ctrl[0], 2), ctrl[1]), ...ctrl, sub(mul(ctrl[ctrl.length - 1], 2), ctrl[ctrl.length - 2])];
	for (let i = 1; i < p.length - 2; i++) {
		const n = Math.max(1, Math.round(dist(p[i], p[i + 1]) / step));
		for (let k = 0; k < n; k++) {
			const t = k / n, t2 = t * t, t3 = t2 * t;
			out.push([0, 1].map((c) => 0.5 * (2 * p[i][c] + (p[i + 1][c] - p[i - 1][c]) * t
				+ (2 * p[i - 1][c] - 5 * p[i][c] + 4 * p[i + 1][c] - p[i + 2][c]) * t2
				+ (3 * p[i][c] - p[i - 1][c] - 3 * p[i + 1][c] + p[i + 2][c]) * t3)));
		}
	}
	out.push(ctrl[ctrl.length - 1]);
	return out;
}

const CRC = (() => {
	const t = new Uint32Array(256);
	for (let n = 0; n < 256; n++) {
		let c = n;
		for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
		t[n] = c >>> 0;
	}
	return t;
})();

/** Writes an RGB image, for looking at the plan. `n` 1 is a gray one. */
export function png(file, w, h, rgb, n = 3) {
	const raw = Buffer.alloc((w * n + 1) * h);
	for (let y = 0; y < h; y++) Buffer.from(rgb.buffer, rgb.byteOffset + y * w * n, w * n).copy(raw, y * (w * n + 1) + 1);
	const chunk = (type, data) => {
		const b = Buffer.alloc(12 + data.length);
		b.writeUInt32BE(data.length, 0);
		b.write(type, 4, 'latin1');
		data.copy(b, 8);
		let c = 0xffffffff;
		for (let i = 4; i < 8 + data.length; i++) c = CRC[(c ^ b[i]) & 255] ^ (c >>> 8);
		b.writeUInt32BE((c ^ 0xffffffff) >>> 0, 8 + data.length);
		return b;
	};
	const head = Buffer.alloc(13);
	head.writeUInt32BE(w, 0);
	head.writeUInt32BE(h, 4);
	head[8] = 8; head[9] = n === 1 ? 0 : 2;
	fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 6 })), chunk('IEND', Buffer.alloc(0))]));
}
