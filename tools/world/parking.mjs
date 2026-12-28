// Where cars may stand along the curb, and everything that says so: regulations by the block, their signs, stall lines,
// meters, pay stations and curb paint. Planned once the hydrants, lamps and trees are in place, held against the MUTCD, 11th
// Edition (2B.53, 2B.54, 3B.18, 3B.27), and written to parking.json for whoever enforces it.
// Along a block `d` runs the way the traffic beside that curb goes; `s` is the distance from the street's own start.
import fs from 'node:fs';
import path from 'node:path';
import { add, sub, mul, dot, right, hash2, rng, png } from './util.mjs';
import { HOUSE } from './mutcd.mjs';
import { PARK } from './bikes.mjs';
import { OUT } from './transit.mjs';
import { openFont, Sheet } from './lettering.mjs';

const FT = 0.3048, IN = 0.0254, r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
/** Metres. A stall is 22 ft; the clear distances are those of Figure 3B-23 and the common state rule for hydrants. */
export const RULE = { stall: 6.7, line: 0.11, hydrant: 10 * FT, crosswalk: 20 * FT, stop: 30 * FT, rail: 50 * FT, drive: 1.2, aisle: 8 * FT, between: 60, angle: 40, bottom: 7 * FT };
export const DAYS = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];
const clock = (m) => (m === 720 ? 'NOON' : `${((Math.floor(m / 60) + 11) % 12) + 1}${m % 60 ? ':' + String(m % 60).padStart(2, '0') : ''}${m < 720 ? 'AM' : 'PM'}`);
/** The hours and the days as a sign has them. */
export const hours = (r) => (r.from === undefined ? '' : `${clock(r.from)}-${clock(r.to)}`);
export const days = (r) => (!r.days || r.days.length === 7 ? '' : r.days.length === 1 ? DAYS[r.days[0]] : `${DAYS[r.days[0]].slice(0, 3)}-${DAYS[r.days.at(-1)].slice(0, 3)}`);

/** What each regulation puts on its sign: inches, ink, and lines as [words, height in inches, how]. `how`: block, symbol. */
export const LEGEND = {
	none: () => ({ code: 'R7-1', w: 12, h: 18, ink: 'red', lines: [['NO', 3.2], ['PARKING', 2.2], ['ANY', 2.2], ['TIME', 2.2]] }),
	corner: () => ({ code: 'R7-4a', w: 12, h: 18, ink: 'red', lines: [['NO', 3.2], ['STOPPING', 2.2], ['ANY', 2.2], ['TIME', 2.2]] }),
	load: () => ({ code: 'R7-6', w: 12, h: 18, ink: 'red', lines: [['NO', 3.2], ['PARKING', 2.2], ['LOADING', 2], ['ZONE', 2]] }),
	bus: () => ({ code: 'R7-107', w: 12, h: 18, ink: 'red', lines: [['NO', 3, 'block'], ['PARKING', 2.2], ['BUS', 2.2], ['STOP', 2.2]] }),
	clean: (r) => ({ code: 'R7-2a', w: 12, h: 24, ink: 'red', lines: [['NO', 3.4], ['PARKING', 2.4], [hours(r), 2], [days(r), 2], ['STREET', 2], ['CLEANING', 2]] }),
	limit: (r) => ({ code: 'R7-108', w: 12, h: 18, ink: 'green', lines: [[`${r.limit / 60} HR`, 3, 'block'], ['PARKING', 2.2], [hours(r), 2], [days(r), 2]] }),
	meter: (r) => ({ code: 'R7-21', w: 12, h: 18, ink: 'green', lines: [[`${r.limit / 60} HR`, 2.6, 'block'], ['METERED', 2], ['PARKING', 2], [hours(r), 2], [days(r), 2]] }),
	access: () => ({ code: 'R7-8', w: 12, h: 18, ink: 'green', lines: [['RESERVED', 2], ['PARKING', 2], ['ISA', 6, 'symbol']] }),
	van: () => ({ code: 'R7-8aP', w: 12, h: 6, ink: 'green', bare: true, lines: [['VAN', 2], ['ACCESSIBLE', 1.6]] }),
	pay: (r) => ({ code: 'R7-20', w: 24, h: 18, ink: 'green', down: true, lines: [['COIN', 14, 'symbol'], [`${r.limit / 60}`, 5.8], ['HOUR', 1.1]] }),
};
/** Arrows: L points ahead for traffic beside the curb, R back, B both ways. Which is which follows from standing before it. */
export const face = (kind, reg, arrow = '') => {
	const f = LEGEND[kind](reg), a = f.down ? 'D' : f.bare ? '' : arrow;
	return { ...f, kind, arrow: a, name: `park_${f.code.replace('-', '_')}_${f.lines.map((l) => l[0]).join('').replace(/[^A-Z0-9]/g, '').toLowerCase()}_${a || 'N'}` };
};
const PROHIBITS = ['none', 'corner', 'load', 'bus', 'clean'];

