// Merrimack Valley: a New England mill city and its suburbs.
// The street plan of the metro: hand-placed arterials, river and freeway, with the streets between
// them filled in by district. The result is a graph of nodes and edges, before any geometry.
import { rng, noise, Path, add, sub, mul, dist, mix, lerp, clamp, spline, norm, right, smooth, meet } from '../util.mjs';
import { metro } from './merrimack_metro.mjs';

export const HALF = 5000;
export const RIVER_HALF = 58;
export const FWY_HALF = 19;
/** Where a corner store may stand. */
const STORES = ['downtown', 'urban', 'mill', 'suburb', 'retail', 'office', 'industrial'];

const wave = (t, amp, length, phase) => amp * Math.sin((t / length) * Math.PI * 2 + phase);

/** Middle of the river at z, and of the freeway. */
export const riverX = (z) => -640 + wave(z, 150, 5200, 0.6) + wave(z, 55, 1900, 2.1);
export const fwyX = (z) => 2760 + wave(z, 130, 7600, 1.0);

/** North-south arterials (x at the middle, bend) and east-west ones, west to east and north to south. */
export const NS = [
	{ x: -4350, amp: 120, wl: 5200, ph: 0.3, cls: 'collector', name: 'Quarry Road' },
	{ x: -3250, amp: 90, wl: 6100, ph: 1.9, cls: 'minor', name: 'Mast Road' },
	{ x: -2150, amp: 70, wl: 5600, ph: 4.0, cls: 'major', name: 'Second Street' },
	{ x: -1270, amp: 60, wl: 5200, ph: 0.7, cls: 'minor', name: 'Canal Street' },
	{ x: 0, amp: 0, wl: 1, ph: 0, cls: 'main', name: 'Elm Street' },
	{ x: 960, amp: 25, wl: 6000, ph: 0.0, cls: 'minor', name: 'Union Street' },
	{ x: 1960, amp: 60, wl: 5000, ph: 2.6, cls: 'major', name: 'Belcourt Road' },
	{ x: 3480, amp: 80, wl: 6500, ph: 1.2, cls: 'major', name: 'Merchants Way' },
	{ x: 4480, amp: 90, wl: 5400, ph: 3.3, cls: 'collector', name: 'Lake Shore Road' },
];
export const EW = [
	{ z: -4400, amp: 90, wl: 6000, ph: 0.9, cls: 'collector', name: 'North River Road', bridge: false },
	{ z: -3300, amp: 80, wl: 5600, ph: 2.2, cls: 'minor', name: 'Webster Street', bridge: true },
	{ z: -2200, amp: 70, wl: 6400, ph: 3.9, cls: 'major', name: 'Bridge Street', bridge: true },
	{ z: -1130, amp: 25, wl: 7000, ph: 0.2, cls: 'minor', name: 'Lowell Street', bridge: false },
	{ z: 0, amp: 0, wl: 1, ph: 0, cls: 'major', name: 'Granite Street', bridge: true },
	{ z: 1090, amp: 25, wl: 6500, ph: 1.4, cls: 'minor', name: 'Valley Street', bridge: false },
	{ z: 2200, amp: 60, wl: 5900, ph: 5.0, cls: 'major', name: 'Mill City Avenue', bridge: true },
	{ z: 3320, amp: 80, wl: 6200, ph: 0.4, cls: 'major', name: 'Brown Avenue', bridge: false },
	{ z: 4420, amp: 90, wl: 5500, ph: 2.9, cls: 'collector', name: 'Pond Road', bridge: false },
];
/** East-west arterials with an interchange at the freeway; the others only cross over it. */
export const INTERCHANGES = [2, 4, 6];

// Bends grow with the distance from downtown, so the middle of town stays square.
const calm = (t) => smooth(900, 2400, Math.abs(t));
const nsX = (l, z) => l.x + wave(z, l.amp, l.wl, l.ph) * calm(z);
const ewZ = (l, x) => l.z + wave(x, l.amp, l.wl, l.ph) * calm(x);
/** The railroad keeps to the river side of Canal Street, two car lengths past its stop lines. */
export const railX = (z) => nsX(NS[3], z) + 42;

/** What kind of district the block between arterials i, i+1 and j, j+1 is. */
const DISTRICT = [
	// west ....................................... east (between NS i and i+1)
	['rural', 'rural', 'suburb', 'river', 'suburb', 'suburb', 'rural', 'rural'],
	['rural', 'suburb', 'suburb', 'river', 'urban', 'suburb', 'suburb', 'rural'],
	['suburb', 'suburb', 'urban', 'river', 'urban', 'urban', 'retail', 'suburb'],
	['suburb', 'urban', 'urban', 'river', 'downtown', 'urban', 'suburb', 'suburb'],
	['suburb', 'urban', 'urban', 'river', 'downtown', 'urban', 'office', 'suburb'],
	['suburb', 'suburb', 'urban', 'river', 'urban', 'urban', 'retail', 'suburb'],
	['rural', 'suburb', 'industrial', 'river', 'industrial', 'suburb', 'suburb', 'rural'],
	['rural', 'rural', 'industrial', 'river', 'suburb', 'rural', 'rural', 'rural'],
];

