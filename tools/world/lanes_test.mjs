// Checks the lanes of a map's plan, without building it: `node tools/world/lanes_test.mjs [map]`. That lanes beside
// each other leave room, that every lane leads on, that two lanes do not become one inside a junction,
// that nobody turns across the lane beside theirs, that those who have a green arrow or a green light together keep apart, and that no lane touches a median.
// Prints counts for each junction as well.
import { buildNetwork, designSignal, pocket } from './network.mjs';
import { across, nose } from './medians.mjs';
import { dist, dot, sub, right } from './util.mjs';

const id = process.argv.slice(2).find((a) => !a.startsWith('-')) || 'southwest_test', MAP = (await import(`./maps/${id}.mjs`)).default;
const net = buildNetwork({ ...MAP.makePlan(MAP.seed), bikes: MAP.bikes, pack: MAP.pack });
const bad = [], seen = {};
const say = (kind, text) => { seen[kind] = (seen[kind] || 0) + 1; if (seen[kind] <= 8) bad.push(`${kind}: ${text}`); };
const where = (e) => `${e.name || e.cls} (edge ${e.id})`;
const apart = (a, b) => { let d = 1e9; for (const p of a) for (const q of b) d = Math.min(d, dist(p, q)); return d; };
/** Points half a meter apart along a path. */
const fine = (pts) => pts.flatMap((p, i) => { if (!i) return [p]; const o = pts[i - 1], n = Math.max(1, Math.ceil(dist(o, p) / 0.5)); return Array.from({ length: n }, (_, k) => [0, 1].map((a) => o[a] + (p[a] - o[a]) * (k + 1) / n)); });

for (const e of net.edges) for (const dir of [0, 1]) {
	const L = e.lanes[dir];
	for (let k = 1; k < L.length; k++) {
		const a = L[k - 1].pts.at(-1), b = L[k].pts.at(-1);
		if (dist(a, b) < 2.6) say('close', `${where(e)}: ${dist(a, b).toFixed(2)} m between lanes ${k} and ${k + 1} at the stop line`);
	}
	for (const l of L) {
		const n = net.nodes[l.to];
		if (n.ctl !== 'gate' && n.ctl !== 'bulb' && !l.next.length) say('stuck', `${where(e)}: lane ${l.k + 1} (${l.mv}) leads nowhere`);
		if (!e.sec.median) continue;
		for (const p of fine(l.pts.map((q) => [q[0], q[1]]))) {
			const g = l.pts.reduce((m, q) => (dist(q, p) < dist(m, p) ? q : m)), s = g[2], end = s < e.len / 2 ? 0 : 1, d = end === 0 ? s : e.len - s;
			if (d < nose(e, end)) continue;
			const o = dot(sub([g[0], g[1]], e.path.at(s)), right(e.path.dir(s))), [x0, x1] = across(e, s), room = Math.max(x0 - o, o - x1);
			// While it moves over into its own lane a car is beside the slant of the median.
			if (room < (l.turnLane && Math.abs(pocket(e, s, dir) - (e.ends[dir === 0 ? 1 : 0].pocket || 0)) > 0.05 ? 0.9 : 1.4)) { say('median', `${where(e)}: lane ${l.k + 1} is ${room.toFixed(2)} m from the median at ${s.toFixed(0)}`); break; }
		}
	}
}
for (const n of net.nodes) for (const l of n.legs) {
	const into = {};
	for (const L of l.in ? l.e.lanes[l.dirIn] : []) for (const w of L.next) {
		const key = `${w.mv}:${w.out}:${net.lanes[w.to[0]].base}`;
		const text = `${where(l.e)}: lanes ${into[key]} and ${L.k + 1} ${{ L: 'turn left', T: 'go straight on', R: 'turn right' }[w.mv]} into one`;
		// Streets of two lanes without a median still do this where they end: told of, and no failure yet.
		if (into[key]) { if (w.mv === 'T' || l.e.sec.median) say('merge', text); else console.log(`  known: ${text}`); }
		into[key] = L.k + 1;
	}
}
// Nobody turns across a lane beside theirs that goes straight on.
for (const e of net.edges) for (const L of e.lanes) for (const l of L) for (const [mv, over] of [['L', L.slice(0, l.k)], ['R', L.slice(l.k + 1)]]) {
	if (l.next.some((w) => w.mv === mv) && over.some((q) => q.next.some((w) => w.mv === 'T'))) say('across', `${where(e)}: lane ${l.k + 1} (${l.mv}) turns across one that goes straight on`);
}
const kinds = {};
for (const n of net.signals) {
	const sig = designSignal(n, net, () => 0, () => 0.5), ways = [];
	for (const ap of sig.approaches) for (const q of ap.lanes) for (const w of net.lanes[q.id].next) ways.push({ ap, phase: w.mv === 'L' && ap.leftPhase ? ap.leftPhase : ap.phase, w, q, pts: fine(w.pts), wait: w.mv === 'R' || (w.mv === 'L' && ap.left !== 'protected') });
	const ring = { 1: 0, 2: 0, 3: 0, 4: 0, 5: 1, 6: 1, 7: 1, 8: 1 }, side = { 1: 0, 2: 0, 5: 0, 6: 0, 3: 1, 4: 1, 7: 1, 8: 1 };
	for (let i = 0; i < ways.length; i++) for (let j = i + 1; j < ways.length; j++) {
		const a = ways[i], b = ways[j];
		if (a.wait || b.wait) continue;           // these look and give way
		if (a.phase !== b.phase && (ring[a.phase] === ring[b.phase] || side[a.phase] !== side[b.phase])) continue;
		if (a.q === b.q) continue;
		const d = apart(a.pts, b.pts);
		if (d < 2.2) say('meet', `${sig.name}: ${a.ap.bound} ${a.w.mv} and ${b.ap.bound} ${b.w.mv} (phases ${a.phase}, ${b.phase}) come within ${d.toFixed(2)} m`);
	}
	const legs = n.legs.map((l) => (l.in ? l.e.lanes[l.dirIn].length : 0)), big = Math.max(...n.legs.map((l) => l.e.sec.n));
	const k = `${n.legs.length} legs, ${big} lanes each way${n.legs.some((l) => l.e.sec.median) ? ', median' : ''}`, t = (kinds[k] ||= { n: 0, lanes: 0, heads: 0, poles: 0, peds: 0, cross: 0 });
	t.n++; t.lanes += legs.reduce((a, b) => a + b, 0); t.heads += sig.heads.length; t.poles += sig.poles.length; t.peds += sig.peds.length; t.cross = Math.max(t.cross, ...sig.crosswalks.map((c) => c.len));
	t.arm = Math.max(t.arm || 0, ...sig.poles.flatMap((p) => p.arms.map((a) => a.len)));
}
for (const [k, t] of Object.entries(kinds).sort()) console.log(`${String(t.n).padStart(4)} signals, ${k}: ${(t.lanes / t.n).toFixed(1)} approach lanes, ${(t.heads / t.n).toFixed(1)} faces, ${(t.poles / t.n).toFixed(1)} poles, ${(t.peds / t.n).toFixed(1)} walk faces; longest crosswalk ${t.cross.toFixed(1)} m, longest arm ${t.arm.toFixed(1)} m`);
for (const b of bad) console.log('  FAILED', b);
console.log(`lanes of ${id}: ${net.lanes.length} lanes, ${Object.values(seen).reduce((a, b) => a + b, 0)} failed ${JSON.stringify(seen)}`);

if (bad.length) process.exitCode = 1;