// ---------------------------------------------------------------- the plan
export function plan(ctx) {
	const { net, width, isBridge, transit, water, roadY, taken, keep, KERB } = ctx;
	const regs = [], faces = new Map(), posts = [], blocks = [], meters = [], stations = [];
	const regOf = (r) => { const k = JSON.stringify(r); let i = regs.findIndex((q) => JSON.stringify(q) === k); if (i < 0) i = regs.push(r) - 1; return i; };
	const roll = (name, k) => hash2(name.length * 31 + name.charCodeAt(0) * 7, name.charCodeAt(1) + name.charCodeAt(2) * 5 + name.charCodeAt(3) * 11, k);
	const hyd = new Map();
	for (const h of water.hydrants) {
		const e = net.edges[water.pipes[h[5]].e], s = h[9], side = dot(sub([h[0], h[2]], e.path.at(s)), right(e.path.dir(s))) > 0 ? 1 : -1;
		if (!hyd.has(e.id)) hyd.set(e.id, []);
		hyd.get(e.id).push({ s, side });
	}
	/** A post at `d` along the curb, or a little way off towards the middle of its zone. At a bus stop it stands further back:
	 *  the tail of a bus swings out over the curb. */
	const post = (b, d, inward, list, reach = 6) => {
		const { e, dir, side } = b;
		for (let t = 0; t <= reach; t += 0.4) for (const g of inward ? [inward] : [1, -1]) {
			const s = b.S(d + t * g), w = Math.max(...list.map((f) => f.w)) * IN, off = (e.sec.verge > 1 ? 2 : 1.05) * FT + w / 2 + (list[0].kind === 'bus' ? 0.6 : 0), r = right(e.path.dir(s)), p = add(e.path.at(s), mul(r, side * (width(e, s, side) + off)));
			if (isBridge(p) || (e.rail && Math.abs(s - e.rail.s) < 9) || (e.drives || []).some((q) => q.side === side && Math.abs(q.s - s) < q.hw + 0.5) || taken(p)) continue;
			keep(p);
			const h = mul(e.path.dir(s), side), a = RULE.angle * Math.PI / 180, f = add(mul(h, -Math.sin(a)), mul(r, -side * Math.cos(a)));
			const q = { e, dir, side, s, d: d + t * g, p, y: roadY(p) + KERB, f, h, off, w, hung: [] };
			// From the lowest up, the lowest 7 ft clear of the sidewalk.
			let up = RULE.bottom + 0.004;
			for (const k of [...list].reverse()) { if (!faces.has(k.name)) faces.set(k.name, k); q.hung.unshift({ face: faces.get(k.name), up: up + k.h * IN / 2 }); up += k.h * IN + 0.02; }
			posts.push(q);
			return q;
		}
		return null;
	};
	/** Signs for one stretch: at both ends, and between them where it is long. */
	const signs = (b, z) => {
		const list = (a) => z.kinds.map((k, i) => face(k, regs[z.regs[i]], a)).concat(z.van ? [face('van')] : []), out = [], L = z.b - z.a;
		if (L <= 16) out.push(post(b, (z.a + z.b) / 2, 0, list('B'), L / 2));
		else {
			const p = post(b, z.a + 0.5, 1, list('L'), L / 2 - 2), q = post(b, z.b - 0.5, -1, list('R'), L / 2 - 2);
			if (!p || !q || q.d - p.d < 15.5) {
				// No room for both: one sign that points both ways, and the rule holds 8 m to either side of it. Without even that, there is none.
				for (const k of [p, q]) if (k) posts.splice(posts.indexOf(k), 1);
				const m = post(b, (z.a + z.b) / 2, 0, list('B'), L / 2 - 1);
				if (m) [z.a, z.b] = [Math.max(z.a, m.d - 7.999), Math.min(z.b, m.d + 7.999)];   // a hair under 16 m, for one sign serves no more
				z.posts = m ? [m] : [];
				return;
			}
			// Where a driveway leaves no room for a sign, the rule begins at the sign, and what lies before it is no place to park.
			if (p && p.d > z.a + 6) z.a = p.d - 0.5;
			if (q && q.d < z.b - 6) z.b = q.d + 0.5;
			out.push(p, q);
			const n = Math.ceil((z.b - z.a) / RULE.between);
			for (let k = 1; k < n; k++) out.push(post(b, z.a + (z.b - z.a) * k / n, 0, list('B'), 9));
		}
		z.posts = out.filter(Boolean);
	};

	/** A rule nobody can read does not hold. A bus stop and a stall kept for a placard have to have theirs: the check says so. */
	const posted = (z) => z.posts.length > 0 || ['bus', 'access'].includes(z.kinds[0]);
	for (const e of net.edges) {
		if (e.cls === 'ramp' || e.cls === 'alley' || e.rural || e.oneway || !(e.sec.walk > 0)) continue;
		const parks = e.sec.strip === 'park', town = ['downtown', 'mill', 'urban'].includes(e.district);
		for (const dir of [0, 1]) {
			const side = dir === 0 ? 1 : -1, S = (d) => (dir === 0 ? d : e.len - d), F = e.ends[dir === 0 ? 0 : 1], Z = e.ends[dir === 0 ? 1 : 0], ctl = net.nodes[dir === 0 ? e.b : e.a].ctl;
			const b = { e, dir, side, S, controlled: ['signal', 'stop'].includes(ctl), zones: [], stalls: [], yellow: [], aisles: [], hydrants: (hyd.get(e.id) || []).filter((h) => h.side === side).map((h) => S(h.s)) };
			const bay = transit?.stops.find((q) => q.e === e.id && q.dir === dir), bus = bay ? bay.zone.map(S).sort((p, q) => p - q) : null;
			// Beside parked cars the stop goes on for as far as a bus needs to swing out.
			if (bus && parks) bus[1] = Math.max(bus[1], Math.min(bus[1] + OUT, e.len - (Z.xw ? Z.xw[1] : Z.cut || 0) - 1));
			const none = regOf({ kind: 'none' });
			if (bus) b.zones.push({ a: bus[0], b: bus[1], kinds: ['bus'], regs: [regOf({ kind: 'bus' })] });
			const corner = (E) => (E.xw ? E.xw[1] : E.cut || 0);
			if (!parks) {
				// Streets with no room for parked cars say so where people would try.
				const lo = corner(F) + 4, hi = e.len - corner(Z) - 4, over = bus ? [bus] : [];
				for (let d = lo; d < hi; d += 2) if (isBridge(e.path.at(S(d)))) over.push([d - 1, d + 1]);
				if (town && e.sec.strip !== 'angle' && ['major', 'minor', 'collector'].includes(e.cls)) for (const [p, q] of cut([[lo, hi]], over)) if (q - p > 20) b.zones.push({ a: p, b: q, kinds: ['none'], regs: [none] });
				for (const z of b.zones) signs(b, z);
				b.zones = b.zones.filter(posted);
				if (b.zones.length) blocks.push(b);
				continue;
			}
			// Turn lanes narrow the strip; the figure keeps cars back from crosswalks, and further from where drivers stop.
			// On a main street of short blocks (`close`) that holds only where the curb is drawn in.
			const lane = (E) => (e.sec.close && E.os >= e.sec.os ? 0 : (E.cut || 0) + (E.L || 6) + (E.T || 0)), lo = Math.max(lane(F) + 1, corner(F) + RULE.crosswalk);
			const hi = e.len - Math.max(lane(Z) + 1, corner(Z) + RULE.crosswalk, ['signal', 'stop'].includes(ctl) && Z.stop ? Z.stop + RULE.stop : 0);
			b.yellow.push([corner(F) + 0.8, lo], [hi, e.len - corner(Z) - 0.8]);
			if (hi - lo < RULE.stall) { blocks.push(b); continue; }
			const keepOut = [...b.hydrants.map((d) => [d - RULE.hydrant, d + RULE.hydrant]), ...(e.drives || []).filter((q) => q.side === side).map((q) => [S(q.s) - q.hw - RULE.drive, S(q.s) + q.hw + RULE.drive])];
			if (bus) keepOut.push(bus);
			if (e.rail) keepOut.push([S(e.rail.s) - RULE.rail - 0.8, S(e.rail.s) + RULE.rail + 0.8]);
			for (const d of b.hydrants) b.yellow.push([Math.max(d - RULE.hydrant, lo), Math.min(d + RULE.hydrant, hi)]);
			const free = cut([[lo, hi]], keepOut).filter(([p, q]) => q - p >= RULE.stall);

			// ---- which rule holds: by the street, so that a whole street is alike
			const all = [0, 1, 2, 3, 4], k = roll(e.name, 41), down = e.district === 'downtown', sat = [0, 1, 2, 3, 4, 5];
			const paid = down && (e.cls === 'main' || (e.cls === 'core' && k < 0.6)), timed = !paid && (e.cls === 'main' || e.cls === 'core' || (down && k < 0.55));
			const base = paid ? { kind: 'meter', limit: 120, from: 480, to: 1080, days: sat, by: e.cls === 'main' ? 'station' : 'post' } : timed ? { kind: 'limit', limit: k * 7 % 1 < 0.4 ? 60 : 120, from: 480, to: 1080, days: all } : null;
			// The two sides on different days, so that there is always one to park on.
			const day = (Math.floor(roll(e.name, 43) * 5) + (side > 0 ? 0 : 2)) % 5, at = 480 + 120 * Math.floor(roll(e.name, 47) * 3);
			const clean = { kind: 'clean', from: at, to: at + 120, days: [day] };

			// ---- places kept for some: goods, and people with a placard, at the end nearest the corner
			const own = [], pick = hash2(e.id, dir, 53), last = free.at(-1);
			if (last && down && pick < 0.3 && last[1] - last[0] > RULE.stall + RULE.aisle + 14) {
				const q = last[1] - RULE.aisle;
				own.push({ a: q - RULE.stall, b: last[1], kinds: ['access'], regs: [regOf({ kind: 'access', van: true })], van: true });
				b.aisles.push([q, last[1]]);
			} else if (last && down && pick < 0.6 && last[1] - last[0] > RULE.stall * 2 + 14) own.push({ a: last[1] - RULE.stall * 2, b: last[1], kinds: ['load'], regs: [regOf({ kind: 'load' })] });
			b.zones.push(...own);
			for (const [p, q] of cut([[lo, hi]], [...(bus ? [bus] : []), ...own.map((z) => [z.a, z.b])])) {
				if (!free.some((f) => Math.min(f[1], q) - Math.max(f[0], p) >= RULE.stall - 0.01)) continue;
				b.zones.push({ a: p, b: q, kinds: base ? ['clean', base.kind] : ['clean'], regs: [regOf(clean), ...(base ? [regOf(base)] : [])] });
			}
			// The end of the block where nobody may even stop, where the lights have drivers waiting beside it.
			if (ctl === 'signal' && Z.stop && ['main', 'core'].includes(e.cls)) b.zones.push({ a: hi, b: e.len - Z.stop, kinds: ['corner'], regs: [regOf({ kind: 'corner' })], ahead: true });

			for (const z of b.zones) { if (z.ahead) z.posts = [post(b, z.a + 0.6, 1, [face('corner', null, 'L')], 5)].filter(Boolean); else signs(b, z); }
			b.zones = b.zones.filter(posted);
			// ---- stalls, zone by zone
			for (const z of b.zones) {
				if (['bus', 'corner'].includes(z.kinds[0])) continue;
				for (const [p, q] of cut([[z.a, z.kinds[0] === 'access' ? z.b - RULE.aisle : z.b]], keepOut)) {
					const n = Math.floor((q - p + 0.01) / RULE.stall);
					for (let i = 0; i < n; i++) b.stalls.push({ a: p + i * RULE.stall, b: p + (i + 1) * RULE.stall, regs: z.regs, kind: z.kinds.at(-1), z });
				}
			}
			if (paid) {
				const mine = b.stalls.filter((q) => q.kind === 'meter');
				if (base.by === 'post') for (const q of mine) {
					for (const t of [0.7, 1.4, 2.1, 2.8]) { const v = S(q.b - t), u = add(e.path.at(v), mul(right(e.path.dir(v)), side * (width(e, v, side) + 0.45))); if (taken(u, 0.45)) continue; keep(u); q.meter = meters.push({ p: u, y: roadY(u) + KERB, f: mul(right(e.path.dir(v)), -side), e, s: v }) - 1; break; }
				} else for (const z of b.zones.filter((v) => v.kinds.includes('meter'))) {
					const n = Math.max(1, Math.round((z.b - z.a) / 45));
					for (let i = 0; i < n; i++) {
						const q = post(b, z.a + (z.b - z.a) * (i + 0.5) / n, 0, [face('pay', base)], 10);
						if (!q) continue;
						// The machine beside its sign, set back from the curb, its front to the sidewalk.
						const u = add(add(q.p, mul(q.h, 0.75)), mul(right(e.path.dir(q.s)), side * 0.1));
						keep(u);
						(z.pay ||= []).push(q);
						q.station = stations.push({ p: u, y: q.y, f: mul(right(e.path.dir(q.s)), side), e, s: q.s }) - 1;
					}
				}
			}
			blocks.push(b);
		}
	}
	return { regs, faces: [...faces.values()], posts, blocks, meters, stations, line: RULE.line, paint: 'white' };
}
/** What is left of some stretches once others are taken out. */
function cut(list, out) {
	for (const [p, q] of out) list = list.flatMap(([a, b]) => (q <= a || p >= b ? [[a, b]] : [[a, p], [q, b]].filter(([u, v]) => v - u > 0.01)));
	return list;
}

