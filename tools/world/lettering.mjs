// Letters without a screen: reads the outlines of a TrueType font and fills them into a picture. The faces of the parking
// signs are drawn with it when a map is built, so that they are the same on every computer and cost the game one texture.
import fs from 'node:fs';

/** Opens a font. `outline(char)` gives closed curves as points, with the baseline at 0 and capitals 1 tall. */
export function openFont(file) {
	const b = fs.readFileSync(file), T = {};
	for (let i = 0; i < b.readUInt16BE(4); i++) { const o = 12 + i * 16; T[b.toString('latin1', o, o + 4)] = b.readUInt32BE(o + 8); }
	for (const t of ['head', 'loca', 'glyf', 'cmap', 'hhea', 'hmtx']) if (T[t] === undefined) throw new Error(`${file}: no ${t} table`);
	const long = b.readInt16BE(T.head + 50) === 1, wide = b.readUInt16BE(T.hhea + 34);
	const loca = (g) => (long ? b.readUInt32BE(T.loca + g * 4) : b.readUInt16BE(T.loca + g * 2) * 2);
	// The character map in format 4, which every font has for the plain letters.
	let map = -1;
	for (let i = 0; i < b.readUInt16BE(T.cmap + 2); i++) { const o = T.cmap + b.readUInt32BE(T.cmap + 8 + i * 8); if (b.readUInt16BE(o) === 4) map = o; }
	if (map < 0) throw new Error(`${file}: no plain character map`);
	const glyphOf = (c) => {
		const n = b.readUInt16BE(map + 6), end = map + 14, start = end + n + 2;
		for (let i = 0; i < n; i += 2) if (c <= b.readUInt16BE(end + i)) {
			const s = b.readUInt16BE(start + i), delta = b.readUInt16BE(start + n + i), at = start + n * 2 + i, r = b.readUInt16BE(at);
			if (c < s) return 0;
			if (!r) return (c + delta) & 0xffff;
			const g = b.readUInt16BE(at + r + (c - s) * 2);
			return g ? (g + delta) & 0xffff : 0;
		}
		return 0;
	};
	const contours = (g) => {
		let p = T.glyf + loca(g);
		if (loca(g) === loca(g + 1)) return [];
		const n = b.readInt16BE(p);
		p += 10;
		if (n < 0) {
			const out = [];
			for (let more = true; more;) {
				const flags = b.readUInt16BE(p), sub = b.readUInt16BE(p + 2), words = flags & 1;
				if (!(flags & 2)) throw new Error('a glyph placed by its points');
				const dx = words ? b.readInt16BE(p + 4) : b.readInt8(p + 4), dy = words ? b.readInt16BE(p + 6) : b.readInt8(p + 5);
				p += words ? 8 : 6;
				let m = [1, 0, 0, 1];
				const f = () => { const v = b.readInt16BE(p) / 16384; p += 2; return v; };
				if (flags & 8) { const s = f(); m = [s, 0, 0, s]; } else if (flags & 64) m = [f(), 0, 0, f()]; else if (flags & 128) m = [f(), f(), f(), f()];
				for (const c of contours(sub)) out.push(c.map(([x, y]) => [x * m[0] + y * m[2] + dx, x * m[1] + y * m[3] + dy]));
				more = !!(flags & 32);
			}
			return out;
		}
		const ends = Array.from({ length: n }, (_, i) => b.readUInt16BE(p + i * 2)), count = ends[n - 1] + 1;
		p += n * 2;
		p += 2 + b.readUInt16BE(p);
		const flags = [];
		while (flags.length < count) { const f = b[p++]; flags.push(f); if (f & 8) for (let k = b[p++]; k > 0; k--) flags.push(f); }
		const read = (short, same) => { let v = 0; return flags.map((f) => { if (f & short) v += f & same ? b[p++] : -b[p++]; else if (!(f & same)) { v += b.readInt16BE(p); p += 2; } return v; }); };
		const X = read(2, 16), Y = read(4, 32);
		return ends.map((e, i) => {
			const from = i ? ends[i - 1] + 1 : 0, q = [];
			for (let k = from; k <= e; k++) q.push({ x: X[k], y: Y[k], on: !!(flags[k] & 1) });
			// Between two points off the curve there is one on it, halfway.
			const full = [];
			q.forEach((a, k) => { const c = q[(k + 1) % q.length]; full.push(a); if (!a.on && !c.on) full.push({ x: (a.x + c.x) / 2, y: (a.y + c.y) / 2, on: true }); });
			while (!full[0].on) full.push(full.shift());
			const out = [];
			for (let k = 0; k < full.length; k++) {
				const a = full[k];
				if (a.on) { out.push([a.x, a.y]); continue; }
				const s = full[k - 1], t = full[(k + 1) % full.length];
				for (let u = 1; u < 6; u++) { const v = u / 6, w = 1 - v; out.push([w * w * s.x + 2 * w * v * a.x + v * v * t.x, w * w * s.y + 2 * w * v * a.y + v * v * t.y]); }
			}
			return out;
		});
	};
	const cap = Math.max(...contours(glyphOf(72)).flat().map((q) => q[1])), kept = new Map();
	const glyph = (ch) => {
		if (!kept.has(ch)) {
			const g = glyphOf(ch.codePointAt(0));
			if (!g) throw new Error(`the font has no "${ch}"`);
			kept.set(ch, { wide: b.readUInt16BE(T.hmtx + Math.min(g, wide - 1) * 4) / cap, lines: contours(g).map((c) => c.map(([x, y]) => [x / cap, y / cap])) });
		}
		return kept.get(ch);
	};
	return { glyph, width: (text) => [...text].reduce((w, c) => w + glyph(c).wide, 0) };
}

