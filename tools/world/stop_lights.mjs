// Lights on some of the STOP signs, each on a panel and a battery of its own: a red head that flashes over the sign (Stop
// Beacon: MUTCD, 11th Edition, 4S.05), or small LEDs in its border that flash together (2A.12). They go to approaches that
// have a reason for them: a fast street, a sign that is seen late, or a junction with crashes behind it. Placed after all
// else and by rule, without any of the build's dice, so nothing on the map moves for them. The sign decides, as it does
// elsewhere, and traffic does not look at the lights. `check` holds the rules and runs on each before anything is written.
import { add, sub, mul, dot, dist, right, norm, hash2 } from './util.mjs';
import { AHEAD } from './signs.mjs';

const FT = 0.3048, IN = 0.0254;
const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
/** A head of one 12 in section: half of its housing, and how far over the sign it stands (4S.05 has 12 to 24 in). */
const HEAD = { lens: 12, half: 13.5 * IN / 2, gap: 14 * IN };
/** The white border of a STOP sign by its width (30 and 36 in), and an LED. */
const border = (w) => (w > 31 * IN ? 0.875 : 0.75) * IN;
const LED = 0.25 * IN;
/** Behind the middle of the face the post begins; from there up it stays clear of what hangs on it. */
const TOP = { above: 0.16, edge: 0.14 };
/** Nearly every street that ends at a STOP sign has 25 or 30 mph: from here on one is fast. */
const FAST = 35;
/** To stop is one thing, to be ready for a stop that nobody expects takes this much farther (decision sight distance): a sign seen later than that is hidden. */
const SURPRISE = 2.4;
/** Out of a dead end come only those who live there and know their sign: this share of the lights at most. */
const DEAD = 0.2;
/** Lights keep this far from each other, and from a crossing with a flasher overhead. */
const GAP = 520, FROM = 260;

/** Where the LEDs of a border are, across and up from the middle of the sign: `n` of them, the first on a corner, `flat` from the middle to a side. */
export function ring(n, flat) {
	const k = n / 8, R = flat / Math.cos(Math.PI / 8), corner = (i) => { const a = (i + 0.5) * Math.PI / 4; return [Math.cos(a) * R, Math.sin(a) * R]; };
	return Array.from({ length: n }, (_, i) => { const a = corner(Math.floor(i / k)), b = corner(Math.floor(i / k) + 1), t = (i % k) / k; return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]; });
}

/**
 * What is wrong with one. `q.sign` is what it goes with: { code, w, up }, up from the sidewalk to its middle; `names` how far up the
 * street names on it reach, if it has any. `control`: what the junction has; `overhead`: whether a flasher hangs over it.
 */