const TREES = ['Maple', 'Oak', 'Chestnut', 'Walnut', 'Cedar', 'Spruce', 'Hanover', 'Amherst', 'Concord', 'Merrimack', 'Manchester', 'Laurel', 'Auburn', 'Orange', 'Myrtle', 'Prospect', 'Harrison', 'Brook', 'Pearl', 'High', 'Bridgewater', 'Salem', 'Orchard', 'Linden', 'Beech', 'Ash', 'Hall', 'Belmont', 'Taylor', 'Wilson', 'Lincoln', 'Cypress', 'Milton', 'Dartmouth', 'Hayward', 'Somerville', 'Silver', 'Nutfield', 'Calef', 'Baker', 'Clay', 'Titus', 'Hillside', 'Whitford', 'Carpenter', 'Smyth', 'Liberty', 'Franklin', 'Vine', 'Appleton', 'Gilford', 'Clinton', 'Tarrytown', 'Candia', 'Hooksett', 'Raymond', 'Weston', 'Kearsarge', 'Sagamore', 'Monadnock', 'Pembroke', 'Ashland', 'Stark', 'Bartlett', 'Coolidge', 'Dubuque', 'Kelley', 'Bremer', 'Montgomery', 'Rimmon', 'Notre Dame', 'Putnam', 'Conant', 'Douglas', 'Winter', 'Turner', 'Parker', 'Blaine', 'Boynton', 'Shirley Hill', 'Wallace', 'Pinard', 'Woodbury', 'Harvey', 'Straw', 'Eastman', 'Island Pond', 'Cohas', 'Corning', 'Huse', 'Jewett', 'Mooresville', 'Upland', 'Aurora', 'Varney', 'Derry Hill', 'Bodwell', 'Megan', 'Lucille', 'Dunbar', 'Gold', 'Sewall', 'Porter', 'Lake', 'Hazel', 'Birch', 'Fern', 'Aspen', 'Hemlock', 'Tamarack', 'Juniper', 'Partridge', 'Pheasant', 'Fox Hollow', 'Deer Run', 'Stone Mill', 'Meadow', 'Ridge', 'Crestwood', 'Glen', 'Garden', 'Forest', 'Sunset', 'Summit', 'Highland', 'Fairview', 'Pleasant', 'Mill', 'Water', 'Depot', 'Church', 'School', 'Park', 'Central', 'Spring', 'Cherry', 'Willow', 'Elmwood', 'Longview', 'Eastern', 'Northfield', 'Westland', 'Southgate'];

