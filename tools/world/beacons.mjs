// Overhead flashers over intersections with STOP signs (intersection control beacons: MUTCD, 11th Edition, Chapter 4S).
// The busier crossings without a signal have one: heads of one lens on a wire between two poles, or under the end of a mast
// arm. Red flashes toward everybody who has to stop, and yellow toward the street that does not. The STOP signs decide, as
// they do elsewhere. Placed after all else, among what stands by then, and without any of the build's dice: nothing else on
// the map moves for them. `check` holds the rules and runs on each one before anything is written.
import { add, sub, mul, dot, dist, right, norm, hash2, lerp } from './util.mjs';

const FT = 0.3048, INCH = 0.0254;
const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
/** Half the height of a head of one 12 in section, m. */
export const HALF = 13.5 * INCH / 2;
/** The middle of the heads over the road, with so many feet clear below them: 16 where it says nothing else. */
const middle = (clear = 16) => clear * FT + HALF + 0.08;
/** How deep a wire hangs in the middle, of its length, and the least from it to the middle of a head. */
const SAG = 0.028, DROP = 0.62;
/** What a wire keeps from one of the power company's that it passes under. */
const UNDER = 0.4;
/** From one hanger to the next along a wire, at least. */
const APART = 1.5;
/** Heads that belong this close along the wire share a hanger. */
const PAIR = 2.8;
/** All of them hang together over the middle where the streets have one narrow lane each way and meet within so many degrees of square. */
const SQUARE = 8, NARROW = 2.4;

/** How high the wire hangs `u` along it, and where. */
export const onWire = (w, u) => { const L = dist([w.a[0], w.a[2]], [w.b[0], w.b[2]]), t = u / L; return [lerp(w.a[0], w.b[0], t), lerp(w.a[1], w.b[1], t) - 4 * w.sag * t * (1 - t), lerp(w.a[2], w.b[2], t)]; };

/**
 * What is wrong with a beacon. `stops(leg)`: whether a STOP sign faces those who come in on that leg; `paved(p)`: how far
 * a place is inside the edge of the pavement; `control`: what the junction has.
 */
export function check(b, { control = 'stop', stops = () => true, paved = () => 0 } = {}) {
	const out = [], say = (level, rule, text) => out.push({ level, rule, text: `${b.name}: ${text}` });
	const faces = b.hangers.flatMap((h) => h.faces.map((f) => ({ ...f, on: h.on, y: h.on[1] - h.drop, hanger: h })));
	const of = (ap) => faces.filter((f) => f.leg === ap.leg);
	// 4S.01: a flash 50 to 60 times a minute, lit for half to two thirds of it.
	if (!(b.rate >= 50 && b.rate <= 60)) say('must', '4S.01', `flashes ${b.rate} times a minute`);
	if (!(b.lit >= 0.5 && b.lit <= 2 / 3 + 1e-6)) say('must', '4S.01', `lit for ${(b.lit * 100).toFixed(0)} percent of a flash`);
	if (control !== 'stop') say('must', '4S.02', `a beacon where the junction has a ${control}`);
	const all = b.approaches.every((ap) => ap.stops), yellow = b.approaches.filter((ap) => of(ap).some((f) => f.c === 'Y'));
	for (const ap of b.approaches) {
		const mine = of(ap), h = ap.heading, r = right(h), S = [ap.stop[0], ap.stop[2]];
		const tell = (level, rule, text) => say(level, rule, `${ap.bound}: ${text}`);
		if (!mine.length) { tell('must', '4S.02', 'no face toward this approach'); continue; }
		if (mine.some((f) => f.c !== 'R' && f.c !== 'Y')) tell('must', '4S.02', 'a face that is neither red nor yellow');
		if (mine.some((f) => f.c !== mine[0].c)) tell('must', '4S.02', 'red and yellow toward one approach');
		const red = mine.some((f) => f.c === 'R');
		// Red says stop, so the sign has to say so as well; and nobody who has to stop may be shown yellow.
		if (red && !(ap.stops && stops(ap.leg))) tell('must', '4S.02', 'flashing red without a STOP sign');
		if (!red && ap.stops) tell('must', '4S.02', 'flashing yellow toward a STOP sign');
		// Two reds side by side go together: one after the other they would be those of a railroad crossing.
		if (red && mine.some((f) => f.circuit !== mine[0].circuit && Math.abs(f.y - mine[0].y) < 0.6)) tell('must', '4S.02', 'two reds side by side that flash in turn');
		for (const f of mine) {
			const dx = f.on[0] - S[0], dz = f.on[2] - S[1], along = (dx * h[0] + dz * h[1]) / FT, o = dx * r[0] + dz * r[1];
			if (f.size !== 8 && f.size !== 12) tell('must', '4S.01', `a lens of ${f.size} in`);
			if (f.size !== 12 && along > 120) tell('must', '4S.02', `an 8 in lens ${along.toFixed(0)} ft beyond the stop line`);
			if (f.size !== 12 && ap.mph > 40) tell('should', '4S.02', `an 8 in lens at ${ap.mph} mph`);
			// 4S.01 has them hung as signals are: 4D.09, and the cone of 4D.07.
			const low = (f.y - HALF - ap.stop[1]) / FT, top = (f.y + HALF - ap.stop[1]) / FT, lim = along >= 53 ? 25.6 : 21 + (along - 40) * 4.6 / 13;
			if (low < 15) tell('must', '4D.09', `${low.toFixed(1)} ft over the road`);
			if (along >= 40 && top > lim + 0.05) tell('should', '4D.09', `top at ${top.toFixed(1)} ft, ${along.toFixed(0)} ft away`);
			if (along < 0) tell('must', '4S.02', 'a face behind the stop line');
			const mid = ap.lanes.reduce((t, l) => t + l.o, 0) / ap.lanes.length;
			if (Math.abs(o - mid) / FT > (along + 10) * Math.tan(20 * Math.PI / 180)) tell('should', '4D.07', `a face ${Math.abs((o - mid) / FT).toFixed(0)} ft beside its lane, ${along.toFixed(0)} ft on`);
		}
	}
	if (all && yellow.length) say('must', '4S.02', 'flashing yellow at an all-way stop');
	// Yellow is for one street: two approaches that meet may not both be told to go on with care.
	for (const p of yellow) for (const q of yellow) if (p.leg < q.leg && dot(p.heading, q.heading) > -0.7) say('must', '4S.02', `flashing yellow toward both ${p.bound} and ${q.bound}, which conflict`);
	// No pole in the road. 4S.02 lets a pedestal stand on an island, and there is none here.
	for (const q of b.poles) { const d = paved([q.p[0], q.p[2]]); if (d > 0) say('must', '4S.02', `a pole ${d.toFixed(2)} m inside the edge of the road`); }
	return out;
}

