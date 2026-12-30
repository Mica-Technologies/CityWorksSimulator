// What holds up the bridges. Over a freeway a deck rests on a row of columns in the median and one beyond each shoulder;
// elsewhere on a wall every four stations. None of them stands where somebody drives or walks: where one cannot, it moves
// along the bridge, and where there is no room at all the span is longer.
import { add, sub, mul, dist, dot, right, cross, lerp, norm } from './util.mjs';
import { Kit } from './mesh.mjs';
import { block } from './clearway.mjs';

const GRAY = [0.46, 0.45, 0.43], CAP = [0.5, 0.49, 0.465];
/** Half the thickness of a wall and of a cap, a column's radius, and how far apart columns are at the most. */
const WALL = 0.6, BEAM = 0.55, ROUND = 0.45, APART = 5.6;
/** Beyond the shoulder, to the middle of a column; from the ground up to where a deck still wants something under it; between two of them. */
const OUT = 1.6, LEAST = 2.6, SPAN = 9;
/** The barrier in the median goes round the columns: half its width there at the foot and at the top, and how long it takes to widen. */
const ROUND_IT = [0.95, 0.7], TAPER = 9;

/**
 * `decks`: [{ e, a, b }], a street and from where to where it is a bridge. `under(e, s)` is the bottom of its deck, `free` from
 * clearway.mjs, `walked(p)` whether a path by the river passes. Gives a block for each column or wall, for the last check.
 */
