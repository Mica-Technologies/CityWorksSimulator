// Shipping containers: whose each one is, its paint and its number, and how they are stacked. What one looks like is the
// game's business (game/scripts/world/containers.gd); the map says where they stand and carries the rest in their color:
//   red + 2 * owner, green + 2 * check digit, blue + 2 * flags (FLAGS), and the number in place of alpha.
// All of this draws from dice of its own, so that a change here leaves everything else on a map where it was.
import fs from 'node:fs';
import path from 'node:path';
import { add, mul, dist, right, clamp, rng } from './util.mjs';

const { paints, owners } = JSON.parse(fs.readFileSync(path.resolve(import.meta.dirname, '../../game/data/containers.json'), 'utf8'));
export { paints, owners };
/** Half the length of a 40 ft one and of a 20 ft one, half the width, the two heights, and how high a trailer carries one. */
export const LONG = 6.096, SHORT = 3.029, WIDE = 1.219, HIGH = 2.591, CUBE = 2.896, DECK = 1.22;
export const FLAGS = { short: 1, cube: 2, upright: 4, named: 8 };
const NAMED = owners.map((o, i) => (o.name ? i : -1)).filter((i) => i >= 0), BLANK = owners.map((o, i) => (o.name ? -1 : i)).filter((i) => i >= 0);

/** The last digit of a number, by ISO 6346: letters count from 10 up without the multiples of 11, each place double the one before. */
export function check(code, number) {
	let sum = 0;
	[...code, ...String(number).padStart(6, '0')].forEach((c, i) => { const v = c >= 'A' ? c.charCodeAt(0) - 55 : Number(c); sum += (c >= 'A' ? v + Math.floor((v - 1) / 10) : v) * 2 ** i; });
	return (sum % 11) % 10;
}
/** Dice for one spot. */
const dice = (p, salt = 0) => rng((Math.round(p[0] * 7) * 73856093) ^ (Math.round(p[1] * 7) * 19349663) ^ (salt * 83492791));
const anyone = (R) => (R() < 0.42 ? R.pick(NAMED) : R.pick(BLANK));
/** One container. */
function one(R, { owner = anyone(R), cube = R() < 0.3, short = false } = {}) {
	const o = owners[owner], num = R.int(100000, 999999), cubed = cube && !short;
	return { owner, num, short, cube: cubed, high: cubed ? CUBE : HIGH, paint: paints[R.pick(o.paints)], flags: (short ? FLAGS.short : 0) + (cubed ? FLAGS.cube : 0) + (R() < 0.3 ? FLAGS.upright : 0) + (o.name && R() < 0.85 ? FLAGS.named : 0) };
}
const color = (q) => [q.paint[0] + 2 * q.owner, q.paint[1] + 2 * check(owners[q.owner].code, q.num), q.paint[2] + 2 * q.flags];
/** It lies as the ground does, as long as that is nearly level. */
const lie = (H, p, y) => (q) => y + clamp(H.roadY(q) - H.roadY(p), -0.03, 0.03);
/** Puts one down with its doors toward `f`, never quite in line with the next. */
function put(H, R, p, f, y, q) {
	const a = R.range(-0.004, 0.004), g = [f[0] - f[1] * a, f[1] + f[0] * a], at = add(add(p, mul(f, R.range(-0.05, 0.05))), mul(right(f), R.range(-0.03, 0.03)));
	H.put('container', at, y, g, 1, color(q), q.num, lie(H, p, y));
}

