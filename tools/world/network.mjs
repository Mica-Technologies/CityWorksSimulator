// Turns the street plan into designed roads: cross-sections with turn lanes, intersection
// geometry (kerb returns, crosswalks, stop lines), traffic control, lane paths and signal layouts.
// An edge runs from node a to b. Direction 0 is a to b, on the right of the centre line; direction 1
// is b to a, on its left. Lateral offsets are measured to the right of a->b.
import { check, buttonAt, buttonOk } from './mutcd.mjs';
import { clearSights } from './sights.mjs';
import * as reach from './arms.mjs';
import { packOf } from './rules.mjs';
import * as bikes from './bikes.mjs';
import { detection } from './loops.mjs';
import { Path, add, sub, mul, dist, lerp, clamp, norm, right, meet, smooth, hash2, dot, len } from './util.mjs';

const FT = 0.3048;

/**
 * lanes each way, lane width, half the centre lane, outer strip (shoulder, bike lane or parking),
 * grass verge, sidewalk, posted speed (mph) and daily traffic.
 *
 * A street of a plan may say otherwise in `set`. With `median: true` there the middle is a raised median, `c` half its
 * width, and `lefts` is how many left-turn lanes it wants at signals: they are cut out of the median, one beside the other,
 * each `POCKET` wide, and leave a nose beside them. Where a smaller street meets it without a signal the median runs on
 * (`opening: 'closed'` at the node, as when nothing is said) or lets people turn in from it (`'left_in'`); nobody crosses.
 *
 * `strip: 'angle'` in `set` is parking at 45 degrees, nose to the curb: `os` about 5.2. `close: true` lets
 * parking at the curb come up to 20 ft from the corners of a street of short blocks. `r` there makes wider corners, for trucks.
 * A node with two legs and `crossing: 'a name'` is a signal for people on foot in the middle of a block.
 */
export const SECTIONS = {
	main: { n: 2, w: 3.3, c: 1.65, os: 2.4, strip: 'park', verge: 0, walk: 3.8, mph: 30, vol: 19000, r: 6 },
	major: { n: 2, w: 3.5, c: 1.8, os: 0.6, strip: 'gutter', verge: 1.5, walk: 1.7, mph: 40, vol: 21000, r: 11 },
	minor: { n: 1, w: 3.4, c: 0, os: 1.5, strip: 'bike', verge: 1.2, walk: 1.6, mph: 35, vol: 11500, r: 9 },
	collector: { n: 1, w: 3.3, c: 0, os: 1.2, strip: 'shoulder', verge: 1.5, walk: 1.5, mph: 30, vol: 6000, r: 8 },
	core: { n: 1, w: 3.3, c: 0, os: 2.4, strip: 'park', verge: 0, walk: 3.2, mph: 25, vol: 7000, r: 4.6 },
	side: { n: 1, w: 3.1, c: 0, os: 2.2, strip: 'park', verge: 0, walk: 2.6, mph: 25, vol: 2800, r: 4.6 },
	industrial: { n: 1, w: 3.7, c: 0, os: 1.0, strip: 'shoulder', verge: 1.2, walk: 1.5, mph: 30, vol: 4200, r: 12 },
	local: { n: 1, w: 3.0, c: 0, os: 1.2, strip: 'none', verge: 1.4, walk: 1.5, mph: 25, vol: 700, r: 6 },
	alley: { n: 1, w: 2.7, c: 0, os: 0.3, strip: 'none', verge: 0, walk: 0, mph: 15, vol: 60, r: 2.5 },
	ramp: { n: 1, w: 4.2, c: 0, os: 2.0, strip: 'shoulder', verge: 0, walk: 0, mph: 35, vol: 7500, r: 12 },
};
const RANK = { main: 7, major: 7, ramp: 5, minor: 5, core: 4, collector: 4, industrial: 3, side: 2, local: 1, alley: 0.5 };
/** Full-width turn lane and taper lengths by class. */
const STORAGE = { main: [38, 16], major: [68, 32], minor: [48, 30], collector: [34, 26], core: [24, 12], industrial: [30, 26], ramp: [70, 40] };

/** Width of a left-turn lane cut out of a median, and half the median where there are two of them: a nose of a meter is left. */
const POCKET = 3.3, TWO = 3.8;

const angle = (d) => Math.atan2(d[1], d[0]);
const turn = (from, to) => { let a = to - from; while (a <= -Math.PI) a += Math.PI * 2; while (a > Math.PI) a -= Math.PI * 2; return a; };

