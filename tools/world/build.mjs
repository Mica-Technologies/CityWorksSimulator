// Builds a map into game/maps/<id>: `node tools/world/build.mjs [id] [seed]`. The map itself is
// described by tools/world/maps/<id>.mjs; this file and network.mjs work for any of them.
//   map.json            its name, rules and size, for the game's list of maps
//   chunks/<x>_<z>.bin  everything within a 200 m square, drawn near the player
//   far.bin             a light version of every square, for the distance
//   prefabs.bin         houses, trees and street furniture
//   world.json          the road network and every signal's design
//   regions.bin         how the lanes run, by the kilometer
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildNetwork, designSignal, older, width, centre, strip, rightLane, pocket, bound } from './network.mjs';
import { chooseLefts } from './lefts.mjs';
import { planLeads, postSigns } from './leads.mjs';
import { check as checkSignal, checkLead } from './mutcd.mjs';
import * as bikes from './bikes.mjs';
import { drawLoops } from './loops.mjs';
import { findYards, buildGrid, YARD } from './grid.mjs';
import { buried, layLoops } from './ugrid.mjs';
import { pavement, solidKind } from './kerbs.mjs';
import { clearway, instance, block, footprint, settle } from './clearway.mjs';
import { raisePiers } from './piers.mjs';
import { placeMailboxes } from './mailboxes.mjs';
import { wayOver } from './drawn.mjs';
import { layHigh, spreadYards } from './highline.mjs';
import { layTowers, checkTowers } from './towers.mjs';
import { dressPoles, clearWires } from './poles.mjs';
import { columns, COLUMNS } from './pole_prefabs.mjs';
import { buildWater } from './water.mjs';
import { findYard, layYard } from './containers.mjs';
import { layPurple } from './purple.mjs';
import { rng, noise, hash2, Path, add, sub, mul, dist, dot, lerp, clamp, norm, right, mix, smooth, cross, png } from './util.mjs';
import { Kit, Surface, pack, save } from './mesh.mjs';
import { prefabs, P as Shape } from './prefabs.mjs';
import { styleOf, strays } from './styles.mjs';
import { EQUIPMENT, outOf, writeSettings } from './settings.mjs';
import { survey, writeRadio } from './radio_map.mjs';
import { writeCell } from './cell_map.mjs';
import { planMetro } from './metro.mjs';
import * as buses from './transit.mjs';
import { Spill } from './spill.mjs';
import { writeRegions } from './regions.mjs';
import * as signing from './signs.mjs';
import * as schools from './schools.mjs';
import * as midblock from './midblock.mjs';
import { sight, girth, round, post, slab, check as hidden } from './sight.mjs';
import * as parking from './parking.mjs';
import * as names from './names.mjs';
import * as flashers from './beacons.mjs';
import * as stopping from './stop_lights.mjs';
import { line } from './line.mjs';
import { drawMedians, across } from './medians.mjs';
import { landmarks } from './landmarks.mjs';
import { planWaters } from './channels.mjs';
import { backLot, LANE } from './backlots.mjs';
import { planRiver } from './riverfront.mjs';
import { solarLights } from './solar_lights.mjs';

const t0 = Date.now(), log = (m) => console.log(`${((Date.now() - t0) / 1000).toFixed(1)}s  ${m}`);
const MAP = (await import(`./maps/${process.argv[2] || 'merrimack'}.mjs`)).default;
const seed = Number(process.argv.slice(3).find((a) => /^\d+$/.test(a)) || MAP.seed), R = rng(seed);
// A map without a river or a freeway keeps them out of reach.
const NONE = () => 1e6, HALF = MAP.half, districtAt = MAP.districtAt, hill = MAP.hill;
const riverX = MAP.river?.x || NONE, RIVER_HALF = MAP.river?.half || 0, fwy = line(MAP.freeway, HALF), rail = MAP.rail ? line(MAP.rail, HALF) : null, FWY_HALF = MAP.freeway?.half || 0;
const OUT = outOf(MAP.id);
// How things look, and what is built on the land: `landAt` may say more than `districtAt`, which the game knows (docs/maps.md).
const LOOK = styleOf(MAP.style), HOUSES = LOOK.homes, landAt = MAP.landAt || districtAt, damp = MAP.damp || (() => 0);
const CHUNK = 200, NC = (HALF * 2) / CHUNK, KERB = 0.15, WATER = MAP.river?.water;

const plan = MAP.makePlan(seed);
const net = buildNetwork({ ...plan, bikes: MAP.bikes, pack: MAP.pack, schools: MAP.schools });
// Beside a school every crosswalk of the junction may have to be yellow, and people walk slowly where a map says so.
for (const n of net.nodes) {
	n.school = (MAP.schools || []).some((q) => dist(q, n.p) < 130);
	n.slow = (MAP.slow || []).some((q) => dist(q, n.p) < 260);
	if (n.school && net.pack.schoolWalk) for (const l of n.legs) l.e.ends[l.end].paint = net.pack.schoolWalk;
}
log('room for buses: ' + net.swept.moved + ' stop lines set back, at most ' + net.swept.most.toFixed(1) + ' m; ' + net.swept.tight.size + ' turns too tight');
log(`${net.nodes.length} nodes, ${net.edges.length} streets, ${net.signals.length} signals`);

// ================================================================ the lie of the land
const STEP = 5, NG = (HALF * 2) / STEP + 1;
const gi = (x) => (x + HALF) / STEP;
const sample = (F, x, z) => {
	const a = clamp(gi(x), 0, NG - 1.001), b = clamp(gi(z), 0, NG - 1.001), i = Math.floor(a), j = Math.floor(b), u = a - i, v = b - j, k = j * NG + i;
	return (F[k] * (1 - u) + F[k + 1] * u) * (1 - v) + (F[k + NG] * (1 - u) + F[k + NG + 1] * u) * v;
};
const base = new Float32Array(NG * NG);
for (let j = 0; j < NG; j++) for (let i = 0; i < NG; i++) base[j * NG + i] = hill(i * STEP - HALF, j * STEP - HALF);

// Streets are cut level from side to side: near one, the ground takes the height of its middle.
const acc = new Float32Array(NG * NG), wsum = new Float32Array(NG * NG), most = new Float32Array(NG * NG), cover = new Uint8Array(NG * NG);
const splat = (p, y, full, fade, use) => {
	const r = full + fade, i0 = Math.max(0, Math.ceil(gi(p[0] - r))), i1 = Math.min(NG - 1, Math.floor(gi(p[0] + r))), j0 = Math.max(0, Math.ceil(gi(p[1] - r))), j1 = Math.min(NG - 1, Math.floor(gi(p[1] + r)));
	for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
		const d = Math.hypot(i * STEP - HALF - p[0], j * STEP - HALF - p[1]);
		if (d < r) use(j * NG + i, 1 - smooth(full, r, d), d, y);
	}
};
const reach = (e, s) => Math.max(width(e, s, 1), width(e, s, -1)) + e.sec.verge + e.sec.walk;
for (const e of net.edges) {
	if (e.cls === 'ramp') continue;
	for (const s of e.path.stations(0, e.len, 4)) {
		const p = e.path.at(s), y = hill(p[0], p[1]);
		splat(p, y, reach(e, s) + 5, 26, (k, w) => { const q = w * w * w; acc[k] += q * y; wsum[k] += q; if (w > most[k]) most[k] = w; });
	}
}
const HR = new Float32Array(NG * NG);
for (let k = 0; k < HR.length; k++) HR[k] = wsum[k] > 1e-6 ? lerp(base[k], acc[k] / wsum[k], most[k]) : base[k];
const roadY = (p) => sample(HR, p[0], p[1]);
// Channels, washes, ditches and a harbor: the land beside a wharf and a street that dips through a wash are leveled first.
const waters = MAP.waters ? planWaters(MAP.waters, { grid: { HALF, STEP, NG }, sample, HR, net, reach, log }) : null;

// The railroad: level with each street it crosses, and an easy grade between.
/** Finds what a track crosses and gives it its height. `start` is the height it comes away from another track at. */
function layTrack(rail, name, start = null) {
	const crossings = [];
	for (const e of net.edges) {
		if (e.cls === 'ramp') continue;
		const side = (s) => rail.off(e.path.at(s));
		for (let s = 2; s < e.len; s += 2) if (side(s - 2) < 0 !== side(s) < 0) {
			let a = s - 2, b = s;
			for (let k = 0; k < 20; k++) { const m = (a + b) / 2; if (side(a) * side(m) <= 0) b = m; else a = m; }
			const p = e.path.at(a), x = { e, s: a, p, y: roadY(p), at: rail.s(p) };
			// A line that ends on the map is passed by whoever goes beyond its end.
			if (rail.path && (x.at < 0 || x.at > rail.path.length || Math.abs(side(a)) > 0.5)) continue;
			if (e.rail) throw new Error(`${e.name} crosses two tracks between two corners`);
			e.rail = x;
			crossings.push(x);
		}
	}
	crossings.sort((a, b) => a.at - b.at);
	for (const x of crossings) if (Math.abs(dot(right(x.e.path.dir(x.s)), rail.way(x.at))) < 0.9) throw new Error(`the railroad crosses ${x.e.name} at too sharp an angle`);
	for (const x of crossings) splat(x.p, x.y, 14, 13, (k, w) => { HR[k] = lerp(HR[k], x.y, w); });
	const lie = (z) => { let t = 0; for (let k = -6; k <= 6; k++) t += roadY(rail.path ? rail.at(clamp(z + k * 40, rail.a, rail.b)) : [rail.at(z + k * 40)[0], clamp(z + k * 40, -HALF, HALF)]); return t / 13; };
	const knots = [], G = 0.012;
	const zs = [rail.a, ...crossings.map((x) => x.at), rail.b];
	for (let k = 0; k < zs.length; k++) {
		const y0 = k > 0 && k < zs.length - 1 ? crossings[k - 1].y : k ? null : start;
		knots.push([zs[k], y0]);
		if (k < zs.length - 1) knots.push([(zs[k] + zs[k + 1]) / 2, null]);
	}
	knots.forEach((q, k) => {
		if (q[1] !== null) return;
		let lo = -1e9, hi = 1e9;
		for (const x of crossings) { const g = Math.abs(x.at - q[0]) * G; lo = Math.max(lo, x.y - g); hi = Math.min(hi, x.y + g); }
		q[1] = clamp(lie(q[0]), Math.min(lo, hi), Math.max(lo, hi));
	});
	const railY = (z) => { let i = 0; while (i < knots.length - 2 && knots[i + 1][0] < z) i++; const [a, b] = [knots[i], knots[i + 1]]; return lerp(a[1], b[1], smooth(a[0], b[0], z)); };
	log(`${name}: ${crossings.length} crossings, ${crossings.map((x) => x.e.name).join(', ')}`);
	return { rail, railY, crossings };
}
const { railY, crossings } = rail ? layTrack(rail, 'railroad') : { railY: null, crossings: [] };
// Spurs come away from it to a wharf or a mill. Hardly a train runs there: signs guard their crossings, not lights.
const spurs = (MAP.spurs || []).map((q) => {
	const l = line(q, HALF), from = l.at(l.a), t = { ...layTrack(l, q.name, rail && Math.abs(rail.off(from)) < 12 ? railY(rail.s(from)) : null), name: q.name, cars: q.cars || [] };
	for (const x of t.crossings) x.passive = true;
	// What stands on it leaves the streets free, and room beside them to see along the track.
	const LONG = { flat: 18.6, boxcar: 17.4, hopper: 16.2, tank: 17 };
	for (const [s, ...kinds] of t.cars) {
		const end = s + kinds.reduce((n, k) => n + LONG[k] + 0.9, 0), x = t.crossings.find((c) => c.at > s - 25 && c.at < end + 25);
		if (x || end > l.b) throw new Error(`${q.name}: the cars at ${s} m reach ${x ? x.e.name : 'past the end'}, ${Math.round(x ? x.at : l.b)} m along`);
	}
	return t;
});
const tracks = [...(rail ? [{ rail, railY, crossings }] : []), ...spurs];
if (waters) for (const { rail: l } of tracks) for (let s = l.a; s < l.b; s += 5) if (waters.gap(l.at(s)) < 8) throw new Error(`a track runs into the water at ${l.at(s).map(Math.round)}`);

// The freeway runs in a cut, low enough for every street to cross above it.
const fz = [], fy = [];
for (let z = fwy.a; z < fwy.b + 20; z += 20) { const q = fwy.at(z); fz.push(z); fy.push(sample(HR, q[0], q[1]) - 7.6); }
for (let pass = 0; pass < 60; pass++) for (let i = 1; i < fy.length - 1; i++) fy[i] = Math.min(fy[i], (fy[i - 1] + fy[i] + fy[i + 1]) / 3 + 0.02);
const fwyY = (z) => { const t = clamp((z - fwy.a) / 20, 0, fy.length - 1.001), i = Math.floor(t); return lerp(fy[i], fy[i + 1], t - i); };