/** What a stack looks like from far off: a box in the color of each layer, without what its four neighbors hide, which are `beside` high. */
function far(kit, p, f, half, y, tiers, beside) {
	const S = kit.get('flat'), r = right(f), at = (a, b, h) => { const q = add(add(p, mul(f, a * half)), mul(r, b * WIDE)); return [q[0], y + h, q[1]]; };
	// The walls are darker than the paint: half of a fold is in the shade.
	const uv = (c, k) => Array(4).fill([c[0] * k, c[1] * k]);
	[[1, 0], [-1, 0], [0, 1], [0, -1]].forEach(([a, b], side) => {
		let from = 0;
		for (let k = 0, h = 0; k < tiers.length; k++) {
			const top = h + tiers[k].high, same = k + 1 < tiers.length && tiers[k + 1].paint === tiers[k].paint;
			if (top <= beside[side] + 0.1) { h = from = top; continue; }
			if (!same) {
				const c = tiers[k].paint, lo = from ? from : -0.6, v = a ? [[a, a], [a, -a]] : [[-b, b], [b, b]], n = [f[0] * a + r[0] * b, 0, f[1] * a + r[1] * b];
				S.quad(at(...v[0], top), at(...v[1], top), at(...v[1], lo), at(...v[0], lo), uv(c, 0.95), [c[2] * 0.95, 0.75], n);
				from = top;
			}
			h = top;
		}
	});
	const t = tiers.at(-1).paint.map((v) => v * 0.8 + 0.02), h = tiers.reduce((n, q) => n + q.high, 0);
	S.quad(at(-1, 1, h), at(1, 1, h), at(1, -1, h), at(-1, -1, h), uv(t, 1), [t[2], 0.9], [0, 1, 0]);
}
/** One by itself: on the ground, or on a trailer that waits for its truck. */
export function single(H, p, f, y, trailer = false) {
	const R = dice(p, 3), q = one(R, { short: !trailer && R() < 0.3 }), half = q.short ? SHORT : LONG, up = y + (trailer ? DECK : 0);
	put(H, R, p, f, up, q);
	if (trailer) H.put('container_trailer', p, y, f, 1, [1, 1, 1], 1, lie(H, p, y));
	H.box(p, y + (up - y + q.high) / 2, f, WIDE, (up - y + q.high) / 2, half);
	far(H.chunkAt(p).far, p, f, half, up, [q], [0, 0, 0, 0]);
}
/**
 * Rows of stacks. `at(c, r)` is the middle of a place, or null for a gap, `high(c, r)` how many stand there, `f` the way
 * they lie. A few rows together often belong to one owner, and all look the same way; the rest are as they came.
 */
export function stacks(H, cols, rows, at, high, f, floor = H.roadY) {
	const all = [], get = (c, r) => (c < 0 || r < 0 || c >= cols || r >= rows ? null : all[c * rows + r]);
	for (let c = 0; c < cols; c++) for (let r = 0; r < rows; r++) {
		const p = at(c, r), n = p ? high(c, r) : 0;
		if (!n) { all.push(null); continue; }
		const G = dice(at(c, Math.floor(r / 4) * 4) || at(c, Math.floor(r / 4) * 4 + 1) || p, 1), whole = G() < 0.45 ? anyone(G) : undefined, cube = G() < 0.3, way = G() < 0.5 ? 1 : -1;
		const R = dice(p, 2), short = R() < 0.12, tiers = Array.from({ length: n }, () => one(R, { owner: R() < 0.9 ? whole : undefined, cube, short }));
		all.push({ p, tiers, short, R, f: mul(f, way), high: tiers.reduce((s, q) => s + q.high, 0) });
	}
	for (let c = 0; c < cols; c++) for (let r = 0; r < rows; r++) {
		const s = get(c, r);
		if (!s) continue;
		const y = floor(s.p) + 0.05, tall = (a, b) => (a || b) && get(c + a, r + b)?.high || 0;
		// Two short ones fill the place of a long one.
		for (const o of s.short ? [-SHORT - 0.038, SHORT + 0.038] : [0]) {
			let h = y;
			for (const q of s.tiers) { put(H, s.R, add(s.p, mul(f, o)), s.R() < 0.1 ? mul(s.f, -1) : s.f, h, o < 0 ? { ...q, num: s.R.int(100000, 999999) } : q); h += q.high; }
		}
		H.box(s.p, y + s.high / 2, f, WIDE, s.high / 2, LONG);
		far(H.chunkAt(s.p).far, s.p, f, LONG, y, s.tiers, [tall(1, 0), tall(-1, 0), tall(0, 1), tall(0, -1)]);
	}
}

// ---------------------------------------------------------------- a small yard of its own, where a map asks for one