export function buildNetwork(plan) {
	// Where children cross to a school there is a crosswalk at each STOP sign in the suburbs too.
	for (const n of plan.nodes) if ((plan.schools || []).some((q) => dist(q, n.p) < 40)) n.school = true;
	const { nodes, edges, districtAt } = plan, pack = packOf(plan.pack);
	for (const e of edges) {
		e.path = new Path(e.pts);
		e.len = e.path.length;
		const mid = e.path.at(e.len / 2);
		e.district = districtAt(mid);
		if (e.cls === 'main' && !e.set && Math.abs(mid[1]) > 1200) e.cls = 'major';
		e.sec = { ...SECTIONS[e.cls], ...e.set };
		const outer = ['rural'].includes(e.district);
		if (outer) { e.sec.walk = 0; e.sec.verge = 0; e.rural = true; e.sec.os = Math.max(e.sec.os, 1.0); }
		if (e.cls === 'major') e.sec.mph = outer ? 45 : ['urban', 'mill', 'downtown'].includes(e.district) ? 35 : 40;
		if (e.set?.mph) e.sec.mph = e.set.mph;
		if (e.cls === 'local' && e.district === 'suburb') e.oneWalk = true;
		e.vol = e.sec.vol * lerp(0.75, 1.25, hash2(e.name.length * 31 + e.name.charCodeAt(0), e.name.charCodeAt(1), 7)) * (outer ? 0.45 : 1);
		if (e.oneway) e.vol = e.sec.vol;
		bikes.facility(e, plan.bikes);
		e.ends = [{ n: e.a }, { n: e.b }];
	}

	// ------------------------------------------------------------ legs in clockwise order
	for (const n of nodes) {
		n.legs = n.legs.map((id) => {
			const e = edges[id], at0 = e.a === n.id;
			const p = at0 ? e.path.at(Math.min(14, e.len / 2)) : e.path.at(e.len - Math.min(14, e.len / 2));
			const d = norm(sub(p, n.p));
			// dirIn: the direction of travel that arrives here; dirOut leaves.
			return { e, end: at0 ? 0 : 1, d, a: angle(d), dirIn: at0 ? 1 : 0, dirOut: at0 ? 0 : 1, in: !e.oneway || !at0, out: !e.oneway || at0 };
		}).sort((p, q) => p.a - q.a);
		n.district = districtAt(n.p);
	}

	bikes.pathEnds(nodes);

	// ------------------------------------------------------------ traffic control
	for (const n of nodes) {
		if (n.gate) { n.ctl = 'gate'; continue; }
		if (n.legs.length === 1) { n.ctl = 'bulb'; continue; }
		if (n.legs.length === 2 && n.crossing) {
			// Nothing but a crosswalk with a signal of its own: it goes before every other, and stays away from them.
			const v = n.legs.reduce((t, l) => t + l.e.vol * 0.5, 0);
			Object.assign(n, { majorLegs: [0, 1], volumes: [Math.round(v), 0], signal: true, score: 1e7 + v });
			continue;
		}
		if (n.legs.length === 2) { n.ctl = 'free'; continue; }
		// Volumes entering on the bigger and the smaller street, as an engineer would for a warrant.
		const v = n.legs.map((l) => (l.in ? l.e.vol * (l.e.oneway ? 1 : 0.5) : 0));
		const byRank = n.legs.map((l, i) => [RANK[l.e.cls], v[i], i]).sort((a, b) => b[0] - a[0] || b[1] - a[1]);
		n.majorLegs = byRank.slice(0, 2).map((x) => x[2]);
		// The major street is the straightest pair among its legs.
		let best = -9;
		for (let i = 0; i < n.legs.length; i++) for (let j = i + 1; j < n.legs.length; j++) {
			const s = -dot(n.legs[i].d, n.legs[j].d) * 3 + Math.min(RANK[n.legs[i].e.cls], RANK[n.legs[j].e.cls]) * 1.5 + (n.legs[i].e.name === n.legs[j].e.name ? 0.6 : 0);
			if (s > best) { best = s; n.majorLegs = [i, j]; }
		}
		const majorV = n.majorLegs.reduce((s, i) => s + v[i], 0);
		const minorV = Math.max(...v.filter((_, i) => !n.majorLegs.includes(i)));
		n.volumes = [Math.round(majorV), Math.round(minorV)];
		// Warrant 1 in daily terms: about 8,000 to 11,000 a day on the major street and 2,400 on the
		// larger minor approach; less in the core, where people on foot count too.
		const core = ['downtown', 'mill'].includes(n.district);
		const m = n.legs.filter((_, i) => !n.majorLegs.includes(i)).map((l) => l.e.cls);
		n.signal = (majorV > 7000 && minorV > 1600) || (core && majorV > 5600 && minorV > 1200 && m.some((c) => c !== 'local')) || m.includes('ramp');
		// Where nobody comes out of the side street, as at a ramp that only leads away, there is nothing to signal.
		if (minorV === 0) n.signal = false;
		n.score = majorV + minorV * 2 + (m.includes('ramp') ? 1e6 : 0) + (n.major ? 1e5 : 0);
		n.ctl = 'stop';
	}
	// Signals too close together make each other worse: the busier one stays.
	const wants = nodes.filter((n) => n.signal).sort((a, b) => b.score - a.score);
	const kept = [];
	for (const n of wants) {
		const gap = ['downtown', 'mill'].includes(n.district) ? 92 : n.legs.some((l) => l.e.cls === 'ramp') ? 110 : 136;
		if (kept.some((k) => dist(k.p, n.p) < gap)) { n.signal = false; continue; }
		n.ctl = 'signal';
		kept.push(n);
	}
	// Out of town the roads have no sidewalks, except the through roads where they come to a signal.
	for (const e of edges) if (e.rural && ['main', 'major', 'minor', 'collector', 'core', 'industrial'].includes(e.cls) && (nodes[e.a].ctl === 'signal' || nodes[e.b].ctl === 'signal')) {
		e.rural = false;
		e.sec.walk = SECTIONS[e.cls].walk;
		e.sec.verge = SECTIONS[e.cls].verge;
	}
	for (const n of nodes) {
		if (n.ctl !== 'stop') continue;
		// All-way stops where two similar busy streets meet; otherwise the minor street stops.
		const [a, b] = n.volumes;
		n.allway = n.legs.length === 4 && b * 2 > a * 0.62 && a > 2500 && !n.legs.some((l) => l.e.sec.n > 1);
		n.legs.forEach((l, i) => { l.stops = n.allway || !n.majorLegs.includes(i); });
	}

	// Where a street with a median meets a smaller one that has no signal, the median stays between the two directions.
	for (const n of nodes) {
		const split = n.ctl === 'stop' && n.majorLegs.every((i) => n.legs[i].e.sec.median);
		n.opening = split ? n.opening || 'closed' : null;
	}

	// ------------------------------------------------------------ approach lanes
	for (const n of nodes) for (const l of n.legs) {
		const e = l.e, end = e.ends[l.end];
		Object.assign(end, { c: e.sec.c, os: e.sec.os, rw: 0, L: 0, T: 1, lanes: [] });
		l.moves = {};
		if (!l.in) continue;
		const heading = angle(mul(l.d, -1));
		n.legs.forEach((o, i) => {
			if (o === l || !o.out) return;
			const t = turn(heading, o.a);
			const mv = Math.abs(t) < 0.62 ? 'T' : t < 0 ? 'L' : 'R';   // clockwise is right
			if (l.moves[mv] === undefined || (mv === 'T' && Math.abs(t) < Math.abs(turn(heading, n.legs[l.moves[mv]].a)))) l.moves[mv] = i;
		});
		if (n.opening) for (const k of ['L', 'T', 'R']) if (n.majorLegs.includes(n.legs.indexOf(l)) ? k === 'L' && n.opening === 'closed' : k !== 'R') delete l.moves[k];
		const M = l.moves, has = (k) => M[k] !== undefined;
		const all = ['L', 'T', 'R'].filter(has).join('');
		const [store, taper] = STORAGE[e.cls] || [0, 1];
		const wide = n.ctl === 'signal' && STORAGE[e.cls] !== undefined;
		if (e.oneway && n.ctl === 'signal') {
			end.lanes = [{ mv: has('T') ? 'LT' : 'L', o: -e.sec.w / 2, w: e.sec.w * 0.86 }, { mv: 'R', o: e.sec.w * 0.45, w: e.sec.w * 0.86 }];
			end.rw = 2.4; end.L = store; end.T = taper; end.split = true;
		} else if (wide && has('L') && (has('T') || has('R'))) {
			end.c = e.sec.c > 0 ? e.sec.c : e.cls === 'core' ? 1.5 : 1.6;
			end.os = ['park', 'angle'].includes(e.sec.strip) ? 0.5 : e.sec.c > 0 ? e.sec.os : 0.6;
			end.os = bikes.endStrip(e) ?? end.os;
			end.L = store; end.T = taper;
			const two = e.sec.median && e.sec.lefts > 1 && n.legs[M.L].e.sec.n > 1;
			// A wide street that ends here: no more lanes turn right than there are lanes to turn into, and the others turn left.
			end.fan = !!e.sec.median && !has('T') && has('R');
			const rights = end.fan ? Math.min(e.sec.n, n.legs[M.R].e.sec.n) : e.sec.n, extra = e.sec.n - rights, room = n.legs[M.L].e.sec.n - extra;
			if (room < 0) throw new Error(`${e.name} ends with ${e.sec.n} lanes at ${n.legs[M.L].e.name}, which has room for ${e.sec.n + room}`);
			const pockets = extra ? Math.min(room, two ? 2 : 1) : two ? 2 : 1;
			if (pockets > 1) end.c = Math.max(TWO, e.sec.c);
			for (let k = 0; k < pockets; k++) end.lanes.push({ mv: 'L', left: true });
			for (let k = 0; k < e.sec.n; k++) end.lanes.push({ mv: has('T') ? 'T' : k < extra ? 'L' : 'R' });
			const big = e.sec.n > 1 && has('T') && has('R') && ['major', 'ramp'].includes(n.legs[M.R].e.cls);
			if (big) { end.rw = 3.3; end.lanes.push({ mv: 'R', rightLane: true }); }
			else if (has('T') && has('R')) end.lanes[end.lanes.length - 1].mv = 'TR';
		} else {
			if (wide && e.sec.strip === 'park') { end.os = bikes.endStrip(e) ?? 0.5; end.L = 14; end.T = 5; }
			// Parking at an angle stops well before the corner, where it would hide people.
			if (e.sec.strip === 'angle') { end.os = 0.5; end.L = 9; end.T = 6; }
			// Of three and more the ones in the middle only go on: nobody turns across the lane beside them.
			for (let k = 0; k < e.sec.n; k++) end.lanes.push({ mv: k && k < e.sec.n - 1 && has('T') ? 'T' : all || 'T' });
			if (e.sec.n > 1) {
				end.lanes[0].mv = e.sec.c > 0 && has('L') ? 'T' : all.replace('R', '') || 'T';
				end.lanes[e.sec.n - 1].mv = all.replace('L', '') || 'T';
				if (e.sec.c > 0 && has('L')) { end.lanes.unshift({ mv: 'L', left: true }); end.L = Math.min(store, 40); end.T = taper; }
			}
		}
		end.lefts = end.lanes.filter((q) => q.left).length;
		end.pocket = e.sec.median ? end.lefts * POCKET : 0;
		// Turn lanes must fit the block. One with a median has them at one end only, more often than not.
		const far = nodes[l.end === 0 ? e.b : e.a], alone = e.sec.median && far.ctl !== 'signal' && far.opening !== 'left_in';
		const room = alone ? e.len * 0.8 - 24 : e.len * 0.42 - 14;
		if (end.L + end.T > room) { const k = Math.max(0.12, room / (end.L + end.T)); end.L *= k; end.T *= k; }
	}

	// ------------------------------------------------------------ kerb returns
	const half = (l, side) => {
		// Half width at the node end, looking out from the node: side 1 is right (leaving), -1 left.
		const e = l.e, s = l.end === 0 ? 0 : e.len;
		return width(e, s, l.end === 0 ? side : -side);
	};
	for (const n of nodes) {
		const k = n.legs.length;
		for (const l of n.legs) l.cut = n.ctl === 'gate' ? 0 : n.ctl === 'bulb' ? 0.01 : 1.5;
		n.corners = [];
		if (k < 2) continue;
		for (let i = 0; i < k; i++) {
			const l = n.legs[i], m = n.legs[(i + 1) % k];
			let th = m.a - l.a;
			if (th <= 0) th += Math.PI * 2;
			const p = add(n.p, mul(right(l.d), half(l, 1))), q = add(n.p, mul(right(m.d), -half(m, -1)));
			const c = { i, j: (i + 1) % k, th };
			if (th < 2.9) {
				const t = meet(p, l.d, q, m.d), u = meet(q, m.d, p, l.d);
				const r = Math.min(l.e.sec.r, m.e.sec.r, l.e.set?.r && m.e.set?.r ? 24 : 14) + (Math.min(l.e.sec.n, m.e.sec.n) > 1 ? 2 : 0);
				const T = r / Math.tan(th / 2);
				Object.assign(c, { r, ti: t + T, tj: u + T, apex: add(p, mul(l.d, t)) });
				c.centre = add(add(p, mul(l.d, c.ti)), mul(right(l.d), r));
				l.cut = Math.max(l.cut, c.ti + 0.3);
				m.cut = Math.max(m.cut, c.tj + 0.3);
			}
			n.corners.push(c);
		}
		for (const l of n.legs) l.cut = Math.min(l.cut, l.e.len * 0.45);
		if (n.ctl === 'free') for (const l of n.legs) l.cut = Math.max(l.cut, 1.5);
	}
	for (const n of nodes) for (const l of n.legs) {
		const end = l.e.ends[l.end];
		end.cut = l.cut;
		end.leg = l;
		// Crosswalks where there are sidewalks to join: every leg at a signal, stopped legs in town.
		const walk = l.e.sec.walk > 0 && (n.legs.length > 2 || (n.crossing && l === n.legs[0]));
		const urban = ['downtown', 'urban', 'mill'].includes(n.district);
		end.xw = walk && l.e.cls !== 'ramp' && (n.ctl === 'signal' || ((urban || n.school) && l.stops)) ? [l.cut + 0.7, l.cut + (n.ctl === 'signal' ? 3.7 : 3.1)] : null;
		const stops = l.in && (n.ctl === 'signal' || l.stops);
		end.stop = stops ? (end.xw ? end.xw[1] + (l.e.cls === 'industrial' ? 1.7 : 1.25) : l.cut + 1.25) : 0;
		if (bikes.box(l.e, end, n, l)) { end.box = true; end.stop += bikes.SETBACK; }
		if (end.xw && n.ctl === 'signal') end.style = ['downtown', 'mill'].includes(n.district) || l.e.sec.n > 1 ? 'continental' : 'lines';
		else end.style = 'lines';
	}

	let lanes = buildLanes(nodes, edges);
	const swept = roomForBuses(nodes);
	if (swept.moved) lanes = buildLanes(nodes, edges);
	const signals = nodes.filter((n) => n.ctl === 'signal');
	signals.forEach((n, i) => { n.sig = i; });
	return { nodes, edges, lanes, signals, swept, pack };
}