// ---------------------------------------------------------------- the check
const RED = ['R7-1', 'R7-2a', 'R7-4a', 'R7-6', 'R7-107'];
export function check(P) {
	const out = [], say = (level, rule, where, text) => out.push(level === 'house' ? { level: 'must', rule, text: `${where}: ${text}${HOUSE}` } : { level, rule, text: `${where}: ${text}` }), ft = (v) => (v / FT).toFixed(1);
	const at = (e) => `${e.name || 'a street'}${e.district ? ` (${e.district})` : ''}`;
	for (const f of P.faces) {
		const red = RED.includes(f.code), words = f.lines.map((l) => l[0]).join(' ');
		if (red !== (f.ink === 'red')) say('must', '2B.53', f.code, `${words} in ${f.ink}`);
		if (!red && f.ink !== 'green') say('must', '2B.53', f.code, `${words} in ${f.ink}`);
		if (Math.max(...f.lines.filter((l) => l[2] !== 'symbol').map((l) => l[1])) < 2) say('should', '2B.53', f.code, 'principal letters under 2 in');
		if (f.code === 'R7-8' && !f.lines.some((l) => l[0] === 'ISA')) say('must', '2B.53', f.code, 'no symbol of accessibility');
		if (f.code === 'R7-20' && !(f.lines.some((l) => l[0] === 'COIN') && f.arrow === 'D')) say('must', '2B.53', f.code, 'no hand with a coin over an arrow to the meter');
		// Restriction, then times, then days.
		const t = f.lines.findIndex((l) => /\d(AM|PM)|NOON/.test(l[0])), d = f.lines.findIndex((l) => /(MON|TUE|WED|THU|FRI|SAT|SUN)/.test(l[0]));
		if (t === 0 || (d >= 0 && d < t)) say('should', '2B.53', f.code, `${words} is in the wrong order`);
		if (f.bad?.length) say('should', '2B.53', f.code, `${f.bad.join(', ')} squeezed to fit`);
	}
	for (const q of P.posts) {
		const lean = Math.asin(Math.min(1, Math.abs(dot(q.f, q.h)))) * 180 / Math.PI, faces = q.hung.map((k) => k.face);
		for (const k of q.hung) if (k.up - k.face.h * IN / 2 < RULE.bottom - 0.004) say('must', '2A.15', at(q.e), `${k.face.code} hangs ${ft(k.up - k.face.h * IN / 2)} ft up`);
		if (dot(q.f, q.h) > -0.4) say('must', '2A.17', at(q.e), 'a parking sign does not face those who come along the curb');
		if (lean < 29.9 || lean > 45.1 || dot(q.f, q.h) > 0) say('house', '2B.54', at(q.e), `parking sign at ${lean.toFixed(0)} degrees to the traffic`);
		if (q.off - q.w / 2 < FT - 0.01) say('should', '2A.16', at(q.e), `parking sign ${ft(q.off - q.w / 2)} ft from the curb`);
		const g = faces.findIndex((f) => f.ink === 'green'), r = faces.findLastIndex((f) => f.ink === 'red');
		if (g >= 0 && r > g) say('should', '2B.53', at(q.e), 'a green sign over a red one');
		const v = faces.findIndex((f) => f.code === 'R7-8aP');
		if (v >= 0 && faces[v - 1]?.code !== 'R7-8') say('must', '2B.53', at(q.e), 'VAN ACCESSIBLE without the sign it goes under');
	}
	for (const b of P.blocks) {
		const w = `${at(b.e)}, side ${b.dir}`, F = b.e.ends[b.dir === 0 ? 0 : 1], Z = b.e.ends[b.dir === 0 ? 1 : 0], corner = (E) => (E.xw ? E.xw[1] : E.cut || 0);
		for (const z of b.zones) {
			const L = z.b - z.a, posts = z.posts || [];
			z.regs.forEach((i, n) => {
				const reg = P.regs[i], shown = posts.map((q) => ({ d: q.d, f: q.hung.map((k) => k.face).find((f) => f.kind === z.kinds[n]) })).filter((q) => q.f), what = `${z.kinds[n]} zone of ${L.toFixed(0)} m`;
				if (!shown.length) { say(z.kinds[n] === 'access' ? 'must' : 'house', '2B.53', w, `a ${what} without a sign`); return; }
				for (const q of shown) {
					const words = q.f.lines.map((l) => l[0]).join(' ');
					if (reg.from !== undefined && !words.includes(hours(reg))) say('must', '2B.53', w, `${q.f.code} does not say ${hours(reg)}`);
					if (days(reg) && !words.includes(days(reg))) say('must', '2B.53', w, `${q.f.code} does not say ${days(reg)}`);
					if (reg.limit && !words.includes(`${reg.limit / 60} HR`)) say('must', '2B.53', w, `${q.f.code} does not say ${reg.limit / 60} HR`);
					if (q.d < z.a - 0.01 || q.d > z.b + 0.01) say('house', '2B.54', w, `the sign of a ${what} stands outside it`);
				}
				shown.sort((p, q) => p.d - q.d);
				// The arrow at each end points into the zone; one in between points both ways.
				if (z.ahead) { if (shown[0].f.arrow !== 'L') say('house', '2B.53', w, `the arrow of a ${what} points away from the corner`); return; }
				if (L <= 16) { if (shown[0].f.arrow !== 'B') say('house', '2B.53', w, `one arrow for a ${what}`); return; }
				if (shown[0].f.arrow !== 'L' || shown[0].d > z.a + 7 || shown.at(-1).f.arrow !== 'R' || shown.at(-1).d < z.b - 7) say('house', '2B.53', w, `a ${what} does not show where it begins and ends`);
				if (shown.slice(1, -1).some((q) => q.f.arrow !== 'B')) say('house', '2B.53', w, `an arrow inside a ${what} says that it ends`);
				for (let k = 1; k < shown.length; k++) if (shown[k].d - shown[k - 1].d > RULE.between + 20) say('should', '2B.54', w, `${ft(shown[k].d - shown[k - 1].d)} ft without a sign`);
			});
			if (z.van && !z.posts?.some((q) => q.hung.some((k) => k.face.code === 'R7-8aP'))) say('must', '2B.53', w, 'a van space that does not say so');
			if (z.kinds.includes('meter') && P.regs[z.regs.at(-1)].by === 'station') {
				const reg = P.regs[z.regs.at(-1)];
				if (!z.pay?.length) say('should', '2B.53', w, 'a metered stretch without a pay station');
				for (const q of z.pay || []) if (!q.hung[0].face.lines.map((l) => l[0]).join(' ').includes(`${reg.limit / 60} HOUR`)) say('must', '2B.53', w, 'the sign at the meter does not say the limit');
			}
		}
		for (const q of b.stalls) {
			if (q.a < corner(F) + RULE.crosswalk - 0.02 || q.b > b.e.len - corner(Z) - RULE.crosswalk + 0.02) say('house', '3B.27', w, 'a stall under 20 ft from the crosswalk');
			if (Z.stop && b.controlled && q.b > b.e.len - Z.stop - RULE.stop + 0.02) say('house', '3B.27', w, 'a stall under 30 ft from the stop line');
			if (b.hydrants.some((d) => q.a < d + RULE.hydrant - 0.02 && q.b > d - RULE.hydrant + 0.02)) say('house', '3B.18', w, 'a stall under 10 ft from a hydrant');
			if (q.b - q.a < 20 * FT || q.b - q.a > 26 * FT) say('should', '3B.27', w, `a stall ${ft(q.b - q.a)} ft long`);
		}
	}
	if (P.paint !== 'white') say('must', '3B.27', 'every street', `stall lines in ${P.paint}`);
	if (P.line < 4 * IN - 1e-6 || P.line > 6 * IN + 1e-6) say('should', '3B.27', 'every street', `stall lines ${(P.line / IN).toFixed(1)} in wide`);
	return out;
}

