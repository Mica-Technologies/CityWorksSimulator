// Reclaimed water, for a map that asks for it: `water.reclaimed`, a list of streets. Each gets a second main, purple, on the
// other side of the street from the drinking water and at least 10 ft from it, with purple valve boxes, and strips of
// planting with a sign, where the two kinds of water come up side by side and never meet: the sprinklers have one and the
// drinking fountain the other. It is a network of its own (`water.purple`); nothing joins it to `water.pipes`.
import { right } from './util.mjs';

const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
const APART = 3.05;

export function layPurple({ MAP, net, pipes, width, onRoad, isBridge, spot, put, solid, log }) {
	const names = MAP?.water?.reclaimed || [], mains = [], strips = [];
	if (!names.length) return null;
	let close = 0;
	for (const [i, p] of pipes.entries()) {
		const e = net.edges[p.e];
		if (!names.includes(e.name) || p.hi - p.lo < 30) continue;
		const o = -Math.min(2.2, width(e, e.len / 2, -1) - 0.6);
		if (p.o - o < APART) { close++; continue; }
		mains.push({ e: e.id, d: 8, o: r2(o), lo: p.lo, hi: p.hi });
		for (const s of [p.lo, p.hi]) if (!isBridge(e.path.at(s))) { const q = onRoad(e, s, o); put('valve_box_purple', [q[0], q[2]], q[1], [1, 0]); }
		let q = null, at = 0;
		for (const t of [0.35, 0.5, 0.65, 0.25, 0.75]) for (const side of [-1, 1]) if (!q) { at = p.lo + (p.hi - p.lo) * t; q = spot(e, at, side, 1.3, 2.3); }
		if (!q) continue;
		put('purple_strip', q.p, q.y, q.f);
		const r = right(q.f), c = [q.p[0] + r[0] * 1.6, q.p[1] + r[1] * 1.6];
		solid(c, q.y + 0.45, 0.18, 0.45, q.f);
		strips.push({ p: [r2(q.p[0]), r2(q.y), r2(q.p[1])], f: [r3(q.f[0]), r3(q.f[1])], pipe: i, s: r2(at) });
	}
	log(`reclaimed water: ${mains.length} purple mains, ${strips.length} strips${close ? `, ${close} streets too narrow for a second main` : ''}`);
	return { mains, strips };
}