const HT = HR.slice();
for (let j = 0; j < NG; j++) for (let i = 0; i < NG; i++) {
	const x = i * STEP - HALF, z = j * STEP - HALF, k = j * NG + i;
	const [along, side] = fwy.place(x, z), f = Math.abs(side);
	if (f < 80) HT[k] = Math.min(HT[k], fwyY(along) - 0.3 + Math.max(0, f - FWY_HALF - 3) * 0.55);
	const d = Math.abs(x - riverX(z));
	if (d < RIVER_HALF + 40) HT[k] = Math.min(HT[k], lerp(MAP.river.bed, MAP.river.bank, smooth(RIVER_HALF - 22, RIVER_HALF + 14, d)));
}
waters?.carve(HT);
// Its bed is cut and filled like any other.
for (const { rail, railY } of tracks) for (let j = 0; j < NG; j++) {
	const z = j * STEP - HALF, all = !!rail.path, rx = all ? 0 : rail.at(z)[0];
	for (let i = all ? 0 : Math.max(0, Math.floor(gi(rx - 60))); i <= (all ? NG - 1 : Math.min(NG - 1, gi(rx + 60))); i++) {
		const [along, side] = rail.place(i * STEP - HALF, z);
		if (all && (Math.abs(side) > 62 || along < 0 || along > rail.path.length)) continue;
		const k = j * NG + i, y = railY(along) - 0.34, room = Math.max(0, Math.abs(side) - 5.5) * 0.5;
		HT[k] = clamp(HT[k], y - room, y + room);
	}
}
// Ramps climb from the freeway to the street on their own banks.
for (const e of net.edges) {
	if (e.cls !== 'ramp') continue;
	const up = e.ramp === 'off' ? e.len : 0, A = net.nodes[e.ramp === 'off' ? e.b : e.a].p;
	// Down there it follows the freeway, which has a grade of its own: at one height it would run along the shoulder on a bank or in a ditch.
	const y1 = roadY(A), low = e.path.stations(0, e.len, 4).map((s) => fwyY(fwy.s(e.path.at(s))) + 0.02), step = e.len / (low.length - 1);
	e.y = (s) => { const d = Math.abs(s - up), t = clamp(s / step, 0, low.length - 1.001), i = Math.floor(t); return lerp(y1, lerp(low[i], low[i + 1], t - i), smooth(26, e.len - 60, d)); };
	// From the top down, so that what lies lower has the last word and the bank of the part above does not bury it.
	// On a line through (`path`) the bank is gentler: aslant of the ground's grid a steep one comes out in teeth.
	const from = e.path.stations(0, e.len, 4);
	if (up) from.reverse();
	for (const s of from) {
		if (Math.abs(s - up) < 20) continue;
		const p = e.path.at(s), y = e.y(s);
		splat(p, y, 7.5, fwy.path ? 26 : 12, (k, w) => { if (Math.abs(fwy.off([k % NG * STEP - HALF, Math.floor(k / NG) * STEP - HALF])) > FWY_HALF + 1) HT[k] = lerp(HT[k], y - 0.12, w); });
	}
}
// Buildings that can be gone into stand on lots of their own: beside a level street that runs east and west,
// so that their plans need no turning. The ground is made flat there and the lot is kept clear.
const premises = [];
const PLANS = path.join(path.dirname(fileURLToPath(import.meta.url)), '../../game/data/life/sites');
// Every street, as points with how far it reaches to each side, sorted into 100 m squares.
const near = new Map();
if (MAP.premises?.length) for (const q of net.edges) for (const u of q.path.stations(0, q.len, 6)) { const t = q.path.at(u), k = `${Math.floor(t[0] / 100)},${Math.floor(t[1] / 100)}`; if (!near.has(k)) near.set(k, []); near.get(k).push([q, t[0], t[1], reach(q, u) + 6]); }
const streetIn = (e, x, z, hw, hd) => {
	for (let i = Math.floor((x - hw - 40) / 100); i <= Math.floor((x + hw + 40) / 100); i++) for (let j = Math.floor((z - hd - 40) / 100); j <= Math.floor((z + hd + 40) / 100); j++)
		for (const [q, a, b, r] of near.get(`${i},${j}`) || []) if (q !== e && Math.abs(a - x) < hw + r && Math.abs(b - z) < hd + r) return true;
	return false;
};
for (const want of MAP.premises || []) {
	const drawn = JSON.parse(fs.readFileSync(path.join(PLANS, `${want.plan}.json`), 'utf8')), W = drawn.site[2], D = drawn.site[3];
	const drives = drawn.drives || [[W / 2, 3.2]], north = drawn.front === 'n';
	let best = null;
	for (const e of net.edges) {
		if (e.cls === 'ramp' || e.rural || e.rail || !(e.sec.walk > 0) || e.oneWalk || !want.districts.includes(e.district)) continue;
		const lo = (e.ends[0].cut || 0) + 14, hi = e.len - (e.ends[1].cut || 0) - 14;
		for (let s = lo + W / 2; s < hi - W / 2; s += 4) {
			const p = e.path.at(s), d = e.path.dir(s);
			if (dist(p, want.near) > 2600 || (best && dist(p, want.near) / 200 > best.cost) || Math.abs(d[1]) > 0.025 || Math.abs(e.path.dir(s - W / 2)[1]) > 0.04 || Math.abs(e.path.dir(s + W / 2)[1]) > 0.04) continue;
			// A plan that faces south has its lot north of the street, with its south edge behind the sidewalk. One that faces
			// north lies across the street from there.
			const side = (right(d)[1] < 0) !== north ? 1 : -1, back = Math.max(width(e, s - W / 2, side), width(e, s, side), width(e, s + W / 2, side)) + e.sec.verge + e.sec.walk + 0.45;
			const ys = [-W / 2, -W / 4, 0, W / 4, W / 2].map((k) => roadY(e.path.at(s + k))), fall = Math.max(...ys) - Math.min(...ys);
			if (fall > 0.34 + Math.max(0, W - 45) * 0.004) continue;
			const x = p[0] - W / 2, z = north ? p[1] + back : p[1] - back - D, mid = [p[0], z + D / 2];
			if (premises.some((q) => x < q.origin[0] + q.size[0] + 26 && x + W > q.origin[0] - 26 && z < q.origin[2] + q.size[1] + 26 && z + D > q.origin[2] - 26)) continue;
			if (want.apart && premises.some((q) => q.plan === want.plan && dist(mid, [q.origin[0], q.origin[2]]) < want.apart)) continue;
			// Nothing else may be near: another street, the railroad, water, or a slope to dig into.
			if (streetIn(e, mid[0], mid[1], W / 2, D / 2)) continue;
			if (Math.abs(fwy.off(mid)) < 130 || Math.abs(mid[0] - riverX(mid[1])) < RIVER_HALF + 80 || (rail && Math.abs(rail.off(mid)) < 90) || (waters && waters.gap(mid) < Math.hypot(W, D) / 2)) continue;
			let dig = 0;
			for (const a of [0, 0.5, 1]) for (const b of [0, 0.5]) dig = Math.max(dig, Math.abs(sample(HT, x + a * W, z + b * D) - ys[2]));
			const cost = dist(p, want.near) / 200 + fall * 8 + dig * 1.5;
			if (!best || cost < best.cost) best = { cost, e, s, side, x, z, back, y: Math.max(...ys) + KERB + 0.06 };
		}
	}
	if (!best) { if (want.optional) { log(`no lot for ${want.name}`); continue; } throw new Error(`no lot for ${want.id}`); }
	const { e, s, side, x, z, back, y } = best, cx = x + W / 2, cz = z + D / 2;
	const i0 = Math.floor(gi(x - 25)), i1 = Math.ceil(gi(x + W + 25)), j0 = Math.floor(gi(z - 25)), j1 = Math.ceil(gi(z + D + 25));
	for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
		const k = j * NG + i, a = Math.abs(i * STEP - HALF - cx) - W / 2, b = Math.abs(j * STEP - HALF - cz) - D / 2, out = Math.max(a, b);
		HT[k] = lerp(HT[k], out < -2 ? y - 0.35 : y - 0.1, 1 - smooth(5, 20, out));
	}
	const box = [1e9, 1e9, -1e9, -1e9, 0];
	for (const q of drawn.roofs) { box[0] = Math.min(box[0], q.rect[0]); box[1] = Math.min(box[1], q.rect[1]); box[2] = Math.max(box[2], q.rect[2]); box[3] = Math.max(box[3], q.rect[3]); box[4] = Math.max(box[4], q.y); }
	premises.push({ id: want.id, plan: want.plan, trade: drawn.base?.trade, name: want.name, origin: [x, y, z], size: [W, D], drives: drives.map(([c, hw]) => [s + (c - W / 2) * Math.sign(e.path.dir(s)[0]), hw]), north, box, e, side, back, at: s, address: `${want.number} ${e.name}` });
	log(`${want.name}: ${want.number} ${e.name}, ${e.district}, at ${cx.toFixed(0)}, ${cz.toFixed(0)}`);
}
// The zone of each school, along its street. A map may have one for a school that nobody has built (`zones`).
const zones = [...premises.filter((p) => /school/.test(p.plan)).map((p) => ({ id: p.id, name: p.name, e: p.e, a: p.at - p.size[0] / 2, b: p.at + p.size[0] / 2 })), ...(MAP.zones || []).map((q) => {
	const e = net.edges.filter((k) => k.name === q.street).sort((p, k) => dist(p.path.at(p.len / 2), q.near) - dist(k.path.at(k.len / 2), q.near))[0], s = e.path.stations(0, e.len, 2).sort((p, k) => dist(e.path.at(p), q.near) - dist(e.path.at(k), q.near))[0];
	return { id: q.id, name: q.name, e, a: s - q.long / 2, b: s + q.long / 2 };
})].map((site) => schools.zoneOf(net, net.pack, site));
for (const z of zones) {
	for (const n of z.beside) { n.school = true; if (net.pack.schoolWalk) for (const l of n.legs) l.e.ends[l.end].paint = net.pack.schoolWalk; }
	const n = z.crossing?.n;
	if (n && z.kind !== 'plain' && !n.legs.some((l) => l.e.ends[l.end].xw)) throw new Error(`no crosswalk where children cross to ${z.name}: give the map \`schools: [[${n.p.map(Math.round)}]]\``);
}
// Under a pavement the ground is out of sight.
for (const e of net.edges) for (const s of e.path.stations(0, e.len, 3)) {
	const p = e.path.at(s);
	if (e.cls === 'ramp' && Math.abs(fwy.off(p)) < FWY_HALF) continue;
	splat(p, 0, Math.max(1, (e.oneway ? 5 : reach(e, s)) - 0.6), 0.01, (k, w) => { if (w > 0.5) cover[k] = 1; });
}
for (const n of net.nodes) if (n.ctl === 'bulb') splat(n.p, 0, 12.5, 0.01, (k, w) => { if (w > 0.5) cover[k] = 1; });
// And in the corners between two streets, up to the walk's far edge and no farther: what is sunk beyond it is a hole in the lawn.
for (const n of net.nodes) if (n.ctl !== 'gate') for (const c of n.corners || []) {
	if (!c.centre) { splat(n.p, 0, 3, 0.01, (k, w) => { if (w > 0.5) cover[k] = 1; }); continue; }
	const l = n.legs[c.i], m = n.legs[c.j], W = 0.15 + (l.e.sec.verge + l.e.sec.walk + m.e.sec.verge + m.e.sec.walk) / 2;
	const quad = [n.p, add(c.centre, mul(right(l.d), -c.r)), c.centre, add(c.centre, mul(right(m.d), c.r))], turn = quad.map((q, i) => cross(sub(quad[(i + 1) % 4], q), sub(quad[(i + 2) % 4], q)));
	if (!turn.every((v) => v > 0) && !turn.every((v) => v < 0)) continue;
	splat(mul(add(n.p, c.centre), 0.5), 0, dist(n.p, c.centre) / 2 + 1, 0.01, (k) => {
		const p = [k % NG * STEP - HALF, Math.floor(k / NG) * STEP - HALF];
		if (dist(p, c.centre) > c.r - W + 0.4 && quad.every((q, i) => cross(sub(quad[(i + 1) % 4], q), sub(p, q)) * turn[0] > 0)) cover[k] = 1;
	});
}
// What is laid or put on a lot lies on the land as it is, which by the railroad or a large building is not that of the street.
// The banks of the river, before anything is laid on them (riverfront.mjs).
const banks = planRiver({ MAP, net, width, HALF, STEP, NG, HT, sample });
const land0 = HT.slice(), lieY = (p) => sample(land0, p[0], p[1]);
for (let k = 0; k < HT.length; k++) if (cover[k] && Math.abs(HT[k] - HR[k]) < 0.6) HT[k] -= 0.45;
const landY = (x, z) => sample(HT, x, z);
log('terrain');
// Where a ramp runs beside the freeway the ground is the freeway's, and may stand over it: down there, and nowhere else.
const onRamps = function* () { for (const e of net.edges) if (e.cls === 'ramp') for (const s of e.path.stations(0, e.len, 2)) for (const o of [-3.4, -1.7, 0, 1.7, 3.4]) { const p = e.path.offset(s, o); yield [e, s, p, landY(...p) - e.y(s)]; } };
for (const [, , p, over] of onRamps()) if (over > -0.03) {
	const i = Math.floor((p[0] + HALF) / STEP), j = Math.floor((p[1] + HALF) / STEP);
	for (const k of [j * NG + i, j * NG + i + 1, (j + 1) * NG + i, (j + 1) * NG + i + 1]) HT[k] -= over + 0.05;
}
// Nor may the bank of a ramp lie on the freeway's shoulder.
if (MAP.freeway) for (let s = fwy.a; s < fwy.b; s += 2) for (let o = -18.6; o < 18.7; o += 1.86) {
	const p = fwy.at(s, o), over = landY(...p) - fwyY(s);
	if (over < -0.03 || Math.abs(p[0]) > HALF - STEP || Math.abs(p[1]) > HALF - STEP) continue;
	// Each corner of the ground's grid by its share, so that what lies beside the shoulder hardly moves.
	const x = (p[0] + HALF) / STEP, z = (p[1] + HALF) / STEP, i = Math.floor(x), j = Math.floor(z), u = x - i, v = z - j, w = [(1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v], all = w.reduce((t, q) => t + q * q, 0);
	[j * NG + i, j * NG + i + 1, (j + 1) * NG + i, (j + 1) * NG + i + 1].forEach((k, n) => { HT[k] -= (over + 0.05) * w[n] / all; });
}
for (const [e, s, , over] of onRamps()) if (over > 0) throw new Error(`${e.name}: the ground is ${over.toFixed(2)} m over the ramp, ${s.toFixed(0)} m along it`);

// ================================================================ chunks
const chunks = new Map();
const chunkAt = (p) => {
	const i = clamp(Math.floor((p[0] + HALF) / CHUNK), 0, NC - 1), j = clamp(Math.floor((p[1] + HALF) / CHUNK), 0, NC - 1), key = `${i}_${j}`;
	let c = chunks.get(key);
	if (!c) { c = { i, j, kit: new Kit(), inst: {}, faces: [], boxes: [], labels: [], far: new Kit() }; chunks.set(key, c); }
	return c;
};
for (let j = 0; j < NC; j++) for (let i = 0; i < NC; i++) chunkAt([i * CHUNK - HALF + 1, j * CHUNK - HALF + 1]);
const solid = (c, a, b, d) => c.faces.push(...a, ...b, ...d);
/** An instance facing along `front` (its -Z). */
/** What stands somewhere for good, for the check against the kerb lines. */
const stood = [];
/** A parked car stands on its four wheels: `lie` is the height of what is under it. Its columns are put in place of the level ones. */
const onWheels = (m, p, f, lie, sink) => {
	const r = right(f), up = (d, l) => clamp((lie(add(p, mul(d, l))) - lie(add(p, mul(d, -l)))) / (2 * l), -0.3, 0.3);
	const F = norm3([f[0], up(f, 1.35), f[1]]), a = up(r, 0.8), k = r[0] * F[0] + a * F[1] + r[1] * F[2], X = norm3([r[0] - k * F[0], a - k * F[1], r[1] - k * F[2]]);
	// Over a bend in the ground its middle comes down as far as its wheels do.
	if (sink) m[7] += [[1.35, 0.8], [1.35, -0.8], [-1.35, 0.8], [-1.35, -0.8]].reduce((h, [l, o]) => h + lie(add(add(p, mul(f, l)), mul(r, o))), 0) / 4 - lie(p);
	const Y = [X[1] * F[2] - X[2] * F[1], X[2] * F[0] - X[0] * F[2], X[0] * F[1] - X[1] * F[0]];
	for (let i = 0; i < 3; i++) [m[i * 4], m[i * 4 + 1], m[i * 4 + 2]] = [X[i], Y[i], -F[i]];
	return m;
};
const put = (name, p, y, front, scale = 1, color = [1, 1, 1], alpha = 1, lie = roadY, lean = null) => {
	if (solidKind(name)) stood.push([name, p]);
	const c = chunkAt(p), [fx, fz2] = front, s = Array.isArray(scale) ? scale : [scale, scale, scale];
	// Columns: x = right of the front, y up, z = back.
	const rx = -fz2, rz = fx;
	const m = [rx * s[0], 0, -fx * s[2], p[0], 0, s[1], 0, y, rz * s[0], 0, -fz2 * s[2], p[1], color[0], color[1], color[2], alpha];
	// How far the foot is off, for something that does not stand plumb: it is where it belongs at 11 m.
	if (lean) { m[1] = lean[0] / 11; m[3] -= lean[0]; m[9] = lean[1] / 11; m[11] -= lean[1]; }
	(c.inst[name] ||= []).push(...(/^(car_|container)/.test(name) ? onWheels(m, p, front, lie, name.startsWith('car_')) : m));
};

// ================================================================ road surfaces
const V3 = (p, y) => [p[0], y, p[1]];
const UPN = [0, 1, 0];
const strips = { count: 0 };
/** 0 on a level crossing, 1 away from it. */
const nearRail = (e, s, a, b) => e.rail ? smooth(a, b, Math.abs(s - e.rail.s)) : 1;
/** Stations along an edge with everything the strips and markings need. */
for (const e of net.edges) {
	const A = e.ends[0], B = e.ends[1], marks = new Set([A.cut || 0, e.len - (B.cut || 0)]);
	const lo = A.cut || 0, hi = e.len - (B.cut || 0);
	for (const [E, at] of [[A, (d) => d], [B, (d) => e.len - d]]) {
		if (E.xw) for (const d of [E.xw[0] - 0.8, E.xw[0] + 0.45, E.xw[1] - 0.45, E.xw[1] + 0.8]) marks.add(at(d));
		if (E.L) { marks.add(at((E.cut || 0) + E.L)); marks.add(at((E.cut || 0) + E.L + E.T)); }
	}
	if (e.rail) for (const d of [-14, -9, -4, 0, 4, 9, 14]) marks.add(e.rail.s + d);
	for (const s of e.path.stations(lo, hi, 6.5)) marks.add(s);
	let ss = [...marks].filter((s) => s >= lo - 1e-6 && s <= hi + 1e-6).sort((a, b) => a - b);
	ss = ss.filter((s, i) => i === 0 || s - ss[i - 1] > 0.05);
	e.age = clamp(hash2(e.name.length, e.name.charCodeAt(0) * 7 + e.name.charCodeAt(2), 3) * 0.9 + hash2(e.id, 5, 1) * 0.15, 0.03, 1);
	e.st = ss.map((s) => {
		const p = e.path.at(s), r = right(e.path.dir(s)), hr = width(e, s, 1), hl = width(e, s, -1);
		const yy = (o) => e.y ? e.y(s) : roadY(add(p, mul(r, o)));
		return { s, p, r, hr, hl, yr: yy(hr), yl: yy(-hl), yc: yy(0) + 0.014 * Math.min(hr, hl) * nearRail(e, s, 4, 14) };
	});
}
const stAt = (e, s) => {
	const S = e.st;
	let i = 0;
	while (i < S.length - 2 && S[i + 1].s < s) i++;
	const a = S[i], b = S[i + 1] || a, t = b === a ? 0 : clamp((s - a.s) / (b.s - a.s), 0, 1);
	return { p: mix(a.p, b.p, t), r: [lerp(a.r[0], b.r[0], t), lerp(a.r[1], b.r[1], t)], hr: lerp(a.hr, b.hr, t), hl: lerp(a.hl, b.hl, t), yr: lerp(a.yr, b.yr, t), yl: lerp(a.yl, b.yl, t), yc: lerp(a.yc, b.yc, t) };
};
/** A point on the pavement as it is drawn, `o` to the right of the centre line. */
const onRoad = (e, s, o, up = 0) => {
	const q = stAt(e, s);
	const y = o >= 0 ? lerp(q.yc, q.yr, clamp(o / q.hr, 0, 1)) : lerp(q.yc, q.yl, clamp(-o / q.hl, 0, 1));
	return V3(add(q.p, mul(q.r, o)), y + up);
};
/** A painted band between offsets a(s) and b(s), split where the pavement bends. Lines end where people cross in the middle of a block. */
const band = (e, s0, s1, a, b, mat, up, age) => {
	const x = e.crosses?.find((q) => s1 > q.s - q.wide / 2 - 0.3 && s0 < q.s + q.wide / 2 + 0.3);
	if (!x) return bandOver(e, s0, s1, a, b, mat, up, age);
	if (s0 < x.s - x.wide / 2 - 0.3) bandOver(e, s0, x.s - x.wide / 2 - 0.3, a, b, mat, up, age);
	if (s1 > x.s + x.wide / 2 + 0.3) band(e, x.s + x.wide / 2 + 0.3, s1, a, b, mat, up, age);
};
const bandOver = (e, s0, s1, a, b, mat = 'paint_white', up = 0.012, age = e.age) => {
	if (s1 - s0 < 0.05) return;
	const fa = typeof a === 'function' ? a : () => a, fb = typeof b === 'function' ? b : () => b;
	const cuts = [s0, ...e.st.map((q) => q.s).filter((s) => s > s0 + 0.02 && s < s1 - 0.02), s1];
	for (let i = 0; i < cuts.length - 1; i++) {
		const u = cuts[i], v = cuts[i + 1];
		const S = chunkAt(e.path.at((u + v) / 2)).kit.get(mat);
		// The crown splits a band that crosses the middle.
		const rows = (fa(u) < -0.05 && fb(u) > 0.05) ? [[fa, () => 0], [() => 0, fb]] : [[fa, fb]];
		for (const [g, h] of rows) {
			const c = [onRoad(e, u, g(u), up), onRoad(e, u, h(u), up), onRoad(e, v, h(v), up), onRoad(e, v, g(v), up)];
			S.quad(c[0], c[3], c[2], c[1], c.map((q) => [q[0], q[2]]).filter(Boolean).map((q, k, all) => all[[0, 3, 2, 1][k]]), [age, 0], UPN);
		}
	}
};

const drops = new Map();   // kerbs lowered at driveways: edge -> [side, from, to]
banks?.drops(drops);
const kerbH = (e, s, side) => {
	let h = KERB;
	const dip = (a, b) => { h = Math.min(h, KERB * clamp(Math.max(a - s, s - b) / 1.1, 0, 1) + 0.006); };
	for (const [E, at] of [[e.ends[0], (d) => d], [e.ends[1], (d) => e.len - d]]) if (E.xw) { const a = at(E.xw[0] + 0.45), b = at(E.xw[1] - 0.45); dip(Math.min(a, b), Math.max(a, b)); }
	for (const [sd, a, b] of drops.get(e.id) || []) if (sd === side) dip(a, b);
	if (e.rail) dip(e.rail.s - 3, e.rail.s + 3);
	return h;
};
const vergeAt = (e, s) => {
	// Near a corner the whole width is paved.
	const d = Math.min(s - (e.ends[0].xw ? e.ends[0].xw[1] + 1.4 : e.ends[0].cut || 0), e.len - s - (e.ends[1].xw ? e.ends[1].xw[1] + 1.4 : e.ends[1].cut || 0));
	return d > 0.01;
};

// -------------------------------------------------------------- lots come first: driveways lower the kerb
const OS = 2.5, NO = (HALF * 2) / OS, occ = new Uint8Array(NO * NO);
const oi = (v) => Math.floor((v + HALF) / OS);
const mark = (p, r, v = 1) => { for (let j = oi(p[1] - r); j <= oi(p[1] + r); j++) for (let i = oi(p[0] - r); i <= oi(p[0] + r); i++) if (i >= 0 && j >= 0 && i < NO && j < NO && Math.hypot((i + 0.5) * OS - HALF - p[0], (j + 0.5) * OS - HALF - p[1]) < r + 0.8) occ[j * NO + i] = v; };
for (const e of net.edges) for (const s of e.path.stations(0, e.len, 2.5)) {
	const p = e.path.at(s), r = right(e.path.dir(s));
	const w = (e.oneway ? 5.5 : reach(e, s)) + 0.4;
	for (let o = -w; o <= w; o += 2) mark(add(p, mul(r, o)), 1.2);
}
if (rail) for (let z = rail.a; z < rail.b; z += 4) for (let o = -28; o <= 11; o += 3) mark(rail.at(z, o), 2.5);
for (const { rail: l } of spurs) for (let s = l.a; s < l.b; s += 3) for (let o = -6; o <= 6; o += 3) mark(l.at(s, o), 2.5);
for (const n of net.nodes) mark(n.p, n.ctl === 'bulb' ? 14.5 : Math.max(4, ...n.legs.map((l) => l.cut || 0)) + 2);
if (!fwy.none) for (let z = fwy.a; z < fwy.b; z += 4) for (let o = -FWY_HALF - 16; o <= FWY_HALF + 16; o += 4) mark(fwy.at(z, o), 3);
for (let z = -HALF; z < HALF; z += 4) { for (let o = -RIVER_HALF - 14; o <= RIVER_HALF + 14; o += 4) mark([riverX(z) + o, z], 3); }
if (waters) for (const p of waters.taken(3)) mark(p, 2);
// Land a map wants left empty, such as the middle of a loop ramp.
for (const q of MAP.clear || []) mark(q.at, q.r);

/** Whether a rectangle (middle, facing, half width, half depth) is clear; takes it when asked. */
const lot = (m, f, hw, hd, take = false, v = 2) => {
	const r = right(f);
	for (let a = -hw; a <= hw + 0.01; a += Math.min(2, hw / 2)) for (let b = -hd; b <= hd + 0.01; b += Math.min(2, hd / 2)) {
		const p = add(add(m, mul(r, a)), mul(f, b)), i = oi(p[0]), j = oi(p[1]);
		if (i < 0 || j < 0 || i >= NO || j >= NO) return false;
		if (take) occ[j * NO + i] = v; else if (occ[j * NO + i]) return false;
	}
	return true;
};
for (const p of premises) lot([p.origin[0] + p.size[0] / 2, p.origin[2] + p.size[1] / 2], [0, 1], p.size[0] / 2 + 1.5, p.size[1] / 2 + 1.5, true);
// The transfer station is built by the game on a lot found by tools/dpw/lots.mjs: nothing else may stand there.
const DPW = path.join(PLANS, '../../dpw', `${MAP.id}.json`);
if (fs.existsSync(DPW)) {
	const { at, out } = JSON.parse(fs.readFileSync(DPW, 'utf8')).transfer, m = add([at[0], at[2]], mul(out, 8.5 + 32)), f = mul(out, -1);
	if (!lot(m, f, 21, 30)) throw new Error('something stands on the lot of the transfer station: find another with tools/dpw/lots.mjs');
	lot(m, f, 24, 32, true);
}
// The big lines across the open land, before anything is built or grows there.
const towers = layTowers({ cfg: MAP.power?.towers, half: HALF, net, lot, roadY, log, solid: (p, y, w, h, d, f) => chunkAt(p).boxes.push(p[0], y, p[1], w, h, d, Math.atan2(-f[0], -f[1])) });
// Nobody builds under them either. Plants may grow there: `free` gives it back before those come.
const under = [];
for (const [a, b, r] of towers?.strips || []) {
	const d = sub(b, a), L = dot(d, d);
	for (let j = oi(Math.min(a[1], b[1]) - r); j <= oi(Math.max(a[1], b[1]) + r); j++) for (let i = oi(Math.min(a[0], b[0]) - r); i <= oi(Math.max(a[0], b[0]) + r); i++) {
		if (i < 0 || j < 0 || i >= NO || j >= NO || occ[j * NO + i]) continue;
		const p = [(i + 0.5) * OS - HALF, (j + 0.5) * OS - HALF], t = clamp(dot(sub(p, a), d) / L, 0, 1);
		if (dist(p, add(a, mul(d, t))) < r) { occ[j * NO + i] = 3; under.push(j * NO + i); }
	}
}
if (MAP.lefts) {
	const chosen = chooseLefts(net, roadY, MAP.lefts.protected, { rail: MAP.rail?.x, arrows: MAP.lefts.arrows });
	if (process.argv.includes('--lefts')) for (const a of chosen) console.log(`    ${a.on ? 'protected ' : 'permissive'} ${a.district.padEnd(10)} ${String(a.points).padStart(3)}  ${a.name}: ${a.why.map((w) => w[1]).join('; ') || 'nothing speaks for it'}`);
}
const signals = net.signals.map((n) => designSignal(n, net, roadY, R, EQUIPMENT[MAP.equipment]));
// A few old ones among the hardware of the Southwest. Each stands where the map says, or the build stops: the manual is not bent for one.
for (const [name, how, eye] of MAP.older || []) {
	const i = signals.findIndex((s) => s.name === name), it = i < 0 ? null : older(net.signals[i], net, roadY, signals[i], how, eye);
	if (!it) throw new Error(`${name} can't have its signals on ${how === 'wire' ? 'one wire' : 'posts'}: take another place`);
	signals[i] = it;
}
if (MAP.older) log(`old signals: ${MAP.older.map(([name, how]) => `${name} (${how})`).join(', ')}`);
{
	const kinds = signals.map((s) => s.approaches.filter((a) => a.leftPhase).map((a) => a.left)).filter((l) => l.length), on = kinds.filter((l) => l.every((k) => k === 'protected'));
	log(`left turns: ${on.length} of ${kinds.length} signals with a phase for them protected only (${(on.length / (kinds.length || 1) * 100).toFixed(0)}%)`);
}
// A mast in a median stands on it: that is as high as the higher edge of the road beside it, and a kerb more.
for (const s of signals) for (const p of s.poles) if (p.median) {
	const { e, s: at } = p.median;
	p.p[1] = Math.round((Math.max(...across(e, at).map((o) => onRoad(e, at, o)[1])) + KERB) * 100) / 100;
	delete p.median;
}
// By a bank, the ground under a mast or a cabinet comes up to its foot, or its foundation stands in the air.
for (const s of signals) for (const p of [...s.poles.filter((q) => q.kind === 'mast').map((q) => q.p), s.cabinet.p, ...(s.cabinet.service ? [s.cabinet.service] : [])]) {
	const foot = p[1] - 0.2, at = [p[0], p[2]];
	if (landY(...at) > foot - 0.1 || roadY(at) - lieY(at) > 1.4) continue;
	splat(at, 0, 4, 3, (k, w) => { if (!cover[k] && HT[k] < foot) HT[k] = lerp(HT[k], foot, w); });
}
for (const [e, s, , over] of onRamps()) if (over > 0) throw new Error(`${e.name}: the bank under a signal is ${over.toFixed(2)} m over the ramp, ${s.toFixed(0)} m along it`);
bikes.ramps(net, drops);
{
	// Every approach is checked against the MUTCD. A broken Standard stops the build.
	const found = signals.flatMap((s) => { const m = s.mutcd; delete s.mutcd; return m; });
	const count = {};
	for (const f of found) count[`${f.level} ${f.rule}`] = (count[`${f.level} ${f.rule}`] || 0) + 1;
	log(`MUTCD: ${signals.reduce((a, s) => a + s.approaches.length, 0)} approaches checked ${JSON.stringify(count)}`);
	const shown = {};
	for (const f of found) if (f.level === 'must' || (shown[f.rule] = (shown[f.rule] || 0) + 1) <= 6 || process.argv.includes('--all')) console.log('   ', f.level, f.rule, f.text);
	// Before anything is written: the map that is there stays as it was.
	if (found.some((f) => f.level === 'must')) process.exit(2);
}
for (const s of signals) { mark([s.cabinet.p[0], s.cabinet.p[2]], 2.2); if (s.cabinet.service) mark([s.cabinet.service[0], s.cabinet.service[2]], 1.2); for (const p of s.poles) mark([p.p[0], p.p[2]], 1.5); }
const metro = MAP.metro ? planMetro({ M: MAP.metro, net, roadY, landY, HT, NG, HALF, lot, mark, width, railY, KERB, log }) : null;

const SIDING = LOOK.siding;
const buildings = [];
/**
 * The middle of a tall roof, and the way to it from the stairs at the front, is where a radio or phone site may stand
 * (site_art.gd, cell_art.gd). Moves a piece of plant to the side of it or behind it. False when there is no room.
 */
const beside = (at, w, hw, hd, others) => {
	const d = w * 0.7, hit = ([a, b]) => (a + w > -4.8 && a - w < 6 && b + d > -7.2 && b - d < 4.5) || (a + w > -4.8 && a - w < -2 && b + d > 0);
	if (!hit(at)) return true;
	const left = [-5 - w, at[1]], right_ = [6.2 + w, at[1]], back = [at[0], -7.4 - d];
	for (const q of at[0] < 0.6 ? [left, right_, back] : [right_, left, back]) {
		if (Math.abs(q[0]) + w > hw - 0.6 || Math.abs(q[1]) + d > hd - 0.6 || hit(q) || others.some(([a, b, v]) => Math.abs(a - q[0]) < v + w && Math.abs(b - q[1]) < (v + w) * 0.7)) continue;
		[at[0], at[1]] = q;
		return true;
	}
	return false;
};
/**
 * A building as walls for the facade shader. Wall uv: metres along and up; uv2: style and height.
 * Styles: 0 brick downtown, 1 stone, 2 glass office, 3 mill, 4 shop strip, 5 warehouse, 6 big store. Of the Southwest: 7 plaster
 * with shops below, 8 strip mall, 9 concrete panels, 10 large plastered store, 11 plaster with balconies, 12 hotel tower, 13 parking decks, 14 motel.
 */
const building = (m, f, hw, hd, h, style, opts = {}) => {
	const r = right(f), c = chunkAt(m);
	const corner = (a, b) => add(add(m, mul(r, a)), mul(f, b));
	const pts = [corner(-hw, hd), corner(hw, hd), corner(hw, -hd), corner(-hw, -hd)];
	const ys = pts.map((p) => landY(p[0], p[1])), top = Math.max(...pts.map(roadY)) + 0.12, low = Math.min(...ys) - 0.6;
	const key = opts.key !== undefined ? Math.floor(opts.key * 97) / 100 : Math.floor(R() * 97) / 100, st = style + key;
	for (const [kit, far] of [[c.kit, false], [c.far, true]]) {
		const S = kit.get('facade');
		for (let i = 0; i < 4; i++) {
			const a = pts[(i + 1) % 4], b = pts[i], L = dist(a, b), n = [[f[0], 0, f[1]], [r[0], 0, r[1]], [-f[0], 0, -f[1]], [-r[0], 0, -r[1]]][i];
			// The front keeps its shopfront; the sides and back are plainer (negative along).
			const off = i === 0 ? 0 : 1000 * i;
			S.quad(V3(a, top + h), V3(b, top + h), V3(b, low), V3(a, low), [[off, h], [off + L, h], [off + L, low - top], [off, low - top]], [st, h], n);
		}
		const roof = kit.get('flat'), col = LOOK.roof(style);
		roof.quad(V3(pts[0], top + h - 0.5), V3(pts[1], top + h - 0.5), V3(pts[2], top + h - 0.5), V3(pts[3], top + h - 0.5), Array(4).fill([col[0], col[1]]), [col[2], 0.95], UPN);
		if (!far) for (let i = 0; i < 4; i++) {
			const a = pts[i], b = pts[(i + 1) % 4], n = [[-f[0], 0, -f[1]], [-r[0], 0, -r[1]], [f[0], 0, f[1]], [r[0], 0, r[1]]][i];
			roof.quad(V3(a, top + h), V3(b, top + h), V3(b, top + h - 0.5), V3(a, top + h - 0.5), Array(4).fill([col[0], col[1]]), [col[2], 0.95], n);
		}
	}
	// Plant on the roof.
	const plant = [];
	if (h > 8 || style >= 4) for (let k = 0; k < clamp((hw * hd) / 60, 1, 6); k++) {
		const at = [R.range(-0.7, 0.7) * hw, R.range(-0.7, 0.7) * hd], w = R.range(0.8, 1.7), high = R.range(0.9, 1.7), y = top + h - 0.5;
		if (h > 30 && hw > 6 && hd > 6 && !beside(at, w, hw, hd, plant)) continue;
		plant.push([...at, w]);
		const q = corner(...at), kit = new Kit();
		kit.box([-w, 0, -w * 0.7], [w, high, w * 0.7], [0.45, 0.46, 0.46], 0.6, 'u');
		stamp(c.kit, kit, q, y, f);
	}
	c.boxes.push(m[0], (top + h + low) / 2, m[1], hw, (top + h - low) / 2, hd, Math.atan2(-f[0], -f[1]));
	buildings.push({ p: m, h, style, name: opts.name, f, hw, hd, d: districtAt(m) });
	if (opts.name) {
		const q = corner(0, hd + 0.12);
		c.labels.push({ k: 'shop', t: opts.name, p: [q[0], top + (opts.sign || 3.7), q[1]].map(r2), f: f.map(r3), w: r2(hw * 1.5), c: R.int(0, 7) });
	}
	return top;
};
const r2 = (v) => Math.round(v * 100) / 100, r3 = (v) => Math.round(v * 1000) / 1000;
function stamp(kit, from, p, y, front) {
	const [fx, fzz] = front, rx = -fzz, rz = fx;
	for (const [mat, s] of Object.entries(from.s)) {
		const S = kit.get(mat), b = S.count;
		for (let k = 0; k < s.count; k++) {
			const v = s.v.slice(k * 10, k * 10 + 10);
			S.v.push(p[0] + v[0] * rx - v[2] * fx, y + v[1], p[1] + v[0] * rz - v[2] * fzz, v[3] * rx - v[5] * fx, v[4], v[3] * rz - v[5] * fzz, v[6], v[7], v[8], v[9]);
		}
		for (const i of s.i) S.i.push(i + b);
	}
}
/** A side of a way or of a bank, from its edge `a`-`b` down to `c`, `d` below; seen from where `out` points. */
const flank = (chunk, mat, u2, a, b, c, d, out, n = norm3([out[0], 0.4, out[1]])) => {
	const w = cross(sub([b[0], b[2]], [a[0], a[2]]), out) > 0 ? [a, b, c, d] : [b, a, d, c];
	chunk.kit.get(mat).quad(w[0], w[1], w[2], w[3], w.map((v) => [v[0] + v[2], v[1]]), u2, n);
	solid(chunk, w[0], w[1], w[2]); solid(chunk, w[0], w[2], w[3]);
};
/** Grass beside a way that climbs above the ground: from its edge down and outward. */
const bank = (chunk, a, b, out) => { const foot = (v) => [v[0] + out[0] * 0.8, Math.min(v[1] - 0.05, landY(v[0] + out[0] * 0.8, v[2] + out[1] * 0.8) - 0.05), v[2] + out[1] * 0.8]; flank(chunk, 'grass', LOOK.verge({ name: 'way in' }, landAt([a[0], a[2]])), a, b, foot(b), foot(a), out); };
/** A paved patch on the ground (a car park or a driveway), as a grid that follows the land. */
const patch = (m, f, hw, hd, mat, up, age = 0.5, y = lieY, more = 1) => {
	const r = right(f), c = chunkAt(m), S = c.kit.get(mat), spot = (u, v) => add(add(m, mul(r, (u * 2 - 1) * hw)), mul(f, (1 - v * 2) * hd));
	let na = Math.ceil(hw * 2 / 6), nb = Math.ceil(hd * 2 / 6);
	// Where the land bends it is laid in smaller pieces, or what is parked on it is sunk.
	const bent = () => { for (let i = 0; i < na; i++) for (let j = 0; j < nb; j++) if (Math.abs(y(spot((i + 0.5) / na, (j + 0.5) / nb)) - (y(spot(i / na, j / nb)) + y(spot((i + 1) / na, (j + 1) / nb))) / 2) > 0.05) return true; return false; };
	if (bent()) { na *= 2; nb *= 2; }
	const at = (i, j) => { const p = spot(i / na, j / nb); return V3(p, y(p) + up); };
	for (let i = 0; i < na; i++) for (let j = 0; j < nb; j++) {
		const q = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)];
		S.quad(q[0], q[1], q[2], q[3], q.map((v) => [v[0], v[2]]), [age, more], UPN);
		solid(c, q[0], q[1], q[2]); solid(c, q[0], q[2], q[3]);
	}
};
const CARS = ['sedan', 'suv', 'pickup', 'sedan', 'suv', 'van'];
const PAINT = [[0.72, 0.72, 0.7], [0.78, 0.78, 0.76], [0.7, 0.7, 0.69], [0.018, 0.018, 0.021], [0.022, 0.023, 0.026], [0.014, 0.014, 0.016], [0.12, 0.125, 0.13], [0.07, 0.075, 0.08], [0.17, 0.175, 0.18], [0.4, 0.41, 0.42], [0.46, 0.47, 0.48], [0.2, 0.012, 0.014], [0.13, 0.01, 0.012], [0.018, 0.04, 0.115], [0.03, 0.075, 0.17], [0.014, 0.034, 0.024], [0.25, 0.21, 0.155], [0.1, 0.045, 0.022]];
const car = (p, f, y = lieY) => put('car_' + R.pick(CARS), p, y(p) + 0.03, f, 1, R.pick(PAINT), 1, y);
const carPark = (m, f, hw, hd) => {
	// Rows of stalls across the depth with aisles between; bays 2.7 m, rows 5.4 m, aisles 7 m.
	if (!lot(m, f, hw, hd)) return false;
	lot(m, f, hw, hd, true);
	patch(m, f, hw, hd, 'asphalt', 0.03, R.range(0.3, 0.9));
	const r = right(f), S = chunkAt(m).kit.get('paint_white');
	for (let b = hd - 6; b - 5.4 > -hd; b -= 12.4) for (let a = -hw + 2; a <= hw - 2; a += 2.7) {
		const p = add(add(m, mul(r, a)), mul(f, b)), q = add(p, mul(f, -5.2));
		const k = [add(p, mul(r, -0.05)), add(p, mul(r, 0.05)), add(q, mul(r, 0.05)), add(q, mul(r, -0.05))].map((w) => V3(w, lieY(w) + 0.05));
		S.quad(k[0], k[1], k[2], k[3], null, [0.6, 0], UPN);
		if (a + 2.7 <= hw - 2 && R() < 0.42) car(add(add(p, mul(r, 1.35)), mul(f, -2.7)), R() < 0.8 ? mul(f, -1) : f);
	}
	return true;
};

