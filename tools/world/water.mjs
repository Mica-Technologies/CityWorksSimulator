// The water and the sewers under the streets: a main in every street outside the country, gate valves near each
// corner, hydrants, manholes and a tower on high ground that keeps it all under pressure.
import { zoned, sortZones, joinZones } from './wzones.mjs';
import { centre } from './network.mjs';
import { hash2, add, mul, dist, right, clamp, lerp } from './util.mjs';

const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
/** The poles among what stands in a square: all but those that stand round one, or beside it. */
const woods = (inst) => Object.keys(inst).filter((k) => k.startsWith('pole_') && !/^pole_(high|steel|frame|tower|stub)/.test(k));
const SIZE = { main: 16, major: 12, core: 12, minor: 10, industrial: 12, collector: 8, side: 8, local: 6 };

/** `water.trunk` of a map: streets that keep their main out in the country, where others have none, so that a town and what
 * feeds it are joined. Only the stretches that lead from one main to another: none ends in the desert. */
function trunks(MAP, net) {
	const names = MAP?.water?.trunk || [], on = new Set(net.edges.filter((e) => e.rural && names.includes(e.name)).map((e) => e.id));
	const wet = (id) => { const e = net.edges[id]; return on.has(id) || e.cls !== 'ramp' && e.cls !== 'alley' && !e.rural && e.len >= 12; };
	const loose = (n, id) => !net.nodes[n].legs.some((l) => l.e.id !== id && wet(l.e.id));
	for (let more = true; more;) { more = false; for (const id of on) { const e = net.edges[id]; if (loose(e.a, id) || loose(e.b, id)) { on.delete(id); more = true; } } }
	return on;
}