/** Half its width along the street and half its depth, and half the width of the way in. */
const YARD = [37, 25], WAY = 4.2;
/** The most level free place behind an industrial street with a way in between the buildings. Takes nothing yet. */
export function findYard({ net, want, lot, width, landY, taken = () => false }) {
	let best = null;
	for (const e of net.edges) {
		if (e.district !== 'industrial' || e.cls === 'ramp' || e.cls === 'alley' || e.rail || e.rural) continue;
		for (const side of [1, -1]) for (let s = (e.ends[0].cut || 0) + 30; s < e.len - (e.ends[1].cut || 0) - 30; s += 5) {
			const p = e.path.at(s), out = mul(right(e.path.dir(s)), side), f = mul(out, -1), back = width(e, s, side) + e.sec.verge + e.sec.walk;
			const away = dist(p, want) / 100;
			if (away > 25 || (best && away > best.cost) || taken(e, s, side)) continue;
			for (const deep of [12, 20, 30, 42, 54]) {
				const m = add(p, mul(out, back + deep + YARD[1]));
				if (!lot(add(p, mul(out, back + 1 + deep / 2)), f, WAY, deep / 2) || !lot(m, f, YARD[0], YARD[1])) continue;
				// The fall from end to end, against the way in as well.
				const h = [[-1, -1], [1, -1], [1, 1], [-1, 1], [0, 0], [0, 1.6]].map(([a, b]) => landY(add(add(m, mul(right(f), a * YARD[0])), mul(f, b * YARD[1]))));
				const cost = away + Math.max(0, Math.max(...h) - Math.min(...h) - 0.5) * 12 + deep / 12;
				if (!best || cost < best.cost) best = { cost, e, s, side, m, f, p, back, deep, fall: Math.max(...h) - Math.min(...h) };
			}
		}
	}
	return best;
}
/** Stacks at the back, trailers in front of them, a fence round it all and a hut at the gate. */
export function layYard(H, { m, f, p, back, deep }) {
	const r = right(f), at = (a, b) => add(add(m, mul(r, a)), mul(f, b)), [w, d] = YARD, y = H.landY2;
	const mid = add(p, mul(f, -(back + deep / 2)));
	H.patch(m, f, w, d, 'asphalt', 0.045, 0.8);
	H.patch(mid, f, WAY, deep / 2 + 0.4, 'asphalt', 0.04, 0.8);
	const G = { ...H, roadY: y };
	const place = (c, k) => (k === 5 ? null : at(-20.1 + c * 13.4, -d + 3 + k * 2.75));
	stacks(G, 4, 10, place, (c, k) => { const R = dice(place(c, k), 5); return clamp(Math.round(R.range(-0.4, 2.6) + (k < 5 ? 0.9 : 0) - (c === 3 && k > 5 ? 2 : 0)), 0, 3); }, r, y);
	for (let k = 0; k < 9; k++) { const q = at(-w + 6 + k * 3.7, 13.5), R = dice(q, 6); if (R() < 0.72) single(G, q, R() < 0.8 ? mul(f, -1) : f, y(q) + 0.05, true); }
	const kit = new H.Shape(), GALV = [0.42, 0.42, 0.41], ground = (a, b) => y(at(a, b)) - y(m);
	const fence = (x0, z0, x1, z1) => {
		const long = Math.hypot(x1 - x0, z1 - z0), n = Math.max(1, Math.round(long / 3));
		const on = (t) => [x0 + (x1 - x0) * t, z0 + (z1 - z0) * t];
		for (let i = 0; i <= n; i++) { const [x, z] = on(i / n), h = ground(x, -z); kit.b(x - 0.035, h - 0.2, z - 0.035, x + 0.035, h + 2.15, z + 0.035, GALV, 0.5, ''); }
		for (let i = 0; i < n; i++) { const [a, b] = on(i / n), [c, e] = on((i + 1) / n); for (const u of [0.35, 0.95, 1.55, 2.12]) kit.tube([[a, ground(a, -b) + u, b], [c, ground(c, -e) + u, e]], 0.022, GALV, 0.5, 4, false); }
		const q = at((x0 + x1) / 2, -(z0 + z1) / 2);
		H.box(q, y(q) + 1.05, f, Math.max(0.05, Math.abs(x1 - x0) / 2), 1.1, Math.max(0.05, Math.abs(z1 - z0) / 2));
	};
	// In the kit's own space the street is at -z.
	const g = WAY + 1;
	fence(-w, d, w, d); fence(-w, -d, -w, d); fence(w, -d, w, d); fence(-w, -d, -g, -d); fence(g, -d, w, -d);
	const hx = g + 3.4, hz = -d + 3.2, h0 = ground(hx, -hz);
	kit.b(hx - 1.5, h0 - 0.3, hz - 1.2, hx + 1.5, h0 + 2.5, hz + 1.2, [0.44, 0.42, 0.36], 0.8); kit.b(hx - 1.7, h0 + 2.5, hz - 1.4, hx + 1.7, h0 + 2.65, hz + 1.4, [0.2, 0.2, 0.2], 0.8, '');
	kit.b(hx - 1.52, h0 + 1.1, hz - 0.8, hx - 1.5, h0 + 2.0, hz + 0.8, [0.055, 0.07, 0.085], 0.1, ''); kit.b(hx - 0.8, h0 + 1.1, hz - 1.22, hx + 0.8, h0 + 2.0, hz - 1.2, [0.055, 0.07, 0.085], 0.1, '');
	const c = H.chunkAt(m);
	H.stamp(c.kit, kit, m, y(m), f);
	const hut = at(hx, -hz);
	H.box(hut, y(hut) + 1.3, f, 1.5, 1.3, 1.2);
}