const SHOPS = MAP.shops || LOOK.shops, BIG = MAP.big || LOOK.big, trees = LOOK.trees;
/** How far a front from s on, `long` wide, has to stand back where the street grows wider before it: it began half a meter behind the sidewalk. */
const setBack = (e, s, side, long) => Math.max(0, Math.max(...[0.25, 0.5, 0.75, 1].map((t) => width(e, clamp(s + long * t, 0, e.len), side))) - width(e, s, side) - 0.55);
/** Whether a crossing in the middle of a block has to be seen here: nothing grows there. */
let atWalk = () => false;
const tree = (p, kinds, y = landY(p[0], p[1])) => { const s = R.range(0.72, 1.18), g = R.range(0.8, 1.15), a = R() * 6.28, kind = R.pick(kinds), size = [s, s * R.range(0.9, 1.12), s], tint = [g * R.range(0.9, 1.15), g, g * 0.9]; if (atWalk(p)) return; put(kind, p, y - 0.05, [Math.cos(a), Math.sin(a)], size, tint); (chunkAt(p).far.trees ||= []).push([...p, y, s, kind]); };

if (MAP.resorts || MAP.footbridges || net.nodes.some((n) => n.portal)) landmarks({ MAP, net, width, roadY, chunkAt, stamp, lot, building, driveway, solid, car, R, log, KERB, landY, walls: LOOK.resort });

const houses = [], dumpsters = [], walls = [];
/** Where a house asked for a mailbox. It gets it at the very end; until then what is put up keeps clear of that place. */
const mail = [];
const order = { main: 0, core: 1, major: 2, minor: 3, side: 4, industrial: 5, collector: 6, local: 7, alley: 8, ramp: 9 };
/**
 * Whether a drive `hw` to each side of `s` leaves `room` at both ends of the street, past the line where cars stop: the STOP and
 * ONE WAY signs stand there, and they come before any drive.
 */
const clearOfSigns = (e, s, hw, room) => [0, 1].every((end) => (end ? e.len - s : s) - hw > (e.ends[end].stop || e.ends[end].cut || 0) + room);
// What a style of its own has to work with: see styles/southwest.mjs.
let streets;                // the streets without their junctions, which are not laid out yet while the lots are
const lend = {
	/** Whether a place is on a street, which may be wider there than where the lot began, or another one that passes. */
	paved: (p) => (streets ||= pavement({ edges: net.edges, nodes: [] }))(p).in > 0,
	R, lot, put, building, carPark, patch, clearOfSigns,
	/** No drive is laid where a sign has to stand. A lot asks `clearOfSigns` first, so that it does not end up without one. */
	driveway: (e, s, side, hw, ...more) => clearOfSigns(e, s, hw, 1) && driveway(e, s, side, hw, ...more),
	/** The lane to the dumpster behind a row of shops, where the map asks for one: `x` is the lane's middle along the lot, `deep` the back of the shops. */
	backLot: ({ e, s, side, at, out, walk }, x, deep, name) => {
		const lane = MAP.trash?.malls && clearOfSigns(e, s + x, LANE + 0.2, 6) && backLot({ lot, patch, driveway, chunkAt, roadY, stamp }, { e, s, side, at, out, x, deep, walk, name });
		if (lane) dumpsters.push(lane);
		return !!lane;
	},
	car, stamp, chunkAt, roadY, landY, lieY, houses, walls, mail, width, KERB, damp, land: landAt,
	/** How far off the water is; under 0 in it. */
	water: (p) => (waters ? waters.gap(p) : Math.abs(p[0] - riverX(p[1])) - RIVER_HALF),
	/** `level` is how much the size may vary: rows of palms are planted alike. */
	tree: (p, kinds, y, level = 0.2) => { const s = R.range(1 - level, 1 + level), g = R.range(0.85, 1.12), a = R() * 6.28, kind = R.pick(kinds), at = y ?? landY(...p), tone = LOOK.tones[kind] || [1, 1, 1]; if (atWalk(p)) return; put(kind, p, at - 0.05, [Math.cos(a), Math.sin(a)], s, tone.map((v) => v * g)); (chunkAt(p).far.trees ||= []).push([...p, at, s, kind]); },
	/** Something solid, `f` along its front. */
	box: (m, y, f, hw, hh, hd) => chunkAt(m).boxes.push(m[0], y, m[1], hw, hh, hd, Math.atan2(-f[0], -f[1])),
	/** Shapes added to a building, about the middle of its foot; `far` for those that also show from far away. */
	dress: (m, f, y, shape, far = false) => { const kit = new Shape(), c = chunkAt(m); shape(kit); stamp(c.kit, kit, m, y, f); if (far) { const plain = new Shape(); plain.far = true; shape(plain); stamp(c.far, plain, m, y, f); } },
	/** Words on a wall: x to the right of its middle, y above the sea, z before it. `h` makes them large, and lit by themselves. */
	sign: (t, m, f, x, y, z, w, more = {}) => { const q = add(add(m, mul(right(f), x)), mul(f, z)); chunkAt(m).labels.push({ k: 'shop', t, p: [q[0], y, q[1]].map(r2), f: f.map(r3), w: r2(w), c: R.int(0, 7), ...more }); },
};
for (const e of net.edges.slice().sort((a, b) => order[a.cls] - order[b.cls])) {
	if (e.cls === 'ramp' || e.cls === 'alley') continue;
	const D = e.district;
	for (const side of [1, -1]) {
		const start = (e.ends[0].cut || 0) + 5, stop = e.len - (e.ends[1].cut || 0) - 5;
		if (LOOK.lots) { LOOK.lots(lend, e, side, start, stop); continue; }
		let s = start + 1;
		while (s < stop) {
			const p = e.path.at(clamp(s, 0, e.len)), d = e.path.dir(s), out = mul(right(d), side), f = mul(out, -1);
			const back = (o) => width(e, s, side) + e.sec.verge + e.sec.walk + o;
			const at = (o, along = 0) => add(add(p, mul(out, back(o))), mul(d, along));
			const strip0 = ['major', 'minor'].includes(e.cls) && D !== 'downtown' && D !== 'mill';
			if (D === 'downtown' || (D === 'mill' && (e.cls === 'main' || e.cls === 'core'))) {
				const hw = R.range(6.5, 13), hd = R.range(9, 14), m = at(hd + 0.6, hw);
				if (s + hw * 2 < stop + 6 && lot(m, f, hw - 0.3, hd - 0.5)) {
					lot(m, f, hw, hd, true);
					const close = 1 - smooth(120, 900, Math.hypot(m[0] - 250, m[1]));
					const floors = Math.max(2, Math.round(R.range(2, 4.4) + close * R.range(0, 5) + (R() < 0.08 * close * 2 ? R.range(4, 9) : 0)));
					const style = floors > 7 ? R.pick([1, 2, 2]) : R.pick([0, 0, 0, 1]);
					building(add(m, mul(out, setBack(e, s, side, hw * 2))), f, hw, hd, floors * 3.5 + 1.2, style, { name: R() < 0.72 ? R.pick(SHOPS) : null });
					s += hw * 2 + (R() < 0.1 ? 4 : 0.02);
				} else s += 4;
			} else if (D === 'mill') {
				const hw = R.range(24, 42), hd = 9.5, m = at(hd + 5, hw);
				if (lot(m, f, hw, hd)) { lot(m, f, hw, hd, true); building(m, f, hw, hd, R.pick([4, 5, 5]) * 3.9 + 1, 3); carPark(at(hd * 2 + 18, hw), f, hw * 0.8, 9); s += hw * 2 + 14; } else s += 8;
			} else if (strip0 && D !== 'rural' && ['suburb', 'urban', 'retail', 'office', 'industrial'].includes(D)) {
				const large = D === 'retail' || (D === 'industrial' && R() < 0.6) || D === 'office';
				const hw = large ? R.range(24, 42) : R.range(8, 17), hd = large ? R.range(16, 26) : R.range(6.5, 10), front = large ? 42 : 19;
				const m = at(front + hd, hw);
				if (lot(m, f, hw, hd) && s + hw * 2 < stop) {
					lot(m, f, hw, hd, true);
					const style = D === 'office' ? 2 : D === 'industrial' ? 5 : large ? 6 : 4;
					const high = style === 2 ? R.int(2, 5) * 3.8 : large ? R.range(7, 9.5) : 4.8, shop = style === 5 ? null : large ? (style === 2 ? null : R.pick(BIG)) : R.pick(SHOPS);
					building(m, f, hw, hd, high, style, { name: shop, sign: large ? 5.6 : 3.75 });
					if (carPark(at(front / 2 - 0.4, hw), f, hw + 2, front / 2 - 1.6)) driveway(e, s + hw, side, 3.6, back(0) + 2.4, 'asphalt');
					const lane = MAP.trash?.malls && shop && backLot({ lot, patch, driveway, chunkAt, roadY, stamp }, { e, s, side, at, out, x: hw * 2 + 5.4, deep: front + hd * 2, walk: back(0), name: shop });
					if (lane) { dumpsters.push(lane); s += 9; }
					s += hw * 2 + R.range(8, 18);
				} else s += 6;
			} else if (D === 'industrial' || D === 'office' || D === 'retail') {
				const hw = R.range(20, 34), hd = R.range(14, 24), m = at(16 + hd, hw);
				if (lot(m, f, hw, hd)) { lot(m, f, hw, hd, true); building(m, f, hw, hd, D === 'office' ? R.int(2, 4) * 3.8 : R.range(6.5, 10), D === 'office' ? 2 : 5); carPark(at(7, hw), f, hw, 6); driveway(e, s + hw, side, 3.8, back(0) + 1.4, 'asphalt'); s += hw * 2 + R.range(14, 30); } else s += 9;
			} else {
				const urban = D === 'urban';
				if (D === 'rural' && R() > 0.28) { s += R.range(20, 60); continue; }
				const kind = urban ? R.pick(['house_triple_a', 'house_triple_b', 'house_colonial_b', 'house_cape_a', 'house_triple_a']) : R.pick(['house_cape_a', 'house_cape_b', 'house_colonial_a', 'house_colonial_b', 'house_colonial_c', 'house_ranch_a', 'house_ranch_b']);
				const [hw, hd, shift] = HOUSES[kind], set = urban ? 4.2 : D === 'rural' ? 22 : R.range(8.5, 11.5);
				// The model's own right is the street's left as seen from the house.
				const drive = 3.0, m = at(set + hd, hw + drive / 2 + 1);
				if (lot(m, f, hw + 0.4, hd)) {
					lot(m, f, hw + 0.4, hd, true);
					const c = add(m, mul(right(f), -shift)), y = Math.max(...[[-1, -1], [1, 1], [1, -1], [-1, 1]].map(([a, b]) => roadY(add(add(m, mul(right(f), a * hw)), mul(f, b * hd))))) + 0.02;
					put(kind, c, y, f, 1, R.pick(SIDING));
					houses.push({ p: c, a: add(add(m, mul(f, hd - (kind.includes('triple') ? 0.2 : 0.4))), mul(right(f), hw * 0.55)), y: y + (kind.includes('triple') ? 8.6 : kind.includes('colonial') ? 5.3 : 3.0) });
					const ch = chunkAt(m);
					ch.boxes.push(m[0], y + 3, m[1], hw - 0.4, 4.6, hd - 1.2, Math.atan2(-f[0], -f[1]));
					houseFar(ch.far, m, f, hw - 0.8, hd - 1.4, y, kind);
					// The drive runs beside the house, or up to the garage.
					const ds = s + (hw * 2 + drive / 2 + 1.6);
					if (ds < stop + 2) {
						const L = urban ? set + hd * 1.2 : set + 2.5, dm = add(add(e.path.at(ds), mul(out, back(L / 2))), [0, 0]);
						if (lot(dm, f, drive / 2 - 0.3, L / 2 - 1)) {
							patch(dm, f, drive / 2, L / 2, 'asphalt', 0.045, R.range(0.35, 1));
							lot(dm, f, drive / 2, L / 2, true);
							driveway(e, ds, side, drive / 2 + 0.3, back(0) + 0.3, 'concrete');
							if (R() < 0.62) car(add(dm, mul(f, R.range(-1, 0.5))), R() < 0.7 ? mul(f, -1) : f);
						}
					}
					if (!urban) {
						for (let k = 0; k < 5; k++) { const q = add(add(m, mul(right(f), R.range(-0.85, 0.85) * hw)), mul(f, hd + 0.3)); put('bush', q, roadY(q) - 0.05, [1, 0], R.range(0.6, 1.1), [0.8, 0.9, 0.75]); }
						if (R() < 0.5) {
							// Behind the kerb, also where there is no verge, and round the end of a dead end.
							// By the street itself, which may have bent by the far end of the house.
							const ms = clamp(Math.min(s + hw * 2 + 0.3, stop), 0, e.len);
							let q = e.path.offset(ms, side * (width(e, ms, side) + Math.max(0.35, e.sec.verge - 0.5)));
							for (const n of [net.nodes[e.a], net.nodes[e.b]]) if (n.ctl === 'bulb' && dist(q, n.p) < 11.8) q = add(n.p, mul(norm(sub(q, n.p)), 11.8));
							put('mailbox', q, roadY(q) + (e.rural ? 0 : KERB), f);
							mail.push({ e, side, s: ms, from: s, to: Math.min(ms + drive + 4, stop), p: q, y: (p) => roadY(p) + (e.rural ? 0 : KERB) });
						}
						for (let k = 0; k < 4; k++) { const q = add(add(m, mul(right(f), R.range(-1.2, 1.2) * hw)), mul(f, -hd - R.range(5, 17))); if (lot(q, f, 1.5, 1.5)) tree(q, trees.wood); }
						if (R() < 0.6) { const q = add(add(m, mul(right(f), R.range(-1, 1) * hw)), mul(f, hd + R.range(3, 6))); if (lot(q, f, 1.2, 1.2)) tree(q, trees.street); }
					}
					s += hw * 2 + drive + (urban ? 2.6 : D === 'rural' ? R.range(30, 90) : R.range(4, 9));
				} else s += 5;
			}
		}
	}
}
if (LOOK.inside) LOOK.inside(lend, net.edges, HALF);
// Downtown fills up: smaller buildings in the gaps along the street, then parking behind them.
for (const e of net.edges) {
	if (!['downtown', 'mill'].includes(e.district) || e.cls === 'ramp') continue;
	for (const side of [1, -1]) for (let s = (e.ends[0].cut || 0) + 3; s < e.len - (e.ends[1].cut || 0) - 3; s += 3) {
		const p = e.path.at(s), d = e.path.dir(s), out = mul(right(d), side), f = mul(out, -1), back = width(e, s, side) + e.sec.verge + e.sec.walk;
		for (const [hw, hd] of [[8, 9], [5.5, 7], [4, 6]]) {
			const m = add(add(p, mul(out, back + hd + 0.6)), mul(d, hw));
			if (s + hw * 2 > e.len - (e.ends[1].cut || 0) + 4 || !lot(m, f, hw - 0.3, hd - 0.4)) continue;
			lot(m, f, hw, hd, true);
			building(add(m, mul(out, setBack(e, s, side, hw * 2))), f, hw, hd, Math.min(R.int(1, 4), landAt(m) === 'highway' ? 1 : 4) * 3.5 + 1.2, R.pick(LOOK.fill), { name: R() < 0.7 ? R.pick(SHOPS) : null });
			s += hw * 2;
			break;
		}
	}
}
for (const e of net.edges) {
	if (!['downtown', 'mill'].includes(e.district) || e.cls === 'ramp') continue;
	for (const side of [1, -1]) for (let s = 12; s < e.len - 12; s += 9) for (const o of [38, 52]) {
		const f = mul(right(e.path.dir(s)), -side), m = e.path.offset(s, side * (width(e, s, side) + o));
		for (const [hw, hd] of [[22, 15.5], [14, 9.3], [9, 9.3]]) if (carPark(m, f, hw, hd)) break;
	}
}
for (const q of premises) {
	// The way in: over the kerb, then a short slope up to the lot. From far off the building is a plain box.
	for (const [s, hw] of q.drives) {
		driveway(q.e, s, q.side, hw, q.back, 'asphalt');
		const p = q.e.path.at(s), c = chunkAt(p), at = (px, z, y) => V3([px, z], y), x0 = p[0] - hw, x1 = p[0] + hw, low = roadY(p) + KERB + 0.06, up = q.origin[1] - 0.005;
		const z1 = q.north ? q.origin[2] : q.origin[2] + q.size[1];
		const a = q.north ? [at(x0, z1 - 0.6, low), at(x1, z1 - 0.6, low), at(x1, z1 + 3, up), at(x0, z1 + 3, up)] : [at(x0, z1 - 3, up), at(x1, z1 - 3, up), at(x1, z1 + 0.6, low), at(x0, z1 + 0.6, low)];
		c.kit.get('asphalt').quad(a[0], a[1], a[2], a[3], a.map((v) => [v[0], v[2]]), [0.6, 0], UPN);
		solid(c, a[0], a[1], a[2]); solid(c, a[0], a[2], a[3]);
		bank(c, a[0], a[3], [-1, 0]);
		bank(c, a[1], a[2], [1, 0]);
	}
	const [x0, z0, x1, z1, h] = q.box, m = [q.origin[0] + (x0 + x1) / 2, q.origin[2] + (z0 + z1) / 2];
	houseBox(chunkAt(m).far, m, (x1 - x0) / 2 + 0.15, (z1 - z0) / 2 + 0.15, q.origin[1], h + 0.7);
}
// The power company's substations, on lots that are still free.
const yards = findYards({ net, want: MAP.substations?.apart ? spreadYards(net, MAP.substations) : MAP.substations || [{ id: 'A', name: 'Substation', near: [0, 1500] }], lot, width, roadY, HT, HR, NG, STEP, HALF, log, apart: Math.min(900, (MAP.substations?.apart || 900) * 0.6) });
for (const q of yards) {
	const { e, s, side, m, f, y } = q, L = q.back + 5, c = chunkAt(m), r = right(f), at = (a, b, u = 0) => V3(add(add(m, mul(r, a)), mul(f, b)), y + u);
	driveway(e, s, side, 3.4, q.back, 'asphalt');
	// The way in climbs from the back of the sidewalk to the gate.
	const p = e.path.at(s), foot = add(p, mul(f, -(q.back - 0.3))), low = roadY(foot) + KERB + 0.05, S = c.kit.get('asphalt'), w = 3.4;
	const k = [add(foot, mul(r, w)), add(foot, mul(r, -w))].map((v) => V3(v, low)), g = [at(-w, YARD[1] - 0.5, 0.02), at(w, YARD[1] - 0.5, 0.02)];
	const way = [k[1], k[0], g[1], g[0]];
	S.quad(way[0], way[1], way[2], way[3], way.map((v) => [v[0], v[2]]), [0.6, 0], UPN);
	solid(c, way[0], way[1], way[2]); solid(c, way[0], way[2], way[3]);
	bank(c, way[0], way[3], mul(r, -1));
	bank(c, way[1], way[2], r);
	// Crushed stone, level, with a low curb of earth round it.
	const T = c.kit.get('flat'), stone = [0.19, 0.187, 0.18], a = YARD[0], b = YARD[1];
	for (let i = -a; i < a; i += a / 4) for (let j = -b; j < b; j += b / 6) { const t = 0.94 + 0.12 * hash2(Math.round(i * 7), Math.round(j * 7), 5), n = [at(i, j + b / 6), at(i + a / 4, j + b / 6), at(i + a / 4, j), at(i, j)]; T.quad(n[0], n[1], n[2], n[3], Array(4).fill([stone[0] * t, stone[1] * t]), [stone[2] * t, 0.97], UPN); }
	solid(c, at(-a, b), at(a, b), at(a, -b)); solid(c, at(-a, b), at(a, -b), at(-a, -b));
	for (const [o, u, v, z] of [[[-a, b], [a, b], [0, 1], 0], [[a, b], [a, -b], [1, 0], 1], [[a, -b], [-a, -b], [0, -1], 2], [[-a, -b], [-a, b], [-1, 0], 3]]) { void z; const n = [r[0] * v[0] + f[0] * v[1], 0, r[1] * v[0] + f[1] * v[1]]; T.quad(at(...o), at(...u), at(...u, -1.6), at(...o, -1.6), Array(4).fill([0.3, 0.29]), [0.27, 0.95], n); T.quad(at(...u), at(...o), at(...o, -1.6), at(...u, -1.6), Array(4).fill([0.3, 0.29]), [0.27, 0.95], n); }
	put('substation', m, y, f);
	const box = (x, z, u, hx, hy, hz) => { const v = at(x, z, u); c.boxes.push(v[0], v[1], v[2], hx, hy, hz, Math.atan2(-f[0], -f[1])); };
	for (const [x, z, hx, hz] of [[-a, 0, 0.06, b], [a, 0, 0.06, b], [0, -b, a, 0.06], [-(a + 3.2) / 2, b, (a - 3.2) / 2, 0.06], [(a + 3.2) / 2, b, (a - 3.2) / 2, 0.06]]) box(x, z, 1.2, hx, 1.2, hz);
	for (const x of [-9, 9]) box(x, -6, 2, 2.1, 2, 1.9);
	box(13, 17, 1.8, 7.5, 1.8, 2.6);
	houseBox(c.far, add(add(m, mul(r, 13)), mul(f, 17)), 5, 5, y, 3.6);
	void L;
}
function houseBox(kit, m, hw, hd, y, h) {
	const S = kit.get('flat'), uv = Array(4).fill([LOOK.site[0], LOOK.site[1]]), rf = Array(4).fill([0.17, 0.165]), q = (a, b, u) => V3([m[0] + a * hw, m[1] + b * hd], y + u);
	for (const [a, b, n] of [[[1, 1], [-1, 1], [0, 0, 1]], [[-1, -1], [1, -1], [0, 0, -1]], [[1, -1], [1, 1], [1, 0, 0]], [[-1, 1], [-1, -1], [-1, 0, 0]]]) S.quad(q(...b, h), q(...a, h), q(...a, -1), q(...b, -1), uv, [LOOK.site[2], 0.9], n);
	S.quad(q(-1, -1, h - 0.6), q(1, -1, h - 0.6), q(1, 1, h - 0.6), q(-1, 1, h - 0.6), rf, [0.16, 0.95], UPN);
}
function driveway(e, s, side, hw, len, mat) {
	if (!drops.has(e.id)) drops.set(e.id, []);
	drops.get(e.id).push([side, s - hw, s + hw]);
	(e.drives ||= []).push({ s, side, hw, mat });
}
function houseFar(kit, m, f, hw, hd, y, kind) {
	const S = kit.get('flat'), r = right(f), h = kind.includes('triple') ? 9.9 : kind.includes('colonial') ? 5.9 : 3.3, rise = kind.includes('triple') ? 0.2 : 2.6;
	const c = R.pick(SIDING), q = (a, b, u) => V3(add(add(m, mul(r, a)), mul(f, b)), y + u), uv = Array(4).fill([c[0] * 0.8, c[1] * 0.8]), rf = Array(4).fill([0.12, 0.12]);
	S.quad(q(hw, hd, h), q(-hw, hd, h), q(-hw, hd, -1), q(hw, hd, -1), uv, [c[2] * 0.8, 0.9], [f[0], 0, f[1]]);
	S.quad(q(-hw, -hd, h), q(hw, -hd, h), q(hw, -hd, -1), q(-hw, -hd, -1), uv, [c[2] * 0.8, 0.9], [-f[0], 0, -f[1]]);
	S.quad(q(hw, -hd, h), q(hw, hd, h), q(hw, hd, -1), q(hw, -hd, -1), uv, [c[2] * 0.8, 0.9], [r[0], 0, r[1]]);
	S.quad(q(-hw, hd, h), q(-hw, -hd, h), q(-hw, -hd, -1), q(-hw, hd, -1), uv, [c[2] * 0.8, 0.9], [-r[0], 0, -r[1]]);
	S.quad(q(-hw, 0, h + rise), q(hw, 0, h + rise), q(hw, hd + 0.3, h - 0.2), q(-hw, hd + 0.3, h - 0.2), rf, [0.13, 0.95], norm3([f[0], 1.5, f[1]]));
	S.quad(q(hw, 0, h + rise), q(-hw, 0, h + rise), q(-hw, -hd - 0.3, h - 0.2), q(hw, -hd - 0.3, h - 0.2), rf, [0.13, 0.95], norm3([-f[0], 1.5, -f[1]]));
}
function norm3(v) { const l = Math.hypot(...v); return v.map((x) => x / l); }
log(`${buildings.length} buildings, ${Object.keys(HOUSES).reduce((n, k) => n + [...chunks.values()].reduce((a, c) => a + (c.inst[k] || []).length / 16, 0), 0)} houses`);