// ---------------------------------------------------------------- what is built of it
/** The seated figure, in a square of 1 by 1 with y down: a head, strokes and the wheel. */
const stroke = (a, b, w) => { const d = sub(b, a), l = Math.hypot(...d) || 1, n = [-d[1] / l * w / 2, d[0] / l * w / 2]; return [add(a, n), add(b, n), sub(b, n), sub(a, n)]; };
const ISA = (() => {
	const W = 0.085, wheel = Array.from({ length: 15 }, (_, i) => { const a = (-160 - i * 15) * Math.PI / 180; return [0.45 + 0.24 * Math.cos(a), 0.64 + 0.24 * Math.sin(a)]; });
	return [Array.from({ length: 12 }, (_, i) => [0.4 + 0.075 * Math.cos(i * Math.PI / 6), 0.13 + 0.075 * Math.sin(i * Math.PI / 6)]),
		...[[[0.4, 0.23], [0.43, 0.53]], [[0.42, 0.36], [0.62, 0.36]], [[0.4, 0.53], [0.66, 0.53]], [[0.64, 0.52], [0.76, 0.8]], [[0.73, 0.8], [0.86, 0.75]]].map(([a, b]) => stroke(a, b, W)),
		...wheel.slice(1).map((p, i) => stroke(wheel[i], p, 0.06))];
})();