export function buildWater({ net, width, onRoad, roadY, landY, put, lot, clear, chunkAt, isBridge, hydrants, manholes, KERB, HALF, log, MAP, spot }) {
	// A map may ask for other sizes, by class of street: a city laid out in square miles has its big mains under the big streets.
	const size = { ...SIZE, ...MAP.water?.mains };
	const blue = MAP.water?.hydrants === 'wet';
	const pipes = [], valves = [], hyds = [], covers = [], of = new Map(), long = trunks(MAP, net);
	for (const e of net.edges) {
		if (e.cls === 'ramp' || e.cls === 'alley' || e.rural && !long.has(e.id) || e.len < 12) continue;
		const old = hash2(e.id, 3, 7), d = long.has(e.id) ? size.main : size[e.cls] || 8, i = pipes.length;
		const o = Math.min(1.1, width(e, e.len / 2, 1) * 0.4), a = (e.ends[0].xw ? e.ends[0].xw[1] : e.ends[0].cut || 0) + 1.6, b = e.len - (e.ends[1].xw ? e.ends[1].xw[1] : e.ends[1].cut || 0) - 1.6;
		// Cast iron from before the war, asbestos cement after it, ductile iron since.
		pipes.push({ e: e.id, a: e.a, b: e.b, d, m: old < 0.45 ? 'cast iron' : old < 0.6 ? 'asbestos cement' : 'ductile iron', yr: Math.round(old < 0.45 ? 1890 + old * 100 : old < 0.6 ? 1948 + (old - 0.45) * 130 : 1972 + (old - 0.6) * 110), o: r2(o), lo: r2(a), hi: r2(b), v: [-1, -1] });
		of.set(e.id, i);
		const lo = e.st[0].s + 0.4, hi = e.st[e.st.length - 1].s - 0.4;
		for (const [k, s0] of [[0, a], [1, b]]) {
			if (net.nodes[k ? e.b : e.a].legs.length < 2 || b - a < 6) continue;
			const s = clamp(s0, lo, hi), q = onRoad(e, s, o);
			put('valve_box', [q[0], q[2]], q[1], [1, 0]);
			pipes[i].v[k] = valves.length;
			valves.push([...q.map(r2), i, k]);
		}
	}
	// What the street furniture put there, and more where a street would have none.
	const near = (l, p, r) => l.some((q) => Math.abs(q[0] - p[0]) < r && Math.abs(q[2] - p[1]) < r);
	// Nobody parks at a hydrant.
	const noParking = (p) => {
		for (const c of new Set([[0, 0], [6, 0], [-6, 0], [0, 6], [0, -6]].map((d) => chunkAt(add(p, d))))) for (const name of Object.keys(c.inst)) {
			const l = c.inst[name];
			if (name.startsWith('car_')) for (let i = l.length - 16; i >= 0; i -= 16) if (Math.hypot(l[i + 3] - p[0], l[i + 11] - p[1]) < 5.2) l.splice(i, 16);
		}
	};
	const add1 = (e, s, side, p, y, f) => {
		const i = of.get(e.id);
		if (i === undefined) return;
		const o = side * (width(e, s, side) - 0.55), q = onRoad(e, clamp(s, e.st[0].s, e.st[e.st.length - 1].s), o);
		put('valve_box', [q[0], q[2]], q[1], [1, 0]);
		noParking([q[0], q[2]]);
		// A blue marker in the road shows it from far off at night: how far away on the way out of the hydrant, and how high. It
		// lies just off the line between the two directions, on the hydrant's side. It is no traffic control device (MUTCD 1A.02).
		// The game draws it. Where plows run there are none: a blade would take them along.
		const m = blue ? onRoad(e, clamp(s, e.st[0].s, e.st[e.st.length - 1].s), side * ((e.oneway ? 0 : Math.max(centre(e, s), 0)) + 0.22)) : null;
		hyds.push([r2(p[0]), r2(y), r2(p[1]), r3(f[0]), r3(f[1]), i, ...q.map(r2), r2(s), ...(m ? [r2(Math.hypot(m[0] - p[0], m[2] - p[1])), r3(m[1])] : [])]);
	};
	for (const h of hydrants) add1(h.e, h.s, h.side, h.p, h.y, h.f);
	for (const e of net.edges) {
		if (!of.has(e.id) || e.len < 45 || long.has(e.id)) continue;
		const P = pipes[of.get(e.id)], n = Math.max(1, Math.round(e.len / 140));
		for (let k = 0; k < n; k++) for (const t of [0, 7, -7, 13]) {
			const s = lerp(P.lo, P.hi, (k + 0.5) / n) + t, side = hash2(e.id, k, 5) < 0.5 ? 1 : -1, w = width(e, s, side) + 0.75;
			if (s < P.lo + 3 || s > P.hi - 3 || isBridge(e.path.at(s)) || (e.rail && Math.abs(s - e.rail.s) < 11) || (e.drives || []).some((d) => d.side === side && Math.abs(d.s - s) < d.hw + 1.2)) continue;
			const p = add(e.path.at(s), mul(right(e.path.dir(s)), side * w)), f = mul(right(e.path.dir(s)), -side), y = roadY(p) + KERB;
			if (near(hyds, p, 80) || !clear(p, 1.8) || [...woods(chunkAt(p).inst), 'light_cobra', 'light_acorn', 'pad_one', 'pad_three', 'vault_grate', 'tree_maple_a', 'tree_maple_b', 'tree_oak', 'bench', 'bin', 'sign_post', 'shelter'].some((name) => { const l = chunkAt(p).inst[name] || []; for (let i = 0; i < l.length; i += 16) if (Math.hypot(l[i + 3] - p[0], l[i + 11] - p[1]) < 1.7) return true; return false; })) continue;
			put('hydrant', p, y, f);
			add1(e, s, side, p, y, f);
			break;
		}
	}
	for (const m of manholes) if (of.has(m.e.id)) covers.push([...m.q.map(r2), of.get(m.e.id), r2(m.s)]);
	// Where a map has pressure zones, a wide tank on the ground of the highest one stands in for the tower.
	const sorted = zoned(MAP) ? sortZones(MAP, net, pipes, (e) => roadY(e.path.at(e.len / 2)), (e) => long.has(e.id)) : null, R = sorted ? 15 : 9;
	// The tower: high ground, room for its legs, near a main.
	let best = null;
	for (const e of net.edges) {
		if (!of.has(e.id) || !['local', 'collector'].includes(e.cls)) continue;
		for (const side of [1, -1]) for (const back of [26, 34, 44]) {
			const s = e.len / 2, p = add(e.path.at(s), mul(right(e.path.dir(s)), side * (width(e, s, side) + back))), f = mul(right(e.path.dir(s)), -side);
			if (sorted && pipes[of.get(e.id)].z !== sorted.zones.length - 1) continue;
			if (Math.abs(p[0]) > HALF - 300 || Math.abs(p[1]) > HALF - 300) continue;
			const y = landY(p[0], p[1]);
			if ((!best || y > best.y) && lot(p, f, R, R)) best = { p, y, f, i: of.get(e.id) };
		}
	}
	let tower = null;
	if (best) {
		lot(best.p, best.f, R, R, true);
		if (sorted) {
			const head = sorted.zones.at(-1).head, level = best.y + 9;
			put('water_tank', best.p, best.y, best.f);
			chunkAt(best.p).boxes.push(best.p[0], best.y + 5, best.p[1], 8.4, 5, 8.4, 0, best.p[0], best.y + 5, best.p[1], 8.4, 5, 8.4, Math.PI / 4);
			farTank(chunkAt(best.p).far, best.p, best.y);
			// Its water stands lower than the zone asks for on most ground: pumps beside it make up the rest.
			tower = { p: [r2(best.p[0]), r2(best.y), r2(best.p[1])], pipe: best.i, top: head, tank: r2(level), pumps: level < head };
		} else {
		put('water_tower', best.p, best.y, best.f);
		chunkAt(best.p).boxes.push(best.p[0], best.y + 9, best.p[1], 1.6, 9, 1.6, 0);
		farTower(chunkAt(best.p).far, best.p, best.y);
		tower = { p: [r2(best.p[0]), r2(best.y), r2(best.p[1])], pipe: best.i, top: r2(best.y + 36) };
		}
	}
	const stations = sorted && best ? joinZones({ net, pipes, sorted, from: pipes[best.i].c, spot, put, log, solid: (p, y, w, h, d, f) => chunkAt(p).boxes.push(p[0], y, p[1], w, h, d, Math.atan2(-f[0], -f[1])) }) : null;
	log(`water: ${pipes.length} mains, ${valves.length} valves, ${hyds.length} hydrants, ${covers.length} manholes, tower at ${tower ? tower.p.map(Math.round) : 'none'}`);
	return { pipes, valves, hydrants: hyds, manholes: covers, tower, ...(stations ? { zones: sorted.zones, stations } : {}) };
}