// A small yard of shipping containers in a block that is empty behind its buildings: found here, while the way in can still
// have its driveway, and laid once the trees stand.
const depot = MAP.containers ? findYard({ net, want: MAP.containers.near, lot, width, landY: lieY, taken: (e, s, side) => (drops.get(e.id) || []).some(([o, a, b]) => o === side && a < s + 9 && b > s - 9) || !clearOfSigns(e, s, 4.2, 1) }) : null;
if (MAP.containers && !depot) throw new Error('no room for the yard of containers');
if (depot) { driveway(depot.e, depot.s, depot.side, 4.2, depot.back + 0.6, 'asphalt'); depot.drive = depot.e.drives.at(-1); log(`containers: a yard behind ${depot.e.name} at ${depot.m.map(Math.round)}, ${depot.fall.toFixed(1)} m from its highest corner to its lowest`); }

// The bus stops come before the paint: nobody parks in them.
// What is drawn waits on disk from here on, or the squares of a large map would not fit in memory.
const spill = new Spill(), put_by = (n = 0, every = 1) => { if (n % every === 0) spill.flush(chunks); };
const transitCtx = { net, cfg: MAP.transit, width, strip, centre, band, put, chunkAt, lot, roadY, stAt, isBridge, KERB, V3, solid, UPN };
const transit = MAP.transit ? buses.plan(transitCtx) : null;

// So do the signs, on ground the signals have left free; what is put up later keeps clear of them.
const clear = (p, r = 1.1) => { for (const s of chunkAt(p).sigs || []) if (dist(s, p) < r) return false; return true; };
for (const s of signals) for (const q of [...s.poles.map((p) => p.p), s.cabinet.p]) (chunkAt([q[0], q[2]]).sigs ||= []).push([q[0], q[2]]);
const guarded = [...crossings, ...spurs.flatMap((t) => t.crossings)];
// And nothing is put up in front of one: see sight.mjs.
const view = sight({ net, roadY, stop: signing.AHEAD }), fronts = buildings.map((b) => slab('building', b.p, 0, b.f, b.hw, b.hd, -100, 500));
for (const s of signals) for (const q of s.poles) fronts.push(post(`signal ${q.kind}`, [q.p[0], q.p[2]], q.p[1], q.kind === 'pedestal' || q.kind === 'post' ? 0.06 : 0.17));
const plate = (q) => slab(q.code, q.p, q.y, q.f, q.w / 2, 0.02, q.up - q.h / 2, q.up + q.h / 2);
// Where people cross in the middle of a block: its posts come first, and everything else on the sidewalk keeps clear of them.
const draws = [...premises.map((q) => ({ p: [q.origin[0], q.origin[2]], much: /school|hospital/.test(q.plan) ? 3 : 1.5, far: /school|hospital/.test(q.plan) ? 420 : 240 })), ...(transit?.stops || []).map((q) => ({ p: q.p, much: 1, far: 130 })), ...buildings.filter((q) => q.name).map((q) => ({ p: q.p, much: 0.4, far: 120 })), ...(MAP.midblock?.near || []).map(([x, z]) => ({ p: [x, z], much: 6, far: 260 }))];
// Those that can stand between a sign and its drivers. The way the ground lies does not change, so each part of the city is asked for once.
const frontCells = new Map(), frontsBy = (p) => { const k = p.map((v) => Math.floor(v / 60)).join(); if (!frontCells.has(k)) { const m = p.map((v) => Math.floor(v / 60) * 60 + 30); frontCells.set(k, fronts.filter((q) => dist(q.p, m) < 260)); } return frontCells.get(k); };
const crossPosts = new Set(), walks = midblock.plan({
	net, want: MAP.midblock, trails: banks ? banks.crosses : [], draws, stops: transit?.stops, zones, ahead: signing.AHEAD, SIGNS: signing.SIGNS, roadY, isBridge, KERB, log, taken: (p, r) => !clear(p, r), keep: (p) => { crossPosts.add(p); (chunkAt(p).sigs ||= []).push(p); mark(p, 1); },
	blocked: (q, others) => view.blocked(q, [...frontsBy(q.p), ...others.map(plate)]), west: MAP.equipment === 'southwest', inStep: (n) => !!signals[n.sig]?.coordinated,
});
const everySignal = [...signals, ...walks.filter((x) => x.signal).map((x) => x.signal)];
for (const s of everySignal) if (s.hybrid) { mark([s.cabinet.p[0], s.cabinet.p[2]], 2.2); for (const p of s.poles) mark([p.p[0], p.p[2]], 1.5); }
for (const x of walks) if (!x.trail) for (const side of [1, -1]) { if (!drops.has(x.e.id)) drops.set(x.e.id, []); drops.get(x.e.id).push([side, x.s - x.ramp, x.s + x.ramp]); }
/** What would grow in front of a crossing is left out, once its dice have fallen: so nothing else moves. */
atWalk = (p) => walks.some((x) => { const v = sub(p, x.e.path.at(x.s)), d = x.e.path.dir(x.s); return Math.abs(dot(v, d)) < x.wide / 2 + 6 && Math.abs(dot(v, right(d))) < Math.max(x.hl, x.hr) + 6; }) || [...crossPosts].some((q) => dist(q, p) < 3);
const clearDice = (p, r = 1.1) => { for (const s of chunkAt(p).sigs || []) if (!crossPosts.has(s) && dist(s, p) < r) return false; return true; };
const signs = signing.plan({ net, zones, walks, open: (q, others) => !view.blocked(q, [...fronts, ...others.filter((o) => dist(o.p, q.p) < 40).map(plate)]), crossings: guarded, waters: waters ? waters.list.flatMap((w) => w.crossings) : [], roadY, isBridge, KERB, log, taken: (p, r) => !clear(p, r), keep: (p) => { (chunkAt(p).sigs ||= []).push(p); mark(p, 1); } });
for (const q of signs) view.watch(q);
if (walls.length) {
	// A garden wall that comes to a corner is low there, so that one sees over it what is across the street.
	const wide = girth(prefabs(LOOK.prefabs, MAP).wall_block), LOW = 0.9, seen = () => walls.map((w) => Object.assign(round('wall', w.m, w.y, wide, w.w, w.h), { w }));
	let low = 0;
	for (let bad = true; bad;) { bad = false; for (const b of view.look(seen(), 0.5).blocked) for (const { w } of b.by) if (w.h > LOW) { w.h = LOW; low++; bad = true; } }
	for (const { m, y, f, w, h, c } of walls) { put('wall_block', m, y, f, [w, h, 1], c); lend.box(m, y + h / 2 - 0.2, f, (w - 0.12) / 2, h / 2 + 0.2, 0.1); }
	log(`walls: ${walls.length} pieces, ${low} of them low by a corner`);
}
// The post of a beacon goes on up over its sign: nobody walks or drives through it.
for (const z of zones) for (const w of z.ways) if (w.begin?.beacon) { const q = w.begin.out[0]; chunkAt(q.p).boxes.push(q.p[0], q.y + 2.5, q.p[1], 0.07, 2.5, 0.07, 0); }

for (const x of walks) if (x.beacon) for (const q of x.posts) chunkAt(q.p).boxes.push(q.p[0], q.y + 2, q.p[1], 0.08, 2, 0.08, 0);

// -------------------------------------------------------------- pavement, kerbs and sidewalks
const decks = [];
const tone = (e) => [e.age, 0];
for (const e of net.edges) {
	e.st.forEach((q, i) => { q.n = i; });
	// Kerbs also bend at driveways. The list stays in order: the next one is looked up in it.
	for (const [, a, b] of drops.get(e.id) || []) for (const s of [a - 1.1, a, b, b + 1.1]) if (s > e.st[0].s + 0.1 && s < e.st[e.st.length - 1].s - 0.1 && !e.st.some((q) => Math.abs(q.s - s) < 0.12)) {
		const q = stAt(e, s), p = e.path.at(s);
		e.st.push({ ...q, s, p, r: right(e.path.dir(s)), n: -1 });
		e.st.sort((a, b) => a.s - b.s);
	}
	const kerbed = !e.rural && e.cls !== 'ramp' && e.cls !== 'alley';
	for (let i = 0; i < e.st.length - 1; i++) {
		const a = e.st[i], b = e.st[i + 1], c = chunkAt(mix(a.p, b.p, 0.5)), S = c.kit.get('asphalt');
		const pts = (q) => [V3(add(q.p, mul(q.r, -q.hl)), q.yl), V3(q.p, q.yc), V3(add(q.p, mul(q.r, q.hr)), q.yr)];
		const A = pts(a), B = pts(b), n = A.map((v) => UPN);
		void n;
		const ka = A.map((v, k) => S.vert(v, UPN, [v[0], v[2]], tone(e))), kb = B.map((v) => S.vert(v, UPN, [v[0], v[2]], tone(e)));
		for (const k of [0, 1]) { S.tri(ka[k], kb[k], kb[k + 1]); S.tri(ka[k], kb[k + 1], ka[k + 1]); solid(c, A[k], B[k], B[k + 1]); solid(c, A[k], B[k + 1], A[k + 1]); }
		for (const side of [1, -1]) sideStrips(e, a, b, side, c, kerbed);
		// Where a bridge begins the slope beside the street ends at a wall.
		const last = e.st[i + 2], over = isBridge(a.p) || isBridge(b.p);
		if (last && over !== (isBridge(b.p) || isBridge(last.p))) for (const side of [1, -1]) {
			const P = profile(e, b, side, kerbed), f = V3([P.f[0], P.f[2]], landY(P.f[0], P.f[2]) - 0.03), low = (v) => [v[0], v[1] - 1.7, v[2]];
			flank(c, 'concrete', [0.5, 0], P.x, P.f, low(f), low(P.x), mul(e.path.dir(b.s), over ? -1 : 1));
		}
	}
	bridgeDeck(e);
	put_by(e.id + 1, 300);
}
/** One station's line from the edge of the pavement outward: foot and top of the kerb, both edges of the sidewalk, the foot of the slope. */
function profile(e, q, side, kerbed) {
	const o0 = side > 0 ? q.hr : q.hl, y0 = side > 0 ? q.yr : q.yl, h = kerbed ? kerbH(e, q.s, side) : 0;
	const at = (o, y) => V3(add(q.p, mul(q.r, side * (o0 + o))), y0 + y);
	const W = 0.15 + e.sec.verge, X = W + e.sec.walk;
	const lift = nearRail(e, q.s, 3, 8), back = (kerbed ? KERB + 0.03 : -0.02) * lift, slope = 5.5;
	const far = add(q.p, mul(q.r, side * (o0 + X + slope)));
	const deck = isBridge(q.p);
	return { g: at(0, 0), k0: at(0.01, h), k1: at(0.15, h), v: at(W, !kerbed ? back : e.sec.verge > 0 ? Math.max(h, 0.1 * lift) * 0.4 + back * 0.6 : h), x: at(X, back), out: at(X + 0.12, back), f: V3(far, deck ? y0 + back - 0.3 : Math.min(landY(far[0], far[1]) - 0.03, y0 + 3)) };
}
/** From the edge of the pavement outward: kerb, verge, sidewalk, and the slope to the ground. */
function sideStrips(e, a, b, side, c, kerbed) {
	const mid = (a.s + b.s) / 2, walk = e.sec.walk > 0 && !(e.oneWalk && side < 0 && !nearXw(e, mid)), paved = !vergeAt(e, mid);
	const P = profile(e, a, side, kerbed), Q = profile(e, b, side, kerbed);
	const uvw = (v) => [v[0], v[2]], bed = LOOK.verge(e, landAt(e.path.at(mid)));
	const face = (S, p0, p1, q1, q0, u2, n = UPN, hard = true) => {
		const k = side > 0 ? [p0, q0, q1, p1] : [p1, q1, q0, p0];
		S.quad(k[0], k[1], k[2], k[3], k.map(uvw), u2, n);
		if (hard) { solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); }
	};
	const r = mul(a.r, -side);
	if (kerbed) {
		face(c.kit.get('kerb'), P.g, P.k0, Q.k0, Q.g, [0, 0], [r[0], 0.05, r[1]]);
		face(c.kit.get('kerb'), P.k0, P.k1, Q.k1, Q.k0, [1, 0], UPN);
	}
	const town = e.district === 'downtown' || e.district === 'mill';
	if (e.sec.verge > 0 || !kerbed) {
		// Grass, but not under the pad at a bus stop, where it would grow through.
		const pad = transit?.pad(e, side), t = (s) => Math.min(1, Math.max(0, (s - a.s) / (b.s - a.s || 1))), cut = pad ? [...new Set([0, t(pad[0]), t(pad[1]), 1])].sort((x, y) => x - y) : [0, 1];
		const p0 = kerbed ? P.k1 : P.g, q0 = kerbed ? Q.k1 : Q.g, along = (p, q, k) => p.map((v, i) => v + (q[i] - v) * k);
		for (let i = 0; i < cut.length - 1; i++) {
			const s = a.s + (b.s - a.s) * (cut[i] + cut[i + 1]) / 2, firm = (pad && s > pad[0] && s < pad[1]) || banks?.ramped(e, s) || e.crosses?.some((x) => Math.abs(x.s - s) < x.ramp + 0.05);
			face(c.kit.get((paved && walk) || firm ? 'concrete' : 'grass'), along(p0, q0, cut[i]), along(P.v, Q.v, cut[i]), along(P.v, Q.v, cut[i + 1]), along(p0, q0, cut[i + 1]), (paved && walk) || firm ? [0, 0] : bed);
		}
	}
	if (e.sec.walk > 0) face(c.kit.get(walk ? 'concrete' : 'grass'), P.v, P.x, Q.x, Q.v, walk ? [0, 0] : bed);
	// Downtown the paving carries on to the building line.
	// On a bridge it closes up to the parapet.
	if (isBridge(a.p) || isBridge(b.p)) face(c.kit.get('concrete'), P.x, P.out, Q.out, Q.x, [0.5, 0]);
	else face(c.kit.get(town ? 'concrete' : 'grass'), P.x, P.f, Q.f, Q.x, town ? [0.4, 0] : bed);
}
function nearXw(e, s) { return (e.ends[0].xw && s < e.ends[0].xw[1] + 1.4) || (e.ends[1].xw && s > e.len - e.ends[1].xw[1] - 1.4); }
function isBridge(p) { return roadY(p) - landY(p[0], p[1]) > 1.4; }
function bridgeDeck(e) {
	if (e.cls === 'ramp') return;
	// Where the ground falls away: a deck and parapets. Its piers come when all streets lie (piers.mjs).
	let from = null;
	for (let i = 0; i < e.st.length; i++) {
		const on = isBridge(e.st[i].p);
		if (on && from === null) from = Math.max(0, i - 1);
		if ((!on || i === e.st.length - 1) && from !== null) {
			for (let k = from; k < i; k++) {
				const a = e.st[k], b = e.st[k + 1];
				if (!b) break;
				const c = chunkAt(a.p), S = c.kit.get('concrete'), W = e.sec.verge + e.sec.walk + 0.4;
				for (const side of [1, -1]) {
					const edge = (q, o, y) => V3(add(q.p, mul(q.r, side * ((side > 0 ? q.hr : q.hl) + W + o))), (side > 0 ? q.yr : q.yl) + y);
					const n = mul(a.r, side), q = (p0, p1, p2, p3, nn) => { const w = side > 0 ? [p1, p0, p3, p2] : [p0, p1, p2, p3]; S.quad(w[0], w[1], w[2], w[3], w.map((v) => [v[0] + v[2], v[1]]), [0.5, 0], nn); solid(c, w[0], w[1], w[2]); solid(c, w[0], w[2], w[3]); };
					q(edge(b, 0, 1.15), edge(a, 0, 1.15), edge(a, 0, -1.5), edge(b, 0, -1.5), [n[0], 0, n[1]]);
					q(edge(a, -0.3, 1.15), edge(b, -0.3, 1.15), edge(b, -0.3, 0), edge(a, -0.3, 0), [-n[0], 0, -n[1]]);
					q(edge(a, 0, 1.15), edge(b, 0, 1.15), edge(b, -0.3, 1.15), edge(a, -0.3, 1.15), UPN);
				}
				const w = (q, sd) => V3(add(q.p, mul(q.r, sd * ((sd > 0 ? q.hr : q.hl) + W))), (sd > 0 ? q.yr : q.yl) - 1.5);
				S.quad(w(a, 1), w(b, 1), w(b, -1), w(a, -1), null, [0.5, 0], [0, -1, 0]);
			}
			decks.push({ e, a: e.st[from].s, b: e.st[i].s, stations: e.st.slice(from, i).filter((q) => q.n >= 0 && q.n % 4 === 2).map((q) => q.s) });
			from = null;
		}
	}
}

// Aprons where drives cross the verge.
for (const e of net.edges) for (const d of e.drives || []) if (!d.cross) {
	const W = 0.15 + e.sec.verge + e.sec.walk + 0.5, sd = d.side;
	for (const [o0, o1, h0, h1] of [[-0.02, 0.16, 0.012, 0.015], [0.16, W, 0.015, KERB + 0.05]]) {
		const row = (s) => { const q = stAt(e, s), o = sd > 0 ? q.hr : q.hl, y = sd > 0 ? q.yr : q.yl; return [V3(add(q.p, mul(q.r, sd * (o + o0))), y + h0), V3(add(q.p, mul(q.r, sd * (o + o1))), y + h1)]; };
		const a = row(d.s - d.hw), b = row(d.s + d.hw), k = sd > 0 ? [a[0], b[0], b[1], a[1]] : [a[1], b[1], b[0], a[0]], c = chunkAt(e.path.at(d.s));
		c.kit.get(d.mat).quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), [d.mat === 'asphalt' ? 0.6 : 0.2, 0], UPN);
		solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]);
	}
}