export function check(q, { control = 'stop', overhead = false } = {}) {
	const out = [], say = (level, rule, text) => out.push({ level, rule, text: `${q.name}, ${q.bound}: ${text}` });
	const half = q.sign.w / 2, rule = q.kind === 'above' ? '4S.01' : '2A.12';
	if (!/^R1-1\b/.test(q.sign.code)) say('must', q.kind === 'above' ? '4S.05' : '2A.12', `lights for a STOP sign on ${q.sign.code}`);
	if (control !== 'stop') say('must', '4S.05', `at a junction with a ${control}`);
	if (overhead) say('must', '4S.02', 'under a flasher that hangs over the junction');
	if (!(q.rate >= 50 && q.rate <= 60)) say('must', rule, `flashes ${q.rate} times a minute`);
	if (q.kind === 'above') {
		if (!(q.lit >= 0.5 && q.lit <= 2 / 3 + 1e-6)) say('must', '4S.01', `lit for ${(q.lit * 100).toFixed(0)} percent of a flash`);
		if (!q.heads.length) say('must', '4S.05', 'no head');
		for (const h of q.heads) {
			if (h.c !== 'R') say('must', '4S.05', 'a head that is not red');
			if (h.size !== 8 && h.size !== 12) say('must', '4S.01', `a lens of ${h.size} in`);
			const low = h.y - HEAD.half, gap = Math.max(Math.abs(h.x) - HEAD.half - half, low - q.sign.up - half);
			if (gap < 0) say('must', '4S.01', 'a head inside the border of the sign');
			else if (gap < 12 * IN - 1e-4 || gap > 24 * IN + 1e-4) say('should', '4S.05', `a head ${(gap / IN).toFixed(0)} in from the sign`);
			if (q.names && low - q.names < 12 * IN - 1e-4) say('should', '4S.01', `a head ${((low - q.names) / IN).toFixed(0)} in over the street names`);
			if (low < 8 * FT) say('must', '4D.09', `a head ${(low / FT).toFixed(1)} ft up`);
			if (low > 19 * FT) say('should', '4D.09', `a head ${(low / FT).toFixed(1)} ft up`);
		}
		// Side by side they go together, or they would be those of a railroad crossing. One over the other they take turns.
		for (const [i, a] of q.heads.entries()) for (const b of q.heads.slice(i + 1)) {
			const beside = Math.abs(a.y - b.y) < 0.2, turns = a.circuit !== b.circuit;
			if (beside === turns) say('must', '4S.05', beside ? 'two heads side by side that flash in turn' : 'two heads one over the other that flash together');
		}
		return out;
	}
	const { at, dia, color, circuits = 1, actuated = false, dims = false } = q.leds, wide = border(q.sign.w), flat = half;
	if (color !== 'R' && color !== 'W') say('must', '2A.12', 'LEDs that are neither red nor white');
	if (dia > LED + 1e-6) say('must', '2A.12', `LEDs of ${(dia / IN).toFixed(2)} in`);
	if (circuits !== 1) say('must', '2A.12', 'LEDs that do not all flash together');
	if (actuated) say('must', '2A.12', 'LEDs that wait for something before they flash');
	if (!dims) say('must', '2A.12', 'LEDs that cannot be dimmed at night');
	// How far each is inside the edge, and which sides it is on. It may be in the border, or as far in again (Option 16).
	const sides = Array.from({ length: 8 }, (_, i) => [Math.cos(i * Math.PI / 4), Math.sin(i * Math.PI / 4)]), R = flat / Math.cos(Math.PI / 8);
	const on = sides.map(() => []);
	let corners = 0;
	for (const p of at) {
		const inside = sides.map((s) => flat - dot(p, s)), least = Math.min(...inside);
		if (least < dia / 2 - 1e-6) say('must', '2A.12', 'an LED that stands out past the edge');
		else if (least > 2 * wide + 1e-6) say('must', '2A.12', `an LED ${(least / IN).toFixed(1)} in from the edge`);
		if (Math.abs(Math.hypot(...p) - R) < 0.03) corners++;
		// The corners belong to both of their sides.
		sides.forEach((s, i) => { if (inside[i] - least < 0.002) on[i].push(dot(p, right(s))); });
	}
	if (corners < 8) say('must', '2A.12', `LEDs at ${corners} of the 8 corners`);
	if (on.some((l) => l.length < 3)) say('must', '2A.12', 'a side without an LED between its corners');
	for (const l of on) {
		l.sort((a, b) => a - b);
		const steps = l.slice(1).map((v, i) => v - l[i]), most = Math.max(...steps), least = Math.min(...steps);
		if (steps.length && most > least * 1.25) { say('must', '2A.12', 'LEDs that are not evenly spaced'); break; }
		if (steps.length && least < 2 * dia) { say('must', '2A.12', 'LEDs so close that they make a cluster'); break; }
	}
	return out;
}

/** From how far a driver sees the sign at `s` on street `e` who comes from `way` (1 with its meters), m: up to `far`, past bends and crests. */
export function seenFrom(e, s, way, { width, roadY, far }) {
	const spot = (d, o = 0) => { const t = s - way * d; return add(e.path.at(t), mul(right(e.path.dir(t)), o)); };
	const side = width(e, s, way), sign = add(spot(0), mul(right(e.path.dir(s)), way * (side + 0.6))), top = roadY(spot(0)) + 2.7;
	let seen = 0;
	for (let d = 15; d <= far; d += 5) {
		const eye = spot(d, way * 1.7), y = roadY(eye) + 1.1;
		for (let u = 5; u < d; u += 5) {
			const t = 1 - u / d, p = add(eye, mul(sub(sign, eye), t)), c = spot(u), o = Math.abs(dot(sub(p, c), right(e.path.dir(s - way * u))));
			// Past the sidewalk there are hedges, fences and houses.
			if (o > width(e, s - way * u, way) + 4.5 || y + (top - y) * t < roadY(c) + 0.25) return seen;
		}
		seen = d;
	}
	return seen;
}

/**
 * Chooses the approaches. `want`: { count, above: how many of them have a head over the sign }. `signs` as signs.mjs has them, `names` where
 * the street names hang and how far up; `flashers` the overhead ones; `hides(p, y, top)`: a post there would hide a sign;
 * `wires` as in beacons.mjs.
 */
