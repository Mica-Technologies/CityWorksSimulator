// Pressure zones: `water.zones` of a map, from the lowest up, each with the height its ground reaches (`upTo`, in metres;
// the last needs none). Every main belongs to the zone its street lies in. The highest zone with a tank feeds the others
// downhill through pressure reducing valves, and the mains of two zones that meet without one are not joined. High ground
// that no higher zone reaches gets pumps. A map without `water.zones` has one tower and one zone, as ever.
// 45 to 100 psi at rest is what the water works of the dry valleys aim for: that is 35 m of ground to a zone at most.
import { dist } from './util.mjs';

const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
/** Metres of water over the highest ground of a zone, and what a gauge does not see of it. */
const OVER = 35, LOST = 3, PSI = 1.422;
const LEAST = 4;                    // mains: a smaller patch joins the zone beside it

export const zoned = (MAP) => (MAP?.water?.zones?.length || 0) > 1;

/** Which zone each main is in (`z`), and which patch of joined mains (`c`). */
export function sortZones(MAP, net, pipes, heightOf, isTrunk = () => false) {
	const zones = MAP.water.zones, at = new Map();
	pipes.forEach((p, i) => {
		const h = heightOf(net.edges[p.e]);
		p.z = zones.findIndex((z) => h <= (z.upTo ?? 1e9));
		if (p.z < 0) p.z = zones.length - 1;
		for (const n of [p.a, p.b]) (at.get(n) || at.set(n, []).get(n)).push(i);
	});
	const patches = () => {
		const out = [];
		for (const p of pipes) p.c = -1;
		pipes.forEach((first, i) => {
			if (first.c >= 0) return;
			const mine = [i];
			first.c = out.length;
			for (let k = 0; k < mine.length; k++) for (const n of [pipes[mine[k]].a, pipes[mine[k]].b]) for (const o of at.get(n)) if (pipes[o].c < 0 && pipes[o].z === first.z) { pipes[o].c = first.c; mine.push(o); }
			out.push(mine);
		});
		return out;
	};
	// A street or two on a knoll is not a zone of its own. A long main down a grade is, however few its stretches.
	let all = patches();
	for (let round = 0; round < 6; round++) {
		let moved = false;
		for (const mine of all) {
			if (mine.length >= LEAST || mine.every((i) => isTrunk(net.edges[pipes[i].e]))) continue;
			const next = new Map();
			for (const i of mine) for (const n of [pipes[i].a, pipes[i].b]) for (const o of at.get(n)) if (pipes[o].z !== pipes[i].z) next.set(pipes[o].z, (next.get(pipes[o].z) || 0) + 1);
			if (!next.size) continue;
			const z = [...next].sort((a, b) => b[1] - a[1] || a[0] - b[0])[0][0];
			for (const i of mine) pipes[i].z = z;
			moved = true;
		}
		all = patches();
		if (!moved) break;
	}
	const top = zones.map((z, k) => z.upTo ?? Math.max(...pipes.filter((p) => p.z === k).map((p) => heightOf(net.edges[p.e])), 0));
	return { at, patches: all, zones: zones.map((z, k) => ({ name: z.name, head: r2(top[k] + OVER) })) };
}

/** The stations between the patches, from the one the tank feeds outward. `spot(e, s, side, o, hw)` takes a place or gives null. */
export function joinZones({ net, pipes, sorted, from, spot, put, solid, log }) {
	const { at, patches, zones } = sorted, stations = [], done = new Set([from]), queue = [from];
	while (queue.length) {
		const c = queue.shift(), near = new Map();
		for (const i of patches[c]) for (const n of [pipes[i].a, pipes[i].b]) for (const o of at.get(n)) if (!done.has(pipes[o].c)) (near.get(pipes[o].c) || near.set(pipes[o].c, []).get(pipes[o].c)).push([n, i, o]);
		for (const [to, meets] of near) {
			const lower = zones[pipes[patches[to][0]].z].head < zones[pipes[patches[c][0]].z].head, want = lower ? Math.max(2, Math.min(6, Math.round(patches[to].length / 60))) : 1, got = [];
			// The big mains first, and not two of them on one corner.
			for (const [n, i, o] of meets.sort((a, b) => Math.min(pipes[b[1]].d, pipes[b[2]].d) - Math.min(pipes[a[1]].d, pipes[a[2]].d) || a[1] - b[1] || a[2] - b[2])) {
				if (got.length >= want) break;
				const e = net.edges[pipes[o].e], first = pipes[o].a === n, p = net.nodes[n].p;
				if (got.some((q) => dist(q, p) < 150)) continue;
				let q = null, s = 0;
				for (const d of [16, 24, 32, 44, 58]) for (const side of [1, -1]) if (!q && e.len > d * 2) { s = first ? (e.ends[0].cut || 0) + d : e.len - (e.ends[1].cut || 0) - d; q = spot(e, s, side, 1.5, 2.3); }
				if (!q) continue;
				put(lower ? 'prv_vault' : 'pump_station', q.p, q.y, q.f);
				if (!lower) solid?.(q.p, q.y + 0.85, 1.5, 0.85, 0.65, q.f);
				// The valve ahead of it and the one behind it, to work on it with the water off.
				for (const k of [2, -2]) put('valve_box', [q.p[0] - q.f[1] * k, q.p[1] + q.f[0] * k], q.y, q.f);
				got.push(p);
				stations.push({ k: lower ? 'prv' : 'pump', p: [r2(q.p[0]), r2(q.y), r2(q.p[1])], f: [r3(q.f[0]), r3(q.f[1])], n, a: i, b: o, s: r2(s) });
			}
			if (!got.length) {
				// No room for a vault anywhere: the two are one zone after all.
				const z = pipes[patches[c][0]].z;
				for (const o of patches[to]) { pipes[o].z = z; pipes[o].c = c; }
				patches[c].push(...patches[to]);
				patches[to] = [];
				queue.push(c);
			} else queue.push(to);
			done.add(to);
		}
	}
	// What no main joins to the tank gets no station and no water: the map has to lead one there.
	const dry = patches.filter((l, c) => l.length && !done.has(c)), short = dry.reduce((n, l) => n + l.length, 0);
	if (short) log(`pressure zones: WARNING: ${short} mains are cut off from the tank and get no water and no stations, the largest group on ${net.edges[pipes[dry.sort((a, b) => b.length - a.length)[0][0]].e].name || 'a street without a name'}`);
	const psi = (z, y) => Math.round((zones[z].head - LOST - y) * PSI);
	log(`pressure zones: ${zones.map((z, k) => { const l = pipes.filter((p) => p.z === k); return `${z.name} ${l.length} mains at ${r2(z.head)} m`; }).join(', ')}; ${stations.filter((s) => s.k === 'prv').length} reducing stations (${stations.filter((s) => s.k === 'prv').map((s) => `${psi(pipes[s.a].z, s.p[1])} to ${psi(pipes[s.b].z, s.p[1])}`).join(', ')} psi), ${stations.filter((s) => s.k === 'pump').length} pump stations`);
	return stations;
}
