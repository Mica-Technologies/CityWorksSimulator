// Buried distribution for the parts of a map that ask for it (`power.underground`: a list of districts; the older
// streets in them that `power.overhead` names keep their poles). There are no
// poles in such a street: green cabinets stand behind the sidewalk, each feeding the houses around it, and the cable
// runs from one to the next in conduit. A few of them in a row are a loop: switchgear with a fuse at either end, and
// one place in between where it is left open. The game reads the loops from grid.json. A map that does not ask has none.
import { dist, hash2 } from './util.mjs';

const APART = 62;                   // metres from one cabinet to the next: half a dozen houses each
const LEAST = 4, MOST = 7;          // cabinets to a loop
/** Shops, offices and works: three-phase cabinets that the buildings share, with no loop of houses. The `cable` job works on them. */
const TRADE = ['office', 'retail', 'industrial'];
/** Sizes of the cabinets that houses share. */
export const HOME_KVA = [25, 50, 75, 100];

export const buried = (MAP, e) => !!MAP.power?.underground?.includes(e.district) && !MAP.power.overhead?.includes(e.name) && e.cls !== 'ramp' && !e.rural;

/** The cabinets, in rows, and the switchgear at the ends of each loop. `spot(e, s, side, o, hw)` takes a free place or gives null. */
export function layLoops({ net, MAP, spot, put, log, buildings = [] }) {
	const tx = [], loops = [], gear = [];
	let boxes = 0, shared = 0;
	if (!MAP.power?.underground) return { tx, loops, gear };
	// Streets are followed from corner to corner for as long as they keep their name.
	const mine = net.edges.filter((e) => buried(MAP, e)), seen = new Set();
	const on = (e, n) => mine.find((q) => !seen.has(q.id) && q.id !== e.id && q.name === e.name && TRADE.includes(q.district) === TRADE.includes(e.district) && (q.a === n || q.b === n));
	for (const first of mine) {
		if (seen.has(first.id)) continue;
		seen.add(first.id);
		const row = [[first, first.a]];
		for (let q; (q = on(row.at(-1)[0], far(row.at(-1))));) { seen.add(q.id); row.push([q, far(row.at(-1))]); }
		for (let q; (q = on(row[0][0], row[0][1]));) { seen.add(q.id); row.unshift([q, q.a === row[0][1] ? q.b : q.a]); }
		const trade = TRADE.includes(first.district), side = hash2(first.name.length, first.name.charCodeAt(0), 9) < 0.5 ? 1 : -1, places = [];
		for (const [e, from] of row) {
			const back = e.a !== from, a = (e.ends[0].cut || 0) + 9, b = e.len - (e.ends[1].cut || 0) - 9, n = Math.floor((b - a) / 20);
			// The side is told looking the way the row goes, so that a loop never has to cross its street.
			for (let k = 0; k <= n; k++) places.push({ e, s: back ? b - k * 20 : a + k * 20, side: back ? -side : side });
		}
		// One place in three is a cabinet; the next one along takes over where something is in the way.
		const row_ = [];
		let last = -1e9;
		for (const [k, p] of places.entries()) {
			if ((k - last) * 20 < APART - 5) continue;
			// Nobody sets one where there is nothing to feed.
			if (trade && !buildings.some((b) => dist(b.p, p.e.path.at(p.s)) < 80)) continue;
			// A driveway may only take up a few metres of it.
			let q = null;
			for (const d of [0, 5, -5, 9, -9]) q ||= spot(p.e, p.s + d, p.side, 0.95, 0.75);
			if (!q) continue;
			row_.push({ ...q, e: p.e.id, k, at: p });
			last = k;
		}
		if (trade) {
			for (const c of row_) tx.push({ p: c.p, y: c.y, f: c.f, kind: 1, street: true, e: c.e, pole: -1, n: 0, load: 0 });
			shared += row_.length;
			const c = row_[0], q = c && spot(c.at.e, c.at.s + (c.at.side === side ? -9 : 9), c.at.side, 1.35, 1.2);
			if (q) { put('pad_gear', q.p, q.y, q.f); gear.push(q); }
			continue;
		}
		for (let from = 0; row_.length - from >= LEAST;) {
			const left = row_.length - from, n = left < LEAST * 2 ? Math.min(left, MOST) : left < MOST * 2 ? Math.ceil(left / 2) : MOST;
			const part = row_.slice(from, from + n);
			from += n;
			const ends = [part[0], part.at(-1)].map((c, i) => {
				for (const d of [6, 9, 12, -9, 15, -12, 18]) { const q = spot(c.at.e, c.at.s + d * (i ? 1 : -1) * (c.at.side === side ? 1 : -1), c.at.side, 1.35, 1.2); if (q) return q; }
				return null;
			});
			if (!ends[0] || !ends[1]) continue;
			const id = tx.length;
			for (const c of part) tx.push({ p: c.p, y: c.y, f: c.f, kind: 1, home: true, e: c.e, pole: -1, n: 0, load: 0 });
			for (const q of ends) { put('pad_gear', q.p, q.y, q.f); gear.push(q); }
			// A pull box in the walk half way along each stretch, where there is room for one.
			for (let i = 1; i < part.length; i++) {
				const m = places[Math.round((part[i - 1].k + part[i].k) / 2)], q = spot(m.e, m.s, m.side, 0.8, 0.6);
				if (q) { put('pull_box', q.p, q.y, q.f); boxes++; }
			}
			loops.push({ name: first.name, tx: part.map((_, i) => id + i), open: Math.max(3, Math.ceil(n / 2)), gear: ends });
		}
	}
	log(`buried lines: ${loops.length} loops, ${tx.length - shared} cabinets, ${shared} more for shops and works, ${gear.length} switchgear, ${boxes} pull boxes`);
	return { tx, loops, gear };
}
const far = ([e, from]) => (e.a === from ? e.b : e.a);