// ---------------------------------------------------------------- room for a bus to turn

/** A 40 ft bus: from its middle to the nose, the front axle and the rear one, half its width, and how far the wheels turn. */
const BUS = { nose: 6.1, front: 3.35, rear: 3.72, half: 1.28, lock: 0.78, rate: 0.8 };

/** Drives a bus along a line, wheels pointed a little ahead of the front axle and to the inside of a left turn, and gives its corners and sides at every step. */
function drive(line, step) {
	const cum = [0];
	for (let i = 1; i < line.length; i++) cum.push(cum[i - 1] + dist(line[i - 1], line[i]));
	const at = (s) => { let i = 1; while (i < line.length - 1 && cum[i] < s) i++; return [0, 1].map((k) => lerp(line[i - 1][k], line[i][k], (s - cum[i - 1]) / Math.max(cum[i] - cum[i - 1], 1e-6))); };
	const base = BUS.front + BUS.rear, v = 1.8, dt = 0.06;
	let h = norm(sub(at(4), at(0))), rear = at(0), wheel = 0, s = base;
	for (let t = 0; t < 40 && s < cum[cum.length - 1] - 5; t += dt) {
		const nose = add(rear, mul(h, base));
		for (let k = 0; k < 8 && dist(at(s + 0.1), nose) < dist(at(s), nose); k++) s += 0.1;
		const way = (q) => angle(sub(at(q + 1), at(q))), side = right(norm(sub(at(s + 1), at(s))));
		const to = sub(add(at(s + 3.4), mul(side, 3 * clamp(turn(way(s), way(s + 7)), -1, 0))), rear), far = len(to), want = clamp(Math.atan(2 * base * dot(to, right(h)) / (far * far)), -BUS.lock, BUS.lock);
		wheel += clamp(want - wheel, -BUS.rate * dt, BUS.rate * dt);
		const a = angle(h) + v * Math.tan(wheel) / base * dt;
		h = [Math.cos(a), Math.sin(a)];
		rear = add(rear, mul(h, v * dt));
		const mid = add(rear, mul(h, BUS.rear));
		for (const x of [-BUS.nose, -3, 0, 3, BUS.nose]) for (const y of [-BUS.half, BUS.half]) step(add(add(mid, mul(h, x)), mul(right(h), y)));
	}
}

/**
 * A long bus swings over the middle of the street it turns into. Where that would take it through whoever waits there,
 * the stop line is set back until it has room: on the streets that carry buses, by 30 ft at most, and not at a bicycle
 * box. Any other turn like that is called tight, and so is one where the nose passes over the far curb: buses are sent
 * another way. So they are where they would meet traffic that does not stop.
 */
function roomForBuses(nodes) {
	const big = (l) => !['local', 'ramp'].includes(l.e.cls), busy = (l) => ['main', 'major', 'minor', 'collector', 'industrial'].includes(l.e.cls), out = { moved: 0, most: 0, tight: new Set() };
	for (const n of nodes) {
		if (n.legs.length < 3) continue;
		const need = new Map();
		for (const l of n.legs) for (const L of l.in && big(l) ? l.e.lanes[l.dirIn] : []) for (const w of L.next) {
			const m = n.legs[w.out], end = m.e.ends[m.end];
			if (w.mv === 'T' || !big(m)) continue;
			const exit = m.e.lanes[m.dirOut].find((x) => x.id === w.to[0]), left = end.lanes[0]?.left;
			const key = `${l.e.id * 2 + L.dir}>${m.e.id * 2 + m.dirOut}`;
			let reach = 0, curb = 0;
			drive([...L.pts.slice(-5), ...w.pts.slice(1), ...exit.pts.slice(1, 8)], (p) => {
				const q = sub(p, n.p), a = dot(q, m.d);
				if (a > 45) return;
				const s = m.end === 0 ? a : m.e.len - a, c = centre(m.e, s), cut = pocket(m.e, s, m.dirIn);
				if (a > m.cut) curb = Math.max(curb, dot(q, right(m.d)) - width(m.e, s, m.end === 0 ? 1 : -1));
				if (a > reach && dot(q, right(m.d)) < (m.e.sec.median ? cut - c : left && a < end.L + end.T ? c - m.e.sec.w + 0.6 : -c - 0.6)) reach = a;
			});
			if (curb > 0.9) out.tight.add(key);
			const back = reach + 0.6;
			if (!end.stop && back - end.cut > 9.1) out.tight.add(key);
			if (!end.stop || back <= end.stop) continue;
			if (end.box || !busy(l) || !busy(m) || back - Math.max(end.xw?.[1] ?? 0, end.cut) > 9.1) out.tight.add(key);
			else need.set(end, Math.max(need.get(end) || 0, back));
		}
		for (const [end, back] of need) { out.most = Math.max(out.most, back - end.stop); end.stop = back; out.moved++; }
	}
	return out;
}

// ---------------------------------------------------------------- cross-section along an edge

const blend = (e, end, s) => {
	const from = end === 0 ? s : e.len - s;
	const E = e.ends[end];
	if (!E.L) return 0;
	const start = (E.cut || 0) + E.L;
	return 1 - clamp((from - start) / E.T, 0, 1);
};

/** Half of the space between the two directions' through lanes at s. */
export function centre(e, s) {
	const a = blend(e, 0, s), b = blend(e, 1, s);
	return e.sec.c + ((e.ends[0].c ?? e.sec.c) - e.sec.c) * a + ((e.ends[1].c ?? e.sec.c) - e.sec.c) * b;
}
export function strip(e, s) {
	const a = blend(e, 0, s), b = blend(e, 1, s);
	return e.sec.os + ((e.ends[0].os ?? e.sec.os) - e.sec.os) * a + ((e.ends[1].os ?? e.sec.os) - e.sec.os) * b;
}
export const rightLane = (e, s, dir) => { const E = e.ends[dir === 0 ? 1 : 0]; return (E.rw || 0) * blend(e, dir === 0 ? 1 : 0, s); };

/** How much of a median the left-turn lanes of direction `dir` take at s. */
export const pocket = (e, s, dir) => { const end = dir === 0 ? 1 : 0; return (e.ends[end].pocket || 0) * blend(e, end, s); };

/** Kerb distance from the centre line at s: side 1 is the right of a->b, -1 the left. */
export function width(e, s, side) {
	if (e.oneway) return side > 0 ? e.sec.w / 2 + e.sec.os + rightLane(e, s, 0) : e.sec.w / 2 + 1.1;
	const dir = side > 0 ? 0 : 1;
	return centre(e, s) + e.sec.n * e.sec.w + rightLane(e, s, dir) + strip(e, s) + bikes.extra(e, s, side);
}

/** Middle of an approach lane, measured to the right of its own direction of travel. */
function laneOffset(e, dir, k, s) {
	const E = e.ends[dir === 0 ? 1 : 0], L = E.lanes[k];
	if (e.oneway) {
		if (!E.split) return 0;
		const t = blend(e, 1, s);
		return (L.o + L.w / 2 + (L.mv === 'R' ? 0.6 : -0.2)) * t;
	}
	const c = centre(e, s), t = blend(e, dir === 0 ? 1 : 0, s);
	const lefts = E.lefts || 0;
	if (L.left && e.sec.median) return lerp(c + e.sec.w / 2, c - (lefts - k - 0.5) * POCKET, smooth(0, 1, t));
	if (L.left) {
		// From the inner through lane across into the middle, once there is room for it.
		return lerp(c + e.sec.w / 2, 0, smooth(0, 1, t));
	}
	if (L.rightLane) return lerp(c + (e.sec.n - 0.5) * e.sec.w, c + e.sec.n * e.sec.w + E.rw / 2, smooth(0, 1, t));
	return c + (k - lefts + 0.5) * e.sec.w;
}