export function raisePiers({ decks, stAt, free, landY, chunkAt, stamp, solid, fwy, fwyY, FWY_HALF, walked, log }) {
	const out = [], count = { median: 0, side: 0, walls: 0, moved: 0, left: 0 };
	const box = (what, p, f, hw, hd, y0, y1) => { out.push(block(what, p, f, hw, hd, y0, y1)); chunkAt(p).boxes.push(p[0], (y0 + y1) / 2, p[1], hw, (y1 - y0) / 2, hd, Math.atan2(-f[0], -f[1])); };
	const bottom = (e, s) => stAt(e, s).yc - 1.5;
	const clear = (points) => points.every((p) => !free.road(p, landY(...p), 0) && !free.beside(p, landY(...p)) && !walked(p));
	for (const { e, a, b, stations } of decks) {
		const off = (s) => fwy.off(e.path.at(s)), taken = [];
		/** Where the deck passes over the line `o` to the side of the freeway. */
		const over = (o) => { for (let s = a; s < b; s += 1) if ((off(s) - o) * (off(s + 1) - o) <= 0) { const t = (o - off(s)) / (off(s + 1) - off(s) || 1); return s + t; } return null; };
		const mid = fwy.none ? null : over(0);
		if (mid !== null) for (const side of [0, 1, -1]) {
			for (let more = 0; more <= (side ? 9 : 0); more += 0.5) {
				const o = side * (FWY_HALF + OUT + more), s = over(o);
				if (s === null) break;
				const q = stAt(e, s), z = fwy.s(e.path.at(s)), way = norm(sub(fwy.at(z + 2, o), fwy.at(z - 2, o))), skew = Math.max(0.5, Math.abs(cross(e.path.dir(s), way)));
				const long = Math.min(q.hr, q.hl) * 0.86 / skew, n = Math.max(2, Math.ceil(long * 2 / APART) + 1), at = Array.from({ length: n }, (_, i) => fwy.at(z + lerp(-long, long, i / (n - 1)), o));
				const foot = (p) => (side ? landY(...p) : fwyY(fwy.s(p)));
				const top = bottom(e, s) + 0.04, cap = top - 0.95;
				// Up the bank the deck needs nothing under it any more.
				if (top - Math.max(...at.map(foot)) < LEAST) break;
				if (side && !clear(at.flatMap((p) => [p, add(p, mul(right(way), 0.7)), add(p, mul(right(way), -0.7))]))) continue;
				const m = fwy.at(z, o), f = right(way), c = chunkAt(m), kit = new Kit(), y = Math.min(...at.map(foot)) - 0.8, put = (p) => { const v = sub(p, m); return [dot(v, right(f)), -dot(v, f)]; };
				for (const p of at) {
					const [x, w] = put(p);
					kit.tube([[x, 0, w], [x, cap - y + 0.05, w]], ROUND, GRAY, 0.95, 12, false);
					box('pier', p, f, ROUND, ROUND, foot(p), cap);
				}
				kit.box([-long - 0.75, cap - y, -BEAM], [long + 0.75, top - y, BEAM], CAP, 0.95, 't');
				// A low wall between the columns, for a truck that leaves the road.
				if (side) { const g = Math.max(...at.map(foot)); kit.box([-long, 0, -0.28], [long, g + 0.95 - y, 0.28], GRAY, 0.95, 'u'); box('pier', m, f, long, 0.28, g - 0.5, g + 0.95); }
				stamp(c.kit, kit, m, y, f);
				if (!side) widen(z, long + 0.9);
				taken.push(s);
				count[side ? 'side' : 'median']++;
				break;
			}
		}
		// Everywhere else by the stations the street has of itself, so that a driveway moves no pier.
		for (const s0 of stations) {
			if (Math.abs(off(s0)) < FWY_HALF + 14) continue;
			const wall = (s) => {
				const q = stAt(e, s), g = landY(...q.p), wd = Math.min(q.hr, q.hl) * 0.8;
				if (s < a || s > b || q.yc - g <= 4 || taken.some((t) => Math.abs(t - s) < SPAN)) return null;
				const pts = []; for (let k = -wd; k <= wd + 0.01; k += wd / 6) for (const w of [-WALL - 0.3, WALL + 0.3]) pts.push(add(add(q.p, mul(q.r, k)), mul(right(q.r), w)));
				// It stands on the lowest ground under it. Where the bank of a freeway comes up to the deck, that is what carries it.
				const low = Math.min(...pts.map((p) => landY(...p)));
				if (mid !== null && Math.abs(off(s)) < FWY_HALF + 40 && q.yc - g < 6) return null;
				return clear(pts) && !walked(q.p) ? { q, g: low, wd, s } : null;
			};
			let best = null;
			for (const d of [0, 1.5, -1.5, 3, -3, 4.5, -4.5, 6, -6, 8, -8]) if ((best = wall(s0 + d))) { if (d) count.moved++; break; }
			if (!best) { count.left++; continue; }
			const { q, g, wd, s } = best, kit = new Kit(), r = norm(q.r), h = bottom(e, s) - g + 1;
			kit.box([-WALL, 0, -wd], [WALL, h, wd], GRAY, 0.95, 'ut');
			stamp(chunkAt(q.p).kit, kit, q.p, g - 1, r);
			box('pier', q.p, r, WALL, wd, g - 1, g - 1 + h);
			taken.push(s);
			count.walls++;
		}
	}
	/** The barrier of the median, wider where columns stand in it. */
	function widen(z, half) {
		const row = (s, o, up) => { const p = fwy.at(s, o); return [p[0], fwyY(s) + up, p[1]]; }, c = chunkAt(fwy.at(z)), S = c.kit.get('concrete'), left = fwy.left(z);
		const cuts = [[-half - TAPER, 0.36, 0.11], [-half, ...ROUND_IT], [half, ...ROUND_IT], [half + TAPER, 0.36, 0.11]];
		for (let i = 0; i < 3; i++) {
			const [u, w0, t0] = cuts[i], [v, w1, t1] = cuts[i + 1], H = 0.9;
			for (const m of [1, -1]) {
				const k = m > 0 ? [row(z + v, t1, H), row(z + u, t0, H), row(z + u, w0, 0), row(z + v, w1, 0)] : [row(z + u, -t0, H), row(z + v, -t1, H), row(z + v, -w1, 0), row(z + u, -w0, 0)];
				S.quad(k[0], k[1], k[2], k[3], k.map((p) => [fwy.s([p[0], p[2]]), p[1]]), [0.5, 0], [m * left[0], 0.2, m * left[1]]);
				solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]);
			}
			const t = [row(z + u, -t0, H), row(z + u, t0, H), row(z + v, t1, H), row(z + v, -t1, H)];
			S.quad(t[0], t[1], t[2], t[3], null, [0.5, 0], [0, 1, 0]);
			solid(c, t[0], t[1], t[2]); solid(c, t[0], t[2], t[3]);
		}
	}
	log(`bridges: ${decks.length} decks on ${count.median} rows of columns in the median, ${count.side} beside the shoulders and ${count.walls} walls, ${count.moved} of them moved; ${count.left} longer spans`);
	return out;
}
