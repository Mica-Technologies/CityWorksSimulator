// School zones, planned from the schools a map has and held against the MUTCD, 11th Edition: Part 7, and for the beacons
// Chapter 4S. California writes its own signs (2026 edition, 7B and 7C): no WHEN FLASHING there, and its word in the road
// is yellow. A zone runs from where the lower limit begins to where it ends, for each way of the street: the school's
// grounds are in it, and the junction beside them where children cross with a signal or an all-way stop.
import { dot, clamp } from './util.mjs';
import { centre, crossingAt } from './network.mjs';

const FT = 0.3048, IN = 0.0254;

/** Table 7B-1, inches: on most streets, and with four lanes or more at 40 mph or more. The round tip of an S1-1 takes an inch off its 36. */
export const SIZES = {
	'S1-1': [[36, 35.07], [48, 46.76]], 'S4-2P': [[24, 12], [36, 18]], 'S4-3P': [[24, 9], [36, 12]], 'S4-5': [[36, 36], [48, 48]],
	'S5-1': [[24, 48], [36, 72]], 'S5-3': [[24, 30], [36, 48]], 'R2-1': [[24, 30], [36, 48]], 'W16-9P': [[24, 12], [30, 18]],
};
/** How far before the grounds, or the crossing, the lower limit begins (7B.05): no less, no more, and what is aimed at, meters. */
export const LEAD = { least: 200 * FT, most: 500 * FT, aim: 76 };
/** From the last warning to the sign with the lower limit, meters. Table 2C-3, condition B: down to 20 mph from 45 or less. */
export const SLOWER = 125 * FT;
/** 12 inch lenses in housings of 13.5 in; the edge of a housing a foot from the sign (4S.01). */
export const LAMP = { lens: 12 * IN, half: 6.75 * IN, clear: 12 * IN, apart: 0.34 };
/** Letters 8 ft tall, and what one of them takes of the lane's width. */
export const WORD = { tall: 8 * FT, pitch: 0.54, wide: 0.42, age: 0.35 };       // they are painted again every other summer
const CROSS = 150, GAP = 0.02;

/** The way a school's street goes straight on through its junctions: a line of its own, u meters from where the school's block begins. */
export function chainOf(net, e, far = 700) {
	const list = [{ e, sgn: 1, u: 0 }], stops = [];
	const next = (n, l) => n.legs.filter((q) => q !== l && q.e.cls !== 'ramp' && !q.e.oneway && dot(q.d, l.d) < -0.81).sort((a, b) => dot(a.d, l.d) - dot(b.d, l.d))[0];
	for (const way of [1, -1]) {
		let at = way > 0 ? e.len : 0, q = e, end = way > 0 ? 1 : 0;
		for (;;) {
			const n = net.nodes[end === 0 ? q.a : q.b], l = n.legs.find((k) => k.e === q && k.end === end), o = l && next(n, l);
			stops.push({ n, u: at, held: n.legs.length > 2 && (n.ctl === 'signal' || (n.ctl === 'stop' && l.stops && (!o || o.stops))), cut: Math.max(l?.cut || 0, o?.cut || 0) });
			if (!o || Math.abs(at) > far) break;
			// Its own meters run the same way as u where it is entered at its beginning going up, or left there going down.
			const sgn = (o.end === 0 ? 1 : -1) * way;
			list.push({ e: o.e, sgn, u: way > 0 ? at : at - o.e.len });
			at += way * o.e.len; q = o.e; end = 1 - o.end;
		}
	}
	list.sort((a, b) => a.u - b.u); stops.sort((a, b) => a.u - b.u);
	return {
		list, stops, lo: list[0].u, hi: list.at(-1).u + list.at(-1).e.len,
		/** The street at u, how far along it, and which way it goes for whoever drives toward higher u: 1 or -1. */
		loc(u) { const q = list.findLast((k) => u >= k.u - 1e-6) || list[0]; return { e: q.e, s: clamp(q.sgn > 0 ? u - q.u : q.e.len - (u - q.u), 0, q.e.len), sgn: q.sgn }; },
	};
}

