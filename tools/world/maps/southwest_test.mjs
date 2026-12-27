// A small district to try the street forms of the second map on: wide divided arterials 800 m apart with 3 and 4 lanes
// each way, collectors 400 m apart, blocks of 100 m with alleys behind half of them, a freeway with a diamond interchange
// and a railroad on the level. Round that, one of each of the other forms: a resort street without corners, with a signal and
// a bridge for people on foot; a highway town with parking at an angle and a ditch; a port with a truck road, a spur and gates;
// a flood channel, a wash and a harbor; and half a cloverleaf. All of it is turned by TURN, so that nothing may count on
// north and south.
// Every name is invented. It is a test for the build, not a part of the game, and no build makes it unless asked by name.
import { Path, add, mul, dist, right, noise, lerp, smooth, spline } from '../util.mjs';

/** The name on the map's cover, in this one place. */
const NAME = 'Southwest Test District';
const HALF = 1600, TURN = 25 * Math.PI / 180, FWY_HALF = 19;
const C = Math.cos(TURN), S = Math.sin(TURN);
/** From the district's own grid, u to the "east" and v to the "south", to the map; and back. */
const P = (u, v) => [u * C - v * S, u * S + v * C];
const back = ([x, z]) => [x * C + z * S, -x * S + z * C];

const MEDIAN = { median: true, c: 2.15, w: 3.3 };
/** The big streets by where they lie: across the grid (`v`) or down it (`u`), and what else they meet there. The first and last end the map. */
const BIG = [
	{ u: -400, ends: [-1120], more: [-900, 1120], name: 'Ocotillo Avenue', set: { ...MEDIAN, n: 3, mph: 35, vol: 30000 } },
	{ u: 400, ends: [-1240], more: [-1160, -760, 1120], name: 'Mirador Boulevard', set: { ...MEDIAN, n: 4, mph: 35, vol: 38000, lefts: 2, c: 2.5 } },
	{ v: -400, ends: [-1240, 1240], more: [708, 905, 1025], name: 'Saltbrush Road', set: { ...MEDIAN, n: 3, mph: 45, vol: 26000, w: 3.5 } },
	{ v: 400, ends: [-1240, 1240], more: [708, 892], name: 'Tres Pozos Road', set: { ...MEDIAN, n: 3, mph: 45, vol: 32000, w: 3.5, lefts: 2 } },
];
const LOCAL = ['Agate Street', 'Bajada Street', 'Cinder Street', 'Dune Street', 'Ember Street', 'Fresnal Street', 'Gypsum Street', 'Halite Street'];
const FREEWAY = [[840, -2200], [800, -900], [800, 900], [760, 2200]].map((p) => P(...p));
const RAIL = [[-640, -2000], [-900, 2000]].map((p) => P(...p));
const curve = (list) => spline(list.map((p) => P(...p)), 12);
const SPUR = curve([[-803.8, 520], [-807, 570], [-800, 640], [-770, 740], [-710, 860], [-640, 980], [-600, 1080], [-590, 1130], [-575, 1180], [-520, 1245], [-440, 1270], [-300, 1272], [0, 1272], [430, 1272]]);