// -------------------------------------------------------------- intersections
for (const n of net.nodes) {
	if (n.ctl === 'gate') continue;
	const legs = n.legs, c = chunkAt(n.p), rural = legs.every((l) => l.e.rural), age = legs.reduce((m, l) => Math.min(m, l.e.age), 1);
	// The outline clockwise from above: each leg's end, then the corner to the next leg.
	const ring = [], sides = [];
	const endOf = (l, side) => {
		const e = l.e, q = l.end === 0 ? e.st[0] : e.st[e.st.length - 1], sd = l.end === 0 ? side : -side;
		return { p: add(q.p, mul(q.r, sd * (sd > 0 ? q.hr : q.hl))), y: sd > 0 ? q.yr : q.yl, n: mul(q.r, sd), c: V3(q.p, q.yc) };
	};
	legs.forEach((l, i) => {
		const L = endOf(l, -1), Q = endOf(l, 1);
		ring.push(V3(L.p, L.y), L.c, V3(Q.p, Q.y));
		const m = legs[(i + 1) % legs.length], N = endOf(m, -1);
		const line = [{ p: Q.p, n: Q.n, y: Q.y }];
		if (n.ctl === 'bulb') {
			const a0 = Math.atan2(Q.p[1] - n.p[1], Q.p[0] - n.p[0]);
			let a1 = Math.atan2(N.p[1] - n.p[1], N.p[0] - n.p[0]);
			while (a1 <= a0) a1 += Math.PI * 2;
			for (let k = 1; k < 22; k++) { const a = lerp(a0, a1, k / 22), d = [Math.cos(a), Math.sin(a)], q = add(n.p, mul(d, lerp(dist(Q.p, n.p), 11.4, smooth(0, 0.18, Math.min(k, 22 - k) / 22)))); line.push({ p: q, n: d, y: roadY(q) }); }
		} else {
			const k = n.corners[i];
			if (k && k.centre) {
				const a = add(k.centre, mul(right(l.d), -k.r)), b = add(k.centre, mul(right(m.d), k.r));
				const a0 = Math.atan2(a[1] - k.centre[1], a[0] - k.centre[0]);
				let a1 = Math.atan2(b[1] - k.centre[1], b[0] - k.centre[0]);
				while (a1 > a0) a1 -= Math.PI * 2;
				while (a1 < a0 - Math.PI * 2) a1 += Math.PI * 2;
				for (let j = 0; j <= 9; j++) { const g = lerp(a0, a1, j / 9), d = [Math.cos(g), Math.sin(g)], q = add(k.centre, mul(d, k.r)); line.push({ p: q, n: mul(d, -1), y: roadY(q), r: k.r }); }
			} else {
				const D = dist(Q.p, N.p), h = Math.max(1, Math.floor(D / 6));
				for (let j = 1; j < h; j++) { const u = j / h, q = mix(Q.p, N.p, u); line.push({ p: q, n: norm(mix(Q.n, N.n, u)), y: roadY(q) }); }
			}
		}
		line.push({ p: N.p, n: N.n, y: N.y });
		const clean = line.filter((v, j) => j === 0 || dist(v.p, line[j - 1].p) > 0.06 || j === line.length - 1);
		for (const v of clean.slice(1, -1)) ring.push(V3(v.p, v.y));
		sides.push([clean, l, m]);
	});
	n.ring = ring.map((v) => [v[0], v[2]]);
	n.outline = ring;
	n.kerbs = sides.flatMap(([line]) => line.slice(1).map((v, i) => [line[i].p, v.p]));
	// Rings shrinking to the middle, so the pavement follows the ground.
	const S = c.kit.get('asphalt'), cy = legs.reduce((s, l) => s + (l.end === 0 ? l.e.st[0].yc : l.e.st[l.e.st.length - 1].yc), 0) / legs.length;
	const mid = V3(n.p, n.ctl === 'bulb' ? roadY(n.p) + 0.05 : Math.max(cy * 0.5 + (roadY(n.p) + 0.1) * 0.5, roadY(n.p)));
	const u2 = [age, 0], rings = [1, 0.66, 0.33].map((t) => ring.map((v) => t === 1 ? v : [lerp(mid[0], v[0], t), lerp(mid[1], v[1], t), lerp(mid[2], v[2], t)]));
	const ids = rings.map((g) => g.map((v) => S.vert(v, UPN, [v[0], v[2]], u2))), mi = S.vert(mid, UPN, [mid[0], mid[2]], u2), K = ring.length;
	for (let j = 0; j < K; j++) {
		const j2 = (j + 1) % K;
		for (let g = 0; g < 2; g++) { S.tri(ids[g][j], ids[g][j2], ids[g + 1][j2]); S.tri(ids[g][j], ids[g + 1][j2], ids[g + 1][j]); solid(c, rings[g][j], rings[g][j2], rings[g + 1][j2]); solid(c, rings[g][j], rings[g + 1][j2], rings[g + 1][j]); }
		S.tri(ids[2][j], ids[2][j2], mi); solid(c, rings[2][j], rings[2][j2], mid);
	}
	n.my = mid[1];
	{ n.fan = []; for (let j = 0; j < K; j++) { const j2 = (j + 1) % K; for (let g = 0; g < 2; g++) n.fan.push([rings[g][j], rings[g][j2], rings[g + 1][j2]], [rings[g][j], rings[g + 1][j2], rings[g + 1][j]]); n.fan.push([rings[2][j], rings[2][j2], mid]); } }
	if (legs.some((l) => l.e.cls === 'ramp') && rural) continue;
	for (const [line, l, m] of sides) {
		const curbed = (e) => !e.rural && e.cls !== 'ramp' && e.cls !== 'alley';
		const kerbed = !(l.e.rural || m.e.rural) && !(l.e.cls === 'ramp' && m.e.cls === 'ramp') && l.e.cls !== 'alley' && m.e.cls !== 'alley';
		// A sidewalk that ends here, at a corner without a curb, is closed at its end.
		if (!kerbed) for (const [q, sd] of [[l, 1], [m, -1]]) if (curbed(q.e)) {
			const st = q.end === 0 ? q.e.st[0] : q.e.st[q.e.st.length - 1], p = profile(q.e, st, q.end === 0 ? sd : -sd, true), top = [p.k0, p.k1, p.v, p.x], S = c.kit.get('concrete');
			const low = top.map((v) => [v[0] - q.d[0] * 0.08, p.g[1] - 0.05, v[2] - q.d[1] * 0.08]);
			for (let k = 0; k < 3; k++) {
				const f = [top[k], top[k + 1], low[k + 1], low[k]], u = sub([f[1][0], f[1][2]], [f[0][0], f[0][2]]);
				if (Math.hypot(...u) < 0.02) continue;
				const w = cross(u, q.d) < 0 ? f : [f[1], f[0], f[3], f[2]];
				S.quad(w[0], w[1], w[2], w[3], w.map((v) => [v[0] + v[2], v[1]]), [0, 0], [-q.d[0], 0.05, -q.d[1]]); solid(c, w[0], w[1], w[2]); solid(c, w[0], w[2], w[3]);
			}
		}
		const Wl = l.e.sec.verge + l.e.sec.walk, Wm = m.e.sec.verge + m.e.sec.walk, walks = l.e.sec.walk > 0 && m.e.sec.walk > 0;
		const town = n.district === 'downtown' || n.district === 'mill', bed = LOOK.verge(l.e, landAt(n.p));
		const cols = line.map((v, j) => {
			// On a tight corner the lines behind the kerb would cross: they end at the corner's middle.
			const u = j / (line.length - 1), most = v.r ? v.r - 0.02 : 99, W = Math.min(0.15 + lerp(Wl, Wm, u), most), at = (o, y) => V3(add(v.p, mul(v.n, o)), v.y + y), h = kerbed ? KERB : 0;
			const out = Math.min(W + 5.5, most), far = add(v.p, mul(v.n, out)), back = kerbed ? KERB + 0.03 : -0.02;
			const inner = Math.min(0.15 + lerp(l.e.sec.verge, m.e.sec.verge, u), W);
			return { g: at(0, 0), k0: at(0.01, h), k1: at(0.15, h), v: at(inner, h + 0.012), x: at(W, back), f: V3(far, lerp(v.y + back, Math.min(landY(far[0], far[1]) - 0.03, v.y + 3), (out - W) / 5.5)), n: v.n };
		});
		for (let j = 0; j < cols.length - 1; j++) {
			const a = cols[j], b = cols[j + 1];
			const q = (S2, p0, p1, q1, q0, nn, uu, hard = true) => { S2.quad(p0, p1, q1, q0, [p0, p1, q1, q0].map((v) => [v[0], v[2]]), uu, nn); if (hard) { solid(c, p0, p1, q1); solid(c, p0, q1, q0); } };
			if (kerbed) { q(c.kit.get('kerb'), a.g, a.k0, b.k0, b.g, [-a.n[0], 0.05, -a.n[1]], [0, 0]); q(c.kit.get('kerb'), a.k0, a.k1, b.k1, b.k0, UPN, [1, 0]); }
			q(c.kit.get(walks ? 'concrete' : 'grass'), kerbed ? a.k1 : a.g, a.x, b.x, kerbed ? b.k1 : b.g, UPN, walks ? [0, 0] : bed);
			if (dist([a.x[0], a.x[2]], [a.f[0], a.f[2]]) + dist([b.x[0], b.x[2]], [b.f[0], b.f[2]]) > 0.05) q(c.kit.get(town ? 'concrete' : 'grass'), a.x, a.f, b.f, b.x, UPN, town ? [0.4, 0] : bed);
		}
	}
	put_by(n.id + 1, 500);
}
const medians = drawMedians({ net, onRoad, chunkAt, solid, KERB, UPN });
if (medians.count) log(`medians: ${medians.count} pieces, ${Math.round(medians.length)} m`);
const paved = pavement(net, medians.islands), free = clearway({ net, paved, fwy: MAP.freeway ? { ...fwy, y: fwyY, half: FWY_HALF, name: MAP.freeway.name } : null, tracks: tracks.map((t) => ({ ...t.rail, y: t.railY })), KERB });
const piers = raisePiers({ decks, stAt, free, landY, chunkAt, stamp, solid, fwy, fwyY, FWY_HALF, walked: (p) => !!banks?.walked(p), log });
log('pavement');
put_by();

// ================================================================ markings
const LW = signing.LINE.normal, unmarked = [];
for (const e of net.edges) {
	if (!signing.marked(e, hash2(e.id, 3, 2))) { unmarked.push(e); stopBars(e); if (e.rail) railMarks(e); continue; }
	const s0 = e.st[0].s + 0.6, s1 = e.st[e.st.length - 1].s - 0.6;
	const lineFrom = e.ends[0].stop ? e.ends[0].stop : e.ends[0].xw ? e.ends[0].xw[1] + 0.4 : s0, lineTo = e.len - (e.ends[1].stop ? e.ends[1].stop : e.ends[1].xw ? e.ends[1].xw[1] + 0.4 : e.len - s1);
	if (e.oneway) {
		const L = e.sec.w / 2;
		band(e, s0, lineTo, -L - LW, -L, 'paint_yellow');
		band(e, s0, lineTo, (s) => L + rightLane(e, s, 0), (s) => L + rightLane(e, s, 0) + LW);
		const E = e.ends[1];
		if (E.split) band(e, e.len - E.cut - E.L, lineTo, 1.05, 1.05 + LW);
		stopBars(e);
		continue;
	}
	if (e.sec.median) { medianMarks(e, lineFrom, lineTo); continue; }
	const zone = (end) => { const E = e.ends[end]; return E.lanes && E.lanes[0] && E.lanes[0].left ? (E.cut || 0) + E.L : 0; };
	const zA = zone(0), zB = zone(1);
	const c = (s) => centre(e, s);
	// Beside a turn pocket the line on the driver's right is white, never yellow (3B.01, 3B.06).
	const yel = (sd) => sd > 0 ? [lineFrom, Math.min(lineTo, e.len - zB)] : [Math.max(lineFrom, zA), lineTo];
	if (e.sec.c > 0) {
		// A two-way left-turn lane: solid outside, broken inside, and solid pockets at the signals.
		for (const sd of [1, -1]) {
			band(e, ...yel(sd), (s) => sd * c(s) - LW / 2, (s) => sd * c(s) + LW / 2, 'paint_yellow');
			dashes(e, lineFrom + zA + 4, lineTo - zB - 4, (s) => sd * (c(s) - 0.2), LW, 'paint_yellow');
		}
	} else {
		// A double yellow that opens round the turn lanes.
		for (const sd of [1, -1]) band(e, ...yel(sd), (s) => sd * Math.max(c(s), 0.1) - LW / 2, (s) => sd * Math.max(c(s), 0.1) + LW / 2, 'paint_yellow');
	}
	for (const end of [0, 1]) {
		const E = e.ends[end], dir = end === 1 ? 0 : 1, sgn = dir === 0 ? 1 : -1, z = end === 0 ? zA : zB;
		if (!z || !E.stop) continue;
		// The left-turn pocket's own line on its right, with arrows in it.
		const at = (d) => end === 0 ? d : e.len - d, a = at(z), b = at(E.stop);
		band(e, Math.min(a, b), Math.max(a, b), (s) => sgn * c(s) - 0.075, (s) => sgn * c(s) + 0.075);
		band(e, Math.min(a, b), Math.max(a, b), (s) => -sgn * (c(s) - 0.2) - LW / 2, (s) => -sgn * (c(s) - 0.2) + LW / 2, 'paint_yellow');
		const len = z - E.stop;
		for (const d of len > 26 ? [E.stop + 5, z - 5] : [E.stop + 5]) arrow(e, at(d), 0, dir, 'L');
		if (len > 40) word(e, at(E.stop + 14), 0, dir);
		if (e.sec.n >= 1) void 0;
	}
	for (const dir of [0, 1]) {
		const sgn = dir === 0 ? 1 : -1, E = e.ends[dir === 0 ? 1 : 0], at = (d) => dir === 0 ? e.len - d : d;
		for (let k = 1; k < e.sec.n; k++) {
			// Lane lines: 10 ft dashes and 30 ft gaps, solid close to the stop line.
			const o = (s) => sgn * (c(s) + k * e.sec.w), solidTo = E.stop ? E.stop + 24 : 0;
			const a = dir === 0 ? lineFrom : lineFrom + solidTo - (E.stop || 0), b = dir === 0 ? lineTo - solidTo + (E.stop || 0) : lineTo;
			if (transit?.lane(e, k)) continue;
			dashes(e, a, b, o, LW);
			if (solidTo) band(e, dir === 0 ? b : lineFrom, dir === 0 ? lineTo : a, (s) => o(s) - LW / 2, (s) => o(s) + LW / 2);
		}
		const edgeO = (s) => sgn * (c(s) + e.sec.n * e.sec.w + rightLane(e, s, dir));
		if (!(e.bike && e.sec.strip !== 'park') && ['bike', 'shoulder'].includes(e.sec.strip) || e.rural) band(e, lineFrom, lineTo, (s) => edgeO(s) - LW / 2, (s) => edgeO(s) + LW / 2);
		if (E.rw && E.stop) {
			const a = at(E.cut + E.L), b = at(E.stop), o = (s) => sgn * (c(s) + e.sec.n * e.sec.w);
			band(e, Math.min(a, b), Math.max(a, b), (s) => o(s) - 0.075, (s) => o(s) + 0.075);
			for (const d of [E.stop + 5, E.cut + E.L - 5]) arrow(e, at(d), c(at(d)) + e.sec.n * e.sec.w + E.rw / 2, dir, 'R');
		}
		if (e.sec.strip === 'angle') anglePark(e, dir, sgn);
		if (e.sec.strip === 'park') {
			// The stalls and the cars in them come with parking.mjs, once the hydrants stand. The dice fall here as they did
			// when they were drawn here, or every tree and house after this would move.
			let a = (e.ends[0].cut || 0) + (e.ends[0].L || 6) + (e.ends[0].T || 0) + 4, b = e.len - (e.ends[1].cut || 0) - (e.ends[1].L || 6) - (e.ends[1].T || 0) - 4;
			if (e.sec.close) [a, b] = e.ends.map((E, i) => { const d = E.os < e.sec.os ? (E.cut || 0) + E.L + E.T + 1 : (E.xw ? E.xw[1] : E.cut || 0) + 6.6; return i ? e.len - d : d; });
			for (let s = a; s + 6.7 < b; s += 6.7) {
				if ((e.drives || []).some((d) => !d.cross && (d.side > 0) === (dir === 0) && Math.abs(d.s - s - 3.3) < d.hw + 4) || transit?.zone(e, s - 0.5, s + 7.2, dir)) continue;
				if (R() < (e.district === 'downtown' ? 0.62 : 0.35)) { R(); R(); }
			}
		}
	}
	stopBars(e);
	if (e.rail) railMarks(e);
}
/** Bays at 45 degrees with the nose to the curb, 2.75 m wide, and some cars in them. */
function anglePark(e, dir, sgn) {
	const ends = e.ends.map((E) => (E.cut || 0) + (E.L || 9) + (E.T || 0) + 2), pitch = 2.75 * Math.SQRT2, deep = e.sec.os - 0.15, o = centre(e, e.len / 2) + e.sec.n * e.sec.w;
	// `a` runs with the traffic on this side.
	const at = (a) => (dir === 0 ? a : e.len - a), from = dir === 0 ? ends[0] : ends[1], to = e.len - (dir === 0 ? ends[1] : ends[0]) - deep, n = Math.floor((to - from) / pitch);
	const drive = (a) => (e.drives || []).some((d) => (d.side > 0) === (dir === 0) && Math.abs(d.s - at(a + deep / 2)) < d.hw + 5);
	for (let k = 0; k <= n; k++) {
		const a = from + k * pitch;
		if (drive(a) && (k === n || drive(a + pitch))) continue;
		const q = [[a - 0.07, 0.25], [a + 0.07, 0.25], [a + deep + 0.07, deep], [a + deep - 0.07, deep]].map(([s, w]) => onRoad(e, at(s), sgn * (o + w), 0.012));
		const S = chunkAt(e.path.at(at(a))).kit.get('paint_white'), v = q.map((p) => [p[0], p[2]]);
		S.quad(q[0], q[1], q[2], q[3], v, [e.age, 0], UPN);
		if (k === n || drive(a) || drive(a + pitch) || R() > 0.55) continue;
		const s = at(a + pitch / 2 + deep / 2), p = e.path.offset(s, sgn * (o + deep / 2 + 0.1)), d = mul(e.path.dir(s), sgn), f = norm(add(d, right(d)));
		put('car_' + R.pick(CARS), p, onRoad(e, s, sgn * (o + deep / 2))[1], f, 1, R.pick(PAINT));
	}
}
/** Beside a raised median: a yellow line on each side of it, white lines between the lanes and round the turn lanes, arrows. */
function medianMarks(e, from, to) {
	const c = (s) => centre(e, s);
	for (const dir of [0, 1]) {
		const sgn = dir === 0 ? 1 : -1, end = dir === 0 ? 1 : 0, E = e.ends[end], at = (d) => end === 0 ? d : e.len - d;
		const run = (d0, d1, o, w = LW, mat) => { const a = at(d0), b = at(d1); band(e, Math.min(a, b), Math.max(a, b), (s) => sgn * o(s) - w / 2, (s) => sgn * o(s) + w / 2, mat); };
		const tail = (E.cut || 0) + E.L, open = E.pocket ? tail + E.T : 0, first = E.stop || (E.xw ? E.xw[1] + 0.4 : (E.cut || 0) + 0.6), last = dir === 0 ? e.len - from : to;
		run(open || first, last, (s) => c(s) - 0.07, LW, 'paint_yellow');
		if (E.pocket) {
			run(first, open - E.T * 0.35, (s) => c(s) - pocket(e, s, dir) - 0.07, LW, 'paint_yellow');
			run(first, tail, c, 0.15);
			for (let k = 1; k < E.lefts; k++) run(first, tail, (s) => c(s) - k * E.pocket / E.lefts, 0.15);
			const long = tail - first;
			for (let k = 0; k < E.lefts; k++) {
				const mid = (d) => c(at(d)) - (E.lefts - k - 0.5) * E.pocket / E.lefts;
				for (const d of long > 26 ? [first + 5, tail - 5] : [first + 5]) arrow(e, at(d), mid(d), dir, 'L');
				if (long > 40) word(e, at(first + 14), mid(first + 14), dir);
			}
		}
		for (let k = 1; k < e.sec.n; k++) {
			const o = (s) => sgn * (c(s) + k * e.sec.w), solid = E.stop ? 24 : 0;
			if (transit?.lane(e, k)) continue;
			const a = at(first + solid), b = at(last);
			dashes(e, Math.min(a, b), Math.max(a, b), o, LW);
			if (solid) run(first, first + solid, (s) => c(s) + k * e.sec.w);
		}
		// Where the street ends, every lane of it has to turn: twice an arrow says which way.
		if (E.fan && E.stop) for (let k = 0; k < e.sec.n; k++) for (const d of [first + 5, first + 30]) arrow(e, at(d), c(at(d)) + (k + 0.5) * e.sec.w, dir, E.lanes[E.lefts + k].mv);
		if (E.rw && E.stop) {
			run(first, tail, (s) => c(s) + e.sec.n * e.sec.w, 0.15);
			for (const d of [first + 5, tail - 5]) arrow(e, at(d), c(at(d)) + e.sec.n * e.sec.w + E.rw / 2, dir, 'R');
		}
		if (e.rural) run(first, last, (s) => c(s) + e.sec.n * e.sec.w + rightLane(e, s, dir));
	}
	stopBars(e);
	if (e.rail) railMarks(e);
}
function dashes(e, a, b, o, w, mat = 'paint_white') { for (let s = a; s < b - 1; s += 12.2) band(e, s, Math.min(b, s + 3.05), (q) => o(q) - w / 2, (q) => o(q) + w / 2, mat); }
function stopBars(e) {
	for (const end of [0, 1]) {
		const E = e.ends[end], dir = end === 1 ? 0 : 1, sgn = dir === 0 ? 1 : -1, at = (d) => end === 0 ? d : e.len - d;
		if (E.stop && e.cls !== 'alley') {
			const s = at(E.stop), lefts = E.lanes[0] && E.lanes[0].left, c = centre(e, s);
			const a = e.oneway ? -e.sec.w / 2 : e.sec.median ? c - E.pocket : lefts ? -c + 0.12 : Math.max(c, 0.1) + 0.08, b = width(e, s, sgn) - bikes.extra(e, s, sgn) - (E.box || !['lane', 'buffered', 'protected'].includes(e.bike?.kind) ? strip(e, s) + 0.05 : 0.12);
			const t = E.leg.e.ends[end].leg && net.nodes[dir === 0 ? e.b : e.a].ctl === 'signal' ? signing.LINE.stop : signing.LINE.stopSign;
			band(e, Math.min(s, at(E.stop + t)), Math.max(s, at(E.stop + t)), sgn > 0 ? a : -b, sgn > 0 ? b : -a);
		}
		if (E.xw) {
			const a = Math.min(at(E.xw[0]), at(E.xw[1])), b = Math.max(at(E.xw[0]), at(E.xw[1])), hr = width(e, (a + b) / 2, 1), hl = width(e, (a + b) / 2, -1);
			if (E.style === 'continental') {
				const n = Math.floor((hr + hl - 0.6) / 1.2), off = (hr + hl - n * 1.2 + 0.6) / 2;
				for (let k = 0; k < n; k++) band(e, a, b, -hl + off + k * 1.2, -hl + off + k * 1.2 + 0.6, E.paint);
			} else for (const s of [a, b - net.pack.walkLine]) band(e, s, s + net.pack.walkLine, -hl + 0.15, hr - 0.15, E.paint);
			// Tactile paving at both kerb ramps.
			for (const side of [1, -1]) tactile(e, a + 0.75, b - 0.75, side);
		}
	}
}
function tactile(e, lo, hi, side) {
	const c = chunkAt(e.path.at(lo));
	const row = (s) => { const q = stAt(e, s), o = (side > 0 ? q.hr : q.hl), y = side > 0 ? q.yr : q.yl; return [0.17, 0.78].map((d) => V3(add(q.p, mul(q.r, side * (o + d))), y + 0.03 + (d > 0.5 ? 0.5 / Math.max(e.sec.verge, 1.2) * 0.12 : 0))); };
	const p = row(lo), q = row(hi), k = side > 0 ? [p[0], q[0], q[1], p[1]] : [p[1], q[1], q[0], p[0]];
	c.kit.get('tactile').quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), [0, 0], UPN);
}
/** At a level crossing: stop lines, and the X with two Rs beside the sign that gives warning. */
function railMarks(e) {
	const at = e.rail.s;
	for (const dir of [0, 1]) {
		const sgn = dir === 0 ? 1 : -1, stop = at - sgn * signing.TRACK.stop, a = Math.max(centre(e, stop), 0.1) + 0.08, b = width(e, stop, sgn) - (e.bike ? 0.12 : strip(e, stop) + 0.05);
		const c0 = dir === 1 && blendHere(e, stop) && !e.sec.median ? 0.1 : a;
		if (e.rail.passive) teeth(e, stop, dir, c0, b);
		else band(e, Math.min(stop, stop - sgn * net.pack.railStop), Math.max(stop, stop - sgn * net.pack.railStop), sgn > 0 ? c0 : -b, sgn > 0 ? b : -c0);
		const { s: far, half } = e.rail.marks.find((m) => m.dir === sgn) || {};
		if (far === undefined) continue;
		for (let k = 0; k < e.sec.n; k++) {
			const o = centre(e, far) + (k + 0.5) * e.sec.w, w = e.sec.w * 0.4;
			const bar = (x0, x1, y0, y1) => { const s0 = far + sgn * y0, s1 = far + sgn * y1; band(e, Math.min(s0, s1), Math.max(s0, s1), Math.min(sgn * (o + x0), sgn * (o + x1)), Math.max(sgn * (o + x0), sgn * (o + x1))); };
			for (const y of [-half, half - 0.6]) bar(-e.sec.w / 2 + 0.15, e.sec.w / 2 - 0.15, y, y + 0.6);
			for (let i = 0; i < 14; i++) { const t = i / 14, x = lerp(-w, w, t + 0.036); for (const m of [1, -1]) bar(m * x - 0.2, m * x + 0.2, -3 + t * 6, -3 + (t + 1 / 14) * 6); }
			for (const m of [-1, 1]) {
				const x = m * w * 0.72 - 0.21;
				bar(x, x + 0.11, -0.95, 0.95); bar(x + 0.11, x + 0.36, 0.8, 0.95); bar(x + 0.11, x + 0.36, 0.0, 0.15); bar(x + 0.33, x + 0.43, 0.12, 0.84);
				for (let i = 0; i < 4; i++) bar(x + 0.14 + i * 0.07, x + 0.26 + i * 0.07, -0.24 * (i + 1), -0.24 * i);
			}
		}
	}
}
/** A yield line from a to b (3B.19): white triangles that point at whoever comes. */
function teeth(e, s, dir, a, b) {
	const sgn = dir === 0 ? 1 : -1, { base, gap } = signing.LINE.yield, n = Math.floor((b - a + gap) / (base + gap)), o0 = a + (b - a - n * base - (n - 1) * gap) / 2, S = chunkAt(e.path.at(s)).kit.get('paint_white');
	for (let k = 0; k < n; k++) {
		const o = o0 + k * (base + gap), v = [[s, o], [s - sgn * base * 1.5, o + base / 2], [s, o + base]].map(([t, w]) => { const p = onRoad(e, t, sgn * w, 0.012); return S.vert(p, UPN, [p[0], p[2]], [e.age, 0]); });
		S.tri(v[0], v[2], v[1]);
	}
}
function blendHere(e, s) { return e.ends.some((E, i) => E.lanes && E.lanes[0] && E.lanes[0].left && (i === 0 ? s : e.len - s) < (E.cut || 0) + E.L); }
/** Pavement arrows, about 2.9 m long, pointing the way the traffic goes. */
function arrow(e, s, o, dir, kind) {
	const sgn = dir === 0 ? 1 : -1, S = chunkAt(e.path.at(s)).kit.get('paint_white'), P = (f, r) => onRoad(e, clamp(s + sgn * f, e.st[0].s, e.st[e.st.length - 1].s), sgn * (o + r), 0.014);
	const m = kind === 'R' ? 1 : -1;
	const poly = (pts) => { const v = pts.map(([f, r]) => S.vert(P(f, r * m), UPN, [0, 0], [e.age, 0])); for (let i = 1; i < v.length - 1; i++) { if (m * 1 > 0) S.tri(v[0], v[i], v[i + 1]); else S.tri(v[0], v[i + 1], v[i]); } };
	poly([[-1.4, -0.15], [0.35, -0.15], [0.35, 0.05], [-1.4, 0.05]]);
	poly([[0.35, -0.15], [0.75, 0.0], [0.95, 0.3], [0.65, 0.3], [0.35, 0.05]]);
	poly([[0.2, 0.3], [1.35, 0.3], [0.78, 1.0]]);
}
/** ONLY, in the stretched letters drivers read at a shallow angle. */
function word(e, s, o, dir) {
	const sgn = dir === 0 ? 1 : -1, H = 2.4, W = 0.42, T = 0.11;
	const bar = (x0, x1, y0, y1) => { const a = s + sgn * (y0 * H), b = s + sgn * (y1 * H); band(e, Math.min(a, b), Math.max(a, b), Math.min(sgn * (o + x0), sgn * (o + x1)), Math.max(sgn * (o + x0), sgn * (o + x1))); };
	const x = (k) => -1.02 + k * 0.54;
	bar(x(0), x(0) + T, 0, 1); bar(x(0) + W - T, x(0) + W, 0, 1); bar(x(0), x(0) + W, 0, 0.1); bar(x(0), x(0) + W, 0.9, 1);
	bar(x(1), x(1) + T, 0, 1); bar(x(1) + W - T, x(1) + W, 0, 1); for (let k = 0; k < 6; k++) bar(x(1) + T + k * 0.034, x(1) + T + k * 0.034 + 0.06, 0.82 - k * 0.14, 1 - k * 0.14);
	bar(x(2), x(2) + T, 0, 1); bar(x(2), x(2) + W, 0, 0.1);
	bar(x(3) + W / 2 - T / 2, x(3) + W / 2 + T / 2, 0, 0.55); for (let k = 0; k < 5; k++) for (const m of [1, -1]) bar(x(3) + W / 2 + m * (0.02 + k * 0.034) - 0.04, x(3) + W / 2 + m * (0.02 + k * 0.034) + 0.04, 0.5 + k * 0.1, 0.62 + k * 0.1);
}
midblock.paint({ list: walks, band: bandOver, tactile, teeth });
log(`markings, and ${drawLoops(signals, net, { onRoad, chunkAt })} saw cuts over loops`);
put_by();

