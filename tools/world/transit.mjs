// The bus network: which streets each route follows, where its stops are, and what is painted and built for
// them. The map names the agency and gives each route a few places to pass; this finds the streets between,
// the way a bus can really drive them, and picks stops on the far side of junctions. Writes transit.json
// beside world.json. Nothing here is only about buses but the kerb: a tram could use the same file.
import fs from 'node:fs';
import path from 'node:path';
import { add, mul, dist, right, lerp } from './util.mjs';
import { LINE, SIGNS } from './signs.mjs';
import { faceNormal } from './mesh.mjs';

/** Metres: the kerb kept free for a 40 ft bus on the far side of a junction, and where the parts of it go. */
export const ZONE = 27, FRONT = 2.5;
export const OUT = 6;                                    // and nobody is parked this far ahead of it, so that a bus can swing out
const SWING = 16;                                  // more of it after a left turn, which comes out in the inner lane
const padOf = (q) => { const g = q.dir === 0 ? 1 : -1; return [q.s - g * 10.5, q.s + g * 2.2].sort((a, b) => a - b); };
const APART = 290, FAR = 640, KEEP = 12;          // from stop to stop, the most there should be, and from a stop line
const COST = { main: 1, major: 1, minor: 1.05, collector: 1.15, core: 1.9, side: 2.6, industrial: 2.4, local: 9 };
const SHORT = { Street: 'St', Avenue: 'Ave', Road: 'Rd', Drive: 'Dr', Lane: 'Ln', Court: 'Ct', Place: 'Pl', Boulevard: 'Blvd' };
const short = (n) => n.replace(/ (Street|Avenue|Road|Drive|Lane|Court|Place|Boulevard)$/, (_, w) => ' ' + SHORT[w]);
const RANK = ['main', 'major', 'minor', 'collector', 'core', 'side', 'industrial', 'local', 'ramp'];
const r2 = (v) => Math.round(v * 100) / 100, r4 = (v) => Math.round(v * 1e4) / 1e4;

