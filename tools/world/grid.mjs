// The power company's grid, laid over the streets once everything else stands: substations on lots of
// their own, sixteen feeders that follow the streets outwards, a recloser half way along each, fused taps
// into the side streets, a transformer every few poles, padmounts and vaults where the lines are buried,
// and every street light with the circuit that feeds it. The game reads it from grid.json; grid.png holds
// which transformer feeds each spot, for the shaders.
import { HOME_KVA } from './ugrid.mjs';
import { Path, add, sub, mul, dist, right, hash2, clamp, lerp, smooth } from './util.mjs';

const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
/** What a pole carries besides its wires. */
export const ROLE = { tx: 1, light: 2, fuse: 4, recloser: 8, tie: 16, riser: 32, cap: 64 };
export const YARD = [23, 31];

/** Finds a level lot beside a street for each substation, near where it was asked for. Before the kerbs are laid. */
export function findYards({ net, want, lot, width, roadY, HT, HR, NG, STEP, HALF, log, apart = 900 }) {
	const yards = [];
	for (const w of want) {
		let best = null;
		for (const e of net.edges) {
			if (e.cls === 'ramp' || e.cls === 'alley' || e.rail || e.len < 70 || ['downtown', 'mill'].includes(e.district)) continue;
			for (const side of [1, -1]) for (let s = (e.ends[0].cut || 0) + 26; s < e.len - (e.ends[1].cut || 0) - 26; s += 5) {
				const p = e.path.at(s), far = dist(p, w.near) / 260;
				if (far > 9 || (best && far > best.cost)) continue;
				const out = mul(right(e.path.dir(s)), side), back = width(e, s, side) + e.sec.verge + e.sec.walk, m = add(p, mul(out, back + 5 + YARD[1])), f = mul(out, -1);
				const h = [[-1, -1], [1, 1], [1, -1], [-1, 1], [0, 1]].map(([a, b]) => roadY(add(add(m, mul(right(f), a * YARD[0])), mul(f, b * YARD[1]))));
				const fall = Math.max(...h, roadY(p)) - Math.min(...h, roadY(p)), cost = far + fall * 1.3 + (e.district === 'suburb' ? 1.5 : 0);
				if (fall > 3.4 || (best && cost > best.cost) || yards.some((y) => dist(y.m, m) < apart) || !lot(m, f, YARD[0] + 1, YARD[1] + 1)) continue;
				best = { ...w, cost, e, s, side, m, f, back, y: (Math.min(...h) + Math.max(...h)) / 2 };
			}
		}
		if (!best) { log(`no lot for ${w.name}`); continue; }
		lot(best.m, best.f, YARD[0] + 2, YARD[1] + 2, true);
		const { m, f, y } = best, r = right(f), gi = (v) => (v + HALF) / STEP, R = YARD[1] + 22;
		for (let j = Math.floor(gi(m[1] - R)); j <= gi(m[1] + R); j++) for (let i = Math.floor(gi(m[0] - R)); i <= gi(m[0] + R); i++) {
			const q = [i * STEP - HALF - m[0], j * STEP - HALF - m[1]], o = Math.max(Math.abs(q[0] * r[0] + q[1] * r[1]) - YARD[0], Math.abs(q[0] * f[0] + q[1] * f[1]) - YARD[1]), k = j * NG + i;
			HT[k] = lerp(HT[k], y - 0.3, 1 - smooth(3, 13, o)); HR[k] = lerp(HR[k], y, 1 - smooth(1, 6, o));
		}
		yards.push(best);
		log(`${w.name}: ${best.e.name}, ${best.e.district}, at ${m[0].toFixed(0)}, ${m[1].toFixed(0)}`);
	}
	return yards;
}