// ================================================================ street furniture
const hydrants = [], manholes = [];
if (transit) log('buses: ' + Object.entries({ ...buses.paint(transitCtx, transit), ...buses.furnish(transitCtx, transit) }).map(([k, v]) => `${k} ${Math.round(v * 10) / 10}`).join(', '));
const words = transit?.words || [];
schools.paint({ zones, word: buses.lettering(band), words, pack: net.pack });
const WIRE = [0.02, 0.02, 0.022];
const bikeCtx = { net, signals, chunkAt, onRoad, band, centre, strip, width, put, roadY, V3, solid, stAt, R2: r2, R3: r3 };
log('bicycles: ' + Object.entries(bikes.build(bikeCtx)).map(([k, v]) => `${k} ${Math.round(v * 10) / 10}`).join(', '));
put_by();
{
	// The signs, the lines and the lettering beside and on the streets, held to the MUTCD like the signals.
	const hung = [], KIND = { stop: 'bus', buslane: 'R3-11', busend: 'R3-12g' }, SIGN = { NTOR: 'R10-11', XBIKE: 'R3-7bP' };
	for (const c of chunks.values()) for (const l of c.labels) {
		const code = l.k === 'bike' ? SIGN[l.t] || l.t : KIND[l.k], z = signing.SIGNS[code];
		if (z && l.k !== 'stop') view.watch({ code, p: [l.p[0], l.p[2]], f: l.f, y: l.p[1], up: 0, w: z.w, h: z.h, where: `${code} at ${Math.round(l.p[0])}, ${Math.round(l.p[2])}` });
		if (z) hung.push({ code, up: l.p[1] - roadY([l.p[0], l.p[2]]) - KERB, w: z.w, h: z.h, under: code === 'R3-7bP', p: [l.p[0], l.p[2]], f: l.f, where: `${code} at ${Math.round(l.p[0])}, ${Math.round(l.p[2])}` });
	}
	const found = signing.check({ net, walks, crossings: guarded, waters: waters ? waters.list.flatMap((w) => w.crossings) : [], zones, signs, unmarked, pack: net.pack, hung, words, busLanes: transit?.laneSigns }), count = {}, shown = {};
	for (const f of found) count[`${f.level} ${f.rule}`] = (count[`${f.level} ${f.rule}`] || 0) + 1;
	log(`MUTCD: ${signs.length + hung.length} signs and the lines checked ${JSON.stringify(count)}`);
	for (const f of found) if (f.level === 'must' || (shown[f.rule] = (shown[f.rule] || 0) + 1) <= 6 || process.argv.includes('--all')) console.log('   ', f.level, f.rule, f.text);
	if (found.some((f) => f.level === 'must')) process.exit(2);
}
const chains = [], lamps = [];
/** Behind the lots: poles and wires along one side, bins along both. */
function alleyThings(e) {
	const a = (e.ends[0].cut || 0) + 8, b = e.len - (e.ends[1].cut || 0) - 8, n = Math.max(1, Math.round((b - a) / 42)), ps = [];
	if (b < a) return;
	const spot = (s, side, o) => e.path.offset(s, side * (width(e, s, side) + o)), f = (s, side) => mul(right(e.path.dir(s)), -side);
	for (let k = 0; k <= n; k++) {
		const s = lerp(a, b, k / n), p = spot(s, 1, 0.55), y = roadY(p), lit = k % 2 === 1;
		if (!clear(p, 1.6)) continue;
		if (lit) lamps.push({ t: 'wood', p, y, f: f(s, 1), e: e.id, reach: 2.4, up: 8.82 });
		(chunkAt(p).poles ||= []).push(p);
		chunkAt(p).boxes.push(p[0], y + 3, p[1], 0.14, 3, 0.14, 0);
		ps.push([p, y, f(s, 1), lit]);
	}
	if (ps.length) chains.push({ e, ps });
	for (const side of [1, -1]) for (let s = a + 5; s < b; s += R.range(9, 26)) { const p = spot(s, side, 0.9); if (!ps.some((q) => dist(q[0], p) < 1.5)) put(LOOK.alley[0], p, roadY(p), f(s, side), 1, ...LOOK.alley.slice(1)); }
}
for (const e of net.edges) {
	if (e.cls === 'ramp' || e.cls === 'alley') { if (e.cls === 'alley') alleyThings(e); continue; }
	const D = e.district, town = D === 'downtown' || D === 'mill', a = (e.ends[0].xw ? e.ends[0].xw[1] : e.ends[0].cut || 0) + 3.5, b = e.len - (e.ends[1].xw ? e.ends[1].xw[1] : e.ends[1].cut || 0) - 3.5;
	// Lamps, poles and trees stand further back at a bus stop: the tail of a bus swings out over the curb as it leaves.
	const spot = (s, side, o) => { if (o < 1 && transit?.zone(e, s - 4, s + 4, side > 0 ? 0 : 1)) o += 0.9; const w = width(e, s, side), p = add(e.path.at(s), mul(right(e.path.dir(s)), side * (w + o))); return p; };
	const foot = (s, side) => (e.rural ? 1.6 : 0.6), facing = (s, side) => mul(right(e.path.dir(s)), -side);
	// `dice`: whoever draws from them only where it is free does not count the way into the yard of containers, which clears itself.
	const free = (s, side, r, dice = false) => !(e.rail && Math.abs(s - e.rail.s) < 9 + r) && !(e.drives || []).some((d) => !(dice && d.cross) && !(dice === true && d === depot?.drive) && d.side === side && Math.abs(d.s - s) < d.hw + r) && !isBridge(e.path.at(s)) && !(e.over || []).some((t) => Math.abs(t - s) < 3 + r);
	const topY = (p) => roadY(p) + (e.rural ? 0 : KERB);
	/** Where a pole goes that would stand at `s`: a little along the street if it hid a sign there. */
	const beside = (s, side, o, ok, far = 6) => { const at = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10].filter((t) => t * 1.5 <= far).flatMap((t) => [s + t * 1.5, s - t * 1.5]).filter((q) => q >= a - 0.01 && q <= b + 0.01); return at.find((q) => ok(q) && !view.hides(post('pole', spot(q, side, o), topY(spot(q, side, o)), 0.15))) ?? null; };
	if (town) {
		for (const side of [1, -1]) for (let from = a + (side > 0 ? 2 : 14); from < b; from += 26) { const s = beside(from, side, 0.6, (q) => clear(spot(q, side, 0.6), 2.5) && !(e.drives || []).some((d) => !d.cross && d.side === side && Math.abs(d.s - q) < d.hw + 0.5)); if (s === null) continue; put('light_acorn', spot(s, side, 0.6), topY(spot(s, side, 0.6)), facing(s, side)); lamps.push({ t: 'acorn', p: spot(s, side, 0.6), y: topY(spot(s, side, 0.6)), f: facing(s, side), e: e.id, reach: 0, up: 3.5 }); }
		for (const side of [1, -1]) for (let s = a + 9; s < b; s += 21) if (e.sec.walk >= 3 && R() < 0.6 && clearDice(spot(s, side, 0.8), 3)) tree(spot(s, side, 0.85), trees.town, topY(spot(s, side, 0.8)));
		if (R() < 0.5 && b > a + 8) put('bin', spot(a + 3, 1, 0.7), topY(spot(a + 3, 1, 0.7)), facing(a, 1));
		if (R() < 0.4 && b > a + 16) put('bench', spot(a + 12, -1, 1.4), topY(spot(a + 12, -1, 1.4)), mul(facing(a, -1), 1));
	} else if (e.cls === 'major' && !e.rural) {
		for (let from = a, side = 1; from < b; from += 34, side = -side) { const s = beside(from, side, 0.7, (q) => free(q, side, 1) && clear(spot(q, side, 0.7), 4)); if (s === null) continue; put('light_cobra', spot(s, side, 0.7), topY(spot(s, side, 0.7)), facing(s, side)); lamps.push({ t: 'cobra', p: spot(s, side, 0.7), y: topY(spot(s, side, 0.7)), f: facing(s, side), e: e.id, reach: 2.5, up: 9.32 }); }
	} else if (buried(MAP, e)) {
		// The lines are under the ground here, and the lamps stand on steel poles.
		for (let from = a, side = 1; from < b; from += 46, side = -side) { const s = beside(from, side, 0.7, (q) => free(q, side, 1) && clear(spot(q, side, 0.7), 4)); if (s === null) continue; const p = spot(s, side, 0.7); put('light_cobra', p, topY(p), facing(s, side)); lamps.push({ t: 'cobra', p, y: topY(p), f: facing(s, side), e: e.id, reach: 2.5, up: 9.32 }); }
	} else {
		// Wooden poles down one side, wired from one to the next; every third carries a lamp.
		const side = hash2(e.name.charCodeAt(0), e.name.length, 4) < 0.5 ? 1 : -1, ps = [];
		const n = Math.max(1, Math.round((b - a) / 40));
		for (let k = 0; k <= n; k++) {
			let s = lerp(a, b, n === 0 ? 0.5 : k / n);
			const ok = (q) => free(q, side, 0.5) && clear(spot(q, side, foot(q, side)), 1.6), open = beside(s, side, foot(s, side), ok, 15);
			if (open !== null) s = open;
			else for (const t of [0, 4, -4, 7, -7]) if (ok(clamp(s + t, a, b))) { s = clamp(s + t, a, b); break; }
			// Rather a longer span of wire than a sign that nobody sees.
			if (open === null && (ps.length || k < n) && view.hides(post('pole', spot(s, side, foot(s, side)), topY(spot(s, side, foot(s, side))), 0.15))) continue;
			if (b < a || !free(s, side, 0.4)) continue;
			const p = spot(s, side, foot(s, side)), y = topY(p);
			const lit = k % (['urban', 'industrial', 'office', 'retail'].includes(D) ? 2 : 3) === 0 && !e.rural;
			if (lit) lamps.push({ t: 'wood', p, y, f: facing(s, side), e: e.id, reach: 2.4, up: 8.82 });
			(chunkAt(p).poles ||= []).push(p);
			chunkAt(p).boxes.push(p[0], y + 3, p[1], 0.14, 3, 0.14, 0);
			ps.push([p, y, facing(s, side), lit]);
		}
		if (ps.length) chains.push({ e, ps });
	}
	if (LOOK.avenue) { if (!e.rural && !town) LOOK.avenue(lend, e, a, b, { spot, free: (s, side, r) => free(s, side, r, 'walk'), clear: clearDice, topY }); }
	else if (!e.rural && !town && e.sec.verge > 0.9) for (const side of [1, -1]) for (let s = a + 12; s < b - 4; s += R.range(16, 34)) if (free(s, side, 2.5, true) && R() < (D === 'suburb' ? 0.4 : 0.3)) { const p = spot(s, side, e.sec.verge / 2 + 0.15); if (clearDice(p, 6) && !(chunkAt(p).poles || []).some((q) => dist(q, p) < 5)) tree(p, trees.street, topY(p)); }
	if (!e.rural && R() < 0.35 && b > a) { const s = lerp(a, b, 0.5), side = R() < 0.5 ? 1 : -1; if (free(s, side, 1) && !transit?.zone(e, s - 1, s + 1, side > 0 ? 0 : 1)) { put('hydrant', spot(s, side, 0.75), topY(spot(s, side, 0.75)), facing(s, side)); hydrants.push({ e, s, side, p: spot(s, side, 0.75), y: topY(spot(s, side, 0.75)), f: facing(s, side) }); } }
	if (!e.rural) for (const [s, side] of [[a - 0.5, 1], [b + 0.5, -1]]) if (s > e.st[0].s && s < e.st[e.st.length - 1].s) { const o = side * (width(e, s, side) - 0.36), q = onRoad(e, s, o); put('basin', [q[0], q[2]], q[1], facing(s, side)); }
	if (R() < 0.55 && e.len > 50) { const s = lerp(a, b, R()), q = onRoad(e, clamp(s, e.st[0].s, e.st[e.st.length - 1].s), R.range(-0.4, 0.4) * e.sec.w + e.sec.w / 2); put('manhole', [q[0], q[2]], q[1], [1, 0]); manholes.push({ e, s: clamp(s, e.st[0].s, e.st[e.st.length - 1].s), q }); }
	if (['major', 'main'].includes(e.cls) && R() < 0.16 && b - a > 30 && !e.rural && !transit) { const s = b - 12, w = e.sec.verge + e.sec.walk + 1.3; if (free(s, 1, 3) && lot(spot(s, 1, w), facing(s, 1), 1.8, 0.8)) { put('shelter', spot(s, 1, w), topY(spot(s, 1, w)), facing(s, 1)); } }
}
// ================================================================ the power grid
// Beside the sidewalk, clear of driveways, signs and hydrants.
const byWalk = (e, s, side, o, hw) => {
	if (s < 4 || s > e.len - 4 || isBridge(e.path.at(s)) || (e.drives || []).some((d) => d.side === side && Math.abs(d.s - s) < d.hw + hw + 0.6)) return null;
	const p = add(e.path.at(s), mul(right(e.path.dir(s)), side * (width(e, s, side) + e.sec.verge + e.sec.walk + o))), f = mul(right(e.path.dir(s)), -side);
	// The strip along a street counts as the street's own (1): only what stands on a lot (2) is in the way.
	for (const [i, j] of [[0, 0], [hw, hw], [-hw, hw], [hw, -hw], [-hw, -hw]]) { const q = add(add(p, mul(right(f), i)), mul(f, j)); if (occ[oi(q[1]) * NO + oi(q[0])] === 2) return null; }
	if (hydrants.some((h) => dist(h.p, p) < 2.5) || !clear(p, 2.5)) return null;
	mark(p, 0.8, 2);
	return { p, y: roadY(p) + KERB - 0.02, f };
};
const loops = layLoops({
	net, MAP, put, log, buildings,
	spot: byWalk,
});
for (const q of loops.gear) chunkAt(q.p).boxes.push(q.p[0], q.y + 0.73, q.p[1], 0.96, 0.73, 0.8, Math.atan2(-q.f[0], -q.f[1]));
const grid = yards.length ? buildGrid({
	buried: loops,
	net, yards, chains, lamps, houses, buildings, signals, HALF, log, put,
	premises: premises.map((q) => ({ p: [q.origin[0] + (q.box[0] + q.box[2]) / 2, q.origin[2] + (q.box[1] + q.box[3]) / 2], f: [0, q.north ? -1 : 1], hw: (q.box[2] - q.box[0]) / 2, hd: (q.box[3] - q.box[1]) / 2, h: q.box[4] + 1, d: 'site', id: q.id })),
	// A free spot in the sidewalk of a street, or a free one behind the buildings, taken at once.
	spot: (e, s, side, o) => {
		if (!e) { const p = s, f = side; if (!lot(p, f, 1.1, 1.0)) return null; lot(p, f, 1.1, 1.0, true); return { p, y: roadY(p) + 0.02, f }; }
		if (isBridge(e.path.at(s)) || e.sec.walk < 2) return null;
		const p = add(e.path.at(s), mul(right(e.path.dir(s)), side * (width(e, s, side) + o)));
		return { p, y: roadY(p) + KERB, f: mul(right(e.path.dir(s)), -side) };
	},
}) : null;
const high = grid ? layHigh({ MAP, net, yards, poles: grid.data.poles, spot: byWalk, room: (p, r) => { for (let j = oi(p[1] - r); j <= oi(p[1] + r); j++) for (let i = oi(p[0] - r); i <= oi(p[0] + r); i++) if (occ[j * NO + i] === 2 && dist([(i + 0.5) * OS - HALF, (j + 0.5) * OS - HALF], p) > 3.2) return false; return clear(p, r + 1) && Math.abs(roadY(p) - landY(p[0], p[1])) < 0.6; }, put, log, solid: (p, y, w, h, d, f) => chunkAt(p).boxes.push(p[0], y, p[1], w, h, d, Math.atan2(-f[0], -f[1])) }) : null;
if (high) grid.data.high = high;
if (grid && towers) grid.data.towers = towers.data;
if (grid) dressPoles({
	hides: (p, r) => view.hides(post('pole', p, roadY(p) + KERB, r)),
	G: grid.data, net, region: LOOK.id, put, log,
	// In the strip that the poles of a street stand in, away from its corners and driveways.
	room: (p, r, e, name, f, foot, pole) => {
		let s = 0, d = Infinity;
		for (let q = 0; q <= e.len; q += 0.5) { const k = dist(e.path.at(q), p); if (k < d) { d = k; s = q; } }
		const end = (k) => Math.max(e.ends[k].xw?.[1] || 0, e.ends[k].cut || 0) + 1.2;
		return s > end(0) && s < e.len - end(1) && !isBridge(p) && clear(p, r) && !(e.drives || []).some((q) => Math.abs(q.s - s) < q.hw + r) && !hydrants.some((h) => dist(h.p, p) < r) && !((ks) => ks.some((k) => view.hides(k, [...ks.filter((q) => q !== k), post('pole', pole, roadY(pole) + KERB, 0.165)])))(columns(name, foot, roadY(foot) + KERB, right(f), mul(f, -1)));
	},
});
// Street signs, and street names over the first STOP sign of each corner; and at signals, see names.mjs.
const over = (p) => paved(p).in, named = [];
signals.forEach((s, i) => names.overhead(s, net.signals[i].legs));
for (const q of signs) {
	const label = (k, up, f, t = '', more = {}) => chunkAt(q.p).labels.push({ k, t, p: [q.p[0], q.y + up, q.p[1]].map(r2), f: f.map(r3), ...more });
	if (q.cross) {
		const off = q.cross.beacon && (q.role === 'curb' || q.role === 'isle') ? 0.074 : q.code.startsWith('OM') || q.role === 'nose' ? 0.02 : 0.026;
		if (q.post) put(q.role === 'nose' ? 'sign_post' : q.role === 'yield' ? 'sign_post_36' : 'sign_post_42', q.p, q.y, q.f);
		label('sign', q.up, q.f, signing.faceOf(q), { p: [q.p[0] + q.f[0] * off, q.y + q.up, q.p[1] + q.f[1] * off].map(r3), w: r3(q.w), h: r3(q.h) });
	}
	else if (q.zone) {
		// A board of its own size, one post behind them all, and none where a beacon stands over it: that has its own.
		const top = Math.max(...signs.filter((k) => k.p === q.p).map((k) => k.up + k.h / 2));
		const round = q.role === 'limit' && q.zone.ways.some((w) => w.begin?.p === q.p && w.begin.beacon), off = round ? 0.074 : 0.026;
		if (q.post && !round) put(top > 3.9 ? 'sign_post_42' : 'sign_post_36', q.p, q.y, q.f);
		label('sign', q.up, q.f, signing.faceOf(q), { p: [q.p[0] + q.f[0] * off, q.y + q.up, q.p[1] + q.f[1] * off].map(r3), w: r3(q.w), h: r3(q.h) });
	}
	else if (q.code.startsWith('R2-1')) { put('sign_post', q.p, q.y, q.f); label('speed', q.up, q.f, q.text, q.code === 'R2-1' ? {} : { size: 36 }); }
	else if (q.code === 'R1-3P') label('allway', q.up, q.f);
	else if (/^(R3-2|R4-7|R6-1|OM3|R1-2|R15-1|W8-18)/.test(q.code)) { if (q.post !== false) put('sign_post', q.p, q.y, q.f); label('sign', q.up, q.f, q.code.split(' ')[0], { p: [q.p[0] + q.f[0] * 0.02, q.y + q.up, q.p[1] + q.f[1] * 0.02].map(r3), w: r3(q.w), h: r3(q.h), ...(q.dir && { d: q.dir }) }); }
	else if (q.code.startsWith('R1-1')) {
		put(q.code === 'R1-1' ? 'sign_stop' : 'sign_stop_wide', q.p, q.y + q.up - signing.SIGNS[q.code].up, q.f);
		const n = q.node, i = n.legs.indexOf(q.leg), top = q.up + q.h / 2 + 0.018;
		if (n.named) continue;
		n.named = true;
		const o = n.legs.find((l) => l.e.name !== q.e.name) || n.legs[(i + 1) % n.legs.length];
		for (const b of names.onStop(q, q.leg, o, top, over)) { named.push({ ...b, p: q.p, y: q.y, where: `${q.e.name} at ${o.e.name}` }); label('street', b.up, b.f, b.t, { c: b.c, s: b.s, w: r3(b.w), ...(b.o && { o: r3(b.o) }) }); }
	}
}

// ================================================================ the freeway
if (MAP.freeway) for (let z = fwy.a; z < fwy.b; z += 10) {
	const row = (zz, o, up = 0) => { const q = fwy.at(zz, o); return [q[0], fwyY(zz) + up, q[1]]; }, c = chunkAt(fwy.mid(z, 5)), left = fwy.left(z);
	const quad = (mat, a, b, u2, up = 0, hard = false) => { const k = [row(z, a, up), row(z, b, up), row(z + 10, b, up), row(z + 10, a, up)]; c.kit.get(mat).quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), u2, UPN); c.far.get(mat === 'asphalt' ? 'asphalt' : 'none').quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), u2, UPN); if (hard) { solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); } };
	for (const m of [1, -1]) {
		const A = (a, b) => m > 0 ? [a, b] : [-b, -a];
		quad('asphalt', ...A(2.5, FWY_HALF), [0.35, 0], 0, true);
		{
			// The bank beside it begins lower than the pavement.
			const [a, b] = A(FWY_HALF, FWY_HALF + 1.2), bed = LOOK.verge({ name: 'freeway' }, landAt(fwy.mid(z, 5))), foot = (zz, o) => { const v = row(zz, o, -0.36), low = landY(v[0], v[2]) - 0.05; return Math.abs(o) < FWY_HALF + 0.1 ? row(zz, o) : low < v[1] && low > v[1] - 3.5 ? [v[0], low, v[2]] : v; };
			const k = [foot(z, a), foot(z, b), foot(z + 10, b), foot(z + 10, a)];
			c.kit.get('grass').quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), bed, UPN);
			solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]);
			// Where a ramp has cut the ground away beside it the bank goes on down to it, lit as the rest of it.
			const out = mul(left, m), edge = m > 0 ? [k[1], k[2]] : [k[0], k[3]];
			for (let i = 0; i < 4; i++) {
				const on = (t) => edge[0].map((v, j) => lerp(v, edge[1][j], t)), foot2 = (v) => { const q = [v[0] + out[0] * 0.8, v[2] + out[1] * 0.8]; return V3(q, Math.min(v[1] - 0.05, landY(...q) - 0.05)); }, p = on(i / 4), q = on((i + 1) / 4);
				if (Math.max(...[p, q].map((v) => v[1] - landY(v[0], v[2]))) > 0.3) flank(c, 'grass', bed, p, q, foot2(q), foot2(p), out, UPN);
			}
		}
		quad('paint_yellow', ...A(4.3, 4.45), [0.3, 0], 0.012);
		quad('paint_white', ...A(4.4 + 11.1, 4.55 + 11.1), [0.3, 0], 0.012);
		if ((z / 10) % 1 === 0) { const L = (q, w) => { const k = [row(z, q, 0.012), row(z, q + 0.12, 0.012), row(z + 3, q + 0.12, 0.012), row(z + 3, q, 0.012)]; c.kit.get('paint_white').quad(k[0], k[1], k[2], k[3], null, [0.3, 0], UPN); void w; }; for (const q of [4.4 + 3.7, 4.4 + 7.4]) L(m * q); }
	}
	// The barrier down the middle.
	const kit = c.kit.get('concrete');
	for (const m of [1, -1]) { const k = m > 0 ? [row(z + 10, 0.1, 0.85), row(z, 0.1, 0.85), row(z, 0.35, 0), row(z + 10, 0.35, 0)] : [row(z, -0.1, 0.85), row(z + 10, -0.1, 0.85), row(z + 10, -0.35, 0), row(z, -0.35, 0)]; kit.quad(k[0], k[1], k[2], k[3], k.map((v) => [fwy.path ? fwy.s([v[0], v[2]]) : v[2], v[1]]), [0.5, 0], [m * left[0], 0.2, m * left[1] + 0]); solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); }
	kit.quad(row(z, -0.1, 0.85), row(z, 0.1, 0.85), row(z + 10, 0.1, 0.85), row(z + 10, -0.1, 0.85), null, [0.5, 0], UPN);
	quad('concrete', -2.5, 2.5, [0.6, 0], 0.0, true);
}