export function makePlan(seed = 603) {
	const R = rng(seed);
	const nodes = [], edges = [];
	const node = (p, extra = {}) => { nodes.push({ id: nodes.length, p, ...extra }); return nodes.length - 1; };
	const edge = (a, b, pts, cls, name, extra = {}) => {
		const e = { id: edges.length, a, b, pts, cls, name, ...extra };
		edges.push(e);
		return e;
	};
	let nameAt = 0;
	const names = TREES.map((n) => [n, R()]).sort((a, b) => a[1] - b[1]).map((n) => n[0]);
	const freshName = (suffix) => {
		const n = names[nameAt % names.length];
		const again = Math.floor(nameAt++ / names.length);
		return `${again === 1 ? 'North ' : again === 2 ? 'South ' : again === 3 ? 'East ' : again > 3 ? 'West ' : ''}${n} ${again > 4 ? 'Terrace' : suffix}`;
	};

	// ------------------------------------------------------------ arterials
	const P = NS.map((n) => EW.map((e) => {
		let x = n.x, z = e.z;
		for (let k = 0; k < 12; k++) { z = ewZ(e, x); x = nsX(n, z); }
		return node([x, z], { major: true });
	}));
	// Arterial runs between majors, each with the places its cells want streets to join.
	const runs = new Map();
	const run = (key, a, b, curve, cls, name, extra = {}) => {
		runs.set(key, { a, b, path: new Path(curve), cls, name, joins: [{ s: 0, n: a }, { s: null, n: b }], ...extra });
		runs.get(key).joins[1].s = runs.get(key).path.length;
	};
	const sampled = (p, q, along, f) => {
		const n = Math.max(2, Math.round(Math.abs(q[along] - p[along]) / 14));
		return Array.from({ length: n + 1 }, (_, i) => i === 0 ? p : i === n ? q : f(lerp(p[along], q[along], i / n)));
	};
	for (let i = 0; i < NS.length; i++) {
		for (let j = 0; j < EW.length - 1; j++) {
			const a = P[i][j], b = P[i][j + 1];
			run(`v${i},${j}`, a, b, sampled(nodes[a].p, nodes[b].p, 1, (z) => [nsX(NS[i], z), z]), NS[i].cls, NS[i].name);
		}
		for (const [j, end] of [[0, -HALF], [EW.length - 1, HALF]]) {
			const a = P[i][j], b = node([nsX(NS[i], end), end], { gate: true });
			run(`vg${i},${j}`, a, b, sampled(nodes[a].p, nodes[b].p, 1, (z) => [nsX(NS[i], z), z]), NS[i].cls, NS[i].name);
		}
	}
	for (let j = 0; j < EW.length; j++) {
		for (let i = 0; i < NS.length - 1; i++) {
			if (i === 3 && !EW[j].bridge) continue;
			const a = P[i][j], b = P[i + 1][j];
			run(`h${i},${j}`, a, b, sampled(nodes[a].p, nodes[b].p, 0, (x) => [x, ewZ(EW[j], x)]), EW[j].cls, EW[j].name);
		}
		for (const [i, end] of [[0, -HALF], [NS.length - 1, HALF]]) {
			const a = P[i][j], b = node([end, ewZ(EW[j], end)], { gate: true });
			run(`hg${i},${j}`, a, b, sampled(nodes[a].p, nodes[b].p, 0, (x) => [x, ewZ(EW[j], x)]), EW[j].cls, EW[j].name);
		}
	}

	/** A node on arterial run `key` at about fraction t, sharing one that is already close by. */
	const join = (key, t, reach = 62, extra = {}) => {
		const r = runs.get(key);
		const s = clamp(t, 0, 1) * r.path.length;
		let best = null;
		for (const j of r.joins) if (Math.abs(j.s - s) < reach && (!best || Math.abs(j.s - s) < Math.abs(best.s - s))) best = j;
		if (best) return best.n;
		const n = node(r.path.at(s), extra);
		r.joins.push({ s, n });
		return n;
	};
	const project = (key, p) => {
		const path = runs.get(key).path;
		let best = 0, d = 1e9;
		for (let s = 0; s <= path.length; s += 4) {
			const q = dist(path.at(s), p);
			if (q < d) { d = q; best = s; }
		}
		return best / path.length;
	};

	// ------------------------------------------------------------ freeway and ramps
	const fwyPts = [];
	for (let z = -HALF; z <= HALF; z += 20) fwyPts.push([fwyX(z), z]);
	const ramps = [];
	for (const j of INTERCHANGES) {
		const key = `h6,${j}`;
		const t0 = project(key, [fwyX(EW[j].z), EW[j].z]);
		const mid = runs.get(key).path.at(t0 * runs.get(key).path.length);
		for (const side of [-1, 1]) {
			const off = 92;
			const t = t0 + (side * off) / runs.get(key).path.length;
			const n = join(key, t, 20, { ramp: true, always: true });
			ramps.push({ node: n, side, z: mid[1], j });
		}
	}

	// ------------------------------------------------------------ blocks between the arterials
	const parks = [];
	const street = (a, b, pts, cls, name, extra) => a !== b && edge(a, b, pts, cls, name, extra);
	const straight = (a, b) => [nodes[a].p, nodes[b].p];

	/** A patch bounded by four sides: each a run key (streets may join it) or a curve (they may not). */
	const patch = (type, L, Rr, T, B, seedAt) => {
		const r = rng(seedAt);
		const side = (s, t) => typeof s === 'string' ? runs.get(s).path.at(t * runs.get(s).path.length) : s(t);
		const at = (u, v) => {
			const l = side(L, v), q = side(Rr, v), tp = side(T, u), b = side(B, u);
			const c00 = side(L, 0), c01 = side(L, 1), c10 = side(Rr, 0), c11 = side(Rr, 1);
			return [0, 1].map((k) => (1 - u) * l[k] + u * q[k] + (1 - v) * tp[k] + v * b[k]
				- ((1 - u) * (1 - v) * c00[k] + u * (1 - v) * c10[k] + (1 - u) * v * c01[k] + u * v * c11[k]));
		};
		const w = dist(at(0, 0.5), at(1, 0.5)), h = dist(at(0.5, 0), at(0.5, 1));
		const grid = (us, vs, clsU, clsV, drop) => {
			// us: north-south streets at these fractions; vs: east-west ones.
			const N = [];
			for (let i = 0; i <= us.length + 1; i++) {
				N.push([]);
				for (let j = 0; j <= vs.length + 1; j++) {
					const u = i === 0 ? 0 : i > us.length ? 1 : us[i - 1], v = j === 0 ? 0 : j > vs.length ? 1 : vs[j - 1];
					const edgeU = i === 0 || i > us.length, edgeV = j === 0 || j > vs.length;
					let n = -1;
					if (edgeU && edgeV) n = -1;
					else if (edgeU) { const s = i === 0 ? L : Rr; n = typeof s === 'string' ? join(s, v) : -1; }
					else if (edgeV) { const s = j === 0 ? T : B; n = typeof s === 'string' ? join(s, u) : -1; }
					else n = node(at(u, v));
					N[i].push(n);
				}
			}
			const nameU = us.map((_, i) => N[i + 1].some((n) => n >= 0) && freshName('Street'));
			const nameV = vs.map(() => freshName(r.pick(['Street', 'Street', 'Street', 'Avenue'])));
			for (let i = 1; i <= us.length; i++) for (let j = 0; j <= vs.length; j++) {
				const a = N[i][j], b = N[i][j + 1];
				if (a < 0 || b < 0 || (clsU(i - 1) === 'local' && r() < drop)) continue;
				street(a, b, straight(a, b), clsU(i - 1), nameU[i - 1]);
			}
			for (let j = 1; j <= vs.length; j++) for (let i = 0; i <= us.length; i++) {
				const a = N[i][j], b = N[i + 1][j];
				if (a < 0 || b < 0 || (clsV(j - 1) === 'local' && r() < drop)) continue;
				street(a, b, straight(a, b), clsV(j - 1), nameV[j - 1]);
			}
		};
		const even = (n) => Array.from({ length: n - 1 }, (_, i) => (i + 1) / n);
		if (type === 'downtown') {
			grid(even(Math.round(w / 118)), even(Math.round(h / 142)), (i) => i % 2 === 1 ? 'core' : 'side', (j) => j % 2 === 1 ? 'core' : 'side', 0);
		} else if (type === 'urban') {
			const nu = Math.max(2, Math.round(w / 104)), nv = Math.max(2, Math.round(h / 178));
			const cu = Math.floor(nu / 2) - 1, cv = Math.floor(nv / 2) - 1;
			grid(even(nu), even(nv), (i) => i === cu ? 'collector' : 'local', (j) => j === cv ? 'collector' : 'local', 0.07);
		} else if (type === 'industrial' || type === 'retail' || type === 'office') {
			const nu = Math.max(2, Math.round(w / 430)), nv = Math.max(2, Math.round(h / 400));
			grid(even(nu), even(nv), () => 'industrial', () => 'industrial', 0);
		} else if (type === 'suburb') {
			suburb(at, L, Rr, T, B, w, h, r);
		} else if (type === 'rural' && w > 500) {
			// One winding road across, with a few houses on it.
			const a = typeof L === 'string' ? join(L, 0.5) : -1, b = typeof Rr === 'string' ? join(Rr, r.range(0.4, 0.6)) : -1;
			if (a >= 0 && b >= 0) {
				const mid = [0.25, 0.5, 0.75].map((u) => at(u, 0.5 + r.range(-0.13, 0.13)));
				street(a, b, spline([nodes[a].p, ...mid, nodes[b].p]), 'local', freshName('Road'));
			}
		}
	};

	/** Post-war suburb: collectors across the middle, and pods of loops and cul-de-sacs off them. */
	const suburb = (at, L, Rr, T, B, w, h, r) => {
		const uMid = 0.5 + r.range(-0.05, 0.05), vMid = 0.5 + r.range(-0.05, 0.05);
		const c = node(at(uMid, vMid));
		const nameNS = freshName('Road'), nameEW = freshName('Road');
		// Collector arms, with nodes along them where the pods' spines leave.
		const arm = (to, from, name) => {
			if (to < 0) return null;
			const mid = add(mix(nodes[from].p, nodes[to].p, 0.5), mul(right(norm(sub(nodes[to].p, nodes[from].p))), r.range(-28, 28)));
			const path = new Path(spline([nodes[from].p, mid, nodes[to].p]));
			return { path, joins: [{ s: 0, n: from }, { s: path.length, n: to }], name };
		};
		const end = (s, t) => typeof s === 'string' ? join(s, t) : -1;
		const arms = { n: arm(end(T, uMid), c, nameNS), s: arm(end(B, uMid), c, nameNS), w: arm(end(L, vMid), c, nameEW), e: arm(end(Rr, vMid), c, nameEW) };
		const onArm = (a, t) => {
			if (!a) return -1;
			const s = t * a.path.length;
			for (const j of a.joins) if (Math.abs(j.s - s) < 55) return j.n;
			const n = node(a.path.at(s));
			a.joins.push({ s, n });
			return n;
		};
		const pod = (u0, u1, v0, v1, from, side, flip) => {
			// The spine winds from the collector to the arterial or the other collector.
			const a = from, b = side;
			if (a < 0) return;
			const pa = nodes[a].p;
			const target = b >= 0 ? nodes[b].p : at(lerp(u0, u1, 0.5), lerp(v0, v1, flip ? 0.86 : 0.86));
			const d = norm(sub(target, pa)), l = dist(target, pa);
			if (l < 150) return;
			const bend = r.range(-0.10, 0.10) * l;
			const spine = new Path(spline([pa, add(add(pa, mul(d, l * 0.33)), mul(right(d), bend)), add(add(pa, mul(d, l * 0.67)), mul(right(d), -bend * 0.8)), target]));
			const name = freshName(r.pick(['Drive', 'Lane', 'Road', 'Avenue']));
			const joins = [{ s: 0, n: a }];
			const count = Math.max(1, Math.floor((spine.length - 90) / 88));
			for (let k = 0; k < count; k++) {
				const s = 75 + (spine.length - 150) * (count === 1 ? 0.5 : k / (count - 1));
				const dirn = (k + (flip ? 1 : 0)) % 2 ? 1 : -1;
				const p = spine.at(s), out = mul(right(spine.dir(s)), dirn);
				// As far as the pod lets it go.
				let reach = 0;
				for (let t = 40; t < 330; t += 10) {
					const q = add(p, mul(out, t));
					if (!inside(q, at, u0, u1, v0, v1)) break;
					reach = t;
				}
				if (reach < 90) continue;
				const n = node(p);
				joins.push({ s, n });
				const L2 = reach - r.range(18, 45);
				const tip = add(add(p, mul(out, L2)), mul(spine.dir(s), r.range(-0.16, 0.16) * L2));
				const m = add(add(p, mul(out, L2 * 0.5)), mul(spine.dir(s), r.range(-0.05, 0.05) * L2));
				const e = node(tip, { bulb: true });
				street(n, e, spline([p, add(p, mul(out, 26)), m, tip]), 'local', freshName(r.pick(['Court', 'Circle', 'Lane', 'Place'])));
			}
			if (b >= 0) joins.push({ s: spine.length, n: b });
			else joins.push({ s: spine.length, n: node(target, { bulb: true }) });
			for (let k = 0; k < joins.length - 1; k++) street(joins[k].n, joins[k + 1].n, spine.slice(joins[k].s, joins[k + 1].s), 'local', name);
		};
		pod(0, uMid, 0, vMid, onArm(arms.w, 0.52), end(T, uMid * 0.5), false);
		pod(uMid, 1, 0, vMid, onArm(arms.n, 0.55), end(Rr, vMid * 0.5), true);
		pod(0, uMid, vMid, 1, onArm(arms.s, 0.5), end(L, (1 + vMid) / 2), true);
		pod(uMid, 1, vMid, 1, onArm(arms.e, 0.5), end(B, (1 + uMid) / 2), false);
		for (const a of Object.values(arms)) {
			if (!a) continue;
			a.joins.sort((x, y) => x.s - y.s);
			for (let k = 0; k < a.joins.length - 1; k++) street(a.joins[k].n, a.joins[k + 1].n, a.path.slice(a.joins[k].s, a.joins[k + 1].s), 'collector', a.name);
		}
	};
	const inside = (q, at, u0, u1, v0, v1) => {
		// Newton steps are not worth it here: patches are near-rectangles.
		const o = at(u0, v0), ex = sub(at(u1, v0), o), ez = sub(at(u0, v1), o), d = sub(q, o);
		const den = ex[0] * ez[1] - ex[1] * ez[0];
		const u = (d[0] * ez[1] - d[1] * ez[0]) / den, v = (ex[0] * d[1] - ex[1] * d[0]) / den;
		const mu = 38 / Math.hypot(...ex), mv = 38 / Math.hypot(...ez);
		return u > mu && u < 1 - mu && v > mv && v < 1 - mv;
	};

	const barrier = (j, i) => DISTRICT[j][i] === 'river' || i === 6;
	for (const pass of [false, true]) for (let j = 0; j < EW.length - 1; j++) {
		for (let i = 0; i < NS.length - 1; i++) {
			if (barrier(j, i) !== pass) continue;
			const type = DISTRICT[j][i];
			const s = seed * 131 + i * 17 + j * 1009;
			const L = `v${i},${j}`, Rr = `v${i + 1},${j}`, T = `h${i},${j}`, B = `h${i},${j + 1}`;
			if (type === 'river') {
				// Two strips, one on each bank.
				const bank = (off) => (v) => { const z = lerp(EW[j].z, EW[j + 1].z, v); return [riverX(z) + off, z]; };
				const strip = (left, rite, kind, west) => {
					// North and south sides only matter where a bridge road runs; streets stop short of them.
					const w = dist(left(0.5), rite(0.5));
					if (w < 120) return;
					const key = west ? L : Rr;
					const n = Math.max(1, Math.round(dist(left(0), left(1)) / (kind === 'mill' ? 190 : 250)));
					let last = -1;
					const used = new Set(Object.values(runs.get(key)).slice(0, 2));
					const front = freshName('Street');
					for (let k = 0; k < n; k++) {
						const v = (k + 0.5) / n;
						const onRun = join(key, v, 75);
						if (used.has(onRun)) continue;
						used.add(onRun);
						const from = nodes[onRun].p, bx = riverX(from[1]) + (west ? -1 : 1) * (RIVER_HALF + 26);
						const inner = node(mix(from, [bx, from[1]], west ? 0.62 : 0.66));
						street(onRun, inner, straight(onRun, inner), kind === 'mill' ? 'side' : 'local', freshName('Street'));
						if (last >= 0) street(last, inner, straight(last, inner), kind === 'mill' ? 'side' : 'local', front);
						last = inner;
					}
				};
				const onRun = (key) => (v) => runs.get(key).path.at(v * runs.get(key).path.length);
				// The west bank is the railroad's: no streets cross it but the ones with bridges.
				strip(bank(RIVER_HALF + 26), onRun(Rr), j >= 2 && j <= 5 ? 'mill' : 'local', false);
			} else if (i === 6) {
				// The freeway splits this column.
				const edgeOf = (off) => (v) => { const z = lerp(EW[j].z, EW[j + 1].z, v); return [fwyX(z) + off, z]; };
				// Streets only join the arterials at the outer side; inside they end in bulbs.
				const half = (west) => {
					const key = west ? L : Rr;
					const n = type === 'rural' ? 1 : 3;
					const w = 560;
					for (let k = 0; k < n; k++) {
						const v = (k + 0.5) / n;
						const a = join(key, v, 60);
						const p = nodes[a].p;
						const reach = Math.min(w, Math.abs(edgeOf(0)(v)[0] - p[0]) - 130);
						if (reach < 140) continue;
						const dir = west ? 1 : -1;
						const mid = [p[0] + dir * reach * 0.5, p[1] + R.range(-22, 22)], tip = [p[0] + dir * reach, p[1] + R.range(-14, 14)];
						const e = node(tip, { bulb: true });
						street(a, e, spline([p, [p[0] + dir * 30, p[1]], mid, tip]), type === 'suburb' || type === 'rural' ? 'local' : 'industrial', freshName(type === 'suburb' ? 'Drive' : 'Way'));
					}
				};
				half(true);
				half(false);
			} else {
				patch(type, L, Rr, T, B, s);
			}
		}
	}

	// ------------------------------------------------------------ cut the arterials at their joins
	for (const r of runs.values()) {
		r.joins.sort((a, b) => a.s - b.s);
		for (let k = 0; k < r.joins.length - 1; k++) {
			const a = r.joins[k], b = r.joins[k + 1];
			edge(a.n, b.n, r.path.slice(a.s, b.s), r.cls, r.name, { arterial: true });
		}
	}

	// ------------------------------------------------------------ ramps
	for (const m of ramps) {
		// Each side of the freeway has an off-ramp up to the arterial and an on-ramp down from it.
		// The east side carries northbound traffic: off-ramp from the south, on-ramp to the north.
		const n = nodes[m.node].p;
		for (const off of [true, false]) {
			const towards = (m.side > 0) === off ? 1 : -1;
			const far = n[1] + towards * 330, nose = n[1] + towards * 250;
			const lane = (z, k) => [fwyX(z) + m.side * k, z];
			const top = [n[0], n[1] + towards * 38];
			const pts = spline([n, top, lane(n[1] + towards * 140, FWY_HALF + 34), lane(nose, FWY_HALF + 7), lane(far, FWY_HALF - 2.5)]);
			const e = node(lane(far, FWY_HALF - 2.5), { merge: off ? 'off' : 'on', gate: true });
			if (off) edge(e, m.node, pts.slice().reverse(), 'ramp', 'Exit ' + (3 - (m.j - 2) / 2), { oneway: true, ramp: 'off' });
			else edge(m.node, e, pts, 'ramp', 'Tri-City Turnpike ramp', { oneway: true, ramp: 'on' });
		}
	}

	// ------------------------------------------------------------ tidy up
	// A street that would run into another between its ends is left out.
	const cells = new Map();
	const cellOf = (p) => [Math.floor(p[0] / 100), Math.floor(p[1] / 100)];
	const hits = (e) => {
		for (let k = 0; k < e.pts.length - 1; k++) {
			const [cx, cz] = cellOf(e.pts[k]);
			for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (const [o, i] of cells.get((cx + a) + ',' + (cz + b)) || []) {
				if (o.a === e.a || o.b === e.b || o.a === e.b || o.b === e.a) continue;
				const p = e.pts[k], q = e.pts[k + 1], u = o.pts[i], v = o.pts[i + 1];
				const t = meet(p, sub(q, p), u, sub(v, u)), w = meet(u, sub(v, u), p, sub(q, p));
				if (t !== null && t > -0.1 && t < 1.1 && w > -0.1 && w < 1.1) return true;
			}
		}
		return false;
	};
	// Dead ends are the ones to give way, so they come last; they also keep a house lot clear of others.
	const near = (e) => {
		const tip = nodes[e.b].bulb ? nodes[e.b].p : null;
		if (!tip) return false;
		const [cx, cz] = cellOf(tip);
		for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (const [o, i] of cells.get((cx + a) + ',' + (cz + b)) || []) if (o.a !== e.a && o.b !== e.a && dist(o.pts[i], tip) < 46) return true;
		return false;
	};
	const rank = (e) => nodes[e.a].bulb || nodes[e.b].bulb ? 2 : e.cls === 'local' ? 1 : 0;
	const kept = [];
	for (const e of edges.slice().sort((a, b) => rank(a) - rank(b))) {
		e.pts = resample(e.pts, 14);
		if (rank(e) > 0 && (hits(e) || near(e))) continue;
		kept.push(e);
		for (let k = 0; k < e.pts.length - 1; k++) {
			const key = cellOf(e.pts[k]).join(',');
			if (!cells.has(key)) cells.set(key, []);
			cells.get(key).push([e, k]);
		}
	}
	edges.length = 0;
	edges.push(...kept);
	edges.forEach((e, i) => { e.id = i; });
	for (const n of nodes) n.legs = [];
	for (const e of edges) { nodes[e.a].legs.push(e.id); nodes[e.b].legs.push(e.id); }
	// Drop what nothing is joined to any more, and keep only the part joined to downtown.
	const seen = new Set([P[4][4]]), todo = [P[4][4]];
	while (todo.length) for (const id of nodes[todo.pop()].legs) for (const n of [edges[id].a, edges[id].b]) if (!seen.has(n)) { seen.add(n); todo.push(n); }
	const map = new Map();
	const N2 = nodes.filter((n) => seen.has(n.id)), E2 = edges.filter((e) => seen.has(e.a));
	N2.forEach((n, i) => map.set(n.id, i));
	E2.forEach((e, i) => { e.id = i; e.a = map.get(e.a); e.b = map.get(e.b); });
	N2.forEach((n, i) => { n.id = i; n.legs = []; });
	for (const e of E2) { N2[e.a].legs.push(e.id); N2[e.b].legs.push(e.id); }
	return { nodes: N2, edges: E2, freeway: fwyPts, parks, districtAt, seed };
}