/** A picture of numbers from 0 to 1, drawn on in units of its own: `scale` pixels to one, y down. */
export class Sheet {
	constructor(w, h, scale) { this.w = w; this.h = h; this.scale = scale; this.v = new Float32Array(w * h); }
	/** Fills closed lines, all of them at once so that holes stay open: towards `to`, by how much of each pixel they cover. */
	fill(lines, to = 1) {
		const N = 4, k = this.scale, edges = [];
		let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
		for (const l of lines) l.forEach((p, i) => {
			const q = l[(i + 1) % l.length], a = [p[0] * k, p[1] * k], b = [q[0] * k, q[1] * k];
			x0 = Math.min(x0, a[0]); x1 = Math.max(x1, a[0]); y0 = Math.min(y0, a[1]); y1 = Math.max(y1, a[1]);
			if (a[1] !== b[1]) edges.push(a[1] < b[1] ? [a, b, 1] : [b, a, -1]);
		});
		const L = Math.max(0, Math.floor(x0)), R = Math.min(this.w, Math.ceil(x1)), row = new Float32Array(Math.max(0, R - L));
		for (let y = Math.max(0, Math.floor(y0)); y < Math.min(this.h, Math.ceil(y1)); y++) {
			row.fill(0);
			for (let j = 0; j < N; j++) {
				const at = y + (j + 0.5) / N, hits = [];
				for (const [a, b, d] of edges) if (a[1] <= at && b[1] > at) hits.push([a[0] + (b[0] - a[0]) * (at - a[1]) / (b[1] - a[1]), d]);
				hits.sort((a, b) => a[0] - b[0]);
				for (let i = 0, turn = 0; i < hits.length - 1; i++) {
					turn += hits[i][1];
					if (!turn) continue;
					const a = hits[i][0], b = hits[i + 1][0];
					for (let x = Math.max(L, Math.floor(a)); x < Math.min(R, Math.ceil(b)); x++) row[x - L] += Math.max(0, Math.min(b, x + 1) - Math.max(a, x)) / N;
				}
			}
			for (let x = L; x < R; x++) { const c = Math.min(1, row[x - L]), o = y * this.w + x; this.v[o] += (to - this.v[o]) * c; }
		}
	}
	/** One line of capitals `high` tall about the middle x, its foot at y, drawn narrower where it would be wider than `most`.
	 *  `space` is what is left of the room between two letters: the standard drawings close it up on many signs. */
	text(font, t, x, y, high, most, to = 1, space = 1) {
		const set = [];
		let pen = 0, end = null;
		for (const c of t) {
			const g = font.glyph(c), xs = g.lines.flat().map((q) => q[0]);
			if (xs.length) {
				const a = Math.min(...xs);
				if (end !== null) pen = end + (pen + a - end) * space - a;
				for (const l of g.lines) set.push(l.map(([u, v]) => [pen + u, v]));
				end = pen + Math.max(...xs);
			}
			pen += g.wide;
		}
		const all = set.flat().map((q) => q[0]), left = Math.min(...all), w = (Math.max(...all) - left) * high, squeeze = Math.min(1, most / w), lines = set.map((l) => l.map(([a, b]) => [x + ((a - left) * high - w / 2) * squeeze, y - b * high]));
		if (lines.length) this.fill(lines, to);
		return squeeze;
	}
}