// ================================================================ the railroad
for (const { rail, railY, crossings } of tracks) {
	const BALLAST = [0.33, 0.32, 0.30], TIE = [0.17, 0.13, 0.10], STEEL = [0.36, 0.30, 0.26], SHINE = [0.62, 0.62, 0.63], PANEL = [0.47, 0.465, 0.45];
	const at = (z, o, up = 0) => { const q = rail.across(z, o); return [q[0], railY(z) + up, q[1]]; };
	// Where a street crosses at a slant more of the track is under it, and more yet for the width of the track.
	const slant = (x) => { if (!rail.path) return [1, 0]; const c = Math.abs(dot(right(x.e.path.dir(x.s)), rail.way(x.at))); return [1 / c, 1.95 * Math.sqrt(1 - c * c) / c]; };
	const quad = (S, a, b, c, d, col, rough = 0.95) => S.quad(a, b, c, d, Array(4).fill([col[0], col[1]]), [col[2], rough]);
	const over = (z) => crossings.find((x) => { const [k, more] = slant(x); return Math.abs(z - x.at) < (width(x.e, x.s, z > x.at === dot(right(x.e.path.dir(x.s)), rail.way(x.at)) > 0 ? 1 : -1) + x.e.sec.verge + x.e.sec.walk + 0.6) * k + more; });
	for (let z = rail.a; z < rail.b; z += 5) {
		const c = chunkAt(rail.at(z + 2.5)), S = c.kit.get('flat'), F = c.far.get('flat'), z1 = z + 5;
		for (const [K, near] of [[S, true], [F, false]]) {
			const top = near ? -0.2 : -0.12;
			for (const [o0, y0, o1, y1] of [[-3.4, -0.75, -1.75, top], [-1.75, top, 1.75, top], [1.75, top, 3.4, -0.75]]) quad(K, at(z, o1, y1), at(z, o0, y0), at(z1, o0, y0), at(z1, o1, y1), BALLAST, 0.98);
		}
		for (const m of [-0.753, 0.753]) {
			quad(S, at(z, m + 0.036), at(z, m - 0.036), at(z1, m - 0.036), at(z1, m + 0.036), SHINE, 0.3);
			for (const q of [-1, 1]) { const o = m + q * 0.036, k = [at(z, o), at(z1, o), at(z1, o + q * 0.03, -0.18), at(z, o + q * 0.03, -0.18)]; if (q > 0) quad(S, k[0], k[1], k[2], k[3], STEEL, 0.7); else quad(S, k[1], k[0], k[3], k[2], STEEL, 0.7); }
		}
		for (let t = z; t < z1 - 0.01; t += 0.625) {
			if (over(t)) continue;
			const A = at(t, 1.3, -0.15), B = at(t, -1.3, -0.15), C = at(t + 0.23, -1.3, -0.15), D = at(t + 0.23, 1.3, -0.15), low = (p) => [p[0], p[1] - 0.07, p[2]];
			quad(S, A, B, C, D, TIE); quad(S, B, A, low(A), low(B), TIE); quad(S, D, C, low(C), low(D), TIE);
		}
	}
	// Concrete panels where the streets cross, with the rails let into them.
	for (const x of crossings) {
		const [slope, more] = slant(x), wide = (sd) => (width(x.e, x.s, sd) + x.e.sec.verge + x.e.sec.walk + 0.5) * slope + more, z0 = x.at, up = dot(right(x.e.path.dir(x.s)), rail.way(z0)) > 0;
		const a = z0 - (up ? wide(-1) : wide(1)), b = z0 + (up ? wide(1) : wide(-1)), c = chunkAt(x.p), S = c.kit.get('flat');
		for (let z = a; z < b - 0.01; z += (b - a) / Math.ceil((b - a) / 2.4)) {
			const z1 = z + (b - a) / Math.ceil((b - a) / 2.4) - 0.02;
			for (const [o0, o1, col, y] of [[-1.95, -0.86, PANEL, 0.016], [-0.86, -0.64, [0.05, 0.05, 0.05], 0.014], [-0.64, 0.64, PANEL, 0.016], [0.64, 0.86, [0.05, 0.05, 0.05], 0.014], [0.86, 1.95, PANEL, 0.016]]) {
				const k = [at(z, o1, y), at(z, o0, y), at(z1, o0, y), at(z1, o1, y)];
				quad(S, k[0], k[1], k[2], k[3], col, 0.9);
			}
			for (const m of [-0.753, 0.753]) quad(S, at(z, m + 0.036, 0.02), at(z, m - 0.036, 0.02), at(z1 + 0.02, m - 0.036, 0.02), at(z1 + 0.02, m + 0.036, 0.02), SHINE, 0.3);
		}
		solid(c, at(a, -1.95), at(b, -1.95), at(b, 1.95)); solid(c, at(a, -1.95), at(b, 1.95), at(a, 1.95));
	}
	log('railroad');
}
waters?.draw({ chunkAt, solid, landY });
put_by();

// ================================================================ woods, then the ground itself
for (const k of under) if (occ[k] === 3) occ[k] = 0;
for (let j = 0; j < NC * 20; j++) for (let i = 0; i < NC * 20; i++) {
	const x = -HALF + (i + 0.5) * 10 + (hash2(i, j, 1) - 0.5) * 8, z = -HALF + (j + 0.5) * 10 + (hash2(i, j, 2) - 0.5) * 8;
	const D = districtAt([x, z]), wood = noise(x / 210, z / 210, 33);
	if (LOOK.wild) { LOOK.wild(lend, [x, z], i, j, landAt([x, z])); continue; }
	const p = MAP.trees !== undefined ? MAP.trees : D === 'rural' ? (wood > 0.3 ? 0.62 : 0.03) : D === 'suburb' ? (wood > 0.45 ? 0.5 : 0.1) : ['retail', 'office', 'industrial'].includes(D) ? (wood > 0.56 ? 0.4 : 0.02) : D === 'urban' ? 0.09 : 0.015;
	if (hash2(i, j, 3) < p && lot([x, z], [1, 0], 1.6, 1.6)) tree([x, z], trees.wood);
}
if (depot) {
	const { m, f, p, back, deep } = depot, r = right(f), inside = (x, z) => { const d = [x - m[0], z - m[1]], u = Math.abs(dot(d, r)), v = dot(d, f); return (u < 40 && Math.abs(v) < 28) || (u < 6.7 && v > 0 && v < 26 + deep + back); };
	for (const c of chunks.values()) {
		for (const k of Object.keys(c.inst)) if (/^(tree_|bush)/.test(k)) { const l = c.inst[k], keep = []; for (let i = 0; i < l.length; i += 16) if (!inside(l[i + 3], l[i + 11])) for (let j = 0; j < 16; j++) keep.push(l[i + j]); if (keep.length !== l.length) c.inst[k] = keep; }
		if (c.far.trees) c.far.trees = c.far.trees.filter(([x, z]) => !inside(x, z));
	}
	if (!lot(m, f, 37, 25)) throw new Error('something came to stand where the yard of containers is to be');
	lot(m, f, 38, 26, true); lot(add(p, mul(f, -(back + deep / 2))), f, 4.2, deep / 2, true);
	layYard({ ...lend, landY2: lieY, Shape }, { m, f, p, back, deep });
}
const wet = (c) => Math.abs((c.i + 0.5) * CHUNK - HALF - riverX((c.j + 0.5) * CHUNK - HALF)) < 330;
// Their places among the materials of each square; the ground itself comes with `ground`.
for (const c of chunks.values()) { for (const kit of [c.kit, c.far]) { kit.get('ground'); if (wet(c)) kit.get('water'); } c.far.get('canopy'); }
/** The ground of one square, its water and its far trees: drawn last of all, when the square is written. */
function ground(c) {
	const x0 = c.i * CHUNK - HALF, z0 = c.j * CHUNK - HALF, S = c.kit.get('ground'), F = c.far.get('ground');
	const n = CHUNK / STEP, ids = [];
	const nrm = (x, z) => { const h = 5, a = landY(x - h, z), b = landY(x + h, z), p = landY(x, z - h), q = landY(x, z + h); return norm3([a - b, 2 * h, p - q]); };
	const open = (x, z) => LOOK.soil([x, z], districtAt([x, z]), landAt([x, z]), lend);
	// The track that the trucks of the power company have worn beside the big lines.
	const plain = (x, z) => { const s = open(x, z), d = towers && landAt([x, z]) === 'rural' ? towers.track([x, z]) : 9; return d < 5.5 ? [lerp(0.1, s[0], smooth(2, 5.5, d)), lerp(0.9, s[1], smooth(2, 5.5, d))] : s; },  soil = banks ? (x, z) => banks.soil(x, z, plain(x, z)) : plain;
	for (let b = 0; b <= n; b++) for (let a = 0; a <= n; a++) { const x = x0 + a * STEP, z = z0 + b * STEP; ids.push(S.vert([x, landY(x, z), z], nrm(x, z), [x, z], soil(x, z))); }
	for (let b = 0; b < n; b++) for (let a = 0; a < n; a++) {
		if (banks?.cell(x0 + a * STEP, z0 + b * STEP, S, (...t) => solid(c, ...t), soil)) continue;
		const k = b * (n + 1) + a, q = [k, k + 1, k + n + 2, k + n + 1].map((v) => ids[v]);
		S.tri(q[0], q[1], q[2]); S.tri(q[0], q[2], q[3]);
		const P = q.map((v) => S.v.slice(v * 10, v * 10 + 3));
		solid(c, P[0], P[1], P[2]); solid(c, P[0], P[2], P[3]);
	}
	// The distance: a coarser grid, sunk a little so near ground always covers it.
	const m = 8, fi = [];
	for (let b = 0; b <= m; b++) for (let a = 0; a <= m; a++) { const x = x0 + a * CHUNK / m, z = z0 + b * CHUNK / m, r = Math.max(landY(x, z), Math.abs(landY(x, z) - roadY([x, z])) < 0.6 ? roadY([x, z]) - 0.1 : -99); fi.push(F.vert([x, r, z], nrm(x, z), [x, z], soil(x, z))); }
	for (let b = 0; b < m; b++) for (let a = 0; a < m; a++) { const k = b * (m + 1) + a; F.tri(fi[k], fi[k + 1], fi[k + m + 2]); F.tri(fi[k], fi[k + m + 2], fi[k + m + 1]); }
	if (banks) { if (wet(c)) for (const kit of [c.kit, c.far]) banks.water(x0, z0, CHUNK, kit, kit === c.far); } else if (wet(c)) for (const kit of [c.kit, c.far]) kit.get('water').quad([x0, WATER, z0], [x0 + CHUNK, WATER, z0], [x0 + CHUNK, WATER, z0 + CHUNK], [x0, WATER, z0 + CHUNK], null, [0, 0], UPN);
	// Far trees are lumps: enough of them to keep the woods full.
	const T = c.far.trees || [];
	delete c.far.trees;
	const L = c.far.get('canopy'), step = Math.max(1, Math.round(T.length / 70));
	for (let k = 0; k < T.length; k += step) {
		const [x, z, y, s] = T[k], g = Math.min(1.7, Math.sqrt(step)), w = 3.4 * s * g, h = 10.5 * s, sh = 0.7 + hash2(k, c.i, c.j) * 0.5;
		if (LOOK.far) { LOOK.far(L, T[k], k, g, sh); continue; }
		const top = L.vert([x, y + h * 1.03, z], [0, 1, 0], [sh, 0]), bot = L.vert([x, y + h * 0.16, z], [0, -1, 0], [sh * 0.6, 0]);
		const ring = [0, 1, 2, 3, 4].map((q) => { const a = q * 1.2566 + k; return L.vert([x + Math.cos(a) * w, y + h * 0.58, z + Math.sin(a) * w], [Math.cos(a) * 0.9, 0.4, Math.sin(a) * 0.9], [sh, 0]); });
		for (let q = 0; q < 5; q++) { L.tri(top, ring[q], ring[(q + 1) % 5]); L.tri(bot, ring[(q + 1) % 5], ring[q]); }
	}
}
// Roads in the distance.
for (const e of net.edges) {
	const ss = e.path.stations(0, e.len, 26);
	for (let i = 0; i < ss.length - 1; i++) {
		const f = (s, o) => { const p = e.path.offset(s, o); return [p[0], (e.y ? e.y(s) : roadY(p)) + 0.05, p[1]]; }, a = ss[i], b = ss[i + 1], k = [f(a, -width(e, a, -1)), f(b, -width(e, b, -1)), f(b, width(e, b, 1)), f(a, width(e, a, 1))];
		chunkAt(e.path.at((a + b) / 2)).far.get('asphalt').quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), [e.age, 0], UPN);
	}
}
log('ground and woods');

const water = buildWater({ net, width, onRoad, roadY, landY, put, lot, clear, chunkAt, isBridge, hydrants, manholes, KERB, HALF, log, MAP, spot: byWalk });
const purple = layPurple({ MAP, net, pipes: water.pipes, width, onRoad, isBridge, spot: byWalk, put, log, solid: (p, y, w, h, f) => chunkAt(p).boxes.push(p[0], y, p[1], w, h, w, Math.atan2(-f[0], -f[1])) });
if (purple) water.purple = purple;