function buildLanes(nodes, edges) {
	// One path for each approach lane, from the start of the edge to its stop line, then the paths
	// across the intersections that join them.
	const lanes = [];
	for (const e of edges) {
		e.lanes = [[], []];
		for (const dir of e.oneway ? [0] : [0, 1]) {
			const from = e.ends[dir === 0 ? 0 : 1], to = e.ends[dir === 0 ? 1 : 0];
			const count = Math.max(1, to.lanes.length || e.sec.n);
			if (!to.lanes.length) to.lanes = Array.from({ length: e.sec.n }, () => ({ mv: 'T' }));
			for (let k = 0; k < count; k++) {
				const a = from.cut, b = e.len - Math.max(to.stop || 0, to.cut);
				const pts = [];
				for (const s of e.path.stations(a, Math.max(a + 1, b), 6)) {
					const s0 = dir === 0 ? s : e.len - s;
					const off = laneOffset(e, dir, k, s0) * (dir === 0 ? 1 : -1);
					pts.push([...e.path.offset(s0, off), s0]);
				}
				const base = to.lanes[k].left ? 0 : to.lanes[k].rightLane ? e.sec.n - 1 : k - (to.lefts || 0);
				const L = { id: lanes.length, edge: e.id, dir, k, base: clamp(base, 0, e.sec.n - 1), mv: to.lanes[k].mv, pts, to: dir === 0 ? e.b : e.a, split: b - a - to.L - to.T, turnLane: !!(to.lanes[k].left || to.lanes[k].rightLane), next: [] };
				lanes.push(L);
				e.lanes[dir].push(L);
			}
		}
	}
	for (const n of nodes) {
		for (const l of n.legs) {
			if (!l.in || !l.moves) continue;
			for (const L of l.e.lanes[l.dirIn]) for (const mv of L.mv) {
				const o = l.moves[mv];
				if (o === undefined) continue;
				const out = n.legs[o], outs = out.e.lanes[out.dirOut];
				const N = out.e.sec.n;
				const E = l.e.ends[l.end];
				const base = mv === 'L' ? Math.min(E.lefts > 1 || E.fan ? L.k : 0, N - 1) : mv === 'R' ? (E.fan ? Math.max(0, N - E.lanes.length + L.k) : N - 1) : Math.min(L.base, N - 1);
				// Every approach lane of the next edge that starts in that lane can be entered from here.
				const targets = outs.filter((x) => x.base === base);
				if (!targets.length) continue;
				const p = L.pts[L.pts.length - 1], q = targets[0].pts[0];
				const d0 = mul(l.d, -1), d1 = out.d;
				const t = meet(p, d0, q, d1);
				const D = dist(p, q);
				let h0 = D * 0.4, h1 = D * 0.4;
				if (mv !== 'T' && t !== null && t > 0) { h0 = clamp(t * 0.72, 1, D); h1 = clamp(-meet(q, d1, p, d0) * 0.72, 1, D); }
				const c0 = add(p, mul(d0, h0)), c1 = sub(q, mul(d1, h1));
				const m = Math.max(4, Math.ceil(D / 2.2));
				const pts = Array.from({ length: m + 1 }, (_, i) => {
					const u = i / m, v = 1 - u;
					return [0, 1].map((k) => v * v * v * p[k] + 3 * v * v * u * c0[k] + 3 * v * u * u * c1[k] + u * u * u * q[k]);
				});
				L.next.push({ mv, node: n.id, leg: n.legs.indexOf(l), out: o, pts, to: targets.map((x) => x.id) });
			}
		}
	}
	return lanes;
}

// ---------------------------------------------------------------- signal design

const NAMES = ['northbound', 'eastbound', 'southbound', 'westbound'];
export const bound = (h) => NAMES[((Math.round(Math.atan2(h[0], -h[1]) / (Math.PI / 2)) % 4) + 4) % 4];

/** ITE clearance times: yellow from the approach speed, red from the width to cross. */
export function clearance(mph, grade, widthM) {
	const v = mph * 1.46667;                            // ft/s; mph is the 85th percentile speed
	const y = 1.0 + v / (2 * 10 + 64.4 * grade);
	const r = (widthM / FT + 20) / v - 1.0;
	return [clamp(Math.ceil(y * 10 - 0.01) / 10, 3.0, 6.0), clamp(Math.ceil(r * 10 - 0.01) / 10, 1.0, 6.0)];
}

/** The crosswalk over leg `i` of a junction, from curb to curb, and where the sidewalk goes on from each end of it: out along this street, and
 * round the corner to the next. `P3` gives a place its height. */
export function crossingAt(n, i, P3) {
	const legs = n.legs, l = legs[i], end = l.e.ends[l.end];
	const at = (end.xw[0] + end.xw[1]) / 2, s = l.end === 0 ? at : l.e.len - at;
	const R1 = width(l.e, s, l.end === 0 ? 1 : -1), L1 = width(l.e, s, l.end === 0 ? -1 : 1);
	const a = add(add(n.p, mul(l.d, at)), mul(right(l.d), R1)), b = add(add(n.p, mul(l.d, at)), mul(right(l.d), -L1));
	const length = R1 + L1;
	const mid = (m, sd, at2) => {
		const s2 = m.end === 0 ? at2 : m.e.len - at2, es = m.end === 0 ? sd : -sd, r = right(m.e.path.dir(s2));
		return add(m.e.path.at(s2), mul(r, es * (width(m.e, s2, es) + 0.15 + m.e.sec.verge + m.e.sec.walk / 2)));
	};
	const goes = (m, sd) => m.e.sec.walk > 0 && !(m.e.oneWalk && (m.end === 0 ? sd : -sd) < 0);
	const out = (m, sd, from) => { const r = [], far = Math.min(from + 46, m.e.len / 2); for (let q = from; q < far; q += 9) r.push(mid(m, sd, q)); r.push(mid(m, sd, Math.max(far, from + 1))); return r; };
	const on = [1, -1].map((sd) => {
		const land = mid(l, sd, at), paths = [];
		if (goes(l, sd)) paths.push([land, ...out(l, sd, at + 4)]);
		const ci = sd > 0 ? i : (i + legs.length - 1) % legs.length, c = n.corners[ci], m = legs[sd > 0 ? (i + 1) % legs.length : ci];
		if (m !== l && c && goes(m, -sd)) {
			const turn = c.centre ? [add(c.centre, mul(norm(sub(c.centre, c.apex)), -Math.max(0.3, c.r - 0.15 - (l.e.sec.verge + m.e.sec.verge) / 2 - (l.e.sec.walk + m.e.sec.walk) / 4)))] : [];
			paths.push([land, ...turn, ...out(m, -sd, (m.e.ends[m.end].cut || 2) + 1)]);
		}
		return paths.map((q) => q.map((v) => P3(v, 0.15)));
	});
	return { on, wide: l.e.sec.walk, a: P3(a, 0.15), b: P3(b, 0.15), w: round(Math.abs(end.xw[1] - end.xw[0])), len: round(length), long: length };
}

/** Least room, m, between two faces of one approach, between two hangers on a wire, and how far apart two heads may be to share one. */
const APART = 2.46, HANGERS = 1.15, SHARE = 1.0;

/** Hangs heads that come close to each other on a single wire together, two on one hanger. How many pairs there are, or null if it can't be. */
function gather(heads, along) {
	const on = [...heads].sort((a, b) => a.u - b.u), groups = [], mid = (on[0].u + on.at(-1).u) / 2, taken = new Set();
	const near = on.slice(1).map((b, i) => [b.u - on[i].u, on[i], b]).filter(([d, a, b]) => d <= SHARE && a.leg !== b.leg).sort((p, q) => p[0] - q[0]);
	for (const [, a, b] of near) if (!taken.has(a) && !taken.has(b)) { groups.push([a, b]); taken.add(a).add(b); }
	const pairs = groups.length;
	for (const q of on) if (!taken.has(q)) groups.push([q]);
	const put = (g, u) => { for (const q of g) q.u = round(u); };
	for (const g of groups) put(g, g.reduce((t, q) => t + q.u, 0) / g.length);
	// Each approach keeps its faces apart: whoever is farther from the middle goes farther out.
	const least = (a, b) => (APART + (a.type === 'doghouse' || b.type === 'doghouse' ? 0.2 : 0)) / Math.sqrt(1 - dot(along, a.h) ** 2) + 0.01;
	for (let k = 0; k < 6; k++) for (const a of on) for (const b of on) if (a.leg === b.leg && a.u < b.u && b.u - a.u < least(a, b)) {
		const g = groups.find((q) => q.includes(Math.abs(a.u - mid) > Math.abs(b.u - mid) ? a : b)), out = least(a, b) - (b.u - a.u);
		put(g, g[0].u + (g.includes(b) ? out : -out));
	}
	const at = groups.map((g) => g[0].u).sort((a, b) => a - b);
	return at.every((u, i) => !i || u - at[i - 1] >= HANGERS) ? pairs : null;
}

/** The same signal with all its heads on one wire from corner to corner, where the junction is small and no approach is the worse for it. */
function across(sig, bad, again) {
	if (sig.approaches.length !== 4 || sig.approaches.some((ap) => ap.lanes.length > 2 || ap.left === 'protected' || ap.mph > 35)) return null;
	// Every one with no phase for lefts, and a third of the others.
	if (sig.approaches.some((ap) => ap.leftPhase) && hash2(Math.round(sig.p[0]), Math.round(sig.p[2]), 811) > 0.34) return null;
	const could = [[0, 2], [1, 3]].map(again).filter((s) => s.style === 'span' && s.pairs >= 2 && s.mutcd.length <= bad.length && s.mutcd.every((b) => b.level !== 'must'));
	return could.sort((a, b) => b.pairs - a.pairs)[0] || null;
}