const TAN = [0.62, 0.52, 0.39];
const PALE = [0.62, 0.7, 0.72];
function farTank(kit, p, y) {
	const S = kit.get('flat'), N = 16, at = (j, q) => { const a = (j / N) * Math.PI * 2; return [p[0] + Math.cos(a) * q[1], y + q[0], p[1] + Math.sin(a) * q[1]]; };
	for (const [lo, hi] of [[[0, 11], [9.8, 11]], [[9.8, 11], [11.2, 0]]]) for (let i = 0; i < N; i++) { const m = ((i + 0.5) / N) * Math.PI * 2, up = hi[1] ? 0 : 1; S.quad(at(i + 1, lo), at(i, lo), at(i, hi), at(i + 1, hi), Array(4).fill([TAN[0], TAN[1]]), [TAN[2], 0.7], up ? [0, 1, 0] : [Math.cos(m), 0, Math.sin(m)]); }
}
function farTower(kit, p, y) {
	const S = kit.get('flat'), ring = [[0, 1.6], [25, 1.3], [27, 4.2], [31, 6.4], [34, 6], [37, 2.6], [37.4, 0]], N = 10;
	for (let k = 0; k < ring.length - 1; k++) for (let i = 0; i < N; i++) {
		const at = (j, q) => { const a = (j / N) * Math.PI * 2; return [p[0] + Math.cos(a) * q[1], y + q[0], p[1] + Math.sin(a) * q[1]]; }, m = ((i + 0.5) / N) * Math.PI * 2;
		S.quad(at(i + 1, ring[k]), at(i, ring[k]), at(i, ring[k + 1]), at(i + 1, ring[k + 1]), Array(4).fill([PALE[0], PALE[1]]), [PALE[2], 0.6], [Math.cos(m), 0, Math.sin(m)]);
	}
}