export function plan(ctx) {
	const { net, cfg, width, strip, isBridge } = ctx;
	const stops = [], routes = [], at = new Map();        // stops by edge and direction
	const key = (e, dir) => e.id * 2 + dir;
	const nodeTo = (k) => { const e = net.edges[k >> 1]; return k & 1 ? e.a : e.b; };
	const nodeFrom = (k) => { const e = net.edges[k >> 1]; return k & 1 ? e.b : e.a; };

	// ---------------------------------------------------------------- the way from place to place
	const after = new Map();
	for (const L of net.lanes) for (const x of L.next) for (const id of x.to) {
		const k = L.edge * 2 + L.dir, q = net.lanes[id].edge * 2 + net.lanes[id].dir;
		if ((k ^ q) === 1) continue;                      // a bus does not turn round in the street
		if (!after.has(k)) after.set(k, new Map());
		after.get(k).set(q, x.mv);
	}
	const TIGHT = 500;                                // metres a bus goes round to be spared a corner it cannot make in its own lane
	const cost = (k) => { const e = net.edges[k >> 1]; return e.cls === 'ramp' ? Infinity : e.len * (COST[e.cls] || 6); };
	const near = (p) => {
		let best = null, b = 1e9;
		for (const n of net.nodes) {
			if (n.legs.length < 3 || n.legs.filter((l) => RANK.indexOf(l.e.cls) < 4).length < 2) continue;
			const d = dist(n.p, p);
			if (d < b) { b = d; best = n.id; }
		}
		return best;
	};
	/** The cheapest way from any of `from` (edge*2 + direction) to a node, or to the edge `last`. */
	const way = (from, node, last = -1) => {
		const D = new Map(), P = new Map(), open = [];
		const push = (k, c, p) => { if (c < (D.get(k) ?? Infinity)) { D.set(k, c); P.set(k, p); open.push([c, k]); } };
		for (const k of from) push(k, cost(k), -1);
		while (open.length) {
			let m = 0;
			for (let i = 1; i < open.length; i++) if (open[i][0] < open[m][0]) m = i;
			const [c, k] = open.splice(m, 1)[0];
			if (c > D.get(k)) continue;
			if (last >= 0 ? k === last : nodeTo(k) === node) { const out = []; for (let q = k; q >= 0; q = P.get(q)) out.unshift(q); return out; }
			for (const [q, mv] of after.get(k) || []) push(q, c + cost(q) + (mv === 'L' ? 90 : mv === 'R' ? 60 : 0) + (net.swept.tight.has(`${k}>${q}`) ? TIGHT : 0), k);
		}
		throw new Error(`no way for a bus to node ${node}`);
	};

	// ---------------------------------------------------------------- where a bus can stop
	/** The free kerb on the far side of the junction a bus has just crossed: [from, to] along the edge, or null. */
	const kerb = (e, dir, middle, more) => {
		if (e.rural || e.cls === 'ramp' || !(e.sec.walk > 0) || e.oneway || (e.oneWalk && dir === 1)) return null;
		if (e.bike && (e.bike.kind === 'protected' || (e.bike.kind === 'path' && e.bike.side === (dir === 0 ? 1 : -1)))) return null;
		const side = dir === 0 ? 1 : -1, F = e.ends[dir === 0 ? 0 : 1], Z = e.ends[dir === 0 ? 1 : 0], S = (d) => (dir === 0 ? d : e.len - d);
		const first = (F.xw ? F.xw[1] : F.cut || 0) + 5 + more, last = e.len - Math.max(Z.stop || 0, Z.xw ? Z.xw[1] : 0, Z.cut || 0) - KEEP;
		const full = (d) => e.sec.strip !== 'park' || strip(e, S(d)) > e.sec.os - 0.15;
		for (let d = first; d + ZONE <= last && (middle || d < first + 40); d += 1) {
			if (!full(d) || !full(d + ZONE)) continue;
			const a = Math.min(S(d), S(d + ZONE)), b = a + ZONE;
			if ((e.drives || []).some((q) => q.side === side && q.s + q.hw + 1.2 > a && q.s - q.hw - 1.2 < b)) continue;
			if (e.rail && e.rail.s > a - 25 && e.rail.s < b + 25) continue;
			if ([a, (a + b) / 2, b].some((s) => isBridge(e.path.at(s)))) continue;
			return [a, b];
		}
		return null;
	};
	/** What a stop is called after: the biggest street it is just past, or the one it comes to. */
	const cross = (k) => {
		const e = net.edges[k >> 1];
		for (const n of [nodeFrom(k), nodeTo(k)]) {
			const l = net.nodes[n].legs.filter((q) => q.e.name && q.e.name !== e.name && q.e.cls !== 'ramp').sort((p, q) => RANK.indexOf(p.e.cls) - RANK.indexOf(q.e.cls))[0];
			if (l) return short(l.e.name);
		}
		return 'the Turnpike';
	};
	const stop = (k, middle = false, left = false) => {
		if (at.has(k)) return at.get(k);
		const e = net.edges[k >> 1], dir = k & 1, z = kerb(e, dir, middle, left && e.sec.n > 1 ? SWING : 0);
		if (!z) return null;
		const side = dir === 0 ? 1 : -1, g = side, s = g > 0 ? z[1] - FRONT : z[0] + FRONT;
		const p = add(e.path.at(s), mul(right(e.path.dir(s)), side * width(e, s, side)));
		const q = { id: stops.length, e: e.id, dir, s, zone: z, p, h: mul(e.path.dir(s), g), kerb: width(e, s, side), name: `${short(e.name)} at ${cross(k)}`, routes: [], timepoint: false, shelter: false, bench: false, district: e.district };
		stops.push(q);
		at.set(k, q);
		return q;
	};

	// ---------------------------------------------------------------- the routes
	for (const r of cfg.routes) {
		const pts = r.via.map(near), there = pts.slice(1), back = pts.slice(0, -1).reverse();
		const leave = [...after.keys()].filter((k) => nodeFrom(k) === pts[0] && RANK.indexOf(net.edges[k >> 1].cls) < 5);
		const seq = way(leave, there[0]);
		for (const n of there.slice(1)) seq.push(...way([...after.get(seq[seq.length - 1]).keys()], n));
		const split = seq.length;
		for (const n of back) seq.push(...way([...after.get(seq[seq.length - 1]).keys()], n));
		const home = way([...after.get(seq[seq.length - 1]).keys()], 0, seq[0]);
		// Out, back, and round the block at each end: one loop. Stops are chosen along each way.
		const halves = [seq.slice(0, split), seq.slice(split)], dirs = [];
		for (const [i, half] of halves.entries()) {
			const list = [];
			let run = APART, total = 0;
			for (const [j, k] of half.entries()) {
				const e = net.edges[k >> 1], have = at.get(k), lastBit = j === half.length - 1;
				const was = j ? half[j - 1] : i ? halves[0][split - 1] : -1, left = was >= 0 && after.get(was).get(k) === 'L';
				let q = null;
				if (run + 15 >= APART || (have && run > 180) || (lastBit && run > 200)) q = stop(k, run > FAR - 200 || j === 0 || lastBit, left);
				if (q) {
					const d = q.dir === 0 ? q.s : e.len - q.s;
					if (list.length && total + d - list[list.length - 1].d < 180) q = null;
					else { list.push({ stop: q.id, d: total + d, leg: j }); run = -d; }
				}
				total += e.len; run += e.len;
			}
			dirs.push({ half, list, to: r.ends[1 - i] || '' });
		}
		// Each way runs from its first stop to its last; what is left leads round to the other kerb.
		const out = dirs.map((q, i) => {
			const a = q.list[0], b = q.list[q.list.length - 1], other = dirs[1 - i], next = other.list[0].leg;
			const turn = [...q.half.slice(b.leg + 1), ...(i === 1 ? home.slice(0, -1) : []), ...other.half.slice(0, next)];
			const pre = q.half.slice(0, a.leg).reduce((t, k) => t + net.edges[k >> 1].len, 0);
			const legs = q.half.slice(a.leg, b.leg + 1), ss = q.list.map((x) => ({ stop: x.stop, d: r2(x.d - pre) }));
			// Running time: what the limit allows with some give, a wait at signals and signs, and the doors.
			let t = 0, done = ss[0].d;
			const T = [0];
			for (const x of ss.slice(1)) {
				let pos = 0;
				for (const k of legs) {
					const e = net.edges[k >> 1], lo = Math.max(done, pos), hi = Math.min(x.d, pos + e.len);
					if (hi > lo) t += (hi - lo) / (e.sec.mph * 0.44704 * 0.66);
					pos += e.len;
					if (pos > done && pos <= x.d) { const c = net.nodes[nodeTo(k)].ctl; t += c === 'signal' ? 11 : c === 'stop' ? 5 : 0; }
				}
				t += 20; done = x.d;
				T.push(Math.round(t));
			}
			ss.forEach((x, j) => {
				const st = stops[x.stop];
				x.t = T[j];
				if (!st.routes.includes(r.number)) st.routes.push(r.number);
				x.timepoint = j === 0 || j === ss.length - 1 || (j % 4 === 0 && j < ss.length - 2);
				if (x.timepoint) st.timepoint = true;
			});
			return { to: q.to, legs, stops: ss, turn, length: r2(ss[ss.length - 1].d - ss[0].d) };
		});
		routes.push({ number: r.number, name: r.name, color: r.color, bus: r.bus || 'forty', dirs: out });
	}
	for (const s of stops) {
		s.used = s.routes.length > 0;
		s.shelter = s.timepoint || s.routes.length > 1;
		s.bench = !s.shelter && s.id % 2 === 0;
	}
	// ---------------------------------------------------------------- the bus lane
	const lanes = new Set();
	if (cfg.lane) for (const e of net.edges) if (e.name === cfg.lane.street && e.sec.n >= 2 && !e.oneway && dist(e.path.at(e.len / 2), cfg.lane.near) < cfg.lane.reach) lanes.add(e.id);
	return {
		stops: stops.filter((s) => s.used), routes, lanes, words: [], laneSigns: [],
		/** Whether the kerb from s0 to s1 is kept free for buses going in `dir`. */
		zone: (e, s0, s1, dir) => { const q = at.get(e.id * 2 + dir); return !!q && q.used && q.zone[0] < s1 && q.zone[1] > s0; },
		/** Whether a car parked from s0 to s1 would stand in the way of a bus pulling out of its stop. */
		ahead: (e, s0, s1, dir) => { const q = at.get(e.id * 2 + dir); return !!q && q.used && q.zone[0] - (dir === 1 ? OUT : 0) < s1 && q.zone[1] + (dir === 0 ? OUT : 0) > s0; },
		/** The firm ground by the sign, from s0 to s1 along the edge, on one side of it; or undefined. */
		pad: (e, side) => { const q = at.get(e.id * 2 + (side > 0 ? 0 : 1)); return q && q.used ? padOf(q) : undefined; },
		lane: (e, k) => lanes.has(e.id) && k === e.sec.n - 1,
	};
}