function resample(pts, step) {
	const p = new Path(pts);
	return p.stations(0, p.length, step).map((s) => p.at(s));
}

/** The district a point is in, for land use. */
export function districtAt(p) {
	let i = NS.findIndex((n) => p[0] < nsX(n, p[1])) - 1;
	let j = EW.findIndex((e) => p[1] < ewZ(e, p[0])) - 1;
	if (i === -2) i = NS.length - 1;
	if (j === -2) j = EW.length - 1;
	if (i < 0 || j < 0 || i >= NS.length - 1 || j >= EW.length - 1) return 'rural';
	const d = DISTRICT[j][i];
	if (d !== 'river') return d;
	const east = p[0] > riverX(p[1]);
	if (east) return j >= 2 && j <= 5 ? 'mill' : j >= 6 ? 'industrial' : 'urban';
	return j >= 2 && j <= 5 ? 'urban' : 'suburb';
}

/** The hills before anything was built on them. */
function hill(x, z) {
	const d = Math.abs(x - riverX(z)), far = smooth(1500, 4600, Math.hypot(x, z));
	const h = 66 + (noise(x / 1150, z / 1150, 5) - 0.5) * lerp(26, 62, far) + (noise(x / 420, z / 420, 9) - 0.5) * lerp(5, 17, far);
	return lerp(46.5, h, smooth(110, 1050, d));
}