function makePlan(seed) {
	const nodes = [], edges = [], at = new Map();
	const node = (p, more = {}) => { nodes.push({ id: nodes.length, p, legs: [], ...more }); return nodes.length - 1; };
	const cross = (u, v, more) => { const k = `${u},${v}`; if (!at.has(k)) at.set(k, node(P(u, v))); Object.assign(nodes[at.get(k)], more); return at.get(k); };
	const edge = (a, b, cls, name, more = {}) => { edges.push({ id: edges.length, a, b, cls, name, pts: more.pts || [nodes[a].p, nodes[b].p], ...more }); nodes[a].legs.push(edges.length - 1); nodes[b].legs.push(edges.length - 1); };
	/** A street through the places in `list`, down the grid at u or across it at v. */
	const street = (q, list, cls, name, more) => { const id = list.map((t) => (q.u !== undefined ? cross(q.u, t) : cross(t, q.v))); for (let i = 1; i < id.length; i++) edge(id[i - 1], id[i], cls, name, more); };

	// What meets the big streets between their signals: `left_in` lets people turn in through the median.
	const small = [-200, 200], quiet = [-100, 100];
	for (const b of BIG) {
		const down = b.u !== undefined, between = down ? small : [...small, ...quiet];
		const ts = [...b.ends, ...b.more, -400, 0, 400, ...between].sort((p, q) => p - q);
		for (const t of ts) {
			const id = down ? cross(b.u, t) : cross(t, b.v);
			if (b.ends.includes(t)) nodes[id].gate = true;
			if (small.includes(t)) nodes[id].opening = 'left_in';
			if (quiet.includes(t)) nodes[id].opening = 'closed';
		}
		street(b, ts, 'major', b.name, { set: b.set });
	}
	// Collectors through the middle, each on past the big streets for a block.
	street({ u: 0 }, [-560, -400, -200, 0, 200, 400, 720], 'collector', 'Paloverde Drive');
	cross(-1120, 0, { gate: true });
	street({ v: 0 }, [-1120, -400, -200, -150, -100, 0, 100, 150, 200, 400, 540], 'collector', 'Yucca Flat Drive');
	// Houses: a street across each quarter, and three down it, one of them to the big street with an opening, one with none.
	let k = 0;
	for (const s of [-1, 1]) for (const t of [-1, 1]) {
		const alleys = s === t, mids = alleys ? [50, 150, 250, 350] : [], down = [100, 200, 300];
		street({ v: t * 200 }, [0, ...[...mids, ...down].sort((p, q) => p - q), 400].map((u) => u * s), 'local', ['Marl Street', 'Tuff Street'][(t + 1) / 2]);
		for (const u of down) street({ u: s * u }, [0, 200, u === 300 ? 350 : 400].map((v) => v * t).filter((v) => u !== 300 || v), 'local', LOCAL[k++ % LOCAL.length]);
		// Alleys from the street across the quarter to the collector; those that would come out too near a corner stop short.
		for (const u of mids) street({ u: s * u }, u === 150 ? [0, 200 * t] : [40 * t, 200 * t], 'alley', '');
	}
	// The other side of an opening: a short street out of the grid.
	street({ u: -200 }, [-400, -520], 'local', 'Caliche Court');

	// The resort street: no corner for 760 m, a signal for people on foot in the middle, and a service road behind the hotels.
	cross(400, -760, { crossing: 'Fountain Walk' });
	street({ u: 200 }, [-400, -780, -1160], 'industrial', 'Laundry Row');
	street({ v: -1160 }, [200, 400], 'industrial', 'Laundry Row');

	// The highway town: the state road slows down in two steps, has parking along the curb, and one signal.
	const road = (list, more) => street({ v: -900 }, list, 'main', 'Cerro Gordo Highway', { set: more }), open = { strip: 'shoulder', os: 2.4, vol: 12000 };
	for (const u of [-1240, 100]) cross(u, -900, { gate: true });
	road([-1240, -800], { ...open, mph: 45 });
	road([-800, -600], { ...open, mph: 35 });
	road([-600, -500, -400, -300, -200, -100], { mph: 25, vol: 12000, close: true });
	road([-100, 100], { ...open, mph: 35 });
	for (const [u, name] of [[-600, 'Depot Street'], [-500, 'Assay Street'], [-300, 'Miners Street'], [-200, 'Mule Street'], [-100, 'Orchard Street']]) street({ u }, [-1060, -900, -790], 'side', name, { set: u === -300 ? { strip: 'angle', os: 5.2, vol: 1200 } : { vol: 1200 } });

	// The port: a truck road with wide corners, over the railroad, the spur and the channel, and streets to two terminals.
	const truck = { n: 2, w: 3.7, r: 18, mph: 35, vol: 14000 };
	for (const u of [-1100, 655]) cross(u, 1120, { gate: true });
	street({ v: 1120 }, [-1100, -700, -400, -200, 200, 400, 655], 'industrial', 'Drayage Road', { set: truck });
	for (const [u, name] of [[-200, 'Berth One'], [200, 'Berth Two']]) { cross(u, 1330, { gate: true, portal: 'terminal' }); street({ u }, [1120, 1330], 'industrial', name, { set: { r: 18, vol: 5200 } }); }

	// The diamond: on each side of the freeway a ramp up to the street and one down from it.
	const F = new Path(FREEWAY), near = (p) => { let best = 0, d = 1e9; for (let s = 0; s < F.length; s += 1) { const q = dist(F.at(s), p); if (q < d) { d = q; best = s; } } return best; };
	for (const [u, v] of [[708, 400], [892, 400], [708, -400]]) for (const off of [true, false]) {
		const id = cross(u, v), n = nodes[id].p, s0 = near(n), way = F.dir(s0), out = mul(right(way), dist(add(F.at(s0), right(way)), n) < dist(F.at(s0), n) ? 1 : -1);
		// Traffic keeps right: on the right of the way the line runs it goes with it.
		const withLine = out[0] * right(way)[0] + out[1] * right(way)[1] > 0, towards = withLine === off ? -1 : 1;
		const lane = (d, o) => add(F.at(s0 + towards * d), mul(out, o));
		const pts = spline([n, add(n, mul(way, towards * 38)), lane(140, FWY_HALF + 34), lane(250, FWY_HALF + 7), lane(330, FWY_HALF - 2.5)]);
		const e = node(pts[pts.length - 1], { merge: off ? 'off' : 'on', gate: true });
		if (off) edge(e, id, 'ramp', v > 0 ? 'Exit 12' : 'Exit 13', { oneway: true, ramp: 'off', pts: pts.slice().reverse() });
		else edge(id, e, 'ramp', 'Lariat Freeway ramp', { oneway: true, ramp: 'on', pts });
	}
	// Half a cloverleaf on the far side of the other one: a loop that comes off past the street and turns back to it, and round
	// the outside of that the way on, which nothing stops.
	{
		const s0 = near(P(800, -400)), at = (d, o) => add(F.at(s0 - d), mul(right(F.dir(s0 - d)), -o));
		const loop = spline([at(30, FWY_HALF - 2.5), at(80, FWY_HALF + 3), at(118, 36), at(136, 62), at(122, 90), at(84, 104), at(38, 105), P(905, -400)]);
		const on = spline([P(1025, -400), at(38, 225), at(100, 215), at(190, 170), at(290, 90), at(380, FWY_HALF + 8), at(460, FWY_HALF - 2.5)]);
		edge(node(loop[0], { merge: 'off', gate: true }), cross(905, -400), 'ramp', 'Exit 13', { oneway: true, ramp: 'off', pts: loop });
		edge(cross(1025, -400, { opening: 'left_in' }), node(on[on.length - 1], { merge: 'on', gate: true }), 'ramp', 'Lariat Freeway ramp', { oneway: true, ramp: 'on', pts: on });
	}
	return { nodes, edges, districtAt, seed };
}