// ---------------------------------------------------------------- paint
/** The letters of the federal book of pavement markings, 25 squares tall and 4 wide (tools/signs/pavement.py). A crossbar is 4 squares
 * thick, a stem only 1: a driver sees them from so low that both look the same. */
const GLYPH = JSON.parse(fs.readFileSync(new URL('./letters.json', import.meta.url))), W = 0.42;

const laneSign = (transit, e, dir) => {
	let q = transit.laneSigns.find((v) => v.e === e && v.dir === dir);
	if (!q) transit.laneSigns.push(q = { e, dir, sign: false, word: false, last: false, ends: false });
	return q;
};

/** Writes a word across a lane at offset o, 2.4 m tall if nothing else is said and `slim` of its usual width, read by traffic going in `dir`. */
export const lettering = (band) => (e, s, o, dir, text, H = 2.4, mat = 'paint_white', slim = 1, age = e.age) => {
	const g = dir === 0 ? 1 : -1, pitch = 0.54, x0 = -((text.length - 1) * pitch + W) / 2;
	[...text].forEach((c, i) => {
		if (!GLYPH[c]) throw new Error(`no letter ${c} for the pavement: see tools/signs/pavement.py`);
		for (const [y0, a0, b0, y1, a1, b1] of GLYPH[c]) {
			const at = (y) => s + g * y / 25 * H, x = (v) => g * (o + (x0 + i * pitch + v / 4 * W) * slim);
			const side = (p, q) => (t) => lerp(x(p), x(q), (t - at(y0)) / (at(y1) - at(y0)));
			const [l, r] = [side(a0, a1), side(b0, b1)];
			band(e, Math.min(at(y0), at(y1)), Math.max(at(y0), at(y1)), g > 0 ? l : r, g > 0 ? r : l, mat, undefined, age);
		}
	});
};