/** Everything the builder needs to know about this map. See docs/maps.md. */
export default {
	id: 'merrimack',
	name: 'Merrimack Valley',
	region: 'New England',
	about: 'A mill city on a river, with triple-deckers, suburbs and back roads around it.',
	seed: 603,
	half: HALF,
	makePlan, districtAt, hill,
	// Optional: the share of the signals with a phase for lefts where a left goes on a green arrow only. See lefts.mjs.
	// `arrows` has the side streets whose lefts found too few gaps and get an arrow as well.
	lefts: { protected: 0.5, arrows: { 'Second Street at Pond Road': ['eastbound'] } },
	// Optional: a north-south river and freeway, each a line x(z) with a half width.
	river: { x: riverX, half: RIVER_HALF, water: 40, bed: 35.5, bank: 46.4 },
	// Optional: what is made of its banks (tools/world/riverfront.mjs). The walks run `between` two bridges, on the side of the
	// `mills` between two others paved and, where `walls` says so, on top of one; `front` is the street in front of the mills.
	riverfront: {
		between: ['Webster Street', 'Mill City Avenue'], mills: ['Bridge Street', 'Mill City Avenue'], main: 'Elm Street',
		walls: [[-1480, -940], [130, 860], [1500, 1990]], front: (z) => lerp(0, riverX(z) + 84, 0.66),
		park: { z: 330, drive: [-284, 307], lot: [138, 307] }, overlooks: [[1, -1720], [1, -760], [1, 1180], [-1, -1240], [-1, -420], [-1, 640], [-1, 1500], [-1, -2700]],
		// Where a way comes to a street far from a signal or a corner.
		crossings: [[-563.1, -3300], [-707.1, -3300], [-651.3, -2200], [-795.3, -2200], [-399.8, 0], [-580.8, 0], [-582.7, 2200], [-726.7, 2200], [-299.3, 602.2], [-42, 1182.5]],
		rapids: [{ z: -190, long: 55, stones: 150 }], islands: [{ z: -1960, long: 62, off: -14, wide: 11 }, { z: 1330, long: 40, off: 12, wide: 8 }],
	},
	// Optional: a north-south railroad, a line x(z). It crosses every street it meets on the level.
	rail: { x: railX, name: 'Boston & Merrimack' },
	// Optional: a small yard of shipping containers in an industrial block, as level and as close to `near` as there is room.
	containers: { near: [-1700, 2900] },
	freeway: { x: fwyX, half: FWY_HALF, name: 'Tri-City Turnpike' },
	// Optional: flashers over the busier crossings that have STOP signs: how many, and how many of those on a mast arm. See beacons.mjs.
	beacons: { count: 13, arms: 3 },
	// Optional: crossings in the middle of a block, how many of each kind besides those of the trails. See midblock.mjs.
	midblock: { signs: 2, rrfb: 5, hybrid: 4 },
	// Lights of their own on some STOP signs: how many, and how many of those have a head over the sign. See stop_lights.mjs.
	stopLights: { count: 16, above: 9 },
	// Optional: underground lines. See merrimack_metro.mjs.
	metro: metro({ NS, EW, nsX, ewZ, railX }),
	// Buildings that can be gone into. Each finds a level lot on a street running east and west, close to `near`,
	// in one of these districts. `size` is its plan's, and `door` where its drive meets the street.
	// Children cross to the school on Candia Road here: a crosswalk at each STOP sign.
	schools: [[-2733, -2721]],
	premises: [
		{ id: 'office', plan: 'small_office', name: 'Harwell Associates', near: [900, 500], districts: ['urban', 'office', 'suburb'], number: 140 },
		// Where each trade works from.
		{ id: 'headquarters', plan: 'public_safety', name: 'Public Safety Building', near: [350, 250], districts: ['urban', 'downtown', 'mill'], number: 200 },
		{ id: 'signals', plan: 'base_signals', name: 'City Traffic Signal Shop', near: [700, 1400], districts: ['urban', 'industrial', 'mill'], number: 75 },
		{ id: 'dpw', plan: 'base_dpw', name: 'Public Works Yard', near: [-1700, 2700], districts: ['industrial', 'urban'], number: 500 },
		{ id: 'power', plan: 'base_power', name: 'Millrace Power Service Center', near: [500, 2800], districts: ['industrial', 'urban'], number: 310 },
		{ id: 'water', plan: 'base_water', name: 'City Water Works', near: [-1700, 1500], districts: ['urban', 'industrial', 'suburb'], number: 88 },
		{ id: 'paving', plan: 'base_paving', name: 'Stonewick Paving', near: [600, 3000], districts: ['industrial'], number: 640 },
		{ id: 'cell', plan: 'base_cell', name: 'Greywether Field Office', near: [2700, 600], districts: ['office', 'urban', 'suburb'], number: 45 },
		{ id: 'life', plan: 'life_shop', name: 'Lanternfield Life Safety', near: [1300, -600], districts: ['urban', 'office', 'suburb'], number: 62 },
		{ id: 'station_2', plan: 'fire_station', name: 'Fire Station 2', near: [-2300, -900], districts: ['urban', 'suburb'], number: 210, apart: 1500 },
		{ id: 'station_3', plan: 'fire_station', name: 'Fire Station 3', near: [1900, -2500], districts: ['urban', 'suburb'], number: 415, apart: 1500 },
		{ id: 'station_4', plan: 'fire_station', name: 'Fire Station 4', near: [2100, 2600], districts: ['urban', 'suburb'], number: 128, apart: 1500 },
		// And where people live, shop, learn and stay.
		{ id: 'restaurant', plan: 'restaurant', name: 'Corner Restaurant', near: [600, -700], districts: ['urban', 'retail', 'office', 'suburb'], number: 18 },
		{ id: 'retail', plan: 'retail', name: 'Millyard Home Goods', near: [2700, -1600], districts: ['retail', 'suburb', 'urban'], number: 900 },
		{ id: 'midrise', plan: 'midrise', name: '200 Main', near: [500, 700], districts: ['downtown', 'urban', 'office'], number: 201 },
		{ id: 'hotel', plan: 'hotel', name: 'Bobbinwater Inn', near: [2600, 300], districts: ['office', 'urban', 'retail', 'suburb'], number: 33 },
		{ id: 'apartments', plan: 'apartments', name: 'Oakum House', near: [1200, 1200], districts: ['urban', 'suburb'], number: 57 },
		{ id: 'city_school', plan: 'city_school', name: 'Millyard Street School', near: [-2600, 300], districts: ['urban', 'suburb'], number: 121, optional: true },
		{ id: 'factory', plan: 'factory', name: 'Millyard Components', near: [300, 2700], districts: ['industrial'], number: 700, optional: true },
		{ id: 'hospital', plan: 'hospital', name: 'Millyard General', near: [1500, 300], districts: ['urban', 'office', 'suburb'], number: 1, optional: true },
		{ id: 'mall', plan: 'mall', name: 'Millyard Galleria', near: [2800, 1700], districts: ['retail', 'suburb', 'urban'], number: 1000, optional: true },
		{ id: 'school', plan: 'school', name: 'Millbrook School', near: [-3700, -700], districts: ['suburb', 'urban'], number: 400, optional: true },
		{ id: 'bus', plan: 'base_bus', name: 'Loomline Bus Garage', near: [700, 2300], districts: ['industrial', 'urban'], number: 820 },
		// Corner stores, for a coffee or something to eat on the way.
		{ id: 'store_1', plan: 'corner_store', name: 'Halfpenny Market', near: [150, 300], districts: STORES, number: 12, apart: 900, optional: true },
		{ id: 'store_2', plan: 'corner_store', name: 'Brambleby Corner Store', near: [-2500, -1700], districts: STORES, number: 96, apart: 900, optional: true },
		{ id: 'store_3', plan: 'corner_store', name: 'Lamplight Bodega', near: [700, 1900], districts: STORES, number: 230, apart: 900, optional: true },
		{ id: 'store_4', plan: 'corner_store', name: 'Kettle and Crumb Deli', near: [1700, -400], districts: STORES, number: 41, apart: 900, optional: true },
		{ id: 'store_5', plan: 'corner_store', name: 'Wrenfield Variety', near: [-2600, 2100], districts: STORES, number: 350, apart: 900, optional: true },
		{ id: 'store_6', plan: 'corner_store', name: 'Ostrander Market', near: [3400, 900], districts: STORES, number: 515, apart: 900, optional: true },
		{ id: 'store_7', plan: 'corner_store', name: 'Dovetail Corner Store', near: [-3500, 900], districts: STORES, number: 78, apart: 900, optional: true },
		{ id: 'store_8', plan: 'corner_store', name: 'Pennywhistle Market', near: [1300, -2700], districts: STORES, number: 164, apart: 900, optional: true },
		{ id: 'tow', plan: 'base_tow', name: 'Hookstone Recovery', near: [-900, 2700], districts: ['industrial', 'urban'], number: 415, optional: true },
		// Fuel stations, for the trucks: gasoline, diesel and a charger, with a store behind the pumps.
		{ id: 'fuel_1', plan: 'fuel_station', name: 'Duskmere Fuel', near: [-1500, 700], districts: STORES, number: 305, apart: 1500, optional: true },
		{ id: 'fuel_2', plan: 'fuel_station', name: 'Quillgate Fuel Stop', near: [900, -1700], districts: STORES, number: 260, apart: 1500, optional: true },
		{ id: 'fuel_3', plan: 'fuel_station', name: 'Fernhollow Fuel', near: [2500, 100], districts: STORES, number: 1210, apart: 1500, optional: true },
		{ id: 'fuel_4', plan: 'fuel_station', name: 'Duskmere Fuel South', near: [1100, 2500], districts: STORES, number: 72, apart: 1500, optional: true },
		{ id: 'fuel_5', plan: 'fuel_station', name: 'Fernhollow Fuel West', near: [-3300, -1500], districts: STORES, number: 540, apart: 1500, optional: true },
		{ id: 'fuel_6', plan: 'fuel_station', name: 'Quillgate Truck Stop', near: [-1500, 3300], districts: STORES, number: 815, apart: 1500, optional: true },
		{ id: 'fuel_7', plan: 'fuel_station', name: 'Duskmere Fuel East', near: [3300, 2600], districts: STORES, number: 390, apart: 1500, optional: true },
	],
	// Where the power company takes its power from the transmission lines. Each finds a free lot near its place.
	substations: [
		{ id: 'N', name: 'North Quarry Substation', near: [500, -2900] },
		{ id: 'C', name: 'Canal Substation', near: [1700, 900] },
		{ id: 'S', name: 'South Yard Substation', near: [400, 3000] },
		{ id: 'W', name: 'West Ridge Substation', near: [-2700, 500] },
	],
	// Optional: streets with a bicycle facility chosen by hand: a two-way path on the river side, and a
	// downtown street with lanes behind its parked cars. The rest is chosen by class, speed and volume.
	bikes: { path: 'Canal Street', towards: riverX, protected: ['South Fern Avenue'] },
	// Optional: the bus network. Each route passes the big junctions nearest these places and comes back the same
	// way; the streets between, the stops and the timetable are worked out. `lane` is the street with a bus lane.
	transit: {
		agency: 'Loomline Transit', short: 'LOOMLINE', garage: 'bus',
		lane: { street: 'Elm Street', near: [0, 0], reach: 700 },
		routes: [
			{ number: '1', name: 'Elm Street', color: '#e8762c', ends: ['North End', 'South End'], via: [[0, -2200], [0, 0], [0, 2200]] },
			{ number: '4', name: 'Crosstown', color: '#2f6db5', ends: ['Second Street', 'Millyard Galleria'], via: [[-2150, 2200], [0, 2200], [1960, 2200], [3480, 2200]] },
			{ number: '7', name: 'West Side', color: '#3c8d5a', ends: ['Downtown', 'Mast Road'], via: [[0, 0], [-2150, 0], [-2150, -1130], [-3250, -1130]] },
			{ number: '9', name: 'Lake Shore', color: '#8a4f9e', ends: ['Downtown', 'Lake Shore'], via: [[0, 0], [1960, 0], [3480, 0], [4480, 0]] },
			{ number: '12', name: 'Union Loop', color: '#c2912b', bus: 'thirty', ends: ['Lowell Street', 'Valley Street'], via: [[0, -1130], [960, -1130], [960, 1090], [1960, 1090]] },
		],
	},
	// What the game reads: see docs/maps.md, "What the game reads of a map".
	rules: { drive: 'right', yellow: 'ite', dark_signal: 'all_way_stop', ped_buffer: 2 },
	city: 'Merrimack',
	// Who does what here. A trade's company goes by the trade's id.
	agency: {
		state: 'State Highway Department', city: 'City Traffic Division', hospital: 'Millyard General',
		power: 'Millrace Power', paving: 'Stonewick Paving', tow: 'Hookstone Recovery', cell: 'Greywether Wireless', fire: 'Lanternfield Life Safety', radio: 'Kilocycle Radio Works',
		bus: 'Loomline Transit', metro: 'Spindle Rapid Transit',
	},
	// The coolest and the warmest of a clear day, in degrees Fahrenheit.
	climate: { low: 58, high: 84 },
	// Street signs in the sign shop.
	signStreets: ['Elm St', 'Canal St', 'Granite St', 'Mill St'],
	// Fuel brands, all made up. The first word of a station's name: paint, trim, what the letters are made of.
	fuel: { Duskmere: ['#23314f', '#e2a33c', '#f4e9cf'], Quillgate: ['#1f5b4c', '#e9e4d2', '#f5f2e6'], Fernhollow: ['#8c2f27', '#f0c95a', '#fbf1d8'] },
	// Optional: where the city's radio sites are wanted, x and z in metres, and what stands there.
	radio: [
		{ id: 'central', name: 'Central', kind: 'roof', at: [700, -100], height: 32 },
		{ id: 'northwest', name: 'Northwest', kind: 'lattice', at: [-2150, -4000], height: 45 },
		{ id: 'northeast', name: 'Northeast', kind: 'monopole', at: [3000, -3000], height: 45 },
		{ id: 'southwest', name: 'Southwest', kind: 'lattice', at: [-1750, 3400], height: 45 },
		{ id: 'southeast', name: 'Southeast', kind: 'lattice', at: [3400, 2450], height: 45 },
	],
	// Optional, and only with radio: the phone carrier's towers, and how many small cells there are out from a place.
	cell: {
		small: 26, middle: [700, 0],
		sites: [
			{ id: 'mill', name: 'Mill District', kind: 'roof', at: [900, -350], height: 30 },
			{ id: 'north', name: 'North End', kind: 'monopole', at: [400, -2300], height: 38 },
			{ id: 'east', name: 'East Gate', kind: 'monopole', at: [2500, 800], height: 38 },
			{ id: 'west', name: 'West Hill', kind: 'lattice', at: [-2300, -700], height: 42 },
			{ id: 'south', name: 'South End', kind: 'monopole', at: [700, 2150], height: 38 },
			{ id: 'far', name: 'Farrow Road', kind: 'lattice', at: [-2700, 1900], height: 42 },
			{ id: 'ridge', name: 'Ridge', kind: 'monopole', at: [2900, -1400], height: 38 },
		],
	},
};