/** The old hardware for a signal of the Southwest, instead of `was`: `how` is 'wire', all of it on one from corner to corner, or 'post', on frames
 * at the tops of posts. `eye`: what sees its cars since the loops were given up. Null where the manual would have more against it than against mast arms. Everything that crews and traffic
 * know it by stays: its number, its name, its phases and its cabinet. */
export function older(n, net, ground, was, how, eye) {
	const make = (wire) => designSignal(n, net, ground, () => 0.5, how === 'wire' ? 'span' : 'post', wire, true);
	const could = (how === 'wire' ? [[0, 2], [1, 3]].map(make) : [make(null)]).filter((s) => s.style === (how === 'wire' ? 'span' : 'post') && (how === 'post' || s.pairs >= 2) && s.mutcd.length <= was.mutcd.length && s.mutcd.every((b) => b.level !== 'must')
		&& s.poles.every((p) => Math.hypot(p.p[0] - was.cabinet.p[0], p.p[2] - was.cabinet.p[2]) > 1.2) && JSON.stringify(s.phases) === JSON.stringify(was.phases));
	const { pairs, ...one } = could.sort((a, b) => b.pairs - a.pairs)[0] || {};
	return one.id === undefined ? null : { ...one, era: Math.min(was.era, 0.3), cabinet: was.cabinet, ...(how === 'post' && { framed: true }), ...(eye && { detection: { ...one.detection, kind: eye, scars: true } }) };
}

/** Phases, heads, poles, detectors and the cabinet of one signal. `ground(p)` gives the height. `wire`: the two corners of a single wire. `desert`: an
 * old one among the hardware of the Southwest, with the cabinet of the rest. */