export function paint(ctx, transit) {
	const { net, band, width, strip, centre, KERB } = ctx, count = { zones: 0, 'lane km': 0 };
	const word = lettering(band);
	for (const q of transit.stops) {
		const e = net.edges[q.e], g = q.dir === 0 ? 1 : -1, [a, b] = q.zone, K = (s) => width(e, s, g);
		const span = (s0, s1, i, o, mat, up) => band(e, s0, s1, g > 0 ? i : (s) => -o(s), g > 0 ? o : (s) => -i(s), mat, up);
		// The kerb is yellow the whole length: no stopping but for buses.
		span(a, b, (s) => K(s) + 0.02, (s) => K(s) + 0.14, 'paint_yellow', KERB + 0.013);
		if (e.sec.strip === 'park') {
			const I = (s) => K(s) - strip(e, s) + 0.1, O = (s) => K(s) - 0.1;
			for (const s of [a, b - 0.15]) span(s, s + 0.15, I, O);
			for (let s = a + 0.8; s < b - 0.6; s += 1.8) span(s, s + 0.6, (v) => I(v) - 0.05, (v) => I(v) + 0.1);
			const mid = (s) => K(s) - strip(e, s) / 2, m = (a + b) / 2;
			word(e, m - g * 7.2, mid(m), q.dir, 'BUS'); word(e, m + g * 4.8, mid(m), q.dir, 'STOP');
			transit.words.push({ where: q.name, text: ['BUS', 'STOP'], at: [0, 12] });
		}
		count.zones++;
	}
	// The bus lane: a wide solid line that opens to a dotted one where cars move over to turn right.
	for (const id of transit.lanes) {
		const e = net.edges[id];
		count['lane km'] += e.len * 2 / 1000;
		for (const dir of [0, 1]) {
			const g = dir === 0 ? 1 : -1, F = e.ends[dir === 0 ? 0 : 1], Z = e.ends[dir === 0 ? 1 : 0], S = (d) => (dir === 0 ? d : e.len - d);
			const o = (s) => g * (centre(e, s) + (e.sec.n - 1) * e.sec.w), line = (d0, d1) => { const a = Math.min(S(d0), S(d1)), b = Math.max(S(d0), S(d1)); band(e, a, b, (s) => o(s) - LINE.wide / 2, (s) => o(s) + LINE.wide / 2); };
			const from = F.stop || (F.xw ? F.xw[1] + 0.4 : (F.cut || 0) + 0.6), to = e.len - (Z.stop || (Z.xw ? Z.xw[1] + 0.4 : (Z.cut || 0) + 0.6));
			const open = Z.leg?.moves?.R !== undefined ? Math.max(from + 8, to - 34) : to;
			line(from, open);
			for (let d = open + 1.8; d < to - 1; d += LINE.dots[1]) line(d, Math.min(to, d + LINE.dots[0]));
			const c = (s) => centre(e, s) + (e.sec.n - 0.5) * e.sec.w;
			// BUS, then ONLY: the first word is the one a driver comes to first.
			const mine = laneSign(transit, e, dir);
			for (let d = Math.min(from + 12, Math.max(from + 1, open - 15)); d + 14.4 <= open; d += 90) {
				word(e, S(d), c(S(d)), dir, 'BUS'); word(e, S(d + 12), c(S(d + 12)), dir, 'ONLY');
				transit.words.push({ where: e.name, text: ['BUS', 'ONLY'], at: [d, d + 12] });
				mine.word = true;
			}
		}
	}
	return count;
}