const STEP = 10;                        // metres along a street between two measures of its curb
/** Paint and instances. */
export function build(ctx, P) {
	const { band, put, centre, width, onRoad, chunkAt, cars, paint, KERB } = ctx, R = rng(977), n = { signs: 0, stalls: 0, cars: 0 };
	for (const b of P.blocks) {
		const { e, side, S } = b, K = (s) => width(e, s, side);
		const span = (d0, d1, i, o, mat = 'paint_white', up) => { const u = Math.min(S(d0), S(d1)), v = Math.max(S(d0), S(d1)); band(e, u, v, side > 0 ? i : (s) => -o(s), side > 0 ? o : (s) => -i(s), mat, up); };
		const curb = (d0, d1, mat) => { if (d1 - d0 > 0.3) span(d0, d1, (s) => K(s) + 0.02, (s) => K(s) + 0.14, mat, KERB + 0.013); };
		const inner = (s) => centre(e, s) + e.sec.n * e.sec.w, deep = e.bike?.kind === 'protected' ? PARK : e.sec.os;
		// How far the curb and the middle of each stall lie from the middle of the street, and how high the road is there, for
		// whoever puts a car there later.
		b.curb = [];
		for (let u = 0; u < e.len + STEP; u += STEP) { const s = Math.min(u, e.len); b.curb.push([K(s), onRoad(e, s, side * (K(s) - 1))[1]]); }
		for (const [p, q] of b.yellow) curb(p, q, 'paint_yellow');
		const ticks = new Set();
		for (const q of b.stalls) {
			n.stalls++;
			for (const d of [q.a, q.b]) { const key = d.toFixed(1); if (ticks.has(key)) continue; ticks.add(key); span(d - P.line / 2, d + P.line / 2, (s) => inner(s) + 0.3, (s) => inner(s) + deep - 0.1); }
			const mid = S((q.a + q.b) / 2), o = side * (inner(mid) + deep / 2);
			q.x = Math.abs(o);
			q.y = onRoad(e, mid, o)[1];
			if (q.kind === 'access') {
				curb(q.a, q.b, 'paint_blue');
				const at = (x, y) => onRoad(e, S((q.a + q.b) / 2 - (y - 0.5) * 1.4), o + side * (x - 0.5) * 1.4, 0.013), draw = (mat, l, up) => {
					const kit = chunkAt(e.path.at(mid)).kit.get(mat), v = l.map(([x, y]) => { const c = at(x, y); c[1] += up; return kit.vert(c, [0, 1, 0], [c[0], c[2]], [e.age, 0]); });
					const turn = l.reduce((t, c, i) => { const u = l[(i + 1) % l.length]; return t + c[0] * u[1] - u[0] * c[1]; }, 0) > 0;
					for (let i = 1; i < v.length - 1; i++) if (turn) kit.tri(v[0], v[i], v[i + 1]); else kit.tri(v[0], v[i + 1], v[i]);
				};
				draw('paint_blue', [[0, 0], [1, 0], [1, 1], [0, 1]], 0);
				for (const l of ISA) draw('paint_white', l, 0.004);
				continue;
			}
			// A car in it, most often downtown.
			if (R() >= (q.kind === 'load' ? 0.25 : e.district === 'downtown' ? 0.5 : 0.25)) { R(); R(); continue; }
			const v = onRoad(e, mid, o);
			put('car_' + R.pick(cars), [v[0], v[2]], v[1], mul(e.path.dir(mid), side), 1, R.pick(paint));
			q.car = true;
			n.cars++;
		}
		// Room for a ramp beside the place kept for it: white stripes, and nobody stands on them.
		for (const [p, q] of b.aisles) {
			curb(p, q, 'paint_blue');
			for (const d of [p + 0.05, q - 0.05]) span(d - P.line / 2, d + P.line / 2, (s) => inner(s) + 0.2, (s) => inner(s) + deep - 0.1);
			for (let d = p + 0.45; d < q - 0.3; d += 0.6) span(d, d + 0.12, (s) => inner(s) + 0.2, (s) => inner(s) + deep - 0.1);
		}
	}
	for (const q of P.posts) { put('park_post', q.p, q.y, q.f); for (const k of q.hung) { plate(chunkAt(q.p).kit, k.face, [q.p[0], q.y + k.up, q.p[1]], q.f); n.signs++; } }
	for (const m of P.meters) put('park_meter', m.p, m.y, m.f);
	for (const m of P.stations) put('park_station', m.p, m.y, m.f);
	return { ...n, posts: P.posts.length, faces: P.faces.length, meters: P.meters.length, stations: P.stations.length };
}