export function designSignal(n, net, ground, R, force = null, wire = null, desert = false) {
	const dice = R, drawn = [];
	R = () => { drawn.push(dice()); return drawn.at(-1); };
	const legs = n.legs;
	const [i0, j0] = n.majorLegs;
	const heading = (l) => mul(l.d, -1);
	// Phase 2 is the major approach heading north or east; 6 opposes it. 4 and 8 are the side street.
	const first = ['northbound', 'eastbound'].includes(bound(heading(legs[i0]))) ? i0 : j0;
	const second = first === i0 ? j0 : i0;
	const rest = legs.map((_, i) => i).filter((i) => i !== first && i !== second);
	const thruOf = {};
	if (legs[first].in) thruOf[first] = 2;
	if (legs[second].in) thruOf[second] = 6;
	const minor = rest.filter((i) => legs[i].in).sort((a, b) => (['northbound', 'eastbound'].includes(bound(heading(legs[a]))) ? 0 : 1) - (['northbound', 'eastbound'].includes(bound(heading(legs[b]))) ? 0 : 1));
	// A side street with one approach runs on 4; opposing ones on 4 and 8.
	minor.forEach((i, k) => { thruOf[i] = k === 0 ? 4 : 8; });
	// Of three, only two can lie opposite each other, and they share 4. The third would drive across them or into the same
	// street, so it has a green of its own: 3, in the same ring, with nobody in the other.
	if (minor.length === 3) {
		const facing = minor.find((i) => minor.includes(legs[i].moves.T) && legs[legs[i].moves.T].moves.T === i);
		if (facing === undefined) throw new Error(`three side streets and no two that face each other at ${n.p}`);
		for (const i of minor) thruOf[i] = i === facing || i === legs[facing].moves.T ? 4 : 3;
	}
	const leftOf = { 2: 5, 6: 1, 4: 7, 8: 3 };
	const district = n.district;
	const era = R();
	const major = legs.some((l) => l.e.cls === 'major' || l.e.cls === 'ramp');
	let style;
	if (district === 'downtown' || district === 'mill') style = legs.some((l) => l.e.cls === 'main') ? 'ornamental' : era < 0.45 ? 'post' : era < 0.7 ? 'black' : 'ornamental';
	else if (major) style = era < 0.64 ? 'galvanized' : era < 0.92 ? 'black' : 'span';
	else style = era < 0.45 ? 'galvanized' : era < 0.74 ? 'black' : 'span';
	if (force) style = force;
	// Between corners there is nothing to stretch a wire from.
	if (n.crossing && ['span', 'post'].includes(style)) style = 'galvanized';
	const west = style === 'west';                      // the hardware of the Southwest: a map's `equipment` asks for it
	const old = style === 'span' || style === 'post' || (style === 'galvanized' && era < 0.25);

	const crossing = (p, d) => {
		// Distance across the intersection from a stop line to clear the far kerb line.
		let far = 0;
		for (const l of legs) for (const s of [-1, 1]) {
			const q = add(add(n.p, mul(l.d, l.cut)), mul(right(l.d), s * width(l.e, l.end === 0 ? l.cut : l.e.len - l.cut, l.end === 0 ? s : -s)));
			far = Math.max(far, dot(sub(q, p), d));
		}
		return far;
	};

	const approaches = [], phases = {};
	const P3 = (p, up = 0) => [round(p[0]), round(ground(p) + up), round(p[1])];
	for (const i of Object.keys(thruOf).map(Number)) {
		const l = legs[i], e = l.e, end = e.ends[l.end], h = heading(l), rgt = right(h);
		const ph = thruOf[i], ls = e.lanes[l.dirIn];
		const stop = add(n.p, mul(l.d, end.stop));
		const mph = e.sec.mph;
		const across = crossing(stop, h), v85 = mph + net.pack.over(mph);
		const [y, r] = clearance(v85, 0, across);
		const leftLane = ls.find((L) => L.mv === 'L');
		const hasT = l.moves.T !== undefined;
		const opposed = legs.some((o, k) => k !== i && thruOf[k] !== undefined && Math.abs(turn(angle(h), o.a)) < 0.62);
		// A left phase where the turn meets heavy or fast traffic; the rest turn through gaps.
		let left = 'none';
		if (leftLane && opposed && hasT) {
			const opp = legs[l.moves.T];
			const heavy = opp.e.sec.n > 1 && opp.in;
			const wide = ls.filter((L) => L.mv === 'L').length > 1 || (e.sec.median && (opp.e.sec.n > 2 || e.sec.n > 2));
			const phased = wide || heavy || (e.cls === 'minor' && RANK[e.cls] >= 5) || n.arrow?.includes(bound(h));
			// A map with a share of its own has settled it before: see lefts.mjs.
			// An old post at the corner has nowhere to hang three arrows over a lane, and keeps its five lights.
			if (n.lefts) left = !phased ? 'permissive' : wide || (n.lefts === 'protected' && style !== 'post') ? 'protected' : old ? 'doghouse' : 'fya';
			else left = wide ? 'protected' : heavy ? (mph >= 45 || era > 0.8 ? 'protected' : old ? 'doghouse' : 'fya') : e.cls === 'minor' && RANK[e.cls] >= 5 ? (old ? 'doghouse' : 'fya') : 'permissive';
		} else if (leftLane && !hasT) left = 'stem';
		const lp = ['protected', 'fya', 'doghouse'].includes(left) ? leftOf[ph] : 0;
		const lanes = ls.map((L) => {
			const q = L.pts[L.pts.length - 1];
			return { id: L.id, mv: L.mv, o: round(dot(sub([q[0], q[1]], stop), rgt)), phase: L.mv === 'L' && lp ? lp : ph };
		});
		const shared = phases[ph];
		phases[ph] = { kind: 'thru', leg: i, mph, v85, width: Math.round(across / FT), yellow: y, red: r, minGreen: e.sec.n > 1 ? 12 : e.cls === 'minor' ? 10 : 7, passage: 2.5, max1: e.sec.n > 1 ? 45 : e.cls === 'minor' ? 35 : 25, recall: ph === 2 || ph === 6 ? 'min' : 'none' };
		// Two approaches on one phase: it is long enough for either.
		if (shared) for (const k of ['v85', 'width', 'yellow', 'red', 'minGreen', 'max1']) phases[ph][k] = Math.max(phases[ph][k], shared[k]);
		// Those who turn left are timed at 25 mph; across a street with a median, red lasts until the last one is over.
		const v = net.pack.left ? 25 + net.pack.over(25) : 25, yellow = net.pack.left ? clearance(v, 0, 0)[0] : 3.0;
		const over = e.sec.median ? Math.max(...ls.flatMap((L) => L.next.filter((w) => w.mv === 'L').map((w) => w.pts.reduce((t, p, k) => t + (k ? dist(p, w.pts[k - 1]) : 0), 0)))) : 0;
		if (lp) phases[lp] = { kind: 'left', leg: i, mph: 25, v85: v, width: 0, yellow, red: over ? Math.max(1.5, clearance(25, 0, over)[1]) : 1.5, minGreen: 5, passage: 2.0, max1: 18, recall: 'none', mode: left };
		// With no gaps to go in, the plans have to give them a green for all who come: cars an hour at the peak, the busier way.
		// No fewer than 120: a green of five seconds a cycle leaves somebody behind whenever three come at once.
		if (lp && left === 'protected' && n.lefts) phases[lp].want = Math.max(120, Math.round(l.e.vol * 0.092 * 0.6 * 0.15));
		// Loops: long ones at the stop line for every lane, and advance ones on faster approaches.
		const detectors = [];
		for (const [k, L] of ls.entries()) {
			const LEN = 1.83 * (e.sec.n > 1 || lanes[k].phase !== ph ? 6 : 5);
			detectors.push({ lane: L.id, at: round(-LEN - 0.3), len: round(LEN), phase: lanes[k].phase, mode: 'presence', delay: L.mv === 'R' ? 8 : 0 });
			if (lanes[k].phase === ph && mph >= 35 && L.mv !== 'R') detectors.push({ lane: L.id, at: round(-({ 35: 56, 40: 70, 45: 86 }[mph] || 56)), len: 1.83, phase: ph, mode: 'pulse', delay: 0 });
		}
		approaches.push({ leg: i, phase: ph, leftPhase: lp, left, heading: h.map(round4), stop: P3(stop), mph, street: e.name, bound: bound(h), lanes, detectors, moves: Object.keys(l.moves).join(''), thru: hasT, stem: hasT ? '' : mph >= 35 && ls.every((L) => L.mv === 'L' || L.mv === 'R') ? 'arrows' : 'balls' });
	}

	// Round the end of a median people may turn back, but not into those who have a green arrow to the right (CA 4F.01).
	if (net.pack.rules['CA 4F.01']) for (const ap of approaches) if (ap.stem === 'arrows' && ap.moves.includes('R')) ap.rightArrow = true;
	for (const ap of approaches) if (legs[ap.leg].e.sec.median && ap.leftPhase && !approaches.some((o) => o.rightArrow && dot(ap.heading, right(o.heading)) < -0.7)) ap.uturn = true;

	// -------------------------------------------------------- crosswalks and pedestrian phases
	const crosswalks = [];
	legs.forEach((l, i) => {
		const end = l.e.ends[l.end];
		if (!end.xw) return;
		const way = crossingAt(n, i, P3);
		// People crossing this leg walk beside the street that crosses it: with the approach that has
		// this leg on its right, or failing that on its left. Only even phases have a walk.
		let ph = 0;
		for (const ap of approaches) {
			const m = legs[ap.leg].moves;
			if (m.R === i && ap.phase % 2 === 0) ph = ap.phase;
		}
		if (!ph) for (const ap of approaches) if (legs[ap.leg].moves.L === i && ap.phase % 2 === 0) ph = ap.phase;
		// With three side streets one of them is nobody's first turn. People cross it with the main street beside them.
		if (!ph && minor.length === 3) ph = (approaches.find((ap) => ap.phase % 4 === 2 && dot(l.d, right(ap.heading)) > 0) || {}).phase || 0;
		// In the middle of a block people have a phase to themselves, which nothing but the button calls.
		if (n.crossing) { ph = 4; phases[4] = { kind: 'ped', leg: i, mph: 25, v85: 25, width: 0, yellow: 3, red: 1, minGreen: 7, passage: 0, max1: 10, recall: 'none' }; }
		if (!ph) return;
		crosswalks.push({ on: way.on, wide: way.wide, leg: i, phase: ph, a: way.a, b: way.b, w: way.w, len: way.len, walk: 7, fdw: Math.ceil(way.long / FT / (n.slow ? net.pack.slowWalk : 3.5)) });
	});
	for (const c of crosswalks) {
		const p = phases[c.phase];
		p.walk = Math.max(p.walk || 0, c.walk);
		p.fdw = Math.max(p.fdw || 0, c.fdw);
	}

	// -------------------------------------------------------- poles, arms and heads
	const poles = [], heads = [], spans = [];
	let pairs = 0;
	const cornerPoint = (ci, back) => {
		// The middle of a corner's kerb, set back onto the sidewalk.
		const c = n.corners[ci];
		if (!c || !c.centre) return null;
		const inward = norm(sub(c.centre, c.apex));
		return add(c.centre, mul(inward, -(c.r - back)));
	};
	
	// A post keeps out of the way of people going to and from a crosswalk (4A.07): the nearest free place to
	// `p` that is off the pavement, and `least` metres beyond the stop line `s2` when it carries an arm.
	const inPath = (p) => crosswalks.some((c) => [[c.a, c.b], [c.b, c.a]].some(([e, o]) => {
		const f = norm([e[0] - o[0], e[2] - o[2]]), q = [p[0] - e[0], p[1] - e[2]];
		return Math.abs(dot(q, f)) < 3.05 && Math.abs(q[0] * f[1] - q[1] * f[0]) < c.w / 2 + 0.2;
	}));
	const offRoad = (p, by) => legs.every((l) => {
		const q = sub(p, n.p), a = dot(q, l.d), o = dot(q, right(l.d)), s = l.end === 0 ? a : l.e.len - a;
		return a < 0 || Math.abs(o) > width(l.e, clamp(s, 0, l.e.len), (o > 0) === (l.end === 0) ? 1 : -1) + by;
	}) && besideCorners(p, by);
	const besideCorners = (p, by) => n.corners.every((c) => {
		if (!c || !c.centre) return true;
		const q = sub(p, c.centre), out = norm(sub(c.apex, c.centre));
		return dot(q, out) < c.r * 0.7 || len(q) < c.r - by || len(sub(p, c.apex)) > len(sub(c.centre, c.apex));
	});
	/** Beside the pavement where a street that bends has come under it: moved off if it is nearer to the curb than `by`. */
	const aside = (p, by = 0.1) => {
		for (const l of legs) {
			let s = 0, bd = 1e9;
			for (let d = 0; d < Math.min(40, l.e.len); d += 0.25) { const at = l.end === 0 ? d : l.e.len - d, D = dist(l.e.path.at(at), p); if (D < bd) { bd = D; s = at; } }
			const r = right(l.e.path.dir(s)), o = dot(sub(p, l.e.path.at(s)), r), w = width(l.e, s, o > 0 ? 1 : -1);
			if (Math.abs(dot(sub(p, l.e.path.at(s)), l.e.path.dir(s))) < 0.3 && Math.abs(o) < w + by) p = add(l.e.path.at(s), mul(r, Math.sign(o) * (w + by + 0.25)));
		}
		return p;
	};
	/** Whether a pedestrian head on a pole here is 2 ft clear of the curb, as 4D.10 asks of others this low: no mirror of a truck reaches it. */
	const headClear = (p, thick = false) => { const by = 0.61 + (thick ? 0.57 : 0.48); return besideCorners(p, by) && aside(p, by) === p; };
	const settle = (p, s2 = null, h = null, least = 0) => {
		if (!inPath(p)) return p;
		for (let r = 0.3; r < 4.6; r += 0.3) for (let k = 0; k < 16; k++) {
			const q = add(p, [Math.cos(k * Math.PI / 8) * r, Math.sin(k * Math.PI / 8) * r]);
			if (!inPath(q) && offRoad(q, 0.9) && (!s2 || dot(sub(q, s2), h) >= least)) return q;
		}
		return p;
	};
	const armH = net.pack.armH;                         // clear under a four-section face with its plate
	const faces = (ap) => {
		// MUTCD 11th Ed. 4D.05 to 4D.08 and 4F: two faces for the through movement at least 8 ft apart,
		// one over each through lane; a turn lane's own face over that lane; a doghouse on the lane
		// line in place of the leftmost through face; no circular green over a turn lane.
		const out = [], EIGHT = 2.46, TWIN = 2.66;
		const lefts = ap.lanes.filter((L) => L.mv === 'L');
		if (!ap.thru) {
			// The stem of a T: every lane turns. Posted 35 or more it may not show circular green, so
			// flashing arrows, on the overlap of the unused left phase.
			const arrows = ap.stem === 'arrows';
			for (const L of ap.lanes) out.push({ o: L.o, type: arrows ? (L.mv === 'L' ? 'fyaL' : 'fyaR') : 'ball3', phase: arrows ? 3 : ap.phase });
			const last = out[out.length - 1];
			if (out.length === 1) { last.o -= EIGHT / 2; out.push({ ...last, o: last.o + EIGHT }); }
			else if (arrows && ap.lanes.length === 2) out.push({ ...last, o: last.o + EIGHT });
			return out;
		}
		const thru = ap.lanes.filter((L) => L.mv.includes('T'));
		for (const L of lefts) {
			if (ap.left === 'protected') out.push({ o: L.o, type: 'arrow3', phase: ap.leftPhase });
			else if (ap.left === 'fya') out.push({ o: L.o, type: 'fya4', phase: ap.leftPhase });
		}
		let through = thru.map((L) => ({ o: L.o, type: 'ball3', phase: ap.phase }));
		if (ap.left === 'doghouse') {
			const lane = lefts[lefts.length - 1];
			through[0] = { o: (lane.o + thru[0].o) / 2, type: 'doghouse', phase: ap.leftPhase };
		}
		if (through.length < 2) {
			const twin = ap.left === 'doghouse' ? TWIN : EIGHT;
			if (ap.left !== 'doghouse') through[0].o -= EIGHT / 2;
			through.push({ o: through[0].o + twin, type: 'ball3', phase: ap.phase });
		}
		// Clear of the turn lane beside it, then clear of each other.
		const turn = out.length ? Math.max(...out.map((f) => f.o)) + EIGHT : lefts.length ? Math.max(...lefts.map((L) => L.o)) + 1.7 : -1e9;
		for (const f of through) {
			const prev = through[through.indexOf(f) - 1];
			if (f.type !== 'doghouse') f.o = Math.max(f.o, turn);
			if (prev) f.o = Math.max(f.o, prev.o + (prev.type === 'doghouse' ? TWIN : EIGHT));
		}
		return [...out, ...through];
	};
	const used = new Map();
	const sidePole = (ci) => {
		if (used.has(ci)) return used.get(ci);
		const c0 = cornerPoint(ci, 1.5);
		if (!c0) return null;
		const p = settle(c0), pole = { p: P3(p, 0.15), kind: 'pedestal', corner: ci, arms: [], extras: [] };
		poles.push(pole);
		used.set(ci, pole);
		return pole;
	};
	const farCorner = (ap) => {
		// The corner on the right beyond the intersection, or past the top of a T.
		const h = ap.heading, rgt = right(h);
		let best = null, bd = -1e9;
		n.corners.forEach((c, ci) => {
			const p = cornerPoint(ci, 1.5);
			if (!p) return;
			const q = sub(p, [ap.stop[0], ap.stop[2]]);
			const along = dot(q, h), across = dot(q, rgt);
			if (along < 12 || across < 1) return;
			const v = along - Math.max(0, across - 14) * 1.5;
			if (v > bd) { bd = v; best = ci; }
		});
		return best;
	};
	if (style === 'span') {
		// Strain poles on the corners and a box of wire between them; a T gets two poles past its top.
		const pts = [];
		n.corners.forEach((c, ci) => {
			const p = cornerPoint(ci, 2.4);
			if (p) pts.push({ ci, p: settle(p) });
			else {
				// Straight kerb across the top of a T: a pole facing each side of the stem.
				const l = legs[c.i], m = legs[c.j];
				const w1 = width(l.e, l.end === 0 ? l.cut : l.e.len - l.cut, l.end === 0 ? 1 : -1) + 2.4;
				pts.push({ ci, p: settle(add(add(n.p, mul(l.d, l.cut + 2)), mul(right(l.d), w1))) });
				pts.push({ ci, p: settle(add(add(n.p, mul(m.d, m.cut + 2)), mul(right(m.d), -w1))) });
			}
		});
		// Or one wire from corner to corner, and the poles that carry it.
		if (wire) pts.splice(0, pts.length, ...wire.map((k) => pts[k]).filter(Boolean));
		const start = poles.length;
		for (const q of pts) { const pole = { p: P3(q.p, 0.15), kind: 'strain', corner: q.ci, arms: [], extras: [], h: 9.1 }; poles.push(pole); if (!used.has(q.ci)) used.set(q.ci, pole); }
		if (wire) spans.push({ a: start, b: start + 1, y: 7.6 });
		else for (let k = 0; k < pts.length; k++) spans.push({ a: start + k, b: start + (k + 1) % pts.length, y: 7.6 });
		for (const ap of approaches) {
			const h = ap.heading, s2 = [ap.stop[0], ap.stop[2]];
			// Hang from the wire that crosses in front, the far one of the two.
			let best = null;
			spans.forEach((w, wi) => {
				const a = [poles[w.a].p[0], poles[w.a].p[2]], b = [poles[w.b].p[0], poles[w.b].p[2]];
				const d = norm(sub(b, a));
				if (Math.abs(dot(d, h)) > (wire ? 0.9 : 0.6)) return;
				const t = meet(s2, h, a, d);
				if (t !== null && t > 12 && (!best || t > best.t)) best = { t, wi, a, d, len: dist(a, b) };
			});
			if (!best) continue;
			for (const f of faces(ap)) {
				const from = add(s2, mul(right(h), f.o));
				let u = meet(best.a, best.d, from, h);
				if (u === null) continue;
				u = Math.max(1, Math.min(best.len - 1, u));
				heads.push({ ...f, thru: ap.phase, leg: ap.leg, h, mount: 'span', span: best.wi, u: round(u) });
			}
		}
		if (wire) pairs = gather(heads, norm(sub([poles[start + 1].p[0], poles[start + 1].p[2]], [poles[start].p[0], poles[start].p[2]])));
	} else {
		for (const ap of approaches) {
			const h = ap.heading, rgt = right(h), s2 = [ap.stop[0], ap.stop[2]];
			let ci = farCorner(ap), pole = null;
			let at = ci !== null ? cornerPoint(ci, 1.6) : null;
			if (at === null) {
				// Top of a T: straight across from the stem.
				const far = crossing(s2, h) + 1.8;
				at = add(add(s2, mul(h, far)), mul(rgt, Math.max(...ap.lanes.map((L) => L.o)) + 4.5));
			}
			// No nearer than 44 ft from the stop line, where a head this high can still be seen.
			const short = 13.5 - dot(sub(at, s2), h);
			if (short > 0) at = add(at, mul(h, short));
			at = settle(at, s2, h, 13.5);
			const q = sub(at, s2);
			let f = faces(ap), beside = null;
			// Where the arm would have to be longer than they are made, 65 ft, the faces of the left-turn lanes hang from
			// a short one in the nose of the median beyond.
			const beyond = ap.thru ? legs[legs[ap.leg].moves.T] : null, lefts = f.filter((x) => x.type === 'arrow3');
			if (lefts.length && beyond.e.sec.median && dot(q, rgt) - Math.min(...f.map((x) => x.o)) + 0.6 > 19.8) {
				const E = beyond.e.ends[beyond.end], a = E.stop + 1.4, s = beyond.end === 0 ? a : beyond.e.len - a;
				beside = { at: add(add(n.p, mul(beyond.d, a)), mul(right(beyond.d), pocket(beyond.e, s, beyond.dirIn) / 2)), faces: lefts, on: { e: beyond.e, s } };
				f = f.filter((x) => x.type !== 'arrow3');
			}
			const reach = dot(q, rgt) - Math.min(...f.map((x) => x.o)) + 0.6;
			const post = style === 'post';
			pole = { p: P3(at, 0.15), kind: post ? 'post' : 'mast', corner: ci, arms: [], extras: [], h: 7.4 };
			let shared = ci !== null && used.has(ci) ? used.get(ci) : null;
			// A pole that is there already will do, if it is not too near for faces as high as these.
			if (shared && !post && dot(sub([shared.p[0], shared.p[2]], s2), h) < 13.4) shared = null;
			if (shared && !post && shared.kind === 'mast' && shared.arms.length < 2) pole = shared;
			else if (shared && post) pole = shared;
			else { poles.push(pole); if (ci !== null) used.set(ci, pole); }
			const pi = poles.indexOf(pole);
			const real = [pole.p[0], pole.p[2]];
			const lat = dot(sub(real, s2), rgt);
			if (post) {
				// Old downtown signals: a head on a post at the far right, and one at the far left.
				heads.push({ type: 'ball3', phase: ap.phase, thru: ap.phase, leg: ap.leg, h, mount: 'post', pole: pi, y: 3.6 });
				let lb = null, ld = 1e9;
				n.corners.forEach((c, k) => {
					const p = cornerPoint(k, 1.5);
					if (!p) return;
					const w = sub(p, s2), al = dot(w, h), ac = dot(w, rgt);
					if (al > 12 && ac < 0 && -ac < ld) { ld = -ac; lb = k; }
				});
				let other = lb !== null ? sidePole(lb) : null;
				if (!other) {
					// No corner on the left: a post of its own across from the approach.
					const far = crossing(s2, h) + 1.8, over = (o) => add(add(s2, mul(h, far)), mul(rgt, o));
					let o = Math.min(...ap.lanes.map((L) => L.o)) - 3.4;
					// Where the street goes on over there, it stands across the lanes that come the other way.
					for (let k = 0; k < 60 && !offRoad(over(o), 0.9); k++) o -= 0.3;
					other = { p: P3(settle(over(o)), 0.15), kind: 'pedestal', corner: null, arms: [], extras: [] };
					poles.push(other);
				}
				if (other) heads.push({ type: ap.leftPhase ? 'doghouse' : 'ball3', phase: ap.leftPhase || ap.phase, thru: ap.phase, leg: ap.leg, h, mount: 'post', pole: poles.indexOf(other), y: 3.6 });
				continue;
			}
			const arm = { dir: mul(rgt, -1).map(round4), len: round(Math.max(4.5, dot(q, rgt) === lat ? reach : lat - Math.min(...f.map((x) => x.o)) + 0.6)), y: armH, phase: ap.phase, street: '' };
			// The street name on the arm is the street being crossed.
			const crossLeg = legs.find((l, k) => k !== ap.leg && Math.abs(dot(l.d, h)) < 0.7);
			arm.street = crossLeg ? crossLeg.e.name : ap.street;
			pole.arms.push(arm);
			const ai = pole.arms.length - 1;
			for (const x of f) heads.push({ ...x, thru: ap.phase, leg: ap.leg, h, mount: 'arm', pole: pi, arm: ai, u: round(lat - x.o) });
			if (beside) {
				const mast = { p: P3(beside.at, 0.15), median: beside.on, kind: 'mast', corner: null, arms: [], extras: [], h: 7.4 }, o = dot(sub([mast.p[0], mast.p[2]], s2), rgt);
				mast.arms.push({ dir: arm.dir, len: round(Math.max(3, o - Math.min(...beside.faces.map((x) => x.o)) + 0.6)), y: armH, phase: ap.phase, street: '' });
				poles.push(mast);
				for (const x of beside.faces) heads.push({ ...x, thru: ap.phase, leg: ap.leg, h, mount: 'arm', pole: poles.length - 1, arm: 0, u: round(o - x.o) });
			}
			// A supplemental head low on the pole for wide or fast approaches.
			if (ap.thru && (west || ap.mph >= 40 || ap.lanes.length > 3)) heads.push({ type: 'ball3', phase: ap.phase, thru: ap.phase, leg: ap.leg, h, mount: 'post', pole: pi, y: 3.7, extra: true });
			// Farther than 180 ft, on the arm or in the median beyond: another face on the near side, by the stop line.
			if (Math.max(dot(q, h), beside ? dot(sub(beside.at, s2), h) : 0) > 54) {
				const near = { p: P3(settle(add(add(s2, mul(h, 1.5)), mul(rgt, Math.max(...ap.lanes.map((L) => L.o)) + 4))), 0.15), kind: 'post', corner: null, arms: [], extras: [], h: 4.4 };
				poles.push(near);
				heads.push({ type: 'ball3', phase: ap.phase, thru: ap.phase, leg: ap.leg, h, mount: 'post', pole: poles.length - 1, y: 3.6, extra: true });
			}
			if (!old) pole.extras.push('evp');
		}
		// Luminaires on the taller poles outside the core.
		if (style === 'galvanized' || west) for (const p of poles) if (p.kind === 'mast' && p.corner !== null) p.lum = true;
		// Where left turns have a green of their own, one more arrow low on the far left, for whoever waits behind a truck.
		if (west) for (const ap of approaches) if (ap.left === 'protected') {
			const h = ap.heading, s2 = [ap.stop[0], ap.stop[2]];
			let lb = null, ld = 1e9;
			n.corners.forEach((c, k) => {
				const p = cornerPoint(k, 1.5);
				if (!p) return;
				const w = sub(p, s2), al = dot(w, h), ac = dot(w, right(h));
				if (al > 12 && ac < 0 && -ac < ld) { ld = -ac; lb = k; }
			});
			const other = lb !== null ? sidePole(lb) : null;
			if (other) heads.push({ type: 'arrow3', phase: ap.leftPhase, thru: ap.phase, leg: ap.leg, h, mount: 'post', pole: poles.indexOf(other), y: 3.7, extra: true });
		}
	}

	// Pedestrian heads and buttons at both ends of each crosswalk.
	const peds = [], button = !(district === 'downtown' && legs.every((l) => l.e.cls !== 'major'));
	for (const c of crosswalks) {
		const a = [c.a[0], c.a[2]], b = [c.b[0], c.b[2]], d = norm(sub(b, a));
		for (const [p, face] of [[a, d], [b, mul(d, -1)]]) {
			// The nearest pole to this end where the button is in reach and beside the crosswalk, not in line with it (4I.05), or a pedestal of its own.
			let pole = null, bd = 6.5;
			for (const q of poles) { const D = dist([q.p[0], q.p[2]], p), [s, o] = buttonAt(q.p, c, { face }); if (D < bd && headClear([q.p[0], q.p[2]], !['pedestal', 'post'].includes(q.kind)) && (!button || (o >= 0.25 && buttonOk(s, o, c)))) { bd = D; pole = q; } }
			if (!pole) {
				// Beside the ramp, on the side away from the junction, so that nobody has to walk round it.
				let at = aside(settle(add(add(p, mul(face, -1.3)), mul(legs[c.leg].d, c.w / 2 + 0.25))));
				const good = (q) => { const [s, o] = buttonAt([q[0], 0, q[1]], c, { face }); return headClear(q) && !inPath(q) && o >= 0.25 && buttonOk(s, o, c); };
				for (let r = 0.1, from = at; r < 3 && !headClear(at); r += 0.1) for (let k = 0; k < 24; k++) { const q = add(from, [Math.cos(k * Math.PI / 12) * r, Math.sin(k * Math.PI / 12) * r]); if (good(q)) { at = q; break; } }
				pole = { p: P3(at, 0.15), kind: 'pedestal', corner: null, arms: [], extras: [] };
				poles.push(pole);
			}
			// It faces across the street, to someone on the other side.
			peds.push({ phase: c.phase, pole: poles.indexOf(pole), face: face.map(round4), leg: c.leg, button });
		}
	}
	const ride = bikes.signal(n, { legs, approaches, crosswalks, phases, poles, P3, crossing, width });
	for (const p of poles) if (p.kind === 'pedestal' && heads.some((h) => h.pole === poles.indexOf(p) && h.mount === 'post')) p.kind = 'post';

	// -------------------------------------------------------- the cabinet
	let cab = null, room = -1;
	n.corners.forEach((c, ci) => {
		if (!c.centre) return;
		const l = legs[c.i], m = legs[c.j];
		const walk = Math.max(l.e.sec.verge + l.e.sec.walk, m.e.sec.verge + m.e.sec.walk, 1.5);
		// Behind the sidewalk, a few metres round from the corner, on the side street's side.
		const minorSide = n.majorLegs.includes(c.i) ? m : l;
		const s = minorSide === l ? 1 : -1;
		const at = minorSide.cut + 6.5;
		const st = minorSide.end === 0 ? at : minorSide.e.len - at;
		const w = width(minorSide.e, st, minorSide.end === 0 ? s : -s);
		const p = aside(add(add(n.p, mul(minorSide.d, at)), mul(right(minorSide.d), s * (w + walk + 0.75))));
		// The door opens away from the traffic: the technician sees the intersection over the cabinet.
		const face = mul(right(minorSide.d), s);
		const score = R() + (['downtown'].includes(district) ? 0 : 0.2);
		if (score > room) { room = score; cab = { p: P3(p, 0.1), face: face.map(round4), corner: ci }; }
	});
	if (!cab) cab = { p: P3(add(n.p, mul(right(legs[0].d), width(legs[0].e, 0, 1) + 4)), 0.1), face: right(legs[0].d).map(round4), corner: 0 };
	cab.kind = old ? (style === 'post' ? 'nema_m' : R() < 0.5 ? 'nema_m' : 'nema_p') : major ? (R() < 0.8 ? 'nema_p' : 'rack_332') : 'nema_p';
	if (west || desert) {
		// Every cabinet is the tall one with a rack. The meter stands in a pedestal of its own a few steps along the walk,
		// and two in three have batteries in a cabinet at the side.
		const away = right(cab.face), out = dot(away, sub([cab.p[0], cab.p[2]], n.p)) > 0 ? 1 : -1;
		cab.kind = 'rack_west';
		cab.service = P3(aside(add([cab.p[0], cab.p[2]], mul(away, out * 2.6))), 0.1);
		cab.bbs = hash2(n.id, 23, 41) < 0.67;
	}
	const names = [legs[first].e.name, n.crossing || (legs[rest[0]] || legs[second]).e.name];
	const whole = { ...ride, legs, name: `${names[0]} at ${names[1]}`, style, approaches, heads, poles, spans, crosswalks, peds, phases, slow: n.slow };
	clearSights(whole, () => check(whole, net.pack));
	// Where an arm would run bare over a wide space at its right, another pole on the left may hold its heads, or one more: at a far
	// left corner, or in the nose of the median beyond.
	const spots = (ap) => {
		const h = ap.heading, s2 = [ap.stop[0], ap.stop[2]], lum = style === 'galvanized' || west, out = [], on = legs[ap.leg].moves.T;
		n.corners.forEach((c, corner) => {
			let at = cornerPoint(corner, 1.6);
			if (at && dot(sub(at, s2), h) < 13.5) at = add(at, mul(h, 13.5 - dot(sub(at, s2), h)));
			if (at) at = settle(at, s2, h, 13.5);
			if (at && offRoad(at, 0.5) && !inPath(at)) out.push({ p: P3(at, 0.15), corner, lum });
		});
		if (on !== undefined && legs[on].e.sec.median) {
			const b = legs[on], a = b.e.ends[b.end].stop + 1.4, s = b.end === 0 ? a : b.e.len - a;
			out.push({ p: P3(add(add(n.p, mul(b.d, a)), mul(right(b.d), pocket(b.e, s, b.dirIn) / 2)), 0.15), median: { e: b.e, s }, bare: reach.NOSE });
		}
		return out;
	};
	const arms = { pack: net.pack, spots };
	whole.cabinet = cab;
	reach.shorten(whole, arms);
	const bad = [...check(whole, net.pack), ...reach.long(whole, arms)];
	// Where posts at the corners or a box of wire cannot hold the heads properly, arms can.
	if (style === 'post' && bad.some((b) => b.rule === '4D.07')) return designSignal(n, net, ground, () => 0.5, 'ornamental');
	// So can they the three arrows of a wide street, each over its own lane.
	if (style === 'post' && n.lefts && approaches.some((ap) => ap.left === 'protected')) return designSignal(n, net, ground, () => 0.5, 'ornamental');
	if (style === 'span' && bad.some((b) => b.level === 'must')) return designSignal(n, net, ground, () => 0.5, 'galvanized');
	const made = { id: n.sig, node: n.id, mutcd: bad, ...ride, p: P3(n.p), name: `${names[0]} at ${names[1]}`, district, style, ...(desert && { west: true }), era: round(era), phases, approaches, crosswalks, poles, heads, spans, peds, cabinet: cab, detection: detection(n, style, era, Math.max(...approaches.map((a) => a.mph)), district), coordinated: major && district !== 'rural', ...(whole.was && { was: whole.was }) };
	if (wire) return { ...made, pairs };
	const one = style === 'span' && !force ? across(made, bad, (w) => { let i = 0; return designSignal(n, net, ground, () => drawn[i++], 'span', w); }) : null;
	if (one) delete one.pairs;
	return one || made;
}

const round = (v) => Math.round(v * 100) / 100;
const round4 = (v) => Math.round(v * 10000) / 10000;