// ---------------------------------------------------------------- what stands at the kerb
export function furnish(ctx, transit) {
	const { net, chunkAt, put, width, roadY, lot, stAt, KERB, V3, solid, UPN } = ctx;
	const taken = (p, r) => (chunkAt(p).sigs || []).some((s) => dist(s, p) < r), keep = (p) => (chunkAt(p).sigs ||= []).push(p);
	const R = (v) => v.map(r2), F = (v) => v.map(r4);
	let shelters = 0;
	/** Firm and level ground behind the sidewalk, from s0 to s1 along the street and from o0 to o1 outward from the edge of the pavement: it
	 * lies as the sidewalk does, so that a wheelchair rolls onto it, and shows its edge where the ground beside it falls away. */
	const slab = (e, side, s0, s1, o0, o1) => {
		const cuts = [s0, ...e.st.map((v) => v.s).filter((v) => v > s0 + 0.1 && v < s1 - 0.1), s1], UP = KERB + 0.036, DEEP = 0.4;
		const at = (v, o, up) => { const z = stAt(e, v); return V3(add(z.p, mul(z.r, side * ((side > 0 ? z.hr : z.hl) + o))), (side > 0 ? z.yr : z.yl) + up); };
		const lay = (pts, out, hard) => {
			const n = faceNormal(...pts), k = n[0] * out[0] + n[1] * out[1] + n[2] * out[2] < 0 ? [pts[0], pts[3], pts[2], pts[1]] : pts, c = chunkAt([pts[0][0], pts[0][2]]);
			c.kit.get('concrete').quad(k[0], k[1], k[2], k[3], k.map((v) => (out[1] ? [v[0], v[2]] : [v[0] + v[2], v[1]])), [0.2, 0], out);
			if (hard) { solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); }
		};
		for (let i = 0; i < cuts.length - 1; i++) {
			const [a, b] = [cuts[i], cuts[i + 1]], r = mul(right(e.path.dir((a + b) / 2)), side);
			lay([at(a, o0, UP), at(b, o0, UP), at(b, o1, UP), at(a, o1, UP)], UPN, true);
			lay([at(a, o1, UP), at(b, o1, UP), at(b, o1, UP - DEEP), at(a, o1, UP - DEEP)], [r[0], 0, r[1]]);
		}
		for (const [v, g] of [[s0, -1], [s1, 1]]) { const d = mul(e.path.dir(v), g); lay([at(v, o0, UP), at(v, o1, UP), at(v, o1, UP - DEEP), at(v, o0, UP - DEEP)], [d[0], 0, d[1]]); }
	};
	for (const q of transit.stops) {
		const e = net.edges[q.e], side = q.dir === 0 ? 1 : -1, back = -side;      // `back` runs from the sign towards the bus's tail
		const spot = (s, o) => add(e.path.at(s), mul(right(e.path.dir(s)), side * (width(e, s, side) + o))), topY = (p) => roadY(p) + KERB, face = (s) => mul(right(e.path.dir(s)), -side);
		let s = q.s;
		for (const t of [0, 0.8, -0.8, 1.6]) if (!taken(spot(q.s + back * t, 0.6), 0.9)) { s = q.s + back * t; break; }
		const p = spot(s, 0.6), f = mul(q.h, -1);
		put('sign_post', p, topY(p), f);
		keep(p);
		q.sign = p;
		chunkAt(p).labels.push({ k: 'stop', t: q.name, n: q.id, r: q.routes, p: R([p[0], topY(p) + SIGNS.bus.up, p[1]]), f: F(f) });
		// Somewhere firm to step down to, where there is grass behind the kerb.
		if (e.sec.verge > 0.3) {
			const [lo, hi] = padOf(q), cuts = [lo, ...e.st.map((v) => v.s).filter((v) => v > lo + 0.1 && v < hi - 0.1), hi];
			const row = (v) => { const z = stAt(e, v), o = side > 0 ? z.hr : z.hl, y = side > 0 ? z.yr : z.yl; return [[0.14, KERB + 0.008], [0.2 + e.sec.verge, KERB + 0.034]].map(([d, up]) => V3(add(z.p, mul(z.r, side * (o + d))), y + up)); };
			for (let i = 0; i < cuts.length - 1; i++) {
				const a = row(cuts[i]), b = row(cuts[i + 1]), k = side > 0 ? [a[0], b[0], b[1], a[1]] : [a[1], b[1], b[0], a[0]], c = chunkAt(e.path.at(cuts[i]));
				c.kit.get('concrete').quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), [0.2, 0], UPN);
				solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]);
			}
			for (let v = lo; v <= hi; v += 2.5) keep(spot(v, 0.7));
		}
		// The shelter stands behind the sidewalk where the ground is free, and on it where it is wide.
		const m = q.s + back * 5.2, behind = e.sec.verge + e.sec.walk + 1.3, wide = e.sec.walk >= 3.4;
		q.wait = spot(q.s + back * 2.2, wide ? 1.5 : e.sec.verge + e.sec.walk * 0.5 + 0.15);
		if (q.shelter) {
			const o = wide ? 2.65 : behind, c = spot(m, o);
			if (wide || lot(spot(m, o + 2.3), face(m), 1.9, 0.6)) {
				put('shelter', c, topY(c), face(m));
				if (!wide) slab(e, side, m - 2.3, m + 2.3, behind - 1.32, behind + 0.95);
				for (const t of [-2, 0, 2]) keep(spot(m + t, o));
				if (!taken(spot(m + back * 3, o - 0.4), 0.8)) { put('bin', spot(m + back * 3, o - 0.4), topY(c), face(m)); keep(spot(m + back * 3, o - 0.4)); }
				q.shade = [...c]; shelters++;
			} else { q.shelter = false; q.bench = true; }
		}
		if (q.bench) {
			const o = wide ? 3.1 : e.sec.verge + e.sec.walk + 0.55, c = spot(m, o);
			if (wide || lot(spot(m, o + 2.6), face(m), 0.9, 0.3)) {
				put('bench', c, topY(c), face(m)); keep(c); q.seat = [...c];
				// Room beside it for a wheelchair, on the side of the front door.
				if (!wide) { const [a, b] = [m + back * 1.1, m - back * 2.1].sort((x, y) => x - y); slab(e, side, a, b, o - 0.57, o + 0.40); }
			} else q.bench = false;
		}
	}
	// The sign that says whose lane it is, at the start of every block of it; and one where it ends.
	for (const id of transit.lanes) for (const dir of [0, 1]) {
		const e = net.edges[id], side = dir === 0 ? 1 : -1, F0 = e.ends[dir === 0 ? 0 : 1], Z = e.ends[dir === 0 ? 1 : 0], mine = laneSign(transit, e, dir);
		const raise = (k, code, d) => {
			for (const t of [0, 1.2, 2.4, 3.6, 4.8]) {
				const s = dir === 0 ? d + t : e.len - d - t, p = add(e.path.at(s), mul(right(e.path.dir(s)), side * (width(e, s, side) + 0.72)));
				if (taken(p, 0.9)) continue;
				put('sign_post', p, roadY(p) + KERB, mul(e.path.dir(s), -side));
				keep(p);
				chunkAt(p).labels.push({ k, t: '', p: R([p[0], roadY(p) + KERB + SIGNS[code].up, p[1]]), f: F(mul(e.path.dir(s), -side)) });
				return true;
			}
			return false;
		};
		mine.sign = raise('buslane', 'R3-11', (F0.xw ? F0.xw[1] : F0.cut || 0) + 3.2);
		// The lane goes on past the junction when the street straight ahead has one too.
		const n = net.nodes[dir === 0 ? e.b : e.a], on = n.legs[Z.leg?.moves?.T]?.e;
		mine.last = !on || !transit.lanes.has(on.id);
		if (mine.last) mine.ends = raise('busend', 'R3-12g', e.len - (Z.stop || Z.cut || 0) - 8) && 'R3-12g';
	}
	return { stops: transit.stops.length, shelters };
}