// ================================================================ parking along the curb
// Last of all, among everything that stands on the sidewalk by now; its check is the last one before anything is written.
const UPRIGHT = /^(light_|pole_|tree_|line_|pad_|vault|hydrant|bench|bin|shelter|sign_|mailbox|bike_)/;
const near2 = (l, p, r) => { for (let i = 0; i < l.length; i += 16) if (Math.hypot(l[i + 3] - p[0], l[i + 11] - p[1]) < r) return true; return false; };
const stands = (p, r = 0.6) => {
	for (const c of new Set([[0, 0], [2, 0], [-2, 0], [0, 2], [0, -2]].map((d) => chunkAt(add(p, d))))) {
		for (const s of c.sigs || []) if (dist(s, p) < r) return true;
		for (const k of Object.keys(c.inst)) if (UPRIGHT.test(k) && near2(c.inst[k], p, k.startsWith('tree_') ? Math.max(r, 1.6) : r)) return true;
	}
	return false;
};
// On the line between two squares the rounded place in the file could be in the other one.
const onLine = (p) => p.some((v) => Math.abs((v + HALF) / CHUNK - Math.round((v + HALF) / CHUNK)) * CHUNK < 0.02);
const parkCtx = { net, width, centre, isBridge, transit, water, roadY, KERB, band, put, onRoad, chunkAt, cars: CARS, paint: PAINT, taken: (p, r) => stands(p, r) || onLine(p) || view.hides(post('parking sign', p, roadY(p) + KERB, 0.15)), keep: (p) => (chunkAt(p).sigs ||= []).push(p) };
const curbs = parking.plan(parkCtx), picture = parking.draw(curbs, parking.fonts());
{
	const found = parking.check(curbs), count = {}, shown = {};
	for (const f of found) count[`${f.level} ${f.rule}`] = (count[`${f.level} ${f.rule}`] || 0) + 1;
	log(`MUTCD: ${curbs.posts.length} posts with parking signs checked ${JSON.stringify(count)}`);
	for (const f of found) if ((shown[f.level + f.rule] = (shown[f.level + f.rule] || 0) + 1) <= (f.level === 'must' ? 40 : 6) || process.argv.includes('--all')) console.log('   ', f.level, f.rule, f.text);
	if (found.some((f) => f.level === 'must')) process.exit(2);
}
if (grid) clearWires({ G: grid.data, squares: () => chunks.values(), signals, put, log });
if (grid && towers) {
	const P = grid.data.poles, H = grid.data.high, top = (i) => [H.at[i * 6], H.at[i * 6 + 1] + 20, H.at[i * 6 + 2]], tops = [];
	for (let i = 0; i < (H?.spans.length || 0); i += 2) tops.push([top(H.spans[i]), top(H.spans[i + 1])]);
	for (let i = 0; i < P.length; i += 10) { const a = [P[i], P[i + 1] + 12.1, P[i + 2]], j = P[i + 9] * 10; tops.push([a, j >= 0 ? [P[j], P[j + 1] + 12.1, P[j + 2]] : a]); }
	checkTowers(towers.data, { roadY, tops, log, roofs: function* () { for (const c of chunks.values()) for (let i = 0; i < c.boxes.length; i += 7) yield c.boxes.slice(i, i + 7); } });
}
log('parking: ' + Object.entries(parking.build(parkCtx, curbs)).map(([k, v]) => `${k} ${v}`).join(', '));
if (banks) {
	banks.ready(landY, (x, z) => { for (const a of [-3, 0, 3]) for (const b of [-3, 0, 3]) { const i = oi(x + a), j = oi(z + b); if (i >= 0 && j >= 0 && i < NO && j < NO && occ[j * NO + i] === 2) return true; } return false; });
	banks.draw({ net, width, put, chunkAt, solid, roadY, occ, oi, NO, stamp, log, rail, cars: CARS, paint: PAINT, chunks, isBridge, holes: metro?.holes || [], stAt, profile, KERB });
	if (grid) banks.lights(grid);
}
// Behind all other lights, whose numbers stay.
if (grid && MAP.power?.solar) solarLights({
	net, G: grid.data, width, roadY, put, log,
	solid: (p, y) => chunkAt(p).boxes.push(p[0], y + 3, p[1], 0.1, 3, 0.1, 0),
	room: (e, s, side, p) => !isBridge(p) && occ[oi(p[1]) * NO + oi(p[0])] !== 2 && clear(p, 4) && !hydrants.some((h) => dist(h.p, p) < 4) && !(e.rail && Math.abs(s - e.rail.s) < 20) && !(e.over || []).some((t) => Math.abs(t - s) < 12)
		&& !(e.drives || []).some((d) => d.side === side && Math.abs(d.s - s) < d.hw + 3) && !view.hides(post('pole', p, roadY(p), 0.1)),
});
{
	// What people need who walk before the green. It goes up among all that stands already.
	const leads = planLeads(signals, net, premises.filter((p) => /school|hospital/.test(p.plan)).map((p) => [p.origin[0], p.origin[2]]), { ground: roadY, taken: (p, r) => stands(p, r) || view.hides(post('signal pedestal', p, roadY(p) + KERB, 0.06)), keep: parkCtx.keep });
	const z = signing.SIGNS['R10-11'], inSight = (p, y, f) => !view.hides(post('sign_post', p, y, 0.04)) && !view.hides(slab('R10-11', p, y, f, z.w / 2, 0.02, 2.53 - z.h / 2, 2.53 + z.h / 2));
	// What stands between a sign and its drivers: poles, posts and lamps along the way they come.
	const before = (p, f) => [...new Set([0, 20, 40, 60, 80].map((d) => chunkAt(add(p, mul(f, d)))))].flatMap((c) => Object.keys(c.inst).filter((k) => (UPRIGHT.test(k) || k.startsWith('park_')) && !k.startsWith('tree_')).flatMap((k) => { const l = c.inst[k], out = []; for (let i = 0; i < l.length; i += 16) out.push(post(k, [l[i + 3], l[i + 11]], l[i + 7], k.startsWith('light_') ? 0.1 : 0.17)); return out; }));
	const plain = (p, y, f) => !view.blocked({ code: 'R10-11', p, f, y, up: 2.53, w: z.w, h: z.h }, before(p, f));
	const [n, none] = postSigns(leads, { net, width, roadY, KERB, inSight, plain, watch: (p, y, f, where) => view.watch({ code: 'R10-11', p, f, y, up: 2.53, w: z.w, h: z.h, where }), put, label: (p, y, f, t) => chunkAt(p).labels.push({ k: 'bike', t, p: [p[0], y, p[1]].map(r2), f: f.map(r3) }), taken: stands, keep: parkCtx.keep });
	if (none.length) throw new Error(`no room for NO TURN ON RED: ${none.join('; ')}`);
	const found = leads.flatMap(([s]) => { const legs = net.nodes[s.node].legs; return [...checkSignal({ ...s, legs }, net.pack), ...checkLead(s, legs)]; }), bad = found.filter((f) => f.level === 'must');
	log(`walks ahead of the green: ${leads.length} of ${signals.length} signals, ${n} signs against turns on red; MUTCD ${JSON.stringify(found.map((f) => `${f.level} ${f.rule}`))}`);
	for (const f of process.argv.includes('--all') ? found : bad) console.log('   ', f.level, f.rule, f.text);
	if (bad.length) process.exit(2);
}
// ================================================================ flashers over STOP signs
const beacons = !MAP.beacons ? [] : (() => {
	const wires = flashers.lowWires(grid?.data), GREEN = /^(tree_|bush|scrub_)/;
	const b = flashers.plan({
		net, want: { ...MAP.beacons, west: MAP.equipment === 'southwest' }, signs, roadY, width, wires, log, bound, paved: over,
		foot: (p, e, o) => (!e.rural && o < e.sec.verge + e.sec.walk ? roadY(p) + KERB : landY(p[0], p[1])),
		free: (p, r) => !onLine(p) && occ[oi(p[1]) * NO + oi(p[0])] !== 2 && !stands(p, r),
		hides: (p, y) => view.hides(post('flasher pole', p, y, 0.16)),
	});
	const count = {};
	for (const f of b.found) count[`${f.level} ${f.rule}`] = (count[`${f.level} ${f.rule}`] || 0) + 1;
	log(`MUTCD: ${b.list.reduce((a, q) => a + q.approaches.length, 0)} approaches under flashers checked ${JSON.stringify(count)}`);
	for (const f of b.found) console.log('   ', f.level, f.rule, f.text);
	if (process.argv.includes('--all')) { for (const t of b.turned) console.log('    passed over', t); for (const q of b.list) console.log('   ', q.style, q.name, `${q.p}`, q.allway ? 'all-way' : 'two-way', q.hangers.map((h) => h.faces.map((f) => q.approaches[f.leg].bound[0] + f.c).join('')).join(' '), q.service ? 'overhead service' : 'fed from the ground'); }
	if (b.found.some((f) => f.level === 'must')) process.exit(2);
	for (const q of b.list) {
		for (const s of q.poles) { const p = [s.p[0], s.p[2]]; (chunkAt(p).sigs ||= []).push(p); chunkAt(p).boxes.push(p[0], s.p[1] + 3, p[1], 0.16, 3, 0.16, 0); }
		// Nothing grows into the wire.
		const [a, e] = q.wire ? [q.wire.a, q.wire.b] : [q.poles[0].p, q.p], line = new Path([[a[0], a[2]], [e[0], e[2]]]);
		for (const c of new Set(Array.from({ length: 12 }, (_, i) => line.at(line.length * i / 11)).flatMap((p) => [chunkAt(p), chunkAt(add(p, [4, 4])), chunkAt(add(p, [-4, -4]))]))) {
			const near = (p) => Array.from({ length: 24 }, (_, i) => line.at(line.length * i / 23)).some((t) => dist(t, p) < 3);
			for (const k of Object.keys(c.inst)) if (GREEN.test(k)) { const l = c.inst[k], keep = []; for (let i = 0; i < l.length; i += 16) if (!near([l[i + 3], l[i + 11]])) keep.push(...l.slice(i, i + 16)); c.inst[k] = keep; }
			if (c.far.trees) c.far.trees = c.far.trees.filter((t) => !near(t));
		}
	}
	return b.list;
})();
// ================================================================ lights on STOP signs
const stopLights = !MAP.stopLights ? [] : (() => {
	const b = stopping.plan({
		net, want: MAP.stopLights, seed, signs, flashers: beacons, roadY, width, bound, wires: flashers.lowWires(grid?.data),
		names: named.map((q) => ({ p: q.p, top: q.up + names.tall(q) / 2 })),
		hides: (p, y, top) => view.hides(post('stop beacon', p, y, 0.04, top)),
	});
	const why = {};
	for (const q of b.list) why[`${q.kind}, ${q.why}`] = (why[`${q.kind}, ${q.why}`] || 0) + 1;
	log(`lights on STOP signs: ${b.list.length}, asked for by ${JSON.stringify(b.asked)}, placed ${JSON.stringify(why)}; MUTCD ${JSON.stringify(b.found.map((f) => `${f.level} ${f.rule}`))}`);
	for (const f of b.found) console.log('   ', f.level, f.rule, f.text);
	if (process.argv.includes('--all')) { for (const t of b.turned) console.log('    passed over', t); for (const q of b.list) console.log('   ', q.kind, q.why, q.name, q.bound, q.leds?.n || '', q.p.map(Math.round).join(' ')); }
	if (b.found.some((f) => f.level === 'must')) process.exit(2);
	// The post goes on up behind its sign.
	for (const q of b.list) chunkAt([q.p[0], q.p[2]]).boxes.push(q.p[0] - q.f[0] * 0.03, q.p[1] + q.high / 2, q.p[2] - q.f[1] * 0.03, 0.04, q.high / 2, 0.04, 0);
	return b.list;
})();
{
	// Nothing solid stands inside a kerb line, by the pavement as it is drawn. The map that is there stays as it was.
	for (const s of everySignal) { stood.push(['cabinet', [s.cabinet.p[0], s.cabinet.p[2]]]); if (s.cabinet.service) stood.push(['meter pedestal', [s.cabinet.service[0], s.cabinet.service[2]]]); for (const q of s.poles) stood.push([`signal ${q.kind}`, [q.p[0], q.p[2]]]); }
	for (const s of beacons) for (const q of s.poles) stood.push(['flasher pole', [q.p[0], q.p[2]]]);
	const bad = stood.map(([name, p]) => ({ name, p, ...paved(p) })).filter((q) => q.in > 0.02).sort((a, b) => b.in - a.in);
	log(`kerbs: ${stood.length} things that stand, ${bad.length} of them on the pavement`);
	for (const q of bad.slice(0, 40)) console.log(`    ${q.name} ${q.in.toFixed(2)} m inside the kerb of ${q.street} at ${q.p.map((v) => v.toFixed(1)).join(', ')}`);
	if (bad.length) process.exit(2);
	if (process.argv.includes('--kerbs')) process.exit();
}
// The elevators of the metro come last, where nothing stands: all that was left to chance has been settled without them.
const inRing = (p, ring, more = 0) => { const c = mul(ring.reduce((a, q) => add(a, q), [0, 0]), 1 / ring.length); let area = 0; ring.forEach((a, i) => { const b = ring[(i + 1) % ring.length]; area += a[0] * b[1] - b[0] * a[1]; }); return dist(c, p) < 60 && ring.every((a, i) => { const b = ring[(i + 1) % ring.length], n = mul(right(norm(sub(b, a))), area > 0 ? 1 : -1); return dot(sub(p, a), n) > -more; }); };
const elevators = !metro ? [] : metro.lifts({
	stAt, profile,
	taken: (house, way) => {
		const c = mix(house[0], house[2], 0.5);
		for (const b of buildings) { const v = sub(c, b.p); if (Math.abs(dot(v, right(b.f))) < b.hw + 2 && Math.abs(dot(v, b.f)) < b.hd + 2) return 'a building'; }
		const spots = [house, way].flatMap((r) => { const out = []; for (let i = 0; i <= 8; i++) for (let j = 0; j <= 12; j++) out.push(mix(mix(r[0], r[1], i / 8), mix(r[3], r[2], i / 8), j / 12)); return out; });
		for (const q of chunks.values()) for (let i = 0; i < q.boxes.length; i += 7) {
			const [x, y, z, hx, hy, hz, a] = q.boxes.slice(i, i + 7), f = [-Math.sin(a), -Math.cos(a)];
			if (dist([x, z], c) < 14 + Math.hypot(hx, hz) && spots.some((p) => { const v = sub(p, [x, z]); return Math.abs(dot(v, f)) < hz + 0.3 && Math.abs(dot(v, right(f))) < hx + 0.3; })) return `a solid box ${(hx * 2).toFixed(1)} by ${(hz * 2).toFixed(1)} by ${(hy * 2).toFixed(1)} m at ${x.toFixed(1)}, ${z.toFixed(1)}`;
		}
		for (const s of stood) if (inRing(s[1], house, 0.5) || inRing(s[1], way, 0.5)) return s[0];
		return '';
	},
});
if (elevators.length) {
	const n = {};
	for (const c of chunks.values()) for (const k of Object.keys(c.inst)) {
		const l = c.inst[k], keep = [], green = /^(tree_|bush|scrub_|grass|flower)/.test(k);
		for (let i = 0; i < l.length; i += 16) {
			const p = [l[i + 3], l[i + 11]], q = elevators.find((v) => inRing(p, v.house, k.startsWith('tree_') ? 1.4 : 0.6) || inRing(p, v.path, k.startsWith('tree_') ? 0.8 : 0.5));
			if (!q) { keep.push(...l.slice(i, i + 16)); continue; }
			if (!green) throw new Error(`metro: ${k} stands where the elevator of ${q.S.name} goes`);
			n[k] = (n[k] || 0) + 1;
			if (c.far.trees) c.far.trees = c.far.trees.filter((t) => t[0] !== p[0] || t[1] !== p[1]);
		}
		if (keep.length !== l.length) c.inst[k] = keep;
	}
	log(`elevators at ${elevators.length} stations; left out for them: ${JSON.stringify(n)}`);
}
{
	// And no part of anything is in the way of those who drive, ride or walk, on the ground or over a lane: see clearway.mjs.
	const things = [...piers, ...elevators.map((q) => block('elevator', q.p, q.f, 1.06, 2.25, q.y - 0.3, q.y + 3.1))], models = prefabs(LOOK.prefabs, MAP), sizes = new Map();
	for (const { e, a, b } of decks) for (let s = a; s <= b; s += 3) { const q = stAt(e, s); things.push(block('bridge', q.p, e.path.dir(s), Math.min(q.hr, q.hl), 0.1, q.yc - 1.5, q.yc - 1.3)); }
	/** Something of a signal or a flasher, which may be put a little aside. */
	const at = (what, p, r, most = 0) => { const t = block(what, [p[0], p[2]], [0, 1], r, r, p[1], p[1] + 5); if (most) Object.assign(t, { most, move: (d) => { p[0] = r2(p[0] + d[0]); p[2] = r2(p[2] + d[1]); } }); things.push(t); };
	for (const c of chunks.values()) {
		delete c.inst.mailbox;
		for (const [k, l] of Object.entries(c.inst)) for (let i = 0; i < l.length; i += 16) {
			const t = instance(k, models[k], l, i, sizes, free.near);
			if (!t) continue;
			things.push(t);
			if (k === 'dumpster') Object.assign(t, { most: 0.6, move: (d) => { l[i + 3] += d[0]; l[i + 11] += d[1]; } });
			if (!k.startsWith('tree_')) continue;
			const far = (use) => { if (c.far.trees) c.far.trees = c.far.trees.flatMap((q) => (q[0] === t.p[0] && q[1] === t.p[1] ? use(q) : [q])); };
			t.move = (d) => { far((q) => [[q[0] + d[0], q[1] + d[1], ...q.slice(2)]]); l[i + 3] += d[0]; l[i + 11] += d[1]; };
			t.drop = () => { far(() => []); t.gone = true; };
		}
		for (let i = 0; i < c.boxes.length; i += 7) { const [x, y, z, hx, hy, hz, a] = c.boxes.slice(i, i + 7); if (free.near([x, z], Math.hypot(hx, hz))) things.push(block('a solid box', [x, z], [-Math.sin(a), -Math.cos(a)], hx, hz, y - hy, y + hy)); }
	}
	for (const s of everySignal) { at('cabinet', s.cabinet.p, 0.4, 1); if (s.cabinet.service) at('meter pedestal', s.cabinet.service, 0.15, 1); for (const q of s.poles) at(`signal ${q.kind}`, q.p, q.kind === 'mast' ? 0.17 : 0.06, q.kind === 'pedestal' ? 1 : 0.2); }
	for (const s of beacons) for (const q of s.poles) at('flasher pole', q.p, 0.15);
	const done = settle(things, free);
	for (const c of chunks.values()) for (const k of Object.keys(c.inst)) if (k.startsWith('tree_')) { const gone = new Set(done.dropped.filter((t) => t.at[0] === c.inst[k]).map((t) => t.at[1])); if (gone.size) c.inst[k] = c.inst[k].filter((_, i) => !gone.has(i - i % 16)); }
	const [x0, z0, x1, z1] = footprint(models.mailbox, 2.1), size = [Math.max(-x0, x1), -z0, z1], boxes = placeMailboxes({ net, want: mail, things: things.filter((t) => !t.gone), size, width, free, KERB, no: (e, s, side, p) => isBridge(p) || atWalk(p) || (e.rail && Math.abs(s - e.rail.s) < 12) || !!transit?.zone(e, s - 1, s + 1, side > 0 ? 0 : 1) || view.hides(post('mailbox', p, roadY(p) + KERB, 0.12, 1.35)) });
	for (const q of boxes.list) { put('mailbox', q.p, q.y, q.f); const c = chunkAt(q.p), l = c.inst.mailbox; things.push(instance('mailbox', models.mailbox, l, l.length - 16, sizes)); }
	log(`set aside: ${done.moved.length} things a little, ${done.dropped.length} trees left out; mailboxes: ${boxes.list.length} of ${mail.length}, ${boxes.none} have no place`);
	for (const t of done.moved) if (!t.at) console.log(`    ${t.what} at ${t.p.map((v) => v.toFixed(1)).join(', ')} stands ${t.by.toFixed(2)} m aside`);
	if (done.moved.some((t) => t.what.startsWith('signal'))) {
		const again = everySignal.filter((s) => !s.hybrid).flatMap((s) => checkSignal({ ...s, legs: net.nodes[s.node].legs }, net.pack)).filter((f) => f.level === 'must');
		for (const f of again) console.log('   ', f.level, f.rule, f.text);
		if (again.length) process.exit(2);
	}
	// Nobody walks on past the booths at the gate of a terminal.
	const gates = net.nodes.filter((n) => n.portal);
	const seen = free.look(things.filter((t) => !t.gone)), bad = seen.filter((q) => !q.tight && !(q.kind === 'sidewalk' && gates.some((n) => dist(n.p, q.p) < 16))).sort((a, b) => b.deep - a.deep), count = {}, shown = {};
	for (const q of bad) count[`${q.what} in a ${q.kind}`] = (count[`${q.what} in a ${q.kind}`] || 0) + 1;
	log(`clear ways: ${things.length} things looked at, ${piers.length} of them piers; ${seen.length - bad.length} leave less than 4 ft of a sidewalk, but enough; ${bad.length} in the way ${JSON.stringify(count)}`);
	for (const q of bad) if ((shown[q.what + q.kind] = (shown[q.what + q.kind] || 0) + 1) <= (process.argv.includes('--all') ? 1e9 : 6)) console.log(`    ${q.what} in the way of the ${q.kind} ${q.where}, ${q.deep.toFixed(2)} m, at ${q.p.map((v) => v.toFixed(1)).join(', ')}${q.with?.length ? `, with ${q.with.join(', ')}` : ''}`);
	if (process.argv.includes('--clear')) process.exit();
	if (bad.length) process.exit(2);
}
{
	// No sign may be hidden from the drivers it is for by anything that stands by now.
	const things = [], cars = [], girths = new Map(Object.entries(prefabs(LOOK.prefabs, MAP)).filter(([k]) => !/^(house_|car_|line_)|~far$/.test(k)).map(([k, v]) => [k, girth(v)]));
	// A tree that would hide one is not planted.
	const GREEN = /^(tree_|bush|scrub_)/, cutAt = new Set();
	let cut = 0;
	for (const c of chunks.values()) for (const k of Object.keys(c.inst)) if (GREEN.test(k)) {
		const l = c.inst[k], keep = [];
		for (let i = 0; i < l.length; i += 16) {
			const p = [l[i + 3], l[i + 11]];
			if (girths.has(k) && view.hides(round(k, p, l[i + 7], girths.get(k), Math.hypot(l[i], l[i + 8]), l[i + 5]))) { cut++; if (c.far.trees) c.far.trees = c.far.trees.filter((t) => t[0] !== p[0] || t[1] !== p[1]); } else keep.push(...l.slice(i, i + 16));
		}
		c.inst[k] = keep;
	}
	for (const c of chunks.values()) {
		for (const [k, l] of Object.entries(c.inst)) for (let i = 0; i < l.length; i += 16) {
			const p = [l[i + 3], l[i + 11]];
			if (k.startsWith('car_')) cars.push(slab(k, p, l[i + 7], [-l[i + 2], -l[i + 10]], 0.95, 2.3, 0, k === 'car_van' ? 2.1 : k === 'car_suv' ? 1.75 : 1.5));
			else if (COLUMNS[k]) things.push(...columns(k, p, l[i + 7], [l[i], l[i + 8]], [l[i + 2], l[i + 10]]));
			else if (girths.get(k)?.some((v, n) => n > 3 && v)) things.push(round(k, p, l[i + 7], girths.get(k), Math.hypot(l[i], l[i + 8]), l[i + 5]));
		}
	}
	for (const { ps } of chains) for (const [p, y] of ps) things.push(post('pole', p, y, 0.15));
	for (const s of beacons) for (const q of s.poles) things.push(post('flasher pole', [q.p[0], q.p[2]], q.p[1], 0.16));
	for (const q of stopLights) things.push(post('stop beacon', [q.p[0] - q.f[0] * 0.03, q.p[2] - q.f[1] * 0.03], q.p[1], 0.04, q.high));
	for (const b of buildings) things.push(slab('building', b.p, 0, b.f, b.hw, b.hd, -100, 500));
	for (const q of elevators) things.push(slab('elevator', q.p, q.y, q.f, 1.06, 2.25, 0, 3.1));
	for (const s of everySignal) {
		things.push(slab('cabinet', [s.cabinet.p[0], s.cabinet.p[2]], s.cabinet.p[1], s.cabinet.f || [0, 1], 0.45, 0.4, 0, 1.75));
		s.poles.forEach((q, i) => {
			const at = [q.p[0], q.p[2]], heads = s.heads.some((h) => h.mount === 'post' && h.pole === i), walk = s.peds.some((h) => h.pole === i);
			things.push(post(`signal ${q.kind}`, at, q.p[1], q.kind === 'pedestal' || q.kind === 'post' ? 0.06 : 0.17));
			if (heads || walk) things.push(slab('signal head', at, q.p[1], [0, 1], 0.25, 0.25, walk ? 2.15 : 2.9, walk && !heads ? 2.75 : 4.2));
		});
	}
	for (const q of [...signs, ...curbs.posts.flatMap((q) => q.hung.map((k) => ({ code: k.face.code, p: q.p, y: q.y, f: q.f, up: k.up, w: k.face.w * 0.0254, h: k.face.h * 0.0254 })))]) things.push(plate(q));
	// Two of them may hide it together, or one with a pole.
	for (const b of view.look(things).blocked) for (const k of b.by) if (GREEN.test(k.what)) cutAt.add(k);
	for (const k of cutAt) {
		const c = chunkAt(k.p), l = c.inst[k.what], i = l.findIndex((v, j) => j % 16 === 3 && v === k.p[0] && l[j + 8] === k.p[1]);
		l.splice(i - 3, 16); things.splice(things.indexOf(k), 1); cut++;
		if (c.far.trees) c.far.trees = c.far.trees.filter((t) => t[0] !== k.p[0] || t[1] !== k.p[1]);
	}
	for (const q of named) { const m = add(q.p, mul(right(q.f), q.o)); things.push(slab('street name', m, q.y, q.f, q.w / 2, 0.02, q.up - names.tall(q) / 2, q.up + names.tall(q) / 2)); }
	const { signs: n, blocked } = view.look(things), found = hidden(blocked), first = found.filter((f) => f.level === 'must').length;
	log(`sight: ${n} signs looked at, ${blocked.length} hidden from their drivers, ${first} of those STOP or YIELD; ${cut} trees left out; ${view.look([...things, ...cars]).blocked.length} hidden with the parked cars of the map`);
	for (const f of found.sort((a, b) => a.level.localeCompare(b.level)).slice(0, process.argv.includes('--all') ? found.length : Math.max(first, 6))) console.log('   ', f.level, f.rule, f.text);
	if (first) process.exit(2);
}
{
	// The names of the streets, by their letters, their plates and what hangs beside them.
	const low = (p, y) => y + 6.8, wires = chains.flatMap(({ ps }) => ps.slice(1).map(([b, yb], i) => [ps[i][0], low(ps[i][0], ps[i][1]), b, low(b, yb)])).filter(([a, , b]) => dist(a, b) < 75);
	const found = names.check(signals, named, { over, wires, legs: (s) => net.signals[signals.indexOf(s)].legs }), count = {}, arms = signals.flatMap((s) => s.poles.flatMap((p) => p.arms.filter((a) => a.sign)));
	for (const f of found) count[`${f.level} ${f.rule}`] = (count[`${f.level} ${f.rule}`] || 0) + 1;
	log(`street names: ${named.length} on STOP signs, ${arms.filter((a) => !a.sign.post).length} on arms and ${arms.filter((a) => a.sign.post).length} on poles ${JSON.stringify(count)}`);
	for (const f of process.argv.includes('--all') ? found : found.slice(0, 20)) console.log('   ', f.level, f.rule, f.text);
	if (found.some((f) => f.level === 'must')) process.exit(2);
}
// Everything that was put up has to be this style's, or belong anywhere.
const models = new Set();
for (const c of chunks.values()) for (const k of Object.keys(c.inst)) models.add(k);
const wrong = strays(LOOK, models, new Set(buildings.map((b) => b.style)), new Set([...Object.keys(prefabs(LOOK.prefabs, MAP)), ...CARS.map((k) => `car_${k}`)]));
if (wrong.length) throw new Error(`the style ${LOOK.id}: ${wrong.join(', ')}`);
if (process.argv.includes('--check')) process.exit();

// ================================================================ write it all
fs.rmSync(OUT, { recursive: true, force: true });
fs.mkdirSync(path.join(OUT, 'chunks'), { recursive: true });
fs.writeFileSync(path.join(OUT, '.gdignore'), '');
if (metro) await metro.finish(OUT, CHUNK);
let bytes = 0, tris = 0, worst = 0;
const farParts = [], farIndex = {}, open = metro?.opener(CHUNK);
let farOff = 0;
// A row of squares at a time is finished, packed, written and let go.
put_by();
const all = [...chunks];
for (let k = 0; k < all.length; k += 32) {
	const row = all.slice(k, k + 32);
	const packed = await Promise.all(row.map(async ([key, c]) => {
		spill.load(c);
		ground(c);
		open?.(key, c);
		delete c.far.s.none;
		const t = Object.values(c.kit.s).reduce((n, s) => n + s.i.length / 3, 0);
		tris += t; worst = Math.max(worst, t);
		return Promise.all([pack({ surfaces: c.kit.s, instances: c.inst, faces: c.faces, boxes: c.boxes, extra: { labels: c.labels } }), pack({ surfaces: c.far.s })]);
	}));
	for (const [n, [key, c]] of row.entries()) {
		const [near, f] = packed[n];
		bytes += save(path.join(OUT, 'chunks', `${key}.bin`), near);
		farIndex[key] = [farOff, f.length];
		farOff += f.length;
		farParts.push(f);
		c.kit = c.far = c.inst = c.faces = c.boxes = null;
	}
}
spill.close();
save(path.join(OUT, 'far.bin'), Buffer.concat(farParts));
const pf = {}, pfParts = [];
let pfOff = 0;
const past = LOOK.backdrop?.({ HALF, landY, seed, ridge: MAP.ridge, sea: MAP.sea });
for (const [name, s] of Object.entries({ ...prefabs(LOOK.prefabs, MAP), ...(past ? { backdrop: past } : {}) })) { const b = await pack({ surfaces: s }); pf[name] = [pfOff, b.length]; pfOff += b.length; pfParts.push(b); }
save(path.join(OUT, 'prefabs.bin'), Buffer.concat(pfParts));

const flat = (pts, y) => pts.flatMap((p) => [r2(p[0]), r2(y(p)), r2(p[1])]);
const laneY = (L) => { const e = net.edges[L.edge]; return (p) => { const s = clamp(p[2], e.st[0].s, e.st[e.st.length - 1].s), c = e.path.at(s), o = dot(sub([p[0], p[1]], c), right(e.path.dir(s))); return onRoad(e, s, o)[1]; }; };
/** The warnings ahead of a crossing, which the game puts up itself. */
const ahead = (x) => x.signs.map((q) => ({ k: q.code, p: [r2(q.p[0]), r2(q.y), r2(q.p[1])], h: mul(q.f, -1).map(r3), up: q.up, to: q.to || 0 }));
const world = {
	water, seed, half: HALF, chunk: CHUNK, far: farIndex, prefabs: pf,
	nodes: net.nodes.map((n) => ({ p: [r2(n.p[0]), r2(roadY(n.p)), r2(n.p[1])], ctl: n.ctl, sig: n.sig ?? -1, d: n.district, legs: n.legs.map((l) => ({ e: l.e.id, end: l.end, stops: !!l.stops, d: l.d.map(r3), cut: r2(l.cut) })), ...(n.outline ? { road: [[n.p[0], n.my, n.p[1]], ...n.outline].flat().map(r2) } : {}) })),
	edges: net.edges.map((e) => ({ a: e.a, b: e.b, cls: e.cls, name: e.name, mph: e.sec.mph, vol: Math.round(e.vol), len: r2(e.len), d: e.district, n: e.sec.n, bike: bikes.tracks(bikeCtx, e), drives: (e.drives || []).filter((d) => !d.ramp).flatMap((d) => [d.side, r2(d.s), r2(d.hw)]), ...(e.sec.median ? { median: r2(e.sec.c * 2), w: e.sec.w } : {}), pts: e.path.trace(30, 0.05).flatMap((p) => p.map(r2)) })),
	lanes: net.lanes.map((L) => { const y = laneY(L), end = y(L.pts[L.pts.length - 1]); return { e: L.edge, dir: L.dir, k: L.k, b: L.base, mv: L.mv, to: L.to, split: r2(Math.max(0, L.split)), turn: L.turnLane, p: flat(L.pts, y), next: L.next.map((x) => { const q = net.lanes[x.to[0]], y1 = laneY(q)(q.pts[0]); return { mv: x.mv, leg: x.leg, out: x.out, to: x.to, p: wayOver(net.nodes[x.node], x.pts, [net.edges[L.edge], net.edges[q.edge]], (t) => lerp(end, y1, t)).flatMap((p) => p.map(r2)) }; }) }; }),
	signals: everySignal,
	...(beacons.length ? { beacons } : {}),
	...(stopLights.length ? { stop_lights: stopping.data(stopLights) } : {}),
	premises: premises.map((p) => ({ id: p.id, plan: p.plan, name: p.name, trade: p.trade, address: p.address, origin: p.origin.map(r2), size: p.size, e: p.e.id, s: r2(p.drives[0]?.[0] ?? 0), side: p.side })),
	...(dumpsters.length ? { dumpsters: dumpsters.map((q) => ({ ...q, p: q.p.map(r2), t: q.t.map(r3), s: r2(q.s) })) } : {}),
	rail: rail ? {
		name: MAP.rail.name,
		pts: Array.from({ length: (rail.b - rail.a) / 10 + 1 }, (_, k) => rail.a + k * 10).flatMap((z) => { const q = rail.at(z); return [r2(q[0]), r2(railY(z)), rail.path ? r2(q[1]) : z]; }),
		crossings: crossings.map((x) => ({ e: x.e.id, s: r2(x.s), street: x.e.name, p: [r2(x.p[0]), r2(railY(x.at)), r2(x.p[1])], d: x.e.path.dir(x.s).map(r3), hr: r2(width(x.e, x.s, 1)), hl: r2(width(x.e, x.s, -1)), n: x.e.sec.n, w: x.e.sec.w, verge: x.e.sec.verge, walk: x.e.sec.walk, signs: ahead(x) })),
	} : null,
	...(zones.length ? { schools: schools.data(zones, (p, up = 0) => [r2(p[0]), r2(roadY(p) + up), r2(p[1])]) } : {}),
	...(walks.length ? { midblock: midblock.data(walks, (p, up = 0) => [r2(p[0]), r2(roadY(p) + up), r2(p[1])], banks ? banks.data().walks.map((w) => Array.from({ length: w.pts.length / 3 }, (_, i) => w.pts.slice(i * 3, i * 3 + 3))) : []) } : {}),
	...(waters ? { waters: waters.data() } : {}),
	...(banks ? { riverwalk: banks.data() } : {}),
	...(spurs.length ? { spurs: spurs.map((t) => ({ name: t.name, cars: t.cars, pts: Array.from({ length: (t.rail.b - t.rail.a) / 10 + 1 }, (_, k) => t.rail.a + k * 10).flatMap((s) => { const q = t.rail.at(s); return [r2(q[0]), r2(t.railY(s)), r2(q[1])]; }), crossings: t.crossings.map((x) => ({ e: x.e.id, s: r2(x.s), street: x.e.name, p: [r2(x.p[0]), r2(t.railY(x.at)), r2(x.p[1])], signs: ahead(x) })) })) } : {}),
};
const regionBytes = writeRegions(OUT, world);
fs.writeFileSync(path.join(OUT, 'world.json'), JSON.stringify(world));
if (grid) { fs.writeFileSync(path.join(OUT, 'grid.json'), JSON.stringify(grid.data)); png(path.join(OUT, 'grid.png'), grid.size, grid.size, grid.img); }
writeSettings(OUT, MAP, { seed, chunk: CHUNK, signals: signals.length });
// Where the radio sites stand, and the ground that shades them. And the phone carrier's.
const seen = MAP.radio ? survey(OUT) : null;
if (seen) writeRadio(OUT, MAP, seen);
if (seen && MAP.cell) writeCell(OUT, MAP, seen);
if (transit) buses.write(OUT, transitCtx, transit);
if (curbs.blocks.length) parking.write(OUT, curbs, picture);
// The map the phone shows.
const M = 2048, img = new Uint8Array(M * M * 3), mk = M / (HALF * 2), tint = LOOK.overview;
for (let j = 0; j < M; j++) for (let i = 0; i < M; i++) {
	const x = i / mk - HALF, z = j / mk - HALF, h = roadY([x, z]) - roadY([x - 12, z - 12]), D = districtAt([x, z]), w = Math.abs(x - riverX(z)) < RIVER_HALF, wd = noise(x / 210, z / 210, 33);
	const c = w ? [92, 128, 158] : D === 'downtown' || D === 'mill' ? tint.town : D === 'rural' ? (wd > 0.3 ? tint.wood : tint.field) : D === 'suburb' ? tint.suburb : tint.rest;
	for (let k = 0; k < 3; k++) img[(j * M + i) * 3 + k] = clamp(c[k] + (w ? 0 : h * 9), 0, 255);
}
const stroke = (p, w, c) => { const r = Math.max(0.5, w * mk / 2), X = (p[0] + HALF) * mk, Y = (p[1] + HALF) * mk; for (let j = Math.floor(Y - r); j <= Y + r; j++) for (let i = Math.floor(X - r); i <= X + r; i++) if (i >= 0 && j >= 0 && i < M && j < M && Math.hypot(i - X, j - Y) <= r + 0.3) img.set(c, (j * M + i) * 3); };
waters?.paint(stroke);
banks?.paint(stroke);
for (const b of buildings) stroke(b.p, 18, [176, 168, 158]);
if (MAP.freeway) for (let z = fwy.a; z < fwy.b; z += 3) stroke(fwy.at(z), 40, [222, 150, 84]);
const MW = { main: 26, major: 26, minor: 20, collector: 16, core: 13, side: 11, industrial: 12, local: 9, alley: 5, ramp: 12 };
for (const e of net.edges.slice().sort((a, b) => MW[a.cls] - MW[b.cls])) for (let s = 0; s < e.len; s += 2.5) stroke(e.path.at(s), MW[e.cls], ['main', 'major'].includes(e.cls) ? [250, 214, 122] : e.cls === 'ramp' ? [222, 150, 84] : [255, 255, 255]);
if (rail) for (let z = rail.a; z < rail.b; z += 2) stroke(rail.at(z), 5, [70, 66, 64]);
for (const { rail: l } of spurs) for (let s = l.a; s < l.b; s += 2) stroke(l.at(s), 3.5, [104, 100, 96]);
if (rail) for (let z = rail.a; z < rail.b; z += 45) for (let o = -14; o <= 14; o += 2) stroke(rail.at(z, o), 5, [70, 66, 64]);
png(path.join(OUT, 'map.png'), M, M, img);
log(`done: ${chunks.size} squares, ${(bytes / 1e6).toFixed(0)} MB near, ${(farOff / 1e6).toFixed(0)} MB far, ${(fs.statSync(path.join(OUT, 'world.json')).size / 1e6).toFixed(1)} MB network and ${(regionBytes / 1e6).toFixed(1)} MB of lanes, ${(tris / 1e6).toFixed(1)} M triangles, most in a square ${worst}`);