/** What a zone is like, before anything stands in it. `site` = { id, name, e, a, b }: the grounds along the street from a to b. */
export function zoneOf(net, pack, site) {
	const chain = chainOf(net, site.e), a = Math.min(site.a, site.b), b = Math.max(site.a, site.b);
	const far = (q) => Math.max(a - q.u, q.u - b, 0), crossing = chain.stops.filter((q) => q.held && far(q) <= CROSS).sort((p, q) => far(p) - far(q))[0] || null;
	const beside = chain.stops.filter((q) => far(q) < 45).map((q) => q.n), mph = pack.school.mph, posted = Math.max(...chain.list.filter((q) => q.u < b + LEAD.most && q.u + q.e.len > a - LEAD.most).map((q) => q.e.sec.mph));
	const kind = site.e.sec.mph <= mph ? 'plain' : pack.school.kind, lanes = site.e.sec.n * 2;
	return {
		...site, a, b, mph, kind, chain, crossing, beside, big: lanes >= 4 && posted >= 40,
		// The first and last thing that the lower limit is for.
		lo: Math.min(a, crossing ? crossing.u - crossing.cut : a), hi: Math.max(b, crossing ? crossing.u + crossing.cut : b), ways: [],
	};
}

const plates = {
	/** A sign a map asks for, by its number, its size and its number of miles. */
	of(z, code, text = '') { const [w, h] = SIZES[code][z.big ? 1 : 0]; return { code: z.big ? `${code} ${w}` : code, w: w * IN * (code === 'S4-5' ? Math.SQRT2 : 1), h: h * IN * (code === 'S4-5' ? Math.SQRT2 : 1), text }; },
};

/** Puts up what each zone needs. `put` stands a post beside a street, for so wide a sign and what reaches so far to each side of it, `ahead` how many feet before a place a warning goes, by speed. */
export function plan({ zones, put, signs, ahead, SIGNS, log = () => {} }) {
	for (const z of zones) {
		const { chain } = z, P = (code, text) => plates.of(z, code, text);
		/** One post with its plates from the top down, for whoever drives toward `dir`, at the best of the places `us`. */
		const stand = (role, dir, us, list, more = {}) => {
			for (const u of us) {
				if (u < chain.lo + 4 || u > chain.hi - 4) continue;
				const { e, s, sgn } = chain.loc(u), way = dir * sgn;
				// Clear of the junctions, and not in front of what hangs beside the line where cars wait at one.
				if (chain.stops.some((q) => q.n.legs.length > 2 && Math.abs(q.u - u) < q.cut + (q.held && (q.u - u) * dir > 0 ? 34 : 6))) continue;
				const wide = Math.max(...list.map((q) => q.w)), low = 7 * FT + 0.004, foot = put(e, s, way, -way, wide, role === 'limit' ? spread(z) : 0);
				if (!foot) continue;
				let y = low;
				const out = [];
				for (const [i, q] of [...list].reverse().entries()) { out.unshift({ ...foot, ...q, up: y + q.h / 2, zone: z, role, way: dir, u, ...more, post: i === 0 }); y += q.h + GAP; }
				signs.push(...out);
				return { u, e, s, way, out, top: y - GAP, p: foot.p };
			}
			return null;
		};
		const near = (from, least, most, aim) => Array.from({ length: Math.floor(most - least) + 1 }, (_, i) => least + i).sort((p, q) => Math.abs(p - aim) - Math.abs(q - aim)).map(from);
		for (const dir of [1, -1]) {
			// `edge` is where the zone's reason begins for this way, `out` where it ends.
			const edge = dir > 0 ? z.lo : z.hi, out = dir > 0 ? z.hi : z.lo, before = (ref) => (d) => ref - dir * d, w = { dir, begin: null, end: null, first: null, warn: null, word: null };
			z.ways.push(w);
			if (z.kind === 'plain') {
				// Twenty-five miles an hour already: the sign for a school with its plaque, at the edge of the grounds.
				w.first = stand('school', dir, near(before(dir > 0 ? z.a : z.b), 4, LEAD.most, 12), [P('S1-1'), P('S4-3P')]);
				continue;
			}
			w.begin = stand('limit', dir, near(before(edge), LEAD.least + 0.5, LEAD.most - 0.5, LEAD.aim), z.kind === 'flash' ? [P('S5-1', z.mph)] : [P('S4-3P'), P('R2-1', z.mph), P('S4-2P')]);
			if (!w.begin) continue;
			const mph = w.begin.e.sec.mph, drop = mph - z.mph > 10, need = ahead[mph] * FT;
			if (drop) w.warn = stand('drop', dir, near(before(w.begin.u), SLOWER, need, Math.max(SLOWER, need * 0.5)), [P('S4-5', z.mph)]);
			const from = Math.max(need, drop && w.warn ? Math.abs(w.begin.u - w.warn.u) + 30 : 0);
			w.first = stand('ahead', dir, near(before(w.begin.u), from, from + 130, from), z.kind === 'flash' ? [P('S1-1')] : [P('S1-1'), P('W16-9P')]);
			// The end, about where it begins for the others, with the limit from there on over it.
			const limit = (u) => chain.loc(u + dir * 2).e.sec.mph;
			for (const u of near((d) => out + dir * d, 8, LEAD.most, LEAD.aim)) {
				const e = chain.loc(clamp(u, chain.lo, chain.hi)).e, code = e.sec.n > 1 && e.sec.mph > 35 ? 'R2-1 36' : 'R2-1';
				w.end = stand('end', dir, [u], [{ code, w: SIGNS[code].w, h: SIGNS[code].h, text: String(limit(u)) }, P('S5-3')]);
				if (w.end) break;
			}
		}
		if (z.kind !== 'plain') for (const w of z.ways) if (w.begin) w.begin.beacon = beacon(z, w);
		log(`school zone at ${z.name}: ${z.e.name}, ${z.kind === 'plain' ? `${z.e.sec.mph} mph as it is` : `${z.mph} mph from ${z.ways.map((w) => (w.begin && w.end ? `${Math.round(w.begin.u)} to ${Math.round(w.end.u)}` : 'nowhere')).join(' and back from ')}`}${z.crossing ? `, crossing at node ${z.crossing.n.id}` : ''}`);
	}
	return zones;
}