function districtAt(p) {
	const [u, v] = back(p);
	if (v > 760 && u > -760 && u < 700) return 'industrial';
	if (v < -480 && u > 140 && u < 580) return 'retail';
	if (v < -780 && u < -640) return 'rural';
	if (v < -780 && u < -60) return 'downtown';
	if (u > 480 && u < 1120) return 'industrial';
	if (v > 470 && Math.abs(u) < 330) return 'rural';
	if (Math.abs(u) > 480 || Math.abs(v) > 480) return 'suburb';
	return u > 330 ? 'retail' : 'urban';
}

/** A plain that falls gently toward the "southwest". */
function hill(x, z) {
	const [u, v] = back([x, z]);
	return 72 + u * 0.004 - v * 0.005 + (noise(x / 600, z / 600, 5) - 0.5) * 5 + lerp(0, 3, smooth(1300, 2100, Math.hypot(x, z)));
}

export default {
	id: 'southwest_test', name: NAME, region: 'Southwest', about: 'Wide streets, alleys and a freeway, to try the tools on.',
	// Not in the game's list of maps, nor in a release.
	playable: false,
	equipment: 'southwest',
	seed: 12, half: HALF, pack: 'ca',
	makePlan, districtAt, hill,
	freeway: { path: FREEWAY, half: FWY_HALF, name: 'Lariat Freeway' },
	rail: { path: RAIL, name: 'Dry Lake & Coast' },
	spurs: [{ path: SPUR, name: 'Harbor spur', cars: [[720, 'flat', 'flat', 'boxcar', 'boxcar', 'hopper'], [1250, 'tank', 'tank', 'flat']] }],
	waters: [
		{ kind: 'harbor', name: 'Inner Harbor', path: [P(-560, 1400), P(640, 1400)], quay: [40, 1000] },
		{ kind: 'channel', name: 'Tres Pozos Channel', path: [P(600, -2200), P(600, 600), P(560, 1120), P(540, 1412)], mouth: 'Inner Harbor' },
		{ kind: 'wash', name: 'Coyote Wash', path: curve([[-1010, -1250], [-985, -600], [-1015, 0], [-990, 500], [-1000, 800]]), how: { 'Yucca Flat Drive': 'dip', 'Cerro Gordo Highway': 'culvert' } },
		{ kind: 'ditch', name: 'Town Ditch', path: [P(160, -1000), P(-650, -1000)], how: { '*': 'culvert' } },
	],
	clear: [{ at: P(862, -478), r: 44 }],
	resorts: [
		{ street: 'Mirador Boulevard', near: P(320, -590), name: 'The Alabaster', rooms: 20 },
		{ street: 'Mirador Boulevard', near: P(480, -590), name: 'Sidewinder Resort', rooms: 14 },
		{ street: 'Mirador Boulevard', near: P(320, -930), name: 'Palacio Seco', rooms: 24 },
	],
	footbridges: [{ street: 'Mirador Boulevard', near: P(400, -1050) }],
	substations: [{ id: 'A', name: 'Lariat Substation', near: P(60, 620) }],
	// Next to a school crosswalks are yellow; and where many old people cross they are given longer.
	schools: [P(0, 0)], slow: [P(400, 0)],
	trees: 0.004,
	radio: [{ id: 'central', name: 'Central', kind: 'roof', at: P(400, 0), height: 32 }],
	cell: { small: 4, middle: P(0, 0), sites: [{ id: 'mirador', name: 'Mirador', kind: 'roof', at: P(400, -300), height: 30 }] },
	rules: { drive: 'right', yellow: 'ite', dark_signal: 'all_way_stop', ped_buffer: 2 },
	agency: { state: 'State Highway Department', city: 'City of Mesa Quieta', power: 'Lariat Power' },
	city: 'Mesa Quieta', trades: ['signal', 'power', 'water', 'road', 'zone', 'police'],
	voice: '', climate: { low: 66, high: 101 },
};