/** R7-20: a hand that puts a coin into a slot, and beside it how long one may stay, over an arrow to the meter. Inches. */
function coin(ink, f, font) {
	f.bad = [];
	const box = (a, b, c, d) => [[a, b], [c, b], [c, d], [a, d]], ring = (x, y, r) => Array.from({ length: 32 }, (_, i) => [x + r * Math.cos(i * Math.PI / 16), y + r * Math.sin(i * Math.PI / 16)]);
	/** A finger from a to b, round at both ends, with a white line round it where `rim` is given. */
	const finger = (a, b, r, rim = 0) => { for (const [k, to] of rim ? [[r + rim, 0], [r, 1]] : [[r, 1]]) { ink.fill([stroke(a, b, k * 2)], to); ink.fill([ring(...a, k)], to); ink.fill([ring(...b, k)], to); } };
	ink.fill([box(16.9, 0.35, 23.65, 17.65)]);
	ink.fill([box(17.5, 9.1, 23, 17)], 0);
	ink.fill([ring(5.3, 11.4, 3.35)]);
	// Three fingers behind, then the back of the hand, the gap over the thumb, and the thumb across the coin.
	for (const [a, b] of [[[11.6, 8.3], [13, 8.7]], [[10.6, 9], [11.8, 10.9]], [[9.2, 10.2], [9.9, 11.9]]]) finger(a, b, 0.75);
	ink.fill([box(3.3, 8.1, 8.3, 8.45)], 0);
	ink.fill([[[8.1, 1.7], [16.1, 1.7], [16.1, 6.6], [14.8, 8.1], [3.4, 8.1], [3.4, 6.4]]]);
	ink.fill([[[6, 7.9], [8.2, 5.6], [9.8, 5.6], [7.4, 8.1]]], 0);
	finger([9.7, 7.4], [6.5, 10.9], 1.25, 0.22);
	ink.fill([[[8.72, 6.65], [9.8, 5.6], [13.4, 8.1], [11.4, 8.1], [10.6, 8.7]]]);
	const [, [n, high], [word, small]] = f.lines;
	for (const [t, y, k] of [[n, 7, high], [word, 8.5, small]]) if (ink.text(font, t, 20.25, y, k, 5, 0) < 0.7) f.bad.push(t);
	ink.fill([[[19.6, 9.9], [20.9, 9.9], [20.9, 13], [22.3, 13], [20.25, 16.2], [18.2, 13], [19.6, 13]]]);
}
/** Lines of capitals from the top down, a symbol among them if there is one, and the arrow at the foot. */
function words(ink, blue, f, font) {
	const W = f.w, T = f.h, box = (a, b, c, d) => [[a, b], [c, b], [c, d], [a, d]];
	const arrow = f.arrow ? 1.9 : 0, sum = f.lines.reduce((t, l) => t + l[1], 0) + arrow, n = f.lines.length + (arrow ? 1 : 0), block = f.lines[0][2] === 'block';
	const gap = Math.min(1.3, (T - 1.4 - sum - (block ? 0.5 : 0)) / (n + (block ? 0 : 1)));
	if (gap < 0.25) throw new Error(`${f.name}: ${sum.toFixed(1)} in of lettering on ${T} in`);
	let v = block ? 0.7 : (T - sum - gap * (n - 1)) / 2;
	f.bad = [];
	for (const [t, high, how] of f.lines) {
		if (how === 'symbol') { blue.fill([box(W / 2 - high / 2, v, W / 2 + high / 2, v + high)]); for (const l of ISA) blue.fill([l.map(([a, b]) => [W / 2 + (a - 0.5) * high, v + b * high])], 0); v += high + gap; continue; }
		if (how === 'block') { ink.fill([box(0.35, 0.35, W - 0.35, v + high + 0.9)]); v += 0.35; }
		const k = ink.text(font, t, W / 2, v + high, high, W - 1.7, how === 'block' ? 0 : 1);
		if (k < 0.7) f.bad.push(t);
		v += high + gap + (how === 'block' ? 0.35 : 0);
	}
	if (arrow) {
		const m = v + arrow / 2, half = W / 2 - 1.8, head = 1.7, thin = 0.32;
		const L = f.arrow !== 'R', Q = f.arrow !== 'L', a = W / 2 - half, b = W / 2 + half;
		ink.fill([box(L ? a + head - 0.1 : a, m - thin, Q ? b - head + 0.1 : b, m + thin)]);
		if (L) ink.fill([[[a, m], [a + head, m - 0.95], [a + head, m + 0.95]]]);
		if (Q) ink.fill([[[b, m], [b - head, m - 0.95], [b - head, m + 0.95]]]);
	}
}
const PX = 128 / 12, WIDE = 1024;       // pixels to an inch, and across the picture
/** Draws every face into one picture, and says where each is: [u0, v0, u1, v1]. */
export function draw(P, font) {
	let x = 0, y = 16, row = 0;
	for (const f of [...P.faces].sort((a, b) => b.h - a.h || b.w - a.w)) {
		const w = Math.round(f.w * PX), h = Math.round(f.h * PX);
		if (x + w > WIDE) { x = 0; y += row; row = 0; }
		f.at = [x, y, w, h];
		x += w; row = Math.max(row, h);
	}
	const H = Math.max(64, Math.ceil((y + row) / 4) * 4), rgb = new Uint8Array(WIDE * H * 3).fill(150);
	const INK = { red: [178, 24, 34], green: [0, 98, 62] }, WHITE = [238, 238, 234], BLUE = [0, 68, 148];
	for (const f of P.faces) {
		const [x0, y0, w, h] = f.at, ink = new Sheet(w, h, PX), blue = new Sheet(w, h, PX), W = f.w, T = f.h, box = (a, b, c, d) => [[a, b], [c, b], [c, d], [a, d]];
		// The border, a little in from the edge.
		ink.fill([box(0.35, 0.35, W - 0.35, T - 0.35)]);
		ink.fill([box(0.7, 0.7, W - 0.7, T - 0.7)], 0);
		if (f.down) coin(ink, f, font); else words(ink, blue, f, font);
		for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
			const a = ink.v[j * w + i], c = blue.v[j * w + i], o = ((y0 + j) * WIDE + x0 + i) * 3;
			for (let k = 0; k < 3; k++) { const base = WHITE[k] + (INK[f.ink][k] - WHITE[k]) * a; rgb[o + k] = Math.round(base + (BLUE[k] - base) * c); }
		}
		f.uv = [x0 / WIDE, y0 / H, (x0 + w) / WIDE, (y0 + h) / H];
	}
	return { w: WIDE, h: H, rgb };
}
/** One plate, its middle at `c` and its front along f: a street's worth of them is one thing to draw. */
function plate(kit, f, c, d) {
	const s = kit.get('parking'), x = f.w * IN / 2, y = f.h * IN / 2, r = right(d), [u0, v0, u1, v1] = f.uv;
	const at = (i, j, z) => [c[0] + r[0] * i + d[0] * z, c[1] + j, c[2] + r[1] * i + d[1] * z];
	s.quad(at(x, y, 0.036), at(-x, y, 0.036), at(-x, -y, 0.036), at(x, -y, 0.036), [[u0, v0], [u1, v0], [u1, v1], [u0, v1]], [0, 0], [d[0], 0, d[1]]);
	s.quad(at(-x, y, 0.033), at(x, y, 0.033), at(x, -y, 0.033), at(-x, -y, 0.033), Array(4).fill([0.5, 0.002]), [0, 0], [-d[0], 0, -d[1]]);
}