/** How far the housings of a zone's beacon reach to each side of its post. */
const spread = (z) => LAMP.half + (z.kind === 'flash' ? LAMP.apart : 0);

/** The beacon over the sign that says WHEN FLASHING, or in California over the whole set: up to where its lamps are. */
function beacon(z, w) {
	const y = w.begin.top + LAMP.clear + LAMP.half, two = z.kind === 'flash';
	return { lens: LAMP.lens, half: LAMP.half, clear: w.begin.out[0].off - spread(z), color: 'yellow', y, heads: two ? [[-LAMP.apart, y], [LAMP.apart, y]] : [[0, y]], turns: two };
}

/** Whether a sign's own place on `e`, for whoever goes toward `way` (1 with the street's meters), is inside a zone that ends with a speed limit. */
export const within = (zones, e, s, way) => zones.some((z) => z.kind !== 'plain' && z.ways.some((w) => {
	if (!w.begin || !w.end) return false;
	const q = z.chain.list.find((k) => k.e === e);
	if (!q || q.sgn * way !== w.dir) return false;
	const u = q.sgn > 0 ? q.u + s : q.u + e.len - s;
	return (u - w.begin.u) * w.dir > -40 && (u - w.end.u) * w.dir < 0;
}));

/** Paints the word beside each sign that begins a zone, one in every lane. `word` as in transit.mjs. */
export function paint({ zones, word, words, pack }) {
	const mat = pack.school.paint, long = 6 * WORD.pitch - (WORD.pitch - WORD.wide);
	for (const z of zones) for (const w of z.ways) {
		const at = z.kind === 'plain' ? w.first : w.begin;
		if (!at) continue;
		// A foot stays free on each side of it: it is for one lane.
		const { e, s, way } = at, from = clamp(s, 4, e.len - 4), slim = Math.min(1, (e.sec.w - 2 * FT) / long);
		w.word = { text: 'SCHOOL', mat, tall: WORD.tall, wide: long * slim, lane: e.sec.w, lanes: e.sec.n };
		for (let k = 0; k < e.sec.n; k++) word(e, from, centre(e, from) + (k + 0.5) * e.sec.w, way > 0 ? 0 : 1, 'SCHOOL', WORD.tall, mat, slim, Math.min(e.age, WORD.age));
		words.push({ where: z.name, text: ['SCHOOL'], at: [0] });
	}
}

/** What the game has to know: where the limit drops, the beacons and their lamps, and the school. Where children cross at a signal that has its
 * crosswalks already; at STOP signs they are here. `P3` as in network.mjs. */