// ---------------------------------------------------------------- the models the map brings

const DARK = [0.035, 0.034, 0.033], STEEL = [0.10, 0.10, 0.105], RUBBER = [0.022, 0.022, 0.022];
/** A skeleton trailer on its own legs, its tail (and the doors of what it carries) toward -Z. */
function trailer(k, plain) {
	const D = DECK;
	for (const s of [-1, 1]) {
		k.b(s * 0.48 - 0.07, D - 0.30, -6.05, s * 0.48 + 0.07, D - 0.04, 6.05, STEEL, 0.6, plain ? 'fbu' : '');
		// Its legs, down on two pads.
		k.b(s * 0.72 - 0.08, 0.08, 2.9, s * 0.72 + 0.08, D - 0.1, 3.08, STEEL, 0.6); k.b(s * 0.72 - 0.17, 0, 2.82, s * 0.72 + 0.17, 0.08, 3.16, DARK, 0.7);
		for (const z of [-4.75, -3.45]) k.tube([[s * 0.62, 0.51, z], [s * 1.2, 0.51, z]], 0.51, RUBBER, 0.9, plain ? 8 : 16);
		if (!plain) for (const z of [-4.75, -3.45]) k.tube([[s * 1.2, 0.51, z], [s * 1.206, 0.51, z]], 0.27, [0.40, 0.40, 0.39], 0.5, 12);
	}
	for (const z of [-6.0, 6.0]) k.b(-1.2, D - 0.26, z - 0.1, 1.2, D, z + 0.1, STEEL, 0.6, '');
	k.b(-1.15, 0.45, -6.08, 1.15, 0.56, -5.98, [0.5, 0.5, 0.48], 0.5, '');
	if (plain) return;
	for (const z of [-2, 0.4, 4.4]) k.b(-0.48, D - 0.26, z - 0.06, 0.48, D - 0.12, z + 0.06, STEEL, 0.6, '');
	for (const s of [-1, 1]) { k.b(s * 0.8 - 0.03, 0.5, -6.02, s * 0.8 + 0.03, D - 0.2, -5.98, STEEL, 0.6); for (const x of [0.86, 1.04]) k.b(s * x - 0.07, D - 0.20, -6.115, s * x + 0.07, D - 0.09, -6.1, [0.22, 0.012, 0.01], 0.3, ''); k.b(s * 1.15 - 0.04, D - 0.02, -5.95, s * 1.15 + 0.04, D + 0.02, -5.8, DARK, 0.6, ''); }
	// Red and white tape across the tail.
	for (let i = 0; i < 8; i++) k.b(-1.12 + i * 0.28, 0.48, -6.09, -0.84 + i * 0.28, 0.53, -6.08, i % 2 ? [0.62, 0.62, 0.6] : [0.42, 0.015, 0.012], 0.4, '');
}
/** The container itself only stands in: the game draws its own (game/scripts/world/container_shape.gd). */
const stand = (k) => k.b(-WIDE, 0, -LONG, WIDE, HIGH, LONG, null, 0.6);
export const BOXES = { container: stand, 'container~far': stand, container_trailer: (k) => trailer(k, false), 'container_trailer~far': (k) => trailer(k, true) };