export function write(dir, ctx, transit) {
	const { cfg, roadY, KERB } = ctx, P = (p, up = 0) => [r2(p[0]), r2(roadY(p) + up), r2(p[1])], pair = (k) => [k >> 1, k & 1];
	const ids = new Map(transit.stops.map((s, i) => [s.id, i]));
	const data = {
		format: 1, agency: cfg.agency, short: cfg.short, garage: cfg.garage, lane: { street: cfg.lane?.street || '', edges: [...transit.lanes] }, tight: [...ctx.net.swept.tight].map((t) => t.split('>').map(Number)),
		stops: transit.stops.map((s, i) => ({ id: i, name: s.name, e: s.e, dir: s.dir, s: r2(s.s), p: P(s.p, KERB), h: s.h.map(r4), zone: s.zone.map(r2), kerb: r2(s.kerb), wait: P(s.wait, KERB), sign: P(s.sign, KERB), ...(s.shade ? { shade: P(s.shade, KERB) } : {}), ...(s.seat ? { seat: P(s.seat, KERB) } : {}), shelter: s.shelter, bench: s.bench, timepoint: s.timepoint, district: s.district, routes: s.routes })),
		routes: transit.routes.map((r) => ({ ...r, dirs: r.dirs.map((d) => ({ to: d.to, length: d.length, legs: d.legs.map(pair), turn: d.turn.map(pair), stops: d.stops.map((x) => ({ ...x, stop: ids.get(x.stop) })) })) })),
	};
	fs.writeFileSync(path.join(dir, 'transit.json'), JSON.stringify(data));
	return data;
}