export function data(zones, P3) {
	const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
	return zones.map((z) => ({
		id: z.id, name: z.name, street: z.e.name, kind: z.kind, mph: z.mph,
		...(z.crossing ? { node: z.crossing.n.id, ...(z.crossing.n.ctl === 'signal' ? {} : { walks: z.crossing.n.legs.map((l, i) => (l.e.ends[l.end].xw ? crossingAt(z.crossing.n, i, P3) : null)).filter(Boolean).map(({ on, wide, a, b, w }) => ({ on, wide, a, b, w })) }) } : {}),
		ways: z.ways.filter((w) => w.begin && w.end).map((w) => {
			// The streets of the zone in the order they are driven: [street, which way, from, to].
			const u0 = Math.min(w.begin.u, w.end.u), u1 = Math.max(w.begin.u, w.end.u);
			const run = z.chain.list.map((q) => [q, Math.max(u0, q.u), Math.min(u1, q.u + q.e.len)]).filter(([, a, b]) => b - a > 0.5).map(([q, a, b]) => { const s = [a, b].map((u) => (q.sgn > 0 ? u - q.u : q.e.len - (u - q.u))).sort((p, k) => p - k); return { e: q.e.id, dir: q.sgn * w.dir > 0 ? 0 : 1, s: s.map(r2) }; });
			if (w.dir < 0) run.reverse();
			const q = w.begin.out[0], b = w.begin.beacon;
			return { run, ...(b ? { beacon: { p: [r2(q.p[0]), r2(q.y), r2(q.p[1])], f: q.f.map(r3), top: r3(w.begin.top), heads: b.heads.map((h) => h.map(r3)) } } : {}) };
		}),
	}));
}

// ================================================================ the manual