export function plan({ net, want, seed = 1, signs, names, flashers, roadY, width, hides, wires, bound }) {
	const list = [], out = [], over = new Set(flashers.map((b) => b.node));
	net.nodes.forEach((n, id) => {
		if (n.ctl !== 'stop' || n.legs.length < 3 || n.opening || over.has(id)) return;
		if (flashers.some((b) => dist([b.p[0], b.p[2]], n.p) < FROM)) return;
		n.legs.forEach((l, leg) => {
			const e = l.e, q = signs.find((k) => k.leg === l && k.node === n && k.code.startsWith('R1-1'));
			if (!q || !l.stops || !l.in || ['ramp', 'alley'].includes(e.cls)) return;
			// Red that flashes beside a railroad means a train.
			if (e.rail && Math.abs(e.rail.s - q.s) < 150) return;
			const way = l.end ? 1 : -1, room = l.end ? q.s : e.len - q.s, need = (AHEAD[e.sec.mph] || AHEAD[25]) * FT * SURPRISE;
			const why = {};
			if (e.sec.mph >= FAST) why.fast = 1 + (e.sec.mph - FAST) / 10;
			if (room > need) { const seen = seenFrom(e, q.s, way, { width, roadY, far: need }); if (seen < need * 0.85) why.hidden = 0.8 + 1.6 * (1 - seen / need); }
			// Crashes come with traffic on both streets, and with luck: the city's file on this corner.
			const [a, b] = n.volumes, file = Math.sqrt(Math.min(a, 9000) * Math.min(b, 4000)) / 6000 * (0.3 + 1.7 * hash2(id * 4 + leg, 71, seed));
			if (file > 0.55) why.crashes = 0.7 + file;
			const reason = Object.keys(why).sort((x, y) => why[y] - why[x])[0];
			if (reason) list.push({ dead: net.nodes[l.end ? e.a : e.b].legs.length < 2, n, id, l, leg, q, reason, score: Object.values(why).reduce((t, v) => t + v, 0) + 0.2 * hash2(id * 4 + leg, 72, seed) });
		});
	});
	// The reasons take turns, or the one with the most cases would have all the lights.
	const nth = {}, asked = {};
	list.sort((x, y) => y.score - x.score || x.id - y.id || x.leg - y.leg);
	for (const q of list) { q.nth = nth[q.reason] = (nth[q.reason] || 0) + 1; asked[q.reason] = q.nth; }
	list.sort((x, y) => x.nth - y.nth || y.score - x.score || x.id - y.id || x.leg - y.leg);
	let quiet = 0;
	const count = { above: want.above, edge: want.count - want.above }, turned = [];
	for (const { n, id, l, leg, q, reason, dead } of list) {
		if (out.length >= want.count) break;
		if (out.some((o) => dist([o.p[0], o.p[2]], n.p) < GAP) || (dead && quiet >= want.count * DEAD)) continue;
		const named = names.filter((k) => k.p === q.p), top = q.up + q.h / 2, reach = named.length ? Math.max(...named.map((k) => k.top)) : 0;
		// A head has its place right over the sign, so the street names have to be on another one.
		const kind = !reach && count.above > 0 ? 'above' : count.edge > 0 ? 'edge' : null;
		if (!kind) continue;
		const y = top + HEAD.gap + HEAD.half, high = kind === 'above' ? y + HEAD.half + TOP.above : Math.max(reach, top) + TOP.edge, heading = q.f.map((v) => -v);
		const name = `${l.e.name} at ${(n.legs.find((k) => k.e.name !== l.e.name) || n.legs[(leg + 1) % n.legs.length]).e.name}`;
		// With its panel it stays clear of the wires to the houses, and before no other sign.
		if (wires.some((w) => { const v = sub([w.b[0], w.b[2]], [w.a[0], w.a[2]]), t = Math.max(0, Math.min(1, dot(sub(q.p, [w.a[0], w.a[2]]), v) / (dot(v, v) || 1))); return dist(add([w.a[0], w.a[2]], mul(v, t)), q.p) < 1.0 && w.a[1] + (w.b[1] - w.a[1]) * t - 4 * w.sag * t * (1 - t) < q.y + high + 1.0; })) { turned.push(`${name}: a wire`); continue; }
		if (hides(q.p, q.y, high)) { turned.push(`${name}: before another sign`); continue; }
		count[kind]--; quiet += dead ? 1 : 0;
		const dice = (k) => hash2(id * 4 + leg, k, seed), dense = kind === 'edge' && out.filter((o) => o.kind === 'edge').length % 3 === 1;
		out.push({
			id: out.length, node: id, leg, name, bound: bound(heading), why: reason, kind, p: [q.p[0], q.y, q.p[1]], f: norm(q.f), high, names: reach,
			sign: { code: q.code, w: q.w, up: q.up }, rate: 55, lit: 0.5,
			...(kind === 'above' ? { heads: [{ x: 0, y, c: 'R', size: HEAD.lens, circuit: 0 }], body: ['black', 'yellow', 'black', 'green'][Math.floor(dice(74) * 4)] }
				: { leds: { at: ring(dense ? 48 : 16, q.w / 2 - border(q.w) / 2), n: dense ? 48 : 16, flat: q.w / 2 - border(q.w) / 2, dia: LED, color: dice(75) < 0.75 ? 'R' : 'W', dims: true } }),
		});
	}
	const found = out.flatMap((q) => check(q, { control: net.nodes[q.node].ctl, overhead: over.has(q.node) }));
	return { list: out, found, turned, asked };
}

/** For the game: where each stands and what is on it. */
export const data = (list) => list.map((q) => ({
	id: q.id, node: q.node, leg: q.leg, name: q.name, why: q.why, kind: q.kind, p: q.p.map(r2), f: q.f.map(r3), up: r3(q.sign.up), w: r3(q.sign.w), high: r3(q.high), ...(q.names && { neck: r3(q.sign.up + q.sign.w / 2) }), rate: q.rate, lit: q.lit,
	...(q.kind === 'above' ? { heads: q.heads.map((h) => [r3(h.x), r3(h.y)]), body: q.body } : { leds: { n: q.leds.n, flat: Math.round(q.leds.flat * 1e4) / 1e4, color: q.leds.color } }),
}));