/** parking.json: for each curb, from s to s, which rules hold; the stalls, the posts and what hangs on them. */
export function write(out, P, picture) {
	const names = P.faces.map((f) => f.name), sorted = (b, p, q) => [b.S(p), b.S(q)].sort((u, v) => u - v).map(r2), at = (q) => [r2(q.p[0]), r2(q.y), r2(q.p[1])];
	const index = new Map(P.posts.map((q, i) => [q, i]));
	const data = {
		step: STEP, regs: P.regs, faces: P.faces.map((f) => ({ name: f.name, code: f.code, kind: f.kind, arrow: f.arrow, says: f.lines.filter((l) => l[2] !== 'symbol').map((l) => l[0]) })),
		posts: P.posts.map((q) => ({ e: q.e.id, dir: q.dir, s: r2(q.s), p: at(q), f: q.f.map(r3), hung: q.hung.map((k) => [names.indexOf(k.face.name), r2(k.up)]) })),
		meters: P.meters.map(at), stations: P.stations.map(at),
		blocks: P.blocks.map((b) => ({
			e: b.e.id, dir: b.dir, zones: b.zones.map((z) => ({ s: sorted(b, z.a, z.b), regs: z.regs, posts: (z.posts || []).map((q) => index.get(q)) })),
			stalls: b.stalls.map((q) => { const v = { s: sorted(b, q.a, q.b), z: b.zones.indexOf(q.z), x: r2(q.x), y: r2(q.y) }; if (q.meter !== undefined) v.m = q.meter; if (q.car) v.car = 1; return v; }),
			curb: b.curb.map((q) => q.map(r2)), walks: [0, 1].filter((k) => b.e.ends[k].xw).map((k) => b.e.ends[k].xw.map((d) => r2(k ? b.e.len - d : d)).sort((u, v) => u - v)),
			drives: (b.e.drives || []).filter((q) => q.side === b.side).map((q) => [r2(q.s - q.hw), r2(q.s + q.hw)]),
			hydrants: b.hydrants.map((d) => r2(b.S(d))), yellow: b.yellow.filter(([p, q]) => q > p).map(([p, q]) => sorted(b, p, q)),
		})),
	};
	fs.writeFileSync(path.join(out, 'parking.json'), JSON.stringify(data));
	png(path.join(out, 'parking.png'), picture.w, picture.h, picture.rgb);
}
/** The letters, from the game's own fonts. */
export const font = () => openFont(path.resolve(import.meta.dirname, '../../game/fonts/BarlowSemiCondensed-SemiBold.ttf'));