/** The zones against the manual. `signs` is everything beside the streets, `pack` the rules of the place. */
export function check({ zones = [], signs, ahead, pack }) {
	const out = [], ca = pack.school.kind === 'present', ft = (v) => (v / FT).toFixed(0);
	const base = (q) => q.code.split(' ')[0];
	for (const q of signs) {
		// Fluorescent signs and their plaques, and how small they may be, whoever put them there.
		const size = SIZES[base(q)];
		if (size && (/^S/.test(q.code) || q.zone)) {
			const k = base(q) === 'S4-5' ? Math.SQRT2 : 1, big = q.zone?.big && q.role !== 'end' ? 1 : 0, small = (i) => q.w < size[i][0] * IN * k - 1e-6 || q.h < size[i][1] * IN * k - 1e-6;
			const where = q.zone?.name || 'a school';
			if (small(0)) out.push({ level: 'must', rule: '7B.01', text: `${where}: ${q.code} is smaller than ${size[0].join(' by ')} in` });
			else if (big && small(1)) out.push({ level: 'should', rule: '7B.01', text: `${where}: ${q.code} is not the large one, on a fast street with four lanes` });
		}
		// CA 7B.05, 21, and the word that is never alone, CA 7B.02, 10.
		if (ca && /^(S5-1|S4-1P|S4-4P)/.test(q.code)) out.push({ level: 'must', rule: 'CA 7B.05', text: `${q.zone?.name || 'a school'}: ${q.code} is not used in California` });
		if (ca && base(q) === 'S4-3P' && !signs.some((k) => k !== q && k.p === q.p && /^(S1-1|R2-1)/.test(k.code))) out.push({ level: 'must', rule: 'CA 7B.02', text: `${q.zone?.name || 'a school'}: a SCHOOL plaque alone on its post` });
	}
	for (const z of zones) {
		const say = (level, rule, text) => out.push({ level, rule, text: `${z.name}: ${text}` }), mine = signs.filter((q) => q.zone === z);
		for (const w of z.ways) {
			const has = (role, code) => mine.find((q) => q.way === w.dir && q.role === role && base(q) === code), to = w.dir > 0 ? 'one way' : 'the other way';
			const first = has('ahead', 'S1-1') || has('school', 'S1-1');
			if (z.kind === 'plain') {
				if (ca && !(first && has('school', 'S4-3P'))) say('must', 'CA 7B.02', `no school sign with its plaque, ${to}`);
				else if (!first) say('must', '7B.02', `nothing says that a school zone begins, ${to}`);
				if (first) { const d = w.dir * ((w.dir > 0 ? z.a : z.b) - first.u); if (d < 0 || d > LEAD.most) say(ca ? 'must' : 'should', ca ? 'CA 7B.02' : '7B.02', `the school sign is ${ft(d)} ft before the grounds, ${to}`); }
			} else {
				const limit = has('limit', 'S5-1') || has('limit', 'R2-1'), end = has('end', 'S5-3'), on = has('end', 'R2-1'), drop = has('drop', 'S4-5');
				if (!limit) { say('must', '7B.05', `no sign where the lower limit begins, ${to}`); continue; }
				if (Number(limit.text) !== z.mph) say('must', '7B.05', `a sign says ${limit.text}, the limit is ${z.mph}`);
				if (base(limit) === 'R2-1' && !has('limit', 'S4-3P')) say('must', '7B.05', `a limit without SCHOOL over it, ${to}`);
				if (base(limit) === 'R2-1' && !has('limit', 'S4-2P')) say('must', '7B.05', `a limit that does not say when, ${to}`);
				const d = w.dir * ((w.dir > 0 ? z.lo : z.hi) - limit.u);
				if (d < LEAD.least - 0.01 || d > LEAD.most + 0.01) say('should', '7B.05', `the lower limit begins ${ft(d)} ft before the school or its crossing, not 200 to 500, ${to}`);
				const street = limit.e.sec.mph, need = ahead[street] * FT;
				if (!first) say('must', '7B.05', `no school sign ahead of the lower limit, ${to}`);
				else if (w.dir * (limit.u - first.u) < need - 0.1) say('must', '7B.05', `the school sign is ${ft(w.dir * (limit.u - first.u))} ft before the lower limit, ${ft(need)} needed, ${to}`);
				if (ca && first && !has('ahead', 'W16-9P')) say('must', 'CA 7B.05', `the school sign ahead does not say AHEAD, ${to}`);
				if (street - z.mph > 10 && !drop) say('should', '7B.05', `nothing warns that ${street} becomes ${z.mph}, ${to}`);
				if (drop && Number(drop.text) !== Number(limit.text)) say('must', '7B.05', `${drop.text} ahead, and then ${limit.text}`);
				if (drop && w.dir * (limit.u - drop.u) < SLOWER - 0.1) say('should', '2C.04', `the warning of the lower limit is ${ft(w.dir * (limit.u - drop.u))} ft before it, ${to}`);
				if (!end) say('must', '7B.05', `nothing says where the lower limit ends, ${to}`);
				else {
					if (w.dir * (end.u - (w.dir > 0 ? z.hi : z.lo)) < 0) say('must', '7B.05', `the lower limit ends before the school or its crossing, ${to}`);
					const there = z.chain.loc(end.u + w.dir * 2).e.sec.mph;
					if (on && Number(on.text) !== there) say('must', '2B.21', `${on.text} where the zone ends, the limit is ${there}`);
					if (on && on.up < end.up) say('must', '7B.05', 'the limit that follows hangs under the sign that ends the zone');
				}
				// ---------------------------------------------- the beacon, 4S.01, 4S.04 and 4D.09
				const b = w.begin?.beacon;
				if (base(limit) === 'S5-1' && !b?.heads.length) say('must', '7B.05', `WHEN FLASHING, and nothing that flashes, ${to}`);
				if (b) {
					const low = Math.min(...b.heads.map((h) => h[1])) - b.half, edge = Math.min(...b.heads.map((h) => (h[1] > w.begin.top ? h[1] - b.half - w.begin.top : -1)));
					if (b.color !== 'yellow') say('must', '4S.04', `a ${b.color} beacon at a speed limit`);
					if (![8, 12].some((v) => Math.abs(v * IN - b.lens) < 1e-4)) say('must', '4S.01', `lenses of ${(b.lens / IN).toFixed(0)} in`);
					if (edge < 0) say('must', '4S.01', 'a beacon inside the border of its sign');
					else if (edge < 12 * IN - 1e-4) say('should', '4S.01', `a beacon ${(edge / IN).toFixed(0)} in from its sign`);
					if (low < 8 * FT - 1e-4) say('must', '4D.09', `a beacon ${(low / FT).toFixed(1)} ft up`);
					if (low > 19 * FT) say('should', '4D.09', `a beacon ${(low / FT).toFixed(1)} ft up`);
					if (b.clear < 2 * FT - 1e-4) say('should', '4D.10', `a beacon ${(b.clear / FT).toFixed(1)} ft from the curb`);
					if (b.heads.length > 1 && !b.turns) say('must', '4S.04', 'two beacons that do not take turns');
				}
			}
			// ---------------------------------------------- the word, 7C.02 and 3B.20
			const q = w.word;
			if (!q) { if (ca) say('should', 'CA 7C.02', `no SCHOOL on the pavement, ${to}`); continue; }
			const color = ca ? 'paint_yellow' : 'paint_white';
			if (q.mat !== color) say('must', ca ? 'CA 7C.02' : '3B.20', `SCHOOL in ${q.mat.slice(6)} on the pavement`);
			if (q.wide > q.lane * (ca ? 1 : 2)) say(ca ? 'must' : 'should', ca ? 'CA 7C.02' : '7C.02', 'SCHOOL is wider than its lane');
			if (ca ? q.tall < 8 * FT - 1e-6 : q.tall < 6 * FT) say(ca ? 'must' : 'should', ca ? 'CA 7C.02' : '3B.20', `letters ${(q.tall / FT).toFixed(1)} ft tall`);
			if (q.wide > q.lane && q.tall < 10 * FT) say('should', '7C.02', 'SCHOOL over two lanes in letters under 10 ft');
		}
	}
	return out;
}