/** What the streets of each kind of place count for: the crossings out of town and between the houses come first. */
const PLACE = { rural: 1.5, suburb: 1.3, urban: 0.85, office: 0.8, industrial: 0.8, retail: 0.8 };
/** How far apart they are, so that a town has them here and there. */
const GAP = 620;

/** Where the wires of the power company are, as two ends, how high they are and how deep they hang: only the lowest of each pole. */
export function lowWires(grid) {
	if (!grid) return [];
	const P = grid.poles, at = (i) => [P[i * 10], P[i * 10 + 1], P[i * 10 + 2]], out = [];
	const line = (a, b, up, down, sag, drop = false) => out.push({ drop, a: [a[0], a[1] + up, a[2]], b: [b[0], b[1] + down, b[2]], sag: sag * Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) });
	for (let i = 0; i < P.length / 10; i++) if (P[i * 10 + 9] >= 0) line(at(i), at(P[i * 10 + 9]), 6.8, 6.8, 0.021);
	for (let i = 0; i < grid.spans.length; i += 2) line(at(grid.spans[i]), at(grid.spans[i + 1]), 6.8, 6.8, 0.021);
	for (let i = 0; i < grid.drops.length; i += 4) line(at(grid.drops[i]), grid.drops.slice(i + 1, i + 4), 8.7, 0, 0.035, true);
	return out;
}
/** Where two lines cross on the ground: how far along each, 0 to 1, or null. */
const meet = (a, b, c, d) => {
	const u = sub(b, a), v = sub(d, c), k = u[0] * v[1] - u[1] * v[0], w = sub(c, a);
	if (Math.abs(k) < 1e-9) return null;
	const s = (w[0] * v[1] - w[1] * v[0]) / k, t = (w[0] * u[1] - w[1] * u[0]) / k;
	return s >= 0 && s <= 1 && t >= 0 && t <= 1 ? [s, t] : null;
};
const flat = (p) => [p[0], p[2]];
const aside = (p, a, b) => { const v = sub(b, a), t = Math.max(0, Math.min(1, dot(sub(p, a), v) / (dot(v, v) || 1))); return dist(p, add(a, mul(v, t))); };

/**
 * Chooses the crossings and hangs the heads. `want`: { count, arms: how many of them on a mast arm, west }. `free(p, r)`: nothing
 * stands within r; `hides(p, y)`: a pole there would hide a sign; `foot(p, e, o)`: how high the ground is there; `roadY`, `paved`,
 * `width(e, s, side)`, `wires` from lowWires, `bound(d)`.
 */