export function buildGrid({ net, yards, chains, lamps, houses, buildings, premises, signals, put, spot, HALF, log, buried = { tx: [], loops: [] } }) {
	const E = net.edges, N = net.nodes;
	// ------------------------------------------------ transformers
	const poles = [], tx = [], byEdge = new Map();
	for (const c of chains) {
		const from = poles.length;
		c.ps.forEach(([p, y, f, light], k) => {
			const role = (light ? ROLE.light : 0);
			poles.push({ p, y, f, e: c.e.id, role, next: k < c.ps.length - 1 && dist(p, c.ps[k + 1][0]) <= 75 ? from + k + 1 : -1, tx: -1, sec: -1 });
			if (k % (c.ps.some((q, i) => q[3] && i === 2) ? 4 : 3) === 1 || c.ps.length === 1) { poles[from + k].role |= ROLE.tx; poles[from + k].tx = tx.length; tx.push({ p, y, f, kind: 0, e: c.e.id, pole: from + k, n: 0, load: 0 }); }
		});
		byEdge.set(c.e.id, [from, poles.length]);
	}
	// Downtown is fed from vaults under the sidewalk, one to a block.
	for (const e of E) if (e.cls !== 'ramp' && ['downtown', 'mill'].includes(e.district) && e.len > 45) {
		const q = spot(e, e.len / 2, 1, 1.75);
		if (q) tx.push({ ...q, kind: 2, e: e.id, pole: -1, n: 0, load: 0 });
	}
	const homes = tx.length;
	tx.push(...buried.tx);
	const G = 100, cells = new Map(), key = (p) => Math.floor(p[0] / G) + ',' + Math.floor(p[1] / G);
	const file = (t, i) => { const k = key(t.p); if (!cells.has(k)) cells.set(k, []); cells.get(k).push(i); };
	tx.forEach(file);
	const nearest = (p, far, ok = () => true) => {
		let b = -1, bd = far;
		const n = Math.ceil(far / G), cx = Math.floor(p[0] / G), cz = Math.floor(p[1] / G);
		for (let i = -n; i <= n; i++) for (let j = -n; j <= n; j++) for (const k of cells.get((cx + i) + ',' + (cz + j)) || []) { const d = dist(tx[k].p, p); if (d < bd && ok(tx[k])) { bd = d; b = k; } }
		return b;
	};
	for (const h of houses) { h.tx = nearest(h.p, 130, (t) => t.kind === 0 || t.home); if (h.tx < 0) h.tx = nearest(h.p, 700); if (h.tx >= 0) { tx[h.tx].n++; tx[h.tx].load += 7; } }
	// A big building has a green cabinet of its own beside it, or shares its neighbour's.
	const edgeAt = (p) => { let b = 0, bd = 1e9; for (const e of E) if (e.cls !== 'ramp') { const q = e.path.at(e.len / 2); if (Math.abs(q[0] - p[0]) > 420 || Math.abs(q[1] - p[1]) > 420) continue; for (let s = 0; s <= e.len; s += 15) { const d = dist(e.path.at(s), p); if (d < bd) { bd = d; b = e.id; } } } return b; };
	for (const b of [...premises, ...buildings]) {
		const kva = clamp(b.hw * b.hd * 4 * Math.max(1, b.h / 4) * 0.045, 15, 900), town = ['downtown', 'mill'].includes(b.d);
		let t = town ? nearest(b.p, 160, (t) => t.kind === 2) : nearest(b.p, 85, (t) => t.kind === 1 && !t.home && t.load + kva < 750);
		if (t < 0 && !town && kva < 45) t = nearest(b.p, 70, (t) => t.kind === 0 || (t.home && t.load < 60));
		if (t < 0) for (const [a, c] of [[1, 0.2], [-1, 0.2], [1, -0.5], [-1, -0.5], [0.6, -1], [-0.6, -1]]) {
			const o = 1.9, p = add(add(b.p, mul(right(b.f), a * (Math.abs(c) === 1 ? b.hw : b.hw + o))), mul(b.f, Math.abs(c) === 1 ? -b.hd - o : c * b.hd));
			const q = spot(null, p, b.f);
			if (!q) continue;
			t = tx.length;
			tx.push({ ...q, kind: 1, e: edgeAt(p), pole: -1, n: 0, load: 0 });
			file(tx[t], t);
			break;
		}
		if (t < 0) t = nearest(b.p, 900);
		b.tx = t;
		if (t >= 0) { tx[t].n++; tx[t].load += kva; }
	}
	for (const t of tx) if (t.street) t.load = Math.max(t.load, 160);
	for (const t of tx) t.kva = t.home ? HOME_KVA.find((k) => k * 0.8 >= t.load) || 100 : (t.kind === 0 ? [25, 50, 75, 100, 167] : t.kind === 1 ? [75, 150, 300, 500, 750, 1000] : [500, 1000, 1500, 2500]).find((k) => k * 0.8 >= t.load) || 2500;

	// ------------------------------------------------ which way the power goes: outwards along the streets
	const load = new Float64Array(E.length);
	for (const t of tx) load[t.e] += t.load + 1;
	const D = new Float64Array(N.length).fill(1e9), via = new Int32Array(N.length).fill(-1), sub_ = new Int32Array(N.length).fill(-1), done = new Uint8Array(N.length);
	const legs = N.map(() => []);
	for (const e of E) if (e.cls !== 'ramp') { legs[e.a].push([e, e.b]); legs[e.b].push([e, e.a]); }
	yards.forEach((y, i) => { y.root = y.s < y.e.len / 2 ? y.e.a : y.e.b; D[y.root] = 0; sub_[y.root] = i; });
	const heap = yards.map((y) => [0, y.root]);
	while (heap.length) {
		let b = 0; for (let i = 1; i < heap.length; i++) if (heap[i][0] < heap[b][0]) b = i;
		const [d, n] = heap[b]; heap[b] = heap[heap.length - 1]; heap.pop();
		if (done[n]) continue;
		done[n] = 1;
		for (const [e, m] of legs[n]) { const c = d + e.len * (byEdge.has(e.id) ? 1 : 1.7); if (c < D[m]) { D[m] = c; via[m] = e.id; sub_[m] = sub_[n]; heap.push([c, m]); } }
	}
	const up = (n) => via[n] < 0 ? -1 : E[via[n]].a === n ? E[via[n]].b : E[via[n]].a;
	// A street that is nobody's way out hangs from the nearer of its ends.
	const order = N.map((_, i) => i).filter((i) => done[i]).sort((a, b) => D[a] - D[b]), own = new Float64Array(N.length), chord = [];
	for (const n of order) if (via[n] >= 0) own[n] += load[via[n]];
	for (const e of E) if (e.cls !== 'ramp' && done[e.a] && via[e.a] !== e.id && via[e.b] !== e.id) { const n = D[e.a] < D[e.b] ? e.a : e.b; own[n] += load[e.id]; chord.push([e, n]); }
	const feeders = [], feed = new Int32Array(N.length).fill(-1), sum = new Float64Array(N.length);
	const gather = (ok) => { sum.fill(0); for (const n of order.slice().reverse()) if (ok(n)) { sum[n] += own[n]; const u = up(n); if (u >= 0 && ok(u)) sum[u] += sum[n]; } };
	yards.forEach((y, i) => {
		const mine = order.filter((n) => sub_[n] === i), all = mine.reduce((a, n) => a + own[n], 0);
		y.feeders = [];
		for (let k = 0; k < 4; k++) {
			const id = feeders.length, free = (n) => sub_[n] === i && feed[n] < 0;
			let head = y.root;
			if (k < 3) {
				gather(free);
				let bd = 1e18;
				for (const n of mine) if (free(n) && n !== y.root && Math.abs(sum[n] - all / 4) < bd) { bd = Math.abs(sum[n] - all / 4); head = n; }
			}
			const kids = new Set([head]);
			for (const n of mine) if (free(n) && (n === head || kids.has(up(n)))) { kids.add(n); feed[n] = id; }
			feeders.push({ id: y.id + (k + 1), sub: i, head });
			y.feeders.push(id);
		}
	});
	// Each feeder: the main line, the part beyond the recloser, and the taps.
	const secs = [], secOf = new Int32Array(N.length).fill(-1), edgeSec = new Int32Array(E.length).fill(-1);
	feeders.forEach((f, id) => {
		const mine = order.filter((n) => feed[n] === id);
		gather((n) => feed[n] === id);
		const all = sum[f.head], wide = Math.max(all * 0.13, 700);
		let mid = -1, bd = 1e18;
		for (const n of mine) if (n !== f.head && sum[n] > wide && byEdge.has(via[n]) && Math.abs(sum[n] - all * 0.45) < bd) { bd = Math.abs(sum[n] - all * 0.45); mid = n; }
		const root = secs.push({ f: id, kind: 'main', up: -1, e: via[f.head], n: f.head }) - 1;
		f.secs = [root];
		for (const n of mine) {
			const u = up(n), s = n === f.head ? root : secOf[u];
			if (n === mid) { secOf[n] = secs.push({ f: id, kind: 'recloser', up: s, e: via[n], n: u }) - 1; f.secs.push(secOf[n]); }
			else if (n !== f.head && sum[n] <= wide && secs[s].kind !== 'tap') { secOf[n] = secs.push({ f: id, kind: 'tap', up: s, e: via[n], n: u }) - 1; f.secs.push(secOf[n]); }
			else secOf[n] = s;
			if (via[n] >= 0) edgeSec[via[n]] = secOf[n];
		}
		if (via[f.head] >= 0) edgeSec[via[f.head]] = root;
		f.load = all;
	});
	for (const [e, n] of chord) {
		let s = secOf[n];
		if (secs[s].kind !== 'tap' && !['main', 'major', 'core'].includes(e.cls)) { s = secs.push({ f: feed[n], kind: 'tap', up: s, e: e.id, n }) - 1; feeders[feed[n]].secs.push(s); }
		edgeSec[e.id] = s;
	}
	// The things on poles where one part hangs from another.
	const endPole = (eid, n, not = 0) => { const r = byEdge.get(eid); if (!r) return -1; const l = []; for (let i = r[0]; i < r[1]; i++) l.push(i); if (E[eid].b === n) l.reverse(); return l.find((i) => !(poles[i].role & (ROLE.tx | ROLE.light | not))) ?? l[0] ?? -1; };
	for (const s of secs) {
		if (s.kind === 'main') { s.pole = -1; continue; }
		s.pole = endPole(s.e, s.n);
		if (s.pole >= 0) poles[s.pole].role |= s.kind === 'tap' ? ROLE.fuse : ROLE.recloser;
	}
	// Open switches between neighbours, where two main lines nearly meet.
	const ties = [];
	for (const [e, n] of chord) {
		const m = e.a === n ? e.b : e.a, a = feed[n], b = feed[m];
		if (a === b || a < 0 || b < 0 || secs[secOf[n]].kind === 'tap' || secs[secOf[m]].kind === 'tap' || ties.some((t) => (t.a === a && t.b === b) || (t.a === b && t.b === a)) || ties.filter((t) => t.a === a || t.b === a || t.a === b || t.b === b).length > 2) continue;
		const pole = endPole(e.id, m, ROLE.fuse | ROLE.recloser);
		if (pole < 0) continue;
		poles[pole].role |= ROLE.tie;
		ties.push({ a, b, sa: secOf[n], sb: secOf[m], pole });
	}
	for (const p of poles) p.sec = Math.max(0, edgeSec[p.e]);
	// Lines carry on over the corners, from the street that brings the power to the one that takes it on.
	const spans = [], tip = (eid, n) => { const r = byEdge.get(eid); return !r ? -1 : E[eid].a === n ? r[0] : r[1] - 1; };
	const join = (from, n, to) => { const i = tip(from, n), j = tip(to, n); if (i >= 0 && j >= 0 && i !== j && dist(poles[i].p, poles[j].p) < 75) spans.push(i, j); };
	for (const n of order) if (via[n] >= 0) { const u = up(n); if (via[u] >= 0) join(via[u], u, via[n]); }
	for (const [e, n] of chord) if (via[n] >= 0) join(via[n], n, e.id);
	// And from a pole to each house.
	const at = new Map(); poles.forEach((p, i) => { const k = key(p.p); if (!at.has(k)) at.set(k, []); at.get(k).push(i); });
	const drops = [];
	for (const h of houses) {
		let b = -1, bd = 42;
		const cx = Math.floor(h.a[0] / G), cz = Math.floor(h.a[1] / G);
		for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) for (const k of at.get((cx + i) + ',' + (cz + j)) || []) { const d = dist(poles[k].p, h.a); if (d < bd) { bd = d; b = k; } }
		if (b >= 0) drops.push(b, r2(h.a[0]), r2(h.y), r2(h.a[1]));
	}
	for (const t of tx) { t.sec = Math.max(0, edgeSec[t.e]); const s = secs[t.sec]; s.n_ = (s.n_ || 0) + t.n; s.tx_ = (s.tx_ || 0) + 1; }
	for (let i = 0; i < poles.length; i += 97) if (secs[poles[i].sec].kind !== 'tap' && !poles[i].role) poles[i].role |= ROLE.cap;
	// Where a wooden line meets a buried one, the cable comes down the pole.
	for (const [id, [a, b]] of byEdge) for (const [n, i] of [[E[id].a, a], [E[id].b, b - 1]]) if (i >= 0 && !poles[i].role && legs[n].some(([e]) => e.id !== id && !byEdge.has(e.id) && edgeSec[e.id] === edgeSec[id])) poles[i].role |= ROLE.riser;

	// ------------------------------------------------ street lights
	const lights = lamps.map((l, i) => {
		const h = hash2(Math.round(l.p[0]), Math.round(l.p[1]), 7), new_ = hash2(l.e, 3, 11) < 0.34;
		const ind = E[l.e].district === 'industrial';
		// 0-1 old amber cobras, 2-3 white ones, 4 amber post-top, 5 white post-top, 6 flood.
		const head = l.t === 'acorn' ? (new_ ? 5 : 4) : ind && l.t === 'wood' && h < 0.4 ? 6 : new_ ? (hash2(l.e, 9, 2) < 0.5 ? 2 : 3) : hash2(l.e, 5, 2) < 0.5 ? 0 : 1;
		const p = add(l.p, mul(l.f, l.reach)), t = l.t === 'wood' ? nearest(l.p, 200, (t) => t.kind === 0) : nearest(l.p, 400);
		return { p, y: l.y + l.up, f: l.f, foot: l.y, t: ['wood', 'cobra', 'acorn'].indexOf(l.t), head, e: l.e, tx: t < 0 ? nearest(l.p, 1500) : t };
	});
	// ------------------------------------------------ put it all on the map
	for (const p of poles) {
		const three = secs[p.sec].kind !== 'tap';
		put(three ? 'pole_utility' : 'pole_single', p.p, p.y, p.f);
		const has = (n) => p.role & ROLE[n];
		if (has('tx')) put(tx[p.tx].kva > 60 ? 'line_tx_big' : 'line_tx', p.p, p.y, p.f);
		if (has('light')) put('line_arm', p.p, p.y, p.f);
		if (has('fuse')) put('line_fuse', p.p, p.y, p.f);
		if (has('recloser')) put('line_recloser', p.p, p.y, p.f);
		if (has('tie')) put('line_tie', p.p, p.y, p.f);
		if (has('riser')) put('line_riser', p.p, p.y, p.f);
		if (has('cap')) put('line_cap', p.p, p.y, p.f);
	}
	for (const t of tx) if (t.kind === 1) put(t.kva > 160 ? 'pad_three' : 'pad_one', t.p, t.y, t.f); else if (t.kind === 2) put('vault_grate', t.p, t.y, t.f);
	const sig = signals.map((s) => nearest([s.cabinet.p[0], s.cabinet.p[2]], 900));
	log(`grid: ${yards.length} substations, ${feeders.length} feeders, ${secs.filter((s) => s.kind === 'recloser').length} reclosers, ${secs.filter((s) => s.kind === 'tap').length} taps, ${ties.length} ties, ${poles.length} poles, ${tx.length} transformers (${[0, 1, 2].map((k) => tx.filter((t) => t.kind === k).length)}), ${lights.length} lights, ${tx.reduce((a, t) => a + t.n, 0)} customers`);
	log(`feeders ${feeders.map((f) => `${f.id}:${Math.round(f.load / 1000)}MVA/${f.secs.reduce((a, s) => a + (secs[s].n_ || 0), 0)}`).join(' ')}`);

	// ------------------------------------------------ which transformer feeds each spot
	const M = 1024, mk = M / (HALF * 2), img = new Uint8Array(M * M * 3);
	const paint = (p, r, id, soft) => { for (let j = Math.floor((p[1] + HALF - r) * mk); j <= (p[1] + HALF + r) * mk; j++) for (let i = Math.floor((p[0] + HALF - r) * mk); i <= (p[0] + HALF + r) * mk; i++) { if (i < 0 || j < 0 || i >= M || j >= M) continue; const o = (j * M + i) * 3; if (soft && (img[o] || img[o + 1])) continue; img[o] = (id + 1) & 255; img[o + 1] = (id + 1) >> 8; } };
	for (const b of [...buildings, ...premises]) if (b.tx >= 0) for (let a = -b.hw; a <= b.hw; a += Math.min(4, b.hw / 2)) for (let c = -b.hd; c <= b.hd; c += Math.min(4, b.hd / 2)) paint(add(add(b.p, mul(right(b.f), a)), mul(b.f, c)), 0.5, b.tx, false);
	for (const h of houses) if (h.tx >= 0) paint(h.p, 0.5, h.tx, false);

	const flat = (l, f) => l.flatMap(f);
	return {
		img, size: M,
		data: {
			subs: yards.map((y) => ({ id: y.id, name: y.name, p: [r2(y.m[0]), r2(y.y), r2(y.m[1])], f: y.f.map(r3), e: y.e.id, s: r2(y.s), feeders: y.feeders })),
			feeders: feeders.map((f) => ({ id: f.id, sub: f.sub, secs: f.secs, amps: Math.round(clamp(110 + f.load * 0.6 / 23.9, 120, 330)) })),
			secs: secs.map((s) => ({ f: s.f, kind: s.kind, up: s.up, e: s.e, pole: s.pole, n: s.n_ || 0, tx: s.tx_ || 0 })),
			ties: ties.map((t) => ({ a: t.a, b: t.b, sa: t.sa, sb: t.sb, pole: t.pole })),
			poles: flat(poles, (p) => [r2(p.p[0]), r2(p.y), r2(p.p[1]), r3(p.f[0]), r3(p.f[1]), p.e, p.sec, p.role, p.tx, p.next]),
			tx: flat(tx, (t) => [r2(t.p[0]), r2(t.y), r2(t.p[1]), r3(t.f[0]), r3(t.f[1]), t.kind, t.kva, t.sec, t.n, t.e, t.pole]),
			lights: flat(lights, (l) => [r2(l.p[0]), r2(l.y), r2(l.p[1]), r3(l.f[0]), r3(l.f[1]), l.t, l.head, l.tx, l.e, r2(l.foot)]),
			signals: sig, spans, drops,
			...(buried.loops.length ? { loops: buried.loops.map((l) => ({ name: l.name, tx: l.tx.map((i) => homes + i), open: l.open, gear: l.gear.map((q) => [r2(q.p[0]), r2(q.y), r2(q.p[1]), r3(q.f[0]), r3(q.f[1])]) })) } : {}),
		},
	};
}
void sub; void Path;