export function plan({ net, want, signs, roadY, foot, paved, width, free, hides, wires, bound, log = () => {} }) {
	const out = [], turned = [];
	/** Off the pavement, with so much room to it all round. */
	const off = (p, room) => paved(p) <= 0 && Array.from({ length: 12 }, (_, i) => i * Math.PI / 6).every((a) => paved(add(p, [Math.cos(a) * room, Math.sin(a) * room])) <= 0);
	const no = (n, why) => turned.push(`${n.name}: ${why}`);
	const list = [];
	net.nodes.forEach((n, id) => {
		if (n.ctl !== 'stop' || n.legs.length < 3 || n.legs.length > 4 || n.opening || !PLACE[n.district]) return;
		if (n.legs.some((l) => !l.in || !l.out || ['ramp', 'alley'].includes(l.e.cls) || l.e.sec.median || l.e.sec.n > 2)) return;
		// Not beside a signal or a railroad crossing: red that flashes there means something else.
		if (n.legs.some((l) => net.nodes[l.end ? l.e.a : l.e.b].ctl === 'signal' && l.e.len < 170) || n.legs.some((l) => l.e.rail && Math.abs(l.e.rail.s - (l.end ? l.e.len : 0)) < 150)) return;
		const [a, b] = n.volumes;
		if (a < 2200 || b < 700) return;
		n.name = `${n.legs[n.majorLegs[0]].e.name} at ${(n.legs.find((l) => l.e.name !== n.legs[n.majorLegs[0]].e.name) || n.legs[1]).e.name}`;
		list.push({ n, id, score: (Math.min(a, 8000) + 2.2 * b) * PLACE[n.district] * (n.legs.length === 3 ? 0.42 : 1) });
	});
	list.sort((a, b) => b.score - a.score || a.id - b.id);
	const put = (q, style, done) => {
		// Not all of them where everybody stops: at more than half of them yellow flashes toward the bigger street.
		if (q.n.allway && out.filter((b) => b.allway).length >= Math.round(want.count * 0.4)) return false;
		if (out.some((o) => dist(flat(o.p), q.n.p) < GAP)) return false;
		const b = hang(q.n, q.id, style, no);
		if (!b) return false;
		out.push(b);
		done.add(q.id);
		return true;
	};
	const hang = (n, id, style, no) => {
		const dice = (k) => hash2(id, k, 41), top = roadY(n.p);
		// As the crews see it: whoever comes in, where they stop, and the lanes they come in.
		const approaches = n.legs.map((l, leg) => {
			const h = mul(l.d, -1), stop = add(n.p, mul(l.d, l.e.ends[l.end].stop || l.cut));
			const lanes = l.e.lanes[l.dirIn].filter((L, i, all) => L.mv !== 'L' || all.length === 1).map((L) => { const p = L.pts[L.pts.length - 1]; return { o: r2(dot(sub([p[0], p[1]], stop), right(h))) }; });
			return { leg, bound: bound(h), street: l.e.name, heading: h.map(r3), stop: [r2(stop[0]), r2(roadY(stop)), r2(stop[1])], mph: l.e.sec.mph, stops: !!l.stops, lanes };
		});
		// The highest the road comes under the heads.
		const crown = Math.max(top, ...approaches.map((a) => a.stop[1])), mid = r2(crown + middle(want.clear) + dice(1) * 0.12);
		// Where a pole may stand: at each corner, along either street, behind the curb and the sidewalk or off the shoulder.
		const corners = n.legs.map((l, i) => {
			const m = n.legs[(i + 1) % n.legs.length], spots = [];
			for (const [k, turn] of [[l, 1], [m, -1]]) {
				const e = k.e, side = k.end ? -turn : turn;
				const offs = e.rural ? [1.9, 2.6, 3.4] : e.sec.walk > 0 ? [...(e.sec.verge > 0.9 ? [Math.max(0.75, e.sec.verge / 2)] : []), e.sec.verge + e.sec.walk + 0.45, e.sec.verge + e.sec.walk + 0.9] : [1.2, 1.8, 2.4];
				for (let s = k.cut + 0.5; s < k.cut + 16; s += 0.75) for (const o of offs) {
					const at = k.end ? e.len - s : s;
					if (at < 1 || at > e.len - 1 || (e.drives || []).some((d) => d.side === side && Math.abs(d.s - at) < d.hw + 0.9)) continue;
					const p = add(e.path.at(at), mul(right(e.path.dir(at)), side * (width(e, at, side) + o)));
					spots.push({ p, e, o, cost: dist(p, n.p) + o * 0.4 });
				}
			}
			const good = [];
			for (const q of spots.sort((a, b) => a.cost - b.cost)) {
				if (good.length > 15) break;
				if (good.some((g) => dist(g.p, q.p) < 0.9)) continue;
				if (!off(q.p, q.e.rural ? 1.8 : 0.5) || !free(q.p, 1.3)) continue;
				q.y = foot(q.p, q.e, q.o);
				if (Math.abs(q.y - top) > 2.2 || hides(q.p, q.y) || wires.some((w) => aside(q.p, flat(w.a), flat(w.b)) < 0.7)) continue;
				good.push(q);
			}
			return good;
		});
		const circuit = (a) => (!a.stops ? 0 : n.allway && dice(2) < 0.35 ? a.leg % 2 : 1);
		const face = (a) => ({ leg: a.leg, c: a.stops ? 'R' : 'Y', circuit: circuit(a), size: 12 });
		const base = { id: out.length, node: id, name: n.name, p: [r2(n.p[0]), r2(top), r2(n.p[1])], style, allway: !!n.allway, era: r2(dice(3)), ...(want.west ? { west: true } : {}), rate: 52 + Math.floor(dice(4) * 8), lit: 0.5, approaches };
		const clearOf = (a, b, sag) => wires.every((w) => {
			const m = meet(flat(a), flat(b), flat(w.a), flat(w.b));
			if (!m) return true;
			const y = (k, t) => lerp(k.a[1], k.b[1], t) - 4 * k.sag * t * (1 - t);
			return y(w, m[1]) - y({ a, b, sag }, m[0]) > UNDER;
		});
		const away = (on) => wires.every((w) => aside(flat(on), flat(w.a), flat(w.b)) > 1.6);
		if (style === 'arm') {
			let best = null;
			for (const c of corners) for (const q of c) {
				// The arm ends over the middle, and the heads hang from its end.
				const long = dist(q.p, n.p), arm = [n.p[0], mid + 0.75, n.p[1]], from = [q.p[0], mid + 0.75, q.p[1]];
				if (long > 17.5 || long < 7 || !clearOf(from, arm, 0) || !away(arm)) continue;
				if (!best || long < best.long) best = { long, q, arm };
			}
			if (!best) { no(n, 'no corner for an arm'); return null; }
			const { q, long, arm } = best, d = norm(sub(n.p, q.p));
			return { ...base,
				poles: [{ kind: 'mast', p: [r2(q.p[0]), r2(q.y), r2(q.p[1])], h: r2(mid + 1.2 - q.y), arms: [{ dir: d.map(r3), len: r2(long + 0.25), y: r2(mid + 0.75 - q.y) }] }],
				hangers: [{ on: [r2(arm[0]), r2(arm[1] - 0.06), r2(arm[2])], drop: r2(0.69), faces: approaches.map(face) }],
				cabinet: { pole: 0 } };
		}
		let best = null;
		for (let i = 0; i < corners.length; i++) for (let j = i + 1; j < corners.length; j++) for (const a of corners[i]) for (const b of corners[j]) {
			const L = dist(a.p, b.p), d = norm(sub(b.p, a.p)), off = Math.abs(dot(sub(n.p, a.p), right(d))), along = dot(sub(n.p, a.p), d);
			if (L > 38 || L < 12 || off > 2.6 || along < L * 0.28 || along > L * 0.72) continue;
			// Slantwise over the middle, as far from the one street's line as from the other's.
			const slant = Math.max(...n.legs.map((l) => Math.abs(dot(l.d, d))));
			if (slant > 0.93) continue;
			const cost = L + off * 5 + Math.max(0, slant - 0.8) * 70 + Math.abs(along - L / 2) * 0.6 + (n.legs.length === 4 && (j - i) % 2 ? 9 : 0);
			if (best && cost >= best.cost) continue;
			// The wire is hung so that the heads come out at the right height wherever they are on it.
			const sag = r2(SAG * L), t = along / L, y = r2(mid + DROP + 4 * sag * t * (1 - t)), w = { a: [a.p[0], y, a.p[1]], b: [b.p[0], y, b.p[1]], sag };
			if (y - Math.min(a.y, b.y) > 9.6 || !clearOf(w.a, w.b, sag) || !away([n.p[0], 0, n.p[1]])) continue;
			best = { cost, a, b, L, d, w, along };
		}
		if (!best) { no(n, `no two corners for a wire (${corners.map((c) => c.length)} places)`); return null; }
		const { a, b, L, d, w, along } = best;
		// Where the wire passes over the lanes of each approach, that is where its head should be.
		const at = approaches.flatMap((ap) => {
			const r = right(ap.heading), two = ap.lanes.length > 1;
			return (two ? ap.lanes.map((l) => l.o) : [ap.lanes[0].o]).map((o) => {
				const k = dot(d, r), u = Math.abs(k) < 0.2 ? along : (o + dot(sub(flat(ap.stop), a.p), r)) / k;
				return { ap, u: Math.max(along - 7, Math.min(along + 7, u)) };
			});
		});
		// All four heads together over the middle, where every lane is close to it and looks straight at it. Else a pair here and a
		// pair there, each over the lanes it is for.
		const skew = Math.max(...n.legs.map((l, i) => { const k = Math.acos(Math.max(-1, Math.min(1, dot(l.d, n.legs[(i + 1) % n.legs.length].d)))) * 180 / Math.PI; return Math.min(Math.abs(k - 90), Math.abs(k - 180)); }));
		const together = skew <= SQUARE && approaches.every((ap) => ap.lanes.length === 1 && Math.abs(ap.lanes[0].o) < NARROW);
		const groups = [];
		if (together) groups.push({ u: along, l: approaches });
		else for (const q of at.sort((x, y) => x.u - y.u)) {
			const g = groups[groups.length - 1];
			if (g && q.u - g.from < PAIR && !g.l.includes(q.ap)) { g.l.push(q.ap); g.us.push(q.u); g.u = g.us.reduce((t, v) => t + v, 0) / g.us.length; } else groups.push({ from: q.u, u: q.u, us: [q.u], l: [q.ap] });
		}
		for (let i = 1; i < groups.length; i++) if (groups[i].u - groups[i - 1].u < APART) groups[i].u = groups[i - 1].u + APART;
		const wire = { a: w.a.map(r2), b: w.b.map(r2), sag: w.sag };
		// The box is on the pole that the power comes to: the one nearer a line.
		return { ...base,
			poles: [a, b].map((q) => ({ kind: 'strain', p: [r2(q.p[0]), r2(q.y), r2(q.p[1])], h: r2(w.a[1] + 0.35 - q.y), wood: dice(5) < 0.45, arms: [] })),
			wire,
			hangers: groups.map((g) => { const on = onWire(wire, g.u).map(r2); return { on, drop: r2(on[1] - mid), faces: g.l.map(face) }; }),
			cabinet: { pole: 0 } };
	};
	const done = new Set(), arms = want.arms || 0;
	// The arms go to the corners in town first, the wires to the crossroads outside it.
	const turnOf = (style, count) => { for (const q of list) { if (count <= 0) return; if (!done.has(q.id) && put(q, style, done)) count--; } };
	turnOf('arm', want.first === 'arm' ? arms : 0);
	turnOf('span', want.count - arms);
	turnOf('arm', want.first === 'arm' ? 0 : arms);
	out.forEach((b, i) => { b.id = i; serve(b, wires); });
	const all = out.flatMap((b) => check(b, { control: net.nodes[b.node].ctl, paved, stops: (leg) => signs.some((q) => q.code.startsWith('R1-1') && q.node === net.nodes[b.node] && q.leg === net.nodes[b.node].legs[leg]) }));
	log(`flashers over STOP signs: ${out.length} of ${list.length} that would do, ${out.filter((b) => b.style === 'span').length} on a wire, ${out.filter((b) => b.allway).length} where all stop, ${out.filter((b) => b.hangers.length > 1).length} in pairs`);
	return { list: out, found: all, turned };
}

/** Which pole has the box, and where its power comes from: a wire from a pole of the power company close by, or out of the ground. */
function serve(b, wires) {
	let best = null;
	b.poles.forEach((q, i) => {
		for (const w of wires) if (!w.drop) for (const p of [w.a, w.b]) {
			const far = dist(flat(p), flat(q.p)), to = [q.p[0], q.p[1] + Math.min(q.h - 0.5, 7), q.p[2]];
			if (far > 34 || far < 2 || (best && far >= best.far)) continue;
			best = { far, i, from: [r2(p[0]), r2(p[1] + 1.9), r2(p[2])], to: to.map(r2) };
		}
	});
	b.cabinet.pole = best ? best.i : 0;
	if (best) b.service = { from: best.from, to: best.to };
	// Its door is where whoever opens it stands off the road: away from the middle of the crossing.
	const q = b.poles[b.cabinet.pole];
	b.cabinet.f = norm(sub(flat(q.p), flat(b.p))).map(r3);
}
